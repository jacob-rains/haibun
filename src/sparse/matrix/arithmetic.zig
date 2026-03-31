const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;

const csr = @import("csrmatrix.zig");
const dok = @import("dokmatrix.zig");

pub const ArithmeticError = error{DimensionMismatch};

pub fn sparse_matrix_vector_multiply(
    comptime T: type,
    comptime transpose: bool,
    matrix: anytype,
    in_vector: []const T,
    out_vector: []T,
) !void {
    switch (comptime @TypeOf(matrix)) {
        csr.CSRMatrix(T) => try csr.sparse_matrix_vector_multiply(
            T,
            transpose,
            matrix,
            in_vector,
            out_vector,
        ),
        dok.DOKMatrix(T) => try dok.sparse_matrix_vector_multiply(
            T,
            transpose,
            matrix,
            in_vector,
            out_vector,
        ),
        else => @compileError(
            "sparse_matrix_vector_multiply not implemented for this matrix type",
        ),
    }
}

pub fn sparse_matrix_vector_multiply_unsafe(
    comptime T: type,
    comptime transpose: bool,
    matrix: anytype,
    in_vector: []const T,
    out_vector: []T,
) void {
    switch (comptime @TypeOf(matrix)) {
        csr.CSRMatrix(T) => csr.sparse_matrix_vector_multiply_unsafe(
            T,
            transpose,
            matrix,
            in_vector,
            out_vector,
        ),
        dok.DOKMatrix(T) => dok.sparse_matrix_vector_multiply_unsafe(
            T,
            transpose,
            matrix,
            in_vector,
            out_vector,
        ),
        else => @compileError(
            "sparse_matrix_vector_multiply_unsafe not implemented for this matrix type",
        ),
    }
}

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

test "test_dok_matrix_vector_multiply" {
    const dtype = f64;

    var matrix = dok.DOKMatrix(dtype).init(test_allocator, 6, 5);
    defer matrix.deinit();

    // [1          ]
    // [  2        ]
    // [    -1     ]
    // [       3   ]
    // [       9  3]
    // [         -2]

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
    sparse_matrix_vector_multiply_unsafe(dtype, false, matrix, &x, &y);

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

test "test_dok_matrix_transpose_vector_multiply" {
    const dtype = f64;

    var matrix = dok.DOKMatrix(dtype).init(test_allocator, 6, 5);
    defer matrix.deinit();

    // [1          ]
    // [  2        ]
    // [    -1     ]
    // [       3   ]
    // [       9  3]
    // [         -2]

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
    sparse_matrix_vector_multiply_unsafe(dtype, true, matrix, &x, &y);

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

test "test_csr_matrix_vector_multiply" {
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

    var matrix = try csr.CSRMatrix(dtype).init(test_allocator, 6, 5, data.len);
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

test "test_csr_matrix_transpose_vector_multiply" {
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

    var matrix = try csr.CSRMatrix(dtype).init(test_allocator, 6, 5, data.len);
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
