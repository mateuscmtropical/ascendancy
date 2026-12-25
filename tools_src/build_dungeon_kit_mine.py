"""Pieces of the goblins' mine (boss mini_south): art/dungeons/mine_kit.glb. Same rules as build_dungeon_kit.py: one
node per piece, surfaces by name (DungeonSurfaces), -Y here is +Z in the game.

  headframe      the winding tower over the yard, 13 m: what one sees of the mine from the road
  portal         the timbers of the mouth, 6 m wide
  chain_sliver   the bit of the great Chain the goblins dig for, 11 m, half sunk in the rock
  cradle, cradle_load, cradle_wreck   the boulders the goblins stacked on a timber tower; the boss can bring it down
  crane, walkway, shack, lantern_pole, lantern_hook, gallery_frame, keg, picks, ore_vein, sorting_table

Usage:
  blender -b --factory-startup -P tools_src/build_dungeon_kit_mine.py
"""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

from dungeon_masonry import Piece, export_kit  # noqa: E402

WOOD, DARK_WOOD = 0.85, 0.6


def log(piece: Piece, start, end, thick: float, shade: float = None) -> None:
    """A round trunk, a little thinner at the far end, with its cut rings showing."""
    start, end = Vector(start), Vector(end)
    long = (end - start).length
    frame = Matrix.Translation(start) @ (end - start).to_track_quat("Z", "X").to_matrix().to_4x4()
    shade = piece.random.uniform(0.7, 1.0) if shade is None else shade
    swell = [(0.94, 0.0), (1.0, 0.04), (0.97, 0.5), (0.9, 0.96), (0.82, 1.0)]
    piece.lathe("wood", [(thick * wide, long * share) for wide, share in swell], 9, shade=shade, smooth=True, frame=frame)


def rope(piece: Piece, points: list, thick: float = 0.045) -> None:
    for start, end in zip(points, points[1:]):
        piece.beam("canvas", start, end, thick, shade=0.55, chamfer=0.012)


def binding(piece: Piece, center: tuple, reach: float, count: int = 3) -> None:
    """Turns of rope round a post."""
    for turn in range(count):
        piece.lathe("canvas", [(reach, -0.03), (reach + 0.035, 0.0), (reach, 0.03)], 9, (center[0], center[1], center[2] + turn * 0.065), 0.6, True)


def band(piece: Piece, center: tuple, reach: float, tall: float = 0.12) -> None:
    piece.lathe("iron", [(reach, -tall / 2), (reach + 0.025, -tall / 2 + 0.01), (reach + 0.025, tall / 2 - 0.01), (reach, tall / 2)], 10, center, 0.9)


def lantern(piece: Piece, x: float, y: float, z: float, size: float = 1.0) -> None:
    """Hangs from (x, y, z)."""
    piece.beam("iron", (x, y, z), (x, y, z - 0.16 * size), 0.03 * size)
    low = z - 0.56 * size
    piece.lathe("iron", [(0.13 * size, 0.0), (0.15 * size, 0.02 * size), (0.13 * size, 0.05 * size)], 6, (x, y, low), 0.8)
    piece.lathe("lamp", [(0.085 * size, 0.05 * size), (0.1 * size, 0.16 * size), (0.075 * size, 0.29 * size)], 6, (x, y, low), 1.0)
    piece.lathe("iron", [(0.17 * size, 0.29 * size), (0.09 * size, 0.38 * size), (0.03 * size, 0.42 * size)], 6, (x, y, low), 0.8)

    for side in range(6):
        angle = math.tau * side / 6
        across, along = math.cos(angle) * 0.115 * size, math.sin(angle) * 0.115 * size
        piece.beam("iron", (x + across, y + along, low + 0.04 * size), (x + across, y + along, low + 0.3 * size), 0.018 * size)


def wheel(piece: Piece, center: tuple, radius: float) -> None:
    """A spoked wheel standing in the plane x = center x."""
    count = 20

    for index in range(count):
        turns = [math.tau * (index + step) / count for step in (0, 1.06)]
        rim = [(center[0], center[1] + math.cos(turn) * radius, center[2] + math.sin(turn) * radius) for turn in turns]
        piece.beam("iron", rim[0], rim[1], 0.24, 0.14, shade=0.8)

        if index % 4 == 0:
            piece.beam("wood", center, rim[0], 0.12, shade=DARK_WOOD)

    piece.beam("iron", (center[0] - 0.55, center[1], center[2]), (center[0] + 0.55, center[1], center[2]), 0.2)


def headframe(piece: Piece) -> None:
    top = 11.4

    for side in (-1, 1):
        log(piece, (side * 1.9, 0.0, -0.5), (side * 1.15, 0.0, top), 0.24)
        log(piece, (side * 2.3, 5.4, -0.5), (side * 1.2, 0.35, top - 1.0), 0.22)

        for low, high in ((0.6, 4.2), (4.2, 7.8)):
            lean = [side * (1.9 - 0.75 * height / top) for height in (low, high)]
            back = [5.4 - 5.05 * height / (top - 1.0) for height in (low, high)]
            piece.beam("wood", (lean[0], 0.0, low), (lean[1], back[1], high), 0.16, shade=DARK_WOOD)
            piece.beam("wood", (lean[1], -0.05, high), (lean[1] * 1.04, back[1], high), 0.2, shade=WOOD)

        piece.hull([Vector((side * 1.9 + across, along, height)) for across in (-0.25, 0.25) for along in (-0.25, 0.25) for height in (-0.5, 3.0)])
        piece.hull([Vector((side * 2.3 + across, 5.4 + along, height)) for across in (-0.3, 0.3) for along in (-0.6, 0.3) for height in (-0.5, 2.6)])

    for height in (2.9, 6.2, 9.4):
        wide = 1.95 - 0.75 * height / top
        piece.beam("wood", (-wide - 0.25, -0.18, height), (wide + 0.25, -0.18, height), 0.2, shade=WOOD)
        binding(piece, (-wide + 0.02, 0.0, height - 0.06), 0.24)
        binding(piece, (wide - 0.02, 0.0, height - 0.06), 0.24)

    piece.beam("wood", (-1.7, -0.18, 3.0), (1.55, -0.18, 6.1), 0.13, shade=DARK_WOOD)
    piece.beam("wood", (1.55, -0.12, 6.3), (-1.3, -0.12, 9.3), 0.13, shade=DARK_WOOD)

    for row in range(8):  # the platform under the wheel
        piece.block("plank", (0.0, -1.15 + row * 0.33, 9.62 + piece.random.uniform(-0.015, 0.015)), (3.3 + piece.random.uniform(-0.25, 0.2), 0.3, 0.07), (0, 0, piece.random.uniform(-1.5, 1.5)))

    wheel(piece, (0.0, 0.0, 11.3), 1.45)

    for side in (-1, 1):  # a crooked roof over the wheel
        piece.beam("wood", (side * 1.15, 0.0, top - 0.2), (side * 1.15, 0.0, 13.0), 0.18, shade=WOOD)

        for row in range(7):
            piece.block("plank", (side * 0.78, -1.35 + row * 0.42, 13.15 + piece.random.uniform(-0.03, 0.03)), (1.75, 0.4, 0.06), (0, side * 27, piece.random.uniform(-3, 3)))

    piece.beam("wood", (0.0, -1.7, 13.55), (0.0, 1.5, 13.55), 0.16, shade=DARK_WOOD)
    rope(piece, [(0.0, -1.42, 11.3), (0.0, -1.42, 4.0), (0.0, -1.42, 0.7)])
    rope(piece, [(0.0, 1.35, 11.7), (0.0, 4.4, 1.3)])
    piece.lathe("wood", [(0.42, -0.9), (0.42, 0.9)], 12, shade=WOOD, frame=Matrix.Translation((0, 4.5, 1.0)) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
    band(piece, (0, 0, 0), 0.05)

    for side in (-1, 1):  # the winch
        piece.beam("wood", (side * 1.05, 4.0, -0.3), (side * 1.05, 4.5, 1.25), 0.2, shade=DARK_WOOD)
        piece.beam("wood", (side * 1.05, 5.0, -0.3), (side * 1.05, 4.5, 1.25), 0.2, shade=DARK_WOOD)

    piece.solid((-1.2, 3.9, -0.3), (1.2, 5.1, 1.4))
    piece.block("wood", (0.0, -1.42, 0.35), (1.0, 1.0, 0.7), chamfer=0.05, shade=WOOD)  # the kibble
    piece.scatter("rock", 9, (0.36, 0.36), (0.18, 0.3), 0.15, (0.0, -1.42, 0.62))
    piece.solid((-0.5, -1.95, -0.1), (0.5, -0.9, 0.9))
    lantern(piece, -1.25, -0.5, 9.4, 1.5)
    lantern(piece, 1.35, -0.35, 6.1, 1.3)
    piece.prism("cloth", [(-0.75, 8.9), (0.75, 9.0), (0.7, 6.4), (0.3, 6.7), (0.05, 6.1), (-0.3, 6.6), (-0.65, 6.2)], -0.36, -0.33, shade=0.9)
    piece.lathe("bone", [(0.0, 0.0), (0.2, 0.1), (0.26, 0.3), (0.16, 0.5), (0.0, 0.55)], 8, (0.0, -0.5, 8.2), 1.0, True)


def portal(piece: Piece) -> None:
    for side in (-1, 1):
        log(piece, (side * 3.35, 0.05, -0.6), (side * 3.05, 0.0, 4.75), 0.32)
        log(piece, (side * 3.75, -0.45, -0.6), (side * 2.7, -0.1, 4.2), 0.2)
        log(piece, (side * 3.0, 0.0, 3.0), (side * 1.55, 0.0, 4.45), 0.17)
        binding(piece, (side * 3.07, 0.0, 4.15), 0.31, 4)
        piece.scatter("rock", 9, (0.7, 0.7), (0.3, 0.6), 0.3, (side * 3.7, -0.3, 0.0))
        piece.hull([Vector((side * x, y, z)) for x in (2.95, 3.9) for y in (-0.6, 0.4) for z in (-0.6, 4.4)])
        lantern(piece, side * 2.1, -0.45, 4.35, 1.35)

    log(piece, (-4.3, 0.0, 4.75), (4.2, 0.0, 4.95), 0.36, 0.85)
    log(piece, (-3.8, -0.42, 5.35), (3.9, -0.3, 5.3), 0.24, 0.7)
    piece.solid((-4.2, -0.5, 4.45), (4.2, 0.4, 5.5))

    for index in range(11):  # planks nailed over the lintel, some gone
        if index in (3, 8):
            continue
        tall = 1.3 + piece.random.uniform(-0.3, 0.35)
        piece.block("plank", (-3.3 + index * 0.66, -0.2, 5.5 + tall / 2), (0.56, 0.08, tall), (0, piece.random.uniform(-5, 5), 0))

    piece.block("plank", (0.1, -0.55, 5.05), (2.7, 0.09, 0.72), (0, 2.5, 0), shade=1.05)  # the sign: a pick crossed with a bone

    for lean, material in ((38, "iron"), (-38, "bone")):
        piece.block(material, (0.1, -0.63, 5.06), (0.95, 0.05, 0.1), (0, lean, 0), chamfer=0.02, shade=0.9)

    piece.lathe("bone", [(0.0, -0.3), (0.17, -0.24), (0.3, 0.02), (0.24, 0.24), (0.0, 0.32)], 9, (0.0, -0.45, 5.95), 1.0, True)

    for side in (-1, 1):
        piece.block("dark", (side * 0.12, -0.72, 5.97), (0.1, 0.06, 0.12), chamfer=0.03, shade=1.0)
        piece.beam("bone", (side * 0.2, -0.45, 6.05), (side * 0.75, -0.55, 6.4), 0.1)
        piece.beam("bone", (side * 0.75, -0.55, 6.4), (side * 0.7, -0.6, 6.85), 0.07)


def chain_sliver(piece: Piece) -> None:
    """Half a link of the Chain: a bent iron bar as thick as a man is tall, eaten by rust, lit from its cracks. It stands
    in the rock with the opening down; the broken end leans out."""
    count, sides = 26, 10
    thick, wide, tall = 1.05, 3.3, 7.4
    points, faces, glow = [], [], []

    def spine(share: float) -> Vector:
        turn = math.pi * (share * 1.12 - 0.06)
        up = tall * 0.42 + math.sin(turn) * tall * 0.62 if math.sin(turn) > 0 else tall * 0.42 + math.sin(turn) * 9.0
        return Vector((-math.cos(turn) * wide, 0.35 * math.sin(share * 5.0), up))

    for step in range(count + 1):
        share = step / count
        middle, ahead = spine(share), spine(min(share + 0.02, 1.0)) - spine(max(share - 0.02, 0.0))
        ahead.normalize()
        side = Vector((0.0, 1.0, 0.0))
        up = ahead.cross(side).normalized()

        for index in range(sides):
            angle = math.tau * index / sides
            flat = 1.0 - 0.16 * abs(math.sin(2 * angle))  # an iron bar hammered square, corners rounded
            pit = 1.0 - 0.09 * piece.random.random() - (0.3 * piece.random.random() if step >= count - 1 else 0.0)
            points.append(middle + (up * math.cos(angle) + side * math.sin(angle)) * thick * flat * pit)

    for step in range(count):
        for index in range(sides):
            face = (step * sides + index, step * sides + (index + 1) % sides, (step + 1) * sides + (index + 1) % sides, (step + 1) * sides + index)
            (glow if piece.random.random() < 0.055 and 3 < step else faces).append(face)

    faces += [tuple(range(sides))[::-1]]
    glow += [tuple(range(count * sides, (count + 1) * sides))]
    piece.add("rust", points, faces, 1.0, smooth=True)
    piece.add("sliver", points, glow, 1.0)

    for _ in range(46):  # scales of iron lifting off
        share = piece.random.uniform(0.05, 0.97)
        angle = piece.random.uniform(0, math.tau)
        middle = spine(share)
        ahead = (spine(min(share + 0.02, 1.0)) - spine(max(share - 0.02, 0.0))).normalized()
        up = ahead.cross(Vector((0, 1, 0))).normalized()
        out = up * math.cos(angle) + Vector((0, 1, 0)) * math.sin(angle)
        frame = Matrix.Translation(middle + out * thick * 0.93) @ out.to_track_quat("Z", "X").to_matrix().to_4x4()
        piece.block("rust", (0, 0, 0), (piece.random.uniform(0.3, 0.8), piece.random.uniform(0.25, 0.7), 0.16), (piece.random.uniform(-14, 14), piece.random.uniform(-14, 14), piece.random.uniform(0, 90)), 0.05, 0.04, frame=frame)

    for center, count in (((-wide, 0.0, 0.0), 14), ((wide, 0.0, 0.0), 14)):  # torn rock where it goes in
        piece.scatter("rock", count, (2.2, 1.7), (0.6, 1.5), 1.1, center)

    for _ in range(13):  # shards that grew out of the wound in the rock
        x, y = piece.random.uniform(-4.6, 4.6), piece.random.uniform(-1.9, 0.6)
        tall_shard = piece.random.uniform(0.5, 1.6)
        lean = (piece.random.uniform(-0.45, 0.45), piece.random.uniform(-0.5, 0.2))
        frame = Matrix.Translation((x, y, 0.1)) @ Vector((lean[0], lean[1], 1.0)).to_track_quat("Z", "X").to_matrix().to_4x4()
        piece.lathe("sliver", [(0.13, 0.0), (0.17, tall_shard * 0.6), (0.01, tall_shard)], 5, shade=piece.random.uniform(0.6, 1.0), frame=frame)

    for side in (-1, 1):
        piece.hull([Vector((side * wide + x, y, z)) for x in (-1.6, 1.6) for y in (-1.3, 1.2) for z in (-0.5, 4.5)])


def cradle(piece: Piece) -> None:
    """The timber tower; cradle_load sits on it at 4.1 m."""
    for side in (-1, 1):
        for back in (-1, 1):
            log(piece, (side * 1.05, back * 1.05, -0.5), (side * 0.72, back * 0.72, 4.0), 0.17)
            band(piece, (side * 0.83, back * 0.83, 2.65), 0.17)

        piece.beam("wood", (side * 1.0, -1.0, 0.5), (side * 0.8, 0.8, 2.9), 0.13, shade=DARK_WOOD)
        piece.beam("wood", (-1.0, side * 1.0, 0.5), (0.8, side * 0.8, 2.9), 0.13, shade=DARK_WOOD)
        piece.beam("wood", (side * 0.75, -1.35, 3.85), (side * 0.75, 1.35, 3.85), 0.2, shade=WOOD)

    for row in range(7):
        piece.block("plank", (-1.2 + row * 0.4, 0, 4.0), (0.37, 2.6 + piece.random.uniform(-0.2, 0.3), 0.08), (0, 0, piece.random.uniform(-2, 2)))

    piece.block("cloth", (0.0, -1.12, 2.0), (0.7, 0.03, 0.9), (4, 0, 2), chamfer=0.01, shade=0.9)  # a red rag: mind this
    piece.solid((-1.05, -1.05, -0.4), (1.05, 1.05, 4.0))


def cradle_load(piece: Piece) -> None:
    for spot, size in (((-0.55, -0.45, 0.45), 1.05), ((0.55, -0.35, 0.5), 1.15), ((-0.35, 0.6, 0.45), 1.0), ((0.6, 0.6, 0.4), 0.95), ((0.05, 0.1, 1.2), 1.2), ((-0.75, 0.15, 1.05), 0.7)):
        piece.block("rock", spot, (size * 1.1, size, size * 0.85), [piece.random.uniform(-25, 25) for _ in range(3)], 0.16 * size, 0.1 * size)

    rope(piece, [(-1.25, -0.9, 0.0), (-0.6, -0.9, 0.95), (0.05, -0.55, 1.75), (0.8, 0.0, 1.1), (1.25, 0.5, 0.0)], 0.06)
    rope(piece, [(1.25, -0.9, 0.0), (0.75, -0.85, 1.0), (0.0, 0.1, 1.85), (-0.8, 0.6, 0.95), (-1.25, 0.9, 0.0)], 0.06)


def cradle_wreck(piece: Piece) -> None:
    for side in (-1, 1):
        for back in (-1, 1):
            tall = piece.random.uniform(0.35, 1.1)
            log(piece, (side * 1.05, back * 1.05, -0.5), (side * (1.05 - 0.07 * tall), back * (1.05 - 0.07 * tall), tall), 0.17)

    for _ in range(9):
        angle, away = piece.random.uniform(0, math.tau), piece.random.uniform(0.2, 1.7)
        spot = Vector((math.cos(angle) * away, math.sin(angle) * away, 0.16))
        way = piece.random.uniform(0, math.tau)
        reach = Vector((math.cos(way), math.sin(way), piece.random.uniform(-0.05, 0.3))) * piece.random.uniform(0.6, 1.3)
        piece.beam("wood", spot - reach, spot + reach, 0.15, shade=piece.random.uniform(0.6, 1.0))

    piece.scatter("rock", 20, (2.0, 2.0), (0.3, 0.75), 0.45)
    piece.ring_solid(1.1, -0.2, 0.5, 8)


def falling_rock(piece: Piece) -> None:
    piece.block("rock", (0, 0, 0.45), (1.15, 1.0, 0.9), (12, -9, 20), 0.18, 0.12)
    piece.block("rock", (0.35, 0.25, 0.25), (0.7, 0.6, 0.55), (-20, 14, 60), 0.12, 0.1)


def crane(piece: Piece) -> None:
    """A post at the edge of a drop; the arm reaches 3.6 m toward -Y with a basket of ore on its rope."""
    log(piece, (0, 0, -0.5), (0, 0, 4.2), 0.24)
    log(piece, (0, 1.3, 2.9), (0, -3.6, 4.6), 0.18)
    piece.beam("wood", (0, 0, 2.0), (0, -1.9, 4.0), 0.15, shade=DARK_WOOD)

    for side in (-1, 1):
        piece.beam("wood", (side * 1.1, 0.6, -0.1), (0, 0, 1.6), 0.15, shade=DARK_WOOD)

    piece.scatter("rock", 6, (0.3, 0.3), (0.3, 0.45), 0.0, (0, 1.35, 2.35))
    rope(piece, [(0, 1.3, 2.9), (0, 1.35, 2.5)], 0.07)
    binding(piece, (0, 0, 3.2), 0.24, 5)
    rope(piece, [(0, -3.45, 4.5), (0, -3.45, 1.6)])

    for side in (-1, 1):
        rope(piece, [(0, -3.45, 1.6), (side * 0.42, -3.45, 0.85)])

    piece.lathe("wood", [(0.4, 0.0), (0.52, 0.65), (0.54, 0.7)], 10, (0, -3.45, 0.2), WOOD)
    piece.scatter("rock", 8, (0.35, 0.35), (0.16, 0.26), 0.15, (0, -3.45, 0.85))
    lantern(piece, 0, -2.0, 4.0, 1.2)
    piece.ring_solid(0.35, -0.5, 4.2, 8)


def walkway(piece: Piece) -> None:
    """3 m of planks along X, 1.8 m wide, on posts that go 9 m down, with a rope rail."""
    for row in range(9):
        piece.block("plank", (-1.34 + row * 0.335, 0, -0.05 + piece.random.uniform(-0.012, 0.012)), (0.31, 1.8 + piece.random.uniform(-0.16, 0.12), 0.08), (piece.random.uniform(-0.8, 0.8), 0, piece.random.uniform(-1.6, 1.6)))

    for side in (-1, 1):
        piece.beam("wood", (-1.55, side * 0.72, -0.18), (1.55, side * 0.72, -0.18), 0.16, shade=WOOD)
        log(piece, (1.3, side * 0.82, -9.0), (1.3, side * 0.76, 1.05), 0.12)
        rope(piece, [(-1.7, side * 0.76, 0.95), (-0.2, side * 0.8, 0.78), (1.3, side * 0.76, 0.98)])

    piece.beam("wood", (1.3, -0.82, -4.6), (1.3, 0.78, -1.2), 0.11, shade=DARK_WOOD)
    piece.solid((-1.52, -0.9, -0.3), (1.52, 0.9, 0.0))


def shack(piece: Piece) -> None:
    """The foreman's hut in the yard: planks over a frame, a sod roof of hide, a door that hangs."""
    for x in (-1.7, 1.7):
        for y, tall in ((-1.4, 2.9), (1.4, 2.2)):
            log(piece, (x, y, -0.5), (x, y, tall), 0.13)

    for side, length, spot in (("back", 3.4, 1.4), ("left", 2.8, -1.7), ("right", 2.8, 1.7)):
        count = int(length / 0.3)

        for index in range(count):
            along = -length / 2 + (index + 0.5) * length / count
            tall = 2.15 + (0.0 if side == "back" else (0.7 * (0.5 - along / length))) + piece.random.uniform(-0.14, 0.05)
            if piece.random.random() < 0.06:
                continue
            place = (along, spot, tall / 2) if side == "back" else (spot, along, tall / 2)
            size = (0.27, 0.06, tall) if side == "back" else (0.06, 0.27, tall)
            piece.block("plank", place, size, (0, 0, 0) if side == "back" else (piece.random.uniform(-1.5, 1.5), 0, 0))

    for index in range(8):  # the front, with the doorway
        x = -1.55 + index * 0.44
        low = 2.05 if -0.75 < x < 0.6 else 0.0
        piece.block("plank", (x, -1.4, (low + 2.85) / 2), (0.41, 0.06, 2.85 - low), (0, piece.random.uniform(-1.5, 1.5), 0))

    piece.block("plank", (-1.05, -1.95, 1.0), (1.05, 0.06, 1.95), (0, 2, 62), shade=0.9)

    for index in range(10):
        piece.block("plank", (-1.98 + index * 0.44, 0.0, 2.66 + piece.random.uniform(-0.03, 0.03)), (0.42, 3.7 + piece.random.uniform(-0.2, 0.25), 0.07), (-14.2, 0, piece.random.uniform(-1.2, 1.2)))

    for spot in ((-1.2, -0.6), (0.7, 0.4), (1.5, -0.9)):
        piece.block("rock", (spot[0], spot[1], 2.86 - spot[1] * 0.25), (0.45, 0.4, 0.28), (0, 0, piece.random.uniform(0, 90)), 0.08, 0.05)

    lantern(piece, 1.05, -1.62, 2.5, 1.2)
    piece.solid((-1.85, 1.3, -0.3), (1.85, 1.5, 2.3))
    piece.solid((-1.85, -1.5, -0.3), (-1.6, 1.5, 2.6))
    piece.solid((1.6, -1.5, -0.3), (1.85, 1.5, 2.6))
    piece.solid((0.65, -1.5, -0.3), (1.85, -1.3, 2.6))
    piece.solid((-1.85, -1.5, -0.3), (-0.8, -1.3, 2.6))
    piece.hull([Vector((x, y, 2.55 - y * 0.25 + z)) for x in (-2.1, 2.1) for y in (-1.8, 1.8) for z in (0.0, 0.2)])


def lantern_pole(piece: Piece) -> None:
    log(piece, (0, 0, -0.4), (0.06, 0, 2.7), 0.075)
    piece.beam("wood", (0.05, 0.12, 2.6), (0.05, -0.62, 2.72), 0.08, shade=DARK_WOOD)
    lantern(piece, 0.05, -0.55, 2.66, 1.2)
    piece.scatter("rock", 5, (0.25, 0.25), (0.16, 0.26), 0.05)
    piece.ring_solid(0.14, -0.2, 2.6, 6)


def lantern_hook(piece: Piece) -> None:
    """On a wall: it stands out toward -Y; the origin is where the spike goes in."""
    piece.beam("iron", (0, 0.4, 0.0), (0, -0.45, 0.12), 0.05)
    lantern(piece, 0, -0.42, 0.1, 1.15)


def gallery_frame(piece: Piece) -> None:
    """Two props and a cap that hold the roof of a gallery, 4.7 m wide and 3.8 m tall."""
    for side in (-1, 1):
        log(piece, (side * 2.35, 0, -0.4), (side * 2.1, 0, 3.75), 0.2)
        log(piece, (side * 2.12, 0, 2.75), (side * 1.2, 0, 3.6), 0.12)
        binding(piece, (side * 2.12, 0, 3.4), 0.21)
        piece.hull([Vector((side * x, y, z)) for x in (2.0, 2.6) for y in (-0.22, 0.22) for z in (-0.3, 3.7)])

    log(piece, (-2.75, 0, 3.82), (2.7, 0, 3.86), 0.23)

    for index in range(4):
        piece.block("plank", (-1.6 + index * 1.05 + piece.random.uniform(-0.15, 0.15), piece.random.uniform(-0.2, 0.2), 4.1), (0.34, 1.9 + piece.random.uniform(-0.3, 0.4), 0.07), (piece.random.uniform(-3, 3), 0, piece.random.uniform(-6, 6)))


def keg(piece: Piece) -> None:
    """Blasting powder: a small barrel with iron bands and a fuse."""
    piece.lathe("wood", [(0.23, 0.0), (0.28, 0.12), (0.3, 0.34), (0.28, 0.56), (0.23, 0.68)], 12, shade=0.95, smooth=True)
    piece.lathe("plank", [(0.21, 0.66), (0.2, 0.69)], 12, shade=0.6)

    for height, reach in ((0.1, 0.272), (0.24, 0.293), (0.45, 0.293), (0.58, 0.272)):
        band(piece, (0, 0, height), reach, 0.055)

    piece.block("cloth", (0.0, -0.3, 0.34), (0.26, 0.03, 0.18), chamfer=0.01, shade=1.0)
    rope(piece, [(0, 0, 0.66), (0.05, 0.02, 0.78), (0.14, -0.03, 0.84), (0.2, -0.05, 0.8)], 0.03)
    piece.ring_solid(0.28, 0.0, 0.7, 8)


def picks(piece: Piece) -> None:
    """Three picks leaning on a crate."""
    piece.block("plank", (0, 0.2, 0.36), (0.95, 0.7, 0.72), (0, 0, 4), 0.03)

    for x in (-0.42, 0.42):
        piece.block("wood", (x, 0.2, 0.37), (0.1, 0.76, 0.78), (0, 0, 4), 0.02, shade=DARK_WOOD)

    piece.scatter("rock", 7, (0.36, 0.24), (0.14, 0.24), 0.12, (0, 0.2, 0.7))

    for x, lean in ((-0.32, -7), (0.05, 5), (0.4, 11)):
        across = math.sin(math.radians(lean))
        foot, head = Vector((x, -0.62, 0.02)), Vector((x + across * 1.2, -0.2, 1.22))
        piece.beam("wood", foot, head, 0.05, shade=WOOD)
        piece.beam("iron", head + Vector((-0.36, 0.0, -0.09)), head, 0.05, 0.075, shade=0.9)
        piece.beam("iron", head, head + Vector((0.36, 0.0, -0.09)), 0.05, 0.075, shade=0.9)

    piece.solid((-0.5, -0.45, 0.0), (0.5, 0.6, 0.85))


def ore_vein(piece: Piece) -> None:
    """A seam of glowing chips in split rock, against a wall behind it (+Y)."""
    for index in range(11):
        x = -1.7 + index * 0.34 + piece.random.uniform(-0.12, 0.12)
        z = 1.25 + math.sin(index * 0.8) * 0.45 + piece.random.uniform(-0.15, 0.15)
        size = piece.random.uniform(0.45, 0.85)
        piece.block("rock", (x, 0.25, z), (size, 0.6, size * 0.9), [piece.random.uniform(-30, 30) for _ in range(3)], 0.1, 0.07)

        for _ in range(2):
            out = Vector((piece.random.uniform(-0.5, 0.5), -1.0, piece.random.uniform(-0.3, 0.6)))
            frame = Matrix.Translation((x + piece.random.uniform(-0.2, 0.2), -0.02, z + piece.random.uniform(-0.2, 0.2))) @ out.to_track_quat("Z", "X").to_matrix().to_4x4()
            long = piece.random.uniform(0.16, 0.42)
            piece.lathe("sliver", [(0.05, -0.1), (0.075, long * 0.55), (0.006, long)], 5, shade=piece.random.uniform(0.6, 1.0), frame=frame)

    piece.scatter("rock", 12, (1.6, 0.5), (0.18, 0.42), 0.15, (0, -0.2, 0))


def sorting_table(piece: Piece) -> None:
    for x in (-0.9, 0.9):
        for y in (-0.35, 0.35):
            piece.beam("wood", (x, y, -0.05), (x * 0.95, y * 0.9, 0.82), 0.1, shade=DARK_WOOD)

    for row in range(4):
        piece.block("plank", (0, -0.36 + row * 0.24, 0.86), (2.2 + piece.random.uniform(-0.1, 0.1), 0.22, 0.06), (0, 0, piece.random.uniform(-1, 1)))

    piece.scatter("rock", 10, (0.45, 0.25), (0.12, 0.22), 0.14, (-0.5, 0.0, 0.9))

    for index in range(6):
        piece.lathe("sliver", [(0.03, 0.0), (0.05, 0.07), (0.005, 0.18)], 5, (0.3 + 0.11 * (index % 3), -0.1 + 0.16 * (index // 3), 0.89), piece.random.uniform(0.6, 1.0))

    piece.lathe("iron", [(0.12, 0.0), (0.14, 0.13)], 9, (0.85, 0.1, 0.89), 0.9)
    piece.beam("bone", (0.72, -0.25, 0.92), (0.98, -0.18, 0.92), 0.05)
    piece.solid((-1.1, -0.5, 0.0), (1.1, 0.5, 0.95))


PIECES = {build.__name__: build for build in (headframe, portal, chain_sliver, cradle, cradle_load, cradle_wreck, falling_rock, crane, walkway, shack, lantern_pole, lantern_hook, gallery_frame, keg, picks, ore_vein, sorting_table)}

if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for piece_name, build in PIECES.items():
        piece = Piece(piece_name)
        build(piece)
        piece.finish(slots)

    export_kit("mine_kit.glb")
