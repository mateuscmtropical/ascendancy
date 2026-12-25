"""Pieces of the drowned temple (mini_island, the Sunken Guardian): art/dungeons/temple_kit.glb. Same rules as
build_dungeon_kit.py: one node per piece, surfaces by name (DungeonSurfaces), -Y here is +Z in the game.

  temple_front   six columns and a broken pediment, 14 m wide, before the mouth
  temple_column, temple_stump, temple_statue   the halls; the statues bow to the way in
  great_bell, bell_hung   the frame, and 3 m of bronze: the bell the lake folk rang for the drowned (GreatBell)
  coral, kelp, giant_shell, urchins, tide_lamp   what grew since: the lamps are living, blue
  altar, offering_urns, mosaic
  cradle, cradle_load, cradle_wreck   the columns of the sanctum, a statue's head left on top (FallingLoad)

Usage:
  blender -b --factory-startup -P tools_src/build_dungeon_kit_temple.py
"""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

from dungeon_masonry import Piece, export_kit  # noqa: E402
from dungeon_organic import tube  # noqa: E402


def shaft(piece: Piece, x: float, y: float, low: float, high: float, wide: float, flutes: int = 14) -> None:
    """A fluted drum column, a little fuller in the middle, each drum turned a hair from the next."""
    drums = max(1, round((high - low) / 1.15))
    tall = (high - low) / drums

    for drum in range(drums):
        share = (drum + 0.5) / drums
        reach = wide * (1.0 - 0.16 * share)
        base = low + drum * tall
        points, faces = [], []
        sides = flutes * 2
        turn = piece.random.uniform(-0.04, 0.04)

        for level, pinch in ((base, 0.98), (base + 0.04, 1.0), (base + tall - 0.04, 0.995), (base + tall, 0.975)):
            for side in range(sides):
                angle = math.tau * side / sides + turn
                deep = reach * pinch * (1.0 if side % 2 else 0.9)
                points.append(Vector((x + math.cos(angle) * deep, y + math.sin(angle) * deep, level)))

        for ring in range(3):
            faces += [(ring * sides + side, ring * sides + (side + 1) % sides, (ring + 1) * sides + (side + 1) % sides, (ring + 1) * sides + side) for side in range(sides)]

        faces += [tuple(range(sides))[::-1], tuple(range(3 * sides, 4 * sides))]
        piece.add("ashlar", points, faces, piece.random.uniform(0.85, 1.08))


def capital(piece: Piece, x: float, y: float, z: float, wide: float) -> None:
    piece.lathe("trim", [(wide * 0.82, 0.0), (wide * 0.9, 0.06), (wide * 1.18, 0.34), (wide * 1.2, 0.42)], 18, (x, y, z), 0.95, True)
    piece.block("trim", (x, y, z + 0.55), (wide * 2.7, wide * 2.7, 0.28), chamfer=0.05)

    for side in (-1, 1):  # scrolls like snail shells
        for front in (-1, 1):
            piece.lathe("trim", [(0.0, -0.12), (wide * 0.36, -0.1), (wide * 0.4, 0.0), (wide * 0.36, 0.1), (0.0, 0.12)], 12, shade=1.0, smooth=True, frame=Matrix.Translation((x + side * wide * 1.0, y + front * wide * 1.0, z + 0.28)) @ Matrix.Rotation(math.pi / 2, 4, "X"))


def coral_branch(piece: Piece, start: tuple, way: Vector, long: float, thick: float, depth: int, slot: str, shade: float) -> None:
    """Forks until it is thin."""
    start = Vector(start)
    end = start + way.normalized() * long
    middle = start.lerp(end, 0.5) + Vector([piece.random.uniform(-0.12, 0.12) * long for _ in range(3)])
    tube(piece, slot, [(*start, thick), (*middle, thick * 0.85), (*end, thick * (0.7 if depth else 0.45))], 6, 2, 0.12, shade)

    if depth:
        for side in (-1, 1):
            spread = Vector((piece.random.uniform(-0.5, 0.5), piece.random.uniform(-0.5, 0.5), 0.0)) + way.cross(Vector((0.3, 1, 0))).normalized() * 0.65 * side
            coral_branch(piece, tuple(end), way.normalized() + spread + Vector((0, 0, 0.35)), long * 0.68, thick * 0.68, depth - 1, slot, shade)


def coral(piece: Piece) -> None:
    for index, slot in enumerate(("cloth", "bone", "cloth")):
        turn = math.tau * index / 3
        foot = (math.cos(turn) * 0.35, math.sin(turn) * 0.35, -0.05)
        coral_branch(piece, foot, Vector((math.cos(turn) * 0.4, math.sin(turn) * 0.4, 1.0)), 0.62 + 0.14 * index, 0.12, 3, slot, 1.9 if slot == "cloth" else 0.95)

    piece.scatter("rock", 8, (0.75, 0.75), (0.25, 0.5), 0.12)


def kelp(piece: Piece) -> None:
    """Strands that hang from the roof, 5 m: the origin is up there."""
    for index in range(7):
        x, y = piece.random.uniform(-0.7, 0.7), piece.random.uniform(-0.7, 0.7)
        long = piece.random.uniform(2.6, 5.0)
        line = [(x, y, 0.3, 0.03)]

        for step in range(1, 7):
            share = step / 6
            line.append((x + math.sin(share * 5 + index) * 0.16, y + math.cos(share * 4 + index) * 0.16, -long * share, 0.028 * (1.1 - share)))

        tube(piece, "grass", line, 4, 2, 0.0, 0.5)

        for step in range(int(long / 0.3)):
            share = (step + 0.5) / (long / 0.3)
            spot = Vector((x + math.sin(share * 5 + index) * 0.16, y + math.cos(share * 4 + index) * 0.16, -long * share))
            turn = step * 2.4 + index
            out = Vector((math.cos(turn), math.sin(turn), -0.5))
            side = Vector((-math.sin(turn), math.cos(turn), 0)) * 0.07
            piece.add("grass", [spot, spot + out * 0.2 - side, spot + out * 0.44, spot + out * 0.2 + side], [(0, 1, 2, 3)], piece.random.uniform(0.4, 0.8))


def giant_shell(piece: Piece) -> None:
    """A clam as wide as a man is tall, a light in it instead of a pearl."""
    for side, lean in ((1, 0.0), (-1, 0.95)):
        points, faces = [], []
        rows, ribs = 7, 25

        for row in range(rows):
            share = row / (rows - 1)
            for rib in range(ribs):
                turn = math.pi * (rib / (ribs - 1)) * 0.94 + 0.09
                wave = 1.0 + 0.07 * math.cos(rib * math.pi / 2) * share
                reach = 1.15 * share * wave
                spot = Vector((math.cos(turn) * reach, -math.sin(turn) * reach, side * -0.34 * math.sin(share * math.pi * 0.62)))
                points.append(Matrix.Rotation(lean * 1.0, 4, "X") @ spot + Vector((0, 0.55, 0.34)))

        for row in range(rows - 1):
            for rib in range(ribs - 1):
                face = (row * ribs + rib, (row + 1) * ribs + rib, (row + 1) * ribs + rib + 1, row * ribs + rib + 1)
                faces.append(face)

        back = [point + Vector((0, 0, -0.05 * side)) for point in points]
        count = len(points)
        piece.add("bone", points + back, faces + [tuple(index + count for index in face[::-1]) for face in faces] if side > 0 else [face[::-1] for face in faces] + [tuple(index + count for index in face) for face in faces], 0.95, smooth=True)

    piece.lathe("sliver", [(0.0, -0.2), (0.14, -0.14), (0.2, 0.0), (0.14, 0.14), (0.0, 0.2)], 10, (0, -0.1, 0.42), 1.0, True)
    piece.solid((-0.9, -0.6, 0.0), (0.9, 0.7, 0.8))


def tide_lamp(piece: Piece) -> None:
    """On a wall, toward -Y: a cluster of living lights on a bracket of coral."""
    for index in range(5):
        x, z = piece.random.uniform(-0.3, 0.3), piece.random.uniform(-0.25, 0.35)
        long = piece.random.uniform(0.25, 0.55)
        tube(piece, "bone", [(x * 0.4, 0.25, z * 0.4, 0.05), (x * 0.8, -long * 0.5, z * 0.8, 0.035), (x, -long, z + 0.05, 0.025)], 6, 2, 0.1, 0.9)
        piece.lathe("sliver", [(0.0, -0.12), (0.09, -0.06), (0.11, 0.02), (0.06, 0.12), (0.0, 0.16)], 8, (x, -long - 0.04, z + 0.1), 1.0, True)


def urchins(piece: Piece) -> None:
    for _ in range(5):
        x, y, wide = piece.random.uniform(-0.8, 0.8), piece.random.uniform(-0.8, 0.8), piece.random.uniform(0.12, 0.22)
        piece.lathe("dark", [(0.0, 0.0), (wide, wide * 0.7), (0.0, wide * 1.4)], 7, (x, y, 0), 1.0, True)

        for _ in range(16):
            way = Vector((piece.random.gauss(0, 1), piece.random.gauss(0, 1), abs(piece.random.gauss(0, 1)))).normalized()
            middle = Vector((x, y, wide * 0.7))
            piece.beam("dark", middle, middle + way * wide * 2.4, 0.018, shade=1.0)


def temple_front(piece: Piece) -> None:
    piece.block("trim", (0, 0.4, -0.05), (15.6, 4.6, 0.5), chamfer=0.1, jitter=0.02)
    piece.block("trim", (0, -2.3, -0.2), (14.0, 1.0, 0.4), chamfer=0.08)

    for index, x in enumerate((-6.3, -3.7, 3.7, 6.3)):
        shaft(piece, x, 0.0, 0.2, 6.2, 0.62)
        capital(piece, x, 0.0, 6.2, 0.6)
        piece.block("trim", (x, 0, 0.32), (1.75, 1.75, 0.34), chamfer=0.08)
        piece.solid((x - 0.65, -0.65, -0.2), (x + 0.65, 0.65, 6.8))

    for x, tall in ((-6.3, 5.0), (6.3, 3.1)):
        shaft(piece, x, 2.2, 0.2, tall, 0.6)
        piece.solid((x - 0.6, 1.6, -0.2), (x + 0.6, 2.8, tall))

    # the beam over the columns is whole on the left, and one end of it lies on the steps on the right
    for low, high in ((-7.6, -3.9), (-3.8, 0.0), (0.1, 3.8), (3.9, 7.4)):
        piece.span("ashlar", (low, -0.75, 6.95), (high, 0.75, 7.75), 0.06, piece.random.uniform(0.9, 1.05), 0.02)
        piece.span("trim", (low, -0.95, 7.75), (high, 0.95, 8.0), 0.05, 1.0, 0.02)

    piece.solid((-7.6, -0.9, 6.9), (7.4, 0.9, 8.1))
    piece.prism("ashlar", [(-7.2, 8.0), (2.6, 8.0), (2.2, 8.9), (1.2, 9.5), (0.5, 9.3), (-0.4, 10.1), (-1.2, 10.0)], -0.55, 0.55, shade=0.95)

    for start, end in (((-7.7, 8.1), (-1.2, 10.35)), ((-1.2, 10.35), (0.4, 9.8))):
        piece.beam("trim", (start[0], 0, start[1]), (end[0], 0, end[1]), 1.5, 0.3, shade=1.0)

    for x, size in ((-3.2, 0.95),):  # a shell carved in the gable
        for rib in range(9):
            turn = math.pi * (rib + 0.5) / 9
            piece.beam("trim", (x, -0.62, 8.25), (x + math.cos(turn) * size, -0.62, 8.25 + math.sin(turn) * size), 0.13, 0.12, shade=1.05)

    piece.scatter("ashlar", 22, (2.4, 1.8), (0.4, 1.1), 0.5, (6.6, -3.0, 0.0))
    piece.block("ashlar", (5.0, -3.3, 0.5), (2.6, 1.3, 0.9), (12, 14, 24), 0.08, 0.03)

    for x, y in ((-7.4, -1.6), (7.8, 1.0), (-2.6, -2.9)):
        coral_branch(piece, (x, y, 0.0), Vector((0.1, -0.1, 1.0)), 0.5, 0.1, 2, "cloth", 1.8)


def temple_column(piece: Piece) -> None:
    piece.block("trim", (0, 0, 0.05), (2.1, 2.1, 0.5), chamfer=0.09)
    piece.lathe("trim", [(0.86, 0.3), (0.92, 0.4), (0.86, 0.52), (0.74, 0.6)], 18, shade=1.0, smooth=True)
    shaft(piece, 0, 0, 0.6, 7.4, 0.7)
    capital(piece, 0, 0, 7.4, 0.62)
    piece.scatter("bone", 14, (0.95, 0.95), (0.07, 0.16), 0.0)
    coral_branch(piece, (0.75, -0.5, 0.2), Vector((0.5, -0.4, 1.0)), 0.4, 0.07, 2, "bone", 0.95)
    piece.solid((-0.72, -0.72, -0.2), (0.72, 0.72, 8.0))


def temple_stump(piece: Piece) -> None:
    piece.block("trim", (0, 0, 0.05), (2.1, 2.1, 0.5), chamfer=0.09)
    shaft(piece, 0, 0, 0.3, 2.6, 0.72)
    piece.scatter("ashlar", 10, (1.7, 1.7), (0.3, 0.7), 0.12)

    for index in range(3):  # the drums that came off it
        frame = Matrix.Translation((1.5 + index * 1.25, -0.6 - index * 0.25, 0.62)) @ Matrix.Rotation(math.radians(86 + index * 3), 4, "Y") @ Matrix.Rotation(index * 0.7, 4, "Z")
        piece.lathe("ashlar", [(0.6, -0.55), (0.63, -0.5), (0.62, 0.5), (0.59, 0.55)], 20, shade=piece.random.uniform(0.85, 1.0), frame=frame)

    piece.solid((-0.75, -0.75, -0.2), (0.75, 0.75, 2.6))
    piece.solid((0.9, -1.4, 0.0), (4.6, 0.1, 1.2))


def temple_statue(piece: Piece) -> None:
    """3.6 m: a hooded keeper on a plinth, head bowed, both hands on a spear."""
    piece.block("trim", (0, 0, 0.3), (1.7, 1.7, 0.8), chamfer=0.08, jitter=0.01)
    piece.lathe("ashlar", [(0.72, 0.7), (0.66, 1.0), (0.5, 1.9), (0.46, 2.4), (0.62, 2.85), (0.56, 3.1), (0.24, 3.28)], 14, shade=0.95, smooth=True)

    for index in range(9):  # folds
        turn = math.tau * index / 9
        piece.beam("ashlar", (math.cos(turn) * 0.7, math.sin(turn) * 0.7, 0.7), (math.cos(turn) * 0.46, math.sin(turn) * 0.46, 2.35), 0.16, 0.14, shade=0.9)

    head = Matrix.Translation((0, -0.2, 3.36)) @ Matrix.Rotation(math.radians(30), 4, "X")
    piece.lathe("ashlar", [(0.0, -0.32), (0.26, -0.22), (0.36, 0.0), (0.3, 0.26), (0.1, 0.44), (0.0, 0.46)], 12, shade=0.95, smooth=True, frame=head)
    piece.block("dark", tuple(head @ Vector((0, -0.26, -0.04))), (0.32, 0.18, 0.36), (30, 0, 0), 0.08, shade=1.0)

    for side in (-1, 1):
        piece.beam("ashlar", (side * 0.56, 0, 2.86), (side * 0.52, -0.42, 2.2), 0.26, shade=0.95)
        piece.beam("ashlar", (side * 0.52, -0.42, 2.2), (0.0, -0.66, 2.3 + side * 0.14), 0.2, shade=0.95)

    piece.beam("trim", (0, -0.68, 0.7), (0, -0.68, 4.1), 0.1, shade=1.0)

    for side in (-1, 0, 1):
        piece.beam("trim", (side * 0.22, -0.68, 4.05), (side * 0.22, -0.68, 4.75 + (0.2 if side == 0 else 0)), 0.07, shade=1.0)

    piece.beam("trim", (-0.25, -0.68, 4.05), (0.25, -0.68, 4.05), 0.08, shade=1.0)
    piece.scatter("bone", 16, (0.8, 0.8), (0.06, 0.14), 0.0, (0, 0, 0.72))
    piece.solid((-0.85, -0.85, -0.1), (0.85, 0.85, 3.4))


def great_bell(piece: Piece) -> None:
    """The frame alone; the bell in it is bell_hung, which the game swings (features/floor/great_bell.gd)."""
    for side in (-1, 1):
        shaft(piece, side * 2.3, 0, -0.1, 4.6, 0.36, 10)
        piece.solid((side * 2.3 - 0.4, -0.4, -0.2), (side * 2.3 + 0.4, 0.4, 5.0))

    piece.block("trim", (0, 0, 4.85), (5.8, 0.95, 0.55), chamfer=0.07)
    piece.beam("iron", (0, 0, 4.3), (0, 0, 4.7), 0.3)
    piece.ring_solid(1.5, 1.0, 4.1, 12)


def bell_hung(piece: Piece) -> None:
    """Hangs from the origin, 4.4 m over the floor of its frame."""
    hung = (0, 0, -4.4)
    piece.lathe("gold", [(1.62, 1.1), (1.66, 1.2), (1.45, 1.55), (1.18, 2.2), (1.05, 3.1), (0.92, 3.7), (0.55, 4.05), (0.0, 4.15)], 26, hung, 0.55, True)
    piece.lathe("dark", [(0.0, 3.4), (0.9, 3.2), (1.05, 2.2), (1.5, 1.12)], 26, hung, 1.0)

    for z, reach in ((1.42, 1.56), (2.0, 1.27), (3.2, 1.05), (3.42, 1.0)):
        piece.lathe("gold", [(reach, -0.05), (reach + 0.05, 0.0), (reach, 0.05)], 26, (0, 0, z - 4.4), 0.9, True)

    piece.beam("iron", (0, 0, -1.0), (0.35, 0, -3.1), 0.12)
    piece.lathe("iron", [(0.0, -0.24), (0.22, -0.12), (0.24, 0.05), (0.0, 0.24)], 10, (0.38, 0, -3.25), 0.9, True)
    piece.beam("iron", (0, 0, -0.4), (0, 0, 0.12), 0.26)
    coral_branch(piece, (1.14, -0.6, -2.72), Vector((0.8, -0.6, 0.6)), 0.4, 0.07, 2, "bone", 0.9)
    coral_branch(piece, (-1.5, 0.5, -3.0), Vector((-0.9, 0.3, 0.5)), 0.36, 0.07, 2, "cloth", 1.8)


def altar(piece: Piece) -> None:
    piece.block("trim", (0, 0, 0.1), (4.4, 2.6, 0.5), chamfer=0.09)
    piece.block("ashlar", (0, 0, 0.75), (3.0, 1.5, 0.9), chamfer=0.07)
    piece.block("trim", (0, 0, 1.28), (3.5, 1.9, 0.22), chamfer=0.06)
    piece.lathe("trim", [(0.45, 1.38), (0.95, 1.6), (1.0, 1.72), (0.9, 1.7), (0.0, 1.55)], 18, shade=1.0, smooth=True)
    piece.lathe("sliver", [(0.82, 1.64), (0.0, 1.66)], 18, shade=0.7)

    for side in (-1, 1):
        piece.lathe("gold", [(0.12, 1.4), (0.05, 1.5), (0.14, 1.85), (0.17, 2.0)], 10, (side * 1.4, 0, 0), 0.9, True)
        coral_branch(piece, (side * 1.9, 0.6, 0.3), Vector((side * 0.4, 0.2, 1.0)), 0.5, 0.09, 2, "cloth", 1.9)

    piece.solid((-1.75, -0.95, 0.0), (1.75, 0.95, 1.7))


def offering_urns(piece: Piece) -> None:
    for x, y, size, lean in ((-0.6, 0.1, 1.0, 0), (0.45, 0.2, 1.25, 0), (0.0, -0.65, 0.8, 78)):
        frame = Matrix.Translation((x, y, 0.3 if lean else 0.0)) @ Matrix.Rotation(math.radians(lean), 4, "Y") @ Matrix.Scale(size, 4)
        piece.lathe("rust", [(0.14, 0.0), (0.3, 0.25), (0.33, 0.48), (0.2, 0.74), (0.13, 0.84), (0.2, 0.94)], 14, shade=piece.random.uniform(0.9, 1.3), smooth=True, frame=frame)
        piece.lathe("bone", [(0.325, 0.42), (0.34, 0.47), (0.325, 0.52)], 14, shade=1.0, smooth=True, frame=frame)

    piece.scatter("gold", 18, (0.8, 0.5), (0.05, 0.11), 0.03, (0.3, -0.9, 0))
    piece.solid((-0.95, -0.2, 0.0), (0.9, 0.6, 0.95))


def mosaic(piece: Piece) -> None:
    """A round floor of 5 m, a shell in pale stone on blue slate, broken at one side."""
    for ring in range(6):
        count = 10 + ring * 7

        for index in range(count):
            turn = math.tau * (index + 0.5) / count
            if ring > 2 and 0.2 < turn < 1.1 and piece.random.random() < 0.75:
                continue
            reach = 0.3 + ring * 0.42
            is_rib = ring in (0, 5) or (index * 9 // count) % 2 == 0
            piece.block("trim" if is_rib else "slate", (math.cos(turn) * reach, math.sin(turn) * reach, 0.02 + piece.random.uniform(-0.012, 0.012)), (0.39, math.tau * reach / count * 0.94, 0.1), (piece.random.uniform(-1, 1), piece.random.uniform(-1, 1), math.degrees(turn)), 0.02, 0.0, piece.random.uniform(0.85, 1.1))


def cradle(piece: Piece) -> None:
    piece.block("trim", (0, 0, 0.05), (2.1, 2.1, 0.5), chamfer=0.09)
    shaft(piece, 0, 0, 0.3, 3.75, 0.74)
    piece.block("trim", (0, 0, 3.9), (1.9, 1.9, 0.3), chamfer=0.06)

    for index in range(5):  # the crack goes round it
        turn = index * 1.3
        piece.block("dark", (math.cos(turn) * 0.66, math.sin(turn) * 0.66, 1.0 + 0.16 * index), (0.06, 0.06, 0.5), (24, 16, math.degrees(turn)), 0.01, shade=1.0)

    piece.solid((-0.78, -0.78, -0.4), (0.78, 0.78, 4.0))


def cradle_load(piece: Piece) -> None:
    """The head of a drowned king, 2 m, a crown of coral."""
    piece.block("ashlar", (0, 0.05, 0.3), (1.2, 1.3, 0.6), chamfer=0.12, jitter=0.03)
    piece.lathe("ashlar", [(0.0, 0.4), (0.72, 0.6), (0.92, 1.1), (0.88, 1.6), (0.6, 2.0), (0.0, 2.16)], 14, shade=0.96, smooth=True)
    piece.block("ashlar", (0, -0.86, 1.18), (0.26, 0.42, 0.5), (-14, 0, 0), 0.08, shade=1.0)
    piece.block("ashlar", (0, -0.74, 0.78), (0.8, 0.42, 0.5), (8, 0, 0), 0.14, shade=0.92)

    for side in (-1, 1):
        piece.block("ashlar", (side * 0.36, -0.82, 1.5), (0.6, 0.22, 0.16), (0, side * 8, side * 14), 0.05, shade=0.95)
        piece.block("sliver", (side * 0.35, -0.85, 1.32), (0.26, 0.12, 0.12), (0, 0, side * 14), 0.04, shade=1.0)

    for index in range(7):
        turn = math.tau * index / 7
        coral_branch(piece, (math.cos(turn) * 0.72, math.sin(turn) * 0.72, 1.85), Vector((math.cos(turn) * 0.4, math.sin(turn) * 0.4, 1.0)), 0.34, 0.08, 1, "bone", 0.95)


def cradle_wreck(piece: Piece) -> None:
    piece.block("trim", (0, 0, 0.05), (2.1, 2.1, 0.5), chamfer=0.09)
    shaft(piece, 0, 0, 0.3, 0.95, 0.74)
    piece.scatter("ashlar", 16, (2.1, 2.1), (0.3, 0.8), 0.4)
    piece.lathe("ashlar", [(0.0, -0.8), (0.72, -0.6), (0.9, 0.0), (0.8, 0.5), (0.0, 0.8)], 12, shade=0.95, smooth=True, frame=Matrix.Translation((1.0, -0.9, 0.5)) @ Matrix.Rotation(1.2, 4, "X"))
    piece.ring_solid(1.0, -0.2, 0.8, 8)


BUILDS = (temple_front, temple_column, temple_stump, temple_statue, great_bell, bell_hung, coral, kelp, giant_shell, urchins, tide_lamp, altar, offering_urns, mosaic, cradle, cradle_load, cradle_wreck)

if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for build in BUILDS:
        piece = Piece(build.__name__)
        build(piece)
        piece.finish(slots)

    export_kit("temple_kit.glb")
