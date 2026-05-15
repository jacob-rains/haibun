//! solvers.zig: Defines the Solver interface that a sparse solver
//! must implement to be used to solve systems of equations during the solution
//! process.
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
const Allocator = std.mem.Allocator;

pub const bicg = @import("bicg.zig");
pub const bicgstab = @import("bicgstab.zig");
pub const cg = @import("cg.zig");
pub const cgne = @import("cgne.zig");

test {
    _ = cg;
    _ = cgne;
    _ = bicg;
    _ = bicgstab;
}

pub const BiCGStab = bicgstab.BiCGStab;
pub const CG = cg.CG;
pub const CGNE = cgne.CGNE;

const haibun = @import("../haibun.zig");
const matrix = haibun.matrix;
const field = haibun.field;
const SparseMatrix = matrix.SparseMatrix;

pub fn Solver(comptime T: type) type {
    return struct {
        ptr: *anyopaque,
        solver_fn: *const fn (
            ptr: *anyopaque,
            Allocator,
            SparseMatrix(T),
            []const T,
            []T,
        ) anyerror!bool,

        const Self = @This();

        pub fn solve(
            self: Self,
            allocator: Allocator,
            sparse_matrix: SparseMatrix(T),
            right_hand_side: []const T,
            solution: []T,
        ) !bool {
            return self.solver_fn(
                self.ptr,
                allocator,
                sparse_matrix,
                right_hand_side,
                solution,
            );
        }

        pub fn init(ptr: anytype) Solver(T) {
            const ptr_type = @TypeOf(ptr);
            const ptr_info = @typeInfo(ptr_type);

            const generator = struct {
                pub fn solve(
                    pointer: *anyopaque,
                    allocator: Allocator,
                    sparse_matrix: SparseMatrix(T),
                    right_hand_side: []const T,
                    solution: []T,
                ) !bool {
                    const self: ptr_type = @ptrCast(@alignCast(pointer));
                    return ptr_info.pointer.child.solve(
                        self,
                        allocator,
                        sparse_matrix,
                        right_hand_side,
                        solution,
                    );
                }
            };

            return .{
                .ptr = ptr,
                .solver_fn = generator.solve,
            };
        }
    };
}

test "test_sparse_solve" {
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
    // Check the solution has converged
    try testing.expect(converged);
    // Multiply solution by CSR matrix to see if it's close to rhs
    try csr_matrix.matvec(&soln, &product, .{});
    // Check the error is low
    try testing.expectApproxEqAbs(
        0,
        try field.reduce_scalar_field_relative_error(
            dtype,
            &rhs,
            &product,
        ),
        10 * rel_tol,
    );
}
