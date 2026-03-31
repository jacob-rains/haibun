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

        /// Returns the number of nonzero elements in the matrix.  This is
        /// easily computable by counting the number of elements in data
        pub fn nonzeros(self: Self) usize {
            return self.data.len;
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
            dok_matrix_transpose_vector_multiply_unsafe(T, matrix, in_vector, out_vector);
        }
    } else {
        if (matrix.cols != in_vector.len or matrix.rows != out_vector.len) {
            return ArithmeticError.DimensionMismatch;
        } else {
            @memset(out_vector, 0);
            dok_matrix_vector_multiply_unsafe(T, matrix, in_vector, out_vector);
        }
    }
}

/// Performs bounds checking and initializes out_vector to 0 before calling
/// unsafe_sparse_matrix_vector_multiply()
pub fn sparse_matrix_vector_multiply_unsafe(
    comptime T: type,
    comptime transpose: bool,
    matrix: CSRMatrix(T),
    in_vector: []const T,
    out_vector: []T,
) void {
    if (comptime transpose) {
        dok_matrix_transpose_vector_multiply_unsafe(T, matrix, in_vector, out_vector);
    } else {
        dok_matrix_vector_multiply_unsafe(T, matrix, in_vector, out_vector);
    }
}

/// Performs sparse matrix-vector multiplication without bounds checking
/// and without initializing data in out_vector.  The result is added to
/// out_vector, which is set to zero by the safe wrapper below
fn dok_matrix_vector_multiply_unsafe(
    comptime T: type,
    matrix: CSRMatrix(T),
    in_vector: []const T,
    out_vector: []T,
) void {
    var matrix_iterator = matrix.iterator();
    while (matrix_iterator.next()) |key_value| {
        out_vector[key_value.key_ptr.row] +=
            key_value.value_ptr.* * in_vector[key_value.key_ptr.col];
    }
}

/// Performs sparse matrix-vector multiplication with the matrix transpose
/// without bounds checking and without initializing data in out_vector.
/// The result is added to out_vector, which is set to zero by the
/// safe wrapper
fn dok_matrix_transpose_vector_multiply_unsafe(
    comptime T: type,
    matrix: CSRMatrix(T),
    in_vector: []const T,
    out_vector: []T,
) void {
    var matrix_iterator = matrix.iterator();
    while (matrix_iterator.next()) |key_value| {
        out_vector[key_value.key_ptr.col] +=
            key_value.value_ptr.* * in_vector[key_value.key_ptr.row];
    }
}

test "test_sparse_matrix_get_set" {
    const dtype = f64;

    var matrix = CSRMatrix(dtype).init(test_allocator, 6, 5);
    defer matrix.deinit();

    // Test set()
    try matrix.set(.{ .row = 0, .col = 0 }, 1);
    try matrix.set(.{ .row = 1, .col = 1 }, 2);
    try matrix.set(.{ .row = 2, .col = 2 }, -1);
    try matrix.set(.{ .row = 3, .col = 3 }, 3);
    try matrix.set(.{ .row = 4, .col = 4 }, 72);
    // Intentionally double-setting value
    try matrix.set(.{ .row = 4, .col = 4 }, 3);
    try matrix.set(.{ .row = 4, .col = 3 }, 9);
    try matrix.set(.{ .row = 5, .col = 4 }, -2);

    // Test getting and setting both succeeded
    try testing.expectEqual(-2, try matrix.get(.{ .row = 5, .col = 4 }));
    // Check nonzeros() function works
    try testing.expectEqual(7, matrix.nonzeros());

    // Check that access errors are thrown for get and set
    try testing.expectError(
        AccessError.OutOfBounds,
        matrix.get(.{ .row = 6, .col = 3 }),
    );
    try testing.expectError(
        AccessError.OutOfBounds,
        matrix.get(.{ .row = 2, .col = 6 }),
    );
    try testing.expectError(
        AccessError.OutOfBounds,
        matrix.set(.{ .row = 6, .col = 3 }, -3.0),
    );
    try testing.expectError(
        AccessError.OutOfBounds,
        matrix.set(.{ .row = 2, .col = 6 }, -3.0),
    );
}

test "test_sparse_matrix_vector_multiply" {
    const dtype = f64;

    var matrix = CSRMatrix(dtype).init(test_allocator, 6, 5);
    defer matrix.deinit();

    try matrix.set(.{ .row = 0, .col = 0 }, 1);
    try matrix.set(.{ .row = 1, .col = 1 }, 2);
    try matrix.set(.{ .row = 2, .col = 2 }, -1);
    try matrix.set(.{ .row = 3, .col = 3 }, 3);
    try matrix.set(.{ .row = 4, .col = 4 }, 3);
    try matrix.set(.{ .row = 4, .col = 3 }, 9);
    try matrix.set(.{ .row = 5, .col = 4 }, -2);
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

    var matrix = CSRMatrix(dtype).init(test_allocator, 6, 5);
    defer matrix.deinit();

    try matrix.set(.{ .row = 0, .col = 0 }, 1);
    try matrix.set(.{ .row = 1, .col = 1 }, 2);
    try matrix.set(.{ .row = 2, .col = 2 }, -1);
    try matrix.set(.{ .row = 3, .col = 3 }, 3);
    try matrix.set(.{ .row = 4, .col = 4 }, 3);
    try matrix.set(.{ .row = 4, .col = 3 }, 9);
    try matrix.set(.{ .row = 5, .col = 4 }, -2);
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
