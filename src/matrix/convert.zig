const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;

const Allocator = std.mem.Allocator;

const csr = @import("csrmatrix.zig");
const dok = @import("dokmatrix.zig");

const DOKMatrix = dok.DOKMatrix;
const CSRMatrix = csr.CSRMatrix;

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
