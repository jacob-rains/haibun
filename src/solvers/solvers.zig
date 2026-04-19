const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;
const Allocator = std.mem.Allocator;

pub const bicgstab = @import("bicgstab.zig");
pub const cg = @import("cg.zig");
pub const cgne = @import("cgne.zig");

const haibun = @import("../haibun.zig");
const matrix = haibun.matrix;
const field = haibun.field;
const SparseMatrix = matrix.SparseMatrix;

pub const SparseSolver = union(enum) {
    CG,
    CGN,
    BiCGStab,
};

pub fn SparseSolverOptions(comptime T: type) type {
    return struct {
        max_iterations: usize = 1000,
        relative_tolerance: T = 1e-8,
        solver: SparseSolver = .BiCGStab,
        n_threads: usize = 1,
    };
}

pub fn sparse_solve(
    comptime T: type,
    allocator: Allocator,
    sparse_matrix: SparseMatrix(T),
    right_hand_side: []const T,
    solution: []T,
    opts: SparseSolverOptions(T),
) !bool {
    return switch (opts.solver) {
        .CG => try cg.sparse_solve_cg(
            T,
            allocator,
            sparse_matrix,
            right_hand_side,
            solution,
            opts.relative_tolerance,
            opts.max_iterations,
        ),
        .CGN => try cgne.sparse_solve_cgne(
            T,
            allocator,
            sparse_matrix,
            right_hand_side,
            solution,
            opts.relative_tolerance,
            opts.max_iterations,
        ),
        .BiCGStab => try bicgstab.sparse_solve_bicgstab(
            T,
            allocator,
            sparse_matrix,
            right_hand_side,
            solution,
            opts.relative_tolerance,
            opts.max_iterations,
        ),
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
        DOKMatrix(dtype).init(test_allocator, num_rows, num_cols);
    defer dok_matrix.deinit();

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
        try dok_matrix.set(.{ .row = i, .col = i - 1 }, -1);
        try dok_matrix.set(.{ .row = i - 1, .col = i }, 1);
        try dok_matrix.set(.{ .row = i, .col = i }, 2);
    }

    var csr_matrix = try matrix.convert.dok_to_csr(
        dtype,
        test_allocator,
        &dok_matrix,
    );
    defer csr_matrix.deinit(test_allocator);

    const sparse_matrix = SparseMatrix(dtype){ .csr = csr_matrix };
    // Solve conjugate gradients
    const converged =
        try sparse_solve(dtype, test_allocator, sparse_matrix, &rhs, &soln, .{
            .max_iterations = max_iter,
            .relative_tolerance = rel_tol,
            .solver = .BiCGStab,
        });
    // Check the solution has converged
    try testing.expect(converged);
    // Multiply solution by CSR matrix to see if it's close to rhs
    try csr_matrix.matvec(false, &soln, &product);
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
