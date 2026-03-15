const std = @import("std");
const testing = std.testing;

const geometry = @import("geometry.zig");
const vector3 = @import("vector3.zig");

const Vec3 = vector3.Vector3;
const Face = @import("face.zig").Face;
const Element = @import("element.zig").Element;
const Mesh = @import("mesh.zig").Mesh;

/// Computes the green-gauss gradient of a field for a single element
pub fn green_gauss_gradient(comptime T: type, mesh: *Mesh(T), elem: Element, scalar_field: []const u8) !Vec3(T) {
    var gradient = vector3.zero(T);
    const elem_volume = (try mesh.elem_scalar_field("volume"))[elem.id];
    const face_areas = try mesh.face_vector_field("area");
    const face_field = try mesh.face_scalar_field(scalar_field);
    for (elem.faces) |face_id| {
        const face_sign: T = if (mesh.owners.?[face_id] == elem.id) 1.0 else -1.0;
        gradient.add_eq(face_areas[face_id].scale(face_sign * face_field[face_id] / elem_volume));
    }
    return gradient;
}

/// Computes the green-gauss gradients of each element in the mesh and saves it as an elem_vector_field
pub fn compute_element_gradients(comptime T: type, mesh: *Mesh(T), scalar_field: []const u8) !void {
    const grad_field_name = try mesh.init_field_key("grad_{s}", .{scalar_field});

    try mesh.init_elem_vector_field(grad_field_name);

    var gradient_field = try mesh.elem_vector_field(grad_field_name);
    for (mesh.elements.?) |elem| {
        gradient_field[elem.id] = try green_gauss_gradient(T, mesh, elem, scalar_field);
    }
}

test "test_green_gauss_gradient" {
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
    // 4(2 3 9 8)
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
    var element_0_faces = [_]usize{ 0, 1, 3, 4, 5, 6, 9 };
    const e_0 = Element{ .id = 0, .faces = &element_0_faces };

    var element_1_faces = [_]usize{ 2, 7, 8, 10 };
    const e_1 = Element{ .id = 1, .faces = &element_1_faces };

    var mesh = Mesh(dtype).init(testing.allocator);
    defer mesh.deinit();
    try mesh.set_nodes(&[_]Vec3(dtype){ n_0, n_1, n_2, n_3, n_4, n_5, n_6, n_7, n_8, n_9, n_10, n_11 });
    try mesh.set_faces(&[_]Face{ f_0, f_1, f_2, f_3, f_4, f_5, f_6, f_7, f_8, f_9, f_10 });
    try mesh.set_elements(&[_]Element{ e_0, e_1 });
    try mesh.set_owners(&[_]usize{ 0, 0, 1, 0, 0, 0, 0, 1, 1, 0, 1 });
    try mesh.set_neighbors(&[_]usize{1});

    // Process mesh geometry
    try geometry.process_mesh_geometry(dtype, &mesh);
    // Initialize testing scalar field
    try mesh.init_face_scalar_field("phi");
    try mesh.init_elem_scalar_field("phi");
    // Get reference to the scalar fields
    var face_phi = try mesh.face_scalar_field("phi");
    var elem_phi = try mesh.elem_scalar_field("phi");
    // Get reference to centroid fields
    const face_centroids = try mesh.face_vector_field("centroid");
    const elem_centroids = try mesh.elem_vector_field("centroid");
    // Loop over all faces
    for (mesh.faces.?) |face| {
        const centroid = face_centroids[face.id];
        // Compute phi(x, y) at the face centroids
        face_phi[face.id] = centroid.x * centroid.x + centroid.y * centroid.y + centroid.x * centroid.x * centroid.y * centroid.y;
    }
    for (mesh.elements.?) |elem| {
        const centroid = elem_centroids[elem.id];
        // Compute phi(x, y) at the element centroids
        elem_phi[elem.id] = centroid.x * centroid.x + centroid.y * centroid.y + centroid.x * centroid.x * centroid.y * centroid.y;
    }
    // Compute green-gauss gradients of elements
    try compute_element_gradients(dtype, &mesh, "phi");
    const grad_phi = try mesh.elem_vector_field("grad_phi");
    std.debug.print("Grad(phi)={any}\n", .{grad_phi});
}
