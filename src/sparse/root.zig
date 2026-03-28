const std = @import("std");
const Allocator = std.mem.Allocator;
const AutoArrayHashMap = std.AutoArrayHashMap;

pub const matrix = @import("matrix/root.zig");
pub const solver = @import("solver.zig");

pub const DOKMatrix = matrix.dok.DOKMatrix;
pub const DOKIndex = matrix.dok.DOKIndex;

test {
    _ = matrix;
    _ = solver;
}
