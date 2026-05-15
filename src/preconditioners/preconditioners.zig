//! preconditioners.zig: Defines the Preconditioner interface that a preconditioner
//! must implement to be used by sparse solvers.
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

const haibun = @import("../haibun.zig");
const SparseMatrix = haibun.matrix.SparseMatrix;
const CSRMatrix = haibun.matrix.CSRMatrix;

const dilu = @import("dilu.zig");
const jacobi = @import("jacobi.zig");

test {
    _ = jacobi;
    _ = dilu;
}

pub const DILU = dilu.DILU;
pub const Jacobi = jacobi.Jacobi;

/// All preconditioners must implement these interface methods to be used
/// in the code
pub fn Preconditioner(comptime T: type) type {
    return struct {
        ptr: *anyopaque,
        construct_fn: *const fn (
            *anyopaque,
            Allocator,
            *const SparseMatrix(T),
        ) anyerror!void,
        inverse_fn: *const fn (*anyopaque, []const T, []T) anyerror!void,
        deinit_fn: *const fn (*anyopaque, Allocator) void,

        const Self = @This();

        pub fn apply_inverse(self: Self, vector: []const T, out: []T) !void {
            try self.inverse_fn(self.ptr, vector, out);
        }

        pub fn construct(
            self: Self,
            allocator: Allocator,
            sparse_matrix: *const SparseMatrix(T),
        ) !void {
            try self.construct_fn(self.ptr, allocator, sparse_matrix);
        }

        pub fn deinit(self: Self, allocator: Allocator) void {
            self.deinit_fn(self.ptr, allocator);
        }

        pub fn init(ptr: anytype) Preconditioner(T) {
            const ptr_type = @TypeOf(ptr);
            const ptr_info = @typeInfo(ptr_type);

            const generator = struct {
                pub fn apply_inverse(
                    pointer: *anyopaque,
                    vector: []const T,
                    out: []T,
                ) !void {
                    const self: ptr_type = @ptrCast(@alignCast(pointer));
                    try ptr_info.pointer.child.apply_inverse(self, vector, out);
                }

                pub fn construct(
                    pointer: *anyopaque,
                    allocator: Allocator,
                    sparse_matrix: *const SparseMatrix(T),
                ) !void {
                    const self: ptr_type = @ptrCast(@alignCast(pointer));
                    try ptr_info.pointer.child.construct(
                        self,
                        allocator,
                        sparse_matrix,
                    );
                }

                pub fn deinit(pointer: *anyopaque, allocator: Allocator) void {
                    const self: ptr_type = @ptrCast(@alignCast(pointer));
                    ptr_info.pointer.child.deinit(
                        self,
                        allocator,
                    );
                }
            };

            return .{
                .ptr = ptr,
                .construct_fn = generator.construct,
                .deinit_fn = generator.deinit,
                .inverse_fn = generator.apply_inverse,
            };
        }
    };
}

/// Identity preconditioner, all of its operations are essentially no-ops
pub fn NoPreconditioner(comptime T: type) type {
    return struct {
        const Self = @This();
        pub fn preconditioner(self: *Self) Preconditioner(T) {
            return Preconditioner(T).init(self);
        }
        pub fn apply_inverse(_: *Self, vector: []const T, out: []T) !void {
            @memcpy(out, vector);
        }
        pub fn construct(_: *Self, _: Allocator, _: *const SparseMatrix(T)) !void {}
        pub fn deinit(_: *Self, _: Allocator) void {}
    };
}

test "test_no_preconditioner" {
    const dtype = f64;

    // [17,  0,  17,   0,  0,   0,   0,   0,   0,   9],
    // [ 0, 15,   0,  14,  0,   0, -13,  -9,  -1, -13],
    // [ 0,  0,  12,   0,  0,   0,  -3,   0,   4, -14],
    // [ 0,  0, -18,  30,  0,   6,  -2,   0,   0, -14],
    // [11,  0,   0,   0,  8,   0,   0,   0,   0,  -8],
    // [ 0,  0,   0,   0, 13, -11,   0,   0,   0,   0],
    // [ 0,  0,   0, -20,  0,   0,  -4,   0,   0,   0],
    // [ 0, 19,  -6,   0,  0, -19,   0, -16,   0,   0],
    // [ 0,  0,   0,   0,  0,  -6,  -4,   0, -27,   9],
    // [ 0,  0,   0,   0, 19,   0,   0,   0,   0, -22]

    const csr_data = [_]dtype{ //
        17,  17,  9,   15,  14, -13, -9,
        -1,  -13, 12,  -3,  4,  -14, -18,
        30,  6,   -2,  -14, 11, 8,   -8,
        13,  -11, -20, -4,  19, -6,  -19,
        -16, -6,  -4,  -27, 9,  19,  -22,
    };
    const csr_col_indices = [_]usize{ //
        0, 2, 9, 1, 3, 6, 7,
        8, 9, 2, 6, 8, 9, 2,
        3, 5, 6, 9, 0, 4, 9,
        4, 5, 3, 6, 1, 2, 5,
        7, 5, 6, 8, 9, 4, 9,
    };
    const csr_row_ptrs = [_]usize{ 0, 3, 9, 13, 18, 21, 23, 25, 29, 33, 35 };

    var csr_matrix = SparseMatrix(dtype){
        .csr = try .init(test_allocator, 10, 10, csr_data.len),
    };
    defer csr_matrix.deinit(test_allocator);

    csr_matrix.csr.set_data(&csr_data);
    csr_matrix.csr.set_col_indices(&csr_col_indices);
    csr_matrix.csr.set_row_ptrs(&csr_row_ptrs);

    var sparse_precon = NoPreconditioner(dtype){};
    const preconditioner = sparse_precon.preconditioner();
    defer preconditioner.deinit(test_allocator);

    try preconditioner.construct(test_allocator, &csr_matrix);

    const vector = [_]dtype{ 1, 2, 3, 4, 5, 6 };
    var out: [vector.len]dtype = undefined;

    try preconditioner.apply_inverse(&vector, &out);

    try testing.expect(std.mem.eql(dtype, &vector, &out));
    try testing.expectEqual(0, @sizeOf(NoPreconditioner(dtype)));
}

test "test_jacobi_preconditioner" {
    const field = haibun.field;
    const dtype = f64;

    // [17,  0,  17,   0,  0,   0,   0,   0,   0,   9],
    // [ 0, 15,   0,  14,  0,   0, -13,  -9,  -1, -13],
    // [ 0,  0,  12,   0,  0,   0,  -3,   0,   4, -14],
    // [ 0,  0, -18,  30,  0,   6,  -2,   0,   0, -14],
    // [11,  0,   0,   0,  8,   0,   0,   0,   0,  -8],
    // [ 0,  0,   0,   0, 13, -11,   0,   0,   0,   0],
    // [ 0,  0,   0, -20,  0,   0,  -4,   0,   0,   0],
    // [ 0, 19,  -6,   0,  0, -19,   0, -16,   0,   0],
    // [ 0,  0,   0,   0,  0,  -6,  -4,   0, -27,   9],
    // [ 0,  0,   0,   0, 19,   0,   0,   0,   0, -22]

    const csr_data = [_]dtype{ //
        17,  17,  9,   15,  14, -13, -9,
        -1,  -13, 12,  -3,  4,  -14, -18,
        30,  6,   -2,  -14, 11, 8,   -8,
        13,  -11, -20, -4,  19, -6,  -19,
        -16, -6,  -4,  -27, 9,  19,  -22,
    };
    const csr_col_indices = [_]usize{ //
        0, 2, 9, 1, 3, 6, 7,
        8, 9, 2, 6, 8, 9, 2,
        3, 5, 6, 9, 0, 4, 9,
        4, 5, 3, 6, 1, 2, 5,
        7, 5, 6, 8, 9, 4, 9,
    };
    const csr_row_ptrs = [_]usize{ 0, 3, 9, 13, 18, 21, 23, 25, 29, 33, 35 };

    var csr_matrix = SparseMatrix(dtype){
        .csr = try .init(test_allocator, 10, 10, csr_data.len),
    };
    defer csr_matrix.deinit(test_allocator);

    csr_matrix.csr.set_data(&csr_data);
    csr_matrix.csr.set_col_indices(&csr_col_indices);
    csr_matrix.csr.set_row_ptrs(&csr_row_ptrs);

    var sparse_precon = Jacobi(dtype){};
    const preconditioner = sparse_precon.preconditioner();
    defer preconditioner.deinit(test_allocator);

    try preconditioner.construct(test_allocator, &csr_matrix);

    var csr_inverse_diagonal =
        [_]dtype{ 17, 15, 12, 30, 8, -11, -4, -16, -27, -22 };
    inline for (&csr_inverse_diagonal) |*val| {
        val.* = 1.0 / val.*;
    }

    const vector = [_]dtype{ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 };
    const out_true = [_]dtype{ //
        1.0 / 17.0,  2.0 / 15.0, 3.0 / 12.0,  4.0 / 30.0,  5.0 / 8.0,
        6.0 / -11.0, 7.0 / -4.0, 8.0 / -16.0, 9.0 / -27.0, 10.0 / -22.0,
    };
    var out: [vector.len]dtype = undefined;

    try preconditioner.apply_inverse(&vector, &out);

    try testing.expect(std.mem.eql(
        dtype,
        sparse_precon.inverse_diagonal.?,
        &csr_inverse_diagonal,
    ));

    try testing.expectApproxEqAbs(
        0,
        try field.reduce_scalar_field_relative_error(dtype, &out_true, &out),
        1e-10,
    );
}

test "test_dilu_preconditioner" {
    const field = haibun.field;
    const dtype = f64;

    // [17,  0,  17,   0,  0,   0,   0,   0,   0,   9],
    // [ 0, 15,   0,  14,  0,   0, -13,  -9,  -1, -13],
    // [ 0,  0,  12,   0,  0,   0,  -3,   0,   4, -14],
    // [ 0,  0, -18,  30,  0,   6,  -2,   0,   0, -14],
    // [11,  0,   0,   0,  8,   0,   0,   0,   0,  -8],
    // [ 0,  0,   0,   0, 13, -11,   0,   0,   0,   0],
    // [ 0,  0,   0, -20,  0,   0,  -4,   0,   0,   0],
    // [ 0, 19,  -6,   0,  0, -19,   0, -16,   0,   0],
    // [ 0,  0,   0,   0,  0,  -6,  -4,   0, -27,   9],
    // [ 0,  0,   0,   0, 19,   0,   0,   0,   0, -22]

    const csr_data = [_]dtype{ //
        17,  17,  9,   15,  14, -13, -9,
        -1,  -13, 12,  -3,  4,  -14, -18,
        30,  6,   -2,  -14, 11, 8,   -8,
        13,  -11, -20, -4,  19, -6,  -19,
        -16, -6,  -4,  -27, 9,  19,  -22,
    };
    const csr_col_indices = [_]usize{ //
        0, 2, 9, 1, 3, 6, 7,
        8, 9, 2, 6, 8, 9, 2,
        3, 5, 6, 9, 0, 4, 9,
        4, 5, 3, 6, 1, 2, 5,
        7, 5, 6, 8, 9, 4, 9,
    };
    const csr_row_ptrs = [_]usize{ 0, 3, 9, 13, 18, 21, 23, 25, 29, 33, 35 };

    var csr_matrix = SparseMatrix(dtype){
        .csr = try .init(test_allocator, 10, 10, csr_data.len),
    };
    defer csr_matrix.deinit(test_allocator);

    csr_matrix.csr.set_data(&csr_data);
    csr_matrix.csr.set_col_indices(&csr_col_indices);
    csr_matrix.csr.set_row_ptrs(&csr_row_ptrs);

    var sparse_precon = DILU(dtype){};
    const preconditioner = sparse_precon.preconditioner();
    defer preconditioner.deinit(test_allocator);

    try preconditioner.construct(test_allocator, &csr_matrix);

    const csr_diagonal = [_]dtype{ //
        17,  15,          12,   30,  8,
        -11, -16.0 / 3.0, -4.6, -27, -3,
    };
    const vector =
        [_]dtype{ 115, -209, -88, -54, -40, -3, -84, -200, -189, -122 };
    const out_true = [_]dtype{ //
        85.09185642, 36.33154499, -51.90457269, -23.56521093, -64.21078431,
        -16.6290107, 39,          64.1777978,   -11.71887998, -49.90931373,
    };
    var out: [vector.len]dtype = undefined;

    try preconditioner.apply_inverse(&vector, &out);

    try testing.expect(std.mem.eql(
        dtype,
        sparse_precon.diagonal.?,
        &csr_diagonal,
    ));

    try testing.expectApproxEqAbs(
        0,
        try field.reduce_scalar_field_relative_error(dtype, &out_true, &out),
        1e-10,
    );
}
