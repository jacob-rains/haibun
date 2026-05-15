//! bicgstab.zig: BiConjugate Gradient Stabilized sparse matrix solver that
//! implements the Solver interface.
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

const haibun = @import("../haibun.zig");
const matrix = haibun.matrix;
const field = haibun.field;

const Allocator = std.mem.Allocator;

const ArithmeticError = matrix.ArithmeticError;
const DegenerateCase = error{ZeroOmega};
const SparseMatrix = matrix.SparseMatrix;
const Solver = @import("solvers.zig").Solver;

const zero_tol = 1e-14;

pub fn BiCGStab(comptime T: type) type {
    return struct {
        max_iterations: usize = 1000,
        relative_tolerance: T = 1e-8,

        const Self = @This();

        // Implement the Solver interface
        pub fn solver(self: *Self) Solver(T) {
            return Solver(T).init(self);
        }

        /// Solve the linear system Ax=b for sparse A using BiCGStab.
        /// Checks dimensions are appropriate before calling the unsafe version
        pub fn solve(
            self: *Self,
            allocator: Allocator,
            sparse_matrix: SparseMatrix(T), // A matrix in Ax=b
            right_hand_side: []const T, // b vector in Ax=b
            solution: []T, // x vector in Ax=b.
        ) !bool {
            // Check dimensionality
            if (sparse_matrix.nrows() != sparse_matrix.ncols() or //
                sparse_matrix.nrows() != right_hand_side.len)
                return ArithmeticError.DimensionMismatch
            else
                return try sparse_solve_bicgstab_unsafe(
                    T,
                    allocator,
                    sparse_matrix,
                    right_hand_side,
                    solution,
                    self.relative_tolerance,
                    self.max_iterations,
                );
        }
    };
}

/// Solve the linear system Ax=b for sparse A using BiCGStab.
/// Does not do bounds checking.
pub fn sparse_solve_bicgstab_unsafe(
    comptime T: type,
    allocator: Allocator,
    sparse_matrix: SparseMatrix(T), // A matrix in Ax=b
    right_hand_side: []const T, // b vector in Ax=b
    solution: []T, // x vector in Ax=b.
    rel_tol: T, // Relative tolerance of iteration
    max_iterations: usize, // Maximum number of iterations
) !bool {
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    // Initialize storage arrays
    const residual_storage = try arena.allocator().alloc(T, right_hand_side.len);
    const res0_storage = try arena.allocator().alloc(T, right_hand_side.len);
    const search_storage = try arena.allocator().alloc(T, right_hand_side.len);
    const tmp_storage = try arena.allocator().alloc(T, right_hand_side.len);
    const product_storage = try arena.allocator().alloc(T, right_hand_side.len);
    const tmp_product = try arena.allocator().alloc(T, right_hand_side.len);

    // Copy data for initialization

    // Initialize storage vectors
    @memset(product_storage, 0);
    @memcpy(residual_storage, right_hand_side);
    @memcpy(res0_storage, residual_storage);
    @memcpy(search_storage, residual_storage);

    for (0..max_iterations) |_| {
        // Perform one step
        try bicgstab_step(
            T,
            sparse_matrix,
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

/// Performs a single step of the BiCGStab algorithm
fn bicgstab_step(
    comptime T: type,
    sparse_matrix: SparseMatrix(T),
    solution: []T,
    residual: []T,
    res0: []const T,
    search: []T,
    product: []T, // Needs to be zero
    tmp: []T,
    tmp_product: []T,
) !void {
    var step_size: T = 0;
    var res2: T = 0;
    var improvement: T = 0;
    var omega_numerator: T = 0;
    var omega_denominator: T = 0;

    // Compute A * p
    try sparse_matrix.matvec(search, product, .{});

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
    try sparse_matrix.matvec(tmp, tmp_product, .{});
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

test "test_sparse_matrix_bicgstab" {
    const DOKMatrix = matrix.dok.DOKMatrix;

    const dtype = f64;

    const num_rows: usize = 1000; // Needs to be even
    const num_cols = num_rows;
    const max_iter = 1000;
    const rel_tol = 1e-8;

    var dok_matrix =
        DOKMatrix(dtype).init(num_rows, num_cols);
    defer dok_matrix.deinit(test_allocator);

    // Work vectors
    var rhs: [num_rows]dtype = undefined;
    var soln: [num_rows]dtype = undefined;
    var product: [num_rows]dtype = undefined;

    // Populate the matrices and the work vectors
    // The case used in cgne is a degenerate case for BiCGStab
    // Because A * s is orthogonal to s sometimes
    // We have A = [2  1 0 -- 0  0
    //              -1 2 1 -- 0  0
    //              0 -1 2 -- 0  0
    //              |  | | \  |  |
    //              0  0 0 -- 2  1
    //              0  0 0 -- -1 2]
    // and b is a vector of ones
    @memset(&rhs, 1);
    for (1..num_rows) |i| {
        try dok_matrix.set(test_allocator, .{ .row = i, .col = i - 1 }, -1);
        try dok_matrix.set(test_allocator, .{ .row = i - 1, .col = i }, 1);
        try dok_matrix.set(test_allocator, .{ .row = i, .col = i }, 2);
    }

    const sparse_matrix = SparseMatrix(dtype){ .dok = dok_matrix };
    var sparse_solver = BiCGStab(dtype){
        .relative_tolerance = rel_tol,
        .max_iterations = max_iter,
    };
    // Solve conjugate gradients
    const converged = try sparse_solver.solver().solve(
        test_allocator,
        sparse_matrix,
        &rhs,
        &soln,
    );
    // Multiply solution by matrix to see if it's close to rhs
    try sparse_matrix.matvec(&soln, &product, .{});
    // Check the solution has converged
    try testing.expect(converged);
    // Check the error is low
    try testing.expectApproxEqAbs(
        0,
        try field.reduce_scalar_field_relative_error(dtype, &rhs, &product),
        10 * rel_tol,
    );
}

test "test_csr_matrix_bicgstab" {
    const DOKMatrix = matrix.dok.DOKMatrix;

    const dtype = f64;

    const num_rows: usize = 1000; // Needs to be even
    const num_cols = num_rows;
    const max_iter = 1000;
    const rel_tol = 1e-8;

    var dok_matrix =
        DOKMatrix(dtype).init(num_rows, num_cols);
    defer dok_matrix.deinit(test_allocator);

    // Work vectors
    var rhs: [num_rows]dtype = undefined;
    var soln: [num_rows]dtype = undefined;
    var product: [num_rows]dtype = undefined;

    // Populate the matrices and the work vectors
    // The case used in cgne is a degenerate case for BiCGStab
    // Because A * s is orthogonal to s sometimes
    // We have A = [2  1 0 -- 0  0
    //              -1 2 1 -- 0  0
    //              0 -1 2 -- 0  0
    //              |  | | \  |  |
    //              0  0 0 -- 2  1
    //              0  0 0 -- -1 2]
    // and b is a vector of ones
    @memset(&rhs, 1);
    for (1..num_rows) |i| {
        try dok_matrix.set(test_allocator, .{ .row = i, .col = i - 1 }, -1);
        try dok_matrix.set(test_allocator, .{ .row = i - 1, .col = i }, 1);
        try dok_matrix.set(test_allocator, .{ .row = i, .col = i }, 2);
    }

    var csr_matrix = try matrix.convert.dok_to_csr(
        dtype,
        test_allocator,
        &dok_matrix,
    );
    defer csr_matrix.deinit(test_allocator);

    const sparse_matrix = SparseMatrix(dtype){ .csr = csr_matrix };
    var sparse_solver = BiCGStab(dtype){
        .relative_tolerance = rel_tol,
        .max_iterations = max_iter,
    };
    // Solve conjugate gradients
    const converged = try sparse_solver.solver().solve(
        test_allocator,
        sparse_matrix,
        &rhs,
        &soln,
    );
    // Multiply solution by CSR matrix to see if it's close to rhs
    try sparse_matrix.matvec(&soln, &product, .{});
    // Check the solution has converged
    try testing.expect(converged);
    // Check the error is low
    try testing.expectApproxEqAbs(
        0,
        try field.reduce_scalar_field_relative_error(dtype, &rhs, &product),
        10 * rel_tol,
    );
    // Multiply solution by DOK matrix to see if it's close to rhs
    try dok_matrix.matvec(&soln, &product, .{});
    // Check the error is low
    try testing.expectApproxEqAbs(
        0,
        try field.reduce_scalar_field_relative_error(dtype, &rhs, &product),
        10 * rel_tol,
    );
}
