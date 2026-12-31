"""The banner of the fourteen, for the kits of the living armours' shut castle: a long swallow-tailed cloth on a rod, its
foot torn, with the mark of the oath (a shield split by a sword) and a border sewn on it in pale thread.

The wall is y = 0 and -Y is the room; the rod is at z = 0 and the cloth hangs below it. Shapes and measures are the
Claude's.
"""

import math

from dungeon_masonry import Piece

HALF, LONG = 0.8, 3.75  # of the cloth: half its width, and how far down its tails come
NOTCH = 0.6  # how much higher the foot is at the middle than at the tails
HANG = 0.15  # from the wall to the rod
OVER = 0.07  # the cloth goes this far over the rod
SLEEVE = 0.3  # and below it takes this much to fall back in line
COLUMNS, ROWS = 26, 15
FINE = 0.09  # longest step of a seam, or it would leave the folds
SEAM = 0.012  # thread stands this proud of the cloth
EDGE, EDGE_WIDE = 0.09, 0.055
# The tears of each banner: where, how high above the foot they end, and how far they gape on each side.
TEARS = {
    "a": ((-0.56, 1.0, 0.05), (-0.2, 0.3, 0.035), (0.34, 0.55, 0.06)),
    "b": ((-0.38, 0.42, 0.05), (0.12, 0.26, 0.03), (0.6, 1.25, 0.055)),
}
SWORD = (("blade", (0.0, -1.06), (0.0, -2.5), 0.1, 0.085), ("point", (0.0, -2.5), (0.0, -2.68), 0.085, 0.0), ("guard", (-0.25, -1.0), (0.25, -1.0), 0.075, 0.075), ("grip", (0.0, -1.0), (0.0, -0.7), 0.05, 0.05), ("pommel", (0.0, -0.72), (0.0, -0.64), 0.0, 0.11), ("pommel", (0.0, -0.64), (0.0, -0.56), 0.11, 0.0))
HALF_SHIELD = ((0.12, -1.16), (0.54, -1.1), (0.54, -1.72), (0.34, -2.12), (0.12, -2.32), (0.12, -1.16))


def fold(x: float, z: float, lean: float) -> float:
    """How far out the cloth is at (x, z): over the rod at the top, then in folds that open towards the foot; lean moves
    them from banner to banner."""
    fall = min(max(-z / LONG, 0.0), 1.0)
    over_rod = 0.055 * max(0.0, 1.0 + z / SLEEVE)

    return -HANG - over_rod - (0.012 + 0.07 * fall) * math.sin(x * 8.4 + lean + 0.5 * math.sin(z * 1.15 + lean)) - 0.05 * math.sin(fall * math.pi)


def foot_at(x: float) -> float:
    return -(LONG - NOTCH * (1.0 - min(abs(x) / HALF, 1.0)))


def gape(tear: tuple, z: float) -> float:
    """How far from its line each side of a tear is at height z."""
    spot, tall, wide = tear
    above = z - foot_at(spot)

    return wide * max(0.0, 1.0 - above / tall)


def cloth(piece: Piece, tears: tuple, lean: float) -> None:
    """The cloth in strips between its tears, each narrower towards the foot, with a ragged hem."""
    lines = [None, *tears, None]
    edges = [-HALF, *(tear[0] for tear in tears), HALF]

    for strip in range(len(edges) - 1):
        left, right = edges[strip], edges[strip + 1]
        count = max(2, round(COLUMNS * (right - left) / (2.0 * HALF)))
        hem = [piece.random.uniform(-0.07, 0.05) for _ in range(count + 1)]
        points = []

        for row in range(ROWS + 1):
            for column in range(count + 1):
                x = left + (right - left) * column / count
                low = foot_at(x) + hem[column]
                z = OVER + (low - OVER) * row / ROWS
                from_left = gape(lines[strip], z) if lines[strip] else 0.0
                from_right = gape(lines[strip + 1], z) if lines[strip + 1] else 0.0
                at = left + from_left + (right - from_right - left - from_left) * column / count
                points.append((at, fold(at, z, lean) + 0.3 * (from_left + from_right), z))

        wide = count + 1
        faces = [(row * wide + column, (row + 1) * wide + column, (row + 1) * wide + column + 1, row * wide + column + 1) for row in range(ROWS) for column in range(count)]
        piece.add("cloth", points, faces, 1.0, smooth=True)


def seam(piece: Piece, start: tuple, end: tuple, wide: float, wide_end: float, lean: float, shade: float = 0.85, past: float = 0.0) -> None:
    """A strip of thread over the cloth from start to end, both (x, z), that follows the folds; past, how much longer it is
    at each end, to close a corner."""
    way = math.atan2(end[1] - start[1], end[0] - start[0])
    start = (start[0] - past * math.cos(way), start[1] - past * math.sin(way))
    away = (end[0] + past * math.cos(way) - start[0], end[1] + past * math.sin(way) - start[1])
    long = math.hypot(*away)
    side = (-away[1] / long, away[0] / long)
    count = max(1, math.ceil(long / FINE))
    points = []

    for step in range(count + 1):
        share = step / count
        reach = (wide + (wide_end - wide) * share) / 2.0

        for sign in (1.0, -1.0):
            x, z = start[0] + away[0] * share + side[0] * reach * sign, start[1] + away[1] * share + side[1] * reach * sign
            points.append((x, fold(x, z, lean) - SEAM, z))

    piece.add("canvas", points, [(step * 2, step * 2 + 1, step * 2 + 3, step * 2 + 2) for step in range(count)], shade)


def half_shield(piece: Piece, side: int, lean: float) -> None:
    """One side of the split shield, in outline; the left one is filled in too."""
    for one, two in zip(HALF_SHIELD, HALF_SHIELD[1:]):
        ends = (one, two) if side > 0 else (two, one)
        seam(piece, *((side * x, z) for x, z in ends), 0.06, 0.06, lean, 0.9, 0.026)

    if side > 0:
        return

    inner, outer = HALF_SHIELD[0][0], HALF_SHIELD[1:5]
    top, low = outer[0][1] - 0.04, outer[-1][1] + 0.05
    count = math.ceil((top - low) / FINE)
    heights = [top + (low - top) * row / count for row in range(count + 1)]
    points = [(-x, fold(-x, z, lean) - SEAM / 2.0, z) for z in heights for x in (inner + (width_at(outer, z) - inner) * share / 5.0 for share in range(6))]
    faces = [(row * 6 + column + 1, row * 6 + column, (row + 1) * 6 + column, (row + 1) * 6 + column + 1)[::-1] for row in range(count) for column in range(5)]
    piece.add("canvas", points, faces, 0.5)


def width_at(line: tuple, z: float) -> float:
    """The x at height z of a line of (x, z) that goes down."""
    for one, two in zip(line, line[1:]):
        if one[1] >= z >= two[1]:
            return one[0] + (two[0] - one[0]) * (one[1] - z) / max(one[1] - two[1], 1e-6)

    return line[0][0]


def border(piece: Piece, tears: tuple, lean: float) -> None:
    """Thread down both sides and along the hem, broken at each tear."""
    inner, stops = HALF - EDGE, [-HALF + EDGE]

    for side in (-1, 1):
        seam(piece, (side * inner, -0.1), (side * inner, foot_at(inner) + 0.2), EDGE_WIDE, EDGE_WIDE, lean, past=EDGE_WIDE / 2.0)

    for tear in tears:
        open_here = gape(tear, foot_at(tear[0]) + 0.2) + 0.02
        stops += [tear[0] - open_here, tear[0] + open_here]
    stops.append(inner)

    for left, right in zip(stops[::2], stops[1::2]):
        for one, two in ((left, min(right, 0.0)), (max(left, 0.0), right)):
            if two - one > 0.03:
                seam(piece, (one, foot_at(one) + 0.2), (two, foot_at(two) + 0.2), EDGE_WIDE, EDGE_WIDE, lean)


def rod(piece: Piece) -> None:
    """The pole with its points, what holds it to the wall, and a cord with a tassel at each end."""
    piece.beam("wood", (-HALF - 0.16, -HANG, 0.0), (HALF + 0.16, -HANG, 0.0), 0.075, shade=0.7)

    for side in (-1, 1):
        end = side * (HALF + 0.16)
        piece.beam("iron", (side * (HALF + 0.06), 0.0, 0.0), (side * (HALF + 0.06), -HANG - 0.05, 0.0), 0.05, 0.09, 1.1)
        piece.beam("iron", (end, -HANG, 0.0), (end + side * 0.06, -HANG, 0.0), 0.11, shade=1.1)
        piece.beam("iron", (end + side * 0.06, -HANG, 0.0), (end + side * 0.24, -HANG, 0.0), 0.06, shade=1.2, chamfer=0.028)
        cord = side * (HALF + 0.1)
        piece.beam("canvas", (cord, -HANG - 0.05, 0.0), (cord, -HANG - 0.06, -0.62), 0.022, shade=0.7, chamfer=0.0)
        piece.lathe("canvas", [(0.055, -0.86), (0.05, -0.7), (0.03, -0.64), (0.035, -0.6)], 7, (cord, -HANG - 0.06, 0.0), 0.8)


def oath_banner(piece: Piece, kind: str) -> None:
    tears, lean = TEARS[kind], 0.0 if kind == "a" else 2.2

    cloth(piece, tears, lean)
    border(piece, tears, lean)

    for side in (-1, 1):
        half_shield(piece, side, lean)

    for _name, start, end, wide, wide_end in SWORD:
        seam(piece, start, end, wide, wide_end, lean, 1.0)

    rod(piece)
