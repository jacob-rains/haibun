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
const dot = vector3.dot;
const cross = vector3.cross;
const norm = vector3.norm;
const normalize = vector3.normalize;

fn pyramid_volume(comptime T: type, apex: Vec3(T), base: Face(T)) !T {
    const centroid: Vec3(T) = base.centroid orelse return face.MissingField.Centroid;
    const normal: Vec3(T) = base.normal orelse return face.MissingField.Normal;
    const area: T = base.area orelse return face.MissingField.Area;
    const val_1: T = dot(T, centroid, normal);
    const val_2: T = dot(T, apex, normal);
    return area * (val_1 - val_2) / 3;
}

fn pyramid_center(comptime T: type, apex: Vec3(T), base: Face(T)) !Vec3(T) {
    const size_f: T = @as(T, @floatFromInt(base.size()));
    return add(
        T,
        scale(T, 1.0 / (size_f + 1.0), apex),
        scale(T, size_f / (size_f + 1.0), try base.center()),
    );
}

fn pyramid_centroid(comptime T: type, apex: Vec3(T), base: Face(T)) !Vec3(T) {
    const center: Vec3(T) = pyramid_center(T, apex, base);
    const centroid: Vec3(T) = base.centroid orelse return face.MissingField.Centroid;
    return add(
        T,
        scale(T, 0.75, centroid),
        scale(T, 0.25, center),
    );
}

/// TODO: Actually implement this
fn element_center(comptime T: type, faces: ArrayList(*Face(T))) !Vec3(T) {
    return faces[0].nodes[0].vector;
}

fn element_centroid_volume(comptime T: type, faces: ArrayList(*Face(T))) !struct {
    volume: T,
    centroid: Vec3(T),
} {
    const center: Vec3(T) = element_center(T, faces);
    // Initialize values
    var centroid: Vec3(T) = vector3.zero(T);
    var volume: T = 0;
    // Loop over faces and compute volume and centroids of sub-pyramids
    for (faces) |face_i| {
        const tmp_vol = try pyramid_volume(T, center, face_i);
        const tmp_centroid = try pyramid_centroid(T, center, face_i);
        volume += tmp_vol;
        centroid = add(
            T,
            centroid,
            scale(T, tmp_vol, tmp_centroid),
        );
    }
    return .{
        .volume = volume,
        .centroid = scale(T, 1.0 / volume, centroid),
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

test "test_element_process_geometry" {
    // const dtype = f64;
    std.debug.print("\n", .{});
}
