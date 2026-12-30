"""The ways through Holdfast, all in the tree's own axes (holdfast_wood.py): the root one walks up and the stair that winds
round the trunk to the fallen link's high end, the root that bridges the gorge, the slabs from the square to the hollow
and the lines of lanterns between the iron and the square."""

import math

import numpy as np

import holdfast_tree as grown
import holdfast_wood as wood
from haven_house import IRON, PALE_TIMBER, TIMBER, UP, lantern, srgb
from haven_mesh import Mesh, smooth_step, unit
from lake_works import planks, rails

BOARD = [srgb(tone) for tone in ("8E7A62", "7A6850", "9C8A70", "6E5E4C")]
ROPE = srgb("B79C6C")
CLOTH = [srgb(tone) for tone in ("E9DFC4", "D8A94E", "B4543C", "4F8F86")]
HALF = 1.15
TREAD = 0.42
# way (degrees, on and on) and height of the stair round the trunk; between them it climbs evenly
WINDS = ((-20.0, 6.3), (20.0, 9.8), (200.0, 19.6), (380.0, 29.8), (560.0, 37.6), (830.0, 47.6), (1190.0, 60.5))
LANDINGS = (120.0, 470.0, 772.0)  # where it widens
LINK_END = grown.LINK_MIDDLE + grown.LINK_LONG * 38.9 + UP * 5.95
DECK = (4.4, 3.4)
BRIDGE = [(56, 1, -10.6, 2.0), (63, 0, -8.6, 2.5), (71, -2, -7.4, 2.6), (84, -4, -5.4, 2.4), (99, -6.5, -4.7, 2.3), (114, -8.5, -6.1, 2.4), (127, -10.5, -9.2, 2.6), (134, -14, -11.6, 2.2), (142, -20, -13.5, 1.4)]  # fmt: skip
BRIDGE_FLAT = 0.4
SQUARE = np.array([0.0, 53.0, -6.5])


def way_round() -> np.ndarray:
    """The middle of the stair, a point for each board."""
    ways, levels = np.array(WINDS).T
    turns = np.radians(np.arange(ways[0], ways[-1], 0.5))
    heights = np.interp(turns, np.radians(ways), levels)
    kernel = np.ones(41) / 41
    heights = np.convolve(np.pad(heights, 20, "edge"), kernel, "valid")
    reach = np.max([grown.bark_at(turns + aside, heights + lift) for aside in (-0.13, -0.06, 0.0, 0.06, 0.13) for lift in (-0.4, 0.4, 1.4, 2.2)], axis=0) + 0.4 + HALF
    reach = np.convolve(np.pad(reach, 20, "edge"), kernel, "valid")
    hearts = grown.center(heights)
    line = np.stack([hearts[:, 0] + np.cos(turns) * reach, hearts[:, 1] + np.sin(turns) * reach, heights], -1)

    return even(line)


def even(line: np.ndarray, step: float = TREAD) -> np.ndarray:
    run = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(line[:, :2], axis=0), axis=1))])
    marks = np.linspace(0.0, run[-1], max(2, round(run[-1] / step)))

    return np.stack([np.interp(marks, run, line[:, axis]) for axis in range(3)], -1)


def sides_of(path: np.ndarray) -> np.ndarray:
    ahead = np.gradient(path[:, :2], axis=0)
    side = np.stack([ahead[:, 1], -ahead[:, 0], np.zeros(len(path))], 1)  # to the right of who goes on

    return side / np.linalg.norm(side, axis=1, keepdims=True)


def floor(mesh: Mesh, path: np.ndarray, sides: np.ndarray, half: float, every: int = 4) -> None:
    """What the foot finds: slabs and the tagged surface over them."""
    for first in range(0, len(path) - 1, every):
        last = min(first + every, len(path) - 1)
        corners = [path[first] - sides[first] * half, path[first] + sides[first] * half, path[last] + sides[last] * half, path[last] - sides[last] * half]
        mesh.solid([corner - UP * drop for corner in corners for drop in (0.0, 0.25)])
        mesh.ground("WoodFloor", corners, [(0, 1, 2), (0, 2, 3)])


def rail(mesh: Mesh, low, high, is_draped: bool = False) -> None:
    low, high = np.asarray(low), np.asarray(high)
    mesh.beam(low - UP * 0.3, low + UP * 1.05, 0.11, 0.11, mesh.tone(TIMBER), (0, 1, 0))
    mesh.solid([foot + UP * lift + np.array([thick, thick, 0]) for foot in (low, high) for lift in (0.0, 1.05) for thick in (-0.06, 0.06)])

    for lift, sag in ((1.0, 0.08), (0.55, 0.12)) if mesh.detail else ((1.0, 0.0),):
        mesh.tube("straw", [low + (high - low) * share + UP * (lift - sag * math.sin(math.pi * share)) for share in np.linspace(0, 1, 6 if mesh.detail else 2)], 0.028, ROPE, 5)

    if is_draped and mesh.detail:  # a cloth somebody hung to air
        cloth = np.array([[low + (high - low) * share + UP * (0.95 - 0.06 * math.sin(math.pi * share) - drop * (0.72 + 0.06 * math.sin(share * 9.0))) + np.cross(UP, unit(high - low)) * 0.05 * math.sin(share * 14.0 + drop * 3.0) for share in np.linspace(0.12, 0.88, 12)] for drop in np.linspace(0, 1, 5)])
        mesh.sheet("fabric", cloth, mesh.tone(mesh.random.choice(CLOTH)), both=True)


def hung_lamp(mesh: Mesh, foot, out) -> np.ndarray:
    """A post with an arm and its lantern."""
    foot, out = np.asarray(foot, dtype=float), np.asarray(out, dtype=float)
    mesh.beam(foot - UP * 0.4, foot + UP * 2.5, 0.13, 0.13, mesh.tone(TIMBER), (0, 1, 0))
    mesh.beam(foot + UP * 2.4, foot + UP * 2.52 + out * 0.6, 0.09, 0.09, mesh.tone(TIMBER))
    mesh.beam(foot + UP * 1.95, foot + UP * 2.45 + out * 0.42, 0.06, 0.06, mesh.tone(TIMBER))

    return lantern(mesh, foot + UP * 2.46 + out * 0.52)


def boards(mesh: Mesh, path: np.ndarray, sides: np.ndarray, half: float) -> None:
    for number, (spot, side) in enumerate(zip(path, sides)):
        if mesh.detail:
            ahead = np.cross(UP, side)
            mesh.block("wood", spot - UP * 0.05 + side * mesh.random.uniform(-0.04, 0.04), (half * 2 + mesh.random.uniform(-0.08, 0.1), TREAD - 0.035, 0.09), mesh.tone(mesh.random.choice(BOARD)), 0.012, (side, ahead, UP))
        elif number % 6 == 0 and number + 6 < len(path):
            mesh.beam(spot - UP * 0.1, path[number + 6] - UP * 0.1, half * 2, 0.16, BOARD[0])


def climb(mesh: Mesh) -> dict:
    lamps = []

    # Up the root: its back worn flat, boards pinned across it.
    turn = math.radians(grown.RAMP)
    out = np.array([math.cos(turn), math.sin(turn), 0.0])
    start = way_round()[0]
    foot = out * 53.0 + UP * (float(wood.ground(*(out * 53.0)[:2])) + 0.05)
    marks = np.linspace(0.0, 1.0, 40)
    wave = np.array([-out[1], out[0], 0.0])
    ramp = np.array([foot + (start - foot) * share + wave * 2.2 * math.sin(share * math.pi) for share in marks])
    level = np.array([max(float(wood.ground(x, y)) + 0.9 * min(share * 6.0, 1.0), z) for (x, y, z), share in zip(ramp, marks)])
    ramp[:, 2] = np.convolve(np.pad(level, 4, "edge"), np.ones(9) / 9, "valid")
    ramp[0, 2], ramp[-1] = foot[2], start
    nodes = [(*(spot - UP * (1.25 + 0.35 * share)), 1.75 + 1.1 * share) for spot, share in zip(ramp[4::7], marks[4::7])]
    inside = grown.center(3.5) + out * 4.0
    wood.bough(mesh, [(*(foot - out * -3.0 - UP * 1.6), 0.5), *nodes, (*inside, 3.6)], 20, 0.9, 0.85, 5, BRIDGE_FLAT)
    path = even(ramp)
    winding = way_round()
    path = np.concatenate([path[:-1], winding])
    path[:, 2] = np.convolve(np.pad(path[:, 2], 6, "edge"), np.ones(13) / 13, "valid")
    sides = sides_of(path)
    boards(mesh, path, sides, HALF)
    floor(mesh, path, sides, HALF)
    turns_at = {}
    first_wound = len(even(ramp)) - 1

    for degrees in LANDINGS:
        way = math.radians(degrees - WINDS[0][0])
        swept = np.unwrap(np.arctan2(winding[:, 1] - grown.center(winding[:, 2])[:, 1], winding[:, 0] - grown.center(winding[:, 2])[:, 0]))
        turns_at[first_wound + int(np.argmin(np.abs(swept - swept[0] - way)))] = degrees

    wide_from = {row for at in turns_at for row in range(at - 6, at + 6)}
    bay = 4

    for number, first in enumerate(range(0, len(path) - bay, bay)):
        last = first + bay
        a, b, sa, sb = path[first], path[last], sides[first], sides[last]
        is_wound = first >= first_wound - 2

        if first not in wide_from and last not in wide_from:
            for hand in ((1.0,) if is_wound else (-1.0, 1.0)) if mesh.detail or number % 2 == 0 else ():
                rail(mesh, a + sa * hand * (HALF - 0.05), b + sb * hand * (HALF - 0.05), number % 9 == 4)

        if is_wound and mesh.detail:  # what bears the boards: a beam into the bark and a strut under it
            tip = a + sa * (HALF - 0.1) - UP * 0.17
            mesh.beam(a - sa * (HALF + 0.9) - UP * 0.17, tip, 0.16, 0.18, mesh.tone(TIMBER))

            if number % 2 == 0:
                mesh.beam(tip - UP * 0.05, a - sa * (HALF + 0.7) - UP * 2.1, 0.14, 0.14, mesh.tone(TIMBER))

        if number % 9 == 2 and first not in wide_from:
            lamps.append(hung_lamp(mesh, a + sa * (HALF - 0.05), -sa * 0.6))

    for at in turns_at:
        lamps.append(landing(mesh, path[at], sides[at]))

    lamps += lookout(mesh, path[-1])
    lowest = min(range(len(path)), key=lambda row: abs(row - first_wound))

    return {"lamps": lamps, "way": [path[row] for row in range(0, len(path), 24)] + [path[-1]], "landings": [path[at] + sides[at] * 3.2 for at in turns_at], "lookout": [LINK_END + UP * 0.36], "foot": [path[0]], "trunk": [path[lowest]]}


def landing(mesh: Mesh, spot: np.ndarray, side: np.ndarray) -> np.ndarray:
    """A deck out from the stair, with a bench that looks at the view, under a little roof of boards."""
    ahead = np.cross(UP, side)
    turn = math.degrees(math.atan2(side[1], side[0])) - 90.0
    frame = mesh.frame.copy()
    near = spot + side * (HALF - 0.05)
    mesh.place(*near, turn)
    planks(mesh, (-2.5, 0.0), (2.5, 3.0), 0.0)
    mesh.solid_box((-2.5, 0.0, -0.3), (2.5, 3.0, -0.01))
    rails(mesh, (-2.45, 2.95, 0.0), (2.45, 2.95, 0.0))
    rails(mesh, (-2.45, 0.1, 0.0), (-2.45, 2.95, 0.0))
    rails(mesh, (2.45, 0.1, 0.0), (2.45, 2.95, 0.0))

    for x in (-2.2, 2.2):
        mesh.beam((x, 2.8, -0.2), (x, -2.0, -3.4), 0.2, 0.2, mesh.tone(TIMBER), (1, 0, 0))
        mesh.beam((x, -1.8, -0.2), (x, 3.0, -0.2), 0.2, 0.22, mesh.tone(TIMBER))
        mesh.beam((x, 2.7, 0.0), (x, 2.7, 2.7), 0.14, 0.14, mesh.tone(TIMBER), (0, 1, 0))

    for number in range(9 if mesh.detail else 3):
        x = -2.4 + 4.8 * number / (8 if mesh.detail else 2)
        mesh.beam((x, 3.2, 2.62), (x, 1.2, 3.25), 0.55 if mesh.detail else 1.8, 0.06, mesh.tone(mesh.random.choice(BOARD)), (0, 0, 1))

    mesh.beam((-2.5, 2.7, 2.7), (2.5, 2.7, 2.7), 0.14, 0.14, mesh.tone(PALE_TIMBER))
    mesh.block("wood", (0.0, 1.0, 0.45), (2.4, 0.42, 0.07), mesh.tone(PALE_TIMBER), 0.015)

    for x in (-1.0, 1.0):
        mesh.block("wood", (x, 1.0, 0.21), (0.12, 0.36, 0.42), mesh.tone(TIMBER), 0.015)

    mesh.solid_box((-1.2, 0.8, 0.0), (1.2, 1.2, 0.46))
    lamp = mesh.world(lantern(mesh, np.array([1.6, 2.68, 2.6])))
    mesh.frame = frame

    return lamp


def lookout(mesh: Mesh, start: np.ndarray) -> list:
    """The rope bridge from the trunk to the iron, and the deck the folk of Holdfast keep on it."""
    end = LINK_END + UP * 0.35
    along = unit((end - start) * (1, 1, 0))
    side = np.array([along[1], -along[0], 0.0])
    last = end - along * DECK[1]
    first = start - along * 0.4
    length = float(np.linalg.norm((last - first)[:2]))
    path = np.array([first + (last - first) * share - UP * 0.55 * math.sin(math.pi * share) for share in np.linspace(0, 1, max(4, round(length / TREAD)))])
    sides = np.tile(side, (len(path), 1))
    boards(mesh, path, sides, 0.95)
    floor(mesh, path, sides, 0.95, 3)

    for hand in (-1.0, 1.0):
        for lift in (1.05, -0.12):
            mesh.tube("straw", [spot + side * hand * 1.0 + UP * lift for spot in path[::4]] + [path[-1] + side * hand * 1.0 + UP * lift], 0.045, ROPE, 6)

        for spot in path[::4] if mesh.detail else ():
            mesh.tube("straw", [spot + side * hand * 1.0 - UP * 0.12, spot + side * hand * 1.03 + UP * 1.05], 0.02, ROPE, 4)

        for row in range(3, len(path) - 1, 4):
            after = min(row + 4, len(path) - 1)
            mesh.solid([path[at] + side * hand * (1.0 + thick) + UP * lift for at in (row, after) for lift in (0.0, 1.05) for thick in (0.0, 0.1)])

    frame = mesh.frame.copy()
    mesh.place(*end, math.degrees(math.atan2(along[1], along[0])) - 90.0)
    wide, deep = DECK
    planks(mesh, (-wide, -deep), (wide, deep), 0.0)
    mesh.solid_box((-wide, -deep, -0.35), (wide, deep, -0.01))

    for low, high in (((-wide, deep), (wide, deep)), ((-wide, -deep), (-wide, deep)), ((wide, -deep), (wide, deep)), ((-wide, -deep), (-1.0, -deep)), ((1.0, -deep), (wide, -deep))):
        rails(mesh, (*low, 0.0), (*high, 0.0))

    for x in (-wide + 0.6, 0.0, wide - 0.6):
        mesh.beam((x, -deep, -0.24), (x, deep, -0.24), 0.24, 0.3, mesh.tone(TIMBER))

        for y in (-deep + 0.4, deep - 0.4):
            mesh.beam((x, y, -0.3), (x * 0.8, y * 0.35, -3.0), 0.18, 0.18, mesh.tone(TIMBER), (1, 0, 0))

    # The mast, with the long pennants that are seen from the road.
    mesh.beam((-wide + 0.3, deep - 0.3, -0.5), (-wide + 0.3, deep - 0.3, 9.0), 0.22, 0.22, mesh.tone(TIMBER), (0, 1, 0))

    for number, (z, color) in enumerate(((8.6, CLOTH[0]), (7.3, CLOTH[1]), (6.2, CLOTH[3]))):
        grid = np.array([[(-wide + 0.3 - 0.15 - share * 4.6, deep - 0.3 + 0.35 * math.sin(share * 7.0 + number) * share, z - 0.5 * share + (row - 0.5) * 0.9 * (1.0 - share * 0.85)) for share in np.linspace(0, 1, 14 if mesh.detail else 5)] for row in (0.0, 0.5, 1.0)])
        mesh.sheet("fabric", grid, color, both=True)

    glass = mesh.world(lantern(mesh, np.array([-wide + 0.3, deep - 0.75, 2.6])))
    mesh.beam((-wide + 0.3, deep - 0.3, 2.66), (-wide + 0.3, deep - 0.85, 2.66), 0.08, 0.08, mesh.tone(TIMBER))
    other = mesh.world(lantern(mesh, np.array([wide - 0.45, -deep + 0.4, 2.4])))
    mesh.beam((wide - 0.2, -deep + 0.2, 0.0), (wide - 0.2, -deep + 0.2, 2.5), 0.12, 0.12, mesh.tone(TIMBER), (0, 1, 0))
    mesh.beam((wide - 0.2, -deep + 0.2, 2.45), (wide - 0.5, -deep + 0.45, 2.45), 0.08, 0.08, mesh.tone(TIMBER))
    mesh.block("wood", (1.4, deep - 0.75, 0.45), (2.2, 0.42, 0.07), mesh.tone(PALE_TIMBER), 0.015)

    for x in (0.5, 2.3):
        mesh.block("wood", (x, deep - 0.75, 0.21), (0.12, 0.36, 0.42), mesh.tone(TIMBER), 0.015)

    mesh.frame = frame

    return [glass, other]


def root_bridge(mesh: Mesh) -> dict:
    """The root that crossed the gorge: its back is the way, worn flat; two lesser ones twist about it and make its rails."""
    line = wood.bough(mesh, BRIDGE, 26, 0.8, 1.0, 7, BRIDGE_FLAT, 0.1)
    path = line[(line[:, 0] > 65.0) & (line[:, 0] < 130.5)][:, :3].copy()
    size = line[(line[:, 0] > 65.0) & (line[:, 0] < 130.5)][:, 3]
    path[:, 2] += size * (BRIDGE_FLAT + 0.05)
    path = even(path, 0.8)
    sides = sides_of(path)

    if mesh.detail:
        for first in range(0, len(path) - 1, 3):
            last = min(first + 3, len(path) - 1)
            corners = [path[first] - sides[first] * 1.75, path[first] + sides[first] * 1.75, path[last] + sides[last] * 1.75, path[last] - sides[last] * 1.75]
            mesh.solid([corner - UP * drop for corner in corners for drop in (0.0, 1.0)])
            mesh.ground("WoodFloor", corners, [(0, 1, 2), (0, 2, 3)])

    for hand, seed in ((1.0, 11), (-1.0, 14)):
        nodes = []

        for number, row in enumerate(range(0, len(path), 6)):
            lift = 0.62 + 0.3 * math.sin(number * 1.7 + seed)
            nodes.append((*(path[row] + sides[row] * hand * (1.95 + 0.12 * math.sin(number * 2.3 + seed)) + UP * lift), 0.3 + 0.06 * math.sin(number * 1.1 + seed)))

        first, last = np.array(nodes[0][:3]), np.array(nodes[-1][:3])
        nodes = [(*(first + (-5.0, hand * 1.5, -2.6)), 0.55), (*(first + (-2.2, hand * 0.7, -0.6)), 0.45), *nodes, (*(last + (2.5, hand * 1.2, -1.6)), 0.4), (*(last + (5.0, hand * 2.6, -4.6)), 0.3)]
        twist = wood.bough(mesh, nodes, 10, 0.55, 0.8, seed)

        if mesh.detail:
            for row in range(0, len(path) - 4, 4):
                a, b = path[row] + sides[row] * hand * 1.85, path[row + 4] + sides[row + 4] * hand * 1.85
                mesh.solid([foot + UP * lift + sides[row] * thick for foot in (a, b) for lift in (0.0, 1.0) for thick in (0.0, 0.2 * hand)])

            for row in range(6, len(twist) - 6, 7):  # shoots that tie the rail to the root under it
                spot = twist[row][:3]
                under = spot + np.array([0.3 * math.sin(row), -hand * 0.35, -1.5])
                wood.bough(mesh, [(*spot, 0.14), (*((spot + under) * 0.5 + (0, hand * 0.2, 0)), 0.11), (*under, 0.13)], 6, 0.5, 0.5, row)

    for seed, phase, size_of in ((21, 0.4, 1.0), (24, 2.6, 0.8), (27, 4.4, 0.62)):  # the ones that twist beneath
        nodes = []

        for number, row in enumerate(range(0, len(line), 5)):
            turn = phase + number * 0.55
            under = -math.pi / 2 + 1.1 * math.sin(turn)
            away = line[row, 3] * 0.95
            nodes.append((line[row, 0], line[row, 1] + math.cos(under) * away, line[row, 2] + math.sin(under) * away * 0.9 - 0.3, size_of * (0.75 + 0.2 * math.sin(turn * 1.3))))

        wood.bough(mesh, nodes, 12, 0.8, 0.7, seed)

    for _ in range(30 if mesh.detail else 8):  # what hangs over the water
        spot = line[int(len(line) * mesh.random.uniform(0.28, 0.74))]
        start = spot[:3] + (0.0, mesh.random.uniform(-1.8, 1.8), -spot[3] * 0.85)
        long = mesh.random.uniform(2.0, 8.5)
        mesh.tube("bark", [start + (0.3 * math.sin(share * 4.0 + long), 0.25 * math.sin(share * 3.0), -long * share) for share in np.linspace(0, 1, 7)], 0.06, wood.BARK[1] * 0.8, 5)

        if mesh.detail:
            for share in np.linspace(0.3, 0.95, 5):
                mesh.leaves(start + (0.3 * math.sin(share * 4.0 + long), 0.25 * math.sin(share * 3.0), -long * share), (0.35, 0.35, 0.5), 12, [grown.VINE, wood.MOSS[0]], 0.24, 0.0)

    lamps = []

    for row, hand in ((3, 1.0), (len(path) // 2, -1.0), (len(path) - 4, 1.0)):
        lamps.append(hung_lamp(mesh, path[row] + sides[row] * hand * 2.0 + UP * 0.1, -sides[row] * hand * 0.8))

    return {"lamps": lamps, "way": [path[0], path[len(path) // 2], path[-1]]}


def slabs(mesh: Mesh) -> dict:
    """From the square up to the hollow: worn slabs between two roots."""
    marks = np.arange(46.0, 12.0, -0.62)
    before = None

    for number, away in enumerate(marks if mesh.detail else marks[::3]):
        shift = 0.8 * math.sin(away * 0.17)
        z = float(wood.ground(0.0, away)) + 0.1
        wide = 3.6 + 0.5 * math.sin(away * 1.9)

        for part, (at, size) in enumerate(((-0.26, 0.5), (0.26, 0.47)) if number % 2 else ((-0.32, 0.36), (0.1, 0.46), (0.42, 0.18))):
            tone = mesh.tone(mesh.random.choice([srgb("9C978A"), srgb("8B877B"), srgb("ACA698")]))
            mesh.block("stone", (shift + at * wide, away + mesh.random.uniform(-0.05, 0.05), z - 0.17 + mesh.random.uniform(-0.03, 0.03)), (wide * size - 0.05, (0.68 if mesh.detail else 1.9), 0.34), tone, 0.05)

        spots = [np.array([shift + side * wide * 0.5, away, z]) for side in (-1.0, 1.0)]

        if before is not None and mesh.detail:
            mesh.solid([spot - UP * drop for spot in (*before, *spots) for drop in (0.0, 0.4)])

        before = spots

    return {}


def shrine(mesh: Mesh) -> dict:
    """In the hollow of the trunk: the last hand's breadth of the link that no root has covered, rubbed bright, with the
    nails and rings people leave there. Origin on the ground in the mouth, the depth toward -y."""
    lamps = []
    mesh.lathe("link", (0.0, -3.9, -0.4), [(0.0, 0.0), (1.05, 0.0), (0.98, 0.9), (0.8, 1.6), (0.45, 2.05), (0.0, 2.2)], 18 if mesh.detail else 8, srgb("8A8783"), squash=0.8)
    mesh.lathe("link", (0.12, -3.2, 0.85), [(0.0, -0.36), (0.3, -0.22), (0.36, 0.0), (0.3, 0.24), (0.0, 0.36)], 12, srgb("D9CFB6"), squash=0.4)
    mesh.block("stone", (0.0, -2.55, 0.28), (2.3, 0.75, 0.56), mesh.tone(srgb("9C978A")), 0.06)
    mesh.block("stone", (0.0, -2.5, 0.6), (2.6, 0.95, 0.12), mesh.tone(srgb("ACA698")), 0.04)
    mesh.solid_box((-1.3, -4.6, 0.0), (1.3, -2.05, 1.4))
    dice = mesh.random

    for number in range(16 if mesh.detail else 0):  # candles, on the slab and on the floor
        x, y, z = (dice.uniform(-1.15, 1.15), dice.uniform(-2.85, -2.15), 0.66) if number < 9 else (dice.choice((-1.0, 1.0)) * dice.uniform(1.4, 1.9), dice.uniform(-3.4, -1.0), 0.0)
        tall = dice.uniform(0.08, 0.3)
        mesh.lathe("ware", (x, y, z), [(0.035, 0.0), (0.035, tall), (0.0, tall + 0.005)], 7, srgb("EADFC4"))
        mesh.lathe("lantern", (x, y, z + tall + 0.045), [(0.0, -0.035), (0.016, -0.01), (0.0, 0.05)], 6, srgb("FFC46B"))

    for row in range(5 if mesh.detail else 1):  # strings of iron: nails, rings, old keys
        y, z = -0.9 - row * 0.75, 3.7 - row * 0.12
        half = 2.0 - row * 0.16
        line = [np.array([share * half, y, z - 0.45 * (1.0 - share * share)]) for share in np.linspace(-1, 1, 15)]
        mesh.tube("straw", line, 0.014, ROPE, 4)

        for spot in line[1:-1]:
            long = dice.uniform(0.18, 0.7)
            mesh.tube("straw", [spot, spot - UP * long], 0.006, ROPE, 3)
            low, kind = spot - UP * long, dice.randrange(3)
            tone = mesh.tone(dice.choice([IRON * 1.6, srgb("8C4A30"), srgb("5F9C98")]))

            if kind == 0:
                mesh.tube("iron", [low, low - UP * 0.16], 0.012, tone, 5)
                mesh.lathe("iron", low, [(0.03, -0.012), (0.03, 0.0), (0.0, 0.006)], 6, tone)
            elif kind == 1:
                mesh.tube("iron", [low + (0.055 * math.cos(a), 0.0, -0.055 + 0.055 * math.sin(a)) for a in np.linspace(0, math.tau, 10)], 0.011, tone, 5)
            else:
                mesh.tube("iron", [low, low - UP * 0.13], 0.011, tone, 5)
                mesh.tube("iron", [low + (0.03 * math.cos(a), 0.0, 0.03 + 0.03 * math.sin(a)) for a in np.linspace(0, math.tau, 9)], 0.009, tone, 4)
                mesh.block("iron", low - UP * 0.11 + (0.025, 0, 0), (0.05, 0.014, 0.035), tone, 0.004)

    for x in (-1.55, 1.55):
        mesh.beam((x, -0.4, 0.0), (x, -0.4, 2.7), 0.12, 0.12, mesh.tone(TIMBER), (0, 1, 0))
        mesh.beam((x, -0.4, 2.62), (x * 0.66, -0.4, 2.7), 0.08, 0.08, mesh.tone(TIMBER))
        lamps.append(lantern(mesh, np.array([x * 0.7, -0.4, 2.66])))

    return {"lamps": lamps, "glow": [(0.0, -2.4, 1.6)]}


def lights(mesh: Mesh) -> dict:
    """Lines of small lanterns from the iron overhead down to posts round the square."""
    hub = grown.LINK_MIDDLE + grown.LINK_LONG * 38.9 - UP * 5.2
    lamps = []

    for number, (x, y) in enumerate(((-12.5, 45.0), (-13.5, 58.0), (-4.0, 65.5), (7.0, 65.0), (14.0, 56.0), (12.5, 44.5))):
        foot = np.array([x, y, float(wood.ground(x, y))])
        head = foot + UP * 4.6
        mesh.beam(foot - UP * 0.5, head + UP * 0.2, 0.2, 0.2, mesh.tone(TIMBER), (0, 1, 0))
        mesh.lathe("iron", head + UP * 0.2, [(0.13, 0.0), (0.09, 0.1), (0.0, 0.22)], 8, IRON)
        mesh.solid_box(tuple(foot + (-0.12, -0.12, 0.0)), tuple(foot + (0.12, 0.12, 4.0)))
        reach = np.linalg.norm(hub - head)
        line = [head + (hub - head) * share - UP * reach * 0.12 * math.sin(math.pi * share) ** 1.2 for share in np.linspace(0, 1, 40 if mesh.detail else 10)]
        mesh.tube("straw", line, 0.03 if mesh.detail else 0.05, ROPE * 0.7, 5)

        for row in range(2, len(line) - 3, 3 if mesh.detail else 2):  # paper globes, amber and cream
            low = line[row] - UP * 0.35
            size = 0.2 if mesh.detail else 0.3
            mesh.lathe("lantern", low, [(0.0, -size), (size * 0.8, -size * 0.55), (size, 0.0), (size * 0.8, size * 0.55), (0.0, size)], 8 if mesh.detail else 5, srgb("FFD9A0") if (row + number) % 2 else srgb("FFB65E"))

        lamps.append(tuple(line[len(line) // 12] - UP * 0.4))

    return {"lamps": lamps}


PIECES = {"climb": climb, "root_bridge": root_bridge, "slabs": slabs, "shrine": shrine, "lights": lights}
