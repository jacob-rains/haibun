const std = @import("std");
const Allocator = std.mem.Allocator;
const testing = std.testing;
const set = @import("set.zig");

pub const Element = struct {
    id: usize,
    faces: []usize,

    /// Print string representation of self to debug
    pub fn print(self: Element) void {
        std.debug.print("Element {}: [", .{self.id});
        for (0..self.faces.len - 1) |i_face| {
            std.debug.print("{}, ", .{self.faces[i_face]});
        }
        std.debug.print("{}]", .{self.faces[self.faces.len - 1]});
    }
};

test "test_element_print" {
    std.debug.print("test_element_print\n", .{});
    var elem_faces = [_]usize{ 0, 5, 10, 9 };
    var elem = Element{ .id = 0, .faces = &elem_faces };
    elem.print();
    std.debug.print("\n", .{});
}
