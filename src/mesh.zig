const std = @import("std");
const testing = std.testing;
const testing_allocator = testing.allocator;
const Allocator = std.mem.Allocator;
const ArenaAllocator = std.heap.ArenaAllocator;
const StringHashMap = std.StringHashMap;

const vector3 = @import("vector3.zig");
const face = @import("face.zig");
const element = @import("element.zig");

const Vec3 = vector3.Vector3;
const Face = face.Face;
const Element = element.Element;

pub fn Mesh(comptime T: type) type {
    return struct {
        const Self = @This();

        arena: ?ArenaAllocator = null,

        nodes: ?[]Vec3(T) = null,
        faces: ?[]Face = null,
        elements: ?[]Element = null,
        owners: ?[]usize = null,
        neighbors: ?[]usize = null,

        face_scalar_fields: ?StringHashMap([]T) = null,
        face_vector_fields: ?StringHashMap([]Vec3(T)) = null,
        elem_scalar_fields: ?StringHashMap([]T) = null,
        elem_vector_fields: ?StringHashMap([]Vec3(T)) = null,

        pub fn init(allocator: Allocator) !Self {
            var arena = ArenaAllocator.init(allocator);
            return Self{
                .arena = arena,
                .face_scalar_fields = StringHashMap([]T).init(arena.allocator()),
                .face_vector_fields = StringHashMap([]Vec3(T)).init(arena.allocator()),
                .elem_scalar_fields = StringHashMap([]T).init(arena.allocator()),
                .elem_vector_fields = StringHashMap([]Vec3(T)).init(arena.allocator()),
            };
        }

        pub fn deinit(self: *Mesh(T)) void {
            self.arena.?.deinit();
            // self.face_scalar_fields.?.deinit();
            // self.face_vector_fields.?.deinit();
            // self.elem_scalar_fields.?.deinit();
            // self.elem_vector_fields.?.deinit();
        }

        pub fn init_face_scalar_field(self: *Mesh(T), field_name: []const u8) !void {
            if (!self.face_scalar_fields.?.contains(field_name)) {
                try self.face_scalar_fields.?.put(
                    field_name,
                    try self.arena.?.allocator().alloc(T, self.faces.?.len),
                );
            }
        }

        pub fn init_face_vector_field(self: *Mesh(T), field_name: []const u8) !void {
            if (!self.face_vector_fields.?.contains(field_name)) {
                var field_slice = try self.arena.?.allocator().alloc(u8, field_name.len);
                field_slice = field_name;
                try self.face_vector_fields.?.put(
                    field_slice,
                    try self.arena.?.allocator().alloc(Vec3(T), self.faces.?.len),
                );
            }
        }

        pub fn init_elem_scalar_field(self: *Mesh(T), field_name: []const u8) !void {
            if (!self.elem_scalar_fields.?.contains(field_name)) {
                try self.elem_scalar_fields.?.put(
                    field_name,
                    try self.arena.?.allocator().alloc(T, self.elements.?.len),
                );
            }
        }

        pub fn init_elem_vector_field(self: *Mesh(T), field_name: []const u8) !void {
            if (!self.elem_vector_fields.?.contains(field_name)) {
                try self.elem_vector_fields.?.put(
                    field_name,
                    try self.arena.?.allocator().alloc(Vec3(T), self.elements.?.len),
                );
            }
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

    var mesh = try Mesh(dtype).init(testing_allocator);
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

    var mesh_nodes = [_]Vec3(dtype){ n_0, n_1, n_2, n_3, n_4, n_5 };
    var mesh_faces = [_]Face{ f_0, f_1, f_2, f_3, f_4, f_5 };
    var mesh_elements = [_]Element{e_0};

    var mesh = try Mesh(dtype).init(testing_allocator);
    defer mesh.deinit();
    mesh.nodes = &mesh_nodes;
    mesh.faces = &mesh_faces;
    mesh.elements = &mesh_elements;
    try mesh.init_face_scalar_field("area");
}
