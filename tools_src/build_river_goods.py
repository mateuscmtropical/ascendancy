"""Small pieces of the village by the river (east village of floor 1): stone quay, balustrade, imperial palm, market
tent, canoe and planter. Same rules and output folder as build_village_goods.py. Pure Python, no Blender.

Usage: python tools_src/build_river_goods.py [--preview=<folder>] [name ...]
"""

import math
import sys
from pathlib import Path

import numpy

sys.path.insert(0, str(Path(__file__).resolve().parent))

from build_village_goods import LEAVES, build_all  # noqa: E402
from village_sculpt import UP, Sculpt, point, round_point, unit  # noqa: E402

WHITE, YELLOW = "F3EEE0", "EDBE3C"
BASALT = ("3F444A", "4A4F54", "353A40", "525659")
QUAY_DEPTH = 3.4  # metros do passeio até o fundo: WildsPlaceRiver.QUAY_DROP


def build_quay(s: Sculpt) -> None:
    """Two metres of river bank along x: a paved walk 3 m wide behind the edge (z = 0) and a wall of dark stones with
    pale joints going down into the water (+z is the river)."""
    top = 0.12
    s.face([point(-1.0, top - 0.02, 0.0), point(1.0, top - 0.02, 0.0), point(1.0, top - 0.02, -3.0), point(-1.0, top - 0.02, -3.0)], "6F675C")
    s.face([point(1.0, -0.15, -3.0), point(-1.0, -0.15, -3.0), point(-1.0, top, -3.0), point(1.0, top, -3.0)], "B8AFA0")
    s.box((2.0, 0.2, 0.46), (0.0, 0.1, -0.15), WHITE)
    s.face([point(-1.0, -QUAY_DEPTH, 0.0), point(1.0, -QUAY_DEPTH, 0.0), point(1.0, 0.0, 0.0), point(-1.0, 0.0, 0.0)], "D9D3C4")

    for row in range(4):
        back, cuts = -0.42 - row * 0.645, ((-1.0, -0.34, 0.36, 1.0), (-1.0, -0.66, 0.02, 0.68, 1.0))[row % 2]

        for left, right in zip(cuts, cuts[1:]):
            s.face([point(left + 0.012, top, back), point(right - 0.012, top, back), point(right - 0.012, top, back - 0.62), point(left + 0.012, top, back - 0.62)], s.dice.choice(("A69E92", "978F84", "B1A99C", "8C857B")))

    for row in range(7):
        low, cuts = -QUAY_DEPTH + row * 0.48, ((-1.0, -0.42, 0.3, 1.0), (-1.0, -0.78, 0.0, 0.66, 1.0))[row % 2]

        for left, right in zip(cuts, cuts[1:]):
            out = s.dice.uniform(0.02, 0.06)
            s.face([point(left + 0.03, low + 0.03, out), point(right - 0.03, low + 0.03, out), point(right - 0.03, low + 0.45, out), point(left + 0.03, low + 0.45, out)], s.dice.choice(BASALT))


def baluster(s: Sculpt, x: float) -> None:
    s.at(x, 0.16, 0.0)
    s.lathe([(0.075, 0.0), (0.05, 0.07), (0.095, 0.24), (0.05, 0.46), (0.07, 0.56)], 6, YELLOW, is_capped=False)


def build_balustrade(s: Sculpt) -> None:
    """Two metres of white balustrade along x with yellow balusters; the pedestal stands at the left end."""
    s.box((2.0, 0.16, 0.26), (0.0, 0.08, 0.0), WHITE)
    s.box((2.0, 0.15, 0.28), (0.0, 0.79, 0.0), WHITE)
    s.box((0.34, 1.0, 0.34), (-0.83, 0.5, 0.0), WHITE)
    s.box((0.42, 0.14, 0.42), (-0.83, 1.06, 0.0), YELLOW, 0.8)

    for index in range(5):
        baluster(s, -0.46 + index * 0.29)


def build_imperial_palm(s: Sculpt) -> None:
    """Straight pale trunk with a swollen middle, green shaft and a crown of arched feather leaves (15 m)."""
    s.lathe([(0.42, -0.2), (0.3, 0.5), (0.25, 3.0), (0.32, 6.0), (0.26, 9.0), (0.2, 11.0)], 9, "B7AEA0", is_capped=False)
    s.lathe([(0.2, 10.95), (0.25, 11.3), (0.17, 12.4), (0.08, 13.0)], 8, "6FA04A")

    for index in range(16):
        angle = index * 2.4
        lift = 1.15 - index * 0.085
        frond(s, point(0.0, 12.7, 0.0), round_point(angle, 1.0, lift), 3.6, s.dice.choice(("5C9440", "4A8236", "6BA44A")))


def frond(s: Sculpt, root, way, length: float, color: str) -> None:
    """Feather leaf: a rib that droops and two rows of hanging leaflets merged in ragged strips."""
    way, flat = unit(way), unit((way[0], 0.0, way[2]))
    side = numpy.cross(UP, flat)
    rib = [root + way * length * share + UP * (-1.9 * share * share) * (0.5 + 0.35 * length / 3.6) for share in (0.0, 0.2, 0.4, 0.6, 0.8, 1.0)]
    widths = (0.12, 0.62, 0.78, 0.7, 0.48, 0.05)

    for index in range(5):
        for across in (-1.0, 1.0):
            low, high = rib[index], rib[index + 1]
            edge_low = low + side * across * widths[index] - UP * widths[index] * 0.45
            edge_high = high + side * across * widths[index + 1] - UP * widths[index + 1] * 0.45
            notch = (edge_low + edge_high) / 2.0 * 0.72 + (low + high) / 2.0 * 0.28
            light = UP + flat * 0.3 + side * across * 0.35

            for corners in ([low, edge_low, notch], [low, notch, high], [high, notch, edge_high]):
                s.face(corners, color, light, both_sides=True)


def build_market_tent(s: Sculpt, cloth: tuple = ("2C5FA8", "F0C53E")) -> None:
    """Market tent 2.8 x 2.4 m of the Sunday fair: four poles, pyramid roof of two colours with a cut edge, a counter
    with a hanging cloth, jars and baskets on it."""
    half, deep, eave, peak = 1.45, 1.25, 2.15, point(0.0, 3.0, 0.0)
    corners = [point(-half, eave, deep), point(half, eave, deep), point(half, eave, -deep), point(-half, eave, -deep)]

    for index, corner in enumerate(corners):
        after = corners[(index + 1) % 4]
        out = unit((corner + after) * (0.5, 0.0, 0.5))
        s.face([corner, after, peak], cloth[index % 2], out + UP)
        s.face([after, corner, peak], cloth[index % 2], UP * -0.2 + out)
        s.stick(corner * (0.94, 0.0, 0.94), corner * (0.94, 1.0, 0.94), 0.035, "8A8478", 5)

        for tooth in range(6):
            low, high = corner + (after - corner) * tooth / 6.0, corner + (after - corner) * (tooth + 1) / 6.0
            s.face([low, (low + high) / 2.0 - UP * 0.26, high], cloth[(index + tooth) % 2], out, both_sides=True)
            s.face([low, high, high + UP * 0.02, low + UP * 0.02], cloth[index % 2], out)

    s.box((2.3, 0.07, 0.8), (0.0, 0.88, 0.62), "B08A5A")
    s.face([point(-1.15, 0.05, 1.03), point(0.0, 0.05, 1.03), point(0.0, 0.9, 1.03), point(-1.15, 0.9, 1.03)], cloth[0], both_sides=True)
    s.face([point(0.0, 0.05, 1.03), point(1.15, 0.05, 1.03), point(1.15, 0.9, 1.03), point(0.0, 0.9, 1.03)], cloth[1], both_sides=True)

    for index in range(9):
        s.at(-1.0 + index * 0.25, 0.915, 0.82 - 0.2 * (index % 2))

        if index % 3 == 2:
            s.ball((0.0, 0.07, 0.0), (0.11, 0.09, 0.11), s.dice.choice(("D9722E", "E3A73A", "B5402E")), 6, 2)
        else:
            s.lathe([(0.05, 0.0), (0.06, 0.18), (0.025, 0.24), (0.03, 0.3)], 6, s.dice.choice(("C98A2E", "7A3B22", "A9572C", "E2B64A")))


def build_green_tent(s: Sculpt) -> None:
    build_market_tent(s, ("1F7A5C", "2E9470"))


def build_canoe(s: Sculpt) -> None:
    """Yellow canoe 4 m long, low in the water, with two seats and a paddle."""
    stations = [(-2.0, 0.04, 0.42), (-1.4, 0.3, 0.26), (-0.5, 0.42, 0.2), (0.5, 0.42, 0.2), (1.4, 0.3, 0.26), (2.0, 0.04, 0.42)]

    for (x_low, w_low, h_low), (x_high, w_high, h_high) in zip(stations, stations[1:]):
        for side, order in ((1.0, 1), (-1.0, -1)):
            keel = [point(x_low, -0.12, 0.0), point(x_high, -0.12, 0.0)]
            rail = [point(x_high, h_high, w_high * side), point(x_low, h_low, w_low * side)]
            s.face([*keel, *rail][::order], YELLOW, (0.0, 0.5, side))
            s.face([*keel, *rail][::-order], "B98C24", (0.0, 1.0, -side))

    for x in (-0.8, 0.7):
        s.box((0.22, 0.04, 0.7), (x, 0.14, 0.0), "8A5A34")

    s.stick((-0.6, 0.26, -0.3), (1.1, 0.34, 0.35), 0.025, "C9A26A", 5)
    s.leaf((1.0, 0.34, 0.31), (1.0, 0.04, 0.38), 0.5, 0.2, "C9A26A", 0.0)


def build_planter(s: Sculpt) -> None:
    """Dark slatted box with a broad-leaved plant, as left along the river street."""
    for row in range(4):
        s.box((0.66, 0.15, 0.66), (0.0, 0.1 + row * 0.165, 0.0), "4A382C")

    s.box((0.58, 0.02, 0.58), (0.0, 0.68, 0.0), "3A2A20")

    for index in range(20):
        angle, lean = index * 2.4, 0.35 + (index % 4) * 0.28
        s.leaf(round_point(angle, 0.08, 0.66), round_point(angle, lean, 1.0), 0.75, 0.17, s.dice.choice(LEAVES), 0.35, round_point(angle, 0.5, 0.9))


MODELS = {
    "quay": build_quay,
    "balustrade": build_balustrade,
    "imperial_palm": build_imperial_palm,
    "tent_blue": build_market_tent,
    "tent_green": build_green_tent,
    "canoe": build_canoe,
    "planter": build_planter,
}


if __name__ == "__main__":
    build_all(MODELS)
