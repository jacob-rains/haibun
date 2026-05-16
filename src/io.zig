//! io.zig: Implements main routines for reading from/writing to files, including
//! mesh readers and writers, and CSV output functions.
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
const testing_allocator = testing.allocator;
const test_io = std.testing.io;

const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;

const haibun = @import("haibun.zig");
const Vec3 = haibun.vector3.Vector3;
const Mesh = haibun.mesh.Mesh;
const ScalarField = haibun.field.ScalarField;
const VectorField = haibun.field.VectorField;

pub const IoError = error{
    DimensionMismatch,
    OutOfMemory,
};
pub const JSONParseError = error{
    JSONSyntaxError,
    BoundaryReadFailure,
    PointReadFailure,
    FaceReadFailure,
    OwnerReadFailure,
    NeighborReadFailure,
};

const PatchMeta = struct {
    name: []const u8,
    type: []const u8,
    nFaces: usize,
    startFace: usize,
};

/// Polymesh with optional fields so we can load as much of the JSON file as
/// possible and then determine if there are errors afterwards
fn NullablePolymesh(comptime T: type) type {
    return struct {
        boundaries: ?[]PatchMeta = null,
        points: ?[][]T = null,
        faces: ?[][]usize = null,
        owners: ?[]usize = null,
        neighbors: ?[]usize = null,
    };
}

/// Intermediate representation of mesh that can be used to construct the full
/// haibun Mesh instance
fn Polymesh(comptime T: type) type {
    return struct {
        boundaries: []PatchMeta,
        points: [][]T,
        faces: [][]usize,
        owners: []usize,
        neighbors: []usize,
    };
}

/// Converts from the intermediate Polymesh representation to the full haibun
/// Mesh instance
fn polymesh_to_mesh(
    comptime T: type,
    allocator: Allocator,
    pmesh: Polymesh(T),
) !Mesh(T) {
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const arena_allocator = arena.allocator();
    // Strip the extra data and get the desired struct
    // Compute the number of elements from the owners vector
    const num_elements: usize = std.mem.max(usize, pmesh.owners) + 1;
    // Initialize temporary elements list
    var elements = try arena_allocator.alloc(ArrayList(usize), num_elements);
    // Initialize each element
    for (elements) |*elem| {
        elem.* = .empty;
    }

    // Initialize mesh
    var mesh = try Mesh(T).init(allocator);
    errdefer mesh.deinit();
    try mesh.init_nodes(pmesh.points.len);
    try mesh.init_faces(pmesh.faces.len);
    try mesh.init_elements(num_elements);
    try mesh.init_owners(pmesh.owners.len);
    try mesh.init_neighbors(pmesh.neighbors.len);

    // Assign nodes
    for (0.., mesh.nodes.?) |i_node, *node| {
        node.x = pmesh.points[i_node][0];
        node.y = pmesh.points[i_node][1];
        node.z = pmesh.points[i_node][2];
    }
    // Assign faces and populate temporary element array
    for (0.., mesh.faces.?) |i_face, *face| {
        // Initialize node list for current face
        const nodes_i = try mesh.arena.?.allocator().alloc(
            usize,
            pmesh.faces[i_face].len,
        );
        // Copy json data to node list
        @memcpy(nodes_i, pmesh.faces[i_face]);
        // Copy data to mesh
        face.* = .{
            .id = i_face,
            .nodes = nodes_i,
        };

        // Get owner of current face
        const owner_i = pmesh.owners[i_face];
        // Add current face to owner element's set of faces
        try elements[owner_i].append(arena_allocator, i_face);
        // If the current face is an internal face...
        if (i_face < pmesh.neighbors.len) {
            // Get neighbor of current face
            const neighbor_i = pmesh.neighbors[i_face];
            // Add current face to neighbor element's set of faces
            try elements[neighbor_i].append(arena_allocator, i_face);
        }
    }
    // Take temporary elements array and save them to the mesh
    for (0.., mesh.elements.?) |i_elem, *elem| {
        // Initialize face list for current element
        const faces_i = try mesh.arena.?.allocator().alloc(
            usize,
            elements[i_elem].items.len,
        );
        // Copy json data to face list
        @memcpy(faces_i, elements[i_elem].items);
        // Copy data to mesh
        elem.* = .{
            .id = i_elem,
            .faces = faces_i,
        };
    }

    // Copy owner data to mesh
    try mesh.set_owners(pmesh.owners);
    // Copy neighbor data to mesh
    try mesh.set_neighbors(pmesh.neighbors);

    return mesh;
}

fn print_boundaries(boundaries: []PatchMeta) void {
    for (boundaries) |boundary| {
        std.debug.print("{{\n", .{});
        std.debug.print("\tname: {s}\n", .{boundary.name});
        std.debug.print("\ttype: {s}\n", .{boundary.type});
        std.debug.print("\tnFaces: {}\n", .{boundary.nFaces});
        std.debug.print("\tstartFace: {}\n", .{boundary.startFace});
        std.debug.print("}}\n", .{});
    }
}

/// Zig's JSON parser throws a MissingField error whenever the destination struct
/// contains a non-optional field that isn't present in the JSON file, but doesn't
/// specify which field is actually missing.  So we just parse the JSON file as
/// much as possible, and check here for what was missing.
fn check_successful_json_mesh(
    comptime T: type,
    mesh: NullablePolymesh(T),
) JSONParseError!Polymesh(T) {
    if (mesh.points == null) return JSONParseError.PointReadFailure;
    if (mesh.faces == null) return JSONParseError.FaceReadFailure;
    if (mesh.owners == null) return JSONParseError.OwnerReadFailure;
    if (mesh.neighbors == null) return JSONParseError.NeighborReadFailure;
    if (mesh.boundaries == null) return JSONParseError.BoundaryReadFailure;
    return .{
        .points = mesh.points.?,
        .faces = mesh.faces.?,
        .owners = mesh.owners.?,
        .neighbors = mesh.neighbors.?,
        .boundaries = mesh.boundaries.?,
    };
}

/// Reads a json mesh file and returns a haibun Mesh
pub fn read_json_mesh(
    mesh_filename: []const u8,
    comptime T: type,
    allocator: Allocator,
    io: std.Io,
) !Mesh(T) {
    // Structure of JSON file
    const JSONMesh = NullablePolymesh(T);
    // Arena for memory generated purely for this current function
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const arena_allocator = arena.allocator();
    // Read file
    const json_text = try std.Io.Dir.cwd().readFileAlloc(
        io,
        mesh_filename,
        arena_allocator,
        .unlimited,
    );

    if (!(std.json.validate(arena_allocator, json_text) catch {
        return IoError.OutOfMemory;
    })) return JSONParseError.JSONSyntaxError;

    // Parse the full file as the JSON object
    const json_mesh = try std.json.parseFromSliceLeaky(
        JSONMesh,
        arena_allocator,
        json_text,
        // This suppresses errors for when the input doesn't match the expected
        // struct.  It should probably be false in the future once I've worked
        // out the best way to serialize boundaries
        .{ .ignore_unknown_fields = true },
    );
    const polymesh = try check_successful_json_mesh(T, json_mesh);
    return polymesh_to_mesh(T, allocator, polymesh);
}

/// Takes a scalar field and a coordinate field and saves it to a csv file
/// with given filename.  The data is stored as columns in the csv file, with columns:
///     x | y | z | field
/// Note the name of the field is NOT stored in the file.  I may change this in
/// the future but for now I'm just saving the field name as the file name
pub fn scalar_field_to_csv(
    filename: []const u8,
    comptime T: type,
    io: std.Io,
    coord_field: VectorField(T),
    scalar_field: ScalarField(T),
) !void {
    if (coord_field.len != scalar_field.len) return IoError.DimensionMismatch;

    var csv_file: std.Io.File = try std.Io.Dir.cwd().createFile(io, filename, .{});
    defer csv_file.close(io);

    var fmt_buf: [128]u8 = undefined;
    try csv_file.writeStreamingAll(io, "\"x\",\"y\",\"z\",\"field\"\n");
    for (0..coord_field.len) |i_field| {
        try csv_file.writeStreamingAll(io, try std.fmt.bufPrint(
            &fmt_buf,
            "{e},{e},{e},",
            .{
                coord_field[i_field].x,
                coord_field[i_field].y,
                coord_field[i_field].z,
            },
        ));
        try csv_file.writeStreamingAll(io, try std.fmt.bufPrint(
            &fmt_buf,
            "{e}\n",
            .{scalar_field[i_field]},
        ));
    }
}

/// Takes a vector field and a coordinate field and saves it to a csv file
/// with given filename.  The data is stored as columns in the csv file, with columns:
///     x | y | z | field_x | field_y | field_z
/// Note the name of the field is NOT stored in the file.  I may change this in
/// the future but for now I'm just saving the field name as the file name
pub fn vector_field_to_csv(
    filename: []const u8,
    comptime T: type,
    io: std.Io,
    coord_field: VectorField(T),
    vector_field: VectorField(T),
) !void {
    if (coord_field.len != vector_field.len) return IoError.DimensionMismatch;

    var csv_file: std.Io.File = try std.Io.Dir.cwd().createFile(io, filename, .{});
    defer csv_file.close(io);

    var fmt_buf: [128]u8 = undefined;
    try csv_file.writeStreamingAll(
        io,
        "\"x\",\"y\",\"z\",\"field_x\",\"field_y\",\"field_z\"\n",
    );
    for (0..coord_field.len) |i_field| {
        try csv_file.writeStreamingAll(io, try std.fmt.bufPrint(
            &fmt_buf,
            "{e},{e},{e},",
            .{
                coord_field[i_field].x,
                coord_field[i_field].y,
                coord_field[i_field].z,
            },
        ));
        try csv_file.writeStreamingAll(io, try std.fmt.bufPrint(
            &fmt_buf,
            "{e},{e},{e}\n",
            .{
                vector_field[i_field].x,
                vector_field[i_field].y,
                vector_field[i_field].z,
            },
        ));
    }
}

/// Reads a polymesh directory and returns a haibun Mesh instance.  Currently
/// not implemented but will be.
pub fn read_polymesh(
    mesh_dir: []const u8,
    allocator: Allocator,
    comptime T: type,
) !Mesh(T) {
    const mesh = try Mesh(T).init(allocator);
    _ = mesh_dir;
    return mesh;
}

test "test_read_polymesh" {
    const dtype = f64;
    var mesh = try read_polymesh("tmp", testing_allocator, dtype);
    defer mesh.deinit();
    // mesh.print();
}

test "test_read_json_boundary" {
    const Face = haibun.mesh.Face;
    const Element = haibun.mesh.Element;
    const Set = haibun.set.Set;

    _ = Face;
    _ = Element;
    _ = Set;

    const dtype = f64;
    var mesh = try read_json_mesh(
        "test-inputs/meshes/json/elbow-with-boundary.json",
        dtype,
        testing_allocator,
        test_io,
    );
    defer mesh.deinit();
}

test "test_read_json" {
    const Face = haibun.mesh.Face;
    const Element = haibun.mesh.Element;
    const Set = haibun.set.Set;

    const dtype = f64;
    var mesh = try read_json_mesh(
        "test-inputs/meshes/json/nonorthogonal.json",
        dtype,
        testing_allocator,
        test_io,
    );
    defer mesh.deinit();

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

    var true_mesh = try Mesh(dtype).init(testing_allocator);
    defer true_mesh.deinit();
    try true_mesh.set_nodes(
        &[_]Vec3(dtype){
            n_0, n_1, n_2, n_3, n_4,  n_5, //
            n_6, n_7, n_8, n_9, n_10, n_11,
        },
    );
    try true_mesh.set_faces(
        &[_]Face{ f_0, f_1, f_2, f_3, f_4, f_5, f_6, f_7, f_8, f_9, f_10 },
    );
    try true_mesh.set_elements(&[_]Element{ e_0, e_1 });
    try true_mesh.set_owners(&[_]usize{ 0, 0, 1, 0, 0, 0, 0, 1, 1, 0, 1 });
    try true_mesh.set_neighbors(&[_]usize{1});
    true_mesh.process_connectivity();

    try testing.expectEqual(mesh.nodes.?.len, true_mesh.nodes.?.len);
    try testing.expectEqual(mesh.faces.?.len, true_mesh.faces.?.len);
    try testing.expectEqual(mesh.elements.?.len, true_mesh.elements.?.len);
    try testing.expectEqual(mesh.owners.?.len, true_mesh.owners.?.len);
    try testing.expectEqual(mesh.neighbors.?.len, true_mesh.neighbors.?.len);

    for (true_mesh.nodes.?, mesh.nodes.?) |true_node, node| {
        try testing.expect(node.equals(true_node));
    }
    for (true_mesh.faces.?, mesh.faces.?) |true_face, face| {
        try testing.expectEqual(face.id, true_face.id);
        try testing.expect(
            std.mem.eql(usize, face.nodes, true_face.nodes),
        );
    }
    for (true_mesh.elements.?, mesh.elements.?) |true_elem, elem| {
        try testing.expectEqual(elem.id, true_elem.id);
        var elem_faces = Set(usize).init(testing_allocator);
        defer elem_faces.deinit();
        var true_faces = Set(usize).init(testing_allocator);
        defer true_faces.deinit();

        try elem_faces.insert_slice(elem.faces);
        try true_faces.insert_slice(true_elem.faces);

        try testing.expect(elem_faces.equals(true_faces));
    }
    for (true_mesh.owners.?, mesh.owners.?) |true_owner_id, owner_id| {
        try testing.expectEqual(owner_id, true_owner_id);
    }
    for (
        true_mesh.neighbors.?,
        mesh.neighbors.?,
    ) |true_neighbor_id, neighbor_id| {
        try testing.expectEqual(neighbor_id, true_neighbor_id);
    }
}

// test "test_read_2D_Cube" {
//     const geometry = haibun.geometry;
//
//     const dtype = f64;
//     var mesh = try read_json_mesh(
//         dtype,
//         testing_allocator,
//         "test-inputs/meshes/json/2DCube.json",
//     );
//     defer mesh.deinit();
//     mesh.process_connectivity();
//     try geometry.process_mesh_geometry(dtype, &mesh);
// }

test "test_fields_to_csv" {
    const explicit = haibun.calculus.explicit;
    const geometry = haibun.geometry;
    const field = haibun.field;

    const dtype = f64;
    var mesh = try read_json_mesh(
        "test-inputs/meshes/json/nonorthogonal.json",
        dtype,
        testing_allocator,
        test_io,
    );
    defer mesh.deinit();
    mesh.process_connectivity();
    try geometry.process_mesh_geometry(dtype, &mesh);

    const face_centroids = try mesh.face_vector_field_const("centroid");
    const elem_centroids = try mesh.elem_vector_field_const("centroid");

    const face_phi = try mesh.init_face_scalar_field("phi");
    const elem_phi = try mesh.init_elem_scalar_field("phi");
    const elem_true_grad_phi = try mesh.init_elem_vector_field("true_grad_phi");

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

    try field.map_vector_to_scalar(dtype, phi, face_centroids, face_phi);
    try field.map_vector_to_scalar(dtype, phi, elem_centroids, elem_phi);
    try field.map_vector_to_vector(
        dtype,
        grad_phi,
        elem_centroids,
        elem_true_grad_phi,
    );

    try explicit.compute_element_gradients(dtype, &mesh, "phi");
    const elem_grad_phi = try mesh.elem_vector_field_const("grad_phi");

    try scalar_field_to_csv(
        "test-outputs/elem_phi.csv",
        dtype,
        test_io,
        elem_centroids,
        elem_phi,
    );
    try scalar_field_to_csv(
        "test-outputs/face_phi.csv",
        dtype,
        test_io,
        face_centroids,
        face_phi,
    );
    try vector_field_to_csv(
        "test-outputs/elem_grad_phi.csv",
        dtype,
        test_io,
        elem_centroids,
        elem_grad_phi,
    );
    try vector_field_to_csv(
        "test-outputs/elem_true_grad_phi.csv",
        dtype,
        test_io,
        elem_centroids,
        elem_true_grad_phi,
    );
}
