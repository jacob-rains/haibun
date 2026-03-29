pub const matrix = @import("matrix.zig");
pub const arithmetic = @import("arithmetic.zig");

pub const DOKMatrix = matrix.DOKMatrix;
pub const DOKIndex = matrix.DOKIndex;

test {
    _ = matrix;
    _ = arithmetic;
}
