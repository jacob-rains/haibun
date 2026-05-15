//! set.zig: Defines a Set data structure similar to that of a python set.  It is
//! "unordered" (technically it is ordered but I'm not using it that way)
//! and contains no duplicate entries.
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
const test_allocator = testing.allocator;

const Allocator = std.mem.Allocator;
const AutoArrayHashMap = std.array_hash_map.Auto;

pub fn Set(comptime T: type) type {
    return struct {
        const Self = @This();

        allocator: Allocator,
        map: AutoArrayHashMap(T, void),

        pub fn init(allocator: Allocator) Self {
            return Self{
                .allocator = allocator,
                .map = AutoArrayHashMap(T, void).empty,
            };
        }

        pub fn deinit(self: *Self) void {
            self.map.deinit(self.allocator);
        }

        pub fn size(self: Self) usize {
            return self.map.count();
        }

        pub fn insert(self: *Self, item: T) !void {
            try self.map.put(self.allocator, item, {});
        }

        pub fn insert_slice(self: *Self, item_slice: []const T) !void {
            for (item_slice) |item| try self.insert(item);
        }

        pub fn iterator(self: Self) AutoArrayHashMap(T, void).Iterator {
            return self.map.iterator();
        }

        pub fn contains(self: Self, item: T) bool {
            return self.map.contains(item);
        }

        // Returns true if item existed, false otherwise
        pub fn remove(self: *Self, item: T) bool {
            return self.map.swapRemove(item);
        }

        pub fn is_subset_of(self: Self, other: Set(T)) bool {
            var it = self.iterator();
            return while (it.next()) |key_value| {
                if (!other.contains(key_value.key_ptr.*)) break false;
            } else true;
        }

        pub fn equals(self: Self, other: Set(T)) bool {
            return self.is_subset_of(other) and other.is_subset_of(self);
        }

        pub fn print(self: Self) void {
            std.debug.print("{{\n", .{});
            var it = self.iterator();
            var i: usize = 0;
            while (it.next()) |key_value| : (i += 1) {
                std.debug.print(
                    "\t{}{s}\n",
                    .{
                        key_value.key_ptr.*,
                        if (i < self.size() - 1) "," else "",
                    },
                );
            }
            std.debug.print("}}", .{});
        }
    };
}

test "test_set" {
    const dtype = usize;

    // Test init()
    var test_set_1 = Set(dtype).init(test_allocator);
    var test_set_2 = Set(dtype).init(test_allocator);
    // Test deinit()
    defer test_set_1.deinit();
    defer test_set_2.deinit();
    // Test insert()
    try test_set_1.insert(10);
    try test_set_1.insert(12);

    try test_set_2.insert(10);
    try test_set_2.insert_slice(&[_]usize{ 12, 14 });

    // Test contains()
    try testing.expect(test_set_1.contains(10));
    try testing.expect(!test_set_1.contains(11));
    // Test size()
    try testing.expect(test_set_1.size() == 2);
    try testing.expect(test_set_2.size() == 3);
    // Test subsets
    try testing.expect(test_set_1.is_subset_of(test_set_2));
    try testing.expect(!test_set_2.is_subset_of(test_set_1));
    // Test equality
    try testing.expect(test_set_1.equals(test_set_1));
    // Test remove()
    // remove() returns true if item existed, false otherwise
    try testing.expect(test_set_1.remove(10));
    try testing.expect(!test_set_1.remove(10));
    try testing.expect(!test_set_1.contains(10));
    try testing.expect(test_set_1.size() == 1);
}
