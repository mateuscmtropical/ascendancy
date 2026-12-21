"""Modular pieces of the caves and mines (dungeons of the mini bosses): art/dungeons/cave_kit.glb.

Same rules as build_dungeon_kit.py (one node per piece, slots by name, -Y is Godot +Z). Tunnels are 6 m modules whose
two ends share one profile, so they join without a seam; chambers are domes with holes in their sides, and the collar
(a ring of boulders) hides where a tunnel goes in. Cave shells are their own collision.

Usage:
  blender -b --factory-startup -P tools_src/build_dungeon_kit_cave.py
"""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector, noise

sys.path.insert(0, str(Path(__file__).resolve().parent))

from dungeon_masonry import Piece, export_kit  # noqa: E402

HALF_WIDTH = 2.1
HEIGHT = 3.3
LENGTH = 6.0
RING = 18
STEPS = 8
HOLE_HALF = 2.4
HOLE_TOP = 3.4


def bump(point: Vector, size: float, seed: float) -> float:
    return noise.noise(point * size + Vector((seed, seed * 1.7, seed * 0.3)))


def profile(turn: float) -> tuple:
    """Cross section of a tunnel, flat underfoot: (across, up)."""
    across, up = math.cos(turn), math.sin(turn)
    return (across * HALF_WIDTH * (1.0 - 0.12 * max(up, 0.0)), max(up * HEIGHT * 0.62 + HEIGHT * 0.38, 0.0))


def tunnel(piece: Piece, bend: float = 0.0, rise: float = 0.0) -> None:
    """Tube along Y from -LENGTH/2 to LENGTH/2; bend in degrees turns the far end, rise lifts it."""
    seed, radius = piece.random.uniform(0, 50), LENGTH / math.radians(bend) if bend else 0.0
    points = []

    for step in range(STEPS + 1):
        share = step / STEPS
        calm = math.sin(math.pi * share)  # both ends keep the plain profile
        angle = math.radians(bend) * share
        middle = Vector((radius * (1 - math.cos(angle)), radius * math.sin(angle) - LENGTH / 2.0, 0.0)) if bend else Vector((0, share * LENGTH - LENGTH / 2.0, 0))
        middle.z = rise * share * share * (3 - 2 * share)
        side = Vector((math.cos(angle), -math.sin(angle), 0))

        for index in range(RING):
            across, up = profile(math.tau * index / RING)
            swell = 1.0 + calm * 0.34 * bump(Vector((across, up, share * 5.0)), 0.7, seed)
            ripple = calm * 0.08 * bump(Vector((across, up, share * 9.0)), 2.0, seed + 9)
            points.append(middle + side * across * swell + Vector((0, 0, up * (swell if up > 0.3 else 1.0) + ripple)))

    faces = [(s * RING + i, (s + 1) * RING + i, (s + 1) * RING + (i + 1) % RING, s * RING + (i + 1) % RING) for s in range(STEPS) for i in range(RING)]
    piece.add("rock", points, faces, 1.0)
    piece.solid_mesh()

    for _ in range(7):
        x, y = piece.random.choice((-1, 1)) * piece.random.uniform(1.3, 1.8), piece.random.uniform(-2.2, 2.2)
        if not bend:
            size = piece.random.uniform(0.2, 0.6)
            piece.block("rock", (x, y, size * 0.2 + rise * (0.5 + y / LENGTH)), (size, size * 0.8, size * 0.7), [piece.random.uniform(-20, 20) for _ in range(3)], 0.08, 0.06)


def chamber(piece: Piece, radius: float, height: float, holes: tuple, skylight: float = 0.0) -> None:
    """Uneven dome over a nearly flat floor; holes are the angles (degrees) of its openings."""
    sides, rings, seed = 48, 12, piece.random.uniform(0, 50)
    points = [(0.0, 0.0, 0.05 * bump(Vector((0, 0, 0)), 1.0, seed))]
    spots = []

    for ring in range(1, 5):
        for side in range(sides):
            turn, reach = math.tau * side / sides, radius * ring / 4.0
            point = Vector((reach * math.cos(turn), reach * math.sin(turn), 0.0))
            point.z = 0.12 * bump(point, 0.35, seed) * (1.0 if ring < 4 else 0.3)
            spots.append(point)
    for ring in range(1, rings + 1):
        for side in range(sides):
            turn, lift = math.tau * side / sides, math.pi / 2.0 * ring / rings
            flat = radius * max(math.cos(lift) ** 0.62, skylight / radius)
            point = Vector((flat * math.cos(turn), flat * math.sin(turn), height * math.sin(lift) ** 0.9))
            swell = 1.0 + 0.16 * bump(point, 0.16, seed) + 0.05 * bump(point, 0.6, seed + 5)
            spots.append(Vector((point.x * swell, point.y * swell, point.z * (1.0 + 0.1 * bump(point, 0.2, seed + 3)))))

    points += spots
    levels = 4 + rings

    def is_hole(level: int, side: int) -> bool:
        corner = points[1 + level * sides + side]
        middle = math.degrees(math.tau * (side + 0.5) / sides)
        near = any(abs((middle - hole + 180) % 360 - 180) < math.degrees(HOLE_HALF / radius) for hole in holes)
        return near and level >= 3 and corner.z < HOLE_TOP - 0.4

    faces = [(0, 1 + side, 1 + (side + 1) % sides) for side in range(sides)]
    faces += [(1 + level * sides + side, 1 + (level + 1) * sides + side, 1 + (level + 1) * sides + (side + 1) % sides, 1 + level * sides + (side + 1) % sides) for level in range(levels - 1) for side in range(sides) if not is_hole(level, side)]
    if not skylight:
        faces.append(tuple(1 + (levels - 1) * sides + side for side in range(sides))[::-1])
    piece.add("rock", points, faces, 1.0)
    piece.solid_mesh()


def collar(piece: Piece) -> None:
    """Boulders around a tunnel end, where it enters a chamber or the hillside."""
    for index in range(15):
        turn = math.pi * (index / 14.0)
        size = piece.random.uniform(0.9, 1.5)
        piece.block("rock", ((HALF_WIDTH + 0.45) * math.cos(turn), piece.random.uniform(-0.3, 0.3), 0.3 + (HEIGHT + 0.1) * math.sin(turn)), (size, size * 1.2, size * 0.9), [piece.random.uniform(-35, 35) for _ in range(3)], 0.16, 0.14)
    for side in (-1, 1):
        piece.solid((side * HALF_WIDTH, -0.6, -0.4), (side * (HALF_WIDTH + 1.0), 0.6, 2.6))


def mouth(piece: Piece) -> None:
    """Cave mouth in a hillside: a brow of great rocks over a dark opening, -Y outward."""
    for index in range(26):
        turn = math.pi * piece.random.uniform(-0.06, 1.06)
        away, size = piece.random.uniform(3.0, 5.6), piece.random.uniform(1.6, 3.2)
        piece.block("rock", (away * 1.15 * math.cos(turn), piece.random.uniform(-1.0, 2.6) + (away - 3.0) * 0.5, away * 0.95 * math.sin(turn) + 0.4), (size, size * 1.1, size * 0.85), [piece.random.uniform(-30, 30) for _ in range(3)], 0.3, 0.3)
    for side in (-1, 1):
        piece.solid((side * 2.2, -1.2, -0.6), (side * 6.4, 3.0, 4.2))
    piece.solid((-3.0, -1.0, 3.7), (3.0, 3.0, 6.0))


def spikes(piece: Piece, count: int, tall: float, down: bool) -> None:
    for index in range(count):
        x, y = piece.random.gauss(0, 0.7), piece.random.gauss(0, 0.7)
        height, radius = tall * piece.random.uniform(0.35, 1.0), piece.random.uniform(0.14, 0.34)
        way = -1.0 if down else 1.0
        profile_line = [(radius * 1.5, -0.1 * way), (radius, height * 0.16 * way), (radius * 0.62, height * 0.5 * way), (radius * 0.3, height * 0.82 * way), (0.02, height * way)]
        piece.lathe("rock", profile_line[::-1] if down else profile_line, 8, (x, y, 0.0), piece.random.uniform(0.85, 1.05), turn=piece.random.random())
    if not down:
        piece.ring_solid(0.7, -0.1, tall * 0.5, 8)


def mine_frame(piece: Piece, broken: bool) -> None:
    """Timber frame of a gallery: two props, a cap, wedges and braces."""
    for side in (-1, 1):
        piece.beam("wood", (side * 1.85, 0, -0.1), (side * 1.6, 0, 2.75), 0.28, shade=0.75)
        piece.beam("wood", (side * 1.68, 0, 2.0), (side * 1.0, 0, 2.72), 0.16, shade=0.7)
        piece.solid((side * 1.45, -0.18, 0), (side * 2.0, 0.18, 2.8))
    piece.beam("wood", (-2.0, 0, 2.5 if broken else 2.9), (2.0, 0, 2.9), 0.32, shade=0.8)
    for index in range(5):
        piece.block("plank", (-1.5 + index * 0.75, 0.5, 3.1), (0.3, 2.0, 0.06), (0, piece.random.uniform(-4, 4), piece.random.uniform(-6, 6)), 0.01)


def rails(piece: Piece) -> None:
    for side in (-0.5, 0.5):
        piece.beam("iron", (side, -LENGTH / 2, 0.14), (side, LENGTH / 2, 0.14), 0.07, 0.1, 0.9)
    for index in range(9):
        piece.block("wood", (piece.random.uniform(-0.05, 0.05), -2.7 + index * 0.67, 0.05), (1.5, 0.2, 0.12), (0, 0, piece.random.uniform(-5, 5)), 0.02, 0.01)


def cart(piece: Piece) -> None:
    outline = [(-0.45, 0.35), (0.45, 0.35), (0.65, 1.1), (-0.65, 1.1)]
    piece.prism("iron", outline, -0.8, 0.8, shade=0.9)
    piece.prism("dark", [(-0.58, 1.06), (0.58, 1.06), (0.58, 1.11), (-0.58, 1.11)], -0.72, 0.72)
    piece.scatter("rock", 14, (0.5, 0.65), (0.2, 0.36), 0.22, (0, 0, 1.08))
    for x, y in ((-0.5, -0.5), (0.5, -0.5), (-0.5, 0.5), (0.5, 0.5)):
        piece.lathe("iron", [(0.2, 0), (0.2, 0.08)], 12, frame=Matrix.Translation((x - 0.04, y, 0.36)) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
    piece.solid((-0.65, -0.85, 0), (0.65, 0.85, 1.3))


def crystals(piece: Piece, count: int) -> None:
    """Cluster of ore crystals, glowing faintly (slot crystal)."""
    piece.scatter("rock", 9, (0.7, 0.7), (0.3, 0.55), 0.2)
    for _ in range(count):
        lean, turn, tall = piece.random.uniform(0.05, 0.7), piece.random.uniform(0, math.tau), piece.random.uniform(0.5, 1.5)
        tip = (math.sin(lean) * math.cos(turn) * tall, math.sin(lean) * math.sin(turn) * tall, math.cos(lean) * tall)
        frame = Matrix.Translation((piece.random.gauss(0, 0.22), piece.random.gauss(0, 0.22), 0.1)) @ Vector(tip).to_track_quat("Z", "X").to_matrix().to_4x4()
        wide = tall * piece.random.uniform(0.09, 0.14)
        piece.lathe("crystal", [(wide * 0.8, 0), (wide, tall * 0.7), (0.01, tall)], 6, shade=piece.random.uniform(0.7, 1.1), frame=frame)
    piece.ring_solid(0.6, 0, 0.8, 8)


def lift(piece: Piece) -> None:
    """Cage platform of the mine's lift, 2.6 m wide."""
    for index in range(9):
        piece.block("plank", (-1.16 + index * 0.29, 0, -0.04), (0.27, 2.6, 0.08), chamfer=0.012)
    for x in (-1.25, 1.25):
        for y in (-1.25, 1.25):
            piece.beam("wood", (x, y, 0), (x, y, 2.5), 0.14, shade=0.75)
        piece.beam("wood", (x, -1.25, 2.5), (x, 1.25, 2.5), 0.14, shade=0.75)
        piece.beam("iron", (x, -1.25, 1.05), (x, 1.25, 1.05), 0.05)
        piece.solid((x - 0.06, -1.3, 0), (x + 0.06, 1.3, 1.1))
    piece.beam("iron", (0, 0, 2.5), (0, 0, 6.0), 0.06)
    piece.beam("wood", (-1.25, 0, 2.55), (1.25, 0, 2.55), 0.18, shade=0.75)
    piece.solid((-1.3, -1.3, -0.1), (1.3, 1.3, 0.0))


def lantern(piece: Piece) -> None:
    """Mine lamp on a wall (y = 0): iron arm out to -Y and a lamp of warm glass hanging from it."""
    piece.block("iron", (0, 0.03, 1.95), (0.14, 0.06, 0.3), chamfer=0.01)
    piece.beam("iron", (0, 0.0, 2.02), (0, -0.46, 2.02), 0.035)
    piece.beam("iron", (0, -0.42, 2.02), (0, -0.42, 1.86), 0.012)
    piece.prism("iron", [(-0.11, 1.84), (0.11, 1.84), (0.08, 1.88), (-0.08, 1.88)], -0.53, -0.31)
    piece.prism("lamp", [(-0.08, 1.56), (0.08, 1.56), (0.08, 1.82), (-0.08, 1.82)], -0.5, -0.34)
    piece.block("iron", (0, -0.42, 1.55), (0.2, 0.2, 0.04), chamfer=0.01)
    for x, y in ((-0.09, -0.33), (0.09, -0.33), (-0.09, -0.51), (0.09, -0.51)):
        piece.beam("iron", (x, y, 1.55), (x, y, 1.86), 0.018)


def headframe(piece: Piece) -> None:
    """Timber headframe over the old shaft, 13 m: four leaning legs, X braces, the sheave and its back stay."""
    top = 12.6
    feet, heads = [(-1.8, -1.8), (1.8, -1.8), (1.8, 1.8), (-1.8, 1.8)], [(-0.95, -0.95), (0.95, -0.95), (0.95, 0.95), (-0.95, 0.95)]
    for (fx, fy), (hx, hy) in zip(feet, heads):
        piece.beam("wood", (fx, fy, -0.3), (hx, hy, top), 0.3, shade=0.8)
        piece.solid((fx - 0.2, fy - 0.2, 0), (fx + 0.2, fy + 0.2, 3.0))
    for level in range(4):
        low, high = level * top / 4.0 + 0.6, (level + 1) * top / 4.0
        for side in range(4):
            a, b = side, (side + 1) % 4
            at = lambda corner, z: tuple(feet[corner][i] + (heads[corner][i] - feet[corner][i]) * z / top for i in (0, 1)) + (z,)
            piece.beam("wood", at(a, low), at(b, high), 0.14, shade=0.7)
            piece.beam("wood", at(a, high), at(b, high), 0.18, shade=0.75)
    for index in range(9):
        piece.block("plank", (-1.0 + index * 0.25, 0, top + 0.1), (0.23, 2.2, 0.07), chamfer=0.01)
    for side in (-1, 1):
        piece.beam("wood", (side * 0.6, -0.9, top + 0.1), (side * 0.6, -0.9, top + 1.4), 0.16)
        piece.beam("wood", (side * 0.6, 0.9, top + 0.1), (side * 0.6, 0.9, top + 1.4), 0.16)
        piece.beam("wood", (side * 0.6, -0.9, top + 1.4), (side * 0.6, 0.9, top + 1.4), 0.16)
    wheel = Matrix.Translation((0, 0, top + 1.55)) @ Matrix.Rotation(math.pi / 2, 4, "Y")
    piece.lathe("iron", [(1.35, -0.09), (1.45, -0.06), (1.45, 0.06), (1.35, 0.09)], 28, frame=wheel)
    piece.lathe("iron", [(0.18, -0.12), (0.18, 0.12)], 10, frame=wheel)
    for spoke in range(8):
        turn = math.tau * spoke / 8
        piece.beam("iron", (0, 0.16 * math.cos(turn), top + 1.55 + 0.16 * math.sin(turn)), (0, 1.36 * math.cos(turn), top + 1.55 + 1.36 * math.sin(turn)), 0.05)
    piece.beam("wood", (0, 6.5, -0.3), (0, 0.9, top - 1.0), 0.32, shade=0.75)
    piece.solid((-0.25, 5.6, 0), (0.25, 6.9, 1.2))
    piece.beam("iron", (0, -1.35, top + 1.55), (0, -1.35, 2.0), 0.03)
    for rung in range(int(top / 0.4)):
        z = 0.4 + rung * 0.4
        piece.beam("wood", (-0.35, -1.85 + 0.85 * z / top, z), (0.35, -1.85 + 0.85 * z / top, z), 0.05)


def winch_house(piece: Piece) -> None:
    """Open shed of the winch: four posts, a plank roof and the drum with its great flywheel (the photo's)."""
    for x in (-2.2, 2.2):
        for y in (-1.6, 1.6):
            piece.beam("wood", (x, y, 0), (x, y, 2.9 + (0.5 if y < 0 else 0.0)), 0.2, shade=0.75)
            piece.solid((x - 0.14, y - 0.14, 0), (x + 0.14, y + 0.14, 2.8))
    for index in range(12):
        x = -2.5 + index * 0.455
        piece.block("plank", (x, 0, 3.35), (0.43, 3.9, 0.07), (math.degrees(math.atan2(0.5, 3.2)), 0, 0), 0.01)
    drum = Matrix.Translation((0, 0.2, 1.0)) @ Matrix.Rotation(math.pi / 2, 4, "Y")
    piece.lathe("wood", [(0.42, -1.2), (0.45, -1.15), (0.45, 1.15), (0.42, 1.2)], 14, frame=drum, shade=0.8)
    piece.lathe("iron", [(0.1, -1.7), (0.1, 1.7)], 8, frame=drum)
    wheel = Matrix.Translation((1.55, 0.2, 1.0)) @ Matrix.Rotation(math.pi / 2, 4, "Y")
    piece.lathe("iron", [(0.82, -0.07), (0.9, -0.05), (0.9, 0.05), (0.82, 0.07)], 26, frame=wheel)
    for spoke in range(6):
        turn = math.tau * spoke / 6
        piece.beam("iron", (1.55, 0.2 + 0.1 * math.cos(turn), 1.0 + 0.1 * math.sin(turn)), (1.55, 0.2 + 0.84 * math.cos(turn), 1.0 + 0.84 * math.sin(turn)), 0.05)
    for x in (-1.3, 1.3):
        piece.prism("wood", [(-0.15, 0), (0.15, 0), (0.1, 1.1), (-0.1, 1.1)], x - 0.12, x + 0.12, axis="X", shade=0.7)
    piece.solid((-1.4, -0.4, 0), (1.9, 0.8, 1.5))


def ore_heap(piece: Piece) -> None:
    piece.scatter("rock", 70, (2.4, 1.9), (0.12, 0.42), 1.3)
    piece.scatter("ore", 18, (1.6, 1.2), (0.1, 0.24), 1.1)
    piece.ring_solid(1.8, 0, 0.9, 10)


def log_ramp(piece: Piece) -> None:
    """The den's shortcut: eight lashed logs 3.6 m long from the hinge (origin) out to -Y, as wide as the
    ledge's tunnel; the collision is a thin slab so its far end meets the floor under a step's height."""
    for index in range(8):
        x = -1.47 + index * 0.42
        piece.lathe("wood", [(0.19, 0.0), (0.21, 0.3), (0.2, 3.3), (0.17, 3.6)], 9, frame=Matrix.Translation((x, 0, 0.2)) @ Matrix.Rotation(math.pi / 2, 4, "X"), shade=piece.random.uniform(0.55, 0.8))
    for y in (-0.5, -3.1):
        piece.beam("wood", (-1.7, y, 0.42), (1.7, y, 0.42), 0.12, shade=0.5)
    piece.solid((-1.65, -3.6, 0.0), (1.65, 0.0, 0.3))


def nest(piece: Piece) -> None:
    """Where the wolves sleep: a ring of sticks and dry grass, gnawed bones in it."""
    for index in range(26):
        turn, away = piece.random.uniform(0, math.tau), piece.random.uniform(0.8, 1.5)
        lean = turn + piece.random.uniform(1.2, 1.9)
        x, y = away * math.cos(turn), away * math.sin(turn)
        reach = piece.random.uniform(0.3, 0.7)
        piece.beam("wood", (x - reach * math.cos(lean), y - reach * math.sin(lean), 0.05), (x + reach * math.cos(lean), y + reach * math.sin(lean), piece.random.uniform(0.05, 0.25)), 0.05, shade=0.5)
    piece.scatter("straw", 40, (1.3, 1.1), (0.15, 0.3), 0.18)


def glowcaps(piece: Piece, count: int) -> None:
    """Pale mushrooms that glow faintly in the dark of the den."""
    for _ in range(count):
        x, y, tall = piece.random.gauss(0, 0.3), piece.random.gauss(0, 0.3), piece.random.uniform(0.08, 0.3)
        cap = tall * piece.random.uniform(0.5, 0.9)
        piece.lathe("bone", [(0.025, 0.0), (0.02, tall)], 6, (x, y, 0.0))
        piece.lathe("glowcap", [(0.01, tall - 0.02), (cap, tall), (cap * 0.7, tall + cap * 0.35), (0.01, tall + cap * 0.45)], 9, (x, y, 0.0))


def fern(piece: Piece, count: int, length: float) -> None:
    """A clump of fronds arching out of a crack (leaf cards, two-sided)."""
    corners = ((0, 0), (1, 0), (1, 1), (0, 1))
    for index in range(count):
        turn = math.tau * index / count + piece.random.uniform(-0.2, 0.2)
        for segment in range(3):
            rise, size = 0.5 - segment * 0.55, length / 3.0
            frame = Matrix.Rotation(turn, 4, "Z") @ Matrix.Translation((0, segment * size * 0.92, 0.05 + segment * 0.12)) @ Matrix.Rotation(rise, 4, "X")
            start = len(piece.mesh.faces)
            piece.add("leaf", [((a - 0.5) * size * 0.8, b * size, 0.0) for a, b in corners], [(0, 1, 2, 3)], piece.random.uniform(0.7, 1.0), frame)
            piece.mesh.faces.ensure_lookup_table()
            for loop, uv in zip(piece.mesh.faces[start].loops, corners):
                loop[piece.uv].uv = uv


def icicles(piece: Piece) -> None:
    for _ in range(14):
        x, y, tall = piece.random.uniform(-1.2, 1.2), piece.random.uniform(-0.3, 0.3), piece.random.uniform(0.3, 1.2)
        piece.lathe("ice", [(0.01, -tall), (0.05, -tall * 0.5), (0.09, 0.0)], 6, (x, y, 0.0))


PIECES = {
    "tunnel_a": tunnel,
    "tunnel_b": tunnel,
    "tunnel_slope": lambda p: tunnel(p, 0.0, 1.6),
    "tunnel_bend": lambda p: tunnel(p, 45.0),
    "chamber_s": lambda p: chamber(p, 6.5, 5.5, (90, 270)),
    "chamber_m": lambda p: chamber(p, 8.5, 6.5, (0, 90, 180, 270)),
    "chamber_arena": lambda p: chamber(p, 12.5, 9.0, (45, 135, 270), 3.0),
    "cave_collar": collar,
    "cave_mouth": mouth,
    "stalagmites_a": lambda p: spikes(p, 7, 1.8, False),
    "stalagmites_b": lambda p: spikes(p, 4, 3.0, False),
    "stalactites": lambda p: spikes(p, 8, 1.6, True),
    "mine_frame": lambda p: mine_frame(p, False),
    "mine_frame_broken": lambda p: mine_frame(p, True),
    "rails": rails,
    "cart": cart,
    "crystals_a": lambda p: crystals(p, 9),
    "crystals_b": lambda p: crystals(p, 5),
    "lift": lift,
    "lantern": lantern,
    "headframe": headframe,
    "winch_house": winch_house,
    "ore_heap": ore_heap,
    "log_ramp": log_ramp,
    "nest": nest,
    "glowcaps": lambda p: glowcaps(p, 14),
    "fern": lambda p: fern(p, 9, 1.4),
    "icicles": icicles,
}


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for piece_name, build in PIECES.items():
        piece = Piece(piece_name)
        build(piece)
        piece.finish(slots)

    export_kit("cave_kit.glb")
