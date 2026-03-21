const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;

const vector3 = @import("vector3.zig");

const Vec3 = vector3.Vector3;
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

// Interpolates a gradient from elements straddling a face to the face.
// Optionally applies a correction to increase the influence of cell nodal
// values at owner and neighbor centroids
pub fn interpolate_gradient_to_interior_faces(
    comptime T: type,
    mesh: *Mesh(T),
    field_name: []const u8,
    apply_correction: bool,
) !void {
    const gradient_field_name = try std.fmt.allocPrint(
        mesh.arena.?.allocator(),
        "grad_{s}",
        .{field_name},
    );
    var face_gradient_field =
        try mesh.init_face_vector_field(gradient_field_name);

    const face_interp_coeffs =
        try mesh.face_scalar_field_const("interpolation_coefficient");
    const elem_scalar_field = try mesh.elem_scalar_field(field_name);
    const elem_gradient_field = try mesh.elem_vector_field(gradient_field_name);
    const face_owner_neighbor_distances =
        try mesh.face_vector_field("owner_neighbor_distance");

    for (mesh.interior_faces.?) |face| {
        const owner_id = mesh.owners.?[face.id];
        const neighbor_id = mesh.neighbors.?[face.id];
        const interp_coeff = face_interp_coeffs[face.id];
        const owner_neighbor_dist = face_owner_neighbor_distances[face.id];
        const owner_neighbor_norm = vector3.norm(T, owner_neighbor_dist);
        const avg_grad =
            elem_gradient_field[owner_id].scale(interp_coeff).add(
                elem_gradient_field[neighbor_id].scale(1 - interp_coeff),
            );
        face_gradient_field[face.id] = avg_grad;
        if (apply_correction) {
            const correction = owner_neighbor_dist.scale(
                ((elem_scalar_field[neighbor_id] - elem_scalar_field[owner_id]) //
                    / owner_neighbor_norm - vector3.dot(
                        T,
                        avg_grad,
                        owner_neighbor_dist.scale(1 / owner_neighbor_norm),
                    )) / owner_neighbor_norm,
            );
            face_gradient_field[face.id].add_eq(correction);
        }
    }
}

/// Corrects a scalar field for its skewness.
/// Requires the gradient at the face.
pub fn correct_scalar_field_skewness(
    comptime T: type,
    mesh: *Mesh(T),
    field_name: []const u8,
) !void {
    const grad_field_name = try std.fmt.allocPrint(
        mesh.arena.?.allocator(),
        "grad_{s}",
        .{field_name},
    );
    defer mesh.arena.?.allocator().free(grad_field_name);
    const face_field = try mesh.face_scalar_field(field_name);
    const face_grad_field = try mesh.face_vector_field_const(grad_field_name);
    const face_skewness_distance =
        try mesh.face_vector_field_const("skewness_distance");
    for (mesh.faces.?) |face| {
        face_field[face.id] += vector3.dot( // Correction
            T,
            face_grad_field[face.id],
            face_skewness_distance[face.id],
        );
    }
}

test "test_interpolate_scalar_field_to_interior_faces" {
    const field = @import("field.zig");
    const geometry = @import("geometry.zig");
    const io = @import("io.zig");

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

test "test_interpolate_gradient_to_interior_faces" {
    const field = @import("field.zig");
    const geometry = @import("geometry.zig");
    const io = @import("io.zig");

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
    const elem_phi = try mesh.init_elem_scalar_field("phi");
    const elem_grad_phi = try mesh.init_elem_vector_field("grad_phi");

    const face_grad_phi_true =
        try mesh.init_face_vector_field("grad_phi_true");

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
    const grad_phi = struct {
        fn fun(coord: Vec3(dtype)) Vec3(dtype) {
            return .{
                .x = 2 * coord.x * (1.0 + coord.y * coord.y),
                .y = 2 * coord.y * (1.0 + coord.x * coord.x),
                .z = 0,
            };
        }
    }.fun;
    // Loop over all faces
    for (mesh.faces.?) |face| {
        // Compute phi(x, y) at the face centroids
        face_grad_phi_true[face.id] = grad_phi(face_centroids[face.id]);
    }
    for (mesh.elements.?) |elem| {
        const centroid = elem_centroids[elem.id];
        // Compute phi(x, y) at the element centroids
        elem_phi[elem.id] = phi(centroid);
        elem_grad_phi[elem.id] = grad_phi(centroid);
    }

    const apply_correction = true;
    try interpolate_gradient_to_interior_faces(
        dtype,
        &mesh,
        "phi",
        apply_correction,
    );
    const face_grad_phi = try mesh.face_vector_field("grad_phi");
    for (mesh.boundary_faces.?) |face| {
        face_grad_phi[face.id] = grad_phi(face_centroids[face.id]);
    }

    const relative_error = try field.reduce_vector_field_relative_error(
        dtype,
        face_grad_phi_true,
        face_grad_phi,
    );
    // std.debug.print("Relative error: {}\n", .{relative_error});
    try testing.expectApproxEqAbs(0, relative_error, tol);
}
