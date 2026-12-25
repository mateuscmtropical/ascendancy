"""The clock tower at the west end of the Great Glasshouse: 8 m a side, a door on the terrace, another on the plank walk
that comes over the west wing, a stair round the inner walls past the pendulum and the wheels, and an open belfry.

Axes and heights as in conservatory_hall.py. Numbers are Claude's, the owner chose none."""

import math

import numpy as np

import haven_house as h
from conservatory_hall import GILT, HALL_Y, IVORY, TOP, VERDIGRIS, WALK, rib
from haven_house import STONE, UP, srgb
from haven_mesh import Mesh

AT = (-39.2, HALL_Y)
HALF, THICK = 4.0, 0.65
INNER = HALF - THICK
CLOCK, DIAL = 31.0, 2.45  # height of the middle of the four clocks above the terrace, their radius
BELFRY, SILL, WALL_TOP = 36.6, 37.7, 43.2
ROOF = 12.5
WIDE = 1.3  # of the stair
RISE = WALK / 5.0  # of a flight; the sixth lies flat, before the door of the walk
TILES = [srgb(tone) for tone in ("4F8F86", "5E9F92", "447C78", "6BA99A", "3F726F")]
PALE = [srgb(tone) for tone in ("E6DAC0", "DCCDB0", "EFE5CF", "D2C3A6", "E2D2B4")]
DIAL_COLOR = srgb("FFF0C8")
SIDES = (((-1, -1), (1, 0)), ((1, -1), (0, 1)), ((1, 1), (-1, 0)), ((-1, 1), (0, -1)))  # south, east, north, west


def openings(side: int) -> list:
    found = [{"at": HALF, "z": SILL, "w": 2.6, "h": 2.6, "arch": 1.3}]

    if side == 0:
        found.append({"at": HALF, "z": 0.0, "w": 1.7, "h": 2.2, "arch": 0.85})
    if side == 1:
        found.append({"at": HALF, "z": WALK, "w": 1.7, "h": 2.2, "arch": 0.85})

    for z in (7.4, 16.6, 22.4):
        if side in (0, 2) or z > 16.0:
            found += [{"at": HALF + way, "z": z, "w": 0.75, "h": 1.9, "arch": 0.38, "glass": True} for way in ((-1.0, 1.0) if z > 16.0 else (0.0,))]

    return found


def walls(mesh: Mesh) -> None:
    for side, (corner, along) in enumerate(SIDES):
        holes = openings(side)
        face = h.Wall(mesh, (corner[0] * HALF, corner[1] * HALF, 0.0), (*along, 0), HALF * 2.0, WALL_TOP, holes, bottom=-0.3)
        face.stones(PALE, 0.52, (0.7, 1.5), 0.05, joints=(side, (side + 1) % 4))
        back = SIDES[side][1]
        start = np.array([corner[0] * HALF, corner[1] * HALF, 0.0]) + np.array([*back, 0.0]) * (HALF * 2.0 - THICK) - face.out * THICK
        mirrored = [{**hole, "at": HALF * 2.0 - THICK - hole["at"]} for hole in holes]
        inner = h.Wall(mesh, start, (-along[0], -along[1], 0), INNER * 2.0, WALL_TOP, mirrored)

        if mesh.detail:
            inner.plane("plaster", h.PLASTER["cream"], 0.0, 1.2)

        for hole in holes:
            if mesh.detail or hole["w"] > 2.0:
                face.reveal({"steps": 8, **hole}, THICK, "stone", STONE[2])

            if hole["w"] > 1.0 and mesh.detail:
                face.surround({"steps": 8, **hole}, STONE, 0.3, 0.1)

            if hole.get("glass"):
                outline = face.outline({"steps": 8, **hole})
                points = [face.at(u, z, -THICK * 0.5) for u, z in outline]
                mesh.polygon("color_glass", points[::-1], srgb("F0C878"))
                mesh.polygon("color_glass", points, srgb("F0C878"))

        clock_face(mesh, face)

    for x in (-1.0, 1.0):
        for y in (-1.0, 1.0):  # corner piers
            for low, high, size in ((-0.3, 13.0, 1.5), (13.0, 27.4, 1.25), (27.4, WALL_TOP, 1.0)):
                spot = np.array([x * (HALF - 0.12), y * (HALF - 0.12)])

                for (cx, cy), along in SIDES:
                    h.Wall(mesh, (spot[0] + cx * size * 0.5, spot[1] + cy * size * 0.5, 0.0), (*along, 0), size, high, bottom=low).stones(STONE, 0.6, (0.5, 0.9), 0.04)

                mesh.block("stone", (*spot, high + 0.1), (size + 0.3, size + 0.3, 0.26), mesh.tone(STONE[2], 0.05), 0.07)

    for z, reach, tall in ((13.0, 0.34, 0.34), (27.4, 0.42, 0.4), (35.7, 0.42, 0.4), (WALL_TOP, 0.75, 0.55)):
        for (cx, cy), along in SIDES:
            out = np.cross((*along, 0), UP)
            mesh.block("stone", out * (HALF + reach * 0.4) + UP * z, (HALF * 2.0 + reach * 1.6, reach, tall), mesh.tone(STONE[2], 0.05), 0.08, [np.array([*along, 0.0]), -out, UP])


def clock_face(mesh: Mesh, wall: h.Wall) -> None:
    middle = wall.at(HALF, CLOCK, 0.12)
    spot = lambda angle, reach, away=0.0: middle + (wall.along * math.sin(angle) + UP * math.cos(angle)) * reach + wall.out * away  # noqa: E731
    parts = 40 if mesh.detail else 16
    turns = np.linspace(0.0, math.tau, parts + 1)
    mesh.polygon("color_glass", [spot(turn, DIAL) for turn in turns[:-1]][::-1], DIAL_COLOR)

    for reach, color, thick in ((DIAL + 0.16, VERDIGRIS, 0.42), (DIAL - 0.04, GILT, 0.12), (DIAL - 0.72, GILT, 0.07)):
        rib(mesh, [spot(turn, reach, 0.06) for turn in turns], thick, thick * 0.8, lambda _point: wall.out, color)

    for hour in range(12):
        turn = math.tau * hour / 12
        way = wall.along * math.sin(turn) + UP * math.cos(turn)
        size = (0.56, 0.2 if hour % 3 == 0 else 0.1, 0.08)
        mesh.block("ware", spot(turn, DIAL - 0.4, 0.06), size, IVORY * 0.12, 0.015, [way, np.cross(wall.out, way), wall.out])

    if mesh.detail:
        for minute in range(60):
            mesh.block("ware", spot(math.tau * minute / 60, DIAL - 0.17, 0.05), (0.07, 0.07, 0.05), IVORY * 0.12, 0.01)


def corner_at(number: int) -> np.ndarray:
    """Middle of the landing where flight `number` starts, going round with the sun."""
    reach = INNER - WIDE * 0.5
    x, y = ((-1, 1), (1, 1), (1, -1), (-1, -1))[number % 4]
    height = RISE * (number if number <= 5 else number - 1)

    return np.array([x * reach, y * reach, height])


def stair(mesh: Mesh) -> None:
    for number in range(17):
        spot = corner_at(number)

        if 0 < number < 16:
            slab(mesh, spot[:2] - WIDE * 0.5, spot[:2] + WIDE * 0.5, spot[2])

        if number < 16:
            flight(mesh, spot, corner_at(number + 1))

    slab(mesh, (-INNER + WIDE, -INNER), (INNER, INNER), BELFRY)
    slab(mesh, (-INNER, INNER - WIDE), (-INNER + WIDE, INNER), BELFRY)
    rail(mesh, (-INNER + WIDE, -INNER, BELFRY), (-INNER + WIDE, INNER - WIDE, BELFRY))


def slab(mesh: Mesh, low, high, z: float) -> None:
    if mesh.detail:
        count = max(1, round((high[1] - low[1]) / 0.33))

        for part in range(count):
            y = low[1] + (high[1] - low[1]) * (part + 0.5) / count
            mesh.block("wood", ((low[0] + high[0]) * 0.5, y, z - 0.06), (high[0] - low[0], (high[1] - low[1]) / count - 0.012, 0.12), mesh.tone(h.PALE_TIMBER, 0.12), 0.012)

    mesh.ground("WoodFloor", [(low[0], low[1], z), (high[0], low[1], z), (high[0], high[1], z), (low[0], high[1], z)], [(0, 1, 2), (0, 2, 3)])


def flight(mesh: Mesh, start, end) -> None:
    way = np.array([*np.sign(np.round(end[:2] - start[:2], 3)), 0.0])
    inward = np.array([way[1], -way[0], 0.0])
    first = start + way * WIDE * 0.5
    last = end - way * WIDE * 0.5
    steps = 13 if mesh.detail else 1
    edge = [first - inward * WIDE * 0.5, first + inward * WIDE * 0.5, last + inward * WIDE * 0.5, last - inward * WIDE * 0.5]
    mesh.ground("WoodFloor", edge, [(0, 1, 2), (0, 2, 3)])

    if mesh.detail:
        for step in range(steps):
            spot = first + (last - first) * (step + 0.5) / steps + UP * (last[2] - first[2]) * 0.5 / steps
            mesh.block("wood", spot - UP * 0.05, (WIDE, np.linalg.norm((last - first)[:2]) / steps + 0.03, 0.09), mesh.tone(h.PALE_TIMBER, 0.12), 0.012, [inward, np.cross(UP, inward), UP])

        for side in (-0.5, 0.5):
            shift = inward * side * (WIDE - 0.12) - UP * 0.2
            mesh.beam(first + shift, last + shift, 0.1, 0.24, h.TIMBER)

    rail(mesh, first + inward * WIDE * 0.5, last + inward * WIDE * 0.5)


def rail(mesh: Mesh, start, end) -> None:
    start, end = np.asarray(start, dtype=float), np.asarray(end, dtype=float)
    side = np.cross(end - start, UP)
    side = side / np.linalg.norm(side) * 0.05
    mesh.solid([spot + way + lift for spot in (start, end) for way in (side, -side) for lift in (UP * -0.1, UP * 1.1)])

    if not mesh.detail:
        return

    mesh.beam(start + UP, end + UP, 0.07, 0.07, GILT, UP, "ware", 0.015)
    mesh.beam(start + UP * 0.5, end + UP * 0.5, 0.04, 0.04, VERDIGRIS, UP, "ware", 0.01)

    for share in np.linspace(0.0, 1.0, 5):
        spot = start + (end - start) * share
        mesh.beam(spot - UP * 0.1, spot + UP * 1.02, 0.05, 0.05, IVORY, (1, 0, 0), "ware", 0.01)


def bodies(mesh: Mesh) -> None:
    for side, (corner, along) in enumerate(SIDES):
        along = np.array([*along, 0.0])
        out = np.cross(along, UP)
        origin = np.array([corner[0] * HALF, corner[1] * HALF, 0.0])
        box = lambda left, right, low, high: mesh.solid([origin + along * u + out * away + UP * z for u in (left, right) for away in (0.06, -THICK) for z in (low, high)])  # noqa: B023, E731
        door = {0: 0.0, 1: WALK}.get(side)

        if door is None:
            box(0.0, HALF * 2.0, -1.0, SILL)
        else:
            if door > 0.0:
                box(0.0, HALF * 2.0, -1.0, door - 0.02)

            box(0.0, HALF - 0.85, door - 0.02, door + 3.0)
            box(HALF + 0.85, HALF * 2.0, door - 0.02, door + 3.0)
            box(0.0, HALF * 2.0, door + 3.0, SILL)

        box(0.0, HALF - 1.3, SILL, WALL_TOP)
        box(HALF + 1.3, HALF * 2.0, SILL, WALL_TOP)
        box(0.0, HALF * 2.0, 41.4, WALL_TOP)

    mesh.solid([(x * 4.6, y * 4.6, WALL_TOP + 0.2) for x in (-1, 1) for y in (-1, 1)] + [(0, 0, WALL_TOP + ROOF)])


def tower(mesh: Mesh) -> dict:
    mesh.place(*AT, TOP)
    walls(mesh)
    stair(mesh)
    bodies(mesh)
    mesh.polygon("paving", [(-INNER, -INNER, 0.02), (INNER, -INNER, 0.02), (INNER, INNER, 0.02), (-INNER, INNER, 0.02)], STONE[0])

    for way in (-1.0, 1.0):  # the bell's timbers
        mesh.beam((-INNER, way * 0.7, 41.9), (INNER, way * 0.7, 41.9), 0.26, 0.32, h.TIMBER)

    mesh.polygon("wood", [(-HALF, HALF, WALL_TOP), (HALF, HALF, WALL_TOP), (HALF, -HALF, WALL_TOP), (-HALF, -HALF, WALL_TOP)], h.TIMBER * 0.7, [(0, 0.75), (4, 0.75), (4, 0.95), (0, 0.95)])
    mesh.place(*AT, TOP, 45.0)
    h.cone_roof(mesh, (0.0, 0.0, WALL_TOP + 0.25), HALF + 0.75, ROOF, TILES, 4, 0.5)
    mesh.lathe("ware", (0, 0, WALL_TOP + ROOF - 0.2), [(0.42, 0.0), (0.5, 0.25), (0.2, 0.6), (0.12, 1.3), (0.36, 1.65), (0.12, 2.0), (0.0, 3.2)], 12, GILT)
    mesh.place(*AT, TOP)
    lamps = [mesh.world((0.0, 0.0, z)) for z in (3.4, 14.6, 24.0, 39.2)]

    return {"lamps": lamps, "clock": [mesh.world((0.0, 0.0, CLOCK))], "bell": [mesh.world((0.0, 0.0, 41.6))], "chest": [mesh.world((1.6, 1.8, BELFRY))]}


# ---------- what moves: each on its own axle, facing south ----------

def hand(mesh: Mesh, long: float, wide: float) -> None:
    outline = [(-wide * 0.4, -long * 0.22), (wide * 0.4, -long * 0.22), (wide * 0.5, long * 0.66), (0.0, long), (-wide * 0.5, long * 0.66)]
    front = [np.array([x, -0.05, z]) for x, z in outline]
    back = [np.array([x, 0.0, z]) for x, z in outline]
    dark = IVORY * 0.1
    mesh.polygon("ware", front, dark)

    for step in range(5):
        after = (step + 1) % 5
        mesh.polygon("ware", [front[step], back[step], back[after], front[after]], dark)

    turns = np.linspace(0.0, math.tau, 13)
    mesh.polygon("ware", [np.array([math.cos(turn) * wide, -0.07, math.sin(turn) * wide]) for turn in turns[:-1]], GILT)


def hour_hand(mesh: Mesh) -> dict:
    hand(mesh, 1.4, 0.3)

    return {}


def minute_hand(mesh: Mesh) -> dict:
    hand(mesh, 2.05, 0.2)

    return {}


def gear(mesh: Mesh) -> dict:
    """A brass wheel of radius 1, axle along y."""
    teeth, turns = 24, np.linspace(0.0, math.tau, 25)
    ring = [np.array([math.cos(turn) * 0.86, 0.0, math.sin(turn) * 0.86]) for turn in turns]
    outward = lambda point: np.array([point[0], 0.0, point[2]])  # noqa: E731
    rib(mesh, ring, 0.14, 0.14, outward, GILT)

    for tooth in range(teeth):
        way = np.array([math.cos(math.tau * tooth / teeth), 0.0, math.sin(math.tau * tooth / teeth)])
        mesh.block("ware", way * 0.96, (0.12, 0.13, 0.1), GILT, 0.015, [way, np.array([0.0, 1.0, 0.0]), np.cross(way, (0.0, 1.0, 0.0))])

    for spoke in range(6):
        way = np.array([math.cos(math.tau * spoke / 6), 0.0, math.sin(math.tau * spoke / 6)])
        mesh.beam(way * 0.1, way * 0.82, 0.08, 0.09, GILT * 0.9, (0, 1, 0), "ware", 0.015)

    mesh.tube("ware", [(0, -0.3, 0), (0, 0.3, 0)], 0.12, VERDIGRIS, 10)

    return {}


def pendulum(mesh: Mesh) -> dict:
    """Hangs from its axle at the origin: nine metres of rod and a gilt disc a man could lie on."""
    mesh.beam((0, 0, 0.2), (0, 0, -9.0), 0.1, 0.1, IVORY, (1, 0, 0), "ware", 0.02)
    turns = np.linspace(0.0, math.tau, 29)

    for way in (-1.0, 1.0):
        rim = [np.array([math.cos(turn) * 0.85, way * 0.07, -9.0 + math.sin(turn) * 0.85]) for turn in turns[:-1]]

        for first, second in zip(rim, rim[1:] + rim[:1]):
            hub = np.array([0.0, way * 0.2, -9.0])
            mesh.polygon("ware", [hub, first, second] if way < 0 else [hub, second, first], GILT)

    return {}


PIECES = {"clock_tower": tower, "clock_hour": hour_hand, "clock_minute": minute_hand, "clock_gear": gear, "clock_pendulum": pendulum}
