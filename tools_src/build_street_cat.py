"""The cats of Glasshaven's gutter (features/town/street_cat.gd), sculpted here: a distance field of round parts melted
together, skinned with marching cubes, the coat painted in vertex colour. Three pieces: one sitting, one lying curled
on its feet, and the head, which turns by itself.

Axes are the game's: x to its left, y up, z to the front, metres. Colour alpha: 1 on the body, down to 0 at the tip of
the tail, for the sway (art/shaders/street_cat.gdshader). Needs numpy and scikit-image.
Usage: python3 tools_src/build_street_cat.py art/town
"""

import json
import struct
import sys
from pathlib import Path

import numpy as np
from skimage.measure import marching_cubes

STEP = 0.0062
NECK = {"sit": (0.0, 0.335, 0.075), "loaf": (0.0, 0.2, 0.165)}


def melt(first, second, blend):
    share = np.clip(0.5 + 0.5 * (second - first) / blend, 0.0, 1.0)

    return second * (1 - share) + first * share - blend * share * (1 - share)


def limb(points, start, end, thick, thin):
    """A round cone from start to end."""
    start, end = np.array(start), np.array(end)
    way = end - start
    share = np.clip(((points - start) @ way) / (way @ way), 0.0, 1.0)

    return np.linalg.norm(points - start - share[..., None] * way, axis=-1) - (thick + (thin - thick) * share)


def egg(points, middle, half):
    scaled = np.linalg.norm((points - np.array(middle)) / np.array(half), axis=-1)

    return (scaled - 1.0) * min(half)


def chain(points, spots, thick, thin):
    """A tail: the distance and how far along it (0 to 1) the nearest part is."""
    away, along = np.full(points.shape[:-1], 9.0), np.zeros(points.shape[:-1])

    for index in range(len(spots) - 1):
        first, last = index / (len(spots) - 1), (index + 1) / (len(spots) - 1)
        here = limb(points, spots[index], spots[index + 1], thick + (thin - thick) * first, thick + (thin - thick) * last)
        along = np.where(here < away, (first + last) * 0.5, along)
        away = np.minimum(away, here)

    return away, along


def mirrored(points):
    return np.concatenate([np.abs(points[..., :1]), points[..., 1:]], axis=-1)


def sit(points):
    both = mirrored(points)
    away = egg(points, (0.0, 0.135, -0.05), (0.098, 0.125, 0.115))
    away = melt(away, limb(points, (0.0, 0.17, -0.02), (0.0, 0.3, 0.055), 0.088, 0.062), 0.05)
    away = melt(away, egg(points, (0.0, 0.225, 0.072), (0.06, 0.075, 0.045)), 0.04)  # the chest
    away = melt(away, limb(points, (0.0, 0.29, 0.05), NECK["sit"], 0.058, 0.05), 0.03)
    away = melt(away, egg(both, (0.083, 0.085, -0.03), (0.046, 0.078, 0.092)), 0.022)  # the haunches
    away = melt(away, limb(both, (0.09, 0.022, 0.0), (0.082, 0.02, 0.08), 0.024, 0.021), 0.014)
    away = melt(away, limb(both, (0.043, 0.2, 0.07), (0.034, 0.03, 0.095), 0.031, 0.02), 0.022)
    away = melt(away, egg(both, (0.034, 0.018, 0.112), (0.022, 0.018, 0.031)), 0.012)
    tail, along = chain(points, [(0.02, 0.05, -0.14), (0.08, 0.03, -0.17), (0.15, 0.028, -0.13), (0.175, 0.028, -0.05), (0.165, 0.028, 0.03), (0.14, 0.03, 0.09), (0.1, 0.034, 0.13)], 0.024, 0.017)

    return melt(away, tail, 0.012), np.where(tail < away, along, 0.0)


def loaf(points):
    both = mirrored(points)
    away = egg(points, (0.0, 0.1, -0.03), (0.112, 0.098, 0.2))
    away = melt(away, egg(both, (0.072, 0.075, -0.1), (0.055, 0.07, 0.09)), 0.03)
    away = melt(away, egg(points, (0.0, 0.12, 0.09), (0.082, 0.085, 0.085)), 0.05)
    away = melt(away, limb(points, (0.0, 0.14, 0.1), NECK["loaf"], 0.065, 0.052), 0.04)
    away = melt(away, limb(both, (0.055, 0.025, 0.07), (0.04, 0.022, 0.165), 0.028, 0.022), 0.02)
    tail, along = chain(points, [(0.03, 0.045, -0.21), (0.1, 0.03, -0.21), (0.155, 0.026, -0.14), (0.165, 0.026, -0.05), (0.15, 0.026, 0.04), (0.125, 0.028, 0.1)], 0.024, 0.017)

    return melt(away, tail, 0.012), np.where(tail < away, along, 0.0)


def head(points):
    """Its origin is where it meets the neck."""
    both = mirrored(points)
    away = egg(points, (0.0, 0.042, 0.028), (0.068, 0.058, 0.06))
    away = melt(away, egg(both, (0.03, 0.026, 0.05), (0.03, 0.026, 0.026)), 0.02)  # the cheeks
    away = melt(away, egg(points, (0.0, 0.024, 0.084), (0.026, 0.02, 0.024)), 0.014)  # the muzzle
    away = melt(away, egg(points, (0.0, 0.006, 0.078), (0.017, 0.012, 0.018)), 0.012)
    ear = limb(both, (0.036, 0.082, 0.022), (0.052, 0.135, 0.016), 0.026, 0.004)
    ear = np.maximum(ear, -(limb(both, (0.036, 0.086, 0.043), (0.051, 0.13, 0.034), 0.02, 0.004)))  # the cup of it

    return melt(away, ear, 0.01), np.zeros(points.shape[:-1])


def bands(points, along, piece):
    """The coat, as shares: x how dark the stripe, y how white."""
    x, y, z = points.T
    line = np.where(along > 0.0, along * 5.5, (z * 11.0 + np.abs(x) * 3.0 + 0.55 * np.sin(y * 34.0 + x * 9.0)))
    stripe = np.clip(np.sin(line * np.pi * 2.0) * 2.0 - 0.7, 0.0, 1.0)

    if piece == "head":
        crown = np.clip((y - 0.06) / 0.02, 0.0, 1.0) * np.clip((z + 0.02) / 0.03, 0.0, 1.0)
        stripe = np.clip(np.cos(x * 210.0) * 2.0 - 0.6, 0.0, 1.0) * crown
        cheek = np.clip(np.sin((y + np.abs(x) * 0.6) * 190.0) * 2.0 - 0.8, 0.0, 1.0) * np.clip((np.abs(x) - 0.045) / 0.01, 0.0, 1.0)
        stripe = np.maximum(stripe, cheek)
        white = np.clip((0.034 - y) / 0.01, 0.0, 1.0) * np.clip((z - 0.03) / 0.03, 0.0, 1.0)
    else:
        bib = 0.05 - 0.13 * np.abs(y - 0.235) + 0.005 * np.sin(y * 95.0 + x * 60.0)
        white = np.clip((z - 0.075 + 0.25 * np.abs(x)) / 0.02, 0.0, 1.0) * np.clip((bib - np.abs(x)) / 0.012, 0.0, 1.0)
        white *= np.clip(((0.14 if piece == "loaf" else 0.4) - y) / 0.02, 0.0, 1.0)
        white = np.maximum(white, np.clip((0.045 - y) / 0.015, 0.0, 1.0) * (along <= 0.0))

    return stripe * (1.0 - white), white


def skin(piece, shape, low, high, step=STEP):
    axes = [np.arange(low[axis], high[axis], step) for axis in range(3)]
    grid = np.stack(np.meshgrid(*axes, indexing="ij"), axis=-1)
    away = shape(grid)[0]
    points, faces, _, _ = marching_cubes(away, 0.0, spacing=(step,) * 3)
    points += np.array(low)
    nudge = 0.002
    normals = np.stack([shape(points + nudge * np.eye(3)[axis])[0] - shape(points - nudge * np.eye(3)[axis])[0] for axis in range(3)], axis=-1)
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-9)
    corner = points[faces]
    is_turned = (np.cross(corner[:, 1] - corner[:, 0], corner[:, 2] - corner[:, 0]) * normals[faces].mean(axis=1)).sum(axis=1) > 0
    faces[is_turned] = faces[is_turned][:, ::-1]  # Godot reads glTF's front faces, counter clockwise
    faces = faces[:, ::-1]
    along = shape(points)[1]
    stripe, white = bands(points, along, piece)
    # Red the stripe, green the white, blue how shut in the place is.
    open_air = np.clip(shape(points + normals * 0.035)[0] / 0.035, 0.0, 1.0)
    colour = np.stack([stripe, white, 0.45 + 0.55 * open_air, 1.0 - along], axis=-1)

    return points.astype(np.float32), normals.astype(np.float32), np.clip(colour * 255.0, 0, 255).astype(np.uint8), faces.astype(np.uint32)


def save(path, points, normals, colour, faces):
    blobs = [points.tobytes(), normals.tobytes(), colour.tobytes(), faces.tobytes()]
    views, start = [], 0

    for index, blob in enumerate(blobs):
        views.append({"buffer": 0, "byteOffset": start, "byteLength": len(blob), "target": 34963 if index == 3 else 34962})
        start += len(blob)

    document = {
        "asset": {"version": "2.0", "generator": "build_street_cat.py"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"name": path.stem, "mesh": 0}],
        "meshes": [{"name": path.stem, "primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "COLOR_0": 2}, "indices": 3}]}],
        "accessors": [
            {"bufferView": 0, "componentType": 5126, "count": len(points), "type": "VEC3", "min": points.min(axis=0).tolist(), "max": points.max(axis=0).tolist()},
            {"bufferView": 1, "componentType": 5126, "count": len(points), "type": "VEC3"},
            {"bufferView": 2, "componentType": 5121, "normalized": True, "count": len(points), "type": "VEC4"},
            {"bufferView": 3, "componentType": 5125, "count": faces.size, "type": "SCALAR"},
        ],
        "bufferViews": views,
        "buffers": [{"byteLength": start}],
    }
    text = json.dumps(document).encode()
    text += b" " * (-len(text) % 4)
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + start) + struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", start, b"BIN\0") + b"".join(blobs))
    print(path.name, len(points), "points", len(faces), "triangles")


if __name__ == "__main__":
    folder = Path(sys.argv[1])
    save(folder / "cat_sit.glb", *skin("sit", sit, (-0.16, -0.01, -0.24), (0.24, 0.42, 0.18)))
    save(folder / "cat_loaf.glb", *skin("loaf", loaf, (-0.16, -0.01, -0.28), (0.24, 0.3, 0.24)))
    save(folder / "cat_head.glb", *skin("head", head, (-0.1, -0.04, -0.06), (0.1, 0.16, 0.13), 0.0044))
