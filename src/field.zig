// const std = @import("std");
// const testing = std.testing;
//
// const Vec3 = @import("vector3.zig").Vector3;
//
// /// Scalar field struct
// pub fn Field(comptime T: type) type {
//     return struct {
//         const Self = @This();
//
//         x: T,
//         y: T,
//         z: T,
//
//         /// Set own coordinates equal to the values of other
//         pub fn copy(self: *Self, other: Vector3(T)) void {
//             self.x = other.x;
//             self.y = other.y;
//             self.z = other.z;
//         }
//
//         /// True if both arguments have equal components
//         pub fn equals(self: Self, other: Vector3(T)) bool {
//             return (self.x == other.x) and (self.y == other.y) and (self.z == other.z);
//         }
//
//         // /// True if the difference between the two vectors is below tolerance
//         // pub fn isclose(self: Self, other: Vector3(T), tol: ?T) bool {
//         //     const tolerance = tol orelse 1e-6;
//         //     return norm(T, self.sub(other)) <= tolerance * norm(T, self);
//         // }
//
//         /// Print vector
//         pub fn print(self: Self) void {
//             std.debug.print("[{}, {}, {}]", .{ self.x, self.y, self.z });
//         }
//
//         /// Componentwise vector addition
//         pub fn add(self: Self, other: Vector3(T)) Vector3(T) {
//             return Vector3(T){
//                 .x = self.x + other.x,
//                 .y = self.y + other.y,
//                 .z = self.z + other.z,
//             };
//         }
//
//         /// Componentwise vector subtraction
//         pub fn sub(self: Self, other: Vector3(T)) Vector3(T) {
//             return Vector3(T){
//                 .x = self.x - other.x,
//                 .y = self.y - other.y,
//                 .z = self.z - other.z,
//             };
//         }
//
//         /// Componentwise vector multiplication
//         pub fn mul(self: Self, other: Vector3(T)) Vector3(T) {
//             return Vector3(T){
//                 .x = self.x * other.x,
//                 .y = self.y * other.y,
//                 .z = self.z * other.z,
//             };
//         }
//
//         /// Componentwise vector division
//         pub fn div(self: Self, other: Vector3(T)) Vector3(T) {
//             return Vector3(T){
//                 .x = self.x / other.x,
//                 .y = self.y / other.y,
//                 .z = self.z / other.z,
//             };
//         }
//
//         /// Return input vector scaled by scalar
//         pub fn scale(self: Self, scalar: T) Vector3(T) {
//             return Vector3(T){
//                 .x = self.x * scalar,
//                 .y = self.y * scalar,
//                 .z = self.z * scalar,
//             };
//         }
//
//         /// Componentwise vector addition
//         pub fn add_eq(self: *Self, other: Vector3(T)) void {
//             self.x += other.x;
//             self.y += other.y;
//             self.z += other.z;
//         }
//
//         /// Componentwise vector subtraction
//         pub fn sub_eq(self: *Self, other: Vector3(T)) void {
//             self.x -= other.x;
//             self.y -= other.y;
//             self.z -= other.z;
//         }
//
//         /// Componentwise vector multiplication
//         pub fn mul_eq(self: *Self, other: Vector3(T)) void {
//             self.x *= other.x;
//             self.y *= other.y;
//             self.z *= other.z;
//         }
//
//         /// Componentwise vector division
//         pub fn div_eq(self: *Self, other: Vector3(T)) void {
//             self.x /= other.x;
//             self.y /= other.y;
//             self.z /= other.z;
//         }
//
//         /// Return input vector scaled by scalar
//         pub fn scale_eq(self: *Self, scalar: T) void {
//             self.x *= scalar;
//             self.y *= scalar;
//             self.z *= scalar;
//         }
//     };
// }
