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

/// Sparse matrix using Dictionary of Keys storage type
pub fn DOKMatrix(comptime T: type) type {
    return struct {
        components: AutoArrayHashMap(DOKIndex, T),
        rows: usize,
        cols: usize,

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
        pub fn iterator(self: *const Self) AutoArrayHashMap(DOKIndex, T).Iterator {
            return self.components.iterator();
        }

        /// Returns the number of nonzero elements in the matrix.  This is
        /// easily computable by counting the number of elements in the hashmap
        pub fn nonzeros(self: Self) usize {
            return self.components.count();
        }
    };
}

test "test_sparse_matrix_get_set" {
    const dtype = f64;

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
