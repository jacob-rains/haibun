const std = @import("std");
const testing = std.testing;

const Allocator = std.mem.Allocator;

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
    var file = try std.fs.cwd().openFile(mesh_filename, .{ .mode = .read_only });
    defer file.close();

    var read_buffer: [8 * 1024]u8 = undefined;
    var file_reader = file.reader(&read_buffer);

    const json_text = try file_reader.interface.readAlloc(allocator, MAX_JSON_SIZE);
    defer allocator.free(json_text);

    const parsed = try std.json.parseFromSlice(JSONMesh, allocator, json_text, .{});
    std.debug.print("Parsed Data: {}\n", .{parsed});

    const mesh = Mesh(T).init(allocator);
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
    const mesh = try read_json("src/test-inputs/nonorthogonal.json", testing.allocator, dtype);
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
