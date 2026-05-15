//! dokmatrix.zig: Implementation of the Dictionary of Keys format for sparse
//! matrices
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

pub const DOKIndex = struct {
    row: usize,
    col: usize,
};

const AccessError = error{OutOfBounds};
const ArithmeticError = error{DimensionMismatch};

const MatvecOptions = @import("matrix.zig").MatvecOptions;

/// Sparse matrix using Dictionary of Keys storage type
pub fn DOKMatrix(comptime T: type) type {
    return struct {
        components: AutoArrayHashMap(DOKIndex, T),
        rows: usize,
        cols: usize,
        sorted: bool,

        const Self = @This();

        /// Initialize matrix.  Provive allocator, which will be passed to the
        /// self-managed AutoArrayHashMap.  Specify dimensions of matrix with
        /// rows and cols, which is used to regulate the indices allowed to be
        /// stored inside
        pub fn init(rows: usize, cols: usize) Self {
            return Self{
                .components = AutoArrayHashMap(DOKIndex, T).empty,
                .rows = rows,
                .cols = cols,
                .sorted = false,
            };
        }

        /// Deinit underlying data
        pub fn deinit(self: *Self, allocator: Allocator) void {
            self.components.deinit(allocator);
        }

        /// Compute compression ratio of matrix.  Returns size of self divided
        /// by storage taken by a dense matrix with the same data
        pub fn compression_ratio(self: Self) f64 {
            const self_size: f64 = @floatFromInt(
                (@sizeOf(T) + @sizeOf(DOKIndex)) * self.nonzeros() +
                    2 * @sizeOf(usize),
            );
            const dense_size: f64 = @floatFromInt(
                @sizeOf(T) * self.rows * self.cols + 2 * @sizeOf(usize),
            );
            return self_size / dense_size;
        }

        /// Getter function, doesn't check if index is inside matrix bounds.
        /// Returns value at index if it is stored in the matrix, otherwise
        /// the value at that index is 0
        pub fn get_unsafe(self: Self, index: DOKIndex) T {
            return self.components.get(index) orelse 0;
        }

        /// Setter function, doesn't check if index is inside matrix bounds.
        /// Sets the value at the specified index to the specified value.
        /// Clobbers existing data.
        pub fn set_unsafe(
            self: *Self,
            allocator: Allocator,
            index: DOKIndex,
            value: T,
        ) !void {
            self.sorted = false;
            try self.components.put(allocator, index, value);
        }

        /// Getter function, checks if index is inside matrix bounds.  If the
        /// index is out of bounds, it returns an OutOfBounds error.
        /// Returns value at index if it is stored in the matrix, otherwise
        /// the value at that index is 0
        pub fn get(self: Self, index: DOKIndex) AccessError!T {
            if (index.row < self.rows and index.col < self.cols)
                return self.get_unsafe(index)
            else
                return AccessError.OutOfBounds;
        }

        /// Setter function, checks if index is inside matrix bounds. If the
        /// index is out of bounds, it returns an OutOfBounds error.
        /// Sets the value at the specified index to the specified value.
        /// Clobbers existing data.
        pub fn set(
            self: *Self,
            allocator: Allocator,
            index: DOKIndex,
            value: T,
        ) !void {
            if (index.row < self.rows and index.col < self.cols)
                try self.set_unsafe(allocator, index, value)
            else
                return AccessError.OutOfBounds;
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
        ///     key_ptr: *Index,
        ///     value_ptr: *T,
        /// }
        /// which correspond to the inserted elements.
        pub fn iterator(self: *const Self) AutoArrayHashMap(
            DOKIndex,
            T,
        ).Iterator {
            return self.components.iterator();
        }

        pub fn eql(self: *const Self, other: DOKMatrix(T)) bool {
            if (self.nonzeros() != other.nonzeros() //
            or self.rows != other.rows or self.cols != other.cols)
                return false;

            var matrix_iterator = self.iterator();
            while (matrix_iterator.next()) |key_val| {
                if (key_val.value_ptr.* != other.get_unsafe(key_val.key_ptr.*))
                    return false;
            }
            return true;
        }

        /// Returns the number of nonzero elements in the matrix.  This is
        /// easily computable by counting the number of elements in the hashmap
        pub fn nonzeros(self: Self) usize {
            return self.components.count();
        }

        pub fn sort(self: *Self) void {
            if (!self.sorted) {
                const SortContext = struct {
                    keys: []DOKIndex,
                    cols: usize,

                    pub fn lessThan(
                        ctx: @This(),
                        a_index: usize,
                        b_index: usize,
                    ) bool {
                        const a_data = ctx.keys[a_index];
                        const b_data = ctx.keys[b_index];
                        return a_data.row * ctx.cols + a_data.col < //
                            b_data.row * ctx.cols + b_data.col;
                    }
                };
                self.components.sort(SortContext{
                    .keys = self.components.keys(),
                    .cols = self.cols,
                });
                self.sorted = true;
            }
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
                    dok_matrix_transpose_vector_multiply_unsafe(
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
                    dok_matrix_vector_multiply_unsafe(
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
fn dok_matrix_vector_multiply_unsafe(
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
fn dok_matrix_transpose_vector_multiply_unsafe(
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

test "test_dok_matrix_get_set" {
    const dtype = f64;

    // [1          ]
    // [  2        ]
    // [    -1     ]
    // [       3   ]
    // [       9  3]
    // [         -2]

    var matrix = DOKMatrix(dtype).init(6, 5);
    defer matrix.deinit(test_allocator);

    // Test set()
    try matrix.set(test_allocator, .{ .row = 0, .col = 0 }, 1);
    try matrix.set(test_allocator, .{ .row = 1, .col = 1 }, 2);
    try matrix.set(test_allocator, .{ .row = 2, .col = 2 }, -1);
    try matrix.set(test_allocator, .{ .row = 3, .col = 3 }, 3);
    try matrix.set(test_allocator, .{ .row = 4, .col = 4 }, 72);
    // Intentionally double-setting value
    try matrix.set(test_allocator, .{ .row = 4, .col = 4 }, 3);
    try matrix.set(test_allocator, .{ .row = 4, .col = 3 }, 9);
    try matrix.set(test_allocator, .{ .row = 5, .col = 4 }, -2);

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
        matrix.set(test_allocator, .{ .row = 6, .col = 3 }, -3.0),
    );
    try testing.expectError(
        AccessError.OutOfBounds,
        matrix.set(test_allocator, .{ .row = 2, .col = 6 }, -3.0),
    );

    // Check that csr_matrix is smaller than dense matrix
    try testing.expect(matrix.compression_ratio() < 1);
}

test "test_dok_matrix_sort" {
    const dtype = f64;

    // [1          ]
    // [  2        ]
    // [    -1     ]
    // [       3   ]
    // [       9  3]
    // [         -2]

    var matrix = DOKMatrix(dtype).init(6, 5);
    defer matrix.deinit(test_allocator);

    // Test set()
    try matrix.set(test_allocator, .{ .row = 5, .col = 4 }, -2);
    try matrix.set(test_allocator, .{ .row = 0, .col = 0 }, 1);
    try matrix.set(test_allocator, .{ .row = 2, .col = 2 }, -1);
    try matrix.set(test_allocator, .{ .row = 4, .col = 4 }, 3);
    try matrix.set(test_allocator, .{ .row = 3, .col = 3 }, 3);
    try matrix.set(test_allocator, .{ .row = 4, .col = 3 }, 9);
    try matrix.set(test_allocator, .{ .row = 1, .col = 1 }, 2);

    try testing.expect(!matrix.sorted);
    try testing.expect(
        std.mem.eql(
            dtype,
            matrix.components.values(),
            &[_]dtype{ -2, 1, -1, 3, 3, 9, 2 },
        ),
    );

    matrix.sort();
    try testing.expect(matrix.sorted);

    try testing.expect(
        std.mem.eql(
            dtype,
            matrix.components.values(),
            &[_]dtype{ 1, 2, -1, 3, 9, 3, -2 },
        ),
    );
}

test "test_dok_matrix_eql" {
    const dtype = f64;

    // [1          ]
    // [  2        ]
    // [    -1     ]
    // [       3   ]
    // [       9  3]
    // [         -2]

    var matrix_1 = DOKMatrix(dtype).init(6, 5);
    defer matrix_1.deinit(test_allocator);
    var matrix_2 = DOKMatrix(dtype).init(6, 5);
    defer matrix_2.deinit(test_allocator);

    // Test set()
    try matrix_1.set(test_allocator, .{ .row = 0, .col = 0 }, 1);
    try matrix_1.set(test_allocator, .{ .row = 1, .col = 1 }, 2);
    try matrix_1.set(test_allocator, .{ .row = 2, .col = 2 }, -1);
    try matrix_1.set(test_allocator, .{ .row = 3, .col = 3 }, 3);
    try matrix_1.set(test_allocator, .{ .row = 4, .col = 4 }, 3);
    try matrix_1.set(test_allocator, .{ .row = 4, .col = 3 }, 9);
    try matrix_1.set(test_allocator, .{ .row = 5, .col = 4 }, -2);

    try matrix_2.set(test_allocator, .{ .row = 0, .col = 0 }, 1);
    try matrix_2.set(test_allocator, .{ .row = 1, .col = 1 }, 2);
    try matrix_2.set(test_allocator, .{ .row = 2, .col = 2 }, -1);
    try matrix_2.set(test_allocator, .{ .row = 3, .col = 3 }, 3);
    try matrix_2.set(test_allocator, .{ .row = 4, .col = 4 }, 3);
    try matrix_2.set(test_allocator, .{ .row = 4, .col = 3 }, 9);
    try matrix_2.set(test_allocator, .{ .row = 5, .col = 4 }, -2);

    try testing.expect(matrix_1.eql(matrix_2));

    try matrix_2.set(test_allocator, .{ .row = 4, .col = 3 }, 10);

    try testing.expect(!matrix_1.eql(matrix_2));
}

test "test_dok_matrix_vector_multiply" {
    const dtype = f64;

    var matrix = DOKMatrix(dtype).init(6, 5);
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

    var matrix = DOKMatrix(dtype).init(6, 5);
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
