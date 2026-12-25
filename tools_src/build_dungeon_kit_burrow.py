"""Pieces of the wolves' burrow (boss mini_north): art/dungeons/burrow_kit.glb. Same rules as build_dungeon_kit.py: one
node per piece, surfaces by name (DungeonSurfaces), -Y here is +Z in the game.

  dead_tree      the giant that died over the den, 19 m: what one sees of it from the end of the gorge
  root_arch      its roots, spilling over the bluff round the mouth
  root_column, root_hang, root_snake   the same roots inside: floor to roof, off the roof, over the floor
  ice_fall, icicles, ice_spike   the frozen stream, and what Frostmane's cold draws out of the ground
  cradle, cradle_load, cradle_wreck   the pillars of ice of the den (FallingLoad): a heavy landing brings one down
  ribs, beast_skull, bone_heap, nest, snow_bank, hunter_sled

Usage:
  blender -b --factory-startup -P tools_src/build_dungeon_kit_burrow.py
"""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

from dungeon_masonry import Piece, export_kit  # noqa: E402
from dungeon_organic import root, spike, tube  # noqa: E402


def dead_tree(piece: Piece) -> None:
    """Hollow, split by lightning, leaning over the mouth."""
    tube(piece, "root", [(0.3, 0.6, -3.0, 3.6), (0.1, 0.2, 0.0, 2.7), (-0.2, -0.3, 3.2, 1.95), (-0.5, -0.9, 7.0, 1.6), (-0.3, -1.6, 10.5, 1.3), (0.2, -2.4, 13.6, 0.95)], 18, 5, 0.2, 0.9, 0.35)

    for turn in range(7):  # the splinters of the break
        angle = math.tau * turn / 7
        spot = Vector((0.2 + math.cos(angle) * 0.62, -2.4 + math.sin(angle) * 0.62, 13.2))
        tall = piece.random.uniform(0.7, 2.6)
        tube(piece, "root", [(*spot, 0.3), (*(spot + Vector((math.cos(angle) * 0.1, math.sin(angle) * 0.1, tall * 0.6))), 0.19), (*(spot + Vector((math.cos(angle) * 0.25, math.sin(angle) * 0.25, tall))), 0.02)], 5, 2, 0.1, 0.8)

    boughs = [
        [(-0.4, -0.7, 6.4), (-3.2, -1.6, 8.2), (-6.0, -1.4, 8.9), (-8.4, -2.6, 11.2), (-10.0, -2.2, 13.4)],
        [(-0.2, -1.2, 8.8), (2.6, -2.4, 10.4), (5.2, -2.2, 10.7), (7.6, -3.6, 12.8), (8.4, -3.2, 15.2)],
        [(-0.3, -1.4, 10.0), (-2.0, -3.6, 11.8), (-2.8, -6.0, 12.2), (-4.6, -7.8, 14.0)],
        [(0.1, -2.0, 12.0), (1.4, -4.4, 13.4), (1.8, -6.8, 13.2), (3.4, -8.6, 14.4)],
        [(-0.4, -0.6, 7.6), (0.6, 2.4, 9.6), (0.2, 4.6, 11.4), (1.4, 6.2, 14.0)],
    ]

    for bough in boughs:
        root(piece, bough, 0.62, 0.07, 9, 5)

        for spot in bough[2:]:  # twigs clawing at the sky
            for _ in range(3):
                way = Vector((piece.random.uniform(-1, 1), piece.random.uniform(-1, 1), piece.random.uniform(0.1, 1.1)))
                middle, end = Vector(spot) + way * 1.0, Vector(spot) + way * 2.0 + Vector((0, 0, 0.5))
                tube(piece, "root", [(*spot, 0.13), (*middle, 0.08), (*end, 0.012)], 5, 3)

    for turn in range(11):  # roots gripping the top of the bluff
        angle = math.tau * turn / 11 + piece.random.uniform(-0.15, 0.15)
        far = piece.random.uniform(5.0, 8.0)
        line = [(math.cos(angle) * reach, math.sin(angle) * reach, height) for reach, height in ((1.8, 1.9), (3.1, 0.75), (far * 0.7, 0.2), (far, -1.6))]
        root(piece, line, 0.85, 0.2, 9, 3)

    piece.ring_solid(2.4, -1.0, 9.0, 8)


def root_arch(piece: Piece) -> None:
    """Origin on the ground of the mouth; the roots come down from 10 m over the bluff's face."""
    for side in (-1, 1):
        lines = [
            ([(1.6, 3.0, 10.8), (3.0, -1.2, 9.6), (3.7, -3.0, 6.6), (3.6, -3.1, 3.0), (4.1, -3.8, 0.7), (5.6, -5.4, -0.4)], 0.78, 0.4, 7),
            ([(3.4, 3.0, 10.6), (5.4, -0.8, 9.0), (6.4, -2.8, 5.6), (6.2, -3.4, 2.0), (7.6, -4.6, -0.4)], 0.6, 0.3, 6),
            ([(5.2, 3.4, 9.8), (8.0, 0.0, 7.8), (8.8, -2.2, 4.2), (9.8, -3.8, 0.8), (12.0, -4.8, -0.5)], 0.56, 0.24, 5),
            ([(0.6, 3.0, 10.8), (1.7, -1.4, 9.0), (2.5, -3.2, 6.4), (2.5, -3.4, 4.9), (2.0, -3.6, 3.8)], 0.36, 0.05, 6),
        ]

        for line, thick, thin, shoots in lines:
            root(piece, [(x * side, y, z) for x, y, z in line], thick, thin, 11, shoots, solid=thin > 0.2)

    # the crossed ones over the opening: a low brow one walks under
    root(piece, [(-4.4, -2.4, 7.4), (-2.0, -3.5, 5.9), (0.6, -3.6, 5.5), (2.8, -3.3, 5.8), (4.6, -2.6, 7.2)], 0.42, 0.3, 11, 9)
    root(piece, [(4.0, -2.2, 8.8), (1.4, -3.2, 7.2), (-1.4, -3.4, 6.7), (-4.0, -2.8, 6.9), (-5.6, -2.4, 5.4)], 0.34, 0.2, 9, 8)

    for index in range(9):  # beards of thin roots
        x = -3.0 + index * 0.75 + piece.random.uniform(-0.2, 0.2)
        long = piece.random.uniform(0.7, 1.9)
        tube(piece, "root", [(x, -3.5, 5.8, 0.06), (x + 0.1, -3.6, 5.8 - long * 0.5, 0.04), (x - 0.08, -3.5, 5.8 - long, 0.008)], 5, 3)


def root_column(piece: Piece) -> None:
    for strand in range(6):
        turn, reach = math.tau * strand / 6, 0.42
        spots = []

        for level, wide in ((-0.4, 2.6), (0.5, 1.5), (2.2, 1.0), (4.6, 0.85), (7.0, 1.0), (9.4, 1.7), (12.0, 3.0)):
            angle = turn + level * 0.24
            spots.append((math.cos(angle) * reach * wide, math.sin(angle) * reach * wide, level))

        root(piece, spots, 0.36, 0.3, 9, 3)

    piece.ring_solid(0.95, -0.4, 6.0, 8)


def root_hang(piece: Piece) -> None:
    """Origin where it leaves the roof."""
    for _ in range(7):
        x, y = piece.random.uniform(-0.9, 0.9), piece.random.uniform(-0.9, 0.9)
        long = piece.random.uniform(1.8, 5.2)
        root(piece, [(x * 0.4, y * 0.4, 1.4), (x * 0.8, y * 0.8, -long * 0.2), (x * 1.3, y * 1.2, -long * 0.6), (x * 1.0, y * 1.5, -long)], piece.random.uniform(0.1, 0.24), 0.015, 7, 2)


def root_snake(piece: Piece) -> None:
    """Over the ground, off the foot of a wall behind it (+Y)."""
    root(piece, [(-2.8, 1.2, 2.2), (-2.0, 0.2, 0.5), (-0.4, -0.5, 0.12), (1.2, -0.2, 0.2), (2.9, -0.8, -0.3)], 0.42, 0.14, 9, 5, solid=True)
    root(piece, [(-0.6, 1.4, 2.8), (0.2, 0.4, 0.9), (0.9, -0.9, 0.1), (1.3, -2.2, -0.2)], 0.3, 0.1, 9, 4)


def ice_fall(piece: Piece) -> None:
    """A stream that froze while falling, 7 m; one walks behind it (+Y)."""
    for index in range(17):
        x = -3.4 + index * 0.425 + piece.random.uniform(-0.12, 0.12)
        out = -0.35 * math.cos((x / 3.4) * 1.3) + piece.random.uniform(-0.12, 0.12)
        low = 0.0 if index % 5 else piece.random.uniform(0.6, 2.4)
        wide = piece.random.uniform(0.26, 0.46)
        tube(piece, "ice", [(x, 3.4, 10.4, wide * 1.5), (x, 1.5, 9.2, wide * 1.4), (x, out * 0.4 + 0.1, 7.6, wide * 1.15), (x + 0.05, out, 5.0, wide), (x - 0.05, out * 1.2, 2.6, wide * 0.9), (x, out * 1.4, low, wide * (1.5 if low == 0.0 else 0.05))], 8, 3, 0.22, None, 0.2)

    for index in range(12):
        x = piece.random.uniform(-3.7, 3.7)
        spike(piece, (x, -0.5, 7.4), (x, -0.55, piece.random.uniform(3.2, 6.0)), piece.random.uniform(0.09, 0.2))

    piece.lathe("ice", [(3.0, -0.4), (2.5, 0.12), (1.3, 0.34), (0.2, 0.42)], 18, (0.0, -0.7, 0.0), 0.95, True)
    piece.hull([Vector((x, y, z)) for x in (-3.4, 3.4) for y in (-0.7, 0.2) for z in (0.0, 7.0)])


def icicles(piece: Piece) -> None:
    """Off a roof; the tops go 1.2 m into it."""
    for _ in range(13):
        x, y = piece.random.gauss(0, 0.7), piece.random.gauss(0, 0.45)
        long = piece.random.uniform(0.6, 2.7) / (1 + 0.6 * math.hypot(x, y))
        spike(piece, (x, y, 1.2), (x, y, -long), 0.08 + long * 0.075)


def ice_shard(piece: Piece) -> None:
    """A piece of them, around its own middle, for when they fall."""
    spike(piece, (-0.24, 0, 0), (0.3, 0.04, 0.02), 0.09)


def ice_spike(piece: Piece) -> None:
    """What rises where the cold runs under the ground."""
    spike(piece, (0, 0, -0.5), (0.12, -0.35, 2.3), 0.42, sides=7)

    for turn in range(8):
        angle = math.tau * turn / 8 + piece.random.uniform(-0.2, 0.2)
        out = Vector((math.cos(angle), math.sin(angle), 0))
        tall = piece.random.uniform(0.8, 1.7)
        spike(piece, out * 0.25 + Vector((0, 0, -0.4)), out * (0.5 + tall * 0.5) + Vector((0, 0, tall)), piece.random.uniform(0.18, 0.3))

    piece.scatter("ice", 10, (1.3, 1.3), (0.12, 0.3), 0.1)


def cradle(piece: Piece) -> None:
    """The waist of the pillar, cracked and thin; cradle_load sits on it at 4.1 m."""
    tube(piece, "ice", [(0, 0, -0.5, 1.5), (0.05, 0, 0.3, 1.05), (-0.05, 0.05, 1.6, 0.62), (0.05, -0.05, 2.9, 0.6), (0, 0, 4.2, 0.95)], 11, 3, 0.2, 0.9, 0.3, False)

    for turn in range(9):
        angle = math.tau * turn / 9
        out = Vector((math.cos(angle), math.sin(angle), 0))
        spike(piece, out * 0.75 + Vector((0, 0, -0.3)), out * 1.35 + Vector((0, 0, piece.random.uniform(0.5, 1.5))), piece.random.uniform(0.2, 0.34))

    piece.ring_solid(0.95, -0.4, 4.0, 8)


def cradle_load(piece: Piece) -> None:
    tube(piece, "ice", [(0, 0, 0.0, 0.95), (0.05, 0.05, 1.0, 1.5), (0, -0.05, 2.4, 1.7), (0, 0, 4.2, 2.0), (0, 0, 6.4, 2.5)], 12, 3, 0.2, 1.0, 0.3, False)

    for turn in range(12):
        angle = math.tau * turn / 12 + piece.random.uniform(-0.2, 0.2)
        out = Vector((math.cos(angle), math.sin(angle), 0)) * piece.random.uniform(1.2, 1.7)
        spike(piece, out + Vector((0, 0, 2.6)), out * 1.05 + Vector((0, 0, piece.random.uniform(-0.9, 0.9))), piece.random.uniform(0.2, 0.36))


def cradle_wreck(piece: Piece) -> None:
    for turn in range(7):
        angle = math.tau * turn / 7
        out = Vector((math.cos(angle), math.sin(angle), 0))
        spike(piece, out * 0.5 + Vector((0, 0, -0.3)), out * 1.1 + Vector((0, 0, piece.random.uniform(0.3, 0.9))), piece.random.uniform(0.25, 0.4))

    for _ in range(14):
        angle, away = piece.random.uniform(0, math.tau), piece.random.uniform(0.6, 2.4)
        size = piece.random.uniform(0.3, 0.85)
        piece.block("ice", (math.cos(angle) * away, math.sin(angle) * away, size * 0.25), (size * 1.2, size * 0.8, size * 0.7), [piece.random.uniform(-40, 40) for _ in range(3)], 0.12 * size, 0.14 * size)

    piece.scatter("frost", 18, (2.4, 2.4), (0.1, 0.3), 0.1)
    piece.ring_solid(1.0, -0.2, 0.4, 8)


def ribs(piece: Piece) -> None:
    """What the first of the pack once brought down: a beast 9 m long, on its back in the ground."""
    tube(piece, "bone", [(0, -5.2, 0.1, 0.16), (0.1, -2.5, 0.02, 0.24), (-0.1, 0.5, -0.05, 0.26), (0.1, 3.4, 0.05, 0.2), (0.5, 5.6, 0.2, 0.08)], 9, 5, 0.3, 0.8)

    for index in range(8):
        y = -3.8 + index * 0.98
        tall = 3.1 * math.sin(math.pi * (index + 1.4) / 9.6)

        for side in (-1, 1):
            broken = piece.random.random() < 0.22
            lean = piece.random.uniform(-0.25, 0.25)
            points = [(0.0, y, 0.0, 0.17), (side * tall * 0.52, y + lean * 0.3, tall * 0.18, 0.15), (side * tall * 0.72, y + lean * 0.7, tall * 0.62, 0.125)]
            points += [] if broken else [(side * tall * 0.42, y + lean, tall * 1.02, 0.03)]
            tube(piece, "bone", points, 7, 4, 0.1, piece.random.uniform(0.75, 1.0))
            foot, knee = Vector(points[1][:3]), Vector(points[2][:3])
            piece.hull([spot + Vector((x, yy, z)) * 0.13 for spot in (foot, knee) for x in (-1, 1) for yy in (-1, 1) for z in (-1, 1)])


def beast_skull(piece: Piece) -> None:
    """1.9 m, facing -Y, its jaw in the ground."""
    tube(piece, "bone", [(0, 0.75, 0.55, 0.25), (0, 0.5, 0.62, 0.52), (0, 0.05, 0.62, 0.56), (0, -0.4, 0.5, 0.4), (0, -0.9, 0.4, 0.3), (0, -1.25, 0.34, 0.2)], 12, 3, 0.06, 0.95, 0.0)

    for side in (-1, 1):
        piece.lathe("dark", [(0.02, -0.02), (0.17, 0.0), (0.1, 0.03)], 9, (0, 0, 0), 1.0, frame=_facing((side * 0.36, -0.22, 0.72), (side * 0.75, -0.55, 0.35)))
        tube(piece, "bone", [(side * 0.42, 0.35, 0.8, 0.15), (side * 0.85, 0.55, 1.1, 0.13), (side * 1.25, 0.35, 1.5, 0.09), (side * 1.3, -0.1, 1.85, 0.015)], 8, 4, 0.12, 0.8)
        tube(piece, "bone", [(side * 0.38, 0.3, 0.25, 0.11), (side * 0.3, -0.4, 0.1, 0.1), (side * 0.16, -1.15, 0.12, 0.07)], 7, 3, 0.1, 0.85)

        for tooth in range(5):
            y = -0.45 - tooth * 0.18
            spike(piece, (side * (0.27 - tooth * 0.025), y, 0.34), (side * (0.26 - tooth * 0.025), y - 0.03, 0.34 - (0.42 if tooth == 3 else 0.2)), 0.05, "bone", 5)

    piece.hull([Vector((x, y, z)) for x in (-0.5, 0.5) for y in (-1.2, 0.8) for z in (0.0, 1.0)])


def _facing(spot: tuple, way: tuple):
    from mathutils import Matrix

    return Matrix.Translation(spot) @ Vector(way).to_track_quat("Z", "X").to_matrix().to_4x4()


def _bone(piece: Piece, spot: Vector, way: Vector, long: float) -> None:
    ends = [spot - way * long * 0.5, spot + way * long * 0.5]
    tube(piece, "bone", [(*ends[0], 0.075), (*ends[0].lerp(ends[1], 0.14), 0.04), (*ends[0].lerp(ends[1], 0.86), 0.04), (*ends[1], 0.075)], 6, 2, 0.12, piece.random.uniform(0.7, 1.0))


def bone_heap(piece: Piece) -> None:
    for index in range(34):
        angle, away = piece.random.uniform(0, math.tau), piece.random.uniform(0, 1.5)
        height = max(0.05, 0.5 - away * 0.33) * piece.random.uniform(0.3, 1.0)
        turn = piece.random.uniform(0, math.tau)
        way = Vector((math.cos(turn), math.sin(turn), piece.random.uniform(-0.35, 0.35))).normalized()
        _bone(piece, Vector((math.cos(angle) * away, math.sin(angle) * away, height)), way, piece.random.uniform(0.35, 0.95))

    for x, y, turn in ((0.4, -0.7, 0.4), (-0.7, -0.3, -0.7), (0.1, 0.4, 2.4)):  # small skulls
        ahead = Vector((math.sin(turn), -math.cos(turn), -0.12))
        spot = Vector((x, y, 0.42))
        tube(piece, "bone", [(*(spot - ahead * 0.16), 0.07), (*spot, 0.14), (*(spot + ahead * 0.17), 0.08), (*(spot + ahead * 0.34), 0.04)], 8, 2, 0.05, 1.0)


def nest(piece: Piece) -> None:
    """Where she sleeps: a ring of torn roots and fur, 5 m."""
    for turn in range(26):
        angle = math.tau * turn / 26 + piece.random.uniform(-0.1, 0.1)
        reach, high = piece.random.uniform(2.0, 2.7), piece.random.uniform(0.05, 0.5)
        along = angle + math.pi / 2 + piece.random.uniform(-0.5, 0.5)
        spot, way = Vector((math.cos(angle) * reach, math.sin(angle) * reach, high)), Vector((math.cos(along), math.sin(along), piece.random.uniform(-0.15, 0.25)))
        long = piece.random.uniform(0.8, 1.5)
        root(piece, [tuple(spot - way * long), tuple(spot), tuple(spot + way * long)], 0.13, 0.03, 6, 1)

    piece.lathe("canvas", [(2.2, -0.1), (2.0, 0.12), (1.2, 0.07), (0.1, 0.05)], 20, (0, 0, 0), 0.5, True)


def snow_bank(piece: Piece) -> None:
    """A drift, steep on one side, with lumps along its back."""
    for index in range(9):
        x = -2.3 + index * 0.55 + piece.random.uniform(-0.1, 0.1)
        wide = 1.5 * math.sin(math.pi * (index + 0.8) / 9.6) + 0.25
        y, tall = 0.35 * math.sin(index * 0.9), 0.62 * wide + piece.random.uniform(-0.06, 0.1)
        piece.lathe("frost", [(wide * 1.12, -0.35), (wide, 0.0), (wide * 0.86, tall * 0.42), (wide * 0.58, tall * 0.78), (wide * 0.26, tall * 0.96), (0.02, tall)], 16, (x, y, 0.0), piece.random.uniform(0.94, 1.0), True, turn=index * 0.4)


def hunter_sled(piece: Piece) -> None:
    """Of the hunters who came for the pelt and put the bars in the gallery."""
    for side in (-1, 1):
        tube(piece, "wood", [(side * 0.42, 1.2, 0.08, 0.05), (side * 0.42, -0.9, 0.08, 0.05), (side * 0.4, -1.4, 0.25, 0.045), (side * 0.38, -1.6, 0.6, 0.04)], 6, 4, 0.05, 0.7)

        for y in (-0.7, 0.1, 0.9):
            piece.beam("wood", (side * 0.42, y, 0.08), (side * 0.38, y, 0.42), 0.06)

    for row in range(5):
        piece.block("plank", (-0.4 + row * 0.2, 0.1, 0.45), (0.18, 2.3, 0.04), (0, 0, piece.random.uniform(-1.5, 1.5)))

    piece.lathe("canvas", [(0.05, -0.75), (0.3, -0.7), (0.34, 0.0), (0.28, 0.65), (0.05, 0.72)], 10, shade=0.7, smooth=True, frame=_facing((0.0, 0.3, 0.75), (1, 0.05, 0.02)))
    piece.beam("canvas", (-0.45, 0.0, 0.46), (-0.45, 0.6, 1.0), 0.03)

    for index in range(3):  # spears
        x = 0.62 + index * 0.12
        tube(piece, "wood", [(x, -0.9, 0.05 + index * 0.05, 0.025), (x - 0.25, 1.4, 0.35, 0.022)], 6, 2, 0.02, 0.9)
        spike(piece, (x, -0.88, 0.05 + index * 0.05), (x + 0.03, -1.25, 0.02 + index * 0.05), 0.05, "iron", 4)

    piece.solid((-0.5, -1.4, 0.0), (0.5, 1.25, 0.9))


BUILDS = (dead_tree, root_arch, root_column, root_hang, root_snake, ice_fall, icicles, ice_shard, ice_spike, cradle, cradle_load, cradle_wreck, ribs, beast_skull, bone_heap, nest, snow_bank, hunter_sled)

if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for build in BUILDS:
        piece = Piece(build.__name__)
        build(piece)
        piece.finish(slots)

    export_kit("burrow_kit.glb")
