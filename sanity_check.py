import numpy as np

def parallelogramArea(p1, p2, p3):
    return np.cross(p2 - p1, p3 - p1)

def triangleArea(p1, p2, p3):
    return 0.5 * np.linalg.norm(parallelogramArea(p1, p2, p3))

def center(*points):
    return sum(points) / len(points)

def normalized(vector):
    return vector / np.linalg.norm(vector)

def centroid(*points, verbose=False):
    logger = lambda x: print(x) if verbose else lambda x: 0
    p_center = center(*points)
    p_centroid = np.zeros_like(points[0])
    area = 0
    for i in range(len(points) - 1):
        area_tmp = triangleArea(p_center, points[i], points[i + 1])
        logger(f"Area{(i, i+1)} = {area_tmp}")
        p_centroid += area_tmp * center(p_center, points[i], points[i + 1])
        area += area_tmp

    area_tmp = triangleArea(p_center, points[len(points) - 1], points[0])
    logger(f"Area{(0, len(points) + 1)} ** 2 = {area_tmp} ** 2")
    p_centroid += area_tmp * center(p_center, points[len(points) - 1], points[0])
    area += area_tmp
    return area, p_centroid / area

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

    f_0_area, f_0_centroid = centroid(*f_0, verbose=True)
    f_1_area, f_1_centroid = centroid(*f_1)
    f_2_area, f_2_centroid = centroid(*f_2)
    f_3_area, f_3_centroid = centroid(*f_3)
    f_4_area, f_4_centroid = centroid(*f_4)
    f_5_area, f_5_centroid = centroid(*f_5)
    pyr_0_center = center(*f_0, elem_center)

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
        "pyr_0_center",
    ]

    for expression in expressions:
        print(expression, "=", eval(expression))
    print("Done.")

    true_f_0_center = np.array([1.16, 2.92, 0])
    assert np.allclose(f_0_center, true_f_0_center)

if __name__ == "__main__":
    main()
