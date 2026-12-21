"""Light modular pieces of the living armours' keep (the knight's dungeon, boss_2): art/dungeons/keep_kit.glb.

Same rules as build_dungeon_kit.py (one node per piece, slots by name, -Y is Godot +Z, the outer side of a wall), but
drawn by the thousand (KeepRooms, a MultiMesh per room and piece): a square of floor or a bay of wall costs a tenth to a
third of the castle kit's. No collision here, KeepRooms makes its own boxes and ramps. Sizes: a square is 4 m, a storey
3.2 m. Floors stand on the middle of their square, walls on the middle of their edge, the stair climbs one storey over
4 m toward +Y and is stretched to its run. Measures are the Claude's.

Usage (Colab, ferramentas/colab/blender.sh, no packs):
  blender -b --factory-startup -P tools_src/build_dungeon_kit_keep.py
"""

import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))

from dungeon_masonry import SINK, Piece, export_kit  # noqa: E402

STOREY = 3.2
THICK = 0.35  # half the thickness of a wall
SLAB = 0.45
STEPS = 10
INLAY = (24.0, 40.0, 7.6)  # the arena's pit: width, depth, radius of its corners


def paving(piece: Piece, columns: int, rows: int, material: str, loose: float) -> None:
    """A slab of soil with flat stones on it, each its own tint and tilt."""
    piece.prism("soil", [(-2, -2), (2, -2), (2, 2), (-2, 2)], -SLAB, -0.02, "Z")
    deep = 4.0 / rows

    for row in range(rows):
        cuts = [-2.0] + [-2.0 + 4.0 * (index + piece.random.uniform(-0.22, 0.22)) / columns for index in range(1, columns)] + [2.0]
        y = -2.0 + deep * (row + 0.5)
        for left, right in zip(cuts, cuts[1:]):
            tilt = [piece.random.uniform(-loose, loose) for _ in range(2)]
            piece.block(material, ((left + right) / 2.0, y, -0.05), (right - left - 0.04, deep - 0.04, 0.1), (*tilt, 0), 0.0)


def floor_corner(piece: Piece) -> None:
    """Half a square: the corner of a tower, cut from +X -Y to -X +Y; what is left lies toward -X -Y."""
    outline = [(-2, -2), (2, -2), (-2, 2)]
    piece.prism("soil", outline, -SLAB, -0.02, "Z")
    piece.prism("flag", [(-1.98, -1.98), (-0.1, -1.98), (-0.1, -0.1), (-1.98, -0.1)], -0.1, 0.0, "Z", 0.95)
    piece.prism("flag", [(-0.06, -1.98), (1.9, -1.98), (-0.06, -0.06)], -0.1, 0.0, "Z", 1.05)
    piece.prism("flag", [(-1.98, -0.06), (-0.06, -0.06), (-1.98, 1.9)], -0.1, 0.0, "Z", 0.88)


def floor_hole(piece: Piece) -> None:
    """A square whose middle fell in: 3 m open, half a metre of crooked slabs left round it."""
    for side in (-1, 1):
        for low, high, across in ((-2.0, 0.1, True), (0.1, 2.0, True), (-1.5, 0.2, False), (0.2, 1.5, False)):
            near, far = sorted((side * (1.5 + piece.random.uniform(-0.08, 0.0)), side * 2.0))
            spot = ((low + 0.02, near, -SLAB), (high - 0.02, far, 0.0)) if across else ((near, low + 0.02, -SLAB), (far, high - 0.02, 0.0))
            piece.span("flag", *spot, 0.0, piece.random.uniform(0.8, 1.05))


def plank_floor(piece: Piece) -> None:
    piece.prism("wood", [(-2, -2), (2, -2), (2, 2), (-2, 2)], -SLAB, -0.08, "Z", 0.6)

    for index in range(8):
        low, high = piece.random.choice([(-2.0, 2.0), (-2.0, 0.4), (-0.7, 2.0)])
        x = -1.75 + index * 0.5
        piece.span("plank", (x - 0.24, low + 0.01, -0.09), (x + 0.24, high - 0.01, piece.random.uniform(-0.015, 0.0)), 0.0, piece.random.uniform(0.75, 1.05))
        if high - low < 4.0:
            rest = (-2.0, low) if low > -2.0 else (high, 2.0)
            piece.span("plank", (x - 0.24, rest[0] + 0.02, -0.09), (x + 0.24, rest[1] - 0.02, 0.0), 0.0, piece.random.uniform(0.75, 1.05))


def slate_roof(piece: Piece) -> None:
    """A low roof walked on: courses of slate lapped over each other, their edges crooked."""
    piece.prism("wood", [(-2, -2), (2, -2), (2, 2), (-2, 2)], -SLAB, -0.1, "Z", 0.6)

    for row in range(7):
        y = -1.72 + row * 0.572
        for column in range(6):
            x = -1.67 + column * 0.667 + (0.12 if row % 2 else -0.12) * (0 < column < 5)
            piece.block("slate", (x, y, -0.04), (0.63, 0.66, 0.05), (4.0 + piece.random.uniform(-1, 1), piece.random.uniform(-1.2, 1.2), piece.random.uniform(-2, 2)), 0.0)


def wall(piece: Piece, has_slit: bool) -> None:
    """One storey of curtain: coursed rubble, a dressed foot and coping, a pilaster at one end."""
    piece.prism("rubble", [(-THICK - 0.12, SINK), (-THICK - 0.12, 0.45), (-THICK, 0.6), (-THICK, STOREY), (THICK, STOREY), (THICK, SINK)], -2.0, 2.0, "X")
    piece.span("trim", (-2.35, -THICK - 0.22, SINK), (-1.65, THICK + 0.16, STOREY + 0.32), 0.05)

    for index in range(3):
        left = -1.62 + index * 1.21
        piece.block("trim", (left + 0.6, 0, STOREY + 0.1), (1.17, 0.92, 0.22), (0, piece.random.uniform(-1, 1), piece.random.uniform(-1, 1)), 0.0)

    for side in (-1, 1):
        piece.proud_stones(-1.5, 1.9, 0.8, 2.9, side * THICK, 4, side)

    if has_slit:
        for side in (-1, 1):
            piece.span("dark", (-0.12, side * THICK - 0.02, 1.2), (0.12, side * THICK + 0.02, 2.4), 0.0)
            piece.span("trim", (-0.42, side * (THICK + 0.05) - 0.05, 1.0), (0.42, side * (THICK + 0.05) + 0.05, 1.2), 0.0)
            piece.span("trim", (-0.34, side * (THICK + 0.05) - 0.05, 2.4), (0.34, side * (THICK + 0.05) + 0.05, 2.62), 0.0)


def parapet(piece: Piece) -> None:
    """Breast-high with merlons: one sees over it, no one jumps it (the hero's jump is 1.1 m)."""
    piece.span("rubble", (-2.0, -0.28, SINK), (2.0, 0.28, 1.2), 0.0)
    piece.span("trim", (-2.02, -0.34, 1.2), (2.02, 0.34, 1.36), 0.0)

    for x in (-1.35, 1.05):
        piece.block("rubble", (x, 0, 1.68), (1.0, 0.5, 0.64), (0, 0, piece.random.uniform(-2, 2)), 0.05, 0.02)


def footing(piece: Piece) -> None:
    """A storey of the mass under a floor, seen from outside: battered rubble with a string course."""
    piece.prism("rubble", [(0.3, 0.0), (-0.12, 0.0), (-0.02, STOREY), (0.3, STOREY)], -2.0, 2.0, "X")
    piece.span("trim", (-2.0, -0.16, STOREY - 0.62), (2.0, 0.1, STOREY - 0.44), 0.0)
    piece.proud_stones(-1.8, 1.8, 0.4, 2.3, -0.08, 5)


def timber_wall(piece: Piece, has_window: bool) -> None:
    """A storey of a house: stone sill, posts and a brace, boards between."""
    piece.span("rubble", (-2.0, -0.26, SINK), (2.0, 0.26, 0.7), 0.0)
    boards = [index for index in range(9) if not (has_window and index in (4, 5))]

    for index in boards:
        x = -1.78 + index * 0.445
        piece.span("plank", (x - 0.215, -0.07, 0.7), (x + 0.215, 0.07, STOREY - piece.random.uniform(0.0, 0.12)), 0.0, piece.random.uniform(0.7, 1.0))

    if has_window:
        piece.span("plank", (-0.2, -0.07, 0.7), (0.66, 0.07, 1.35), 0.0, 0.85)
        piece.span("plank", (-0.2, -0.07, 2.35), (0.66, 0.07, STOREY - 0.05), 0.0, 0.8)
        for x in (-0.24, 0.23, 0.7):
            piece.beam("wood", (x, 0, 1.3), (x, 0, 2.4), 0.1, 0.2, 0.7, 0.0)

    for x in (-1.98, 1.98):
        piece.beam("wood", (x, 0, 0.7), (x, 0, STOREY), 0.24, 0.32, 0.75, 0.0)

    for height in (0.78, STOREY - 0.12):
        piece.beam("wood", (-2.0, 0, height), (2.0, 0, height), 0.22, 0.3, 0.7, 0.0)

    for side in (-0.12, 0.12):
        piece.beam("wood", (-1.8, side, 0.9), (-0.45, side, STOREY - 0.25), 0.16, 0.06, 0.65, 0.0)


def timber_door(piece: Piece) -> None:
    """The way through a house wall: 2.6 m clear between two short boarded cheeks."""
    for side in (-1, 1):
        piece.span("rubble", (min(side * 1.42, side * 2.0), -0.26, SINK), (max(side * 1.42, side * 2.0), 0.26, 0.7), 0.0)
        piece.span("plank", (min(side * 1.42, side * 2.0), -0.07, 0.7), (max(side * 1.42, side * 2.0), 0.07, STOREY), 0.0, 0.8)
        piece.beam("wood", (side * 1.4, 0, 0.0), (side * 1.4, 0, STOREY), 0.26, 0.36, 0.75, 0.0)

    piece.beam("wood", (-2.0, 0, STOREY - 0.16), (2.0, 0, STOREY - 0.16), 0.32, 0.36, 0.7, 0.0)


def stair(piece: Piece) -> None:
    """One storey over 4 m, 3.9 m wide, worn steps over a solid ramp."""
    tread, rise = 4.0 / STEPS, STOREY / STEPS
    piece.prism("rubble", [(-2.0, SINK), (-2.0, 0.0), (2.0, STOREY - 0.3), (2.0, SINK)], -1.95, 1.95, "X")

    for step in range(STEPS):
        y, top = -2.0 + tread * step, rise * (step + 1)
        cut = piece.random.uniform(-0.7, 0.7)
        for left, right in ((-1.95, cut), (cut, 1.95)):
            piece.block("trim", ((left + right) / 2.0, y + tread / 2.0 + 0.02, top - rise / 2.0), (right - left - 0.03, tread + 0.05, rise), (0, piece.random.uniform(-0.5, 0.5), 0), 0.0)


def pit_ring(width: float, depth: float, radius: float, sides: int = 7) -> list:
    corners = [(width / 2.0 - radius, depth / 2.0 - radius, 0), (radius - width / 2.0, depth / 2.0 - radius, 90), (radius - width / 2.0, radius - depth / 2.0, 180), (width / 2.0 - radius, radius - depth / 2.0, 270)]
    angles = [(x, y, math.radians(start + 90.0 * index / (sides - 1))) for x, y, start in corners for index in range(sides)]

    return [(x + radius * math.cos(angle), y + radius * math.sin(angle)) for x, y, angle in angles]


def arena_inlay(piece: Piece) -> None:
    """The pit of the arena drawn on its flat floor: dark stone in rings, a pale kerb round it. Two fingers high."""
    width, depth, radius = INLAY
    outer, inner = pit_ring(width, depth, radius), pit_ring(width - 1.6, depth - 1.6, radius - 0.8)
    count = len(outer)

    for index in range(count):
        after = (index + 1) % count
        piece.prism("trim", [outer[index], outer[after], inner[after], inner[index]], -0.1, 0.03, "Z", piece.random.uniform(0.8, 1.05))

    piece.prism("rock", inner, -0.1, 0.015, "Z", 0.8)

    for ring, shade in enumerate((0.55, 0.95, 0.6, 0.9)):
        inset = 3.0 + ring * 2.2
        shape = pit_ring(width - inset, depth - inset, max(0.6, radius - inset / 2.0))
        piece.prism("rock", shape, -0.1, 0.018 + ring * 0.003, "Z", shade)


PIECES = {
    "keep_floor_a": lambda p: paving(p, 4, 4, "flag", 0.6),
    "keep_floor_b": lambda p: paving(p, 3, 5, "flag", 0.9),
    "keep_floor_c": lambda p: paving(p, 5, 3, "flag", 0.6),
    "keep_floor_corner": floor_corner,
    "keep_floor_hole": floor_hole,
    "keep_plank": plank_floor,
    "keep_slate": slate_roof,
    "keep_wall_a": lambda p: wall(p, False),
    "keep_wall_b": lambda p: wall(p, True),
    "keep_parapet": parapet,
    "keep_footing": footing,
    "keep_timber_a": lambda p: timber_wall(p, False),
    "keep_timber_b": lambda p: timber_wall(p, True),
    "keep_door": timber_door,
    "keep_stair": stair,
    "keep_inlay": arena_inlay,
}


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for piece_name, build in PIECES.items():
        shaped = Piece(piece_name)
        build(shaped)
        shaped.finish(slots, 0.0)

    export_kit("keep_kit.glb")
