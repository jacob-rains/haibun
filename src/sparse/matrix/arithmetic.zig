const std = @import("std");

const dok = @import("dok/root.zig");

const ArithmeticError = error{DimensionMismatch};

pub fn reduce_array_norm(comptime T: type, array: []const T) T {
    const min_max = std.mem.minMax(T, array);
    const scale = @max(@abs(min_max.@"0"), @abs(min_max.@"1"));
    var total: T = 0;
    for (array) |component| {
        total += @abs(component / scale) * @abs(component / scale);
    }
    return scale * @sqrt(total);
}

pub fn reduce_arrays_relative_error(
    comptime T: type,
    true_array: []const T,
    result_array: []T,
) !T {
    if (true_array.len != result_array.len)
        return ArithmeticError.DimensionMismatch;
    const min_max = std.mem.minMax(T, true_array);
    const scale = @max(@abs(min_max.@"0"), @abs(min_max.@"1"));
    var numerator: T = 0;
    var denominator: T = 0;
    for (0..true_array.len) |i| {
        numerator +=
            @abs((true_array[i] - result_array[i]) / scale) //
            * @abs((true_array[i] - result_array[i]) / scale);
        denominator +=
            @abs(true_array[i] / scale) * @abs(true_array[i] / scale);
    }
    return @sqrt(numerator) / @sqrt(denominator);
}

pub fn sparse_matrix_vector_multiply(
    comptime T: type,
    comptime MatrixType: type,
    comptime transpose: bool,
    matrix: MatrixType,
    in_vector: []const T,
    out_vector: []T,
) !void {
    switch (MatrixType) {
        dok.DOKMatrix(T) => try dok.arithmetic.sparse_matrix_vector_multiply(
            T,
            transpose,
            matrix,
            in_vector,
            out_vector,
        ),
        else => @compileError(
            "sparse_matrix_vector_multiply not implemented for this matrix",
        ),
    }
}
