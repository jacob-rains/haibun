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

        pub fn process_geometry(self: *Self) MissingField!void {
            if (self.size() == 0) return MissingField.Faces;
            const centroid_volume = element_centroid_volume(T, self.faces);
            self.centroid = centroid_volume.centroid;
            self.volume = centroid_volume.volume;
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
