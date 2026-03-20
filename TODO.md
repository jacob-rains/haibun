# TODO

## Refactor
- [ ] Make mesh geometry types (face, nodes, etc.) be non-optional
- [ ] Make an interior_faces and boundary_faces property of Mesh
- [ ] Map a function over scalar/vector fields and assign
- [x] Revisit using an ArenaAllocator for Mesh memory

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
- [x] Interpolate to face from owner+neighbor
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
