"""What the Great Glasshouse of Glasshaven stands on and what grows in it: the terrace over the houses with its grand
stair, the parterres before it, and inside, round the Skyseed, a turquoise tree that opens its lamps at night, the beds
of the hall and of the three wings.

Axes and heights as in conservatory_hall.py. Numbers are Claude's, the owner chose none."""

import math

import numpy as np

import haven_house as h
from conservatory_hall import GILT, HALL_Y, TOP, VERDIGRIS, WINGS, frame, on
from haven_house import STONE, UP, srgb
from haven_mesh import Mesh, unit

WEST, EAST, SOUTH, NORTH = -46.0, 46.0, -30.0, 46.0
FOOT = -2.5
STAIR_HALF, STEPS, TREAD = 8.0, 36, 0.4
LANDING = SOUTH - STEPS * TREAD
SLAB = 2.0
POOL, POOL_RIM, ISLAND = 5.0, 5.6, 2.1
BEDS = ((98.0, 172.0), (188.0, 262.0), (278.0, 352.0))  # degrees; the stair to the gallery has the fourth quarter
BED_IN, BED_OUT = 8.0, 14.6
SOIL = srgb("6B4B34")
PAVING = [srgb(tone) for tone in ("D8CCB2", "CBBE9F", "E2D8C2", "BFB295", "D3C0A0")]
SKY = [srgb(tone) for tone in ("39B8B0", "5FD0C0", "2C9AA6", "8CE3CF", "49A8C4")]
DEEP = [srgb(tone) for tone in ("2F7A45", "3F8F4E", "5AA85A", "27663F")]
CITRUS = [srgb(tone) for tone in ("4F9148", "6BAA52", "3D7C3F")]
BLOOM = (srgb("F0609A"), srgb("F7C948"), srgb("B070E0"), srgb("FF8A5C"), srgb("F6F0FF"))


# ---------- the terrace ----------

def terrace(mesh: Mesh) -> dict:
    corners = [(WEST, SOUTH), (EAST, SOUTH), (EAST, NORTH), (WEST, NORTH)]

    for side, (start, end) in enumerate(zip(corners, corners[1:] + corners[:1])):
        along = unit((end[0] - start[0], end[1] - start[1], 0.0))
        long = math.dist(start, end)
        face = h.Wall(mesh, (*start, 0.0), along, long, TOP - 0.2, bottom=FOOT)
        face.stones(STONE, 0.56, (0.9, 1.9), 0.06, joints=(side, (side + 1) % 4))
        piers(mesh, face, side == 0)

        if mesh.detail:
            for number, u in enumerate(np.arange(6.0, long - 4.0, 8.0)):
                if side == 0 and abs(u - long * 0.5) < STAIR_HALF + 2.5:
                    continue

                h.vine(mesh, face, u, 0.4 if number % 2 else 2.0, TOP - 0.3, 1.5, 150, BLOOM[:3] if number % 3 == 0 else None)

    floor(mesh)
    balustrade(mesh, corners)
    lamps = grand_stair(mesh)
    parterres(mesh)
    mesh.solid_box((WEST, SOUTH, FOOT), (EAST, NORTH, TOP - 0.06))

    return {"lamps": lamps}


def piers(mesh: Mesh, face: h.Wall, has_stair: bool) -> None:
    for u in np.arange(2.0, face.length, 8.0):
        if has_stair and abs(u - face.length * 0.5) < STAIR_HALF + 1.0:
            continue

        for low, high, out in ((FOOT, 1.2, 0.8), (1.2, TOP - 0.35, 0.5)):
            mesh.block("stone", face.at(u, (low + high) * 0.5, out * 0.5), (1.2, out + 0.1, high - low), mesh.tone(STONE[4], 0.08), 0.08, [face.along, -face.out, UP])


def floor(mesh: Mesh) -> None:
    mesh.polygon("paving", [(WEST, SOUTH, TOP), (EAST, SOUTH, TOP), (EAST, NORTH, TOP), (WEST, NORTH, TOP)], PAVING[1] * 0.6 if mesh.detail else PAVING[2])
    mesh.ground("Stone", [(WEST, SOUTH, TOP + 0.02), (EAST, SOUTH, TOP + 0.02), (EAST, NORTH, TOP + 0.02), (WEST, NORTH, TOP + 0.02)], [(0, 1, 2), (0, 2, 3)])

    if mesh.detail:
        for row, y in enumerate(np.arange(SOUTH, NORTH - 0.1, SLAB)):
            for x in np.arange(WEST - (row % 2) * SLAB * 0.5, EAST - 0.1, SLAB):
                left, right = max(x, WEST) + 0.02, min(x + SLAB, EAST) - 0.02
                mesh.stud("paving", [(left, y + 0.02, TOP), (right, y + 0.02, TOP), (right, y + SLAB - 0.02, TOP), (left, y + SLAB - 0.02, TOP)], UP, 0.025, 0.02, mesh.tone(mesh.random.choice(PAVING), 0.07))


def balustrade(mesh: Mesh, corners: list) -> None:
    runs = [((WEST, SOUTH), (-STAIR_HALF - 0.6, SOUTH)), ((STAIR_HALF + 0.6, SOUTH), (EAST, SOUTH)), *zip(corners[1:], corners[2:] + corners[:1])]

    for start, end in runs:
        start, end = np.array([*start, TOP]), np.array([*end, TOP])
        along = unit(end - start)
        inward = np.cross(UP, along)
        start, end = start + inward * 0.3, end + inward * 0.3
        long = np.linalg.norm(end - start)
        axes = [along, inward, UP]
        middle = (start + end) * 0.5
        mesh.block("stone", middle + UP * 0.1, (long, 0.5, 0.2), STONE[2], 0.04, axes)
        mesh.block("stone", middle + UP * 1.06, (long, 0.46, 0.16), STONE[2] * 1.04, 0.05, axes)
        mesh.solid([spot + inward * way + UP * z for spot in (start, end) for way in (-0.25, 0.25) for z in (-0.2, 1.15)])
        count = max(2, round(long / 4.0))

        for post in range(count + 1):
            spot = start + along * long * post / count
            mesh.block("stone", spot + UP * 0.62, (0.62, 0.62, 1.24), mesh.tone(STONE[2], 0.05), 0.06, axes)

            if post % 2 == 0:
                urn(mesh, spot + UP * 1.24)

        if mesh.detail:
            for u in np.arange(0.7, long - 0.4, 0.62):
                mesh.lathe("stone", start + along * u + UP * 0.2, [(0.07, 0.0), (0.13, 0.26), (0.06, 0.55), (0.09, 0.8)], 5, STONE[2])


def urn(mesh: Mesh, spot) -> None:
    mesh.lathe("stone", spot, [(0.16, 0.0), (0.12, 0.1), (0.34, 0.36), (0.38, 0.56), (0.3, 0.58), (0.0, 0.5)], 10 if mesh.detail else 5, STONE[2] * 1.03)
    mesh.leaves(np.asarray(spot) + UP * 0.72, (0.4, 0.4, 0.3), 46, h.GREENS, 0.2)

    if mesh.detail:
        flowers(mesh, np.asarray(spot) + UP * 0.86, (0.4, 0.4, 0.2), 14, mesh.random.choice(BLOOM))


def flowers(mesh: Mesh, center, size, count: int, color, big: float = 0.13) -> None:
    mesh.leaves(center, size, count, [color, color * 0.85], big, 0.6)


def grand_stair(mesh: Mesh) -> list:
    rise = TOP / STEPS

    if mesh.detail:
        for step in range(STEPS):
            y, z = LANDING + TREAD * (step + 0.5), rise * (step + 1)
            cuts = [-STAIR_HALF, *sorted(mesh.random.uniform(-0.5, 0.5) + at for at in (-4.8, -1.6, 1.6, 4.8)), STAIR_HALF]

            for left, right in zip(cuts, cuts[1:]):
                mesh.block("paving", ((left + right) * 0.5, y, z - 0.1), (right - left - 0.015, TREAD + 0.05, 0.2), mesh.tone(mesh.random.choice(PAVING), 0.06), 0.02)
    else:
        mesh.polygon("paving", [(-STAIR_HALF, LANDING, 0.0), (STAIR_HALF, LANDING, 0.0), (STAIR_HALF, SOUTH, TOP), (-STAIR_HALF, SOUTH, TOP)], PAVING[1])

    mesh.ground("Stone", [(-STAIR_HALF, LANDING - 0.3, 0.0), (STAIR_HALF, LANDING - 0.3, 0.0), (STAIR_HALF, SOUTH + 0.05, TOP + 0.03), (-STAIR_HALF, SOUTH + 0.05, TOP + 0.03)], [(0, 1, 2), (0, 2, 3)])
    lamps = []

    for side in (-1.0, 1.0):
        long = SOUTH - LANDING
        inner, outer = side * STAIR_HALF, side * (STAIR_HALF + 1.2)
        slope = [(0.0, 1.1), (long, TOP + 1.1)]
        faces = ((inner, -side), (outer, side))

        for x, out in faces:
            start = (x, LANDING, 0.0) if out > 0 else (x, SOUTH, 0.0)
            tops = slope if out > 0 else [(0.0, TOP + 1.1), (long, 1.1)]
            h.Wall(mesh, start, (0, out, 0), long, tops, bottom=FOOT).stones(STONE, 0.5, (0.7, 1.4), 0.05)

        h.Wall(mesh, (min(inner, outer), LANDING, 0.0), (1, 0, 0), 1.2, 1.1, bottom=FOOT).stones(STONE, 0.5, (0.5, 0.7), 0.05)
        mesh.beam((side * (STAIR_HALF + 0.6), LANDING, 1.18), (side * (STAIR_HALF + 0.6), SOUTH, TOP + 1.18), 1.45, 0.2, STONE[2], UP, "stone", 0.05)
        mesh.solid([(x, y, z) for x in (inner, outer) for y, top in ((LANDING, 1.25), (SOUTH, TOP + 1.25)) for z in (FOOT, top)])

        for y, z in ((LANDING - 0.2, 0.0), (SOUTH + 0.2, TOP)):
            spot = np.array([side * (STAIR_HALF + 0.6), y, z])
            mesh.block("stone", spot + UP * 0.8, (1.7, 1.7, 1.9), mesh.tone(STONE[2], 0.05), 0.09)
            mesh.block("stone", spot + UP * 1.85, (1.95, 1.95, 0.22), mesh.tone(STONE[2], 0.05), 0.06)
            mesh.solid_box(spot - (0.85, 0.85, 1.0), spot + (0.85, 0.85, 1.95))
            lamps.append(standard(mesh, spot + UP * 1.95))

    return lamps


def standard(mesh: Mesh, foot) -> np.ndarray:
    """A lamp on a post, five round glasses like a sprig."""
    foot = np.asarray(foot, dtype=float)
    mesh.lathe("ware", foot, [(0.3, 0.0), (0.24, 0.2), (0.1, 0.42), (0.075, 2.6), (0.13, 2.75), (0.06, 2.9)], 10, VERDIGRIS)
    heads = [foot + UP * 3.3]

    for turn in range(4):
        out = on(0.62, 90.0 * turn + 45.0, 0.0)
        heads.append(foot + out + UP * 2.85)
        mesh.tube("ware", [foot + UP * 2.45, foot + out * 0.6 + UP * 2.4, foot + out + UP * 2.66], 0.035, GILT, 5)

    for head in heads:
        mesh.lathe("lantern", head, [(0.0, -0.2), (0.15, -0.13), (0.2, 0.0), (0.15, 0.13), (0.0, 0.2)], 10 if mesh.detail else 6, np.ones(3))

    return mesh.world(foot + UP * 3.0)


def parterres(mesh: Mesh) -> None:
    """Lawns, low hedges in a pattern and clipped trees, on the city's own ground either side of the stair."""
    for side in (-1.0, 1.0):
        low, high = np.array([12.5, -53.0]), np.array([43.0, -33.5])
        middle = (low + high) * 0.5
        point = lambda x, y, z=0.0: np.array([side * x, y, z])  # noqa: B023, E731
        lawn = [point(low[0], low[1], 0.12), point(high[0], low[1], 0.12), point(high[0], high[1], 0.12), point(low[0], high[1], 0.12)]
        mesh.polygon("lawn", lawn if side > 0 else lawn[::-1], srgb("7FB252"))
        mesh.solid([point(x, y, z) for x in (low[0], high[0]) for y in (low[1], high[1]) for z in (-0.5, 0.12)])

        for start, end in (((low[0], low[1]), (high[0], low[1])), ((high[0], low[1]), (high[0], high[1])), ((high[0], high[1]), (low[0], high[1])), ((low[0], high[1]), (low[0], low[1]))):
            mesh.beam(point(*start, 0.1), point(*end, 0.1), 0.4, 0.36, STONE[2], UP, "stone", 0.05)

        for ring in range(20):  # a round of box hedge with flowers in it
            angle = math.tau * ring / 20

            if ring % 5 != 0:
                hedge(mesh, point(middle[0] + 5.6 * math.cos(angle), middle[1] + 5.6 * math.sin(angle), 0.12), (0.95, 0.95, 0.45))

        for x, y in ((low[0] + 3, low[1] + 3), (high[0] - 3, low[1] + 3), (low[0] + 3, high[1] - 4), (high[0] - 3, high[1] - 4)):
            topiary(mesh, point(x, y, 0.12))

        fruit_tree(mesh, point(middle[0], middle[1], 0.12), 1.5, SKY, None)

        for spot in range(8):
            angle = math.tau * (spot + 0.5) / 8
            clump(mesh, point(middle[0] + 3.2 * math.cos(angle), middle[1] + 3.2 * math.sin(angle), 0.12), BLOOM[spot % 5])


# ---------- plants ----------

def hedge(mesh: Mesh, spot, size) -> None:
    mesh.leaves(np.asarray(spot) + UP * size[2] * 0.8, size, 120, DEEP, 0.22)
    mesh.lathe("leaf", spot, [(size[0] * 0.8, 0.0), (size[0] * 0.85, size[2]), (size[0] * 0.5, size[2] * 1.6), (0.0, size[2] * 1.7)], 8, DEEP[0] * 0.55)


def topiary(mesh: Mesh, spot) -> None:
    for z, reach in ((1.0, 1.0), (2.2, 0.74), (3.2, 0.46)):
        mesh.lathe("leaf", np.asarray(spot) + UP * z, [(0.0, -reach * 0.75), (reach * 0.8, 0.0), (0.0, reach * 0.75)], 8, DEEP[0] * 0.5)
        mesh.leaves(np.asarray(spot) + UP * z, (reach, reach, reach * 0.8), 150, DEEP, 0.22)

    mesh.beam(spot, np.asarray(spot) + UP * 3.4, 0.16, 0.16, h.TIMBER, (1, 0, 0))
    mesh.solid([np.asarray(spot) + (x, y, z) for x in (-0.6, 0.6) for y in (-0.6, 0.6) for z in (0.0, 2.6)])


def clump(mesh: Mesh, spot, color, big: float = 1.0) -> None:
    spot = np.asarray(spot, dtype=float)
    mesh.leaves(spot + UP * 0.3 * big, (0.6 * big, 0.6 * big, 0.36 * big), 50, DEEP, 0.3 * big, 0.9)
    flowers(mesh, spot + UP * 0.56 * big, (0.56 * big, 0.56 * big, 0.26 * big), 26, color, 0.17 * big)


def frond(mesh: Mesh, foot, degrees: float, long: float, rise: float, colors: list, wide: float = 0.34) -> None:
    """A long leaf that goes up, out and over."""
    out, side, _up = frame(degrees)
    rows = 7 if mesh.detail else 4
    grid = []

    for share in np.linspace(0.0, 1.0, rows):
        middle = np.asarray(foot) + out * long * share + UP * rise * math.sin(share * 2.5) * (1.0 if share < 0.6 else 1.0 - (share - 0.6) * 0.8)
        half = wide * math.sin(math.pi * min(1.0, 0.12 + share * 0.88)) + 0.015
        grid.append([middle - side * half, middle - UP * half * 0.35, middle + side * half])

    mesh.sheet("leaf", np.array(grid), mesh.tone(mesh.random.choice(colors), 0.14), both=True)


def fern(mesh: Mesh, spot, big: float, colors: list) -> None:
    count = 11 if mesh.detail else 5
    turn = mesh.random.uniform(0.0, 360.0)

    for part in range(count):
        frond(mesh, spot, turn + 360.0 * part / count, big * mesh.random.uniform(0.8, 1.15), big * mesh.random.uniform(0.55, 0.95), colors, big * 0.15)


def palm(mesh: Mesh, spot, tall: float) -> None:
    spot = np.asarray(spot, dtype=float)
    lean = on(mesh.random.uniform(0.2, 0.7), mesh.random.uniform(0.0, 360.0), 0.0)
    path = [spot + lean * share * share + UP * tall * share for share in np.linspace(0.0, 1.0, 9)]
    mesh.tube("wood", path, 0.17, h.TIMBER * 1.1, 8)

    if mesh.detail:
        for number, point in enumerate(path[1:]):
            mesh.lathe("wood", point - UP * 0.1, [(0.17, 0.0), (0.225, 0.12), (0.16, 0.16)], 8, h.TIMBER)

    mesh.solid([spot + on(0.2, 90.0 * side, z) for side in range(4) for z in (0.0, 2.4)])

    for layer, (rise, long) in enumerate(((1.5, 2.6), (0.7, 3.1))):
        count = 8 if mesh.detail else 5

        for part in range(count):
            frond(mesh, path[-1], 360.0 * (part + layer * 0.5) / count + mesh.random.uniform(-9, 9), long, rise, DEEP, 0.36)


def fruit_tree(mesh: Mesh, spot, big: float, colors: list, fruit) -> None:
    spot = np.asarray(spot, dtype=float)
    mesh.tube("wood", [spot, spot + (0.08, 0.03, 0.8 * big), spot + (0.0, 0.0, 1.5 * big)], 0.1 * big, h.TIMBER, 7)
    mesh.lathe("leaf", spot + UP * 2.1 * big, [(0.0, -0.7 * big), (0.7 * big, 0.0), (0.0, 0.7 * big)], 8, colors[0] * 0.45)
    mesh.leaves(spot + UP * 2.1 * big, (0.95 * big, 0.95 * big, 0.85 * big), 520, colors, 0.16 * big)
    mesh.solid([spot + on(0.16 * big, 90.0 * side, z) for side in range(4) for z in (0.0, 1.6 * big)])

    if fruit is not None and mesh.detail:
        for _ in range(16):
            way = unit([mesh.random.gauss(0, 1), mesh.random.gauss(0, 1), mesh.random.uniform(-0.7, 0.5)])
            mesh.lathe("ware", spot + UP * 2.1 * big + way * 0.93 * big, [(0.0, -0.09), (0.09, 0.0), (0.0, 0.09)], 7, fruit)


# ---------- the garden inside ----------

def garden(mesh: Mesh) -> dict:
    mesh.place(0.0, HALL_Y, TOP)
    pool(mesh)
    blossoms = skyseed(mesh)

    for first, last in BEDS:
        round_bed(mesh, first, last)

    for turn, plants in zip(WINGS, (orchard, fernery, herbs)):
        mesh.place(0.0, HALL_Y, TOP, turn)

        for side in (-1.0, 1.0):
            wing_bed(mesh, side)
            plants(mesh, side)

    mesh.place(0.0, HALL_Y, TOP)

    for degrees in (112.0, 158.0, 202.0, 248.0, 292.0, 338.0):
        bench(mesh, degrees)

    return {"blossoms": blossoms, "pool": [mesh.world((0.0, 0.0, 0.42))]}


def ring_of(mesh: Mesh, key: str, low: float, high: float, z: float, color, parts: int = 32) -> None:
    for part in range(parts):
        first, last = 360.0 * part / parts, 360.0 * (part + 1) / parts
        mesh.polygon(key, [on(low, first, z), on(high, first, z), on(high, last, z), on(low, last, z)], color)


def pool(mesh: Mesh) -> None:
    parts = 28
    ring_of(mesh, "tile", ISLAND, POOL, 0.05, srgb("2E7F8C"), parts)

    for part in range(parts):
        middle = 360.0 * (part + 0.5) / parts
        chord = 2.0 * POOL_RIM * math.tan(math.pi / parts)
        mesh.block("stone", on((POOL + POOL_RIM) * 0.5, middle, 0.25), (POOL_RIM - POOL, chord, 0.52), mesh.tone(STONE[2], 0.07), 0.05, frame(middle))
        mesh.solid([on(reach, middle + way * 180.0 / parts, z) for reach in (POOL, POOL_RIM) for way in (-1, 1) for z in (-0.2, 0.5)])

    mesh.lathe("stone", (0, 0, 0), [(ISLAND + 0.3, 0.0), (ISLAND + 0.2, 0.5), (ISLAND, 0.66)], 18, STONE[1])
    mesh.lathe("lawn", (0, 0, 0), [(ISLAND, 0.66), (1.2, 0.95), (0.0, 1.05)], 18, srgb("6FA650"))
    mesh.solid([on(ISLAND + 0.2, 45.0 * side, z) for side in range(8) for z in (-0.2, 0.75)])

    if mesh.detail:
        for number in range(9):
            lily(mesh, on(mesh.random.uniform(2.9, 4.5), 40.0 * number + mesh.random.uniform(-14, 14), 0.44), BLOOM[number % 5] if number % 2 else None)


def lily(mesh: Mesh, spot, color) -> None:
    turns = np.linspace(0.25, math.tau - 0.25, 10)
    mesh.polygon("leaf", [spot, *[spot + on(0.42, math.degrees(turn), 0.0) for turn in turns]], mesh.tone(DEEP[2], 0.1))

    if color is not None:
        flowers(mesh, spot + UP * 0.1, (0.13, 0.13, 0.09), 12, color, 0.18)


def skyseed(mesh: Mesh) -> list:
    """The tree the house was built round: seven stems wound into one, open at the top, lamps under every bough."""
    blossoms, stems = [], 7

    for stem in range(stems):
        turn = 360.0 * stem / stems
        reach = 6.4 if stem % 2 else 8.0
        tip = 19.5 if stem % 2 else 15.8
        path = []

        for share in np.linspace(0.0, 1.0, 17):
            open_share = max(0.0, (share - 0.5) / 0.5)
            wide = 1.05 - 0.72 * min(1.0, share / 0.35) + reach * open_share**1.5
            path.append(on(wide, turn + 250.0 * min(share, 0.62), 0.7 + (tip - 0.7) * (share if share < 0.5 else 0.5 + (share - 0.5) * (1.4 - 0.4 * open_share))))

        for first, thick in ((0, 0.42), (6, 0.32), (10, 0.2)):
            last = {0: 8, 6: 12, 10: 17}[first]
            mesh.tube("wood", path[first:last], thick, srgb("CFC4B8") * 0.8, 9 if mesh.detail else 5)

        for share, size in ((16, 3.0), (13, 2.3)):
            crown = path[share] + UP * 0.7
            mesh.leaves(crown, (size, size, size * 0.52), 950 if share == 16 else 560, SKY, 0.34, 0.2)
            mesh.leaves(crown - UP * 0.2, (size * 0.6, size * 0.6, size * 0.3), 60, [SKY[2] * 0.5], 0.7)

            for number in range(5 if mesh.detail else 2):
                spot = crown + on(size * mesh.random.uniform(0.3, 0.85), mesh.random.uniform(0.0, 360.0), -size * 0.4 - mesh.random.uniform(0.3, 1.5))
                mesh.tube("leaf", [spot + UP * 1.4, spot + UP * 0.1], 0.02, SKY[2], 4)
                mesh.lathe("lantern", spot, [(0.02, 0.14), (0.13, 0.02), (0.17, -0.14), (0.1, -0.26), (0.0, -0.2)][::-1], 7, srgb("BFFFF0"))

        blossoms.append(mesh.world(path[16] - UP * 1.6))

    crown = np.array([0.0, 0.0, 19.6])
    mesh.leaves(crown, (4.2, 4.2, 2.2), 1500, SKY, 0.36, 0.2)
    mesh.leaves(crown, (2.6, 2.6, 1.2), 90, [SKY[2] * 0.5], 0.8)
    mesh.solid([on(1.35, 60.0 * side, z) for side in range(6) for z in (0.5, 9.0)])
    clump(mesh, on(1.6, 100.0, 0.9), BLOOM[2], 0.8)
    clump(mesh, on(1.6, 220.0, 0.9), BLOOM[4], 0.8)
    clump(mesh, on(1.6, 340.0, 0.9), BLOOM[0], 0.8)

    return blossoms


def round_bed(mesh: Mesh, first: float, last: float) -> None:
    parts = 9
    cuts = np.linspace(first, last, parts + 1)

    for low, high in zip(cuts, cuts[1:]):
        middle = (low + high) * 0.5
        mesh.polygon("lawn", [on(BED_IN, low, 0.36), on(BED_OUT, low, 0.36), on(BED_OUT, high, 0.36), on(BED_IN, high, 0.36)], SOIL)

        for reach in (BED_IN, BED_OUT):
            mesh.block("stone", on(reach, middle, 0.22), (0.36, math.radians(high - low) * reach + 0.12, 0.46), mesh.tone(STONE[2], 0.07), 0.05, frame(middle))

        mesh.solid([on(reach, degrees, z) for reach in (BED_IN - 0.18, BED_OUT + 0.18) for degrees in (low, high) for z in (-0.2, 0.42)])

    for degrees in (first, last):
        mesh.block("stone", on((BED_IN + BED_OUT) * 0.5, degrees, 0.22), (BED_OUT - BED_IN, 0.36, 0.46), mesh.tone(STONE[2], 0.07), 0.05, frame(degrees))

    for number, degrees in enumerate(np.linspace(first + 7, last - 7, 4)):
        if number % 3 == 0:
            palm(mesh, on(12.4, degrees, 0.36), 5.2 + 0.9 * (number % 2))
        else:
            fern(mesh, on(12.6, degrees, 0.36), 2.0, DEEP)
            fruit_tree(mesh, on(10.9, degrees, 0.36), 1.0, CITRUS, None)

    for degrees in np.linspace(first + 3, last - 3, 11):
        clump(mesh, on(8.8 + mesh.random.uniform(-0.15, 0.35), degrees, 0.36), mesh.random.choice(BLOOM), 0.85)

    for degrees in np.linspace(first + 5, last - 5, 7):
        fern(mesh, on(10.0 + mesh.random.uniform(-0.4, 0.8), degrees, 0.36), mesh.random.uniform(0.8, 1.3), h.GREENS)


BED = (20.4, 33.6, 3.0, 8.2)  # of a wing: x from, x to, and how far from its middle


def wing_bed(mesh: Mesh, side: float) -> None:
    near, far, low, high = BED
    corners = [(near, side * low), (far, side * low), (far, side * high), (near, side * high)]
    soil = [np.array([*corner, 0.36]) for corner in corners]
    mesh.polygon("lawn", soil if side > 0 else soil[::-1], SOIL)
    mesh.solid([(*corner, z) for corner in corners for z in (-0.2, 0.42)])

    for start, end in zip(corners, corners[1:] + corners[:1]):
        mesh.beam((*start, 0.22), (*end, 0.22), 0.36, 0.46, STONE[2], UP, "stone", 0.05)


def orchard(mesh: Mesh, side: float) -> None:
    for number, x in enumerate((22.4, 25.6, 28.8, 32.0)):
        fruit_tree(mesh, (x, side * 5.7, 0.36), 1.25, CITRUS, srgb("F29A2E") if (number + (side > 0)) % 2 else srgb("F4DC4A"))

    for x in np.arange(21.2, 33.3, 1.5):
        clump(mesh, (x, side * 3.8, 0.36), BLOOM[4] if side > 0 else BLOOM[1], 0.75)


def fernery(mesh: Mesh, side: float) -> None:
    for number, x in enumerate(np.arange(21.6, 33.4, 2.3)):
        fern(mesh, (x, side * 6.6, 0.36), 2.3 if number % 2 else 1.8, DEEP)
        fern(mesh, (x + 1.0, side * 4.4, 0.36), 1.1, h.GREENS)
        clump(mesh, (x, side * 3.7, 0.36), BLOOM[2 if number % 2 else 0], 0.8)

    palm(mesh, (27.0, side * 5.6, 0.36), 5.4)


def herbs(mesh: Mesh, side: float) -> None:
    rows = ((3.8, BLOOM[2]), (5.0, BLOOM[1]), (6.2, BLOOM[3]), (7.4, BLOOM[0]))

    for y, color in rows:
        for x in np.arange(21.2, 33.3, 1.35):
            clump(mesh, (x, side * y, 0.36), color, 0.72)


def bench(mesh: Mesh, degrees: float) -> None:
    """Between two beds' curbs and the water, facing the tree."""
    out, side, _up = frame(degrees)
    middle = on(7.2, degrees, 0.0)
    axes = [side, -out, UP]

    for step in range(3):
        mesh.block("wood", middle + out * (0.16 * step - 0.16) + UP * 0.46, (1.7, 0.14, 0.05), mesh.tone(h.PALE_TIMBER, 0.1), 0.012, axes)

    for way in (-0.7, 0.7):
        mesh.block("ware", middle + side * way + UP * 0.22, (0.08, 0.46, 0.44), VERDIGRIS, 0.02, axes)

    mesh.solid([middle + side * way + out * deep + UP * z for way in (-0.85, 0.85) for deep in (-0.24, 0.24) for z in (0.0, 0.48)])


PIECES = {"glasshouse_terrace": terrace, "glasshouse_garden": garden}
