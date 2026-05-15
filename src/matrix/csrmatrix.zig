//! csrmatrix.zig: Implementation of the Compressed Sparse Row format for
//! sparse matrices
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
const test_io = testing.io;

const Allocator = std.mem.Allocator;

const AccessError = error{OutOfBounds};
const ArithmeticError = error{DimensionMismatch};

const MatvecOptions = @import("matrix.zig").MatvecOptions;

/// Sparse matrix using Compressed Sparse Row storage scheme
pub fn CSRMatrix(comptime T: type) type {
    return struct {
        data: []T,
        col_indices: []usize,
        row_ptrs: []usize,
        rows: usize,
        cols: usize,

        const Self = @This();

        /// Initialize matrix.  Provide allocator which will initialize arrays.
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

        /// Compute compression ratio of matrix.  Returns size of self divided
        /// by storage taken by a dense matrix with the same data
        pub fn compression_ratio(self: Self) f64 {
            const self_size: f64 = @floatFromInt(
                @sizeOf(T) * self.data.len +
                    @sizeOf(usize) * self.col_indices.len +
                    @sizeOf(usize) * self.row_ptrs.len +
                    2 * @sizeOf(usize),
            );
            const dense_size: f64 = @floatFromInt(
                @sizeOf(T) * self.rows * self.cols + 2 * @sizeOf(usize),
            );
            return self_size / dense_size;
        }

        pub fn get_unsafe(self: Self, row: usize, col: usize) T {
            var left_ptr: usize = self.row_ptrs[row];
            var right_ptr: usize = self.row_ptrs[row + 1] - 1;
            if (left_ptr == right_ptr + 1) return 0;

            var guess_ptr: usize = (left_ptr + right_ptr) >> 1;

            if (self.col_indices[left_ptr] == col) return self.data[left_ptr];
            if (self.col_indices[right_ptr] == col) return self.data[right_ptr];
            if (self.col_indices[guess_ptr] == col) return self.data[guess_ptr];

            // binary search for column index matching given column
            while (guess_ptr != left_ptr) {
                const guess_col = self.col_indices[guess_ptr];
                if (guess_col == col)
                    return self.data[guess_ptr];
                if (guess_col > col) {
                    right_ptr = guess_ptr;
                } else {
                    left_ptr = guess_ptr;
                }
                guess_ptr = (right_ptr + left_ptr) >> 1;
            }
            return 0;
        }

        pub fn get(self: Self, row: usize, col: usize) AccessError!T {
            if (row < self.rows and col < self.cols)
                return self.get_unsafe(row, col)
            else
                return AccessError.OutOfBounds;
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

        pub fn nrows(self: Self) usize {
            return self.rows;
        }

        pub fn ncols(self: Self) usize {
            return self.cols;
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

        pub fn matvec(
            self: Self,
            in_vector: []const T,
            out_vector: []T,
            options: MatvecOptions,
        ) !void {
            if (options.transpose) {
                if (self.rows != in_vector.len or self.cols != out_vector.len) {
                    return ArithmeticError.DimensionMismatch;
                } else {
                    @memset(out_vector, 0);
                    csr_matrix_transpose_vector_multiply_unsafe(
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
                    if (options.async_context) |context| {
                        csr_matrix_vector_multiply_unsafe_async(
                            T,
                            self,
                            in_vector,
                            out_vector,
                            context.asyncio,
                            context.thread_group_ptr,
                        );
                        try context.thread_group_ptr.await(context.asyncio);
                        return;
                    }
                    csr_matrix_vector_multiply_unsafe(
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

/// Computes the inner product of a vector with one of the rows of a csrmatrix.
/// This function is meant to be called on its own thread.
fn csr_row_inner_product(
    comptime T: type,
    matrix: *const CSRMatrix(T),
    in_vector: []const T,
    out_vector: []T,
    row: usize,
) void {
    out_vector[row] = 0;
    for (matrix.row_ptrs[row]..matrix.row_ptrs[row + 1]) |col| {
        out_vector[row] +=
            matrix.data[col] * in_vector[matrix.col_indices[col]];
    }
}

/// Performs sparse matrix-vector multiplication without bounds checking.
/// The result is stored in out_vector.
fn csr_matrix_vector_multiply_unsafe_async(
    comptime T: type,
    matrix: CSRMatrix(T),
    in_vector: []const T,
    out_vector: []T,
    io: std.Io,
    group: *std.Io.Group,
) void {
    // This is a workaround to pass generic functions to group.async
    // If we pass csr_row_inner_product directly to group.async,
    // std.meta.ArgsTuple thinks CSRMatrix(T), []const T, and []T have
    // no compile-known type even when T is marked comptime.
    const async_type_resolver = struct {
        pub fn async_func(
            mat: CSRMatrix(T),
            in_vec: []const T,
            out_vec: []T,
            row_i: usize,
        ) void {
            csr_row_inner_product(T, &mat, in_vec, out_vec, row_i);
        }
    };
    for (0..matrix.rows) |row_i| {
        group.async(
            io,
            async_type_resolver.async_func,
            .{ matrix, in_vector, out_vector, row_i },
        );
    }
}

/// Performs sparse matrix-vector multiplication without bounds checking.
/// The result is stored in out_vector.
fn csr_matrix_vector_multiply_unsafe(
    comptime T: type,
    matrix: CSRMatrix(T),
    in_vector: []const T,
    out_vector: []T,
) void {
    for (0..matrix.rows) |row_i| {
        out_vector[row_i] = 0;
        for (matrix.row_ptrs[row_i]..matrix.row_ptrs[row_i + 1]) |col_j| {
            out_vector[row_i] +=
                matrix.data[col_j] * in_vector[matrix.col_indices[col_j]];
        }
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

test "test_csr_matrix_get" {
    const dtype = f64;

    // [1   |  3     ]
    // [  2 |        ]
    // [----+--------] // Intentional blank line
    // [    | -1     ]
    // [    |    3   ]
    // [    |    9  3]
    // [----+--------] // Intentional blank bottom lines
    // [----+--------]
    //      ^ Intentional blank column

    const csr_data = [_]dtype{ 1, 3, 2, -1, 3, 9, 3 };
    const csr_col_indices = [_]usize{ 0, 3, 1, 3, 4, 4, 5 };
    const csr_row_ptrs = [_]usize{ 0, 2, 3, 3, 4, 5, 7, 7, 7 };

    var csr_matrix =
        try CSRMatrix(dtype).init(test_allocator, 8, 6, csr_data.len);
    defer csr_matrix.deinit(test_allocator);

    csr_matrix.set_data(&csr_data);
    csr_matrix.set_col_indices(&csr_col_indices);
    csr_matrix.set_row_ptrs(&csr_row_ptrs);

    // Row 0
    try testing.expectEqual(1, csr_matrix.get(0, 0));
    try testing.expectEqual(0, csr_matrix.get(0, 1));
    try testing.expectEqual(0, csr_matrix.get(0, 2));
    try testing.expectEqual(3, csr_matrix.get(0, 3));
    try testing.expectEqual(0, csr_matrix.get(0, 4));
    try testing.expectEqual(0, csr_matrix.get(0, 5));

    // Row 1
    try testing.expectEqual(0, csr_matrix.get(1, 0));
    try testing.expectEqual(2, csr_matrix.get(1, 1));
    try testing.expectEqual(0, csr_matrix.get(1, 2));
    try testing.expectEqual(0, csr_matrix.get(1, 3));
    try testing.expectEqual(0, csr_matrix.get(1, 4));
    try testing.expectEqual(0, csr_matrix.get(1, 5));

    // Row 2
    try testing.expectEqual(0, csr_matrix.get(2, 0));
    try testing.expectEqual(0, csr_matrix.get(2, 1));
    try testing.expectEqual(0, csr_matrix.get(2, 2));
    try testing.expectEqual(0, csr_matrix.get(2, 3));
    try testing.expectEqual(0, csr_matrix.get(2, 4));
    try testing.expectEqual(0, csr_matrix.get(2, 5));

    // Row 3
    try testing.expectEqual(0, csr_matrix.get(3, 0));
    try testing.expectEqual(0, csr_matrix.get(3, 1));
    try testing.expectEqual(0, csr_matrix.get(3, 2));
    try testing.expectEqual(-1, csr_matrix.get(3, 3));
    try testing.expectEqual(0, csr_matrix.get(3, 4));
    try testing.expectEqual(0, csr_matrix.get(3, 5));

    // Row 4
    try testing.expectEqual(0, csr_matrix.get(4, 0));
    try testing.expectEqual(0, csr_matrix.get(4, 1));
    try testing.expectEqual(0, csr_matrix.get(4, 2));
    try testing.expectEqual(0, csr_matrix.get(4, 3));
    try testing.expectEqual(3, csr_matrix.get(4, 4));
    try testing.expectEqual(0, csr_matrix.get(4, 5));

    // Row 5
    try testing.expectEqual(0, csr_matrix.get(5, 0));
    try testing.expectEqual(0, csr_matrix.get(5, 1));
    try testing.expectEqual(0, csr_matrix.get(5, 2));
    try testing.expectEqual(0, csr_matrix.get(5, 3));
    try testing.expectEqual(9, csr_matrix.get(5, 4));
    try testing.expectEqual(3, csr_matrix.get(5, 5));

    // Row 6
    try testing.expectEqual(0, csr_matrix.get(6, 0));
    try testing.expectEqual(0, csr_matrix.get(6, 1));
    try testing.expectEqual(0, csr_matrix.get(6, 2));
    try testing.expectEqual(0, csr_matrix.get(6, 3));
    try testing.expectEqual(0, csr_matrix.get(6, 4));
    try testing.expectEqual(0, csr_matrix.get(6, 5));

    // Row 7
    try testing.expectEqual(0, csr_matrix.get(7, 0));
    try testing.expectEqual(0, csr_matrix.get(7, 1));
    try testing.expectEqual(0, csr_matrix.get(7, 2));
    try testing.expectEqual(0, csr_matrix.get(7, 3));
    try testing.expectEqual(0, csr_matrix.get(7, 4));
    try testing.expectEqual(0, csr_matrix.get(7, 5));

    // Check that csr_matrix is smaller than dense matrix
    try testing.expect(csr_matrix.compression_ratio() < 1);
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

test "test_sparse_matrix_vector_multiply_async" {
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
    // try matrix.matvec(false, test_allocator, &x, &y, n_threads);
    var group: std.Io.Group = .init;
    errdefer group.cancel(test_io);
    try matrix.matvec(&x, &y, .{ .async_context = .{
        .asyncio = test_io,
        .thread_group_ptr = &group,
    } });

    // Check the result is correct
    try testing.expect(std.mem.eql(dtype, &y, &y_true));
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
