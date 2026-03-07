const std = @import("std");
const Allocator = std.mem.Allocator;
const testing = std.testing;

const vector3 = @import("vector3.zig");

const Vec3 = vector3.Vector3;
const Element = @import("element.zig").Element;
const Face = @import("face.zig").Face;
const Mesh = @import("mesh.zig").Mesh;
const Set = @import("set.zig").Set;

const dot = vector3.dot;
const cross = vector3.cross;
const norm = vector3.norm;

pub const MissingField = error{ Area, Normal, Centroid, Nodes };

// Face geometry

/// Computes the area of a triangle defined by v_1, v_2, v_3
fn triangle_area(comptime T: type, v_1: Vec3(T), v_2: Vec3(T), v_3: Vec3(T)) Vec3(T) {
    // return 0.5*[(v_2 - v_1) x (v_3 - v_1)]
    return 0.5 * cross(T, v_2.sub(v_1), v_3.sub(v_1));
}

/// Computes the centroid of a triangle defined by v_1, v_2, v_3
fn triangle_centroid(comptime T: type, v_1: Vec3(T), v_2: Vec3(T), v_3: Vec3(T)) Vec3(T) {
    // return (v_1 + v_2 + v_3) / 3
    return (v_1.add(v_2).add(v_3)).scale(1.0 / 3.0);
}

fn face_center(comptime T: type, mesh: Mesh, face: Face) !Vec3(T) {
    var center: Vec3(T) = vector3.zero(T);
    // This is simply the average of all the nodes comprising the face
    for (face.nodes) |node_i| {
        center.add_eq(mesh.nodes.?[node_i].scale(1.0 / @as(T, @floatFromInt(face.nodes.len))));
    }
    return center;
}

/// Computes the center, centroid, normal vector, and area of a face.
fn face_area_centroid(comptime T: type, mesh: Mesh, face: Face) !struct {
    area: Vec3(T),
    centroid: Vec3(T),
} {
    // If the face is a triangle, skip the loop.
    if (face.nodes.len == 3) {
        const area: Vec3(T) = triangle_area(
            T,
            mesh.nodes.?[face.nodes[0]],
            mesh.nodes.?[face.nodes[1]],
            mesh.nodes.?[face.nodes[2]],
        );
        // Compute normal vector from last sub-triangle
        const centroid: Vec3(T) = triangle_centroid(
            T,
            mesh.nodes.?[face.nodes[0]],
            mesh.nodes.?[face.nodes[1]],
            mesh.nodes.?[face.nodes[2]],
        );
        return .{
            .area = area,
            .centroid = centroid,
        };
    }

    const center: Vec3(T) = try face_center(T, mesh, face);

    // Initialize values with the values of the last sub-triangle
    var area: Vec3(T) = triangle_area(
        T,
        center,
        mesh.nodes.?[face.nodes[face.nodes.len - 1]],
        mesh.nodes.?[face.nodes[0]],
    );
    var centroid: Vec3(T) = triangle_centroid(
        T,
        center,
        mesh.nodes.?[face.nodes[face.nodes.len - 1]],
        mesh.nodes.?[face.nodes[0]],
    );
    centroid.scale_eq(norm(area));
    // Sub-triangles are created using the face center as one of the vertices.
    // The area is the sum of these areas, and the centroid is computed using
    // these triangles.
    for (0..face.nodes.len - 1) |i_node| {
        // Compute area of the sub-triangle
        const area_i: Vec3(T) = triangle_area(
            T,
            center,
            mesh.nodes.?[face.nodes[i_node]],
            mesh.nodes.?[face.nodes[i_node + 1]],
        );
        // Compute centroid of the sub-triangle
        const centroid_i: Vec3(T) = triangle_centroid(
            T,
            center,
            mesh.nodes.?[face.nodes[i_node]],
            mesh.nodes.?[face.nodes[i_node + 1]],
        );
        // Add to the total area
        area.add_eq(area_i);
        // Add contribution of sub-triangle to centroid
        centroid.add_eq(centroid_i.scale(norm(area_i)));
    }
    return .{
        .area = area,
        .centroid = centroid.scale(1.0 / norm(area)),
    };
}

// Element geometry

fn pyramid_volume(comptime T: type, apex: Vec3(T), base_area: Vec3(T), base_centroid: Vec3(T)) T {
    // vol = |<C, Sf> - <A, Sf>| / 3
    const val_1: T = dot(T, base_centroid, base_area);
    const val_2: T = dot(T, apex, base_area);
    return @abs((val_1 - val_2) / 3);
    // return base.area.? * (val_1 - val_2) / 3;
}

fn pyramid_center(comptime T: type, apex: Vec3(T), base_center: Vec3(T), base_len: usize) !Vec3(T) {
    // Average of all nodes making up pyramid
    const size_f: T = @as(T, @floatFromInt(base_len));
    return apex.scale(1.0 / (size_f + 1.0))
        .add(base_center.scale(size_f / (size_f + 1.0)));
}

fn pyramid_centroid(comptime T: type, apex: Vec3(T), base_centroid: Vec3(T)) !Vec3(T) {
    // C = A / 4 + 3 * B_C / 4
    return apex.scale(0.25).add(base_centroid.scale(0.75));
}

fn element_center(comptime T: type, mesh: Mesh(T), elem: Element) !Vec3(T) {
    var center: Vec3(T) = vector3.zero(T);
    // Create a set of nodes that comprise element.  Avoids duplicate entries
    // by using a Set.
    var unique_nodes = try Set(usize).init(mesh.arena.?.child_allocator);
    defer unique_nodes.deinit();
    // Loop over each face
    for (elem.faces) |face_i| {
        // Loop over each node in the face
        for (mesh.nodes.?[face_i].nodes) |node_j| {
            // If the node hasn't been added, add it.
            if (!unique_nodes.contains(node_j)) {
                try unique_nodes.insert(node_j);
                center.add_eq(mesh.nodes.?[node_j]);
            }
        }
    }
    return center.scale(1.0 / @as(T, @floatFromInt(unique_nodes.size())));
}

fn element_centroid_volume(comptime T: type, mesh: Mesh(T), elem: Element) !struct {
    volume: T,
    centroid: Vec3(T),
} {
    const center: Vec3(T) = try element_center(T, mesh, elem);
    // Initialize values
    var centroid: Vec3(T) = vector3.zero(T);
    var volume: T = 0;
    // Loop over faces and compute volume and centroids of sub-pyramids
    for (elem.faces) |face_i| {
        const face_area = mesh.face_vector_fields.?.get("area")[face_i];
        const face_centroid = mesh.face_vector_fields.?.get("centroid")[face_i];

        const tmp_vol = try pyramid_volume(T, center, face_area, face_centroid);
        const tmp_centroid = try pyramid_centroid(T, center, face_centroid);

        volume += tmp_vol;
        centroid.add_eq(tmp_centroid.scale(tmp_vol));
    }
    return .{
        .volume = volume,
        .centroid = centroid.scale(1.0 / volume),
    };
}

test "test_pyramid_volume" {
    const dtype = f64;
    std.debug.print("\n", .{});
    var n_0 = Vec3(dtype){ .x = 1.0, .y = 6.4, .z = 0.0 };
    var n_1 = Vec3(dtype){ .x = 0.0, .y = 4.0, .z = 0.0 };
    var n_2 = Vec3(dtype){ .x = 0.4, .y = 0.0, .z = 0.0 };
    var n_3 = Vec3(dtype){ .x = 2.0, .y = 0.2, .z = 0.0 };
    var n_4 = Vec3(dtype){ .x = 2.4, .y = 4.0, .z = 0.0 };

    var face_0_nodes = [_]usize{ 0, 1, 2, 3, 4 };
    var base = Face{ .id = 0, .nodes = &face_0_nodes };
    const apex = Vec3(dtype){ .x = 1, .y = 3, .z = 1 };

    const true_volume = 3.56;
    const test_volume = try pyramid_volume(dtype, apex, base);
    // std.debug.print("\ntrue_volume: {}, test_volume: {}\n", .{ true_volume, test_volume });

    try testing.expectApproxEqRel(true_volume, test_volume, 1e-10);
}

test "test_pyramid_center" {
    const dtype = f64;
    std.debug.print("\n", .{});
    var n_0 = Vec3(dtype){ .x = 1.0, .y = 6.4, .z = 0.0 };
    var n_1 = Vec3(dtype){ .x = 0.0, .y = 4.0, .z = 0.0 };
    var n_2 = Vec3(dtype){ .x = 0.4, .y = 0.0, .z = 0.0 };
    var n_3 = Vec3(dtype){ .x = 2.0, .y = 0.2, .z = 0.0 };
    var n_4 = Vec3(dtype){ .x = 2.4, .y = 4.0, .z = 0.0 };

    var face_0_nodes = [_]usize{ 0, 1, 2, 3, 4 };
    var base = Face{ .id = 0, .nodes = &face_0_nodes };
    const apex = Vec3(dtype){ .x = 1, .y = 3, .z = 1 };

    const true_center = Vec3(dtype){
        .x = 1.1333333333333335,
        .y = 2.9333333333333336,
        .z = 0.16666666666666666,
    };
    const test_center = try pyramid_center(dtype, apex, base);

    try testing.expect(true_center.isclose(test_center, 1e-10));
}

test "test_pyramid_centroid" {
    const dtype = f64;
    std.debug.print("\n", .{});
    var n_0 = Vec3(dtype){ .x = 1.0, .y = 6.4, .z = 0.0 };
    var n_1 = Vec3(dtype){ .x = 0.0, .y = 4.0, .z = 0.0 };
    var n_2 = Vec3(dtype){ .x = 0.4, .y = 0.0, .z = 0.0 };
    var n_3 = Vec3(dtype){ .x = 2.0, .y = 0.2, .z = 0.0 };
    var n_4 = Vec3(dtype){ .x = 2.4, .y = 4.0, .z = 0.0 };

    var face_0_nodes = [_]usize{ 0, 1, 2, 3, 4 };
    var base = Face{ .id = 0, .nodes = &face_0_nodes };
    const apex = Vec3(dtype){ .x = 1, .y = 3, .z = 1 };

    const true_centroid = Vec3(dtype){
        .x = 1.1308988764044945,
        .y = 2.914606741573034,
        .z = 0.25,
    };
    const test_centroid = try pyramid_centroid(dtype, apex, base);

    try testing.expect(true_centroid.isclose(test_centroid, 1e-10));
}

test "test_element_centroid" {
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

    const true_centroid = Vec3(dtype){
        .x = 1.1308988764044945,
        .y = 2.9146067415730337,
        .z = 0.25,
    };
    const true_volume: dtype = 3.56;

    const test_centroid = e_0.centroid.?;
    const test_volume = e_0.volume.?;

    try testing.expectApproxEqRel(true_volume, test_volume, 1e-10);
    try testing.expect(true_centroid.isclose(test_centroid, 1e-10));
}

test "test_element_process_geometry" {
    const dtype = f64;
    std.debug.print("\n", .{});

    // Define nodes
    var n_0 = Vec3(dtype){ .x = 0, .y = 1, .z = 1 };
    var n_1 = Vec3(dtype){ .x = 0.5, .y = 3, .z = 1 };
    var n_2 = Vec3(dtype){ .x = 2.5, .y = 4, .z = 1 };
    var n_3 = Vec3(dtype){ .x = 3.5, .y = 1.5, .z = 1 };
    var n_4 = Vec3(dtype){ .x = 2, .y = 0, .z = 1 };
    var n_5 = Vec3(dtype){ .x = 6.75, .y = 5, .z = 1 };
    var n_6 = Vec3(dtype){ .x = 0, .y = 1, .z = 0 };
    var n_7 = Vec3(dtype){ .x = 0.5, .y = 3, .z = 0 };
    var n_8 = Vec3(dtype){ .x = 2.5, .y = 4, .z = 0 };
    var n_9 = Vec3(dtype){ .x = 3.5, .y = 1.5, .z = 0 };
    var n_10 = Vec3(dtype){ .x = 2, .y = 0, .z = 0 };
    var n_11 = Vec3(dtype){ .x = 6.75, .y = 5, .z = 0 };

    // Define faces
    // 5(0 4 3 2 1)
    var face_1_nodes = [_]usize{ 0, 4, 3, 2, 1 };
    var f_1 = Face{ .id = 1, .nodes = &face_1_nodes };

    // 3(2 3 5)
    var face_2_nodes = [_]usize{ 2, 3, 5 };
    var f_2 = Face{ .id = 2, .nodes = &face_2_nodes };

    // 4(0 1 7 6)
    var face_3_nodes = [_]usize{ 0, 1, 7, 6 };
    var f_3 = Face{ .id = 3, .nodes = &face_3_nodes };

    // 4(1 2 8 7)
    var face_4_nodes = [_]usize{ 1, 2, 8, 7 };
    var f_4 = Face{ .id = 4, .nodes = &face_4_nodes };

    // 4(3 4 10 9)
    var face_5_nodes = [_]usize{ 3, 4, 10, 9 };
    var f_5 = Face{ .id = 5, .nodes = &face_5_nodes };

    // 4(4 0 6 10)
    var face_6_nodes = [_]usize{ 4, 0, 6, 10 };
    var f_6 = Face{ .id = 6, .nodes = &face_6_nodes };

    // 4(5 3 9 11)
    var face_7_nodes = [_]usize{ 5, 3, 9, 11 };
    var f_7 = Face{ .id = 7, .nodes = &face_7_nodes };

    // 4(2 5 11 8)
    var face_8_nodes = [_]usize{ 2, 5, 11, 8 };
    var f_8 = Face{ .id = 8, .nodes = &face_8_nodes };

    // 5(6 7 8 9 10)
    var face_9_nodes = [_]usize{ 6, 7, 8, 9, 10 };
    var f_9 = Face{ .id = 9, .nodes = &face_9_nodes };

    // 3(11 9 8)
    var face_10_nodes = [_]usize{ 11, 9, 8 };
    var f_10 = Face{ .id = 10, .nodes = &face_10_nodes };

    // Define elements
    // One way to do it
    var element_0_faces = [_]usize{ 0, 1, 3, 4, 5, 6, 9 };
    var e_0 = Element{ .id = 0, .faces = &element_0_faces };

    // std.debug.print("f_1.centroid: \n", .{});
    // f_1.centroid.?.print();
    // std.debug.print("\ne_0.centroid: \n", .{});
    // e_0.centroid.?.print();
    // std.debug.print("\ne_1.centroid: \n", .{});
    // e_1.centroid.?.print();
    std.debug.print("\n", .{});
}
