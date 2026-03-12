const std = @import("std");

const Allocator = std.mem.Allocator;

const vector3 = @import("vector3.zig");

const Vec3 = vector3.Vector3;
const Face = @import("face.zig").Face;
const Element = @import("element.zig").Element;
const Mesh = @import("mesh.zig").Mesh;

// pub fn read_polymesh(comptime T: type, allocator: Allocator, mesh_dir: []const u8) Mesh(T) {}
