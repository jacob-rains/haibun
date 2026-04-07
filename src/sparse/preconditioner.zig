const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;

const Allocator = std.mem.Allocator;

const matrix = @import("matrix/root.zig");

const CSRMatrix = matrix.CSRMatrix;

pub fn JacobiPreconditioner(comptime T: type) type {
    return struct {
        inverse_diagonal: []T,

        const Self = @This();

        pub fn init(allocator: Allocator, size: usize) !Self {
            return Self{ .inverse_diagonal = try allocator.alloc(T, size) };
        }

        pub fn deinit(self: *Self, allocator: Allocator) void {
            allocator.free(self.inverse_diagonal);
        }

        pub fn compute_from(self: *Self, sparse_matrix: CSRMatrix(T)) void {
            for (0..self.inverse_diagonal.len) |i| {
                const val = sparse_matrix.get(i, i);
                self.inverse_diagonal[i] = 1.0;
                if (val != 0) self.inverse_diagonal[i] /= val;
            }
        }

        pub fn apply_inverse(self: Self, vector: []const T, out: []T) void {
            for (0.., self.inverse_diagonal) |i, val| {
                out[i] = val * vector[i];
            }
        }
    };
}

/// To solve for D we have the pseudocode:
///     for i = 1,..., N do
///         d_{ii} = a_{ii}
///     end for
///     for i = 1,..., N do
///         for j = i+1,...,N and if a_{ij}\neq 0 and a_{ji} \neq 0
///             d_{jj} = d_{jj} - a_{ji}a_{ij} / d_{ii}
///         end for
///     end for
///
/// TODO: Check if this implementation is correct
/// To apply preconditioner to vector we have:
/// phi_approx = x.copy();
/// for i in range(N):
///     for j in range(i):
///         phi_approx[i] -= L[i, j] * phi_approx[j]
///     phi_approx[i] /= D[i, i]
/// for i in range(N - 1, -1, -1):
///     for j in range(N - 1, i, -1):
///         phi_approx[i] -= U[i, j] * phi_approx[j] / D[i, i]
pub fn DILUPreconditioner(comptime T: type) type {
    return struct {
        inverse_diagonal: []T,

        const Self = @This();

        pub fn init(allocator: Allocator, size: usize) !Self {
            return Self{ .inverse_diagonal = try allocator.alloc(T, size) };
        }

        pub fn deinit(self: *Self, allocator: Allocator) void {
            allocator.free(self.inverse_diagonal);
        }

        pub fn compute_from(self: *Self, sparse_matrix: CSRMatrix(T)) void {
            for (0..self.inverse_diagonal.len) |i| {
                const val = sparse_matrix.get(i, i);
                self.inverse_diagonal[i] = 1.0;
                if (val != 0) self.inverse_diagonal[i] /= val;
            }
        }

        pub fn apply_inverse(self: Self, vector: []const T, out: []T) void {
            for (0.., self.inverse_diagonal) |i, val| {
                out[i] = val * vector[i];
            }
        }
    };
}

pub fn Preconditioner(comptime T: type) type {
    return union(enum) {
        jacobi: JacobiPreconditioner(T),
        dilu: DILUPreconditioner(T),

        const Self = @This();

        pub fn compute_from(self: *Self, sparse_matrix: CSRMatrix(T)) void {
            switch (self.*) {
                inline else => |*precon| precon.compute_from(sparse_matrix),
            }
        }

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
