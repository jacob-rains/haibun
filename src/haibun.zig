pub const calculus = @import("calculus/calculus.zig");
pub const field = @import("field.zig");
pub const geometry = @import("geometry.zig");
pub const interpolate = @import("interpolate.zig");
pub const io = @import("io.zig");
pub const matrix = @import("matrix/matrix.zig");
pub const mesh = @import("mesh.zig");
pub const plot = @import("plot.zig");
pub const preconditioners = @import("preconditioners/preconditioners.zig");
pub const set = @import("set.zig");
pub const solvers = @import("solvers/solvers.zig");
pub const vector3 = @import("vector3.zig");

test {
    _ = calculus;
    _ = field;
    _ = geometry;
    _ = interpolate;
    _ = io;
    _ = matrix;
    _ = mesh;
    _ = plot;
    _ = preconditioners;
    _ = set;
    _ = solvers;
    _ = vector3;
}
