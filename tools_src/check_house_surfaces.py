"""Regression check for *exposed*, coplanar, differently shaded house polygons.

Run from any directory: python tools_src/check_house_surfaces.py [house_dir]
Requires NumPy and Pillow. This is a geometry / texture-domain
check, not a GPU render: it finds material/tint or texture-sample conflicts exposed along either
plane normal and ignores internal solid contacts, collider-only objects, mere
shared edges, and downward-facing ground-contact surfaces. Angled occlusion,
mip/lighting effects and the GPU depth buffer still need a visual test.
"""
from functools import lru_cache
from pathlib import Path
import json
import sys

import numpy as np
from PIL import Image

PLANE_EPS = 4e-6  # metres; excludes intentional physically separated layers
AREA_EPS = 1e-6  # square metres; excludes point and edge contacts
TINT_EPS = 0.003
COLLIDER_SUFFIX = "-colonly"


def accessor(document, buffers, index):
    a = document["accessors"][index]
    view = document["bufferViews"][a["bufferView"]]
    size = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
    dtype = np.dtype({5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2",
                      5125: "<u4", 5126: "<f4"}[a["componentType"]])
    data = np.ndarray(
        (a["count"], size), dtype=dtype, buffer=buffers[view["buffer"]],
        offset=view.get("byteOffset", 0) + a.get("byteOffset", 0),
        strides=(view.get("byteStride", size * dtype.itemsize), dtype.itemsize),
    ).astype(np.float64)
    if a.get("normalized"):
        data /= np.iinfo(dtype).max
    return data


def node_transform(node):
    if "matrix" in node:
        return np.array(node["matrix"]).reshape((4, 4)).T
    x, y, z, w = node.get("rotation", (0, 0, 0, 1))
    rotation = np.array((
        (1 - 2*y*y - 2*z*z, 2*x*y - 2*z*w, 2*x*z + 2*y*w),
        (2*x*y + 2*z*w, 1 - 2*x*x - 2*z*z, 2*y*z - 2*x*w),
        (2*x*z - 2*y*w, 2*y*z + 2*x*w, 1 - 2*x*x - 2*y*y),
    ))
    transform = np.eye(4)
    transform[:3, :3] = rotation @ np.diag(node.get("scale", (1, 1, 1)))
    transform[:3, 3] = node.get("translation", (0, 0, 0))
    return transform


def load_geometry(path):
    document = json.loads(path.read_text(encoding="utf-8"))
    buffers = [(path.parent / b["uri"]).read_bytes() for b in document["buffers"]]
    triangles, colors, materials, uvs = [], [], [], []

    def read(index):
        return accessor(document, buffers, index)

    def visit(index, parent):
        node = document["nodes"][index]
        transform = parent @ node_transform(node)
        if "mesh" in node and not node.get("name", "").endswith(COLLIDER_SUFFIX):
            mesh = document["meshes"][node["mesh"]]
            for primitive in mesh["primitives"]:
                assert primitive.get("mode", 4) == 4, path
                attributes = primitive["attributes"]
                positions = read(attributes["POSITION"])
                positions = positions @ transform[:3, :3].T + transform[:3, 3]
                indices = (read(primitive["indices"]).astype(np.int64).reshape(-1, 3)
                           if "indices" in primitive else np.arange(len(positions)).reshape(-1, 3))
                material = primitive.get("material", -1)
                factor = ((document["materials"][material].get("pbrMetallicRoughness", {})
                           .get("baseColorFactor", (1, 1, 1, 1))) if material >= 0 else (1, 1, 1, 1))
                if "COLOR_0" in attributes:
                    tint = read(attributes["COLOR_0"])
                    if tint.shape[1] == 3:
                        tint = np.column_stack((tint, np.ones(len(tint))))
                    tint *= factor
                else:
                    tint = np.tile(factor, (len(positions), 1))
                triangles.extend(positions[indices])
                uv = read(attributes["TEXCOORD_0"]) if "TEXCOORD_0" in attributes else None
                uvs.extend(uv[indices] if uv is not None else np.zeros((len(indices), 3, 2)))
                colors.extend(tint[indices].mean(axis=1))
                materials.extend([material] * len(indices))
        for child in node.get("children", []):
            visit(child, transform)

    for root in document["scenes"][document.get("scene", 0)]["nodes"]:
        visit(root, np.eye(4))
    # Shipped catalog: all mapped inputs use TEXCOORD_0 and repeating samplers.
    maps = {}
    for k, mat in enumerate(document.get("materials", [])):
        base = mat.get("pbrMetallicRoughness", {}).get("baseColorTexture")
        inputs = [tex for tex in (base, mat.get("normalTexture")) if tex is not None]
        if not inputs:
            continue
        paths = []
        for info in inputs:
            texture = document["textures"][info["index"]]
            sampler = document.get("samplers", [{}])[texture.get("sampler", 0)]
            assert info.get("texCoord", 0) == 0 and not info.get("extensions"), path
            assert all(sampler.get(key, 10497) == 10497 for key in ("wrapS", "wrapT")), path
            paths.append((path.parent / document["images"][texture["source"]]["uri"]).resolve())
        maps[k] = paths
    return np.array(triangles), np.array(colors), np.array(materials), np.array(uvs), maps


@lru_cache(maxsize=20)
def pixels(path):
    with Image.open(path) as image:
        return np.asarray(image.convert("RGB"))


def sample_repeat(image, uv):
    """Bilinear level-zero samples in stored 8-bit channel units; not a raster capture."""
    xy = (uv % 1.0) * image.shape[1::-1] - 0.5
    lo = np.floor(xy).astype(int)
    fx, fy = (xy - lo).T
    return sum(image[(lo[:, 1] + dy) % image.shape[0], (lo[:, 0] + dx) % image.shape[1]]
               * (wx * wy)[:, None]
               for dx, wx in ((0, 1-fx), (1, fx)) for dy, wy in ((0, 1-fy), (1, fy)))


def uv_witness(uv_a, uv_b, images):
    """Do the two interpolated UVs actually sample different albedo or normal data?"""
    diff = uv_a - uv_b
    distinct = np.max(abs(diff - np.round(diff)), axis=1) > 1e-5
    if not np.any(distinct):
        return distinct
    witness = np.zeros(len(diff), dtype=bool)
    for image in images:
        a, b = sample_repeat(image, uv_a[distinct]), sample_repeat(image, uv_b[distinct])
        witness[distinct] |= np.max(abs(a-b), axis=1) >= 1.0
    return witness


def cross2(a, b):
    return a[0] * b[1] - a[1] * b[0]


def polygon_area(points):
    return abs(sum(cross2(a, b) for a, b in zip(points, points[1:] + points[:1]))) / 2


def intersect_triangles(subject, clip):
    """Convex polygon clipping in the projected plane."""
    if cross2(clip[1] - clip[0], clip[2] - clip[0]) < 0:
        clip = clip[::-1]
    polygon = list(subject)
    for a, b in zip(clip, np.roll(clip, -1, axis=0)):
        if not polygon:
            break
        previous, polygon = polygon, []
        edge = b - a
        start = previous[-1]
        start_distance = cross2(edge, start - a)
        for end in previous:
            end_distance = cross2(edge, end - a)
            if (start_distance < 0) != (end_distance < 0):
                polygon.append(start + (end-start) * start_distance / (start_distance-end_distance))
            if end_distance >= 0:
                polygon.append(end)
            start, start_distance = end, end_distance
    return polygon


def conflicts(triangles, colors, materials, uvs=None, maps=None):
    edge1, edge2 = triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0]
    normals = np.cross(edge1, edge2)
    magnitude = np.linalg.norm(normals, axis=1)
    valid = magnitude > AREA_EPS
    normals /= np.where(valid, magnitude, 1)[:, None]
    low, high = triangles.min(axis=1), triangles.max(axis=1)
    order = np.arange(len(triangles))

    def ray_clear(points, direction):
        # Moller-Trumbore intersections against all visible triangles, both faces.
        # Intersections at the tested plane are ignored; every other intersection
        # between the sample and an orthogonal observer occludes the sample.
        cross = np.cross(direction, edge2)
        det = np.einsum("ij,ij->i", edge1, cross)
        usable = np.abs(det) > 1e-12
        inverse = np.zeros_like(det)
        inverse[usable] = 1 / det[usable]
        for point in points:
            start = point - triangles[:, 0]
            u = inverse * np.einsum("ij,ij->i", start, cross)
            q = np.cross(start, edge1)
            v = inverse * (q @ direction)
            distance = inverse * np.einsum("ij,ij->i", edge2, q)
            occupied = (usable & (u >= -1e-7) & (v >= -1e-7)
                        & (u+v <= 1+1e-7) & (distance > PLANE_EPS*3))
            if not occupied.any():
                return True
        return False

    found = []
    for i, triangle in enumerate(triangles):
        if not valid[i]:
            continue
        normal = normals[i]
        # Opposed faces at a legitimate solid boundary aren't the same outward
        # surface. The conflicts in the existing houses are all same-facing.
        if normal[1] < -0.999 and high[i, 1] <= 1e-4:
            continue
        different = ((materials != materials[i]) | (np.max(abs(colors-colors[i]), axis=1) > TINT_EPS))
        candidates = np.where(
            valid & (different | (maps is not None and materials[i] in maps)) & (order > i) & (normals @ normal > 1-1e-8)
            & np.all(high[i]+PLANE_EPS >= low, axis=1)
            & np.all(high+PLANE_EPS >= low[i], axis=1)
        )[0]
        if not len(candidates):
            continue
        distance = np.max(np.abs((triangles[candidates]-triangle[0]) @ normal), axis=1)
        drop = np.argmax(abs(normal))
        keep = np.arange(3) != drop
        for j in candidates[distance < PLANE_EPS]:
            polygon = intersect_triangles(triangle[:, keep], triangles[j][:, keep])
            if len(polygon) < 3:
                continue
            area = polygon_area(polygon) / abs(normal[drop])
            if area <= AREA_EPS:
                continue
            center = np.mean(polygon, axis=0)
            samples = np.array([center] + [(center+v)/2 for v in polygon])
            points = np.zeros((len(samples), 3))
            points[:, keep] = samples
            points[:, drop] = triangle[0, drop] - ((samples-triangle[0, keep]) @ normal[keep])/normal[drop]
            if not different[j]:
                # Require the disagreeing *and* visible witness to be the very same
                # point. Buried trim behind the pavement is not visible from town.
                query = points[:, 1] > PLANE_EPS
                points, samples = points[query], samples[query]
                if not len(points):
                    continue

                def interp(k):
                    projected = triangles[k][:, keep]
                    weights = (samples-projected[0]) @ np.linalg.inv(projected[1:]-projected[0])
                    return uvs[k, 0] + weights @ (uvs[k, 1:]-uvs[k, 0])

                witness = uv_witness(interp(i), interp(j), (pixels(p) for p in maps[materials[i]]))
                points = points[witness]
                if not len(points):
                    continue
            if ray_clear(points, normal) or ray_clear(points, -normal):
                found.append((i, int(j), float(area), points[0]))
    return found


def self_test():
    a = np.array(((0., 1., 0.), (1., 1., 0.), (0., 2., 0.)))
    colors = np.ones((2, 4))
    def count(b):
        return len(conflicts(np.array((a, b)), colors, np.array((0, 1))))
    assert count(a.copy()) == 1
    assert count(a + (0., 0., 0.01)) == 0
    assert count(a + (1., 0., 0.)) == 0  # edge-only contact
    assert count(a[::-1]) == 0  # reversed normal / internal boundary
    grid = np.arange(16*16*3, dtype=np.uint8).reshape(16, 16, 3)
    uv = np.array(((0.25, 0.1), (0.2, 0.3)))
    assert not uv_witness(uv, uv+np.array((1, -2)), [grid]).any()  # repeat-equivalent
    assert not uv_witness(uv, uv+0.1, [grid*0]).any()  # texture constant here
    assert uv_witness(uv, uv+0.1, [grid*0, grid]).all()  # normal map alone differs


def main():
    self_test()
    default = Path(__file__).resolve().parent.parent / "art/town/houses"
    directory = Path(sys.argv[1]) if len(sys.argv) > 1 else default
    paths = sorted(directory.glob("*.gltf"))
    assert paths, f"No house models in {directory}"
    total, triangle_count, area = 0, 0, 0.
    for path in paths:
        geometry = load_geometry(path)
        triangles = geometry[0]
        conflict = conflicts(*geometry)
        total += len(conflict)
        triangle_count += len(triangles)
        area += sum(item[2] for item in conflict)
        print(f"{path.stem}: {len(triangles)} rendered triangles; {len(conflict)} exposed conflicts")
        for i, j, overlap, point in conflict[:3]:
            print(f"  {i}/{j}: {overlap:.6f} m² around {point.round(5)}")
    print(f"{len(paths)} models, {triangle_count} triangles, {total} exposed conflicts ({area:.4f} m²)")
    return int(total != 0)


if __name__ == "__main__":
    raise SystemExit(main())
