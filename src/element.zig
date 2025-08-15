const std = @import("std");
const ArrayList = std.ArrayList;
const Allocator = std.mem.Allocator;
const testing = std.testing;
const vector3 = @import("vector3.zig");
const node = @import("node.zig");
const face = @import("face.zig");

const Vector3 = vector3.Vector3;
const Node = node.Node;
const Face = face.Face;

pub const MissingField = error{ Volume, Centroid, Faces };

pub fn Element(comptime T: type) type {
    return struct {
        const Self = @This();

        id: usize,
        faces: ArrayList(*Face(T)),
        volume: ?T,
        centroid: ?Vector3(T),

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
            self.centroid = Vector3(T){
                .x = 0,
                .y = 0,
                .z = 0,
            };
        }

        pub fn size(self: Self) usize {
            return self.faces.items.len;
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
//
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
