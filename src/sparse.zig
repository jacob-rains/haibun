const std = @import("std");
const random = std.crypto.random; // I picked this because it's easiest to use
const testing = std.testing;
const test_allocator = testing.allocator;
const print = std.debug.print;

const field = @import("field.zig");

const Allocator = std.mem.Allocator;
const AutoArrayHashMap = std.AutoArrayHashMap;

const zero_tol = 1e-14;

const Index = struct {
    row: usize,
    col: usize,
};

const SparseArithmeticError = error{DimensionMismatch};
const AccessError = error{OutOfBounds};

pub fn SparseMatrix(comptime T: type) type {
    return struct {
        components: AutoArrayHashMap(Index, T),
        rows: usize,
        cols: usize,

        const Self = @This();

        /// Initialize matrix.  Provive allocator, which will be passed to the
        /// self-managed AutoArrayHashMap.  Specify dimensions of matrix with
        /// rows and cols, which is used to regulate the indices allowed to be
        /// stored inside
        pub fn init(allocator: Allocator, rows: usize, cols: usize) Self {
            return Self{
                .components = AutoArrayHashMap(Index, T).init(allocator),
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
        pub fn get_unsafe(self: Self, index: Index) T {
            return self.components.get(index) orelse 0;
        }

        /// Setter function, doesn't check if index is inside matrix bounds.
        /// Sets the value at the specified index to the specified value.
        /// Clobbers existing data.
        pub fn set_unsafe(self: *Self, index: Index, value: T) !void {
            try self.components.put(index, value);
        }

        /// Getter function, checks if index is inside matrix bounds.  If the
        /// index is out of bounds, it returns an OutOfBounds error.
        /// Returns value at index if it is stored in the matrix, otherwise
        /// the value at that index is 0
        pub fn get(self: Self, index: Index) AccessError!T {
            if (index.row < self.rows and index.col < self.cols)
                return self.get_unsafe(index)
            else
                return AccessError.OutOfBounds;
        }

        /// Setter function, checks if index is inside matrix bounds. If the
        /// index is out of bounds, it returns an OutOfBounds error.
        /// Sets the value at the specified index to the specified value.
        /// Clobbers existing data.
        pub fn set(self: *Self, index: Index, value: T) !void {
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
        pub fn iterator(self: *const Self) AutoArrayHashMap(Index, T).Iterator {
            return self.components.iterator();
        }

        /// Returns the number of nonzero elements in the matrix.  This is
        /// easily computable by counting the number of elements in the hashmap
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

/// Performs sparse matrix-vector multiplication with the matrix transpose
/// without bounds checking and without initializing data in out_vector.
/// The result is added to out_vector, which is set to zero by the
/// safe wrapper
pub fn sparse_matrix_transpose_vector_multiply_unsafe(
    comptime T: type,
    matrix: SparseMatrix(T),
    in_vector: []const T,
    out_vector: []T,
) void {
    var matrix_iterator = matrix.iterator();
    while (matrix_iterator.next()) |key_value| {
        out_vector[key_value.key_ptr.col] +=
            key_value.value_ptr.* * in_vector[key_value.key_ptr.row];
    }
}

/// Performs bounds checking and initializes out_vector to 0 before calling
/// unsafe_sparse_matrix_transpose_vector_multiply()
pub fn sparse_matrix_transpose_vector_multiply(
    comptime T: type,
    matrix: SparseMatrix(T),
    in_vector: []const T,
    out_vector: []T,
) SparseArithmeticError!void {
    if (matrix.cols != out_vector.len or matrix.rows != in_vector.len) {
        return SparseArithmeticError.DimensionMismatch;
    } else {
        for (0..out_vector.len) |i| out_vector[i] = 0;
        sparse_matrix_transpose_vector_multiply_unsafe(
            T,
            matrix,
            in_vector,
            out_vector,
        );
    }
}

/// Performs a single step of the conjugate gradient method.
fn conjugate_gradient_step(
    comptime T: type,
    matrix: SparseMatrix(T),
    solution: []T,
    residual: []T,
    search: []T,
    product: []T, // Needs to be zero, will return to zero after
) void {
    // Compute A * p
    sparse_matrix_vector_multiply_unsafe(T, matrix, search, product);
    var step_size: T = 0;
    var res2: T = 0;
    var improvement: T = 0;

    // Explicitly writing loops since I can do multiple operations per step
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
        product[i] = 0; // Reset to zero to save the zeroing loop for the caller
        search[i] = residual[i] + improvement * search[i];
    }
}

/// Solve the linear system Ax=b for sparse A using conjugate gradient descent.
/// Assumes A is symmetric positive definite.  Does not do bounds checking.
pub fn sparse_solve_conjugate_gradients_unsafe(
    comptime T: type,
    allocator: Allocator,
    matrix: SparseMatrix(T), // A matrix in Ax=b
    right_hand_side: []const T, // b vector in Ax=b
    solution: []T, // x vector in Ax=b.
    rel_tol: T, // Relative tolerance of iteration
    max_iterations: usize, // Maximum number of iterations
) !bool {
    // Initialize storage arrays
    const residual_storage = try allocator.alloc(T, right_hand_side.len);
    defer allocator.free(residual_storage);
    const search_storage = try allocator.alloc(T, right_hand_side.len);
    defer allocator.free(search_storage);
    const product_storage = try allocator.alloc(T, right_hand_side.len);
    defer allocator.free(product_storage);

    // Copy data for initialization
    @memcpy(search_storage, right_hand_side);
    @memcpy(residual_storage, right_hand_side);

    // Initialize product_storage to zero
    for (product_storage) |*item| item.* = 0;
    for (0..max_iterations) |_| {
        // Perform one step
        conjugate_gradient_step(
            T,
            matrix,
            solution,
            residual_storage,
            search_storage,
            product_storage,
        );
        // If converged, return true.  Else, continue
        if (field.reduce_scalar_field_norm(T, residual_storage) < //
            rel_tol * field.reduce_scalar_field_norm(T, solution))
            return true;
    }
    return false;
}

/// Solve the linear system Ax=b for sparse A using conjugate gradient descent.
/// Assumes A is symmetric positive definite.
/// Checks dimensions are appropriate before calling the unsafe version
pub fn sparse_solve_conjugate_gradients(
    comptime T: type,
    allocator: Allocator,
    matrix: SparseMatrix(T), // A matrix in Ax=b
    right_hand_side: []const T, // b vector in Ax=b
    solution: []T, // x vector in Ax=b.
    rel_tol: T, // Relative tolerance of iteration
    max_iterations: usize, // Maximum number of iterations
) !bool {
    // Check dimensionality
    if (matrix.rows != matrix.cols or matrix.rows != right_hand_side.len)
        return SparseArithmeticError.DimensionMismatch
    else
        return sparse_solve_conjugate_gradients_unsafe(
            T,
            allocator,
            matrix,
            right_hand_side,
            solution,
            rel_tol,
            max_iterations,
        );
}

/// Performs a single step of the conjugate gradient normal method.
fn conjugate_gradient_normal_step(
    comptime T: type,
    matrix: SparseMatrix(T),
    solution: []T,
    residual: []T,
    search: []T,
    product: []T, // Needs to be zero, will return to zero after
) void {
    var step_size: T = 0;
    var res2: T = 0;
    var improvement: T = 0;

    // Explicitly writing loops since I can do multiple operations per step
    for (0..residual.len) |i| {
        step_size += search[i] * search[i];
        res2 += residual[i] * residual[i];
        product[i] = 0;
    }
    // Compute A * p
    sparse_matrix_vector_multiply_unsafe(T, matrix, search, product);
    step_size = res2 / step_size;
    for (0..solution.len) |i| {
        solution[i] += step_size * search[i];
        residual[i] -= step_size * product[i];
        improvement += residual[i] * residual[i] / res2;
        product[i] = 0; // Need to set to zero before next matmul
    }
    // Compute A.T * r
    sparse_matrix_transpose_vector_multiply_unsafe(T, matrix, residual, product);
    for (0..search.len) |i| {
        search[i] = product[i] + improvement * search[i];
    }
}

/// Solve the linear system Ax=b for sparse A using conjugate gradient descent.
/// Assumes A is symmetric positive definite.  Does not do bounds checking.
pub fn sparse_solve_conjugate_gradients_normal_unsafe(
    comptime T: type,
    allocator: Allocator,
    matrix: SparseMatrix(T), // A matrix in Ax=b
    right_hand_side: []const T, // b vector in Ax=b
    solution: []T, // x vector in Ax=b.
    rel_tol: T, // Relative tolerance of iteration
    max_iterations: usize, // Maximum number of iterations
) !bool {
    // Initialize storage arrays
    const residual_storage = try allocator.alloc(T, right_hand_side.len);
    defer allocator.free(residual_storage);
    const search_storage = try allocator.alloc(T, right_hand_side.len);
    defer allocator.free(search_storage);
    const product_storage = try allocator.alloc(T, right_hand_side.len);
    defer allocator.free(product_storage);

    // Copy data for initialization
    @memcpy(residual_storage, right_hand_side);

    // Initialize search storage from residual and matrix transpose
    sparse_matrix_transpose_vector_multiply_unsafe(
        T,
        matrix,
        residual_storage,
        search_storage,
    );

    for (0..max_iterations) |_| {
        // Perform one step
        conjugate_gradient_normal_step(
            T,
            matrix,
            solution,
            residual_storage,
            search_storage,
            product_storage,
        );
        // If converged, return true.  Else, continue
        if (field.reduce_scalar_field_norm(T, residual_storage) < //
            rel_tol * field.reduce_scalar_field_norm(T, solution))
            return true;
    }
    return false;
}

/// Solve the linear system Ax=b for sparse A using conjugate gradient descent.
/// Checks dimensions are appropriate before calling the unsafe version
pub fn sparse_solve_conjugate_gradients_normal(
    comptime T: type,
    allocator: Allocator,
    matrix: SparseMatrix(T), // A matrix in Ax=b
    right_hand_side: []const T, // b vector in Ax=b
    solution: []T, // x vector in Ax=b.
    rel_tol: T, // Relative tolerance of iteration
    max_iterations: usize, // Maximum number of iterations
) !bool {
    // Check dimensionality
    if (matrix.rows != matrix.cols or matrix.rows != right_hand_side.len)
        return SparseArithmeticError.DimensionMismatch
    else
        return sparse_solve_conjugate_gradients_normal_unsafe(
            T,
            allocator,
            matrix,
            right_hand_side,
            solution,
            rel_tol,
            max_iterations,
        );
}

const DegenerateCase = error{ZeroOmega};
/// Performs a single step of the BiCGStab algorithm
fn biconjugate_gradient_stabilized_step(
    comptime T: type,
    matrix: SparseMatrix(T),
    solution: []T,
    residual: []T,
    res0: []const T,
    search: []T,
    product: []T, // Needs to be zero
    tmp: []T,
    tmp_product: []T,
) DegenerateCase!void {
    var step_size: T = 0;
    var res2: T = 0;
    var improvement: T = 0;
    var omega_numerator: T = 0;
    var omega_denominator: T = 0;

    // Compute A * p
    sparse_matrix_vector_multiply_unsafe(T, matrix, search, product);

    // Explicitly writing loops since I can do multiple operations per step
    for (0..residual.len) |i| {
        step_size += product[i] * res0[i];
        res2 += residual[i] * res0[i];
    }
    step_size = res2 / step_size;
    print("step_size: {}\n", .{step_size});
    print("res2: {}\n", .{res2});
    for (0..residual.len) |i| {
        tmp[i] = residual[i] - step_size * product[i];
        tmp_product[i] = 0;
    }
    print("product: {any}\n", .{product});
    print("tmp: {any}\n", .{tmp});
    sparse_matrix_vector_multiply_unsafe(T, matrix, tmp, tmp_product);
    print("tmp_product: {any}\n", .{tmp_product});
    for (0..tmp.len) |i| {
        omega_numerator += tmp[i] * tmp_product[i];
        omega_denominator += tmp_product[i] * tmp_product[i];
    }
    const omega = omega_numerator / omega_denominator;
    print("\tomega: {}\n", .{omega});
    if (@abs(omega) < zero_tol) return DegenerateCase.ZeroOmega;
    for (0..solution.len) |i| {
        solution[i] += step_size * search[i] + omega * tmp[i];
        residual[i] = tmp[i] - omega * tmp_product[i];
        improvement += residual[i] * res0[i] * step_size / (res2 * omega);
    }
    print("\timprovement: {}\n", .{improvement});
    for (0..search.len) |i| {
        search[i] =
            residual[i] + improvement * (search[i] - omega * product[i]);
        product[i] = 0; // Need to set to zero before ending function
    }
}

/// Solve the linear system Ax=b for sparse A using BiCGStab.
/// Assumes A is symmetric positive definite.  Does not do bounds checking.
pub fn sparse_solve_biconjugate_gradient_stabilized_unsafe(
    comptime T: type,
    allocator: Allocator,
    matrix: SparseMatrix(T), // A matrix in Ax=b
    right_hand_side: []const T, // b vector in Ax=b
    solution: []T, // x vector in Ax=b.
    rel_tol: T, // Relative tolerance of iteration
    max_iterations: usize, // Maximum number of iterations
) !bool {
    // Initialize storage arrays
    const residual_storage = try allocator.alloc(T, right_hand_side.len);
    defer allocator.free(residual_storage);
    const res0_storage = try allocator.alloc(T, right_hand_side.len);
    defer allocator.free(res0_storage);
    const search_storage = try allocator.alloc(T, right_hand_side.len);
    defer allocator.free(search_storage);
    const tmp_storage = try allocator.alloc(T, right_hand_side.len);
    defer allocator.free(tmp_storage);
    const product_storage = try allocator.alloc(T, right_hand_side.len);
    defer allocator.free(product_storage);
    const tmp_product = try allocator.alloc(T, right_hand_side.len);
    defer allocator.free(tmp_product);

    // Copy data for initialization

    // Initialize storage vectors
    for (residual_storage) |*value| value.* = random.floatNorm(T);
    const norm_residual = field.reduce_scalar_field_norm(T, residual_storage);
    for (residual_storage) |*value| value.* /= norm_residual;
    // I'm really banking on the compiler optimizing this
    for (product_storage) |*value| value.* = 0;
    @memcpy(res0_storage, residual_storage);
    @memcpy(search_storage, residual_storage);
    print("res0: {any}\n", .{res0_storage});

    for (0..max_iterations) |iter| {
        // Perform one step
        biconjugate_gradient_stabilized_step(
            T,
            matrix,
            solution,
            residual_storage,
            res0_storage,
            search_storage,
            product_storage,
            tmp_storage,
            tmp_product,
        ) catch return false;
        print("Residual({}): {}\n", .{ iter, field.reduce_scalar_field_norm(T, residual_storage) });
        print("solution: {any}\n", .{solution});
        print("residual: {any}\n", .{residual_storage});
        // If converged, return true.  Else, continue
        if (field.reduce_scalar_field_norm(T, residual_storage) < //
            rel_tol * field.reduce_scalar_field_norm(T, solution))
            return true;
    }
    return false;
}

/// Solve the linear system Ax=b for sparse A using BiCGStab.
/// Checks dimensions are appropriate before calling the unsafe version
pub fn sparse_solve_biconjugate_gradient_stabilized(
    comptime T: type,
    allocator: Allocator,
    matrix: SparseMatrix(T), // A matrix in Ax=b
    right_hand_side: []const T, // b vector in Ax=b
    solution: []T, // x vector in Ax=b.
    rel_tol: T, // Relative tolerance of iteration
    max_iterations: usize, // Maximum number of iterations
) !bool {
    // Check dimensionality
    if (matrix.rows != matrix.cols or matrix.rows != right_hand_side.len)
        return SparseArithmeticError.DimensionMismatch
    else
        return sparse_solve_biconjugate_gradient_stabilized_unsafe(
            T,
            allocator,
            matrix,
            right_hand_side,
            solution,
            rel_tol,
            max_iterations,
        );
}

test "test_sparse_matrix_get_set" {
    const dtype = f64;

    var matrix = SparseMatrix(dtype).init(test_allocator, 6, 5);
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

test "test_sparse_matrix_vector_multiply" {
    const dtype = f64;

    var matrix = SparseMatrix(dtype).init(test_allocator, 6, 5);
    defer matrix.deinit();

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
    try sparse_matrix_vector_multiply(dtype, matrix, &x, &y);

    // Check the result is correct
    try testing.expect(std.mem.eql(dtype, &y, &y_true));

    // Check the multiplication function throws errors correctly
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

test "test_sparse_matrix_transpose_vector_multiply" {
    const dtype = f64;

    var matrix = SparseMatrix(dtype).init(test_allocator, 6, 5);
    defer matrix.deinit();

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
    try sparse_matrix_transpose_vector_multiply(dtype, matrix, &x, &y);

    // Check the result is correct
    try testing.expect(std.mem.eql(dtype, &y, &y_true));

    // Check the multiplication function throws errors correctly
    const x_too_small = [_]dtype{ 1, -1, 5, -2, 3 };
    var y_too_big: [7]dtype = undefined;
    try testing.expectError(
        SparseArithmeticError.DimensionMismatch,
        sparse_matrix_transpose_vector_multiply(dtype, matrix, &x_too_small, &y),
    );
    try testing.expectError(
        SparseArithmeticError.DimensionMismatch,
        sparse_matrix_transpose_vector_multiply(dtype, matrix, &x, &y_too_big),
    );
}

test "test_sparse_matrix_conjugate_gradient" {
    const dtype = f64;

    const num_rows: usize = 1000; // Needs to be even
    const num_cols = num_rows;
    const max_iter = 1000;
    const rel_tol = 1e-8;

    var matrix = SparseMatrix(dtype).init(test_allocator, num_rows, num_cols);
    defer matrix.deinit();

    // Work vectors
    var rhs: [num_rows]dtype = undefined;
    var soln: [num_rows]dtype = undefined;
    var true_soln: [num_rows]dtype = undefined;

    // Populate the matrices and the work vectors
    // We have A = [0 1 0 -- 0 0
    //              1 0 1 -- 0 0
    //              0 1 0 -- 0 0
    //              | | | \  | |
    //              0 0 0 -- 0 1
    //              0 0 0 -- 1 0]
    // and b is a vector of ones
    rhs[0] = 1;
    true_soln[0] = if (num_rows % 4 == 0) 0 else 1;
    for (1..num_rows) |i| {
        try matrix.set(.{ .row = i, .col = i - 1 }, 1);
        try matrix.set(.{ .row = i - 1, .col = i }, 1);
        rhs[i] = 1;
        if (num_rows % 4 == 0)
            true_soln[i] = @as(dtype, @floatFromInt(((i + 1) % 4) / 2))
        else
            true_soln[i] = @as(dtype, @floatFromInt(((i + 2) % 4) / 2));
    }

    // Solve conjugate gradients
    const converged = try sparse_solve_conjugate_gradients(
        dtype,
        test_allocator,
        matrix,
        &rhs,
        &soln,
        rel_tol,
        max_iter,
    );
    try testing.expect(converged);
    // Check the error is low
    try testing.expectApproxEqAbs(
        0,
        try field.reduce_scalar_field_relative_error(dtype, &true_soln, &soln),
        10 * rel_tol,
    );
    // Check the solution has converged
}

test "test_sparse_matrix_conjugate_gradient_normal" {
    const dtype = f64;

    const num_rows: usize = 1000; // Needs to be even
    const num_cols = num_rows;
    const max_iter = 1000;
    const rel_tol = 1e-8;

    var matrix = SparseMatrix(dtype).init(test_allocator, num_rows, num_cols);
    defer matrix.deinit();

    // Work vectors
    var rhs: [num_rows]dtype = undefined;
    var soln: [num_rows]dtype = undefined;
    var true_soln: [num_rows]dtype = undefined;

    const n_2: dtype = @floatFromInt(num_rows / 2);

    // Populate the matrices and the work vectors
    // We have A = [0  1 0 -- 0  0
    //              -1 0 1 -- 0  0
    //              0 -1 0 -- 0  0
    //              |  | | \  |  |
    //              0  0 0 -- 0  1
    //              0  0 0 -- -1 0]
    // and b is a vector of ones
    rhs[0] = 1;
    true_soln[0] = -n_2;
    true_soln[1] = 1;
    for (1..num_rows) |i| {
        try matrix.set(.{ .row = i, .col = i - 1 }, -1);
        try matrix.set(.{ .row = i - 1, .col = i }, 1);
        rhs[i] = 1;
        if (i % 2 == 0) {
            true_soln[i] = @as(dtype, @floatFromInt(i / 2)) - n_2;
            true_soln[i + 1] = @as(dtype, @floatFromInt(i / 2 + 1));
        }
    }

    // Solve conjugate gradients
    const converged = try sparse_solve_conjugate_gradients_normal(
        dtype,
        test_allocator,
        matrix,
        &rhs,
        &soln,
        rel_tol,
        max_iter,
    );
    // Check the solution has converged
    try testing.expect(converged);
    // Check the error is low
    try testing.expectApproxEqAbs(
        0,
        try field.reduce_scalar_field_relative_error(dtype, &true_soln, &soln),
        10 * rel_tol,
    );
}

test "test_sparse_matrix_biconjugate_gradient_stabilized" {
    const dtype = f64;

    const num_rows: usize = 10; // Needs to be even
    const num_cols = num_rows;
    const max_iter = 3;
    const rel_tol = 1e-8;

    var matrix = SparseMatrix(dtype).init(test_allocator, num_rows, num_cols);
    defer matrix.deinit();

    // Work vectors
    var rhs: [num_rows]dtype = undefined;
    var soln: [num_rows]dtype = undefined;
    var true_soln: [num_rows]dtype = undefined;

    const n_2: dtype = @floatFromInt(num_rows / 2);

    // Populate the matrices and the work vectors
    // We have A = [0  1 0 -- 0  0
    //              -1 0 1 -- 0  0
    //              0 -1 0 -- 0  0
    //              |  | | \  |  |
    //              0  0 0 -- 0  1
    //              0  0 0 -- -1 0]
    // and b is a vector of ones
    rhs[0] = 1;
    true_soln[0] = -n_2;
    true_soln[1] = 1;
    for (1..num_rows) |i| {
        try matrix.set(.{ .row = i, .col = i - 1 }, -1);
        try matrix.set(.{ .row = i - 1, .col = i }, 1);
        rhs[i] = 1;
        if (i % 2 == 0) {
            true_soln[i] = @as(dtype, @floatFromInt(i / 2)) - n_2;
            true_soln[i + 1] = @as(dtype, @floatFromInt(i / 2 + 1));
        }
    }

    // Solve conjugate gradients
    const converged = try sparse_solve_biconjugate_gradient_stabilized(
        dtype,
        test_allocator,
        matrix,
        &rhs,
        &soln,
        rel_tol,
        max_iter,
    );
    print("True: {any}\n", .{true_soln});
    print("Approx: {any}\n", .{soln});
    // Check the solution has converged
    try testing.expect(converged);
    // Check the error is low
    try testing.expectApproxEqAbs(
        0,
        try field.reduce_scalar_field_relative_error(dtype, &true_soln, &soln),
        10 * rel_tol,
    );
}
