import json

def read_file_lines(filepath: str) -> list[str]:
    with open(filepath, "r") as file:
        file_lines: list[str] = file.readlines()
    file_lines: list[str] = [line.strip() for line in file_lines if line.strip()]
    start_index: int = file_lines.index("(")
    return file_lines[start_index + 1:]

def read_points_file(mesh_path: str) -> list[list[float]]:
    point_lines: list[str] = read_file_lines(mesh_path + "/points")
    nodes: list[list[float]] = []
    i: int = 0
    for node in point_lines:
        if node == ")":
            break
        coord: list[float] = [float(coord) for coord in node[1:-1].split(" ")]
        nodes.append(coord)
        i += 1
    return nodes

def read_faces_file(mesh_path) -> list[list[int]]:
    face_lines: list[str] = read_file_lines(mesh_path + "/faces")
    faces: list[list[int]] = []
    i: int = 0
    for face in face_lines:
        if face == ")":
            break
        start_index: int = face.index("(")
        indices: list[int] = [
            int(node_index) for node_index in face[start_index + 1:-1].split(" ")
        ]
        faces.append(indices)
        i += 1
    return faces

def read_owners_file(mesh_path: str) -> list[int]:
    owner_lines: list[str] = read_file_lines(mesh_path + "/owner")
    owners: list[int] = []
    for owner in owner_lines:
        if owner == ")":
            break
        owners.append(int(owner))
    return owners

def read_neighbors_file(mesh_path: str) -> list[int]:
    neighbor_lines: list[str] = read_file_lines(mesh_path + "/neighbour")
    neighbours: list[int]  = []
    for neighbor in neighbor_lines:
        if neighbor == ")":
            break
        neighbours.append(int(neighbor))
    return neighbours

# TODO: Implement this after setting up BC data
def read_boundary_file(mesh_path: str) -> dict[str, dict[str, str]]:
    boundary_lines: list[str] = read_file_lines(mesh_path + "/boundary")
    boundaries: dict[str, dict[str, str]] = {}
    in_definition: bool = False
    for line in boundary_lines:
        if line == ")":
            break
        if not in_definition:
            current_name = line
            boundaries[current_name] = {}
            in_definition = True
            continue
        if line == "{":
            continue
        if line == "}":
            in_definition = False
            continue
        info = line.split()
        boundaries[current_name][info[0]] = info[1][:-1]
    return boundaries

    return mesh

def polymesh_2_json(polymesh_dir: str, out_file: str) -> None:
    print(polymesh_dir + " -> " + out_file)
    json_data = {
        "points": read_points_file(polymesh_dir),
        "faces": read_faces_file(polymesh_dir),
        "owners": read_owners_file(polymesh_dir),
        "neighbors": read_neighbors_file(polymesh_dir),
        # "patches" = read_boundary_file(polymesh_dir),
    }
    with open(out_file, "w") as file:
        json.dump(json_data, file, indent=4)

if __name__ == "__main__":
    import sys
    polymesh_dir: str = sys.argv[1]
    out_file: str = sys.argv[2] if len(sys.argv) > 2 else "mesh.json"
    polymesh_2_json(polymesh_dir = polymesh_dir, out_file = out_file)
