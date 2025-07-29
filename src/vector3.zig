const std = @import("std");

pub fn Vector3(comptime T: type) type {
    return struct {
        const Self = @This();

        x: T,
        y: T,
        z: T,

        pub fn copy(self: *Self, other: Vector3(T)) void {
            self.x = other.x;
            self.y = other.y;
            self.z = other.z;
        }
    };
}

pub fn scale(comptime T: type, scalar: T, point: Vector3(T)) Vector3(T) {
    return Vector3(T){
        .x = point.x * scalar,
        .y = point.y * scalar,
        .z = point.z * scalar,
    };
}

pub fn dot(comptime T: type, vector_1: Vector3(T), vector_2: Vector3(T)) T {
    return vector_1.x * vector_2.x + vector_1.y * vector_2.y + vector_1.z * vector_2.z;
}

pub fn norm2(comptime T: type, vector: Vector3(T)) T {
    return dot(T, vector, vector);
}

pub fn add(comptime T: type, point_1: Vector3(T), point_2: Vector3(T)) Vector3(T) {
    return Vector3(T){
        .x = point_1.x + point_2.x,
        .y = point_1.y + point_2.y,
        .z = point_1.z + point_2.z,
    };
}

pub fn sub(comptime T: type, point_1: Vector3(T), point_2: Vector3(T)) Vector3(T) {
    return Vector3(T){
        .x = point_1.x - point_2.x,
        .y = point_1.y - point_2.y,
        .z = point_1.z - point_2.z,
    };
}

pub fn mul(comptime T: type, point_1: Vector3(T), point_2: Vector3(T)) Vector3(T) {
    return Vector3(T){
        .x = point_1.x * point_2.x,
        .y = point_1.y * point_2.y,
        .z = point_1.z * point_2.z,
    };
}

pub fn div(comptime T: type, point_1: Vector3(T), point_2: Vector3(T)) Vector3(T) {
    return Vector3(T){
        .x = point_1.x / point_2.x,
        .y = point_1.y / point_2.y,
        .z = point_1.z / point_2.z,
    };
}

// TODO: Write tests
