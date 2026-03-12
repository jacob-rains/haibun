const std = @import("std");
const testing = std.testing;

const c = @cImport({
    @cInclude("regex.h");
});

const Allocator = std.mem.Allocator;

const vector3 = @import("vector3.zig");

const Vec3 = vector3.Vector3;
const Face = @import("face.zig").Face;
const Element = @import("element.zig").Element;
const Mesh = @import("mesh.zig").Mesh;

pub fn read_polymesh(mesh_dir: []const u8, allocator: Allocator, comptime T: type) Mesh(T) {
    const mesh = Mesh(T).init(allocator);
    std.debug.print("Mesh_dir: {s}\n", .{mesh_dir});
    return mesh;
}

test "test_read_polymesh" {
    const dtype = f64;
    std.debug.print("\n", .{});
    const mesh = read_polymesh("tmp", testing.allocator, dtype);
    mesh.print();
}

test "test_regex" {
    const reg = c.u_int32_t;
    std.debug.print("\ntest_regex:\n{}\n", .{reg});
}
