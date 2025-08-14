const std = @import("std");
const ArrayList = std.ArrayList;
const Allocator = std.mem.Allocator;
const testing = std.testing;
const vector3 = @import("vector3.zig");
const node = @import("node.zig");

const Vector3 = vector3.Vector3;
const Node = node.Node;

pub fn Face(comptime T: type) type {
    return struct {
        const Self = @This();

        id: usize,
        nodes: ArrayList(*Node(T)),
        area: ?T,
        normal: ?Vector3(T),
        centroid: ?Vector3(T),

        pub fn init(id: usize, allocator: Allocator) !Self {
            return Self{
                .id = id,
                .nodes = try ArrayList(*Node(T)).init(allocator),
                .area = null,
                .normal = null,
                .centroid = null,
            };
        }

        pub fn deinit(self: Self) void {
            self.nodes.deinit();
        }

        // /// True if both arguments have equal components and they share ID
        // pub fn equals(self: Self, other: Node(T)) bool {
        //     return (self.id == other.id) and self.vector.equals(other.vector);
        // }

        // pub fn print(self: Self) void {
        //     std.debug.print("Node {}: [{}, {}, {}]", .{ self.id, self.vector.x, self.vector.y, self.vector.z });
        // }
    };
}

// test "test_print" {
//     std.debug.print("\n", .{});
//     const dtype = f64;
//     const node = Node(dtype){
//         .id = 0,
//         .vector = Vector3(dtype){
//             .x = 23.467292473056762,
//             .y = 1.913472732002095,
//             .z = -0.023594592309561572,
//         },
//     };
//
//     node.print();
//     std.debug.print("\n", .{});
// }
//
// test "test_equals" {
//     std.debug.print("\n", .{});
//     const dtype = f64;
//     const node_1 = Node(dtype){
//         .id = 0,
//         .vector = Vector3(dtype){
//             .x = 23.467292473056762,
//             .y = 1.913472732002095,
//             .z = -0.023594592309561572,
//         },
//     };
//
//     const node_1_copy = Node(dtype){
//         .id = 0,
//         .vector = Vector3(dtype){
//             .x = 23.467292473056762,
//             .y = 1.913472732002095,
//             .z = -0.023594592309561572,
//         },
//     };
//
//     const not_node_1_id = Node(dtype){
//         .id = 1,
//         .vector = Vector3(dtype){
//             .x = 23.467292473056762,
//             .y = 1.913472732002095,
//             .z = -0.023594592309561572,
//         },
//     };
//
//     const not_node_1_value = Node(dtype){
//         .id = 0,
//         .vector = Vector3(dtype){
//             .x = 23.467292473156762, // 23.467292473 -> 1 <- 56762
//             .y = 1.913472732002095,
//             .z = -0.023594592309561572,
//         },
//     };
//
//     try testing.expect(node_1.equals(node_1_copy));
//     try testing.expect(!node_1.equals(not_node_1_id));
//     try testing.expect(!node_1.equals(not_node_1_value));
// }
