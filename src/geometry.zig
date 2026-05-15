//! geometry.zig: Defines functions for computing geomtric quantities of mesh
//! data, such as surface areas, volumes, and centroids.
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
const Allocator = std.mem.Allocator;
const testing = std.testing;
const test_allocator = testing.allocator;

const haibun = @import("haibun.zig");
const vector3 = haibun.vector3;

const Vec3 = vector3.Vector3;
const Face = haibun.mesh.Face;
const Element = haibun.mesh.Element;
const Mesh = haibun.mesh.Mesh;
const Set = haibun.set.Set;

const dot = vector3.dot;
const cross = vector3.cross;
const norm = vector3.norm;

// Which kind of correction should be applied to account for the face surface
// area vector and element centroid-centroid not being aligned
pub const NonOrthogonalCorrectionType = enum {
    Minimum, // Minimizes the correction applied
    // (High non-orthogonality means high correction)
    Orthogonal, // Does not modify the contribution of element centroid values
    OverRelaxed, // Maximizes contribution of element centroid values
    // when grid is highly non-orthgonal
};
// Chooses which point on the element centroid-centroid line to interpolate
// field values, which will then be corrected with the gradient to determine
// the value at the face centroid
pub const SkewnessCorrectionType = enum {
    Minimum, // Point chosen at minimum distance to face centroid
    Intersection, // Point that intersects the face
    Midpoint, // Midpoint of centroid-centroid line
};

// Face geometry

/// Computes the area of a triangle defined by v_1, v_2, v_3
fn triangle_area(
    comptime T: type,
    v_1: Vec3(T),
    v_2: Vec3(T),
    v_3: Vec3(T),
) Vec3(T) {
    // return 0.5*[(v_2 - v_1) x (v_3 - v_1)]
    return cross(T, v_2.sub(v_1), v_3.sub(v_1)).scale(0.5);
}

/// Computes the centroid of a triangle defined by v_1, v_2, v_3
fn triangle_centroid(
    comptime T: type,
    v_1: Vec3(T),
    v_2: Vec3(T),
    v_3: Vec3(T),
) Vec3(T) {
    // return (v_1 + v_2 + v_3) / 3
    return (v_1.add(v_2).add(v_3)).scale(1.0 / 3.0);
}

/// Computes the geometric center of a face
fn face_center(comptime T: type, mesh: Mesh(T), face: Face) !Vec3(T) {
    var center: Vec3(T) = vector3.zero(T);
    // This is simply the average of all the nodes comprising the face
    for (face.nodes) |node_id| {
        center.add_eq(
            mesh.nodes.?[node_id].scale(
                1.0 / @as(T, @floatFromInt(face.nodes.len)),
            ),
        );
    }
    return center;
}

/// Computes the area and centroid of a face.
fn face_area_centroid(comptime T: type, mesh: Mesh(T), face: Face) !struct {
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
    centroid.scale_eq(norm(T, area));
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
        centroid.add_eq(centroid_i.scale(norm(T, area_i)));
    }
    return .{
        .area = area,
        .centroid = centroid.scale(1.0 / norm(T, area)),
    };
}

fn face_interpolation_coefficient(
    comptime T: type,
    neighbor_distance: Vec3(T),
    skewness_distance: Vec3(T),
    owner_neighbor_distance: Vec3(T),
) T {
    return norm(T, neighbor_distance.add(skewness_distance)) //
    / norm(T, owner_neighbor_distance);
}

fn non_orthogonal_correction_minimum(
    comptime T: type,
    face_area: Vec3(T),
    face_owner_neighbor_distance: Vec3(T),
) T {
    return dot(T, face_area, face_owner_neighbor_distance) //
    / norm(T, face_owner_neighbor_distance);
}

fn non_orthogonal_correction_orthogonal(
    comptime T: type,
    face_area: Vec3(T),
    face_owner_neighbor_distance: Vec3(T),
) T {
    return norm(T, face_area) / norm(T, face_owner_neighbor_distance);
}

fn non_orthogonal_correction_over_relaxed(
    comptime T: type,
    face_area: Vec3(T),
    face_owner_neighbor_distance: Vec3(T),
) T {
    return dot(T, face_area, face_area) * norm(T, face_owner_neighbor_distance) //
    / dot(T, face_area, face_owner_neighbor_distance);
}

fn skewness_distance_midpoint(
    comptime T: type,
    face_centroid: Vec3(T),
    owner_centroid: Vec3(T),
    neighbor_centroid: Vec3(T),
) Vec3(T) {
    return face_centroid.sub(owner_centroid.add(neighbor_centroid).scale(0.5));
}

fn skewness_distance_intersection(
    comptime T: type,
    face_area: Vec3(T),
    face_centroid: Vec3(T),
    owner_centroid: Vec3(T),
    neighbor_centroid: Vec3(T),
) Vec3(T) {
    const rCF = neighbor_centroid.sub(owner_centroid);
    return face_centroid.sub(
        rCF.scale(
            dot(T, face_centroid, face_area) / dot(T, rCF, face_area),
        ),
    );
}

fn skewness_distance_minimum(
    comptime T: type,
    face_centroid: Vec3(T),
    owner_centroid: Vec3(T),
    neighbor_centroid: Vec3(T),
) Vec3(T) {
    const rCF = neighbor_centroid.sub(owner_centroid);
    return face_centroid.sub(owner_centroid.add(rCF.scale(
        dot(T, face_centroid.sub(owner_centroid), rCF) / dot(T, rCF, rCF),
    )));
}

// Computes the skewness distance for a face
inline fn face_skewness_distance(
    comptime T: type,
    face_area: Vec3(T),
    face_centroid: Vec3(T),
    owner_centroid: Vec3(T),
    neighbor_centroid: Vec3(T),
    correction_type: SkewnessCorrectionType,
) Vec3(T) {
    return switch (correction_type) {
        .Midpoint => skewness_distance_midpoint(
            T,
            face_centroid,
            owner_centroid,
            neighbor_centroid,
        ),
        .Intersection => skewness_distance_intersection(
            T,
            face_area,
            face_centroid,
            owner_centroid,
            neighbor_centroid,
        ),
        .Minimum => skewness_distance_minimum(
            T,
            face_centroid,
            owner_centroid,
            neighbor_centroid,
        ),
    };
}

// Compute the geometric diffusion coefficient for a face
inline fn face_geometric_diffusion(
    comptime T: type,
    face_area: Vec3(T),
    face_owner_neighbor_distance: Vec3(T),
    correction_type: NonOrthogonalCorrectionType,
) T {
    return switch (correction_type) {
        .Minimum => non_orthogonal_correction_minimum(
            T,
            face_area,
            face_owner_neighbor_distance,
        ),
        .Orthogonal => non_orthogonal_correction_orthogonal(
            T,
            face_area,
            face_owner_neighbor_distance,
        ),
        .OverRelaxed => non_orthogonal_correction_over_relaxed(
            T,
            face_area,
            face_owner_neighbor_distance,
        ),
    };
}

// Element geometry

/// Computes the volume of a pyramid specified
/// by a face object and a single vertex
fn pyr_volume(
    comptime T: type,
    apex: Vec3(T),
    base_area: Vec3(T),
    base_centroid: Vec3(T),
) T {
    // vol = |<C, Sf> - <A, Sf>| / 3
    const val_1: T = dot(T, base_centroid, base_area);
    const val_2: T = dot(T, apex, base_area);
    return @abs((val_1 - val_2) / 3);
}

/// Computes the centroid of a pyramid specified
/// by a face object and a single vertex
fn pyr_centroid(
    comptime T: type,
    apex: Vec3(T),
    base_centroid: Vec3(T),
) Vec3(T) {
    // C = A / 4 + 3 * B_C / 4
    return apex.scale(0.25).add(base_centroid.scale(0.75));
}

/// Computes the geometric center of an element
fn element_center(comptime T: type, mesh: Mesh(T), elem: Element) !Vec3(T) {
    var center: Vec3(T) = vector3.zero(T);
    // Create a set of nodes that comprise element.  Avoids duplicate entries
    // by using a Set.
    var unique_nodes = Set(usize).init(mesh.arena.?.allocator());
    defer unique_nodes.deinit();
    // Loop over each face
    for (elem.faces) |face_id| {
        // Loop over each node in the face
        for (mesh.faces.?[face_id].nodes) |node_id| {
            // If the node hasn't been added, add it.
            if (!unique_nodes.contains(node_id)) {
                try unique_nodes.insert(node_id);
                center.add_eq(mesh.nodes.?[node_id]);
            }
        }
    }
    return center.scale(1.0 / @as(T, @floatFromInt(unique_nodes.size())));
}

/// Computes the centroid and volume of an element
fn element_centroid_volume(
    comptime T: type,
    mesh: Mesh(T),
    elem: Element,
) !struct {
    volume: T,
    centroid: Vec3(T),
} {
    const center: Vec3(T) = try element_center(T, mesh, elem);
    // Initialize values
    var centroid: Vec3(T) = vector3.zero(T);
    var volume: T = 0;
    // Get face data from mesh
    const face_areas = try mesh.face_vector_field_const("area");
    const face_centroids = try mesh.face_vector_field_const("centroid");
    // Loop over faces and compute volume and centroids of sub-pyramids
    for (elem.faces) |face_id| {
        const tmp_vol =
            pyr_volume(T, center, face_areas[face_id], face_centroids[face_id]);
        const tmp_centroid = pyr_centroid(T, center, face_centroids[face_id]);

        volume += tmp_vol;
        centroid.add_eq(tmp_centroid.scale(tmp_vol));
    }
    return .{
        .volume = volume,
        .centroid = centroid.scale(1.0 / volume),
    };
}

/// Loops through a mesh, computes, and assigns the area and centroid
/// vector fields to all of its faces
fn process_face_geometry(comptime T: type, mesh: *Mesh(T)) !void {
    var face_areas = try mesh.init_face_vector_field("area");
    var face_centroids = try mesh.init_face_vector_field("centroid");

    for (mesh.faces.?) |face| {
        const area_centroid = try face_area_centroid(T, mesh.*, face);
        face_areas[face.id] = area_centroid.area;
        face_centroids[face.id] = area_centroid.centroid;
    }
}

/// Loops through a mesh, computes, and assigns the volume and centroid
/// vector fields to all of its elements
fn process_element_geometry(comptime T: type, mesh: *Mesh(T)) !void {
    var elem_volumes = try mesh.init_elem_scalar_field("volume");
    var elem_centroids = try mesh.init_elem_vector_field("centroid");

    for (mesh.elements.?) |elem| {
        const centroid_volume = try element_centroid_volume(T, mesh.*, elem);
        elem_volumes[elem.id] = centroid_volume.volume;
        elem_centroids[elem.id] = centroid_volume.centroid;
    }
}

/// Compute the various relevant distances corresponding
/// to each face.
///          ______
/// ____    /
///     \  /
///      \/
/// C    |      x F
///  x   x f
///      |
///      /\
/// ____/  \_______
/// Here we have:
/// owner_distance = f - C
/// neighbor_distance = F - f
/// owner_neighbor_distance = F - C = owner_distance + neighbor_distance
fn process_face_distances(comptime T: type, mesh: *Mesh(T)) !void {
    var face_owner_distances =
        try mesh.init_face_vector_field("owner_distance");
    var face_neighbor_distances =
        try mesh.init_face_vector_field("neighbor_distance");
    var face_owner_neighbor_distances =
        try mesh.init_face_vector_field("owner_neighbor_distance");
    var face_skewness_distances =
        try mesh.init_face_vector_field("skewness_distance");

    const face_areas = try mesh.face_vector_field("area");
    const face_centroids = try mesh.face_vector_field("centroid");
    const elem_centroids = try mesh.elem_vector_field("centroid");

    for (mesh.faces.?) |face| {
        const face_owner_id = mesh.owners.?[face.id];
        face_owner_distances[face.id] =
            face_centroids[face.id].sub(elem_centroids[face_owner_id]);
        // Initialize owner-neighbor distance as owner distance.
        // If face is not a boundary face, add neighbor distance.
        face_owner_neighbor_distances[face.id] = face_owner_distances[face.id];

        // If the face is an internal face, compute the neighbor distance.
        // Otherwise, the face is a boundary face and has neighbor distance 0.
        if (face.id < mesh.neighbors.?.len) {
            const face_neighbor_id = mesh.neighbors.?[face.id];
            face_neighbor_distances[face.id] =
                elem_centroids[face_neighbor_id].sub(face_centroids[face.id]);

            face_owner_neighbor_distances[face.id].add_eq(
                face_neighbor_distances[face.id],
            );

            face_skewness_distances[face.id] = face_skewness_distance(
                T,
                face_areas[face.id],
                face_centroids[face.id],
                elem_centroids[face_owner_id],
                elem_centroids[face_neighbor_id],
                .Minimum,
            );
        } else {
            face_neighbor_distances[face.id] = vector3.zero(T);
            face_skewness_distances[face.id] = vector3.zero(T);
        }
    }
}

/// Computes geometric diffusion coefficient for each face in the mesh.
fn process_face_coefficients(comptime T: type, mesh: *Mesh(T)) !void {
    var face_geometric_diffusions =
        try mesh.init_face_scalar_field("geometric_diffusion");
    var face_interp_coeffs =
        try mesh.init_face_scalar_field("interpolation_coefficient");

    const face_areas = try mesh.face_vector_field("area");
    const face_neighbor_distances =
        try mesh.face_vector_field("neighbor_distance");
    const face_owner_neighbor_distances =
        try mesh.face_vector_field("owner_neighbor_distance");
    const face_skewness_distances =
        try mesh.face_vector_field("skewness_distance");

    for (mesh.faces.?) |face| {
        const fon_dist = face_owner_neighbor_distances[face.id];
        face_geometric_diffusions[face.id] = face_geometric_diffusion(
            T,
            face_areas[face.id],
            fon_dist,
            .Orthogonal,
        );
        face_interp_coeffs[face.id] = face_interpolation_coefficient(
            T,
            face_neighbor_distances[face.id],
            face_skewness_distances[face.id],
            face_owner_neighbor_distances[face.id],
        );
    }
}

/// Calls processing methods for mesh subcomponents
pub fn process_mesh_geometry(comptime T: type, mesh: *Mesh(T)) !void {
    try process_face_geometry(T, mesh);
    try process_element_geometry(T, mesh);
    try process_face_distances(T, mesh);
    try process_face_coefficients(T, mesh);
}

test "test_element_centroid" {
    const dtype = f64;
    const n_0 = Vec3(dtype){ .x = 1.0, .y = 6.4, .z = 0.0 };
    const n_1 = Vec3(dtype){ .x = 0.0, .y = 4.0, .z = 0.0 };
    const n_2 = Vec3(dtype){ .x = 0.4, .y = 0.0, .z = 0.0 };
    const n_3 = Vec3(dtype){ .x = 2.0, .y = 0.2, .z = 0.0 };
    const n_4 = Vec3(dtype){ .x = 2.4, .y = 4.0, .z = 0.0 };
    const n_5 = Vec3(dtype){ .x = 1.0, .y = 3.0, .z = 1.0 };

    const f_0 = Face{ .id = 0, .nodes = &[_]usize{ 0, 1, 2, 3, 4 } };
    const f_1 = Face{ .id = 1, .nodes = &[_]usize{ 0, 1, 5 } };
    const f_2 = Face{ .id = 2, .nodes = &[_]usize{ 1, 2, 5 } };
    const f_3 = Face{ .id = 3, .nodes = &[_]usize{ 2, 3, 5 } };
    const f_4 = Face{ .id = 4, .nodes = &[_]usize{ 3, 4, 5 } };
    const f_5 = Face{ .id = 5, .nodes = &[_]usize{ 4, 0, 5 } };

    const e_0 = Element{ .id = 0, .faces = &[_]usize{ 0, 1, 2, 3, 4, 5 } };

    var mesh = try Mesh(dtype).init(test_allocator);
    defer mesh.deinit();
    try mesh.set_nodes(&[_]Vec3(dtype){ n_0, n_1, n_2, n_3, n_4, n_5 });
    try mesh.set_faces(&[_]Face{ f_0, f_1, f_2, f_3, f_4, f_5 });
    try mesh.set_elements(&[_]Element{e_0});
    try mesh.set_owners(&[_]usize{ 0, 0, 0, 0, 0, 0 });
    try mesh.set_neighbors(&[_]usize{});
    mesh.process_connectivity();

    // mesh.print();

    try process_mesh_geometry(dtype, &mesh);

    const true_centroid = Vec3(dtype){
        .x = 1.1308988764044945,
        .y = 2.9146067415730337,
        .z = 0.25,
    };
    const true_volume: dtype = 3.56;

    const centroid_volume = try element_centroid_volume(dtype, mesh, e_0);
    const test_centroid = centroid_volume.centroid;
    const test_volume = centroid_volume.volume;

    try testing.expectApproxEqRel(true_volume, test_volume, 1e-10);
    try testing.expect(true_centroid.isclose(test_centroid, 1e-10));
}

test "test_element_process_geometry" {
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
    // 4(2 3 9 8)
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
    const e_1 = Element{ .id = 1, .faces = &[_]usize{ 0, 2, 7, 8, 10 } };

    var mesh = try Mesh(dtype).init(test_allocator);
    defer mesh.deinit();
    try mesh.set_nodes(
        &[_]Vec3(dtype){
            n_0, n_1, n_2, n_3, n_4,  n_5, //
            n_6, n_7, n_8, n_9, n_10, n_11,
        },
    );
    try mesh.set_faces(
        &[_]Face{ f_0, f_1, f_2, f_3, f_4, f_5, f_6, f_7, f_8, f_9, f_10 },
    );
    try mesh.set_elements(&[_]Element{ e_0, e_1 });
    try mesh.set_owners(&[_]usize{ 0, 0, 1, 0, 0, 0, 0, 1, 1, 0, 1 });
    try mesh.set_neighbors(&[_]usize{1});
    mesh.process_connectivity();

    try process_mesh_geometry(dtype, &mesh);
}

// test "test_face_process_geometry" {
//     const dtype = f64;
//     std.debug.print("\n", .{});
//     var node_0 = Node(dtype){
//         .id = 0,
//         .vector = Vec3(dtype){
//             .x = -0.6169610992422154,
//             .y = 0.2442175420796637,
//             .z = -0.1245445219857710,
//         },
//     };
//     var node_1 = Node(dtype){
//         .id = 1,
//         .vector = Vec3(dtype){
//             .x = 0.5707171674275384,
//             .y = 0.5599516162376070,
//             .z = -0.4548147894347168,
//         },
//     };
//     var node_2 = Node(dtype){
//         .id = 2,
//         .vector = Vec3(dtype){
//             .x = -0.4470714897138066,
//             .y = 0.6037443550700385,
//             .z = 0.9162787073674103,
//         },
//     };
//     var node_3 = Node(dtype){
//         .id = 3,
//         .vector = Vec3(dtype){
//             .x = -0.8843654600842666,
//             .y = 0.5019902510469174,
//             .z = 1.0880574634009494,
//         },
//     };
//     // Initialize the face
//     var face: Face(dtype) = try Face(dtype).init(0, 4, test_allocator);
//     defer face.deinit();
//     // Add nodes to the face
//     face.nodes[0] = &node_0;
//     face.nodes[1] = &node_1;
//     face.nodes[2] = &node_2;
//     face.nodes[3] = &node_3;
//     // Compute area, normal vector, and centroid
//     try face.process_geometry();
//
//     const test_area: dtype = face.area.?;
//     const true_area: dtype = 0.9744291238209712;
//
//     const test_normal: Vec3(dtype) = face.normal.?;
//     const true_normal: Vec3(dtype) = Vec3(dtype){
//         .x = 0.3155855383288899,
//         .y = -0.9116115890309876,
//         .z = 0.2633820015529965,
//     };
//
//     const test_center: Vec3(dtype) = try face.center();
//     const true_center: Vec3(dtype) = Vec3(dtype){
//         .x = -0.34442022040318754,
//         .y = 0.4774759411085567,
//         .z = 0.3562442148369680,
//     };
//
//     const test_centroid: Vec3(dtype) = face.centroid.?;
//     const true_centroid: Vec3(dtype) = Vec3(dtype){
//         .x = -0.2966644916745366,
//         .y = 0.46403744927096613,
//         .z = 0.2525100868545437,
//     };
//
//     try testing.expect(face.equals(face));
//     try testing.expectApproxEqRel(true_area, test_area, 1e-10);
//     try testing.expect(true_normal.isclose(test_normal, 1e-10));
//     try testing.expect(true_center.isclose(test_center, 1e-10));
//     try testing.expect(true_centroid.isclose(test_centroid, 1e-10));
// }
