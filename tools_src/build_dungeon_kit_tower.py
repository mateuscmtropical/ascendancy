"""Pieces of the smugglers' tower (mini_east, Varric the bandit captain): art/dungeons/tower_kit.glb. Same rules as
build_dungeon_kit.py: one node per piece, surfaces by name (DungeonSurfaces), -Y here is +Z in the game.

  tower_stump    what the landslide left outside of the old watchtower, 15 m, the captain's flag on it
  tower_door     its foot, the way in
  barrel_loose, barrel_stave   the barrel the bandits roll down the ramp, and what it breaks into (BarrelChute)
  crate_stack, barrel_row, sacks, patched_tent, map_table, bunk, loot_shelf   the band's goods and home
  great_lift     the rope, the counterweight and the cage down the middle of the shaft, 24 m; hangs from the roof
  scaffold       a landing of planks with a crane arm; string_lights: lanterns on a rope, hangs from the roof
  captains_desk, ship_flag, gallows_cage   the hall at the top
  cradle, cradle_load, cradle_wreck   barrels in a net over the hall, on a hoist (FallingLoad)

Usage:
  blender -b --factory-startup -P tools_src/build_dungeon_kit_tower.py
"""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

from build_dungeon_kit_citadel import hide, skull  # noqa: E402
from build_dungeon_kit_mine import DARK_WOOD, WOOD, band, binding, lantern, log, rope  # noqa: E402
from build_dungeon_kit_ravine import ivy_fall  # noqa: E402
from dungeon_masonry import SINK, Piece, arched_wall, export_kit  # noqa: E402
from dungeon_organic import tube  # noqa: E402




def crate(piece: Piece, x: float, y: float, z: float, size: float, turn: float = 0.0) -> None:
    frame = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(turn), 4, "Z")
    piece.block("plank", (0, 0, size / 2), (size * 0.94, size * 0.94, size * 0.94), chamfer=0.02, shade=piece.random.uniform(0.75, 1.0), frame=frame)

    for a in (-1, 1):
        for b in (-1, 1):
            piece.block("wood", (a * size * 0.45, b * size * 0.45, size / 2), (size * 0.13, size * 0.13, size), chamfer=0.015, shade=0.65, frame=frame)
            piece.block("wood", (0, a * size * 0.46, size * (0.5 + b * 0.43)), (size * 0.8, size * 0.1, size * 0.12), chamfer=0.012, shade=0.65, frame=frame)
            piece.block("wood", (a * size * 0.46, 0, size * (0.5 + b * 0.43)), (size * 0.1, size * 0.8, size * 0.12), chamfer=0.012, shade=0.65, frame=frame)

    piece.block("wood", (0, -size * 0.475, size / 2), (size * 0.98, size * 0.05, size * 0.12), (0, 42, 0), 0.01, shade=0.6, frame=frame)


def barrel(piece: Piece, frame: Matrix, tall: float = 1.0) -> None:
    wide = tall * 0.36
    piece.lathe("wood", [(wide * 0.8, 0.0), (wide * 0.97, tall * 0.2), (wide, tall * 0.5), (wide * 0.97, tall * 0.8), (wide * 0.8, tall)], 12, shade=piece.random.uniform(0.7, 1.0), smooth=True, frame=frame)
    piece.lathe("plank", [(wide * 0.74, tall * 0.97), (0.0, tall * 0.975)], 12, shade=0.7, frame=frame)

    for share, reach in ((0.1, 0.9), (0.3, 1.0), (0.7, 1.0), (0.9, 0.9)):
        piece.lathe("iron", [(wide * reach, tall * share - 0.035), (wide * reach + 0.018, tall * share), (wide * reach, tall * share + 0.035)], 12, shade=0.8, frame=frame)


def crate_stack(piece: Piece) -> None:
    for x, y, z, size, turn in ((-0.75, 0.1, 0, 1.25, 4), (0.7, 0.0, 0, 1.4, -7), (-0.5, 0.05, 1.25, 1.05, 16), (0.85, -0.05, 1.4, 0.8, -20), (0.1, -1.15, 0, 0.75, 28)):
        crate(piece, x, y, z, size, turn)

    hide(piece, [(0.0, -0.8, 1.42), (1.5, -0.85, 1.42), (1.5, 0.75, 1.44), (0.0, 0.8, 1.44)], "canvas", 0.6)
    piece.solid((-1.45, -0.75, 0.0), (1.45, 0.75, 2.2))


def barrel_row(piece: Piece) -> None:
    for index in range(3):
        barrel(piece, Matrix.Translation((-0.85 + index * 0.85, 0, 0)), 1.1)

    for index in range(2):
        barrel(piece, Matrix.Translation((-0.42 + index * 0.85, 0.55, 1.5)) @ Matrix.Rotation(math.pi / 2, 4, "X"), 1.1)

    piece.solid((-1.3, -0.45, 0.0), (1.3, 0.5, 1.9))


def barrel_loose(piece: Piece) -> None:
    """One barrel lying across, around its own middle: it rolls (features/floor/rolling_barrel.gd)."""
    barrel(piece, Matrix.Rotation(math.pi / 2, 4, "Y") @ Matrix.Translation((0, 0, -0.58)), 1.16)


def barrel_stave(piece: Piece) -> None:
    """A stave of it, around its own middle, for when it breaks."""
    points = [(-0.55, -0.05), (-0.28, 0.0), (0.0, 0.02), (0.28, 0.0), (0.55, -0.05)]

    for (start, low), (end, high) in zip(points, points[1:]):
        piece.beam("wood", (start, 0, low), (end, 0, high), 0.13, 0.035, shade=0.95, chamfer=0.006)


def sack(piece: Piece, x: float, y: float, z: float, size: float, lean: tuple = (0.0, 0.0), turn: float = 0.0) -> None:
    """Sackcloth tied at the neck, its foot spread by what is in it; lean tips it over (degrees about X and Y)."""
    frame = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(lean[0]), 4, "X") @ Matrix.Rotation(math.radians(lean[1]), 4, "Y")
    line = [(0, 0, 0.0, 0.26), (0, 0, 0.06, 0.35), (0.01, 0.01, 0.24, 0.38), (0.0, 0.02, 0.46, 0.33), (0.02, 0.02, 0.62, 0.21), (0.03, 0.03, 0.72, 0.085), (0.04, 0.02, 0.8, 0.13), (0.05, 0.02, 0.88, 0.17), (0.05, 0.02, 0.89, 0.02)]
    tube(piece, "canvas", [(*(frame @ (Vector(spot[:3]) * size)), spot[3] * size) for spot in line], 13, 3, 0.13, piece.random.uniform(0.75, 1.05), 0.25)
    piece.lathe("wood", [(0.075 * size, -0.03 * size), (0.12 * size, 0.0), (0.075 * size, 0.03 * size)], 10, (0.03 * size, 0.03 * size, 0.72 * size), 1.1, True, frame=frame)


def sacks(piece: Piece) -> None:
    sack(piece, -0.55, 0.05, 0.0, 1.05, (4, -6), 10)
    sack(piece, 0.3, 0.2, 0.0, 1.2, (-3, 5), 80)
    sack(piece, 0.05, -0.62, 0.0, 0.92, (10, 4), 200)
    sack(piece, 0.72, -0.45, 0.32, 0.95, (82, 0), -35)
    piece.scatter("bone", 26, (0.9, 0.35), (0.02, 0.05), 0.02, (0.75, -1.25, 0))
    piece.solid((-0.95, -0.95, 0.0), (1.0, 0.6, 0.85))


def sailcloth(piece: Piece, corners: list, sag: float, wide: int, tall: int) -> None:
    """Old sail between four corners (low left, low right, high right, high left), hanging between its ropes: strips sewn
    side by side, some weathered, and patches with their stitches."""
    low_left, low_right, high_right, high_left = (Vector(corner) for corner in corners)
    out = (low_right - low_left).cross(high_left - low_left).normalized()
    columns, rows = wide * 3, tall * 3

    def at(across: float, up: float) -> Vector:
        spot = low_left.lerp(low_right, across).lerp(high_left.lerp(high_right, across), up)
        dip = math.sin(math.pi * up) * (0.6 + 0.4 * math.sin(math.pi * across))
        crease = 0.022 * math.sin(across * math.tau * wide + 2.0 * up) * (1.0 - 0.5 * up)
        return spot - out * (sag * dip + crease)

    for strip in range(wide):
        points, faces = [], []

        for side in (0.0, -0.025):
            points += [at((strip + column / 3) / wide, row / rows) + out * side for row in range(rows + 1) for column in range(4)]

        for row in range(rows):
            for column in range(3):
                first = row * 4 + column
                back = first + (rows + 1) * 4
                faces += [(first, first + 1, first + 5, first + 4), (back + 4, back + 5, back + 1, back)]

        piece.add("canvas", points, faces, piece.random.uniform(0.72, 1.05), None, True)
        # the seam over the edge of the next strip
        seam = [at(min((strip + 1) / wide, 1.0), row / rows) + out * 0.012 for row in range(rows + 1)]

        for start, end in zip(seam, seam[1:]):
            piece.beam("canvas", start, end, 0.045, 0.02, shade=0.5, chamfer=0.004)

    for _ in range(max(1, wide * tall // 4)):
        across, up = piece.random.uniform(0.12, 0.72), piece.random.uniform(0.12, 0.66)
        reach, rise = 0.5 / (low_right - low_left).length, 0.5 / (high_left - low_left).length
        spots = [(across, up), (across + reach, up + 0.02), (across + reach * 0.95, up + rise), (across - 0.01, up + rise * 0.94)]
        patch = [at(*spot) + out * 0.03 for spot in spots]
        hide(piece, patch, piece.random.choice(("cloth", "canvas")), piece.random.uniform(0.7, 1.25))

        for start, end in zip(patch, patch[1:] + patch[:1]):
            for step in (0.15, 0.4, 0.65, 0.9):
                spot = start.lerp(end, step)
                inside = (sum(patch, Vector()) / 4 - spot).normalized() * 0.032
                piece.beam("canvas", spot - inside + out * 0.01, spot + inside + out * 0.01, 0.014, shade=0.35, chamfer=0.003)


def patched_tent(piece: Piece) -> None:
    """4 m, open to -Y, patched sailcloth on a ridge pole."""
    for y in (-1.9, 1.9):
        for side in (-1, 1):
            log(piece, (side * 1.75, y, -0.2), (-side * 0.14, y, 2.75), 0.06)

    log(piece, (0, -2.3, 2.6), (0, 2.3, 2.6), 0.07)
    sailcloth(piece, [(-1.98, 2.0, 0.04), (-1.98, -2.0, 0.04), (0, -2.0, 2.69), (0, 2.0, 2.69)], 0.2, 4, 3)
    sailcloth(piece, [(1.98, -2.0, 0.04), (1.98, 2.0, 0.04), (0, 2.0, 2.69), (0, -2.0, 2.69)], 0.2, 4, 3)
    hide(piece, [(1.9, 1.98, 0.0), (-1.9, 1.98, 0.0), (-0.05, 1.98, 2.62), (0.05, 1.98, 2.62)], shade=0.6)

    for side in (-1, 1):  # pegs and their ropes
        for y in (-1.8, 0.0, 1.8):
            rope(piece, [(side * 1.9, y, 0.12), (side * 2.35, y, 0.05)], 0.02)
            piece.beam("wood", (side * 2.3, y, 0.22), (side * 2.42, y, -0.15), 0.06, shade=DARK_WOOD)

    piece.block("cloth", (0.2, 0.7, 0.14), (1.0, 2.1, 0.2), (0, 0, 5), 0.07, shade=0.8)
    lantern(piece, 0.0, -1.7, 2.5, 1.0)
    piece.hull([Vector(spot) for spot in ((-1.9, 0.0, 0), (1.9, 0.0, 0), (-1.9, 2, 0), (1.9, 2, 0), (0, 0.0, 2.6), (0, 2, 2.6))])


def map_table(piece: Piece) -> None:
    for x in (-1.05, 1.05):
        piece.beam("wood", (x, -0.5, 0), (x, 0.5, 0.85), 0.1, shade=DARK_WOOD)
        piece.beam("wood", (x, 0.5, 0), (x, -0.5, 0.85), 0.1, shade=DARK_WOOD)

    for row in range(4):
        piece.block("plank", (0, -0.48 + row * 0.32, 0.9), (2.6, 0.31, 0.07), (0, 0, piece.random.uniform(-0.6, 0.6)), 0.01)

    hide(piece, [(-0.9, -0.5, 0.97), (0.7, -0.45, 0.97), (0.72, 0.45, 0.97), (-0.88, 0.5, 0.97)], "bone", 0.85)

    for spot in ((-0.4, 0.1), (0.2, -0.2), (0.5, 0.25)):
        piece.beam("iron", (*spot, 0.95), (spot[0] + 0.05, spot[1], 1.17), 0.03)

    piece.lathe("bone", [(0.045, 0.0), (0.04, 0.16)], 8, (0.98, 0.3, 0.94), 1.0)
    piece.lathe("lamp", [(0.012, 0.16), (0.02, 0.2), (0.0, 0.26)], 6, (0.98, 0.3, 0.94), 1.0)
    piece.lathe("gold", [(0.09, 0.0), (0.03, 0.05), (0.08, 0.16), (0.09, 0.2)], 9, (-1.08, -0.2, 0.94), 1.0)
    piece.solid((-1.3, -0.65, 0.0), (1.3, 0.65, 1.0))


def bunk(piece: Piece) -> None:
    for x in (-1.0, 1.0):
        for y in (-0.42, 0.42):
            piece.beam("wood", (x, y, -0.1), (x, y, 2.1), 0.1, shade=DARK_WOOD)

    for z in (0.45, 1.45):
        piece.block("plank", (0, 0, z), (2.1, 0.9, 0.08), chamfer=0.015)
        piece.block("canvas", (0, 0, z + 0.12), (1.95, 0.82, 0.16), (0, 0, 1), 0.06, 0.02, 0.8)
        piece.block("cloth", (0.35, 0, z + 0.19), (1.1, 0.88, 0.12), (0, 0, -3), 0.04, 0.03, piece.random.uniform(0.6, 1.0))

    piece.solid((-1.05, -0.5, 0.0), (1.05, 0.5, 1.8))


def loot_shelf(piece: Piece) -> None:
    for x in (-1.3, 0.0, 1.3):
        piece.beam("wood", (x, 0.2, -0.1), (x, 0.2, 2.5), 0.11, shade=DARK_WOOD)

    for z in (0.5, 1.25, 2.0):
        piece.block("plank", (0, 0, z), (2.8, 0.6, 0.07), (0, piece.random.uniform(-1, 1), 0), 0.012)

        for index in range(6):
            x = -1.15 + index * 0.45 + piece.random.uniform(-0.06, 0.06)
            pick = piece.random.randrange(4)

            if pick == 0:
                piece.lathe("gold", [(0.1, 0.0), (0.04, 0.05), (0.11, 0.2), (0.12, 0.26)], 9, (x, -0.05, z + 0.04), 1.0)
            elif pick == 1:
                crate(piece, x, 0.0, z + 0.04, 0.32, piece.random.uniform(-20, 20))
            elif pick == 2:
                piece.lathe("rust", [(0.08, 0.0), (0.13, 0.12), (0.05, 0.28), (0.07, 0.34)], 9, (x, 0.0, z + 0.04), 1.0, True)

    piece.solid((-1.4, -0.3, 0.0), (1.4, 0.35, 2.4))


def scaffold(piece: Piece) -> None:
    """A landing 3.2 x 2.4 m at 2.6 m on trestles, and an arm with a hook."""
    for x in (-1.45, 1.45):
        for y in (-1.0, 1.0):
            log(piece, (x, y, -0.4), (x * 0.94, y * 0.94, 2.55), 0.1)
        piece.beam("wood", (x, -1.0, 0.3), (x, 1.0, 2.2), 0.09, shade=DARK_WOOD)

    piece.beam("wood", (-1.45, 1.0, 0.3), (1.45, 1.0, 2.2), 0.09, shade=DARK_WOOD)

    for row in range(9):
        piece.block("plank", (-1.45 + row * 0.36, 0, 2.62), (0.34, 2.5 + piece.random.uniform(-0.15, 0.2), 0.07), (0, 0, piece.random.uniform(-1.5, 1.5)))

    log(piece, (0.9, 0.7, 2.5), (0.9, 0.7, 5.0), 0.1)
    log(piece, (0.9, 1.1, 4.5), (0.9, -2.2, 5.0), 0.08)
    rope(piece, [(0.9, -2.1, 4.9), (0.9, -2.1, 3.2)])
    crate(piece, 0.9, -2.1, 2.4, 0.8, 12)
    crate(piece, -0.8, 0.3, 2.66, 0.9, -8)
    piece.solid((-1.6, -1.2, -0.3), (1.6, 1.2, 2.66))


def great_lift(piece: Piece) -> None:
    """Hangs from its origin on the roof: two ropes, a stone weight half way and the cage 24 m down."""
    drop = 24.0
    rope(piece, [(-0.5, 0, 0.5), (-0.5, 0, -drop + 2.9)], 0.09)
    rope(piece, [(0.9, 0, 0.5), (0.9, 0, -10.0)], 0.09)
    piece.block("rock", (0.9, 0, -10.8), (0.95, 0.95, 1.5), (0, 0, 14), 0.12, 0.07)
    band(piece, (0.9, 0, -10.8), 0.72, 0.16)

    for a in (-1, 1):
        for b in (-1, 1):
            piece.beam("iron", (-0.5 + a, b, -drop), (-0.5 + a, b, -drop + 2.1), 0.09, shade=0.75)
            piece.beam("iron", (-0.5 + a, b, -drop + 2.1), (-0.5, 0, -drop + 3.0), 0.08, shade=0.75)

    for row in range(6):
        piece.block("plank", (-1.45 + row * 0.38, 0, -drop), (0.36, 2.2, 0.09), (0, 0, piece.random.uniform(-1.5, 1.5)))

    for side in (-1, 1):
        piece.beam("iron", (-1.5, side, -drop + 1.0), (0.5, side, -drop + 1.0), 0.06, shade=0.75)

    crate(piece, -0.8, 0.3, -drop + 0.05, 0.85, 14)
    barrel(piece, Matrix.Translation((0.1, -0.5, -drop + 0.05)), 0.9)
    lantern(piece, -0.5, -0.3, -drop + 2.8, 1.5)
    piece.solid((-1.6, -1.1, -drop - 0.1), (0.6, 1.1, -drop + 2.0))


def string_lights(piece: Piece) -> None:
    """9 m of rope along X with five lanterns, hung from its middle."""
    points = [(-4.5 + index * 0.9, 0, -1.1 + 0.9 * (abs(index - 5) / 5) ** 2) for index in range(11)]
    rope(piece, [(-4.5, 0, 0.8), *points, (4.5, 0, 0.8)], 0.035)

    for index in (1, 3, 5, 7, 9):
        lantern(piece, points[index][0], 0, points[index][2], 0.95)


def tower_stump(piece: Piece) -> None:
    """A round tower of 7 m across, broken at 15 m, a hoarding of planks still round its head."""
    sides, wide = 16, 3.5
    heights = [15.0 - 4.5 * max(0.0, math.sin(math.tau * index / sides + 0.6)) ** 2 for index in range(sides)]

    for index in range(sides):
        turn = math.tau * (index + 0.5) / sides
        long = 2 * wide * math.sin(math.pi / sides) * 1.03
        frame = Matrix.Rotation(turn + math.pi / 2, 4, "Z") @ Matrix.Translation((0, -wide, 0))
        tall = heights[index]
        piece.prism("rubble", [(-long / 2, SINK), (long / 2, SINK), (long / 2, tall - 0.4 * (index % 2)), (-long / 2, tall)], -0.35, 0.45, shade=piece.random.uniform(0.88, 1.04), frame=frame)

        if index % 4 == 1:
            for z in (4.6, 9.2):
                piece.block("dark", (0, -0.36, z), (0.34, 0.1, 1.5), chamfer=0.04, shade=1.0, frame=frame)
                piece.block("trim", (0, -0.42, z - 0.9), (0.9, 0.3, 0.24), chamfer=0.04, frame=frame)

        for z in (3.4, 7.8, 12.0):
            if z < tall - 0.6:
                piece.block("trim", (0, -0.42, z), (long * 0.98, 0.24, 0.34), chamfer=0.05, frame=frame)

        if tall > 13.4:  # merlons and the hoarding
            piece.block("ashlar", (0, 0.05, tall + 0.45), (long * 0.6, 0.7, 1.0), chamfer=0.07, frame=frame)
            piece.block("plank", (0, -1.05, 11.4), (long * 1.2, 1.2, 0.09), frame=frame)
            piece.block("plank", (0, -1.6, 12.1), (long * 1.35, 0.08, 1.35), (piece.random.uniform(-3, 3), 0, 0), shade=0.8, frame=frame)
            piece.beam("wood", frame @ Vector((0, -0.4, 9.9)), frame @ Vector((0, -1.5, 11.35)), 0.15, shade=DARK_WOOD)

    piece.scatter("rubble", 34, (5.6, 5.6), (0.4, 1.0), 0.3)
    log(piece, (0, 0, 9.0), (0.4, -0.2, 20.0), 0.14)
    piece.prism("cloth", [(0.45, 19.6), (4.6, 19.0), (4.1, 18.1), (4.7, 17.0), (0.38, 17.2)], -0.24, -0.19, shade=0.9)
    piece.prism("bone", [(1.6, 18.9), (2.5, 18.8), (2.5, 17.9), (2.05, 17.6), (1.6, 18.0)], -0.29, -0.14, shade=1.0)
    lantern(piece, 0.0, -wide - 1.2, 11.3, 1.8)
    ivy_fall(piece, 1.6, -wide - 0.35, 9.0, 4.4, 2.4)
    piece.ring_solid(3.75, -0.6, 11.0, 14)


def tower_door(piece: Piece) -> None:
    """The foot of the tower against the hill: a pointed door 5.4 m wide, timber props where the slide hit it."""
    opening = piece.arch_ring(5.8, 2.0, 0.62, -1.15, 0.9, 0.7, count=8)
    line = [(-5.6, 6.6), (-3.2, 7.4), (-3.2, 8.2), (1.0, 8.2), (1.0, 7.6), (3.6, 7.6), (3.6, 6.4), (5.4, 5.6)]
    arched_wall(piece, -5.4, 5.4, SINK, line, opening, -0.9, 0.9)
    piece.loose_top([(-5.4, 6.7), (-3.2, 7.0), (-3.2, 8.2), (1.0, 8.2), (1.0, 7.6), (3.6, 7.6)], 1.6)
    piece.proud_stones(-5.2, 5.2, 5.6, 7.0, -0.9, 12)

    for side in (-1, 1):
        piece.hull([Vector((side * x, y, z)) for x in (2.95, 5.5) for y in (-1.1, 1.0) for z in (-0.6, 6.4)])
        log(piece, (side * 4.6, -3.0, -0.3), (side * 3.9, -0.9, 5.2), 0.2)
        log(piece, (side * 3.35, -1.35, -0.4), (side * 3.3, -1.25, 5.0), 0.17)
        lantern(piece, side * 2.4, -1.5, 4.5, 1.4)
        piece.solid((side * 4.4 - 0.3, -3.0, -0.3), (side * 4.4 + 0.3, -1.0, 2.6))

    piece.solid((-5.4, -1.1, 5.6), (5.4, 1.0, 7.6))
    log(piece, (-3.9, -1.35, 4.95), (3.9, -1.35, 5.0), 0.18)
    piece.prism("cloth", [(-0.95, 7.7), (0.95, 7.7), (0.9, 5.4), (0.35, 5.7), (0.0, 5.2), (-0.4, 5.75), (-0.9, 5.4)], -1.24, -1.18, shade=0.9)
    piece.block("bone", (0, -1.27, 6.7), (0.62, 0.06, 0.62), (0, 45, 0), 0.02, shade=1.0)


def captains_desk(piece: Piece) -> None:
    """Built of a coach's body and two chests: he does his sums on other people's money."""
    piece.block("wood", (0, 0, 0.5), (2.8, 1.1, 0.9), chamfer=0.07, shade=0.7)
    piece.block("plank", (0, 0, 1.0), (3.1, 1.35, 0.1), chamfer=0.03)

    for side in (-1, 1):
        for z in (0.25, 0.75):
            piece.block("gold", (side * 1.0, -0.57, z), (0.55, 0.05, 0.3), chamfer=0.02, shade=0.8)

    piece.scatter("gold", 30, (0.8, 0.35), (0.05, 0.12), 0.14, (-0.7, 0.0, 1.05))
    hide(piece, [(0.2, -0.5, 1.07), (1.2, -0.45, 1.07), (1.15, 0.35, 1.07), (0.15, 0.3, 1.07)], "bone", 0.9)
    skull(piece, (1.25, 0.25, 1.24), 0.6, -20)
    piece.lathe("lamp", [(0.02, 1.32), (0.03, 1.37), (0.0, 1.44)], 6, (0.05, 0.4, 0), 1.0)
    piece.lathe("bone", [(0.05, 1.05), (0.045, 1.32)], 8, (0.05, 0.4, 0), 1.0)
    piece.block("wood", (0, 1.3, 0.55), (0.95, 0.85, 0.12), chamfer=0.03, shade=0.7)  # the chair
    piece.block("cloth", (0, 1.28, 0.65), (0.8, 0.72, 0.1), chamfer=0.04)
    piece.block("wood", (0, 1.72, 1.25), (0.98, 0.13, 1.6), (-6, 0, 0), 0.04, shade=0.7)

    for x in (-0.42, 0.42):
        for y in (0.95, 1.68):
            piece.beam("wood", (x, y, 0), (x, y, 0.5), 0.1, shade=DARK_WOOD)

    piece.solid((-1.5, -0.65, 0.0), (1.5, 0.65, 1.05))
    piece.solid((-0.5, 0.9, 0.0), (0.5, 1.8, 1.9))


def ship_flag(piece: Piece) -> None:
    """On a wall, toward -Y: the captain's colours, 3.4 m."""
    log(piece, (-1.9, -0.25, 0.0), (1.9, -0.25, 0.1), 0.07)
    piece.prism("cloth", [(-1.7, -0.02), (1.7, 0.06), (1.6, -3.2), (0.9, -2.8), (0.3, -3.5), (-0.5, -2.9), (-1.1, -3.4), (-1.65, -3.0)], -0.24, -0.2, shade=0.85)
    piece.block("bone", (0, -0.27, -1.4), (0.95, 0.05, 0.95), (0, 45, 0), 0.02, shade=1.0)

    for side in (-1, 1):
        piece.block("iron", (side * 0.1, -0.31, -1.4), (0.13, 0.04, 2.3), (0, side * 38, 0), 0.02, shade=1.05)
        piece.beam("iron", (side * 1.75, 0.4, 0.06), (side * 1.75, -0.3, 0.06), 0.07)


def gallows_cage(piece: Piece) -> None:
    """Hangs from the roof: a cage 5 m down with a man who said no."""
    rope(piece, [(0, 0, 0.6), (0, 0, -3.2)], 0.07)

    for index in range(9):
        turn = math.tau * index / 9
        spot = Vector((math.cos(turn), math.sin(turn), 0))
        line = [Vector((0, 0, -3.2)), spot * 0.45 + Vector((0, 0, -3.5)), spot * 0.55 + Vector((0, 0, -4.4)), spot * 0.4 + Vector((0, 0, -5.4))]
        for start, end in zip(line, line[1:]):
            piece.beam("rust", start, end, 0.04)

    for z, reach in ((-3.5, 0.45), (-4.4, 0.55), (-5.4, 0.4)):
        band(piece, (0, 0, z), reach, 0.06)

    piece.lathe("rust", [(0.4, -5.42), (0.0, -5.4)], 10, shade=0.8)
    skull(piece, (0.05, -0.1, -4.45), 0.5, 20, 24)
    piece.scatter("bone", 9, (0.28, 0.28), (0.1, 0.24), 0.2, (0, 0, -5.35))


def cradle(piece: Piece) -> None:
    """The hoist: four legs, a head beam at 4 m and the winch with its brake."""
    for side in (-1, 1):
        for back in (-1, 1):
            log(piece, (side * 1.05, back * 1.05, -0.5), (side * 0.62, back * 0.62, 4.1), 0.15)

        piece.beam("wood", (side * 0.98, -0.95, 0.5), (side * 0.75, 0.75, 2.9), 0.12, shade=DARK_WOOD)
        piece.beam("wood", (-0.95, side * 0.98, 0.5), (0.75, side * 0.75, 2.9), 0.12, shade=DARK_WOOD)
        piece.beam("wood", (side * 0.66, -0.95, 3.95), (side * 0.66, 0.95, 3.95), 0.16, shade=WOOD)

    piece.lathe("wood", [(0.22, -0.95), (0.22, 0.95)], 10, shade=WOOD, frame=Matrix.Translation((0, -1.0, 1.1)) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
    binding(piece, (0.62, -0.62, 3.5), 0.18, 4)
    binding(piece, (-0.62, 0.62, 3.5), 0.18, 4)
    piece.block("cloth", (0.0, -1.1, 2.1), (0.7, 0.03, 0.9), (4, 0, 2), chamfer=0.01, shade=0.9)
    piece.solid((-1.05, -1.05, -0.4), (1.05, 1.05, 4.0))


def cradle_load(piece: Piece) -> None:
    """Barrels and crates in a net."""
    crate(piece, -0.35, -0.3, 0.0, 0.95, 8)
    crate(piece, 0.55, 0.35, 0.0, 0.85, -14)
    barrel(piece, Matrix.Translation((0.5, -0.55, 0.0)), 1.05)
    barrel(piece, Matrix.Translation((-0.5, 0.55, 0.0)), 1.05)
    barrel(piece, Matrix.Translation((-0.35, 0.1, 1.25)) @ Matrix.Rotation(1.35, 4, "Y"), 1.0)

    for index in range(8):
        turn = math.tau * index / 8
        out = Vector((math.cos(turn), math.sin(turn), 0))
        rope(piece, [out * 0.5 + Vector((0, 0, -0.05)), out * 1.12 + Vector((0, 0, 0.45)), out * 0.95 + Vector((0, 0, 1.2)), Vector((0, 0, 2.2))], 0.045)

    for z, reach in ((0.45, 1.12), (0.9, 1.05)):
        for index in range(8):
            ends = [Vector((math.cos(math.tau * step / 8) * reach, math.sin(math.tau * step / 8) * reach, z)) for step in (index, index + 1)]
            rope(piece, ends, 0.035)


def cradle_wreck(piece: Piece) -> None:
    for side in (-1, 1):
        for back in (-1, 1):
            tall = piece.random.uniform(0.35, 1.1)
            log(piece, (side * 1.05, back * 1.05, -0.5), (side * 0.98, back * 0.98, tall), 0.15)

    for _ in range(14):
        way, away = piece.random.uniform(0, math.tau), piece.random.uniform(0.1, 1.7)
        lean = piece.random.uniform(0, math.tau)
        middle = Vector((math.cos(way) * away, math.sin(way) * away, 0.12 + piece.random.random() * 0.3))
        reach = Vector((math.cos(lean), math.sin(lean), piece.random.uniform(-0.1, 0.35))) * piece.random.uniform(0.3, 0.7)
        piece.beam("plank", middle - reach, middle + reach, 0.24, 0.05, shade=piece.random.uniform(0.6, 1.0))

    barrel(piece, Matrix.Translation((0.7, 0.2, 0.36)) @ Matrix.Rotation(1.5, 4, "X"), 1.0)
    piece.scatter("gold", 20, (1.3, 1.3), (0.06, 0.14), 0.05)
    piece.ring_solid(1.0, -0.2, 0.55, 8)


BUILDS = (tower_stump, tower_door, crate_stack, barrel_row, barrel_loose, barrel_stave, sacks, patched_tent, map_table, bunk, loot_shelf, scaffold, great_lift, string_lights, captains_desk, ship_flag, gallows_cage, cradle, cradle_load, cradle_wreck)

if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for build in BUILDS:
        piece = Piece(build.__name__)
        build(piece)
        piece.finish(slots)

    export_kit("tower_kit.glb")
