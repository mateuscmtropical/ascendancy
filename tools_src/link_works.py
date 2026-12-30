"""What the salvagers built on the link that stands on the lake's island: a plank stair pegged to the iron that winds
round one arm and runs up its back, the deck on the crown with the cleat they strike, the ram that strikes it, and
the frame of the cable that goes down to the jetty. Axes: those of the link before its lean (its middle at the
origin, standing on z, its plane x-z); the lean is done here, so that every step is level. Numbers are Claude's."""

import math

import numpy as np

from haven_house import IRON, PALE_TIMBER, TIMBER, UP, srgb
from haven_mesh import Mesh, unit
from lake_works import BOARD, ROPE, lamp_pole, planks, rails

LEAN = math.radians(9.0)  # DrownedLink.LINK_LEAN
MIDDLE, STRAIGHT = 18.5, 20.5  # anchor_wall.link
HALF, CORNER = 4.8, 1.7  # a little off the iron: its collision is a plain box
ROUND = 6.6
PITCH, STEEP, EASY = 0.62, 0.7, 0.33  # rise of the stair by metre walked
TREAD, WIDE = 0.5, 1.1  # one step along the way, half of its width
BAY = 4  # steps between two posts
FOOT = -15.0  # where the stair is well under the ground
CROWN = 81.0  # degrees of the bend that lean to the very top
DECK = (3.6, 2.7)  # half of the deck
OLD_IRON, RUST = srgb("6B6764"), srgb("8C4A30")


def leaned(point) -> np.ndarray:
    x, y, z = point

    return np.array([x * math.cos(LEAN) - z * math.sin(LEAN), y, x * math.sin(LEAN) + z * math.cos(LEAN)])


def reach(turn: float) -> float:
    """From the middle of the bar to its skin: a square with rounded corners."""
    c, s, inner = abs(math.cos(turn)), abs(math.sin(turn)), HALF - CORNER

    if min(c, s) / max(c, s) <= inner / HALF:
        return HALF / max(c, s)

    return inner * (c + s) + math.sqrt(max(CORNER ** 2 - inner ** 2 * (c - s) ** 2, 0.0))


def wide_reach(along: float, turn: float) -> float:
    """On the bend the stair keeps to a round, clear of the corners; down the straight arm it follows the square."""
    ease = lambda share: min(max(share, 0.0), 1.0) ** 2 * (3.0 - 2.0 * min(max(share, 0.0), 1.0))  # noqa: E731
    circle = HALF + (ROUND - HALF) * ease(turn / math.radians(50.0))

    return reach(turn) + (circle - reach(turn)) * ease(1.0 + along / 9.0)


def way(along: float, turn: float) -> np.ndarray:
    """The middle of the stair: `along` the arm (0 where the bend starts, metres), `turn` round it (0 = its back)."""
    angle = max(along, 0.0) / MIDDLE
    out = np.array([math.cos(angle), 0.0, math.sin(angle)])
    center = np.array([0.0, 0.0, STRAIGHT + min(along, 0.0)]) + out * MIDDLE
    normal = leaned(out * math.cos(turn) + np.array([0.0, 1.0, 0.0]) * math.sin(turn))
    off = 0.3 + (WIDE - 0.25) * math.sqrt(max(1.0 - normal[2] ** 2, 0.0))
    off += 2.4 * max(-normal[2], 0.0)  # room for a head where the iron hangs over

    return leaned(center) + normal * (wide_reach(along, turn) + off)


def descend() -> np.ndarray:
    """The stair from the deck down: straight along the back while that is gentle, then winding as much as it must."""
    along, turn = math.radians(CROWN - 9.0) * MIDDLE, 0.0
    path = [way(along, turn)]

    while path[-1][2] > FOOT:
        # Round the leaning part of the bend every way down is steep: there it may be steeper.
        most = STEEP if 25.0 < math.degrees(along / MIDDLE) < 60.0 else PITCH

        if along < -5.0 and abs(math.degrees(turn) % 90.0 - 45.0) < 24.0:
            most = EASY  # the inside of a corner climbs faster than its middle

        for more in np.arange(0.0, 0.2, 0.001):
            spot = way(along - 0.06, turn + more)
            step = spot - path[-1]

            if abs(step[2]) <= most * np.linalg.norm(step[:2]):
                break

        along, turn = along - 0.06, turn + more
        path.append(spot)

    path = np.array(path)
    walked = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(path[:, :2], axis=0), axis=1))])
    even = np.arange(0.0, walked[-1], TREAD)

    path = np.array([np.interp(even, walked, path[:, axis]) for axis in range(3)]).T
    # Evened out, so that no single step is a leap; never down into the iron of the back.
    weights = np.exp(-0.5 * (np.arange(-9, 10) / 3.5) ** 2)
    padded = np.pad(path[:, 2], 9, mode="reflect", reflect_type="odd")
    smooth = np.convolve(padded, weights / weights.sum(), mode="valid")
    path[:, 2] = np.where(even < 9.0, np.maximum(smooth, path[:, 2]), smooth)
    # The rise is shared out by the inner edge of the steps, or the inside of a corner would be a wall.
    sides = across(path) * WIDE * 0.65
    edges = [np.linalg.norm(np.diff((path + sides * way_out)[:, :2], axis=0), axis=1) for way_out in (-1.0, 0.0, 1.0)]
    inner = np.min(edges, axis=0)

    for first, last in ((16, 70), (70, len(path) - 1)):
        share = np.concatenate([[0.0], np.cumsum(inner[first:last])]) / inner[first:last].sum()
        path[first:last + 1, 2] = path[first, 2] + (path[last, 2] - path[first, 2]) * share

    path[:, 2] += 0.45 * np.clip(1.0 - even / 4.0, 0.0, 1.0)  # up to the boards of the deck

    return path


def across(path: np.ndarray) -> np.ndarray:
    ahead = np.gradient(path[:, :2], axis=0)
    side = np.stack([-ahead[:, 1], ahead[:, 0], np.zeros(len(path))], axis=1)

    return side / np.linalg.norm(side, axis=1, keepdims=True)


def link_stair(mesh: Mesh) -> dict:
    path = descend()
    sides = across(path)
    middle = leaned((MIDDLE, 0.0, 0.0))
    # Outward is the side away from the iron; on the back of the bend both sides are open.
    outward = np.where(np.sum(sides * (path - middle), axis=1) >= 0.0, 1.0, -1.0)
    is_back = np.arange(len(path)) * TREAD < 17.0

    for number, (spot, side) in enumerate(zip(path, sides)):
        ahead = np.cross(side, UP)

        if mesh.detail:
            wide = WIDE * 2 + mesh.random.uniform(-0.06, 0.1)
            mesh.block("wood", spot - UP * 0.05, (wide, TREAD - 0.03, 0.09), mesh.tone(mesh.random.choice(BOARD)), 0.012, (side, ahead, UP))

    # The floor one walks on: a slab for each step, cut in strips where the stair turns (a twisted slab bulges).
    first = 0

    while first < len(path) - 1:
        turned = np.linalg.norm(sides[first + 1] - sides[first])
        last = first + 1 if turned > 0.02 else min(first + BAY, len(path) - 1)
        strips = 4 if turned > 0.06 else 1

        for strip in range(strips):
            low, high = (WIDE * (2.0 * edge / strips - 1.0) for edge in (strip, strip + 1))
            corners = [path[spot] + sides[spot] * edge for spot in (first, last) for edge in (low, high)]
            mesh.solid([corner - UP * drop for corner in corners for drop in (0.0, 0.22)])

        first = last

    for first in range(0, len(path) - BAY, BAY):
        last = first + BAY
        a, b, sa, sb = path[first], path[last], sides[first], sides[last]
        corners = [a - sa * WIDE, a + sa * WIDE, b + sb * WIDE, b - sb * WIDE]
        mesh.ground("WoodFloor", corners, [(0, 1, 2), (0, 2, 3)] if np.cross(corners[1] - corners[0], corners[2] - corners[0])[2] > 0 else [(0, 2, 1), (0, 3, 2)])

        if not mesh.detail:
            mesh.beam((a - UP * 0.1), (b - UP * 0.1), WIDE * 2, 0.16, BOARD[0])

        for way_out in ((-1.0, 1.0) if is_back[first] else (outward[first],)):
            low, high = a + sa * way_out * WIDE, b + sb * way_out * WIDE
            mesh.beam(low - UP * 0.2, high - UP * 0.2, 0.12, 0.2, mesh.tone(TIMBER))
            mesh.beam(low - UP * 0.35, low + UP * 1.05, 0.1, 0.1, mesh.tone(TIMBER), (0, 1, 0))
            mesh.solid([foot + UP * lift + np.array([thick, thick, 0]) for foot in (low, high) for lift in (0.0, 1.0) for thick in (-0.05, 0.05)])

            if mesh.detail:
                for lift, sag in ((1.0, 0.07), (0.55, 0.1)):
                    mesh.tube("straw", [low + (high - low) * share + UP * (lift - sag * math.sin(math.pi * share)) for share in (0.0, 0.25, 0.5, 0.75, 1.0)], 0.02, ROPE, 5)

        if not is_back[first]:  # a strut from the outer edge to a peg in the iron
            low = a + sa * outward[first] * (WIDE - 0.1) - UP * 0.25
            peg = a - sa * outward[first] * (WIDE + 0.25) - UP * 1.9
            mesh.beam(low, peg, 0.13, 0.13, mesh.tone(TIMBER))
            mesh.beam(a - sa * outward[first] * (WIDE + 0.5) - UP * 0.17, a + sa * outward[first] * WIDE - UP * 0.17, 0.14, 0.16, mesh.tone(TIMBER))

            if mesh.detail:
                mesh.block("iron", peg, (0.3, 0.3, 0.3), IRON, 0.03)

    return {"way": list(path[::-2])}


def link_deck(mesh: Mesh) -> dict:
    """The deck on the crown; origin in its middle. The stair comes from +x, the cable leaves over +y."""
    wide, deep = DECK
    planks(mesh, (-wide, -deep), (wide, deep), 0.0)
    mesh.solid_box((-wide, -deep, -0.3), (wide, deep, -0.02))

    for y in (-deep + 0.3, 0.0, deep - 0.3):
        mesh.beam((-wide, y, -0.2), (wide, y, -0.2), 0.2, 0.24, mesh.tone(TIMBER))

    for x in (-wide + 0.5, wide - 0.5):
        for y in (-deep + 0.3, deep - 0.3):
            mesh.beam((x, y, -0.2), (x * 0.92, y * 0.8, -1.9), 0.18, 0.18, mesh.tone(TIMBER), (0, 1, 0))

    rails(mesh, (-wide + 0.06, -deep + 0.06, 0.0), (wide - 0.06, -deep + 0.06, 0.0))
    rails(mesh, (-wide + 0.06, -deep + 0.06, 0.0), (-wide + 0.06, deep - 0.06, 0.0))
    rails(mesh, (-wide + 0.06, deep - 0.06, 0.0), (-1.3, deep - 0.06, 0.0))
    rails(mesh, (1.3, deep - 0.06, 0.0), (wide - 0.06, deep - 0.06, 0.0))

    # The cleat: old iron that comes through the boards, bright where the ram has struck it for years.
    mesh.lathe("iron", (-2.55, -0.3, -0.6), [(0.0, 0.0), (0.62, 0.0), (0.56, 1.2), (0.44, 2.0), (0.5, 2.15), (0.3, 2.45), (0.0, 2.5)], 12, OLD_IRON)
    mesh.lathe("iron", (-2.55, -0.3, 0.95), [(0.47, 0.0), (0.5, 0.1), (0.47, 0.2)], 12, srgb("B9A98C"))
    mesh.solid_box((-3.0, -0.75, -0.2), (-2.1, 0.15, 1.9))

    for x in (-1.75, 0.35):  # the frame of the ram: two trestles and the beam it hangs from
        for y in (-1.5, 0.9):
            mesh.beam((x, y, 0.0), (x, -0.3, 2.95), 0.14, 0.14, mesh.tone(TIMBER), (1, 0, 0))

    mesh.beam((-2.1, -0.3, 2.95), (0.7, -0.3, 2.95), 0.18, 0.2, mesh.tone(PALE_TIMBER))

    # The gallows of the cable, over the gap in the rail.
    for x in (-1.45, 1.45):
        mesh.beam((x, deep - 0.25, -0.2), (x, deep + 0.05, 3.75), 0.2, 0.2, mesh.tone(TIMBER), (0, 1, 0))
        mesh.solid_box((x - 0.12, deep - 0.3, 0.0), (x + 0.12, deep + 0.05, 3.0))

    mesh.beam((-1.8, deep + 0.05, 3.75), (1.8, deep + 0.05, 3.75), 0.24, 0.24, mesh.tone(PALE_TIMBER))
    mesh.tube("iron", [(0.0, deep + 0.05 + 0.32 * math.cos(turn), 3.42 + 0.32 * math.sin(turn)) for turn in np.linspace(0, math.tau, 14)], 0.05, IRON, 5)
    lamp = lamp_pole(mesh, wide - 0.35, deep - 0.4, 0.0, 2.8, -1.0)

    return {"lamps": [lamp]}


def link_ram(mesh: Mesh) -> dict:
    """The ram on its two ropes; origin where they are tied. It swings along x."""
    for x in (-1.0, 0.85):
        mesh.tube("straw", [(x, 0.0, 0.0), (x, 0.0, -1.62)], 0.03, ROPE, 5)
        mesh.tube("straw", [(x, 0.21 * math.cos(turn), -1.8 + 0.21 * math.sin(turn)) for turn in np.linspace(0, math.tau, 10)], 0.03, ROPE, 5)

    path = [(-1.45, 0.0, -1.8), (1.3, 0.0, -1.8)]
    mesh.tube("wood", path, 0.19, mesh.tone(TIMBER), 10)
    mesh.tube("iron", [(-1.62, 0.0, -1.8), (-1.3, 0.0, -1.8)], 0.215, OLD_IRON, 10)

    return {}


def cable_foot(mesh: Mesh) -> dict:
    """Where the cable is anchored by the jetty: a gallows with stones on its feet, open toward -y."""
    for x in (-1.45, 1.45):
        mesh.beam((x, 0.5, -0.5), (x, 0.0, 3.75), 0.2, 0.2, mesh.tone(TIMBER), (0, 1, 0))
        mesh.beam((x, 2.4, -0.4), (x, 0.1, 2.6), 0.15, 0.15, mesh.tone(TIMBER), (1, 0, 0))
        mesh.solid_box((x - 0.12, -0.05, -0.5), (x + 0.12, 0.5, 3.0))

        for number in range(6):
            angle = number * math.tau / 6
            size = 0.2 + 0.05 * math.sin(number * 2.1 + x)
            mesh.lathe("stone", (x + 0.3 * math.cos(angle), 0.5 + 0.3 * math.sin(angle), -0.1), [(0.0, 0.0), (size, 0.03), (size * 0.9, 0.2), (size * 0.5, 0.3), (0.0, 0.33)], 7, srgb("8F8B80"))

    mesh.beam((-1.8, 0.0, 3.75), (1.8, 0.0, 3.75), 0.24, 0.24, mesh.tone(PALE_TIMBER))
    mesh.tube("iron", [(0.0, 0.32 * math.cos(turn), 3.42 + 0.32 * math.sin(turn)) for turn in np.linspace(0, math.tau, 14)], 0.05, IRON, 5)

    return {"lamps": [lamp_pole(mesh, 2.3, 0.4, -0.4, 3.2, -1.0)]}


def crown() -> np.ndarray:
    """The middle of the deck, in the axes of the stair."""
    angle = math.radians(CROWN)
    out = np.array([math.cos(angle), 0.0, math.sin(angle)])

    return leaned(np.array([0.0, 0.0, STRAIGHT]) + out * (MIDDLE + 4.5)) + UP * 0.55


PIECES = {"link_stair": link_stair, "link_deck": link_deck, "link_ram": link_ram, "cable_foot": cable_foot}
