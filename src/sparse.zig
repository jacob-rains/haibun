const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;

const field = @import("field.zig");

const Allocator = std.mem.Allocator;
const AutoArrayHashMap = std.AutoArrayHashMap;

const utype = usize;

const Index = struct {
    row: utype,
    col: utype,
};

const SparseArithmeticError = error{DimensionMismatch};
const AccessError = error{OutOfBounds};

pub fn SparseMatrix(comptime T: type) type {
    return struct {
        components: AutoArrayHashMap(Index, T),
        rows: usize,
        cols: usize,

        const Self = @This();

        pub fn init(allocator: Allocator, rows: usize, cols: usize) Self {
            return Self{
                .components = AutoArrayHashMap(Index, T).init(allocator),
                .rows = rows,
                .cols = cols,
            };
        }

        pub fn deinit(self: *Self) void {
            self.components.deinit();
        }

        pub fn get_unsafe(self: Self, index: Index) T {
            return self.components.get(index) orelse 0;
        }

        pub fn set_unsafe(self: *Self, index: Index, value: T) !void {
            try self.components.put(index, value);
        }

        pub fn get(self: Self, index: Index) AccessError!T {
            if (index.row < self.rows and index.col < self.cols)
                return self.get_unsafe(index)
            else
                return AccessError.OutOfBounds;
        }

        pub fn set(self: *Self, index: Index, value: T) !void {
            if (index.row < self.rows and index.col < self.cols)
                try self.set_unsafe(index, value)
            else
                return AccessError.OutOfBounds;
        }

        pub fn iterator(self: *const Self) AutoArrayHashMap(Index, T).Iterator {
            return self.components.iterator();
        }

        pub fn nonzeros(self: Self) usize {
            return self.components.count();
        }
    };
}

/// Performs sparse matrix-vector multiplication without bounds checking
/// and without initializing data in out_vector.  The result is added to
/// out_vector, which is set to zero by the safe wrapper below
pub fn sparse_matrix_vector_multiply_unsafe(
    comptime T: type,
    matrix: SparseMatrix(T),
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
    matrix: SparseMatrix(T),
    in_vector: []const T,
    out_vector: []T,
) SparseArithmeticError!void {
    if (matrix.cols != in_vector.len or matrix.rows != out_vector.len) {
        return SparseArithmeticError.DimensionMismatch;
    } else {
        for (0..out_vector.len) |i| out_vector[i] = 0;
        sparse_matrix_vector_multiply_unsafe(T, matrix, in_vector, out_vector);
    }
}

fn conjugate_gradient_step(
    comptime T: type,
    matrix: SparseMatrix(T),
    solution: []T,
    residual: []T,
    search: []T,
    product: []T,
) void {
    // Compute A * p
    sparse_matrix_vector_multiply_unsafe(T, matrix, search, product);
    var step_size: T = 0;
    var res2: T = 0;
    var improvement: T = 0;

    for (0..residual.len) |i| {
        step_size += search[i] * product[i];
        res2 += residual[i] * residual[i];
    }
    step_size = res2 / step_size;
    for (0..solution.len) |i| {
        solution[i] += step_size * search[i];
        residual[i] -= step_size * product[i];
        improvement += residual[i] * residual[i] / res2;
    }
    for (0..search.len) |i| {
        search[i] = residual[i] + improvement * search[i];
    }
}

pub fn CGOptions(comptime T: type) type {
    return struct {
        max_iterations: usize = 1000,
        relative_tolerance: T = 1e-8,
    };
}

fn reduce_array_norm(comptime T: type, array: []const T) T {
    var res: T = 0;
    const min_max = std.mem.minMax(T, array);
    const scale = @max(@abs(min_max.@"0"), @abs(min_max.@"1"));
    for (array) |elem| {
        const el = elem / scale;
        res += el * el;
    }
    return @sqrt(res) * scale;
}

pub fn sparse_solve_conjugate_gradients_unsafe(
    comptime T: type,
    allocator: Allocator,
    in_matrix: SparseMatrix(T),
    right_hand_vector: []const T,
    solution_vector: []T,
    options: ?CGOptions(T),
) !bool {
    const residual_storage = try allocator.alloc(T, right_hand_vector.len);
    defer allocator.free(residual_storage);
    const search_storage = try allocator.alloc(T, right_hand_vector.len);
    defer allocator.free(search_storage);
    const product_storage = try allocator.alloc(T, right_hand_vector.len);
    defer allocator.free(product_storage);

    @memcpy(search_storage, right_hand_vector);
    @memcpy(residual_storage, right_hand_vector);

    const opts = options orelse CGOptions(T);
    for (0..opts.max_iterations) |_| {
        for (product_storage) |*item| item.* = 0;
        conjugate_gradient_step(
            T,
            in_matrix,
            solution_vector,
            residual_storage,
            search_storage,
            product_storage,
        );
        if (reduce_array_norm(T, residual_storage) < opts.relative_tolerance * reduce_array_norm(T, solution_vector)) {
            return true;
        }
    }
    return false;
}

test "test_sparse_matrix_get_set" {
    const dtype = f64;

    var matrix = SparseMatrix(dtype).init(test_allocator, 6, 5);
    defer matrix.deinit();

    try matrix.set(.{ .row = 0, .col = 0 }, 1);
    try matrix.set(.{ .row = 1, .col = 1 }, 2);
    try matrix.set(.{ .row = 2, .col = 2 }, -1);
    try matrix.set(.{ .row = 3, .col = 3 }, 3);
    try matrix.set(.{ .row = 4, .col = 4 }, 72);
    // Intentionally double-setting value
    try matrix.set(.{ .row = 4, .col = 4 }, 3);
    try matrix.set(.{ .row = 4, .col = 3 }, 9);
    try matrix.set(.{ .row = 5, .col = 4 }, -2);

    try testing.expectEqual(-2, try matrix.get(.{ .row = 5, .col = 4 }));
    try testing.expectEqual(7, matrix.nonzeros());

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

test "test_sparse_matrix_vector_multiply" {
    const dtype = f64;

    var matrix = SparseMatrix(dtype).init(test_allocator, 6, 5);
    defer matrix.deinit();

    try matrix.set(.{ .row = 0, .col = 0 }, 1);
    try matrix.set(.{ .row = 1, .col = 1 }, 2);
    try matrix.set(.{ .row = 2, .col = 2 }, -1);
    try matrix.set(.{ .row = 3, .col = 3 }, 3);
    try matrix.set(.{ .row = 4, .col = 4 }, 72);
    // Intentionally double-setting value
    try matrix.set(.{ .row = 4, .col = 4 }, 3);
    try matrix.set(.{ .row = 4, .col = 3 }, 9);
    try matrix.set(.{ .row = 5, .col = 4 }, -2);
    const x = [_]dtype{ 1, -1, 5, -2, 3 };
    var y: [6]dtype = undefined;
    const y_true = [_]dtype{ 1, -2, -5, -6, -9, -6 };
    try sparse_matrix_vector_multiply(dtype, matrix, &x, &y);

    try testing.expect(std.mem.eql(dtype, &y, &y_true));

    const x_too_big = [_]dtype{ 1, -1, 5, -2, 3, 5 };
    var y_too_small: [2]dtype = undefined;
    try testing.expectError(
        SparseArithmeticError.DimensionMismatch,
        sparse_matrix_vector_multiply(dtype, matrix, &x_too_big, &y),
    );
    try testing.expectError(
        SparseArithmeticError.DimensionMismatch,
        sparse_matrix_vector_multiply(dtype, matrix, &x, &y_too_small),
    );
}

test "test_sparse_matrix_conjugate_gradient" {
    const dtype = f64;

    const num_rows: usize = 10;
    const num_cols = num_rows;
    const max_iter = 1000;
    const rel_tol = 1e-8;

    var matrix = SparseMatrix(dtype).init(test_allocator, num_rows, num_cols);
    defer matrix.deinit();
    const rhs: [num_rows]usize = undefined;

    _ = max_iter;
    _ = rel_tol;
    _ = rhs;

    // for (0..num_rows) |i| {
    //     // matrix.set(.{.row = })
    // }
}
