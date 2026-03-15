const std = @import("std");
const testing = std.testing;

pub const Face = struct {
    id: usize,
    nodes: []const usize,

    /// Print string representation of self to debug
    pub fn print(self: Face) void {
        std.debug.print("Face {}: [", .{self.id});
        for (0..self.nodes.len - 1) |i_node| {
            std.debug.print("{}, ", .{self.nodes[i_node]});
        }
        std.debug.print("{}]", .{self.nodes[self.nodes.len - 1]});
    }
};

// test "test_face_print" {
//     var face = Face{ .id = 0, .nodes = &[_]usize{ 0, 3, 2, 5 } };
//     face.print();
//     std.debug.print("\n", .{});
// }

test "test_init_face" {
    var nodes = try std.testing.allocator.alloc(usize, 4);
    defer std.testing.allocator.free(nodes);
    for (0..nodes.len) |i| {
        nodes[i] = i;
    }
    const face = Face{ .id = 0, .nodes = nodes };
    try testing.expect(std.mem.eql(usize, face.nodes, &[_]usize{ 0, 1, 2, 3 }));
}
