//! vector3.zig: Defines Vector3 datastructure and important mathematical functions
//! involving vectors.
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

/// 3-D vector struct
pub fn Vector3(comptime T: type) type {
    return struct {
        const Self = @This();

        x: T,
        y: T,
        z: T,

        /// Set own coordinates equal to the values of other
        pub fn copy(self: *Self, other: Vector3(T)) void {
            self.x = other.x;
            self.y = other.y;
            self.z = other.z;
        }

        /// True if both arguments have equal components
        pub fn equals(self: Self, other: Vector3(T)) bool {
            return (self.x == other.x) //
            and (self.y == other.y) //
            and (self.z == other.z);
        }

        /// True if the difference between the two vectors is below tolerance
        pub fn isclose(self: Self, other: Vector3(T), tol: ?T) bool {
            const tolerance = tol orelse 1e-6;
            return norm(T, self.sub(other)) <= tolerance * norm(T, self);
        }

        /// Print vector
        pub fn print(self: Self) void {
            std.debug.print("[{}, {}, {}]", .{ self.x, self.y, self.z });
        }

        /// Componentwise vector addition
        pub fn add(self: Self, other: Vector3(T)) Vector3(T) {
            return Vector3(T){
                .x = self.x + other.x,
                .y = self.y + other.y,
                .z = self.z + other.z,
            };
        }

        /// Componentwise vector subtraction
        pub fn sub(self: Self, other: Vector3(T)) Vector3(T) {
            return Vector3(T){
                .x = self.x - other.x,
                .y = self.y - other.y,
                .z = self.z - other.z,
            };
        }

        /// Componentwise vector multiplication
        pub fn mul(self: Self, other: Vector3(T)) Vector3(T) {
            return Vector3(T){
                .x = self.x * other.x,
                .y = self.y * other.y,
                .z = self.z * other.z,
            };
        }

        /// Componentwise vector division
        pub fn div(self: Self, other: Vector3(T)) Vector3(T) {
            return Vector3(T){
                .x = self.x / other.x,
                .y = self.y / other.y,
                .z = self.z / other.z,
            };
        }

        /// Return input vector scaled by scalar
        pub fn scale(self: Self, scalar: T) Vector3(T) {
            return Vector3(T){
                .x = self.x * scalar,
                .y = self.y * scalar,
                .z = self.z * scalar,
            };
        }

        /// Componentwise vector addition
        pub fn add_eq(self: *Self, other: Vector3(T)) void {
            self.x += other.x;
            self.y += other.y;
            self.z += other.z;
        }

        /// Componentwise vector subtraction
        pub fn sub_eq(self: *Self, other: Vector3(T)) void {
            self.x -= other.x;
            self.y -= other.y;
            self.z -= other.z;
        }

        /// Componentwise vector multiplication
        pub fn mul_eq(self: *Self, other: Vector3(T)) void {
            self.x *= other.x;
            self.y *= other.y;
            self.z *= other.z;
        }

        /// Componentwise vector division
        pub fn div_eq(self: *Self, other: Vector3(T)) void {
            self.x /= other.x;
            self.y /= other.y;
            self.z /= other.z;
        }

        /// Return input vector scaled by scalar
        pub fn scale_eq(self: *Self, scalar: T) void {
            self.x *= scalar;
            self.y *= scalar;
            self.z *= scalar;
        }
    };
}

/// Zero vector
pub fn zero(comptime T: type) Vector3(T) {
    return Vector3(T){ .x = 0, .y = 0, .z = 0 };
}

/// First standard basis vector
pub fn I(comptime T: type) Vector3(T) {
    return Vector3(T){ .x = 1, .y = 0, .z = 0 };
}

/// Second standard basis vector
pub fn J(comptime T: type) Vector3(T) {
    return Vector3(T){ .x = 0, .y = 1, .z = 0 };
}

/// Third standard basis vector
pub fn K(comptime T: type) Vector3(T) {
    return Vector3(T){ .x = 0, .y = 0, .z = 1 };
}

/// Dot product between two vectors
pub fn dot(comptime T: type, vector_1: Vector3(T), vector_2: Vector3(T)) T {
    return vector_1.x * vector_2.x + //
        vector_1.y * vector_2.y + //
        vector_1.z * vector_2.z;
}

/// Cross product between two vectors
pub fn cross(
    comptime T: type,
    vector_1: Vector3(T),
    vector_2: Vector3(T),
) Vector3(T) {
    return Vector3(T){
        .x = vector_1.y * vector_2.z - vector_1.z * vector_2.y,
        .y = vector_1.z * vector_2.x - vector_1.x * vector_2.z,
        .z = vector_1.x * vector_2.y - vector_1.y * vector_2.x,
    };
}

/// Compute the square of the norm of a vector
pub fn norm2(comptime T: type, vector: Vector3(T)) T {
    return dot(T, vector, vector);
}

/// Compute the norm of a vector
pub fn norm(comptime T: type, vector: Vector3(T)) T {
    return @sqrt(norm2(T, vector));
}

/// Scale a vector so it has norm 1.  Returns the original norm of the input
pub fn normalize(comptime T: type, vector: *Vector3(T)) void {
    const vector_norm = norm(T, vector.*);
    vector.x /= vector_norm;
    vector.y /= vector_norm;
    vector.z /= vector_norm;
}

test "test_equals" {
    const dtype = f64;
    const vector_1 = Vector3(dtype){
        .x = 23.467292473056762,
        .y = 1.913472732002095,
        .z = -0.023594592309561572,
    };

    const vector_1_copy = Vector3(dtype){
        .x = 23.467292473056762,
        .y = 1.913472732002095,
        .z = -0.023594592309561572,
    };

    const not_vector_1 = Vector3(dtype){
        .x = 23.467292473156762,
        .y = 1.913472732002095,
        .z = -0.023594592309561572,
    };

    try testing.expect(vector_1.equals(vector_1_copy));
    try testing.expect(!vector_1.equals(not_vector_1));
}

test "test_isclose" {
    const dtype = f64;
    const vector_1 = Vector3(dtype){
        .x = 23.467292473056762,
        .y = 1.913472732002095,
        .z = -0.023594592309561572,
    };

    const vector_1_copy = Vector3(dtype){
        .x = 23.467292473056762,
        .y = 1.913472732002095,
        .z = -0.023594592309561572,
    };

    const not_vector_1 = Vector3(dtype){
        //        v
        .x = 23.468292473056762,
        .y = 1.913472732002095,
        .z = -0.023594592309561572,
    };

    try testing.expect(vector_1.isclose(vector_1_copy, null));
    try testing.expect(!vector_1.isclose(not_vector_1, null));
}

test "test_dot" {
    const dtype = f64;
    const vector_1 = Vector3(dtype){
        .x = 1.6870386533389385,
        .y = -0.2848695108977957,
        .z = 0.02286787292340557,
    };
    const vector_2 = Vector3(dtype){
        .x = 0.0718889345788765,
        .y = -0.14887565740209557,
        .z = -0.9691997481193391,
    };
    const true_result: dtype = 0.1415260104132519;
    const test_result: dtype = dot(dtype, vector_1, vector_2);

    try testing.expectApproxEqRel(true_result, test_result, 1e-10);
}

test "test_norms" {
    const dtype = f64;
    var vector = Vector3(dtype){
        .x = 1.6870386533389385,
        .y = -0.2848695108977957,
        .z = 0.02286787292340557,
    };
    const normalized_vector = Vector3(dtype){
        .x = 0.9859532725941994,
        .y = -0.16648582768160333,
        .z = 0.013364634000220631,
    };

    const true_norm2: dtype = 2.92777299571085;
    const true_norm: dtype = 1.7110736383074954;
    try testing.expectApproxEqRel(true_norm2, norm2(dtype, vector), 1e-10);
    try testing.expectApproxEqRel(true_norm, norm(dtype, vector), 1e-10);
    normalize(dtype, &vector);
    try testing.expect(normalized_vector.isclose(vector, 1e-10));
}

test "test_cross" {
    const dtype = f64;
    const vector_1 = Vector3(dtype){
        .x = 23.467292473056762,
        .y = 1.913472732002095,
        .z = -0.023594592309561572,
    };
    const vector_2 = Vector3(dtype){
        .x = 1.6870386533389385,
        .y = -0.2848695108977957,
        .z = 0.02286787292340557,
    };

    const true_cross = Vector3(dtype){
        .x = 0.037035671306767895,
        .y = -0.5764520513662582,
        .z = -9.913218589892796,
    };
    try testing.expect(
        true_cross.isclose(cross(dtype, vector_1, vector_2), 1e-10),
    );
}

test "test_add" {
    const dtype = f64;
    const vector_1 = Vector3(dtype){
        .x = 1.6870386533389385,
        .y = -0.2848695108977957,
        .z = 0.02286787292340557,
    };
    const vector_2 = Vector3(dtype){
        .x = 0.0718889345788765,
        .y = -0.14887565740209557,
        .z = -0.9691997481193391,
    };
    const true_sum = Vector3(dtype){
        .x = 1.758927587917815,
        .y = -0.4337451682998913,
        .z = -0.9463318751959335,
    };
    const pred_sum = vector_1.add(vector_2);

    try testing.expect(true_sum.isclose(pred_sum, 1e-10));
}

test "test_sub" {
    const dtype = f64;
    const vector_1 = Vector3(dtype){
        .x = 1.6870386533389385,
        .y = -0.2848695108977957,
        .z = 0.02286787292340557,
    };
    const vector_2 = Vector3(dtype){
        .x = 0.0718889345788765,
        .y = -0.14887565740209557,
        .z = -0.9691997481193391,
    };
    const true_diff = Vector3(dtype){
        .x = 1.615149718760062,
        .y = -0.13599385349570015,
        .z = 0.9920676210427446,
    };
    const pred_diff = vector_1.sub(vector_2);

    try testing.expect(true_diff.isclose(pred_diff, 1e-10));
}

test "test_mul" {
    const dtype = f64;
    const vector_1 = Vector3(dtype){
        .x = 1.6870386533389385,
        .y = -0.2848695108977957,
        .z = 0.02286787292340557,
    };
    const vector_2 = Vector3(dtype){
        .x = 0.0718889345788765,
        .y = -0.14887565740209557,
        .z = -0.9691997481193391,
    };
    const true_prod = Vector3(dtype){
        .x = 0.12127941138191888,
        .y = 0.04241013570872277,
        .z = -0.022163536677389737,
    };
    const pred_prod = vector_1.mul(vector_2);

    try testing.expect(true_prod.isclose(pred_prod, 1e-10));
}

test "test_div" {
    const dtype = f64;
    const vector_1 = Vector3(dtype){
        .x = 1.6870386533389385,
        .y = -0.2848695108977957,
        .z = 0.02286787292340557,
    };
    const vector_2 = Vector3(dtype){
        .x = 0.0718889345788765,
        .y = -0.14887565740209557,
        .z = -0.9691997481193391,
    };
    const true_quot = Vector3(dtype){
        .x = 23.467292473056762,
        .y = 1.913472732002095,
        .z = -0.023594592309561572,
    };
    const pred_quot = vector_1.div(vector_2);

    try testing.expect(true_quot.isclose(pred_quot, 1e-10));
}
