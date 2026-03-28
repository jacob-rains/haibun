const std = @import("std");

const Allocator = std.mem.Allocator;

const dok = @import("dokmatrix.zig");
const DOKMatrix = dok.DOKMatrix;
const DOKIndex = dok.DOKIndex;

/// Performs sparse matrix-vector multiplication without bounds checking
/// and without initializing data in out_vector.  The result is added to
/// out_vector, which is set to zero by the safe wrapper below
pub fn sparse_matrix_vector_multiply_unsafe(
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

/// Performs bounds checking and initializes out_vector to 0 before calling
/// unsafe_sparse_matrix_vector_multiply()
pub fn sparse_matrix_vector_multiply(
    comptime T: type,
    matrix: DOKMatrix(T),
    in_vector: []const T,
    out_vector: []T,
) SparseArithmeticError!void {
    if (matrix.cols != in_vector.len or matrix.rows != out_vector.len) {
        return SparseArithmeticError.DimensionMismatch;
    } else {
        @memset(out_vector, 0);
        sparse_matrix_vector_multiply_unsafe(T, matrix, in_vector, out_vector);
    }
}

/// Performs sparse matrix-vector multiplication with the matrix transpose
/// without bounds checking and without initializing data in out_vector.
/// The result is added to out_vector, which is set to zero by the
/// safe wrapper
pub fn sparse_matrix_transpose_vector_multiply_unsafe(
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

/// Performs bounds checking and initializes out_vector to 0 before calling
/// unsafe_sparse_matrix_transpose_vector_multiply()
pub fn sparse_matrix_transpose_vector_multiply(
    comptime T: type,
    matrix: DOKMatrix(T),
    in_vector: []const T,
    out_vector: []T,
) SparseArithmeticError!void {
    if (matrix.cols != out_vector.len or matrix.rows != in_vector.len) {
        return SparseArithmeticError.DimensionMismatch;
    } else {
        @memset(out_vector, 0);
        sparse_matrix_transpose_vector_multiply_unsafe(
            T,
            matrix,
            in_vector,
            out_vector,
        );
    }
}
