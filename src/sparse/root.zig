pub const matrix = @import("matrix/root.zig");
pub const preconditioner = @import("preconditioner.zig");
pub const solver = @import("solver.zig");

test {
    _ = matrix;
    _ = preconditioner;
    _ = solver;
}
