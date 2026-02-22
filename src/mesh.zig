const std = @import("std");
const testing = std.testing;

const vector3 = @import("vector3.zig");
const node = @import("node.zig");
const face = @import("face.zig");
const element = @import("element.zig");

const Vec3 = vector3.Vector3;
const Node = node.Node;
const Face = face.Face;
const Element = element.Element;

pub fn Mesh(comptime T: type) type {
    return struct {
        const Self = @This();

        id: usize,
        nodes: ?[]Node(T) = null,
        faces: ?[]Face(T) = null,
        elements: ?[]Element(T) = null,
        owners: ?[]*Element(T) = null,
        neighbors: ?[]*Element(T) = null,
    };
}

test "test_mesh" {
    const dtype = f64;
    std.debug.print("\n", .{});
    var n_0 = Node(dtype){
        .id = 0,
        .vector = Vec3(dtype){ .x = 1.0, .y = 6.4, .z = 0.0 },
    };
    var n_1 = Node(dtype){
        .id = 1,
        .vector = Vec3(dtype){ .x = 0.0, .y = 4.0, .z = 0.0 },
    };
    var n_2 = Node(dtype){
        .id = 2,
        .vector = Vec3(dtype){ .x = 0.4, .y = 0.0, .z = 0.0 },
    };
    var n_3 = Node(dtype){
        .id = 3,
        .vector = Vec3(dtype){ .x = 2.0, .y = 0.2, .z = 0.0 },
    };
    var n_4 = Node(dtype){
        .id = 4,
        .vector = Vec3(dtype){ .x = 2.4, .y = 4.0, .z = 0.0 },
    };
    var n_5 = Node(dtype){
        .id = 5,
        .vector = Vec3(dtype){ .x = 1.0, .y = 3.0, .z = 1.0 },
    };

    var face_0_nodes = [_]*Node(dtype){ &n_0, &n_1, &n_2, &n_3, &n_4 };
    var f_0 = Face(dtype){ .id = 0, .nodes = &face_0_nodes };

    var face_1_nodes = [_]*Node(dtype){ &n_0, &n_1, &n_5 };
    var f_1 = Face(dtype){ .id = 1, .nodes = &face_1_nodes };

    var face_2_nodes = [_]*Node(dtype){ &n_1, &n_2, &n_5 };
    var f_2 = Face(dtype){ .id = 2, .nodes = &face_2_nodes };

    var face_3_nodes = [_]*Node(dtype){ &n_2, &n_3, &n_5 };
    var f_3 = Face(dtype){ .id = 3, .nodes = &face_3_nodes };

    var face_4_nodes = [_]*Node(dtype){ &n_3, &n_4, &n_5 };
    var f_4 = Face(dtype){ .id = 4, .nodes = &face_4_nodes };

    var face_5_nodes = [_]*Node(dtype){ &n_4, &n_0, &n_5 };
    var f_5 = Face(dtype){ .id = 5, .nodes = &face_5_nodes };

    try f_0.process_geometry();
    try f_1.process_geometry();
    try f_2.process_geometry();
    try f_3.process_geometry();
    try f_4.process_geometry();
    try f_5.process_geometry();

    var element_0_faces = [_]*Face(dtype){ &f_0, &f_1, &f_2, &f_3, &f_4, &f_5 };
    var e_0 = Element(dtype){ .id = 0, .faces = &element_0_faces };

    // std.debug.print("Processing e_0...\n", .{});
    try e_0.process_geometry(testing.allocator);
}
