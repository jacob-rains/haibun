import re

def _readFileLines(filepath):
    with open(filepath,"r") as file:
        fileLines = file.readlines()
    fileLines = [iLine.strip() for iLine in fileLines if iLine.strip()]
    beginIndex = fileLines.index("(")
    return fileLines[beginIndex+1:]

def _readPointsFile(meshPath):
    pointLines = _readFileLines(meshPath+"/points")
    nodes = []
    i = 0
    for iNode in pointLines:
        if iNode == ")":
            break
        coord = np.array([float(iCoord) for iCoord in iNode[1:-1].split(" ")])
        nodes.append(Node(i,coord))
        i += 1
    return nodes

def _readOwnersFile(meshPath):
    ownerLines = _readFileLines(meshPath+"/owner")
    owners = []
    for iOwner in ownerLines:
        if iOwner == ")":
            break
        owners.append(int(iOwner))
    return owners

def _readNeighboursFile(meshPath):
    neighbourLines = _readFileLines(meshPath+"/neighbour")
    neighbours = []
    for iNeighbour in neighbourLines:
        if iNeighbour == ")":
            break
        neighbours.append(int(iNeighbour))
    return neighbours

def _readFacesFile(meshPath,nodes,owners,neighbours):
    facesLines = _readFileLines(meshPath+"/faces")
    faces = []
    i = 0
    for iFace in facesLines:
        if iFace == ")":
            break
        iBegin = iFace.index("(")
        indices = [int(iIndex) for iIndex in iFace[iBegin+1:-1].split(" ")]
        newFace = Face(i,owners[i],neighbours[i],[nodes[j] for j in indices])
        faces.append(newFace)
        i += 1
    return faces

def _readBoundaryFile(meshPath):
    boundaryLines = _readFileLines(meshPath+"/boundary")
    boundaries = {}
    inDefinition = False
    for iLine in boundaryLines:
        if iLine == ")":
            break
        if not inDefinition:
            currentName = iLine
            boundaries[currentName] = {}
            inDefinition = True
            continue
        if iLine == "{":
            continue
        if iLine == "}":
            inDefinition = False
            continue
        info = iLine.split()
        boundaries[currentName][info[0]] = info[1][:-1]
    return boundaries
        
def _generateElementsFromFaces(faces,numElements):   
    elementDict = {i: [] for i in range(numElements)}
    
    for iFace in faces:
        elementDict[iFace.ownerIndex()].append(iFace)
        if iFace.neighbourIndex() >= 0:
            elementDict[iFace.neighbourIndex()].append(iFace)
    return [Element(i,elementDict[i]) for i in range(numElements)]
    
        
def readPolyMesh(meshPath):

    nodes = _readPointsFile(meshPath)
    owners = _readOwnersFile(meshPath)
    neighbours = _readNeighboursFile(meshPath)
    
    numFaces = len(owners)
    numInternalFaces = len(neighbours)
    numElements = len(set(owners) | set(neighbours))
    
    neighbours = neighbours + (numFaces-numInternalFaces)*[-1]
    
    faces = _readFacesFile(meshPath,nodes,owners,neighbours)
    elements = _generateElementsFromFaces(faces,numElements)
    patchInfo = _readBoundaryFile(meshPath)
    
    mesh = Mesh(elements,faces,patchInfo,numFaces,numInternalFaces)
    
    return mesh

def polymesh_2_json(polymesh_dir: str) -> None:
    print(polymesh_dir)
    pass

if __name__ == "__main__":
    import sys
    polymesh_dir: str = sys.argv[1]
    polymesh_2_json(polymesh_dir)
