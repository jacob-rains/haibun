//! explicit.zig: Routines for explicitly computing various derivatives and integrals.
//! In contrast to implicit.zig, the results of these functions are available
//! immediately after calling.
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
const test_io = testing.io;

const haibun = @import("../haibun.zig");
const vector3 = haibun.vector3;

const Vec3 = vector3.Vector3;
const Element = haibun.mesh.Element;
const Mesh = haibun.mesh.Mesh;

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
    const field = haibun.field;
    const geometry = haibun.geometry;

    const dtype = f64;
    var mesh = try haibun.io.read_json_mesh(
        "test-inputs/meshes/json/laplace_square.json",
        dtype,
        test_allocator,
        test_io,
    );
    defer mesh.deinit();
    mesh.process_connectivity();
    // Process mesh geometry
    try geometry.process_mesh_geometry(dtype, &mesh);
    // Initialize testing scalar field
    const face_phi = try mesh.init_face_scalar_field("phi");
    const elem_phi = try mesh.init_elem_scalar_field("phi");
    const elem_true_grad_phi = try mesh.init_elem_vector_field("true_grad_phi");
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
            return Vec3(dtype){
                .x = 2 * coord.x * (1 + coord.y * coord.y),
                .y = 2 * coord.y * (1 + coord.x * coord.x),
                .z = 0,
            };
        }
    }.fun;
    // Apply phi and grad_phi across the face and element centroids
    try field.map_vector_to_scalar(dtype, phi, face_centroids, face_phi);
    try field.map_vector_to_scalar(dtype, phi, elem_centroids, elem_phi);
    try field.map_vector_to_vector(
        dtype,
        grad_phi,
        elem_centroids,
        elem_true_grad_phi,
    );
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
