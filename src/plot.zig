//! plot.zig: Defines several plotting functions useful for debugging and could
//! be used in the future for interactivity with the program.  So far it is
//! implemented as a very loose interface with gnuplot.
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
const Allocator = std.mem.Allocator;

const haibun = @import("haibun.zig");
const Vec3 = haibun.vector3.Vector3;
const Face = haibun.mesh.Face;
const Mesh = haibun.mesh.Mesh;
const SparseMatrix = haibun.matrix.SparseMatrix;
const DOKMatrix = haibun.matrix.DOKMatrix;
const CSRMatrix = haibun.matrix.CSRMatrix;
const DIAGMatrix = haibun.matrix.DIAGMatrix;

/// Plots a given face as a 3D polygon in gnuplot format and saves to given file
fn plot_face(
    comptime T: type,
    io: std.Io,
    fmt_buf: []u8,
    file: *std.Io.File,
    mesh: Mesh(T),
    face: Face,
) !void {
    try file.writeStreamingAll(io, try std.fmt.bufPrint(
        fmt_buf,
        "set object {} polygon from ",
        .{face.id + 1},
    ));
    for (face.nodes) |node_id| {
        try file.writeStreamingAll(io, try std.fmt.bufPrint(
            fmt_buf,
            "{}, {}, {} to ",
            .{
                mesh.nodes.?[node_id].x,
                mesh.nodes.?[node_id].y,
                mesh.nodes.?[node_id].z,
            },
        ));
    }
    try file.writeStreamingAll(io, try std.fmt.bufPrint(
        fmt_buf,
        "{}, {}, {}\n",
        .{
            mesh.nodes.?[face.nodes[0]].x,
            mesh.nodes.?[face.nodes[0]].y,
            mesh.nodes.?[face.nodes[0]].z,
        },
    ));
    try file.writeStreamingAll(io, "set object");
    try file.writeStreamingAll(
        io,
        try std.fmt.bufPrint(fmt_buf, " {} ", .{face.id + 1}),
    );
    try file.writeStreamingAll(
        io,
        "depthorder clip lw 2.0 dashtype solid fc rgb \"gray\" ",
    );
    try file.writeStreamingAll(
        io,
        "fillstyle transparent solid 0.80 border rgb \"black\"\n",
    );
}

/// Computes the box extents for a given mesh
fn mesh_extents(comptime T: type, mesh: Mesh(T)) struct {
    lower_bound: Vec3(T),
    upper_bound: Vec3(T),
} {
    var lower_bound = mesh.nodes.?[0];
    var upper_bound = mesh.nodes.?[0];
    for (mesh.nodes.?) |node| {
        lower_bound.x = @min(lower_bound.x, node.x);
        lower_bound.y = @min(lower_bound.y, node.y);
        lower_bound.z = @min(lower_bound.z, node.z);

        upper_bound.x = @max(upper_bound.x, node.x);
        upper_bound.y = @max(upper_bound.y, node.y);
        upper_bound.z = @max(upper_bound.z, node.z);
    }
    return .{
        .lower_bound = lower_bound,
        .upper_bound = upper_bound,
    };
}

pub fn plot_dok_matrix(
    comptime T: type,
    io: std.Io,
    matrix_file: *std.Io.File,
    matrix: DOKMatrix(T),
    fmt_buf: []u8,
) !void {
    var matrix_iterator = matrix.iterator();
    while (matrix_iterator.next()) |key_val| {
        try matrix_file.writeStreamingAll(io, try std.fmt.bufPrint(
            fmt_buf,
            "{} {}\n",
            .{ key_val.key_ptr.col, key_val.key_ptr.row },
        ));
    }
}

pub fn plot_csr_matrix(
    comptime T: type,
    io: std.Io,
    matrix_file: *std.Io.File,
    matrix: CSRMatrix(T),
    fmt_buf: []u8,
) !void {
    for (0..matrix.rows) |row_i| {
        for (matrix.row_ptrs[row_i]..matrix.row_ptrs[row_i + 1]) |col_j| {
            try matrix_file.writeStreamingAll(io, try std.fmt.bufPrint(
                fmt_buf,
                "{} {}\n",
                .{ matrix.col_indices[col_j], row_i },
            ));
        }
    }
}

pub fn plot_diag_matrix(
    comptime T: type,
    io: std.Io,
    matrix_file: *std.Io.File,
    matrix: DIAGMatrix(T),
    fmt_buf: []u8,
) !void {
    var matrix_iterator = matrix.iterator();
    while (matrix_iterator.next()) |key_val| {
        const diag_index = key_val.key_ptr.*;
        const diag = key_val.value_ptr;
        const start_col: usize = @intCast(@max(0, diag_index));
        const start_row: usize = @intCast(-@min(0, diag_index));
        for (
            start_row..start_row + diag.len,
            start_col..start_col + diag.len,
        ) |row, col| {
            try matrix_file.writeStreamingAll(io, try std.fmt.bufPrint(
                fmt_buf,
                "{} {}\n",
                .{ col, row },
            ));
        }
    }
}

pub fn plot_matrix(
    comptime T: type,
    io: std.Io,
    plot_file: *std.Io.File,
    matrix_file: *std.Io.File,
    matrix_filename: []const u8,
    matrix: SparseMatrix(T),
) !void {
    var fmt_buf: [128]u8 = undefined;
    // Write the plot file
    try plot_file.writeStreamingAll(io, "unset key\n");
    try plot_file.writeStreamingAll(io, "set yrange");
    try plot_file.writeStreamingAll(
        io,
        try std.fmt.bufPrint(&fmt_buf, " [ {} : 0 ]\n", .{matrix.nrows() - 1}),
    );
    try plot_file.writeStreamingAll(io, "set xrange");
    try plot_file.writeStreamingAll(
        io,
        try std.fmt.bufPrint(&fmt_buf, " [ 0 : {} ]\n", .{matrix.ncols() - 1}),
    );
    try plot_file.writeStreamingAll(
        io,
        try std.fmt.bufPrint(
            &fmt_buf,
            "plot '{s}' with points pointtype 7\n",
            .{matrix_filename},
        ),
    );
    // Write the matrix file
    switch (matrix) {
        .dok => |dokmatrix| try plot_dok_matrix(
            T,
            io,
            matrix_file,
            dokmatrix,
            &fmt_buf,
        ),
        .csr => |csrmatrix| try plot_csr_matrix(
            T,
            io,
            matrix_file,
            csrmatrix,
            &fmt_buf,
        ),
        .diag => |diagmatrix| try plot_diag_matrix(
            T,
            io,
            matrix_file,
            diagmatrix,
            &fmt_buf,
        ),
    }
}

pub fn plot_mesh_connectivity(
    comptime T: type,
    io: std.Io,
    allocator: Allocator,
    plot_file: *std.Io.File,
    matrix_file: *std.Io.File,
    matrix_filename: []const u8,
    mesh: Mesh(T),
) !void {
    var connectivity_matrix = SparseMatrix(T){
        .dok = .init(mesh.elements.?.len, mesh.elements.?.len),
    };
    defer connectivity_matrix.deinit(allocator);
    for (mesh.elements.?) |elem_i| {
        try connectivity_matrix.dok.set(allocator, .{
            .row = elem_i.id,
            .col = elem_i.id,
        }, 1);
        for (elem_i.faces) |face_j| {
            // Check if face is a boundary face
            if (face_j < mesh.neighbors.?.len) {
                const neighbor_j = mesh.elements.?[mesh.neighbors.?[face_j]];
                try connectivity_matrix.dok.set(allocator, .{
                    .row = elem_i.id,
                    .col = neighbor_j.id,
                }, 1);
                try connectivity_matrix.dok.set(allocator, .{
                    .row = neighbor_j.id,
                    .col = elem_i.id,
                }, 1);
            }
        }
    }
    try plot_matrix(
        T,
        io,
        plot_file,
        matrix_file,
        matrix_filename,
        connectivity_matrix,
    );
}

/// Plots all faces of a given mesh in gnuplot format
pub fn plot_mesh(
    comptime T: type,
    io: std.Io,
    file: *std.Io.File,
    mesh: Mesh(T),
) !void {
    const extents = mesh_extents(T, mesh);
    var fmt_buf: [128]u8 = undefined;
    try file.writeStreamingAll(io, "set style data lines\n");
    try file.writeStreamingAll(io, "set title \"Mesh\"\n");
    try file.writeStreamingAll(io, "set xrange");
    try file.writeStreamingAll(io, try std.fmt.bufPrint(&fmt_buf, " [ {} : {} ] ", .{
        extents.lower_bound.x,
        extents.upper_bound.x,
    }));
    try file.writeStreamingAll(io, "noreverse nowriteback\n");
    try file.writeStreamingAll(io, "set yrange");
    try file.writeStreamingAll(io, try std.fmt.bufPrint(&fmt_buf, " [ {} : {} ] ", .{
        extents.lower_bound.y,
        extents.upper_bound.y,
    }));
    try file.writeStreamingAll(io, "noreverse nowriteback\n");
    try file.writeStreamingAll(io, "set zrange");
    try file.writeStreamingAll(io, try std.fmt.bufPrint(&fmt_buf, " [ {} : {} ] ", .{
        extents.lower_bound.z,
        extents.upper_bound.z,
    }));
    try file.writeStreamingAll(io, "noreverse nowriteback\n");
    try file.writeStreamingAll(io, "unset label\n");
    try file.writeStreamingAll(io, "unset key\n");
    for (mesh.faces.?) |face| {
        try plot_face(T, io, &fmt_buf, file, mesh, face);
    }
    try file.writeStreamingAll(io, "splot -10\n");
}

test "test_plot_diag_matrix" {
    const dtype = f64;

    var matrix = SparseMatrix(dtype){ .diag = DIAGMatrix(dtype).init(5, 5) };
    defer matrix.deinit(test_allocator);

    // [   2        ]
    // [     -1     ]
    // [        3   ]
    // [-3      9  3]
    // [   4      -2]

    try matrix.diag.set_diag(test_allocator, 0, &[_]dtype{ 0, 0, 0, 9, -2 });
    try matrix.diag.set_diag(test_allocator, 1, &[_]dtype{ 2, -1, 3, 3 });
    try matrix.diag.set_diag(test_allocator, -3, &[_]dtype{ -3, 4 });

    var plot_file: std.Io.File =
        try std.Io.Dir.cwd().createFile(test_io, "test-outputs/spy_diag.gp", .{});
    defer plot_file.close(test_io);
    var matrix_file: std.Io.File =
        try std.Io.Dir.cwd().createFile(test_io, "test-outputs/diag_matrix.dat", .{});
    defer matrix_file.close(test_io);
    try plot_matrix(dtype, test_io, &plot_file, &matrix_file, "diag_matrix.dat", matrix);
}

test "test_plot_matrix" {
    const dtype = f64;

    var matrix = SparseMatrix(dtype){ .dok = .init(6, 5) };
    defer matrix.deinit(test_allocator);

    // [1          ]
    // [  2        ]
    // [    -1     ]
    // [       3   ]
    // [       9  3]
    // [         -2]

    try matrix.dok.set(test_allocator, .{ .row = 0, .col = 0 }, 1);
    try matrix.dok.set(test_allocator, .{ .row = 1, .col = 1 }, 2);
    try matrix.dok.set(test_allocator, .{ .row = 2, .col = 2 }, -1);
    try matrix.dok.set(test_allocator, .{ .row = 3, .col = 3 }, 3);
    try matrix.dok.set(test_allocator, .{ .row = 4, .col = 4 }, 3);
    try matrix.dok.set(test_allocator, .{ .row = 4, .col = 3 }, 9);
    try matrix.dok.set(test_allocator, .{ .row = 5, .col = 4 }, -2);

    var csr_matrix = SparseMatrix(dtype){
        .csr = try haibun.matrix.convert.dok_to_csr(
            dtype,
            test_allocator,
            &matrix.dok,
        ),
    };
    defer csr_matrix.deinit(test_allocator);

    var plot_file: std.Io.File =
        try std.Io.Dir.cwd().createFile(test_io, "test-outputs/spy_dok.gp", .{});
    defer plot_file.close(test_io);
    var matrix_file: std.Io.File =
        try std.Io.Dir.cwd().createFile(test_io, "test-outputs/dok_matrix.dat", .{});
    defer matrix_file.close(test_io);
    try plot_matrix(dtype, test_io, &plot_file, &matrix_file, "dok_matrix.dat", csr_matrix);
}

test "test_plot_triangles" {
    const Element = haibun.mesh.Element;

    const dtype = f64;
    const n_0 = Vec3(dtype){ .x = 0.0, .y = 0.0, .z = 1.0 };
    const n_1 = Vec3(dtype){ .x = 1.2, .y = 0.4, .z = 1.0 };
    const n_2 = Vec3(dtype){ .x = 1.0, .y = 1.0, .z = 1.0 };
    const n_3 = Vec3(dtype){ .x = 2.0, .y = 0.1, .z = 1.0 };
    const n_4 = Vec3(dtype){ .x = 0.0, .y = 0.0, .z = 0.0 };
    const n_5 = Vec3(dtype){ .x = 1.2, .y = 0.4, .z = 0.0 };
    const n_6 = Vec3(dtype){ .x = 1.0, .y = 1.0, .z = 0.0 };
    const n_7 = Vec3(dtype){ .x = 2.0, .y = 0.1, .z = 0.0 };

    const f_0 = Face{ .id = 4, .nodes = &[_]usize{ 1, 5, 6, 2 } };
    const f_1 = Face{ .id = 1, .nodes = &[_]usize{ 4, 6, 5 } };
    const f_2 = Face{ .id = 2, .nodes = &[_]usize{ 0, 2, 6, 4 } };
    const f_3 = Face{ .id = 3, .nodes = &[_]usize{ 0, 4, 5, 1 } };
    const f_4 = Face{ .id = 0, .nodes = &[_]usize{ 0, 1, 2 } };
    const f_5 = Face{ .id = 5, .nodes = &[_]usize{ 1, 3, 2 } };
    const f_6 = Face{ .id = 6, .nodes = &[_]usize{ 5, 6, 7 } };
    const f_7 = Face{ .id = 7, .nodes = &[_]usize{ 2, 3, 7, 6 } };
    const f_8 = Face{ .id = 8, .nodes = &[_]usize{ 1, 5, 7, 3 } };

    const e_0 = Element{ .id = 0, .faces = &[_]usize{ 0, 1, 2, 3, 4 } };
    const e_1 = Element{ .id = 1, .faces = &[_]usize{ 0, 5, 6, 7, 8 } };

    var mesh = try Mesh(dtype).init(test_allocator);
    defer mesh.deinit();
    try mesh.set_nodes(
        &[_]Vec3(dtype){ n_0, n_1, n_2, n_3, n_4, n_5, n_6, n_7 },
    );
    try mesh.set_faces(
        &[_]Face{ f_0, f_1, f_2, f_3, f_4, f_5, f_6, f_7, f_8 },
    );
    try mesh.set_elements(&[_]Element{ e_0, e_1 });
    try mesh.set_owners(&[_]usize{ 0, 0, 0, 0, 1, 1, 1, 1 });
    try mesh.set_neighbors(&[_]usize{1});
    mesh.process_connectivity();

    var file: std.Io.File =
        try std.Io.Dir.cwd().createFile(test_io, "test-outputs/triangles.gp", .{});
    defer file.close(test_io);
    try plot_mesh(dtype, test_io, &file, mesh);
}

test "test_plot_nonorthogonal" {
    const dtype = f64;

    var mesh = try haibun.io.read_json_mesh(
        "test-inputs/meshes/json/nonorthogonal.json",
        dtype,
        test_allocator,
        test_io,
    );
    defer mesh.deinit();
    mesh.process_connectivity();

    var file: std.Io.File =
        try std.Io.Dir.cwd().createFile(
            test_io,
            "test-outputs/nonorthogonal.gp",
            .{},
        );
    defer file.close(test_io);
    try plot_mesh(dtype, test_io, &file, mesh);
}

test "test_plot_laplace_square" {
    const dtype = f64;
    var mesh = try haibun.io.read_json_mesh(
        "test-inputs/meshes/json/laplace_square.json",
        dtype,
        test_allocator,
        test_io,
    );
    defer mesh.deinit();
    mesh.process_connectivity();

    var file: std.Io.File =
        try std.Io.Dir.cwd().createFile(
            test_io,
            "test-outputs/laplace_square.gp",
            .{},
        );
    defer file.close(test_io);
    try plot_mesh(dtype, test_io, &file, mesh);
}

test "test_plot_elbow" {
    const dtype = f64;
    var mesh = try haibun.io.read_json_mesh(
        "test-inputs/meshes/json/elbow.json",
        dtype,
        test_allocator,
        test_io,
    );
    defer mesh.deinit();
    mesh.process_connectivity();

    var file: std.Io.File =
        try std.Io.Dir.cwd().createFile(test_io, "test-outputs/elbow.gp", .{});
    defer file.close(test_io);
    var matrix_dat_file: std.Io.File =
        try std.Io.Dir.cwd().createFile(
            test_io,
            "test-outputs/elbow_matrix.dat",
            .{},
        );
    defer matrix_dat_file.close(test_io);
    var matrix_plot_file: std.Io.File =
        try std.Io.Dir.cwd().createFile(
            test_io,
            "test-outputs/spy_elbow.gp",
            .{},
        );
    defer matrix_plot_file.close(test_io);
    try plot_mesh(dtype, test_io, &file, mesh);
    try plot_mesh_connectivity(
        dtype,
        test_io,
        test_allocator,
        &matrix_plot_file,
        &matrix_dat_file,
        "elbow_matrix.dat",
        mesh,
    );
}

test "test_plot_square_elbow" {
    const dtype = f64;
    var mesh = try haibun.io.read_json_mesh(
        "test-inputs/meshes/json/square_elbow.json",
        dtype,
        test_allocator,
        test_io,
    );
    defer mesh.deinit();
    mesh.process_connectivity();

    var plot_file: std.Io.File =
        try std.Io.Dir.cwd().createFile(
            test_io,
            "test-outputs/square_elbow.gp",
            .{},
        );
    defer plot_file.close(test_io);
    var matrix_dat_file: std.Io.File =
        try std.Io.Dir.cwd().createFile(
            test_io,
            "test-outputs/square_elbow_matrix.dat",
            .{},
        );
    defer matrix_dat_file.close(test_io);
    var matrix_plot_file: std.Io.File =
        try std.Io.Dir.cwd().createFile(
            test_io,
            "test-outputs/spy_square_elbow.gp",
            .{},
        );
    defer matrix_plot_file.close(test_io);
    try plot_mesh(dtype, test_io, &plot_file, mesh);
    try plot_mesh_connectivity(
        dtype,
        test_io,
        test_allocator,
        &matrix_plot_file,
        &matrix_dat_file,
        "square_elbow_matrix.dat",
        mesh,
    );
}
