"""Living-rock shapes for build_old_barrow.py: smooth-blended bodies from distance fields, a shell of bony plates, and the
vertex paint (tint, moss, grooves and occlusion) that the camp kit's materials multiply.

Game axes here: x to her left, y up, z forward, metres. `blend` gives Blender's (z up, front -y)."""

import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

sys.path.insert(0, str(Path(__file__).resolve().parent))

import outlaw_camp_kit as camp  # noqa: E402
from build_town_houses import srgb  # noqa: E402

PROJECT_DIR = Path(__file__).resolve().parent.parent
camp.OUTPUT_DIR = PROJECT_DIR / "art" / "old_barrow"
# name -> the same columns as camp.MATERIALS (.tres, colour, normal, repeats per metre, roughness, metal, glow, two sides)
camp.MATERIALS.update(
    {
        "shell": ("barrow_shell", "T_Sandstone_BaseColor", "T_Sandstone_Normal", 0.16, 0.95, 0.0, None, False),
        "skin": ("barrow_skin", "T_Hide_BaseColor", "T_Hide_Normal", 0.2, 0.9, 0.0, None, False),
        "moss": ("barrow_moss", None, None, None, 1.0, 0.0, None, True),
        "eye": ("barrow_eye", None, None, None, 0.12, 0.0, None, False),
        "lantern": ("barrow_lantern", None, None, None, 0.6, 0.0, "FFB347", False),
        "cloth": ("barrow_cloth", None, None, None, 1.0, 0.0, None, True),
    }
)

BONE = [srgb(tone) for tone in ("C9B187", "B89E74", "D6C29B", "A98C66")]
GROOVE = srgb("5C4A35")
MOSS = [srgb(tone) for tone in ("6F9238", "4C7430", "93A945")]
MUD = srgb("6E5538")
SKIN = [srgb(tone) for tone in ("9A8468", "7F6B55", "B09A7C")]
BELLY = srgb("C2AC8A")


def blend(point) -> Vector:
    return Vector((point[0], -point[2], point[1]))


def mix(first: tuple, second: tuple, share: float) -> tuple:
    return camp.hex_mix(first, second, share)


def step(low: float, high: float, value: float) -> float:
    share = min(1.0, max(0.0, (value - low) / (high - low)))

    return share * share * (3.0 - 2.0 * share)


def wobble(point, scale: float, seed: float = 0.0) -> float:
    """Smooth noise, about -1 to 1."""
    return noise.noise(Vector(point) * scale + Vector((seed, seed * 1.7, -seed)))


# ---------- distance fields (arrays of points -> metres, negative inside) ----------

def ball(points, center, radii):
    offset = points - np.array(center)
    scaled = np.linalg.norm(offset / np.array(radii), axis=-1)
    slope = np.linalg.norm(offset / np.array(radii) ** 2, axis=-1)

    return scaled * (scaled - 1.0) / np.maximum(slope, 1e-6)


def bone(points, start, end, first: float, last: float):
    """Thick line whose radius goes from `first` to `last`."""
    start, along = np.array(start), np.array(end) - np.array(start)
    share = np.clip(((points - start) @ along) / (along @ along), 0.0, 1.0)

    return np.linalg.norm(points - start - share[..., None] * along, axis=-1) - (first + (last - first) * share)


def join(first, second, soft: float):
    share = np.clip(0.5 + 0.5 * (second - first) / soft, 0.0, 1.0)

    return second + (first - second) * share - soft * share * (1.0 - share)


def carve(first, second, soft: float):
    return -join(-first, second, soft)


def skin_of(field, low, high, cell: float) -> tuple:
    """Surface nets: the zero surface of field(points) inside the box, as points and quads."""
    counts = [int(math.ceil((top - bottom) / cell)) + 1 for bottom, top in zip(low, high)]
    axes = [np.arange(count) * cell + bottom for count, bottom in zip(counts, low)]
    value = field(np.stack(np.meshgrid(*axes, indexing="ij"), axis=-1))
    total, crossings = np.zeros([count - 1 for count in counts] + [3]), np.zeros([count - 1 for count in counts])

    def corner(offset):
        return value[tuple(slice(part, count - 1 + part) for part, count in zip(offset, counts))]

    for axis in range(3):
        for other in range(4):
            start = [0, 0, 0]
            start[(axis + 1) % 3], start[(axis + 2) % 3] = other & 1, other >> 1
            end = list(start)
            end[axis] = 1
            here, there = corner(start), corner(end)
            crossed = (here < 0.0) != (there < 0.0)
            share = np.where(crossed, here / np.where(crossed, here - there, 1.0), 0.0)

            for part in range(3):
                total[..., part] += np.where(crossed, start[part] + (share if part == axis else 0.0), 0.0)

            crossings += crossed

    used = crossings > 0
    number = np.full(used.shape, -1)
    number[used] = np.arange(used.sum())
    points = (np.argwhere(used) + total[used] / crossings[used][:, None]) * cell + np.array(low)
    quads = []

    for axis in range(3):
        side, up = (axis + 1) % 3, (axis + 2) % 3
        shift = [slice(None)] * 3
        ahead = [slice(None)] * 3
        shift[axis], ahead[axis] = slice(0, -1), slice(1, None)
        here, there = value[tuple(shift)] < 0.0, value[tuple(ahead)] < 0.0
        spots = np.argwhere(here != there)
        spots = spots[(spots[:, side] > 0) & (spots[:, up] > 0) & (spots[:, side] < counts[side] - 1) & (spots[:, up] < counts[up] - 1)]
        turned = here[tuple(spots.T)]
        corners = []

        for back_side, back_up in ((0, 0), (1, 0), (1, 1), (0, 1)):
            cells = spots.copy()
            cells[:, side] -= back_side
            cells[:, up] -= back_up
            corners.append(number[tuple(cells.T)])

        found = np.stack(corners, axis=-1)
        quads.append(np.where(turned[:, None], found[:, ::-1], found))

    return points, np.concatenate(quads)


# ---------- plates ----------

class Plates:
    """Bony plates over a surface: relaxed seeds, each owning the skin nearest to it."""

    def __init__(self, surface: list, size: float, seed: int, extra: list = ()) -> None:
        generator = random.Random(seed)
        self.size = size
        self.seeds = [Vector(point) for point in extra]
        pool = surface[:]
        generator.shuffle(pool)

        for point in pool:
            if all((Vector(point) - other).length > size for other in self.seeds):
                self.seeds.append(Vector(point))

        self.fixed = len(extra)
        self._index()

        for _ in range(6):
            sums = [[Vector((0.0, 0.0, 0.0)), 0] for _ in self.seeds]

            for point in surface:
                owner = sums[self.tree.find(point)[1]]
                owner[0] += Vector(point)
                owner[1] += 1

            self.seeds = [seed_at if number < self.fixed or not count else total / count for number, (seed_at, (total, count)) in enumerate(zip(self.seeds, sums))]
            self._index()

        self.tones = [generator.random() for _ in self.seeds]

    def _index(self) -> None:
        self.tree = KDTree(len(self.seeds))

        for number, seed_at in enumerate(self.seeds):
            self.tree.insert(seed_at, number)

        self.tree.balance()

    def at(self, point) -> tuple:
        """(plate number, 0 in the groove .. 1 on the plate, metres from its middle)."""
        (_, number, near), (_, _, second) = self.tree.find_n(point, 2)

        return number, step(0.03, 0.3, (second - near) / self.size), near


# ---------- part of the body ----------

class Part(camp.Model):
    """A model whose pieces hang in the air: occlusion without a ground plane, and no dirt at z = 0."""

    reach = 3.0
    floor = 0.42

    def body(self, key: str, points, faces, tint, triangles: int = 0, smooth: float = 60.0):
        """Points in game axes; `triangles`: decimate down to about this many."""
        piece = self.add(key, [blend(point) for point in points], [list(map(int, face)) for face in faces], tint, None, smooth)

        if triangles:
            count = sum(len(polygon.vertices) - 2 for polygon in piece.data.polygons)
            shrink = piece.modifiers.new("Shrink", "DECIMATE")
            shrink.ratio = min(1.0, triangles / count)

            with bpy.context.temp_override(object=piece, active_object=piece):
                bpy.ops.object.modifier_apply(modifier=shrink.name)

            piece.data.shade_smooth()
            piece.data.set_sharp_from_angle(angle=math.radians(smooth))

        return piece

    def paint(self) -> None:
        joined = bmesh.new()

        for piece, _tint in self.pieces:
            joined.from_mesh(piece.data)

        tree = BVHTree.FromBMesh(joined)
        joined.free()
        count = camp.AO_RAYS
        rays = [Vector((math.cos(2.4 * index) * math.sqrt(1.0 - height * height), math.sin(2.4 * index) * math.sqrt(1.0 - height * height), height)) for index in range(count) for height in [(index + 0.5) / count]]

        for piece, tint in self.pieces:
            data = piece.data
            colors = np.ones((len(data.vertices), 4), dtype=np.float32)
            glows = data.materials[0].name in ("M_barrow_lantern", "M_barrow_eye")

            for vertex in data.vertices:
                turn = vertex.normal.to_track_quat("Z", "Y")
                origin = vertex.co + vertex.normal * 0.05
                clear = 1.0 if glows else sum(tree.ray_cast(origin, turn @ ray, self.reach)[0] is None for ray in rays) / count
                color = tint(vertex.co, vertex.normal) if callable(tint) else tint
                shade = self.floor + (1.0 - self.floor) * min(1.0, clear * 1.12)
                colors[vertex.index, :3] = [channel * (1.0 if glows else shade) for channel in color]

            layer = data.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
            layer.data.foreach_set("color", colors.ravel())
            data.color_attributes.active_color = layer
            data.color_attributes.render_color_index = 0


def hide_tint(seed: float, mud_below: float = -1e9, light_below: bool = False):
    """Folded grey-brown hide: big blotches, paler where it stretches, mud up to `mud_below` metres."""

    def tint(point, normal) -> tuple:
        height = point[2]
        tone = mix(SKIN[1], SKIN[0], 0.5 + 0.8 * wobble(point, 0.5, seed))
        tone = mix(tone, SKIN[2], max(0.0, wobble(point, 1.3, seed + 4.0)) * 0.7)
        tone = mix(tone, BELLY, 0.6 * max(0.0, -normal[2])) if light_below else tone

        return mix(tone, MUD, 0.8 * step(mud_below + 1.2, mud_below, height + 0.5 * wobble(point, 1.1, seed)))

    return tint
