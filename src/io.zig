const std = @import("std");
const c = @cImport({
    @cInclude("regex.h");
});

const Allocator = std.mem.Allocator;

const vector3 = @import("vector3.zig");

const Vec3 = vector3.Vector3;
const Face = @import("face.zig").Face;
const Element = @import("element.zig").Element;
const Mesh = @import("mesh.zig").Mesh;

// pub fn read_polymesh(mesh_dir: []const u8, allocator: Allocator, comptime T: type,) Mesh(T) {}

test "test_regex" {
    const reg = c.u_int32_t;
    std.debug.print("\ntest_regex:\n{}\n", .{reg});
}
