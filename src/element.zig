const std = @import("std");

pub const Element = struct {
    id: usize,
    faces: []const usize,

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
    const elem = Element{ .id = 0, .faces = &[_]usize{ 0, 5, 10, 9 } };
    elem.print();
    std.debug.print("\n", .{});
}
