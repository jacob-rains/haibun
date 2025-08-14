const std = @import("std");
const ArrayList = std.ArrayList;
const Allocator = std.mem.Allocator;
const testing = std.testing;
const vector3 = @import("vector3.zig");
const node = @import("node.zig");

const Vector3 = vector3.Vector3;
const Node = node.Node;

pub const MissingField = error{ Area, Normal, Centroid, Nodes };

// Code from previous implementations
// static fp_t
// triangle_area_(const Point& p1, const Point& p2, const Point& p3) {
//     return 0.5 * norm(cross(p2 - p1, p3 - p1));
// }
fn triangle_area(comptime T: type, v_1: Vector3(T), v_2: Vector3(T), v_3: Vector3(T)) T {
    // I explicitly saved area_vector in case I want to return it in the future
    const area_vector = vector3.cross(T, vector3.sub(T, v_2, v_1), vector3.sub(T, v_3, v_1));
    return 0.5 * vector3.norm(T, area_vector);
}
fn triangle_centroid(comptime T: type, v_1: Vector3(T), v_2: Vector3(T), v_3: Vector3(T)) Vector3(T) {
    return vector3.scale(T, 1 / 3.0, vector3.add(T, vector3.add(T, v_1, v_2), v_3));
}

//
// static Point
// triangle_centroid_(const Point& p1, const Point& p2, const Point& p3) {
//     return (p1 + p2 + p3) / 3.0;
// }
//
// static Point
// compute_center_(const Face& f) {
//     Point result(0, 0, 0);
//     for (idx_t point_i = 0; point_i < f.size(); point_i++) {
//         // Less efficient, more stable
//         result += f.get(point_i) / f.size();
//     }
//     return result;
// }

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

        pub fn compute_area(self: *Self) MissingField!void {
            if (self.size() == 0) return MissingField.Nodes;
            self.area = 0;
            self.centroid = Vector3(T){
                .x = 0,
                .y = 0,
                .z = 0,
            };
        }

        pub fn size(self: Self) usize {
            return self.nodes.items.len;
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

// void
// Face::compute_centroid_and_surface_area_() {
//     this->centroid_ = Point(0, 0, 0);
//     this->area_ = 0;
//     fp_t tmp_area;
//
//     Point center = compute_center_(*this);
//
//     for (idx_t point_i = 0; point_i < this->size() - 1; point_i++) {
//         tmp_area = triangle_area_(
//             center, this->get(point_i), this->get(point_i + 1)
//         );
//         this->area_ += tmp_area;
//         this->centroid_ += tmp_area * triangle_centroid_(
//             center, this->get(point_i), this->get(point_i + 1)
//         );
//     }
//     tmp_area = triangle_area_(
//         center, this->get(this->size() - 1), this->get(0)
//     );
//     this->area_ += tmp_area;
//     this->centroid_ += tmp_area * triangle_centroid_(
//         center, this->get(this->size() - 1), this->get(0)
//     );
//     this->centroid_ /= this->area_;
// }

// Tests to be implemented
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
