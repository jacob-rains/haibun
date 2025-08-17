import numpy as np
import matplotlib.pyplot as plt

np.random.seed(1234)

def random(size):
    return 2 * np.random.rand(size) - 1

def parallelogramArea(p1, p2, p3):
    return np.cross(p2 - p1, p3 - p1)

def triangleArea(p1, p2, p3):
    return 0.5 * np.linalg.norm(parallelogramArea(p1, p2, p3))

def center(*points):
    return sum(points) / len(points)

def normalized(vector):
    return vector / np.linalg.norm(vector)

def centroid(*points):
    p_center = center(*points)
    p_centroid = np.zeros_like(points[0])
    area = 0
    for i in range(len(points) - 1):
        area_tmp = triangleArea(p_center, points[i], points[i + 1])
        p_centroid += area_tmp * center(p_center, points[i], points[i + 1])
        area += area_tmp

    area_tmp = triangleArea(p_center, points[len(points) - 1], points[0])
    p_centroid += area_tmp * center(p_center, points[len(points) - 1], points[0])
    area += area_tmp
    return area, p_centroid / area

# Needed for test_point
p1 = random(3)
p2 = random(3)
p3 = random(3)
s1 = float(random(1)[0])
# Needed for test_face
p4 = random(3) + [-0.6, 0.5, 0] # This offset moves p4 to be in the right order
# Compute equation for the plane and modify p4 so it is coplanar with the others
normal = parallelogramArea(p1, p2, p3)
normal /= np.linalg.norm(normal)
offset = p1.dot(normal)
p4[2] = (offset - normal[0] * p4[0] - normal[1] * p4[1]) / normal[2]
p_area, p_centroid = centroid(p1, p2, p3, p4)

expressions = [
    "p1",
    "p2",
    "p3",
    "p4",
    "s1",
    "p1 + p2",
    "p1 + s1",
    "p1 - p2",
    "p1 - s1",
    "s1 - p1",
    "p1 * s1",
    "p1 / s1",
    "s1 / p1",
    "np.linalg.norm(p1)",
    "p1.dot(p2)",
    "np.cross(p1, p2)",
    "triangleArea(p1, p2, p3)",
    "center(p1, p2, p3, p4)",
    "p_area",
    "p_centroid",
    "p_area * p_centroid",
    "normal"
]

np.set_printoptions(precision=16, floatmode='fixed')
for expression in expressions:
    print(expression+":", eval(expression))

# fig = plt.figure()
# ax = fig.add_subplot(projection='3d')

# ax.scatter(p1[0], p1[1], p1[2], label="p1")
# ax.scatter(p2[0], p2[1], p2[2], label="p2")
# ax.scatter(p3[0], p3[1], p3[2], label="p3")
# ax.scatter(p4[0], p4[1], p4[2], label="p4")
# ax.scatter(p_centroid[0], p_centroid[1], p_centroid[2], label="p_centroid")
# plt.legend()

# plt.show()
