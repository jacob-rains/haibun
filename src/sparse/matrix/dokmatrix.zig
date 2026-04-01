const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;
const print = std.debug.print;

const Allocator = std.mem.Allocator;
const AutoArrayHashMap = std.AutoArrayHashMap;

pub const DOKIndex = struct {
    row: usize,
    col: usize,
};

const AccessError = error{OutOfBounds};
const ArithmeticError = error{DimensionMismatch};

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
        pub fn init(allocator: Allocator, rows: usize, cols: usize) Self {
            return Self{
                .components = AutoArrayHashMap(DOKIndex, T).init(allocator),
                .rows = rows,
                .cols = cols,
                .sorted = false,
            };
        }

        /// Deinit underlying data
        pub fn deinit(self: *Self) void {
            self.components.deinit();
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
        pub fn set_unsafe(self: *Self, index: DOKIndex, value: T) !void {
            self.sorted = false;
            try self.components.put(index, value);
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
        pub fn set(self: *Self, index: DOKIndex, value: T) !void {
            if (index.row < self.rows and index.col < self.cols)
                try self.set_unsafe(index, value)
            else
                return AccessError.OutOfBounds;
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
        // /// Sorts the entries and then rebuilds the index.
        // /// `sort_ctx` must have this method:
        // /// `fn lessThan(ctx: @TypeOf(ctx), a_index: usize, b_index: usize) bool`
        // pub fn sort(self: *Self, sort_ctx: anytype) void {
        //     return self.unmanaged.sortContext(sort_ctx, self.ctx);
        // }

    };
}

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
            dok_matrix_transpose_vector_multiply_unsafe(
                T,
                matrix,
                in_vector,
                out_vector,
            );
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
    matrix: DOKMatrix(T),
    in_vector: []const T,
    out_vector: []T,
) void {
    if (comptime transpose) {
        dok_matrix_transpose_vector_multiply_unsafe(
            T,
            matrix,
            in_vector,
            out_vector,
        );
    } else {
        dok_matrix_vector_multiply_unsafe(T, matrix, in_vector, out_vector);
    }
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

test "test_sparse_matrix_get_set" {
    const dtype = f64;

    // [1          ]
    // [  2        ]
    // [    -1     ]
    // [       3   ]
    // [       9  3]
    // [         -2]

    var matrix = DOKMatrix(dtype).init(test_allocator, 6, 5);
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

test "test_sparse_matrix_sort" {
    const dtype = f64;

    // [1          ]
    // [  2        ]
    // [    -1     ]
    // [       3   ]
    // [       9  3]
    // [         -2]

    var matrix = DOKMatrix(dtype).init(test_allocator, 6, 5);
    defer matrix.deinit();

    // Test set()
    try matrix.set(.{ .row = 5, .col = 4 }, -2);
    try matrix.set(.{ .row = 0, .col = 0 }, 1);
    try matrix.set(.{ .row = 2, .col = 2 }, -1);
    try matrix.set(.{ .row = 4, .col = 4 }, 3);
    try matrix.set(.{ .row = 3, .col = 3 }, 3);
    try matrix.set(.{ .row = 4, .col = 3 }, 9);
    try matrix.set(.{ .row = 1, .col = 1 }, 2);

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

test "test_sparse_matrix_eql" {
    const dtype = f64;

    // [1          ]
    // [  2        ]
    // [    -1     ]
    // [       3   ]
    // [       9  3]
    // [         -2]

    var matrix_1 = DOKMatrix(dtype).init(test_allocator, 6, 5);
    defer matrix_1.deinit();
    var matrix_2 = DOKMatrix(dtype).init(test_allocator, 6, 5);
    defer matrix_2.deinit();

    // Test set()
    try matrix_1.set(.{ .row = 0, .col = 0 }, 1);
    try matrix_1.set(.{ .row = 1, .col = 1 }, 2);
    try matrix_1.set(.{ .row = 2, .col = 2 }, -1);
    try matrix_1.set(.{ .row = 3, .col = 3 }, 3);
    try matrix_1.set(.{ .row = 4, .col = 4 }, 3);
    try matrix_1.set(.{ .row = 4, .col = 3 }, 9);
    try matrix_1.set(.{ .row = 5, .col = 4 }, -2);

    try matrix_2.set(.{ .row = 0, .col = 0 }, 1);
    try matrix_2.set(.{ .row = 1, .col = 1 }, 2);
    try matrix_2.set(.{ .row = 2, .col = 2 }, -1);
    try matrix_2.set(.{ .row = 3, .col = 3 }, 3);
    try matrix_2.set(.{ .row = 4, .col = 4 }, 3);
    try matrix_2.set(.{ .row = 4, .col = 3 }, 9);
    try matrix_2.set(.{ .row = 5, .col = 4 }, -2);

    try testing.expect(matrix_1.eql(matrix_2));

    try matrix_2.set(.{ .row = 4, .col = 3 }, 10);

    try testing.expect(!matrix_1.eql(matrix_2));
}

test "test_sparse_matrix_vector_multiply" {
    const dtype = f64;

    var matrix = DOKMatrix(dtype).init(test_allocator, 6, 5);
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
