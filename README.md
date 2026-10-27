# HAIBUN
A finite volume CFD solver written from scratch in Zig.

## Design Goals
This library aims to be easy to use and extend for general finite volume problems with
general domains and boundary conditions.
- The code should be easy to understand
- It should be easy to use for simulations:
    - Case files should be readable and easy to create
    - Cases should be reproducible with no/minimal user effort

## Implemented Features
- [x] 3D Unstructured mesh representation similar to OpenFOAM
    - helpers/polymesh_2_json.py Python script converts polyMesh meshes to JSON meshes readable by Zig
- [x] Explicit computation of field gradients for arbitrary fields (Green-Gauss only at the moment)
- [x] Plotting meshes to gnuplot file
- [x] Sparse matrix submodule with Conjugate Gradient, Conjugate Gradient Normal (CGNR), and BiCGStab solvers
     - [x] Multithreaded matrix operations
- [x] DILU and Jacobi preconditioners
- [x] Plugin-like interfaces for preconditioners and sparse solvers

## Dependencies
Haibun currently depends on [zig-regex](https://github.com/zig-utils/zig-regex) for parsing polyMesh files,
and has no other dependencies.  Dependencies should be automatically installed during the build process.

## Building
Haibun currently uses zig version 0.17.0.
Haibun uses the zig build system for building and testing.  To build the library, run
```
zig build
```
to run the unit tests, run
```
zig build test --summary all
```
in the haibun directory (If you do it inside the source tree, some tests will fail.)

## License
Haibun is free software and is licensed under the [GNU AGPLv3](LICENSE.txt)
