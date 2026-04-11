# HAIBUN
A finite volume CFD solver written from scratch in Zig.

## Implemented Features
- [x] 3D Unstructured mesh representation similar to OpenFOAM
    - helpers/polymesh_2_json.py Python script converts polyMesh meshes to JSON meshes readable by Zig
- [x] Explicit computation of field gradients for arbitrary fields (Green-Gauss only at the moment)
- [x] Plotting meshes to gnuplot file
- [x] Sparse matrix submodule with Conjugate Gradient, Conjugate Gradient Normalized, and BiCGStab solvers
- [x] DILU and Jacobi preconditioners

## Building
Haibun uses the zig build system for building and testing.  To build the library, run
```zig
zig build
```
to run the unit tests, run
```zig
zig build test
```
in the haibun directory (If you do it inside the source tree, some tests will fail.)

## License
Haibun is free software and is licensed under the [AGPLv3](LICENSE.txt)
