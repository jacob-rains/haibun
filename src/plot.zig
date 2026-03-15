const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;
const Allocator = std.mem.Allocator;

const Vec3 = @import("vector3.zig").Vector3;
const Face = @import("face.zig").Face;
const Element = @import("element.zig").Element;
const Mesh = @import("mesh.zig").Mesh;

/// Plots a given face as a 3D polygon in gnuplot format and saves to given file
fn plot_face(comptime T: type, fmt_allocator: Allocator, file: *std.fs.File, mesh: Mesh(T), face: Face) !void {
    try file.writeAll(try std.fmt.allocPrint(fmt_allocator, "set object {} polygon from ", .{face.id + 1}));
    for (face.nodes) |node_id| {
        try file.writeAll(try std.fmt.allocPrint(fmt_allocator, "{}, {}, {} to ", .{
            mesh.nodes.?[node_id].x,
            mesh.nodes.?[node_id].y,
            mesh.nodes.?[node_id].z,
        }));
    }
    try file.writeAll(try std.fmt.allocPrint(fmt_allocator, "{}, {}, {}\n", .{
        mesh.nodes.?[face.nodes[0]].x,
        mesh.nodes.?[face.nodes[0]].y,
        mesh.nodes.?[face.nodes[0]].z,
    }));
    try file.writeAll(try std.fmt.allocPrint(fmt_allocator, "set object {} depthorder clip lw 2.0 dashtype solid fc rgb \"gray\" fillstyle transparent solid 0.80 border rgb \"black\"\n", .{face.id + 1}));
}

/// Computes the box extents for a given mesh
fn mesh_extents(comptime T: type, mesh: Mesh(T)) struct {
    lower_bound: Vec3(T),
    upper_bound: Vec3(T),
} {
    var lower_bound = mesh.nodes.?[0];
    var upper_bound = mesh.nodes.?[0];
    for (mesh.nodes.?) |node| {
        lower_bound.x = @min(lower_bound.x, node.x);
        lower_bound.y = @min(lower_bound.y, node.y);
        lower_bound.z = @min(lower_bound.z, node.z);

        upper_bound.x = @max(upper_bound.x, node.x);
        upper_bound.y = @max(upper_bound.y, node.y);
        upper_bound.z = @max(upper_bound.z, node.z);
    }
    return .{
        .lower_bound = lower_bound,
        .upper_bound = upper_bound,
    };
}

/// Plots all faces of a given mesh in gnuplot format
pub fn plot_mesh(comptime T: type, file: *std.fs.File, mesh: Mesh(T), fmt_allocator: Allocator) !void {
    const extents = mesh_extents(T, mesh);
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
    for (mesh.faces.?) |face| {
        try plot_face(T, fmt_allocator, file, mesh, face);
    }
    try file.writeAll("splot -10\n");
}

test "test_mesh_0_plot" {
    const dtype = f64;
    const n_0 = Vec3(dtype){ .x = 0.0, .y = 0.0, .z = 1.0 };
    const n_1 = Vec3(dtype){ .x = 1.2, .y = 0.4, .z = 1.0 };
    const n_2 = Vec3(dtype){ .x = 1.0, .y = 1.0, .z = 1.0 };
    const n_3 = Vec3(dtype){ .x = 2.0, .y = 0.1, .z = 1.0 };
    const n_4 = Vec3(dtype){ .x = 0.0, .y = 0.0, .z = 0.0 };
    const n_5 = Vec3(dtype){ .x = 1.2, .y = 0.4, .z = 0.0 };
    const n_6 = Vec3(dtype){ .x = 1.0, .y = 1.0, .z = 0.0 };
    const n_7 = Vec3(dtype){ .x = 2.0, .y = 0.1, .z = 0.0 };

    const f_0 = Face{ .id = 4, .nodes = &[_]usize{ 1, 5, 6, 2 } };
    const f_1 = Face{ .id = 1, .nodes = &[_]usize{ 4, 6, 5 } };
    const f_2 = Face{ .id = 2, .nodes = &[_]usize{ 0, 2, 6, 4 } };
    const f_3 = Face{ .id = 3, .nodes = &[_]usize{ 0, 4, 5, 1 } };
    const f_4 = Face{ .id = 0, .nodes = &[_]usize{ 0, 1, 2 } };
    const f_5 = Face{ .id = 5, .nodes = &[_]usize{ 1, 3, 2 } };
    const f_6 = Face{ .id = 6, .nodes = &[_]usize{ 5, 6, 7 } };
    const f_7 = Face{ .id = 7, .nodes = &[_]usize{ 2, 3, 7, 6 } };
    const f_8 = Face{ .id = 8, .nodes = &[_]usize{ 1, 5, 7, 3 } };

    const e_0 = Element{ .id = 0, .faces = &[_]usize{ 0, 1, 2, 3, 4 } };
    const e_1 = Element{ .id = 1, .faces = &[_]usize{ 0, 5, 6, 7, 8 } };

    var mesh = Mesh(dtype).init(test_allocator);
    defer mesh.deinit();
    try mesh.set_nodes(&[_]Vec3(dtype){ n_0, n_1, n_2, n_3, n_4, n_5, n_6, n_7 });
    try mesh.set_faces(&[_]Face{ f_0, f_1, f_2, f_3, f_4, f_5, f_6, f_7, f_8 });
    try mesh.set_elements(&[_]Element{ e_0, e_1 });
    try mesh.set_owners(&[_]usize{ 0, 0, 0, 0, 1, 1, 1, 1 });
    try mesh.set_neighbors(&[_]usize{1});

    // mesh.print();

    var arena = std.heap.ArenaAllocator.init(test_allocator);
    defer arena.deinit();
    const fmt_allocator = arena.allocator();

    var file: std.fs.File = try std.fs.cwd().createFile("mesh_0.gp", .{});
    defer file.close();
    try plot_mesh(dtype, &file, mesh, fmt_allocator);
}

test "test_mesh_1_plot" {
    const dtype = f64;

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
    const f_0 = Face{ .id = 0, .nodes = &[_]usize{ 2, 3, 9, 8 } };
    // 5(0 4 3 2 1)
    const f_1 = Face{ .id = 1, .nodes = &[_]usize{ 0, 4, 3, 2, 1 } };
    // 3(2 3 5)
    const f_2 = Face{ .id = 2, .nodes = &[_]usize{ 2, 3, 5 } };
    // 4(0 1 7 6)
    const f_3 = Face{ .id = 3, .nodes = &[_]usize{ 0, 1, 7, 6 } };
    // 4(1 2 8 7)
    const f_4 = Face{ .id = 4, .nodes = &[_]usize{ 1, 2, 8, 7 } };
    // 4(3 4 10 9)
    const f_5 = Face{ .id = 5, .nodes = &[_]usize{ 3, 4, 10, 9 } };
    // 4(4 0 6 10)
    const f_6 = Face{ .id = 6, .nodes = &[_]usize{ 4, 0, 6, 10 } };
    // 4(5 3 9 11)
    const f_7 = Face{ .id = 7, .nodes = &[_]usize{ 5, 3, 9, 11 } };
    // 4(2 5 11 8)
    const f_8 = Face{ .id = 8, .nodes = &[_]usize{ 2, 5, 11, 8 } };
    // 5(6 7 8 9 10)
    const f_9 = Face{ .id = 9, .nodes = &[_]usize{ 6, 7, 8, 9, 10 } };
    // 3(11 9 8)
    const f_10 = Face{ .id = 10, .nodes = &[_]usize{ 11, 9, 8 } };

    // Define elements
    const e_0 = Element{ .id = 0, .faces = &[_]usize{ 0, 1, 3, 4, 5, 6, 9 } };
    const e_1 = Element{ .id = 1, .faces = &[_]usize{ 2, 7, 8, 10 } };

    var mesh = Mesh(dtype).init(test_allocator);
    defer mesh.deinit();
    try mesh.set_nodes(&[_]Vec3(dtype){ n_0, n_1, n_2, n_3, n_4, n_5, n_6, n_7, n_8, n_9, n_10, n_11 });
    try mesh.set_faces(&[_]Face{ f_0, f_1, f_2, f_3, f_4, f_5, f_6, f_7, f_8, f_9, f_10 });
    try mesh.set_elements(&[_]Element{ e_0, e_1 });
    try mesh.set_owners(&[_]usize{ 0, 0, 1, 0, 0, 0, 0, 1, 1, 0, 1 });
    try mesh.set_neighbors(&[_]usize{1});

    var arena = std.heap.ArenaAllocator.init(test_allocator);
    defer arena.deinit();
    const fmt_allocator = arena.allocator();

    var file: std.fs.File = try std.fs.cwd().createFile("mesh_1.gp", .{});
    defer file.close();
    try plot_mesh(dtype, &file, mesh, fmt_allocator);
}
