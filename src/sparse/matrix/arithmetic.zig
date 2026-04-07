const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;

const csr = @import("csrmatrix.zig");
const dok = @import("dokmatrix.zig");

pub const ArithmeticError = error{DimensionMismatch};

// Helper functions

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
