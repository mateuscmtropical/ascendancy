"""The tree of Holdfast: a trunk as wide as a house, risen through a fallen link of the great chain whose two sides it has
swallowed, roots that spill down the mound, and boughs that hold a crown in pads, blue-green from the iron it drinks.
The leaves are instances of one clump (`crown_clump`), at the spots this file writes into plan.json.

The link itself is art/anchorfoot/link.gltf: features/town/holdfast_tree.gd stands it where LINK_* say."""

import math
import random

import numpy as np

import holdfast_wood as wood
from haven_mesh import Mesh, noise, smooth_step, srgb, unit
from haven_house import UP

HIGH = 64.0  # where the trunk ends and only boughs go on
DOOR = math.radians(90.0)  # the hollow looks north, at the square
LINK_MIDDLE = np.array([0.0, 0.0, 27.0])
LINK_WAY = math.radians(110.0)  # where its high end points
LINK_RISE = math.radians(45.0)
LINK_SIDE = 18.4  # from its middle to the middle of each side
LINK_LONG = np.array([math.cos(LINK_WAY) * math.cos(LINK_RISE), math.sin(LINK_WAY) * math.cos(LINK_RISE), math.sin(LINK_RISE)])
LINK_ACROSS = np.array([math.sin(LINK_WAY), -math.cos(LINK_WAY), 0.0])  # east side
HOLLOW = (2.5, 5.6, 4.6)  # half width, height, how far in from the bark
# way (degrees), how far out it ends, radius at the trunk, how high it arches and where along it
ROOTS = [
    (56.0, 43.0, 3.0, 0.0, 0.0),
    (30.0, 57.0, 2.7, 0.0, 0.0),
    (5.0, 47.0, 3.3, 0.0, 0.0),
    (-76.0, 50.0, 3.0, 0.0, 0.0),
    (-108.0, 71.0, 3.1, 8.0, 57.0),
    (-146.0, 53.0, 2.8, 0.0, 0.0),
    (187.0, 76.0, 3.3, 8.6, 58.0),
    (156.0, 52.0, 2.8, 0.0, 0.0),
    (128.0, 42.0, 3.0, 0.0, 0.0),
]
RAMP = -20.0  # the root one walks up, under the iron
# nodes of the boughs (way in degrees, away, height, radius), and the pads of leaves: (share along it, size)
BOUGHS = [
    ([(20, 2, 11, 5.0), (20, 10.5, 20.5, 5.6), (20, 18.6, 27.5, 6.3), (17, 29, 36, 3.9), (12, 40, 47, 2.4), (8, 50, 52, 1.2)], [(0.72, 11.0), (1.0, 16.0)]),
    ([(200, 2, 19, 4.6), (200, 10.5, 27, 5.2), (201, 18.4, 32.5, 6.2), (206, 28, 41, 3.8), (212, 38, 53, 2.3), (216, 47, 59, 1.1)], [(0.7, 10.0), (1.0, 15.0)]),
    ([(80, 1, 55, 4.2), (80, 9, 64, 3.6), (74, 20, 71, 2.8), (66, 32, 79, 1.9), (62, 42, 82, 0.9)], [(0.62, 10.0), (1.0, 15.0)]),
    ([(130, 1, 56, 4.0), (132, 8, 67, 3.4), (140, 17, 78, 2.6), (147, 28, 86, 1.7), (150, 36, 90, 0.8)], [(0.66, 11.0), (1.0, 15.0)]),
    ([(175, 1, 53, 3.8), (176, 10, 61, 3.2), (170, 24, 67, 2.4), (166, 38, 74, 1.5), (164, 48, 76, 0.8)], [(0.6, 9.0), (1.0, 14.0)]),
    ([(250, 1, 55, 4.0), (250, 10, 63, 3.4), (258, 22, 72, 2.6), (264, 34, 80, 1.7), (268, 44, 82, 0.8)], [(0.62, 10.0), (1.0, 15.5)]),
    ([(310, 1, 54, 4.0), (310, 10, 62, 3.3), (304, 23, 69, 2.5), (300, 36, 73, 1.6), (298, 47, 73, 0.8)], [(0.62, 10.0), (1.0, 14.5)]),
    ([(345, 1, 57, 3.8), (347, 8, 69, 3.2), (353, 18, 80, 2.4), (0, 29, 88, 1.5), (4, 36, 91, 0.7)], [(0.66, 10.0), (1.0, 14.0)]),
    ([(40, 0, 58, 4.6), (45, 3, 72, 3.6), (30, 6, 85, 2.6), (350, 8, 97, 1.7), (340, 9, 104, 0.8)], [(0.7, 13.0), (1.0, 17.0)]),
    ([(220, 1, 60, 3.8), (222, 6, 74, 3.0), (232, 14, 86, 2.1), (238, 22, 95, 1.3), (240, 27, 98, 0.7)], [(0.64, 11.0), (1.0, 15.0)]),
]  # fmt: skip
LEAF = [srgb(tone) for tone in ("4FB7A4", "3FA596", "6CC8AC", "58B596", "86D2AE")]
VINE = srgb("55703C")


def center(z):
    """The trunk leans to the lagoon and back."""
    z = np.asarray(z, dtype=float)

    return np.stack([3.6 * np.sin(np.clip(z, 0.0, HIGH) / HIGH * math.pi * 0.9), 2.2 * np.sin(np.clip(z, 0.0, HIGH) / HIGH * math.pi * 1.5), z], -1)


def girth(z):
    z = np.asarray(z, dtype=float)

    return 6.4 + 3.1 * np.exp(-np.maximum(z, 0.0) / 13.0) + 1.8 * np.exp(-np.maximum(z, 0.0) / 3.5) + 1.6 * smooth_step(46.0, HIGH, z)


def bark_at(turn, z):
    """Radius of the trunk that way at that height: ribs over the roots, long furrows between them."""
    turn, z = np.broadcast_arrays(np.asarray(turn, dtype=float), np.asarray(z, dtype=float))
    reach = girth(z)

    for way, _end, size, _arch, _at in [*ROOTS, (RAMP, 50.0, 3.2, 0.0, 0.0)]:
        off = (turn - math.radians(way) - 0.012 * z + math.pi) % math.tau - math.pi
        reach = reach + size * 0.95 * np.exp(-((off / 0.2) ** 2)) * np.exp(-np.maximum(z, 0.0) / 7.0) + 0.5 * np.exp(-((off / 0.16) ** 2)) * np.exp(-np.maximum(z, 0.0) / 34.0)

    strand = np.sin(turn * 5.0 + z * 0.055 + 0.9 * np.sin(z * 0.06))
    reach = reach + 0.62 * np.sign(strand) * np.abs(strand) ** 0.8 * smooth_step(2.0, 16.0, z) + 0.35 * np.sin(turn * 3.0 - z * 0.08)
    furrow = np.sin(turn * 17.0 + z * 0.09 + 1.3 * np.sin(z * 0.13)) * 0.17 + np.sin(turn * 29.0 - z * 0.05 + 0.8 * np.sin(z * 0.21)) * 0.1

    return reach + furrow


def trunk(mesh: Mesh) -> None:
    sides = 216 if mesh.detail else 40
    low = np.arange(-1.6, 9.0, 0.34 if mesh.detail else 1.7)
    rows = np.concatenate([low, np.arange(low[-1] + 0.8, HIGH, 0.9 if mesh.detail else 4.0), [HIGH]])
    turns = np.linspace(0.0, math.tau, sides + 1)
    turn, z = np.meshgrid(turns, rows)
    reach = bark_at(turn, z)
    # The hollow: a pointed arch pressed into the bark under the square's side.
    half, tall, deep = HOLLOW
    off = (turn - DOOR + math.pi) % math.tau - math.pi
    width = half * np.sqrt(np.clip(1.0 - (np.clip(z, 0.0, None) / tall) ** 2.2, 0.0, 1.0))
    edge = width - np.abs(off) * (reach - 1.5)
    inside = smooth_step(-0.45, 0.35, edge) * (z < tall)
    reach = reach + 0.5 * np.exp(-((edge / 0.5) ** 2)) * (z < tall + 0.6) * (inside < 0.5) - inside * np.minimum(deep, reach - 3.0)
    hearts = center(rows)
    grid = np.stack([hearts[:, None, 0] + np.cos(turn) * reach, hearts[:, None, 1] + np.sin(turn) * reach, z], -1)
    lumps = (noise(grid.reshape(-1, 3), 0.3, 61) - 0.5).reshape(turn.shape)
    lumps[:, -1] = lumps[:, 0]
    grid[..., :2] += np.stack([np.cos(turn), np.sin(turn)], -1) * (lumps * 0.8 * (1.0 - inside))[..., None]
    wood.bark(mesh, grid, hearts, 0.55)
    mesh.sheet("bark", np.array([grid[-1], hearts[-1] + (grid[-1] - hearts[-1]) * 0.05 + UP * 1.5]), wood.BARK[1])

    if not mesh.detail:
        return

    # Collision: wedges, with the hollow left open.
    parts = 18

    for number in range(parts):
        way, last = math.tau * (number - 0.5) / parts + DOOR, math.tau * (number + 0.5) / parts + DOOR
        is_door = number == 0
        levels = [(tall - 0.4, 14.0), (14.0, 40.0), (40.0, HIGH)] if is_door else [(-1.5, 4.0), (4.0, 14.0), (14.0, 40.0), (40.0, HIGH)]

        for bottom, top in levels:
            spots = [center(level) + np.array([math.cos(turn), math.sin(turn), 0.0]) * share for level in (bottom, top) for turn in (way, last) for share in (2.0, float(bark_at(turn, level)) - 0.1)]
            mesh.solid(spots)

    mesh.solid([center(level) + np.array([math.cos(turn), math.sin(turn), 0.0]) * 4.4 for level in (-1.0, tall) for turn in np.linspace(0, math.tau, 13)[:-1]])


def root_nodes(way: float, end: float, size: float, arch: float, where: float) -> list:
    """From inside the trunk down the mound, half sunk, with a stride over the path where it arches."""
    nodes = []
    marks = [5.0, 10.0, 14.0, 19.0, 25.0, 31.0, 37.0, 43.0, 49.0, 55.0, 61.0, 67.0, 73.0]

    for number, away in enumerate([mark for mark in marks if mark < end] + [end]):
        share = away / end
        turn = math.radians(way) + 0.16 * math.sin(away * 0.11 + way) * min(share * 2.0, 1.0)
        x, y = math.cos(turn) * away, math.sin(turn) * away
        radius = size * (1.0 - 0.62 * share) * (0.35 if away == end else 1.0)
        rise = 5.2 * math.exp(-(away - 5.0) / 6.0) + radius * 0.25 + 0.7 * math.sin(away * 0.3 + way * 2.0)
        rise += arch * math.exp(-(((away - where) / 8.0) ** 2)) if arch else 0.0
        nodes.append((x, y, float(wood.ground(x, y)) + rise - (radius * 1.6 if away == end else 0.0), radius))

    return nodes


def roots(mesh: Mesh) -> None:
    for number, (way, end, size, arch, where) in enumerate(ROOTS):
        line = wood.bough(mesh, root_nodes(way, end, size, arch, where), 18, 0.9, 0.95, number + 3, ropes=0.17)

        if mesh.detail:
            wood.body(mesh, line[9:], 4)

        # Fingers that part from the root and go down beside it.
        for hand, start in ((1.0, 0.36), (-1.0, 0.55), (1.0, 0.72)):
            spot = line[int(len(line) * start)]
            along = unit(line[int(len(line) * start) + 1][:3] - spot[:3])
            side = unit(np.cross(UP, along)) * hand
            nodes = []

            for step, share in enumerate((0.0, 0.3, 0.6, 0.85, 1.0)):
                at = spot[:3] + (along * 0.75 + side * 0.65) * share * (9.0 + number % 3 * 2.0) + side * 1.2 * math.sin(share * 5.0 + number)
                thick = spot[3] * 0.5 * (1.0 - 0.75 * share)
                level = float(wood.ground(at[0], at[1])) + thick * 0.3 - (0.8 if share == 1.0 else 0.0)
                nodes.append((at[0], at[1], spot[2] + (level - spot[2]) * min(share * 1.7, 1.0), thick))

            wood.bough(mesh, nodes, 10, 0.8, 0.9, number + step)

    if mesh.detail:  # thin ones, all over the mound
        for _ in range(46):
            way, start = mesh.random.uniform(0, math.tau), mesh.random.uniform(11.0, 30.0)

            if abs((way - DOOR + math.pi) % math.tau - math.pi) < 0.3:
                continue

            nodes = []

            for share in np.linspace(0.0, 1.0, 6):
                away = start + share * mesh.random.uniform(9.0, 13.0)
                turn = way + 0.12 * math.sin(share * 5.0 + way * 7.0)
                x, y = math.cos(turn) * away, math.sin(turn) * away
                nodes.append((x, y, float(wood.ground(x, y)) + 0.12 - 0.5 * share**6, 0.42 * (1.0 - 0.8 * share)))

            wood.bough(mesh, nodes, 7, 0.7, 0.8, int(way * 10))


def bough_nodes(rings: list) -> list:
    made = []

    for way, away, z, radius in rings:
        heart = center(min(z, HIGH))
        made.append((heart[0] + math.cos(math.radians(way)) * away, heart[1] + math.sin(math.radians(way)) * away, z, radius))

    return made


def pad(mesh: Mesh, at, size: float) -> list:
    """The leaves at one end: an umbrella of clumps, big over the middle, small and low at the rim."""
    clumps = [(*(np.asarray(at) + UP * size * 0.42), size * 0.56)]

    for ring, (reach, lift, share, count) in enumerate(((0.52, 0.34, 0.47, 6), (0.95, 0.06, 0.38, 10))):
        for number in range(count):
            way = math.tau * (number + 0.5 * ring) / count + mesh.random.uniform(-0.25, 0.25)
            away = size * reach * mesh.random.uniform(0.86, 1.12)
            clumps.append((at[0] + math.cos(way) * away, at[1] + math.sin(way) * away, at[2] + size * (lift + mesh.random.uniform(-0.08, 0.08)), size * share * mesh.random.uniform(0.85, 1.15)))

    return clumps


def carry(mesh: Mesh, tip, size: float, number: int) -> None:
    """What holds a pad up: boughs that fork, no two alike, and end up inside the leaves."""
    count = 5 if mesh.detail else 3
    chance = random.Random(number * 31 + int(size * 10))

    for branch in range(count):
        way = math.tau * branch / count + number + chance.uniform(-0.4, 0.4)
        long = size * chance.uniform(0.5, 0.72)
        rise = size * chance.uniform(0.26, 0.36)
        out = np.array([math.cos(way), math.sin(way), 0.0])
        bend = np.array([-out[1], out[0], 0.0]) * long * chance.uniform(-0.22, 0.22)
        fork = tip + out * long * 0.55 + bend + UP * rise * 0.3
        wood.bough(mesh, [(*(tip - UP * 0.3), 0.6), (*(tip + out * long * 0.25 + bend * 0.7), 0.46), (*fork, 0.32), (*(tip + out * long + UP * rise), 0.1)], 7, 1.3, 0.3, branch)

        if mesh.detail:
            turn = way + chance.choice([-1.0, 1.0]) * chance.uniform(0.55, 0.95)
            side = np.array([math.cos(turn), math.sin(turn), 0.0])
            wood.bough(mesh, [(*fork, 0.26), (*(fork + side * long * 0.28 + UP * rise * 0.3), 0.18), (*(fork + side * long * 0.55 + UP * rise * 0.8), 0.07)], 6, 1.3, 0.3, branch + 9)


def boughs(mesh: Mesh) -> list:
    clumps = []

    for number, (rings, pads) in enumerate(BOUGHS):
        line = wood.bough(mesh, bough_nodes(rings), 18, 1.0, 0.75, number + 1, ropes=0.12)

        for share, size in pads:
            spot = line[min(int(len(line) * share), len(line) - 1)]
            away = unit([spot[0], spot[1], 0.0])
            hand = -1.0 if number % 2 else 1.0
            tip = spot[:3] + UP * size * 0.2

            if share < 1.0:  # a bough of its own, to one side
                aside = np.array([-away[1], away[0], 0.0]) * hand
                tip = spot[:3] + aside * size * 1.35 + away * size * 0.5 + UP * size * 0.75
                middle = spot[:3] + aside * size * 0.6 + away * size * 0.35 + UP * size * 0.22
                wood.bough(mesh, [(*spot[:3], spot[3] * 0.62), (*middle, spot[3] * 0.45), (*tip, spot[3] * 0.2)], 10, 1.1, 0.6, number + 5)

            carry(mesh, tip, size, number)
            clumps += pad(mesh, tip, size)

        for _ in range(9 if mesh.detail else 3):  # roots that hang from the bough and never reached the ground
            spot = line[int(len(line) * mesh.random.uniform(0.35, 0.95))]
            long = mesh.random.uniform(5.0, 17.0)
            sway = np.array([mesh.random.uniform(-1, 1), mesh.random.uniform(-1, 1), 0.0])
            start = spot[:3] - UP * spot[3] * 0.7
            mesh.tube("bark", [start + sway * share * 1.2 * math.sin(share * 3.0) - UP * long * share for share in np.linspace(0, 1, 9 if mesh.detail else 3)], 0.09 if mesh.detail else 0.16, wood.BARK[1] * 0.8, 5)

            if mesh.detail:
                for share in np.linspace(0.25, 0.95, 7):
                    mesh.leaves(start + sway * share * 1.2 * math.sin(share * 3.0) - UP * long * share, (0.45, 0.45, 0.7), 16, [VINE, wood.MOSS[0]], 0.3, 0.0)

    return clumps


def tree(mesh: Mesh) -> dict:
    trunk(mesh)
    roots(mesh)
    clumps = boughs(mesh)

    return {"clumps": clumps} if mesh.detail else {}


def _cards(mesh: Mesh, count: int, size: float) -> None:
    """Leaf cards round a ball of radius 1, lit as the ball is."""
    for number in range(count):
        # Even over the ball, the under side too: it is what who stands below sees.
        high = 1.0 - 1.96 * (number + 0.5) / count
        way = number * 2.39996
        flat = math.sqrt(max(1.0 - high * high, 0.0))
        out = np.array([math.cos(way) * flat, math.sin(way) * flat, high])
        facing = unit(out + np.array([mesh.random.gauss(0, 0.45) for _ in range(3)]))
        across = unit(np.cross(facing, [mesh.random.gauss(0, 1) for _ in range(3)]))
        up = np.cross(facing, across)
        reach = size * mesh.random.uniform(0.8, 1.2)
        spot = out * mesh.random.uniform(0.66, 1.0) * np.array([1.0, 1.0, 0.84])
        corners = [spot + (across * a + up * b) * reach for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        shade = 0.6 + 0.4 * smooth_step(-0.7, 0.8, out[2])
        tone = np.ones(3) * shade * mesh.random.uniform(0.9, 1.08)
        mesh.add("crown", corners, np.tile(unit(out + UP * 0.25), (4, 1)), [[0, 1, 2], [0, 2, 3]], np.clip(tone, 0.0, 1.0), [(0, 1), (1, 1), (1, 0), (0, 0)])


def crown_clump(mesh: Mesh) -> dict:
    rings = [(math.cos(tilt) * 0.56, math.sin(tilt) * 0.45) for tilt in np.linspace(-1.45, 1.5, 7 if mesh.detail else 4)]
    mesh.lathe("core", (0, 0, 0), [(max(radius, 0.0), z) for radius, z in rings], 11 if mesh.detail else 7, np.ones(3) * 0.42)
    _cards(mesh, 132 if mesh.detail else 32, 0.38 if mesh.detail else 0.58)

    return {}


PIECES = {"tree": tree, "crown_clump": crown_clump}
