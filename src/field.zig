//! field.zig: Defines useful functions for operating on slices of data,
//! known as "fields".  In particular we consider Scalar fields (with type float)
//! and vector fields (with type Vector3)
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

const haibun = @import("haibun.zig");
const vector3 = haibun.vector3;
const Vec3 = vector3.Vector3;

pub const FieldArithmeticError = error{DimensionMismatch};

/// Scalar field typedef
pub fn ScalarField(comptime T: type) type {
    return []T;
}
pub fn ConstScalarField(comptime T: type) type {
    return []const T;
}

/// Vector field typedef
pub fn VectorField(comptime T: type) type {
    return []Vec3(T);
}
pub fn ConstVectorField(comptime T: type) type {
    return []const Vec3(T);
}

/// Adds two scalar fields componentwise
/// and stores the result in out_field
pub fn add_scalar_fields(
    comptime T: type,
    field_1: ConstScalarField(T),
    field_2: ConstScalarField(T),
    out_field: ScalarField(T),
) FieldArithmeticError!void {
    if (field_1.len != field_2.len or field_1.len != out_field.len)
        return FieldArithmeticError.DimensionMismatch;
    for (0..field_1.len) |i| {
        out_field[i] = field_1[i] + field_2[i];
    }
}

/// Adds two vector fields componentwise
/// and stores the result in out_field
pub fn add_vector_fields(
    comptime T: type,
    field_1: ConstVectorField(T),
    field_2: ConstVectorField(T),
    out_field: VectorField(T),
) FieldArithmeticError!void {
    if (field_1.len != field_2.len or field_1.len != out_field.len)
        return FieldArithmeticError.DimensionMismatch;
    for (0..field_1.len) |i| {
        out_field[i] = field_1[i].add(field_2[i]);
    }
}

/// Subtracts two scalar fields componentwise
/// and stores the result in out_field
pub fn sub_scalar_fields(
    comptime T: type,
    field_1: ConstScalarField(T),
    field_2: ConstScalarField(T),
    out_field: ScalarField(T),
) FieldArithmeticError!void {
    if (field_1.len != field_2.len or field_1.len != out_field.len)
        return FieldArithmeticError.DimensionMismatch;
    for (0..field_1.len) |i| {
        out_field[i] = field_1[i] - field_2[i];
    }
}

/// Subtracts two vector fields componentwise
/// and stores the result in out_field
pub fn sub_vector_fields(
    comptime T: type,
    field_1: ConstVectorField(T),
    field_2: ConstVectorField(T),
    out_field: VectorField(T),
) FieldArithmeticError!void {
    if (field_1.len != field_2.len or field_1.len != out_field.len)
        return FieldArithmeticError.DimensionMismatch;
    for (0..field_1.len) |i| {
        out_field[i] = field_1[i].sub(field_2[i]);
    }
}

/// Multiplies two scalar fields componentwise
/// and stores the result in out_field
pub fn mul_scalar_fields(
    comptime T: type,
    field_1: ConstScalarField(T),
    field_2: ConstScalarField(T),
    out_field: ScalarField(T),
) FieldArithmeticError!void {
    if (field_1.len != field_2.len or field_1.len != out_field.len)
        return FieldArithmeticError.DimensionMismatch;
    for (0..field_1.len) |i| {
        out_field[i] = field_1[i] * field_2[i];
    }
}

/// Multiplies two vector fields componentwise
/// and stores the result in out_field
pub fn mul_vector_fields(
    comptime T: type,
    field_1: ConstVectorField(T),
    field_2: ConstVectorField(T),
    out_field: VectorField(T),
) FieldArithmeticError!void {
    if (field_1.len != field_2.len or field_1.len != out_field.len)
        return FieldArithmeticError.DimensionMismatch;
    for (0..field_1.len) |i| {
        out_field[i] = field_1[i].mul(field_2[i]);
    }
}

/// Divides two scalar fields componentwise
/// and stores the result in out_field
pub fn div_scalar_fields(
    comptime T: type,
    field_1: ConstScalarField(T),
    field_2: ConstScalarField(T),
    out_field: ScalarField(T),
) FieldArithmeticError!void {
    if (field_1.len != field_2.len or field_1.len != out_field.len)
        return FieldArithmeticError.DimensionMismatch;
    for (0..field_1.len) |i| {
        out_field[i] = field_1[i] / field_2[i];
    }
}

/// Divides two vector fields componentwise
/// and stores the result in out_field
pub fn div_vector_fields(
    comptime T: type,
    field_1: ConstVectorField(T),
    field_2: ConstVectorField(T),
    out_field: VectorField(T),
) FieldArithmeticError!void {
    if (field_1.len != field_2.len or field_1.len != out_field.len)
        return FieldArithmeticError.DimensionMismatch;
    for (0..field_1.len) |i| {
        out_field[i] = field_1[i].div(field_2[i]);
    }
}

/// Computes the scalar field obtained after computing
/// the vector norm of each component
pub fn norm_vector_field(
    comptime T: type,
    field: ConstVectorField(T),
    out_field: ScalarField(T),
) FieldArithmeticError!void {
    if (field.len != out_field.len)
        return FieldArithmeticError.DimensionMismatch;
    for (0.., field) |i, component| {
        out_field[i] = vector3.norm(T, component);
    }
}

/// Computes the L2 norm of a scalar field
pub fn reduce_scalar_field_norm(
    comptime T: type,
    field: ConstScalarField(T),
) T {
    const min_max = std.mem.minMax(T, field);
    const scale = @max(@abs(min_max.@"0"), @abs(min_max.@"1"));
    var total: T = 0;
    for (field) |component| {
        total += @abs(component / scale) * @abs(component / scale);
    }
    return scale * @sqrt(total);
}

/// Computes the L2 relative error between true_field and result_field,
/// given by
/// error = ||true_field - result_field|| / ||true_field||
pub fn reduce_scalar_field_relative_error(
    comptime T: type,
    true_field: ConstScalarField(T),
    result_field: ConstScalarField(T),
) !T {
    if (true_field.len != result_field.len)
        return FieldArithmeticError.DimensionMismatch;
    const min_max = std.mem.minMax(T, true_field);
    const scale = @max(@abs(min_max.@"0"), @abs(min_max.@"1"));
    var numerator: T = 0;
    var denominator: T = 0;
    for (0..true_field.len) |i| {
        numerator +=
            @abs((true_field[i] - result_field[i]) / scale) //
            * @abs((true_field[i] - result_field[i]) / scale);
        denominator +=
            @abs(true_field[i] / scale) * @abs(true_field[i] / scale);
    }
    return @sqrt(numerator) / @sqrt(denominator);
}

/// Computes the L2 relative error between true_field and result_field,
/// given by
/// error = ||true_field - result_field|| / ||true_field||
pub fn reduce_vector_field_relative_error(
    comptime T: type,
    true_field: ConstVectorField(T),
    result_field: ConstVectorField(T),
) !T {
    if (true_field.len != result_field.len)
        return FieldArithmeticError.DimensionMismatch;
    const scale = @as(T, @floatFromInt(true_field.len * true_field.len));
    var numerator: T = 0;
    var denominator: T = 0;
    for (0..true_field.len) |i| {
        numerator +=
            vector3.norm2(T, true_field[i].sub(result_field[i])) / scale;
        denominator += vector3.norm2(T, true_field[i]) / scale;
    }
    return @sqrt(numerator) / @sqrt(denominator);
}

/// Maps a scalar field to another scalar field using the supplied function
pub fn map_scalar_to_scalar(
    comptime T: type,
    map: fn (T) T,
    in_field: ConstScalarField(T),
    out_field: ScalarField(T),
) FieldArithmeticError!void {
    if (in_field.len != out_field.len)
        return FieldArithmeticError.DimensionMismatch;
    for (in_field, out_field) |in, *out| out.* = map(in);
}

/// Maps a scalar field to a vector field using the supplied function
pub fn map_scalar_to_vector(
    comptime T: type,
    map: fn (T) Vec3(T),
    in_field: ConstScalarField(T),
    out_field: VectorField(T),
) FieldArithmeticError!void {
    if (in_field.len != out_field.len)
        return FieldArithmeticError.DimensionMismatch;
    for (in_field, out_field) |in, *out| out.* = map(in);
}

/// Maps a vector field to a scalar field using the supplied function
pub fn map_vector_to_scalar(
    comptime T: type,
    map: fn (Vec3(T)) T,
    in_field: ConstVectorField(T),
    out_field: ScalarField(T),
) FieldArithmeticError!void {
    if (in_field.len != out_field.len)
        return FieldArithmeticError.DimensionMismatch;
    for (in_field, out_field) |in, *out| out.* = map(in);
}

/// Maps a vector field to another vector field using the supplied function
pub fn map_vector_to_vector(
    comptime T: type,
    map: fn (Vec3(T)) Vec3(T),
    in_field: ConstVectorField(T),
    out_field: VectorField(T),
) FieldArithmeticError!void {
    if (in_field.len != out_field.len)
        return FieldArithmeticError.DimensionMismatch;
    for (in_field, out_field) |in, *out| out.* = map(in);
}

test "test_add_scalar_fields" {
    const dtype = f64;
    const tol = 1e-10;

    const field_1 = [_]dtype{ 20.25, 87.28, 46.09, 72.66 };
    const field_2 = [_]dtype{ 36.3, 39.94, 33.1, 44.15 };
    const out_field = try test_allocator.alloc(dtype, field_1.len);
    defer test_allocator.free(out_field);

    try add_scalar_fields(dtype, &field_1, &field_2, out_field);
    const true_sum = [_]dtype{ 56.55, 127.22, 79.19, 116.81 };

    const relative_error =
        try reduce_scalar_field_relative_error(dtype, &true_sum, out_field);

    try testing.expectApproxEqAbs(0.0, relative_error, tol);
    const small_field = [_]dtype{ 0.0, 1.2 };
    try testing.expectError(
        FieldArithmeticError.DimensionMismatch,
        add_scalar_fields(dtype, &field_1, &small_field, out_field),
    );
}

test "test_sub_scalar_fields" {
    const dtype = f64;
    const tol = 1e-10;

    const field_1 = [_]dtype{ 20.25, 87.28, 46.09, 72.66 };
    const field_2 = [_]dtype{ 36.3, 39.94, 33.1, 44.15 };
    const out_field = try test_allocator.alloc(dtype, field_1.len);
    defer test_allocator.free(out_field);
    const diff_field = try test_allocator.alloc(dtype, field_1.len);
    defer test_allocator.free(diff_field);

    try sub_scalar_fields(dtype, &field_1, &field_2, out_field);
    const true_diff = [_]dtype{ -16.05, 47.34, 12.99, 28.51 };

    const relative_error =
        try reduce_scalar_field_relative_error(dtype, &true_diff, out_field);

    try testing.expectApproxEqAbs(0.0, relative_error, tol);
    const small_field = [_]dtype{ 0.0, 1.2 };
    try testing.expectError(
        FieldArithmeticError.DimensionMismatch,
        sub_scalar_fields(dtype, &field_1, &small_field, out_field),
    );
}

test "test_mul_scalar_fields" {
    const dtype = f64;
    const tol = 1e-10;

    const field_1 = [_]dtype{ 20.25, 87.28, 46.09, 72.66 };
    const field_2 = [_]dtype{ 36.3, 39.94, 33.1, 44.15 };
    const out_field = try test_allocator.alloc(dtype, field_1.len);
    defer test_allocator.free(out_field);

    try mul_scalar_fields(dtype, &field_1, &field_2, out_field);
    const true_prod = [_]dtype{ 735.075, 3485.9632, 1525.579, 3207.939 };

    const relative_error =
        try reduce_scalar_field_relative_error(dtype, &true_prod, out_field);

    try testing.expectApproxEqAbs(0.0, relative_error, tol);
    const small_field = [_]dtype{ 0.0, 1.2 };
    try testing.expectError(
        FieldArithmeticError.DimensionMismatch,
        mul_scalar_fields(dtype, &field_1, &small_field, out_field),
    );
}

test "test_div_scalar_fields" {
    const dtype = f64;
    const tol = 1e-10;

    const field_1 = [_]dtype{ 20.25, 87.28, 46.09, 72.66 };
    const field_2 = [_]dtype{ 36.3, 39.94, 33.1, 44.15 };
    const out_field = try test_allocator.alloc(dtype, field_1.len);
    defer test_allocator.free(out_field);

    try div_scalar_fields(dtype, &field_1, &field_2, out_field);
    const true_quot = [_]dtype{
        2025.0 / 3630.0,
        8728.0 / 3994.0,
        4609.0 / 3310.0,
        7266.0 / 4415.0,
    };

    const relative_error =
        try reduce_scalar_field_relative_error(dtype, &true_quot, out_field);

    try testing.expectApproxEqAbs(0.0, relative_error, tol);
    const small_field = [_]dtype{ 0.0, 1.2 };
    try testing.expectError(
        FieldArithmeticError.DimensionMismatch,
        div_scalar_fields(dtype, &field_1, &small_field, out_field),
    );
}

test "test_map_scalar_to_scalar" {
    const dtype = f64;
    const tol = 1e-10;

    const in_scalar = [_]dtype{ 3, 4.5, -2, 0.0, 0.4 };

    const scalar_to_scalar = struct {
        fn fun(scalar: dtype) dtype {
            return scalar * scalar + 1;
        }
    }.fun;

    const scalar_from_scalar_true = [_]dtype{ 10, 21.25, 5, 1, 1.16 };

    var scalar_from_scalar_pred: [scalar_from_scalar_true.len]dtype =
        undefined;
    try map_scalar_to_scalar(
        dtype,
        scalar_to_scalar,
        &in_scalar,
        &scalar_from_scalar_pred,
    );

    try testing.expectApproxEqAbs(0, try reduce_scalar_field_relative_error(
        dtype,
        &scalar_from_scalar_true,
        &scalar_from_scalar_pred,
    ), tol);

    var small_field: [2]dtype = undefined;
    try testing.expectError(
        FieldArithmeticError.DimensionMismatch,
        map_scalar_to_scalar(dtype, scalar_to_scalar, &in_scalar, &small_field),
    );
}

test "test_map_scalar_to_vector" {
    const dtype = f64;
    const tol = 1e-10;

    const in_scalar = [_]dtype{ 3, 4.5, -2, 0.0, 0.4 };

    const scalar_to_vector = struct {
        fn fun(scalar: dtype) Vec3(dtype) {
            return Vec3(dtype){
                .x = scalar * 2,
                .y = scalar * -1,
                .z = scalar * 3,
            };
        }
    }.fun;

    const vector_from_scalar_true = [_]Vec3(dtype){
        Vec3(dtype){ .x = 6, .y = -3, .z = 9 },
        Vec3(dtype){ .x = 9.0, .y = -4.5, .z = 13.5 },
        Vec3(dtype){ .x = -4, .y = 2, .z = -6 },
        Vec3(dtype){ .x = 0.0, .y = 0, .z = 0 },
        Vec3(dtype){ .x = 0.8, .y = -0.4, .z = 1.2 },
    };

    var vector_from_scalar_pred: [vector_from_scalar_true.len]Vec3(dtype) =
        undefined;
    try map_scalar_to_vector(
        dtype,
        scalar_to_vector,
        &in_scalar,
        &vector_from_scalar_pred,
    );

    try testing.expectApproxEqAbs(0, try reduce_vector_field_relative_error(
        dtype,
        &vector_from_scalar_true,
        &vector_from_scalar_pred,
    ), tol);

    var small_field: [2]Vec3(dtype) = undefined;
    try testing.expectError(
        FieldArithmeticError.DimensionMismatch,
        map_scalar_to_vector(dtype, scalar_to_vector, &in_scalar, &small_field),
    );
}

test "test_map_vector_to_scalar" {
    const dtype = f64;
    const tol = 1e-10;

    const in_vector = [_]Vec3(dtype){
        Vec3(dtype){ .x = 0.0, .y = 0.0, .z = 1.0 },
        Vec3(dtype){ .x = 1.2, .y = 0.4, .z = 1.0 },
        Vec3(dtype){ .x = 1.0, .y = 1.0, .z = 1.0 },
        Vec3(dtype){ .x = 2.0, .y = 0.1, .z = 1.0 },
        Vec3(dtype){ .x = 0.0, .y = 0.0, .z = 0.0 },
    };

    const vector_to_scalar = struct {
        fn fun(vector: Vec3(dtype)) dtype {
            return vector3.norm2(dtype, vector);
        }
    }.fun;

    const scalar_from_vector_true = [_]dtype{ 1, 2.6, 3, 5.01, 0 };

    var scalar_from_vector_pred: [scalar_from_vector_true.len]dtype =
        undefined;
    try map_vector_to_scalar(
        dtype,
        vector_to_scalar,
        &in_vector,
        &scalar_from_vector_pred,
    );

    try testing.expectApproxEqAbs(0, try reduce_scalar_field_relative_error(
        dtype,
        &scalar_from_vector_true,
        &scalar_from_vector_pred,
    ), tol);
    var small_field: [2]dtype = undefined;
    try testing.expectError(
        FieldArithmeticError.DimensionMismatch,
        map_vector_to_scalar(dtype, vector_to_scalar, &in_vector, &small_field),
    );
}

test "test_map_vector_to_vector" {
    const dtype = f64;
    const tol = 1e-10;

    const in_vector = [_]Vec3(dtype){
        Vec3(dtype){ .x = 0.0, .y = 0.0, .z = 1.0 },
        Vec3(dtype){ .x = 1.2, .y = 0.4, .z = 1.0 },
        Vec3(dtype){ .x = 1.0, .y = 1.0, .z = 1.0 },
        Vec3(dtype){ .x = 2.0, .y = 0.1, .z = 1.0 },
        Vec3(dtype){ .x = 0.0, .y = 0.0, .z = 0.0 },
    };

    const vector_to_vector = struct {
        fn fun(vector: Vec3(dtype)) Vec3(dtype) {
            return vector.add(vector3.I(dtype));
        }
    }.fun;

    const vector_from_vector_true = [_]Vec3(dtype){
        Vec3(dtype){ .x = 1, .y = 0, .z = 1 },
        Vec3(dtype){ .x = 2.2, .y = 0.4, .z = 1.0 },
        Vec3(dtype){ .x = 2, .y = 1, .z = 1 },
        Vec3(dtype){ .x = 3, .y = 0.1, .z = 1 },
        Vec3(dtype){ .x = 1, .y = 0.0, .z = 0.0 },
    };

    var vector_from_vector_pred: [vector_from_vector_true.len]Vec3(dtype) =
        undefined;
    try map_vector_to_vector(
        dtype,
        vector_to_vector,
        &in_vector,
        &vector_from_vector_pred,
    );

    try testing.expectApproxEqAbs(0, try reduce_vector_field_relative_error(
        dtype,
        &vector_from_vector_true,
        &vector_from_vector_pred,
    ), tol);

    var small_field: [2]Vec3(dtype) = undefined;
    try testing.expectError(
        FieldArithmeticError.DimensionMismatch,
        map_vector_to_vector(dtype, vector_to_vector, &in_vector, &small_field),
    );
}
