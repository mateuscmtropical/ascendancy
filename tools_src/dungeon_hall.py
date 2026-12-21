"""Pieces of the roofless great hall of the ruined castle (see build_dungeon_kit.py): walls, window, portal, columns."""

import math

from mathutils import Matrix

from dungeon_dressing import tuft
from dungeon_masonry import SINK, Piece, arched_wall, shield, window

HALL_TOP = 10.6
WINDOW = (2.1, 1.6, 6.4)  # wide, sill, spring: tall lights cut by a transom
HALL_HALF = 0.6
HALL_FOOT = -3.6  # the hall stands on the upper ward: its walls go down to the field


def floor_hall(piece: Piece, loss: float) -> None:
    """Floor of the great hall: square slabs in two tones."""
    piece.prism("soil", [(-2, -2), (2, -2), (2, 2), (-2, 2)], -0.5, 0.02, "Z")

    for index in range(16):
        column, row = index % 4, index // 4
        if piece.random.random() < loss:
            # where a slab is gone: its broken half sunk in the earth, chips and a few weeds
            middle = (-1.5 + column, -1.5 + row)
            piece.block("flag", (middle[0] + piece.random.uniform(-0.2, 0.2), middle[1] + piece.random.uniform(-0.2, 0.2), -0.06), (0.55, 0.4, 0.14), (piece.random.uniform(-6, 6), piece.random.uniform(-6, 6), piece.random.uniform(0, 90)), 0.03, 0.03, 0.8)
            piece.scatter("flag", 6, (0.4, 0.4), (0.06, 0.14), center=(middle[0], middle[1], -0.02))
            tuft(piece, 4, 0.35, 0.22, middle)
            continue
        shade = (0.62 if (column + row) % 2 else 1.0) * piece.random.uniform(0.92, 1.06)
        piece.block("flag", (-1.5 + column, -1.5 + row, piece.random.uniform(-0.015, 0.01)), (0.97, 0.97, 0.16), (piece.random.uniform(-0.8, 0.8), piece.random.uniform(-0.8, 0.8), 0), 0.03, 0.012, shade)

    piece.solid((-2, -2, -0.5), (2, 2, 0.07))


def floor_rosette(piece: Piece) -> None:
    """Round medallion in the middle of the arena, 12 m across: rings of wedges around a star."""
    rings = ((0.9, 1.9, 8), (1.95, 3.1, 16), (3.15, 3.45, 24), (3.5, 5.2, 24), (5.25, 6.0, 32))
    wedges = [(number, inner, outer, count, index) for number, (inner, outer, count) in enumerate(rings) for index in range(count)]

    for number, inner, outer, count, index in wedges:
        if piece.random.random() < 0.05 * number:
            continue
        low, high = math.tau * index / count + 0.02 / outer, math.tau * (index + 1) / count - 0.02 / outer
        outline = [(radius * math.cos(angle), radius * math.sin(angle)) for radius, angle in ((inner, low), (outer, low), (outer, high), (inner, high))]
        dark = number in (2, 4) or (index % 2 and number != 3)
        metal = number == 2 and index % 5  # a ring of old brass, some of it gone
        piece.prism("gold" if metal else "flag", outline, -0.1, 0.11 + piece.random.uniform(-0.012, 0.008), "Z", shade=(1.0 if metal else 0.45 if dark else 1.25) * piece.random.uniform(0.93, 1.05))

    star = [((0.86 if index % 2 == 0 else 0.4) * math.cos(math.tau * index / 16), (0.86 if index % 2 == 0 else 0.4) * math.sin(math.tau * index / 16)) for index in range(16)]
    piece.prism("gold", star, 0.0, 0.12, "Z")
    piece.lathe("flag", [(0.87, 0.0), (0.87, 0.105)], 16, shade=0.5)


def carpet(piece: Piece) -> None:
    """4 m of the old red runner to the throne: wavy, frayed, with gold borders and holes worn through."""
    columns, rows, half = 8, 10, 1.15
    edges = [(piece.random.uniform(0.0, 0.16), piece.random.uniform(0.0, 0.16)) for _ in range(rows + 1)]
    gone = {(piece.random.randrange(rows), piece.random.choice((0, 1, 6, 7))) for _ in range(9)}

    def spot(row: int, column: int) -> tuple:
        left, right = edges[row]
        share = column / columns
        return (-half + left + share * (2 * half - left - right), -2.0 + 4.0 * row / rows, 0.125 + 0.018 * math.sin(row * 1.7 + column) + 0.012 * math.sin(column * 2.3))

    for row, column in ((row, column) for row in range(rows) for column in range(columns) if (row, column) not in gone):
        corners = [spot(row, column), spot(row, column + 1), spot(row + 1, column + 1), spot(row + 1, column)]
        piece.add("gold" if column in (1, 6) else "cloth", corners, [(0, 1, 2, 3)], piece.random.uniform(0.85, 1.0) if column not in (1, 6) else 0.8)


def tracery(piece: Piece, width: float, sill: float, spring: float, point: float, lights: int, bar: float) -> None:
    """Stone bars of a gothic window: mullions, a small pointed arch over each light and a ring above."""
    half, each = width / 2.0, width / lights
    rise = math.sqrt((width * point) ** 2 - (width * point - half) ** 2)
    radius, center = width * 0.17, spring + rise * 0.56

    for index in range(1, lights):
        piece.beam("trim", (-half + index * each, 0, sill), (-half + index * each, 0, spring), bar, bar * 1.6, shade=1.0)

    for index in range(lights * 2):
        middle, side = -half + (index // 2 + 0.5) * each, -1 if index % 2 else 1
        curve = [(middle + side * (each * math.cos(math.radians(15 * step)) - each / 2.0), 0.0, spring + each * math.sin(math.radians(15 * step))) for step in range(5)]
        for start, end in zip(curve, curve[1:]):
            piece.beam("trim", start, end, bar, bar * 1.5, shade=1.0)

    ring = [(radius * math.cos(math.tau * index / 14), 0.0, center + radius * math.sin(math.tau * index / 14)) for index in range(15)]
    for start, end in zip(ring, ring[1:]):
        piece.beam("trim", start, end, bar, bar * 1.5, shade=1.0)
    for index in range(4):
        angle = math.tau * index / 4 + 0.785
        piece.beam("trim", (0, 0, center), (radius * math.cos(angle), 0, center + radius * math.sin(angle)), bar * 0.8, bar, shade=1.0)


def hall_wall(piece: Piece, height_at, glazed: bool, has_window: bool = True) -> None:
    """One bay of the great hall: pointed window, engaged shaft inside (+Y), stepped buttress outside (-Y)."""
    half = HALL_HALF
    line = piece.ragged_line(-2.0, 2.0, height_at)

    if has_window:
        piece.prism("ashlar", [(-2, HALL_FOOT), (2, HALL_FOOT), (2, WINDOW[1]), (-2, WINDOW[1])], -half, half)
        opening = piece.arch_ring(WINDOW[0], WINDOW[2], 0.9, -half - 0.07, half + 0.07, 0.34, count=6)
        arched_wall(piece, -2.0, 2.0, WINDOW[1], line, opening, -half, half, "ashlar")
        piece.block("trim", (0, 0, WINDOW[1] - 0.04), (2.5, 1.4, 0.2), chamfer=0.05)

        for side in (-1, 1):  # dressed jambs, as tall as the light
            piece.quoins(side * WINDOW[0] / 2.0, side, -half - 0.04, half * 2.0, WINDOW[1], min(WINDOW[2], height_at(side * 1.5) - 0.4))
    else:
        piece.prism("ashlar", [(-2, HALL_FOOT)] + line + [(2, HALL_FOOT)], -half, half)
        piece.solid((-1.0, -half, 2.4), (1.0, half, height_at(0.0)))

    if glazed:
        tracery(piece, *WINDOW, 0.9, 2, 0.13)
        piece.beam("trim", (-WINDOW[0] / 2.0, 0, 4.2), (WINDOW[0] / 2.0, 0, 4.2), 0.16, 0.22, 1.0)

    piece.loose_top(line, half * 2.0, "ashlar")
    hall_bay_frame(piece, min(height_at(-2.0), 9.6), half)
    piece.solid((-2, -half, HALL_FOOT), (2, half, 2.4))

    for left in (-2.0, 1.05):
        piece.solid((left, -half, 2.3), (left + 0.95, half, max(2.6, height_at(left + 0.5))))


def hall_bay_frame(piece: Piece, top: float, half: float) -> None:
    shaft = top - 1.4
    piece.lathe("trim", [(0.46, 0.0), (0.46, 0.3), (0.36, 0.42), (0.28, 0.55), (0.27, shaft), (0.34, shaft + 0.12), (0.5, shaft + 0.6), (0.5, shaft + 0.75)], 8, (-2.0, half + 0.08, 0.0), turn=0.39)
    piece.span("trim", (-2, half - 0.02, 1.9), (2, half + 0.1, 2.1))
    outline = [(-half - 1.3, HALL_FOOT), (-half - 1.3, 0.4), (-half - 0.9, 1.3), (-half - 0.9, 4.2), (-half - 0.45, 5.2), (-half - 0.45, top - 1.0), (-half + 0.05, top - 0.3), (-half + 0.05, HALL_FOOT)]
    piece.prism("ashlar", outline, -2.45, -1.55, "X")
    piece.block("trim", (-2.0, -half - 1.1, 0.85), (1.04, 0.95, 0.2), (65, 0, 0), 0.04)
    piece.solid((-2.45, -half - 1.1, HALL_FOOT), (-1.55, -half, 4.4))


def great_window(piece: Piece) -> None:
    """End wall of the hall: the empty window still stands against the sky, the gable broken on one side."""
    half, depth = 7.0, 0.75
    opening = piece.arch_ring(7.4, 8.2, 0.82, -depth - 0.1, depth + 0.1, 0.62, count=13)
    line = piece.ragged_line(-half, half, lambda x: (19.0 - 0.62 * abs(x + 0.6)) if x < 2.4 else 16.6 - 0.75 * (x - 2.4), 0.5)
    piece.prism("ashlar", [(-half, HALL_FOOT), (half, HALL_FOOT), (half, 2.6), (-half, 2.6)], -depth, depth)
    arched_wall(piece, -half, half, 2.6, line, opening, -depth, depth, "ashlar")
    piece.loose_top(line, depth * 2.0, "ashlar")
    piece.block("trim", (0, 0, 2.6), (8.2, 1.8, 0.3), chamfer=0.08)
    tracery(piece, 7.4, 2.7, 8.2, 0.82, 4, 0.24)

    for side, top in ((-1, 15.0), (1, 10.0)):
        piece.quoins(side * 3.7, side, -depth - 0.04, depth * 2.0 + 0.04, 2.7, 8.2)
        outline = [(-depth - 2.0, HALL_FOOT), (-depth - 2.0, 2.0), (-depth - 1.3, 3.6), (-depth - 1.3, 8.0), (-depth - 0.6, 9.4), (-depth - 0.6, top - 1.4), (-depth + 0.1, top), (-depth + 0.1, HALL_FOOT)]
        piece.prism("ashlar", outline, side * 5.6 - 0.65, side * 5.6 + 0.65, "X")

    piece.lathe("trim", [(0.8, 0), (0.8, 0.5), (0.55, 0.7), (0.5, 2.0), (0.7, 2.2), (0.02, 4.6)], 8, (-5.6, -depth - 0.2, 14.4), turn=0.39)
    piece.proud_stones(-half, half, -2.5, 2.2, -depth, 16, material="ashlar")
    piece.solid((-half, -depth, HALL_FOOT), (half, depth, 2.7))
    piece.solid((-half, -depth, 2.6), (-3.7, depth, 15.0))
    piece.solid((3.7, -depth, 2.6), (half, depth, 12.0))


def hall_front(piece: Piece) -> None:
    """Front of the hall with the portal of the arena: two orders of arch, half the gable gone."""
    half, depth = 7.0, 0.9
    opening = piece.arch_ring(4.4, 3.6, 0.8, -depth - 0.02, depth + 0.1, 0.5, count=11)
    piece.arch_ring(5.5, 3.6, 0.78, -depth - 0.42, -depth + 0.2, 0.5, count=11, missing=((1, 7), (1, 8)))
    line = piece.ragged_line(-half, half, lambda x: 12.4 - 0.5 * abs(x + 1.5) - (2.0 if x > 3.6 else 0.0), 0.45)
    arched_wall(piece, -half, half, SINK, line, opening, -depth, depth, "ashlar")
    piece.loose_top(line, depth * 2.0, "ashlar")
    piece.span("trim", (-half, -depth - 0.2, 8.3), (half, -depth + 0.1, 8.6))

    for side in (-1, 1):
        piece.quoins(side * 2.2, side, -depth - 0.02, depth * 2.0 + 0.1, 0.0, 3.6)
        for x in (2.75, 3.3):
            piece.lathe("trim", [(0.3, 0), (0.3, 0.3), (0.19, 0.42), (0.18, 3.2), (0.3, 3.5), (0.3, 3.7)], 8, (side * x, -depth - 0.24, 0.0))
        piece.prism("ashlar", [(-depth - 1.2, SINK), (-depth - 1.2, 3.4), (-depth - 0.7, 4.6), (-depth - 0.7, 7.4), (-depth + 0.1, 8.6), (-depth + 0.1, SINK)], side * 5.6 - 0.6, side * 5.6 + 0.6, "X")
        piece.solid((side * 2.2, -depth, SINK), (side * half, depth, 8.6))
        piece.solid((side * 5.0, -depth - 1.2, SINK), (side * 6.2, -depth, 4.0))

    window(piece, -4.2, -depth, 9.0)
    shield(piece, (0.0, -depth - 0.12, 9.9), 1.2)
    piece.proud_stones(-half, half, 8.8, 10.2, -depth, 12, material="ashlar")
    piece.solid((-2.4, -depth, 6.7), (2.4, depth, 10.5))


def column(piece: Piece, height: float, broken: bool) -> None:
    piece.block("trim", (0, 0, 0.16), (1.7, 1.7, 0.36), chamfer=0.07)
    piece.lathe("trim", [(0.8, 0.3), (0.8, 0.5), (0.66, 0.62), (0.7, 0.75), (0.58, 0.9)], 12)
    piece.lathe("trim", [(0.52, 0.85), (0.5, height)], 12, ragged=1.1 if broken else 0.0)

    for index in range(4):
        angle = math.tau * index / 4 + 0.785
        shaft = height - (piece.random.uniform(0.3, 1.2) if broken else 0.0)
        piece.lathe("trim", [(0.2, 0.85), (0.19, shaft)], 8, (0.5 * math.cos(angle), 0.5 * math.sin(angle), 0.0), ragged=0.3 if broken else 0.0)

    if broken:
        piece.scatter("trim", 9, (1.7, 1.7), (0.3, 0.6))
    else:
        capital(piece, height)

    piece.ring_solid(0.72, 0.0, height, 8)


def capital(piece: Piece, height: float) -> None:
    """Flared head of a column with the stumps of the ribs that sprang from it."""
    piece.lathe("trim", [(0.62, height - 0.1), (0.7, height + 0.1), (1.0, height + 0.65)], 12)
    piece.block("trim", (0, 0, height + 0.8), (2.0, 2.0, 0.32), chamfer=0.06)

    for side, step in ((-1, 0), (-1, 1), (-1, 2), (1, 0)):
        piece.block("trim", (side * (0.35 + step * 0.34), 0, height + 1.25 + step * 0.5), (0.8, 0.6, 0.6), (0, side * (22 + step * 12), 0), 0.05, 0.03)


def column_fallen(piece: Piece) -> None:
    x = -3.0

    for length in (1.3, 1.1, 1.4, 0.9):
        frame = Matrix.Translation((x, piece.random.uniform(-0.25, 0.25), 0.46)) @ Matrix.Rotation(math.radians(piece.random.uniform(-9, 9)), 4, "Z") @ Matrix.Rotation(math.pi / 2.0, 4, "Y") @ Matrix.Rotation(piece.random.uniform(0, 1), 4, "Z")
        piece.lathe("trim", [(0.5, 0.0), (0.54, 0.06), (0.54, length - 0.06), (0.5, length)], 12, frame=frame, shade=piece.random.uniform(0.85, 1.0))
        x += length + piece.random.uniform(0.08, 0.35)

    piece.block("trim", (x + 0.5, 0.2, 0.4), (1.3, 1.5, 0.5), (12, 58, 14), 0.08, 0.04)
    piece.scatter("trim", 12, (3.4, 1.2), (0.2, 0.45))
    piece.solid((-3.0, -0.5, 0), (2.6, 0.5, 0.95))


def rib_arch(piece: Piece, missing: tuple) -> None:
    """Great arch across the roofless chapel, on two piers."""
    width, spring = 9.6, 4.2
    piece.arch_ring(width, spring, 0.66, -0.4, 0.4, 0.62, count=12, missing=missing)

    for side in (-1, 1):
        x = side * (width / 2.0 + 0.3)
        piece.block("trim", (x, 0, 0.2), (1.1, 1.2, 0.5), chamfer=0.07)
        piece.span("ashlar", (x - 0.36, -0.42, SINK), (x + 0.36, 0.42, spring - 0.3), 0.06)
        piece.block("trim", (x, 0, spring - 0.15), (1.0, 1.1, 0.34), chamfer=0.07)
        piece.solid((x - 0.45, -0.5, 0), (x + 0.45, 0.5, spring))


HALL = {
    "hall_floor_a": lambda p: floor_hall(p, 0.02),
    "hall_floor_b": lambda p: floor_hall(p, 0.16),
    "floor_rosette": floor_rosette,
    "floor_carpet": carpet,
    "hall_wall_a": lambda p: hall_wall(p, lambda x: HALL_TOP, True),
    "hall_wall_b": lambda p: hall_wall(p, lambda x: 9.8 - 0.35 * x, False),
    "hall_wall_c": lambda p: hall_wall(p, lambda x: 6.2 - 1.3 * x, False, False),
    "hall_wall_plain": lambda p: hall_wall(p, lambda x: HALL_TOP - 0.3, False, False),
    "great_window": great_window,
    "hall_front": hall_front,
    "column": lambda p: column(p, 7.4, False),
    "column_broken": lambda p: column(p, 3.0, True),
    "column_fallen": column_fallen,
    "rib_arch": lambda p: rib_arch(p, ()),
    "rib_arch_broken": lambda p: rib_arch(p, ((1, 8), (1, 9), (1, 10), (1, 11), (-1, 11), (-1, 10))),
}
