pub const csr = @import("csrmatrix.zig");
pub const dok = @import("dokmatrix.zig");

pub const arithmetic = @import("arithmetic.zig");
pub const convert = @import("convert.zig");

pub const DOKMatrix = dok.DOKMatrix;
pub const CSRMatrix = csr.CSRMatrix;

pub fn SparseMatrix(comptime T: type) type {
    return union(enum) {
        dok: DOKMatrix(T),
        csr: DOKMatrix(T),

        const Self = @This();

        pub fn matvec(self: Self, comptime transpose: bool, vector: []const T, out: []T) void {
            switch (self) {
                inline else => |matrix| matrix.matvec(transpose, vector, out),
            }
        }
    };
}

test {
    _ = arithmetic;
    _ = convert;
    _ = csr;
    _ = dok;
}
