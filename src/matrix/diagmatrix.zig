//! diagmatrix.zig: Implementation of the diagonal format for sparse matrices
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
const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;
const print = std.debug.print;

const Allocator = std.mem.Allocator;
const AutoArrayHashMap = std.array_hash_map.Auto;

const AccessError = error{OutOfBounds};
const ArithmeticError = error{DimensionMismatch};

const MatvecOptions = @import("matrix.zig").MatvecOptions;

/// Sparse matrix using Dictionary of Keys storage type
pub fn DIAGMatrix(comptime T: type) type {
    return struct {
        components: AutoArrayHashMap(isize, []T),
        rows: usize,
        cols: usize,

        const Self = @This();

        /// Initialize matrix.  Provide allocator, which will be passed to the
        /// self-managed AutoArrayHashMap.  Specify dimensions of matrix with
        /// rows and cols, which is used to regulate the indices allowed to be
        /// stored inside
        pub fn init(rows: usize, cols: usize) Self {
            return Self{
                .components = AutoArrayHashMap(isize, []T).empty,
                .rows = rows,
                .cols = cols,
            };
        }

        /// Deinit underlying data
        pub fn deinit(self: *Self, allocator: Allocator) void {
            for (self.components.values()) |value| {
                allocator.free(value);
            }
            self.components.deinit(allocator);
        }

        /// Compute compression ratio of matrix.  Returns size of self divided
        /// by storage taken by a dense matrix with the same data
        pub fn compression_ratio(self: Self) f64 {
            var self_size: f64 =
                @floatFromInt(@sizeOf(isize) * self.components.count() +
                    2 * @sizeOf(usize));
            for (self.components.keys()) |key| {
                self_size += @floatFromInt(@sizeOf(T) * (self.rows - @abs(key)));
            }
            const dense_size: f64 = @floatFromInt(
                @sizeOf(T) * self.rows * self.cols + 2 * @sizeOf(usize),
            );
            return self_size / dense_size;
        }

        pub fn contains_diag(self: Self, diag: isize) bool {
            return self.components.contains(diag);
        }

        /// Getter function, doesn't check if index is inside matrix bounds.
        /// Returns value at index if it is stored in the matrix, otherwise
        /// the value at that index is 0
        pub fn get_unsafe(self: Self, row: usize, col: usize) T {
            const diag = @as(isize, @intCast(col)) - @as(isize, @intCast(row));
            if (!self.components.contains(diag)) return 0;
            return self.components.get(diag).?[@min(row, col)];
        }

        /// Getter function, checks if index is inside matrix bounds.  If the
        /// index is out of bounds, it returns an OutOfBounds error.
        /// Returns value at index if it is stored in the matrix, otherwise
        /// the value at that index is 0
        pub fn get(self: Self, row: usize, col: usize) AccessError!T {
            if (row < self.rows and col < self.cols)
                return self.get_unsafe(row, col)
            else
                return AccessError.OutOfBounds;
        }

        pub fn set_diag(
            self: *Self,
            allocator: Allocator,
            diag_index: isize,
            diag: []const T,
        ) !void {
            if (@abs(diag_index) >= self.rows or
                diag.len != self.rows - @abs(diag_index))
                return AccessError.OutOfBounds;
            try self.init_diag(allocator, diag_index);
            self.set_diag_unsafe(diag_index, diag);
        }

        pub fn init_diag(
            self: *Self,
            allocator: Allocator,
            diag_index: isize,
        ) !void {
            if (self.components.get(diag_index) == null)
                try self.components.put(
                    allocator,
                    diag_index,
                    try allocator.alloc(T, self.rows - @abs(diag_index)),
                );
        }

        pub fn eql(self: Self, other: DIAGMatrix(T)) bool {
            if (self.components.count() != other.components.count() //
            or self.rows != other.rows or self.cols != other.cols)
                return false;

            var matrix_iterator = self.iterator();
            while (matrix_iterator.next()) |key_val| {
                if (other.components.get(key_val.key_ptr.*)) |diag| {
                    if (!std.mem.eql(T, key_val.value_ptr.*, diag))
                        return false;
                } else {
                    return false;
                }
            }
            return true;
        }

        pub fn set_diag_unsafe(
            self: *Self,
            diag_index: isize,
            diag: []const T,
        ) void {
            @memcpy(self.components.get(diag_index).?, diag);
        }

        pub fn nrows(self: Self) usize {
            return self.rows;
        }

        pub fn ncols(self: Self) usize {
            return self.cols;
        }

        /// Returns an iterator over the key-value pairs in the matrix.
        /// The output of the .next() function is a structure with fields:
        /// .{
        ///     key_ptr: *isize,
        ///     value_ptr: *[]T,
        /// }
        /// which correspond to the inserted elements.
        pub fn iterator(self: *const Self) AutoArrayHashMap(
            isize,
            []T,
        ).Iterator {
            return self.components.iterator();
        }

        pub fn matvec(
            self: Self,
            in_vector: []const T,
            out_vector: []T,
            options: MatvecOptions,
        ) ArithmeticError!void {
            if (options.transpose) {
                if (self.rows != in_vector.len or self.cols != out_vector.len) {
                    return ArithmeticError.DimensionMismatch;
                } else {
                    @memset(out_vector, 0);
                    diag_matrix_transpose_vector_multiply_unsafe(
                        T,
                        self,
                        in_vector,
                        out_vector,
                    );
                }
            } else {
                if (self.cols != in_vector.len or self.rows != out_vector.len) {
                    return ArithmeticError.DimensionMismatch;
                } else {
                    @memset(out_vector, 0);
                    diag_matrix_vector_multiply_unsafe(
                        T,
                        self,
                        in_vector,
                        out_vector,
                    );
                }
            }
        }
    };
}

/// Performs sparse matrix-vector multiplication without bounds checking
/// and without initializing data in out_vector.  The result is added to
/// out_vector, which is set to zero by the safe wrapper below
fn diag_matrix_vector_multiply_unsafe(
    comptime T: type,
    matrix: DIAGMatrix(T),
    in_vector: []const T,
    out_vector: []T,
) void {
    var matrix_iterator = matrix.iterator();
    while (matrix_iterator.next()) |key_value| {
        const diag = key_value.key_ptr.*;
        const data = key_value.value_ptr.*;
        const in_start: usize = @intCast(@max(0, diag));
        const in_stop: usize = @as(
            usize,
            @intCast(@min(0, diag) + @as(isize, @intCast(matrix.nrows()))),
        );
        const out_start: usize = @intCast(-1 * @min(0, diag));
        for (0..(in_stop - in_start)) |i|
            out_vector[out_start + i] += data[i] * in_vector[in_start + i];
    }
}

/// Performs sparse matrix-vector multiplication with the matrix transpose
/// without bounds checking and without initializing data in out_vector.
/// The result is added to out_vector, which is set to zero by the
/// safe wrapper
fn diag_matrix_transpose_vector_multiply_unsafe(
    comptime T: type,
    matrix: DIAGMatrix(T),
    in_vector: []const T,
    out_vector: []T,
) void {
    var matrix_iterator = matrix.iterator();
    while (matrix_iterator.next()) |key_value| {
        // This is the only difference
        const diag = -key_value.key_ptr.*;
        const data = key_value.value_ptr.*;
        const in_start: usize = @intCast(@max(0, diag));
        const in_stop: usize = @as(
            usize,
            @intCast(@min(0, diag) + @as(isize, @intCast(matrix.nrows()))),
        );
        const out_start: usize = @intCast(-1 * @min(0, diag));
        for (0..(in_stop - in_start)) |i|
            out_vector[out_start + i] += data[i] * in_vector[in_start + i];
    }
}

test "test_diag_matrix_eql" {
    const dtype = f64;

    var matrix_1 = DIAGMatrix(dtype).init(5, 5);
    defer matrix_1.deinit(test_allocator);
    var matrix_2 = DIAGMatrix(dtype).init(5, 5);
    defer matrix_2.deinit(test_allocator);
    var matrix_3 = DIAGMatrix(dtype).init(5, 5);
    defer matrix_3.deinit(test_allocator);

    try matrix_1.set_diag(test_allocator, 0, &[_]dtype{ 0, 0, 0, 9, -2 });
    try matrix_1.set_diag(test_allocator, 1, &[_]dtype{ 2, -1, 3, 3 });
    try matrix_2.set_diag(test_allocator, 0, &[_]dtype{ 0, 0, 0, 9, -2 });
    try matrix_2.set_diag(test_allocator, 1, &[_]dtype{ 2, -1, 3, 3 });
    try matrix_3.set_diag(test_allocator, 0, &[_]dtype{ 1, 0, 0, 9, -2 });
    try matrix_3.set_diag(test_allocator, 1, &[_]dtype{ 2, -1, 3, 3 });

    try testing.expect(matrix_1.eql(matrix_1));
    try testing.expect(matrix_1.eql(matrix_2));
    try testing.expect(matrix_2.eql(matrix_1));
    try testing.expect(!matrix_1.eql(matrix_3));
    try testing.expect(!matrix_3.eql(matrix_1));
}

test "test_diag_matrix_get_set" {
    const dtype = f64;

    // [  2        ]
    // [    -14    ]
    // [       3   ]
    // [       9  3]
    // [         -2]

    var matrix = DIAGMatrix(dtype).init(5, 5);
    defer matrix.deinit(test_allocator);

    try matrix.set_diag(test_allocator, 0, &[_]dtype{ 0, 0, 0, 9, -2 });
    try matrix.set_diag(test_allocator, 1, &[_]dtype{ 2, -1, 3, 3 });

    // Test getting and setting both succeeded
    try testing.expectEqual(3, try matrix.get(3, 4));

    // Check that access errors are thrown for get and set
    try testing.expectError(
        AccessError.OutOfBounds,
        matrix.get(5, 3),
    );
    try testing.expectError(
        AccessError.OutOfBounds,
        matrix.get(2, 6),
    );
    try testing.expectError(
        AccessError.OutOfBounds,
        matrix.set_diag(test_allocator, 0, &[_]dtype{ 2, -1, 3, 3 }),
    );

    // Check that csr_matrix is smaller than dense matrix
    try testing.expect(matrix.compression_ratio() < 1);
}

test "test_diag_matrix_vector_multiply" {
    const dtype = f64;

    var matrix = DIAGMatrix(dtype).init(5, 5);
    defer matrix.deinit(test_allocator);

    // [   2        ]
    // [     -1     ]
    // [        3   ]
    // [-3      9  3]
    // [   4      -2]

    try matrix.set_diag(test_allocator, 0, &[_]dtype{ 0, 0, 0, 9, -2 });
    try matrix.set_diag(test_allocator, 1, &[_]dtype{ 2, -1, 3, 3 });
    try matrix.set_diag(test_allocator, -3, &[_]dtype{ -3, 4 });

    const x = [_]dtype{ 1, -1, 5, -2, 3 };
    var y: [5]dtype = undefined;
    const y_true = [_]dtype{ -2, -5, -6, -12, -10 };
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

test "test_diag_matrix_transpose_vector_multiply" {
    const dtype = f64;

    var matrix = DIAGMatrix(dtype).init(5, 5);
    defer matrix.deinit(test_allocator);

    // [   2        ]
    // [     -1     ]
    // [        3   ]
    // [-3      9  3]
    // [   4      -2]

    try matrix.set_diag(test_allocator, 0, &[_]dtype{ 0, 0, 0, 9, -2 });
    try matrix.set_diag(test_allocator, 1, &[_]dtype{ 2, -1, 3, 3 });
    try matrix.set_diag(test_allocator, -3, &[_]dtype{ -3, 4 });

    const x = [_]dtype{ -1, 5, -2, 3, 4 };
    var y: [5]dtype = undefined;
    const y_true = [_]dtype{ -9, 14, -5, 21, 1 };
    try matrix.matvec(&x, &y, .{ .transpose = true });

    // Check the result is correct
    try testing.expect(std.mem.eql(dtype, &y, &y_true));

    // Check the multiplication function throws errors correctly
    const x_too_small = [_]dtype{ 1, -1, 5, -2 };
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
