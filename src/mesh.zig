const std = @import("std");
const testing = std.testing;

const vector3 = @import("vector3.zig");
const face = @import("face.zig");
const element = @import("element.zig");

const Vec3 = vector3.Vector3;
const Face = face.Face;
const Element = element.Element;

pub fn Mesh(comptime T: type) type {
    return struct {
        const Self = @This();

        id: usize,
        nodes: ?[]Vec3(T) = null,
        faces: ?[]Face = null,
        elements: ?[]Element = null,
        owners: ?[]usize = null,
        neighbors: ?[]usize = null,
    };
}

test "test_mesh" {
    const dtype = f64;
    std.debug.print("\n", .{});
    var n_0 = Vec3(dtype){ .x = 1.0, .y = 6.4, .z = 0.0 };
    var n_1 = Vec3(dtype){ .x = 0.0, .y = 4.0, .z = 0.0 };
    var n_2 = Vec3(dtype){ .x = 0.4, .y = 0.0, .z = 0.0 };
    var n_3 = Vec3(dtype){ .x = 2.0, .y = 0.2, .z = 0.0 };
    var n_4 = Vec3(dtype){ .x = 2.4, .y = 4.0, .z = 0.0 };
    var n_5 = Vec3(dtype){ .x = 1.0, .y = 3.0, .z = 1.0 };

    var face_0_nodes = [_]usize{ 0, 1, 2, 3, 4 };
    var f_0 = Face{ .id = 0, .nodes = &face_0_nodes };

    var face_1_nodes = [_]usize{ 0, 1, 5 };
    var f_1 = Face{ .id = 1, .nodes = &face_1_nodes };

    var face_2_nodes = [_]usize{ 1, 2, 5 };
    var f_2 = Face{ .id = 2, .nodes = &face_2_nodes };

    var face_3_nodes = [_]usize{ 2, 3, 5 };
    var f_3 = Face{ .id = 3, .nodes = &face_3_nodes };

    var face_4_nodes = [_]usize{ 3, 4, 5 };
    var f_4 = Face{ .id = 4, .nodes = &face_4_nodes };

    var face_5_nodes = [_]usize{ 4, 0, 5 };
    var f_5 = Face{ .id = 5, .nodes = &face_5_nodes };

    var element_0_faces = [_]usize{ 0, 1, 2, 3, 4, 5 };
    var e_0 = Element{ .id = 0, .faces = &element_0_faces };
}
