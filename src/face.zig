const std = @import("std");
const ArrayList = std.ArrayList;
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
    return cross(T, sub(T, v_2, v_1), sub(T, v_3, v_1));
}

/// Computes the area of a triangle defined by v_1, v_2, v_3
fn triangle_area(comptime T: type, v_1: Vec3(T), v_2: Vec3(T), v_3: Vec3(T)) T {
    // return 0.5*||(v_2 - v_1) x (v_3 - v_1)||
    return 0.5 * norm(T, parallelogram_area_vector(T, v_1, v_2, v_3));
}

/// Computes the centroid of a triangle defined by v_1, v_2, v_3
fn triangle_centroid(comptime T: type, v_1: Vec3(T), v_2: Vec3(T), v_3: Vec3(T)) Vec3(T) {
    // return (v_1 + v_2 + v_3) / 3
    return scale(T, 1.0 / 3.0, add(T, add(T, v_1, v_2), v_3));
}

/// Computes the center of a generic face
fn face_center(comptime T: type, nodes: ArrayList(*Node(T))) MissingField!Vec3(T) {
    if (nodes.items.len < 3) return MissingField.Nodes;
    var center: Vec3(T) = vector3.zero(T);
    // This is simply the average of all the nodes comprising the face
    for (0..nodes.items.len) |node_i| {
        center = add(T, center, scale(
            T,
            1.0 / @as(T, @floatFromInt(nodes.items.len)),
            nodes.items[node_i].vector,
        ));
    }
    return center;
}

/// Computes the centroid, normal vector, and area of a face.
fn face_centroid_normal_area(comptime T: type, nodes: ArrayList(*Node(T))) MissingField!struct {
    area: T,
    normal: Vec3(T),
    centroid: Vec3(T),
} {
    if (nodes.items.len < 3) return MissingField.Nodes;
    const center: Vec3(T) = try face_center(T, nodes);

    // Initialize values with the values of the last sub-triangle
    var area: T = triangle_area(
        T,
        center,
        nodes.items[nodes.items.len - 1].vector,
        nodes.items[0].vector,
    );
    // Compute normal vector from last sub-triangle
    var normal: Vec3(T) = parallelogram_area_vector(
        T,
        center,
        nodes.items[nodes.items.len - 1].vector,
        nodes.items[0].vector,
    );
    normalize(T, &normal);
    var centroid: Vec3(T) = triangle_centroid(
        T,
        center,
        nodes.items[nodes.items.len - 1].vector,
        nodes.items[0].vector,
    );
    centroid = scale(T, area, centroid);
    // Sub-triangles are created using the face center as one of the vertices.
    // The area is the sum of these areas, and the centroid is computed using
    // these triangles.
    for (0..nodes.items.len - 1) |node_i| {
        // Compute area of the sub-triangle
        const area_i: T = triangle_area(
            T,
            center,
            nodes.items[node_i].vector,
            nodes.items[node_i + 1].vector,
        );
        // Compute centroid of the sub-triangle
        const centroid_i: Vec3(T) = triangle_centroid(
            T,
            center,
            nodes.items[node_i].vector,
            nodes.items[node_i + 1].vector,
        );
        // Add to the total area
        area += area_i;
        // Add contribution of sub-triangle to centroid
        centroid = add(T, centroid, scale(T, area_i, centroid_i));
    }
    return .{
        .area = area,
        .normal = normal,
        .centroid = scale(T, 1.0 / area, centroid),
    };
}

pub fn Face(comptime T: type) type {
    return struct {
        const Self = @This();

        id: usize,
        nodes: ArrayList(*Node(T)),
        area: ?T,
        normal: ?Vec3(T),
        centroid: ?Vec3(T),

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
            const centroid_normal_area = try face_centroid_normal_area(T, self.nodes);
            self.area = centroid_normal_area.area;
            self.normal = centroid_normal_area.normal;
            self.centroid = centroid_normal_area.centroid;
        }

        /// Return number of Nodes
        pub fn size(self: Self) usize {
            return self.nodes.items.len;
        }

        pub fn equals(self: Self, other: Node(T)) bool {
            return (self.id == other.id);
        }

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
