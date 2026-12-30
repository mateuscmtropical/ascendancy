"""The five small bridges of the roads of floor 1 (world/road_bridges.gd), each of its own make: the trestle the garrison
put up in a night, half a giant tree with a door cut through its roots, a hump of stone where couples tie ribbons, the
oathbreakers' bridge with its headless knights, mended with planks, and the ropes of the men at the fort.

+x runs along the road, -y is the game's +z, z = 0 is the ground at both ends. Shapes and numbers are Claude's."""

import math

import numpy as np

import secret_stones as stones
from haven_house import srgb
from haven_mesh import Mesh, unit
from road_goods import lantern
from roadside_works import GREY, pole
from wayside_works import BARK, BLUE, BONE, BONE_DARK, CHAR, CREAM, CUT, IRON, LEAVES, MOSS, OCHRE, PALE, ROCK, TIMBER, UP, WALL, WINE, boulder, candle, circle, limb, weeds

SOLDIER = srgb("2F4E78")
ROPE = srgb("B59A68")
RIBBONS = [WINE, CREAM, OCHRE, BLUE, srgb("6F9468"), srgb("C97B5A"), srgb("8A6FA8")]
SLABS = [srgb(tone) for tone in ("8E9084", "7F8278", "999A8C", "85877B")]
RAGS = srgb("2B2830")
OAK = np.clip(PALE * 0.85 + GREY * 0.2, 0.0, 1.0)


def floor(mesh: Mesh, kind: str, half_long: float, half_wide: float, rise: float = 0.0, thick: float = 0.3) -> None:
    """What the feet meet: the curve the game reckons (RoadBridges.deck_at), solid under it."""
    steps = 13 if rise else 2
    along = np.linspace(-half_long, half_long, steps)
    high = [rise * (1.0 - (x / half_long) ** 2) for x in along]
    points = [(x, side * half_wide, z) for x, z in zip(along, high) for side in (-1.0, 1.0)]
    mesh.ground(kind, points, [t for step in range(steps - 1) for t in ((step * 2, step * 2 + 1, step * 2 + 3), (step * 2, step * 2 + 3, step * 2 + 2))])

    for step in range(steps - 1):
        mesh.solid([(along[at], side * half_wide, high[at] - deep) for at in (step, step + 1) for side in (-1.0, 1.0) for deep in (0.015, thick)])


def boards(mesh: Mesh, start: float, end: float, half: float, height, tones: list, wide: float = 0.27, rough: float = 0.06, gone: tuple = ()) -> None:
    """Planks laid across, no two the same length."""
    if not mesh.detail:
        spots = np.linspace(start, end, 7)

        for left, right in zip(spots[:-1], spots[1:]):
            mesh.beam((left, 0.0, height(left) - 0.05), (right, 0.0, height(right) - 0.05), half * 2.0, 0.09, tones[0] * 0.95)

        return

    count = max(round((end - start) / wide), 1)
    wide = (end - start) / count

    for index in range(count):
        if index in gone:
            continue

        x = start + wide * (index + 0.5)
        slope = unit(np.array([1.0, 0.0, (height(x + 0.1) - height(x - 0.1)) / 0.2]))
        skew = mesh.random.uniform(-rough, rough) * 0.25
        across = unit(np.array([skew, 1.0, 0.0]))
        mesh.block("wood", (x, mesh.random.uniform(-rough, rough), height(x) - 0.045 + mesh.random.uniform(-0.012, 0.008)), (half * 2.0 + mesh.random.uniform(-rough, rough), wide - 0.022, 0.085), mesh.tone(tones[index * 7 % len(tones)], 0.1), 0.014, [across, slope, np.cross(across, slope)])


def cloth(mesh: Mesh, top, wide: float, long: float, tone, along=(1.0, 0.0, 0.0), rags: float = 0.0, phase: float = 0.0) -> None:
    """A strip that hangs from `top` and moves a little."""
    top, along = np.asarray(top, dtype=float), np.asarray(along, dtype=float)
    out = np.cross(along, UP)
    grid = np.array([[top + along * wide * (u - 0.5) + out * 0.09 * math.sin(v * 4.6 + phase + u) * v - UP * long * v * (1.0 - rags * (0.5 + 0.5 * math.sin(u * 17.0 + phase))) for u in np.linspace(0.0, 1.0, 7 if rags else 3)] for v in np.linspace(0.0, 1.0, 9 if mesh.detail else 4)])
    mesh.sheet("cloth", grid, np.repeat(np.asarray(tone)[None] * np.linspace(1.1, 0.8, len(grid))[:, None], grid.shape[1], axis=0), both=True)


# ---------- the garrison's trestle ----------


def bent(mesh: Mesh, x: float, low: float, half: float) -> None:
    """One frame of posts: three legs, the outer two leaning in, a cap, and crossed braces on both faces."""
    for side in (-1.0, 0.0, 1.0):
        mesh.beam((x, side * (half + 0.35), low), (x, side * (half - 0.45), -0.72), 0.27, 0.27, mesh.tone(OAK, 0.08), (1, 0, 0), bevel=0.03)

    mesh.beam((x, -half - 0.25, -0.62), (x, half + 0.25, -0.62), 0.32, 0.3, mesh.tone(OAK * 0.95), bevel=0.03)

    for face in (-1.0, 1.0):
        mesh.beam((x + face * 0.18, -face * (half + 0.1), low + 0.7), (x + face * 0.18, face * (half - 0.4), -0.9), 0.07, 0.2, mesh.tone(PALE * 1.1), (0, 0, 1))

    mesh.solid([(x + a * 0.15, side * reach, z) for a in (-1.0, 1.0) for side in (-1.0, 1.0) for reach, z in ((half + 0.4, low), (half - 0.3, -0.5))])


def shield(mesh: Mesh, x: float, y: float, z: float, number: int) -> None:
    """A soldier's round board, hung on the outer side of the rail by whoever built that yard of bridge."""
    out = math.copysign(1.0, y)
    tone = (SOLDIER, CREAM * 0.9, WINE, SOLDIER * 1.25)[number % 4]
    rows = [[(x + reach * math.cos(turn), y + out * (0.05 + bulge), z + reach * math.sin(turn)) for turn in circle(17 if mesh.detail else 9)] for reach, bulge in ((0.36, 0.0), (0.3, 0.03), (0.1, 0.06), (0.001, 0.065))]
    mark = [(CREAM if number % 4 != 1 else SOLDIER) if number % 3 == 0 and at % 8 < 4 else tone for at in range(len(rows[0]))]
    mesh.sheet("ware", np.array(rows), np.array([mark for _ in rows]).reshape(-1, 3), both=True)
    mesh.tube("iron", [(x + 0.36 * math.cos(turn), y + out * 0.05, z + 0.36 * math.sin(turn)) for turn in circle(17 if mesh.detail else 9)], 0.022, IRON, 5)
    mesh.lathe("iron", (x, y + out * 0.05, z - 0.05), [(0.0, -0.02), (0.075, 0.0), (0.075, 0.1), (0.0, 0.12)], 8, IRON * 1.15)


def bridge_trestle(mesh: Mesh) -> dict:
    """Sixteen metres of squared oak, bolted, every joint numbered with a hot iron; a gate frame at each end."""
    long, half = 8.0, 2.75
    lamps = []
    floor(mesh, "WoodFloor", long, half)
    boards(mesh, -long, long, half, lambda x: 0.0, [PALE * 1.12, PALE * 0.98, GREY * 1.12, PALE * 1.05])

    for y in (-2.2, -0.75, 0.75, 2.2):
        mesh.beam((-long, y, -0.28), (long, y, -0.28), 0.24, 0.36, mesh.tone(OAK * 0.92), bevel=0.03)

    for x, low in ((-5.4, -3.6), (0.0, -5.4), (5.2, -3.6)):
        bent(mesh, x, low, half)

    for x in (-7.6, 7.6):  # cribs of logs hold the earth at the ends
        for step in range(5):
            pole(mesh, [(x + math.copysign(0.05 * step, x), -half - 0.4, -0.5 - 0.3 * step), (x + math.copysign(0.05 * step, x), half + 0.4, -0.52 - 0.3 * step)], 0.17, mesh.tone(BARK * 1.5, 0.1), 9)

    for side in (-1.0, 1.0):
        y = side * (half - 0.08)

        for index in range(9):
            x = -7.6 + 1.9 * index
            mesh.beam((x, y, -0.5), (x, y, 1.12), 0.15, 0.15, mesh.tone(OAK), (1, 0, 0))

            if mesh.detail:
                mesh.beam((x, y + side * 0.55, -0.3), (x, y + side * 0.06, 0.72), 0.09, 0.09, mesh.tone(PALE * 1.05), (1, 0, 0))
                mesh.beam((x, y - side * 0.2, -0.24), (x, y + side * 0.62, -0.24), 0.13, 0.12, mesh.tone(OAK * 0.95))

            if index % 2 and mesh.detail:
                shield(mesh, x + 0.95 if index < 8 else x, y + side * 0.05, 0.72, index + int(side > 0) * 3)

        mesh.beam((-long, y, 1.14), (long, y, 1.14), 0.2, 0.09, mesh.tone(PALE * 1.15))
        mesh.beam((-long, y, 0.6), (long, y, 0.6), 0.06, 0.16, mesh.tone(PALE * 1.05))
        mesh.solid_box((-long, min(y - 0.1, y + 0.1), 0.0), (long, max(y - 0.1, y + 0.1), 1.2))

    for x in (-7.85, 7.85):
        for side in (-1.0, 1.0):
            y = side * (half + 0.18)
            mesh.beam((x, y, -1.4), (x, y, 3.95), 0.26, 0.26, mesh.tone(OAK), (1, 0, 0), bevel=0.03)
            mesh.beam((x, y, 2.75), (x, y - side * 0.8, 3.55), 0.13, 0.15, mesh.tone(PALE * 1.05), (1, 0, 0))
            mesh.solid_box((x - 0.13, y - 0.13, 0.0), (x + 0.13, y + 0.13, 3.6))

        mesh.beam((x, -half - 0.75, 3.62), (x, half + 0.75, 3.62), 0.28, 0.28, mesh.tone(OAK), bevel=0.03)
        face = math.copysign(1.0, x)
        mesh.block("wood", (x + face * 0.17, 0.0, 3.62), (1.9, 0.06, 0.52), mesh.tone(SOLDIER, 0.03), 0.015, [(0, 1, 0), (1, 0, 0), (0, 0, -1)])

        for spot in (-0.55, -0.4, -0.25, -0.02, 0.2, 0.43, 0.58) if mesh.detail else ():  # the count of the night
            mesh.block("ware", (x + face * 0.21, spot, 3.63), (0.012, 0.05, 0.26 if spot != -0.02 else 0.05), CREAM, 0.003)

        lantern(mesh, (x - face * 0.05, half * 0.62 * face, 3.47), 1.5)
        lamps.append((x - face * 0.05, half * 0.62 * face, 3.0))

    # the bell that called them to work, still on its beam
    mesh.lathe("iron", (7.85, 0.0, 2.92), [(0.2, 0.0), (0.175, 0.07), (0.125, 0.24), (0.105, 0.33), (0.0, 0.4)], 12, OCHRE * 0.75)
    mesh.tube("iron", [(7.85, 0.0, 3.28), (7.85, 0.0, 3.5)], 0.02, IRON, 5)
    weeds(mesh, [(-8.3, 3.2), (-8.4, -3.1), (8.3, 3.3), (8.5, -3.2)], 14, 0.4)

    return {"lamps": lamps}


# ---------- half a giant tree ----------


def bridge_log(mesh: Mesh) -> dict:
    """The storm laid it over the river; they split it, dressed the flat side, and cut a door through the roots."""
    long, half, deep = 8.0, 2.45, 1.75
    lamps = []
    floor(mesh, "WoodFloor", long, half - 0.1, 0.0, 0.8)
    sides, steps = (19, 33) if mesh.detail else (9, 9)
    rows, tones = [], []

    for x in np.linspace(-9.4, long + 0.6, steps):  # the round side, in its bark
        row = []

        for turn in np.linspace(math.pi, math.tau, sides):
            furrow = 1.0 + 0.035 * math.sin(turn * 23.0 + x * 0.6) + 0.04 * math.sin(x * 1.7 + turn * 3.0)
            row.append((x, half * math.cos(turn) * furrow, deep * math.sin(turn) * furrow - 0.02))
            shade = 0.75 + 0.35 * abs(math.sin(turn * 11.5 + x * 0.3))
            green = 0.6 * max(0.0, math.sin(x * 0.9 + turn * 2.0)) * (1.0 if turn < 4.0 or turn > 5.4 else 0.3)
            tones.append(BARK * 1.35 * shade * (1.0 - green) + MOSS * green)

        rows.append(row)

    mesh.sheet("wood", np.array(rows), np.array(tones), both=True, uv_scale=6.0)
    strips = 13 if mesh.detail else 1

    for strip in range(strips):  # the dressed side: long grain, checks, a pale heart
        wide = half * 2.0 / strips
        y = -half + wide * (strip + 0.5)
        heart = 1.0 - abs(y) / half

        for piece in range(4 if mesh.detail else 1):
            run = (long + 9.2) / (4 if mesh.detail else 1)
            x = -9.2 + run * (piece + 0.5)
            mesh.block("wood", (x, y, -0.06 + 0.004 * math.sin(strip * 2.0 + piece)), (run - 0.004, wide - 0.012, 0.1), mesh.tone(CUT * (0.8 + 0.3 * heart), 0.06), 0.008)

    for index in range(15 if mesh.detail else 0):  # cleats, so that nobody slides when it rains
        x = -7.4 + index * 1.05
        mesh.block("wood", (x, 0.0, 0.005), (3.4 + 0.3 * math.sin(index * 2.0), 0.07, 0.035), mesh.tone(PALE * 0.75), 0.01, [(0, 1, 0), (-1, 0, 0), (0, 0, 1)])

    for side in (-1.0, 1.0):  # live shoots, bent and woven into a rail
        y = side * (half - 0.16)
        previous = None

        for index in range(10):
            x = -7.3 + index * 1.62
            tall = 1.05 + 0.12 * math.sin(index * 2.3 + side)
            crown = np.array([x + 0.12 * math.sin(index * 3.1), y + side * 0.08, tall])
            limb(mesh, "wood", [((x, y, -0.05), 0.075), ((x + 0.03, y, tall * 0.5), 0.055), (tuple(crown), 0.04)], BARK * 1.5, 8)

            if previous is not None:
                for low in (0.0, 0.42):
                    middle = (previous + crown) * 0.5 + np.array([0.0, side * 0.05 * (-1) ** index, 0.06 - low])
                    mesh.tube("wood", [previous - UP * low, middle, crown - UP * low], 0.032, mesh.tone(BARK * 1.6), 6)

            if index % 2 == int(side > 0) or not mesh.detail:
                mesh.leaves(crown + UP * 0.22, (0.4, 0.26, 0.34), 60, LEAVES, 0.13)

            previous = crown

        mesh.solid_box((-7.4, min(y - 0.1, y + 0.1), -0.1), (7.4, max(y - 0.1, y + 0.1), 1.1))

    # the plate of roots, four men high: earth and turf still held in them, and the door cut through
    middle, inner = np.array([-9.3, 0.0, 0.7]), 2.3
    reach = lambda turn: 4.15 + 0.35 * math.sin(turn * 3.0 + 0.6) + 0.22 * math.sin(turn * 7.0)  # noqa: E731
    turns, shares = np.linspace(-0.36, math.pi + 0.36, 41 if mesh.detail else 15), np.linspace(0.0, 1.0, 9 if mesh.detail else 4)

    for face in (-1.0, 1.0):
        rows, tones = [], []

        for turn in turns:
            out = np.array([0.0, math.cos(turn), math.sin(turn) * 1.06])
            row = []

            for share in shares:
                lump = 0.16 * math.sin(turn * 9.0 + share * 5.0) * math.sin(share * 8.0 + turn * 4.0)
                thick = 0.62 * math.sqrt(max(0.0, 1.0 - (2.0 * share - 1.0) ** 4)) * (1.15 - 0.45 * share)
                row.append(middle + out * (inner + (reach(turn) - inner) * share) + np.array([face * (thick + lump * (0.0 if share in (0.0, 1.0) else 1.0)), 0.0, 0.0]))
                green = np.clip(0.9 * math.sin(turn) * share ** 1.5 + 0.35 * math.sin(turn * 6.0 + share * 4.0), 0.0, 0.8)
                tones.append(srgb("7A5F43") * (0.85 + 0.25 * abs(math.sin(turn * 13.0 + share * 9.0))) * (1.0 - green) + MOSS * 1.15 * green)

            rows.append(row)

        mesh.sheet("lawn", np.array(rows), np.array(tones), flip=face < 0.0, both=not mesh.detail, uv_scale=4.0)

    def root(turn: float, start: float, long_: float, thick: float, bow: float, face: float) -> None:
        spots = []
        count = 9 if mesh.detail else 4

        for step in range(count):
            share = step / (count - 1.0)
            bend = turn + bow * share * share + 0.05 * math.sin(share * 9.0 + turn * 5.0)
            away = start + long_ * share
            spot = middle + np.array([0.0, math.cos(bend) * away, math.sin(bend) * away * 1.06])
            spot[0] += face * (0.66 - 0.75 * share ** 2) - 0.25 * share * math.sin(turn * 8.0)
            spot[2] -= 0.5 * share ** 3 * (1.0 + math.sin(turn * 3.0)) * 0.6
            spots.append((tuple(spot), max(thick * (1.0 - 0.86 * share) * (1.0 + 0.12 * math.sin(share * 14.0 + turn)), 0.022)))

        limb(mesh, "wood", spots, mesh.tone(BARK * 1.45, 0.08), 9, 0.5)

        if long_ > 2.0 and mesh.detail:  # it forks, and forks again
            for at, turned in ((4, 0.42), (6, -0.5)):
                base = np.asarray(spots[at][0])
                way = unit(np.asarray(spots[at + 1][0]) - base)
                side = unit(np.cross(way, (1.0, 0.0, 0.0)))
                twig = [(tuple(base + way * 0.85 * share + side * turned * 1.5 * share ** 1.4 + np.array([-0.35 * share * share * face, 0.0, -0.18 * share * share])), max(spots[at][1] * 0.62 * (1.0 - 0.9 * share), 0.016)) for share in np.linspace(0.0, 1.0, 6)]
                limb(mesh, "wood", twig, mesh.tone(BARK * 1.5, 0.08), 7, 0.4)

    for index, turn in enumerate(np.linspace(-0.2, math.pi + 0.2, 15 if mesh.detail else 8)):
        face = 1.0 if index % 3 == 1 else -1.0
        root(turn + 0.07 * math.sin(index * 2.9), 2.25 + 0.3 * math.sin(index * 1.7) ** 2, 2.1 + 0.85 * math.sin(index * 2.3) ** 2, 0.3 + 0.09 * math.sin(index * 1.3), 0.3 * math.sin(index * 2.1), face)

    for side in (-1.0, 1.0):  # two great ones it stood on, the posts of the door
        foot = [(tuple(middle + np.array([-0.35 * share, side * (inner + 0.25 + 0.55 * (1.0 - share) ** 2 - 0.35 * math.sin(share * 2.2)), -1.5 + 4.2 * share])), 0.52 - 0.2 * share) for share in np.linspace(0.0, 1.0, 8 if mesh.detail else 4)]
        limb(mesh, "wood", foot, BARK * 1.4, 12, 0.6)

    for index in range(8 if mesh.detail else 0):  # turf and shoots along the top of it
        turn = 0.5 + 2.14 * index / 7.0
        mesh.leaves(middle + np.array([0.0, math.cos(turn) * reach(turn), math.sin(turn) * reach(turn) * 1.06 + 0.05]), (0.4, 0.5, 0.3), 46, LEAVES, 0.14)

    for index, turn in enumerate(np.linspace(0.75, 2.4, 6) if mesh.detail else ()):
        start = middle + np.array([0.0, math.cos(turn) * inner, math.sin(turn) * inner * 1.08])
        drop = 0.45 + 0.3 * math.sin(index * 2.2) ** 2
        mesh.tube("wood", [start, start + (0.03, 0.02, -drop * 0.5), start + (-0.02, 0.0, -drop)], 0.012, BARK, 4)

        if index in (1, 4):
            lantern(mesh, start - UP * drop, 1.25)
            lamps.append(tuple(start - UP * (drop + 0.35)))

    for side in (-1.0, 1.0):
        mesh.solid([(middle[0] + a, side * y, z) for a in (-0.7, 0.55) for y, z in ((inner - 0.15, -0.6), (inner + 1.6, -0.6), (inner - 0.2, 1.2), (inner + 1.6, 2.4), (1.4, 2.9), (1.6, 4.2))])

    mesh.solid_box((-9.9, -1.5, 3.1), (-8.8, 1.5, 4.9))
    weeds(mesh, [(-9.9, 3.2), (-9.6, -3.4), (8.3, 2.5), (8.4, -2.4), (-8.4, 3.0)], 18, 0.42)

    return {"lamps": lamps}


# ---------- the hump of the ribbons ----------


def bridge_hump(mesh: Mesh) -> dict:
    """One arch, as steep as a cat's back; on its crown the parapets step out into two small bays with a bench."""
    long, half, rise = 7.0, 2.35, 1.1
    crown = lambda x: rise * (1.0 - min((x / long) ** 2, 1.0))  # noqa: E731
    span, spring = 4.55, -2.5
    arch = lambda x: spring + (rise - 0.55 - spring) * math.sqrt(max(0.0, 1.0 - (x / span) ** 2))  # noqa: E731
    lamps = []
    floor(mesh, "Stone", long, half, rise, 0.4)
    tones = [ROCK[0], ROCK[2], WALL[0], ROCK[1], WALL[2]]
    columns = 34 if mesh.detail else 8

    for row in range(13 if mesh.detail else 1):  # setts, worn round
        for column in range(columns):
            wide, deep = long * 2.0 / columns, half * 2.0 / (13 if mesh.detail else 1)
            x = -long + wide * (column + 0.5 + (0.5 if row % 2 and mesh.detail else 0.0))

            if x > long:
                continue

            slope = unit(np.array([1.0, 0.0, -2.0 * rise * x / long ** 2]))
            worn = 0.03 * math.exp(-((abs(-half + deep * (row + 0.5)) - 0.75) ** 2) * 6.0)
            mesh.block("paving", (x, -half + deep * (row + 0.5), crown(x) - 0.08 - worn), (wide - 0.025, deep - 0.025, 0.19), mesh.tone(tones[(row * 3 + column * 5) % 5] * 0.96, 0.07), 0.035, [slope, (0.0, 1.0, 0.0), np.cross(slope, (0.0, 1.0, 0.0))])

    turns = np.linspace(0.0, math.pi, 25 if mesh.detail else 11)
    curve = [(span * math.cos(turn), arch(span * math.cos(turn))) for turn in turns]
    soffit = np.array([[(x, y, z) for y in (-half - 0.32, half + 0.32)] for x, z in curve])
    mesh.sheet("stone", soffit, ROCK[3] * 0.85, both=True)

    for side in (-1.0, 1.0):
        y = side * (half + 0.33)
        out = np.array([0.0, side, 0.0])

        # the ring of cut stones
        for left, right in zip(curve[:-1], curve[1:]):
            around = unit(np.array([right[0] - left[0], 0.0, right[1] - left[1]]))
            up = np.array([-around[2], 0.0, around[0]])
            up = up if up[2] > 0.0 else -up
            middle = np.array([(left[0] + right[0]) * 0.5, y, (left[1] + right[1]) * 0.5]) + up * 0.24
            mesh.block("stone", middle, (math.dist(left, right) - 0.012, 0.2, 0.52), mesh.tone(WALL[2], 0.07), 0.03, [around, np.cross(up, around), up])

        # the wall over it, course by course
        course = 0.36 if mesh.detail else 1.2
        base = -3.4

        for step in range(int((rise + 0.05 - base) / course) + 1):
            z = base + course * (step + 0.5)
            x = -long - 1.1 + 0.27 * (step % 2)

            while x < long + 1.1:
                wide = mesh.random.uniform(0.42, 0.78) if mesh.detail else 1.4
                spot = x + wide * 0.5
                is_in_arch = abs(spot) < span + 0.25 and z < arch(spot) + 0.42 and arch(spot) > spring + 0.01 or abs(spot) < span + 0.1 and z < spring

                if not is_in_arch and z < crown(spot) - 0.02:
                    mesh.block("stone", (spot, y - side * 0.03, z), (wide - 0.018, 0.26, course - 0.018), mesh.tone(tones[(step * 2 + int(spot * 3.0)) % 5] * 0.94, 0.08), 0.03)

                x += wide

        spots = np.linspace(-long - 0.9, long + 0.9, 25 if mesh.detail else 9)

        for left, right in zip(spots[:-1], spots[1:]):  # string course, parapet and coping; at the crown it steps out
            spot = (left + right) * 0.5
            bay = max(0.0, 1.0 - (abs(spot) / 1.55) ** 4)
            line = y + side * 0.85 * bay ** 0.5
            low, high = np.array([left, line, crown(left)]), np.array([right, line, crown(right)])

            if bay > 0.0 and mesh.detail:
                continue

            mesh.beam(low - UP * 0.02, high - UP * 0.02, 0.42, 0.14, mesh.tone(WALL[1], 0.05), key="stone", bevel=0.03)
            mesh.beam(low + UP * 0.42, high + UP * 0.42, 0.3, 0.76, mesh.tone(tones[int(spot * 7.0) % 5], 0.06), key="stone", bevel=0.03)
            mesh.beam(low + UP * 0.86, high + UP * 0.86, 0.42, 0.15, mesh.tone(WALL[2], 0.05), key="stone", bevel=0.04)
            mesh.solid([tuple(end + np.array([0.0, over, z])) for end in (low, high) for over in (-0.18, 0.18) for z in (0.0, 0.95)])

        if mesh.detail:  # the bay: a half round on three corbels, with its bench
            facets = [(1.5 * math.cos(turn), y + side * (0.05 + 0.95 * math.sin(turn))) for turn in np.linspace(math.pi, 0.0, 8)]
            top = crown(0.0)
            mesh.polygon("paving", [(px, py, top - 0.03) for px, py in (facets if side < 0 else facets[::-1])], mesh.tone(ROCK[2] * 0.95))

            for (ax, ay), (bx, by) in zip(facets[:-1], facets[1:]):
                for z, thick, deep, tone in ((-0.1, 0.42, 0.22, WALL[1]), (0.42, 0.28, 0.84, ROCK[0]), (0.87, 0.4, 0.15, WALL[2])):
                    mesh.beam((ax, ay, top + z), (bx, by, top + z), thick, deep, mesh.tone(tone, 0.07), key="stone", bevel=0.03)

                mesh.solid([(px, py + side * over, top + z) for px, py in ((ax, ay), (bx, by)) for over in (-0.12, 0.16) for z in (-0.2, 0.95)])

            for px in (-0.95, 0.0, 0.95):
                for step in range(4):
                    mesh.block("stone", (px, y + side * (0.72 - 0.2 * step), top - 0.32 - 0.24 * step), (0.34, 0.5 - 0.06 * step, 0.23), mesh.tone(WALL[step % 4], 0.05), 0.04)

            mesh.block("stone", (0.0, y + side * 0.62, top + 0.36), (1.7, 0.36, 0.12), mesh.tone(WALL[2]), 0.03)

            for px in (-0.6, 0.6):
                mesh.block("stone", (px, y + side * 0.66, top + 0.14), (0.18, 0.3, 0.32), mesh.tone(WALL[0]), 0.02)

            mesh.ground("Stone", [(-1.5, y, top - 0.02), (1.5, y, top - 0.02), (1.2, y + side * 0.95, top - 0.02), (-1.2, y + side * 0.95, top - 0.02)], [(0, 1, 2), (0, 2, 3)])
            mesh.solid_box((-0.85, min(y + side * 0.42, y + side * 0.85), top), (0.85, max(y + side * 0.42, y + side * 0.85), top + 0.42))
        else:
            mesh.block("stone", (0.0, y + side * 0.5, crown(0.0) + 0.3), (3.0, 1.1, 1.2), WALL[1], 0.1)

        for index, start in enumerate((-6.2, -4.1, 3.05, 5.15)):  # iron pins and the wire the ribbons are tied to
            spans = (start, start + 1.05)
            pins = [np.array([px, y - side * 0.12, crown(px) + 1.22]) for px in spans]

            for pin in pins:
                mesh.tube("iron", [pin - UP * 0.4, pin], 0.016, IRON, 5)

            mesh.tube("iron", [pins[0], (pins[0] + pins[1]) * 0.5 - UP * 0.05, pins[1]], 0.007, IRON, 4)

            for knot in range(7 if mesh.detail else 2):
                share = (knot + 0.6) / (7.2 if mesh.detail else 2.2)
                number = index * 7 + knot + int(side > 0) * 3
                cloth(mesh, pins[0] + (pins[1] - pins[0]) * share - UP * 0.03, 0.05 + 0.02 * (number % 3), 0.34 + 0.22 * (number * 0.618 % 1.0), RIBBONS[number % 7], phase=number * 1.3)

    for x, side in ((-6.9, 1.0), (6.9, -1.0)):  # a post with a lantern at each end
        y = side * (half + 0.33)
        mesh.block("stone", (x + math.copysign(0.75, x), y, 0.5), (0.56, 0.56, 1.5), mesh.tone(WALL[2]), 0.05)
        mesh.tube("iron", [(x + math.copysign(0.75, x), y, 1.2), (x + math.copysign(0.75, x), y, 2.35), (x + math.copysign(0.75, x), y - side * 0.2, 2.6), (x + math.copysign(0.75, x), y - side * 0.5, 2.55)], 0.03, IRON * 0.8, 6)
        lantern(mesh, (x + math.copysign(0.75, x), y - side * 0.5, 2.55), 1.35)
        lamps.append((x + math.copysign(0.75, x), y - side * 0.5, 2.15))
        mesh.solid_box((x + math.copysign(0.75, x) - 0.28, y - 0.28, -0.3), (x + math.copysign(0.75, x) + 0.28, y + 0.28, 1.25))

    mesh.solid([(x, y, z) for y in (-half - 0.4, half + 0.4) for x, z in ((-long - 1.0, -3.4), (-span - 0.1, -3.4), (-span - 0.1, -1.2), (-3.2, 0.1), (-long - 1.0, -0.35))])
    mesh.solid([(x, y, z) for y in (-half - 0.4, half + 0.4) for x, z in ((long + 1.0, -3.4), (span + 0.1, -3.4), (span + 0.1, -1.2), (3.2, 0.1), (long + 1.0, -0.35))])
    weeds(mesh, [(-7.6, 3.1), (7.7, 3.2), (-7.7, -3.2), (7.4, -3.3), (-4.9, 3.0), (5.0, -3.0)], 16, 0.36)

    return {"lamps": lamps}


# ---------- the oathbreakers' bridge ----------


def bridge_oath(mesh: Mesh) -> dict:
    """Two low arches of great slabs, one of them fallen in and mended with planks. The knights at its ends lost their
    heads long before."""
    long, half = 8.0, 2.75
    floor(mesh, "Stone", long, half)
    base = -4.6

    for left, right in ((-9.0, -5.6), (-0.9, 0.9), (5.3, 9.0)):  # abutments and the pier
        x, wide = (left + right) * 0.5, right - left

        for step in range(8 if mesh.detail else 2):
            tall = (-0.42 - base) / (8 if mesh.detail else 2)
            z = base + tall * (step + 0.5)
            parts = max(round(wide / 1.2), 1)

            for part in range(parts):
                px = left + wide / parts * (part + 0.5)

                for side in (-1.0, 1.0):
                    mesh.block("stone", (px, side * (half * 0.5 + 0.1), z), (wide / parts - 0.02, half + 0.12, tall - 0.02), mesh.tone(SLABS[(step + part * 3) % 4] * (0.72 + 0.03 * step), 0.07), 0.05)

        mesh.solid_box((left, -half - 0.1, base), (right, half + 0.1, -0.3))

    for side in (-1.0, 1.0):  # the pier splits the water with a prow
        mesh.solid([(x, side * y, z) for x, y in ((-0.9, half), (0.9, half), (0.0, half + 1.3)) for z in (base, -1.3)])

        for step in range(6 if mesh.detail else 1):
            tall = 3.3 / (6 if mesh.detail else 1)
            z = base + tall * (step + 0.5)
            corners = [np.array([-0.88, side * half, z]), np.array([0.0, side * (half + 1.25), z]), np.array([0.88, side * half, z])]

            for near, far in ((corners[0], corners[1]), (corners[2], corners[1])):
                mesh.beam(near, far, 0.4, tall - 0.02, mesh.tone(SLABS[step % 4] * 0.85, 0.06), key="stone", bevel=0.05)

        mesh.polygon("stone", [(-0.95, side * half, -1.28), (0.95, side * half, -1.28), (0.0, side * (half + 1.35), -1.28)][:: 1 if side > 0 else -1], SLABS[2] * 0.9)

    def ring(left: float, right: float, first: float, last: float) -> None:
        middle, reach, count = (left + right) * 0.5, (right - left) * 0.5, 13 if mesh.detail else 5

        for index in range(count):
            share = (index + 0.5) / count

            if not first <= share <= last:
                continue

            turn = math.pi * (1.0 - share)
            around = unit(np.array([math.sin(turn) * reach, 0.0, math.cos(turn) * 1.35]))
            up = np.cross(around, (0.0, 1.0, 0.0))
            up = up if up[2] > 0.0 else -up
            spot = np.array([middle + reach * math.cos(turn), 0.0, -2.05 + 1.35 * math.sin(turn)]) + up * 0.2

            for side in (-1.0, 1.0):
                mesh.block("stone", spot + (0.0, side * (half * 0.5 + 0.06), 0.0), (reach * math.pi / count * 0.9, half + 0.08, 0.5), mesh.tone(SLABS[index % 4] * 0.85, 0.07), 0.05, [around, np.cross(up, around), up])

    ring(-5.6, -0.9, 0.0, 1.0)
    ring(0.9, 5.3, 0.0, 0.2)
    ring(0.9, 5.3, 0.8, 1.0)

    # the deck: slabs, but for the hole and its planks
    x = -9.0

    while x < 9.0:
        wide = mesh.random.uniform(0.8, 1.15) if mesh.detail else 1.8

        if not 1.3 < x + wide * 0.5 < 4.7:
            y = -half

            while y < half - 0.05:
                deep = min(mesh.random.uniform(0.95, 1.6) if mesh.detail else 5.5, half - y)
                deep = half - y if half - y - deep < 0.4 else deep
                mesh.block("paving", (x + wide * 0.5, y + deep * 0.5, -0.19 + 0.012 * math.sin(x * 5.0 + y * 3.0)), (wide - 0.03, deep - 0.03, 0.36), mesh.tone(SLABS[int(abs(x * 3.0 + y * 5.0)) % 4], 0.06), 0.05)
                y += deep

        x += wide

    for y in (-2.1, 0.0, 2.1):
        pole(mesh, [(0.7, y, -0.26), (3.0, y, -0.28), (5.4, y, -0.25)], 0.17, mesh.tone(PALE * 0.8), 9)

    boards(mesh, 1.15, 4.95, half - 0.1, lambda x: 0.02, [PALE, PALE * 0.9, CUT * 0.95, PALE * 0.82], 0.24, 0.16)

    for side in (-1.0, 1.0):
        y = side * (half - 0.2)

        for index in range(18 if mesh.detail else 6):  # what is left of the parapet
            x = -8.6 + 17.4 * (index + 0.5) / (18 if mesh.detail else 6)
            tall = (0.85 if math.sin(index * 2.6 + side) > -0.35 else 0.42) if mesh.detail else 0.75

            if 0.9 < x < 5.1 or side > 0 and -4.4 < x < -2.6:
                continue

            mesh.block("stone", (x, y, tall * 0.5), (0.94 if mesh.detail else 2.8, 0.42, tall), mesh.tone(SLABS[(index * 3) % 4] * 1.02, 0.07), 0.06)
            mesh.solid_box((x - 0.47, y - 0.21, 0.0), (x + 0.47, y + 0.21, tall))

        # the mason's rail over the hole
        for px in (1.2, 3.0, 4.9):
            pole(mesh, [(px, y, -0.4), (px, y, 1.08)], 0.05, mesh.tone(PALE), 7)

        pole(mesh, [(1.0, y, 1.0), (3.0, y, 0.96), (5.1, y, 1.01)], 0.045, mesh.tone(PALE * 1.05), 7)
        mesh.tube("cloth", [(1.0, y, 0.55), (3.0, y, 0.48), (5.1, y, 0.55)], 0.016, ROPE, 5)
        mesh.solid_box((0.9, y - 0.06, 0.0), (5.1, y + 0.06, 1.05))

    size, lift = 1.32, 0.62

    for x, side, state in ((-8.1, 1.0, "stands"), (-8.1, -1.0, "stands"), (8.1, -1.0, "stands"), (8.1, 1.0, "feet")):
        y = side * (half + 0.55)
        mesh.block("stone", (x, y, -0.55), (1.45, 1.45, 1.5), mesh.tone(SLABS[1]), 0.07)
        mesh.block("stone", (x, y, lift - 0.21), (1.2, 1.2, 0.42), mesh.tone(SLABS[2]), 0.06)
        mesh.solid_box((x - 0.7, y - 0.7, -1.2), (x + 0.7, y + 0.7, 0.4))
        turned = np.array([[side, 0.0, 0.0], [0.0, side, 0.0], [0.0, 0.0, 1.0]])
        figure = stones.Figure(mesh, (x, y, lift), turned, size)

        if state == "feet":
            for foot in (-1.0, 1.0):
                figure.limb([((foot * 0.17, -0.09, 0.0), 0.09, 0.15), ((foot * 0.17, -0.06, 0.07), 0.085, 0.13), ((foot * 0.17, 0.0, 0.2 + 0.07 * foot), 0.075, 0.08)], stones.STONE[1], 10)

            continue

        stones.legs(figure, stones.STONE[1])
        stones.trunk(figure, stones.STONE[0])
        stones.sword(figure, stones.STONE[2])
        figure.limb([((0.0, 0.0, 1.5), 0.075, 0.075), ((0.02, 0.0, 1.57), 0.065, 0.07), ((0.03, 0.0, 1.6), 0.03, 0.03)], stones.STONE[3], 9)
        mesh.solid_box((x - 0.4, y - 0.4, 0.4), (x + 0.4, y + 0.4, 2.6))

    # the mason's heap, and the light he leaves on for whoever comes late
    for index in range(5):
        mesh.block("wood", (6.4, 1.35 + 0.05 * (index % 2), 0.06 + 0.07 * index), (1.9, 0.24, 0.06), mesh.tone(PALE), 0.01, [(math.cos(0.1 * index), math.sin(0.1 * index), 0.0), (-math.sin(0.1 * index), math.cos(0.1 * index), 0.0), (0, 0, 1)])

    pole(mesh, [(5.2, -2.45, 0.0), (5.2, -2.45, 2.1), (5.2, -2.0, 2.3)], 0.04, mesh.tone(PALE), 7)
    lantern(mesh, (5.2, -2.0, 2.28), 1.3)

    for index in range(11 if mesh.detail else 5):  # what fell in
        boulder(mesh, (1.6 + 3.2 * (index * 0.618 % 1.0), -4.0 + 7.6 * (index * 0.377 % 1.0), -2.75), (1.1, 0.85, 0.7), mesh.tone(SLABS[index % 4] * 0.85), 0.5, index)

    weeds(mesh, [(-9.2, 2.6), (9.3, -2.4), (-7.3, 3.9), (7.2, 4.1), (9.0, 4.2), (-1.0, 2.5), (-5.0, -2.4)], 18, 0.42)

    return {"lamps": [(5.2, -2.0, 1.9)]}


# ---------- the ropes of the fort ----------


def skull(mesh: Mesh, center, size: float, face: float) -> None:
    """An ox's: brow, long nose, two horns. It looks down the road."""
    center = np.asarray(center, dtype=float)
    limb(mesh, "ware", [(tuple(center + (face * 0.02, 0.0, 0.2 * size)), 0.1 * size), (tuple(center + (face * 0.06, 0.0, 0.08 * size)), 0.15 * size), (tuple(center + (face * 0.12, 0.0, -0.12 * size)), 0.1 * size), (tuple(center + (face * 0.16, 0.0, -0.36 * size)), 0.065 * size)], BONE, 10)

    for side in (-1.0, 1.0):
        limb(mesh, "ware", [(tuple(center + (0.0, side * 0.12 * size, 0.16 * size)), 0.05 * size), (tuple(center + (0.0, side * 0.36 * size, 0.2 * size)), 0.04 * size), (tuple(center + (0.0, side * 0.52 * size, 0.42 * size)), 0.012 * size)], BONE_DARK, 7)

        if mesh.detail:
            mesh.block("ware", center + (face * 0.17 * size, side * 0.075 * size, 0.06 * size), (0.05 * size, 0.06 * size, 0.07 * size), CHAR, 0.01)


def bridge_ropes(mesh: Mesh) -> dict:
    """Whoever holds the fort hung it: planks on two ropes, two more to hold on to, and flags for those who can read."""
    long, half, sag = 8.0, 1.45, -0.5
    deck = lambda x: sag * (1.0 - (x / long) ** 2)  # noqa: E731
    hand = lambda x: 1.08 + 0.62 * (abs(x) / long) ** 2.4 + 0.5 * sag * (1.0 - (x / long) ** 2)  # noqa: E731
    floor(mesh, "WoodFloor", long, half, sag, 0.14)
    boards(mesh, -long, long, half - 0.08, deck, [GREY * 1.15, PALE * 0.95, GREY * 1.02, PALE * 1.08], 0.29, 0.15, (9, 22, 23, 38))
    spots = np.linspace(-long - 0.1, long + 0.1, 25 if mesh.detail else 9)

    for side in (-1.0, 1.0):
        y = side * (half - 0.05)
        mesh.tube("cloth", [(x, side * (half - 0.25), deck(np.clip(x, -long, long)) - 0.12) for x in spots], 0.045, ROPE * 0.85, 7)
        mesh.tube("cloth", [(x, y + side * 0.1 * (abs(x) / long) ** 3, hand(x)) for x in spots], 0.038, ROPE, 7)
        mesh.tube("cloth", [(x, y, (hand(x) + deck(np.clip(x, -long, long))) * 0.5) for x in spots], 0.02, ROPE * 0.9, 5)

        for index in range(17 if mesh.detail else 0):
            x = -7.4 + index * 0.925
            mesh.tube("cloth", [(x, y, hand(x)), (x + 0.03, y + side * 0.02, (hand(x) + deck(x)) * 0.5), (x, side * (half - 0.22), deck(x) - 0.12)], 0.013, ROPE * 0.95, 4)

        for left, right in zip(spots[:-1:3], spots[3::3]):
            left, right = float(np.clip(left, -long, long)), float(np.clip(right, -long, long))
            mesh.solid([(x, y + over, deck(x) + z) for x in (left, right) for over in (-0.05, 0.05) for z in (0.0, 1.1)])

        for end in (-1.0, 1.0):  # whole trunks for posts, held back by a stake
            foot = np.array([end * (long + 0.25), side * (half + 0.12), -1.4])
            top = np.array([end * (long + 0.7), side * (half + 0.34), 3.3 + 0.35 * math.sin(end * 2.0 + side)])
            pole(mesh, [foot, (foot + top) * 0.5 + (0.0, 0.05, 0.0), top], 0.19, mesh.tone(OAK * 0.95), 11)
            mesh.solid([tuple(spot + np.array([a, b, 0.0])) for spot in (foot, top) for a in (-0.16, 0.16) for b in (-0.16, 0.16)])
            grip = foot + (top - foot) * ((hand(long) + 1.4) / (top[2] + 1.4))
            stake = np.array([end * (long + 3.1), side * (half + 1.15), -0.1])
            mesh.tube("cloth", [grip, (grip + stake) * 0.5 - UP * 0.05, stake], 0.04, ROPE * 0.9, 6)
            pole(mesh, [stake + (end * 0.12, 0.0, -0.5), stake + (-end * 0.05, 0.0, 0.32)], 0.08, mesh.tone(TIMBER), 8)

            for coil in range(5 if mesh.detail else 1):
                spot = grip + (top - foot) * 0.011 * (coil - 2.0)
                mesh.tube("cloth", [spot + (0.2 * math.cos(turn), 0.2 * math.sin(turn), 0.0) for turn in circle(13)], 0.032, ROPE, 5)

            for spike in range(4 if mesh.detail else 2):  # sharpened stakes at the feet of the post
                turn = 1.2 * spike
                start = foot + (end * 0.4 * math.cos(turn), side * (0.45 + 0.1 * spike), 1.0)
                mesh.lathe("wood", start, [(0.07, 0.0), (0.06, 0.9), (0.0, 1.25)], 6, mesh.tone(PALE * 0.75))

            if side * end > 0:
                skull(mesh, top + (end * 0.12, 0.0, -0.45), 1.15, end)
            else:
                yard = top - UP * 0.25
                pole(mesh, [yard - (0.0, side * 0.15, 0.0), yard + (0.0, side * 1.25, 0.1)], 0.045, mesh.tone(TIMBER), 7)
                cloth(mesh, yard + (0.0, side * 0.68, 0.0), 1.0, 1.9, RAGS, (0.0, 1.0, 0.0), 0.45, end * 2.0)

    # the board everyone passes under at the near end, and what rattles below it
    mesh.beam((-long - 0.55, -half - 0.5, 2.75), (-long - 0.55, half + 0.5, 2.7), 0.12, 0.14, mesh.tone(OAK))
    mesh.block("wood", (-long - 0.66, 0.0, 2.68), (1.7, 0.05, 0.42), mesh.tone(GREY), 0.012, [(0.0, 1.0, 0.03), (1.0, 0.0, 0.0), (0.0, 0.03, -1.0)])

    for index in range(7 if mesh.detail else 0):
        y = -1.25 + index * 0.42
        top = np.array([-long - 0.5, y, 2.62])
        drop = 0.3 + 0.2 * math.sin(index * 2.1) ** 2
        mesh.tube("cloth", [top, top - UP * drop], 0.008, ROPE, 4)
        limb(mesh, "ware", [(tuple(top - UP * drop), 0.035), (tuple(top - UP * (drop + 0.05)), 0.018), (tuple(top - UP * (drop + 0.2)), 0.017), (tuple(top - UP * (drop + 0.25)), 0.033)], BONE, 7)

    for index in range(9 if mesh.detail else 3):
        turn = index * 1.7
        boulder(mesh, (math.copysign(long + 0.3, math.cos(turn)), 2.0 * math.sin(turn * 1.3), -0.35), (0.9, 0.8, 0.7), mesh.tone(ROCK[index % 4]), 0.4, index)

    for x, y in ((-long - 0.9, 1.05), (-long - 0.85, 1.2), (-long - 1.05, 1.18)):
        candle(mesh, x, y, 0.0, 0.12 + 0.05 * abs(math.sin(x * 9.0)))

    weeds(mesh, [(-9.0, 2.2), (9.1, 2.0), (-9.3, -2.1), (8.8, -2.3)], 14, 0.36)

    return {}


# ---------- what one finds by the water ----------


def soldier_box(mesh: Mesh) -> dict:
    """A tin mess box, wedged where a sergeant would not look."""
    mesh.block("iron", (0.0, 0.0, 0.11), (0.46, 0.3, 0.2), SOLDIER * 0.9, 0.03)
    mesh.block("iron", (0.0, 0.0, 0.23), (0.48, 0.32, 0.05), IRON * 1.1, 0.02)
    mesh.tube("iron", [(-0.1, 0.0, 0.25), (-0.07, 0.0, 0.32), (0.07, 0.0, 0.32), (0.1, 0.0, 0.25)], 0.012, IRON, 5)
    pole(mesh, [(-0.9, 0.35, 0.02), (0.2, 0.42, 0.05), (1.3, 0.38, 0.03)], 0.018, mesh.tone(PALE), 6)

    return {}


def stone_head(mesh: Mesh) -> dict:
    """The head of one of the four, washed up; it looks at the sky."""
    figure = stones.Figure(mesh, (0.0, 0.32, 0.3), np.array([[1.0, 0.0, 0.0], [0.0, 0.25, 0.97], [0.0, -0.97, 0.25]]), 1.9)
    stones.helm(figure, (0.0, 0.0, 0.0), stones.STONE[0])
    mesh.solid_box((-0.25, -0.35, 0.0), (0.25, 0.35, 0.45))

    return {}


PIECES = {name: piece for name, piece in globals().items() if name in ("bridge_trestle", "bridge_log", "bridge_hump", "bridge_oath", "bridge_ropes", "soldier_box", "stone_head")}
