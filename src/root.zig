pub const explicit = @import("explicit.zig");
pub const field = @import("field.zig");
pub const geometry = @import("geometry.zig");
pub const implicit = @import("implicit.zig");
pub const interpolate = @import("interpolate.zig");
pub const io = @import("io.zig");
pub const matrix = @import("matrix/root.zig");
pub const mesh = @import("mesh.zig");
pub const plot = @import("plot.zig");
pub const preconds = @import("preconditioners/root.zig");
pub const set = @import("set.zig");
pub const solvers = @import("solvers/solver.zig");
pub const vector3 = @import("vector3.zig");

test {
    _ = explicit;
    _ = field;
    _ = geometry;
    _ = implicit;
    _ = interpolate;
    _ = io;
    _ = matrix;
    _ = mesh;
    _ = plot;
    _ = preconds;
    _ = set;
    _ = vector3;
}
