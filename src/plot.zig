const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;
const Allocator = std.mem.Allocator;

const Vec3 = @import("vector3.zig").Vector3;
const Face = @import("mesh.zig").Face;
const Mesh = @import("mesh.zig").Mesh;

/// Plots a given face as a 3D polygon in gnuplot format and saves to given file
fn plot_face(
    comptime T: type,
    fmt_buf: []u8,
    file: *std.fs.File,
    mesh: Mesh(T),
    face: Face,
) !void {
    try file.writeAll(try std.fmt.bufPrint(
        fmt_buf,
        "set object {} polygon from ",
        .{face.id + 1},
    ));
    for (face.nodes) |node_id| {
        try file.writeAll(try std.fmt.bufPrint(fmt_buf, "{}, {}, {} to ", .{
            mesh.nodes.?[node_id].x,
            mesh.nodes.?[node_id].y,
            mesh.nodes.?[node_id].z,
        }));
    }
    try file.writeAll(try std.fmt.bufPrint(fmt_buf, "{}, {}, {}\n", .{
        mesh.nodes.?[face.nodes[0]].x,
        mesh.nodes.?[face.nodes[0]].y,
        mesh.nodes.?[face.nodes[0]].z,
    }));
    try file.writeAll("set object");
    try file.writeAll(try std.fmt.bufPrint(fmt_buf, " {} ", .{face.id + 1}));
    try file.writeAll("depthorder clip lw 2.0 dashtype solid fc rgb \"gray\" ");
    try file.writeAll("fillstyle transparent solid 0.80 border rgb \"black\"\n");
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
pub fn plot_mesh(comptime T: type, file: *std.fs.File, mesh: Mesh(T)) !void {
    const extents = mesh_extents(T, mesh);
    var fmt_buf: [128]u8 = undefined;
    try file.writeAll("set style data lines\n");
    try file.writeAll("set title \"Mesh\"\n");
    try file.writeAll("set xrange");
    try file.writeAll(try std.fmt.bufPrint(&fmt_buf, " [ {} : {} ] ", .{
        extents.lower_bound.x,
        extents.upper_bound.x,
    }));
    try file.writeAll("noreverse nowriteback\n");
    try file.writeAll("set yrange ");
    try file.writeAll(try std.fmt.bufPrint(&fmt_buf, " [ {} : {} ] ", .{
        extents.lower_bound.y,
        extents.upper_bound.y,
    }));
    try file.writeAll("noreverse nowriteback\n");
    try file.writeAll("set zrange ");
    try file.writeAll(try std.fmt.bufPrint(&fmt_buf, " [ {} : {} ] ", .{
        extents.lower_bound.z,
        extents.upper_bound.z,
    }));
    try file.writeAll("noreverse nowriteback\n");
    try file.writeAll("unset label\n");
    try file.writeAll("unset key\n");
    for (mesh.faces.?) |face| {
        try plot_face(T, &fmt_buf, file, mesh, face);
    }
    try file.writeAll("splot -10\n");
}

test "test_plot_triangles" {
    const Element = @import("mesh.zig").Element;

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

    var mesh = try Mesh(dtype).init(test_allocator);
    defer mesh.deinit();
    try mesh.set_nodes(
        &[_]Vec3(dtype){ n_0, n_1, n_2, n_3, n_4, n_5, n_6, n_7 },
    );
    try mesh.set_faces(
        &[_]Face{ f_0, f_1, f_2, f_3, f_4, f_5, f_6, f_7, f_8 },
    );
    try mesh.set_elements(&[_]Element{ e_0, e_1 });
    try mesh.set_owners(&[_]usize{ 0, 0, 0, 0, 1, 1, 1, 1 });
    try mesh.set_neighbors(&[_]usize{1});
    mesh.process_connectivity();

    var file: std.fs.File = try std.fs.cwd().createFile(
        "test-outputs/triangles.gp",
        .{},
    );
    defer file.close();
    try plot_mesh(dtype, &file, mesh);
}

test "test_plot_nonorthogonal" {
    const io = @import("io.zig");

    const dtype = f64;

    var mesh = try io.read_json_mesh(
        dtype,
        test_allocator,
        "test-inputs/meshes/json/nonorthogonal.json",
    );
    defer mesh.deinit();
    mesh.process_connectivity();

    var file: std.fs.File = try std.fs.cwd().createFile(
        "test-outputs/nonorthogonal.gp",
        .{},
    );
    defer file.close();
    try plot_mesh(dtype, &file, mesh);
}

test "test_plot_laplace_square" {
    const io = @import("io.zig");

    const dtype = f64;
    var mesh = try io.read_json_mesh(
        dtype,
        test_allocator,
        "test-inputs/meshes/json/laplace_square.json",
    );
    defer mesh.deinit();
    mesh.process_connectivity();

    var file: std.fs.File = try std.fs.cwd().createFile(
        "test-outputs/laplace_square.gp",
        .{},
    );
    defer file.close();
    try plot_mesh(dtype, &file, mesh);
}

test "test_plot_elbow" {
    const io = @import("io.zig");

    const dtype = f64;
    var mesh = try io.read_json_mesh(
        dtype,
        test_allocator,
        "test-inputs/meshes/json/elbow.json",
    );
    defer mesh.deinit();
    mesh.process_connectivity();

    var file: std.fs.File = try std.fs.cwd().createFile(
        "test-outputs/elbow.gp",
        .{},
    );
    defer file.close();
    try plot_mesh(dtype, &file, mesh);
}

test "test_plot_square_elbow" {
    const io = @import("io.zig");

    const dtype = f64;
    var mesh = try io.read_json_mesh(
        dtype,
        test_allocator,
        "test-inputs/meshes/json/square_elbow.json",
    );
    defer mesh.deinit();
    mesh.process_connectivity();

    var file: std.fs.File = try std.fs.cwd().createFile(
        "test-outputs/square_elbow.gp",
        .{},
    );
    defer file.close();
    try plot_mesh(dtype, &file, mesh);
}
