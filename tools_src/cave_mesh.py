"""Caves as one skin of rock: rooms and tunnels are carved from a block with a distance field, roughened with
noise, and meshed (marching cubes). Axes are the game's: x east, y up, z south, metres.

A cave is a dict:
- rooms: (x, z, floor, half x, half z, height) domes over a flat floor;
- tunnels: (half width, height, [(x, z, floor), ...]) between them;
- columns: (x, z, radius) of rock left standing from floor to roof;
- mouths: (x, z, way, half width, height) where the hill opens; way is +1 when one walks in toward +z, -1 toward -z.
  A bluff of rock stands around it, to cover the hole in the hill.

Needs numpy, scipy and scikit-image (not Blender). Writes a .glb with vertex color: r = how open the place is
(0 in the cracks), g = how much of it is floor, b = how far in from the mouth.
"""

import json
import struct

import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from skimage.measure import marching_cubes

STEP = 0.5
SHELL = 2.4  # rock kept around the void, so that the skin closes behind the bluff
ROUGH = 0.75
BLUFF = {"side": 9.0, "deep": 8.5, "out": 2.2, "tall": 5.5}  # past the opening's half width; behind; before; over it


def smooth_min(first, second, blend):
    share = np.clip(0.5 + 0.5 * (second - first) / blend, 0.0, 1.0)

    return second * (1 - share) + first * share - blend * share * (1 - share)


def smooth_step(low, high, value):
    share = np.clip((value - low) / (high - low), 0.0, 1.0)

    return share * share * (3 - 2 * share)


class Cave:
    def __init__(self, spec: dict, seed: int):
        self.spec, self.seed = spec, seed
        self.random = np.random.default_rng(seed)
        low, high = self._bounds()
        self.low = np.floor(low / STEP) * STEP
        self.shape = tuple((np.ceil((high - self.low) / STEP).astype(int) + 1).tolist())
        self.x, self.y, self.z = np.meshgrid(*[self.low[axis] + STEP * np.arange(self.shape[axis]) for axis in range(3)], indexing="ij", sparse=False)
        self.x, self.y, self.z = (part.astype(np.float32) for part in (self.x, self.y, self.z))
        self.broad, self.fine = self.noise(3.2), self.noise(1.15)

    def _bounds(self):
        spots = [(x + side * (wide + 5), floor + up * (tall + 5) - 4, z + side * (deep + 5)) for x, z, floor, wide, deep, tall in self.spec["rooms"] for side in (-1, 1) for up in (0, 1)]
        spots += [(x + side * (half + 5), floor + up * (tall + 5) - 4, z + side * (half + 5)) for half, tall, line in self.spec["tunnels"] for x, z, floor in line for side in (-1, 1) for up in (0, 1)]

        for x, z, way, half, tall in self.spec["mouths"]:
            spots += [(x + side * (half + BLUFF["side"] + 4), up, z + way * deep) for side in (-1, 1) for up in (-5, tall + BLUFF["tall"] + 5) for deep in (-BLUFF["out"] - 4, BLUFF["deep"] + 4)]

        return np.min(spots, axis=0), np.max(spots, axis=0)

    def noise(self, wide: float):
        """Soft noise about 0, mostly within -1 to 1; wide is the size of a lump in metres."""
        found = gaussian_filter(self.random.standard_normal(self.shape).astype(np.float32), wide / STEP * 0.6, mode="wrap")

        return np.clip(found / found.std() * 0.55, -1.5, 1.5)

    def rough(self, shell, floor):
        """Lumps, chips and level beds on the walls and the roof; the foot of the walls stays where it was drawn."""
        up = self.y - floor
        beds = np.sin((up / 2.3 + self.broad * 0.5) * 2 * np.pi)
        share = 0.25 + 0.75 * smooth_step(0.2, 2.6, up)

        return shell + share * (ROUGH * self.broad + 0.34 * self.fine + 0.2 * beds)

    def room(self, x, z, floor, wide, deep, tall):
        across = np.sqrt(((self.x - x) / wide) ** 2 + ((self.z - z) / deep) ** 2)
        up = np.maximum(self.y - floor, 0.0) / tall
        shell = ((across**2.6 + up**2.2) ** (1 / 2.4) - 1.0) * min(wide, deep, tall * 1.2)

        return np.maximum(self.rough(shell, floor), floor + 0.07 * self.broad - self.y)

    def tunnel(self, half, tall, line, is_rough=True):
        nearest = np.full(self.shape, 1e9, np.float32)
        floor = np.zeros(self.shape, np.float32)

        for first, second in zip(line, line[1:]):
            along = np.array([second[0] - first[0], second[1] - first[1]])
            share = np.clip(((self.x - first[0]) * along[0] + (self.z - first[1]) * along[1]) / max((along**2).sum(), 1e-6), 0, 1)
            away = np.hypot(self.x - first[0] - share * along[0], self.z - first[1] - share * along[1])
            is_nearer = away < nearest
            nearest = np.where(is_nearer, away, nearest)
            floor = np.where(is_nearer, first[2] + share * (second[2] - first[2]), floor)

        up = np.maximum(self.y - floor, 0.0) / tall
        shell = (((nearest / half) ** 2.8 + up**2.4) ** (1 / 2.6) - 1.0) * min(half, tall)

        return np.maximum(self.rough(shell, floor) if is_rough else shell + 0.25 * self.fine, floor + 0.05 * self.broad - self.y)

    def field(self):
        """(the rock's skin, the void) as distance fields."""
        void = np.full(self.shape, 1e3, np.float32)

        for half, tall, line in self.spec["tunnels"]:
            void = smooth_min(void, self.tunnel(half, tall, line), 0.6)

        for room in self.spec["rooms"]:
            void = smooth_min(void, self.room(*room), 0.8)

        for x, z, radius in self.spec.get("columns", []):
            waist = radius * (1.0 + 0.09 * (np.abs(self.y - self.spec.get("waist", 3.0))) ** 1.25)
            void = np.maximum(void, waist + 0.5 * self.broad + 0.25 * self.fine - np.hypot(self.x - x, self.z - z))

        rock = void - SHELL
        opening = void

        for x, z, way, half, tall in self.spec["mouths"]:
            deep = (self.z - z) * way
            side = np.abs(self.x - x)
            top = tall + BLUFF["tall"] - 0.028 * side**2 + 0.35 * np.minimum(deep, 4.0)
            bluff = np.maximum.reduce([side - half - BLUFF["side"], -BLUFF["out"] - deep + 0.035 * side**2 - 0.16 * self.y, deep - BLUFF["deep"], self.y - top])
            bluff = bluff + 1.15 * self.broad + 0.45 * self.fine + 0.25 * np.sin((self.y / 2.6 + self.broad * 0.4) * 2 * np.pi)
            rock = np.minimum(rock, bluff)
            opening = np.minimum(opening, self.tunnel(half, tall, [(x, z - way * 7.0, 0.0), (x, z + way * 5.0, 0.0)], False))

        self.void, self.opening = void, opening

        return np.maximum(rock, -opening)

    def at(self, volume, points):
        return map_coordinates(volume, ((points - self.low) / STEP).T, order=1, mode="nearest")

    def skin(self):
        solid = self.field()
        points, faces, _, _ = marching_cubes(solid, 0.0, spacing=(STEP,) * 3)
        points = points + self.low
        middles = points[faces].mean(axis=1)
        is_wall = self.at(self.opening, middles) < 0.7  # the skin of the void, not the far side of the shell
        is_bluff = np.zeros(len(middles), bool)

        for x, z, way, half, tall in self.spec["mouths"]:
            deep = (middles[:, 2] - z) * way
            is_bluff |= (np.abs(middles[:, 0] - x) < half + BLUFF["side"] + 3) & (deep < BLUFF["deep"] - 0.5) & (deep > -BLUFF["out"] - 4) & (middles[:, 1] > -2.0)

        faces = faces[is_wall | is_bluff]
        used, faces = np.unique(faces, return_inverse=True)
        points, faces = points[used], faces.reshape(-1, 3)
        slope = np.stack([self.at(part, points) for part in np.gradient(solid, STEP)], axis=-1)
        normals = slope / np.maximum(np.linalg.norm(slope, axis=1, keepdims=True), 1e-6)
        corner = points[faces]
        facing = np.cross(corner[:, 1] - corner[:, 0], corner[:, 2] - corner[:, 0])
        is_turned = (facing * normals[faces].mean(axis=1)).sum(axis=1) < 0
        faces[is_turned] = faces[is_turned][:, ::-1]
        open_air = np.zeros(len(points))

        for reach in (0.8, 1.8, 3.4):
            open_air += np.clip(self.at(solid, points + normals * reach) / reach, 0, 1) / 3

        inside = np.ones(len(points))

        for x, z, way, half, tall in self.spec["mouths"]:
            inside = np.minimum(inside, smooth_step(0.5, 13.0, np.where((points[:, 2] - z) * way < 0, 0, np.hypot(points[:, 0] - x, points[:, 2] - z))))

        color = np.stack([np.clip(open_air * 1.15, 0, 1), smooth_step(0.6, 0.85, normals[:, 1]), inside, np.ones(len(points))], axis=-1)

        return points, normals, color, faces


def write_glb(path: str, meshes: dict) -> None:
    """meshes: name -> (points, normals, color, faces). A name ending in -col brings its own collision."""
    blob, views, accessors, nodes, shown = b"", [], [], [], []

    def put(data, target, kind, component, bounds=False):
        nonlocal blob
        blob += b"\0" * (-len(blob) % 4)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": data.nbytes, "target": target})
        entry = {"bufferView": len(views) - 1, "componentType": component, "count": len(data) if kind != "SCALAR" else data.size, "type": kind}
        if component == 5121:
            entry["normalized"] = True
        if bounds:
            entry["min"], entry["max"] = data.min(axis=0).tolist(), data.max(axis=0).tolist()
        blob += data.tobytes()
        accessors.append(entry)

        return len(accessors) - 1

    for name, (points, normals, color, faces) in meshes.items():
        parts = {
            "POSITION": put(points.astype(np.float32), 34962, "VEC3", 5126, True),
            "NORMAL": put(normals.astype(np.float32), 34962, "VEC3", 5126),
            "COLOR_0": put((color * 255).astype(np.uint8), 34962, "VEC4", 5121),
        }
        index = put(faces.astype(np.uint32).reshape(-1), 34963, "SCALAR", 5125)
        shown.append({"name": name, "primitives": [{"attributes": parts, "indices": index}]})
        nodes.append({"name": name, "mesh": len(shown) - 1})

    blob += b"\0" * (-len(blob) % 4)
    head = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": shown, "buffers": [{"byteLength": len(blob)}], "bufferViews": views, "accessors": accessors}
    text = json.dumps(head).encode()
    text += b" " * (-len(text) % 4)

    with open(path, "wb") as out:
        out.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)))
        out.write(struct.pack("<II", len(text), 0x4E4F534A) + text)
        out.write(struct.pack("<II", len(blob), 0x004E4942) + blob)


def split(skin, size: float) -> dict:
    """The skin in square pieces, so that the engine draws only the ones in view."""
    points, normals, color, faces = skin
    cells = np.floor(points[faces].mean(axis=1)[:, [0, 2]] / size).astype(int)
    found = {}

    for cell in np.unique(cells, axis=0):
        mine = faces[(cells == cell).all(axis=1)]
        used, again = np.unique(mine, return_inverse=True)
        found[f"rock_{len(found)}-col"] = (points[used], normals[used], color[used], again.reshape(-1, 3))

    return found
