const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;

const Allocator = std.mem.Allocator;
const Vec3 = @import("vector3.zig").Vector3;
const Face = @import("face.zig").Face;
const Element = @import("element.zig").Element;
const Mesh = @import("mesh.zig").Mesh;

fn plot_face(comptime T: type, fmt_allocator: Allocator, file: *std.fs.File, mesh: *Mesh(T), face: Face) !void {
    try file.writeAll(try std.fmt.allocPrint(fmt_allocator, "set object {} polygon from ", .{face.id + 1}));
    for (face.nodes) |node_i| {
        try file.writeAll(try std.fmt.allocPrint(fmt_allocator, "{}, {}, {} to ", .{
            mesh.nodes.?[node_i].x,
            mesh.nodes.?[node_i].y,
            mesh.nodes.?[node_i].z,
        }));
    }
    try file.writeAll(try std.fmt.allocPrint(fmt_allocator, "{}, {}, {}\n", .{
        mesh.nodes.?[face.nodes[0]].x,
        mesh.nodes.?[face.nodes[0]].y,
        mesh.nodes.?[face.nodes[0]].z,
    }));
    try file.writeAll(try std.fmt.allocPrint(fmt_allocator, "set object {} depthorder clip lw 2.0 dashtype solid fc rgb \"gray\" fillstyle transparent solid 0.80 border rgb \"black\"\n", .{face.id + 1}));
}

fn mesh_extents(comptime T: type, mesh: Mesh(T)) struct {
    lower_bound: Vec3(T),
    upper_bound: Vec3(T),
} {
    var lower_bound = mesh.nodes.?[0];
    var upper_bound = mesh.nodes.?[0];
    for (mesh.nodes.?) |node_i| {
        lower_bound.x = @min(lower_bound.x, node_i.x);
        lower_bound.y = @min(lower_bound.y, node_i.y);
        lower_bound.z = @min(lower_bound.z, node_i.z);

        upper_bound.x = @max(upper_bound.x, node_i.x);
        upper_bound.y = @max(upper_bound.y, node_i.y);
        upper_bound.z = @max(upper_bound.z, node_i.z);
    }
    return .{
        .lower_bound = lower_bound,
        .upper_bound = upper_bound,
    };
}

pub fn plot_mesh(comptime T: type, file: *std.fs.File, mesh: *Mesh(T), fmt_allocator: Allocator) !void {
    for (mesh.faces.?) |face_i| {
        try plot_face(T, fmt_allocator, file, mesh, face_i);
    }
    const extents = mesh_extents(T, mesh.*);
    try file.writeAll("set style data lines\n");
    try file.writeAll("set title \"Mesh\"\n");
    try file.writeAll(try std.fmt.allocPrint(fmt_allocator, "set xrange [ {} : {} ] noreverse nowriteback\n", .{
        extents.lower_bound.x,
        extents.upper_bound.x,
    }));
    try file.writeAll(try std.fmt.allocPrint(fmt_allocator, "set yrange [ {} : {} ] noreverse nowriteback\n", .{
        extents.lower_bound.y,
        extents.upper_bound.y,
    }));
    try file.writeAll(try std.fmt.allocPrint(fmt_allocator, "set zrange [ {} : {} ] noreverse nowriteback\n", .{
        extents.lower_bound.z,
        extents.upper_bound.z,
    }));
    try file.writeAll("unset label\n");
    try file.writeAll("unset key\n");
    try file.writeAll("splot -10\n");
}

test "test_mesh_0_plot" {
    const dtype = f64;
    std.debug.print("\n", .{});
    const n_0 = Vec3(dtype){ .x = 0.0, .y = 0.0, .z = 1.0 };
    const n_1 = Vec3(dtype){ .x = 1.2, .y = 0.4, .z = 1.0 };
    const n_2 = Vec3(dtype){ .x = 1.0, .y = 1.0, .z = 1.0 };
    const n_3 = Vec3(dtype){ .x = 2.0, .y = 0.1, .z = 1.0 };
    const n_4 = Vec3(dtype){ .x = 0.0, .y = 0.0, .z = 0.0 };
    const n_5 = Vec3(dtype){ .x = 1.2, .y = 0.4, .z = 0.0 };
    const n_6 = Vec3(dtype){ .x = 1.0, .y = 1.0, .z = 0.0 };
    const n_7 = Vec3(dtype){ .x = 2.0, .y = 0.1, .z = 0.0 };

    var face_0_nodes = [_]usize{ 0, 1, 2 };
    const f_0 = Face{ .id = 0, .nodes = &face_0_nodes };

    var face_1_nodes = [_]usize{ 4, 6, 5 };
    const f_1 = Face{ .id = 1, .nodes = &face_1_nodes };

    var face_2_nodes = [_]usize{ 0, 2, 6, 4 };
    const f_2 = Face{ .id = 2, .nodes = &face_2_nodes };

    var face_3_nodes = [_]usize{ 0, 4, 5, 1 };
    const f_3 = Face{ .id = 3, .nodes = &face_3_nodes };

    var face_4_nodes = [_]usize{ 1, 5, 6, 2 };
    const f_4 = Face{ .id = 4, .nodes = &face_4_nodes };

    var face_5_nodes = [_]usize{ 1, 3, 2 };
    const f_5 = Face{ .id = 5, .nodes = &face_5_nodes };

    var face_6_nodes = [_]usize{ 5, 6, 7 };
    const f_6 = Face{ .id = 6, .nodes = &face_6_nodes };

    var face_7_nodes = [_]usize{ 2, 3, 7, 6 };
    const f_7 = Face{ .id = 7, .nodes = &face_7_nodes };

    var face_8_nodes = [_]usize{ 1, 5, 7, 3 };
    const f_8 = Face{ .id = 8, .nodes = &face_8_nodes };

    var element_0_faces = [_]usize{ 0, 1, 2, 3, 4 };
    const e_0 = Element{ .id = 0, .faces = &element_0_faces };

    var element_1_faces = [_]usize{ 4, 5, 6, 7, 8 };
    const e_1 = Element{ .id = 1, .faces = &element_1_faces };

    var mesh_nodes = [_]Vec3(dtype){ n_0, n_1, n_2, n_3, n_4, n_5, n_6, n_7 };
    var mesh_faces = [_]Face{ f_0, f_1, f_2, f_3, f_4, f_5, f_6, f_7, f_8 };
    var mesh_elements = [_]Element{ e_0, e_1 };

    var mesh = Mesh(dtype).init(test_allocator);
    defer mesh.deinit();
    try mesh.init_nodes(mesh_nodes.len);
    try mesh.init_faces(mesh_faces.len);
    try mesh.init_elements(mesh_elements.len);
    @memcpy(mesh.nodes.?, &mesh_nodes);
    @memcpy(mesh.faces.?, &mesh_faces);
    @memcpy(mesh.elements.?, &mesh_elements);

    mesh.print();

    var arena = std.heap.ArenaAllocator.init(test_allocator);
    defer arena.deinit();
    const fmt_allocator = arena.allocator();

    var file: std.fs.File = try std.fs.cwd().createFile("mesh_0.gp", .{});
    defer file.close();
    try plot_mesh(dtype, &file, &mesh, fmt_allocator);
}

test "test_mesh_1_plot" {
    const dtype = f64;
    std.debug.print("\n", .{});

    // Define nodes
    const n_0 = Vec3(dtype){ .x = 0, .y = 1, .z = 1 };
    const n_1 = Vec3(dtype){ .x = 0.5, .y = 3, .z = 1 };
    const n_2 = Vec3(dtype){ .x = 2.5, .y = 4, .z = 1 };
    const n_3 = Vec3(dtype){ .x = 3.5, .y = 1.5, .z = 1 };
    const n_4 = Vec3(dtype){ .x = 2, .y = 0, .z = 1 };
    const n_5 = Vec3(dtype){ .x = 6.75, .y = 5, .z = 1 };
    const n_6 = Vec3(dtype){ .x = 0, .y = 1, .z = 0 };
    const n_7 = Vec3(dtype){ .x = 0.5, .y = 3, .z = 0 };
    const n_8 = Vec3(dtype){ .x = 2.5, .y = 4, .z = 0 };
    const n_9 = Vec3(dtype){ .x = 3.5, .y = 1.5, .z = 0 };
    const n_10 = Vec3(dtype){ .x = 2, .y = 0, .z = 0 };
    const n_11 = Vec3(dtype){ .x = 6.75, .y = 5, .z = 0 };

    // Define faces
    var face_0_nodes = [_]usize{ 2, 3, 9, 8 };
    const f_0 = Face{ .id = 0, .nodes = &face_0_nodes };

    // 5(0 4 3 2 1)
    var face_1_nodes = [_]usize{ 0, 4, 3, 2, 1 };
    const f_1 = Face{ .id = 1, .nodes = &face_1_nodes };

    // 3(2 3 5)
    var face_2_nodes = [_]usize{ 2, 3, 5 };
    const f_2 = Face{ .id = 2, .nodes = &face_2_nodes };

    // 4(0 1 7 6)
    var face_3_nodes = [_]usize{ 0, 1, 7, 6 };
    const f_3 = Face{ .id = 3, .nodes = &face_3_nodes };

    // 4(1 2 8 7)
    var face_4_nodes = [_]usize{ 1, 2, 8, 7 };
    const f_4 = Face{ .id = 4, .nodes = &face_4_nodes };

    // 4(3 4 10 9)
    var face_5_nodes = [_]usize{ 3, 4, 10, 9 };
    const f_5 = Face{ .id = 5, .nodes = &face_5_nodes };

    // 4(4 0 6 10)
    var face_6_nodes = [_]usize{ 4, 0, 6, 10 };
    const f_6 = Face{ .id = 6, .nodes = &face_6_nodes };

    // 4(5 3 9 11)
    var face_7_nodes = [_]usize{ 5, 3, 9, 11 };
    const f_7 = Face{ .id = 7, .nodes = &face_7_nodes };

    // 4(2 5 11 8)
    var face_8_nodes = [_]usize{ 2, 5, 11, 8 };
    const f_8 = Face{ .id = 8, .nodes = &face_8_nodes };

    // 5(6 7 8 9 10)
    var face_9_nodes = [_]usize{ 6, 7, 8, 9, 10 };
    const f_9 = Face{ .id = 9, .nodes = &face_9_nodes };

    // 3(11 9 8)
    var face_10_nodes = [_]usize{ 11, 9, 8 };
    const f_10 = Face{ .id = 10, .nodes = &face_10_nodes };

    // Define elements
    // One way to do it
    var element_0_faces = [_]usize{ 0, 1, 3, 4, 5, 6, 9 };
    const e_0 = Element{ .id = 0, .faces = &element_0_faces };

    var element_1_faces = [_]usize{ 2, 7, 8, 10 };
    const e_1 = Element{ .id = 1, .faces = &element_1_faces };

    var mesh_nodes = [_]Vec3(dtype){ n_0, n_1, n_2, n_3, n_4, n_5, n_6, n_7, n_8, n_9, n_10, n_11 };
    var mesh_faces = [_]Face{ f_0, f_1, f_2, f_3, f_4, f_5, f_6, f_7, f_8, f_9, f_10 };
    var mesh_elements = [_]Element{ e_0, e_1 };

    var mesh = Mesh(dtype).init(test_allocator);
    defer mesh.deinit();
    try mesh.init_nodes(mesh_nodes.len);
    try mesh.init_faces(mesh_faces.len);
    try mesh.init_elements(mesh_elements.len);
    @memcpy(mesh.nodes.?, &mesh_nodes);
    @memcpy(mesh.faces.?, &mesh_faces);
    @memcpy(mesh.elements.?, &mesh_elements);

    var arena = std.heap.ArenaAllocator.init(test_allocator);
    defer arena.deinit();
    const fmt_allocator = arena.allocator();

    var file: std.fs.File = try std.fs.cwd().createFile("mesh_1.gp", .{});
    defer file.close();
    try plot_mesh(dtype, &file, &mesh, fmt_allocator);
}
