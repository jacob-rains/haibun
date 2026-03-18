const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;

const Vec3 = @import("vector3.zig").Vector3;

const FieldArithmeticError = error{DimensionMismatch};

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

/// Checks if all three scalar fields have same dimension.  Throw DimensionMismatch if not
pub fn check_equal_size(
    comptime T: type,
    field_1: ConstScalarField(T),
    field_2: ConstScalarField(T),
    out_field: ConstScalarField(T),
) FieldArithmeticError!void {
    if (field_1.len != field_2.len or field_1.len != out_field.len) return FieldArithmeticError.DimensionMismatch;
}

/// Adds two scalar fields componentwise and stores the result in out_field
pub fn add_scalar_fields(
    comptime T: type,
    field_1: ConstScalarField(T),
    field_2: ConstScalarField(T),
    out_field: ScalarField(T),
) FieldArithmeticError!void {
    try check_equal_size(T, field_1, field_2, out_field);
    for (0..field_1.len) |i| {
        out_field[i] = field_1[i] + field_2[i];
    }
}

/// Subtracts two scalar fields componentwise and stores the result in out_field
pub fn sub_scalar_fields(
    comptime T: type,
    field_1: ConstScalarField(T),
    field_2: ConstScalarField(T),
    out_field: ScalarField(T),
) FieldArithmeticError!void {
    try check_equal_size(T, field_1, field_2, out_field);
    for (0..field_1.len) |i| {
        out_field[i] = field_1[i] - field_2[i];
    }
}

/// Multiplies two scalar fields componentwise and stores the result in out_field
pub fn mul_scalar_fields(
    comptime T: type,
    field_1: ConstScalarField(T),
    field_2: ConstScalarField(T),
    out_field: ScalarField(T),
) FieldArithmeticError!void {
    try check_equal_size(T, field_1, field_2, out_field);
    for (0..field_1.len) |i| {
        out_field[i] = field_1[i] * field_2[i];
    }
}

/// Divides two scalar fields componentwise and stores the result in out_field
pub fn div_scalar_fields(
    comptime T: type,
    field_1: ConstScalarField(T),
    field_2: ConstScalarField(T),
    out_field: ScalarField(T),
) FieldArithmeticError!void {
    try check_equal_size(T, field_1, field_2, out_field);
    for (0..field_1.len) |i| {
        out_field[i] = field_1[i] / field_2[i];
    }
}

/// Computes the L2 norm of a scalar field
pub fn norm_scalar_field(comptime T: type, field: ConstScalarField(T)) T {
    const min_max = std.mem.minMax(T, field);
    const scale = @max(@abs(min_max.@"0"), @abs(min_max.@"1"));
    var total: T = 0;
    for (field) |component| {
        total += @abs(component / scale) * @abs(component / scale);
    }
    return scale * @sqrt(total);
}

/// Computes the L2 relative error between true_field and result_field, given by
/// error = ||true_field - result_field|| / ||true_field||
pub fn relative_error_scalar_field(comptime T: type, true_field: ConstScalarField(T), result_field: ConstScalarField(T)) !T {
    try check_equal_size(T, true_field, result_field, result_field);
    const min_max = std.mem.minMax(T, true_field);
    const scale = @max(@abs(min_max.@"0"), @abs(min_max.@"1"));
    var numerator: T = 0;
    var denominator: T = 0;
    for (0..true_field.len) |i| {
        numerator += @abs((true_field[i] - result_field[i]) / scale) * @abs((true_field[i] - result_field[i]) / scale);
        denominator += @abs(true_field[i] / scale) * @abs(true_field[i] / scale);
    }
    return @sqrt(numerator) / @sqrt(denominator);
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

    const relative_error = try relative_error_scalar_field(dtype, &true_sum, out_field);

    try testing.expectApproxEqAbs(0.0, relative_error, tol);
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

    const relative_error = try relative_error_scalar_field(dtype, &true_diff, out_field);

    try testing.expectApproxEqAbs(0.0, relative_error, tol);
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

    const relative_error = try relative_error_scalar_field(dtype, &true_prod, out_field);

    try testing.expectApproxEqAbs(0.0, relative_error, tol);
}

test "test_div_scalar_fields" {
    const dtype = f64;
    const tol = 1e-10;

    const field_1 = [_]dtype{ 20.25, 87.28, 46.09, 72.66 };
    const field_2 = [_]dtype{ 36.3, 39.94, 33.1, 44.15 };
    const out_field = try test_allocator.alloc(dtype, field_1.len);
    defer test_allocator.free(out_field);

    try div_scalar_fields(dtype, &field_1, &field_2, out_field);
    const true_quot = [_]dtype{ 2025.0 / 3630.0, 8728.0 / 3994.0, 4609.0 / 3310.0, 7266.0 / 4415.0 };

    const relative_error = try relative_error_scalar_field(dtype, &true_quot, out_field);

    try testing.expectApproxEqAbs(0.0, relative_error, tol);
}
