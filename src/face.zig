const std = @import("std");
const Allocator = std.mem.Allocator;
const testing = std.testing;
const test_allocator = testing.allocator;
const vector3 = @import("vector3.zig");
const node = @import("node.zig");

const Vec3 = vector3.Vector3;
const add = vector3.add;
const sub = vector3.sub;
const mul = vector3.mul;
const div = vector3.div;
const scale = vector3.scale;
const cross = vector3.cross;
const norm = vector3.norm;
const normalize = vector3.normalize;

pub fn Face(comptime T: type) type {
    return struct {
        const Self = @This();

        id: usize,
        nodes: []usize,
        allocator: ?Allocator = null,

        /// Allocate self
        pub fn init(id: usize, size: usize, allocator: Allocator) !Self {
            return Self{
                .id = id,
                .nodes = try allocator.alloc(usize, size),
                .allocator = allocator,
            };
        }

        /// Deallocate self
        pub fn deinit(self: Self) void {
            self.allocator.?.free(self.nodes);
        }

        /// Get node from index
        pub fn get(self: Self, node_id: usize) usize {
            return self.nodes[node_id];
        }

        /// Print string representation of self to debug
        pub fn print(self: Self) void {
            std.debug.print("Face {}: [", .{self.id});
            for (0..self.nodes.len - 1) |i_node| {
                std.debug.print("{}, ", .{self.get(i_node)});
            }
            std.debug.print("{}]", .{self.get(self.nodes.len - 1)});
        }
    };
}

test "test_face_print" {
    const dtype = f64;
    var node_0 = Node(dtype){
        .id = 0,
        .vector = Vec3(dtype){
            .x = -0.6169610992422154,
            .y = 0.2442175420796637,
            .z = -0.1245445219857710,
        },
    };
    var node_1 = Node(dtype){
        .id = 1,
        .vector = Vec3(dtype){
            .x = 0.5707171674275384,
            .y = 0.5599516162376070,
            .z = -0.4548147894347168,
        },
    };
    var node_2 = Node(dtype){
        .id = 2,
        .vector = Vec3(dtype){
            .x = -0.4470714897138066,
            .y = 0.6037443550700385,
            .z = 0.9162787073674103,
        },
    };
    var node_3 = Node(dtype){
        .id = 3,
        .vector = Vec3(dtype){
            .x = -0.8843654600842666,
            .y = 0.5019902510469174,
            .z = 1.0880574634009494,
        },
    };
    // Initialize the face
    var face: Face(dtype) = try Face(dtype).init(0, 4, test_allocator);
    defer face.deinit();
    // Add nodes to the face
    face.nodes[0] = &node_0;
    face.nodes[1] = &node_1;
    face.nodes[2] = &node_2;
    face.nodes[3] = &node_3;
    std.debug.print("\nface:\n", .{});
    face.print();
    std.debug.print("\n", .{});
}

test "test_face_process_geometry" {
    const dtype = f64;
    std.debug.print("\n", .{});
    var node_0 = Node(dtype){
        .id = 0,
        .vector = Vec3(dtype){
            .x = -0.6169610992422154,
            .y = 0.2442175420796637,
            .z = -0.1245445219857710,
        },
    };
    var node_1 = Node(dtype){
        .id = 1,
        .vector = Vec3(dtype){
            .x = 0.5707171674275384,
            .y = 0.5599516162376070,
            .z = -0.4548147894347168,
        },
    };
    var node_2 = Node(dtype){
        .id = 2,
        .vector = Vec3(dtype){
            .x = -0.4470714897138066,
            .y = 0.6037443550700385,
            .z = 0.9162787073674103,
        },
    };
    var node_3 = Node(dtype){
        .id = 3,
        .vector = Vec3(dtype){
            .x = -0.8843654600842666,
            .y = 0.5019902510469174,
            .z = 1.0880574634009494,
        },
    };
    // Initialize the face
    var face: Face(dtype) = try Face(dtype).init(0, 4, test_allocator);
    defer face.deinit();
    // Add nodes to the face
    face.nodes[0] = &node_0;
    face.nodes[1] = &node_1;
    face.nodes[2] = &node_2;
    face.nodes[3] = &node_3;
    // Compute area, normal vector, and centroid
    try face.process_geometry();

    const test_area: dtype = face.area.?;
    const true_area: dtype = 0.9744291238209712;

    const test_normal: Vec3(dtype) = face.normal.?;
    const true_normal: Vec3(dtype) = Vec3(dtype){
        .x = 0.3155855383288899,
        .y = -0.9116115890309876,
        .z = 0.2633820015529965,
    };

    const test_center: Vec3(dtype) = try face.center();
    const true_center: Vec3(dtype) = Vec3(dtype){
        .x = -0.34442022040318754,
        .y = 0.4774759411085567,
        .z = 0.3562442148369680,
    };

    const test_centroid: Vec3(dtype) = face.centroid.?;
    const true_centroid: Vec3(dtype) = Vec3(dtype){
        .x = -0.2966644916745366,
        .y = 0.46403744927096613,
        .z = 0.2525100868545437,
    };

    try testing.expect(face.equals(face));
    try testing.expectApproxEqRel(true_area, test_area, 1e-10);
    try testing.expect(true_normal.isclose(test_normal, 1e-10));
    try testing.expect(true_center.isclose(test_center, 1e-10));
    try testing.expect(true_centroid.isclose(test_centroid, 1e-10));
}
