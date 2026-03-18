# TODO

## Refactor
- [x] element.zig
- [x] face.zig
- [x] geometry.zig
- [x] main.zig
- [x] mesh.zig
- [x] root.zig
- [x] set.zig
- [x] vector3.zig

## Operator Discretization
- [ ] Discretize Gradient
- [ ] Discretize Laplacian
- [ ] Discretize Convection

## Mesh
- [x] Rework mesh to contain all the field data
- [ ] Read polyMesh
- [x] Compute Green-Gauss gradient
- [ ] Implement Upwind interpolation
- [ ] Generate 2D mesh

### Node
- [x] Cross Product
- [x] Dot Product
- [x] Scalar/Vector +, -, /, *

### Face
- [x] Compute surface area
- [x] Compute normal vector
- [x] Compute centroid
- [x] Set owner and neighbor elements
- [x] Plot face
- [ ] Interpolate to face from owner+neighbor
- [ ] Non-orthogonality correction
- [ ] Skewness correction

### Element
- [x] Compute centroid
- [x] Find neighbour elements
- [x] Plot element
- [ ] Interpolate to element from faces

## Specific Equations
- [ ] Laplace Equation
    - [ ] Dirichlet Boundaries
    - [ ] Neumann Boundaries
    - [ ] Robin Boundaries
- [ ] Heat Equation
    - [ ] Dirichlet Boundaries
    - [ ] Neumann Boundaries
    - [ ] Robin Boundaries
- [ ] Navier-Stokes
    - [ ] Dirichlet Boundaries
    - [ ] Neumann Boundaries
    - [ ] Robin Boundaries
- [ ] K-$\varepsilon$
    - [ ] Dirichlet Boundaries
    - [ ] Neumann Boundaries
    - [ ] Robin Boundaries
    - [ ] Wall functions
- [ ] K-$\omega$
    - [ ] Dirichlet Boundaries
    - [ ] Neumann Boundaries
    - [ ] Robin Boundaries
    - [ ] Wall functions
- [ ] Spalart-Allmaras
    - [ ] Dirichlet Boundaries
    - [ ] Neumann Boundaries
    - [ ] Robin Boundaries
    - [ ] Wall functions
