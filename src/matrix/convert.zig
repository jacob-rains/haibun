//! convert.zig: Routines for converting between different sparse matrix formats.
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

const Allocator = std.mem.Allocator;

const DOKMatrix = @import("dokmatrix.zig").DOKMatrix;
const DIAGMatrix = @import("diagmatrix.zig").DIAGMatrix;
const CSRMatrix = @import("csrmatrix.zig").CSRMatrix;

const InvalidInput = error{EmptyMatrix};

pub fn csr_to_dok(
    comptime T: type,
    allocator: Allocator,
    csrmatrix: CSRMatrix(T),
) !DOKMatrix(T) {
    if (csrmatrix.nonzeros() == 0) return InvalidInput.EmptyMatrix;
    var dokmatrix =
        DOKMatrix(T).init(csrmatrix.nrows(), csrmatrix.ncols());
    errdefer dokmatrix.deinit(allocator);
    for (0..csrmatrix.nrows()) |row_i| {
        for (csrmatrix.row_ptrs[row_i]..csrmatrix.row_ptrs[row_i + 1]) |ptr_j| {
            try dokmatrix.set_unsafe(
                allocator,
                .{ .row = row_i, .col = csrmatrix.col_indices[ptr_j] },
                csrmatrix.data[ptr_j],
            );
        }
    }
    return dokmatrix;
}

pub fn dok_to_csr(
    comptime T: type,
    allocator: Allocator,
    dokmatrix: *DOKMatrix(T),
) !CSRMatrix(T) {
    if (dokmatrix.nonzeros() == 0) return InvalidInput.EmptyMatrix;
    dokmatrix.sort();

    var csrmatrix = try CSRMatrix(T).init(
        allocator,
        dokmatrix.rows,
        dokmatrix.cols,
        dokmatrix.nonzeros(),
    );
    errdefer csrmatrix.deinit(allocator);

    csrmatrix.row_ptrs[0] = 0;
    var dok_iterator = dokmatrix.iterator();
    var index: usize = 0;
    var current_row: usize = 0;
    while (dok_iterator.next()) |key_val| {
        csrmatrix.data[index] = key_val.value_ptr.*;
        csrmatrix.col_indices[index] = key_val.key_ptr.col;

        if (key_val.key_ptr.row > current_row) {
            @memset(
                csrmatrix.row_ptrs[current_row + 1 .. key_val.key_ptr.row + 1],
                index,
            );
            current_row = key_val.key_ptr.row;
        }

        index += 1;
    }
    @memset(
        csrmatrix.row_ptrs[current_row + 1 ..],
        index,
    );
    return csrmatrix;
}

pub fn diag_to_dok(
    comptime T: type,
    allocator: Allocator,
    diagmatrix: DIAGMatrix(T),
) !DOKMatrix(T) {
    var dokmatrix = DOKMatrix(T).init(diagmatrix.rows, diagmatrix.cols);
    errdefer dokmatrix.deinit(allocator);
    var matrix_iterator = diagmatrix.iterator();
    while (matrix_iterator.next()) |key_val| {
        const diag_index = key_val.key_ptr.*;
        const diag = key_val.value_ptr;
        for (diag.*, 0..) |val, i| {
            if (val != 0) {
                try dokmatrix.set(allocator, .{
                    .row = @as(usize, @intCast(-@min(0, diag_index))) + i,
                    .col = @as(usize, @intCast(@max(0, diag_index))) + i,
                }, val);
            }
        }
    }
    return dokmatrix;
}

pub fn dok_to_diag(
    comptime T: type,
    allocator: Allocator,
    dokmatrix: DOKMatrix(T),
) !DIAGMatrix(T) {
    var diagmatrix = DIAGMatrix(T).init(dokmatrix.rows, dokmatrix.cols);
    errdefer diagmatrix.deinit(allocator);
    var matrix_iterator = dokmatrix.iterator();
    while (matrix_iterator.next()) |key_val| {
        const row: isize = @intCast(key_val.key_ptr.row);
        const col: isize = @intCast(key_val.key_ptr.col);
        const diag_index = col - row;
        if (!diagmatrix.contains_diag(diag_index)) {
            try diagmatrix.init_diag(allocator, diag_index);
            @memset(diagmatrix.components.get(diag_index).?, 0);
        }
        diagmatrix.components.get(diag_index).?[@intCast(@min(row, col))] =
            key_val.value_ptr.*;
    }
    return diagmatrix;
}

test "test_csr_to_dok" {
    const dtype = f64;

    // [1          ]
    // [  2        ]
    // [    -1     ]
    // [       3   ]
    // [       9  3]
    // [         -2]

    const csr_data = [_]dtype{ 1, 2, -1, 3, 9, 3, -2 };
    const csr_col_indices = [_]usize{ 0, 1, 2, 3, 3, 4, 4 };
    const csr_row_ptrs = [_]usize{ 0, 1, 2, 3, 4, 6, 7 };

    var csr_matrix =
        try CSRMatrix(dtype).init(test_allocator, 6, 5, csr_data.len);
    defer csr_matrix.deinit(test_allocator);

    csr_matrix.set_data(&csr_data);
    csr_matrix.set_col_indices(&csr_col_indices);
    csr_matrix.set_row_ptrs(&csr_row_ptrs);

    var dok_matrix = DOKMatrix(dtype).init(6, 5);
    defer dok_matrix.deinit(test_allocator);

    try dok_matrix.set(test_allocator, .{ .row = 0, .col = 0 }, 1);
    try dok_matrix.set(test_allocator, .{ .row = 1, .col = 1 }, 2);
    try dok_matrix.set(test_allocator, .{ .row = 2, .col = 2 }, -1);
    try dok_matrix.set(test_allocator, .{ .row = 3, .col = 3 }, 3);
    try dok_matrix.set(test_allocator, .{ .row = 4, .col = 4 }, 3);
    try dok_matrix.set(test_allocator, .{ .row = 4, .col = 3 }, 9);
    try dok_matrix.set(test_allocator, .{ .row = 5, .col = 4 }, -2);

    var csr_to_dok_matrix_result =
        try csr_to_dok(dtype, test_allocator, csr_matrix);
    defer csr_to_dok_matrix_result.deinit(test_allocator);

    try testing.expect(dok_matrix.eql(csr_to_dok_matrix_result));
}

test "test_dok_to_csr" {
    const dtype = f64;

    // [1   |  3     ]
    // [  2 |        ]
    // [----+--------] // Intentional blank line
    // [    | -1     ]
    // [    |    3   ]
    // [    |    9  3]
    // [----+--------] // Intentional blank bottom lines
    // [----+--------]
    //      ^ Intentional blank column

    const csr_data = [_]dtype{ 1, 3, 2, -1, 3, 9, 3 };
    const csr_col_indices = [_]usize{ 0, 3, 1, 3, 4, 4, 5 };
    const csr_row_ptrs = [_]usize{ 0, 2, 3, 3, 4, 5, 7, 7, 7 };

    var csr_matrix =
        try CSRMatrix(dtype).init(test_allocator, 8, 6, csr_data.len);
    defer csr_matrix.deinit(test_allocator);

    csr_matrix.set_data(&csr_data);
    csr_matrix.set_col_indices(&csr_col_indices);
    csr_matrix.set_row_ptrs(&csr_row_ptrs);

    var dok_matrix = DOKMatrix(dtype).init(8, 6);
    defer dok_matrix.deinit(test_allocator);

    try dok_matrix.set(test_allocator, .{ .row = 3, .col = 3 }, -1);
    try dok_matrix.set(test_allocator, .{ .row = 5, .col = 5 }, 3);
    try dok_matrix.set(test_allocator, .{ .row = 0, .col = 0 }, 1);
    try dok_matrix.set(test_allocator, .{ .row = 5, .col = 4 }, 9);
    try dok_matrix.set(test_allocator, .{ .row = 0, .col = 3 }, 3);
    try dok_matrix.set(test_allocator, .{ .row = 4, .col = 4 }, 3);
    try dok_matrix.set(test_allocator, .{ .row = 1, .col = 1 }, 2);

    var dok_to_csr_matrix_result =
        try dok_to_csr(dtype, test_allocator, &dok_matrix);
    defer dok_to_csr_matrix_result.deinit(test_allocator);

    try testing.expect(csr_matrix.eql(dok_to_csr_matrix_result));
}

test "test_dok_to_diag" {
    const dtype = f64;

    var true_diag = DIAGMatrix(dtype).init(5, 5);
    defer true_diag.deinit(test_allocator);

    var dok_matrix = DOKMatrix(dtype).init(5, 5);
    defer dok_matrix.deinit(test_allocator);

    // [   2        ]
    // [     -1     ]
    // [        3   ]
    // [-3      9  3]
    // [   4      -2]

    try true_diag.set_diag(test_allocator, 0, &[_]dtype{ 0, 0, 0, 9, -2 });
    try true_diag.set_diag(test_allocator, 1, &[_]dtype{ 2, -1, 3, 3 });
    try true_diag.set_diag(test_allocator, -3, &[_]dtype{ -3, 4 });

    try dok_matrix.set(test_allocator, .{ .row = 0, .col = 1 }, 2);
    try dok_matrix.set(test_allocator, .{ .row = 1, .col = 2 }, -1);
    try dok_matrix.set(test_allocator, .{ .row = 2, .col = 3 }, 3);
    try dok_matrix.set(test_allocator, .{ .row = 3, .col = 0 }, -3);
    try dok_matrix.set(test_allocator, .{ .row = 3, .col = 3 }, 9);
    try dok_matrix.set(test_allocator, .{ .row = 3, .col = 4 }, 3);
    try dok_matrix.set(test_allocator, .{ .row = 4, .col = 1 }, 4);
    try dok_matrix.set(test_allocator, .{ .row = 4, .col = 4 }, -2);

    var dok_to_diag_matrix_result =
        try dok_to_diag(dtype, test_allocator, dok_matrix);
    defer dok_to_diag_matrix_result.deinit(test_allocator);
    try testing.expect(dok_to_diag_matrix_result.eql(true_diag));
}

test "test_diag_to_dok" {
    const dtype = f64;

    var diag_matrix = DIAGMatrix(dtype).init(5, 5);
    defer diag_matrix.deinit(test_allocator);

    var true_dok = DOKMatrix(dtype).init(5, 5);
    defer true_dok.deinit(test_allocator);

    // [   2        ]
    // [     -1     ]
    // [        3   ]
    // [-3      9  3]
    // [   4      -2]

    try diag_matrix.set_diag(test_allocator, 0, &[_]dtype{ 0, 0, 0, 9, -2 });
    try diag_matrix.set_diag(test_allocator, 1, &[_]dtype{ 2, -1, 3, 3 });
    try diag_matrix.set_diag(test_allocator, -3, &[_]dtype{ -3, 4 });

    try true_dok.set(test_allocator, .{ .row = 0, .col = 1 }, 2);
    try true_dok.set(test_allocator, .{ .row = 1, .col = 2 }, -1);
    try true_dok.set(test_allocator, .{ .row = 2, .col = 3 }, 3);
    try true_dok.set(test_allocator, .{ .row = 3, .col = 0 }, -3);
    try true_dok.set(test_allocator, .{ .row = 3, .col = 3 }, 9);
    try true_dok.set(test_allocator, .{ .row = 3, .col = 4 }, 3);
    try true_dok.set(test_allocator, .{ .row = 4, .col = 1 }, 4);
    try true_dok.set(test_allocator, .{ .row = 4, .col = 4 }, -2);

    var diag_to_dok_matrix_result =
        try diag_to_dok(dtype, test_allocator, diag_matrix);
    defer diag_to_dok_matrix_result.deinit(test_allocator);
    try testing.expect(diag_to_dok_matrix_result.eql(true_dok));
}
