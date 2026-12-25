"""What Eastwater is known by: the Water House, a domed cistern with four wind towers that keep it cold, as the ones that
stand in the desert towns of the east; and the well house of the square, eight lobes of stone under a small cone.

Local axes as in eastwater_homes.py. Numbers are Claude's, the owner chose none."""

import math

import numpy as np

import haven_house as h
from eastwater_homes import CHALK, CREAM, GREY, LIME, ROCK, cap, jar, pots, room, way
from haven_house import IRON, TIMBER, UP, srgb
from haven_mesh import Mesh, unit

HEART = np.array([0.0, 9.6, 0.0])
DRUM, SHOULDER, DOME = 6.2, 6.8, 7.6  # radius of the hall, where the dome starts and how high it is
GLAZE = [srgb(tone) for tone in ("2E86A8", "57B0C4", "F2E6C4", "1F6A8E")]


def water_house(mesh: Mesh) -> dict:
    """16 x 18, 26 high."""
    sides = 16

    for number in range(sides):
        turns = [math.tau * (number + side) / sides - math.pi / 2 - math.pi / sides for side in (0.0, 1.0)]
        first, second = (HEART + way(turn) * DRUM / math.cos(math.pi / sides) for turn in turns)
        length = float(np.linalg.norm(second - first))
        holes = [] if number in (0, 1, 15) else [{"at": length * 0.5, "z": 1.0, "w": 1.3, "h": 2.4, "arch": 0.65, "steps": 8}]
        face = h.Wall(mesh, first, second - first, length, SHOULDER, holes, -0.6)
        face.plane("plaster", LIME, 0.0, 1.2)

        for hole in face.openings:  # blind arches, tiled like water
            face.reveal(hole, 0.3, "plaster", LIME * 0.9, 0.0)
            ring = [face.at(u, z, -0.3) for u, z in face.outline(hole)]
            mesh.polygon("ware", ring[::-1], GLAZE[0])
            face.surround(hole, ROCK, 0.2, 0.06)

            if mesh.detail:
                for row in range(6):
                    for column in range(4):
                        spot = face.at(hole["at"] - 0.49 + column * 0.325, 1.2 + row * 0.38, -0.28)
                        mesh.block("ware", spot, (0.27, 0.04, 0.32), GLAZE[(row + column) % 4], 0.015, [face.along, -face.out, UP])

        if mesh.detail:
            mesh.block("stone", face.at(length * 0.5, 0.05, 0.05), (length + 0.1, 0.3, 1.1), mesh.tone(ROCK[number % 4], 0.05), 0.05, [face.along, -face.out, UP])

        mesh.block("stone", face.at(length * 0.5, SHOULDER, 0.08), (length + 0.25, 0.6, 0.36), mesh.tone(ROCK[2], 0.05), 0.06, [face.along, -face.out, UP])

    dome(mesh)

    for x in (-1.0, 1.0):
        for y in (-1.0, 1.0):
            wind_tower(mesh, HEART + np.array([x * 6.0, y * 6.0, 0.0]), 23.5 if y > 0 else 18.5)

    porch(mesh)
    jar(mesh, 4.9, 0.6, 1.3)
    jar(mesh, 5.9, 1.1, 0.95, 1)
    jar(mesh, -5.2, 0.7, 1.15, 2)
    pots(mesh, [(-3.3, -0.2, 0.0), (3.3, -0.2, 0.0)])

    return {}


def dome(mesh: Mesh) -> None:
    """Rings of grey stone that step inward, a belt of blue tiles, and an eye of white at the top."""
    count = 19 if mesh.detail else 5
    profile = lambda share: DRUM * math.cos(share * math.pi * 0.47) ** 0.92 + 0.15  # noqa: E731
    height = lambda share: SHOULDER + DOME * math.sin(share * math.pi * 0.5)  # noqa: E731

    if not mesh.detail:
        mesh.lathe("stone", HEART, [(profile(share), height(share)) for share in np.linspace(0, 0.93, 6)], 16, GREY[0])
    else:
        mesh.lathe("stone", HEART, [(profile(share) - 0.06, height(share)) for share in np.linspace(0, 0.96, 18)], 32, GREY[3] * 0.55)

        for ring in range(count):
            low, high = 0.95 * ring / count, 0.95 * (ring + 1) / count
            parts = max(12, round(math.tau * profile(low) / 0.62))
            is_blue = ring in (4, 5, 11)

            for part in range(parts):
                first, second = (math.tau * (part + side + 0.5 * (ring % 2)) / parts for side in (0.02, 0.98))
                corners = [HEART + way(first) * profile(low) + UP * height(low), HEART + way(second) * profile(low) + UP * height(low), HEART + way(second) * profile(high) + UP * height(high), HEART + way(first) * profile(high) + UP * height(high)]
                slant = unit(way((first + second) * 0.5) * math.cos(low * 1.4) + UP * math.sin(low * 1.4 + 0.1))
                mesh.stud("ware" if is_blue else "stone", corners, slant, 0.06, 0.03, mesh.tone(GLAZE[(part + ring) % 4] if is_blue else mesh.random.choice(GREY), 0.1))

    top = height(0.94)
    mesh.lathe("plaster", HEART, [(1.05, top - 0.25), (1.0, top + 0.5), (1.2, top + 0.6), (1.15, top + 0.8), (0.5, top + 1.3), (0.2, top + 1.5), (0.36, top + 1.75), (0.2, top + 2.0), (0.0, top + 2.6)], 14 if mesh.detail else 7, CHALK)


def wind_tower(mesh: Mesh, foot, tall: float) -> None:
    """A square chimney the other way round: it takes the wind in at the top and sends it down over the water."""
    half = 1.15
    corners = [(-half, -half), (half, -half), (half, half), (-half, half)]

    for number in range(4):
        start, end = np.array([*corners[number], 0.0]) + foot, np.array([*corners[(number + 1) % 4], 0.0]) + foot
        slots = [{"at": half + shift, "z": tall - 4.3, "w": 0.42, "h": 3.0, "arch": 0.21, "steps": 6} for shift in (-0.66, 0.0, 0.66)]
        face = h.Wall(mesh, start, end - start, half * 2.0, tall, slots, -0.6)
        face.plane("plaster", CREAM if number % 2 else LIME, 0.0, 1.5)

        for slot in face.openings:
            face.reveal(slot, 0.4, "plaster", CREAM * 0.8, 0.0)
            mesh.polygon("plaster", [face.at(u, z, -0.4) for u, z in face.outline(slot)][::-1], srgb("3A3A40"))

        for z, reach in ((tall - 4.8, 0.3), (tall - 0.05, 0.45), (tall * 0.42, 0.22)):
            mesh.block("stone", face.at(half, z, 0.06), (half * 2.0 + reach, reach, 0.28), ROCK[2], 0.05, [face.along, -face.out, UP])

        if mesh.detail:
            for z in (tall - 5.6, tall - 6.6):  # the ends of the beams, that builders climb by
                for u in (0.45, half * 2.0 - 0.45):
                    mesh.beam(face.at(u, z, -0.2), face.at(u, z, 0.55), 0.13, 0.13, mesh.tone(TIMBER))

            for step in range(5):
                mesh.block("ware", face.at(0.35 + step * 0.4, tall - 0.55, 0.05), (0.3, 0.06, 0.3), GLAZE[step % 4], 0.015, [face.along, -face.out, UP])

    cap(mesh, foot[0], foot[1], tall + 0.1, 1.15, 1.7)


def porch(mesh: Mesh) -> None:
    """The tall arch over the stair that goes down to the water."""
    wide, tall, deep = 6.4, 8.6, 3.0
    hole = {"at": wide * 0.5, "z": 0.0, "w": 3.6, "h": 4.3, "arch": 2.3, "steps": 14}
    face = h.Wall(mesh, (-wide * 0.5, 0.0, 0.0), (1, 0, 0), wide, tall, [hole], -0.6)
    face.plane("plaster", LIME, 0.0, 1.2)
    face.reveal(face.openings[0], deep, "plaster", CREAM * 0.92, 0.0)
    face.surround(face.openings[0], ROCK, 0.36, 0.12)

    for side, start in (((0, 1, 0), (wide * 0.5, 0.0, 0.0)), ((0, -1, 0), (-wide * 0.5, 4.2, 0.0))):
        h.Wall(mesh, start, side, 4.2, tall, bottom=-0.6).plane("plaster", CREAM, 0.0, 1.4)

    h.Wall(mesh, (wide * 0.5, 4.2, 0.0), (-1, 0, 0), wide, tall, bottom=SHOULDER).plane("plaster", LIME)
    mesh.polygon("stone", [(-wide * 0.5, 0.0, tall), (wide * 0.5, 0.0, tall), (wide * 0.5, 4.2, tall), (-wide * 0.5, 4.2, tall)], GREY[0])
    mesh.block("stone", (0.0, 1.9, tall + 0.05), (wide + 0.4, 4.9, 0.3), ROCK[2], 0.07)

    # at the back of the arch, a wall of tiles and the barred door of the cistern: the dark, and water under it
    door = {"at": 1.8, "z": 0.45, "w": 2.0, "h": 1.9, "arch": 1.0, "kind": "open", "steps": 10}
    end = h.Wall(mesh, (-1.8, deep, 0.0), (1, 0, 0), 3.6, 6.8, [door], -0.6)
    end.plane("ware", GLAZE[3], 0.0, 1.0)
    hollow = [end.at(u, z, -0.02) for u, z in end.outline(end.openings[0])]
    mesh.polygon("plaster", hollow[::-1], srgb("0E1A20"))
    mesh.polygon("ware", [end.at(0.85, 0.46, 0.0), end.at(2.75, 0.46, 0.0), end.at(2.75, 0.95, 0.0), end.at(0.85, 0.95, 0.0)], GLAZE[1])
    end.surround(end.openings[0], ROCK, 0.26, 0.1)

    if not mesh.detail:
        return

    for u in np.linspace(0.95, 2.65, 7):  # the bars
        mesh.tube("iron", [end.at(u, 0.5, 0.07), end.at(u, 2.35 + math.sqrt(max(0.0, 1.0 - (u - 1.8) ** 2)), 0.07)], 0.028, IRON, 6)

    for z in (1.2, 2.3):
        mesh.beam(end.at(0.8, z, 0.09), end.at(2.8, z, 0.09), 0.06, 0.03, IRON, key="iron", bevel=0.01)

    for row in range(12):  # tiles in waves, lighter as they climb
        for column in range(10):
            spot = (0.18 + column * 0.36, 0.3 + row * 0.42)

            if abs(spot[0] - 1.8) > 1.5 or spot[1] > 3.8:
                tone = GLAZE[(row + int(1.5 + 1.5 * math.sin(column * 1.1))) % 4]
                mesh.block("ware", end.at(spot[0], spot[1], 0.03), (0.32, 0.05, 0.38), tone, 0.015, [end.along, -end.out, UP])

    for step, (reach, tall) in enumerate(((1.5, 0.2), (0.9, 0.42))):
        mesh.block("stone", (0.0, deep - reach * 0.5, tall * 0.5), (3.5, reach, tall), mesh.tone(ROCK[step], 0.05), 0.04)

    for x in (-1.15, 1.15):  # two lamps hang in the arch
        mesh.tube("iron", [(x, 1.4, 6.1), (x, 1.4, 4.7)], 0.02, IRON, 5)
        h.lantern(mesh, (x, 1.4, 4.7))

    for row in range(9):  # a frame of tiles, and a band of waves over the arch
        for side in (-1.0, 1.0):
            for column in range(2):
                spot = face.at(wide * 0.5 + side * (2.5 + column * 0.36), 0.8 + row * 0.62, 0.05)
                mesh.block("ware", spot, (0.32, 0.06, 0.56), GLAZE[(row + column) % 4], 0.015, [face.along, -face.out, UP])

    for step in range(17):
        z = 7.55 + 0.22 * math.sin(step * 1.15)
        mesh.block("ware", face.at(0.4 + step * 0.35, z, 0.05), (0.31, 0.07, 0.42), GLAZE[step % 2], 0.02, [face.along, -face.out, UP])
        mesh.block("ware", face.at(0.4 + step * 0.35, z - 0.5, 0.05), (0.31, 0.06, 0.26), GLAZE[2], 0.02, [face.along, -face.out, UP])

    for u in (0.55, wide - 0.55):
        h.bracket_lamp(mesh, face, u, 3.4)


def well_house(mesh: Mesh) -> dict:
    """The fountain of the square: a basin of eight lobes, a stem with a bowl, four posts and a cone over them. The water
    itself is the game's (EastwaterWell): basin at 0.47 within 1.72, bowl at 1.63 within 0.72, spray at 2.63."""
    around = 48 if mesh.detail else 16
    reach = lambda turn, size: size * (1.0 + 0.055 * abs(math.cos(turn * 4.0)) - 0.03)  # noqa: E731
    lines = [(1.98, -0.3), (1.98, 0.12), (1.86, 0.18), (1.86, 0.46), (2.02, 0.54), (2.02, 0.66), (1.78, 0.66), (1.74, 0.2), (0.0, 0.14)]
    grid = np.array([[way(turn) * (reach(turn, size) if size else 0.0) + UP * z for turn in np.linspace(0, math.tau, around + 1)] for size, z in lines])
    mesh.sheet("stone", grid, ROCK[0])
    mesh.lathe("stone", (0, 0, 0), [(0.42, 0.14), (0.3, 0.4), (0.2, 0.9), (0.26, 1.2), (0.5, 1.4), (0.78, 1.52), (0.84, 1.68), (0.74, 1.68), (0.7, 1.58), (0.16, 1.55)], 18 if mesh.detail else 8, ROCK[2])
    mesh.lathe("stone", (0, 0, 0), [(0.16, 1.5), (0.12, 1.9), (0.2, 2.1), (0.24, 2.3), (0.12, 2.5), (0.06, 2.62)], 12 if mesh.detail else 6, ROCK[2])

    if mesh.detail:
        for step in range(40):
            turn = math.tau * step / 40
            mesh.block("ware", way(turn) * (reach(turn, 1.87) + 0.01) + UP * 0.32, (0.25, 0.05, 0.2), GLAZE[step % 4], 0.015, [np.cross(UP, way(turn)), -way(turn), UP])

    for x in (-1.0, 1.0):
        for y in (-1.0, 1.0):
            spot = np.array([x * 1.72, y * 1.72, 0.0])
            mesh.block("stone", spot + UP * 0.2, (0.52, 0.52, 1.0), ROCK[1], 0.06)
            mesh.lathe("stone", spot, [(0.2, 0.7), (0.17, 0.85), (0.15, 2.7), (0.24, 2.9), (0.28, 3.05)], 10 if mesh.detail else 6, ROCK[2])

    corners = [(-1.95, -1.95), (1.95, -1.95), (1.95, 1.95), (-1.95, 1.95)]

    for number in range(4):
        start, end = np.array([*corners[number], 0.0]), np.array([*corners[(number + 1) % 4], 0.0])
        arch = {"at": 1.95, "z": 2.2, "w": 3.0, "h": 0.8, "arch": 0.55, "steps": 10}

        for turned in (False, True):  # seen from outside and from under the roof
            first, second = (end, start) if turned else (start, end)
            shift = np.cross(unit(second - first), UP) * (-0.42 if turned else 0.0)
            face = h.Wall(mesh, first + shift + (UP * 0), second - first, 3.9, 3.95, [arch], 3.0)
            face.plane("plaster", LIME, 0.0, 1.0)

            if not turned:
                face.reveal(face.openings[0], 0.42, "plaster", LIME * 0.93, 0.0)
                face.head(face.openings[0], ROCK, 0.2, 0.05)
                mesh.block("stone", face.at(1.95, 3.98, 0.0), (4.2, 0.4, 0.16), ROCK[2], 0.05, [face.along, -face.out, UP])

    mesh.polygon("plaster", [(-1.7, -1.7, 3.9), (-1.7, 1.7, 3.9), (1.7, 1.7, 3.9), (1.7, -1.7, 3.9)], LIME * 0.85)
    mesh.polygon("stone", [(-1.95, -1.95, 4.0), (1.95, -1.95, 4.0), (1.95, 1.95, 4.0), (-1.95, 1.95, 4.0)], GREY[0])
    cap(mesh, 0.0, 0.0, 4.02, 1.75, 3.1, None)

    if mesh.detail:
        mesh.solid([(x, y, z) for x in (-2.0, 2.0) for y in (-2.0, 2.0) for z in (-0.3, 0.7)])

        for x in (-1.72, 1.72):
            for y in (-1.72, 1.72):
                mesh.solid_box((x - 0.26, y - 0.26, 0.0), (x + 0.26, y + 0.26, 3.2))

        for x in (-1.0, 1.0):  # a lamp in each arch that faces the street
            mesh.tube("iron", [(x, 0.0, 3.92), (x, 0.0, 3.62)], 0.02, IRON, 5)
            h.lantern(mesh, (x, 0.0, 3.62))

    return {}


def rain_gate(mesh: Mesh) -> dict:
    """The way in through the village wall: two square piers under cones, and between them an arch that carries the rain
    of one to the other. The road goes along y, 7 m wide; the outside is -y."""
    for side in (-1.0, 1.0):
        x = side * 4.5
        room(mesh, (x - 0.9, -0.9), (x + 0.9, 0.9), 4.7, ([], [], [], []), LIME)
        cap(mesh, x, 0.0, 4.75, 1.02, 2.7)

    hole = {"at": 3.6, "z": 0.0, "w": 7.2, "h": 3.3, "arch": 1.5, "steps": 16}
    fronts = []

    for turned in (False, True):
        start, along = ((3.6, 0.4, 0.0), (-1, 0, 0)) if turned else ((-3.6, -0.4, 0.0), (1, 0, 0))
        face = h.Wall(mesh, start, along, 7.2, [(0.0, 5.0), (3.6, 6.0), (7.2, 5.0)], [hole], 3.2)
        face.plane("plaster", LIME, 0.0, 1.0)
        face.head(face.openings[0], ROCK, 0.3, 0.07)
        fronts.append(face)

        if mesh.detail:
            for step in range(17):  # the rain, in tiles
                u = 0.42 + step * 0.3975
                z = 5.0 - abs(u - 3.6) * 0.12 + 0.12 * math.sin(step * 1.2)
                mesh.block("ware", face.at(u, z, 0.03), (0.34, 0.06, 0.34), GLAZE[step % 4], 0.015, [face.along, -face.out, UP])

    fronts[0].reveal(fronts[0].openings[0], 0.8, "plaster", LIME * 0.93, 0.0)

    for side in (-1.0, 1.0):  # the coping, and the gutter in it
        first, second = np.array([side * 3.6, 0.0, 5.06]), np.array([0.0, 0.0, 6.06])
        along = unit(second - first) * -side
        mesh.block("stone", (first + second) * 0.5, (3.8, 1.05, 0.2), ROCK[2], 0.05, [along, np.array([0.0, 1.0, 0.0]), np.cross(along, (0.0, 1.0, 0.0))])
        jar(mesh, side * 6.0, -0.7, 1.1, 1)

    if mesh.detail:
        for x in (-1.6, 1.6):
            mesh.tube("iron", [(x, 0.0, 4.75), (x, 0.0, 4.2)], 0.02, IRON, 5)
            h.lantern(mesh, (x, 0.0, 4.2))

    return {}


PIECES = {"rain_gate": rain_gate, "water_house": water_house, "well_house": well_house}
