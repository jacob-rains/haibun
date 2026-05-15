//! main.zig: Placeholder main function.  Will be transformed into one of the solvers
//! once the library is more mature.  Included because I don't want to get rid
//! of it now and have to re-include it later.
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
/// This imports the separate module containing `root.zig`.
/// Take a look in `build.zig` for details.
const hb = @import("haibun");
const Mesh = hb.mesh.Mesh;

/// Placeholder for the actual executable
pub fn main() !void {
    std.debug.print("Hello, world!\n", .{});
}
