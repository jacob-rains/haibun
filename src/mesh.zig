//! mesh.zig: Defines structs used for the internal storage of mesh data.  The
//! mesh provides complete information about the connectivity of the computational
//! domain as well as any fields or boundaries defined on it.
//!
//! Copyright (C) 2026  Jacob Rains
//!
//! This program is free software: you can redistribute it and/or modify
//! it under the terms of the GNU Affero General Public License as published
//! by the Free Software Foundation, either version 3 of the License, or
//! (at your option) any later version.
//!
//! This program is distributed in the hope that it will be useful,
//! but WITHOUT ANY WARRANTY; without even the implied warranty of
//! MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//! GNU Affero General Public License for more details.
//!
//! You should have received a copy of the GNU Affero General Public License
//! along with this program.  If not, see <https://www.gnu.org/licenses/>.
const std = @import("std");
const testing = std.testing;
const testing_allocator = testing.allocator;
const Allocator = std.mem.Allocator;
const ArenaAllocator = std.heap.ArenaAllocator;
const StringHashMap = std.StringHashMap;

const haibun = @import("haibun.zig");
const Vec3 = haibun.vector3.Vector3;
const ScalarField = haibun.field.ScalarField;
const VectorField = haibun.field.VectorField;

pub const AccessError = error{FieldNotFound};

pub const Face = struct {
    id: usize,
    nodes: []const usize,

    const Self = @This();

    /// Print string representation of self to debug
    pub fn print(self: Self) void {
        std.debug.print("Face {}: [", .{self.id});
        for (0..self.nodes.len - 1) |i_node| {
            std.debug.print("{}, ", .{self.nodes[i_node]});
        }
        std.debug.print("{}]", .{self.nodes[self.nodes.len - 1]});
    }
};

pub const Element = struct {
    id: usize,
    faces: []const usize,

    const Self = @This();

    /// Print string representation of self to debug
    pub fn print(self: Self) void {
        std.debug.print("Element {}: [", .{self.id});
        for (0..self.faces.len - 1) |i_face| {
            std.debug.print("{}, ", .{self.faces[i_face]});
        }
        std.debug.print("{}]", .{self.faces[self.faces.len - 1]});
    }
};

pub fn Mesh(comptime T: type) type {
    return struct {
        const Self = @This();

        // Self-managed allocator
        arena: ?*ArenaAllocator = null,

        // Polymesh arrays.  Can be self-managed or unmanaged
        nodes: ?[]Vec3(T) = null,
        faces: ?[]Face = null,
        interior_faces: ?[]Face = null,
        boundary_faces: ?[]Face = null,
        elements: ?[]Element = null,
        owners: ?[]usize = null,
        neighbors: ?[]usize = null,

        // Field arrays, can be self-managed or unmanaged
        face_scalar_fields: ?StringHashMap(ScalarField(T)) = null,
        face_vector_fields: ?StringHashMap(VectorField(T)) = null,
        elem_scalar_fields: ?StringHashMap(ScalarField(T)) = null,
        elem_vector_fields: ?StringHashMap(VectorField(T)) = null,

        pub fn init(allocator: Allocator) !Self {
            var mesh = Self{
                .arena = try allocator.create(ArenaAllocator),
            };
            mesh.arena.?.* = ArenaAllocator.init(allocator);
            mesh.face_scalar_fields =
                StringHashMap(ScalarField(T)).init(mesh.arena.?.allocator());
            mesh.face_vector_fields =
                StringHashMap(VectorField(T)).init(mesh.arena.?.allocator());
            mesh.elem_scalar_fields =
                StringHashMap(ScalarField(T)).init(mesh.arena.?.allocator());
            mesh.elem_vector_fields =
                StringHashMap(VectorField(T)).init(mesh.arena.?.allocator());
            return mesh;
        }

        pub fn deinit(self: *Self) void {
            if (self.arena) |arena| {
                const allocator = arena.child_allocator;
                arena.deinit();
                allocator.destroy(arena);
            }
        }

        /// Allocate node array
        pub fn init_nodes(self: *Self, num_nodes: usize) !void {
            if (self.nodes) |_| return;
            self.nodes = try self.arena.?.allocator().alloc(Vec3(T), num_nodes);
        }

        /// Allocate face array
        pub fn init_faces(self: *Self, num_faces: usize) !void {
            if (self.faces) |_| return;
            self.faces = try self.arena.?.allocator().alloc(Face, num_faces);
        }

        /// Allocate element array
        pub fn init_elements(self: *Self, num_elements: usize) !void {
            if (self.elements) |_| return;
            self.elements =
                try self.arena.?.allocator().alloc(Element, num_elements);
        }

        /// Allocate owner array
        pub fn init_owners(self: *Self, num_owners: usize) !void {
            if (self.owners) |_| return;
            self.owners =
                try self.arena.?.allocator().alloc(usize, num_owners);
        }

        /// Allocate neighbor array
        pub fn init_neighbors(self: *Self, num_neighbors: usize) !void {
            if (self.neighbors) |_| return;
            self.neighbors =
                try self.arena.?.allocator().alloc(usize, num_neighbors);
        }

        /// Set stored nodes equal to input nodes
        /// Initializes node array if not already initialized
        pub fn set_nodes(self: *Self, nodes: []const Vec3(T)) !void {
            if (self.nodes) |*arr| {
                @memcpy(arr.*, nodes);
            } else {
                try self.init_nodes(nodes.len);
                @memcpy(self.nodes.?, nodes);
            }
        }

        /// Set stored faces equal to input faces
        /// Initializes face array if not already initialized
        pub fn set_faces(self: *Self, faces: []const Face) !void {
            if (self.faces) |*arr| {
                @memcpy(arr.*, faces);
            } else {
                try self.init_faces(faces.len);
                @memcpy(self.faces.?, faces);
            }
        }

        /// Set stored elements equal to input elements
        /// Initializes face array if not already initialized
        pub fn set_elements(self: *Self, elements: []const Element) !void {
            if (self.elements) |*arr| {
                @memcpy(arr.*, elements);
            } else {
                try self.init_elements(elements.len);
                @memcpy(self.elements.?, elements);
            }
        }

        /// Set stored owners equal to input owners
        pub fn set_owners(self: *Self, owners: []const usize) !void {
            if (self.owners) |*arr| {
                @memcpy(arr.*, owners);
            } else {
                try self.init_owners(owners.len);
                @memcpy(self.owners.?, owners);
            }
        }

        /// Set stored neighbors equal to input neighbors
        pub fn set_neighbors(self: *Self, neighbors: []const usize) !void {
            if (self.neighbors) |*arr| {
                @memcpy(arr.*, neighbors);
            } else {
                try self.init_neighbors(neighbors.len);
                @memcpy(self.neighbors.?, neighbors);
            }
        }

        /// Allocates storage for a new face scalar field on the heap
        pub fn init_face_scalar_field(
            self: *Self,
            field_name: []const u8,
        ) !ScalarField(T) {
            if (!self.face_scalar_fields.?.contains(field_name)) {
                const field_name_mem =
                    try self.arena.?.allocator().alloc(u8, field_name.len);
                errdefer self.arena.?.allocator().free(field_name_mem);
                @memcpy(field_name_mem, field_name);
                try self.face_scalar_fields.?.put(
                    field_name_mem,
                    try self.arena.?.allocator().alloc(T, self.faces.?.len),
                );
            }
            return self.face_scalar_fields.?.get(field_name).?;
        }

        /// Allocates storage for a new face vector field on the heap
        pub fn init_face_vector_field(
            self: *Self,
            field_name: []const u8,
        ) !VectorField(T) {
            if (!self.face_vector_fields.?.contains(field_name)) {
                const field_name_mem =
                    try self.arena.?.allocator().alloc(u8, field_name.len);
                errdefer self.arena.?.allocator().free(field_name_mem);
                @memcpy(field_name_mem, field_name);
                try self.face_vector_fields.?.put(
                    field_name_mem,
                    try self.arena.?.allocator().alloc(
                        Vec3(T),
                        self.faces.?.len,
                    ),
                );
            }
            return self.face_vector_fields.?.get(field_name).?;
        }

        /// Allocates storage for a new element scalar field on the heap
        pub fn init_elem_scalar_field(
            self: *Self,
            field_name: []const u8,
        ) !ScalarField(T) {
            if (!self.elem_scalar_fields.?.contains(field_name)) {
                const field_name_mem =
                    try self.arena.?.allocator().alloc(u8, field_name.len);
                errdefer self.arena.?.allocator().free(field_name_mem);
                @memcpy(field_name_mem, field_name);
                try self.elem_scalar_fields.?.put(
                    field_name_mem,
                    try self.arena.?.allocator().alloc(T, self.elements.?.len),
                );
            }
            return self.elem_scalar_fields.?.get(field_name).?;
        }

        /// Allocates storage for a new element vector field on the heap
        pub fn init_elem_vector_field(
            self: *Self,
            field_name: []const u8,
        ) !VectorField(T) {
            if (!self.elem_vector_fields.?.contains(field_name)) {
                const field_name_mem =
                    try self.arena.?.allocator().alloc(u8, field_name.len);
                errdefer self.arena.?.allocator().free(field_name_mem);
                @memcpy(field_name_mem, field_name);
                try self.elem_vector_fields.?.put(
                    field_name_mem,
                    try self.arena.?.allocator().alloc(
                        Vec3(T),
                        self.elements.?.len,
                    ),
                );
            }
            return self.elem_vector_fields.?.get(field_name).?;
        }

        /// Access requested face scalar field array
        pub fn face_scalar_field(
            self: *Self,
            field: []const u8,
        ) AccessError!ScalarField(T) {
            const scalar_field = self.face_scalar_fields.?.get(field);
            if (scalar_field) |arr|
                return arr
            else
                return AccessError.FieldNotFound;
        }
        pub fn face_scalar_field_const(
            self: Self,
            field: []const u8,
        ) AccessError!ScalarField(T) {
            const scalar_field = self.face_scalar_fields.?.get(field);
            if (scalar_field) |arr|
                return arr
            else
                return AccessError.FieldNotFound;
        }

        /// Access requested face vector field array
        pub fn face_vector_field(
            self: *Self,
            field: []const u8,
        ) AccessError!VectorField(T) {
            const vector_field = self.face_vector_fields.?.get(field);
            if (vector_field) |arr|
                return arr
            else
                return AccessError.FieldNotFound;
        }
        pub fn face_vector_field_const(
            self: Self,
            field: []const u8,
        ) AccessError!VectorField(T) {
            const vector_field = self.face_vector_fields.?.get(field);
            if (vector_field) |arr|
                return arr
            else
                return AccessError.FieldNotFound;
        }

        /// Access requested element scalar field array
        pub fn elem_scalar_field(
            self: *Self,
            field: []const u8,
        ) AccessError!ScalarField(T) {
            const scalar_field = self.elem_scalar_fields.?.get(field);
            if (scalar_field) |arr|
                return arr
            else
                return AccessError.FieldNotFound;
        }
        pub fn elem_scalar_field_const(
            self: Self,
            field: []const u8,
        ) AccessError!ScalarField(T) {
            const scalar_field = self.elem_scalar_fields.?.get(field);
            if (scalar_field) |arr|
                return arr
            else
                return AccessError.FieldNotFound;
        }

        /// Access requested element vector field array
        pub fn elem_vector_field(
            self: *Self,
            field: []const u8,
        ) AccessError!VectorField(T) {
            const vector_field = self.elem_vector_fields.?.get(field);
            if (vector_field) |arr|
                return arr
            else
                return AccessError.FieldNotFound;
        }
        pub fn elem_vector_field_const(
            self: Self,
            field: []const u8,
        ) AccessError!VectorField(T) {
            const vector_field = self.elem_vector_fields.?.get(field);
            if (vector_field) |arr|
                return arr
            else
                return AccessError.FieldNotFound;
        }

        /// Further process mesh connectivity.  Currently
        /// only sets interior and boundary faces
        pub fn process_connectivity(self: *Self) void {
            self.interior_faces = self.faces.?[0..self.neighbors.?.len];
            self.boundary_faces = self.faces.?[self.neighbors.?.len..];
        }

        /// Print all nodes stored in mesh
        pub fn print_nodes(self: Self) void {
            std.debug.print("Nodes: [\n", .{});
            for (self.nodes.?) |node| std.debug.print("\t{},\n", .{node});
            std.debug.print("]\n", .{});
        }

        /// Print all faces stored in mesh
        pub fn print_faces(self: Self) void {
            std.debug.print("Faces: [\n", .{});
            for (self.faces.?) |face| std.debug.print("\t{},\n", .{face});
            std.debug.print("]\n", .{});
        }

        /// Print all elements stored in mesh
        pub fn print_elements(self: Self) void {
            std.debug.print("Elements: [\n", .{});
            for (self.elements.?) |elem| std.debug.print("\t{},\n", .{elem});
            std.debug.print("]\n", .{});
        }

        /// Print all owner ids stored in mesh
        pub fn print_owners(self: Self) void {
            std.debug.print("Owners: [\n", .{});
            for (self.owners.?) |owner_id|
                std.debug.print("\t{},\n", .{owner_id});
            std.debug.print("]\n", .{});
        }

        /// Print all neighbor ids stored in mesh
        pub fn print_neighbors(self: Self) void {
            std.debug.print("Neighbors: [\n", .{});
            for (self.neighbors.?) |neighbor_id|
                std.debug.print("\t{},\n", .{neighbor_id});
            std.debug.print("]\n", .{});
        }

        pub fn print_face_scalar_fields(self: Self) void {
            std.debug.print("Face scalar fields: [\n", .{});
            if (self.face_scalar_fields) |field| {
                var it = field.keyIterator();
                while (it.next()) |key| std.debug.print("\t{s}\n", .{key.*});
            }
            std.debug.print("]\n", .{});
        }

        pub fn print_face_vector_fields(self: Self) void {
            std.debug.print("Face vector fields: [\n", .{});
            if (self.face_vector_fields) |field| {
                var it = field.keyIterator();
                while (it.next()) |key| std.debug.print("\t{s}\n", .{key.*});
            }
            std.debug.print("]\n", .{});
        }

        pub fn print_elem_scalar_fields(self: Self) void {
            std.debug.print("Element scalar fields: [\n", .{});
            if (self.elem_scalar_fields) |field| {
                var it = field.keyIterator();
                while (it.next()) |key| std.debug.print("\t{s}\n", .{key.*});
            }
            std.debug.print("]\n", .{});
        }

        pub fn print_elem_vector_fields(self: Self) void {
            std.debug.print("Element vector fields: [\n", .{});
            if (self.elem_vector_fields) |field| {
                var it = field.keyIterator();
                while (it.next()) |key| std.debug.print("\t{s}\n", .{key.*});
            }
            std.debug.print("]\n", .{});
        }

        /// Print data stored in mesh
        pub fn print(self: Self) void {
            std.debug.print("Mesh: \n", .{});
            if (self.nodes) |_| self.print_nodes();
            if (self.faces) |_| self.print_faces();
            if (self.elements) |_| self.print_elements();
            if (self.owners) |_| self.print_owners();
            if (self.neighbors) |_| self.print_neighbors();
            if (self.face_scalar_fields) |_| self.print_face_scalar_fields();
            if (self.face_vector_fields) |_| self.print_face_vector_fields();
            if (self.elem_scalar_fields) |_| self.print_elem_scalar_fields();
            if (self.elem_vector_fields) |_| self.print_elem_vector_fields();
        }
    };
}

// test "test_face_print" {
//     var face = Face{ .id = 0, .nodes = &[_]usize{ 0, 3, 2, 5 } };
//     face.print();
//     std.debug.print("\n", .{});
// }
//
// test "test_element_print" {
//     const elem = Element{ .id = 0, .faces = &[_]usize{ 0, 5, 10, 9 } };
//     elem.print();
//     std.debug.print("\n", .{});
// }
//
// test "test_mesh_print" {
//     const dtype = f64;
//     std.debug.print("\n", .{});
//     const n_0 = Vec3(dtype){ .x = 1.0, .y = 6.4, .z = 0.0 };
//     const n_1 = Vec3(dtype){ .x = 0.0, .y = 4.0, .z = 0.0 };
//     const n_2 = Vec3(dtype){ .x = 0.4, .y = 0.0, .z = 0.0 };
//     const n_3 = Vec3(dtype){ .x = 2.0, .y = 0.2, .z = 0.0 };
//     const n_4 = Vec3(dtype){ .x = 2.4, .y = 4.0, .z = 0.0 };
//     const n_5 = Vec3(dtype){ .x = 1.0, .y = 3.0, .z = 1.0 };
//
//     const f_0 = Face{ .id = 0, .nodes = &[_]usize{ 0, 1, 2, 3, 4 } };
//     const f_1 = Face{ .id = 1, .nodes = &[_]usize{ 0, 1, 5 } };
//     const f_2 = Face{ .id = 2, .nodes = &[_]usize{ 1, 2, 5 } };
//     const f_3 = Face{ .id = 3, .nodes = &[_]usize{ 2, 3, 5 } };
//     const f_4 = Face{ .id = 4, .nodes = &[_]usize{ 3, 4, 5 } };
//     const f_5 = Face{ .id = 5, .nodes = &[_]usize{ 4, 0, 5 } };
//
//     const e_0 = Element{ .id = 0, .faces = &[_]usize{ 0, 1, 2, 3, 4, 5 } };
//
//     var mesh = Mesh(dtype).init(testing_allocator);
//     defer mesh.deinit();
//     try mesh.set_nodes(&[_]Vec3(dtype){ n_0, n_1, n_2, n_3, n_4, n_5 });
//     try mesh.set_faces(&[_]Face{ f_0, f_1, f_2, f_3, f_4, f_5 });
//     try mesh.set_elements(&[_]Element{e_0});
//
//     try mesh.init_face_scalar_field("geodiff");
//     try mesh.init_face_vector_field("centroid");
//     try mesh.init_elem_scalar_field("volume");
//     try mesh.init_elem_vector_field("centroid");
//
//     mesh.print();
// }

test "test_init_face" {
    var nodes = try testing.allocator.alloc(usize, 4);
    defer testing.allocator.free(nodes);
    for (0..nodes.len) |i| {
        nodes[i] = i;
    }
    const face = Face{ .id = 0, .nodes = nodes };
    try testing.expect(std.mem.eql(usize, face.nodes, &[_]usize{ 0, 1, 2, 3 }));
}

test "test_element_init" {
    var faces = try testing.allocator.alloc(usize, 4);
    defer testing.allocator.free(faces);
    for (0..faces.len) |i| {
        faces[i] = i;
    }
    const elem = Element{ .id = 0, .faces = faces };
    try testing.expect(std.mem.eql(usize, elem.faces, &[_]usize{ 0, 1, 2, 3 }));
}

test "test_mesh_init" {
    const dtype = f64;

    var mesh = try Mesh(dtype).init(testing_allocator);
    defer mesh.deinit();
}

test "test_mesh_fields" {
    const dtype = f64;
    // Define nodes
    const n_0 = Vec3(dtype){ .x = 0, .y = 1, .z = 1 };
    const n_1 = Vec3(dtype){ .x = 0.5, .y = 3, .z = 1 };
    const n_2 = Vec3(dtype){ .x = 2.5, .y = 4, .z = 1 };
    const n_3 = Vec3(dtype){ .x = 3.5, .y = 1.5, .z = 1 };
    const n_4 = Vec3(dtype){ .x = 2, .y = 0, .z = 1 };
    const n_5 = Vec3(dtype){ .x = 6.75, .y = 5, .z = 1 };
    const n_6 = Vec3(dtype){ .x = 0, .y = 1, .z = 0 };
    const n_7 = Vec3(dtype){ .x = 0.5, .y = 3, .z = 0 };
    const n_8 = Vec3(dtype){ .x = 2.5, .y = 4, .z = 0 };
    const n_9 = Vec3(dtype){ .x = 3.5, .y = 1.5, .z = 0 };
    const n_10 = Vec3(dtype){ .x = 2, .y = 0, .z = 0 };
    const n_11 = Vec3(dtype){ .x = 6.75, .y = 5, .z = 0 };

    // Define faces
    const f_0 = Face{ .id = 0, .nodes = &[_]usize{ 2, 3, 9, 8 } };
    // 5(0 4 3 2 1)
    const f_1 = Face{ .id = 1, .nodes = &[_]usize{ 0, 4, 3, 2, 1 } };
    // 3(2 3 5)
    const f_2 = Face{ .id = 2, .nodes = &[_]usize{ 2, 3, 5 } };
    // 4(0 1 7 6)
    const f_3 = Face{ .id = 3, .nodes = &[_]usize{ 0, 1, 7, 6 } };
    // 4(1 2 8 7)
    const f_4 = Face{ .id = 4, .nodes = &[_]usize{ 1, 2, 8, 7 } };
    // 4(3 4 10 9)
    const f_5 = Face{ .id = 5, .nodes = &[_]usize{ 3, 4, 10, 9 } };
    // 4(4 0 6 10)
    const f_6 = Face{ .id = 6, .nodes = &[_]usize{ 4, 0, 6, 10 } };
    // 4(5 3 9 11)
    const f_7 = Face{ .id = 7, .nodes = &[_]usize{ 5, 3, 9, 11 } };
    // 4(2 5 11 8)
    const f_8 = Face{ .id = 8, .nodes = &[_]usize{ 2, 5, 11, 8 } };
    // 5(6 7 8 9 10)
    const f_9 = Face{ .id = 9, .nodes = &[_]usize{ 6, 7, 8, 9, 10 } };
    // 3(11 9 8)
    const f_10 = Face{ .id = 10, .nodes = &[_]usize{ 11, 9, 8 } };

    // Define elements
    const e_0 = Element{ .id = 0, .faces = &[_]usize{ 0, 1, 3, 4, 5, 6, 9 } };
    const e_1 = Element{ .id = 1, .faces = &[_]usize{ 0, 2, 7, 8, 10 } };

    var mesh = try Mesh(dtype).init(testing.allocator);
    defer mesh.deinit();
    try mesh.set_nodes(
        &[_]Vec3(dtype){
            n_0, n_1, n_2, n_3, n_4,  n_5, //
            n_6, n_7, n_8, n_9, n_10, n_11,
        },
    );
    try mesh.set_faces(
        &[_]Face{ f_0, f_1, f_2, f_3, f_4, f_5, f_6, f_7, f_8, f_9, f_10 },
    );
    try mesh.set_elements(&[_]Element{ e_0, e_1 });
    try mesh.set_owners(&[_]usize{ 0, 0, 1, 0, 0, 0, 0, 1, 1, 0, 1 });
    try mesh.set_neighbors(&[_]usize{1});
    mesh.process_connectivity();

    var area_field = try mesh.init_face_scalar_field("area");
    var face_centroid_field = try mesh.init_face_vector_field("centroid");
    var volume_field = try mesh.init_elem_scalar_field("volume");
    var elem_centroid_field = try mesh.init_elem_vector_field("centroid");

    volume_field[0] = 10;
    elem_centroid_field[1] = Vec3(dtype){ .x = 3, .y = -4, .z = 3.4 };
    area_field[2] = 2;
    face_centroid_field[3] = Vec3(dtype){ .x = 2, .y = 0, .z = 11 };

    try std.testing.expectEqual(10, (try mesh.elem_scalar_field("volume"))[0]);
    try std.testing.expect((try mesh.elem_vector_field("centroid"))[1].equals(
        Vec3(dtype){ .x = 3, .y = -4, .z = 3.4 },
    ));
    try std.testing.expectEqual(2, (try mesh.face_scalar_field("area"))[2]);
    try std.testing.expect((try mesh.face_vector_field("centroid"))[3].equals(
        Vec3(dtype){ .x = 2, .y = 0, .z = 11 },
    ));

    try std.testing.expectError(
        AccessError.FieldNotFound,
        mesh.face_scalar_field("phi"),
    );
    try std.testing.expectError(
        AccessError.FieldNotFound,
        mesh.face_vector_field("phi"),
    );
    try std.testing.expectError(
        AccessError.FieldNotFound,
        mesh.elem_scalar_field("phi"),
    );
    try std.testing.expectError(
        AccessError.FieldNotFound,
        mesh.elem_vector_field("phi"),
    );
}
