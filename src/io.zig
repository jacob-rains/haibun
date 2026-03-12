const std = @import("std");
const testing = std.testing;

const c = @cImport({
    @cInclude("regex.h");
});

const Allocator = std.mem.Allocator;

const vector3 = @import("vector3.zig");

const Vec3 = vector3.Vector3;
const Face = @import("face.zig").Face;
const Element = @import("element.zig").Element;
const Mesh = @import("mesh.zig").Mesh;

pub fn read_polymesh(mesh_dir: []const u8, allocator: Allocator, comptime T: type) Mesh(T) {
    const mesh = Mesh(T).init(allocator);
    std.debug.print("Mesh_dir: {s}\n", .{mesh_dir});
    return mesh;
}

test "test_read_polymesh" {
    const dtype = f64;
    std.debug.print("\n", .{});
    const mesh = read_polymesh("tmp", testing.allocator, dtype);
    mesh.print();
}

test "test_regex" {
    const reg = c.u_int32_t;
    std.debug.print("\ntest_regex:\n{}\n", .{reg});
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
