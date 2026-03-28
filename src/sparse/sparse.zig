const std = @import("std");
const Allocator = std.mem.Allocator;
const AutoArrayHashMap = std.AutoArrayHashMap;

pub const dok = @import("dokmatrix.zig");
pub const DOKMatrix = dok.DOKMatrix;
pub const DOKIndex = dok.DOKIndex;

test {
    _ = dok;
}
