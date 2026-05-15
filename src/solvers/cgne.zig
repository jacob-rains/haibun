//! cgne.zig: Conjugate Gradient Sparse solver for the Normal equations that minimizes
//! Error norm that implements the Solver interface.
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

const SparseMatrix = matrix.SparseMatrix;
const Solver = @import("solvers.zig").Solver;

pub fn CGNE(comptime T: type) type {
    return struct {
        max_iterations: usize = 1000,
        relative_tolerance: T = 1e-8,

        const Self = @This();

        // Implement the Solver interface
        pub fn solver(self: *Self) Solver(T) {
            return Solver(T).init(self);
        }

        /// Solve the linear system Ax=b for sparse A using conjugate gradient descent.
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
                return try sparse_solve_cgne_unsafe(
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

/// Solve the linear system Ax=b for sparse A using conjugate gradient descent.
/// Does not do bounds checking.
pub fn sparse_solve_cgne_unsafe(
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
    const search_storage = try arena.allocator().alloc(T, right_hand_side.len);
    const product_storage = try arena.allocator().alloc(T, right_hand_side.len);

    // Copy data for initialization
    @memcpy(residual_storage, right_hand_side);

    // Initialize search storage from residual and matrix transpose
    try sparse_matrix.matvec(
        residual_storage,
        search_storage,
        .{ .transpose = true },
    );

    for (0..max_iterations) |_| {
        // Perform one step
        try cgne_step(
            T,
            sparse_matrix,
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

/// Performs a single step of the conjugate gradient normal method.
fn cgne_step(
    comptime T: type,
    sparse_matrix: SparseMatrix(T),
    solution: []T,
    residual: []T,
    search: []T,
    product: []T, // Needs to be zero, will return to zero after
) !void {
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
    try sparse_matrix.matvec(search, product, .{});

    step_size = res2 / step_size;
    for (0..solution.len) |i| {
        solution[i] += step_size * search[i];
        residual[i] -= step_size * product[i];
        improvement += residual[i] * residual[i] / res2;
        product[i] = 0; // Need to set to zero before next matmul
    }
    // Compute A.T * r
    try sparse_matrix.matvec(residual, product, .{ .transpose = true });

    for (0..search.len) |i| {
        search[i] = product[i] + improvement * search[i];
    }
}

test "test_sparse_matrix_cgne" {
    const DOKMatrix = matrix.DOKMatrix;
    const dtype = f64;

    const num_rows: usize = 1000; // Needs to be even
    const num_cols = num_rows;
    const max_iter = 1000;
    const rel_tol = 1e-8;

    var dok_matrix = DOKMatrix(dtype).init(num_rows, num_cols);
    defer dok_matrix.deinit(test_allocator);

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
        try dok_matrix.set(test_allocator, .{ .row = i, .col = i - 1 }, -1);
        try dok_matrix.set(test_allocator, .{ .row = i - 1, .col = i }, 1);
        if (i % 2 == 0) {
            true_soln[i] = @as(dtype, @floatFromInt(i / 2)) - n_2;
            true_soln[i + 1] = @as(dtype, @floatFromInt(i / 2 + 1));
        }
    }

    const sparse_matrix = SparseMatrix(dtype){ .dok = dok_matrix };
    // Solve conjugate gradients
    var sparse_solver = CGNE(dtype){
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
    // Check the solution has converged
    try testing.expect(converged);
    // Check the error is low
    try testing.expectApproxEqAbs(
        0,
        try field.reduce_scalar_field_relative_error(dtype, &true_soln, &soln),
        10 * rel_tol,
    );
}
