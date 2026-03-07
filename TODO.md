# TODO

## Refactor
- [x] element.zig
- [x] face.zig
- [ ] geometry.zig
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
- [ ] Rework mesh to contain all the field data
- [ ] Read polyMesh
- [ ] Compute Green-Gauss gradient
- [ ] Implement Upwind interpolation
- [ ] Generate 2D mesh

### Node
- [ ] Cross Product
- [ ] Dot Product
- [ ] Scalar/Vector +, -, /, *

### Face
- [ ] Compute surface area
- [ ] Compute normal vector
- [ ] Compute centroid
- [ ] Set owner and neighbor elements
- [ ] Plot face
- [ ] Interpolate to face from owner+neighbor
- [ ] Non-orthogonality correction
- [ ] Skewness correction

### Element
- [ ] Compute centroid
- [ ] Find neighbour elements
- [ ] Plot element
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
