const std = @import("std");
const testing = std.testing;

const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;

const vector3 = @import("vector3.zig");

const Vec3 = vector3.Vector3;
const Face = @import("mesh.zig").Face;
const Element = @import("mesh.zig").Element;
const Mesh = @import("mesh.zig").Mesh;
const MAX_JSON_SIZE: usize = 5 * 1024 * 1024 * 1024;

pub fn read_json(mesh_filename: []const u8, allocator: Allocator, comptime T: type) !Mesh(T) {
    const JSONMesh = struct {
        points: [][]T,
        faces: [][]usize,
        owners: []usize,
        neighbors: []usize,
    };
    const json_text = try std.fs.cwd().readFileAlloc(allocator, mesh_filename, std.math.maxInt(usize));
    defer allocator.free(json_text);

    const parsed = try std.json.parseFromSlice(JSONMesh, allocator, json_text, .{});
    defer parsed.deinit();
    const json_mesh: JSONMesh = parsed.value;
    const num_elements: usize = std.mem.max(usize, json_mesh.owners) + 1;
    var elements = try allocator.alloc(ArrayList(usize), num_elements);

    var mesh = Mesh(T).init(allocator);
    try mesh.init_nodes(json_mesh.points.len);
    try mesh.init_faces(json_mesh.faces.len);
    try mesh.init_elements(num_elements);
    try mesh.init_owners(json_mesh.owners.len);
    try mesh.init_neighbors(json_mesh.neighbors.len);

    mesh.faces_managed = true;
    mesh.elems_managed = true;

    for (0.., mesh.nodes.?) |i, *node| {
        node.x = json_mesh.points[i][0];
        node.y = json_mesh.points[i][1];
        node.z = json_mesh.points[i][2];
    }
    for (0.., mesh.faces.?) |i, *face| {
        const nodes_i = try allocator.alloc(usize, json_mesh.faces[i].len);
        @memcpy(nodes_i, json_mesh.faces[i]);
        face.id = i;
        face.nodes = nodes_i;

        const owner_i = json_mesh.owners[face.id];
        mesh.elements.?
    }

    try mesh.set_owners(json_mesh.owners);
    try mesh.set_neighbors(json_mesh.neighbors);

    return mesh;
}

pub fn read_polymesh(mesh_dir: []const u8, allocator: Allocator, comptime T: type) Mesh(T) {
    const mesh = Mesh(T).init(allocator);
    _ = mesh_dir;
    return mesh;
}

test "test_read_polymesh" {
    const dtype = f64;
    const mesh = read_polymesh("tmp", testing.allocator, dtype);
    _ = mesh;
    // mesh.print();
}

test "test_read_json" {
    const dtype = f64;
    var mesh = try read_json("src/test-inputs/nonorthogonal.json", testing.allocator, dtype);
    defer mesh.deinit();
    mesh.print();
}

// /*--------------------------------*- C++ -*----------------------------------*\
// | =========                 |                                                 |
// | \\      /  F ield         | OpenFOAM: The Open Source CFD Toolbox           |
// |  \\    /   O peration     | Version:  v2012                                 |
// |   \\  /    A nd           | Website:  www.openfoam.com                      |
// |    \\/     M anipulation  |                                                 |
// \*---------------------------------------------------------------------------*/
// FoamFile
// {
//     version     2.0;
//     format      ascii;
//     class       vectorField;
//     location    "constant/polyMesh";
//     object      points;
// }
// // * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * //
//
//
// 12
// (
// (0 1 1)
// (0.5 3 1)
// (2.5 4 1)
// (3.5 1.5 1)
// (2 0 1)
// (6.75 5 1)
// (0 1 0)
// (0.5 3 0)
// (2.5 4 0)
// (3.5 1.5 0)
// (2 0 0)
// (6.75 5 0)
// )
//
//
// // ************************************************************************* //
//
