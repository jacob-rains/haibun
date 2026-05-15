//! haibun.zig: Root file for haibun library.  Defines namespaces through which
//! users should interact with the library.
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
pub const calculus = @import("calculus/calculus.zig");
pub const field = @import("field.zig");
pub const geometry = @import("geometry.zig");
pub const interpolate = @import("interpolate.zig");
pub const io = @import("io.zig");
pub const matrix = @import("matrix/matrix.zig");
pub const mesh = @import("mesh.zig");
pub const plot = @import("plot.zig");
pub const preconditioners = @import("preconditioners/preconditioners.zig");
pub const set = @import("set.zig");
pub const solvers = @import("solvers/solvers.zig");
pub const vector3 = @import("vector3.zig");

test {
    _ = calculus;
    _ = field;
    _ = geometry;
    _ = interpolate;
    _ = io;
    _ = matrix;
    _ = mesh;
    _ = plot;
    _ = preconditioners;
    _ = set;
    _ = solvers;
    _ = vector3;
}
