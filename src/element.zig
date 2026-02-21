const std = @import("std");
const Allocator = std.mem.Allocator;
const testing = std.testing;
const vector3 = @import("vector3.zig");
const node = @import("node.zig");
const face = @import("face.zig");
const set = @import("set.zig");

const Vec3 = vector3.Vector3;
const Node = node.Node;
const Face = face.Face;

pub fn Element(comptime T: type) type {
    return struct {
        const Self = @This();

        id: usize,
        faces: []*Face(T),
        allocator: ?Allocator = null,
        volume: ?T = null,
        centroid: ?Vec3(T) = null,

        pub fn init(id: usize, size: usize, allocator: Allocator) !Self {
            return Self{
                .id = id,
                .faces = try allocator.alloc(*Face(T), size),
                .volume = null,
                .centroid = null,
                .allocator = allocator,
            };
        }

        pub fn deinit(self: Self) void {
            self.allocator.?.free(self.faces);
        }

        pub fn get(self: Self, face_id: usize) *Face(T) {
            return self.faces.items[face_id];
        }

        pub fn print(self: Self) void {
            std.debug.print("Element {}: [", .{self.id});
            for (0..self.faces.len - 1) |i_node| {
                std.debug.print("{}, ", .{self.get(i_node).id});
            }
            std.debug.print("{}]", .{self.get(self.faces.len - 1).id});
        }
    };
}
