"""The link towers, from where the wardens watched the great chain, and what lives on them now: art/dungeons/link_tower_kit.glb.
Same rules as build_dungeon_kit.py: one node per piece, surfaces by name (DungeonSurfaces), -Y here is +Z in the game.

  link_tower   20 m of drum with the stair wound once round it, the watch walk on top and the iron eye the chain ran through
  roc_nest     branches, bones and a kite that did not come back; 7 m across, low enough to step over
  roc_egg      one, a metre tall

Usage:
  blender -b --factory-startup -P tools_src/build_link_tower.py
"""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

from build_dungeon_kit_citadel import skull  # noqa: E402
from build_dungeon_kit_ravine import leaves  # noqa: E402
from dungeon_masonry import Piece, export_kit  # noqa: E402
from dungeon_organic import root, tube  # noqa: E402

DRUM, HEIGHT = 4.2, 20.0
WALK, RIM = 5.9, 6.4  # outer edge of the stair, and of the watch walk
STEPS, ROUND = 64, 0.95  # of a whole turn
WALK_SPAN = 280.0  # degrees of the watch walk; the rest is open over the stair


def at(angle: float, radius: float, z: float) -> Vector:
    return Vector((math.cos(angle) * radius, math.sin(angle) * radius, z))


def wedge(piece: Piece, start: float, end: float, inner: float, outer: float, low: float, high: float, deep: float) -> None:
    """A slice of ring to stand on, its top going from low to high."""
    piece.hull([at(angle, radius, top - down) for angle, top in ((start, low), (end, high)) for radius in (inner, outer) for down in (0, deep)])


def drum(piece: Piece) -> None:
    rows = []
    z = -5.0

    while z < HEIGHT - 0.1:  # courses, each a little in or out
        rows += [(DRUM + 0.3 * max(0.0, (1.5 - z) / 6.5) + piece.random.uniform(-0.035, 0.035), z), (DRUM + 0.3 * max(0.0, (1.5 - z) / 6.5), z + 0.62)]
        z += 0.66

    piece.lathe("rubble", rows + [(DRUM, HEIGHT - 0.02)], 40)
    piece.lathe("flag", [(DRUM + 0.1, HEIGHT - 0.03), (0.0, HEIGHT)], 40)

    for z, wide in ((0.2, 0.42), (HEIGHT * 0.52, 0.16), (HEIGHT - 1.7, 0.22)):
        piece.lathe("trim", [(DRUM, z - 0.24), (DRUM + wide, z - 0.18), (DRUM + wide, z + 0.16), (DRUM, z + 0.3)], 40)

    for _ in range(120):  # stones that stand out
        angle, z = piece.random.uniform(0, math.tau), piece.random.uniform(0.6, HEIGHT - 2)
        piece.block("rubble", tuple(at(angle, DRUM + 0.03, z)), (0.22, piece.random.uniform(0.5, 1.0), piece.random.uniform(0.3, 0.5)), (0, 0, math.degrees(angle)), 0.05, 0.03)

    for angle, z in ((2.6, 3.6), (4.4, 9.0), (0.9, 13.6), (5.6, 16.2), (3.4, 14.6)):  # slits to look out
        piece.block("dark", tuple(at(angle, DRUM + 0.02, z)), (0.12, 0.26, 1.3), (0, 0, math.degrees(angle)), 0.01)

        for side in (-1, 1):
            piece.block("trim", tuple(at(angle + side * 0.075, DRUM + 0.06, z)), (0.3, 0.26, 1.7), (0, 0, math.degrees(angle)), 0.04)

        piece.block("trim", tuple(at(angle, DRUM + 0.06, z + 0.92)), (0.34, 0.9, 0.24), (0, 0, math.degrees(angle)), 0.04)

    # the door, walled up long ago
    turn = math.degrees(5.0)

    for side in (-1, 1):
        piece.block("trim", tuple(at(5.0 + side * 0.2, DRUM + 0.12, 1.1)), (0.5, 0.42, 2.5), (0, 0, turn), 0.05)

    piece.block("trim", tuple(at(5.0, DRUM + 0.12, 2.55)), (0.56, 2.3, 0.45), (0, 0, turn), 0.06)
    piece.ring_solid(DRUM + 0.12, -5.0, HEIGHT, 24)


def stair(piece: Piece) -> None:
    each = math.tau * ROUND / STEPS
    rise = HEIGHT / STEPS
    middle, wide = (DRUM + WALK) / 2 - 0.1, WALK - DRUM + 0.2

    for index in range(STEPS):
        angle, top = (index + 0.5) * each, (index + 1) * rise
        worn = piece.random.uniform(-1.2, 1.2)
        piece.block("ashlar", tuple(at(angle, middle, top - 0.2)), (wide, middle * each * 1.12, 0.4), (worn, worn * 0.4, math.degrees(angle)), 0.05, 0.02)

        if index % 2 == 0:  # the arm that holds it
            piece.block("trim", tuple(at(angle, DRUM + 0.55, top - 0.62)), (1.3, 0.34, 0.5), (0, 0, math.degrees(angle)), 0.06)
            piece.block("trim", tuple(at(angle, DRUM + 0.3, top - 1.02)), (0.7, 0.3, 0.42), (0, 0, math.degrees(angle)), 0.06)

        # the low wall at the open side, with gaps where it fell
        if index % 16 not in (5, 6, 12) and index > 1:
            piece.block("rubble", tuple(at(angle, WALK - 0.06, top + 0.32)), (0.34, middle * each * 1.24, 0.95 + piece.random.uniform(-0.12, 0.1)), (0, 0, math.degrees(angle)), 0.05, 0.03)
            wedge(piece, angle - each / 2, angle + each / 2, WALK - 0.2, WALK + 0.12, top + 0.75, top + 0.75, 1.2)

    for index in range(0, STEPS, 4):
        start, end = index * each, (index + 4) * each
        wedge(piece, start, end, DRUM - 0.3, WALK, index * rise, (index + 4) * rise, 0.7)

    # a landing at the foot
    piece.block("ashlar", tuple(at(-0.13, middle, -0.12)), (wide + 0.4, 1.5, 0.4), (0, 0, -8), 0.06)


def watch_walk(piece: Piece) -> None:
    start = math.tau * ROUND
    count = 28
    each = math.radians(WALK_SPAN) / count

    for index in range(count):
        angle = start + (index + 0.5) * each
        turn = math.degrees(angle)
        piece.block("flag", tuple(at(angle, (DRUM + RIM) / 2 - 0.1, HEIGHT - 0.2)), (RIM - DRUM + 0.3, RIM * each * 1.04, 0.4), (0, 0, turn), 0.04, 0.015)
        piece.block("trim", tuple(at(angle, DRUM + 0.75, HEIGHT - 0.7)), (1.7, 0.42, 0.6), (0, 0, turn), 0.07)
        piece.block("trim", tuple(at(angle, DRUM + 0.4, HEIGHT - 1.25)), (0.9, 0.38, 0.55), (0, 0, turn), 0.07)

        if index % 9 not in (4, 5):  # the wall round it, a tooth on every other stone
            tall = 0.75 if index % 2 else 1.45
            tall -= piece.random.uniform(0.0, 0.35) if index % 5 == 2 else 0.0
            piece.block("rubble", tuple(at(angle, RIM - 0.2, HEIGHT + tall / 2)), (0.45, RIM * each * 1.02, tall), (0, 0, turn), 0.06, 0.03)
            wedge(piece, angle - each / 2, angle + each / 2, RIM - 0.42, RIM + 0.02, HEIGHT + tall, HEIGHT + tall, tall)

    for index in range(0, count, 2):
        wedge(piece, start + index * each, start + (index + 2) * each, DRUM - 0.3, RIM, HEIGHT, HEIGHT, 0.5)


def chain_eye(piece: Piece) -> None:
    """What the tower was for: the iron eye on its stone arm, and the last link still in it."""
    angle = math.radians(150)
    turn = math.degrees(angle)

    for step in range(4):
        piece.block("trim", tuple(at(angle, DRUM + 0.7 + step * 0.75, 15.0 + step * 0.42)), (1.5, 2.3 - step * 0.2, 1.3 + step * 0.12), (0, 0, turn), 0.09, 0.03)

    out, side = at(angle, 1, 0), at(angle + math.pi / 2, 1, 0)
    eye = at(angle, 8.7, 16.3)
    loop = [tuple(eye + out * 1.25 * math.cos(math.tau * index / 16) + Vector((0, 0, 1.25 * math.sin(math.tau * index / 16)))) + (0.25,) for index in range(17)]
    tube(piece, "iron", loop, 9, 1, 0.03)
    link = eye + Vector((0, 0, -2.6))
    half = [tuple(link + side * 0.95 * math.cos(turn_) + Vector((0, 0, 1.9 * math.sin(turn_)))) + (0.24,) for turn_ in [math.radians(-28 + 236 * index / 14) for index in range(15)]]
    tube(piece, "rust", half, 9, 1, 0.04)

    for step in range(3):  # iron straps on the arm
        piece.block("iron", tuple(at(angle, DRUM + 1.0 + step * 0.9, 15.75 + step * 0.45)), (0.22, 2.4 - step * 0.2, 0.12), (0, -28, turn), 0.02)


def link_tower(piece: Piece) -> None:
    drum(piece)
    stair(piece)
    watch_walk(piece)
    chain_eye(piece)
    piece.scatter("rubble", 26, (7.5, 7.5), (0.4, 1.1), 0.2)
    root(piece, [(4.6, -1.6, -0.4), (4.4, -1.4, 1.2), (4.25, -1.9, 3.0), (3.9, -2.2, 4.9)], 0.22, 0.05, 7, 5)

    for angle, top, long in ((2.2, 18.4, 5.0), (4.8, 18.2, 6.5), (0.5, 9.8, 3.2), (3.8, 11.0, 4.0)):
        leaves(piece, tuple(at(angle, DRUM + 0.2, top - long * 0.2)), (0.7, 0.7, long * 0.28), 26, 0.7, True)
        leaves(piece, tuple(at(angle, DRUM + 0.2, top)), (0.8, 0.8, 0.3), 14, 0.75, True)


def roc_nest(piece: Piece) -> None:
    for index in range(170):
        turn = math.tau * index / 170 * 3 + piece.random.uniform(-0.1, 0.1)
        layer = index / 170
        reach = 3.45 - 0.35 * layer + piece.random.uniform(-0.35, 0.3)
        lean = turn + math.pi / 2 + piece.random.uniform(-0.45, 0.45)
        middle = at(turn, reach, 0.08 + 0.5 * layer + piece.random.uniform(-0.05, 0.08))
        way = Vector((math.cos(lean), math.sin(lean), piece.random.uniform(-0.12, 0.22))) * piece.random.uniform(0.8, 1.7)
        thick = piece.random.uniform(0.05, 0.13)
        tube(piece, "root" if index % 4 else "wood", [(*(middle - way), thick), (*(middle + at(turn, 0.1, 0.05)), thick * 0.9), (*(middle + way), thick * 0.35)], 5, 2)

    piece.lathe("canvas", [(3.1, 0.3), (2.3, 0.16), (1.2, 0.1), (0.0, 0.09)], 22, shade=0.75)

    for index in range(70):  # grass she laid over it
        turn, reach = piece.random.uniform(0, math.tau), piece.random.uniform(0.4, 2.9)
        middle = at(turn, reach, 0.14 + 0.06 * reach)
        way = at(piece.random.uniform(0, math.tau), piece.random.uniform(0.3, 0.6), 0)
        tube(piece, "canvas", [(*(middle - way), 0.018), (*(middle + Vector((0, 0, 0.05))), 0.022), (*(middle + way), 0.01)], 3, 1)

    piece.scatter("bone", 16, (2.7, 2.7), (0.1, 0.32), 0.12)
    skull(piece, (-2.2, 1.0, 0.42), 0.5)
    # the kite of the girl from Glasshaven
    middle = at(0.6, 3.0, 0.85)
    points = [middle + Vector(way) for way in ((0, 0, 0.75), (0.5, 0.15, 0.1), (0, 0.1, -0.6), (-0.5, 0.15, 0.1))]
    piece.add("cloth", points, [(0, 1, 2), (0, 2, 3)], 1.0)
    tube(piece, "wood", [(*points[0], 0.02), (*points[2], 0.02)], 4, 1)
    tube(piece, "wood", [(*points[1], 0.02), (*points[3], 0.02)], 4, 1)
    tube(piece, "cloth", [(*points[2], 0.03), (*(points[2] + Vector((0.5, -0.5, -0.05))), 0.03), (*(points[2] + Vector((0.8, -1.2, 0.05))), 0.03)], 4, 3)

    for index in range(16):  # a low bank to walk over
        start, end = math.tau * index / 16, math.tau * (index + 1) / 16
        piece.hull([at(angle, radius, z) for angle in (start, end) for radius, z in ((4.0, 0.0), (3.3, 0.42), (2.7, 0.2), (2.7, 0.0))])


def roc_egg(piece: Piece) -> None:
    profile = [(0.36 * math.sin(math.pi * step / 12) * (1.12 - 0.24 * step / 12), 0.5 - 0.5 * math.cos(math.pi * step / 12)) for step in range(13)]
    piece.lathe("bone", profile, 20, smooth=True)

    for _ in range(46):
        turn, step = piece.random.uniform(0, math.tau), piece.random.uniform(0.12, 0.88)
        reach = 0.36 * math.sin(math.pi * step) * (1.12 - 0.24 * step)
        piece.block("slate", tuple(at(turn, reach * 0.99, 0.5 - 0.5 * math.cos(math.pi * step))), (0.02, piece.random.uniform(0.03, 0.09), piece.random.uniform(0.03, 0.08)), (0, math.degrees(math.pi / 2 - math.pi * step) * 0.8, math.degrees(turn)), 0.008)

    piece.ring_solid(0.36, 0.0, 0.95, 8)


BUILDS = (link_tower, roc_nest, roc_egg)

if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for build in BUILDS:
        piece = Piece(build.__name__)
        build(piece)
        piece.finish(slots)

    export_kit("link_tower_kit.glb")
