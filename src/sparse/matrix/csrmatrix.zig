const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;

const Allocator = std.mem.Allocator;
const AutoArrayHashMap = std.AutoArrayHashMap;

const AccessError = error{OutOfBounds};
const ArithmeticError = error{DimensionMismatch};

/// Sparse matrix using Compressed Sparse Row storage scheme
pub fn CSRMatrix(comptime T: type) type {
    return struct {
        data: []T,
        col_indices: []usize,
        row_ptrs: []usize,
        rows: usize,
        cols: usize,

        const Self = @This();

        /// Initialize matrix.  Provive allocator, which will be passed to the
        /// self-managed AutoArrayHashMap.  Specify dimensions of matrix with
        /// rows and cols, which is used to regulate the indices allowed to be
        /// stored inside
        pub fn init(
            allocator: Allocator,
            rows: usize,
            cols: usize,
            nnz: usize,
        ) !Self {
            return Self{
                .data = try allocator.alloc(T, nnz),
                .col_indices = try allocator.alloc(usize, nnz),
                .row_ptrs = try allocator.alloc(usize, rows + 1),
                .rows = rows,
                .cols = cols,
            };
        }

        /// Deinit underlying data
        pub fn deinit(self: *Self, allocator: Allocator) void {
            allocator.free(self.data);
            allocator.free(self.col_indices);
            allocator.free(self.row_ptrs);
        }

        pub fn set_data(self: *Self, data: []const T) void {
            @memcpy(self.data, data);
        }

        pub fn set_col_indices(self: *Self, col_indices: []const usize) void {
            @memcpy(self.col_indices, col_indices);
        }

        pub fn set_row_ptrs(self: *Self, row_ptrs: []const usize) void {
            @memcpy(self.row_ptrs, row_ptrs);
        }

        /// Returns the number of nonzero elements in the matrix.  This is
        /// easily computable by counting the number of elements in data
        pub fn nonzeros(self: Self) usize {
            return self.data.len;
        }

        pub fn eql(self: Self, other: CSRMatrix(T)) bool {
            return self.rows == other.rows and self.cols == other.cols and //
                std.mem.eql(T, self.data, other.data) and //
                std.mem.eql(usize, self.col_indices, other.col_indices) and //
                std.mem.eql(usize, self.row_ptrs, other.row_ptrs);
        }
    };
}

/// Performs bounds checking and initializes out_vector to 0 before calling
/// unsafe_sparse_matrix_vector_multiply()
pub fn sparse_matrix_vector_multiply(
    comptime T: type,
    comptime transpose: bool,
    matrix: CSRMatrix(T),
    in_vector: []const T,
    out_vector: []T,
) ArithmeticError!void {
    if (comptime transpose) {
        if (matrix.rows != in_vector.len or matrix.cols != out_vector.len) {
            return ArithmeticError.DimensionMismatch;
        } else {
            @memset(out_vector, 0);
            csr_matrix_transpose_vector_multiply_unsafe(
                T,
                matrix,
                in_vector,
                out_vector,
            );
        }
    } else {
        if (matrix.cols != in_vector.len or matrix.rows != out_vector.len) {
            return ArithmeticError.DimensionMismatch;
        } else {
            @memset(out_vector, 0);
            csr_matrix_vector_multiply_unsafe(T, matrix, in_vector, out_vector);
        }
    }
}

/// Performs bounds checking before calling
/// unsafe_sparse_matrix_vector_multiply()
pub fn sparse_matrix_vector_multiply_unsafe(
    comptime T: type,
    comptime transpose: bool,
    matrix: CSRMatrix(T),
    in_vector: []const T,
    out_vector: []T,
) void {
    if (comptime transpose) {
        csr_matrix_transpose_vector_multiply_unsafe(
            T,
            matrix,
            in_vector,
            out_vector,
        );
    } else {
        csr_matrix_vector_multiply_unsafe(T, matrix, in_vector, out_vector);
    }
}

/// Performs sparse matrix-vector multiplication without bounds checking
/// and without initializing data in out_vector.  The result is stored in
/// out_vector, which is set to zero by the safe wrapper
fn csr_matrix_vector_multiply_unsafe(
    comptime T: type,
    matrix: CSRMatrix(T),
    in_vector: []const T,
    out_vector: []T,
) void {
    for (0..matrix.rows) |row_i| {
        var row_total: T = 0;
        for (matrix.row_ptrs[row_i]..matrix.row_ptrs[row_i + 1]) |col_j| {
            row_total +=
                matrix.data[col_j] * in_vector[matrix.col_indices[col_j]];
        }
        out_vector[row_i] = row_total;
    }
}

/// Performs sparse matrix-vector multiplication with the matrix transpose
/// without bounds checking and without initializing data in out_vector.
/// The result is added to out_vector, which is set to zero by the
/// safe wrapper
fn csr_matrix_transpose_vector_multiply_unsafe(
    comptime T: type,
    matrix: CSRMatrix(T),
    in_vector: []const T,
    out_vector: []T,
) void {
    for (0..matrix.rows) |row_i| {
        for (matrix.row_ptrs[row_i]..matrix.row_ptrs[row_i + 1]) |col_j| {
            out_vector[matrix.col_indices[col_j]] +=
                matrix.data[col_j] * in_vector[row_i];
        }
    }
}

test "test_csr_matrix_eql" {
    const dtype = f64;

    // [1          ]
    // [  2        ]
    // [    -1     ]
    // [       3   ]
    // [       9  3]
    // [         -2]

    const data = [_]dtype{ 1, 2, -1, 3, 9, 3, -2 };
    const col_indices = [_]usize{ 0, 1, 2, 3, 3, 4, 4 };
    const row_ptrs = [_]usize{ 0, 1, 2, 3, 4, 6, 7 };

    var matrix_1 = try CSRMatrix(dtype).init(test_allocator, 6, 5, data.len);
    defer matrix_1.deinit(test_allocator);
    var matrix_2 = try CSRMatrix(dtype).init(test_allocator, 6, 5, data.len);
    defer matrix_2.deinit(test_allocator);

    matrix_1.set_data(&data);
    matrix_1.set_col_indices(&col_indices);
    matrix_1.set_row_ptrs(&row_ptrs);

    matrix_2.set_data(&data);
    matrix_2.set_col_indices(&col_indices);
    matrix_2.set_row_ptrs(&row_ptrs);

    try testing.expect(matrix_1.eql(matrix_2));
}

test "test_sparse_matrix_vector_multiply" {
    const dtype = f64;

    // [1          ]
    // [  2        ]
    // [    -1     ]
    // [       3   ]
    // [       9  3]
    // [         -2]

    const data = [_]dtype{ 1, 2, -1, 3, 9, 3, -2 };
    const col_indices = [_]usize{ 0, 1, 2, 3, 3, 4, 4 };
    const row_ptrs = [_]usize{ 0, 1, 2, 3, 4, 6, 7 };

    var matrix = try CSRMatrix(dtype).init(test_allocator, 6, 5, data.len);
    defer matrix.deinit(test_allocator);

    matrix.set_data(&data);
    matrix.set_col_indices(&col_indices);
    matrix.set_row_ptrs(&row_ptrs);

    const x = [_]dtype{ 1, -1, 5, -2, 3 };
    var y: [6]dtype = undefined;
    const y_true = [_]dtype{ 1, -2, -5, -6, -9, -6 };
    try sparse_matrix_vector_multiply(dtype, false, matrix, &x, &y);

    // Check the result is correct
    try testing.expect(std.mem.eql(dtype, &y, &y_true));

    // Check the multiplication function throws errors correctly
    const x_too_big = [_]dtype{ 1, -1, 5, -2, 3, 5 };
    var y_too_small: [2]dtype = undefined;
    try testing.expectError(
        ArithmeticError.DimensionMismatch,
        sparse_matrix_vector_multiply(dtype, false, matrix, &x_too_big, &y),
    );
    try testing.expectError(
        ArithmeticError.DimensionMismatch,
        sparse_matrix_vector_multiply(dtype, false, matrix, &x, &y_too_small),
    );
}

test "test_sparse_matrix_transpose_vector_multiply" {
    const dtype = f64;

    // [1          ]
    // [  2        ]
    // [    -1     ]
    // [       3   ]
    // [       9  3]
    // [         -2]

    const data = [_]dtype{ 1, 2, -1, 3, 9, 3, -2 };
    const col_indices = [_]usize{ 0, 1, 2, 3, 3, 4, 4 };
    const row_ptrs = [_]usize{ 0, 1, 2, 3, 4, 6, 7 };

    var matrix = try CSRMatrix(dtype).init(test_allocator, 6, 5, data.len);
    defer matrix.deinit(test_allocator);

    matrix.set_data(&data);
    matrix.set_col_indices(&col_indices);
    matrix.set_row_ptrs(&row_ptrs);

    const x = [_]dtype{ 1, -1, 5, -2, 3, 4 };
    var y: [5]dtype = undefined;
    const y_true = [_]dtype{ 1, -2, -5, 21, 1 };
    try sparse_matrix_vector_multiply(dtype, true, matrix, &x, &y);

    // Check the result is correct
    try testing.expect(std.mem.eql(dtype, &y, &y_true));

    // Check the multiplication function throws errors correctly
    const x_too_small = [_]dtype{ 1, -1, 5, -2, 3 };
    var y_too_big: [7]dtype = undefined;
    try testing.expectError(
        ArithmeticError.DimensionMismatch,
        sparse_matrix_vector_multiply(dtype, true, matrix, &x_too_small, &y),
    );
    try testing.expectError(
        ArithmeticError.DimensionMismatch,
        sparse_matrix_vector_multiply(dtype, true, matrix, &x, &y_too_big),
    );
}
