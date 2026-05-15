//! matrix.zig: Defines sparse matrix interfaces so algorithms that don't
//! care about a particular sparse implementation can operate on multiple different
//! types of matrices.
//!
//! Copyright (C) 2026  Jacob Rains
//!
//! This program is free software: you can redistribute it and/or modify
//! it under the terms of the GNU Affero General Public License as published
//! by the Free Software Foundation, either version 3 of the License, or
//! (at your option) any later version.
//!
//! This program is distributed in the hope that it will be useful,
//! but WITHOUT ANY WARRANTY; without even the implied warranty of
//! MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//! GNU Affero General Public License for more details.
//!
//! You should have received a copy of the GNU Affero General Public License
//! along with this program.  If not, see <https://www.gnu.org/licenses/>.
pub const std = @import("std");
pub const testing = std.testing;
pub const test_allocator = testing.allocator;

const Allocator = std.mem.Allocator;

pub const csr = @import("csrmatrix.zig");
pub const diag = @import("diagmatrix.zig");
pub const dok = @import("dokmatrix.zig");

pub const convert = @import("convert.zig");

test {
    _ = convert;
    _ = csr;
    _ = diag;
    _ = dok;
}

pub const DOKMatrix = dok.DOKMatrix;
pub const DIAGMatrix = diag.DIAGMatrix;
pub const CSRMatrix = csr.CSRMatrix;

pub const AccessError = error{OutOfBounds};
pub const ArithmeticError = error{DimensionMismatch};

/// Grouped asyncio and thread_group_ptr together
/// since they are required together.
pub const AsyncContext = struct {
    asyncio: std.Io,
    thread_group_ptr: *std.Io.Group,
};

pub const MatvecOptions = struct {
    transpose: bool = false,
    async_context: ?AsyncContext = null,
};

pub fn SparseMatrix(comptime T: type) type {
    return union(enum) {
        dok: DOKMatrix(T),
        csr: CSRMatrix(T),
        diag: DIAGMatrix(T),

        const Self = @This();

        pub fn matvec(
            self: Self,
            vector: []const T,
            out: []T,
            options: MatvecOptions,
        ) !void {
            switch (self) {
                inline else => |matrix| try matrix.matvec(
                    vector,
                    out,
                    options,
                ),
            }
        }

        pub fn deinit(self: *Self, allocator: Allocator) void {
            switch (self.*) {
                inline else => |*matrix| matrix.deinit(allocator),
            }
        }

        pub fn compression_ratio(self: Self) f64 {
            switch (self) {
                inline else => |matrix| return matrix.compression_ratio(),
            }
        }

        pub fn nrows(self: Self) usize {
            switch (self) {
                inline else => |matrix| return matrix.nrows(),
            }
        }

        pub fn ncols(self: Self) usize {
            switch (self) {
                inline else => |matrix| return matrix.ncols(),
            }
        }
    };
}

test "test_dok_matrix_vector_multiply" {
    const dtype = f64;

    var matrix = dok.DOKMatrix(dtype).init(6, 5);
    defer matrix.deinit(test_allocator);

    // [1          ]
    // [  2        ]
    // [    -1     ]
    // [       3   ]
    // [       9  3]
    // [         -2]

    try matrix.set(test_allocator, .{ .row = 0, .col = 0 }, 1);
    try matrix.set(test_allocator, .{ .row = 1, .col = 1 }, 2);
    try matrix.set(test_allocator, .{ .row = 2, .col = 2 }, -1);
    try matrix.set(test_allocator, .{ .row = 3, .col = 3 }, 3);
    try matrix.set(test_allocator, .{ .row = 4, .col = 4 }, 3);
    try matrix.set(test_allocator, .{ .row = 4, .col = 3 }, 9);
    try matrix.set(test_allocator, .{ .row = 5, .col = 4 }, -2);
    const x = [_]dtype{ 1, -1, 5, -2, 3 };
    var y: [6]dtype = undefined;
    const y_true = [_]dtype{ 1, -2, -5, -6, -9, -6 };
    try matrix.matvec(&x, &y, .{});

    // Check the result is correct
    try testing.expect(std.mem.eql(dtype, &y, &y_true));

    // Check the multiplication function throws errors correctly
    const x_too_big = [_]dtype{ 1, -1, 5, -2, 3, 5 };
    var y_too_small: [2]dtype = undefined;
    try testing.expectError(
        ArithmeticError.DimensionMismatch,
        matrix.matvec(&x_too_big, &y, .{}),
    );
    try testing.expectError(
        ArithmeticError.DimensionMismatch,
        matrix.matvec(&x, &y_too_small, .{}),
    );
}

test "test_dok_matrix_transpose_vector_multiply" {
    const dtype = f64;

    var matrix = dok.DOKMatrix(dtype).init(6, 5);
    defer matrix.deinit(test_allocator);

    // [1          ]
    // [  2        ]
    // [    -1     ]
    // [       3   ]
    // [       9  3]
    // [         -2]

    try matrix.set(test_allocator, .{ .row = 0, .col = 0 }, 1);
    try matrix.set(test_allocator, .{ .row = 1, .col = 1 }, 2);
    try matrix.set(test_allocator, .{ .row = 2, .col = 2 }, -1);
    try matrix.set(test_allocator, .{ .row = 3, .col = 3 }, 3);
    try matrix.set(test_allocator, .{ .row = 4, .col = 4 }, 3);
    try matrix.set(test_allocator, .{ .row = 4, .col = 3 }, 9);
    try matrix.set(test_allocator, .{ .row = 5, .col = 4 }, -2);
    const x = [_]dtype{ 1, -1, 5, -2, 3, 4 };
    var y: [5]dtype = undefined;
    const y_true = [_]dtype{ 1, -2, -5, 21, 1 };
    try matrix.matvec(&x, &y, .{ .transpose = true });

    // Check the result is correct
    try testing.expect(std.mem.eql(dtype, &y, &y_true));

    // Check the multiplication function throws errors correctly
    const x_too_small = [_]dtype{ 1, -1, 5, -2, 3 };
    var y_too_big: [7]dtype = undefined;
    try testing.expectError(
        ArithmeticError.DimensionMismatch,
        matrix.matvec(&x_too_small, &y, .{ .transpose = true }),
    );
    try testing.expectError(
        ArithmeticError.DimensionMismatch,
        matrix.matvec(&x, &y_too_big, .{ .transpose = true }),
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
    try matrix.matvec(&x, &y, .{});

    // Check the result is correct
    try testing.expect(std.mem.eql(dtype, &y, &y_true));

    // Check the multiplication function throws errors correctly
    const x_too_big = [_]dtype{ 1, -1, 5, -2, 3, 5 };
    var y_too_small: [2]dtype = undefined;
    try testing.expectError(
        ArithmeticError.DimensionMismatch,
        matrix.matvec(&x_too_big, &y, .{}),
    );
    try testing.expectError(
        ArithmeticError.DimensionMismatch,
        matrix.matvec(&x, &y_too_small, .{}),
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
    try matrix.matvec(&x, &y, .{ .transpose = true });

    // Check the result is correct
    try testing.expect(std.mem.eql(dtype, &y, &y_true));

    // Check the multiplication function throws errors correctly
    const x_too_small = [_]dtype{ 1, -1, 5, -2, 3 };
    var y_too_big: [7]dtype = undefined;
    try testing.expectError(
        ArithmeticError.DimensionMismatch,
        matrix.matvec(&x_too_small, &y, .{ .transpose = true }),
    );
    try testing.expectError(
        ArithmeticError.DimensionMismatch,
        matrix.matvec(&x, &y_too_big, .{ .transpose = true }),
    );
}
