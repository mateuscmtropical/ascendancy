"""Pieces of the drowned cistern (boss_3, Mire): art/dungeons/mire_kit.glb. Same rules as build_dungeon_kit.py: one node
per piece, surfaces by name (DungeonSurfaces), -Y here is +Z in the game.

  drain_portal   the old city's drain, its bars burst outward: the mouth
  cistern_pillar, cistern_stump, vault_rib   what is left of the cistern's hall
  well_chain     22 m of chain with the ferryman's cage, down the middle of the well
  cell_bars, step_stone, sunk_boat, reeds
  goo_curtain, goo_sac, goo_mound   what the slime leaves: strands, a sac with what it is digesting, a crust
  fungus_shelf, fungus_tall         the light of the place
  bog_glob       what it spits

Usage:
  blender -b --factory-startup -P tools_src/build_dungeon_kit_mire.py
"""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

from dungeon_masonry import Piece, export_kit  # noqa: E402
from dungeon_organic import tube  # noqa: E402


def _ring(piece: Piece, slot: str, center: tuple, radius: float, thick: float, across: tuple, up: tuple, squash: float = 1.0) -> None:
    """A closed link: across and up span its plane."""
    across, up = Vector(across), Vector(up)
    spots = [Vector(center) + across * math.cos(turn) * radius + up * math.sin(turn) * radius * squash for turn in [math.tau * step / 12 for step in range(13)]]
    tube(piece, slot, [(*spot, thick) for spot in spots], 7, 1, 0.08, 0.9, 0.0)


def drain_portal(piece: Piece) -> None:
    """A round arch of dressed stone 6.8 m wide, 5 m high, half eaten by moss; the bars were burst from inside."""
    for ring, (radius, front, slot) in enumerate(((3.55, -2.9, "ashlar"), (4.35, -2.4, "trim"))):
        count = 15 + ring * 4

        for index in range(count):
            angle = math.pi * (index + 0.5) / count

            if ring == 1 and index in (3, 4, 15):
                continue

            size = (0.78, 1.7 + 0.3 * ring, math.pi * radius / count * 0.96)
            piece.block(slot, (math.cos(angle) * radius, front + size[1] / 2 - 0.4, 1.55 + math.sin(angle) * radius * 0.96), size, (0, 90 - math.degrees(angle) - 90, 0), 0.06, 0.05)

    for side in (-1, 1):
        for course in range(4):
            piece.block("ashlar", (side * 3.75, -2.35, 0.12 + course * 0.44), (1.25 + 0.12 * (course % 2), 1.9, 0.42), (0, 0, piece.random.uniform(-2, 2)), 0.06, 0.04)

        piece.hull([Vector((side * 3.75 + x, y, z)) for x in (-0.6, 0.6) for y in (-3.3, -1.4) for z in (-0.4, 2.4)])

    for index in range(7):  # bars, bent toward whoever comes
        x = -2.7 + index * 0.9
        top = 1.55 + math.sqrt(max(3.1**2 - x**2, 0.1)) * 0.96
        burst = 1.0 - abs(x) / 3.4
        tube(piece, "rust", [(x, -2.5, top + 0.3, 0.075), (x, -2.5, top - 0.5, 0.075), (x * 1.1, -2.6 - burst * 0.8, top - 1.1, 0.07), (x * 1.25, -2.8 - burst * 1.9, top - 1.4 - burst * 0.5, 0.05)], 7, 3, 0.05, 0.9)

        if abs(x) > 1.0:
            tube(piece, "rust", [(x, -2.5, -0.4, 0.075), (x, -2.5, 0.45, 0.075), (x * 1.12, -2.7 - burst * 0.4, 1.0, 0.06)], 7, 2, 0.05, 0.9)

    for x, long in ((-2.4, 1.4), (-1.1, 2.0), (0.4, 1.2), (1.6, 1.9), (2.6, 1.1)):
        top = 1.5 + math.sqrt(3.2**2 - x**2) * 0.96
        tube(piece, "goo", [(x, -2.9, top, 0.16), (x + 0.05, -2.95, top - long * 0.4, 0.07), (x, -2.9, top - long * 0.85, 0.05), (x, -2.9, top - long, 0.11), (x, -2.9, top - long - 0.12, 0.02)], 8, 3, 0.1, 1.0)


def _shaft(piece: Piece, height: float, tilt: float = 0.0) -> None:
    for course in range(int(height / 0.75)):
        z = course * 0.75
        piece.lathe("ashlar", [(0.68, 0.0), (0.72, 0.05), (0.72, 0.68), (0.68, 0.74)], 12, (tilt * z, 0, z), piece.random.uniform(0.75, 1.05), turn=piece.random.uniform(0, 1))


def cistern_pillar(piece: Piece) -> None:
    """9 m: a drum shaft on a square foot, its capital still carrying the start of two arches."""
    piece.block("trim", (0, 0, 0.1), (2.1, 2.1, 0.7), chamfer=0.1)
    piece.block("trim", (0, 0, 0.6), (1.75, 1.75, 0.36), chamfer=0.1)
    _shaft(piece, 7.0)
    piece.lathe("trim", [(0.7, 6.7), (0.85, 6.85), (1.05, 7.3), (1.15, 7.35), (1.15, 7.6), (0.5, 7.62)], 12, shade=0.9)

    for side in (-1, 1):
        for index in range(5):
            angle = math.radians(8 + index * 15)
            piece.block("ashlar", (side * (0.3 + (1 - math.cos(angle)) * 3.4 + 0.2), 0, 7.7 + math.sin(angle) * 3.0), (0.8, 1.0, 0.86), (0, side * (8 + index * 15), 0), 0.06, 0.05)

    piece.ring_solid(0.95, -0.4, 7.4, 8)


def cistern_stump(piece: Piece) -> None:
    piece.block("trim", (0, 0, 0.1), (2.1, 2.1, 0.7), chamfer=0.1)
    _shaft(piece, 2.3)
    piece.lathe("ashlar", [(0.7, 2.2), (0.72, 2.5), (0.4, 2.9)], 12, shade=0.9, ragged=0.5)

    for x, y, turn in ((1.9, -0.7, 20), (3.0, -0.1, 70)):  # its drums, rolled off
        from mathutils import Matrix

        frame = Matrix.Translation((x, y, 0.55)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(82), 4, "X")
        piece.lathe("ashlar", [(0.66, -0.38), (0.72, -0.33), (0.72, 0.33), (0.66, 0.38)], 12, shade=0.85, frame=frame)

    piece.ring_solid(0.95, -0.4, 2.6, 8)


def well_chain(piece: Piece) -> None:
    """Origin at the roof; links 0.7 m, and a cage at 19.4 m."""
    for index in range(29):
        z = -0.35 - index * 0.62
        across = (1, 0, 0) if index % 2 else (0, 1, 0)
        _ring(piece, "rust", (0, 0, z), 0.24, 0.075, across, (0, 0, 1), 1.55)

    low = -20.6
    piece.lathe("rust", [(1.0, 0.0), (1.05, 0.05), (1.0, 0.12)], 14, (0, 0, low), 0.9)
    piece.lathe("rust", [(0.2, 0.0), (0.9, -0.35), (1.0, -0.4), (0.2, 0.08)], 14, (0, 0, low + 2.2), 0.9)

    for bar in range(12):
        angle = math.tau * bar / 12

        if bar in (2, 3):
            continue

        tube(piece, "rust", [(math.cos(angle), math.sin(angle), low, 0.035), (math.cos(angle) * 1.05, math.sin(angle) * 1.05, low + 1.0, 0.035), (math.cos(angle) * 0.92, math.sin(angle) * 0.92, low + 1.85, 0.035)], 6, 2, 0.03, 0.9)

    for index in range(9):  # who was in it
        turn, away = piece.random.uniform(0, math.tau), piece.random.uniform(0.1, 0.6)
        spot = Vector((math.cos(turn) * away, math.sin(turn) * away, low + 0.16))
        way = Vector((math.cos(turn * 3), math.sin(turn * 3), 0.1)) * 0.22
        tube(piece, "bone", [(*(spot - way), 0.045), (*spot, 0.028), (*(spot + way), 0.045)], 6, 2, 0.1, 0.9)


def cell_bars(piece: Piece) -> None:
    """3.6 m of bars between two stone posts, a gap torn in the middle."""
    for side in (-1, 1):
        piece.block("ashlar", (side * 1.75, 0, 1.4), (0.5, 0.7, 3.2), chamfer=0.07)
        piece.solid((side * 1.75 - 0.25, -0.35, -0.2), (side * 1.75 + 0.25, 0.35, 3.0))

    piece.block("trim", (0, 0, 3.15), (4.1, 0.8, 0.36), chamfer=0.07)

    for index in range(9):
        x = -1.32 + index * 0.33

        if index in (3, 4, 5):
            tube(piece, "rust", [(x, 0, 3.0, 0.04), (x, 0, 2.2, 0.04), (x * 2.6, -0.35, 1.7, 0.03)], 6, 3, 0.05, 0.9)
        else:
            piece.beam("rust", (x, 0, -0.2), (x, 0, 3.05), 0.07)

    for z in (0.7, 2.4):
        for side in (-1, 1):
            piece.beam("rust", (side * 1.5, 0, z), (side * 0.7, 0, z), 0.09, 0.05)

    piece.solid((-1.5, -0.1, 0), (-0.75, 0.1, 3.0))
    piece.solid((0.75, -0.1, 0), (1.5, 0.1, 3.0))


def step_stone(piece: Piece) -> None:
    piece.block("trim", (0, 0, 0.02), (1.7, 1.5, 0.5), (1.5, -1, 8), 0.12, 0.08)
    piece.hull([Vector((x, y, z)) for x in (-0.8, 0.8) for y in (-0.7, 0.7) for z in (-0.3, 0.25)])


def sunk_boat(piece: Piece) -> None:
    """The ferryman's punt, 4.6 m, stern under."""
    for side in (-1, 1):
        for row in range(3):
            wide, high = 0.5 + row * 0.13, 0.1 + row * 0.2
            line = [(side * 0.12, -2.4, high + 0.35), (side * wide * 0.8, -1.5, high + 0.1), (side * wide, 0.0, high), (side * wide * 0.85, 1.6, high - 0.1), (side * wide * 0.7, 2.2, high - 0.15)]

            for start, end in zip(line, line[1:]):
                piece.beam("plank", start, end, 0.06, 0.23)

    for y in (-1.6, -0.5, 0.7, 1.7):
        piece.beam("wood", (-0.6, y, 0.42), (0.6, y, 0.42), 0.16, 0.05)

    piece.block("plank", (0, 0, 0.05), (0.95, 3.8, 0.06), (2, 0, 0))
    tube(piece, "wood", [(0.5, -1.2, 0.5, 0.035), (1.1, 0.8, 0.7, 0.035), (1.7, 2.6, 0.5, 0.03)], 7, 2, 0.03, 0.8)
    piece.solid((-0.7, -2.2, 0.0), (0.7, 2.1, 0.5))


def reeds(piece: Piece) -> None:
    for index in range(34):
        angle, away = piece.random.uniform(0, math.tau), piece.random.uniform(0.05, 1.5)
        x, y, tall = math.cos(angle) * away, math.sin(angle) * away, piece.random.uniform(1.1, 2.6)
        lean = Vector((piece.random.uniform(-0.35, 0.35), piece.random.uniform(-0.35, 0.35), 0))
        tube(piece, "grass", [(x, y, -0.2, 0.022), (x + lean.x * 0.3, y + lean.y * 0.3, tall * 0.6, 0.016), (x + lean.x, y + lean.y, tall, 0.004)], 4, 2, 0.0, piece.random.uniform(0.6, 1.0))

        if index % 4 == 0:
            tube(piece, "wood", [(x + lean.x * 0.75, y + lean.y * 0.75, tall * 0.84, 0.01), (x + lean.x * 0.83, y + lean.y * 0.83, tall * 0.91, 0.05), (x + lean.x * 0.95, y + lean.y * 0.95, tall * 0.99, 0.01)], 6, 2, 0.0, 0.6)


def goo_curtain(piece: Piece) -> None:
    """Origin at the roof; strands down to 4 m."""
    for index in range(12):
        x, y = -1.7 + index * 0.31 + piece.random.uniform(-0.1, 0.1), piece.random.uniform(-0.25, 0.25)
        long = piece.random.uniform(1.0, 4.0)
        tube(piece, "goo", [(x, y, 0.7, 0.3), (x, y, -0.1, 0.17), (x + 0.05, y, -long * 0.5, 0.055), (x, y, -long * 0.9, 0.05), (x, y, -long, 0.13), (x, y, -long - 0.16, 0.02)], 8, 3, 0.1, 1.0)


def goo_sac(piece: Piece) -> None:
    """1.5 m, with a helmet, a blade and bones hanging inside."""
    tube(piece, "goo", [(0, 0, -0.1, 0.95), (0.03, 0, 0.35, 1.0), (0, 0.04, 0.9, 0.82), (0, 0, 1.35, 0.42), (0.05, 0, 1.55, 0.06)], 14, 3, 0.09, 1.0)
    piece.lathe("iron", [(0.17, 0.0), (0.2, 0.12), (0.15, 0.27), (0.03, 0.34)], 9, (0.22, -0.2, 0.62), 0.9)
    piece.beam("iron", (-0.45, 0.1, 0.3), (0.15, -0.15, 1.05), 0.07, 0.02)
    piece.beam("wood", (-0.55, 0.14, 0.2), (-0.45, 0.1, 0.32), 0.06)

    for index in range(6):
        turn = piece.random.uniform(0, math.tau)
        spot = Vector((math.cos(turn) * 0.4, math.sin(turn) * 0.4, piece.random.uniform(0.15, 0.9)))
        way = Vector((math.sin(turn * 2), math.cos(turn), 0.4)).normalized() * 0.2
        tube(piece, "bone", [(*(spot - way), 0.045), (*spot, 0.026), (*(spot + way), 0.045)], 6, 2, 0.1, 0.9)

    for turn in range(7):
        angle = math.tau * turn / 7
        tube(piece, "goo", [(math.cos(angle) * 0.7, math.sin(angle) * 0.7, 0.2, 0.22), (math.cos(angle) * 1.2, math.sin(angle) * 1.2, 0.02, 0.12), (math.cos(angle + 0.2) * 1.8, math.sin(angle + 0.2) * 1.8, -0.02, 0.03)], 7, 3, 0.1, 1.0)

    piece.ring_solid(0.85, -0.2, 1.3, 8)


SPILL = ((1.05, -0.06), (1.0, 0.004), (0.95, 0.04), (0.84, 0.066), (0.6, 0.082), (0.3, 0.09), (0.02, 0.092))  # (share of the outline, height)


def goo_mound(piece: Piece) -> None:
    """What a slime leaves where it sat: one sheet with a wandering outline, thick as a finger, that dies on the ground."""
    sides = 40
    waves = [(count, deep, piece.random.uniform(0, math.tau)) for count, deep in ((2, 0.16), (3, 0.15), (5, 0.1), (9, 0.035))]
    outline = [1.55 * (1 + sum(deep * math.sin(count * math.tau * side / sides + phase) for count, deep, phase in waves)) for side in range(sides)]
    points = [(math.cos(math.tau * side / sides) * outline[side] * share, math.sin(math.tau * side / sides) * outline[side] * share, height) for share, height in SPILL for side in range(sides)]
    faces = [(ring * sides + side, ring * sides + (side + 1) % sides, (ring + 1) * sides + (side + 1) % sides, (ring + 1) * sides + side) for ring in range(len(SPILL) - 1) for side in range(sides)]
    faces.append(tuple(range((len(SPILL) - 1) * sides, len(SPILL) * sides)))
    piece.add("goo", points, faces, 1.0, None, True)

    for _ in range(9):
        angle, away = piece.random.uniform(0, math.tau), piece.random.uniform(0.1, 1.05)
        size = piece.random.uniform(0.04, 0.15)
        piece.lathe("goo", [(size * 1.25, -0.02), (size, size * 0.3), (size * 0.72, size * 0.62), (size * 0.3, size * 0.82), (0.01, size * 0.86)], 11, (math.cos(angle) * away, math.sin(angle) * away, 0.075), 1.0, True)


def _cap(piece: Piece, x: float, y: float, z: float, wide: float) -> None:
    piece.lathe("canvas", [(wide * 0.3, -0.12 * wide), (wide * 0.97, 0.0), (wide, 0.08 * wide), (wide * 0.75, 0.36 * wide), (wide * 0.35, 0.52 * wide), (0.01, 0.56 * wide)], 14, (x, y, z), 0.62, True)
    piece.lathe("fungus", [(wide * 0.18, -0.16 * wide), (wide * 0.9, -0.03 * wide), (wide * 0.9, -0.01 * wide), (wide * 0.2, -0.05 * wide)], 14, (x, y, z), 1.0, True)


def fungus_tall(piece: Piece) -> None:
    """A stand of lamps: five stalks to 2.3 m, lit under the caps."""
    for x, y, tall, wide in ((0, 0, 2.3, 0.75), (0.7, -0.35, 1.5, 0.5), (-0.6, -0.4, 1.15, 0.42), (0.35, 0.6, 0.8, 0.32), (-0.45, 0.5, 1.75, 0.5), (1.1, 0.2, 0.55, 0.24)):
        bend = piece.random.uniform(-0.2, 0.2)
        tube(piece, "bone", [(x, y, -0.2, 0.13 * wide + 0.05), (x + bend * 0.6, y, tall * 0.5, 0.09 * wide + 0.03), (x + bend, y, tall, 0.08 * wide + 0.03)], 8, 3, 0.08, 0.75)
        _cap(piece, x + bend, y, tall, wide)


def fungus_shelf(piece: Piece) -> None:
    """Against a wall behind it (+Y)."""
    for index in range(9):
        x, z = piece.random.uniform(-1.3, 1.3), piece.random.uniform(-0.7, 1.4)
        wide = piece.random.uniform(0.28, 0.62)
        _cap(piece, x, 0.1, z, wide)


def bog_glob(piece: Piece) -> None:
    tube(piece, "goo", [(0, 0, -0.42, 0.08), (0, 0, -0.25, 0.34), (0.02, 0, 0.0, 0.45), (0, 0, 0.26, 0.32), (0, 0, 0.44, 0.06)], 12, 2, 0.12, 1.0)


def goo_grate(piece: Piece) -> None:
    """A drain in the floor, its bars pushed up from below (features/floor/goo_vent.gd)."""
    piece.lathe("trim", [(1.02, -0.2), (1.02, 0.07), (0.96, 0.1), (0.8, 0.08), (0.78, -0.2)], 18, shade=0.75)
    piece.lathe("dark", [(0.8, 0.02), (0.0, 0.021)], 18, shade=1.0)

    for index in range(5):
        x = -0.56 + index * 0.28
        half = math.sqrt(0.8**2 - x**2)
        up = 0.07 + 0.22 * (1 - abs(x) / 0.8) * piece.random.uniform(0.5, 1.0)
        piece.beam("rust", (x, -half, 0.05), (x * 1.1, -0.08, up), 0.06)

        if index % 2 == 0:
            piece.beam("rust", (x * 1.1, 0.12, up * 1.3), (x, half, 0.05), 0.06)

    for index in range(6):
        angle = math.tau * index / 6 + piece.random.uniform(-0.3, 0.3)
        tube(piece, "goo", [(math.cos(angle) * 0.7, math.sin(angle) * 0.7, 0.05, 0.12), (math.cos(angle) * 1.05, math.sin(angle) * 1.05, 0.08, 0.1), (math.cos(angle) * 1.4, math.sin(angle) * 1.4, -0.02, 0.03)], 7, 3, 0.1, 1.0)


JET = ((0.0, 0.62), (0.25, 0.46), (0.7, 0.36), (1.3, 0.31), (1.9, 0.33), (2.35, 0.42), (2.65, 0.58), (2.85, 0.8))  # (height, radius)


def goo_jet(piece: Piece) -> None:
    """3.4 m of slime thrown up out of the grate, opening in a torn crown: the game stretches it."""
    sides, points, faces = 42, [], []
    tears = [(count, deep, piece.random.uniform(0, math.tau)) for count, deep in ((3, 0.22), (7, 0.3), (11, 0.12))]

    for height, radius in JET:
        crown = max(0.0, (height - 1.9) / 0.95) ** 1.6

        for side in range(sides):
            angle = math.tau * side / sides
            tear = sum(deep * math.sin(count * angle + phase) for count, deep, phase in tears)
            strand = 1.0 + 0.07 * math.sin(5 * angle + height * 2.4) + 0.05 * math.sin(9 * angle - height * 3.1)
            reach = radius * strand * (1.0 + 0.28 * tear * crown)
            points.append((math.cos(angle) * reach, math.sin(angle) * reach, height - 0.1 + 0.75 * tear * crown))

    for ring in range(len(JET) - 1):
        for side in range(sides):
            corners = (ring * sides + side, ring * sides + (side + 1) % sides, (ring + 1) * sides + (side + 1) % sides, (ring + 1) * sides + side)
            faces.append(corners)

    piece.add("goo", points, faces, 1.0, None, True)
    # the inside of the crown, seen from above
    inner = [(x * 0.94, y * 0.94, z) for x, y, z in points[4 * sides:]]
    piece.add("goo", inner, [face[::-1] for face in faces[: (len(JET) - 5) * sides]], 0.8, None, True)

    for _ in range(14):
        angle, away, up = piece.random.uniform(0, math.tau), piece.random.uniform(0.35, 1.15), piece.random.uniform(2.3, 3.5)
        size = piece.random.uniform(0.04, 0.1)
        piece.lathe("goo", [(0.0, -size * 1.5), (size * 0.8, -size * 0.5), (size, size * 0.3), (size * 0.5, size * 0.95), (0.0, size * 1.05)], 8, (math.cos(angle) * away, math.sin(angle) * away, up), 1.0, True)


def goo_drop(piece: Piece) -> None:
    tube(piece, "goo", [(-0.13, 0, 0, 0.02), (-0.05, 0, 0.01, 0.075), (0.05, 0, 0, 0.085), (0.12, 0, 0, 0.02)], 7, 2, 0.1, 1.0)


BUILDS = (drain_portal, cistern_pillar, cistern_stump, well_chain, cell_bars, step_stone, sunk_boat, reeds, goo_curtain, goo_sac, goo_mound, fungus_tall, fungus_shelf, bog_glob, goo_grate, goo_jet, goo_drop)

if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for build in BUILDS:
        piece = Piece(build.__name__)
        build(piece)
        piece.finish(slots)

    export_kit("mire_kit.glb")
