"""Modular pieces of the ruined castle (dungeons of the floor bosses): art/dungeons/castle_kit.glb.

One top-level node per piece, origin on the ground at its middle, X along the wall, -Y (Godot +Z) the outer face or the
foot of a stair; children *-convcolonly are the collision. Modules are 4 m long; the upper ward and every flight of
stairs rise 3.2 m, so two flights reach the wall walk (6.4 m). The game places them (world/dungeons/*_plan.gd) and
dresses the surfaces by slot name (features/floor/dungeon_kit.gd). Dressing pieces live in dungeon_dressing.py, the
great hall in dungeon_hall.py.

Usage:
  blender -b --factory-startup -P tools_src/build_dungeon_kit.py
"""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).resolve().parent))

from dungeon_dressing import DRESSING, tuft  # noqa: E402
from dungeon_hall import HALL  # noqa: E402
from dungeon_masonry import SINK, Piece, arched_wall, export_kit, shield, window  # noqa: E402

STOREY = 3.2
WALK = 6.4
CURTAIN_HALF = 1.3
STEPS = 16
TREAD = 0.33
FLIGHT = STEPS * TREAD


# ---------- curtain wall ----------

def curtain(piece: Piece, merlons: tuple, slit: bool) -> None:
    h = CURTAIN_HALF
    piece.prism("rubble", [(-h - 0.35, SINK), (-h - 0.35, 0.8), (-h, 1.7), (-h, WALK), (h, WALK), (h, SINK)], -2.0, 2.0, "X")
    piece.span("trim", (-2.0, -h - 0.12, 5.9), (2.0, -h + 0.1, 6.15))
    piece.span("rubble", (-2.04, -h - 0.02, WALK - 0.3), (2.04, -h + 0.46, WALK + 0.85), 0.03)

    for x in (-1.5, -0.5, 0.5, 1.5):
        piece.block("trim", (x, -h - 0.16, 5.7), (0.28, 0.4, 0.42), chamfer=0.08)
        piece.block("trim", (x, h - 0.12, WALK + 0.08), (0.98, 0.34, 0.24), (0, 0, piece.random.uniform(-2, 2)), 0.04, 0.02)

    for x, height in zip((-1.0, 1.0), merlons):
        if height:
            piece.span("rubble", (x - 0.58, -h - 0.02, WALK + 0.8), (x + 0.58, -h + 0.46, WALK + 0.85 + height), 0.05, 1.0, 0.02)
        if height > 0.8:
            piece.block("trim", (x, -h + 0.22, WALK + 0.92 + height), (1.3, 0.62, 0.2), (0, 0, 0), 0.07, 0.02)

    for x in (-1.6, -0.55, 0.5, 1.5):
        piece.block("flag", (x, 0.15, WALK + 0.01), (0.96, 1.3, 0.1), (0, 0, piece.random.uniform(-2, 2)), 0.03, 0.03)

    if slit:
        arrow_slit(piece, 0.0, -h, 3.6)

    piece.proud_stones(-2.0, 2.0, 1.9, 5.5, -h, 12)
    piece.proud_stones(-2.0, 2.0, 0.4, 5.9, h, 12, 1)
    piece.solid((-2.0, -h, SINK), (2.0, h, WALK + 0.04))
    piece.solid((-2.0, -h, WALK), (2.0, -h + 0.46, WALK + 1.7))


def arrow_slit(piece: Piece, x: float, face_y: float, z: float) -> None:
    piece.span("dark", (x - 0.08, face_y - 0.07, z), (x + 0.08, face_y + 0.1, z + 1.3), 0.0)
    piece.span("dark", (x - 0.24, face_y - 0.07, z + 0.6), (x + 0.24, face_y + 0.1, z + 0.76), 0.0)

    for index in range(8):
        side, row = (-1 if index % 2 else 1), index // 2
        piece.block("trim", (x + side * (0.34 + 0.06 * (row % 2)), face_y - 0.02, z + 0.08 + row * 0.42), (0.36 + 0.12 * (row % 2), 0.18, 0.4), (0, 0, 0), 0.03, 0.01)

    piece.block("trim", (x, face_y - 0.02, z + 1.55), (1.1, 0.2, 0.3), (0, 0, 0), 0.04)
    piece.block("trim", (x, face_y - 0.02, z - 0.22), (1.0, 0.22, 0.24), (0, 0, 0), 0.04)


def broken_wall(piece: Piece, height_at, half: float, reach: float = 2.0, foot: int = 8) -> None:
    line = piece.ragged_line(-reach, reach, height_at)
    parts = 4

    piece.prism("rubble", [(-reach, SINK)] + line + [(reach, SINK)], -half, half)
    piece.loose_top(line, half * 2.0)

    for side in (-1, 1):
        piece.proud_stones(-reach, reach, 0.4, 6.0, side * half, 14, side, height_at=height_at)
        piece.scatter("rubble", foot, (reach, 0.7), (0.3, 0.6), 0.2, (0, side * (half + 0.3), 0))

    for index in range(parts):
        left, right = (-reach + 2 * reach * step / parts for step in (index, index + 1))
        piece.solid((left, -half, SINK), (right, half, height_at((left + right) / 2.0)))


# ---------- towers ----------

def ring_blocks(piece: Piece, material: str, radius: float, z: float, size: tuple, count: int, skip=lambda index: False, width_share: float = 0.97) -> None:
    """Course of blocks around a round tower: size is (depth, height)."""
    width = math.tau * (radius + size[0] / 2.0) / count * width_share

    for index in range(count):
        if not skip(index):
            turn = math.tau * index / count
            piece.block(material, (radius * math.cos(turn), radius * math.sin(turn), z), (size[0], width, size[1]), (0, 0, math.degrees(turn)), 0.04, 0.01)


def round_stones(piece: Piece, radius: float, low: float, high: float, count: int) -> None:
    for _ in range(count):
        turn, z = piece.random.uniform(0, math.tau), piece.random.uniform(low, high)
        piece.block("rubble", (radius * math.cos(turn), radius * math.sin(turn), z), (0.18, piece.random.uniform(0.4, 0.7), piece.random.uniform(0.24, 0.36)), (0, 0, math.degrees(turn)), 0.04, 0.015)


def slit_at(piece: Piece, radius: float, degrees: float, z: float) -> None:
    turn = Matrix.Rotation(math.radians(degrees), 4, "Z") @ Matrix.Translation((0.0, -radius * 0.985, 0.0))
    piece.block("dark", (0, 0, z), (0.16, 0.16, 1.3), chamfer=0.0, frame=turn)

    for side in (-1, 1):
        piece.block("trim", (side * 0.3, -0.02, z), (0.34, 0.22, 1.5), chamfer=0.04, frame=turn)

    piece.block("trim", (0, -0.02, z + 0.86), (0.98, 0.24, 0.26), chamfer=0.04, frame=turn)


def tower_round(piece: Piece) -> None:
    """Gate tower still standing: corbelled crown and the bare rafters of its cone roof."""
    radius, top, spokes = 3.6, 11.0, 9
    piece.lathe("rubble", [(radius + 0.5, SINK), (radius + 0.5, 0.9), (radius, 1.9), (radius, top)], 14)
    ring_blocks(piece, "trim", radius + 0.06, 2.0, (0.3, 0.26), 26)
    ring_blocks(piece, "trim", radius + 0.06, 6.0, (0.3, 0.24), 26)
    round_stones(piece, radius, 2.3, 10.4, 60)
    ring_blocks(piece, "trim", radius + 0.16, top - 0.55, (0.66, 0.5), 18, width_share=0.45)
    piece.lathe("rubble", [(radius + 0.5, top - 0.25), (radius + 0.5, top + 0.9), (radius + 0.02, top + 0.9), (radius, top)], 18)
    ring_blocks(piece, "rubble", radius + 0.26, top + 1.35, (0.5, 0.95), 9, lambda index: index in (2, 6), 0.62)

    for degrees, z in ((-35, 4.0), (25, 8.2), (80, 4.6), (-95, 8.0), (150, 7.0)):
        slit_at(piece, radius, degrees, z)

    def rafter(index: int, share: float) -> tuple:
        turn = math.tau * index / spokes + 0.2
        reach = (radius + 0.1) * (1 - share)
        return (math.cos(turn) * reach, math.sin(turn) * reach, top + 0.5 + 5.4 * share)

    for index in range(spokes):
        piece.beam("wood", rafter(index, 0.0), rafter(index, 0.55 if index in (3, 5) else 0.98), 0.2, shade=0.7)
        if index not in (3, 4):
            piece.beam("wood", rafter(index, 0.3), rafter(index + 1, 0.3), 0.13, shade=0.7)
            piece.beam("wood", rafter(index, 0.62), rafter(index + 1, 0.62), 0.13, shade=0.7)

    piece.beam("iron", (0, 0, top + 5.4), (0, 0, top + 8.0), 0.07)
    piece.prism("cloth", [(0.04, top + 7.8), (1.5, top + 7.5), (1.0, top + 7.25), (1.7, top + 6.9), (0.04, top + 6.95)], -0.01, 0.01, shade=0.9)
    piece.ring_solid(radius + 0.2, SINK, top + 1.0)


def tower_round_broken(piece: Piece) -> None:
    """Its twin, sheared off half way up."""
    radius, staves = 3.6, 14
    piece.lathe("rubble", [(radius + 0.5, SINK), (radius + 0.5, 0.9), (radius, 1.9), (radius, 5.2)], 14)
    ring_blocks(piece, "trim", radius + 0.06, 2.0, (0.3, 0.26), 26)
    round_stones(piece, radius, 2.3, 4.9, 30)

    for index in range(staves):
        turn = math.tau * (index + 0.5) / staves
        height = 5.4 + 3.6 * max(0.0, math.cos(turn - 2.2)) ** 0.8
        spot = (math.cos(turn) * (radius - 0.5), math.sin(turn) * (radius - 0.5))
        piece.block("rubble", (*spot, (5.0 + height) / 2.0), (1.1, 1.75, height - 5.0), (0, 0, math.degrees(turn)), 0.06, 0.05, 1.0)
        piece.block("rubble", (*spot, height + 0.15), (piece.random.uniform(0.6, 1.0), piece.random.uniform(0.6, 1.2), 0.45), (piece.random.uniform(-8, 8), 6, math.degrees(turn) + 12), 0.07, 0.06)

    piece.scatter("rubble", 26, (2.6, 2.6), (0.4, 0.9), 0.9, (0, 0, 5.2))
    slit_at(piece, radius, -30, 3.6)
    piece.ring_solid(radius + 0.2, SINK, 5.6)


def tower_open(piece: Piece) -> None:
    """Square tower of the wall walk: solid up to the walk, a roofless room above it, door on -Y."""
    half, floor, thick = 4.0, WALK, 1.0
    piece.prism("rubble", [(-half - 0.4, SINK), (-half - 0.4, 0.8), (-half, 1.8), (-half, floor), (half, floor), (half, 1.8), (half + 0.4, 0.8), (half + 0.4, SINK)], -half, half)
    ring = piece.arch_ring(1.8, floor + 1.9, 0.62, -half - 0.06, -half + thick + 0.06, 0.34)
    arched_wall(piece, -half, half, floor, piece.ragged_line(-half, half, lambda x: 10.2 - 0.25 * x), ring, -half, -half + thick)
    back = piece.ragged_line(-half, half, lambda x: 10.8 + 0.3 * x)
    piece.prism("rubble", [(-half, floor)] + back + [(half, floor)], half - thick, half)
    piece.loose_top(back, thick, center_y=half - thick / 2.0)

    for side, height_at in ((-1, lambda y: 8.4 + 0.4 * y), (1, lambda y: 11.0 - 0.2 * y)):
        line = piece.ragged_line(-half + thick, half - thick, height_at)
        piece.prism("rubble", [(-half + thick, floor)] + line + [(half - thick, floor)], *sorted((side * half, side * (half - thick))), axis="X")
        low, high = sorted((side * half, side * (half - thick)))
        piece.solid((low, -half, floor), (high, half, 8.2 if side < 0 else 10.6))
        piece.quoins(side * half, -side, -half - 0.02, 0.5, 2.0, 9.0)
        piece.quoins(side * half, -side, half - 0.48, 0.5, 2.0, 9.6)
        piece.proud_stones(-half, half, 2.0, 6.0, side * half, 22, side)

    for index in range(9):
        piece.block("flag", (-2.0 + 2.0 * (index % 3), -2.0 + 2.0 * (index // 3), floor), (1.94, 1.94, 0.12), (0, 0, piece.random.uniform(-1, 1)), 0.03, 0.02)

    arrow_slit(piece, 0.0, -half, 3.0)
    piece.solid((-half, -half, SINK), (half, half, floor + 0.05))
    piece.solid((-half, half - thick, floor), (half, half, 10.6))
    piece.solid((-half, -half, floor), (-0.9, -half + thick, 10.4))
    piece.solid((0.9, -half, floor), (half, -half + thick, 9.6))
    piece.solid((-0.95, -half, floor + 3.2), (0.95, -half + thick, 10.0))


def keep(piece: Piece) -> None:
    """The landmark: a great square keep torn open from the crown down, seen from the fields."""
    half, waist = 5.0, 12.0
    piece.prism("rubble", [(-half - 0.6, SINK), (-half - 0.6, 1.2), (-half, 2.8), (-half, waist), (half, waist), (half, 2.8), (half + 0.6, 1.2), (half + 0.6, SINK)], -half, half)
    crowns = (("Y", -1, lambda x: 24.0 - 0.9 * max(0.0, x)), ("X", -1, lambda y: 25.0), ("Y", 1, lambda x: 25.0 - 2.0 * max(0.0, x + 1.0)), ("X", 1, lambda y: 15.5 - 1.1 * y))

    for axis, way, crown in crowns:
        line = piece.ragged_line(-half, half, crown, 0.5)
        piece.prism("rubble", [(-half, waist)] + line + [(half, waist)], *sorted((way * half, way * (half - 1.3))), axis=axis)
        if axis == "Y":
            piece.loose_top(line, 1.3, center_y=way * (half - 0.65))
            piece.proud_stones(-half + 1, half - 1, 3.0, 20.0, way * half, 60, way)

    for corner_x, corner_y, crest in ((-1, -1, 26.5), (-1, 1, 26.0), (1, -1, 21.0), (1, 1, 12.5)):
        x, y = corner_x * (half - 0.35), corner_y * (half - 0.35)
        piece.block("rubble", (x, y, crest / 2.0 - 0.3), (2.1, 2.1, crest + 0.6), chamfer=0.12, shade=1.0)
        for band in (8.0, 15.0, crest - 0.8):
            if band < crest:
                piece.block("trim", (x, y, band), (2.35, 2.35, 0.36), chamfer=0.09)
        if crest > 22:
            for step in range(4):
                piece.block("rubble", (x + (0.8 if step & 1 else -0.8), y + (0.8 if step & 2 else -0.8), crest + 0.4), (0.8, 0.8, 1.2), chamfer=0.07)
        else:
            piece.scatter("rubble", 10, (0.8, 0.8), (0.5, 0.8), 0.4, (x, y, crest))

    for x, z in ((-2.4, 5.0), (2.2, 9.6), (-2.0, 13.6), (1.8, 17.4), (-2.6, 20.0)):
        window(piece, x, -half, z)

    piece.block("trim", (0, -half - 0.05, waist), (8.0, 0.3, 0.35), chamfer=0.06)
    piece.solid((-half, -half, SINK), (half, half, 14.0))


# ---------- gates ----------

def gatehouse(piece: Piece) -> None:
    """Passage between the two round towers: pointed arch at both ends, a guard room over it, battlements."""
    half, depth, top = 4.4, 2.6, 8.8
    opening = piece.arch_ring(4.4, 3.0, 0.78, -depth - 0.12, -depth + 0.5, 0.6)
    piece.arch_ring(4.4, 3.0, 0.78, depth - 0.5, depth + 0.12, 0.6)
    arched_wall(piece, -half, half, SINK, [(-half, top), (half, top)], opening, -depth, depth)
    piece.span("trim", (-half, -depth - 0.14, 7.0), (half, -depth + 0.1, 7.25))

    for x in range(-4, 5):
        piece.block("trim", (x * 0.95, -depth - 0.28, top - 0.5), (0.34, 0.7, 0.62), chamfer=0.1)

    piece.span("rubble", (-half, -depth - 0.6, top - 0.2), (half, -depth - 0.1, top + 0.9), 0.04)
    piece.span("rubble", (-half, depth - 0.45, top - 0.2), (half, depth, top + 0.7), 0.04)

    for index, height in enumerate((1.0, 0.95, 0.3, 1.0)):
        piece.span("rubble", (-3.9 + index * 2.1, -depth - 0.6, top + 0.8), (-2.7 + index * 2.1, -depth - 0.1, top + 0.9 + height), 0.06, 1.0, 0.03)

    shield(piece, (0.0, -depth - 0.1, 5.95), 0.85)

    for side in (-1, 1):
        piece.quoins(side * 2.2, side, -depth - 0.04, 0.6, 0.0, 3.0)
        piece.quoins(side * 2.2, side, depth - 0.56, 0.6, 0.0, 3.0)
        window(piece, side * 3.1, -depth, 5.0)
        piece.solid((side * 2.2, -depth, SINK), (side * half, depth, top))

    piece.proud_stones(-half, half, 5.4, 8.0, -depth, 10)
    piece.proud_stones(-half, half, 5.4, 8.0, depth, 14, 1)
    piece.solid((-2.4, -depth, 5.5), (2.4, depth, top))


def portcullis(piece: Piece) -> None:
    for index in range(9):
        x = -2.0 + index * 0.5
        piece.beam("iron", (x, 0, 0.18), (x, 0, 5.4), 0.12, shade=0.9)
        piece.lathe("iron", [(0.01, 0.0), (0.09, 0.24)], 4, (x, 0, 0))
    for row in range(8):
        piece.beam("iron", (-2.1, 0.06, 0.6 + row * 0.62), (2.1, 0.06, 0.6 + row * 0.62), 0.08, 0.1, shade=0.8)
    piece.solid((-2.2, -0.15, 0.0), (2.2, 0.15, 5.4))


def inner_gate(piece: Piece) -> None:
    """Gate at the head of the great stair, its top half gone on one side."""
    opening = piece.arch_ring(4.0, 2.7, 0.72, -0.95, 0.95, 0.55)
    line = piece.ragged_line(-4.4, 4.4, lambda x: 7.6 - 0.02 * (x + 4.4) ** 2)
    arched_wall(piece, -4.4, 4.4, SINK, line, opening, -0.8, 0.8)
    piece.loose_top(line, 1.5)
    shield(piece, (0.0, -0.95, 6.1), 0.7)

    for side in (-1, 1):
        piece.quoins(side * 2.0, side, -0.84, 1.68, 0.0, 2.7)
        piece.block("rubble", (side * 3.7, -0.95, 1.6), (0.9, 0.7, 4.6), chamfer=0.08, shade=1.0)
        piece.proud_stones(-4.4, 4.4, 5.6, 6.6, side * 0.8, 14, side)
        piece.solid((side * 2.0, -0.8, SINK), (side * 4.4, 0.8, 6.4))
    piece.solid((-2.1, -0.8, 5.1), (2.1, 0.8, 6.8))


# ---------- levels and stairs ----------

def terrace(piece: Piece, parapet: bool) -> None:
    """Retaining wall of the upper ward; its face is -Y, the fill is behind."""
    piece.prism("rubble", [(-0.75, SINK), (-0.75, 0.5), (-0.5, 1.0), (-0.4, STOREY - 0.2), (0.6, STOREY - 0.2), (0.6, SINK)], -2.0, 2.0, "X")

    for index in range(4):
        piece.block("trim", (-1.5 + index, 0.02, STOREY - 0.1), (0.98, 1.1, 0.26), (0, 0, piece.random.uniform(-1, 1)), 0.05, 0.02)
        if parapet and index != 2:
            piece.block("rubble", (-1.5 + index, -0.12, STOREY + 0.36), (0.94, 0.5, piece.random.uniform(0.55, 0.85)), (0, piece.random.uniform(-3, 3), piece.random.uniform(-4, 4)), 0.06, 0.04)

    piece.block("rubble", (-2.0, -0.62, 1.2), (0.7, 0.7, 3.0), chamfer=0.1, shade=1.0)
    piece.proud_stones(-1.6, 2.0, 0.9, 2.7, -0.45, 10)
    piece.solid((-2.0, -0.5, SINK), (2.0, 0.6, STOREY))
    if parapet:
        piece.solid((-2.0, -0.4, STOREY), (0.0, 0.15, STOREY + 0.6))


def stairs(piece: Piece, width: float, cheeks: bool) -> None:
    """Flight up toward +Y, worn and uneven; solid underneath; walked on as a ramp."""
    front, half = -FLIGHT / 2.0, width / 2.0
    stones = max(2, round(width / 1.1))

    for step in range(STEPS):
        top, y = (step + 1) * STOREY / STEPS, front + step * TREAD
        cuts = [-half] + sorted(-half + width * (index + piece.random.uniform(-0.2, 0.2)) / stones for index in range(1, stones)) + [half]
        for left, right in zip(cuts, cuts[1:]):
            piece.block("trim", ((left + right) / 2.0, y + 0.24, top - 0.13 + piece.random.uniform(-0.02, 0.0)), (right - left - 0.02, 0.5, 0.26), (piece.random.uniform(-1, 1), piece.random.uniform(-1, 1), 0), 0.05, 0.015)

    piece.prism("rubble", [(front, SINK), (front, 0.0), (front + FLIGHT, STOREY - 0.2), (front + FLIGHT, SINK)], -half + 0.02, half - 0.02, "X")
    # the ramp runs a little over the nosings: feet sink less than half a step
    piece.hull([(x, y, z) for x in (-half, half) for y, z in ((front - 0.12, SINK), (front - 0.12, 0.0), (front + FLIGHT, STOREY + 0.05), (front + FLIGHT, SINK))])

    for way in (-1, 1) if cheeks else ():
        cheek(piece, way * (half + 0.3), front)


def cheek(piece: Piece, x: float, front: float) -> None:
    """Side wall of the great stair, with its coping and a newel at the foot."""
    run = FLIGHT + 0.5
    piece.prism("rubble", [(front - 0.5, SINK), (front - 0.5, 0.75), (front + FLIGHT, STOREY + 0.7), (front + FLIGHT, SINK)], x - 0.3, x + 0.3, "X")

    for index in range(6):
        along = (index + 0.5) / 6
        piece.block("trim", (x, front - 0.5 + along * run, 0.83 + along * (STOREY - 0.05)), (0.78, 1.05, 0.2), (28.5, 0, 0), 0.05, 0.02)

    piece.block("trim", (x, front - 0.7, 0.6), (0.95, 0.95, 1.9), chamfer=0.1)
    piece.lathe("trim", [(0.4, 0), (0.5, 0.25), (0.3, 0.6), (0.02, 0.75)], 8, (x, front - 0.7, 1.55))
    piece.hull([(x + a, y, z) for a in (-0.3, 0.3) for y, z in ((front - 0.5, SINK), (front - 0.5, 0.8), (front + FLIGHT, STOREY + 0.75), (front + FLIGHT, SINK))])
    piece.solid((x - 0.45, front - 1.15, 0), (x + 0.45, front - 0.25, 1.6))


def stair_base(piece: Piece, length: float) -> None:
    """Solid under a landing or under the second flight of a wall stair."""
    piece.span("rubble", (-1.1, -length / 2.0, SINK), (1.1, length / 2.0, STOREY - 0.02), 0.03)
    piece.block("trim", (0, 0, STOREY - 0.06), (2.26, length, 0.14), chamfer=0.04)
    piece.solid((-1.1, -length / 2.0, SINK), (1.1, length / 2.0, STOREY + 0.02))


def paving_rows(piece: Piece, low: float, high: float) -> list:
    """Uneven cuts of a stretch, none thinner than 0.4 m."""
    cuts = [0.0]

    while cuts[-1] < 4.0:
        step = piece.random.uniform(low, high)
        cuts.append(4.0 if 4.0 - cuts[-1] - step < 0.45 else cuts[-1] + step)

    return [(a - 2.0, b - 2.0) for a, b in zip(cuts, cuts[1:])]


def floor_tile(piece: Piece, loss: float, wild: float) -> None:
    """4 x 4 m of old paving: every slab is its own stone, some sunk, some gone, earth in between."""
    piece.prism("soil", [(-2, -2), (2, -2), (2, 2), (-2, 2)], -0.5, 0.02, "Z")
    slabs = [(x, y) for y in paving_rows(piece, 0.62, 0.95) for x in paving_rows(piece, 0.6, 1.25)]

    for (left, right), (low, high) in slabs:
        if piece.random.random() < loss:
            tuft(piece, 5, 0.3, 0.3, ((left + right) / 2.0, (low + high) / 2.0))
            continue
        tilt = [piece.random.uniform(-wild, wild) for _ in range(3)]
        piece.block("flag", ((left + right) / 2.0, (low + high) / 2.0, piece.random.uniform(-0.02, 0.015)), (right - left - 0.05, high - low - 0.05, 0.16), tilt, 0.035, 0.025)

    piece.solid((-2, -2, -0.5), (2, 2, 0.07))


def floor_wild(piece: Piece) -> None:
    """Where the paving is gone: beaten earth, pebbles, a few sunken slabs."""
    piece.prism("soil", [(-2, -2), (2, -2), (2, 2), (-2, 2)], -0.5, 0.03, "Z")

    for _ in range(7):
        piece.block("flag", (piece.random.uniform(-1.6, 1.6), piece.random.uniform(-1.6, 1.6), 0.0), (piece.random.uniform(0.4, 0.9), piece.random.uniform(0.4, 0.8), 0.14), (piece.random.uniform(-5, 5), piece.random.uniform(-5, 5), piece.random.uniform(0, 90)), 0.04, 0.04)

    for _ in range(9):
        tuft(piece, 6, 0.35, 0.34, (piece.random.uniform(-1.7, 1.7), piece.random.uniform(-1.7, 1.7)))

    piece.scatter("rubble", 16, (1.9, 1.9), (0.08, 0.2))
    piece.solid((-2, -2, -0.5), (2, 2, 0.05))


PIECES = {
    "curtain_a": lambda p: curtain(p, (0.95, 0.95), False),
    "curtain_b": lambda p: curtain(p, (0.95, 0.35), True),
    "curtain_c": lambda p: curtain(p, (0.0, 0.9), False),
    "curtain_fallen": lambda p: broken_wall(p, lambda x: 4.5 - x * 1.05, 1.2),
    "curtain_stub": lambda p: broken_wall(p, lambda x: 1.5 + 0.5 * math.sin(x * 1.7), 1.15),
    "tower_round": tower_round,
    "tower_round_broken": tower_round_broken,
    "tower_open": tower_open,
    "keep": keep,
    "gatehouse": gatehouse,
    "portcullis": portcullis,
    "inner_gate": inner_gate,
    "terrace": lambda p: terrace(p, False),
    "terrace_parapet": lambda p: terrace(p, True),
    "stairs_wide": lambda p: stairs(p, 6.0, True),
    "stairs_narrow": lambda p: stairs(p, 2.2, False),
    "stair_base": lambda p: stair_base(p, FLIGHT),
    "stair_landing": lambda p: stair_base(p, 2.2),
    "floor_a": lambda p: floor_tile(p, 0.04, 0.8),
    "floor_b": lambda p: floor_tile(p, 0.1, 1.6),
    "floor_worn": lambda p: floor_tile(p, 0.42, 3.5),
    "floor_wild": floor_wild,
    **HALL,
    **DRESSING,
}


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for piece_name, build in PIECES.items():
        piece = Piece(piece_name)
        build(piece)
        piece.finish(slots)

    export_kit("castle_kit.glb")
