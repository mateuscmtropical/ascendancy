"""Geometry for the built places of floor 1 (Glasshaven first): stones, beams, tiles and sheets gathered in numpy arrays,
painted per vertex (tint, dirt, moss, traced occlusion) and written straight to glTF. Thousands of loose stones and tiles
per building are too slow as Blender objects, so nothing here touches bpy: only mathutils' ray tree.

Axes here: x east, y north, z up, metres. The file is Godot's (x, up, -north)."""

import hashlib
import json
import math
import random
import struct
from pathlib import Path

import numpy as np
import bpy  # noqa: F401  (mathutils comes with it)
from mathutils import Vector
from mathutils.bvhtree import BVHTree

PROJECT_DIR = Path(__file__).resolve().parent.parent
OUTPUT_DIR = PROJECT_DIR / "art" / "glasshaven"
WOOD_REPEAT = 1.6
WOOD_BAND = (0.73, 0.97)  # light planks of T_WoodTrim
DARK_BAND = (0.43, 0.66)
AO_RAYS = 14
AO_REACH = 3.2
AO_FLOOR = 0.36

# our key -> (material name in the file, .tres, has UVs, takes dirt and moss, casts occlusion)
MATERIALS = {
    "stone": ("M_haven_stone", "haven_stone", False, True, True),
    "paving": ("M_haven_paving", "haven_paving", False, True, True),
    "plaster": ("M_haven_plaster", "haven_plaster", False, True, True),
    "tile": ("M_haven_tile", "haven_tile", False, False, True),
    "wood": ("M_camp_wood", "camp_wood", True, False, True),
    "iron": ("M_camp_iron", "camp_iron", False, False, True),
    "cloth": ("M_barrow_cloth", "barrow_cloth", False, False, True),
    "straw": ("M_westfold_straw", "westfold_straw", False, False, True),
    "fabric": ("M_haven_fabric", "haven_fabric", False, False, True),
    "ware": ("M_haven_ware", "haven_ware", False, False, True),
    "steel": ("M_haven_steel", "haven_steel", False, False, True),
    "leaf": ("M_haven_leaf", "haven_leaf", False, False, False),
    "lawn": ("M_haven_lawn", "haven_lawn", False, False, True),
    "glass": ("M_TownGlass", "window_glass", False, False, True),
    "color_glass": ("M_haven_glass", "haven_glass", False, False, False),
    "lantern": ("M_FarmLantern", "lantern_glass", False, False, False),
    "link": ("M_westfold_iron", "westfold_iron", False, False, True),
    "ember": ("M_camp_ember", "camp_ember", False, False, False),
    "prop": ("M_haven_prop", "haven_prop", True, False, False),
}
# What each part of a joined prop is made of: the alpha of its corners tells art/shaders/haven_prop.gdshader.
KINDS = ("wood", "fabric", "ware", "iron", "stone", "leaf", "lantern", "ember")
GLOWING = ("color_glass", "lantern", "ember", "glass")


def srgb(hex_color: str) -> np.ndarray:
    return np.array([(int(hex_color[index:index + 2], 16) / 255.0) ** 2.2 for index in (0, 2, 4)])


MOSS = srgb("6E8A3C")
DIRT = srgb("7A6246")


def unit(vector) -> np.ndarray:
    vector = np.asarray(vector, dtype=float)

    return vector / max(np.linalg.norm(vector), 1e-9)


def smooth_step(low: float, high: float, value):
    share = np.clip((value - low) / (high - low), 0.0, 1.0)

    return share * share * (3.0 - 2.0 * share)


def noise(points: np.ndarray, scale: float, seed: int = 0) -> np.ndarray:
    """Smooth value noise over points, 0 to 1."""
    spot = points * scale + 1000.0
    cell = np.floor(spot).astype(np.int64)
    share = spot - cell
    share = share * share * (3.0 - 2.0 * share)
    total = np.zeros(len(points))

    for corner in range(8):
        offset = np.array([corner & 1, corner >> 1 & 1, corner >> 2])
        at = cell + offset
        mixed = (at[:, 0] * 73856093 ^ at[:, 1] * 19349663 ^ at[:, 2] * 83492791 ^ seed * 2654435) & 0x7FFFFFFF
        mixed = (mixed ^ mixed >> 13) * 1274126177 & 0x7FFFFFFF
        weight = np.prod(np.where(offset == 1, share, 1.0 - share), axis=1)
        total += weight * (mixed % 10007) / 10007.0

    return total


def _block_template() -> tuple:
    """24 corners (axis, signs) and the triangles of a box whose edges are cut: every corner keeps the normal of its own
    side, so the cut edges shade round."""
    corners = [(axis, signs) for axis in range(3) for signs in [(a, b, c) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)]]
    number = {corner: index for index, corner in enumerate(corners)}
    polygons = []

    for axis in range(3):
        first, second = [other for other in range(3) if other != axis]

        for sign in (-1, 1):
            ring = []

            for one, two in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                signs = [0, 0, 0]
                signs[axis], signs[first], signs[second] = sign, one, two
                ring.append(number[(axis, tuple(signs))])

            polygons.append(ring)

        for one, two in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            low, high = [0, 0, 0], [0, 0, 0]
            low[axis], high[axis] = -1, 1
            low[first] = high[first] = one
            low[second] = high[second] = two
            polygons.append([number[(first, tuple(low))], number[(second, tuple(low))], number[(second, tuple(high))], number[(first, tuple(high))]])

    for signs in [(a, b, c) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)]:
        polygons.append([number[(axis, signs)] for axis in range(3)])

    points = np.array([[signs[part] * (1.0 if part == axis else 0.8) for part in range(3)] for axis, signs in corners])
    triangles = []

    for ring in polygons:
        spots = points[ring]
        normal = np.cross(spots[1] - spots[0], spots[2] - spots[0])
        ring = ring if normal @ spots.mean(axis=0) > 0 else ring[::-1]
        triangles += [[ring[0], ring[step], ring[step + 1]] for step in range(1, len(ring) - 1)]

    return np.array([axis for axis, _signs in corners]), np.array([signs for _axis, signs in corners], dtype=float), np.array(triangles)


BLOCK_AXES, BLOCK_SIGNS, BLOCK_TRIANGLES = _block_template()
BLOCK_NORMALS = np.eye(3)[BLOCK_AXES] * BLOCK_SIGNS


class Mesh:
    """One model of the place. `detail` False builds the far version: same silhouette, nothing small."""

    def __init__(self, name: str, detail: bool = True, base=0.0, is_joined: bool = False) -> None:
        self.name = name
        self.is_joined = is_joined  # one surface for the whole model: one draw for all its copies
        self.detail = detail
        self.random = random.Random(name.replace("_far", ""))
        self.layers = {}
        self.solids = []
        self.grounds = []
        self.frame = np.eye(4)
        self.base = base  # height of the ground under it, a number or a function of (x, y) arrays

    # ---------- gathering ----------

    def add(self, key: str, points, normals, triangles, color, uv=None) -> None:
        points = np.asarray(points, dtype=float) @ self.frame[:3, :3].T + self.frame[:3, 3]
        normals = np.asarray(normals, dtype=float) @ self.frame[:3, :3].T
        layer = self.layers.setdefault(key, {"points": [], "normals": [], "colors": [], "uvs": [], "triangles": [], "count": 0})
        colors = np.broadcast_to(np.asarray(color, dtype=float), (len(points), 3))
        layer["points"].append(points)
        layer["normals"].append(normals)
        layer["colors"].append(colors)
        layer["uvs"].append(np.zeros((len(points), 2)) if uv is None else np.asarray(uv, dtype=float))
        layer["triangles"].append(np.asarray(triangles, dtype=np.int64) + layer["count"])
        layer["count"] += len(points)

    def place(self, x: float, y: float, z: float, turn: float = 0.0) -> None:
        """What follows is drawn from this spot, turned `turn` degrees (seen from above, against the clock)."""
        angle = math.radians(turn)
        self.frame = np.eye(4)
        self.frame[:2, :2] = [[math.cos(angle), -math.sin(angle)], [math.sin(angle), math.cos(angle)]]
        self.frame[:3, 3] = (x, y, z)

    def world(self, point) -> np.ndarray:
        return self.frame[:3, :3] @ np.asarray(point, dtype=float) + self.frame[:3, 3]

    def tone(self, color, spread: float = 0.12, hue: float = 0.03) -> np.ndarray:
        shade = 1.0 + self.random.uniform(-spread, spread)
        warm = self.random.uniform(-hue, hue)

        return np.clip(np.asarray(color) * shade * np.array([1.0 + warm, 1.0, 1.0 - warm]), 0.0, 1.0)

    # ---------- shapes ----------

    def polygon(self, key: str, points, color, uv=None) -> None:
        """Flat convex polygon, corners against the clock seen from outside."""
        points = np.asarray(points, dtype=float)
        normal = unit(sum(np.cross(points[step] - points[0], points[step + 1] - points[0]) for step in range(1, len(points) - 1)))
        self.add(key, points, np.tile(normal, (len(points), 1)), [[0, step, step + 1] for step in range(1, len(points) - 1)], color, uv)

    def block(self, key: str, center, size, color, bevel: float = 0.03, axes=None, dark: bool = False, band: tuple | None = None) -> None:
        """Box with cut edges. axes: its x, y and z directions as rows; wood grain runs along x. band: part of the wood
        sheet to use, from low to high."""
        half = np.asarray(size, dtype=float) * 0.5
        bevel = min(bevel, half.min() * 0.6)
        local = BLOCK_SIGNS * (half - np.where(np.eye(3)[BLOCK_AXES] == 1, 0.0, bevel))
        turn = np.eye(3) if axes is None else np.asarray(axes)
        uv = None

        if MATERIALS[key][2]:
            low, high = band or (DARK_BAND if dark else WOOD_BAND)
            start = self.random.random()
            across = np.where(BLOCK_AXES == 1, local[:, 2] / max(half[2], 1e-6), local[:, 1] / max(half[1], 1e-6))
            uv = np.stack([start + local[:, 0] / WOOD_REPEAT, low + (across * 0.5 + 0.5) * (high - low)], axis=1)

        triangles = BLOCK_TRIANGLES if np.linalg.det(turn) > 0 else BLOCK_TRIANGLES[:, ::-1]
        self.add(key, local @ turn + np.asarray(center, dtype=float), BLOCK_NORMALS @ turn, triangles, color, uv)

    def beam(self, start, end, width: float, thick: float, color, up=(0.0, 0.0, 1.0), key: str = "wood", bevel: float = 0.025, dark: bool = False) -> None:
        """Squared timber from start to end; `width` lies across, `thick` along `up`."""
        start, end = np.asarray(start, dtype=float), np.asarray(end, dtype=float)
        along = unit(end - start)
        up = np.asarray(up, dtype=float)
        across = unit(np.cross(up, along)) if abs(up @ along) < 0.99 else unit(np.cross((1.0, 0.0, 0.0), along))
        self.block(key, (start + end) * 0.5, (np.linalg.norm(end - start), width, thick), color, bevel, [along, across, np.cross(along, across)], dark)

    def stud(self, key: str, corners, normal, rise: float, bevel: float, color) -> None:
        """A stone that shows one face: four corners against the clock, standing `rise` out of the wall."""
        corners, normal = np.asarray(corners, dtype=float), np.asarray(normal, dtype=float)
        middle = corners.mean(axis=0)
        inward = middle - corners
        reach = np.linalg.norm(inward, axis=1, keepdims=True)
        top = corners + inward / np.maximum(reach, 1e-6) * np.minimum(bevel * 1.5, reach * 0.5) + normal * rise
        side = -inward / np.maximum(reach, 1e-6)
        slant = normal * 0.45 + side * 0.9
        slant /= np.linalg.norm(slant, axis=1, keepdims=True)
        soft = normal + side * 0.28
        soft /= np.linalg.norm(soft, axis=1, keepdims=True)
        triangles = [[0, 1, 2], [0, 2, 3]]

        for step in range(4):
            after = (step + 1) % 4
            triangles += [[step, 4 + step, 4 + after], [step, 4 + after, after]]

        self.add(key, np.concatenate([top, corners]), np.concatenate([soft, slant]), triangles, color)

    def sheet(self, key: str, grid: np.ndarray, color, flip: bool = False, both: bool = False, uv_scale: float = 1.0) -> None:
        """Smooth surface through grid[row, column] points; colour may be one per point."""
        rows, columns = grid.shape[:2]
        across = np.gradient(grid, axis=1)
        down = np.gradient(grid, axis=0)
        normals = np.cross(across, down).reshape(-1, 3)
        normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-9)
        first = (np.arange(rows - 1)[:, None] * columns + np.arange(columns - 1)).ravel()
        triangles = np.concatenate([np.stack([first, first + 1, first + columns + 1], 1), np.stack([first, first + columns + 1, first + columns], 1)])
        points = grid.reshape(-1, 3)
        colors = np.asarray(color, dtype=float)
        colors = colors.reshape(-1, 3) if colors.ndim > 1 else colors
        spread = np.stack(np.meshgrid(np.arange(columns), np.arange(rows)), -1).reshape(-1, 2) / max(rows, columns) * uv_scale

        if not flip or both:
            self.add(key, points, normals, triangles, colors, spread)

        if flip or both:
            self.add(key, points, -normals, triangles[:, ::-1], colors, spread)

    def lathe(self, key: str, center, profile: list, sides: int, color, smooth: bool = True, squash: float = 1.0) -> None:
        """Surface of revolution, profile [(radius, z)] from the bottom up; ends open where the radius is not 0."""
        angles = np.linspace(0.0, math.tau, sides + 1)
        rings = np.array([[(radius * math.cos(angle), radius * math.sin(angle) * squash, z) for angle in angles] for radius, z in profile])

        if smooth:
            slopes = np.gradient(np.array(profile, dtype=float), axis=0)
            normals = np.array([[unit((slope[1] * math.cos(angle), slope[1] * math.sin(angle), -slope[0])) for angle in angles] for slope in slopes])
            first = (np.arange(len(profile) - 1)[:, None] * (sides + 1) + np.arange(sides)).ravel()
            triangles = np.concatenate([np.stack([first, first + 1, first + sides + 2], 1), np.stack([first, first + sides + 2, first + sides + 1], 1)])
            self.add(key, rings.reshape(-1, 3) + np.asarray(center), normals.reshape(-1, 3), triangles, color)

            return

        for ring in range(len(profile) - 1):
            for side in range(sides):
                corners = [rings[ring, side], rings[ring, side + 1], rings[ring + 1, side + 1], rings[ring + 1, side]]
                corners = [corner for step, corner in enumerate(corners) if np.linalg.norm(corner - corners[step - 1]) > 1e-5]

                if len(corners) > 2:
                    self.polygon(key, np.array(corners) + np.asarray(center), color)

    def tube(self, key: str, path, radius: float, color, sides: int = 6) -> None:
        path = np.asarray(path, dtype=float)
        ahead = np.gradient(path, axis=0)
        points, normals = [], []

        for spot, along in zip(path, ahead):
            along = unit(along)
            side = unit(np.cross(along, (0.0, 0.0, 1.0) if abs(along[2]) < 0.9 else (1.0, 0.0, 0.0)))
            other = np.cross(along, side)

            for step in range(sides + 1):
                angle = math.tau * step / sides
                out = side * math.cos(angle) + other * math.sin(angle)
                normals.append(out)
                points.append(spot + out * radius)

        first = (np.arange(len(path) - 1)[:, None] * (sides + 1) + np.arange(sides)).ravel()
        triangles = np.concatenate([np.stack([first, first + 1, first + sides + 2], 1), np.stack([first, first + sides + 2, first + sides + 1], 1)])
        uv = np.stack([np.repeat(np.arange(len(path)), sides + 1) * 0.3, WOOD_BAND[0] + np.tile(np.arange(sides + 1) / sides, len(path)) * 0.2], 1)
        self.add(key, points, normals, triangles, color, uv)

    def leaves(self, center, size, count: int, colors: list, leaf: float = 0.16, upright: float = 0.3, key: str = "leaf") -> None:
        """A bush or a clump: folded leaves scattered over a lumpy ball, lit as the ball is."""
        center, size = np.asarray(center, dtype=float), np.asarray(size, dtype=float)

        for _ in range(count if self.detail else max(count // 5, 6)):
            way = unit([self.random.gauss(0, 1) for _ in range(3)])
            spot = center + way * size * self.random.uniform(0.72, 1.04)
            along = unit(np.cross(way, [self.random.gauss(0, 1) for _ in range(3)]) + np.array([0, 0, upright]))
            across = unit(np.cross(along, way))
            length = leaf * self.random.uniform(0.75, 1.3) * (1.0 if self.detail else 2.2)
            points = [spot - along * length * 0.5, spot + across * length * 0.32 + way * length * 0.1, spot + along * length * 0.6, spot - across * length * 0.32 + way * length * 0.1]
            shade = 0.62 + 0.38 * smooth_step(-0.6, 0.9, way[2])
            self.add(key, points, np.tile(way, (4, 1)), [[0, 1, 2], [0, 2, 3]], self.tone(self.random.choice(colors), 0.14) * shade)

    # ---------- collision ----------

    def solid(self, points) -> None:
        """Convex collision around the points."""
        self.solids.append(np.asarray(points, dtype=float) @ self.frame[:3, :3].T + self.frame[:3, 3])

    def solid_box(self, low, high) -> None:
        self.solid([(x, y, z) for x in (low[0], high[0]) for y in (low[1], high[1]) for z in (low[2], high[2])])

    def ground(self, kind: str, points, triangles) -> None:
        """Walkable collision triangles; kind is the surface name of tag_ground_surfaces.gd (Stone, WoodFloor, Bed)."""
        points, triangles = np.asarray(points, dtype=float) @ self.frame[:3, :3].T + self.frame[:3, 3], np.array(triangles)
        falls = np.cross(points[triangles[:, 1]] - points[triangles[:, 0]], points[triangles[:, 2]] - points[triangles[:, 0]])[:, 2] < 0.0
        triangles[falls] = triangles[falls][:, ::-1]  # only the upper side stops a foot
        self.grounds.append((kind, points, triangles))

    # ---------- finish ----------

    def triangles(self) -> int:
        return sum(len(np.concatenate(layer["triangles"])) for layer in self.layers.values())

    def finish(self) -> dict:
        """Paint and write the file. Returns what was built."""
        joined = {key: {part: np.concatenate(layer[part]) for part in ("points", "normals", "colors", "uvs", "triangles")} for key, layer in self.layers.items()}
        tree = self._ray_tree(joined)

        for key, layer in joined.items():
            layer["colors"] = self._paint(key, layer, tree)

        if self.is_joined:
            joined = {"prop": self._join(joined)}

        self._write(joined)

        return {"triangles": self.triangles(), "vertices": sum(len(layer["points"]) for layer in joined.values()), "surfaces": len(joined)}

    def _join(self, joined: dict) -> dict:
        """Every layer in one, `kinds` telling them apart. Layers with no UVs get the side they face as a flat map."""
        parts, count = {part: [] for part in ("points", "normals", "colors", "uvs", "triangles", "kinds")}, 0

        for key, layer in joined.items():
            points, facing = layer["points"], np.abs(layer["normals"])
            sides = np.array([[1, 2], [0, 2], [0, 1]])[np.argmax(facing, axis=1)]
            flat = np.take_along_axis(points, sides, axis=1)
            parts["points"].append(points)
            parts["normals"].append(layer["normals"] / np.maximum(np.linalg.norm(layer["normals"], axis=1, keepdims=True), 1e-9))
            parts["colors"].append(layer["colors"])
            parts["uvs"].append(self._on_boards(layer["uvs"], flat) if MATERIALS[key][2] else flat)
            parts["triangles"].append(layer["triangles"] + count)
            parts["kinds"].append(np.full(len(points), KINDS.index(key) * 255 // (len(KINDS) - 1), dtype=np.uint8))
            count += len(points)

        return {part: np.concatenate(found) for part, found in parts.items()}

    @staticmethod
    def _on_boards(uvs: np.ndarray, flat: np.ndarray) -> np.ndarray:
        """The wood sheet as glTF counts it. What was turned (lathe) brought no place on it: it gets the light boards."""
        low, high = WOOD_BAND
        turned = np.stack([flat[:, 1] / WOOD_REPEAT, low + (0.5 + 0.5 * np.sin(flat[:, 0] * 9.0)) * (high - low)], axis=1)
        placed = np.where(np.any(uvs != 0.0, axis=1, keepdims=True), uvs, turned)

        return placed * (1.0, -1.0) + (0.0, 1.0)

    def _ray_tree(self, joined: dict):
        points, triangles, count = [], [], 0

        for key, layer in joined.items():
            if MATERIALS[key][4]:
                points.append(layer["points"])
                triangles.append(layer["triangles"] + count)
                count += len(layer["points"])

        if not points:
            return None

        return BVHTree.FromPolygons(np.concatenate(points).tolist(), np.concatenate(triangles).tolist())

    def _paint(self, key: str, layer: dict, tree) -> np.ndarray:
        points, normals, colors = layer["points"], layer["normals"], layer["colors"].copy()

        if key in GLOWING:
            return colors

        height = points[:, 2] - (self.base(points[:, 0], points[:, 1]) if callable(self.base) else self.base)

        if MATERIALS[key][3]:
            blotch = noise(points, 0.55, 3)
            fine = noise(points, 2.1, 5)
            colors *= (0.9 + 0.2 * blotch)[:, None]
            streak = noise(points * np.array([1.0, 1.0, 0.16]), 1.7, 9)
            colors *= (1.0 - 0.16 * smooth_step(0.6, 0.85, streak))[:, None]
            dirt = 0.32 * smooth_step(0.9 + 0.7 * blotch, 0.0, height)
            moss = smooth_step(0.52, 0.78, 0.55 * noise(points, 0.35, 11) + 0.45 * fine) * (0.25 + 0.5 * np.clip(normals[:, 2], 0, 1) + 0.6 * smooth_step(2.2, 0.0, height))
            moss *= 0.15 if key == "plaster" else (0.4 if key == "paving" else 0.8)
            colors += (DIRT - colors) * (dirt * (0.25 if key == "paving" else 1.0))[:, None]
            colors += (MOSS - colors) * np.clip(moss, 0.0, 0.75)[:, None]

        if tree is not None:
            colors *= self._open_sky(points, normals, tree)[:, None]

        return np.clip(colors, 0.0, 1.0)

    def _open_sky(self, points, normals, tree) -> np.ndarray:
        """How much of the half ball over each corner is free, traced against the model."""
        golden = 2.39996
        rays = []

        for index in range(AO_RAYS):
            rise = (index + 0.5) / AO_RAYS
            rays.append((math.cos(golden * index) * math.sqrt(1 - rise * rise), math.sin(golden * index) * math.sqrt(1 - rise * rise), rise))

        rays = np.array(rays)
        helper = np.where(np.abs(normals[:, 2:3]) < 0.9, np.array([[0.0, 0.0, 1.0]]), np.array([[1.0, 0.0, 0.0]]))
        side = np.cross(helper, normals)
        side /= np.maximum(np.linalg.norm(side, axis=1, keepdims=True), 1e-9)
        other = np.cross(normals, side)
        origins = points + normals * 0.035
        keys = np.round(np.concatenate([points, normals * 2.0], axis=1) / 0.12).astype(np.int64)
        _, first, back = np.unique(keys, axis=0, return_index=True, return_inverse=True)
        found = np.empty(len(first))

        for number, index in enumerate(first):
            ways = rays[:, 0:1] * side[index] + rays[:, 1:2] * other[index] + rays[:, 2:3] * normals[index]
            origin = Vector(origins[index])
            free = 0.0

            for way in ways:
                distance = tree.ray_cast(origin, Vector(way), AO_REACH)[3]
                free += 1.0 if distance is None else 0.75 * distance / AO_REACH

            found[number] = free / AO_RAYS

        return (AO_FLOOR + (1.0 - AO_FLOOR) * np.clip(found * 1.12, 0.0, 1.0))[back.reshape(-1)]

    def _write(self, joined: dict) -> None:
        OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
        writer = GltfWriter()

        writer.model(self.name, joined)

        for index, points in enumerate(self.solids):
            writer.hull(f"Body{index}-convcolonly", points)

        for index, (kind, points, triangles) in enumerate(self.grounds):
            writer.surface(f"{kind}{index}-colonly", points, triangles)

        writer.save(OUTPUT_DIR / f"{self.name}.gltf")


def to_godot(points: np.ndarray) -> np.ndarray:
    return np.stack([points[:, 0], points[:, 2], -points[:, 1]], axis=1)


class GltfWriter:
    """The few parts of glTF 2.0 the game reads: bytes for normals and colours, which is what Godot keeps anyway."""

    def __init__(self) -> None:
        self.bytes = bytearray()
        self.views, self.accessors, self.meshes, self.nodes, self.materials = [], [], [], [], []

    def _accessor(self, data: np.ndarray, component: int, kind: str, normalized: bool = False, stride: int = 0, target: int = 34962) -> int:
        while len(self.bytes) % 4:
            self.bytes.append(0)

        view = {"buffer": 0, "byteOffset": len(self.bytes), "byteLength": data.nbytes, "target": target}

        if stride:
            view["byteStride"] = stride

        self.bytes += data.tobytes()
        self.views.append(view)
        accessor = {"bufferView": len(self.views) - 1, "componentType": component, "count": len(data), "type": kind}

        if normalized:
            accessor["normalized"] = True

        if kind == "VEC3" and component == 5126:
            accessor["min"], accessor["max"] = data.min(axis=0).tolist(), data.max(axis=0).tolist()

        self.accessors.append(accessor)

        return len(self.accessors) - 1

    def _indices(self, triangles, points: int) -> int:
        is_short = points < 65535

        return self._accessor(np.asarray(triangles).astype(np.uint16 if is_short else np.uint32).ravel(), 5123 if is_short else 5125, "SCALAR", target=34963)

    def model(self, name: str, joined: dict) -> None:
        primitives = []

        for key, layer in joined.items():
            normals = np.zeros((len(layer["normals"]), 4), dtype=np.int8)
            normals[:, :3] = np.round(to_godot(layer["normals"]) * 127.0)
            colors = np.full((len(normals), 4), 255, dtype=np.uint8)
            colors[:, :3] = np.round(layer["colors"] * 255.0)
            colors[:, 3] = layer.get("kinds", 255)
            attributes = {
                "POSITION": self._accessor(to_godot(layer["points"]).astype(np.float32), 5126, "VEC3"),
                "NORMAL": self._accessor(normals, 5120, "VEC3", True, 4),
                "COLOR_0": self._accessor(colors, 5121, "VEC4", True),
            }

            if MATERIALS[key][2]:
                attributes["TEXCOORD_0"] = self._accessor(layer["uvs"].astype(np.float32), 5126, "VEC2")

            index = self._indices(layer["triangles"], len(normals))
            self.materials.append({"name": MATERIALS[key][0]})
            primitives.append({"attributes": attributes, "indices": index, "material": len(self.materials) - 1})

        self.meshes.append({"name": name, "primitives": primitives})
        self.nodes.append({"name": name, "mesh": len(self.meshes) - 1})

    def hull(self, name: str, points: np.ndarray) -> None:
        self.surface(name, points, [[0, step, step + 1] for step in range(1, len(points) - 1)])

    def surface(self, name: str, points: np.ndarray, triangles) -> None:
        attributes = {"POSITION": self._accessor(to_godot(points).astype(np.float32), 5126, "VEC3")}
        index = self._indices(triangles, len(points))
        self.meshes.append({"name": name, "primitives": [{"attributes": attributes, "indices": index}]})
        self.nodes.append({"name": name, "mesh": len(self.meshes) - 1})

    def save(self, path: Path) -> None:
        binary = path.with_suffix(".bin")
        binary.write_bytes(bytes(self.bytes))
        document = {
            "asset": {"version": "2.0", "generator": "haven_mesh.py", "extras": {"buffer_md5": hashlib.md5(bytes(self.bytes)).hexdigest()}},
            "scene": 0,
            "scenes": [{"nodes": list(range(len(self.nodes)))}],
            "nodes": self.nodes,
            "meshes": self.meshes,
            "materials": self.materials,
            "accessors": self.accessors,
            "bufferViews": self.views,
            "buffers": [{"uri": binary.name, "byteLength": len(self.bytes)}],
        }

        if not self.materials:
            document.pop("materials")

        path.write_text(json.dumps(document, indent=1), encoding="utf-8", newline="\n")
        write_import(path, [material["name"] for material in self.materials])


IMPORT_TEXT = """[remap]

importer="scene"
importer_version=1
type="PackedScene"

[params]

nodes/root_type=""
nodes/root_name=""
nodes/use_name_suffixes=true
nodes/use_node_type_suffixes=true
meshes/ensure_tangents=false
meshes/generate_lods=true
meshes/create_shadow_meshes=true
meshes/light_baking=0
animation/import=false
import_script/path="res://features/audio/tag_ground_surfaces.gd"
_subresources={
"materials": {
%s
}
}
gltf/naming_version=2
gltf/embedded_image_handling=1
"""


def write_import(path: Path, names: list) -> None:
    """The game's material for each surface. An import Godot already completed is kept while the surfaces are the same."""
    resources = {spec[0]: f"res://art/materials/{spec[1]}.tres" for spec in MATERIALS.values()}
    entries = [f'"{name}": {{\n"use_external/enabled": true,\n"use_external/fallback_path": "{resources[name]}",\n"use_external/path": "{resources[name]}"\n}}' for name in names]
    block = ",\n".join(entries)
    target = path.with_suffix(".gltf.import")

    if target.exists() and block in target.read_text(encoding="utf-8"):
        return

    target.write_text(IMPORT_TEXT % block, encoding="utf-8", newline="\n")
