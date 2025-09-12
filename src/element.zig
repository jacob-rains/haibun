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
const dot = vector3.dot;
const cross = vector3.cross;
const norm = vector3.norm;
const normalize = vector3.normalize;

fn pyramid_volume(comptime T: type, apex: Vec3(T), base: Face(T)) !T {
    const val_1: T = dot(T, base.centroid.?, base.normal.?);
    const val_2: T = dot(T, apex, base.normal.?);
    return @abs(base.area.? * (val_1 - val_2) / 3);
    // return base.area.? * (val_1 - val_2) / 3;
}

fn pyramid_center(comptime T: type, apex: Vec3(T), base: Face(T)) !Vec3(T) {
    const size_f: T = @as(T, @floatFromInt(base.nodes.len));
    return apex.scale(1.0 / (size_f + 1.0))
        .add((try base.center()).scale(size_f / (size_f + 1.0)));
}

fn pyramid_centroid(comptime T: type, apex: Vec3(T), base: Face(T)) !Vec3(T) {
    return apex.scale(0.25).add(base.centroid.?.scale(0.75));
}

fn element_center(comptime T: type, faces: []*Face(T), allocator: Allocator) !Vec3(T) {
    var center: Vec3(T) = vector3.zero(T);
    var unique_nodes = try Set(usize).init(allocator);
    defer unique_nodes.deinit();
    // Loop over each face
    for (faces) |face_i| {
        // Loop over each node in the face
        for (face_i.nodes) |node_j| {
            // If the node hasn't been added, add it.
            if (!unique_nodes.contains(node_j.id)) {
                try unique_nodes.insert(node_j.id);
                center.add_eq(node_j.vector);
            }
        }
    }
    return center.scale(1.0 / @as(T, @floatFromInt(unique_nodes.size())));
}

fn element_centroid_volume(comptime T: type, faces: []*Face(T), allocator: Allocator) !struct {
    volume: T,
    centroid: Vec3(T),
} {
    const center: Vec3(T) = try element_center(T, faces, allocator);
    // Initialize values
    var centroid: Vec3(T) = vector3.zero(T);
    var volume: T = 0;
    // Loop over faces and compute volume and centroids of sub-pyramids
    for (faces) |face_i| {
        const tmp_vol = try pyramid_volume(T, center, face_i.*);
        const tmp_centroid = try pyramid_centroid(T, center, face_i.*);
        volume += tmp_vol;
        centroid.add_eq(tmp_centroid.scale(tmp_vol));
    }
    return .{
        .volume = volume,
        .centroid = centroid.scale(1.0 / volume),
    };
}

pub const MissingField = error{ Volume, Centroid, Faces };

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

        pub fn process_geometry(self: *Self, allocator: Allocator) !void {
            if (self.faces.len == 0) return MissingField.Faces;
            const centroid_volume = try element_centroid_volume(T, self.faces, allocator);
            self.centroid = centroid_volume.centroid;
            self.volume = centroid_volume.volume;
        }
    };
}

//   +----------------------+
//  /|                     /|
// +-+--------------------+ |
// | |                    | |
// | |                    | |
// | |                    | |
// | +--------------------+-+
// |/                     |/
// +----------------------+
// pub fn rectangular_prism_element(
//     comptime T: type,
//     center: Vec3(T),
//     height: T,
//     width: T,
//     length: T,
//     allocator: ?Allocator,
// ) Element(T) {
//     // TODO: Implement
// }

test "test_pyramid_volume" {
    const dtype = f64;
    std.debug.print("\n", .{});
    var n_0 = Node(dtype){
        .id = 0,
        .vector = Vec3(dtype){ .x = 1.0, .y = 6.4, .z = 0.0 },
    };
    var n_1 = Node(dtype){
        .id = 1,
        .vector = Vec3(dtype){ .x = 0.0, .y = 4.0, .z = 0.0 },
    };
    var n_2 = Node(dtype){
        .id = 2,
        .vector = Vec3(dtype){ .x = 0.4, .y = 0.0, .z = 0.0 },
    };
    var n_3 = Node(dtype){
        .id = 3,
        .vector = Vec3(dtype){ .x = 2.0, .y = 0.2, .z = 0.0 },
    };
    var n_4 = Node(dtype){
        .id = 4,
        .vector = Vec3(dtype){ .x = 2.4, .y = 4.0, .z = 0.0 },
    };

    var face_0_nodes = [_]*Node(dtype){ &n_0, &n_1, &n_2, &n_3, &n_4 };
    var base = Face(dtype){ .id = 0, .nodes = &face_0_nodes };
    try base.process_geometry();
    const apex = Vec3(dtype){ .x = 1, .y = 3, .z = 1 };

    const true_volume = 3.56;
    const test_volume = try pyramid_volume(dtype, apex, base);
    // std.debug.print("\ntrue_volume: {}, test_volume: {}\n", .{ true_volume, test_volume });

    try testing.expect(true_volume == test_volume);
}

test "test_pyramid_center" {
    const dtype = f64;
    std.debug.print("\n", .{});
    var n_0 = Node(dtype){
        .id = 0,
        .vector = Vec3(dtype){ .x = 1.0, .y = 6.4, .z = 0.0 },
    };
    var n_1 = Node(dtype){
        .id = 1,
        .vector = Vec3(dtype){ .x = 0.0, .y = 4.0, .z = 0.0 },
    };
    var n_2 = Node(dtype){
        .id = 2,
        .vector = Vec3(dtype){ .x = 0.4, .y = 0.0, .z = 0.0 },
    };
    var n_3 = Node(dtype){
        .id = 3,
        .vector = Vec3(dtype){ .x = 2.0, .y = 0.2, .z = 0.0 },
    };
    var n_4 = Node(dtype){
        .id = 4,
        .vector = Vec3(dtype){ .x = 2.4, .y = 4.0, .z = 0.0 },
    };

    var face_0_nodes = [_]*Node(dtype){ &n_0, &n_1, &n_2, &n_3, &n_4 };
    var base = Face(dtype){ .id = 0, .nodes = &face_0_nodes };
    try base.process_geometry();
    const apex = Vec3(dtype){ .x = 1, .y = 3, .z = 1 };

    const true_center = Vec3(dtype){
        .x = 1.1333333333333335,
        .y = 2.9333333333333336,
        .z = 0.16666666666666666,
    };
    const test_center = try pyramid_center(dtype, apex, base);

    try testing.expect(true_center.equals(test_center));
}

test "test_pyramid_centroid" {
    const dtype = f64;
    std.debug.print("\n", .{});
    var n_0 = Node(dtype){
        .id = 0,
        .vector = Vec3(dtype){ .x = 1.0, .y = 6.4, .z = 0.0 },
    };
    var n_1 = Node(dtype){
        .id = 1,
        .vector = Vec3(dtype){ .x = 0.0, .y = 4.0, .z = 0.0 },
    };
    var n_2 = Node(dtype){
        .id = 2,
        .vector = Vec3(dtype){ .x = 0.4, .y = 0.0, .z = 0.0 },
    };
    var n_3 = Node(dtype){
        .id = 3,
        .vector = Vec3(dtype){ .x = 2.0, .y = 0.2, .z = 0.0 },
    };
    var n_4 = Node(dtype){
        .id = 4,
        .vector = Vec3(dtype){ .x = 2.4, .y = 4.0, .z = 0.0 },
    };

    var face_0_nodes = [_]*Node(dtype){ &n_0, &n_1, &n_2, &n_3, &n_4 };
    var base = Face(dtype){ .id = 0, .nodes = &face_0_nodes };
    try base.process_geometry();
    const apex = Vec3(dtype){ .x = 1, .y = 3, .z = 1 };

    const true_centroid = Vec3(dtype){
        .x = 1.164232209737828,
        .y = 2.8979400749063675,
        .z = 0.041666666666666664,
    };
    const test_centroid = try pyramid_centroid(dtype, apex, base);

    try testing.expect(true_centroid.equals(test_centroid));
}

test "test_element_centroid" {
    const dtype = f64;
    std.debug.print("\n", .{});
    var n_0 = Node(dtype){
        .id = 0,
        .vector = Vec3(dtype){ .x = 1.0, .y = 6.4, .z = 0.0 },
    };
    var n_1 = Node(dtype){
        .id = 1,
        .vector = Vec3(dtype){ .x = 0.0, .y = 4.0, .z = 0.0 },
    };
    var n_2 = Node(dtype){
        .id = 2,
        .vector = Vec3(dtype){ .x = 0.4, .y = 0.0, .z = 0.0 },
    };
    var n_3 = Node(dtype){
        .id = 3,
        .vector = Vec3(dtype){ .x = 2.0, .y = 0.2, .z = 0.0 },
    };
    var n_4 = Node(dtype){
        .id = 4,
        .vector = Vec3(dtype){ .x = 2.4, .y = 4.0, .z = 0.0 },
    };
    var n_5 = Node(dtype){
        .id = 5,
        .vector = Vec3(dtype){ .x = 1.0, .y = 3.0, .z = 1.0 },
    };

    // tmp_vol_0: 5.933333333333333e-1,
    // tmp_centroid_0: [1.1697877652933835e0, 2.8951622971285897e0, 6.944444444444444e-3]
    // Face 0: volume = 0.5933333333333333, centroid = <1.1697877652933835, 2.8951622971285897, 0.006944444444444444>
    var face_0_nodes = [_]*Node(dtype){ &n_0, &n_1, &n_2, &n_3, &n_4 };
    var f_0 = Face(dtype){ .id = 0, .nodes = &face_0_nodes };

    // tmp_vol_1: 5.366666666666666e-1,
    // tmp_centroid_1: [6.958333333333332e-1, 4.370833333333334e0, 3.229166666666667e-1]
    // Face 1: volume = 0.009399264362137597, centroid = <0.7303111149664817, 4.724153917178263, 0.18938910827359828>
    var face_1_nodes = [_]*Node(dtype){ &n_0, &n_1, &n_5 };
    var f_1 = Face(dtype){ .id = 1, .nodes = &face_1_nodes };

    // tmp_vol_2: 5.844444444444447e-1,
    // tmp_centroid_2: [5.083333333333333e-1, 2.370833333333333e0, 3.229166666666667e-1]
    // Face 2: volume = 0.006842783636339768, centroid = <0.6740668163949826, 4.103958746019666, 0.19170849602885842>
    var face_2_nodes = [_]*Node(dtype){ &n_1, &n_2, &n_5 };
    var f_2 = Face(dtype){ .id = 2, .nodes = &face_2_nodes };

    // tmp_vol_3: 6.27777777777778e-1,
    // tmp_centroid_3: [1.1333333333333333e0, 1.1833333333333331e0, 3.2291666666666663e-1]
    // Face 3: volume = 0.12002860237611206, centroid = <1.7633142057044795, 6.3381431951338305, 0.3068135841449942>
    var face_3_nodes = [_]*Node(dtype){ &n_2, &n_3, &n_5 };
    var f_3 = Face(dtype){ .id = 3, .nodes = &face_3_nodes };

    // tmp_vol_4: 5.944444444444444e-1,
    // tmp_centroid_4: [1.7583333333333333e0, 2.433333333333333e0, 3.229166666666667e-1]
    // Face 4: volume = 0.24181229092129888, centroid = <3.256340651306858, 10.121463896729388, 0.4173028177041355>
    var face_4_nodes = [_]*Node(dtype){ &n_3, &n_4, &n_5 };
    var f_4 = Face(dtype){ .id = 4, .nodes = &face_4_nodes };

    // tmp_vol_5: 6.233333333333327e-1,
    // tmp_centroid_5: [1.4458333333333329e0, 4.370833333333334e0, 3.2291666666666663e-1]
    // Face 5: volume = 0.12224746780204358, centroid = <1.9981749281596515, 8.601424153238117, 0.3088266676967465>
    var face_5_nodes = [_]*Node(dtype){ &n_4, &n_0, &n_5 };
    var f_5 = Face(dtype){ .id = 5, .nodes = &face_5_nodes };

    try f_0.process_geometry();
    try f_1.process_geometry();
    try f_2.process_geometry();
    try f_3.process_geometry();
    try f_4.process_geometry();
    try f_5.process_geometry();

    var element_0_faces = [_]*Face(dtype){ &f_0, &f_1, &f_2, &f_3, &f_4, &f_5 };
    var e_0 = Element(dtype){ .id = 0, .faces = &element_0_faces };

    // std.debug.print("Processing e_0...\n", .{});
    try e_0.process_geometry(testing.allocator);

    const true_centroid = Vec3(dtype){
        .x = 1.164232209737828,
        .y = 2.8979400749063675,
        .z = 0.041666666666666664,
    };
    const true_volume: dtype = 3.56;

    const test_centroid = e_0.centroid.?;
    const test_volume = e_0.volume.?;

    const true_center = Vec3(dtype){
        .x = 1.1333333333333335,
        .y = 2.9333333333333336,
        .z = 0.16666666666666666,
    };
    const test_center: Vec3(dtype) = try element_center(dtype, &element_0_faces, testing.allocator);

    std.debug.print("\ntrue_volume:\n{}\n", .{true_volume});
    std.debug.print("test_volume:\n{}\n", .{test_volume});

    std.debug.print("\ntrue_center:\n", .{});
    true_center.print();
    std.debug.print("\ntest_center:\n", .{});
    test_center.print();
    std.debug.print("\n", .{});

    std.debug.print("\ntrue_centroid:\n", .{});
    true_centroid.print();
    std.debug.print("\ntest_centroid:\n", .{});
    test_centroid.print();

    try testing.expectApproxEqRel(true_volume, test_volume, 1e-10);
    try testing.expect(true_centroid.equals(test_centroid));
}

test "test_element_process_geometry" {
    const dtype = f64;
    std.debug.print("\n", .{});

    // Define nodes
    var n_0 = Node(dtype){ // (0 1 1)
        .id = 0,
        .vector = Vec3(dtype){ .x = 0, .y = 1, .z = 1 },
    };
    var n_1 = Node(dtype){ // (0.5 3 1)
        .id = 1,
        .vector = Vec3(dtype){ .x = 0.5, .y = 3, .z = 1 },
    };
    var n_2 = Node(dtype){ // (2.5 4 1)
        .id = 2,
        .vector = Vec3(dtype){ .x = 2.5, .y = 4, .z = 1 },
    };
    var n_3 = Node(dtype){ // (3.5 1.5 1)
        .id = 3,
        .vector = Vec3(dtype){ .x = 3.5, .y = 1.5, .z = 1 },
    };
    var n_4 = Node(dtype){ // (2 0 1)
        .id = 4,
        .vector = Vec3(dtype){ .x = 2, .y = 0, .z = 1 },
    };
    var n_5 = Node(dtype){ // (6.75 5 1)
        .id = 5,
        .vector = Vec3(dtype){ .x = 6.75, .y = 5, .z = 1 },
    };
    var n_6 = Node(dtype){ // (0 1 0)
        .id = 6,
        .vector = Vec3(dtype){ .x = 0, .y = 1, .z = 0 },
    };
    var n_7 = Node(dtype){ // (0.5 3 0)
        .id = 7,
        .vector = Vec3(dtype){ .x = 0.5, .y = 3, .z = 0 },
    };
    var n_8 = Node(dtype){ // (2.5 4 0)
        .id = 8,
        .vector = Vec3(dtype){ .x = 2.5, .y = 4, .z = 0 },
    };
    var n_9 = Node(dtype){ // (3.5 1.5 0)
        .id = 9,
        .vector = Vec3(dtype){ .x = 3.5, .y = 1.5, .z = 0 },
    };
    var n_10 = Node(dtype){ // (2 0 0)
        .id = 10,
        .vector = Vec3(dtype){ .x = 2, .y = 0, .z = 0 },
    };
    var n_11 = Node(dtype){ // (6.75 5 0)
        .id = 11,
        .vector = Vec3(dtype){ .x = 6.75, .y = 5, .z = 0 },
    };

    // Define faces
    // One way to do it
    // 4(2 3 9 8)
    var f_0 = try Face(dtype).init(0, 4, testing.allocator);
    defer f_0.deinit();
    f_0.nodes[0] = &n_2;
    f_0.nodes[1] = &n_3;
    f_0.nodes[2] = &n_9;
    f_0.nodes[3] = &n_8;

    // Another way to do it
    // 5(0 4 3 2 1)
    var face_1_nodes = [_]*Node(dtype){ &n_0, &n_4, &n_3, &n_2, &n_1 };
    var f_1 = Face(dtype){ .id = 1, .nodes = &face_1_nodes };

    // 3(2 3 5)
    var face_2_nodes = [_]*Node(dtype){ &n_2, &n_3, &n_5 };
    var f_2 = Face(dtype){ .id = 2, .nodes = &face_2_nodes };

    // 4(0 1 7 6)
    var face_3_nodes = [_]*Node(dtype){ &n_0, &n_1, &n_7, &n_6 };
    var f_3 = Face(dtype){ .id = 3, .nodes = &face_3_nodes };

    // 4(1 2 8 7)
    var face_4_nodes = [_]*Node(dtype){ &n_1, &n_2, &n_8, &n_7 };
    var f_4 = Face(dtype){ .id = 4, .nodes = &face_4_nodes };

    // 4(3 4 10 9)
    var face_5_nodes = [_]*Node(dtype){ &n_3, &n_4, &n_10, &n_9 };
    var f_5 = Face(dtype){ .id = 5, .nodes = &face_5_nodes };

    // 4(4 0 6 10)
    var face_6_nodes = [_]*Node(dtype){ &n_4, &n_0, &n_6, &n_10 };
    var f_6 = Face(dtype){ .id = 6, .nodes = &face_6_nodes };

    // 4(5 3 9 11)
    var face_7_nodes = [_]*Node(dtype){ &n_5, &n_3, &n_9, &n_11 };
    var f_7 = Face(dtype){ .id = 7, .nodes = &face_7_nodes };

    // 4(2 5 11 8)
    var face_8_nodes = [_]*Node(dtype){ &n_2, &n_5, &n_11, &n_8 };
    var f_8 = Face(dtype){ .id = 8, .nodes = &face_8_nodes };

    // 5(6 7 8 9 10)
    var face_9_nodes = [_]*Node(dtype){ &n_6, &n_7, &n_8, &n_9, &n_10 };
    var f_9 = Face(dtype){ .id = 9, .nodes = &face_9_nodes };

    // 3(11 9 8)
    var face_10_nodes = [_]*Node(dtype){ &n_11, &n_9, &n_8 };
    var f_10 = Face(dtype){ .id = 10, .nodes = &face_10_nodes };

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
    // One way to do it
    var element_0_faces = [_]*Face(dtype){ &f_0, &f_1, &f_3, &f_4, &f_5, &f_6, &f_9 };
    var e_0 = Element(dtype){ .id = 0, .faces = &element_0_faces };

    // Another way to do it
    var e_1 = try Element(dtype).init(1, 4, testing.allocator);
    defer e_1.deinit();
    e_1.faces[0] = &f_2;
    e_1.faces[1] = &f_7;
    e_1.faces[2] = &f_8;
    e_1.faces[3] = &f_10;

    // Process element geometry
    try e_0.process_geometry(testing.allocator);
    try e_1.process_geometry(testing.allocator);

    // std.debug.print("f_1.centroid: \n", .{});
    // f_1.centroid.?.print();
    // std.debug.print("\ne_0.centroid: \n", .{});
    // e_0.centroid.?.print();
    // std.debug.print("\ne_1.centroid: \n", .{});
    // e_1.centroid.?.print();
    std.debug.print("\n", .{});
}
