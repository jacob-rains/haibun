const std = @import("std");
const testing = std.testing;
const Allocator = std.mem.Allocator;

pub fn Set(comptime T: type) type {
    return struct {
        const Self = @This();

        map: std.AutoHashMap(T, void),

        pub fn init(allocator: Allocator) !Self {
            return Self{
                .map = std.AutoHashMap(T, void).init(allocator),
            };
        }

        pub fn deinit(self: *Self) void {
            self.map.deinit();
        }

        pub fn size(self: Self) usize {
            return self.map.count();
        }

        pub fn insert(self: *Self, item: T) !void {
            try self.map.put(item, {});
        }

        pub fn contains(self: Self, item: T) bool {
            return self.map.contains(item);
        }

        // Returns true if item existed, false otherwise
        pub fn remove(self: *Self, item: T) bool {
            return self.map.remove(item);
        }
        // TODO: See if you need to add iterators
        // TODO: Equality method
        pub fn is_subset_of(self: Self, other: Set(T)) bool {
            var it = self.map.keyIterator();
            return while (it.next()) |key| {
                if (!other.contains(key.*)) break false;
            } else true;
        }
        
        pub fn equals(self: Self, other: Set(T)) bool {
           return self.is_subset_of(other) and other.is_subset_of(self);
        }
    };
}

test "test_set" {
    const dtype = usize;

    // Test init()
    var test_set = try Set(dtype).init(testing.allocator);
    // Test deinit()
    defer test_set.deinit();
    // Test insert()
    try test_set.insert(10);
    try test_set.insert(12);

    // Test contains()
    try testing.expect(test_set.contains(10));
    try testing.expect(!test_set.contains(11));
    // Test size()
    try testing.expect(test_set.size() == 2);
    try testing.expect(test_set.equals(test_set));
    // Test remove()
    // remove() returns true if item existed, false otherwise
    try testing.expect(test_set.remove(10));
    try testing.expect(!test_set.remove(10));
    try testing.expect(!test_set.contains(10));
    try testing.expect(test_set.size() == 1);
}
