const std = @import("std");
const Allocator = std.mem.Allocator;
const testing = std.testing;
const vector3 = @import("vector3.zig");
const element = @import("element.zig");
const node = @import("node.zig");
const face = @import("face.zig");
const set = @import("set.zig");

const Vec3 = vector3.Vector3;
const Face = face.Face;
const Element = element.Element;
const Set = set.Set;
const dot = vector3.dot;
const cross = vector3.cross;
const norm = vector3.norm;
const normalize = vector3.normalize;

pub const MissingField = error{ Area, Normal, Centroid, Nodes };

// Face geometry

/// Computes the square area of a parallelogram defined by v_1, v_2, and v_3
fn parallelogram_area_vector(comptime T: type, v_1: Vec3(T), v_2: Vec3(T), v_3: Vec3(T)) Vec3(T) {
    // return (v_2 - v_1) x (v_3 - v_1)
    return cross(T, v_2.sub(v_1), v_3.sub(v_1));
}

/// Computes the area of a triangle defined by v_1, v_2, v_3
fn triangle_area(comptime T: type, v_1: Vec3(T), v_2: Vec3(T), v_3: Vec3(T)) T {
    // return 0.5*||(v_2 - v_1) x (v_3 - v_1)||
    return 0.5 * norm(T, parallelogram_area_vector(T, v_1, v_2, v_3));
}

/// Computes the centroid of a triangle defined by v_1, v_2, v_3
fn triangle_centroid(comptime T: type, v_1: Vec3(T), v_2: Vec3(T), v_3: Vec3(T)) Vec3(T) {
    // return (v_1 + v_2 + v_3) / 3
    return (v_1.add(v_2).add(v_3)).scale(1.0 / 3.0);
}

/// Computes the center of a generic face
fn face_center(comptime T: type, nodes: []*Vec3(T)) MissingField!Vec3(T) {
    if (nodes.len < 3) return MissingField.Nodes;
    var center: Vec3(T) = vector3.zero(T);
    // This is simply the average of all the nodes comprising the face
    for (nodes) |node_i| {
        center.add_eq(node_i.vector.scale(1.0 / @as(T, @floatFromInt(nodes.len))));
    }
    return center;
}

/// Computes the center, centroid, normal vector, and area of a face.
fn face_centroid_normal_area(comptime T: type, nodes: []*Vec3(T)) MissingField!struct {
    area: T,
    normal: Vec3(T),
    centroid: Vec3(T),
} {
    if (nodes.len < 3) return MissingField.Nodes;
    // If the face is a triangle, skip the loop.
    if (nodes.len == 3) {
        const area: T = triangle_area(
            T,
            nodes[0],
            nodes[1],
            nodes[2],
        );
        // Compute normal vector from last sub-triangle
        var normal: Vec3(T) = parallelogram_area_vector(
            T,
            nodes[0],
            nodes[1],
            nodes[2],
        );
        normalize(T, &normal);
        const centroid: Vec3(T) = triangle_centroid(
            T,
            nodes[0],
            nodes[1],
            nodes[2],
        );
        return .{
            .area = area,
            .normal = normal,
            .centroid = centroid,
        };
    }

    const center: Vec3(T) = try face_center(T, nodes);

    // Initialize values with the values of the last sub-triangle
    var area: T = triangle_area(
        T,
        center,
        nodes[nodes.len - 1],
        nodes[0],
    );
    // Compute normal vector from last sub-triangle
    var normal: Vec3(T) = parallelogram_area_vector(
        T,
        center,
        nodes[nodes.len - 1],
        nodes[0],
    );
    normalize(T, &normal);

    var centroid: Vec3(T) = triangle_centroid(
        T,
        center,
        nodes[nodes.len - 1],
        nodes[0],
    );
    centroid.scale_eq(area);
    // Sub-triangles are created using the face center as one of the vertices.
    // The area is the sum of these areas, and the centroid is computed using
    // these triangles.
    for (0..nodes.len - 1) |i_node| {
        // Compute area of the sub-triangle
        const area_i: T = triangle_area(
            T,
            center,
            nodes[i_node],
            nodes[i_node + 1],
        );
        // Compute centroid of the sub-triangle
        const centroid_i: Vec3(T) = triangle_centroid(
            T,
            center,
            nodes[i_node],
            nodes[i_node + 1],
        );
        // Add to the total area
        area += area_i;
        // Add contribution of sub-triangle to centroid
        centroid.add_eq(centroid_i.scale(area_i));
    }
    return .{
        .area = area,
        .normal = normal,
        .centroid = centroid.scale(1.0 / area),
    };
}

// Element geometry

fn pyramid_volume(comptime T: type, apex: Vec3(T), base: Face(T)) !T {
    const val_1: T = dot(T, base.centroid.?, base.normal.?);
    const val_2: T = dot(T, apex, base.normal.?);
    return @abs(base.area.? * (val_1 - val_2) / 3);
    // return base.area.? * (val_1 - val_2) / 3;
}

fn pyramid_center(comptime T: type, apex: Vec3(T), base: Face(T)) !Vec3(T) {
    const size_f: T = @as(T, @floatFromInt(base.nodes.len));
    return apex.scale(1.0 / (size_f + 1.0))
        .add((try base.center()).scale(size_f / (size_f + 1.0)));
}

fn pyramid_centroid(comptime T: type, apex: Vec3(T), base: Face(T)) !Vec3(T) {
    return apex.scale(0.25).add(base.centroid.?.scale(0.75));
}

fn element_center(comptime T: type, faces: []*Face(T), allocator: Allocator) !Vec3(T) {
    var center: Vec3(T) = vector3.zero(T);
    var unique_nodes = try Set(usize).init(allocator);
    defer unique_nodes.deinit();
    // Loop over each face
    for (faces) |face_i| {
        // Loop over each node in the face
        for (face_i.nodes) |node_j| {
            // If the node hasn't been added, add it.
            if (!unique_nodes.contains(node_j.id)) {
                try unique_nodes.insert(node_j.id);
                center.add_eq(node_j.vector);
            }
        }
    }
    return center.scale(1.0 / @as(T, @floatFromInt(unique_nodes.size())));
}

fn element_centroid_volume(comptime T: type, faces: []*Face(T), allocator: Allocator) !struct {
    volume: T,
    centroid: Vec3(T),
} {
    const center: Vec3(T) = try element_center(T, faces, allocator);
    // Initialize values
    var centroid: Vec3(T) = vector3.zero(T);
    var volume: T = 0;
    // Loop over faces and compute volume and centroids of sub-pyramids
    for (faces) |face_i| {
        const tmp_vol = try pyramid_volume(T, center, face_i.*);
        const tmp_centroid = try pyramid_centroid(T, center, face_i.*);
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

    var face_0_nodes = [_]*Node(dtype){ &n_0, &n_1, &n_2, &n_3, &n_4 };
    var base = Face(dtype){ .id = 0, .nodes = &face_0_nodes };
    try base.process_geometry();
    const apex = Vec3(dtype){ .x = 1, .y = 3, .z = 1 };

    const true_volume = 3.56;
    const test_volume = try pyramid_volume(dtype, apex, base);
    // std.debug.print("\ntrue_volume: {}, test_volume: {}\n", .{ true_volume, test_volume });

    try testing.expectApproxEqRel(true_volume, test_volume, 1e-10);
}

test "test_pyramid_center" {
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

    var face_0_nodes = [_]*Node(dtype){ &n_0, &n_1, &n_2, &n_3, &n_4 };
    var base = Face(dtype){ .id = 0, .nodes = &face_0_nodes };
    try base.process_geometry();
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

    var face_0_nodes = [_]*Node(dtype){ &n_0, &n_1, &n_2, &n_3, &n_4 };
    var base = Face(dtype){ .id = 0, .nodes = &face_0_nodes };
    try base.process_geometry();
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
    var n_0 = Node(dtype){ // (0 1 1)
        .id = 0,
        .vector = Vec3(dtype){ .x = 0, .y = 1, .z = 1 },
    };
    var n_1 = Node(dtype){ // (0.5 3 1)
        .id = 1,
        .vector = Vec3(dtype){ .x = 0.5, .y = 3, .z = 1 },
    };
    var n_2 = Node(dtype){ // (2.5 4 1)
        .id = 2,
        .vector = Vec3(dtype){ .x = 2.5, .y = 4, .z = 1 },
    };
    var n_3 = Node(dtype){ // (3.5 1.5 1)
        .id = 3,
        .vector = Vec3(dtype){ .x = 3.5, .y = 1.5, .z = 1 },
    };
    var n_4 = Node(dtype){ // (2 0 1)
        .id = 4,
        .vector = Vec3(dtype){ .x = 2, .y = 0, .z = 1 },
    };
    var n_5 = Node(dtype){ // (6.75 5 1)
        .id = 5,
        .vector = Vec3(dtype){ .x = 6.75, .y = 5, .z = 1 },
    };
    var n_6 = Node(dtype){ // (0 1 0)
        .id = 6,
        .vector = Vec3(dtype){ .x = 0, .y = 1, .z = 0 },
    };
    var n_7 = Node(dtype){ // (0.5 3 0)
        .id = 7,
        .vector = Vec3(dtype){ .x = 0.5, .y = 3, .z = 0 },
    };
    var n_8 = Node(dtype){ // (2.5 4 0)
        .id = 8,
        .vector = Vec3(dtype){ .x = 2.5, .y = 4, .z = 0 },
    };
    var n_9 = Node(dtype){ // (3.5 1.5 0)
        .id = 9,
        .vector = Vec3(dtype){ .x = 3.5, .y = 1.5, .z = 0 },
    };
    var n_10 = Node(dtype){ // (2 0 0)
        .id = 10,
        .vector = Vec3(dtype){ .x = 2, .y = 0, .z = 0 },
    };
    var n_11 = Node(dtype){ // (6.75 5 0)
        .id = 11,
        .vector = Vec3(dtype){ .x = 6.75, .y = 5, .z = 0 },
    };

    // Define faces
    // One way to do it
    // 4(2 3 9 8)
    var f_0 = try Face(dtype).init(0, 4, testing.allocator);
    defer f_0.deinit();
    f_0.nodes[0] = &n_2;
    f_0.nodes[1] = &n_3;
    f_0.nodes[2] = &n_9;
    f_0.nodes[3] = &n_8;

    // Another way to do it
    // 5(0 4 3 2 1)
    var face_1_nodes = [_]*Node(dtype){ &n_0, &n_4, &n_3, &n_2, &n_1 };
    var f_1 = Face(dtype){ .id = 1, .nodes = &face_1_nodes };

    // 3(2 3 5)
    var face_2_nodes = [_]*Node(dtype){ &n_2, &n_3, &n_5 };
    var f_2 = Face(dtype){ .id = 2, .nodes = &face_2_nodes };

    // 4(0 1 7 6)
    var face_3_nodes = [_]*Node(dtype){ &n_0, &n_1, &n_7, &n_6 };
    var f_3 = Face(dtype){ .id = 3, .nodes = &face_3_nodes };

    // 4(1 2 8 7)
    var face_4_nodes = [_]*Node(dtype){ &n_1, &n_2, &n_8, &n_7 };
    var f_4 = Face(dtype){ .id = 4, .nodes = &face_4_nodes };

    // 4(3 4 10 9)
    var face_5_nodes = [_]*Node(dtype){ &n_3, &n_4, &n_10, &n_9 };
    var f_5 = Face(dtype){ .id = 5, .nodes = &face_5_nodes };

    // 4(4 0 6 10)
    var face_6_nodes = [_]*Node(dtype){ &n_4, &n_0, &n_6, &n_10 };
    var f_6 = Face(dtype){ .id = 6, .nodes = &face_6_nodes };

    // 4(5 3 9 11)
    var face_7_nodes = [_]*Node(dtype){ &n_5, &n_3, &n_9, &n_11 };
    var f_7 = Face(dtype){ .id = 7, .nodes = &face_7_nodes };

    // 4(2 5 11 8)
    var face_8_nodes = [_]*Node(dtype){ &n_2, &n_5, &n_11, &n_8 };
    var f_8 = Face(dtype){ .id = 8, .nodes = &face_8_nodes };

    // 5(6 7 8 9 10)
    var face_9_nodes = [_]*Node(dtype){ &n_6, &n_7, &n_8, &n_9, &n_10 };
    var f_9 = Face(dtype){ .id = 9, .nodes = &face_9_nodes };

    // 3(11 9 8)
    var face_10_nodes = [_]*Node(dtype){ &n_11, &n_9, &n_8 };
    var f_10 = Face(dtype){ .id = 10, .nodes = &face_10_nodes };

    // Process face geometry
    try f_0.process_geometry();
    try f_1.process_geometry();
    try f_2.process_geometry();
    try f_3.process_geometry();
    try f_4.process_geometry();
    try f_5.process_geometry();
    try f_6.process_geometry();
    try f_7.process_geometry();
    try f_8.process_geometry();
    try f_9.process_geometry();
    try f_10.process_geometry();

    // Define elements
    // One way to do it
    var element_0_faces = [_]*Face(dtype){ &f_0, &f_1, &f_3, &f_4, &f_5, &f_6, &f_9 };
    var e_0 = Element(dtype){ .id = 0, .faces = &element_0_faces };

    // Another way to do it
    var e_1 = try Element(dtype).init(1, 4, testing.allocator);
    defer e_1.deinit();
    e_1.faces[0] = &f_2;
    e_1.faces[1] = &f_7;
    e_1.faces[2] = &f_8;
    e_1.faces[3] = &f_10;

    // Process element geometry
    try e_0.process_geometry(testing.allocator);
    try e_1.process_geometry(testing.allocator);

    // std.debug.print("f_1.centroid: \n", .{});
    // f_1.centroid.?.print();
    // std.debug.print("\ne_0.centroid: \n", .{});
    // e_0.centroid.?.print();
    // std.debug.print("\ne_1.centroid: \n", .{});
    // e_1.centroid.?.print();
    std.debug.print("\n", .{});
}
