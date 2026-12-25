"""The watch posts of the roads: a square of grey stone with a timber walk all the way round it, open watch roofs on the
corners, and in the middle the beacon tower, whose stair climbs three sides of it to the fire basket. Barracks, stable,
mess and practice yard for the people who live there. Front toward -y (out of the post for walls and gate), ground at
z = 0. Numbers are Claude's, the owner chose none."""

import math

import numpy as np

import haven_house as h
import haven_works as works
from anchor_village import ROCKY, smithy
from haven_buildings import fill_holes, four_walls
from haven_homes import windows
from haven_house import IRON, PALE_TIMBER, SHUTTER, TIMBER, UP, Wall, srgb
from haven_mesh import Mesh
from spire_tower import frame, on

BOARD = [srgb(tone) for tone in ("8A7763", "79674F", "9A8870", "6C5C4A")]
SHINGLE = [srgb(tone) for tone in ("6F6A62", "7E766A", "5F5B56", "8A8172")]
BLUE, GOLD = srgb("2F4E78"), srgb("C99A3F")
CROWN, OUTLAW = (BLUE, GOLD), (srgb("26221F"), srgb("7A2A20"))  # the cloth and its hem
CANVAS = srgb("D9CDB2")
RUN, HIGH, THICK, WALK = 8.0, 4.9, 1.5, 1.5  # a run of wall: long, walk height, stone, timber walk behind it
KEEP, TOP = 4.8, 17.0  # half of its side, height of the platform
STAIR = 1.75


def merlons(mesh: Mesh, start: tuple, end: tuple, z: float, tall: float = 1.35) -> None:
    start, end = np.array([*start, z]), np.array([*end, z])
    length = np.linalg.norm(end - start)
    along = (end - start) / length
    axes = [along, np.cross(UP, along), UP]
    count = max(1, round(length / 1.75))
    mesh.block("stone", (start + end) * 0.5 + UP * 0.28, (length, 0.5, 0.56), mesh.tone(ROCKY[1], 0.05), 0.05, axes)

    for number in range(count):
        middle = start + along * length * (number + 0.5) / count
        mesh.block("stone", middle + UP * (tall * 0.5 + 0.28), (1.05, 0.5, tall - 0.5), mesh.tone(mesh.random.choice(ROCKY), 0.07), 0.06, axes)
        mesh.block("stone", middle + UP * (tall + 0.08), (1.15, 0.6, 0.13), mesh.tone(ROCKY[2], 0.05), 0.04, axes)


def boards(mesh: Mesh, low: tuple, high: tuple, z: float) -> None:
    """A floor of planks across y."""
    count = max(1, round((high[0] - low[0]) / 0.34))

    for number in range(count if mesh.detail else 1):
        wide = (high[0] - low[0]) / (count if mesh.detail else 1)
        mesh.block("wood", (low[0] + wide * (number + 0.5), (low[1] + high[1]) * 0.5, z), (high[1] - low[1], wide - 0.015, 0.08), mesh.tone(mesh.random.choice(BOARD)), 0.012, [(0, 1, 0), (-1, 0, 0), UP])

    mesh.ground("WoodFloor", [(low[0], low[1], z + 0.04), (high[0], low[1], z + 0.04), (high[0], high[1], z + 0.04), (low[0], high[1], z + 0.04)], [(0, 1, 2), (0, 2, 3)])


def rail(mesh: Mesh, start, end) -> None:
    start, end = np.asarray(start, dtype=float), np.asarray(end, dtype=float)
    count = max(1, round(np.linalg.norm(end - start) / 2.0))

    for number in range(count + 1):
        foot = start + (end - start) * number / count
        mesh.beam(foot, foot + UP * 1.05, 0.12, 0.12, mesh.tone(TIMBER), (0, 1, 0) if abs((end - start)[0]) > 0.1 else (1, 0, 0))

    for lift in (0.55, 1.0):
        mesh.beam(start + UP * lift, end + UP * lift, 0.09, 0.09, mesh.tone(TIMBER))

    mesh.solid([point + UP * lift + side for point in (start, end) for lift in (0.0, 1.1) for side in (np.array([0.05, 0.05, 0]), np.array([-0.05, -0.05, 0]))])


def post_wall(mesh: Mesh, is_broken: bool = False, rail_to: float = RUN * 0.5 + 0.04) -> dict:
    half = RUN * 0.5 + 0.04
    top = [(0.0, HIGH), (half * 2, HIGH)]

    if is_broken:
        top = [(0.0, HIGH), (1.7, HIGH - 0.3), (2.5, 3.0), (3.6, 2.2), (4.6, 0.9), (5.8, 1.3), (6.9, 2.9), (half * 2, HIGH - 0.6)]

    for facing in (1, -1):
        shape = top if facing > 0 else [(half * 2 - u, z) for u, z in reversed(top)]
        face = Wall(mesh, (-half * facing, -THICK * 0.5 * facing, 0.0), (facing, 0, 0), half * 2, shape, [], -1.2)
        face.stones(ROCKY, 0.5, (0.55, 1.2), 0.06)

    if is_broken:
        for start, end in zip(top, top[1:]):
            mesh.solid([(-half + u, y, z) for u, high in (start, end) for z in (-1.0, high) for y in (-THICK * 0.5, THICK * 0.5)])
            middle = (start[0] + end[0]) * 0.5 - half
            high = min(start[1], end[1])

            for _ in range(5):
                mesh.block("stone", (middle + mesh.random.uniform(-0.5, 0.5), mesh.random.uniform(-0.5, 0.5), high + mesh.random.uniform(-0.1, 0.2)), (0.7, 0.6, 0.4), mesh.tone(mesh.random.choice(ROCKY), 0.08), 0.08, frame(mesh.random.uniform(0, 90)))

        for _ in range(34 if mesh.detail else 12):
            size = mesh.random.uniform(0.3, 0.85)
            spot = (mesh.random.gauss(0.6, 1.3), mesh.random.gauss(-1.2, 1.4), size * 0.22)
            mesh.block("stone", spot, (size, size * 0.7, size * 0.55), mesh.tone(mesh.random.choice(ROCKY), 0.08), 0.07, frame(mesh.random.uniform(0, 180)))

        return {}

    mesh.block("paving", (0, 0, HIGH - 0.06), (half * 2, THICK, 0.16), ROCKY[3], 0.03)
    merlons(mesh, (-half, -THICK * 0.5 + 0.25), (half, -THICK * 0.5 + 0.25), HIGH)
    mesh.solid_box((-half, -THICK * 0.5, -1.2), (half, THICK * 0.5, HIGH))
    mesh.solid_box((-half, -THICK * 0.5, HIGH), (half, -THICK * 0.5 + 0.5, HIGH + 1.4))
    mesh.ground("Stone", [(-half, -0.3, HIGH + 0.02), (half, -0.3, HIGH + 0.02), (half, THICK * 0.5, HIGH + 0.02), (-half, THICK * 0.5, HIGH + 0.02)], [(0, 1, 2), (0, 2, 3)])
    boards(mesh, (-half, THICK * 0.5), (half, THICK * 0.5 + WALK), HIGH - 0.02)

    for x in (-2.6, 0.0, 2.6):
        mesh.beam((x, THICK * 0.5 + WALK - 0.2, -0.3), (x, THICK * 0.5 + WALK - 0.2, HIGH - 0.1), 0.22, 0.22, mesh.tone(TIMBER), (0, 1, 0))
        mesh.beam((x, THICK * 0.5, HIGH - 1.3), (x, THICK * 0.5 + WALK - 0.2, HIGH - 0.2), 0.14, 0.14, mesh.tone(TIMBER))

    mesh.beam((-half, THICK * 0.5 + WALK - 0.2, HIGH - 0.17), (half, THICK * 0.5 + WALK - 0.2, HIGH - 0.17), 0.2, 0.2, mesh.tone(TIMBER))
    rail(mesh, (-half, THICK * 0.5 + WALK - 0.06, HIGH), (rail_to, THICK * 0.5 + WALK - 0.06, HIGH))

    return {}


def post_stair(mesh: Mesh) -> dict:
    """The way up to the walk, laid along the inner side of one run; the walk's rail is open at its head."""
    count, start, long, y = 26, -4.2, 6.2, THICK * 0.5 + WALK + 0.75
    head = start + long

    for step in range(count):
        z = HIGH * (step + 1) / count
        mesh.block("wood", (start + long * (step + 0.5) / count, y, z - 0.05), (long / count + 0.05, 1.4, 0.09), mesh.tone(mesh.random.choice(BOARD)), 0.015)

    for side in (-0.7, 0.7):
        mesh.beam((start, y + side, -0.05), (head, y + side, HIGH - 0.15), 0.12, 0.3, mesh.tone(TIMBER))

    boards(mesh, (head, y - 0.8), (head + 1.5, y + 0.7), HIGH - 0.02)

    for x in (head + 0.1, head + 1.4):
        mesh.beam((x, y + 0.6, -0.3), (x, y + 0.6, HIGH - 0.1), 0.2, 0.2, mesh.tone(TIMBER), (0, 1, 0))

    mesh.beam((start + long * 0.5, y + 0.6, -0.3), (start + long * 0.5, y + 0.6, HIGH * 0.5 - 0.1), 0.2, 0.2, mesh.tone(TIMBER), (0, 1, 0))
    rail(mesh, (start + 0.6, y + 0.72, 0.4), (head, y + 0.72, HIGH))
    rail(mesh, (head, y + 0.72, HIGH), (head + 1.5, y + 0.72, HIGH))
    mesh.ground("WoodFloor", [(start - 0.3, y - 0.7, -0.15), (start - 0.3, y + 0.7, -0.15), (head, y + 0.7, HIGH), (head, y - 0.7, HIGH)], [(0, 2, 1), (0, 3, 2)])

    return {}


def watch_roof(mesh: Mesh, reach: float, foot: float, eave: float, sides: int = 8) -> None:
    for side in range(sides):
        spot = on(reach, 360.0 * (side + 0.5) / sides, 0.0)
        mesh.beam(spot + UP * foot, spot + UP * eave, 0.2, 0.2, mesh.tone(TIMBER), (0, 1, 0))

    for side in range(sides):
        start, end = (on(reach, 360.0 * (side + turn) / sides, eave - 0.1) for turn in (0.5, 1.5))
        mesh.beam(start, end, 0.2, 0.22, mesh.tone(TIMBER))

    h.cone_roof(mesh, (0, 0, eave), reach + 0.9, 3.5, SHINGLE, 10, 0.22)


def post_tower(mesh: Mesh) -> dict:
    """A corner: a fat drum with its floor level with the walk, an open roof over it. Outside is -x and -y."""
    reach = 3.7
    works.drum(mesh, 0, 0, reach, -1.2, HIGH, 14, ROCKY, 0.5)
    works.ring_course(mesh, 0, 0, reach + 0.05, HIGH - 0.5, 0.35, 0.35, 14, ROCKY[2])
    mesh.lathe("paving", (0, 0, 0), [(reach, HIGH - 0.02), (0.0, HIGH)], 20, ROCKY[3], False)
    mesh.ground("Stone", [(0, 0, HIGH + 0.02), *[on(reach + 0.1, 30.0 * side, HIGH + 0.02) for side in range(12)]], [(0, side + 1, (side + 1) % 12 + 1) for side in range(12)])
    mesh.solid([on(reach, 30.0 * side, z) for side in range(12) for z in (-1.2, HIGH)])

    for part in range(13):  # merlons on the outer side only: the walk comes in from the other two
        degrees = 122.0 + 17.0 * (part + 0.0)

        if part % 2 == 0:
            mesh.block("stone", on(reach - 0.25, degrees, HIGH + 0.95), (0.5, 1.05, 0.85), mesh.tone(mesh.random.choice(ROCKY), 0.07), 0.06, frame(degrees))
            mesh.block("stone", on(reach - 0.25, degrees, HIGH + 1.42), (0.6, 1.15, 0.13), mesh.tone(ROCKY[2], 0.05), 0.04, frame(degrees))

        mesh.block("stone", on(reach - 0.25, degrees, HIGH + 0.28), (0.5, 1.12, 0.56), mesh.tone(ROCKY[1], 0.05), 0.05, frame(degrees))
        mesh.solid([on(near, degrees + turn, HIGH + lift) for near in (reach - 0.5, reach) for turn in (-8.5, 8.5) for lift in (0.0, 1.4)])

    watch_roof(mesh, reach - 0.7, HIGH, HIGH + 3.1)

    return {"lamps": [h.lantern(mesh, (0.0, 0.0, HIGH + 2.9))]}


def post_gate(mesh: Mesh, dye: tuple = CROWN) -> dict:
    wide, half, deep = 5.0, 8.0, THICK
    arch = {"at": half, "z": 0.0, "w": wide, "h": 2.7, "arch": 1.45, "steps": 12, "kind": "arch"}
    lamps = []

    for facing in (1, -1):
        face = Wall(mesh, (-half * facing, -deep * 0.5 * facing, 0.0), (facing, 0, 0), half * 2, HIGH, [arch], -1.0)
        face.stones(ROCKY, 0.5, (0.55, 1.2), 0.06)
        face.surround(face.openings[0], ROCKY, 0.5, 0.14)
        face.reveal(face.openings[0], deep * 0.5 + 0.02, "stone", ROCKY[1])

        if mesh.detail:
            lamps += [h.bracket_lamp(mesh, face, half + side * 3.1, 3.3) for side in (-1, 1)]

    mesh.solid_box((-half, -deep * 0.5, 4.2), (half, deep * 0.5, HIGH))
    mesh.block("paving", (0, 0, HIGH - 0.06), (half * 2, THICK, 0.16), ROCKY[3], 0.03)
    merlons(mesh, (-2.4, -deep * 0.5 + 0.25), (2.4, -deep * 0.5 + 0.25), HIGH)
    mesh.solid_box((-half, -deep * 0.5, HIGH), (half, -deep * 0.5 + 0.5, HIGH + 1.4))
    mesh.ground("Stone", [(-half, -0.3, HIGH + 0.02), (half, -0.3, HIGH + 0.02), (half, THICK * 0.5, HIGH + 0.02), (-half, THICK * 0.5, HIGH + 0.02)], [(0, 1, 2), (0, 2, 3)])
    boards(mesh, (-half, THICK * 0.5), (half, THICK * 0.5 + WALK), HIGH - 0.02)
    rail(mesh, (-half, THICK * 0.5 + WALK - 0.06, HIGH), (half, THICK * 0.5 + WALK - 0.06, HIGH))

    for side in (-1, 1):  # two square towers that stand out from the wall
        x, reach, tall = side * 5.2, 2.2, 8.6
        slit = {"at": reach, "z": 5.6, "w": 0.6, "h": 0.9, "arch": 0.3, "steps": 5}
        walls = four_walls(mesh, (x - reach, -deep * 0.5 - 2.4), (x + reach, -deep * 0.5 + 0.1), 0.0, [tall] * 4, [[slit], [], [], []], -1.0)

        for wall in walls:
            wall.stones(ROCKY, 0.5, (0.55, 1.2), 0.06)

            for opening in wall.openings:
                wall.reveal(opening, 0.3, "stone", ROCKY[3])
                wall.surround(opening, ROCKY, 0.2, 0.08)
                mesh.block("stone", wall.at(reach, 6.2, -0.32), (0.7, 1.4, 0.04), srgb("2A2622"), 0.0, [wall.along, UP, wall.out])

        mesh.solid_box((x - reach, -deep * 0.5 - 2.4, -1.0), (x + reach, -deep * 0.5 + 0.1, tall))
        y = -deep * 0.5 - 1.15

        for level in (tall, tall + 1.0):  # a timber hoarding that juts out over the stone
            for start, end in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
                mesh.beam((x + start[0] * (reach + 0.35), y + start[1] * 1.6, level), (x + end[0] * (reach + 0.35), y + end[1] * 1.6, level), 0.18, 0.18, mesh.tone(TIMBER))

        for start, end, count in (((-1, -1), (1, -1), 15), ((1, -1), (1, 1), 9), ((1, 1), (-1, 1), 15), ((-1, 1), (-1, -1), 9)):
            for number in range(count if mesh.detail else 1):
                pieces = count if mesh.detail else 1
                a, b = np.array([x + start[0] * (reach + 0.35), y + start[1] * 1.6, tall + 0.5]), np.array([x + end[0] * (reach + 0.35), y + end[1] * 1.6, tall + 0.5])
                along = (b - a) / np.linalg.norm(b - a)
                wide_board = np.linalg.norm(b - a) / pieces
                mesh.block("wood", a + along * wide_board * (number + 0.5), (1.1, wide_board - 0.02, 0.06), mesh.tone(mesh.random.choice(BOARD)), 0.01, [UP, along, np.cross(UP, along)])

        for corner_x in (-1, 1):
            for corner_y in (-1, 1):
                mesh.beam((x + corner_x * (reach + 0.3), y + corner_y * 1.55, tall - 0.8), (x + corner_x * (reach + 0.3), y + corner_y * 1.55, tall + 2.3), 0.2, 0.2, mesh.tone(TIMBER), (0, 1, 0))

        mesh.place(x, y, tall + 2.3)
        roof(mesh, (reach + 0.35) * 2, 3.2, 2.9)
        mesh.place(0, 0, 0)
        top = np.array([x, -deep * 0.5 - 2.5, 5.2])
        cloth = np.array([[top + np.array([(u - 0.5) * 1.5, -0.08 - 0.06 * math.sin(v * 6 + u * 2) * v, -3.0 * v + (0.35 if v == 1.0 and abs(u - 0.5) < 0.1 else 0.0)]) for u in np.linspace(0, 1, 5)] for v in np.linspace(0, 1, 9)])
        mesh.sheet("cloth", cloth, np.array([dye[1] if column in (0, 4) or row in (0, 8) else dye[0] for row in range(9) for column in range(5)]), both=True)

    for bar in range(8):  # the grille, drawn up
        x = -2.2 + 4.4 * bar / 7
        mesh.beam((x, 0.0, 3.15), (x, 0.0, 4.6), 0.1, 0.1, IRON, (0, 1, 0), "iron", 0.02)

    return {"lamps": lamps}


def roof(mesh: Mesh, wide: float, deep: float, rise: float, over: float = 0.45) -> None:
    """Four shingled slopes to a point over the frame's origin."""
    drop = rise * over / (min(wide, deep) * 0.5)
    center = np.array([0.0, 0.0, -drop + 0.15])
    wide, deep, rise = wide + over * 2, deep + over * 2, rise + drop

    for index, out in enumerate(((0, -1, 0), (1, 0, 0), (0, 1, 0), (-1, 0, 0))):
        out = np.array(out, dtype=float)
        half, run = (wide * 0.5, deep * 0.5) if index % 2 == 0 else (deep * 0.5, wide * 0.5)
        slope = h.Slope(center + out * run, np.cross(UP, out), -out * run + UP * rise, math.hypot(run, rise), lambda share, half=half: -half * (1.0 - share), lambda share, half=half: half * (1.0 - share))
        slope.deck(mesh, np.mean(SHINGLE, axis=0) * (0.45 if mesh.detail else 0.95), TIMBER)
        slope.tiles(mesh, SHINGLE, 0.3, 0.32)

        if mesh.detail:
            h.ridge_tiles(mesh, center + out * run + np.cross(UP, out) * half, center + UP * rise, SHINGLE, 0.0, 0.12)


def lookout(mesh: Mesh, dye: tuple) -> None:
    """East post: a roof for the lookout and the flag of the crown."""
    for x in (1.6, 4.2):
        for y in (1.6, 4.2):
            mesh.beam((x, y, TOP), (x, y, TOP + 2.7), 0.2, 0.2, mesh.tone(TIMBER), (0, 1, 0))

    for start, end in (((1.6, 1.6), (4.2, 1.6)), ((4.2, 1.6), (4.2, 4.2)), ((4.2, 4.2), (1.6, 4.2)), ((1.6, 4.2), (1.6, 1.6))):
        mesh.beam((*start, TOP + 2.6), (*end, TOP + 2.6), 0.2, 0.2, mesh.tone(TIMBER))

    mesh.place(2.9, 2.9, TOP + 2.7)
    roof(mesh, 2.9, 2.9, 2.7)
    mesh.place(0, 0, 0)
    mesh.beam((2.9, 2.9, TOP + 5.2), (2.9, 2.9, TOP + 9.4), 0.13, 0.13, TIMBER, (0, 1, 0))
    pole = np.array([2.9, 2.9, TOP + 9.2])
    flag = np.array([[pole + np.array([3.2 * u, 0.3 * math.sin(u * 6.0) * u, -1.7 * v - 0.12 * u]) for u in np.linspace(0, 1, 11)] for v in np.linspace(0, 1, 5)])
    mesh.sheet("cloth", flag, np.array([dye[1] if row in (0, 4) else dye[0] for row in range(5) for _column in range(11)]), both=True)


def banner(mesh: Mesh, pole, wide: float, tall: float, dye: tuple, rags: float = 0.0) -> None:
    """A cloth that hangs from `pole`, along x. rags: how far its foot is torn."""
    pole = np.asarray(pole, dtype=float)
    rows, columns = 9, 9
    torn = [mesh.random.uniform(0.0, rags) for _column in range(columns)]
    grid = np.array([[pole + np.array([(u - 0.5) * wide, -0.1 * math.sin(v * 5.0 + u * 4.0) * v, -tall * v * (1.0 - torn[column] * v)]) for column, u in enumerate(np.linspace(0, 1, columns))] for v in np.linspace(0, 1, rows)])
    mesh.sheet("cloth", grid, np.array([dye[1] if column in (0, columns - 1) or row in (0, rows - 1) else dye[0] for row in range(rows) for column in range(columns)]), both=True)
    mesh.beam(pole - np.array([wide * 0.55, 0, 0]), pole + np.array([wide * 0.55, 0, 0]), 0.13, 0.13, mesh.tone(TIMBER))


def belfry(mesh: Mesh, dye: tuple) -> None:
    """North post, that rings in fog and snow: a tall open belfry with the storm bell, and over the door a gallery of
    planks hung out from the wall, as castles had them in time of war."""
    low, high, tall = 1.5, 4.3, 8.2
    middle = (low + high) * 0.5

    for x in (low, high):
        for y in (low, high):
            lean = np.array([(middle - x) * 0.18, (middle - y) * 0.18, 0.0])
            mesh.beam((x, y, TOP), np.array([x, y, TOP + tall]) + lean, 0.3, 0.3, mesh.tone(TIMBER), (0, 1, 0))

    for lift in (2.7, 5.0, tall):
        near, far = low + 0.25 * lift / tall, high - 0.25 * lift / tall

        for start, end in (((near, near), (far, near)), ((far, near), (far, far)), ((far, far), (near, far)), ((near, far), (near, near))):
            mesh.beam((*start, TOP + lift), (*end, TOP + lift), 0.22, 0.22, mesh.tone(TIMBER))

            if lift == 5.0 and mesh.detail:  # braces under the bell room
                mesh.beam((*start, TOP + 2.8), (*end, TOP + 5.0), 0.14, 0.14, mesh.tone(TIMBER))

    mesh.beam((low, middle, TOP + 7.6), (high, middle, TOP + 7.6), 0.3, 0.34, mesh.tone(TIMBER))
    mesh.lathe("iron", (middle, middle, TOP + 5.75), [(0.86, 0.0), (0.8, 0.12), (0.62, 0.5), (0.52, 1.0), (0.42, 1.35), (0.0, 1.5)], 16 if mesh.detail else 8, srgb("B08A4A"))
    mesh.lathe("iron", (middle, middle, TOP + 5.75), [(0.0, 1.3), (0.4, 1.2), (0.78, 0.04)], 16 if mesh.detail else 8, srgb("4C3A22"), False)
    mesh.lathe("iron", (middle, middle, TOP + 5.6), [(0.0, -0.05), (0.13, 0.06), (0.13, 0.2), (0.03, 0.34), (0.03, 1.2)], 8, IRON)
    mesh.tube("fabric", [(middle, middle, TOP + 5.6), (middle + 0.1, middle - 0.1, TOP + 3.0), (middle, middle, TOP + 1.3)], 0.025, srgb("C9B78E"), 5)
    mesh.place(middle, middle, TOP + tall)
    roof(mesh, high - low, high - low, 4.6, 0.6)
    mesh.place(0, 0, 0)
    mesh.beam((middle, middle, TOP + tall + 4.4), (middle, middle, TOP + tall + 6.4), 0.09, 0.09, IRON, (0, 1, 0), "iron")
    mesh.block("cloth", (middle + 0.75, middle, TOP + tall + 5.9), (1.4, 0.04, 0.7), dye[0], 0.01)
    # the gallery: four beams through the wall, a box of planks with slits and its own roof
    foot, head, out = 11.7, 15.0, -KEEP - 1.7

    for x in (-3.2, -1.1, 1.1, 3.2):
        mesh.beam((x, -KEEP + 0.2, foot - 0.12), (x, out - 0.35, foot - 0.12), 0.28, 0.28, mesh.tone(TIMBER))
        mesh.beam((x, -KEEP + 0.05, foot - 2.0), (x, out + 0.25, foot - 0.2), 0.2, 0.2, mesh.tone(TIMBER))

    for number in range(22 if mesh.detail else 1):
        wide = 7.4 / (22 if mesh.detail else 1)
        x = -3.7 + wide * (number + 0.5)
        is_slit = mesh.detail and number in (3, 8, 13, 18)

        for low_z, high_z in ((foot, foot + 1.35), (foot + 2.3, head)) if is_slit else ((foot, head),):
            mesh.block("wood", (x, out, (low_z + high_z) * 0.5), (high_z - low_z, wide - 0.012, 0.09), mesh.tone(mesh.random.choice(BOARD)), 0.012, [UP, (1, 0, 0), (0, 1, 0)])

    for side in (-1.0, 1.0):
        mesh.block("wood", (side * 3.7, (out - KEEP) * 0.5, (foot + head) * 0.5), (head - foot, 1.7, 0.09), mesh.tone(BOARD[1]), 0.012, [UP, (0, 1, 0), (-1, 0, 0)])

    mesh.block("wood", (0.0, (out - KEEP) * 0.5, foot), (7.5, 1.8, 0.1), mesh.tone(BOARD[3]), 0.02)
    slope = h.Slope(np.array([0.0, out - 0.4, head - 0.15]), np.array([1.0, 0.0, 0.0]), np.array([0.0, 2.2, 1.6]), 2.72, lambda share: -4.1, lambda share: 4.1)
    slope.deck(mesh, np.mean(SHINGLE, axis=0) * (0.45 if mesh.detail else 0.95), TIMBER)
    slope.tiles(mesh, SHINGLE, 0.3, 0.32)

    for x in (-2.15, 2.15):
        banner(mesh, (x, out - 0.12, foot + 0.6), 1.3, 3.6, dye)


def spoiled(mesh: Mesh, dye: tuple) -> None:
    """Middle post, that the bandits hold: the lookout's roof burnt to its posts, a mast with a crow's nest lashed to them,
    stakes pointing out between the merlons and rags in black down the front."""
    for number, (x, y) in enumerate(((1.6, 1.6), (4.2, 1.6), (4.2, 4.2), (1.6, 4.2))):
        mesh.beam((x, y, TOP), (x + 0.25 * (number - 1.5), y - 0.2, TOP + (1.2, 2.7, 1.7, 2.3)[number]), 0.2, 0.2, srgb("2E2622"), (0, 1, 0))

    mesh.beam((4.1, 1.5, TOP + 2.6), (3.4, 4.1, TOP + 1.7), 0.18, 0.18, srgb("352B25"))
    mesh.beam((1.7, 1.7, TOP + 0.4), (4.4, 3.9, TOP + 1.5), 0.18, 0.18, srgb("2E2622"))
    foot, head = np.array([2.9, 2.9, TOP]), np.array([3.5, 2.6, TOP + 11.0])
    mesh.beam(foot, head, 0.26, 0.26, mesh.tone(TIMBER), (0, 1, 0))
    nest = foot + (head - foot) * 0.66
    mesh.lathe("wood", nest, [(0.7, 0.0), (1.0, 0.1), (1.15, 1.0), (1.05, 1.0), (0.9, 0.14), (0.0, 0.12)], 12 if mesh.detail else 6, BOARD[1])

    for side in range(8):  # what holds the nest, and the ropes of the mast
        turn = math.tau * side / 8
        mesh.beam(nest + np.array([math.cos(turn) * 0.95, math.sin(turn) * 0.95, 0.05]), nest - UP * 1.2, 0.09, 0.09, mesh.tone(TIMBER), (0, 1, 0))

    for x, y in ((-4.3, 4.3), (4.4, -4.3), (4.4, 4.4)):
        mesh.tube("straw", [nest - UP * 0.2, (nest + np.array([x, y, TOP + 0.9])) * 0.5 - UP * 0.35, (x, y, TOP + 0.9)], 0.03, srgb("A08B62"), 5)

    flag = np.array([[head + np.array([3.6 * u, 0.35 * math.sin(u * 6.0) * u, -2.1 * v * (1.0 - 0.5 * u) - 0.3 * u]) for u in np.linspace(0, 1, 11)] for v in np.linspace(0, 1, 5)])
    mesh.sheet("cloth", flag, np.array([dye[1] if row in (0, 4) else dye[0] for row in range(5) for _column in range(11)]), both=True)

    for side, (x, y) in enumerate(((0.0, -1.0), (1.0, 0.0), (0.0, 1.0))):  # stakes; the stair comes in on the left
        for number in range(7):
            along = -3.9 + number * 1.3
            start = np.array([x * (KEEP - 0.6) + abs(y) * along, y * (KEEP - 0.6) + abs(x) * along, TOP + 0.35])
            tip = start + np.array([x, y, 0.0]) * mesh.random.uniform(1.7, 2.3) + UP * mesh.random.uniform(0.9, 1.5)
            mesh.beam(start, start + (tip - start) * 0.82, 0.15, 0.15, mesh.tone(PALE_TIMBER))
            mesh.tube("wood", [start + (tip - start) * 0.8, tip], 0.05, PALE_TIMBER, 5)

    for x, tall in ((-2.6, 7.5), (0.0, 10.0), (2.6, 6.5)):
        banner(mesh, (x, -KEEP - 0.42, TOP - 0.9), 1.5, tall, dye, 0.35)


def keep(mesh: Mesh, dye: tuple = CROWN, crown=None) -> dict:
    """The beacon tower. crown: what stands on it, and makes the tower of each post its own. The stair starts at the front right corner and climbs the right, the back and the left side."""
    slits = [{"at": KEEP + shift, "z": z, "w": 0.6, "h": 1.0, "arch": 0.3, "steps": 5} for shift, z in ((-2.0, 6.0), (2.0, 6.0), (0.0, 10.6), (0.0, 14.0))]
    door = {"at": KEEP, "z": 0.0, "w": 1.7, "h": 2.1, "arch": 0.85, "kind": "door"}
    walls = four_walls(mesh, (-KEEP, -KEEP), (KEEP, KEEP), 0.0, [TOP] * 4, [[door, *slits], [slits[2]], [slits[3]], []], -1.0)

    for wall in walls:
        wall.stones(ROCKY, 0.55, (0.6, 1.3), 0.07)

        for opening in wall.openings:
            wall.surround(opening, ROCKY, 0.3, 0.12)

            if opening.get("kind") == "door":
                wall.reveal(opening, 0.35, "stone", ROCKY[3])
                wall.door(opening, SHUTTER["blue"])
            else:
                wall.reveal(opening, 0.3, "stone", ROCKY[3])
                wall.window(opening, 0.3, panes=(1, 3))

        for x in (0.45, wall.length - 0.45):  # clasping buttresses that lean in as they climb
            for low, high, out in ((-0.6, 5.0, 0.42), (5.0, 11.0, 0.28), (11.0, TOP - 0.6, 0.16)):
                mesh.block("stone", wall.at(x, (low + high) * 0.5, out * 0.5 - 0.1), (1.1, out + 0.3, high - low), mesh.tone(ROCKY[2], 0.05), 0.12, [wall.along, -wall.out, UP])

        for z in (4.6, 9.4, TOP - 0.45):
            mesh.block("stone", wall.at(KEEP, z, 0.05), (KEEP * 2 + 0.3, 0.3, 0.3), mesh.tone(ROCKY[2], 0.05), 0.06, [wall.along, -wall.out, UP])

    mesh.solid_box((-KEEP, -KEEP, -1.0), (KEEP, KEEP, TOP))
    mesh.block("paving", (0, 0, TOP - 0.05), (KEEP * 2, KEEP * 2, 0.14), ROCKY[3], 0.03)
    mesh.ground("Stone", [(-KEEP, -KEEP, TOP + 0.03), (KEEP, -KEEP, TOP + 0.03), (KEEP, KEEP, TOP + 0.03), (-KEEP, KEEP, TOP + 0.03)], [(0, 1, 2), (0, 2, 3)])
    edge = KEEP - 0.25
    openings = STAIR + 0.6

    for start, end in (((-edge, -edge), (edge, -edge)), ((edge, -edge), (edge, edge)), ((edge, edge), (-edge, edge)), ((-edge, edge), (-edge, -edge + openings))):
        merlons(mesh, start, end, TOP)
        mesh.solid([(x, y, z) for x, y in ((start[0] - 0.25, start[1] - 0.25), (start[0] + 0.25, start[1] + 0.25), (end[0] - 0.25, end[1] - 0.25), (end[0] + 0.25, end[1] + 0.25)) for z in (TOP, TOP + 1.4)])

    out = KEEP + STAIR * 0.5 + 0.1  # middle of the stair
    corners = [(out, -KEEP, 0.0), (out, out, TOP / 3), (-out, out, TOP * 2 / 3), (-out, -KEEP + openings * 0.5 + 0.2, TOP)]

    for lift, (start, end) in enumerate(zip(corners, corners[1:])):
        a, b = np.array(start), np.array(end)
        flat = (b - a) * np.array([1, 1, 0])
        long = np.linalg.norm(flat)
        along = flat / long
        side = np.cross(UP, along) * -1.0  # away from the tower
        a = a + along * (STAIR * 0.5 if lift else 0.0)
        b = b - along * (STAIR * 0.5 if lift < 2 else 0.0)
        count = round((b[2] - a[2]) / 0.2)

        for step in range(count):
            share = (step + 0.5) / count
            spot = a + (b - a) * share
            spot[2] = a[2] + (b[2] - a[2]) * (step + 1) / count - 0.14
            mesh.block("paving", spot, (np.linalg.norm((b - a)[:2]) / count + 0.04, STAIR, 0.28), mesh.tone(mesh.random.choice(ROCKY), 0.06), 0.03, [along, np.cross(UP, along), UP])

        for number in range(6):  # arches of its own to stand on: a pier under every stretch
            share = (number + 0.5) / 6
            spot = a + (b - a) * share
            low = -0.6 if lift == 0 else spot[2] - 2.4
            mesh.block("stone", (spot[0], spot[1], (low + spot[2] - 0.3) * 0.5), (0.8, STAIR - 0.15, spot[2] - 0.3 - low), mesh.tone(ROCKY[1], 0.06), 0.09, [along, np.cross(UP, along), UP])

        if lift < 2:
            mesh.block("paving", b + along * STAIR * 0.5 - UP * 0.16, (STAIR + 0.1, STAIR + 0.1, 0.34), ROCKY[2], 0.05)
            mesh.block("stone", b + along * STAIR * 0.5 - UP * 1.4, (STAIR - 0.4, STAIR - 0.4, 2.2), mesh.tone(ROCKY[1]), 0.12)

        edge_a, edge_b = a + side * (STAIR * 0.5 - 0.1), b + side * (STAIR * 0.5 - 0.1)
        rail(mesh, edge_a, edge_b)
        corners_of = [a - side * STAIR * 0.5 - along * 0.25, a + side * STAIR * 0.5 - along * 0.25, b + side * STAIR * 0.5, b - side * STAIR * 0.5]
        ramp = [point + UP * (0.04 if index > 1 else -0.08) for index, point in enumerate(corners_of)]
        order = [(0, 1, 2), (0, 2, 3)]
        up = np.cross(ramp[1] - ramp[0], ramp[2] - ramp[0])[2]
        mesh.ground("Stone", ramp, order if up > 0 else [corner[::-1] for corner in order])
        mesh.solid([point - UP * depth for point in corners_of for depth in (0.15, 0.6)])

        if lift < 2:
            middle = b + along * STAIR * 0.5
            half = STAIR * 0.5 + 0.05
            mesh.ground("Stone", [middle + np.array([x * half, y * half, 0.03]) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [(0, 1, 2), (0, 2, 3)])
            rail(mesh, middle + side * half - along * half, middle + side * half + along * half)
            rail(mesh, middle + side * half + along * half, middle - side * half + along * half)

    landing = np.array([-out, -KEEP + openings * 0.5 - 0.5, TOP])
    mesh.block("paving", landing - UP * 0.16, (STAIR + 0.1, openings + 0.2, 0.34), ROCKY[2], 0.05)
    mesh.block("stone", landing - UP * 1.3 + np.array([0.2, 0, 0]), (STAIR - 0.5, 1.6, 2.0), mesh.tone(ROCKY[1]), 0.12)
    mesh.ground("Stone", [landing + np.array([x, y, 0.03]) for x, y in ((-0.95, -1.3), (1.1, -1.3), (1.1, 1.3), (-0.95, 1.3))], [(0, 1, 2), (0, 2, 3)])
    rail(mesh, landing + np.array([-0.85, 1.2, 0]), landing + np.array([-0.85, -1.2, 0]))
    rail(mesh, landing + np.array([-0.85, -1.2, 0]), landing + np.array([0.9, -1.2, 0]))
    # the fire basket on its drum, and the lookout's roof at the back corner
    works.drum(mesh, 0, 0, 1.25, TOP, TOP + 1.0, 10, ROCKY, 0.34)
    mesh.lathe("paving", (0, 0, TOP + 1.0), [(1.45, 0.0), (1.45, 0.16), (0.0, 0.18)], 14, ROCKY[2], False)
    mesh.solid([on(1.3, 45.0 * side, TOP + lift) for side in range(8) for lift in (0.0, 1.6)])

    for side in range(12):
        spot = [on(reach, 30.0 * side, TOP + lift) for reach, lift in ((0.55, 1.18), (0.95, 1.6), (1.12, 2.3), (1.3, 2.55))]
        mesh.tube("iron", spot, 0.035, IRON, 4)

    for reach, lift in ((0.95, 1.6), (1.12, 2.3)):
        mesh.tube("iron", [on(reach, turn, TOP + lift) for turn in range(0, 361, 20)], 0.035, IRON, 4)

    for number in range(14 if mesh.detail else 6):
        turn = 360.0 * number / 14
        mesh.beam(on(0.75, turn, TOP + 1.3 + 0.03 * number), on(0.35, turn + 160.0, TOP + 1.65 + 0.03 * number), 0.17, 0.17, mesh.tone(srgb("5C4433")), bevel=0.04)

    (crown or lookout)(mesh, dye)

    return {"lamps": [h.bracket_lamp(mesh, walls[0], KEEP - 1.9, 3.0), h.bracket_lamp(mesh, walls[0], KEEP + 1.9, 3.0), (2.9, 2.9, TOP + 2.0)] if mesh.detail else [], "beacon": [(0.0, 0.0, TOP + 1.9)]}


def barracks(mesh: Mesh) -> dict:
    """A long house of plank and post on a stone foot, with a porch along the front."""
    wide, deep, stone, tall = 14.0, 6.4, 1.1, 3.4
    half = wide * 0.5
    door = {"at": half, "z": 0.0, "w": 1.5, "h": 2.3, "kind": "door"}
    front = [door, *windows(wide, (0.12, 0.27, 0.73, 0.88), 1.35, 1.0, 1.05)]
    side = windows(deep, (0.3, 0.7), 1.35, 0.9, 1.05)
    walls = four_walls(mesh, (-half, 0.0), (half, deep), 0.0, [tall] * 4, [front, side, windows(wide, (0.2, 0.5, 0.8), 1.35, 0.9, 1.05), side], -0.6)

    for wall in walls:
        wall.plane("plaster", srgb("D8CBB0"))
        fill_holes(wall, SHUTTER["blue"])
        posts = [0.12, *np.linspace(0.0, wall.length, max(3, round(wall.length / 2.3)) + 1)[1:-1], wall.length - 0.12]
        wall.frame(posts, [stone + 0.1, tall - 0.12], [(posts[0], stone + 0.2, posts[1], tall - 0.3), (posts[-1], stone + 0.2, posts[-2], tall - 0.3)], 0.22)

        for opening in wall.openings:
            if opening.get("kind") == "door":
                wall.door(opening, SHUTTER["blue"])

    for x0, x1 in ((-half, -0.8), (0.8, half)):
        base = Wall(mesh, (x0, -0.1, 0.0), (1, 0, 0), x1 - x0, stone, [], -0.6)
        base.stones(ROCKY, 0.36, (0.45, 0.9), 0.05)
        mesh.block("stone", ((x0 + x1) * 0.5, -0.02, stone), (x1 - x0, 0.3, 0.12), ROCKY[2], 0.03)

    for x, way in ((half + 0.1, 1), (-half - 0.1, -1)):
        base = Wall(mesh, (x, 0.0 if way > 0 else deep, 0.0), (0, way, 0), deep, stone, [], -0.6)
        base.stones(ROCKY, 0.36, (0.45, 0.9), 0.05)

    h.gable_roof(mesh, (0.0, deep * 0.5), (1, 0), wide, deep, tall, 3.3, SHINGLE, 0.6, 0.5, 0.12, 1.0)
    porch = h.Slope((0.0, -2.35, tall - 0.75), (1, 0, 0), (0.0, 2.4, 0.95), 2.58, lambda share: -5.2, lambda share: 5.2)
    porch.deck(mesh, np.mean(SHINGLE, axis=0) * (0.45 if mesh.detail else 0.95), TIMBER)
    porch.tiles(mesh, SHINGLE, 0.3, 0.32)

    for x in (-5.0, -2.5, 2.5, 5.0):
        mesh.beam((x, -2.1, -0.2), (x, -2.1, tall - 0.75), 0.18, 0.18, mesh.tone(TIMBER), (0, 1, 0))
        mesh.solid_box((x - 0.12, -2.22, 0.0), (x + 0.12, -1.98, tall - 0.8))

    boards(mesh, (-5.2, -2.3), (5.2, 0.0), 0.12)

    for x in (-3.7, 3.7):  # benches under the windows
        mesh.block("wood", (x, -0.45, 0.62), (2.0, 0.42, 0.07), mesh.tone(PALE_TIMBER), 0.02)

        for end in (-0.8, 0.8):
            mesh.block("wood", (x + end, -0.45, 0.38), (0.1, 0.38, 0.46), mesh.tone(TIMBER), 0.02)

    mesh.solid_box((-half, 0.0, -0.6), (half, deep, tall))
    mesh.solid([(x, y, z) for x in (-half - 0.4, half + 0.4) for y, z in ((-0.5, tall - 0.3), (deep + 0.5, tall - 0.3), (deep * 0.5, tall + 3.3))])
    smoke = h.chimney(mesh, 4.4, deep - 1.3, tall - 0.5, tall + 4.2, (0.95, 0.8), 0.0, ROCKY)

    return {"lamps": [h.bracket_lamp(mesh, walls[0], half + 1.4, 2.55)], "smoke": [smoke]}


def stable(mesh: Mesh) -> dict:
    """Four stalls open to the yard: planked back and sides, hay above, a trough at the door."""
    wide, deep, tall = 12.0, 5.2, 3.0
    half = wide * 0.5

    for start, end in (((half, deep), (-half, deep)), ((-half, deep), (-half, 0.4)), ((half, 0.4), (half, deep))):
        a, b = np.array([*start, 0.0]), np.array([*end, 0.0])
        along = (b - a) / np.linalg.norm(b - a)
        count = round(np.linalg.norm(b - a) / 0.32) if mesh.detail else 1
        size = np.linalg.norm(b - a) / count

        for number in range(count):
            mesh.block("wood", a + along * size * (number + 0.5) + UP * (tall * 0.5 - 0.1), (tall + 0.2, size - 0.015, 0.07), mesh.tone(mesh.random.choice(BOARD)), 0.012, [UP, along, np.cross(UP, along)])

        mesh.solid([point + UP * z + np.cross(UP, along) * d for point in (a, b) for z in (0.0, tall) for d in (-0.08, 0.08)])

    for x in np.linspace(-half, half, 5):
        mesh.beam((x, 0.3, -0.3), (x, 0.3, tall), 0.24, 0.24, mesh.tone(TIMBER), (0, 1, 0))
        mesh.solid_box((x - 0.14, 0.16, 0.0), (x + 0.14, 0.44, tall))

        if abs(x) < half - 0.1:
            for board in range(4):
                mesh.beam((x, 0.4, 0.4 + board * 0.3), (x, deep - 0.1, 0.4 + board * 0.3), 0.06, 0.24, mesh.tone(mesh.random.choice(BOARD)))

            mesh.solid_box((x - 0.06, 0.4, 0.0), (x + 0.06, deep, 1.5))

    mesh.beam((-half - 0.3, 0.3, tall), (half + 0.3, 0.3, tall), 0.26, 0.26, mesh.tone(TIMBER))
    h.gable_roof(mesh, (0.0, deep * 0.5), (1, 0), wide, deep, tall, 2.6, SHINGLE, 0.7, 0.5, 0.15)
    mesh.solid([(x, y, z) for x in (-half - 0.4, half + 0.4) for y, z in ((-0.6, tall - 0.3), (deep + 0.6, tall - 0.3), (deep * 0.5, tall + 2.6))])

    for x in (-4.5, -1.5, 1.5, 4.5):  # litter on the floor, a manger at the back
        mesh.leaves((x, 2.8, 0.06), (1.2, 1.9, 0.08), 150, [srgb("D9B968"), srgb("C7A553"), srgb("E6CC86")], 0.24, 0.0, "straw")
        mesh.block("wood", (x, deep - 0.45, 0.95), (2.2, 0.5, 0.4), mesh.tone(PALE_TIMBER * 0.8), 0.03)
        mesh.leaves((x, deep - 0.45, 1.2), (0.95, 0.24, 0.14), 90, [srgb("D9B968"), srgb("C7A553")], 0.24, 0.4, "straw")

    for z, reach in ((0.35, 0.85), (0.85, 0.8), (1.25, 0.55)):  # hay ready by the corner
        mesh.leaves((half + 1.5, 1.6, z), (reach, reach, 0.4), 190, [srgb("D9B968"), srgb("C7A553"), srgb("E6CC86")], 0.3, 0.3, "straw")

    mesh.solid([(half + 1.5 + 0.8 * x, 1.6 + 0.8 * y, z) for x in (-1, 1) for y in (-1, 1) for z in (0.0, 1.3)])
    mesh.block("stone", (-half - 1.3, 0.6, 0.35), (1.0, 2.6, 0.7), mesh.tone(ROCKY[2]), 0.07)
    mesh.block("glass", (-half - 1.3, 0.6, 0.67), (0.7, 2.3, 0.1), np.ones(3), 0.0)
    mesh.solid_box((-half - 1.8, -0.7, 0.0), (-half - 0.8, 1.9, 0.72))

    return {"lamps": [h.lantern(mesh, (0.0, 0.05, tall - 0.2))]}


def mess(mesh: Mesh) -> dict:
    """The table under the canvas, the kettle on its chain beside it."""
    poles = [(-3.0, -1.7, 2.2), (3.0, -1.7, 2.2), (-3.0, 1.9, 2.9), (3.0, 1.9, 2.9)]

    for x, y, z in poles:
        mesh.beam((x, y, -0.3), (x, y, z), 0.12, 0.12, mesh.tone(TIMBER), (0, 1, 0))
        mesh.solid_box((x - 0.1, y - 0.1, 0.0), (x + 0.1, y + 0.1, z))

    sail = np.array([[(-3.3 + 6.6 * u, -2.0 + 4.2 * v, 2.2 + 0.75 * v - 0.32 * math.sin(math.pi * u) * math.sin(math.pi * v)) for u in np.linspace(0, 1, 13)] for v in np.linspace(0, 1, 9)])
    mesh.sheet("cloth", sail, CANVAS, both=True)

    for board in range(4):
        mesh.block("wood", (0.0, -0.36 + board * 0.24, 0.82), (4.4, 0.22, 0.06), mesh.tone(PALE_TIMBER), 0.015)

    for x in (-1.7, 1.7):
        mesh.block("wood", (x, 0.0, 0.42), (0.12, 0.8, 0.74), mesh.tone(TIMBER), 0.02)

    for y in (-0.95, 0.95):
        mesh.block("wood", (0.0, y, 0.48), (4.2, 0.34, 0.06), mesh.tone(PALE_TIMBER), 0.015)

        for x in (-1.6, 1.6):
            mesh.block("wood", (x, y, 0.24), (0.1, 0.3, 0.44), mesh.tone(TIMBER), 0.02)

        mesh.solid_box((-2.1, y - 0.17, 0.0), (2.1, y + 0.17, 0.5))

    mesh.solid_box((-2.2, -0.45, 0.0), (2.2, 0.45, 0.85))

    for _ in range(9 if mesh.detail else 0):
        spot = np.array([mesh.random.uniform(-1.9, 1.9), mesh.random.uniform(-0.3, 0.3), 0.85])
        kind = mesh.random.randrange(3)

        if kind == 0:
            mesh.lathe("ware", spot, [(0.05, 0.0), (0.06, 0.12), (0.05, 0.13)], 8, srgb("7A8CA3"))
        elif kind == 1:
            mesh.lathe("ware", spot, [(0.07, 0.0), (0.14, 0.03), (0.15, 0.05), (0.0, 0.04)], 10, srgb("B4794E"))
        else:
            mesh.lathe("plaster", spot, [(0.0, 0.0), (0.12, 0.02), (0.13, 0.07), (0.08, 0.12), (0.0, 0.13)], 9, srgb("C98F4E"))

    fire = np.array([4.9, 0.0, 0.0])

    for number in range(9):
        spot = fire + on(0.62, 40.0 * number, 0.1)
        mesh.block("stone", spot, (0.34, 0.28, 0.26), mesh.tone(mesh.random.choice(ROCKY)), 0.07, frame(40.0 * number))

    for number in range(5):
        mesh.beam(fire + on(0.42, 72.0 * number, 0.1), fire + on(0.1, 72.0 * number + 150, 0.28), 0.12, 0.12, mesh.tone(srgb("5C4433")), bevel=0.03)

    for lump in range(10):
        mesh.block("ember", fire + on(mesh.random.uniform(0.0, 0.3), lump * 36, 0.12), (0.14, 0.12, 0.1), srgb("FF8A2A"), 0.03)

    for number in range(3):
        mesh.beam(fire + on(0.95, 120.0 * number + 30, -0.1), fire + UP * 2.0, 0.08, 0.08, mesh.tone(TIMBER), (0, 1, 0))

    mesh.tube("iron", [fire + UP * 1.95, fire + UP * 1.12], 0.018, IRON, 4)
    mesh.lathe("iron", fire, [(0.0, 0.62), (0.24, 0.66), (0.33, 0.85), (0.3, 1.05), (0.34, 1.1), (0.28, 1.08), (0.0, 1.0)], 14, IRON * 1.2)
    mesh.solid([fire + on(0.75, 60.0 * side, z) for side in range(6) for z in (0.0, 1.1)])

    return {"fires": [fire + UP * 0.5], "smoke": [fire + UP * 1.4]}


def butts(mesh: Mesh) -> dict:
    """The practice yard: two straw targets with arrows in them, a post to hit with a sword, and the rack of arms."""
    for index, x in enumerate((-3.4, -1.2)):
        middle = np.array([x, 0.0, 1.15])
        mesh.place(x, 0.0, 1.15)

        for ring, (reach, tone) in enumerate(((0.72, "E8DCC0"), (0.52, "2F4E78"), (0.33, "E8DCC0"), (0.15, "B4442F"))):
            disc = [np.array([reach * math.cos(turn), -0.14 - ring * 0.006, reach * math.sin(turn)]) for turn in np.linspace(0, math.tau, 21)[:-1]]
            mesh.polygon("fabric", disc, srgb(tone))

        tube = [(0.74 * math.cos(turn), 0.0, 0.74 * math.sin(turn)) for turn in np.linspace(0, math.tau, 17)]
        mesh.tube("straw", tube, 0.14, srgb("C7A553"), 7)
        back = [np.array([0.72 * math.cos(turn), 0.1, 0.72 * math.sin(turn)]) for turn in np.linspace(math.tau, 0, 21)[:-1]]
        mesh.polygon("straw", back, srgb("B08F48"))
        mesh.place(0, 0, 0)

        for foot in ((x - 0.6, 0.15), (x + 0.6, 0.15), (x, 1.0)):
            mesh.beam((*foot, -0.2), middle + UP * 0.75 + np.array([0, 0.1, 0]), 0.09, 0.09, mesh.tone(TIMBER), (0, 1, 0))

        for arrow in range(4 + index):
            spot = middle + np.array([mesh.random.gauss(0, 0.2), -0.15, mesh.random.gauss(0, 0.2)])
            tail = spot + np.array([mesh.random.uniform(-0.08, 0.08), -0.62, mesh.random.uniform(0.0, 0.1)])
            mesh.tube("wood", [spot, tail], 0.01, PALE_TIMBER, 4)
            mesh.block("fabric", tail, (0.05, 0.14, 0.05), srgb("E8E0D0"), 0.01)

        mesh.solid_box((x - 0.75, -0.2, 0.0), (x + 0.75, 0.4, 1.95))

    mesh.lathe("wood", (1.4, 0.0, 0.0), [(0.15, -0.3), (0.15, 1.85), (0.0, 1.88)], 9, TIMBER)
    mesh.beam((0.75, 0.0, 1.35), (2.05, 0.0, 1.35), 0.11, 0.11, mesh.tone(TIMBER), (0, 1, 0))
    mesh.lathe("straw", (1.4, 0.0, 0.0), [(0.24, 0.85), (0.3, 1.0), (0.29, 1.35), (0.2, 1.5)], 11, srgb("C7A553"))
    mesh.lathe("straw", (1.4, 0.0, 0.0), [(0.1, 1.6), (0.18, 1.7), (0.17, 1.95), (0.0, 2.05)], 11, srgb("D2B262"))
    mesh.solid([(1.4 + 0.25 * x, 0.25 * y, z) for x in (-1, 1) for y in (-1, 1) for z in (0.0, 2.0)])

    for x in (3.1, 5.3):
        mesh.beam((x, 0.0, -0.2), (x, 0.0, 1.5), 0.12, 0.12, mesh.tone(TIMBER), (0, 1, 0))

    for z in (0.35, 1.3):
        mesh.beam((3.0, 0.0, z), (5.4, 0.0, z), 0.1, 0.1, mesh.tone(TIMBER))

    for number in range(6):
        x = 3.35 + number * 0.33
        mesh.beam((x, -0.25, 0.0), (x + 0.04, -0.06, 2.3), 0.04, 0.04, mesh.tone(PALE_TIMBER), (0, 1, 0), bevel=0.01)
        mesh.lathe("steel", (x + 0.04, -0.05, 2.28), [(0.03, 0.0), (0.055, 0.06), (0.0, 0.34)], 4, srgb("B9BEC6"), False)

    mesh.solid_box((3.0, -0.3, 0.0), (5.4, 0.1, 1.6))

    return {}


PIECES = {
    "post_wall": post_wall,
    "post_wall_open": lambda mesh: post_wall(mesh, False, 1.9),
    "post_wall_broken": lambda mesh: post_wall(mesh, True),
    "post_stair": post_stair,
    "post_tower": post_tower,
    "post_gate": post_gate,
    "post_gate_taken": lambda mesh: post_gate(mesh, OUTLAW),
    "keep": keep,
    "keep_north": lambda mesh: keep(mesh, CROWN, belfry),
    "keep_taken": lambda mesh: keep(mesh, OUTLAW, spoiled),
    "barracks": barracks,
    "stable": stable,
    "forge": lambda mesh: smithy(mesh, SHINGLE),
    "mess": mess,
    "butts": butts,
}
