import numpy as np

def parallelogramArea(p1, p2, p3):
    return np.cross(p2 - p1, p3 - p1)

def triangleArea(p1, p2, p3):
    return 0.5 * np.linalg.norm(parallelogramArea(p1, p2, p3))

def center(*points):
    return sum(points) / len(points)

def normalized(vector):
    return vector / np.linalg.norm(vector)

def area_normal_centroid(*points, verbose=False):
    logger = lambda x: print(x) if verbose else lambda x: 0
    p_center = center(*points)
    p_centroid = np.zeros_like(points[0])
    area = 0
    for i in range(len(points) - 1):
        area_tmp = triangleArea(p_center, points[i], points[i + 1])
        logger(f"Area{(i, i+1)} = {area_tmp}")
        p_centroid += area_tmp * center(p_center, points[i], points[i + 1])
        area += area_tmp

    area_tmp = parallelogramArea(p_center, points[len(points) - 1], points[0])
    normal = normalized(area_tmp)
    area_tmp = 0.5 * np.linalg.norm(area_tmp)
    logger(f"Area{(0, len(points) + 1)} = {area_tmp}")
    p_centroid += area_tmp * center(p_center, points[len(points) - 1], points[0])
    area += area_tmp
    return area, normal, p_centroid / area

class Face:
    def __init__(self, *nodes):
        self.nodes = list(nodes)
        self.area, self.normal, self.centroid = area_normal_centroid(*self.nodes)


def pyramid_volume(base, apex):
    apex_to_centroid = base.centroid - apex
    pyramid_height = abs(apex_to_centroid.dot(base.normal))
    pyramid_volume = base.area * pyramid_height / 3
    return pyramid_volume

def pyramid_centroid(base, apex):
    return 0.25 * apex + 0.75 * base.centroid

def main():
    n_0 = np.array([
        1.0, 6.4, 0.0
    ])
    n_1 = np.array([
        0.0, 4.0, 0.0
    ])
    n_2 = np.array([
        0.4, 0.0, 0.0
    ])
    n_3 = np.array([
        2.0, 0.2, 0.0
    ])
    n_4 = np.array([
        2.4, 4.0, 0.0
    ])
    n_5 = np.array([
        1.0, 3.0, 1.0
    ])

    f_0 = [n_0, n_1, n_2, n_3, n_4]
    f_1 = [n_0, n_1, n_5]
    f_2 = [n_1, n_2, n_5]
    f_3 = [n_2, n_3, n_5]
    f_4 = [n_3, n_4, n_5]
    f_5 = [n_4, n_0, n_5]

    elem_center = center(n_0, n_1, n_2, n_3, n_4, n_5)

    f_0_center = center(*f_0)
    f_1_center = center(*f_1)
    f_2_center = center(*f_2)
    f_3_center = center(*f_3)
    f_4_center = center(*f_4)
    f_5_center = center(*f_5)

    f_0_area, f_0_normal, f_0_centroid = area_normal_centroid(*f_0, verbose=True)
    f_1_area, f_1_normal, f_1_centroid = area_normal_centroid(*f_1)
    f_2_area, f_2_normal, f_2_centroid = area_normal_centroid(*f_2)
    f_3_area, f_3_normal, f_3_centroid = area_normal_centroid(*f_3)
    f_4_area, f_4_normal, f_4_centroid = area_normal_centroid(*f_4)
    f_5_area, f_5_normal, f_5_centroid = area_normal_centroid(*f_5)

    face_0 = Face(*f_0)
    face_1 = Face(*f_1)
    face_2 = Face(*f_2)
    face_3 = Face(*f_3)
    face_4 = Face(*f_4)
    face_5 = Face(*f_5)

    apex = n_5.copy()
    element_volume_true = pyramid_volume(face_0, apex)
    element_centroid_true = pyramid_centroid(face_0, apex)

    expressions = [
        "elem_center",
        "f_0_center",
        "f_1_center",
        "f_2_center",
        "f_3_center",
        "f_4_center",
        "f_5_center",
        "f_0_area",
        "f_1_area",
        "f_2_area",
        "f_3_area",
        "f_4_area",
        "f_5_area",
        "f_0_centroid",
        "f_1_centroid",
        "f_2_centroid",
        "f_3_centroid",
        "f_4_centroid",
        "f_5_centroid",
        "element_volume_true ",
        "element_centroid_true ",
    ]

    for expression in expressions:
        print(expression, "=", eval(expression))
    print("Done.")

    true_f_0_center = np.array([1.16, 2.92, 0])
    assert np.allclose(f_0_center, true_f_0_center)

if __name__ == "__main__":
    main()
