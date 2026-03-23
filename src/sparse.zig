const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;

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

pub fn sparse_solve_conjugate_gradients_unsafe(
    comptime T: type,
    allocator: Allocator,
    in_matrix: SparseMatrix(T),
    right_hand_vector: []const T,
    solution_vector: []T,
) !void {
    _ = allocator;
    _ = in_matrix;
    _ = right_hand_vector;
    _ = solution_vector;
}

// def cg_step_loops(
//     A: Array,
//     x: Array,
//     r: Array,
//     p: Array,
// ) -> tuple[Array, Array, Array]:
//     Ap: Array = A @ p
//     N: int = len(r)
//     rdr: float = 0
//     alpha: float = 0
//     beta: float = 0
//
//     for i in range(N):
//         rdr += r[i] * r[i]
//         alpha += p[i] * Ap[i]
//
//     alpha = rdr / alpha
//
//     for i in range(N):
//         x[i] += alpha * p[i]
//         r[i] -= alpha * Ap[i]
//         beta += r[i] * r[i] / rdr
//
//     for i in range(N):
//         p[i] = r[i] + beta * p[i]
//
//     return x, r, p
//
// def cg_step(
//     A: Array,
//     x: Array,
//     r: Array,
//     p: Array,
// ) -> tuple[Array, Array, Array]:
//     Ap: Array = A @ p
//     rdr: float = r.dot(r)
//     alpha: float = rdr / p.dot(Ap)
//     x += alpha * p
//     r -= alpha * Ap
//     beta: float = r.dot(r) / rdr
//     p = r + beta * p
//     return x, r, p
//
// def cg(
//     A: Array,
//     b: Array,
//     rel_tol: float = 1e-5,
//     max_iter: int = 1000
// ) -> tuple[Array, Array, Array, bool]:
//     M, N = A.shape
//     assert M == N
//     x: Array = np.zeros(M)
//     r: Array = b.copy()
//     p: Array = r.copy()
//     converged: bool = False
//     for step in range(max_iter):
//         x, r, p = cg_step_loops(A, x, r, p)
//         # print(np.linalg.norm(r))
//         if np.linalg.norm(r) < rel_tol * np.linalg.norm(x):
//             converged = True
//             break
//     return x, r, p, converged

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
