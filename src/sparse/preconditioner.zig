const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;

const Allocator = std.mem.Allocator;

const matrix = @import("matrix/root.zig");

const CSRMatrix = matrix.CSRMatrix;

pub fn Preconditioner(comptime T: type) type {
    return union(enum) {
        none: NoPreconditioner(T),
        jacobi: JacobiPreconditioner(T),
        dilu: DILUPreconditioner(T),

        const Self = @This();

        pub fn apply_inverse(self: Self, vector: []const T, out: []T) void {
            switch (self) {
                inline else => |precon| precon.apply_inverse(vector, out),
            }
        }

        pub fn deinit(self: *Self, allocator: Allocator) void {
            switch (self.*) {
                inline else => |*precon| precon.deinit(allocator),
            }
        }
    };
}

pub fn NoPreconditioner(comptime T: type) type {
    return struct {
        const Self = @This();
        pub fn init(_: Allocator, _: CSRMatrix(T)) !Self {
            return Self{};
        }
        pub fn apply_inverse(_: Self, vector: []const T, out: []T) void {
            @memcpy(out, vector);
        }
        pub fn deinit(_: *const Self, _: Allocator) void {}
    };
}

pub fn JacobiPreconditioner(comptime T: type) type {
    return struct {
        inverse_diagonal: []T,

        const Self = @This();

        pub fn init(allocator: Allocator, sparse_matrix: CSRMatrix(T)) !Self {
            var self = Self{ .inverse_diagonal = try allocator.alloc(
                T,
                @min(sparse_matrix.nrows(), sparse_matrix.ncols()),
            ) };
            errdefer allocator.free(self.inverse_diagonal);

            for (0..self.inverse_diagonal.len) |i| {
                const val = try sparse_matrix.get(i, i);
                self.inverse_diagonal[i] = 1.0;
                if (val != 0) self.inverse_diagonal[i] /= val;
            }
            return self;
        }

        pub fn deinit(self: *Self, allocator: Allocator) void {
            allocator.free(self.inverse_diagonal);
        }

        pub fn apply_inverse(self: Self, vector: []const T, out: []T) void {
            for (0.., self.inverse_diagonal) |i, val| {
                out[i] = val * vector[i];
            }
        }
    };
}

/// To solve for D we have the pseudocode:
///     for i = 1,..., N do
///         d_{ii} = a_{ii}
///     end for
///     for i = 1,..., N do
///         for j = i+1,...,N and if a_{ij}\neq 0 and a_{ji} \neq 0
///             d_{jj} = d_{jj} - a_{ji}a_{ij} / d_{ii}
///         end for
///     end for
///
/// TODO: Check if this implementation is correct
/// To apply preconditioner to vector we have:
/// phi_approx = x.copy();
/// for i in range(N):
///     for j in range(i):
///         phi_approx[i] -= L[i, j] * phi_approx[j]
///     phi_approx[i] /= D[i, i]
/// for i in range(N - 1, -1, -1):
///     for j in range(N - 1, i, -1):
///         phi_approx[i] -= U[i, j] * phi_approx[j] / D[i, i]
pub fn DILUPreconditioner(comptime T: type) type {
    return struct {
        diagonal: []T,

        const Self = @This();

        pub fn init(allocator: Allocator, sparse_matrix: CSRMatrix(T)) !Self {
            var self = Self{ .diagonal = try allocator.alloc(
                T,
                @min(sparse_matrix.nrows(), sparse_matrix.ncols()),
            ) };
            errdefer allocator.free(self.diagonal);

            const col_indices = sparse_matrix.col_indices;
            const row_ptrs = sparse_matrix.row_ptrs;
            const data = sparse_matrix.data;

            for (0..self.diagonal.len) |i| {
                self.diagonal[i] = try sparse_matrix.get(i, i);
            }
            for (0..self.diagonal.len) |row_i| {
                for (row_ptrs[row_i]..row_ptrs[row_i + 1]) |ptr_j| {
                    const col_j = col_indices[ptr_j];
                    if (col_j > row_i) {
                        self.diagonal[col_j] -=
                            data[ptr_j] * try sparse_matrix.get(col_j, row_i) //
                            / self.diagonal[row_i];
                    }
                }
            }
            return self;
        }

        pub fn deinit(self: *Self, allocator: Allocator) void {
            allocator.free(self.diagonal);
        }

        pub fn apply_inverse(self: Self, vector: []const T, out: []T) void {
            for (0.., self.diagonal) |i, val| {
                out[i] = val * vector[i];
            }
        }
    };
}

test "test_no_preconditioner" {
    const dtype = f64;

    // [1   |  3     ]
    // [  2 |        ]
    // [----+--------] // Intentional blank line
    // [    | -1     ]
    // [    |    3   ]
    // [    |    9  3]
    // [----+--------] // Intentional blank bottom lines
    // [----+--------]
    //      ^ Intentional blank column

    const csr_data = [_]dtype{ 1, 3, 2, -1, 3, 9, 3 };
    const csr_col_indices = [_]usize{ 0, 3, 1, 3, 4, 4, 5 };
    const csr_row_ptrs = [_]usize{ 0, 2, 3, 3, 4, 5, 7, 7, 7 };

    var csr_matrix =
        try CSRMatrix(dtype).init(test_allocator, 8, 6, csr_data.len);
    defer csr_matrix.deinit(test_allocator);

    csr_matrix.set_data(&csr_data);
    csr_matrix.set_col_indices(&csr_col_indices);
    csr_matrix.set_row_ptrs(&csr_row_ptrs);

    var precon = Preconditioner(dtype){
        .none = try .init(test_allocator, csr_matrix),
    };
    defer precon.deinit(test_allocator);

    const vector = [_]dtype{ 1, 2, 3, 4, 5, 6 };
    var out: [vector.len]dtype = undefined;

    precon.apply_inverse(&vector, &out);

    try testing.expect(std.mem.eql(dtype, &vector, &out));
    try testing.expectEqual(0, @sizeOf(NoPreconditioner(dtype)));
}

test "test_jacobi_preconditioner" {
    const dtype = f64;

    // [1   |  3     ]
    // [  2 |        ]
    // [----+--------] // Intentional blank line
    // [    | -1     ]
    // [    |    3   ]
    // [    |    9  3]
    // [----+--------] // Intentional blank bottom lines
    // [----+--------]
    //      ^ Intentional blank column

    const csr_data = [_]dtype{ 1, 3, 2, -1, 3, 9, 3 };
    const csr_col_indices = [_]usize{ 0, 3, 1, 3, 4, 4, 5 };
    const csr_row_ptrs = [_]usize{ 0, 2, 3, 3, 4, 5, 7, 7, 7 };

    var csr_matrix =
        try CSRMatrix(dtype).init(test_allocator, 8, 6, csr_data.len);
    defer csr_matrix.deinit(test_allocator);

    csr_matrix.set_data(&csr_data);
    csr_matrix.set_col_indices(&csr_col_indices);
    csr_matrix.set_row_ptrs(&csr_row_ptrs);

    var precon = Preconditioner(dtype){
        .jacobi = try .init(test_allocator, csr_matrix),
    };
    defer precon.deinit(test_allocator);

    const csr_inverse_diagonal = [_]dtype{ 1, 0.5, 1, -1, 1.0 / 3.0, 1.0 / 3.0 };

    try testing.expect(std.mem.eql(
        dtype,
        precon.jacobi.inverse_diagonal,
        &csr_inverse_diagonal,
    ));
}

// TODO: Actually implement this test with correct DILU
test "test_dilu_preconditioner" {
    const dtype = f64;

    // [17,  0,  17,   0,  0,   0,   0,   0,   0,   9],
    // [ 0, 15,   0,  14,  0,   0, -13,  -9,  -1, -13],
    // [ 0,  0,  12,   0,  0,   0,  -3,   0,   4, -14],
    // [ 0,  0, -18,  30,  0,   6,  -2,   0,   0, -14],
    // [11,  0,   0,   0,  8,   0,   0,   0,   0,  -8],
    // [ 0,  0,   0,   0, 13, -11,   0,   0,   0,   0],
    // [ 0,  0,   0, -20,  0,   0,  -4,   0,   0,   0],
    // [ 0, 19,  -6,   0,  0, -19,   0, -16,   0,   0],
    // [ 0,  0,   0,   0,  0,  -6,  -4,   0, -27,   9],
    // [ 0,  0,   0,   0, 19,   0,   0,   0,   0, -22]

    const csr_data = [_]dtype{ //
        17,  17,  9,   15,  14, -13, -9,
        -1,  -13, 12,  -3,  4,  -14, -18,
        30,  6,   -2,  -14, 11, 8,   -8,
        13,  -11, -20, -4,  19, -6,  -19,
        -16, -6,  -4,  -27, 9,  19,  -22,
    };
    const csr_col_indices = [_]usize{ //
        0, 2, 9, 1, 3, 6, 7,
        8, 9, 2, 6, 8, 9, 2,
        3, 5, 6, 9, 0, 4, 9,
        4, 5, 3, 6, 1, 2, 5,
        7, 5, 6, 8, 9, 4, 9,
    };
    const csr_row_ptrs = [_]usize{ 0, 3, 9, 13, 18, 21, 23, 25, 29, 33, 35 };

    var csr_matrix =
        try CSRMatrix(dtype).init(test_allocator, 10, 10, csr_data.len);
    defer csr_matrix.deinit(test_allocator);

    csr_matrix.set_data(&csr_data);
    csr_matrix.set_col_indices(&csr_col_indices);
    csr_matrix.set_row_ptrs(&csr_row_ptrs);

    var precon = Preconditioner(dtype){
        .dilu = try .init(test_allocator, csr_matrix),
    };
    defer precon.deinit(test_allocator);

    const csr_diagonal = [_]dtype{ //
        17,  15,          12,   30,  8,
        -11, -16.0 / 3.0, -4.6, -27, -3,
    };
    try testing.expect(std.mem.eql(
        dtype,
        precon.dilu.diagonal,
        &csr_diagonal,
    ));
}
