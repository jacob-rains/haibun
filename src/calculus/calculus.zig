pub const explicit = @import("explicit.zig");
pub const implicit = @import("implicit.zig");

test {
    _ = explicit;
    _ = implicit;
}
