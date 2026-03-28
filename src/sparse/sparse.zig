const std = @import("std");
const Allocator = std.mem.Allocator;
const AutoArrayHashMap = std.AutoArrayHashMap;

pub const DOKMatrix = @import("dokmatrix.zig").DOKMatrix;
pub const DOKIndex = @import("dokmatrix.zig").Index;

pub const SparseArithmeticError = error{DimensionMismatch};
pub const AccessError = error{OutOfBounds};

/// Performs sparse matrix-vector multiplication without bounds checking
/// and without initializing data in out_vector.  The result is added to
/// out_vector, which is set to zero by the safe wrapper below
pub fn sparse_matrix_vector_multiply_unsafe(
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

/// Performs bounds checking and initializes out_vector to 0 before calling
/// unsafe_sparse_matrix_vector_multiply()
pub fn sparse_matrix_vector_multiply(
    comptime T: type,
    matrix: DOKMatrix(T),
    in_vector: []const T,
    out_vector: []T,
) SparseArithmeticError!void {
    if (matrix.cols != in_vector.len or matrix.rows != out_vector.len) {
        return SparseArithmeticError.DimensionMismatch;
    } else {
        @memset(out_vector, 0);
        sparse_matrix_vector_multiply_unsafe(T, matrix, in_vector, out_vector);
    }
}

/// Performs sparse matrix-vector multiplication with the matrix transpose
/// without bounds checking and without initializing data in out_vector.
/// The result is added to out_vector, which is set to zero by the
/// safe wrapper
pub fn sparse_matrix_transpose_vector_multiply_unsafe(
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

/// Performs bounds checking and initializes out_vector to 0 before calling
/// unsafe_sparse_matrix_transpose_vector_multiply()
pub fn sparse_matrix_transpose_vector_multiply(
    comptime T: type,
    matrix: DOKMatrix(T),
    in_vector: []const T,
    out_vector: []T,
) SparseArithmeticError!void {
    if (matrix.cols != out_vector.len or matrix.rows != in_vector.len) {
        return SparseArithmeticError.DimensionMismatch;
    } else {
        @memset(out_vector, 0);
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
    matrix: DOKMatrix(T),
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
    matrix: DOKMatrix(T), // A matrix in Ax=b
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
    @memset(product_storage, 0);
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
    matrix: DOKMatrix(T), // A matrix in Ax=b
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
    matrix: DOKMatrix(T),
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
    matrix: DOKMatrix(T), // A matrix in Ax=b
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
    matrix: DOKMatrix(T), // A matrix in Ax=b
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
    matrix: DOKMatrix(T),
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
    for (0..residual.len) |i| {
        tmp[i] = residual[i] - step_size * product[i];
        tmp_product[i] = 0;
    }
    sparse_matrix_vector_multiply_unsafe(T, matrix, tmp, tmp_product);
    for (0..tmp.len) |i| {
        omega_numerator += tmp[i] * tmp_product[i];
        omega_denominator += tmp_product[i] * tmp_product[i];
    }
    const omega = omega_numerator / omega_denominator;
    if (@abs(omega) < zero_tol) return DegenerateCase.ZeroOmega;
    for (0..solution.len) |i| {
        solution[i] += step_size * search[i] + omega * tmp[i];
        residual[i] = tmp[i] - omega * tmp_product[i];
        improvement += residual[i] * res0[i] * step_size / (res2 * omega);
    }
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
    matrix: DOKMatrix(T), // A matrix in Ax=b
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
    // I'm really banking on the compiler optimizing this
    @memset(product_storage, 0);
    @memcpy(residual_storage, right_hand_side);
    @memcpy(res0_storage, residual_storage);
    @memcpy(search_storage, residual_storage);

    for (0..max_iterations) |_| {
        // Perform one step
        try biconjugate_gradient_stabilized_step(
            T,
            matrix,
            solution,
            residual_storage,
            res0_storage,
            search_storage,
            product_storage,
            tmp_storage,
            tmp_product,
        );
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
    matrix: DOKMatrix(T), // A matrix in Ax=b
    right_hand_side: []const T, // b vector in Ax=b
    solution: []T, // x vector in Ax=b.
    rel_tol: T, // Relative tolerance of iteration
    max_iterations: usize, // Maximum number of iterations
) !bool {
    // Check dimensionality
    if (matrix.rows != matrix.cols or matrix.rows != right_hand_side.len)
        return SparseArithmeticError.DimensionMismatch
    else
        return try sparse_solve_biconjugate_gradient_stabilized_unsafe(
            T,
            allocator,
            matrix,
            right_hand_side,
            solution,
            rel_tol,
            max_iterations,
        );
}

test {
    _ = @import("dokmatrix.zig");
}
