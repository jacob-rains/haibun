const std = @import("std");
const testing = std.testing;
const testing_allocator = testing.allocator;
const Allocator = std.mem.Allocator;
const StringHashMap = std.StringHashMap;
const ArrayList = std.ArrayList;

const Vec3 = @import("vector3.zig").Vector3;
const Face = @import("face.zig").Face;
const Element = @import("element.zig").Element;

pub fn Mesh(comptime T: type) type {
    return struct {
        const Self = @This();

        // Self-managed allocator
        allocator: ?Allocator = null,
        // Self-managed keys for field names
        field_keys: ?ArrayList([]u8) = null,

        // Polymesh arrays.  Can be self-managed or unmanaged
        nodes: ?[]Vec3(T) = null,
        faces: ?[]Face = null,
        elements: ?[]Element = null,
        owners: ?[]usize = null,
        neighbors: ?[]usize = null,

        // Field arrays, can be self-managed or unmanaged
        face_scalar_fields: ?StringHashMap([]T) = null,
        face_vector_fields: ?StringHashMap([]Vec3(T)) = null,
        elem_scalar_fields: ?StringHashMap([]T) = null,
        elem_vector_fields: ?StringHashMap([]Vec3(T)) = null,

        pub fn init(allocator: Allocator) Self {
            return Self{
                .allocator = allocator,
                .field_keys = ArrayList([]u8).empty,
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

            // Deinitialize data stored in field hash maps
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

            // Deinitialize field keys
            if (self.field_keys) |*keys| {
                for (keys.items) |key| {
                    self.allocator.?.free(key);
                }
                keys.deinit(self.allocator.?);
            }
        }

        /// Allocate node array
        pub fn init_nodes(self: *Mesh(T), num_nodes: usize) !void {
            self.nodes = try self.allocator.?.alloc(Vec3(T), num_nodes);
        }

        /// Allocate face array
        pub fn init_faces(self: *Mesh(T), num_faces: usize) !void {
            self.faces = try self.allocator.?.alloc(Face, num_faces);
        }

        /// Allocate element array
        pub fn init_elements(self: *Mesh(T), num_elements: usize) !void {
            self.elements = try self.allocator.?.alloc(Element, num_elements);
        }

        /// Allocate owner array
        pub fn init_owners(self: *Mesh(T), num_owners: usize) !void {
            self.owners = try self.allocator.?.alloc(usize, num_owners);
        }

        /// Allocate neighbor array
        pub fn init_neighbors(self: *Mesh(T), num_neighbors: usize) !void {
            self.neighbors = try self.allocator.?.alloc(usize, num_neighbors);
        }

        /// Set stored nodes equal to input nodes
        /// Initializes node array if not already initialized
        pub fn set_nodes(self: *Mesh(T), nodes: []const Vec3(T)) !void {
            if (self.nodes) |*arr| {
                @memcpy(arr.*, nodes);
            } else {
                try self.init_nodes(nodes.len);
                @memcpy(self.nodes.?, nodes);
            }
        }

        /// Set stored faces equal to input faces
        /// Initializes face array if not already initialized
        pub fn set_faces(self: *Mesh(T), faces: []const Face) !void {
            if (self.faces) |*arr| {
                @memcpy(arr.*, faces);
            } else {
                try self.init_faces(faces.len);
                @memcpy(self.faces.?, faces);
            }
        }

        /// Set stored elements equal to input elements
        /// Initializes face array if not already initialized
        pub fn set_elements(self: *Mesh(T), elements: []const Element) !void {
            if (self.elements) |*arr| {
                @memcpy(arr.*, elements);
            } else {
                try self.init_elements(elements.len);
                @memcpy(self.elements.?, elements);
            }
        }

        /// Set stored owners equal to input owners
        pub fn set_owners(self: *Mesh(T), owners: []const usize) !void {
            if (self.owners) |*arr| {
                @memcpy(arr.*, owners);
            } else {
                try self.init_owners(owners.len);
                @memcpy(self.owners.?, owners);
            }
        }

        /// Set stored neighbors equal to input neighbors
        pub fn set_neighbors(self: *Mesh(T), neighbors: []const usize) !void {
            if (self.neighbors) |*arr| {
                @memcpy(arr.*, neighbors);
            } else {
                try self.init_neighbors(neighbors.len);
                @memcpy(self.neighbors.?, neighbors);
            }
        }

        /// Allocates storage for a new face scalar field on the heap
        pub fn init_face_scalar_field(self: *Mesh(T), field_name: []const u8) !void {
            if (!self.face_scalar_fields.?.contains(field_name)) {
                try self.face_scalar_fields.?.put(
                    field_name,
                    try self.allocator.?.alloc(T, self.faces.?.len),
                );
            }
        }

        /// Allocates storage for a new face vector field on the heap
        pub fn init_face_vector_field(self: *Mesh(T), field_name: []const u8) !void {
            if (!self.face_vector_fields.?.contains(field_name)) {
                try self.face_vector_fields.?.put(
                    field_name,
                    try self.allocator.?.alloc(Vec3(T), self.faces.?.len),
                );
            }
        }

        /// Allocates storage for a new element scalar field on the heap
        pub fn init_elem_scalar_field(self: *Mesh(T), field_name: []const u8) !void {
            if (!self.elem_scalar_fields.?.contains(field_name)) {
                try self.elem_scalar_fields.?.put(
                    field_name,
                    try self.allocator.?.alloc(T, self.elements.?.len),
                );
            }
        }

        /// Allocates storage for a new element vector field on the heap
        pub fn init_elem_vector_field(self: *Mesh(T), field_name: []const u8) !void {
            if (!self.elem_vector_fields.?.contains(field_name)) {
                try self.elem_vector_fields.?.put(
                    field_name,
                    try self.allocator.?.alloc(Vec3(T), self.elements.?.len),
                );
            }
        }

        /// Allocates a field key to be managed by the mesh using a formatted string
        pub fn init_field_key(self: *Mesh(T), comptime field_fmt: []const u8, fmt_args: anytype) ![]u8 {
            const formatted_field = try std.fmt.allocPrint(self.allocator.?, field_fmt, fmt_args);
            const key_index = try self.field_key_index(formatted_field);
            if (key_index == self.field_keys.?.items.len) {
                try self.field_keys.?.append(self.allocator.?, formatted_field);
                return formatted_field;
            }
            return self.field_keys.?.items[key_index];
        }

        /// Returns the index of the given field key in the field key array.
        /// Returns size of field_keys if not present.
        pub fn field_key_index(self: *Mesh(T), field_key: []u8) !usize {
            for (0.., self.field_keys.?.items) |ind, key| {
                if (std.mem.eql(u8, key, field_key)) {
                    return ind;
                }
            }
            return self.field_keys.?.items.len;
        }

        /// Access requested face scalar field array
        pub fn face_scalar_field(self: *Mesh(T), field: []const u8) ![]T {
            return self.face_scalar_fields.?.get(field).?;
        }

        /// Access requested face vector field array
        pub fn face_vector_field(self: *Mesh(T), field: []const u8) ![]Vec3(T) {
            return self.face_vector_fields.?.get(field).?;
        }

        /// Access requested element scalar field array
        pub fn elem_scalar_field(self: *Mesh(T), field: []const u8) ![]T {
            return self.elem_scalar_fields.?.get(field).?;
        }

        /// Access requested element vector field array
        pub fn elem_vector_field(self: *Mesh(T), field: []const u8) ![]Vec3(T) {
            return self.elem_vector_fields.?.get(field).?;
        }

        /// Print all nodes stored in mesh
        pub fn print_nodes(self: Mesh(T)) void {
            std.debug.print("Nodes: [\n", .{});
            for (self.nodes.?) |node| {
                std.debug.print("\t{},\n", .{node});
            }
            std.debug.print("]\n", .{});
        }

        /// Print all faces stored in mesh
        pub fn print_faces(self: Mesh(T)) void {
            std.debug.print("Faces: [\n", .{});
            for (self.faces.?) |face| {
                std.debug.print("\t{},\n", .{face});
            }
            std.debug.print("]\n", .{});
        }

        /// Print all elements stored in mesh
        pub fn print_elements(self: Mesh(T)) void {
            std.debug.print("Elements: [\n", .{});
            for (self.elements.?) |elem| {
                std.debug.print("\t{},\n", .{elem});
            }
            std.debug.print("]\n", .{});
        }

        /// Print all owner ids stored in mesh
        pub fn print_owners(self: Mesh(T)) void {
            std.debug.print("Owners: [\n", .{});
            for (self.owners.?) |owner_id| {
                std.debug.print("\t{},\n", .{owner_id});
            }
            std.debug.print("]\n", .{});
        }

        /// Print all neighbor ids stored in mesh
        pub fn print_neighbors(self: Mesh(T)) void {
            std.debug.print("Neighbors: [\n", .{});
            for (self.neighbors.?) |neighbor_id| {
                std.debug.print("\t{},\n", .{neighbor_id});
            }
            std.debug.print("]\n", .{});
        }

        /// Print data stored in mesh
        pub fn print(self: Mesh(T)) void {
            std.debug.print("Mesh: \n", .{});
            if (self.nodes) |_| self.print_nodes();
            if (self.faces) |_| self.print_faces();
            if (self.elements) |_| self.print_elements();
            if (self.owners) |_| self.print_owners();
            if (self.neighbors) |_| self.print_neighbors();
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
    var area_field = try mesh.face_scalar_field("area");
    area_field[0] = 1;
    std.debug.print("area_field: {}\n", .{area_field[0]});
}
