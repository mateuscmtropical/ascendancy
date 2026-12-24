"""Pieces of the goblin king's town under the mountain (floor_boss): art/dungeons/citadel_kit.glb. Same rules as
build_dungeon_kit.py: one node per piece, surfaces by name (DungeonSurfaces), -Y here is +Z in the game.

  skull_gate     the mouth: the skull of something very large, wedged over the gate, tusks down both sides
  palisade, watchtower, war_banner, spikes   the wall of the yard
  hut, hut_stilts, trophy_pole, cauldron, forge, war_drum, bone_lamp, meat_rack   the town
  kings_seat, loot_pile, brazier_iron, trophy_wall   the king's hall
  king_anchor, anchor_pit, chain_link   the end of the Chain he sits on (KingAnchor, ChainLash)
  cradle, cradle_load, cradle_wreck   the idols of himself he had carved: a stone head on a stake tower (FallingLoad)

Usage:
  blender -b --factory-startup -P tools_src/build_dungeon_kit_citadel.py
"""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

from build_dungeon_kit_mine import DARK_WOOD, WOOD, band, binding, lantern, log, rope  # noqa: E402
from dungeon_masonry import Piece, export_kit  # noqa: E402
from dungeon_organic import tube  # noqa: E402


def stake(piece: Piece, x: float, y: float, tall: float, thick: float, lean: tuple = (0.0, 0.0), low: float = -0.8) -> None:
    """A trunk with a hacked point."""
    shade = piece.random.uniform(0.6, 0.95)
    foot, neck = Vector((x, y, low)), Vector((x + lean[0], y + lean[1], tall - thick * 2.6))
    way = (neck - foot).normalized()
    frame = Matrix.Translation(foot) @ way.to_track_quat("Z", "X").to_matrix().to_4x4()
    long = (neck - foot).length
    piece.lathe("wood", [(thick, 0.0), (thick * 0.98, long * 0.5), (thick * 0.9, long)], 8, shade=shade, smooth=True, frame=frame)
    piece.lathe("plank", [(thick * 0.9, long), (thick * 0.02, long + thick * 2.6)], 6, shade=1.0, frame=frame)


def skull(piece: Piece, center: tuple, size: float, turn: float = 0.0, tilt: float = 0.0, horns: bool = False) -> None:
    """A goblin-sized skull that looks to -Y; size 1 is 0.5 m wide."""
    frame = Matrix.Translation(center) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(tilt), 4, "X") @ Matrix.Scale(size, 4)
    piece.lathe("bone", [(0.0, -0.2), (0.15, -0.16), (0.25, 0.02), (0.22, 0.19), (0.0, 0.28)], 9, shade=1.0, smooth=True, frame=frame)
    piece.block("bone", (0, -0.17, -0.15), (0.24, 0.2, 0.16), chamfer=0.04, shade=0.95, frame=frame)

    for side in (-1, 1):
        piece.block("dark", (side * 0.1, -0.225, 0.02), (0.1, 0.06, 0.1), (0, side * 12, 0), 0.03, shade=1.0, frame=frame)

        if horns:
            points = [frame @ Vector(spot) for spot in ((side * 0.2, 0, 0.12), (side * 0.42, -0.02, 0.2), (side * 0.56, -0.12, 0.42), (side * 0.5, -0.2, 0.62))]
            for start, end, thick in zip(points, points[1:], (0.1, 0.075, 0.045)):
                piece.beam("bone", start, end, thick * size, chamfer=0.02 * size, shade=0.9)

    for tooth in range(5):
        piece.block("bone", (-0.08 + tooth * 0.04, -0.27, -0.24), (0.028, 0.03, 0.07), chamfer=0.006, shade=1.05, frame=frame)


def tusk(piece: Piece, points: list, thick: float, sides: int = 9) -> None:
    """A curved horn: rings that shrink to a point."""
    steps = len(points) - 1

    for index in range(steps):
        start, end = Vector(points[index]), Vector(points[index + 1])
        frame = Matrix.Translation(start) @ (end - start).to_track_quat("Z", "X").to_matrix().to_4x4()
        wide = [thick * (1.0 - 0.94 * (index + step) / steps) for step in (0, 1)]
        piece.lathe("bone", [(wide[0], -0.03 * thick), (wide[1], (end - start).length + 0.03 * thick)], sides, shade=0.88 + 0.12 * index / steps, smooth=True, frame=frame)


def hide(piece: Piece, points: list, material: str = "canvas", shade: float = None) -> None:
    """A patch of hide between four corners, thick enough to be seen from both sides."""
    corners = [Vector(point) for point in points]
    out = (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized() * 0.03
    piece.add(material, corners + [corner - out for corner in corners], [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], shade)


def fire_heap(piece: Piece, center: tuple, reach: float) -> None:
    for index in range(7):
        turn = math.tau * index / 7 + piece.random.uniform(-0.2, 0.2)
        foot = Vector(center) + Vector((math.cos(turn) * reach, math.sin(turn) * reach, 0.02))
        piece.beam("wood", foot, Vector(center) + Vector((0, 0, reach * 0.55)), 0.13, shade=0.35)

    piece.scatter("ember", 10, (reach * 0.55, reach * 0.55), (0.1, 0.2), 0.12, center)


def skull_gate(piece: Piece) -> None:
    """The brow is 9 m wide and the way through 6 m; the eyes hold fires."""
    for side in (-1, 1):
        for index in range(4):
            stake(piece, side * (3.45 + index * 0.62), -0.1 + index * 0.12, 6.2 + piece.random.uniform(-0.5, 0.7) + index * 0.5, 0.34, (side * 0.15, 0.1))

        piece.hull([Vector((side * x, y, z)) for x in (3.05, 5.7) for y in (-0.5, 0.7) for z in (-0.8, 6.0)])
        # the upper tusks come down in front of the posts
        tusk(piece, [(side * 2.5, -1.0, 5.6), (side * 3.3, -1.7, 4.9), (side * 3.75, -2.2, 3.7), (side * 3.6, -2.5, 2.4), (side * 3.0, -2.6, 1.4)], 0.42)
        tusk(piece, [(side * 1.5, -1.5, 5.3), (side * 1.62, -1.75, 4.75), (side * 1.55, -1.85, 4.3)], 0.2)
        # horns
        tusk(piece, [(side * 3.3, 0.2, 7.6), (side * 4.9, 0.1, 8.0), (side * 6.2, -0.4, 9.0), (side * 6.7, -1.0, 10.4), (side * 6.4, -1.5, 11.8)], 0.62, 10)
        band(piece, (side * 3.75, -2.2, 3.7), 0.27, 0.2)
        # brow, cheek, socket
        piece.block("bone", (side * 1.75, -0.75, 8.35), (2.7, 1.5, 0.75), (-14, side * 14, side * 10), 0.28, 0.05, 0.98)
        piece.block("bone", (side * 2.95, -0.3, 6.6), (1.1, 1.9, 1.9), (0, side * 12, side * 14), 0.34, 0.06, 0.9)
        piece.block("dark", (side * 1.65, -0.45, 7.35), (1.75, 1.1, 1.35), (0, side * 10, 0), 0.4, 0.0, 1.0)
        piece.block("ember", (side * 1.65, -0.86, 7.0), (0.9, 0.35, 0.3), (0, side * 6, 0), 0.1, 0.05, 1.0)
        piece.solid((side * 3.4 - 0.3, -2.7, 0.0), (side * 3.4 + 0.3, -2.0, 3.6))

    piece.lathe("bone", [(0.0, -2.4), (2.4, -1.7), (3.35, -0.2), (3.2, 1.2), (2.1, 2.2), (0.0, 2.6)], 14, shade=0.95, smooth=True, frame=Matrix.Translation((0, 1.6, 8.0)) @ Matrix.Rotation(math.radians(18), 4, "X"))
    piece.block("bone", (0, -1.15, 6.75), (1.1, 1.9, 2.1), (-16, 0, 0), 0.3, 0.05, 1.0)  # the snout
    piece.block("bone", (0, -1.35, 5.75), (3.7, 1.7, 0.8), (-6, 0, 0), 0.26, 0.05, 0.96)
    piece.block("dark", (0, -2.02, 6.85), (0.55, 0.3, 0.75), (-16, 0, 0), 0.12, 0.0, 1.0)

    for index in range(9):  # teeth along the lip
        piece.prism("bone", [(-0.15, 0.0), (0.15, 0.0), (0.03, -0.55 - 0.2 * piece.random.random()), (-0.04, -0.5)], -2.1, -1.88, shade=1.0, frame=Matrix.Translation((-1.28 + index * 0.32, 0, 5.45)))

    log(piece, (-5.4, 0.2, 5.15), (5.4, 0.2, 5.3), 0.36, 0.7)
    piece.solid((-5.5, -1.9, 4.95), (5.5, 1.4, 9.0))

    for x in (-4.6, 4.6):
        binding(piece, (x * 0.93, 0.1, 5.0), 0.42, 4)
        skull(piece, (x, -0.65, 4.6), 1.3, 0, 6, True)

    for x, long in ((-2.9, 3.1), (2.9, 2.7)):  # red rags by the way in
        piece.prism("cloth", [(-0.42, 0.0), (0.42, 0.0), (0.38, -long * 0.8), (0.12, -long * 0.72), (0.0, -long), (-0.2, -long * 0.75), (-0.4, -long * 0.92)], -0.62, -0.58, shade=0.95, frame=Matrix.Translation((x, 0.0, 5.0)))


def palisade(piece: Piece) -> None:
    """6 m of wall along X, 5 m tall, that leans out."""
    for index in range(11):
        x = -2.75 + index * 0.55
        stake(piece, x, piece.random.uniform(-0.05, 0.05), 4.7 + piece.random.uniform(-0.45, 0.6), piece.random.uniform(0.26, 0.31), (piece.random.uniform(-0.08, 0.08), -0.35))

    for height in (1.4, 3.3):
        log(piece, (-3.0, 0.32 - height * 0.06, height), (3.0, 0.3 - height * 0.06, height + piece.random.uniform(-0.12, 0.12)), 0.15, 0.6)

        for x in (-1.65, 0.55, 2.2):
            piece.beam("canvas", (x - 0.2, 0.42 - height * 0.06, height - 0.2), (x + 0.2, -0.36 - height * 0.06, height + 0.2), 0.08, shade=0.55)

    for x in (-1.1, 1.65):  # props that stick out at whoever comes
        stake(piece, x, -0.3, 2.6, 0.13, (0.1, -1.7), 0.0)

    skull(piece, (-0.55, -0.85, 3.0), 0.8, 12, 8)
    piece.hull([Vector((x, y - z * 0.06, z)) for x in (-3.0, 3.0) for y in (-0.32, 0.45) for z in (-0.8, 4.6)])


def watchtower(piece: Piece) -> None:
    """A lookout of 9 m, crooked, with a hide roof and a bell of bones."""
    top = 6.4

    for side in (-1, 1):
        for back in (-1, 1):
            log(piece, (side * 1.65, back * 1.65, -0.8), (side * 1.2 + 0.12, back * 1.2, top + 2.3), 0.2)

        for low, high in ((0.4, 3.2), (3.3, 6.0)):
            wide = [1.62 - 0.068 * height for height in (low, high)]
            piece.beam("wood", (side * wide[0], -wide[0], low), (side * wide[1], wide[1], high), 0.14, shade=DARK_WOOD)
            piece.beam("wood", (-wide[0], side * wide[0], low), (wide[1], side * wide[1], high), 0.14, shade=DARK_WOOD)

        piece.beam("wood", (side * 1.35, -1.95, top - 0.15), (side * 1.35, 1.95, top - 0.15), 0.2, shade=WOOD)

    for row in range(10):
        piece.block("plank", (-1.75 + row * 0.39, 0, top), (0.37, 3.9 + piece.random.uniform(-0.3, 0.3), 0.08), (0, 0, piece.random.uniform(-2, 2)))

    for turn in range(4):  # a breast of planks and hide
        frame = Matrix.Rotation(turn * math.pi / 2, 4, "Z")
        for index in range(8):
            if piece.random.random() < 0.12:
                continue
            piece.block("plank", (-1.6 + index * 0.46, -1.86, top + 0.55), (0.4, 0.07, 1.1 + piece.random.uniform(-0.25, 0.3)), (0, piece.random.uniform(-4, 4), 0), frame=frame)

    peak = Vector((0.15, 0.0, top + 4.0))
    ring = [Vector((math.cos(math.tau * step / 8) * 2.5, math.sin(math.tau * step / 8) * 2.5, top + 2.05 + piece.random.uniform(-0.25, 0.12))) for step in range(8)]
    for step in range(8):
        hide(piece, [ring[step], ring[(step + 1) % 8], peak + Vector((0.05, 0.05, 0)), peak], shade=piece.random.uniform(0.6, 0.95))

    log(piece, peak - Vector((0, 0, 1.4)), peak + Vector((0.1, 0, 0.9)), 0.08)
    skull(piece, (0.22, -0.1, top + 4.7), 1.0, 0, 0, True)
    lantern(piece, 0.9, -1.75, top + 2.1, 1.5)
    piece.prism("cloth", [(-0.7, 0.0), (0.7, 0.0), (0.62, -2.6), (0.2, -2.2), (0.0, -3.0), (-0.3, -2.3), (-0.66, -2.8)], -1.98, -1.94, shade=1.0, frame=Matrix.Translation((0, 0, top - 0.1)))

    for step in range(15):  # the ladder at the back
        piece.beam("wood", (-0.35, 1.95 - step * 0.02, 0.3 + step * 0.41), (0.35, 1.95 - step * 0.02, 0.3 + step * 0.41), 0.06, shade=0.7)

    for side in (-0.35, 0.35):
        piece.beam("wood", (side, 2.0, -0.4), (side, 1.6, top + 0.5), 0.08, shade=DARK_WOOD)

    piece.hull([Vector((x, y, z)) for x in (-1.8, 1.8) for y in (-1.8, 1.8) for z in (-0.8, top + 1.0)])


def war_banner(piece: Piece) -> None:
    """The king's rag: a crowned cleaver on red."""
    log(piece, (0, 0, -0.6), (0.12, 0, 5.6), 0.09)
    log(piece, (-0.95, -0.12, 5.1), (1.15, -0.12, 5.25), 0.06)
    piece.prism("cloth", [(-0.85, 5.08), (1.05, 5.2), (0.98, 2.2), (0.62, 2.7), (0.4, 1.7), (0.05, 2.5), (-0.35, 1.9), (-0.55, 2.6), (-0.8, 2.3)], -0.2, -0.16, shade=1.0)
    piece.prism("bone", [(-0.32, 4.1), (0.38, 4.15), (0.46, 3.55), (0.2, 3.42), (-0.3, 3.5)], -0.24, -0.2, shade=0.95)
    piece.block("bone", (-0.02, -0.22, 3.15), (0.1, 0.04, 0.62), (0, 6, 0), 0.01, shade=0.9)
    piece.prism("gold", [(-0.3, 4.3), (0.36, 4.34), (0.44, 4.72), (0.2, 4.5), (0.05, 4.82), (-0.12, 4.5), (-0.36, 4.68)], -0.24, -0.2, shade=1.0)
    skull(piece, (0.12, -0.02, 5.75), 0.8)
    piece.scatter("rock", 6, (0.35, 0.35), (0.2, 0.35), 0.05)
    piece.ring_solid(0.16, -0.3, 4.0, 6)


def spikes(piece: Piece) -> None:
    """Crossed stakes, 3 m wide."""
    log(piece, (-1.55, 0, 0.72), (1.55, 0.05, 0.75), 0.11, 0.6)

    for index in range(7):
        x = -1.35 + index * 0.45
        side = 1 if index % 2 else -1
        stake(piece, x, side * 0.75, 1.55, 0.085, (0.05, -side * 1.5), -0.1)

    piece.solid((-1.5, -0.5, 0.0), (1.5, 0.5, 1.2))


def dome(piece: Piece, base: float, wide: float, tall: float, door: float, seams: int = 11) -> None:
    """A hut of bent poles and patched hides, round, with a way in toward -Y."""
    rows = [(0.0, 1.0), (0.38, 0.97), (0.7, 0.74), (0.93, 0.36), (1.04, 0.1)]

    def spot(index: int, row: int) -> Vector:
        turn = math.tau * (index + 0.5) / seams - math.pi / 2
        reach = wide * rows[row][1] * (1.0 + 0.05 * math.sin(index * 2.3 + row))
        return Vector((math.cos(turn) * reach, math.sin(turn) * reach, base + rows[row][0] * tall))

    for index in range(seams):
        is_door = index == seams - 1

        for row in range(len(rows) - 1):
            if is_door and row == 0:
                continue
            corners = [spot(index, row), spot(index + 1, row), spot(index + 1, row + 1), spot(index, row + 1)]
            hide(piece, corners, shade=piece.random.uniform(0.5, 1.0))

        for row in range(len(rows) - 1):
            out = Vector((spot(index, row).x, spot(index, row).y, 0)) * 0.03
            piece.beam("bone" if index % 4 == 0 else "wood", spot(index, row) + out, spot(index, row + 1) + out, 0.1, shade=0.8)

    left, right = spot(seams - 1, 0), spot(seams, 0)
    piece.block("dark", ((left.x + right.x) / 2, left.y + 0.5, base + tall * 0.19), (abs(right.x - left.x), 0.1, tall * 0.4), shade=1.0)
    tusk(piece, [left + Vector((-0.1, -0.15, 0)), left + Vector((-0.25, -0.3, 1.0)), left + Vector((0.0, -0.4, 1.8)), left + Vector((0.4, -0.45, 2.3))], 0.15)
    tusk(piece, [right + Vector((0.1, -0.15, 0)), right + Vector((0.25, -0.3, 1.0)), right + Vector((0.0, -0.4, 1.8)), right + Vector((-0.4, -0.45, 2.3))], 0.15)
    skull(piece, (0, -wide * 0.95, base + tall * 0.56), 0.95, 0, -14)

    for index in range(5):  # smoke poles
        turn = math.tau * index / 5
        piece.beam("wood", (math.cos(turn) * 0.45, math.sin(turn) * 0.45, base + tall * 0.9), (-math.cos(turn) * 0.3, -math.sin(turn) * 0.3, base + tall * 1.32), 0.08, shade=0.7)


def hut(piece: Piece) -> None:
    dome(piece, 0.0, 2.3, 3.1, 1.0)
    piece.block("ember", (0, -1.2, 0.12), (0.7, 0.3, 0.12), chamfer=0.04, shade=0.7)
    piece.scatter("rock", 12, (2.6, 2.6), (0.25, 0.45), 0.0)
    piece.ring_solid(2.35, -0.3, 2.6, 10)


def hut_stilts(piece: Piece) -> None:
    """The better families live high: a hut on a platform at 3 m with a ladder."""
    for index in range(6):
        turn = math.tau * index / 6
        log(piece, (math.cos(turn) * 2.3, math.sin(turn) * 2.3, -0.8), (math.cos(turn) * 1.9, math.sin(turn) * 1.9, 3.0), 0.18)
        after = math.tau * (index + 1) / 6
        piece.beam("wood", (math.cos(turn) * 2.25, math.sin(turn) * 2.25, 0.4), (math.cos(after) * 1.95, math.sin(after) * 1.95, 2.7), 0.12, shade=DARK_WOOD)

    for row in range(14):
        x = -2.6 + row * 0.4
        long = 2.0 * math.sqrt(max(0.3, 2.85**2 - x * x))
        piece.block("plank", (x, 0, 3.05), (0.38, long + piece.random.uniform(-0.2, 0.3), 0.09), (0, 0, piece.random.uniform(-2, 2)))

    dome(piece, 3.1, 2.0, 2.7, 1.0, 10)

    for step in range(8):
        piece.beam("wood", (-0.32, -3.35 + step * 0.07, 0.25 + step * 0.38), (0.32, -3.35 + step * 0.07, 0.25 + step * 0.38), 0.06, shade=0.75)

    for side in (-0.34, 0.34):
        piece.beam("wood", (side, -3.45, -0.3), (side, -2.75, 3.6), 0.08, shade=DARK_WOOD)

    lantern(piece, 1.7, -2.0, 3.0, 1.3)
    piece.ring_solid(2.35, -0.4, 3.1, 8)
    piece.ring_solid(2.1, 3.1, 5.4, 8)


def cauldron(piece: Piece) -> None:
    """The pot the whole town eats from: 3.4 m wide, over a fire, a long ladle in it."""
    fire_heap(piece, (0, 0, 0), 1.5)
    piece.lathe("iron", [(0.4, 0.75), (1.25, 0.95), (1.72, 1.55), (1.78, 2.2), (1.6, 2.6), (1.74, 2.72), (1.7, 2.8), (1.5, 2.72)], 18, shade=0.7, smooth=True)
    piece.lathe("goo", [(1.55, 2.5), (0.0, 2.54)], 18, shade=0.9)

    for index in range(3):
        turn = math.tau * index / 3 + 0.5
        out = Vector((math.cos(turn), math.sin(turn), 0))
        log(piece, out * 2.5 + Vector((0, 0, -0.4)), out * 0.15 + Vector((0, 0, 5.0)), 0.17)
        rope(piece, [out * 1.66 + Vector((0, 0, 2.7)), out * 0.3 + Vector((0, 0, 4.6))], 0.08)
        piece.block("rock", tuple(out * 1.45 + Vector((0, 0, 0.4))), (0.8, 0.8, 0.95), (0, 0, math.degrees(turn)), 0.14, 0.08)

    piece.beam("bone", (0.4, 0.2, 2.4), (1.9, -0.9, 3.9), 0.1, shade=0.9)
    piece.beam("bone", (-0.7, 0.5, 2.5), (-1.0, 0.9, 3.1), 0.12, shade=1.0)
    binding(piece, (0, 0, 4.7), 0.3, 5)
    piece.ring_solid(1.8, -0.3, 2.8, 12)


def forge(piece: Piece) -> None:
    """Where the cleavers come from: a stone furnace 4 m tall, its mouth open, an anvil and a trough."""
    piece.lathe("rock", [(1.75, -0.4), (1.6, 0.6), (1.35, 1.7), (0.85, 2.7), (0.62, 3.9), (0.72, 4.3)], 9, shade=0.7, ragged=0.12)
    piece.block("dark", (0, -1.25, 0.85), (1.15, 0.9, 1.0), chamfer=0.25, shade=1.0)
    piece.scatter("ember", 14, (0.42, 0.25), (0.14, 0.26), 0.2, (0, -1.6, 0.45))
    piece.lathe("ember", [(0.55, 4.18), (0.0, 4.24)], 9, shade=0.7)

    for side in (-1, 1):
        piece.block("rock", (side * 0.78, -1.55, 0.7), (0.4, 0.6, 1.5), (0, side * -8, 0), 0.1, 0.07)

    piece.block("rock", (0, -1.6, 1.6), (1.9, 0.6, 0.42), (0, 3, 0), 0.1, 0.07)
    piece.block("wood", (1.9, -2.2, 0.3), (0.7, 0.7, 0.7), chamfer=0.06, shade=DARK_WOOD)
    piece.block("iron", (1.9, -2.2, 0.82), (0.85, 0.32, 0.26), chamfer=0.04, shade=0.9)
    piece.beam("iron", (2.3, -2.2, 0.86), (2.72, -2.2, 0.9), 0.16, shade=0.9)
    piece.block("ember", (1.8, -2.2, 0.97), (0.5, 0.1, 0.04), (0, 0, 14), 0.01, shade=1.0)
    piece.block("wood", (-2.1, -1.5, 0.35), (0.8, 1.7, 0.7), (0, 0, 6), 0.05, shade=WOOD)
    piece.block("dark", (-2.1, -1.5, 0.69), (0.6, 1.5, 0.06), (0, 0, 6), 0.01, shade=1.0)

    for index in range(5):  # blades waiting against the stone
        piece.beam("iron", (-1.5 + index * 0.16, 1.75, 0.1), (-1.45 + index * 0.2, 1.3, 1.5), 0.05, 0.16, shade=piece.random.uniform(0.7, 1.0))

    piece.ring_solid(1.7, -0.3, 3.0, 9)
    piece.solid((1.4, -2.6, 0.0), (2.6, -1.8, 1.0))
    piece.solid((-2.6, -2.4, 0.0), (-1.6, -0.6, 0.75))


def war_drum(piece: Piece) -> None:
    """2.4 m of hide on a frame of ribs."""
    frame = Matrix.Translation((0, 0, 1.75)) @ Matrix.Rotation(math.radians(78), 4, "X")
    piece.lathe("wood", [(1.02, -0.55), (1.2, -0.3), (1.2, 0.3), (1.02, 0.55)], 16, shade=0.75, smooth=True, frame=frame)

    for end in (-0.56, 0.56):
        piece.lathe("canvas", [(1.06, end * 0.94), (0.0, end * 1.02)] if end > 0 else [(0.0, end * 1.02), (1.06, end * 0.94)], 16, shade=1.0, frame=frame)

    for index in range(12):
        turn = math.tau * index / 12
        ends = [frame @ Vector((math.cos(turn + step) * 1.13, math.sin(turn + step) * 1.13, height)) for step, height in ((0, -0.5), (0.26, 0.5))]
        piece.beam("canvas", ends[0], ends[1], 0.05, shade=0.6)

    for side in (-1, 1):
        tusk(piece, [(side * 1.1, 0.9, -0.2), (side * 1.55, 0.3, 0.8), (side * 1.6, -0.1, 1.9), (side * 1.25, -0.2, 3.0)], 0.17)
        piece.beam("wood", (side * 1.2, -0.7, 0.05), (side * 1.2, 0.9, 0.1), 0.22, shade=DARK_WOOD)

    piece.beam("wood", (-1.35, 0.2, 0.45), (1.35, 0.2, 0.45), 0.2, shade=DARK_WOOD)
    piece.beam("bone", (0.9, -0.95, 0.1), (1.5, -1.15, 0.12), 0.1)
    piece.solid((-1.4, -0.7, 0.0), (1.4, 0.8, 2.9))


def bone_lamp(piece: Piece) -> None:
    """Hangs from the roof: the origin is where the chain goes in; ribs around three pots of fire, 5 m down."""
    drop = 4.6
    rope(piece, [(0, 0, 0.6), (0.03, 0.0, -drop + 0.9)], 0.09)
    piece.lathe("iron", [(0.95, -0.05), (1.02, 0.0), (0.95, 0.05)], 12, (0, 0, -drop), 0.7)

    for index in range(6):
        turn = math.tau * index / 6
        out = Vector((math.cos(turn), math.sin(turn), 0))
        rope(piece, [Vector((0, 0, -drop + 1.0)), out * 0.96 + Vector((0, 0, -drop))], 0.05)
        tusk(piece, [out * 0.98 + Vector((0, 0, -drop)), out * 1.25 + Vector((0, 0, -drop - 0.35)), out * 1.1 + Vector((0, 0, -drop - 0.85)), out * 0.6 + Vector((0, 0, -drop - 1.1))], 0.09, 6)

        if index % 2 == 0:
            piece.lathe("iron", [(0.12, -0.12), (0.2, 0.05), (0.18, 0.12)], 7, tuple(out * 0.62 + Vector((0, 0, -drop + 0.1))), 0.7)
            piece.lathe("lamp", [(0.15, 0.1), (0.13, 0.24), (0.02, 0.46)], 7, tuple(out * 0.62 + Vector((0, 0, -drop + 0.1))), 1.0)

    piece.beam("iron", (-0.95, 0, -drop), (0.95, 0, -drop), 0.07, shade=0.7)
    piece.beam("iron", (0, -0.95, -drop), (0, 0.95, -drop), 0.07, shade=0.7)
    skull(piece, (0, 0, -drop - 0.25), 1.1, 0, 0, True)


def meat_rack(piece: Piece) -> None:
    for side in (-1, 1):
        for back in (-0.5, 0.5):
            log(piece, (side * 1.3, back, -0.2), (side * 1.3, -back * 0.1, 2.3), 0.08)

    log(piece, (-1.6, 0, 2.2), (1.6, 0, 2.25), 0.08)

    for index in range(4):
        x = -0.95 + index * 0.62
        rope(piece, [(x, 0, 2.2), (x, 0, 1.85)], 0.03)
        piece.lathe("cloth", [(0.05, 0.0), (0.2, -0.3), (0.17, -0.75), (0.03, -0.95)], 7, (x, 0, 1.9), piece.random.uniform(0.6, 0.9), True)
        piece.beam("bone", (x, 0, 1.0), (x + 0.03, 0, 0.75), 0.07)

    piece.solid((-1.5, -0.35, 0.0), (1.5, 0.35, 2.2))


def trophy_pole(piece: Piece) -> None:
    """A trunk of 5 m hung with skulls and shields, a fire basket on top."""
    log(piece, (0, 0, -0.6), (0.1, 0, 4.6), 0.16)

    for index in range(5):
        turn = index * 137
        z = 1.5 + index * 0.62
        way = Vector((math.sin(math.radians(turn)), -math.cos(math.radians(turn)), 0))

        if index % 2:
            piece.lathe("iron", [(0.0, 0.12), (0.34, 0.03), (0.4, -0.04)], 12, shade=0.8, frame=Matrix.Translation(way * 0.24 + Vector((0.05, 0, z))) @ way.to_track_quat("Z", "X").to_matrix().to_4x4())
        else:
            skull(piece, tuple(way * 0.32 + Vector((0.05, 0, z))), 0.8, turn, 6, index == 2)

    piece.lathe("iron", [(0.14, 4.4), (0.42, 4.75), (0.46, 4.85)], 9, (0.1, 0, 0), 0.7)
    piece.scatter("ember", 9, (0.25, 0.25), (0.12, 0.22), 0.14, (0.1, 0, 4.72))
    piece.scatter("rock", 7, (0.5, 0.5), (0.25, 0.4), 0.05)
    piece.ring_solid(0.2, -0.4, 4.4, 6)


def kings_seat(piece: Piece) -> None:
    """Built of what was taken: shields, doors, anvils and blades on a heap of rock. The seat is 1.55 m up."""
    for row, (wide, deep, low, high) in enumerate(((5.6, 4.6, -0.5, 0.5), (4.2, 3.5, 0.45, 1.0))):
        piece.block("rock", (0, 0.5 + row * 0.35, (low + high) / 2), (wide, deep, high - low), (0, 0, 2 - row * 4), 0.2, 0.1, 0.75)

    piece.solid((-2.8, -1.8, -0.5), (2.8, 2.8, 0.5))
    piece.solid((-2.1, -0.9, 0.5), (2.1, 2.6, 1.0))
    piece.block("rock", (0, 0.9, 1.25), (2.3, 1.7, 0.6), (0, 0, 0), 0.14, 0.08, 0.65)
    hide(piece, [(-1.0, -0.02, 1.58), (1.0, -0.02, 1.58), (1.0, 1.7, 1.6), (-1.0, 1.7, 1.6)], "cloth", 0.9)
    hide(piece, [(-0.9, -0.06, 0.75), (0.8, -0.08, 0.7), (1.0, -0.02, 1.6), (-1.0, -0.02, 1.6)], "cloth", 0.8)

    for side in (-1, 1):
        piece.block("iron", (side * 1.3, 0.75, 1.85), (0.5, 1.6, 0.5), (0, 0, side * 4), 0.08, 0.04, 0.75)
        skull(piece, (side * 1.3, -0.15, 2.0), 1.15, side * 6, 0, True)
        tusk(piece, [(side * 1.6, 1.7, 1.0), (side * 2.4, 1.6, 2.4), (side * 2.7, 1.4, 4.0), (side * 2.3, 1.2, 5.6), (side * 1.6, 1.0, 6.6)], 0.34)
        piece.lathe("wood", [(0.62, -0.05), (0.66, 0.0), (0.0, 0.1)], 14, shade=0.8, frame=Matrix.Translation((side * 1.05, 1.45, 3.7)) @ Matrix.Rotation(math.radians(90), 4, "X") @ Matrix.Rotation(side * 0.4, 4, "Y"))
        piece.lathe("iron", [(0.66, -0.06), (0.7, 0.0), (0.64, 0.06)], 14, shade=0.8, frame=Matrix.Translation((side * 1.05, 1.42, 3.7)) @ Matrix.Rotation(math.radians(90), 4, "X") @ Matrix.Rotation(side * 0.4, 4, "Y"))
        piece.solid((side * 1.3 - 0.35, -0.1, 1.0), (side * 1.3 + 0.35, 1.9, 2.2))

    piece.block("plank", (0, 1.75, 3.0), (2.4, 0.3, 3.3), (-5, 0, 0), 0.05, 0.02, 0.7)

    for index in range(9):  # a fan of blades behind the head
        lean = math.radians(-62 + index * 15.5)
        way = Vector((math.sin(lean), 0.05, math.cos(lean)))
        start = Vector((0, 1.65, 3.4))
        piece.beam("iron", start + way * 0.8, start + way * (2.6 + 0.5 * math.cos(lean)), 0.05, 0.24 if index % 2 else 0.16, shade=piece.random.uniform(0.7, 1.05))
        piece.beam("gold", start + way * 0.75, start + way * 0.95, 0.1, 0.42, shade=0.9)

    skull(piece, (0, 1.4, 4.7), 2.3, 0, 8, True)
    piece.solid((-1.4, 1.5, 1.0), (1.4, 2.1, 5.2))
    piece.scatter("gold", 26, (2.2, 0.7), (0.08, 0.2), 0.12, (0, -1.4, 0.5))
    piece.scatter("bone", 12, (2.6, 0.6), (0.12, 0.3), 0.05, (0, -2.0, 0.0))


def king_anchor(piece: Piece) -> None:
    """The end of the Chain: an anchor 10 m tall, driven into the floor behind the seat, its two arms coming up on both
    sides of it. The middle of the shank is on the origin; the arms reach to X +-5, a little toward -Y."""
    piece.lathe("iron", [(0.6, -0.6), (0.56, 1.0), (0.46, 5.0), (0.4, 8.6), (0.46, 9.1), (0.0, 9.2)], 8, shade=0.95)

    for height in (0.9, 3.6, 6.9):
        piece.lathe("rust", [(0.5, -0.16), (0.7, -0.14), (0.7, 0.14), (0.5, 0.16)], 8, (0, 0, height), 1.25)

    ring = [(0.0, 0.66 * math.cos(math.tau * step / 14), 9.5 + 0.66 * math.sin(math.tau * step / 14), 0.17) for step in range(15)]
    tube(piece, "rust", ring, 8, 1, 0.03, 1.2)
    # the stock, across the top: a baulk of oak bound with iron
    lying = Matrix.Translation((0, 0, 7.9)) @ Matrix.Rotation(math.radians(90), 4, "Y")
    piece.lathe("wood", [(0.24, -4.1), (0.4, -2.2), (0.52, 0.0), (0.4, 2.2), (0.24, 4.1)], 8, shade=0.95, smooth=True, frame=lying)

    for x in (-3.5, -1.7, 1.7, 3.5):
        piece.lathe("rust", [(0.34, -0.15), (0.5, -0.13), (0.5, 0.13), (0.34, 0.15)], 10, shade=1.2, frame=Matrix.Translation((x, 0, 7.9)) @ Matrix.Rotation(math.radians(90), 4, "Y"))

    piece.block("iron", (0, 0, 0.15), (1.9, 1.25, 1.4), (0, 45, 0), 0.2, 0.03, 0.8)  # the crown

    for side in (-1, 1):
        arm = [(0.0, 0.0, 0.0, 0.58), (side * 1.9, -0.1, 0.15, 0.56), (side * 3.5, -0.3, 1.1, 0.5), (side * 4.5, -0.5, 2.7, 0.42), (side * 4.9, -0.65, 4.4, 0.3)]
        tube(piece, "iron", arm, 8, 3, 0.05, 0.95)
        # the fluke: a barbed head that ends the arm, broad side to who comes in
        frame = Matrix.Translation((side * 4.85, -0.66, 4.3)) @ Matrix.Rotation(side * math.radians(12), 4, "Y")
        barbs = [(0.0, 2.1), (0.95, 0.1), (1.35, -1.15), (0.5, -0.55), (0.3, -0.9), (-0.3, -0.9), (-0.5, -0.55), (-1.35, -1.15), (-0.95, 0.1)]
        piece.prism("iron", barbs, -0.16, 0.16, shade=1.15, frame=frame)
        piece.prism("rust", [(0.0, 1.55), (0.42, 0.1), (0.0, -0.75), (-0.42, 0.1)], -0.24, 0.24, shade=1.25, frame=frame)

    for index in range(12):  # what it was sworn with: rags and skulls nailed on the shank
        turn, height = piece.random.uniform(-2.6, -0.5), 3.0 + index * 0.45
        spot = Vector((math.cos(turn) * 0.52, math.sin(turn) * 0.52, height))

        if index % 3 == 0:
            skull(piece, tuple(spot), 0.7, math.degrees(turn) + 90, 6, index % 2 == 0)
        else:
            long = piece.random.uniform(0.7, 1.3)
            piece.prism("cloth", [(-0.18, 0.0), (0.18, 0.0), (0.12, -long), (0.0, -long * 0.8), (-0.14, -long * 0.95)], -0.02, 0.02, shade=0.9, frame=Matrix.Translation(spot) @ Matrix.Rotation(turn + math.pi / 2, 4, "Z"))

    piece.solid((-0.65, -0.65, -0.6), (0.65, 0.65, 9.0))

    for side in (-1, 1):
        piece.solid((side * 4.4 - 0.75, -1.2, -0.4), (side * 4.4 + 0.75, 0.2, 5.4))


def anchor_pit(piece: Piece) -> None:
    """What stays: the floor it had been driven through, slabs heaved up around the two holes and the trench."""
    piece.block("dark", (0, -0.1, 0.03), (7.6, 1.0, 0.04), chamfer=0.02, shade=1.0)

    for index in range(26):
        turn = math.tau * index / 26 + piece.random.uniform(-0.1, 0.1)
        spot = Vector((math.cos(turn) * piece.random.uniform(4.2, 5.2), math.sin(turn) * piece.random.uniform(0.75, 1.3) - 0.1, 0.05))
        size = (piece.random.uniform(0.6, 1.3), piece.random.uniform(0.4, 0.8), piece.random.uniform(0.25, 0.5))
        piece.block("rock", tuple(spot), size, (math.degrees(math.sin(turn)) * 0.45, -math.degrees(math.cos(turn)) * 0.4, math.degrees(turn)), 0.08, 0.08, piece.random.uniform(0.6, 0.85))

    piece.scatter("rock", 26, (5.2, 1.6), (0.15, 0.45), 0.05)


def chain_link(piece: Piece) -> None:
    """One link of the Chain, 1.3 m long, lying along Y with its wide side level."""
    loop = [(0.34 * math.cos(math.tau * step / 16), 0.0 + 0.3 * math.sin(math.tau * step / 16) + (0.24 if math.sin(math.tau * step / 16) > 0.01 else -0.24 if math.sin(math.tau * step / 16) < -0.01 else 0.0), 0.0, 0.115) for step in range(17)]
    tube(piece, "rust", loop, 7, 1, 0.04, 0.8)
    piece.beam("rust", (-0.34, 0.0, 0.0), (0.34, 0.0, 0.0), 0.12, shade=0.65)


def loot_pile(piece: Piece) -> None:
    piece.lathe("gold", [(1.75, -0.1), (1.45, 0.12), (1.0, 0.36), (0.5, 0.6), (0.0, 0.7)], 22, shade=0.6, smooth=True)

    for _ in range(170):  # coins lying on the slope
        turn, away = piece.random.uniform(0, math.tau), math.sqrt(piece.random.random()) * 1.75
        spot = (math.cos(turn) * away, math.sin(turn) * away, max(0.02, 0.72 - 0.42 * away))
        frame = Matrix.Translation(spot) @ Matrix.Rotation(piece.random.uniform(-0.7, 0.7), 4, "X") @ Matrix.Rotation(piece.random.uniform(-0.7, 0.7), 4, "Y")
        piece.lathe("gold", [(0.0, 0.0), (0.085, 0.0), (0.085, 0.025), (0.0, 0.025)], 7, shade=piece.random.uniform(0.8, 1.2), frame=frame)

    for index in range(4):
        turn = index * 1.7 + 0.4
        foot = Vector((math.cos(turn) * 0.7, math.sin(turn) * 0.7, 0.3))
        piece.beam("iron", foot, foot + Vector((math.cos(turn) * 0.5, math.sin(turn) * 0.5, 1.25)), 0.04, 0.12, shade=1.0)

    piece.block("wood", (0.9, -0.7, 0.35), (0.9, 0.6, 0.55), (8, 12, 30), 0.05, shade=0.8)
    piece.lathe("gold", [(0.1, 0.0), (0.05, 0.12), (0.17, 0.3), (0.18, 0.4)], 9, (-0.6, -0.8, 0.45), 1.0, True)
    skull(piece, (-0.3, -1.1, 0.35), 0.75, 20, 10)
    piece.ring_solid(1.2, -0.2, 0.6, 8)


def brazier_iron(piece: Piece) -> None:
    for index in range(3):
        turn = math.tau * index / 3
        out = Vector((math.cos(turn), math.sin(turn), 0))
        tusk(piece, [out * 0.75 + Vector((0, 0, -0.1)), out * 0.95 + Vector((0, 0, 0.6)), out * 0.75 + Vector((0, 0, 1.3)), out * 0.95 + Vector((0, 0, 1.9))], 0.13, 7)

    piece.lathe("iron", [(0.2, 0.95), (0.62, 1.1), (0.8, 1.45), (0.84, 1.52), (0.74, 1.5)], 12, shade=0.7)
    piece.scatter("ember", 16, (0.5, 0.5), (0.14, 0.26), 0.2, (0, 0, 1.38))
    piece.ring_solid(0.7, -0.2, 1.5, 8)


def trophy_wall(piece: Piece) -> None:
    """On a wall: stands out toward -Y; a board of beaten heroes' things."""
    piece.block("plank", (0, 0.05, 0), (2.6, 0.14, 1.9), (0, 3, 0), 0.04, 0.02, 0.6)
    skull(piece, (0, -0.2, 0.25), 1.5, 0, 0, True)

    for side in (-1, 1):
        piece.beam("iron", (side * 0.2, -0.12, -0.75), (side * 1.05, -0.14, 0.75), 0.05, 0.13, shade=0.95)
        piece.lathe("iron", [(0.0, 0.1), (0.3, 0.02), (0.34, -0.05)], 12, shade=0.8, frame=Matrix.Translation((side * 0.9, -0.08, -0.55)) @ Matrix.Rotation(math.radians(90), 4, "X"))

    piece.prism("cloth", [(-0.5, -0.8), (0.5, -0.78), (0.42, -2.1), (0.1, -1.8), (-0.12, -2.4), (-0.45, -1.9)], -0.1, -0.07, shade=0.9)


def cradle(piece: Piece) -> None:
    """Stakes that hold the idol's head at 4.1 m, dressed as his body."""
    for side in (-1, 1):
        for back in (-1, 1):
            log(piece, (side * 0.95, back * 0.95, -0.5), (side * 0.7, back * 0.7, 4.05), 0.2)

        piece.beam("wood", (side * 0.95, -0.9, 0.5), (side * 0.75, 0.75, 3.0), 0.14, shade=DARK_WOOD)
        piece.beam("wood", (-0.9, side * 0.95, 0.5), (0.75, side * 0.75, 3.0), 0.14, shade=DARK_WOOD)
        log(piece, (side * 0.6, -0.5, 3.3), (side * 1.75, -1.0, 2.2), 0.14)  # arms
        skull(piece, (side * 1.8, -1.05, 2.1), 0.7)

    hide(piece, [(-0.95, -1.12, 0.9), (0.95, -1.12, 0.8), (0.85, -0.92, 3.7), (-0.85, -0.92, 3.7)], "cloth", 0.95)
    piece.prism("bone", [(-0.4, 2.4), (0.4, 2.45), (0.5, 1.7), (0.2, 1.55), (-0.35, 1.65)], -1.12, -1.07, shade=0.9)

    for row in range(5):
        piece.block("plank", (-0.8 + row * 0.4, 0, 4.0), (0.37, 2.2, 0.1), (0, 0, piece.random.uniform(-2, 2)))

    piece.solid((-1.05, -1.05, -0.4), (1.05, 1.05, 4.0))


def cradle_load(piece: Piece) -> None:
    """The king as he sees himself: a stone head with an iron crown."""
    piece.block("rock", (0, 0.1, 0.95), (2.0, 1.8, 1.75), (0, 0, 3), 0.42, 0.06, 0.95)
    piece.block("rock", (0, -0.75, 0.42), (1.5, 0.7, 0.7), (6, 0, 0), 0.2, 0.05, 0.9)  # jaw
    piece.block("rock", (0, -0.95, 0.98), (0.42, 0.75, 0.55), (-24, 0, 0), 0.14, 0.03, 1.0)  # nose
    piece.block("rock", (0, -0.82, 1.52), (1.6, 0.4, 0.3), (0, 0, 0), 0.1, 0.03, 0.85)  # brow

    for side in (-1, 1):
        piece.block("ember", (side * 0.45, -0.86, 1.25), (0.36, 0.14, 0.17), (0, side * 14, 0), 0.05, 0.0, 1.0)
        tusk(piece, [(side * 0.5, -1.05, 0.55), (side * 0.6, -1.2, 0.9), (side * 0.55, -1.15, 1.25)], 0.13, 7)
        piece.prism("rock", [(0.0, -0.3), (1.0, 0.35), (0.85, 0.5), (0.0, 0.3)], -0.12, 0.12, shade=0.9, frame=Matrix.Translation((side * 0.9, 0.1, 1.1)) @ (Matrix.Identity(4) if side > 0 else Matrix.Rotation(math.pi, 4, "Z")))

    piece.lathe("iron", [(1.05, 0.0), (1.1, 0.02), (1.1, 0.32), (1.04, 0.34)], 14, (0, 0.1, 1.68), 0.8)

    for index in range(9):
        turn = math.tau * index / 9
        piece.beam("iron", (math.cos(turn) * 1.06, 0.1 + math.sin(turn) * 1.06, 1.9), (math.cos(turn) * 1.16, 0.1 + math.sin(turn) * 1.16, 2.45 + 0.2 * (index % 2)), 0.05, 0.2, shade=0.85)


def cradle_wreck(piece: Piece) -> None:
    for side in (-1, 1):
        for back in (-1, 1):
            tall = piece.random.uniform(0.3, 1.0)
            stake(piece, side * 0.95, back * 0.95, tall + 0.5, 0.18, (side * 0.1, back * 0.12), -0.4)

    piece.block("rock", (0.3, -0.2, 0.5), (1.6, 1.4, 1.2), (24, 38, 12), 0.36, 0.08, 0.95)
    piece.block("rock", (-0.95, 0.5, 0.3), (0.9, 0.8, 0.7), (-20, 14, 50), 0.16, 0.08, 0.9)
    piece.lathe("iron", [(1.0, 0.0), (1.05, 0.02), (1.05, 0.3), (1.0, 0.32)], 14, shade=0.8, frame=Matrix.Translation((-0.7, -0.9, 0.35)) @ Matrix.Rotation(0.5, 4, "X"))
    piece.scatter("rock", 14, (1.8, 1.8), (0.25, 0.55), 0.25)
    piece.ring_solid(1.1, -0.2, 0.6, 8)


BUILDS = (trophy_pole, skull_gate, palisade, watchtower, war_banner, spikes, hut, hut_stilts, cauldron, forge, war_drum, bone_lamp, meat_rack, kings_seat, king_anchor, anchor_pit, chain_link, loot_pile, brazier_iron, trophy_wall, cradle, cradle_load, cradle_wreck)

if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for build in BUILDS:
        piece = Piece(build.__name__)
        build(piece)
        piece.finish(slots)

    export_kit("citadel_kit.glb")
