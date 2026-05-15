//! interpolate.zig: Defines interpolation functions to compute the values at locations
//! other than the cell centers.
//!
//! Copyright (C) 2026  Jacob Rains
//!
//! This program is free software: you can redistribute it and/or modify
//! it under the terms of the GNU Affero General Public License as published
//! by the Free Software Foundation, either version 3 of the License, or
//! (at your option) any later version.
//!
//! This program is distributed in the hope that it will be useful,
//! but WITHOUT ANY WARRANTY; without even the implied warranty of
//! MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//! GNU Affero General Public License for more details.
//!
//! You should have received a copy of the GNU Affero General Public License
//! along with this program.  If not, see <https://www.gnu.org/licenses/>.
const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;

const haibun = @import("haibun.zig");
const vector3 = haibun.vector3;

const Vec3 = vector3.Vector3;
const Mesh = haibun.mesh.Mesh;

/// Interpolates scalar field values from the element centroids to the
/// face centroids.  Uses phi_f = g_C * phi_C + (1 - g_C) * phi_F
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
    defer mesh.arena.?.allocator().free(gradient_field_name);
    // Get face gradient field, initialize if it doesn't already exist
    var face_gradient_field =
        try mesh.init_face_vector_field(gradient_field_name);

    // Get relevant data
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
        // Compute the gradient at the face using
        // grad_phi_f = g_C * grad_phi_C + (1 - g_C) * grad_phi_F
        const avg_grad =
            elem_gradient_field[owner_id].scale(interp_coeff).add(
                elem_gradient_field[neighbor_id].scale(1 - interp_coeff),
            );
        face_gradient_field[face.id] = avg_grad;
        if (apply_correction) {
            // Apply correction to force element centroid values to have
            // stronger influence on gradient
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
    const field = haibun.field;
    const geometry = haibun.geometry;

    const dtype = f64;
    const io = std.testing.io;
    const tol = 1e-3;
    var mesh = try haibun.io.read_json_mesh(
        "test-inputs/meshes/json/laplace_square.json",
        dtype,
        test_allocator,
        io,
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
    const field = haibun.field;
    const geometry = haibun.geometry;

    const dtype = f64;
    const io = std.testing.io;
    const tol = 1e-3;
    var mesh = try haibun.io.read_json_mesh(
        "test-inputs/meshes/json/laplace_square.json",
        dtype,
        test_allocator,
        io,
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
    // Gradient of phi
    const grad_phi = struct {
        fn fun(coord: Vec3(dtype)) Vec3(dtype) {
            return .{
                .x = 2 * coord.x * (1.0 + coord.y * coord.y),
                .y = 2 * coord.y * (1.0 + coord.x * coord.x),
                .z = 0,
            };
        }
    }.fun;

    // Map the gradient to the true face gradient array
    try field.map_vector_to_vector(
        dtype,
        grad_phi,
        face_centroids,
        face_grad_phi_true,
    );
    // Map phi into the element array
    try field.map_vector_to_scalar(dtype, phi, elem_centroids, elem_phi);
    // Map the gradient into the element gradient field
    try field.map_vector_to_vector(
        dtype,
        grad_phi,
        elem_centroids,
        elem_grad_phi,
    );

    const apply_correction = true;
    // Interpolate gradients to faces
    try interpolate_gradient_to_interior_faces(
        dtype,
        &mesh,
        "phi",
        apply_correction,
    );
    const face_grad_phi = try mesh.face_vector_field("grad_phi");
    // Map the true gradient to the boundary fields since we're only testing
    // the interpolation function for the interior faces.
    for (mesh.boundary_faces.?) |face| {
        face_grad_phi[face.id] = grad_phi(face_centroids[face.id]);
    }

    // Compute relative error between true and predicted values
    const relative_error = try field.reduce_vector_field_relative_error(
        dtype,
        face_grad_phi_true,
        face_grad_phi,
    );
    // std.debug.print("Relative error: {}\n", .{relative_error});
    try testing.expectApproxEqAbs(0, relative_error, tol);
}
