const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;

const Vec3 = @import("vector3.zig").Vector3;
const Face = @import("face.zig").Face;
const Element = @import("element.zig").Element;
const Mesh = @import("mesh.zig").Mesh;

pub fn plot_face(comptime T: type, file: *std.fs.File, mesh: Mesh(T), face: Face) !void {
    try file.writeAll(try std.fmt.allocPrint(mesh.allocator.?, "set object {} polygon from ", .{face.id}));
    for (0..,face.nodes) |i, node_i| {
        try file.writeAll(try std.fmt.allocPrint(mesh.allocator.?, "{}, {}, {}", .{
            mesh.nodes.?[node_i].x,
            mesh.nodes.?[node_i].y,
            mesh.nodes.?[node_i].z,
        }));
        if (i == face.nodes.len - 1) {
            try file.writeAll("\n");
            try file.writeAll(try std.fmt.allocPrint(mesh.allocator.?, "set object {} depthorder clip lw 2.0  dashtype solid fc  rgb \"gray\"  fillstyle  transparent solid 0.80 border rgb \"black\" ", .{face.id}));
        } else {
            try file.writeAll(" to ");
        }
    }
}

test "test_mesh_plot" {
    const dtype = f64;
    std.debug.print("\n", .{});
    const n_0 = Vec3(dtype){ .x = 1.0, .y = 6.4, .z = 0.0 };
    const n_1 = Vec3(dtype){ .x = 0.0, .y = 4.0, .z = 0.0 };
    const n_2 = Vec3(dtype){ .x = 0.4, .y = 0.0, .z = 0.0 };
    const n_3 = Vec3(dtype){ .x = 2.0, .y = 0.2, .z = 0.0 };
    const n_4 = Vec3(dtype){ .x = 2.4, .y = 4.0, .z = 0.0 };
    const n_5 = Vec3(dtype){ .x = 1.0, .y = 3.0, .z = 1.0 };

    var face_0_nodes = [_]usize{ 0, 1, 2, 3, 4 };
    const f_0 = Face{ .id = 0, .nodes = &face_0_nodes };

    var face_1_nodes = [_]usize{ 0, 1, 5 };
    const f_1 = Face{ .id = 1, .nodes = &face_1_nodes };

    var face_2_nodes = [_]usize{ 1, 2, 5 };
    const f_2 = Face{ .id = 2, .nodes = &face_2_nodes };

    var face_3_nodes = [_]usize{ 2, 3, 5 };
    const f_3 = Face{ .id = 3, .nodes = &face_3_nodes };

    var face_4_nodes = [_]usize{ 3, 4, 5 };
    const f_4 = Face{ .id = 4, .nodes = &face_4_nodes };

    var face_5_nodes = [_]usize{ 4, 0, 5 };
    const f_5 = Face{ .id = 5, .nodes = &face_5_nodes };

    var element_0_faces = [_]usize{ 0, 1, 2, 3, 4, 5 };
    const e_0 = Element{ .id = 0, .faces = &element_0_faces };

    var mesh_nodes = [_]Vec3(dtype){ n_0, n_1, n_2, n_3, n_4, n_5 };
    var mesh_faces = [_]Face{ f_0, f_1, f_2, f_3, f_4, f_5 };
    var mesh_elements = [_]Element{e_0};

    var mesh_0 = try Mesh(dtype).init(test_allocator);
    defer mesh_0.deinit();
    mesh_0.nodes = &mesh_nodes;
    mesh_0.faces = &mesh_faces;
    mesh_0.elements = &mesh_elements;

    mesh_0.print();

    var file: std.fs.File = try std.fs.cwd().createFile("face_0.gp", .{});
    defer file.close();
    try plot_face(dtype, &file, mesh_0, f_0);
}
