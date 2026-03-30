const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;

const Allocator = std.mem.Allocator;

const dok = @import("matrix.zig");
const DOKMatrix = dok.DOKMatrix;
const DOKIndex = dok.DOKIndex;

const ArithmeticError = error{DimensionMismatch};

/// Performs bounds checking and initializes out_vector to 0 before calling
/// unsafe_sparse_matrix_vector_multiply()
pub fn sparse_matrix_vector_multiply(
    comptime T: type,
    comptime transpose: bool,
    matrix: DOKMatrix(T),
    in_vector: []const T,
    out_vector: []T,
) ArithmeticError!void {
    if (comptime transpose) {
        if (matrix.rows != in_vector.len or matrix.cols != out_vector.len) {
            return ArithmeticError.DimensionMismatch;
        } else {
            @memset(out_vector, 0);
            _sparse_matrix_transpose_vector_multiply_unsafe(T, matrix, in_vector, out_vector);
        }
    } else {
        if (matrix.cols != in_vector.len or matrix.rows != out_vector.len) {
            return ArithmeticError.DimensionMismatch;
        } else {
            @memset(out_vector, 0);
            _sparse_matrix_vector_multiply_unsafe(T, matrix, in_vector, out_vector);
        }
    }
}

/// Performs bounds checking and initializes out_vector to 0 before calling
/// unsafe_sparse_matrix_vector_multiply()
pub fn sparse_matrix_vector_multiply_unsafe(
    comptime T: type,
    comptime transpose: bool,
    matrix: DOKMatrix(T),
    in_vector: []const T,
    out_vector: []T,
) void {
    if (comptime transpose) {
        _sparse_matrix_transpose_vector_multiply_unsafe(T, matrix, in_vector, out_vector);
    } else {
        _sparse_matrix_vector_multiply_unsafe(T, matrix, in_vector, out_vector);
    }
}

/// Performs sparse matrix-vector multiplication without bounds checking
/// and without initializing data in out_vector.  The result is added to
/// out_vector, which is set to zero by the safe wrapper below
fn _sparse_matrix_vector_multiply_unsafe(
    comptime T: type,
    matrix: DOKMatrix(T),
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
fn _sparse_matrix_transpose_vector_multiply_unsafe(
    comptime T: type,
    matrix: DOKMatrix(T),
    in_vector: []const T,
    out_vector: []T,
) void {
    var matrix_iterator = matrix.iterator();
    while (matrix_iterator.next()) |key_value| {
        out_vector[key_value.key_ptr.col] +=
            key_value.value_ptr.* * in_vector[key_value.key_ptr.row];
    }
}

test "test_sparse_matrix_vector_multiply" {
    const dtype = f64;

    var matrix = DOKMatrix(dtype).init(test_allocator, 6, 5);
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

    var matrix = DOKMatrix(dtype).init(test_allocator, 6, 5);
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
