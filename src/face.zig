const std = @import("std");
const ArrayList = std.ArrayList;
const Allocator = std.mem.Allocator;
const testing = std.testing;
const test_allocator = testing.allocator;
const vector3 = @import("vector3.zig");
const node = @import("node.zig");

const Vector3 = vector3.Vector3;
const Node = node.Node;

pub const MissingField = error{ Area, Normal, Centroid, Nodes };

/// Computes the square area of a parallelogram defined by v_1, v_2, and v_3
fn parallelogram_area_vector(comptime T: type, v_1: Vector3(T), v_2: Vector3(T), v_3: Vector3(T)) Vector3(T) {
    return vector3.cross(T, vector3.sub(T, v_2, v_1), vector3.sub(T, v_3, v_1));
}

/// Computes the area of a triangle defined by v_1, v_2, v_3
fn triangle_area(comptime T: type, v_1: Vector3(T), v_2: Vector3(T), v_3: Vector3(T)) T {
    return 0.5 * vector3.norm(T, parallelogram_area_vector(T, v_1, v_2, v_3));
}

/// Computes the centroid of a triangle defined by v_1, v_2, v_3
fn triangle_centroid(comptime T: type, v_1: Vector3(T), v_2: Vector3(T), v_3: Vector3(T)) Vector3(T) {
    return vector3.scale(T, 1.0 / 3.0, vector3.add(T, vector3.add(T, v_1, v_2), v_3));
}

/// Computes the center of a generic face
fn face_center(comptime T: type, nodes: ArrayList(*Node(T))) MissingField!Vector3(T) {
    if (nodes.items.len < 3) return MissingField.Nodes;
    var center: Vector3(T) = vector3.zero(T);
    for (0..nodes.items.len) |node_i| {
        center = vector3.add(T, center, vector3.scale(T, 1.0 / @as(T, @floatFromInt(nodes.items.len)), nodes.items[node_i].vector));
    }
    return center;
}

/// Computes the centroid of a generic face
fn face_centroid_and_area(comptime T: type, nodes: ArrayList(*Node(T))) MissingField!struct {
    area: T,
    centroid: Vector3(T),
} {
    if (nodes.items.len < 3) return MissingField.Nodes;
    const center: Vector3(T) = try face_center(T, nodes);
    var centroid: Vector3(T) = vector3.zero(T);
    var area: T = 0;
    // We create small triangles using the face center as one of the vertices
    // The area is the sum of these areas, and the centroid is computed using
    // these triangles.
    for (0..nodes.items.len) |node_i| {
        const area_i: T = triangle_area(T, center, nodes.items[node_i].vector, nodes.items[(node_i + 1) % nodes.items.len].vector);
        const centroid_i: Vector3(T) = triangle_centroid(T, center, nodes.items[node_i].vector, nodes.items[(node_i + 1) % nodes.items.len].vector);
        area += area_i;
        centroid = vector3.add(T, centroid, vector3.scale(T, area_i, centroid_i));
    }
    return .{
        .area = area,
        .centroid = vector3.scale(T, 1.0 / area, centroid),
    };
}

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
                .nodes = ArrayList(*Node(T)).init(allocator),
                .area = null,
                .normal = null,
                .centroid = null,
            };
        }

        pub fn deinit(self: Self) void {
            self.nodes.deinit();
        }

        pub fn process_geometry(self: *Self) MissingField!void {
            if (self.size() < 3) return MissingField.Nodes;
            const centroid_and_area = try face_centroid_and_area(T, self.nodes);
            self.area = centroid_and_area.area;
            self.centroid = centroid_and_area.centroid;
        }

        /// Return number of Nodes
        pub fn size(self: Self) usize {
            return self.nodes.items.len;
        }

        // /// True if both arguments have equal components and they share ID
        // pub fn equals(self: Self, other: Node(T)) bool {
        //     return (self.id == other.id) and self.vector.equals(other.vector);
        // }

        pub fn print(self: Self) void {
            std.debug.print("Face {}: [", .{self.id});
            for (0..self.size() - 1) |node_i| {
                std.debug.print("{}, ", .{self.nodes.items[node_i].id});
            }
            std.debug.print("{}]", .{self.nodes.items[self.size() - 1].id});
        }
    };
}

test "test_face_process_geometry" {
    const dtype = f64;
    std.debug.print("\n", .{});
    var node_0 = Node(dtype){
        .id = 0,
        .vector = Vector3(dtype){
            .x = -0.6169611,
            .y = 0.24421754,
            .z = -0.12454452,
        },
    };
    var node_1 = Node(dtype){
        .id = 1,
        .vector = Vector3(dtype){
            .x = 0.57071717,
            .y = 0.55995162,
            .z = -0.45481479,
        },
    };
    var node_2 = Node(dtype){
        .id = 2,
        .vector = Vector3(dtype){
            .x = -0.44707149,
            .y = 0.60374436,
            .z = 0.91627871,
        },
    };
    var node_3 = Node(dtype){
        .id = 3,
        .vector = Vector3(dtype){
            .x = -0.88436546,
            .y = 0.50199025,
            .z = 1.08805746,
        },
    };
    // Initialize the face
    var face: Face(dtype) = try Face(dtype).init(0, test_allocator);
    defer face.deinit();
    // Add nodes to the face
    try face.nodes.append(&node_0);
    try face.nodes.append(&node_1);
    try face.nodes.append(&node_2);
    try face.nodes.append(&node_3);
    // Compute area and centroid
    try face.process_geometry();
    const true_area: dtype = 0.9744291292336837;
    const test_area: dtype = face.area orelse unreachable;
    try testing.expect(true_area == test_area);
}
//
// // Construct face from point indices
// static std::vector<FVM::idx_t> F1_vec = {0, 1, 2, 3};
// static void
// test_face_centroid(void) {
//     const Point test = F1.centroid();
//     const Point ans(-0.29666449, 0.46403745, 0.25251009);
//     assert_close(test, ans);
// }
//
// static void
// test_face_Sf(void) {
//     const Point test = F1.Sf();
//     const Point ans(-0.28907852, 0.45217161, 0.24605318);
//     assert_close(test, ans);
// }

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
