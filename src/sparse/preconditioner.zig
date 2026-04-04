const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;

const Allocator = std.mem.Allocator;

pub fn JacobiPreconditioner(comptime T: type) type {
    return struct {
        diagonal: []T,

        const Self = @This();

        pub fn init(allocator: Allocator, size: usize) !Self {
            return Self{
                .diagonal = try allocator.alloc(T, size),
            };
        }

        pub fn deinit(self: *Self, allocator: Allocator) void {
            allocator.free(self.diagonal);
        }

        pub fn apply_inverse(self: Self, vector: []const T, out: []T) void {
            for (0.., self.diagonal) |i, val| {
                if (val != 0) out[i] = vector[i] / val else out[i] = vector[i];
            }
        }
    };
}

pub fn DILUPreconditioner(comptime T: type) type {
    return struct {
        diagonal: []T,

        const Self = @This();

        pub fn init(allocator: Allocator, size: usize) !Self {
            return Self{
                .diagonal = try allocator.alloc(T, size),
            };
        }

        pub fn deinit(self: *Self, allocator: Allocator) void {
            allocator.free(self.diagonal);
        }

        pub fn apply_inverse(self: Self, vector: []const T, out: []T) void {
            for (0.., self.diagonal) |i, val| {
                if (val != 0) out[i] = vector[i] / val else out[i] = vector[i];
            }
        }
    };
}

pub fn Preconditioner(comptime T: type) type {
    return union(enum) {
        jacobi: JacobiPreconditioner(T),
        dilu: DILUPreconditioner(T),

        const Self = @This();

        pub fn apply_inverse(self: Self, vector: []const T, out: []T) void {
            switch (self) {
                inline else => |precon| precon.apply_inverse(vector, out),
            }
        }
    };
}

test {
    //
}
