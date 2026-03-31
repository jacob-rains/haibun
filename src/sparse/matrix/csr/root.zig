pub const matrix = @import("matrix.zig");
pub const arithmetic = @import("arithmetic.zig");

pub const CSRMatrix = matrix.CSRMatrix;
pub const CSRIndex = matrix.CSRIndex;

test {
    _ = matrix;
    _ = arithmetic;
}
