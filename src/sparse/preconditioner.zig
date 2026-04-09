const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;

const Allocator = std.mem.Allocator;

const CSRMatrix = @import("matrix/root.zig").CSRMatrix;

/// All preconditioners must implement these interface methods to be used
/// in the code
pub fn Preconditioner(comptime T: type) type {
    return union(enum) {
        none: NoPreconditioner(T),
        jacobi: JacobiPreconditioner(T),
        dilu: DILUPreconditioner(T),

        const Self = @This();

        /// Calls the deinit() function of the preconditioner.
        pub fn deinit(self: *Self) void {
            switch (self.*) {
                inline else => |*precon| precon.deinit(),
            }
        }

        /// Preconditioners need to be able to compute
        /// P^{-1}r
        pub fn apply_inverse(self: Self, vector: []const T, out: []T) void {
            switch (self) {
                inline else => |precon| precon.apply_inverse(vector, out),
            }
        }
    };
}

/// Identity preconditioner, all of its operations are essentially no-ops
pub fn NoPreconditioner(comptime T: type) type {
    return struct {
        const Self = @This();
        pub fn init(_: Allocator, _: CSRMatrix(T)) !Self {
            return Self{};
        }
        pub fn deinit(_: *const Self) void {}
        pub fn apply_inverse(_: Self, vector: []const T, out: []T) void {
            @memcpy(out, vector);
        }
    };
}

/// Jacobi diagonal preconditioner
pub fn JacobiPreconditioner(comptime T: type) type {
    return struct {
        inverse_diagonal: []T,
        allocator: Allocator,

        const Self = @This();

        pub fn init(allocator: Allocator, sparse_matrix: CSRMatrix(T)) !Self {
            var self = Self{
                .inverse_diagonal = try allocator.alloc(T, sparse_matrix.nrows()),
                .allocator = allocator,
            };
            errdefer allocator.free(self.inverse_diagonal);
            try self.compute_from(sparse_matrix);
            return self;
        }

        pub fn deinit(self: *Self) void {
            self.allocator.free(self.inverse_diagonal);
        }

        pub fn compute_from(self: *Self, sparse_matrix: CSRMatrix(T)) !void {
            for (0..self.inverse_diagonal.len) |i| {
                const val = try sparse_matrix.get(i, i);
                // If the matrix diagonal has a zero, just set the diagonal
                // to 1
                self.inverse_diagonal[i] = 1.0;
                if (val != 0) self.inverse_diagonal[i] /= val;
            }
        }

        pub fn apply_inverse(self: Self, vector: []const T, out: []T) void {
            for (0.., self.inverse_diagonal) |i, val| {
                out[i] = val * vector[i];
            }
        }
    };
}

/// Diagonal Incomplute LU decomposition preconditioner
pub fn DILUPreconditioner(comptime T: type) type {
    return struct {
        diagonal: []T,
        sparse_ptr: *const CSRMatrix(T),
        allocator: Allocator,

        const Self = @This();

        /// Sparse_matrix should be a pointer here so we don't save a copy of
        /// the sparse matrix for application.
        pub fn init(
            allocator: Allocator,
            sparse_matrix: *const CSRMatrix(T),
        ) !Self {
            var self = Self{
                .diagonal = try allocator.alloc(T, sparse_matrix.nrows()),
                .sparse_ptr = sparse_matrix,
                .allocator = allocator,
            };
            errdefer allocator.free(self.diagonal);
            try self.compute_from(sparse_matrix.*);
            return self;
        }

        pub fn deinit(self: *Self) void {
            self.allocator.free(self.diagonal);
        }

        pub fn compute_from(self: *Self, sparse_matrix: CSRMatrix(T)) !void {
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
        }

        pub fn apply_inverse(self: Self, vector: []const T, out: []T) void {
            const col_indices = self.sparse_ptr.col_indices;
            const row_ptrs = self.sparse_ptr.row_ptrs;
            const data = self.sparse_ptr.data;

            // Forward elimination
            for (0..self.diagonal.len) |row_i| {
                out[row_i] = vector[row_i];
                for (row_ptrs[row_i]..row_ptrs[row_i + 1]) |ptr_j| {
                    const col_j = col_indices[ptr_j];
                    if (col_j >= row_i) break;
                    out[row_i] -= data[ptr_j] * out[col_j];
                }
                out[row_i] /= self.diagonal[row_i];
            }
            // Backward substitution
            for (0..self.diagonal.len) |rev_row_i| {
                const row_i = self.diagonal.len - rev_row_i - 1;
                for (0..row_ptrs[row_i + 1] - row_ptrs[row_i]) |rev_ptr_j| {
                    const ptr_j = row_ptrs[row_i + 1] - rev_ptr_j - 1;
                    const col_j = col_indices[ptr_j];
                    if (col_j <= row_i) break;
                    out[row_i] -=
                        data[ptr_j] * out[col_j] / self.diagonal[row_i];
                }
            }
        }
    };
}

test "test_no_preconditioner" {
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
        .none = try .init(test_allocator, csr_matrix),
    };
    defer precon.deinit();

    const vector = [_]dtype{ 1, 2, 3, 4, 5, 6 };
    var out: [vector.len]dtype = undefined;

    precon.apply_inverse(&vector, &out);

    try testing.expect(std.mem.eql(dtype, &vector, &out));
    try testing.expectEqual(0, @sizeOf(NoPreconditioner(dtype)));
}

test "test_jacobi_preconditioner" {
    const arithmetic = @import("matrix/arithmetic.zig");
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
        .jacobi = try .init(test_allocator, csr_matrix),
    };
    defer precon.deinit();

    var csr_inverse_diagonal =
        [_]dtype{ 17, 15, 12, 30, 8, -11, -4, -16, -27, -22 };
    inline for (&csr_inverse_diagonal) |*val| {
        val.* = 1.0 / val.*;
    }

    const vector = [_]dtype{ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 };
    const out_true = [_]dtype{ //
        1.0 / 17.0,  2.0 / 15.0, 3.0 / 12.0,  4.0 / 30.0,  5.0 / 8.0,
        6.0 / -11.0, 7.0 / -4.0, 8.0 / -16.0, 9.0 / -27.0, 10.0 / -22.0,
    };
    var out: [vector.len]dtype = undefined;

    precon.apply_inverse(&vector, &out);

    try testing.expect(std.mem.eql(
        dtype,
        precon.jacobi.inverse_diagonal,
        &csr_inverse_diagonal,
    ));

    try testing.expectApproxEqAbs(
        0,
        try arithmetic.reduce_arrays_relative_error(dtype, &out_true, &out),
        1e-10,
    );
}

test "test_dilu_preconditioner" {
    const arithmetic = @import("matrix/arithmetic.zig");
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
        .dilu = try .init(test_allocator, &csr_matrix),
    };
    defer precon.deinit();

    const csr_diagonal = [_]dtype{ //
        17,  15,          12,   30,  8,
        -11, -16.0 / 3.0, -4.6, -27, -3,
    };
    const vector =
        [_]dtype{ 115, -209, -88, -54, -40, -3, -84, -200, -189, -122 };
    const out_true = [_]dtype{ //
        85.09185642, 36.33154499, -51.90457269, -23.56521093, -64.21078431,
        -16.6290107, 39,          64.1777978,   -11.71887998, -49.90931373,
    };
    var out: [vector.len]dtype = undefined;

    precon.apply_inverse(&vector, &out);

    try testing.expect(std.mem.eql(
        dtype,
        precon.dilu.diagonal,
        &csr_diagonal,
    ));

    try testing.expectApproxEqAbs(
        0,
        try arithmetic.reduce_arrays_relative_error(dtype, &out_true, &out),
        1e-10,
    );
}
