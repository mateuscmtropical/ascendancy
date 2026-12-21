"""Small painted models made of loose triangles, without Blender: every vertex carries its own colour and normal, and the
whole piece is one mesh with one material. WildsPaintedMesh joins them by chunk, so a piece costs triangles, not draws.

Coordinates are Godot's: x to the right, y up, z toward the street (the front of the piece)."""

import hashlib
import json
import math
import random
from pathlib import Path

import numpy

UP = numpy.array([0.0, 1.0, 0.0])


def linear(color: str) -> numpy.ndarray:
    """"E0A030" (sRGB) as linear floats, which is what a glTF vertex colour holds."""
    value = numpy.array([int(color[index:index + 2], 16) / 255.0 for index in (0, 2, 4)])

    return numpy.where(value <= 0.04045, value / 12.92, ((value + 0.055) / 1.055) ** 2.4)


def unit(vector) -> numpy.ndarray:
    vector = numpy.asarray(vector, dtype=float)

    return vector / max(numpy.linalg.norm(vector), 1e-9)


def point(x: float, y: float, z: float) -> numpy.ndarray:
    return numpy.array([x, y, z], dtype=float)


def round_point(angle: float, radius: float, height: float) -> numpy.ndarray:
    return point(math.cos(angle) * radius, height, math.sin(angle) * radius)


class Sculpt:
    """Collects the triangles of one piece. `at` moves and turns everything made while it is set."""

    def __init__(self, seed: int) -> None:
        self.dice = random.Random(seed)
        self.points, self.normals, self.colors = [], [], []
        self.offset, self.turn = numpy.zeros(3), numpy.eye(3)

    def at(self, x: float = 0.0, y: float = 0.0, z: float = 0.0, yaw: float = 0.0, roll: float = 0.0) -> "Sculpt":
        cos, sin, lean_cos, lean_sin = math.cos(yaw), math.sin(yaw), math.cos(roll), math.sin(roll)
        self.offset = point(x, y, z)
        self.turn = numpy.array([[cos, 0, sin], [0, 1, 0], [-sin, 0, cos]]) @ numpy.array([[lean_cos, -lean_sin, 0], [lean_sin, lean_cos, 0], [0, 0, 1]])

        return self

    def shade(self, color: str, spread: float = 0.06) -> numpy.ndarray:
        return numpy.clip(linear(color) * (1.0 + self.dice.uniform(-spread, spread) * 2.0), 0.0, 1.0)

    # -- faces --

    def face(self, corners: list, color, normal=None, both_sides: bool = False) -> None:
        """Convex polygon, its corners counter-clockwise seen from outside; `normal` bends the light, not the face."""
        color = self.shade(color) if isinstance(color, str) else color
        corners = [numpy.asarray(corner, dtype=float) for corner in corners]
        flat = unit(numpy.cross(corners[1] - corners[0], corners[2] - corners[0]))
        lit = flat if normal is None else unit(normal)

        for index in range(1, len(corners) - 1):
            self._triangle((corners[0], corners[index], corners[index + 1]), lit, color)

            if both_sides:
                self._triangle((corners[0], corners[index + 1], corners[index]), lit, color)

    def _triangle(self, corners: tuple, normal, color) -> None:
        for corner in corners:
            self.points.append(self.turn @ corner + self.offset)
            self.normals.append(self.turn @ normal)
            self.colors.append(color)

    def rings(self, rings: list, color, is_capped: bool = True, normal_lift: float = 0.0) -> None:
        """Skin between closed rings of points, from the bottom up, each ring counter-clockwise seen from below."""
        for low, high in zip(rings, rings[1:]):
            for side in range(len(low)):
                after = (side + 1) % len(low)
                corners = [low[after], low[side], high[side], high[after]]
                out = unit(numpy.cross(corners[1] - corners[0], corners[3] - corners[0]))
                self.face(corners, color, out + UP * normal_lift if normal_lift else None)

        if is_capped:
            self.face(list(reversed(rings[-1])), color)

    def lathe(self, profile: list, sides: int, color, wobble: float = 0.0, is_capped: bool = True, normal_lift: float = 0.0) -> None:
        """Round body around the y axis; profile is [(radius, height)] from the bottom up."""
        rings = [
            [round_point(math.tau * side / sides, radius * (1.0 + self.dice.uniform(-wobble, wobble)), height) for side in range(sides)]
            for radius, height in profile
        ]
        self.rings(rings, color, is_capped, normal_lift)

    def box(self, size: tuple, middle: tuple, color, taper: float = 1.0) -> None:
        """Box of `size` around `middle`; taper narrows the top (worn stones, loaves)."""
        half, middle = numpy.array(size) / 2.0, numpy.array(middle, dtype=float)
        ring = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        low = [middle + half * (x, -1, z) for x, z in ring]
        high = [middle + half * (x * taper, 1, z * taper) for x, z in ring]
        self.rings([low, high], self.shade(color) if isinstance(color, str) else color)

    def ball(self, middle: tuple, radius: tuple, color, sides: int = 6, levels: int = 3) -> None:
        """Egg shape with smooth light; radius is (x, y, z)."""
        middle, radius = numpy.array(middle, dtype=float), numpy.array(radius, dtype=float)
        color = self.shade(color) if isinstance(color, str) else color
        rows = [[numpy.array([math.cos(a) * math.cos(b), math.sin(b), math.sin(a) * math.cos(b)]) for a in (math.tau * side / sides for side in range(sides))] for b in (math.pi * ((level + 1) / (levels + 1) - 0.5) for level in range(levels))]
        tips = [numpy.array([0.0, -1.0, 0.0]), UP]
        place = lambda way: middle + way * radius  # noqa: E731

        for side in range(sides):
            after = (side + 1) % sides
            self._smooth([tips[0], rows[0][side], rows[0][after]], place, color)
            self._smooth([tips[1], rows[-1][after], rows[-1][side]], place, color)

            for low, high in zip(rows, rows[1:]):
                self._smooth([low[after], low[side], high[side]], place, color)
                self._smooth([low[after], high[side], high[after]], place, color)

    def _smooth(self, ways: list, place, color) -> None:
        for way in ways:
            self.points.append(self.turn @ place(way) + self.offset)
            self.normals.append(self.turn @ way)
            self.colors.append(color)

    def stick(self, start, end, radius: float, color, sides: int = 5, end_radius: float = None) -> None:
        """Round bar between two points."""
        start, end = numpy.asarray(start, dtype=float), numpy.asarray(end, dtype=float)
        along = unit(end - start)
        across = unit(numpy.cross(along, UP if abs(along[1]) < 0.9 else (1.0, 0.0, 0.0)))
        other = numpy.cross(across, along)
        ring = lambda middle, size: [middle + (across * math.cos(math.tau * side / sides) + other * math.sin(math.tau * side / sides)) * size for side in range(sides)]  # noqa: E731
        low, high = ring(start, radius), ring(end, radius if end_radius is None else end_radius)
        color = self.shade(color) if isinstance(color, str) else color
        self.rings([low, high], color)
        self.face(low, color)

    def leaf(self, root, way, length: float, width: float, color, droop: float = 0.2, light=UP, is_simple: bool = False) -> None:
        """Folded leaf or petal seen from both sides, lit from `light` so that its back is not black.
        A simple one is a single triangle, widest at the tip."""
        root, way = numpy.asarray(root, dtype=float), unit(way)
        across = unit(numpy.cross(way, UP if abs(way[1]) < 0.95 else (1.0, 0.0, 0.0))) * width / 2.0
        middle, tip = root + way * length * 0.5, root + way * length - UP * droop * length
        color = self.shade(color, 0.1) if isinstance(color, str) else color
        corners = [root, middle - across, tip, middle + across] if not is_simple else [root, tip - across, tip + across]
        self.face(corners, color, numpy.asarray(light) + way * 0.35, both_sides=True)

    # -- output --

    def triangle_count(self) -> int:
        return len(self.points) // 3

    def save(self, path: Path) -> None:
        """One glTF mesh: position, normal and linear colour, no index (the joiner copies whole triangles)."""
        arrays = [numpy.array(values, dtype=numpy.float32) for values in (self.points, self.normals, self.colors)]
        arrays[2] = numpy.concatenate([arrays[2], numpy.ones((len(arrays[2]), 1), dtype=numpy.float32)], axis=1)
        blob = b"".join(values.tobytes() for values in arrays)
        starts = [0, arrays[0].nbytes, arrays[0].nbytes + arrays[1].nbytes]
        kinds = ("VEC3", "VEC3", "VEC4")
        accessors = [{"bufferView": index, "componentType": 5126, "count": len(values), "type": kind} for index, (values, kind) in enumerate(zip(arrays, kinds))]
        accessors[0] |= {"min": arrays[0].min(axis=0).tolist(), "max": arrays[0].max(axis=0).tolist()}
        document = {
            "asset": {"version": "2.0", "generator": "tools_src/village_sculpt.py", "extras": {"buffer_md5": hashlib.md5(blob).hexdigest()}},
            "scene": 0,
            "scenes": [{"nodes": [0]}],
            "nodes": [{"mesh": 0, "name": path.stem}],
            "meshes": [{"name": path.stem, "primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "COLOR_0": 2}, "material": 0}]}],
            "materials": [{"name": "M_Painted", "pbrMetallicRoughness": {"metallicFactor": 0.0, "roughnessFactor": 0.95}}],
            "accessors": accessors,
            "bufferViews": [{"buffer": 0, "byteOffset": start, "byteLength": values.nbytes, "target": 34962} for start, values in zip(starts, arrays)],
            "buffers": [{"uri": f"{path.stem}.bin", "byteLength": len(blob)}],
        }
        path.parent.mkdir(parents=True, exist_ok=True)
        path.with_suffix(".bin").write_bytes(blob)
        path.write_text(json.dumps(document, indent=1) + "\n", encoding="utf-8", newline="\n")

    def preview(self, path: Path, size: int = 480, yaw: float = 0.5, pitch: float = 0.3) -> None:
        """Quick picture with a depth buffer, only to judge the shape."""
        from PIL import Image

        turn = numpy.array([[1, 0, 0], [0, math.cos(pitch), -math.sin(pitch)], [0, math.sin(pitch), math.cos(pitch)]]) @ numpy.array([[math.cos(yaw), 0, -math.sin(yaw)], [0, 1, 0], [math.sin(yaw), 0, math.cos(yaw)]])
        seen = numpy.array(self.points) @ turn.T
        low, high = seen.min(axis=0), seen.max(axis=0)
        scale = size * 0.92 / max(high[0] - low[0], high[1] - low[1])
        flat = (seen[:, :2] - (low + high)[:2] / 2.0) * (scale, -scale) + size / 2.0
        light = 0.45 + 0.65 * numpy.clip(numpy.array(self.normals) @ unit((0.5, 0.8, 0.45)), 0.0, 1.0)
        picture, depth = numpy.full((size, size, 3), 0.62), numpy.full((size, size), -1e9)

        for start in range(0, len(flat), 3):
            a, b, c = flat[start:start + 3]
            area = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])

            # Face de trás (a tela tem y para baixo): o jogo também não a desenha.
            if area >= -1e-6:
                continue

            x0, y0 = numpy.clip(numpy.floor(flat[start:start + 3].min(axis=0)), 0, size - 1).astype(int)
            x1, y1 = numpy.clip(numpy.ceil(flat[start:start + 3].max(axis=0)), 0, size - 1).astype(int)
            x, y = numpy.meshgrid(numpy.arange(x0, x1 + 1), numpy.arange(y0, y1 + 1))
            share_b = ((x - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (y - a[1])) / area
            share_c = ((b[0] - a[0]) * (y - a[1]) - (x - a[0]) * (b[1] - a[1])) / area
            away = seen[start, 2] * (1 - share_b - share_c) + seen[start + 1, 2] * share_b + seen[start + 2, 2] * share_c
            area_depth = depth[y0:y1 + 1, x0:x1 + 1]
            inside = (share_b >= 0) & (share_c >= 0) & (share_b + share_c <= 1) & (away > area_depth)
            area_depth[inside] = away[inside]
            picture[y0:y1 + 1, x0:x1 + 1][inside] = self.colors[start] * light[start]

        Image.fromarray((numpy.clip(picture, 0, 1) ** (1 / 2.2) * 255).astype(numpy.uint8)).save(path)
