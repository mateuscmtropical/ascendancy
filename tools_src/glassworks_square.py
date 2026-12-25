"""What stands with the Great Cone on the square of Glasshaven: the Glass Exchange, a trade hall as the old cloth halls
of the lowlands were (arcade, stepped gables, a belfry over the way through); the Still Fountain, whose jets are blown
glass; and the round tower of the city wall.

Axes: x to the right, y in, z up; fronts look to -y. Numbers are Claude's, the owner chose none."""

import math

import numpy as np

import haven_house as h
from glassworks_cone import BRICK, GILT, GLAZED, PETALS, fan, way
from haven_house import IRON, PALE_TIMBER, PLASTER, STONE, TILES, TIMBER, UP, srgb
from haven_mesh import Mesh, smooth_step

HALF, DEEP = 42.0, 16.0
PASSAGE = 4.6  # half of the bay the avenue goes through
WALK = 4.2  # depth of the arcade
FLOOR, EAVE, RISE = 5.6, 10.8, 8.6
SPAN = (HALF - PASSAGE) / 6.0
TOWER, TOWER_TOP = 4.6, 24.0
MORTAR = srgb("6F4A3C")
ROOF = [TILES["teal"], TILES["honey"]]


def exchange(mesh: Mesh) -> dict:
    lamps = []

    for side in (-1.0, 1.0):
        lamps += half_hall(mesh, side)

    lamps += belfry(mesh)

    return {"lamps": lamps}


def face_of(mesh: Mesh, left, right, top, holes, bottom=0.0) -> h.Wall:
    left, right = np.array([*left, 0.0]), np.array([*right, 0.0])

    return h.Wall(mesh, left, right - left, float(np.linalg.norm(right - left)), top, holes, bottom)


def half_hall(mesh: Mesh, side: float) -> list:
    low, high = sorted((side * PASSAGE, side * HALF))
    long, lamps = high - low, []
    arches = [{"at": SPAN * (step + 0.5), "z": 0.0, "w": SPAN - 1.5, "h": 2.5, "arch": 1.75, "steps": 10} for step in range(6)]
    front = face_of(mesh, (low, 0.0), (high, 0.0), FLOOR, arches, -0.5)
    front.stones(STONE, 0.5, (0.8, 1.5), 0.05)

    for hole in front.openings:
        front.reveal(hole, 0.8, "stone", STONE[1])
        front.surround(hole, STONE, 0.4, 0.14)

    if mesh.detail:
        inner = face_of(mesh, (high, 0.8), (low, 0.8), FLOOR, [{**hole, "at": long - hole["at"]} for hole in arches], -0.2)
        inner.plane("stone", STONE[3], 0.0, 1.5)

    # the shops under the arcade
    shops = []

    for step in range(6):
        is_door = step % 2 == 0
        shops.append({"at": SPAN * (step + 0.5), "z": 0.12 if is_door else 0.9, "w": 1.5 if is_door else 3.0, "h": 2.2 if is_door else 1.7, "arch": 0.75 if is_door else 0.0, "kind": is_door, "steps": 8})

    back = face_of(mesh, (low, WALK), (high, WALK), FLOOR, shops, -0.3)
    back.plane("plaster", PLASTER["ochre"])

    for step, hole in enumerate(back.openings):
        back.reveal(hole, 0.22, "stone", STONE[1])
        back.surround(hole, STONE, 0.24, 0.08)

        if hole["kind"]:
            back.door(hole, h.SHUTTER[("green", "red", "blue")[step // 2]])
        else:
            back.window(hole, 0.18, panes=(4, 2))

            if mesh.detail:  # what is sold, on a board before the window
                mesh.block("wood", back.at(hole["at"], 0.72, 0.32), (3.2, 0.62, 0.08), mesh.tone(PALE_TIMBER), 0.02, [back.along, -back.out, UP])

                for part in range(7):
                    size = mesh.random.uniform(0.8, 1.2)
                    mesh.lathe("color_glass", back.at(hole["at"] - 1.3 + part * 0.43, 0.76, 0.34), [(0.08 * size, 0.0), (0.14 * size, 0.12 * size), (0.05 * size, 0.28 * size), (0.09 * size, 0.38 * size)], 8, PETALS[(part + step) % len(PETALS)])

    mesh.polygon("wood", [(low, 0.0, FLOOR - 0.12), (low, WALK, FLOOR - 0.12), (high, WALK, FLOOR - 0.12), (high, 0.0, FLOOR - 0.12)], TIMBER * 0.75)

    if mesh.detail:
        for step in range(int(long / 1.25)):
            mesh.beam((low + 0.6 + step * 1.25, 0.6, FLOOR - 0.28), (low + 0.6 + step * 1.25, WALK, FLOOR - 0.28), 0.2, 0.26, mesh.tone(TIMBER), bevel=0.03)

        points = [(low, -0.6, 0.12), (high, -0.6, 0.12), (high, WALK, 0.12), (low, WALK, 0.12)]
        mesh.polygon("paving", points, STONE[0] * 0.8)
        mesh.ground("Stone", points, [(0, 1, 2), (0, 2, 3)])

        for step in range(int(long / 1.6)):
            mesh.block("stone", (low + 0.8 + step * 1.6, -0.72, 0.0), (1.56, 0.34, 0.28), mesh.tone(STONE[2], 0.06), 0.04)

    for step in (1, 3, 5):
        lamps.append(h.lantern(mesh, (low + SPAN * (step if side > 0 else 6 - step), 2.2, FLOOR - 0.5)))

    # the great room over it, tall windows with a sun of glass in each head
    windows = [{"at": SPAN * (step + 0.5) + shift, "z": FLOOR + 1.0, "w": 1.7, "h": 2.0, "arch": 0.85, "steps": 8} for step in range(6) for shift in (-1.35, 1.35)]
    upper = face_of(mesh, (low, -0.25), (high, -0.25), EAVE, windows, FLOOR)
    upper.plane("plaster", PLASTER["cream"])
    rear = face_of(mesh, (high, DEEP), (low, DEEP), EAVE, [{**hole, "at": long - hole["at"]} for hole in windows] + [{"at": SPAN * (step + 0.5), "z": 1.3, "w": 1.6, "h": 1.9, "arch": 0.0} for step in range(6)], -0.3)
    rear.plane("plaster", PLASTER["cream"])

    for face in (upper, rear):
        for number, hole in enumerate(face.openings):
            face.reveal(hole, 0.3, "stone", STONE[1])

            if face is upper:
                face.head(hole, STONE, 0.24, 0.09)

            if hole["arch"]:
                fan(mesh, face, {**hole}, number)
            else:
                face.window(hole, 0.2)

    if mesh.detail:
        for z, reach in ((FLOOR, 0.45), (EAVE - 0.2, 0.42)):
            mesh.block("stone", ((low + high) * 0.5, -0.32, z), (long, reach, 0.34), STONE[2], 0.07)
            mesh.block("stone", ((low + high) * 0.5, DEEP + 0.1, z), (long, 0.4, 0.34), STONE[2], 0.07)

        for step in range(7):  # flat piers between the bays, and the shields of the guilds
            x = low + SPAN * step
            mesh.block("stone", (x, -0.36, (FLOOR + EAVE) * 0.5), (0.5, 0.3, EAVE - FLOOR - 0.3), mesh.tone(STONE[4], 0.05), 0.05)

            if 0 < step < 6:
                mesh.lathe("ware", (x, -0.55, FLOOR + 3.4), [(0.0, -0.45), (0.34, 0.0), (0.0, 0.45)], 4, GLAZED[step % 4], False, 0.4)

    gable_end(mesh, side)
    slopes(mesh, low, high)

    if mesh.detail:
        for step in range(6):
            x = low + SPAN * (step + 0.5)
            shape = [(left, y, z) for left in (x - SPAN * 0.5, x - SPAN * 0.5 + 0.75) for y in (0.0, 0.8) for z in (-0.4, FLOOR)]
            mesh.solid(shape)
            mesh.solid([(2.0 * x - point[0], point[1], point[2]) for point in shape])

        mesh.solid_box((low, WALK, -0.4), (high, DEEP, EAVE))
        mesh.solid_box((low, -0.3, FLOOR - 0.2), (high, WALK, EAVE))
        mesh.solid([(x, y, z) for x in (low, high) for y, z in ((-0.7, EAVE), (DEEP + 0.7, EAVE), (DEEP * 0.5, EAVE + RISE))])

    return lamps


def slopes(mesh: Mesh, low: float, high: float) -> None:
    """Two long roofs of large tiles, honey in lozenges on teal, and a row of dormers."""
    run, over = DEEP * 0.5 + 0.25, 0.75

    for facing in (-1.0, 1.0):
        climb = np.array([0.0, -facing * (run + over), RISE + 0.6])
        origin = ((low + high) * 0.5, DEEP * 0.5 + facing * (run + over), EAVE - 0.55)
        half = (high - low) * 0.5
        slope = h.Slope(origin, (-facing, 0, 0), climb, float(np.linalg.norm(climb)), lambda share: -half, lambda share: half, 0.06, 0.18)
        slope.deck(mesh, TILES["teal"][1] * (0.5 if mesh.detail else 0.95), TIMBER)

        if mesh.detail:
            rows = 18
            steep = slope.climb * (slope.length / rows)
            count = round(half * 2.0 / 0.86)
            width = half * 2.0 / count

            for row in range(rows):
                for number in range(count):
                    left = -half + width * (number + 0.5 * (row % 2))
                    lozenge = (abs((number + 0.5 * (row % 2)) % 10 - 5) + abs(row % 10 - 5)) % 10
                    colors = ROOF[1] if 3.6 < lozenge < 5.4 else ROOF[0]
                    slope._tile(mesh, colors, row / rows, left, min(left + width, half), steep)

            slope.rafters(mesh, TIMBER, over)

        for step in range(2):
            x = low + (high - low) * (step + 0.5) / 2.0
            front = DEEP * 0.5 + facing * run * 0.72
            h.dormer(mesh, x, front, EAVE + RISE * 0.24, 2.3, 2.1, 3.2, PLASTER["cream"], TILES["honey"], facing)

    h.ridge_tiles(mesh, (low, DEEP * 0.5, EAVE + RISE + 0.1), (high, DEEP * 0.5, EAVE + RISE + 0.1), TILES["honey"], 0.0, 0.26)


def gable_end(mesh: Mesh, side: float) -> None:
    """The stepped end of the hall."""
    wide, steps = DEEP + 0.8, 6
    tops = []

    for step in range(steps):
        z = EAVE + 1.2 + (RISE + 0.9) * step / (steps - 1)
        tops += [(wide * 0.5 * step / steps + 0.001 * step, z), (wide * 0.5 * (step + 1) / steps, z)]

    tops += [(wide - u, z) for u, z in reversed(tops)]
    holes = [{"at": wide * 0.5 + shift, "z": z, "w": 1.6, "h": tall, "arch": 0.8, "steps": 8} for shift, z, tall in ((-4.6, FLOOR + 1.0, 2.0), (0.0, FLOOR + 1.0, 2.4), (4.6, FLOOR + 1.0, 2.0), (-1.9, EAVE + 1.6, 1.7), (1.9, EAVE + 1.6, 1.7), (0.0, EAVE + 5.4, 1.0))]
    holes.append({"at": wide * 0.5, "z": 0.1, "w": 2.6, "h": 2.4, "arch": 1.3, "steps": 10, "kind": "door"})
    start, end = ((side * HALF, -0.4), (side * HALF, DEEP + 0.4)) if side > 0 else ((side * HALF, DEEP + 0.4), (side * HALF, -0.4))
    face = face_of(mesh, start, end, tops, holes, -0.4)
    face.origin = face.origin + face.out * 0.5
    face.stones(BRICK, 0.5, (0.8, 1.4), 0.045, mortar=MORTAR)
    back = h.Wall(mesh, np.array([*end, 0.0]) - face.out * 0.1, -face.along, wide, [(wide - u, z) for u, z in reversed(tops)], bottom=EAVE - 0.6)
    back.plane("stone", BRICK[3], 0.0, 1.5)

    for number, hole in enumerate(face.openings):
        face.reveal(hole, 0.35, "stone", STONE[1])
        face.surround(hole, STONE, 0.3, 0.11)

        if hole.get("kind") == "door":
            face.door(hole, h.SHUTTER["green"], 0.3)
        else:
            fan(mesh, face, hole, number)

    for left, right in zip(tops[::2], tops[1::2]):
        mesh.block("stone", face.at((left[0] + right[0]) * 0.5, left[1] + 0.1, -0.28), (abs(right[0] - left[0]) + 0.24, 0.85, 0.24), mesh.tone(STONE[2], 0.05), 0.06, [face.along, -face.out, UP])

    top = face.at(wide * 0.5, EAVE + RISE + 2.3, -0.28)
    mesh.lathe("ware", top, [(0.3, 0.0), (0.16, 0.2), (0.4, 0.6), (0.28, 0.95), (0.0, 1.3)], 10, GILT)


def belfry(mesh: Mesh) -> list:
    """The tower over the way through, with a lantern of glass where the bells would be."""
    lamps, middle = [], DEEP * 0.5
    front, back = -1.4, DEEP + 1.0
    gate = {"at": PASSAGE, "z": 0.0, "w": 6.6, "h": 3.4, "arch": 3.0, "steps": 14}

    for start, end in (((-PASSAGE, front), (PASSAGE, front)), ((PASSAGE, back), (-PASSAGE, back))):
        face = face_of(mesh, start, end, 12.4, [gate], -0.5)
        face.stones(STONE, 0.56, (0.8, 1.6), 0.06)
        face.reveal(face.openings[0], (back - front) * 0.5 + 0.02, "stone", STONE[3] * 0.9)
        face.surround(face.openings[0], STONE, 0.55, 0.18)
        mesh.block("stone", face.at(PASSAGE, 12.4, 0.1), (PASSAGE * 2.0 + 0.7, 0.8, 0.45), STONE[2], 0.09, [face.along, -face.out, UP])

        if mesh.detail:  # the mark of the glassblowers over the arch
            for part in range(12):
                turn = math.tau * part / 12
                spot = face.at(PASSAGE + 1.35 * math.cos(turn), 9.4 + 1.35 * math.sin(turn), 0.12)
                mesh.lathe("color_glass", spot, [(0.0, -0.3), (0.3, 0.0), (0.0, 0.3)], 8, PETALS[part % len(PETALS)])

            mesh.lathe("ware", face.at(PASSAGE, 9.4, 0.14), [(0.0, -0.8), (0.75, 0.0), (0.0, 0.8)], 12, GILT)

        for u in (0.75, PASSAGE * 2.0 - 0.75):
            lamps.append(h.bracket_lamp(mesh, face, u, 4.2))

    for side in (-1.0, 1.0):
        for start, end in (((side * PASSAGE, front), (side * PASSAGE, 0.2)), ((side * PASSAGE, DEEP - 0.2), (side * PASSAGE, back))):
            pair = (start, end) if side > 0 else (end, start)
            face_of(mesh, *pair, 12.4, [], -0.5).stones(STONE, 0.56, (0.8, 1.5), 0.05)

        if mesh.detail:
            mesh.solid_box((min(side * 3.3, side * PASSAGE), front, -0.4), (max(side * 3.3, side * PASSAGE), back, 12.4))

    if mesh.detail:
        mesh.solid_box((-3.4, front, 6.0), (3.4, back, 12.4))
        points = [(-3.4, front - 0.4, 0.05), (3.4, front - 0.4, 0.05), (3.4, back + 0.4, 0.05), (-3.4, back + 0.4, 0.05)]
        mesh.polygon("paving", points, STONE[0] * 0.78)
        mesh.ground("Stone", points, [(0, 1, 2), (0, 2, 3)])

    # the square tower
    half = TOWER
    corners = [(-half, middle - half), (half, middle - half), (half, middle + half), (-half, middle + half)]

    for number in range(4):
        holes = [{"at": half + shift, "z": z, "w": 1.5, "h": 2.6, "arch": 0.75, "steps": 8} for shift in (-1.7, 1.7) for z in (18.6,)]
        face = face_of(mesh, corners[number], corners[(number + 1) % 4], TOWER_TOP, holes, 11.0)
        face.stones(BRICK, 0.5, (0.8, 1.4), 0.045, mortar=MORTAR, joints=(number, (number + 1) % 4))

        for index, hole in enumerate(face.openings):
            face.reveal(hole, 0.35, "stone", STONE[1])
            face.surround(hole, STONE, 0.28, 0.1)
            fan(mesh, face, hole, index + number)

        for z, reach in ((17.6, 0.3), (TOWER_TOP - 0.1, 0.7)):
            mesh.block("stone", face.at(half, z, reach * 0.4), (half * 2.0 + reach * 1.6, reach, 0.45), STONE[2], 0.08, [face.along, -face.out, UP])

        for u in (0.0, half * 2.0):
            for z in np.arange(12.2, TOWER_TOP, 1.0 if mesh.detail else 6.0):
                mesh.block("stone", face.at(u, z + 0.45, 0.0), (1.0 if round(z) % 2 else 1.3, 1.0 if round(z) % 2 else 1.3, 0.92), mesh.tone(STONE[4], 0.06), 0.06)

        mesh.lathe("ware", (*corners[number], TOWER_TOP + 0.2), [(0.55, 0.0), (0.55, 0.9), (0.35, 1.2), (0.0, 3.0)], 6, GLAZED[1], False)

    # eight sides of glass under a cap of tiles
    sides, reach = 8, 3.7
    mesh.lathe("stone", (0, middle, TOWER_TOP), [(4.4, 0.0), (4.2, 0.6), (3.8, 0.9)], sides, STONE[1], False)

    for number in range(sides):
        turns = [math.tau * (number + side) / sides for side in (0.0, 1.0)]
        ring = [np.array([0.0, middle, 0.0]) + way(turn) * reach + UP * z for z in (TOWER_TOP + 0.9, TOWER_TOP + 5.6) for turn in turns]

        for row in range(4):
            low, high = row / 4.0, (row + 1) / 4.0
            pane = [ring[0] + (ring[2] - ring[0]) * low, ring[1] + (ring[3] - ring[1]) * low, ring[1] + (ring[3] - ring[1]) * high, ring[0] + (ring[2] - ring[0]) * high]
            mesh.polygon("color_glass", pane, PETALS[(number + row) % len(PETALS)])
            mesh.beam(pane[0], pane[1], 0.12, 0.12, IRON, way((turns[0] + turns[1]) * 0.5), "iron", 0.02)

        mesh.beam(ring[0], ring[2], 0.4, 0.4, STONE[2], way(turns[0]), "stone", 0.06)

    h.cone_roof(mesh, (0, middle, TOWER_TOP + 5.5), 4.4, 7.4, TILES["teal"], sides, 0.25)

    if mesh.detail:
        mesh.solid_box((-half, middle - half, 12.0), (half, middle + half, TOWER_TOP))

    return lamps + [mesh.world((0.0, middle, TOWER_TOP + 3.2))]


def fountain(mesh: Mesh) -> dict:
    """The Still Fountain: water lies in the basin, and what leaps over it is glass."""
    sides = 16
    mesh.lathe("stone", (0, 0, 0), [(5.6, -0.3), (5.6, 0.16), (5.2, 0.2), (5.2, 0.72), (5.42, 0.8), (5.42, 0.98), (4.75, 0.98), (4.7, 0.1), (0.0, 0.1)], sides, STONE[1], False)

    for number in range(sides * 3 if mesh.detail else 0):
        turn = math.tau * (number + 0.5) / (sides * 3)
        mesh.block("ware", way(turn) * 5.23 + UP * 0.46, (0.5, 0.06, 0.34), GLAZED[number % 4], 0.02, [np.cross(UP, way(turn)), -way(turn), UP])

    mesh.lathe("stone", (0, 0, 0), [(1.5, 0.1), (1.35, 0.9), (0.9, 1.3), (0.85, 1.5)], 12, STONE[2], False)
    rows, around = (26, 12) if mesh.detail else (8, 6)
    grid, tone = [], []

    for row in range(rows + 1):  # the stalk: ribbons twisted together
        share = row / rows

        for part in range(around + 1):
            turn = math.tau * part / around
            reach = (0.62 - 0.36 * share) * (1.0 + 0.28 * math.cos(turn * 4.0)) + 0.25 * math.sin(math.pi * share) ** 6
            grid.append(way(turn + share * 5.0) * reach + UP * (1.4 + 4.6 * share))
            tone.append(PETALS[3] + (PETALS[2] - PETALS[3]) * (0.5 + 0.5 * math.cos(turn * 4.0)) * (0.4 + 0.6 * share))

    mesh.sheet("color_glass", np.array(grid).reshape(rows + 1, around + 1, 3), np.array(tone))

    for tier, (z, reach, count) in enumerate(((2.5, 2.5, 10), (4.1, 1.7, 8), (5.6, 1.0, 6))):  # three open flowers
        for number in range(count):
            turn = math.tau * (number + 0.5 * (tier % 2)) / count
            out, side = way(turn), way(turn + math.pi / 2)
            wide = reach * math.tan(math.pi / count) * 1.12
            lines, columns = (7, 5) if mesh.detail else (3, 3)
            points, tones = [], []

            for line in range(lines):
                share = line / (lines - 1)

                for column in range(columns):
                    across = column / (columns - 1) * 2.0 - 1.0
                    breadth = wide * math.sin(math.pi * (0.12 + 0.76 * share)) ** 0.7
                    points.append(out * (0.25 + reach * share) + side * across * breadth + UP * (z + 0.75 * reach * share**2 * 0.55 + 0.12 * across**2))
                    tones.append(PETALS[(tier + 4) % 6] + (PETALS[(tier + number) % 6] - PETALS[(tier + 4) % 6]) * smooth_step(0.3, 1.0, share))

            mesh.sheet("color_glass", np.array(points).reshape(lines, columns, 3), np.array(tones), both=True)

    clear = srgb("A9DDE8")

    for ring, (count, start, tall, far) in enumerate(((10, 2.7, 2.0, 1.55), (8, 1.7, 2.2, 2.6))):  # the jets
        for number in range(count):
            turn = math.tau * (number + 0.25 + 0.5 * ring) / count
            path = [way(turn) * (start - 1.2 + far * share) + UP * (3.0 + ring * 1.7 + tall * 4.0 * share * (0.62 - share) - 1.9 * share**2 * (1 + ring * 0.75)) for share in np.linspace(0.0, 1.0, 11 if mesh.detail else 5)]
            mesh.tube("color_glass", path, 0.055, clear, 6)

            if mesh.detail:
                mesh.lathe("color_glass", path[-1], [(0.0, -0.17), (0.13, -0.05), (0.09, 0.08), (0.0, 0.22)], 8, clear)

    mesh.lathe("color_glass", (0, 0, 6.4), [(0.0, -0.5), (0.35, -0.3), (0.48, 0.0), (0.3, 0.42), (0.1, 0.8), (0.0, 1.3)], 12, PETALS[0])

    if mesh.detail:
        for step in range(sides):
            turns = [math.tau * (step + side) / sides for side in (0.0, 1.0)]
            mesh.solid([way(turn) * reach + UP * z for turn in turns for reach in (4.7, 5.5) for z in (-0.3, 0.98)])

        mesh.solid([way(math.tau * step / 8) * 1.3 + UP * z for step in range(8) for z in (0.0, 6.5)])
        points = [(0.0, 0.0, 0.1)] + [tuple(way(math.tau * step / 16) * 4.8 + UP * 0.1) for step in range(16)]
        mesh.ground("Stone", points, [(0, step + 1, (step + 1) % 16 + 1) for step in range(16)])

    return {"lamps": [(0.0, 0.0, 3.6)]}


def wall_tower(mesh: Mesh) -> dict:
    """The round tower of the city wall: brick, a band of glazed ones, a head on corbels, and a cap with a glass eye that
    is lit at night. Few triangles: the wall has fifty of them, and all of them are seen from afar."""
    sides = 20 if mesh.detail else 8
    body = [(4.1, -2.0), (4.05, 1.4), (3.75, 1.7), (3.6, 9.6)]
    mesh.lathe("stone", (0, 0, 0), body, sides, BRICK[0])

    for z, color in ((3.6, GLAZED[0]), (4.3, GLAZED[2]), (8.3, GLAZED[0])) if mesh.detail else ():
        mesh.lathe("ware", (0, 0, z), [(3.72, 0.0), (3.8, 0.12), (3.72, 0.42)], sides, color)

    mesh.lathe("stone", (0, 0, 0), [(3.6, 9.4), (4.35, 10.3), (4.35, 12.6), (4.6, 12.7), (4.6, 13.0), (3.9, 13.0)], sides, STONE[1])

    for step in range(sides if mesh.detail else 0):
        turn = math.tau * (step + 0.5) / sides
        axes = [np.cross(UP, way(turn)), -way(turn), UP]
        mesh.block("stone", way(turn) * 4.0 + UP * 9.7, (0.42, 0.8, 0.9), STONE[4], 0.07, axes)

        if step % 2 == 0:
            mesh.block("lantern", way(turn) * 4.36 + UP * 11.5, (0.5, 0.1, 1.15), np.ones(3), 0.02, axes)
            mesh.block("stone", way(turn) * 4.4 + UP * 12.2, (0.9, 0.2, 0.2), STONE[2], 0.04, axes)

    mesh.lathe("ware", (0, 0, 0), [(5.0, 12.75), (4.2, 13.7), (2.6, 16.2), (1.15, 18.9), (0.75, 19.6)], sides, srgb("3F8F8E"))

    for z, reach in ((14.6, 3.7), (16.6, 2.42), (18.0, 1.7)) if mesh.detail else ():
        mesh.lathe("ware", (0, 0, z), [(reach, -0.1), (reach + 0.12, 0.0), (reach - 0.08, 0.14)], sides, srgb("CE8549"))

    mesh.lathe("lantern", (0, 0, 19.6), [(0.7, 0.0), (0.8, 0.6), (0.6, 1.25)], 8, np.ones(3))
    mesh.lathe("ware", (0, 0, 20.8), [(1.0, 0.0), (0.5, 0.5), (0.12, 1.1), (0.0, 2.2)], 8, GILT)

    return {}


def city_gate(mesh: Mesh) -> dict:
    """The gate in the wall: two of the round towers, broader, a deep arch between them and a watch room of brick with a
    row of coloured panes over it. The road goes through along y; the outside is -y."""
    for side in (-1.0, 1.0):
        mesh.place(side * 8.3, 0.0, 0.0)
        wall_tower(mesh)

    mesh.place(0.0, 0.0, 0.0)
    low, high, deep = 4.6, 9.4, 2.6
    count = 16 if mesh.detail else 6
    turns = [math.pi * step / count for step in range(count + 1)]
    ring = [np.array([-4.3 * math.cos(turn), 0.0, low + 3.6 * math.sin(turn)]) for turn in turns]

    for front in (-1.0, 1.0):  # the face over the arch, stone by stone
        away = np.array([0.0, front * deep, 0.0])

        for step in range(count):
            first, second = (ring[step], ring[step + 1]) if front < 0 else (ring[step + 1], ring[step])
            corners = [first + away, second + away, np.array([second[0], 0.0, high]) + away, np.array([first[0], 0.0, high]) + away]
            mesh.polygon("stone", corners, STONE[1])

            if not mesh.detail:
                continue

            turn = (turns[step] + turns[step + 1]) * 0.5
            out = np.array([-math.cos(turn), 0.0, math.sin(turn)])
            mesh.block("stone", (ring[step] + ring[step + 1]) * 0.5 + out * 0.4 + away * 1.04, (0.85, 0.5, 0.8), STONE[2] if step % 2 else STONE[3], 0.06, [np.cross((0, -1, 0), out), np.array([0.0, 1.0, 0.0]), out] if front < 0 else [np.cross((0, -1, 0), out), np.array([0.0, 1.0, 0.0]), out])

        for side in (-1.0, 1.0):
            mesh.block("stone", (side * 4.65, front * deep, 2.2), (0.9, 0.7, 5.0), STONE[2], 0.08)

        mesh.block("stone", (0.0, front * (deep + 0.1), high), (9.4, 0.7, 0.5), STONE[2], 0.08)
        mesh.block("stone", (0.0, front * (deep - 0.1), high + 1.7), (9.2, 0.4, 3.2), BRICK[0], 0.05)
        mesh.block("stone", (0.0, front * (deep + 0.1), high + 3.4), (9.6, 0.8, 0.4), STONE[2], 0.08)

        for step in range(7 if mesh.detail else 0):
            mesh.block("lantern", (-3.3 + step * 1.1, front * (deep + 0.12), high + 1.75), (0.6, 0.08, 1.5), np.ones(3), 0.02)
            mesh.block("ware", (-2.75 + step * 1.1, front * (deep + 0.14), high + 1.75), (0.3, 0.1, 2.0), GLAZED[step % 2], 0.03)

    for step in range(count):  # under the arch
        mesh.polygon("stone", [ring[step] + (0, deep, 0), ring[step] - (0, deep, 0), ring[step + 1] - (0, deep, 0), ring[step + 1] + (0, deep, 0)][::-1], STONE[3])

    for side in (-1.0, 1.0):
        corners = [(side * 4.3, -deep, -0.5), (side * 4.3, deep, -0.5), (side * 4.3, deep, low), (side * 4.3, -deep, low)]
        mesh.polygon("stone", corners if side < 0 else corners[::-1], STONE[1])
        mesh.polygon("ware", [(-4.8, side * 3.3, high + 3.5), (4.8, side * 3.3, high + 3.5), (4.8, 0.0, high + 6.6), (-4.8, 0.0, high + 6.6)][:: 1 if side < 0 else -1], srgb("3F8F8E"))

    mesh.block("ware", (0.0, 0.0, high + 6.65), (9.7, 0.4, 0.35), srgb("CE8549"), 0.06)

    for number in range(12 if mesh.detail else 0):  # the sun of the glassblowers, on the outside
        turn = math.tau * number / 12
        mesh.block("ware", (1.1 * math.cos(turn), -deep - 0.5, high + 5.1 + 1.1 * math.sin(turn)), (0.8, 0.12, 0.18), GILT, 0.03, [np.array([math.cos(turn), 0.0, math.sin(turn)]), np.array([0.0, 1.0, 0.0]), np.array([-math.sin(turn), 0.0, math.cos(turn)])])

    mesh.lathe("ware", (0.0, -deep - 0.5, high + 5.1), [(0.0, -0.75), (0.75, 0.0), (0.0, 0.75)], 12, GILT, True, 0.3)
    mesh.block("stone", (0.0, -deep - 0.2, high + 4.2), (3.4, 0.5, 1.5), STONE[1], 0.08)

    return {}


PIECES = {"exchange": exchange, "fountain": fountain, "wall_tower": wall_tower, "city_gate": city_gate}
