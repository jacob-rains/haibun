const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;

const geometry = @import("geometry.zig");
const vector3 = @import("vector3.zig");
const io = @import("io.zig");
const field = @import("field.zig");

const Vec3 = vector3.Vector3;
const Face = @import("mesh.zig").Face;
const Element = @import("mesh.zig").Element;
const Mesh = @import("mesh.zig").Mesh;

/// Computes the green-gauss gradient of a field for a single element
pub fn green_gauss_gradient(
    comptime T: type,
    mesh: Mesh(T),
    elem: Element,
    scalar_field_name: []const u8,
) !Vec3(T) {
    var gradient = vector3.zero(T);
    const elem_volume = (try mesh.elem_scalar_field_const("volume"))[elem.id];
    const face_areas = try mesh.face_vector_field_const("area");
    const face_field = try mesh.face_scalar_field_const(scalar_field_name);
    for (elem.faces) |face_id| {
        const face_sign: T =
            if (mesh.owners.?[face_id] == elem.id) 1.0 else -1.0;
        gradient.add_eq(
            face_areas[face_id].scale(
                face_sign * face_field[face_id] / elem_volume,
            ),
        );
    }
    return gradient;
}

/// Computes the green-gauss gradients of each element in the mesh
/// and saves it as an elem_vector_field
pub fn compute_element_gradients(
    comptime T: type,
    mesh: *Mesh(T),
    scalar_field_names: []const u8,
) !void {
    const grad_field_name = try std.fmt.allocPrint(
        mesh.arena.?.allocator(),
        "grad_{s}",
        .{scalar_field_names},
    );
    defer mesh.arena.?.allocator().free(grad_field_name);
    var gradient_field = try mesh.init_elem_vector_field(grad_field_name);

    for (mesh.elements.?) |elem| {
        gradient_field[elem.id] =
            try green_gauss_gradient(T, mesh.*, elem, scalar_field_names);
    }
}

test "test_green_gauss_gradient" {
    const dtype = f64;
    var mesh = try io.read_json_mesh(
        "test-inputs/meshes/json/laplace_square.json",
        test_allocator,
        dtype,
    );
    defer mesh.deinit();
    mesh.process_connectivity();
    // Process mesh geometry
    try geometry.process_mesh_geometry(dtype, &mesh);
    // Initialize testing scalar field
    var face_phi = try mesh.init_face_scalar_field("phi");
    var elem_phi = try mesh.init_elem_scalar_field("phi");
    var elem_true_grad_phi = try mesh.init_elem_vector_field("true_grad_phi");
    // Get reference to centroid fields
    const face_centroids = try mesh.face_vector_field("centroid");
    const elem_centroids = try mesh.elem_vector_field("centroid");
    // phi(x, y) lambda function
    const phi = struct {
        fn fun(coord: Vec3(dtype)) dtype {
            return coord.x * coord.x + coord.y * coord.y //
            + coord.x * coord.x * coord.y * coord.y;
        }
    }.fun;
    // Loop over all faces
    for (mesh.faces.?) |face| {
        const centroid = face_centroids[face.id];
        // Compute phi(x, y) at the face centroids
        face_phi[face.id] = phi(centroid);
    }
    for (mesh.elements.?) |elem| {
        const c_i = elem_centroids[elem.id];
        elem_phi[elem.id] = phi(c_i);
        elem_true_grad_phi[elem.id] = Vec3(dtype){
            .x = 2 * c_i.x * (1 + c_i.y * c_i.y),
            .y = 2 * c_i.y * (1 + c_i.x * c_i.x),
            .z = 0,
        };
    }
    // Compute green-gauss gradients of elements
    try compute_element_gradients(dtype, &mesh, "phi");
    const elem_grad_phi = try mesh.elem_vector_field_const("grad_phi");

    const out_elem_vector_field =
        try test_allocator.alloc(Vec3(dtype), mesh.elements.?.len);
    defer test_allocator.free(out_elem_vector_field);
    const out_elem_scalar_field =
        try test_allocator.alloc(dtype, mesh.elements.?.len);
    defer test_allocator.free(out_elem_scalar_field);

    const relative_error = try field.reduce_vector_field_relative_error(
        dtype,
        elem_true_grad_phi,
        elem_grad_phi,
    );
    try testing.expectApproxEqAbs(0, relative_error, 1e-10);
}
