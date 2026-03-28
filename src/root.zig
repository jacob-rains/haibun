pub const calculus = @import("calculus.zig");
pub const field = @import("field.zig");
pub const geometry = @import("geometry.zig");
pub const interpolate = @import("interpolate.zig");
pub const io = @import("io.zig");
pub const mesh = @import("mesh.zig");
pub const plot = @import("plot.zig");
pub const set = @import("set.zig");
pub const sparse = @import("sparse/sparse.zig");
pub const vector3 = @import("vector3.zig");

test {
    _ = calculus;
    _ = field;
    _ = geometry;
    _ = interpolate;
    _ = io;
    _ = mesh;
    _ = plot;
    _ = set;
    _ = sparse;
    _ = vector3;
}
