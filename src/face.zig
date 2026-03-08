const std = @import("std");
const Allocator = std.mem.Allocator;
const testing = std.testing;

pub const Face = struct {
    id: usize,
    nodes: []usize,

    /// Print string representation of self to debug
    pub fn print(self: Face) void {
        std.debug.print("Face {}: [", .{self.id});
        for (0..self.nodes.len - 1) |i_node| {
            std.debug.print("{}, ", .{self.nodes[i_node]});
        }
        std.debug.print("{}]", .{self.nodes[self.nodes.len - 1]});
    }
};

test "test_face_print" {
    var face_nodes = [_]usize{ 0, 3, 2, 5 };
    var face = Face{ .id = 0, .nodes = &face_nodes };
    face.print();
    std.debug.print("\n", .{});
}
