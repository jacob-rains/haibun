import sys
import os
import numpy as np
sys.path.append(os.path.dirname(__file__) + "/..")

from pyfvm.mesh import Point, Face, Element, Mesh
from pyfvm.math import *
from pyfvm.process import process_mesh_geometry

def test_distance():
    point_1 = Point([1, 2, 3])
    point_2 = Point([3, 4, 5])
    ans = 3.464101615137754
    assert np.isclose(distance(point_1, point_2), ans)

def test_cross():
    point_1 = Point([1, 2, 3])
    point_2 = Point([3, 4, 5])
    ans = Point([-2, 4, -2])
    assert cross(point_1, point_2).isclose(ans)

def test_triangle_Sf():
    point_1 = Point([0.9200, 0.6400, 0.1000])
    point_2 = Point([0.2800, 0.5500, 0.9600])
    point_3 = Point([0., 0, 0])
    ans = Point([0.2797, -0.4276, 0.1634])
    res = triangle_Sf(point_1, point_2, point_3)
    assert triangle_Sf(point_1, point_2, point_3).isclose(ans)

def test_triangle_area():
    point_1 = Point([0.9200, 0.6400, 0.1000])
    point_2 = Point([0.2800, 0.5500, 0.9600])
    point_3 = Point([0., 0, 0])
    ans = 0.536445160291339
    assert np.isclose(triangle_area(point_1, point_2, point_3), ans)

def test_triangle_centroid():
    point_1 = Point([0.9200, 0.6400, 0.1000])
    point_2 = Point([0.2800, 0.5500, 0.9600])
    point_3 = Point([0., 0, 0])
    ans = Point([0.4, 1.19 / 3, 1.06 / 3])
    assert triangle_centroid(point_1, point_2, point_3).isclose(ans)

def test_face_center():
    points = [
        Point([1.0, 6.4, 0.0]),
        Point([0.0, 4.0, 0.0]),
        Point([0.4, 0.0, 0.0]),
        Point([2.0, 0.2, 0.0]),
        Point([2.4, 4.0, 0.0]),
    ]
    faces = [
        Face(0, 0, 1, 2, 3, 4)
    ]
    mesh = Mesh(points, faces, [], [], [])
    ans = Point([1.16, 2.92, 0.0])
    assert face_center(mesh, faces[0]).isclose(ans)

def test_Sf_and_centroid():
    points = [
        Point([1.0, 6.4, 0.0]),
        Point([0.0, 4.0, 0.0]),
        Point([0.4, 0.0, 0.0]),
        Point([2.0, 0.2, 0.0]),
        Point([2.4, 4.0, 0.0]),
    ]
    faces = [
        Face(0, 0, 1, 2, 3, 4)
    ]
    mesh = Mesh(points, faces, [], [], [])
    ans_Sf = Point([0, 0, 10.68])
    ans_centroid = Point([1.1745318352059926, 2.886142322097379, 0])
    Sf, centroid = face_Sf_and_centroid(mesh, faces[0])
    Sf2, centroid2 = face_Sf(mesh, faces[0]), face_centroid(mesh, faces[0])
    assert Sf.isclose(ans_Sf)
    assert Sf.isclose(Sf2)
    assert centroid.isclose(ans_centroid)
    assert centroid.isclose(centroid2)

def test_area_and_centroid():
    points = [
        Point([1.0, 6.4, 0.0]),
        Point([0.0, 4.0, 0.0]),
        Point([0.4, 0.0, 0.0]),
        Point([2.0, 0.2, 0.0]),
        Point([2.4, 4.0, 0.0]),
    ]
    faces = [
        Face(0, 0, 1, 2, 3, 4)
    ]
    mesh = Mesh(points, faces, [], [], [])
    ans_area = 10.68
    ans_centroid = Point([1.1745318352059926, 2.886142322097379, 0])
    area, centroid = face_area_and_centroid(mesh, faces[0])
    area2, centroid2 = face_area(mesh, faces[0]), face_centroid(mesh, faces[0])
    assert np.isclose(area, ans_area)
    assert np.isclose(area, area2)
    assert centroid.isclose(ans_centroid)
    assert centroid.isclose(centroid2)

def test_pyramid_volume():
    points = [
        Point([1.0, 6.4, 0.0]),
        Point([0.0, 4.0, 0.0]),
        Point([0.4, 0.0, 0.0]),
        Point([2.0, 0.2, 0.0]),
        Point([2.4, 4.0, 0.0]),
    ]
    faces = [
        Face(0, 0, 1, 2, 3, 4)
    ]
    elements = [
        Element(0, 0)
    ]
    owners = [
        0
    ]
    neighbors = []
    apex = Point([1, 3, 1])
    mesh = Mesh(points, faces, elements, owners, neighbors)
    Sf, centroid = face_Sf_and_centroid(mesh, faces[0])
    vol = pyramid_volume(apex, centroid, Sf)
    truevol = 3.56
    assert np.isclose(vol, truevol)

def test_pyramid_center():
    points = [
        Point([1.0, 6.4, 0.0]),
        Point([0.0, 4.0, 0.0]),
        Point([0.4, 0.0, 0.0]),
        Point([2.0, 0.2, 0.0]),
        Point([2.4, 4.0, 0.0]),
    ]
    faces = [
        Face(0, 0, 1, 2, 3, 4)
    ]
    elements = [
        Element(0, 0)
    ]
    owners = [
        0
    ]
    neighbors = [
        # No neighbors for a single element
    ]
    apex = Point([1, 3, 1])
    mesh = Mesh(points, faces, elements, owners, neighbors)

    fcenter = face_center(mesh, faces[0])
    pcenter = pyramid_center(apex, fcenter, len(faces[0]))
    ans = Point([1.133333333333333, 2.933333333333334, 0.166666666666667])
    assert pcenter.isclose(ans)

def test_pyramid_centroid():
    points = [
        Point([1.0, 6.4, 0.0]),
        Point([0.0, 4.0, 0.0]),
        Point([0.4, 0.0, 0.0]),
        Point([2.0, 0.2, 0.0]),
        Point([2.4, 4.0, 0.0]),
    ]
    faces = [
        Face(0, 0, 1, 2, 3, 4)
    ]
    elements = [
        Element(0, 0)
    ]
    owners = [
        0
    ]
    neighbors = [
        # No neighbors for a single element
    ]
    apex = Point([1, 3, 1])
    mesh = Mesh(points, faces, elements, owners, neighbors)

    fcenter = face_center(mesh, faces[0])
    fcentroid = face_centroid(mesh, faces[0])
    pcenter = pyramid_center(apex, fcenter, len(faces[0]))
    pcentroid = pyramid_centroid(fcentroid, pcenter)
    ans = Point([1.164232209737828, 2.897940074906368, 0.041666666666667])
    assert pcentroid.isclose(ans)

def test_element_centroid():
    points = [
        Point([1.0, 6.4, 0.0]),
        Point([0.0, 4.0, 0.0]),
        Point([0.4, 0.0, 0.0]),
        Point([2.0, 0.2, 0.0]),
        Point([2.4, 4.0, 0.0]),
        Point([1.0, 3.0, 1.0]),
    ]
    faces = [
        Face(0, 0, 1, 2, 3, 4),
        Face(1, 0, 1, 5),
        Face(2, 1, 2, 5),
        Face(3, 2, 3, 5),
        Face(4, 3, 4, 5),
        Face(5, 4, 0, 5),
    ]
    elements = [
        Element(0, 0, 1, 2, 3, 4, 5)
    ]
    owners = [
        0, 0, 0, 0, 0, 0
    ]
    neighbors = [
        # No neighbors for a single element
    ]
    mesh = Mesh(points, faces, elements, owners, neighbors)
    process_mesh_geometry(mesh)

    centroid = mesh.element_field("centroid")[0]
    print(centroid)
    ans = Point([1.164232209737828, 2.897940074906368, 0.041666666666667])
    assert centroid.isclose(ans)

if __name__ == "__main__":
    print("test_geometry.py")
    test_distance()   
    test_cross()
    test_triangle_area()
    test_triangle_centroid()
    test_face_center()
    test_area_and_centroid()
    test_pyramid_volume()
    test_pyramid_center()
    test_pyramid_centroid()
    test_element_centroid()
    print("Done.")
