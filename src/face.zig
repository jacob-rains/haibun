const std = @import("std");
const Allocator = std.mem.Allocator;
const testing = std.testing;
const test_allocator = testing.allocator;
const vector3 = @import("vector3.zig");
const node = @import("node.zig");

const Vec3 = vector3.Vector3;
const Node = node.Node;
const add = vector3.add;
const sub = vector3.sub;
const mul = vector3.mul;
const div = vector3.div;
const scale = vector3.scale;
const cross = vector3.cross;
const norm = vector3.norm;
const normalize = vector3.normalize;

pub const MissingField = error{ Area, Normal, Centroid, Nodes };

/// Computes the square area of a parallelogram defined by v_1, v_2, and v_3
fn parallelogram_area_vector(comptime T: type, v_1: Vec3(T), v_2: Vec3(T), v_3: Vec3(T)) Vec3(T) {
    // return (v_2 - v_1) x (v_3 - v_1)
    return cross(T, v_2.sub(v_1), v_3.sub(v_1));
}

/// Computes the area of a triangle defined by v_1, v_2, v_3
fn triangle_area(comptime T: type, v_1: Vec3(T), v_2: Vec3(T), v_3: Vec3(T)) T {
    // return 0.5*||(v_2 - v_1) x (v_3 - v_1)||
    return 0.5 * norm(T, parallelogram_area_vector(T, v_1, v_2, v_3));
}

/// Computes the centroid of a triangle defined by v_1, v_2, v_3
fn triangle_centroid(comptime T: type, v_1: Vec3(T), v_2: Vec3(T), v_3: Vec3(T)) Vec3(T) {
    // return (v_1 + v_2 + v_3) / 3
    return (v_1.add(v_2).add(v_3)).scale(1.0 / 3.0);
}

/// Computes the center of a generic face
fn face_center(comptime T: type, nodes: []*Node(T)) MissingField!Vec3(T) {
    if (nodes.len < 3) return MissingField.Nodes;
    var center: Vec3(T) = vector3.zero(T);
    // This is simply the average of all the nodes comprising the face
    for (nodes) |node_i| {
        center.add_eq(node_i.vector.scale(1.0 / @as(T, @floatFromInt(nodes.len))));
    }
    return center;
}

/// Computes the center, centroid, normal vector, and area of a face.
fn face_centroid_normal_area(comptime T: type, nodes: []*Node(T)) MissingField!struct {
    area: T,
    normal: Vec3(T),
    centroid: Vec3(T),
} {
    if (nodes.len < 3) return MissingField.Nodes;
    // If the face is a triangle, skip the loop.
    if (nodes.len == 3) {
        const area: T = triangle_area(
            T,
            nodes[0].vector,
            nodes[1].vector,
            nodes[2].vector,
        );
        // Compute normal vector from last sub-triangle
        var normal: Vec3(T) = parallelogram_area_vector(
            T,
            nodes[0].vector,
            nodes[1].vector,
            nodes[2].vector,
        );
        normalize(T, &normal);
        const centroid: Vec3(T) = triangle_centroid(
            T,
            nodes[0].vector,
            nodes[1].vector,
            nodes[2].vector,
        );
        return .{
            .area = area,
            .normal = normal,
            .centroid = centroid,
        };
    }

    const center: Vec3(T) = try face_center(T, nodes);

    // Initialize values with the values of the last sub-triangle
    var area: T = triangle_area(
        T,
        center,
        nodes[nodes.len - 1].vector,
        nodes[0].vector,
    );
    // Compute normal vector from last sub-triangle
    var normal: Vec3(T) = parallelogram_area_vector(
        T,
        center,
        nodes[nodes.len - 1].vector,
        nodes[0].vector,
    );
    normalize(T, &normal);

    var centroid: Vec3(T) = triangle_centroid(
        T,
        center,
        nodes[nodes.len - 1].vector,
        nodes[0].vector,
    );
    centroid.scale_eq(area);
    // Sub-triangles are created using the face center as one of the vertices.
    // The area is the sum of these areas, and the centroid is computed using
    // these triangles.
    for (0..nodes.len - 1) |i_node| {
        // Compute area of the sub-triangle
        const area_i: T = triangle_area(
            T,
            center,
            nodes[i_node].vector,
            nodes[i_node + 1].vector,
        );
        // Compute centroid of the sub-triangle
        const centroid_i: Vec3(T) = triangle_centroid(
            T,
            center,
            nodes[i_node].vector,
            nodes[i_node + 1].vector,
        );
        // Add to the total area
        area += area_i;
        // Add contribution of sub-triangle to centroid
        centroid.add_eq(centroid_i.scale(area_i));
    }
    return .{
        .area = area,
        .normal = normal,
        .centroid = centroid.scale(1.0 / area),
    };
}

pub fn Face(comptime T: type) type {
    return struct {
        const Self = @This();

        id: usize,
        nodes: []*Node(T),
        allocator: ?Allocator = null,
        area: ?T = null,
        normal: ?Vec3(T) = null,
        centroid: ?Vec3(T) = null,

        /// Allocate self
        pub fn init(id: usize, size: usize, allocator: Allocator) !Self {
            return Self{
                .id = id,
                .nodes = try allocator.alloc(*Node(T), size),
                .allocator = allocator,
            };
        }

        /// Deallocate self
        pub fn deinit(self: Self) void {
            self.allocator.?.free(self.nodes);
        }

        /// Append node to self
        // pub fn append(self: *Self, new_node: *Node(T)) !void {
        //     try self.nodes.append(new_node);
        // }

        /// Compute the center of self
        pub fn center(self: Self) MissingField!Vec3(T) {
            return try face_center(T, self.nodes);
        }

        /// Returns if IDs and nodes match.
        /// TODO: Implement cyclic invariance
        pub fn equals(self: Self, other: Face(T)) bool {
            return (self.id == other.id) and std.mem.eql(
                *Node(T),
                self.nodes,
                other.nodes,
            );
        }

        /// Get node from index
        pub fn get(self: Self, node_id: usize) *Node(T) {
            return self.nodes[node_id];
        }

        /// Print string representation of self to debug
        pub fn print(self: Self) void {
            std.debug.print("Face {}: [", .{self.id});
            for (0..self.nodes.len - 1) |i_node| {
                std.debug.print("{}, ", .{self.get(i_node).id});
            }
            std.debug.print("{}]", .{self.get(self.nodes.len - 1).id});
        }

        /// Compute face area, normal, and centroid and assign values
        pub fn process_geometry(self: *Self) MissingField!void {
            if (self.nodes.len < 3) return MissingField.Nodes;
            const centroid_normal_area = try face_centroid_normal_area(T, self.nodes);
            self.area = centroid_normal_area.area;
            self.normal = centroid_normal_area.normal;
            self.centroid = centroid_normal_area.centroid;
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
