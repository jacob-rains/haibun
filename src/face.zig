const std = @import("std");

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

test "test_face_print" {
    var face = Face{ .id = 0, .nodes = &[_]usize{ 0, 3, 2, 5 } };
    face.print();
    std.debug.print("\n", .{});
}
