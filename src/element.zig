const std = @import("std");
const ArrayList = std.ArrayList;
const Allocator = std.mem.Allocator;
const testing = std.testing;
const vector3 = @import("vector3.zig");
const node = @import("node.zig");
const face = @import("face.zig");

const Vec3 = vector3.Vector3;
const Node = node.Node;
const Face = face.Face;
const add = vector3.add;
const sub = vector3.sub;
const mul = vector3.mul;
const div = vector3.div;
const scale = vector3.scale;
const cross = vector3.cross;
const norm = vector3.norm;
const normalize = vector3.normalize;

// /// Computes the square area of a parallelogram defined by v_1, v_2, and v_3
// fn parallelogram_area_vector(comptime T: type, v_1: Vec3(T), v_2: Vec3(T), v_3: Vec3(T)) Vec3(T) {
//     // return (v_2 - v_1) x (v_3 - v_1)
//     return cross(T, sub(T, v_2, v_1), sub(T, v_3, v_1));
// }
//
// /// Computes the area of a triangle defined by v_1, v_2, v_3
// fn triangle_area(comptime T: type, v_1: Vec3(T), v_2: Vec3(T), v_3: Vec3(T)) T {
//     // return 0.5*||(v_2 - v_1) x (v_3 - v_1)||
//     return 0.5 * norm(T, parallelogram_area_vector(T, v_1, v_2, v_3));
// }
//
// /// Computes the centroid of a triangle defined by v_1, v_2, v_3
// fn triangle_centroid(comptime T: type, v_1: Vec3(T), v_2: Vec3(T), v_3: Vec3(T)) Vec3(T) {
//     // return (v_1 + v_2 + v_3) / 3
//     return scale(T, 1.0 / 3.0, add(T, add(T, v_1, v_2), v_3));
// }
//
// /// Computes the center of a generic face
// fn face_center(comptime T: type, nodes: ArrayList(*Node(T))) MissingField!Vec3(T) {
//     if (nodes.items.len < 3) return MissingField.Nodes;
//     var center: Vec3(T) = vector3.zero(T);
//     // This is simply the average of all the nodes comprising the face
//     for (0..nodes.items.len) |node_i| {
//         center = add(T, center, scale(
//             T,
//             1.0 / @as(T, @floatFromInt(nodes.items.len)),
//             nodes.items[node_i].vector,
//         ));
//     }
//     return center;
// }
//
// /// Computes the centroid, normal vector, and area of a face.
// fn face_centroid_normal_area(comptime T: type, nodes: ArrayList(*Node(T))) MissingField!struct {
//     area: T,
//     normal: Vec3(T),
//     centroid: Vec3(T),
// } {
//     if (nodes.items.len < 3) return MissingField.Nodes;
//     const center: Vec3(T) = try face_center(T, nodes);
//
//     // Initialize values with the values of the last sub-triangle
//     var area: T = triangle_area(
//         T,
//         center,
//         nodes.items[nodes.items.len - 1].vector,
//         nodes.items[0].vector,
//     );
//     // Compute normal vector from last sub-triangle
//     var normal: Vec3(T) = parallelogram_area_vector(
//         T,
//         center,
//         nodes.items[nodes.items.len - 1].vector,
//         nodes.items[0].vector,
//     );
//     normalize(T, &normal);
//     var centroid: Vec3(T) = triangle_centroid(
//         T,
//         center,
//         nodes.items[nodes.items.len - 1].vector,
//         nodes.items[0].vector,
//     );
//     centroid = scale(T, area, centroid);
//     // Sub-triangles are created using the face center as one of the vertices.
//     // The area is the sum of these areas, and the centroid is computed using
//     // these triangles.
//     for (0..nodes.items.len - 1) |node_i| {
//         // Compute area of the sub-triangle
//         const area_i: T = triangle_area(
//             T,
//             center,
//             nodes.items[node_i].vector,
//             nodes.items[node_i + 1].vector,
//         );
//         // Compute centroid of the sub-triangle
//         const centroid_i: Vec3(T) = triangle_centroid(
//             T,
//             center,
//             nodes.items[node_i].vector,
//             nodes.items[node_i + 1].vector,
//         );
//         // Add to the total area
//         area += area_i;
//         // Add contribution of sub-triangle to centroid
//         centroid = add(T, centroid, scale(T, area_i, centroid_i));
//     }
//     return .{
//         .area = area,
//         .normal = normal,
//         .centroid = scale(T, 1.0 / area, centroid),
//     };
// }

pub const MissingField = error{ Volume, Centroid, Faces };

pub fn Element(comptime T: type) type {
    return struct {
        const Self = @This();

        id: usize,
        faces: ArrayList(*Face(T)),
        volume: ?T,
        centroid: ?Vec3(T),

        pub fn init(id: usize, allocator: Allocator) !Self {
            return Self{
                .id = id,
                .faces = try ArrayList(*Face(T)).init(allocator),
                .volume = null,
                .centroid = null,
            };
        }

        pub fn deinit(self: Self) void {
            self.faces.deinit();
        }

        pub fn compute_volume(self: *Self) MissingField!void {
            if (self.size() == 0) return MissingField.Faces;
            self.volume = 0;
            self.centroid = Vec3(T){
                .x = 0,
                .y = 0,
                .z = 0,
            };
        }

        pub fn size(self: Self) usize {
            return self.faces.items.len;
        }

        pub fn print(self: Self) void {
            std.debug.print("Element {}: [", .{self.id});
            for (0..self.size() - 1) |node_i| {
                std.debug.print("{}, ", .{self.nodes.items[node_i].id});
            }
            std.debug.print("{}]", .{self.nodes.items[self.size() - 1].id});
        }
    };
}

// Code from previous implementations
// static Point
// compute_element_center_(const Element& e) {
//     Point result(0, 0, 0);
//     for (idx_t point_i = 0; point_i < e.point_ids().size(); point_i++) {
//         // Less efficient, more stable
//         result += e.get_point(point_i) / e.point_ids().size();
//     }
//     return result;
// }
//
// static FVM_INLINE fp_t
// compute_pyramid_volume_(const Point& p, const Face& f) {
//     return dot(f.centroid() - p, f.Sf()) / 3;
// }
// static Point
// compute_pyramid_center_(const Point& p, const Face& f) {
//     Point result(0, 0, 0);
//     for (idx_t point_i = 0; point_i < f.size(); point_i++) {
//         result += f[point_i] / (f.size() + 1);
//     }
//     return result + p / (f.size() + 1);
// }
//
// static FVM_INLINE Point
// compute_pyramid_centroid_(const Point& p, const Face& f) {
//     const Point center = compute_pyramid_center_(p, f);
//     return 0.75 * f.centroid() + 0.25 * center;
// }
//
// // Private method definitions
// void
// Element::compute_centroid_and_volume_() {
//     this->centroid_ = Point(0, 0, 0);
//     this->volume_ = 0;
//     fp_t tmp_vol;
//     Point tmp_centroid;
//
//     Point center = compute_element_center_(*this);
//     for (idx_t face_i = 0; face_i < this->size(); face_i++) {
//         tmp_vol = compute_pyramid_volume_(center, this->get(face_i));
//         this->centroid_ +=
//             tmp_vol * compute_pyramid_centroid_(center, this->get(face_i));
//         this->volume_ += tmp_vol;
//     }
//     this->centroid_ /= this->volume_;
// }

test "test_element_process_geometry" {
    const dtype = f64;
    std.debug.print("\n", .{});
    var node_0 = Node(dtype){
        .id = 0,
        .vector = Vec3(dtype){
            .x = -0.6169611,
            .y = 0.24421754,
            .z = -0.12454452,
        },
    };
    var node_1 = Node(dtype){
        .id = 1,
        .vector = Vec3(dtype){
            .x = 0.57071717,
            .y = 0.55995162,
            .z = -0.45481479,
        },
    };
    var node_2 = Node(dtype){
        .id = 2,
        .vector = Vec3(dtype){
            .x = -0.44707149,
            .y = 0.60374436,
            .z = 0.91627871,
        },
    };
    var node_3 = Node(dtype){
        .id = 3,
        .vector = Vec3(dtype){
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
    // From previous implementation.  Need to check validity
    const true_normal: Vec3(dtype) = Vec3(dtype){
        .x = -0.29666448931728756,
        .y = 0.4640374517083653,
        .z = 0.25251008269,
    };

    // TODO: Check validity with above
    const test_normal: Vec3(dtype) = scale(dtype, test_area, face.normal orelse unreachable);
    std.debug.print("true_normal:\n", .{});
    true_normal.print();
    std.debug.print("\n", .{});
    std.debug.print("test_normal:\n", .{});
    test_normal.print();
    std.debug.print("\n", .{});
    const true_centroid: Vec3(dtype) = Vec3(dtype){
        .x = -0.29666449086772506,
        .y = 0.46403745078985204,
        .z = 0.2525100875670504,
    };
    const test_centroid: Vec3(dtype) = face.centroid orelse unreachable;
    try testing.expect(true_area == test_area);
    // try testing.expect(true_normal.equals(test_normal));
    try testing.expect(true_centroid.equals(test_centroid));
}
