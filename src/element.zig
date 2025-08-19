const std = @import("std");
const ArrayList = std.ArrayList;
const Allocator = std.mem.Allocator;
const testing = std.testing;
const vector3 = @import("vector3.zig");
const node = @import("node.zig");
const face = @import("face.zig");
const set = @import("set.zig");

const Vec3 = vector3.Vector3;
const Node = node.Node;
const Face = face.Face;
const Set = set.Set;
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
    const val_1: T = dot(T, base.centroid.?, base.normal.?);
    const val_2: T = dot(T, apex, base.normal.?);
    return base.area.? * (val_1 - val_2) / 3;
}

fn pyramid_center(comptime T: type, apex: Vec3(T), base: Face(T)) !Vec3(T) {
    const size_f: T = @as(T, @floatFromInt(base.size));
    return add(
        T,
        scale(T, 1.0 / (size_f + 1.0), apex),
        scale(T, size_f / (size_f + 1.0), try base.center()),
    );
}

fn pyramid_centroid(comptime T: type, apex: Vec3(T), base: Face(T)) !Vec3(T) {
    const center: Vec3(T) = try pyramid_center(T, apex, base);
    return add(
        T,
        scale(T, 0.75, base.centroid.?),
        scale(T, 0.25, center),
    );
}

fn element_center(comptime T: type, faces: ArrayList(*Face(T))) !Vec3(T) {
    var center: Vec3(T) = vector3.zero(T);
    var unique_nodes = try Set(usize).init(faces.allocator);
    defer unique_nodes.deinit();
    // Loop over each face
    for (0..faces.items.len) |i_face| {
        const face_i: *Face(T) = faces.items[i_face];
        // Loop over each node in the face
        for (0..face_i.size) |i_node| {
            const node_i: *Node(T) = face_i.get(i_node);
            // If the node hasn't been added, add it.
            if (!unique_nodes.contains(node_i.id)) {
                try unique_nodes.insert(node_i.id);
                center = add(T, center, node_i.vector);
            }
        }
    }
    return scale(T, 1.0 / @as(T, @floatFromInt(unique_nodes.size())), center);
}

fn element_centroid_volume(comptime T: type, faces: ArrayList(*Face(T))) !struct {
    volume: T,
    centroid: Vec3(T),
} {
    const center: Vec3(T) = try element_center(T, faces);
    // Initialize values
    var centroid: Vec3(T) = vector3.zero(T);
    var volume: T = 0;
    // Loop over faces and compute volume and centroids of sub-pyramids
    for (0..faces.items.len) |i_face| {
        const tmp_vol = try pyramid_volume(T, center, faces.items[i_face].*);
        const tmp_centroid = try pyramid_centroid(T, center, faces.items[i_face].*);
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
                .faces = ArrayList(*Face(T)).init(allocator),
                .volume = null,
                .centroid = null,
            };
        }

        pub fn deinit(self: Self) void {
            self.faces.deinit();
        }

        pub fn append(self: *Self, new_face: *Face(T)) !void {
            try self.faces.append(new_face);
        }

        pub fn get(self: Self, face_id: usize) *Face(T) {
            return self.faces.items[face_id];
        }

        pub fn print(self: Self) void {
            std.debug.print("Element {}: [", .{self.id});
            for (0..self.size() - 1) |i_node| {
                std.debug.print("{}, ", .{self.get(i_node).id});
            }
            std.debug.print("{}]", .{self.get(self.size() - 1).id});
        }

        pub fn process_geometry(self: *Self) !void {
            if (self.size() == 0) return MissingField.Faces;
            const centroid_volume = try element_centroid_volume(T, self.faces);
            self.centroid = centroid_volume.centroid;
            self.volume = centroid_volume.volume;
        }

        pub fn size(self: Self) usize {
            return self.faces.items.len;
        }
    };
}

test "test_element_process_geometry" {
    const dtype = f64;
    std.debug.print("\n", .{});

    // Define nodes
    var n_0 = Node(dtype){
        .id = 0,
        .vector = Vec3(dtype){ .x = 0, .y = 1, .z = 1 },
    };
    var n_1 = Node(dtype){
        .id = 1,
        .vector = Vec3(dtype){ .x = 0.5, .y = 3, .z = 1 },
    };
    var n_2 = Node(dtype){
        .id = 2,
        .vector = Vec3(dtype){ .x = 2.5, .y = 4, .z = 1 },
    };
    var n_3 = Node(dtype){
        .id = 3,
        .vector = Vec3(dtype){ .x = 3.5, .y = 1.5, .z = 1 },
    };
    var n_4 = Node(dtype){
        .id = 4,
        .vector = Vec3(dtype){ .x = 2, .y = 0, .z = 1 },
    };
    var n_5 = Node(dtype){
        .id = 5,
        .vector = Vec3(dtype){ .x = 6.75, .y = 5, .z = 1 },
    };
    var n_6 = Node(dtype){
        .id = 6,
        .vector = Vec3(dtype){ .x = 0, .y = 1, .z = 0 },
    };
    var n_7 = Node(dtype){
        .id = 7,
        .vector = Vec3(dtype){ .x = 0.5, .y = 3, .z = 0 },
    };
    var n_8 = Node(dtype){
        .id = 8,
        .vector = Vec3(dtype){ .x = 2.5, .y = 4, .z = 0 },
    };
    var n_9 = Node(dtype){
        .id = 9,
        .vector = Vec3(dtype){ .x = 3.5, .y = 1.5, .z = 0 },
    };
    var n_10 = Node(dtype){
        .id = 10,
        .vector = Vec3(dtype){ .x = 2, .y = 0, .z = 0 },
    };
    var n_11 = Node(dtype){
        .id = 11,
        .vector = Vec3(dtype){ .x = 6.75, .y = 5, .z = 0 },
    };

    // Define faces
    var f_0 = try Face(dtype).init(0, 4, testing.allocator);
    defer f_0.deinit();
    f_0.nodes[0] = &n_2;
    f_0.nodes[1] = &n_3;
    f_0.nodes[2] = &n_9;
    f_0.nodes[3] = &n_8;

    var face_1_nodes = [_]*Node(dtype){ &n_0, &n_4, &n_3, &n_2, &n_1 };
    var f_1 = Face(dtype){
        .id = 1,
        .nodes = &face_1_nodes,
        .size = face_1_nodes.len,
    };

    var face_2_nodes = [_]*Node(dtype){ &n_2, &n_3, &n_5 };
    var f_2 = Face(dtype){
        .id = 2,
        .nodes = &face_2_nodes,
        .size = face_2_nodes.len,
    };

    var face_3_nodes = [_]*Node(dtype){ &n_0, &n_1, &n_7, &n_6 };
    var f_3 = Face(dtype){
        .id = 3,
        .nodes = &face_3_nodes,
        .size = face_3_nodes.len,
    };

    var face_4_nodes = [_]*Node(dtype){ &n_1, &n_2, &n_8, &n_7 };
    var f_4 = Face(dtype){
        .id = 4,
        .nodes = &face_4_nodes,
        .size = face_4_nodes.len,
    };

    var face_5_nodes = [_]*Node(dtype){ &n_3, &n_4, &n_10, &n_9 };
    var f_5 = Face(dtype){
        .id = 5,
        .nodes = &face_5_nodes,
        .size = face_5_nodes.len,
    };

    var face_6_nodes = [_]*Node(dtype){ &n_4, &n_0, &n_6, &n_10 };
    var f_6 = Face(dtype){
        .id = 6,
        .nodes = &face_6_nodes,
        .size = face_6_nodes.len,
    };

    var face_7_nodes = [_]*Node(dtype){ &n_5, &n_3, &n_9, &n_11 };
    var f_7 = Face(dtype){
        .id = 7,
        .nodes = &face_7_nodes,
        .size = face_7_nodes.len,
    };

    var face_8_nodes = [_]*Node(dtype){ &n_2, &n_5, &n_11, &n_8 };
    var f_8 = Face(dtype){
        .id = 8,
        .nodes = &face_8_nodes,
        .size = face_8_nodes.len,
    };

    var face_9_nodes = [_]*Node(dtype){ &n_6, &n_7, &n_8, &n_9, &n_10 };
    var f_9 = Face(dtype){
        .id = 9,
        .nodes = &face_9_nodes,
        .size = face_9_nodes.len,
    };

    var face_10_nodes = [_]*Node(dtype){ &n_11, &n_9, &n_8 };
    var f_10 = Face(dtype){
        .id = 10,
        .nodes = &face_10_nodes,
        .size = face_10_nodes.len,
    };

    // Process face geometry
    try f_0.process_geometry();
    try f_1.process_geometry();
    try f_2.process_geometry();
    try f_3.process_geometry();
    try f_4.process_geometry();
    try f_5.process_geometry();
    try f_6.process_geometry();
    try f_7.process_geometry();
    try f_8.process_geometry();
    try f_9.process_geometry();
    try f_10.process_geometry();

    // Define elements
    var e_0 = try Element(dtype).init(0, testing.allocator);
    defer e_0.deinit();
    try e_0.append(&f_0);
    try e_0.append(&f_1);
    try e_0.append(&f_3);
    try e_0.append(&f_4);
    try e_0.append(&f_5);
    try e_0.append(&f_6);
    try e_0.append(&f_9);

    var e_1 = try Element(dtype).init(1, testing.allocator);
    defer e_1.deinit();
    try e_1.append(&f_2);
    try e_1.append(&f_7);
    try e_1.append(&f_8);
    try e_1.append(&f_10);

    // Process element geometry
    try e_0.process_geometry();
    try e_1.process_geometry();

    std.debug.print("e_0.centroid: \n", .{});
    e_0.centroid.?.print();
    std.debug.print("\ne_1.centroid: \n", .{});
    e_1.centroid.?.print();
    std.debug.print("\n", .{});
}
