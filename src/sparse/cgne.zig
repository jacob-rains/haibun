const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;

const matrix = @import("matrix/root.zig");
const arithmetic = matrix.arithmetic;

const Allocator = std.mem.Allocator;

const ArithmeticError = matrix.arithmetic.ArithmeticError;

/// Performs a single step of the conjugate gradient normal method.
fn conjugate_gradient_normal_step(
    comptime T: type,
    sparse_matrix: anytype,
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
    arithmetic.sparse_matrix_vector_multiply_unsafe(
        T,
        false,
        sparse_matrix,
        search,
        product,
    );
    step_size = res2 / step_size;
    for (0..solution.len) |i| {
        solution[i] += step_size * search[i];
        residual[i] -= step_size * product[i];
        improvement += residual[i] * residual[i] / res2;
        product[i] = 0; // Need to set to zero before next matmul
    }
    // Compute A.T * r
    arithmetic.sparse_matrix_vector_multiply_unsafe(
        T,
        true,
        sparse_matrix,
        residual,
        product,
    );
    for (0..search.len) |i| {
        search[i] = product[i] + improvement * search[i];
    }
}

/// Solve the linear system Ax=b for sparse A using conjugate gradient descent.
/// Assumes A is symmetric positive definite.  Does not do bounds checking.
pub fn sparse_solve_conjugate_gradients_normal_unsafe(
    comptime T: type,
    allocator: Allocator,
    sparse_matrix: anytype, // A matrix in Ax=b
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
    arithmetic.sparse_matrix_vector_multiply_unsafe(
        T,
        true,
        sparse_matrix,
        residual_storage,
        search_storage,
    );

    for (0..max_iterations) |_| {
        // Perform one step
        conjugate_gradient_normal_step(
            T,
            sparse_matrix,
            solution,
            residual_storage,
            search_storage,
            product_storage,
        );
        // If converged, return true.  Else, continue
        if (arithmetic.reduce_array_norm(T, residual_storage) < //
            rel_tol * arithmetic.reduce_array_norm(T, solution))
            return true;
    }
    return false;
}

/// Solve the linear system Ax=b for sparse A using conjugate gradient descent.
/// Checks dimensions are appropriate before calling the unsafe version
pub fn sparse_solve_conjugate_gradients_normal(
    comptime T: type,
    allocator: Allocator,
    sparse_matrix: anytype, // A matrix in Ax=b
    right_hand_side: []const T, // b vector in Ax=b
    solution: []T, // x vector in Ax=b.
    rel_tol: T, // Relative tolerance of iteration
    max_iterations: usize, // Maximum number of iterations
) !bool {
    // Check dimensionality
    if (sparse_matrix.rows != sparse_matrix.cols or sparse_matrix.rows != right_hand_side.len)
        return ArithmeticError.DimensionMismatch
    else
        return sparse_solve_conjugate_gradients_normal_unsafe(
            T,
            allocator,
            sparse_matrix,
            right_hand_side,
            solution,
            rel_tol,
            max_iterations,
        );
}

test "test_sparse_matrix_conjugate_gradient_normal" {
    const DOKMatrix = matrix.DOKMatrix;
    const dtype = f64;

    const num_rows: usize = 1000; // Needs to be even
    const num_cols = num_rows;
    const max_iter = 1000;
    const rel_tol = 1e-8;

    var sparse_matrix = DOKMatrix(dtype).init(test_allocator, num_rows, num_cols);
    defer sparse_matrix.deinit();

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
    true_soln[0] = -n_2;
    true_soln[1] = 1;
    @memset(&rhs, 1);
    for (1..num_rows) |i| {
        try sparse_matrix.set(.{ .row = i, .col = i - 1 }, -1);
        try sparse_matrix.set(.{ .row = i - 1, .col = i }, 1);
        if (i % 2 == 0) {
            true_soln[i] = @as(dtype, @floatFromInt(i / 2)) - n_2;
            true_soln[i + 1] = @as(dtype, @floatFromInt(i / 2 + 1));
        }
    }

    // Solve conjugate gradients
    const converged = try sparse_solve_conjugate_gradients_normal(
        dtype,
        test_allocator,
        sparse_matrix,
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
        try arithmetic.reduce_arrays_relative_error(dtype, &true_soln, &soln),
        10 * rel_tol,
    );
}
