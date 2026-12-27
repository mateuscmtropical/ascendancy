"""Builds the loose boulder of the wilds (art/wilds/boulder.gltf, .bin and T_Boulder.png).

Broken blocks leaning on each other, cut by flat planes, wearing the same carved rock as the cliffs
(art/wilds/T_CliffSkin.png, from bake_cliff_skin.py). The upper three quarters of the texture are the
sides, the lower quarter is the mossy stone of the faces that look at the sky; both repeat sideways.
Run: python tools_src/build_boulder.py <T_CliffSkin.png> <output folder> (numpy and Pillow only).
"""

import json
import sys
from itertools import combinations
from pathlib import Path

import numpy as np
from PIL import Image

SIZE = 1024
# Metres of boulder across the texture, and the share of its height given to the sides.
METRES = 4.6
SIDES = 0.75
# Faces that look up more than this wear the mossy stone.
SKYWARD = 0.84
DARK = np.array([0.33, 0.34, 0.39])
LIGHT = np.array([0.65, 0.64, 0.61])
WORN = np.array([0.8, 0.78, 0.72])
MOSS = np.array([0.38, 0.51, 0.18])
# Blocks: centre, half size, lean (degrees around x and z), turn, seed.
BLOCKS = [
    ((-0.25, 0.62, 0.25), (1.2, 1.15, 1.0), (7.0, -11.0), 14.0, 3),
    ((0.95, 0.22, -0.35), (0.62, 0.62, 0.72), (-14.0, 16.0), 52.0, 8),
    ((-0.95, 0.12, -0.72), (0.5, 0.42, 0.42), (12.0, 9.0), 33.0, 21),
    ((0.75, 0.0, 1.12), (0.42, 0.3, 0.5), (4.0, -8.0), 70.0, 5),
]


def planes_of(half, rng):
    """A box with its corners and edges broken off: (normal, distance) of each cut."""
    cuts = []
    for axis in range(3):
        for side in (-1.0, 1.0):
            normal = rng.normal(0.0, 0.13, 3)
            normal[axis] = side
            cuts.append((normal, half[axis] * rng.uniform(0.88, 1.0)))
    for _ in range(9):
        normal = rng.normal(size=3)
        normal[1] = abs(normal[1]) * 0.8 - 0.1
        normal /= np.linalg.norm(normal)
        corner = np.abs(normal) @ np.array(half)
        cuts.append((normal, corner * rng.uniform(0.66, 0.84)))
    return [(n / np.linalg.norm(n), d / np.linalg.norm(n)) for n, d in cuts]


def faces_of(cuts):
    """The faces of the block the cuts leave: [normal, corners in order]."""
    normals = np.array([n for n, _ in cuts])
    reach = np.array([d for _, d in cuts])
    corners = [[] for _ in cuts]
    for three in combinations(range(len(cuts)), 3):
        system = normals[list(three)]
        if abs(np.linalg.det(system)) < 1e-6:
            continue
        point = np.linalg.solve(system, reach[list(three)])
        if np.all(normals @ point <= reach + 1e-6):
            for index in three:
                corners[index].append(point)
    for normal, found in zip(normals, corners):
        if len(found) < 3:
            continue
        found = np.array(found)
        middle = found.mean(0)
        across = np.cross(normal, [0.0, 1.0, 0.0] if abs(normal[1]) < 0.9 else [1.0, 0.0, 0.0])
        across /= np.linalg.norm(across)
        up = np.cross(normal, across)
        order = np.argsort(np.arctan2((found - middle) @ up, (found - middle) @ across))
        yield normal, found[order]


def turned(lean, turn):
    a, b, c = np.radians([lean[0], lean[1], turn])
    about_x = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])
    about_z = np.array([[np.cos(b), -np.sin(b), 0], [np.sin(b), np.cos(b), 0], [0, 0, 1]])
    about_y = np.array([[np.cos(c), 0, np.sin(c)], [0, 1, 0], [-np.sin(c), 0, np.cos(c)]])
    return about_y @ about_x @ about_z


def placed_cuts(centre, cuts, spin):
    return [(spin @ n, d + (spin @ n) @ centre) for n, d in cuts]


def broken_faces(block, centre, half, cuts, spin):
    """Cut into the four original solids. Keep their feet interlocked: a free-standing
    slice can look right in an AABB and still hang above the real hillside.
    """
    if block == 0:
        # Two different fracture planes, in boulder space. The old crown remains walkable.
        shaped = placed_cuts(centre, cuts, spin) + [
            (np.array([0.40, 0.41, 1.0]), 1.68),
            (np.array([0.85, 0.32, 0.52]), 1.33),
        ]
    elif block == 1:
        # Long toe becomes a raking buttress, not a second upright block.
        shaped = placed_cuts(centre, cuts, spin) + [(np.array([0.71, 1.15, 0.28]), 0.95)]
    else:
        # Oblique break in each small chip's own frame; keep the original buried hull.
        chip = np.array([0.38, 0.95, -0.21])
        shaped = placed_cuts(centre, cuts + [(chip, 0.70 * half[1])], spin)
    return faces_of(shaped)


def broad_edges(faces, tolerance):
    """Drop tiny bevels left by near-coincident clip planes. Share a representative
    across neighboring faces so a chipped ridge never opens up; keep the highest corner.
    """
    faces = list(faces)
    positions = np.vstack([poly for _, poly in faces])
    # Do not move vertices of the central landing cap when cleaning tiny neighbouring bevels.
    crown = positions[(positions[:, 1] > 1.4) & (np.linalg.norm(positions[:, [0, 2]], axis=1) < 1.10)]
    anchors = list(np.unique(crown, axis=0))
    for p in positions[np.argsort(-positions[:, 1], kind="stable")]:
        if not any(np.linalg.norm(anchor - p) <= tolerance for anchor in anchors):
            anchors.append(p)
    for normal, poly in faces:
        edge = []
        for p in poly:
            near = min(anchors, key=lambda q: np.linalg.norm(q - p))
            if not any(np.array_equal(q, near) for q in edge):
                edge.append(near)
        if len(edge) >= 3:
            yield normal, np.array(edge)


def build():
    points, normals, spots, triangles = [], [], [], []
    for block, (centre, half, lean, turn, seed) in enumerate(BLOCKS):
        rng = np.random.default_rng(seed)
        spin = turned(lean, turn)
        cuts = planes_of(half, rng)
        faces = broken_faces(block, centre, half, cuts, spin)
        for normal, corners in broad_edges(faces, 0.1):
            normal = normal / np.linalg.norm(normal)
            if normal[1] < -0.7 or corners[:, 1].max() < -0.2:
                continue
            is_sky = normal[1] > SKYWARD
            across = np.cross([0.0, 1.0, 0.0], normal) if not is_sky else np.array([1.0, 0.0, 0.0])
            across /= np.linalg.norm(across)
            along = np.cross(normal, across)
            # Keep broad fracture faces legible from the path; the existing atlas supplies
            # mineral marks, not the silhouette. Only nearly horizontal shelves get a moss cap.
            scale = METRES if is_sky else METRES * 1.12
            u = corners @ across / scale + rng.random()
            v = corners @ along / scale
            low, high = (0.0, SIDES) if not is_sky else (SIDES, 1.0)
            room = (high - low) - 0.03 - np.ptp(v)
            # A face taller than its band is squeezed into it.
            if room < 0.0:
                v *= ((high - low) - 0.03) / np.ptp(v)
                room = 0.0
            v = low + 0.015 + rng.random() * room + (v.max() - v)
            first = len(points)
            points += list(corners)
            normals += [normal] * len(corners)
            spots += list(np.stack([u, v], -1))
            triangles += [(first, first + i, first + i + 1) for i in range(1, len(corners) - 1)]
    points, normals = np.array(points, "<f4"), np.array(normals, "<f4")
    triangles = np.array(triangles)
    # Every triangle turns the way its face looks.
    a, b, c = (points[triangles[:, i]] for i in range(3))
    is_back = np.einsum("ij,ij->i", np.cross(b - a, c - a), normals[triangles[:, 0]]) < 0.0
    triangles[is_back] = triangles[is_back][:, ::-1]
    return points, normals, np.array(spots, "<f4"), triangles.astype("<u2")


def ramp(low, high, value):
    share = np.clip((value - low) / (high - low), 0.0, 1.0)
    return share * share * (3.0 - 2.0 * share)


def paint(skin_path):
    skin = Image.open(skin_path).resize((SIZE, SIZE), Image.LANCZOS)
    skin = np.asarray(skin).astype(float) / 255.0
    tone, moss = skin[..., 0:1], skin[..., 1:2]
    light = (skin[..., 3:4] - 0.5) * 0.35 + (0.5 - skin[..., 2:3]) * 0.08
    stone = DARK + (LIGHT - DARK) * ramp(0.12, 0.56, tone) + (WORN - LIGHT) * ramp(0.52, 0.8, tone)
    stone = stone * (1.0 + light)
    sides = stone + (MOSS * (0.6 + tone * 0.6) - stone) * moss * 0.75
    rows = int(SIZE * SIDES)
    # The top: grown over with moss, the stone only shows on its highest ridges.
    top = stone[: SIZE - rows] * 1.08
    spread = np.asarray(Image.fromarray((moss[..., 0] * 255).astype(np.uint8)).resize((64, 64), Image.BOX).resize((SIZE, SIZE), Image.BICUBIC))
    spread = ramp(-0.12, 0.12, spread[: SIZE - rows, :, None] / 255.0 + (0.5 - tone[: SIZE - rows]) * 0.5)
    top = top + (MOSS * (0.75 + tone[: SIZE - rows] * 0.6) - top) * spread * 0.94
    sides[rows:] = top
    return Image.fromarray((np.clip(sides, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8))


def main():
    folder = Path(sys.argv[2])
    points, normals, spots, triangles = build()
    parts = [points.tobytes(), normals.tobytes(), spots.tobytes(), triangles.tobytes()]
    views, start = [], 0
    for part, target in zip(parts, (34962, 34962, 34962, 34963)):
        views.append({"buffer": 0, "byteOffset": start, "byteLength": len(part), "target": target})
        start += len(part)
    count = len(points)
    document = {
        "asset": {"version": "2.0", "generator": "tools_src/build_boulder.py"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"mesh": 0, "name": "Boulder"}],
        "meshes": [{"name": "Boulder", "primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2}, "indices": 3, "material": 0}]}],
        "materials": [{"name": "Boulder", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0, "roughnessFactor": 1}}],
        "textures": [{"sampler": 0, "source": 0}],
        "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}],
        "images": [{"uri": "T_Boulder.png"}],
        "accessors": [
            {"bufferView": 0, "componentType": 5126, "count": count, "type": "VEC3", "min": points.min(0).tolist(), "max": points.max(0).tolist()},
            {"bufferView": 1, "componentType": 5126, "count": count, "type": "VEC3"},
            {"bufferView": 2, "componentType": 5126, "count": count, "type": "VEC2"},
            {"bufferView": 3, "componentType": 5123, "count": triangles.size, "type": "SCALAR"},
        ],
        "bufferViews": views,
        "buffers": [{"uri": "boulder.bin", "byteLength": start}],
    }
    (folder / "boulder.bin").write_bytes(b"".join(parts))
    (folder / "boulder.gltf").write_text(json.dumps(document, indent=1))
    paint(sys.argv[1]).save(folder / "T_Boulder.png", optimize=True)
    print(count, "corners,", len(triangles), "triangles", points.min(0), points.max(0))


if __name__ == "__main__":
    main()
