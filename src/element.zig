const std = @import("std");
const testing = std.testing;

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

// test "test_element_print" {
//     const elem = Element{ .id = 0, .faces = &[_]usize{ 0, 5, 10, 9 } };
//     elem.print();
//     std.debug.print("\n", .{});
// }

test "test_init_element" {
    var faces = try testing.allocator.alloc(usize, 4);
    defer testing.allocator.free(faces);
    for (0..faces.len) |i| {
        faces[i] = i;
    }
    const elem = Element{ .id = 0, .faces = faces };
    try testing.expect(std.mem.eql(usize, elem.faces, &[_]usize{ 0, 1, 2, 3 }));
}
