const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;

const calculus = @import("calculus.zig");
const field = @import("field.zig");
const geometry = @import("geometry.zig");
const io = @import("io.zig");
const vector3 = @import("vector3.zig");

const Vec3 = vector3.Vector3;
const Face = @import("mesh.zig").Face;
const Element = @import("mesh.zig").Element;
const Mesh = @import("mesh.zig").Mesh;

pub fn interpolate_scalar_field_to_interior_faces(
    comptime T: type,
    mesh: *Mesh(T),
    scalar_field_name: []const u8,
) !void {
    var face_scalar_field = try mesh.init_face_scalar_field(scalar_field_name);

    const face_interp_coeffs =
        try mesh.face_scalar_field_const("interpolation_coefficient");
    const elem_scalar_field = try mesh.elem_scalar_field(scalar_field_name);

    for (mesh.interior_faces.?) |face| {
        const owner_id = mesh.owners.?[face.id];
        const neighbor_id = mesh.neighbors.?[face.id];
        const interp_coeff = face_interp_coeffs[face.id];
        face_scalar_field[face.id] =
            interp_coeff * elem_scalar_field[owner_id] //
            + (1 - interp_coeff) * elem_scalar_field[neighbor_id];
    }
}

test "test_interpolate_scalar_field_to_interior_faces" {
    const dtype = f64;
    const tol = 1e-3;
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
    var face_phi_true = try mesh.init_face_scalar_field("true_phi");
    var elem_phi = try mesh.init_elem_scalar_field("phi");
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
        face_phi_true[face.id] = phi(centroid);
    }
    for (mesh.elements.?) |elem| {
        const centroid = elem_centroids[elem.id];
        // Compute phi(x, y) at the element centroids
        elem_phi[elem.id] = phi(centroid);
    }

    try interpolate_scalar_field_to_interior_faces(dtype, &mesh, "phi");
    const face_phi = try mesh.face_scalar_field("phi");
    // Apply function to boundary faces
    for (mesh.boundary_faces.?) |face| {
        const centroid = face_centroids[face.id];
        face_phi[face.id] = phi(centroid);
    }

    const relative_error = try field.reduce_scalar_field_relative_error(
        dtype,
        face_phi_true,
        face_phi,
    );
    try testing.expectApproxEqAbs(0, relative_error, tol);
}
