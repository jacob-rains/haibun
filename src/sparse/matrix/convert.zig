const std = @import("std");
const testing = std.testing;
const test_allocator = testing.allocator;

const Allocator = std.mem.Allocator;

const csr = @import("csrmatrix.zig");
const dok = @import("dokmatrix.zig");

const DOKMatrix = dok.DOKMatrix;
const DOKIndex = dok.DOKIndex;
const CSRMatrix = csr.CSRMatrix;

const InvalidInput = error{EmptyMatrix};

test {
    //
}
