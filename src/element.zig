const std = @import("std");
const Allocator = std.mem.Allocator;
const testing = std.testing;
const vector3 = @import("vector3.zig");
const set = @import("set.zig");

const Vec3 = vector3.Vector3;

pub fn Element() type {
    return struct {
        const Self = @This();

        id: usize,
        faces: []usize,
        allocator: ?Allocator = null,

        pub fn init(id: usize, size: usize, allocator: Allocator) !Self {
            return Self{
                .id = id,
                .faces = try allocator.alloc(usize, size),
                .allocator = allocator,
            };
        }

        pub fn deinit(self: Self) void {
            self.allocator.?.free(self.faces);
        }

        pub fn get(self: Self, face_id: usize) usize {
            return self.faces.items[face_id];
        }

        pub fn print(self: Self) void {
            std.debug.print("Element {}: [", .{self.id});
            for (0..self.faces.len - 1) |i_node| {
                std.debug.print("{}, ", .{self.get(i_node)});
            }
            std.debug.print("{}]", .{self.get(self.faces.len - 1)});
        }
    };
}
