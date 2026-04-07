//! By convention, main.zig is where your main function lives in the case that
//! you are building an executable. If you are making a library, the convention
//! is to delete this file and start with root.zig instead.
const std = @import("std");
/// This imports the separate module containing `root.zig`.
/// Take a look in `build.zig` for details.
const zfvm = @import("ZFVM");
const Mesh = zfvm.mesh.Mesh;

pub fn main() !void {
    std.debug.print("Hello, world!\n", .{});
}
