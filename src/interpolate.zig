const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;

const field = @import("field.zig");
const vector3 = @import("vector3.zig");

const Vec3 = @import("vector3.zig").Vector3;
const Face = @import("mesh.zig").Face;
const Element = @import("mesh.zig").Element;
const Mesh = @import("mesh.zig").Mesh;

// pub fn interpolate_field_to_faces(comptime T: type, )
