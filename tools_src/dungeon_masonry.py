"""Small masonry library for the dungeon kits (build_dungeon_kit.py, build_dungeon_kit_cave.py).

A Piece gathers every block of one modular piece in a single bmesh (one mesh, one surface per material), with planar
UVs in metres and a vertex colour that carries the tint of each block and the damp at the foot of the walls. The game
dresses the surfaces by slot name (features/floor/dungeon_kit.gd), so only names are exported, no textures.

Blender coords: X along the wall, -Y the outer face, Z up, origin on the ground at the middle (Godot: -Y is +Z).
"""

import math
import random
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

PROJECT_DIR = Path(__file__).resolve().parent.parent
OUTPUT_DIR = PROJECT_DIR / "art" / "dungeons"

# metres per texture repeat; a (low, high, metres) entry keeps V inside a band of a trim sheet
UV_SIZES = {
    "rubble": 2.0, "ashlar": 2.0, "statue": 1.3, "trim": 3.0, "flag": 2.6, "soil": 3.0, "rock": 4.0, "slate": 3.0, "iron": 1.0, "cloth": 1.0,
    "bone": 1.0, "canvas": 1.5, "grass": 1.0, "ember": 1.0, "gold": 1.0, "crystal": 1.0, "dark": 1.0, "rust": 2.0, "root": 1.6, "ice": 1.0, "frost": 1.0, "goo": 1.0, "fungus": 1.0, "sliver": 1.0, "lamp": 1.0, "wood": (0.44, 0.66, 1.5), "plank": (0.74, 0.96, 1.5), "leaf": None,
}
STONE_SLOTS = ("rubble", "ashlar", "statue", "trim", "flag", "soil", "rock", "slate", "root")
COLLIDER_SUFFIX = "-convcolonly"
MESH_COLLIDER_SUFFIX = "-colonly"
SINK = -0.6  # walls go on under the ground: the relief never opens a gap


class Piece:
    def __init__(self, name: str, seed: int = 0):
        self.name = name
        self.random = random.Random(f"{name}{seed}")
        self.mesh = bmesh.new()
        self.slots = []
        self.uv = self.mesh.loops.layers.uv.verify()
        self.color = self.mesh.loops.layers.float_color.new("Color")
        self.colliders = []  # (bmesh, suffix)

    # ---------- raw geometry ----------

    def slot(self, material: str) -> int:
        if material not in self.slots:
            self.slots.append(material)

        return self.slots.index(material)

    def add(self, material: str, points: list, faces: list, shade: float = None, frame: Matrix = None, smooth: bool = False) -> None:
        """Faces (index lists, counter-clockwise from outside) over points, all of one block: one tint, one UV offset."""
        shade = self.random.uniform(0.82, 1.08) if shade is None else shade
        offset = Vector((self.random.random(), self.random.random())) * 7.0 if shade != 1.0 else Vector((0.0, 0.0))
        placed = [frame @ Vector(point) if frame else Vector(point) for point in points]
        verts = [self.mesh.verts.new(point) for point in placed]
        slot = self.slot(material)

        for indices in faces:
            face = self.mesh.faces.new([verts[index] for index in indices])
            face.material_index = slot
            face.smooth = smooth
            face.normal_update()
            self._dress(face, material, shade, offset)

    def _dress(self, face, material: str, shade: float, offset: Vector) -> None:
        size = UV_SIZES[material]
        normal = face.normal
        across = normal.cross(Vector((0, 0, 1)))
        u_axis = across.normalized() if across.length > 0.05 else Vector((1, 0, 0))
        v_axis = u_axis.cross(normal).normalized() if across.length > 0.05 else Vector((0, 1, 0))

        for loop in face.loops:
            point = loop.vert.co
            loop[self.color] = (shade, shade, shade, 1.0)

            if size is None:
                continue

            if isinstance(size, tuple):
                low, high, metres = size[:3]
                u_long = max((edge.verts[1].co - edge.verts[0].co for edge in face.edges), key=lambda side: side.length)
                along = u_long.normalized()
                cross = normal.cross(along)
                sway = 0.5 + 0.5 * math.sin(point.dot(cross) * 2.2 + offset.y)

                if len(size) > 3:
                    # The strip's true width in metres. A fold of the grain needs vertices of its own, so a wider board
                    # takes the whole strip once, larger the same both ways; a narrower one takes its share of it.
                    lines = [other.vert.co.dot(cross) for other in face.loops]
                    wide = max(lines) - min(lines)
                    growth = max(1.0, wide / size[3])
                    spare = 1.0 - wide / (size[3] * growth)
                    sway = (point.dot(cross) - min(lines)) / (size[3] * growth) + spare * (offset.y % 1.0)
                    metres = size[2] * growth

                loop[self.uv].uv = (point.dot(along) / metres + offset.x, low + (high - low) * sway)
                continue

            loop[self.uv].uv = (point.dot(u_axis) / size + offset.x, point.dot(v_axis) / size + offset.y)

    # ---------- solids ----------

    def block(self, material: str, center: tuple, size: tuple, turn: tuple = (0, 0, 0), chamfer: float = 0.04, jitter: float = 0.0, shade: float = None, frame: Matrix = None) -> None:
        """Box with chamfered edges and, with jitter, corners knocked about: a worn stone instead of a crate."""
        half = Vector(size) / 2.0
        cut = min(chamfer, min(half) * 0.6)
        where = Matrix.Translation(center) @ Euler([math.radians(angle) for angle in turn]).to_matrix().to_4x4()
        where = frame @ where if frame else where
        corners = {}
        points = []

        for index in range(8):
            sign = Vector((1 if index & 1 else -1, 1 if index & 2 else -1, 1 if index & 4 else -1))
            knock = Vector([self.random.uniform(-jitter, jitter) for _ in range(3)])
            corner = Vector([sign[axis] * half[axis] for axis in range(3)]) + knock

            for axis in range(3):
                moved = [corner[other] - (0.0 if other == axis else sign[other] * cut) for other in range(3)]
                corners[index, axis] = len(points)
                points.append(moved)

        if cut <= 0.0:
            self.add(material, points[::3], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)], shade, where)
            return

        faces = []
        for axis in range(3):
            one, two = (axis + 1) % 3, (axis + 2) % 3
            for side in (0, 1):
                ring = [(0, 0), (1, 0), (1, 1), (0, 1)] if side else [(0, 0), (0, 1), (1, 1), (1, 0)]
                faces.append([corners[(side << axis) | (a << one) | (b << two), axis] for a, b in ring])
            for a in (0, 1):
                for b in (0, 1):
                    low = (a << one) | (b << two)
                    high = low | (1 << axis)
                    quad = [corners[low, one], corners[high, one], corners[high, two], corners[low, two]]
                    faces.append(quad if a == b else quad[::-1])
        for index in range(8):
            triangle = [corners[index, 0], corners[index, 1], corners[index, 2]]
            faces.append(triangle if bin(index).count("1") % 2 else triangle[::-1])

        # convex: every face looks away from the middle, or its chamfer is culled and the sky shows through
        outward = []
        for face in faces:
            a, b, c = (Vector(points[index]) for index in face[:3])
            middle = sum((Vector(points[index]) for index in face), Vector()) / len(face)
            outward.append(face if (b - a).cross(c - a).dot(middle) > 0.0 else face[::-1])

        self.add(material, points, outward, shade, where)

    def span(self, material: str, low: tuple, high: tuple, chamfer: float = 0.04, shade: float = 1.0, jitter: float = 0.0) -> None:
        self.block(material, [(a + b) / 2.0 for a, b in zip(low, high)], [b - a for a, b in zip(low, high)], chamfer=chamfer, shade=shade, jitter=jitter)

    def prism(self, material: str, outline: list, start: float, end: float, axis: str = "Y", shade: float = 1.0, frame: Matrix = None, caps: bool = True) -> None:
        """Closed outline extruded from start to end. axis Y: outline in (x, z); X: in (y, z); Z: in (x, y)."""
        place = {"Y": lambda a, b, c: (a, c, b), "X": lambda a, b, c: (c, a, b), "Z": lambda a, b, c: (a, b, c)}[axis]
        area = sum(p[0] * q[1] - q[0] * p[1] for p, q in zip(outline, outline[1:] + outline[:1]))
        ring = outline if area > 0 else outline[::-1]
        count = len(ring)
        points = [place(a, b, level) for level in (start, end) for a, b in ring]
        sides = [(i, (i + 1) % count, (i + 1) % count + count, i + count) for i in range(count)]
        faces = sides + ([tuple(range(count))[::-1], tuple(range(count, count * 2))] if caps else [])
        faces = [face[::-1] for face in faces] if axis == "Y" else faces

        self.add(material, points, faces, shade, frame)

    def lathe(self, material: str, profile: list, sides: int, center: tuple = (0, 0, 0), shade: float = 1.0, smooth: bool = False, turn: float = 0.0, frame: Matrix = None, ragged: float = 0.0) -> None:
        """Solid of revolution from (radius, height) bottom to top; ragged breaks the last ring into uneven teeth."""
        points = []

        for level, (radius, height) in enumerate(profile):
            for side in range(sides):
                angle = 2.0 * math.pi * side / sides + turn
                drop = self.random.uniform(0.0, ragged) if ragged and level == len(profile) - 1 else 0.0
                points.append((center[0] + radius * math.cos(angle), center[1] + radius * math.sin(angle), center[2] + height - drop))

        faces = [(level * sides + s, level * sides + (s + 1) % sides, (level + 1) * sides + (s + 1) % sides, (level + 1) * sides + s) for level in range(len(profile) - 1) for s in range(sides)]
        faces += [tuple(range(sides))[::-1], tuple(range((len(profile) - 1) * sides, len(profile) * sides))]
        self.add(material, points, faces, shade, frame, smooth)

    def beam(self, material: str, start: tuple, end: tuple, width: float, depth: float = None, shade: float = None, chamfer: float = 0.02, roll: float = 0.0) -> None:
        """Timber or bar between two points."""
        start, end = Vector(start), Vector(end)
        frame = Matrix.Translation((start + end) / 2.0) @ (end - start).to_track_quat("X", "Z").to_matrix().to_4x4() @ Matrix.Rotation(roll, 4, "X")
        self.block(material, (0, 0, 0), ((end - start).length, width, depth or width), chamfer=chamfer, shade=shade, frame=frame)

    # ---------- masonry ----------

    def ragged_line(self, x_from: float, x_to: float, height_at, course: float = 0.42) -> list:
        """Stepped broken edge of a wall, left to right: heights follow height_at in whole courses."""
        line, x = [], x_from

        while x < x_to - 0.05:
            reach = min(x + self.random.uniform(0.35, 0.9), x_to)
            height = round((height_at((x + reach) / 2.0) + self.random.uniform(-0.35, 0.35)) / course) * course
            line += [(x, height), (reach, height)]
            x = reach

        return line

    def loose_top(self, line: list, depth: float, material: str = "rubble", center_y: float = 0.0, chance: float = 0.75) -> None:
        """Stones still lying on a broken edge (the pairs of ragged_line)."""
        for (x_from, height), (x_to, _) in zip(line[::2], line[1::2]):
            for row in range(max(1, round(depth / 0.6))):
                if self.random.random() > chance:
                    continue
                size = (max(x_to - x_from, 0.3) * self.random.uniform(0.6, 1.1), self.random.uniform(0.35, 0.65), self.random.uniform(0.22, 0.42))
                y = center_y - depth / 2.0 + (row + 0.5) * depth / max(1, round(depth / 0.6)) + self.random.uniform(-0.1, 0.1)
                self.block(material, ((x_from + x_to) / 2.0, y, height + size[2] * 0.42), size, (self.random.uniform(-9, 9), self.random.uniform(-9, 9), self.random.uniform(-25, 25)), 0.05, 0.04)

    def proud_stones(self, x_from: float, x_to: float, low: float, high: float, face_y: float, count: int, side: int = -1, material: str = "rubble", height_at=None) -> None:
        """Stones standing a few centimetres out of a wall face: the relief a flat texture does not have."""
        for _ in range(count):
            x, z = self.random.uniform(x_from + 0.3, x_to - 0.3), self.random.uniform(low, high)
            if height_at and z > height_at(x) - 0.5:
                continue
            size = (self.random.uniform(0.35, 0.75), self.random.uniform(0.1, 0.2), self.random.uniform(0.22, 0.38))
            self.block(material, (x, face_y + side * 0.02, z), size, (0, self.random.uniform(-3, 3), 0), 0.035, 0.015)

    def quoins(self, x: float, inward: int, face_y: float, depth: float, low: float, high: float, material: str = "trim") -> None:
        """Dressed corner stones, long and short, wrapping a wall end."""
        z, row = low, 0

        while z < high - 0.2:
            long_side = 0.62 if row % 2 else 0.38
            self.block(material, (x + inward * (long_side / 2.0 - 0.04), face_y + depth / 2.0, z + 0.2), (long_side, depth + 0.08, 0.38), (0, 0, self.random.uniform(-0.6, 0.6)), 0.035, 0.012)
            z += 0.4
            row += 1

    def arch_ring(self, width: float, spring: float, point: float, front: float, back: float, thickness: float = 0.42, material: str = "trim", count: int = 9, missing: tuple = ()) -> list:
        """Voussoirs of a pointed arch (point = 0.5 is round, 1 equilateral); returns the opening outline in (x, z)."""
        half, radius = width / 2.0, width * point
        center_x = radius - half
        top_angle = math.acos(center_x / radius)
        curve = []

        for side in (1, -1):
            for index in [index for index in range(count) if (side, index) not in missing]:  # mortar behind the stones
                turns = [top_angle * (index + step) / count for step in (0, 1)]
                corners = ((turns[0], radius + 0.03), (turns[1], radius + 0.03), (turns[1], radius + thickness - 0.05), (turns[0], radius + thickness - 0.05))
                ring = [(side * (reach * math.cos(turn) - center_x), spring + reach * math.sin(turn)) for turn, reach in corners]
                self.prism(material, ring, front + 0.06, back - 0.06, shade=0.6)
            for index in range(count):
                low, high = top_angle * index / count, top_angle * (index + 1) / count
                middle = (low + high) / 2.0
                reach = radius + thickness / 2.0
                if (side, index) not in missing:
                    self.block(material, (side * (reach * math.cos(middle) - center_x), (front + back) / 2.0, spring + reach * math.sin(middle)), (thickness, back - front + self.random.uniform(0.0, 0.08), reach * (high - low) * 0.97), (0, -side * math.degrees(middle), 0), 0.03, 0.01)

        for index in range(count + 1):
            angle = top_angle * index / count
            curve.append((radius * math.cos(angle) - center_x, spring + radius * math.sin(angle)))

        return curve + [(-x, z) for x, z in reversed(curve[:-1])]

    def scatter(self, material: str, count: int, reach: tuple, size: tuple, heap: float = 0.0, center: tuple = (0, 0, 0)) -> None:
        """Fallen stones: bigger and higher in the middle of the heap, small ones at the rim."""
        for _ in range(count):
            away = math.sqrt(self.random.random())
            angle = self.random.uniform(0, math.tau)
            x, y = math.cos(angle) * away * reach[0], math.sin(angle) * away * reach[1]
            base = heap * max(0.0, 1.0 - away ** 1.4)
            edge = self.random.uniform(*size) * (1.15 - 0.55 * away)
            box = (edge * self.random.uniform(0.9, 1.6), edge * self.random.uniform(0.7, 1.1), edge * self.random.uniform(0.5, 0.8))
            self.block(material, (center[0] + x, center[1] + y, center[2] + base * self.random.uniform(0.6, 1.0) + box[2] * 0.3), box, [self.random.uniform(-28, 28), self.random.uniform(-28, 28), self.random.uniform(0, 360)], 0.06 * edge, 0.07 * edge)

    # ---------- collision ----------

    def solid(self, low: tuple, high: tuple, frame: Matrix = None) -> None:
        points = [Vector((low[0] if i & 1 else high[0], low[1] if i & 2 else high[1], low[2] if i & 4 else high[2])) for i in range(8)]
        self.hull([frame @ point if frame else point for point in points])

    def hull(self, points: list) -> None:
        shape = bmesh.new()
        verts = [shape.verts.new(point) for point in points]
        bmesh.ops.convex_hull(shape, input=verts)
        bmesh.ops.delete(shape, geom=[v for v in shape.verts if not v.link_faces], context="VERTS")
        self.colliders.append((shape, COLLIDER_SUFFIX))

    def ring_solid(self, radius: float, low: float, high: float, sides: int = 10, turn: float = 0.0) -> None:
        self.hull([Vector((radius * math.cos(math.tau * i / sides + turn), radius * math.sin(math.tau * i / sides + turn), z)) for i in range(sides) for z in (low, high)])

    def solid_mesh(self) -> None:
        """The drawn mesh is its own collision (caves)."""
        self.colliders.append((self.mesh.copy(), MESH_COLLIDER_SUFFIX))

    # ---------- output ----------

    def finish(self, materials: dict, damp: float = 1.1) -> None:
        """Make the Blender objects: the mesh, with the damp at its foot, and the collision children."""
        stone = [self.slots.index(slot) for slot in self.slots if slot in STONE_SLOTS]  # elsewhere alpha is see-through

        for face in self.mesh.faces:
            if face.material_index not in stone:
                continue
            for loop in face.loops:
                tint = loop[self.color]
                low = max(0.0, 1.0 - max(loop.vert.co.z, 0.0) / damp) if damp else 0.0
                loop[self.color] = (tint[0], tint[1], tint[2], 1.0 - low)

        data = bpy.data.meshes.new(self.name)
        self.mesh.to_mesh(data)
        data.color_attributes.active_color_index = 0
        data.color_attributes.render_color_index = 0
        shown = bpy.data.objects.new(self.name, data)
        bpy.context.scene.collection.objects.link(shown)

        for slot in self.slots:
            data.materials.append(materials.setdefault(slot, bpy.data.materials.get(slot) or bpy.data.materials.new(slot)))

        for index, (shape, suffix) in enumerate(self.colliders):
            shape_data = bpy.data.meshes.new(f"{self.name}Shape{index}")
            shape.to_mesh(shape_data)
            body = bpy.data.objects.new(f"{self.name}S{index}{suffix}", shape_data)
            body.parent = shown
            bpy.context.scene.collection.objects.link(body)

        triangles = sum(len(polygon.vertices) - 2 for polygon in data.polygons)
        print(f"PIECE {self.name} tris={triangles} slots={self.slots} shapes={len(self.colliders)}")
        self.mesh.free()


def arched_wall(piece: Piece, left: float, right: float, low: float, top: list, opening: list, front: float, back: float, material: str = "rubble") -> None:
    """Wall with an open arch: top is its upper edge left to right, opening the intrados right to left from arch_ring."""
    half = opening[0][0]
    outline = [(left, low), (-half, low)] + opening[::-1] + [(half, low), (right, low)] + top[::-1]

    piece.prism(material, outline, front, back)


def window(piece: Piece, x: float, face_y: float, z: float) -> None:
    """Small lancet on a -Y face, dark inside, with a dressed frame."""
    piece.prism("dark", [(x - 0.35, z), (x + 0.35, z), (x + 0.35, z + 1.2), (x, z + 1.75), (x - 0.35, z + 1.2)], face_y - 0.05, face_y + 0.2)

    for index in range(6):
        side, row = (-1 if index % 2 else 1), index // 2
        piece.block("trim", (x + side * 0.52, face_y - 0.04, z + 0.2 + row * 0.42), (0.34 + 0.12 * (row % 2), 0.24, 0.4), chamfer=0.04, jitter=0.01)

    for side in (-1, 1):
        piece.block("trim", (x + side * 0.26, face_y - 0.04, z + 1.62), (0.76, 0.26, 0.3), (0, side * 48, 0), 0.04)

    piece.block("trim", (x, face_y - 0.08, z - 0.14), (1.4, 0.34, 0.24), chamfer=0.05)


def shield(piece: Piece, at: tuple, size: float = 1.0) -> None:
    """Carved coat of arms on a -Y face."""
    x, y, z = at
    outline = [(-0.6, 0.8), (-0.6, -0.1), (-0.35, -0.6), (0.0, -0.9), (0.35, -0.6), (0.6, -0.1), (0.6, 0.8)]

    piece.prism("trim", [(x + a * size, z + b * size) for a, b in outline], y - 0.06, y + 0.1, shade=0.8)
    piece.block("cloth", (x, y - 0.07, z), (0.2 * size, 0.08, 1.4 * size), chamfer=0.02, shade=0.7)
    piece.block("cloth", (x, y - 0.07, z + 0.25 * size), (1.0 * size, 0.08, 0.2 * size), chamfer=0.02, shade=0.7)


def export_kit(file_name: str) -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT_DIR / file_name), export_format="GLB", export_yup=True, export_materials="EXPORT", export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    print(f"BUILT {file_name} {(OUTPUT_DIR / file_name).stat().st_size // 1024} KB")
