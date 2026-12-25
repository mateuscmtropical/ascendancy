"""The village in the roots: houses under shingles as green as the leaves above them, burrows dug where a root makes the
roof, stalls under old sails, the yard where fallen leaves are boiled into Holdfast blue, and the boats of the lagoon.
Front toward -y, origin on the ground at the door. Numbers are Claude's, the owner chose none."""

import math

import numpy as np

import haven_homes as homes
import haven_house as h
import holdfast_wood as wood
from haven_house import IRON, PALE_TIMBER, SHUTTER, STONE, TIMBER, UP, srgb
from haven_mesh import Mesh, unit
from lake_works import coil, hull
from wayside_works import boulder, weeds

SAIL, PATCH = srgb("E9DFC4"), srgb("CDBE98")
ROPE = srgb("B79C6C")
DYES = [srgb(tone) for tone in ("2F8F86", "4FB0A0", "2B6F8C", "D8A94E", "7FC4AE")]
DAUB = srgb("EFE3C6")
COPPER = srgb("B8683E")

HOUSES = {
    "house_wide": {"wide": 8.4, "deep": 6.8, "stone": 2.7, "storeys": [2.4], "out": 0.5, "ridge": "side", "pitch": 1.05, "hip": 0.35, "sag": 0.3, "plaster": "cream", "tiles": "teal", "shutter": "ochre", "brace": ["arch"], "windows": [(0.16, 0.38, 0.62, 0.84)], "door": 0.5, "low": (0.18, 0.82), "door_color": "ochre", "lamp": 0.36, "chimney": (-2.9, 4.4, 4.6), "stack": (1.1, 0.9), "dormers": (-1.8, 1.8), "bays": 7, "vine": (0, 0.94, 4.6, 1.5), "boxes": (0,)},
    "house_tall": {"wide": 6.0, "deep": 6.0, "stone": 2.8, "storeys": [2.4, 2.2], "out": 0.55, "ridge": "front", "pitch": 1.2, "sag": 0.25, "plaster": "sage", "tiles": "teal", "shutter": "red", "brace": ["cross", "fan"], "windows": [(0.28, 0.72), (0.5,)], "door": 0.32, "low": (0.74,), "door_color": "red", "lamp": 0.55, "chimney": (1.9, 4.2, 5.4), "bays": 5, "oriel": (0.5, 3.0, 2.2), "vine": (0, 0.06, 5.2, 1.2)},
    "house_long": {"wide": 10.6, "deep": 6.2, "stone": 2.6, "storeys": [0.9], "out": 0.0, "ridge": "side", "pitch": 1.1, "hip": 0.4, "sag": 0.35, "plaster": "ochre", "tiles": "thatch", "brace": ["cross"], "windows": [()], "door": 0.36, "low": (0.12, 0.62, 0.86), "door_color": "green", "lamp": 0.24, "chimney": (3.6, 4.0, 5.2), "stack": (1.3, 1.0), "dormers": (-2.8, 0.4), "bays": 9, "vine": (0, 0.74, 2.8, 1.8)},
    "house_low": {"wide": 6.6, "deep": 5.6, "stone": 2.5, "storeys": [0.8], "out": 0.0, "ridge": "front", "pitch": 1.25, "sag": 0.28, "plaster": "rose", "tiles": "teal", "brace": ["cross"], "windows": [()], "door": 0.5, "low": (0.18, 0.82), "door_color": "blue", "lamp": 0.34, "chimney": (2.0, 3.6, 4.4), "bays": 5},
}  # fmt: skip


def arch(half: float, tall: float, count: int, low: float = 0.0) -> list:
    """(x, z) of an arch: straight legs a little, then round."""
    return [(-half, low)] + [(half * math.cos(turn), tall - half * 0.92 + half * 0.92 * math.sin(turn)) for turn in np.linspace(math.pi, 0.0, count)] + [(half, low)]


def round_door(mesh: Mesh, x: float, y: float, half: float, tall: float, color) -> None:
    line = arch(half, tall, 15 if mesh.detail else 7)
    boards = 6 if mesh.detail else 1

    for number in range(boards):
        low, high = -half + 2 * half * number / boards, -half + 2 * half * (number + 1) / boards
        middle = (low + high) * 0.5
        top = tall - half * 0.92 + half * 0.92 * math.sqrt(max(1.0 - (abs(middle) / half) ** 2, 0.0)) if boards > 1 else tall * 0.94
        mesh.block("wood", (x + middle, y - 0.05, top * 0.5), (top, (high - low) - 0.012, 0.1), mesh.tone(color, 0.06), 0.012, [(0, 0, 1), (1, 0, 0), (0, 1, 0)])

    mesh.tube("wood", [(x + a * 1.08, y - 0.08, z * 1.03) for a, z in line], 0.11, mesh.tone(TIMBER), 7)

    if mesh.detail:
        for z in (tall * 0.3, tall * 0.68):
            mesh.block("iron", (x - half * 0.35, y - 0.12, z), (half * 1.1, 0.02, 0.07), IRON, 0.006)

        mesh.tube("iron", [(x + half * 0.6 + 0.07 * math.cos(a), y - 0.14, tall * 0.48 + 0.07 * math.sin(a)) for a in np.linspace(0, math.tau, 10)], 0.013, IRON, 5)


def round_window(mesh: Mesh, x: float, y: float, z: float, size: float) -> None:
    turns = np.linspace(0, math.tau, 17 if mesh.detail else 9)
    mesh.polygon("glass", [(x + size * math.cos(a), y - 0.04, z + size * math.sin(a)) for a in turns[:-1]], np.ones(3))
    mesh.tube("wood", [(x + size * 1.06 * math.cos(a), y - 0.07, z + size * 1.06 * math.sin(a)) for a in turns], 0.075, mesh.tone(PALE_TIMBER), 6)

    if mesh.detail:
        mesh.beam((x, y - 0.07, z - size), (x, y - 0.07, z + size), 0.045, 0.045, mesh.tone(PALE_TIMBER), (0, 1, 0))
        mesh.beam((x - size, y - 0.07, z), (x + size, y - 0.07, z), 0.045, 0.045, mesh.tone(PALE_TIMBER))


def burrow(mesh: Mesh) -> dict:
    """A house dug into the mound: daub front, turf over it, and the root that holds it all up."""
    half, tall, deep = 3.3, 3.5, 6.4
    count = 25 if mesh.detail else 11
    front = arch(half, tall, count, -0.5)
    mesh.polygon("plaster", [(x, 0.0, z) for x, z in front], DAUB)
    lines = []

    for y in np.linspace(-0.55, deep, 13 if mesh.detail else 5):
        share = max(y, 0.0) / deep
        grow = 1.1 - 0.42 * share**2
        lines.append([(x * grow * 1.06, y, (z + 0.12) * grow - 1.2 * share**2) for x, z in arch(half + 0.25, tall + 0.35, count, -0.6)])

    turf = np.array(lines)
    bumps = wood.noise(turf.reshape(-1, 3), 0.8, 4).reshape(turf.shape[:2]) - 0.5
    turf[..., 2] += bumps * 0.35
    tone = wood.MOSS[1] + (wood.MOSS[2] - wood.MOSS[1]) * np.clip(bumps + 0.5, 0, 1)[..., None]
    mesh.sheet("lawn", turf, tone.reshape(-1, 3), both=True)
    under = np.array([[(x * 0.9, y, z - 0.18) for x, y, z in lines[0]], lines[0]])
    mesh.sheet("bark", under, wood.BARK[1], both=True)
    mesh.sheet("lawn", np.array([lines[-1], [(x * 0.2, deep + 0.6, -0.8) for x, _y, _z in lines[-1]]]), wood.MOSS[1], both=True)
    root = [(-4.6, -0.5, -0.6, 0.34), (-4.05, -0.45, 0.9, 0.46), (-3.2, -0.4, 2.6, 0.54), (-1.5, -0.35, 3.95, 0.6), (0.4, -0.35, 4.25, 0.6), (2.6, -0.45, 3.1, 0.52), (3.75, -0.7, 1.3, 0.42), (4.3, -1.1, -0.4, 0.3)]
    wood.bough(mesh, root, 14, 0.4, 0.8, 9)
    wood.bough(mesh, [(1.9, -0.45, 3.65, 0.34), (2.5, 1.6, 3.6, 0.36), (3.4, 3.6, 2.0, 0.32), (4.1, 5.0, -0.3, 0.2)], 10, 0.4, 0.8, 4)
    round_door(mesh, -0.75, 0.0, 0.78, 2.15, SHUTTER["ochre"])
    round_window(mesh, 1.55, 0.0, 1.55, 0.58)

    for x, wide in ((-2.55, 0.9), (0.75, 0.9), (1.75, 0.8), (2.6, 0.7)):
        mesh.block("stone", (x, -0.06, 0.14), (wide, 0.26, 0.6), mesh.tone(mesh.random.choice(STONE)), 0.05)

    boulder(mesh, (-0.75, -0.75, 0.0), (1.7, 0.95, 0.24), STONE[3], 0.2, 3)
    lamp = h.lantern(mesh, np.array([-1.95, -0.42, 2.35]))
    mesh.beam((-1.95, 0.0, 2.4), (-1.95, -0.5, 2.4), 0.07, 0.07, TIMBER)
    smoke = h.chimney(mesh, 1.2, 3.6, 2.0, 5.2, (0.8, 0.7), 0.12)
    mesh.block("wood", (1.55, -0.28, 0.82), (1.4, 0.3, 0.22), mesh.tone(PALE_TIMBER), 0.02)

    if mesh.detail:
        for number in range(9):
            mesh.leaves((0.95 + number * 0.15, -0.3, 1.02), (0.13, 0.13, 0.14), 14, [*h.GREENS[:2], h.FLOWERS[number % 3]], 0.09, 0.4)

        weeds(mesh, [(-3.0, -0.5), (3.2, -0.6), (2.4, -0.55), (-2.2, -0.4)], 15, 0.4)

        for _ in range(60):
            x, y = mesh.random.uniform(-2.6, 2.6), mesh.random.uniform(0.2, 5.0)
            grow = 1.1 - 0.42 * (y / deep) ** 2
            z = (tall + 0.35 - (half + 0.25) * 0.92 + (half + 0.25) * 0.92 * math.sqrt(max(1 - (x / (half + 0.25) / grow) ** 2, 0.0)) + 0.1) * grow - 1.2 * (y / deep) ** 2
            mesh.leaves((x, y, z + 0.3), (0.22, 0.22, 0.2), 8, [wood.MOSS[0], wood.MOSS[2], h.FLOWERS[2]] if mesh.random.random() < 0.3 else wood.MOSS, 0.2, 0.8)

    mesh.solid([(x, y, z) for x, z in front[::4] + [front[-1]] for y in (0.0, deep * 0.75)])
    mesh.solid([(3.3, -1.0, 0.0), (4.2, -1.3, 0.0), (3.9, -0.4, 0.0), (3.2, -0.4, 2.6), (3.7, -0.8, 1.8)])

    return {"lamps": [lamp], "smoke": [smoke]}


def sail(mesh: Mesh, corners: list, sag: float, color, both: bool = True) -> None:
    """An old sail stretched over four corners: seams, patches and a hem of rope."""
    a, b, c, d = (np.asarray(corner, dtype=float) for corner in corners)
    count = 17 if mesh.detail else 5
    grid, tone = [], []

    for v in np.linspace(0, 1, count):
        for u in np.linspace(0, 1, count):
            spot = (a * (1 - u) + b * u) * (1 - v) + (d * (1 - u) + c * u) * v
            spot = spot - UP * sag * 16 * u * (1 - u) * v * (1 - v)
            grid.append(spot)
            seam = 0.86 if abs((u * 5) % 1.0 - 0.5) > 0.42 else 1.0
            tone.append(np.asarray(color) * seam)

    mesh.sheet("fabric", np.array(grid).reshape(count, count, 3), np.array(tone), both=both)

    if mesh.detail:
        for u, v, wide in ((0.3, 0.35, 0.09), (0.68, 0.62, 0.07)):
            index = int(round(v * (count - 1))) * count + int(round(u * (count - 1)))
            middle, way, other = grid[index] + UP * 0.02, unit(b - a), unit(d - a)
            size = wide * np.linalg.norm(b - a)
            mesh.polygon("fabric", [middle + way * x * size + other * y * size for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))], PATCH)
            mesh.polygon("fabric", [middle - UP * 0.04 + way * x * size + other * y * size for x, y in ((-1, 1), (1, 1), (1, -1), (-1, -1))], PATCH)

    for start, end in ((a, b), (b, c), (c, d), (d, a)):
        mesh.tube("straw", [start + (end - start) * share for share in np.linspace(0, 1, 5)], 0.022, ROPE, 4)


def stall(mesh: Mesh, color, goods: str) -> dict:
    poles = [(-2.4, -1.7, 2.5), (2.4, -1.7, 2.5), (2.3, 1.6, 3.4), (-2.3, 1.6, 3.4)]

    for x, y, z in poles:
        mesh.tube("wood", [(x, y, -0.3), (x * 1.02, y * 1.02, z + 0.25)], 0.07, mesh.tone(TIMBER), 7)
        mesh.solid_box((x - 0.08, y - 0.08, 0.0), (x + 0.08, y + 0.08, 2.4))
        out = np.array([math.copysign(1.0, x) * 1.3, math.copysign(1.0, y) * 0.7, 0.0])
        mesh.tube("straw", [(x, y, z), np.array([x, y, 0.0]) + out], 0.018, ROPE, 4)

    sail(mesh, [(x, y, z) for x, y, z in poles], 0.55, color)
    mesh.block("wood", (0.0, -0.55, 0.86), (3.6, 0.95, 0.08), mesh.tone(PALE_TIMBER), 0.015)

    for x in (-1.6, 1.6):
        mesh.block("wood", (x, -0.55, 0.42), (0.1, 0.8, 0.84), mesh.tone(TIMBER), 0.015)

    mesh.block("wood", (0.0, -0.98, 0.5), (3.4, 0.05, 0.55), mesh.tone(TIMBER), 0.01)
    mesh.solid_box((-1.8, -1.05, 0.0), (1.8, -0.05, 0.92))
    lamp = h.lantern(mesh, np.array([-1.2, -1.45, 2.42]))
    mesh.tube("straw", [(-1.2, -1.45, 2.62), (-1.2, -1.45, 2.4)], 0.012, ROPE, 4)
    dice = mesh.random

    if goods == "cloth":
        for number in range(9 if mesh.detail else 4):  # rolls of dyed cloth, and some hung behind
            x = -1.45 + number * (0.36 if mesh.detail else 0.95)
            mesh.tube("fabric", [(x, -0.95, 0.99), (x + dice.uniform(-0.04, 0.04), -0.2, 0.99)], 0.085, mesh.tone(DYES[number % 5]), 9)

        for number in range(5):
            x = -1.8 + number * 0.9
            fold = np.array([[(x + share * 0.62, 1.5 + 0.06 * math.sin(share * 12.0 + number), 2.75 - drop * 1.7) for share in np.linspace(0, 1, 9 if mesh.detail else 3)] for drop in (0.0, 0.35, 0.7, 1.0)])
            mesh.sheet("fabric", fold, mesh.tone(DYES[(number * 2) % 5]), both=True)

        mesh.beam((-2.25, 1.5, 2.8), (2.25, 1.5, 2.8), 0.07, 0.07, mesh.tone(TIMBER))
    else:
        for number, x in enumerate((-1.35, -0.45, 0.45, 1.35)):  # fish, honey, pears, lagoon crabs in shallow crates
            mesh.block("wood", (x, -0.55, 0.95), (0.78, 0.7, 0.05), mesh.tone(PALE_TIMBER), 0.01)

            for side in (-1, 1):
                mesh.block("wood", (x, -0.55 + side * 0.34, 1.0), (0.8, 0.04, 0.16), mesh.tone(TIMBER), 0.008)

            for item in range(12 if mesh.detail else 4):
                spot = np.array([x + dice.uniform(-0.28, 0.28), -0.55 + dice.uniform(-0.25, 0.25), 1.02 + dice.uniform(0, 0.05)])

                if number == 0:
                    way = dice.uniform(-0.5, 0.5)
                    tip = np.array([math.cos(way), math.sin(way), 0.0]) * 0.17
                    mesh.tube("steel", [spot - tip, spot, spot + tip * 0.8, spot + tip], 0.036, srgb("9FC0C4"), 6)
                elif number == 1:
                    mesh.lathe("ware", spot, [(0.0, -0.05), (0.07, -0.05), (0.08, 0.06), (0.05, 0.1), (0.0, 0.11)], 8, mesh.tone(srgb("D9962E")))
                else:
                    mesh.lathe("ware", spot, [(0.0, -0.05), (0.06, 0.0), (0.035, 0.07), (0.0, 0.09)], 7, mesh.tone(srgb("A9BE4C") if number == 2 else srgb("C4583A")))

    for x, y, size in ((2.0, 0.4, 0.62), (2.05, 1.05, 0.5)):
        mesh.block("wood", (x, y, size * 0.5), (size, size, size), mesh.tone(PALE_TIMBER), 0.02)
        mesh.solid_box((x - size / 2, y - size / 2, 0.0), (x + size / 2, y + size / 2, size))

    coil(mesh, 2.0, 0.4, 0.62)

    return {"lamps": [lamp]}


def dye_yard(mesh: Mesh) -> dict:
    """Three vats of boiled leaves and the lines where the cloth dries. Width along x, the fire in the middle."""
    fires, lamps = [], []

    for number, (x, y, color) in enumerate(((-2.4, 0.6, DYES[0]), (0.0, 0.0, DYES[1]), (2.4, 0.6, DYES[2]))):
        ring = 9 if mesh.detail else 5

        for stone in range(ring):  # the hearth
            turn = math.tau * stone / ring
            mesh.block("stone", (x + 0.95 * math.cos(turn), y + 0.95 * math.sin(turn), 0.2), (0.5, 0.36, 0.46), mesh.tone(mesh.random.choice(STONE), 0.1) * 0.7, 0.06, [(-math.sin(turn), math.cos(turn), 0), (-math.cos(turn), -math.sin(turn), 0), (0, 0, 1)])

        mesh.lathe("ember", (x, y, 0.06), [(0.72, 0.0), (0.5, 0.08), (0.0, 0.12)], 12, srgb("E0662A"))
        mesh.lathe("link", (x, y, 0.42), [(0.0, 0.0), (0.6, 0.04), (0.86, 0.3), (0.92, 0.7), (0.98, 0.74), (0.9, 0.78), (0.84, 0.66)], 18 if mesh.detail else 9, COPPER)
        mesh.lathe("ware", (x, y, 1.04), [(0.85, 0.0), (0.4, 0.015), (0.0, 0.0)], 14, color)
        mesh.solid([(x + 1.1 * math.cos(turn), y + 1.1 * math.sin(turn), z) for turn in np.linspace(0, math.tau, 9)[:-1] for z in (0.0, 1.15)])
        mesh.tube("wood", [(x + 0.3, y + 0.1, 0.95), (x - 0.5, y - 0.7, 2.25)], 0.028, mesh.tone(PALE_TIMBER), 6)
        fires.append((x, y, 0.35))

    for row, y in enumerate((2.9, 4.3)):
        posts = (-4.6, 0.0, 4.6)

        for x in posts:
            mesh.beam((x, y, -0.4), (x, y, 3.1), 0.13, 0.13, mesh.tone(TIMBER), (0, 1, 0))
            mesh.solid_box((x - 0.1, y - 0.1, 0.0), (x + 0.1, y + 0.1, 2.8))

        for part, (left, right) in enumerate(zip(posts, posts[1:])):
            line = [np.array([left + (right - left) * share, y, 3.0 - 0.28 * math.sin(math.pi * share)]) for share in np.linspace(0, 1, 13)]
            mesh.tube("straw", line, 0.018, ROPE, 4)

            for number in range(3):
                start = left + 0.35 + number * 1.42
                color, long = mesh.tone(DYES[(row * 2 + part + number) % 5]), mesh.random.uniform(1.7, 2.2)
                grid = []

                for drop in np.linspace(0, 1, 8 if mesh.detail else 3):
                    line_z = [3.0 - 0.28 * math.sin(math.pi * (start + share * 1.2 - left) / (right - left)) for share in np.linspace(0, 1, 11 if mesh.detail else 3)]
                    grid.append([(start + share * 1.2, y + drop * 0.16 * math.sin(share * 9.0 + number + row) + 0.12 * drop * drop, top - drop * long) for share, top in zip(np.linspace(0, 1, len(line_z)), line_z)])

                mesh.sheet("fabric", np.array(grid), color, both=True)

    for x, y in ((-3.9, -0.7), (-4.3, 0.2)):  # baskets of fallen leaves
        mesh.lathe("straw", (x, y, 0.0), [(0.0, 0.0), (0.32, 0.0), (0.44, 0.5), (0.4, 0.52), (0.34, 0.4), (0.0, 0.4)], 12, srgb("B48E4F"))
        mesh.leaves((x, y, 0.5), (0.34, 0.34, 0.16), 70, DYES[:2] + [DYES[4]], 0.16, 0.3)
        mesh.solid_box((x - 0.35, y - 0.35, 0.0), (x + 0.35, y + 0.35, 0.5))

    mesh.block("wood", (3.9, -0.6, 0.55), (0.9, 1.7, 0.08), mesh.tone(PALE_TIMBER), 0.015)
    mesh.block("wood", (3.9, -0.6, 0.26), (0.6, 1.4, 0.5), mesh.tone(TIMBER), 0.015)
    mesh.solid_box((3.5, -1.4, 0.0), (4.3, 0.2, 0.6))

    for number in range(4):
        mesh.block("fabric", (3.9, -0.6, 0.64 + number * 0.09), (0.7, 1.1 - number * 0.08, 0.085), mesh.tone(DYES[number]), 0.03)

    lamps.append(h.lantern(mesh, np.array([0.0, 2.6, 2.7])))
    mesh.beam((0.0, 2.9, 2.8), (0.0, 2.5, 2.8), 0.07, 0.07, TIMBER)

    return {"lamps": lamps, "fires": fires, "steam": [(-2.4, 0.6, 1.2), (0.0, 0.0, 1.2), (2.4, 0.6, 1.2)]}


def sailboat(mesh: Mesh) -> dict:
    """A lagoon boat: clinker hull, stem and stern that curl up, one leaning sail. Water at z = 0, the bow toward +y."""
    hull(mesh, 3.3, 1.05, 0.55, 0.3, 0.62, [srgb("6E4B33"), srgb("7C563A"), DYES[0]], 15 if mesh.detail else 7)

    for end in (-1.0, 1.0):
        mesh.tube("wood", [(0.0, end * (3.0 + 0.62 * share), 0.1 + 1.75 * share**1.6 - 0.25 * max(share - 0.8, 0) * 5) for share in np.linspace(0, 1, 7)], 0.1, mesh.tone(TIMBER), 7)
        mesh.lathe("wood", (0.0, end * 3.66, 1.6), [(0.0, -0.14), (0.14, 0.0), (0.0, 0.14)], 8, mesh.tone(PALE_TIMBER))

    for y in (-1.7, -0.3, 1.5):
        mesh.block("wood", (0.0, y, 0.34), (1.7, 0.3, 0.06), mesh.tone(PALE_TIMBER), 0.015)

    mesh.block("wood", (0.0, 0.0, -0.16), (1.1, 4.6, 0.05), mesh.tone(PALE_TIMBER) * 0.8, 0.01)
    mesh.tube("wood", [(0.0, 0.4, -0.2), (0.0, 0.35, 5.6)], 0.085, mesh.tone(TIMBER), 8)
    low, high = np.array([0.0, 2.6, 1.7]), np.array([0.0, -1.5, 6.9])
    mesh.tube("wood", [low, (low + high) * 0.5 + (0.06, 0, 0.1), high], 0.055, mesh.tone(PALE_TIMBER), 7)
    clew = np.array([0.35, -2.7, 1.25])
    count = 15 if mesh.detail else 6
    grid, tone = [], []

    for v in np.linspace(0, 1, count):
        for u in np.linspace(0, 1, count):
            spar = low + (high - low) * u
            spot = spar + (clew - spar) * v * (0.98 if u < 0.99 else 0.4)
            grid.append(spot + np.array([0.9 * math.sin(math.pi * min(v * 1.1, 1.0)) * math.sin(math.pi * u), 0, 0]))
            tone.append((SAIL if int(v * 6) % 2 else SAIL * 0.88) if not 0.42 < v < 0.56 else DYES[1])

    mesh.sheet("fabric", np.array(grid).reshape(count, count, 3), np.array(tone), both=True)
    mesh.tube("straw", [clew, (0.6, -2.6, 0.6)], 0.016, ROPE, 4)
    mesh.tube("straw", [(0.0, 0.35, 5.5), (0.0, 3.2, 0.6)], 0.014, ROPE, 4)
    coil(mesh, 0.3, 1.0, -0.1)
    lamp = h.lantern(mesh, np.array([0.0, -2.75, 1.5]))
    mesh.beam((0.0, -3.1, 1.2), (0.0, -2.7, 1.55), 0.05, 0.05, TIMBER)
    mesh.solid([(x, y, z) for x in (-0.95, 0.95) for y in (-2.3, 2.3) for z in (-0.25, 0.5)] + [(0.0, 3.2, 0.5), (0.0, -3.2, 0.5)])

    return {"lamps": [lamp], "helm": [(0.0, -1.7, 0.36)]}


PIECES = {
    **{name: (lambda mesh, spec=spec: homes.town_house(mesh, spec)) for name, spec in HOUSES.items()},
    "burrow": burrow,
    "stall_cloth": lambda mesh: stall(mesh, SAIL, "cloth"),
    "stall_food": lambda mesh: stall(mesh, srgb("DDB978"), "food"),
    "dye_yard": dye_yard,
    "sailboat": sailboat,
}
