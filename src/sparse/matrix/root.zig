pub const csr = @import("csrmatrix.zig");
pub const dok = @import("dokmatrix.zig");

pub const arithmetic = @import("arithmetic.zig");
pub const convert = @import("convert.zig");

pub const DOKMatrix = dok.DOKMatrix;
pub const CSRMatrix = csr.CSRMatrix;

test {
    _ = arithmetic;
    _ = convert;
    _ = csr;
    _ = dok;
}
