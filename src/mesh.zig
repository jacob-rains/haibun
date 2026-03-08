const std = @import("std");
const testing = std.testing;
const testing_allocator = testing.allocator;
const Allocator = std.mem.Allocator;
const ArenaAllocator = std.heap.ArenaAllocator;
const StringHashMap = std.StringHashMap;

const Vec3 = @import("vector3.zig").Vector3;
const Face = @import("face.zig").Face;
const Element = @import("element.zig").Element;

pub fn Mesh(comptime T: type) type {
    return struct {
        const Self = @This();

        allocator: ?Allocator = null,

        nodes: ?[]Vec3(T) = null,
        faces: ?[]Face = null,
        elements: ?[]Element = null,
        owners: ?[]usize = null,
        neighbors: ?[]usize = null,

        face_scalar_fields: ?StringHashMap([]T) = null,
        face_vector_fields: ?StringHashMap([]Vec3(T)) = null,
        elem_scalar_fields: ?StringHashMap([]T) = null,
        elem_vector_fields: ?StringHashMap([]Vec3(T)) = null,

        pub fn init(allocator: Allocator) Self {
            return Self{
                .allocator = allocator,
                .face_scalar_fields = StringHashMap([]T).init(allocator),
                .face_vector_fields = StringHashMap([]Vec3(T)).init(allocator),
                .elem_scalar_fields = StringHashMap([]T).init(allocator),
                .elem_vector_fields = StringHashMap([]Vec3(T)).init(allocator),
            };
        }

        pub fn deinit(self: *Mesh(T)) void {
            if (self.nodes) |arr| self.allocator.?.free(arr);
            if (self.faces) |arr| self.allocator.?.free(arr);
            if (self.elements) |arr| self.allocator.?.free(arr);
            if (self.owners) |arr| self.allocator.?.free(arr);
            if (self.neighbors) |arr| self.allocator.?.free(arr);

            if (self.face_scalar_fields) |*field| {
                var it = field.valueIterator();
                while (it.next()) |value| {
                    self.allocator.?.free(value.*);
                }
                field.deinit();
            }
            if (self.face_vector_fields) |*field| {
                var it = field.valueIterator();
                while (it.next()) |value| {
                    self.allocator.?.free(value.*);
                }
                field.deinit();
            }
            if (self.elem_scalar_fields) |*field| {
                var it = field.valueIterator();
                while (it.next()) |value| {
                    self.allocator.?.free(value.*);
                }
                field.deinit();
            }
            if (self.elem_vector_fields) |*field| {
                var it = field.valueIterator();
                while (it.next()) |value| {
                    self.allocator.?.free(value.*);
                }
                field.deinit();
            }
        }

        pub fn init_nodes(self: *Mesh(T), num_nodes: usize) !void {
            self.nodes = try self.allocator.?.alloc(Vec3(T), num_nodes);
        }

        pub fn init_faces(self: *Mesh(T), num_faces: usize) !void {
            self.faces = try self.allocator.?.alloc(Face, num_faces);
        }

        pub fn init_elements(self: *Mesh(T), num_elements: usize) !void {
            self.elements = try self.allocator.?.alloc(Element, num_elements);
        }

        pub fn init_owners(self: *Mesh(T), num_owners: usize) !void {
            self.owners = try self.allocator.?.alloc(usize, num_owners);
        }

        pub fn init_neighbors(self: *Mesh(T), num_neighbors: usize) !void {
            self.neighbors = try self.allocator.?.alloc(usize, num_neighbors);
        }

        pub fn set_nodes(self: *Mesh(T), nodes: []const Vec3(T)) !void {
            if (self.nodes) |*arr| {
                @memcpy(arr.*, nodes);
            } else {
                try self.init_nodes(nodes.len);
                @memcpy(self.nodes.?, nodes);
            }
        }

        pub fn set_faces(self: *Mesh(T), faces: []const Face) !void {
            if (self.faces) |*arr| {
                @memcpy(arr.*, faces);
            } else {
                try self.init_faces(faces.len);
                @memcpy(self.faces.?, faces);
            }
        }

        pub fn set_elements(self: *Mesh(T), elements: []const Element) !void {
            if (self.elements) |*arr| {
                @memcpy(arr.*, elements);
            } else {
                try self.init_elements(elements.len);
                @memcpy(self.elements.?, elements);
            }
        }

        pub fn set_owners(self: *Mesh(T), owners: []const usize) !void {
            if (self.owners) |*arr| {
                @memcpy(arr.*, owners);
            } else {
                try self.init_owners(owners.len);
                @memcpy(self.owners.?, owners);
            }
        }

        pub fn set_neighbors(self: *Mesh(T), neighbors: []const usize) !void {
            if (self.neighbors) |*arr| {
                @memcpy(arr.*, neighbors);
            } else {
                try self.init_neighbors(neighbors.len);
                @memcpy(self.neighbors.?, neighbors);
            }
        }

        pub fn init_face_scalar_field(self: *Mesh(T), field_name: []const u8) !void {
            if (!self.face_scalar_fields.?.contains(field_name)) {
                try self.face_scalar_fields.?.put(
                    field_name,
                    try self.allocator.?.alloc(T, self.faces.?.len),
                );
            }
        }

        pub fn init_face_vector_field(self: *Mesh(T), field_name: []const u8) !void {
            if (!self.face_vector_fields.?.contains(field_name)) {
                try self.face_vector_fields.?.put(
                    field_name,
                    try self.allocator.?.alloc(Vec3(T), self.faces.?.len),
                );
            }
        }

        pub fn init_elem_scalar_field(self: *Mesh(T), field_name: []const u8) !void {
            if (!self.elem_scalar_fields.?.contains(field_name)) {
                try self.elem_scalar_fields.?.put(
                    field_name,
                    try self.allocator.?.alloc(T, self.elements.?.len),
                );
            }
        }

        pub fn init_elem_vector_field(self: *Mesh(T), field_name: []const u8) !void {
            if (!self.elem_vector_fields.?.contains(field_name)) {
                try self.elem_vector_fields.?.put(
                    field_name,
                    try self.allocator.?.alloc(Vec3(T), self.elements.?.len),
                );
            }
        }

        pub fn get_node(self: Mesh(T), node_id: usize) !void {
            return self.nodes.?[node_id];
        }

        pub fn get_face(self: Mesh(T), face_id: usize) !void {
            return self.faces.?[face_id];
        }

        pub fn get_element(self: Mesh(T), elem_id: usize) !void {
            return self.elements.?[elem_id];
        }

        pub fn get_owner(self: Mesh(T), face_id: usize) !void {
            return self.owners.?[face_id];
        }

        pub fn get_neighbor(self: Mesh(T), face_id: usize) !void {
            return self.neighbors.?[face_id];
        }

        pub fn set_node(self: Mesh(T), node_id: usize, node: Vec3(T)) !void {
            self.nodes.?[node_id] = node;
        }

        pub fn set_face(self: *Mesh(T), face_id: usize, face: Face) !void {
            self.faces.?[face_id] = face;
        }

        pub fn set_element(self: *Mesh(T), elem_id: usize, elem: Element) !void {
            self.elements.?[elem_id] = elem;
        }

        pub fn set_owner(self: *Mesh(T), face_id: usize, owner_id: usize) !void {
            self.owners.?[face_id] = owner_id;
        }

        pub fn set_neighbor(self: *Mesh(T), face_id: usize, neighbor_id: usize) !void {
            self.neighbors.?[face_id] = neighbor_id;
        }

        pub fn print_nodes(self: Mesh(T)) void {
            std.debug.print("Nodes: [\n", .{});
            for (self.nodes.?) |node_i| {
                std.debug.print("\t{},\n", .{node_i});
            }
            std.debug.print("]", .{});
        }

        pub fn print_faces(self: Mesh(T)) void {
            std.debug.print("Faces: [\n", .{});
            for (self.faces.?) |face_i| {
                std.debug.print("\t{},\n", .{face_i});
            }
            std.debug.print("]", .{});
        }

        pub fn print_elements(self: Mesh(T)) void {
            std.debug.print("Elements: [\n", .{});
            for (self.elements.?) |elem_i| {
                std.debug.print("\t{},\n", .{elem_i});
            }
            std.debug.print("]", .{});
        }

        pub fn print(self: Mesh(T)) void {
            std.debug.print("Mesh: \n", .{});
            self.print_nodes();
            std.debug.print("\n", .{});
            self.print_faces();
            std.debug.print("\n", .{});
            self.print_elements();
            std.debug.print("\n", .{});
        }
    };
}

test "test_mesh_print" {
    const dtype = f64;
    std.debug.print("\n", .{});
    const n_0 = Vec3(dtype){ .x = 1.0, .y = 6.4, .z = 0.0 };
    const n_1 = Vec3(dtype){ .x = 0.0, .y = 4.0, .z = 0.0 };
    const n_2 = Vec3(dtype){ .x = 0.4, .y = 0.0, .z = 0.0 };
    const n_3 = Vec3(dtype){ .x = 2.0, .y = 0.2, .z = 0.0 };
    const n_4 = Vec3(dtype){ .x = 2.4, .y = 4.0, .z = 0.0 };
    const n_5 = Vec3(dtype){ .x = 1.0, .y = 3.0, .z = 1.0 };

    var face_0_nodes = [_]usize{ 0, 1, 2, 3, 4 };
    const f_0 = Face{ .id = 0, .nodes = &face_0_nodes };

    var face_1_nodes = [_]usize{ 0, 1, 5 };
    const f_1 = Face{ .id = 1, .nodes = &face_1_nodes };

    var face_2_nodes = [_]usize{ 1, 2, 5 };
    const f_2 = Face{ .id = 2, .nodes = &face_2_nodes };

    var face_3_nodes = [_]usize{ 2, 3, 5 };
    const f_3 = Face{ .id = 3, .nodes = &face_3_nodes };

    var face_4_nodes = [_]usize{ 3, 4, 5 };
    const f_4 = Face{ .id = 4, .nodes = &face_4_nodes };

    var face_5_nodes = [_]usize{ 4, 0, 5 };
    const f_5 = Face{ .id = 5, .nodes = &face_5_nodes };

    var element_0_faces = [_]usize{ 0, 1, 2, 3, 4, 5 };
    const e_0 = Element{ .id = 0, .faces = &element_0_faces };

    var mesh_nodes = [_]Vec3(dtype){ n_0, n_1, n_2, n_3, n_4, n_5 };
    var mesh_faces = [_]Face{ f_0, f_1, f_2, f_3, f_4, f_5 };
    var mesh_elements = [_]Element{e_0};

    const mesh = Mesh(dtype){
        .nodes = &mesh_nodes,
        .faces = &mesh_faces,
        .elements = &mesh_elements,
    };

    mesh.print();
}

test "test_mesh_init" {
    const dtype = f64;
    std.debug.print("\n", .{});

    var mesh = Mesh(dtype).init(testing_allocator);
    defer mesh.deinit();
}

test "test_mesh_init_face_fields" {
    const dtype = f64;
    std.debug.print("\n", .{});
    const n_0 = Vec3(dtype){ .x = 1.0, .y = 6.4, .z = 0.0 };
    const n_1 = Vec3(dtype){ .x = 0.0, .y = 4.0, .z = 0.0 };
    const n_2 = Vec3(dtype){ .x = 0.4, .y = 0.0, .z = 0.0 };
    const n_3 = Vec3(dtype){ .x = 2.0, .y = 0.2, .z = 0.0 };
    const n_4 = Vec3(dtype){ .x = 2.4, .y = 4.0, .z = 0.0 };
    const n_5 = Vec3(dtype){ .x = 1.0, .y = 3.0, .z = 1.0 };

    var face_0_nodes = [_]usize{ 0, 1, 2, 3, 4 };
    const f_0 = Face{ .id = 0, .nodes = &face_0_nodes };

    var face_1_nodes = [_]usize{ 0, 1, 5 };
    const f_1 = Face{ .id = 1, .nodes = &face_1_nodes };

    var face_2_nodes = [_]usize{ 1, 2, 5 };
    const f_2 = Face{ .id = 2, .nodes = &face_2_nodes };

    var face_3_nodes = [_]usize{ 2, 3, 5 };
    const f_3 = Face{ .id = 3, .nodes = &face_3_nodes };

    var face_4_nodes = [_]usize{ 3, 4, 5 };
    const f_4 = Face{ .id = 4, .nodes = &face_4_nodes };

    var face_5_nodes = [_]usize{ 4, 0, 5 };
    const f_5 = Face{ .id = 5, .nodes = &face_5_nodes };

    var element_0_faces = [_]usize{ 0, 1, 2, 3, 4, 5 };
    const e_0 = Element{ .id = 0, .faces = &element_0_faces };

    var mesh = Mesh(dtype).init(testing_allocator);
    defer mesh.deinit();
    try mesh.set_nodes(&[_]Vec3(dtype){ n_0, n_1, n_2, n_3, n_4, n_5 });
    try mesh.set_faces(&[_]Face{ f_0, f_1, f_2, f_3, f_4, f_5 });
    try mesh.set_elements(&[_]Element{e_0});

    try mesh.init_face_scalar_field("area");
}
