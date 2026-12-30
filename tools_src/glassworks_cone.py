"""The Great Cone of Glasshaven: the furnace the whole city grew round. A brick cone 34 m high, as the glass cones of the
eighteenth century were, with an arcade at its foot, a gallery half way up and a crown of blown glass at the mouth, where
the smoke comes out. Inside, one round furnace with eight mouths and the benches of those who work at it; behind, the
long hall where the glass cools.

Axes: x east, y north, z up, from the middle of the cone; the way in looks south. Numbers are Claude's, the owner chose
none."""

import math

import numpy as np

import haven_house as h
from haven_house import IRON, PALE_TIMBER, STONE, TILES, TIMBER, UP, srgb
from haven_mesh import Mesh, noise, smooth_step, unit

BAYS = 12
FOOT, THICK = 14.2, 0.9  # from the middle to each face of the arcade, and how thick it is
ARCADE = 5.4
LOW, HIGH = (12.7, 6.3), (3.3, 34.0)  # radius and height of the cone where it leaves the arcade and at the mouth
GALLERY = 20.6
DOORS = (0, 3, 6, 9)  # bays: south, east, north, west
BRICK = [srgb(tone) for tone in ("B5654A", "A6573F", "C27453", "98503C", "BE6A48", "AD6048")]
GLAZED = [srgb(tone) for tone in ("2F8F92", "3CA39E", "F0DDB0", "2B7F8C")]
GILT = srgb("D9A441")
PETALS = [srgb(tone) for tone in ("F2A65A", "E8785A", "F5D07A", "6CC7C2", "8FB8E8", "D98BB8")]
HOT = srgb("FF9A3C")


def way(turn: float) -> np.ndarray:
    return np.array([math.cos(turn), math.sin(turn), 0.0])


def turn_of(bay: float) -> float:
    return math.radians(-90.0 + 360.0 * bay / BAYS)


def radius_at(z: float) -> float:
    share = (z - LOW[1]) / (HIGH[1] - LOW[1])

    return HIGH[0] + (LOW[0] - HIGH[0]) * max(0.0, 1.0 - share) ** 1.22


def glazed_at(turn: float, z: float) -> bool:
    """Bands of glazed brick that climb the cone like the twist in a glass stalk."""
    climb = (turn * 6.0 / math.tau + z * 0.092) % 1.0

    return climb < 0.17 or 0.235 < climb < 0.275


def bricks(mesh: Mesh) -> None:
    if not mesh.detail:
        rows, sides = np.linspace(LOW[1], HIGH[1], 34), 48
        turns = np.linspace(0.0, math.tau, sides + 1)
        grid = np.array([[way(turn) * radius_at(z) + UP * z for turn in turns] for z in rows])
        tone = [GLAZED[0] * 0.95 if glazed_at(turn, z) else BRICK[0] * (0.92 + 0.1 * math.sin(z * 9.0 + turn * 5.0)) for z in rows for turn in turns]
        mesh.sheet("stone", grid, np.array(tone), flip=False)

        return

    course, z, number = 0.46, LOW[1], 0
    back = [(radius_at(height) - 0.02, height) for height in np.linspace(LOW[1], HIGH[1], 40)]
    mesh.lathe("stone", (0, 0, 0), back, 48, srgb("6F4A3C"))

    while z < HIGH[1] - 0.1:
        top = min(z + course, HIGH[1])
        low, high = radius_at(z), radius_at(top)
        count = max(18, round(math.tau * low / 1.15))

        for part in range(count):
            first, second = (math.tau * (part + side + 0.5 * (number % 2)) / count for side in (0.0, 1.0))
            gap = 0.013 / low
            corners = [way(first + gap) * low + UP * (z + 0.013), way(second - gap) * low + UP * (z + 0.013), way(second - gap) * high + UP * (top - 0.013), way(first + gap) * high + UP * (top - 0.013)]
            out = unit(way((first + second) * 0.5) + UP * 0.33)

            if glazed_at((first + second) * 0.5, z + course * 0.5):
                mesh.stud("ware", corners, out, 0.075, 0.03, mesh.tone(mesh.random.choice(GLAZED), 0.08))
            else:
                mesh.stud("stone", corners, out, 0.05 * mesh.random.uniform(0.5, 1.4), 0.03, mesh.tone(mesh.random.choice(BRICK), 0.13))

        z, number = top, number + 1


def eyes(mesh: Mesh) -> None:
    """Round windows of coloured glass, in two rings."""
    for z, size, count, shift in ((11.6, 1.05, 12, 0.5), (26.0, 0.62, 6, 0.0)):
        for number in range(count):
            turn = turn_of((number + shift) * BAYS / count)
            out = unit(way(turn) + UP * 0.36)
            across = unit(np.cross(UP, out))
            up = np.cross(out, across)
            middle = way(turn) * radius_at(z) + UP * z + out * 0.16
            parts = 14 if mesh.detail else 7
            spot = lambda angle, reach, rise=0.0: middle + (across * math.cos(angle) + up * math.sin(angle)) * reach + out * rise  # noqa: E731
            turns = [math.tau * part / parts for part in range(parts + 1)]

            for part in range(parts):  # the pane in petals of two tones
                mesh.polygon("color_glass", [spot(0, 0), spot(turns[part], size), spot(turns[part + 1], size)], PETALS[(part // 2 + number) % len(PETALS)] * 1.1)

                if mesh.detail:
                    corners = [spot(turns[part] + 0.02, size), spot(turns[part + 1] - 0.02, size), spot(turns[part + 1] - 0.02, size + 0.34), spot(turns[part] + 0.02, size + 0.34)]
                    mesh.stud("stone", [corners[0], corners[3], corners[2], corners[1]], out, 0.12, 0.03, mesh.tone(mesh.random.choice(STONE), 0.08))
                    mesh.polygon("stone", [spot(turns[part], size), spot(turns[part + 1], size), spot(turns[part + 1], size, -0.3), spot(turns[part], size, -0.3)], STONE[3])

            if mesh.detail:
                for part in range(0, parts, 2):
                    mesh.beam(spot(turns[part], 0.1, 0.03), spot(turns[part], size, 0.03), 0.05, 0.05, IRON, out, "iron", 0.01)
            else:
                ring = [spot(turn_, size + 0.3, -0.05) for turn_ in turns[:-1]]
                mesh.polygon("stone", ring, STONE[2])


def hole_of(bay: int) -> dict:
    is_door = bay in DOORS

    return {"at": 0.0, "z": 0.0 if is_door else 1.1, "w": 3.9 if is_door else 3.0, "h": 2.5 if is_door else 1.5, "arch": 1.75 if is_door else 1.4, "steps": 10}


def arcade(mesh: Mesh) -> None:
    half = FOOT * math.tan(math.pi / BAYS)

    for bay in range(BAYS):
        out, is_door = way(turn_of(bay)), bay in DOORS
        along = np.cross(UP, out)
        hole = {**hole_of(bay), "at": half}
        face = h.Wall(mesh, out * FOOT - along * half, along, half * 2.0, ARCADE, [hole], -0.5)
        face.stones(BRICK, 0.42, (0.6, 1.1), 0.045, mortar=srgb("6F4A3C"), joints=(bay, (bay + 1) % BAYS))
        inner = (FOOT - THICK) * math.tan(math.pi / BAYS)
        back = h.Wall(mesh, out * (FOOT - THICK) + along * inner, -along, inner * 2.0, ARCADE + 1.2, [{**hole, "at": inner}], -0.2)
        back.plane("stone", BRICK[3] * 0.85, 0.0, 1.3)
        face.reveal(face.openings[0], THICK, "stone", STONE[1])
        face.surround(face.openings[0], STONE, 0.42, 0.13)

        if not is_door:
            fan(mesh, face, face.openings[0], bay)

        # a pier at each corner, and the rib that runs up the cone from it
        turn = turn_of(bay + 0.5)
        corner = way(turn) * (FOOT / math.cos(math.pi / BAYS) + 0.05)
        axes = [np.cross(UP, way(turn)), -way(turn), UP]
        mesh.block("stone", corner + UP * 0.55, (1.5, 1.3, 2.1), mesh.tone(STONE[1], 0.05), 0.09, axes)
        mesh.block("stone", corner + UP * 3.3, (1.15, 1.0, 3.6), mesh.tone(STONE[4], 0.05), 0.08, axes)
        mesh.block("stone", corner + UP * 5.2, (1.55, 1.35, 0.5), mesh.tone(STONE[2], 0.05), 0.1, axes)
        spots = [way(turn) * (radius_at(z) + 0.12 * (1.0 - (z - 6.3) / 13.6)) + UP * z for z in np.linspace(6.3, GALLERY - 0.5, 14 if mesh.detail else 6)]

        for number, (first, second) in enumerate(zip(spots, spots[1:])):
            mesh.beam(first, second + (second - first) * 0.03, 0.9 - 0.028 * number, 0.55 - 0.02 * number, mesh.tone(STONE[number % 3], 0.06), way(turn), "stone", 0.06)

    # the ledge of tiles where the cone starts
    for bay in range(BAYS):
        out = way(turn_of(bay))
        outer, over = FOOT + 0.75, 3.0
        chord, inner = (reach * math.tan(math.pi / BAYS) for reach in (outer, outer - over))
        climb = -out * over + UP * 1.55
        slope = h.Slope(out * outer + UP * (ARCADE + 0.12), np.cross(UP, out), climb, float(np.linalg.norm(climb)), lambda share, a=chord, b=inner: -(a + (b - a) * share), lambda share, a=chord, b=inner: a + (b - a) * share, 0.0, 0.1)
        slope.deck(mesh, TILES["teal"][1] * (0.5 if mesh.detail else 0.95), TIMBER)
        slope.tiles(mesh, TILES["teal"], 0.44, 0.4)
        slope.rafters(mesh, TIMBER, 0.8)


def fan(mesh: Mesh, face: h.Wall, hole: dict, bay: int) -> None:
    """A window of coloured glass: a sun of wedges in the round head, tall panes under it."""
    away, high, half = -0.35, hole["z"] + hole["h"], hole["w"] * 0.5
    spot = lambda u, z: face.at(hole["at"] + u, z, away)  # noqa: E731

    for pane in range(4):
        left, right = -half + half * pane / 2.0, -half + half * (pane + 1) / 2.0

        for row in range(2):
            low, top = hole["z"] + hole["h"] * row / 2.0, hole["z"] + hole["h"] * (row + 1) / 2.0
            ring = [spot(left, low), spot(right, low), spot(right, top), spot(left, top)]
            color = PETALS[(pane + row * 2 + bay) % len(PETALS)]
            mesh.polygon("color_glass", ring, color)
            mesh.polygon("color_glass", ring[::-1], color)

    for part in range(6):
        ring = [spot(0.0, high)] + [spot(half * math.cos(turn), high + hole["arch"] * math.sin(turn)) for turn in (math.pi * part / 6.0, math.pi * (part + 1) / 6.0)]
        color = PETALS[(part + bay) % len(PETALS)]
        mesh.polygon("color_glass", ring, color)
        mesh.polygon("color_glass", ring[::-1], color)

    if mesh.detail:
        for part in range(7):
            turn = math.pi * part / 6.0
            mesh.beam(spot(0.0, high), spot(half * math.cos(turn), high + hole["arch"] * math.sin(turn)), 0.07, 0.07, IRON, face.out, "iron", 0.015)

        for part in range(1, 4):
            mesh.beam(spot(-half + half * part / 2.0, hole["z"]), spot(-half + half * part / 2.0, high), 0.07, 0.07, IRON, face.out, "iron", 0.015)

        for z in (hole["z"] + hole["h"] * 0.5, high):
            mesh.beam(spot(-half, z), spot(half, z), 0.08, 0.08, IRON, face.out, "iron", 0.015)


def gallery(mesh: Mesh) -> list:
    """The iron walk half way up, with a lamp over each rib."""
    reach, parts, lamps = radius_at(GALLERY), 36 if mesh.detail else 18, []
    mesh.lathe("stone", (0, 0, 0), [(reach - 0.1, GALLERY - 1.0), (reach + 0.35, GALLERY - 0.55), (reach + 1.35, GALLERY - 0.12), (reach + 1.4, GALLERY), (reach - 0.5, GALLERY)], parts, STONE[2], False)

    for part in range(parts):
        turn = math.tau * part / parts
        foot = way(turn) * (reach + 1.25) + UP * GALLERY
        after = way(math.tau * (part + 1) / parts) * (reach + 1.25) + UP * GALLERY

        for z, thick in ((1.05, 0.09), (0.55, 0.05), (0.15, 0.05)) if mesh.detail else ((0.95, 0.16),):
            mesh.beam(foot + UP * z, after + UP * z, thick, thick, IRON * 1.2, key="iron", bevel=0.01)

        if mesh.detail:
            mesh.beam(foot, foot + UP * 1.1, 0.06, 0.06, IRON, way(turn), "iron", 0.01)
            half = (foot + after) * 0.5
            mesh.lathe("ware", half + UP * 0.8, [(0.0, -0.15), (0.13, 0.0), (0.0, 0.15)], 6, GILT)

    for bay in range(0, BAYS, 2):
        spot = way(turn_of(bay + 0.5)) * (reach + 1.25) + UP * (GALLERY + 1.0)
        mesh.beam(spot, spot + UP * 1.3, 0.09, 0.09, IRON, way(turn_of(bay)), "iron", 0.015)
        lamps.append(h.lantern(mesh, spot + UP * 1.75))

    return lamps


def crown(mesh: Mesh) -> None:
    """A flower of blown glass round the mouth."""
    mesh.lathe("stone", (0, 0, 0), [(3.2, 33.6), (3.75, 34.0), (3.95, 34.5), (3.75, 35.0), (2.7, 35.0), (2.6, 33.0)], 24, STONE[2])
    mesh.lathe("ware", (0, 0, 0), [(3.55, 35.0), (3.85, 35.2), (3.55, 35.42)], 24, GILT)

    for ring, (count, tall, lean, wide, shift) in enumerate(((9, 7.2, 1.5, 1.45, 0.0), (9, 4.3, 3.0, 1.35, 0.5))):
        for number in range(count):
            turn = math.tau * (number + shift) / count
            out, side = way(turn), way(turn + math.pi / 2)
            rows, columns = (11, 5) if mesh.detail else (5, 3)
            grid, tone = [], []
            base, tip = PETALS[(number + ring * 2) % len(PETALS)], PETALS[(number + ring * 2 + 2) % len(PETALS)]

            for row in range(rows):
                share = row / (rows - 1)
                height = 34.9 + tall * math.sin(share * math.pi * 0.52)
                reach = 3.1 + lean * share**1.9 + 0.55 * math.sin(math.pi * share)
                breadth = wide * (math.sin(math.pi * min(1.0, 0.16 + share * 0.84)) ** 0.75) + 0.02

                for column in range(columns):
                    across = column / (columns - 1) * 2.0 - 1.0
                    cup = 0.35 * breadth * across**2
                    grid.append(out * (reach - cup) + side * across * breadth + UP * height)
                    tone.append((base + (tip - base) * smooth_step(0.2, 1.0, share)) * (1.0 + 0.25 * share))

            mesh.sheet("color_glass", np.array(grid).reshape(rows, columns, 3), np.array(tone), both=True)
            spine = [np.array(grid[row * columns + columns // 2]) + out * 0.03 for row in range(rows)]
            mesh.tube("iron", spine, 0.055 if mesh.detail else 0.09, GILT * 0.8, 5)


def furnace(mesh: Mesh) -> dict:
    """The fire in the middle: a brick dome with eight mouths, its hood, and a bell of glass hung over it."""
    mouths, reach = [], 3.1
    mesh.lathe("stone", (0, 0, 0), [(4.0, -0.1), (4.0, 0.35), (3.5, 0.4), (3.3, 0.9)], 16, STONE[1], False)

    for number in range(8):
        turn = math.tau * number / 8 + math.pi / 8
        out = way(turn)
        along = np.cross(UP, out)
        half = reach * math.tan(math.pi / 8)
        hole = {"at": half, "z": 1.0, "w": 1.0, "h": 0.35, "arch": 0.5, "steps": 6}
        face = h.Wall(mesh, out * reach - along * half, along, half * 2.0, 2.9, [hole], 0.3)
        face.stones(BRICK, 0.28, (0.35, 0.65), 0.04, mortar=srgb("6F4A3C"))
        face.surround(face.openings[0], STONE, 0.2, 0.08)
        face.reveal(face.openings[0], 0.5, "stone", srgb("7A3A26"))
        mesh.polygon("ember", [face.at(u, z, -0.45) for u, z in face.outline(face.openings[0])][::-1], HOT * 1.3)
        mesh.block("stone", face.at(half, 0.92, 0.22), (1.5, 0.5, 0.14), mesh.tone(STONE[2]), 0.03, [along, -out, UP])
        mouths.append(face.at(half, 1.35, 0.5))

    mesh.lathe("stone", (0, 0, 0), [(3.45, 2.85), (3.4, 3.15), (3.05, 3.6), (2.3, 4.3), (1.35, 4.8), (1.1, 5.0)], 24, BRICK[1])
    mesh.lathe("iron", (0, 0, 0), [(1.2, 4.9), (1.25, 5.3), (0.75, 6.2), (0.7, 12.0), (0.95, 12.4), (0.95, 12.7)], 14, IRON * 1.5)

    for z in (6.4, 8.2, 10.0):
        mesh.lathe("ware", (0, 0, z), [(0.76, -0.08), (0.86, 0.0), (0.76, 0.08)], 14, GILT * 0.8)

    mesh.solid([(way(math.tau * step / 12) * radius + UP * z) for step in range(12) for radius, z in ((4.0, -0.2), (3.4, 3.1), (1.2, 5.0))])

    return {"mouths": mouths}


def workplace(mesh: Mesh) -> dict:
    """What stands round the fire: benches with irons, marvers, bins of cullet, shelves of what was made, and the glass
    hung from the wall."""
    found = {"benches": [], "marvers": []}

    if not mesh.detail:
        return found

    for number in range(8):
        turn = math.tau * number / 8

        if number % 2:  # a blower's bench, its arms toward the fire
            mesh.place(*(way(turn) * 7.6)[:2], 0.0, math.degrees(turn) + 90.0)
            mesh.block("wood", (0, 0, 0.55), (1.5, 0.5, 0.09), mesh.tone(PALE_TIMBER), 0.02)

            for x in (-0.68, 0.68):
                mesh.block("wood", (x, 0.25, 0.8), (0.1, 1.3, 0.09), mesh.tone(TIMBER), 0.02)
                mesh.block("wood", (x, -0.2, 0.36), (0.1, 0.1, 0.8), mesh.tone(TIMBER), 0.015)
                mesh.block("wood", (x, 0.8, 0.38), (0.1, 0.1, 0.8), mesh.tone(TIMBER), 0.015)

            mesh.tube("iron", [(-1.0, 0.55, 0.88), (0.9, 0.62, 0.88)], 0.02, IRON * 1.6, 6)
            mesh.lathe("color_glass", (1.02, 0.63, 0.88), [(0.0, -0.17), (0.13, -0.1), (0.17, 0.0), (0.12, 0.12), (0.0, 0.18)], 10, HOT)
            mesh.lathe("wood", (-1.15, -0.1, 0.0), [(0.22, 0.0), (0.27, 0.5), (0.24, 0.5), (0.22, 0.42), (0.0, 0.42)], 10, TIMBER)
            mesh.solid_box((-0.8, -0.35, -0.1), (0.8, 0.85, 0.9))
            found["benches"].append(mesh.world((0.0, -0.75, 0.0)))
        else:  # a marver: the iron table where the glass is rolled
            mesh.place(*(way(turn) * 6.6)[:2], 0.0, math.degrees(turn) + 90.0)
            mesh.block("iron", (0, 0, 0.78), (1.5, 0.8, 0.09), IRON * 1.7, 0.02)

            for x in (-0.6, 0.6):
                for y in (-0.28, 0.28):
                    mesh.block("wood", (x, y, 0.36), (0.12, 0.12, 0.76), mesh.tone(TIMBER), 0.015)

            for step in range(4):
                bottle(mesh, (-0.5 + step * 0.32, mesh.random.uniform(-0.2, 0.2), 0.83), 0.8, step + number)

            mesh.solid_box((-0.75, -0.4, -0.1), (0.75, 0.4, 0.85))
            found["marvers"].append(mesh.world((0.0, 1.0, 0.0)))

    for bay in (1, 2, 4, 5, 7, 8, 10, 11):  # shelves under the windows
        mesh.place(*(way(turn_of(bay)) * (FOOT - THICK - 0.4))[:2], 0.0, math.degrees(turn_of(bay)) - 90.0)

        for z in (0.35, 0.95):
            mesh.block("wood", (0, 0, z), (4.4, 0.55, 0.07), mesh.tone(PALE_TIMBER), 0.015)

            for step in range(11):
                bottle(mesh, (-2.0 + step * 0.4, mesh.random.uniform(-0.1, 0.1), z + 0.04), mesh.random.uniform(0.7, 1.15), step + bay)

        for x in (-2.15, 0.0, 2.15):
            mesh.block("wood", (x, 0, 0.5), (0.1, 0.55, 1.0), mesh.tone(TIMBER), 0.015)

        mesh.solid_box((-2.2, -0.3, -0.1), (2.2, 0.3, 1.2))

    for bay in (1, 4, 7, 10):  # bins of broken glass, to be melted again
        mesh.place(*(way(turn_of(bay + 0.5)) * 10.6)[:2], 0.0, 30.0 * bay)
        mesh.lathe("wood", (0, 0, 0), [(0.62, 0.0), (0.74, 0.45), (0.7, 0.9), (0.62, 0.9), (0.6, 0.66), (0.0, 0.66)], 12, PALE_TIMBER)

        for _ in range(26):
            spot = np.array([mesh.random.uniform(-0.4, 0.4), mesh.random.uniform(-0.4, 0.4), 0.72 + mesh.random.uniform(0, 0.12)])
            mesh.block("color_glass", spot, (0.16, 0.1, 0.05), mesh.random.choice(PETALS), 0.01, np.linalg.qr(np.random.default_rng(mesh.random.randrange(9999)).normal(size=(3, 3)))[0])

        mesh.solid_box((-0.6, -0.6, -0.1), (0.6, 0.6, 0.9))

    mesh.place(0.0, 0.0, 0.0)

    for number in range(36):  # floats of every colour on ropes, in rings up the inside
        ring, turn = number % 3, math.tau * number / 36 + 0.09 * (number % 3)
        z = (6.6, 9.4, 12.2)[ring] - mesh.random.uniform(0.0, 0.8)
        reach = radius_at((8.8, 12.4, 16.0)[ring]) - (1.6, 1.4, 1.2)[ring]
        spot, size = way(turn) * reach + UP * z, mesh.random.uniform(0.24, 0.42)
        mesh.tube("straw", [spot + UP * size, spot + UP * 3.4 + way(turn) * 0.75], 0.018, srgb("B79A66"), 4)
        mesh.lathe("color_glass", spot, [(size * math.cos(lean), size * math.sin(lean)) for lean in np.linspace(-math.pi / 2, math.pi / 2, 7)], 12, PETALS[number % len(PETALS)])

    return found


def bottle(mesh: Mesh, foot, size: float, number: int) -> None:
    shapes = (
        [(0.09, 0.0), (0.1, 0.14), (0.035, 0.24), (0.03, 0.34), (0.045, 0.36)],
        [(0.05, 0.0), (0.12, 0.09), (0.11, 0.2), (0.04, 0.27), (0.07, 0.34)],
        [(0.07, 0.0), (0.03, 0.05), (0.03, 0.13), (0.1, 0.2), (0.11, 0.32)],
    )
    mesh.lathe("color_glass", foot, [(radius * size, z * size) for radius, z in shapes[number % 3]], 7, PETALS[number % len(PETALS)])


def cone(mesh: Mesh) -> dict:
    arcade(mesh)
    bricks(mesh)
    eyes(mesh)
    lamps = gallery(mesh)
    crown(mesh)
    inside = [(FOOT - THICK - 0.4, ARCADE + 1.1), (radius_at(8.0) - 0.7, 8.0)] + [(radius_at(z) - 0.7, z) for z in np.linspace(9.0, 33.4, 14 if mesh.detail else 5)]
    rows = np.array([[way(turn) * reach + UP * z for turn in np.linspace(0, math.tau, 37 if mesh.detail else 13)] for reach, z in inside])
    points = rows.reshape(-1, 3)
    soot = smooth_step(8.0, 30.0, points[:, 2])
    mesh.sheet("stone", rows, BRICK[3] * (0.95 - 0.6 * soot)[:, None] * (0.85 + 0.3 * noise(points, 1.4, 4))[:, None], flip=True)
    floor(mesh)
    found = {**furnace(mesh), **workplace(mesh), "lamps": lamps, "smoke": [(0.0, 0.0, 35.5)]}
    bodies(mesh)

    for bay in DOORS[:2] + DOORS[3:]:  # two lamps beside each way in
        half = FOOT * math.tan(math.pi / BAYS)
        out = way(turn_of(bay))
        along = np.cross(UP, out)
        face = h.Wall(mesh, out * FOOT - along * half, along, half * 2.0, ARCADE)

        for u in (half - 2.75, half + 2.75):
            found["lamps"].append(h.bracket_lamp(mesh, face, u, 3.5))

    return found


def floor(mesh: Mesh) -> None:
    reach = FOOT - THICK + 0.1
    rings = [0.0, 4.1, 5.6, 7.2, 8.8, 10.4, 12.0, reach + 0.4]

    if mesh.detail:
        for low, high in zip(rings[1:], rings[2:]):
            count = max(10, round(math.tau * high / 1.5))

            for part in range(count):
                turns = [math.tau * (part + side) / count for side in (0.01, 0.99)]
                corners = [way(turns[0]) * (low + 0.02), way(turns[0]) * (high - 0.02), way(turns[1]) * (high - 0.02), way(turns[1]) * (low + 0.02)]
                mesh.stud("paving", [corner + UP * 0.03 for corner in corners], UP, 0.03, 0.03, mesh.tone(mesh.random.choice(STONE) * 0.8, 0.1))

    disc = [way(math.tau * step / 24) * (reach + 1.0) for step in range(24)]
    mesh.polygon("paving", [spot + UP * 0.025 for spot in disc], srgb("7B6B58"))
    points = [(0.0, 0.0, 0.06)] + [tuple(spot + UP * 0.06) for spot in disc]
    mesh.ground("Stone", points, [(0, step + 1, (step + 1) % 24 + 1) for step in range(24)])


def bodies(mesh: Mesh) -> None:
    if not mesh.detail:
        return

    half = FOOT * math.tan(math.pi / BAYS)

    for bay in range(BAYS):
        out = way(turn_of(bay))
        along = np.cross(UP, out)
        spot = lambda u, z, deep: tuple(out * (FOOT - deep) + along * u + UP * z)  # noqa: E731
        spans = ((-half - 0.3, -1.95, -0.5, ARCADE), (1.95, half + 0.3, -0.5, ARCADE), (-1.95, 1.95, 4.0, ARCADE)) if bay in DOORS else ((-half - 0.3, half + 0.3, -0.5, ARCADE),)

        for left, right, low, high in spans:
            mesh.solid([spot(u, z, deep) for u in (left, right) for z in (low, high) for deep in (0.0, THICK)])

        first, second = turn_of(bay - 0.5), turn_of(bay + 0.5)

        for low, high in ((ARCADE, 13.0), (13.0, GALLERY), (GALLERY, HIGH[1] + 1.0)):
            corners = []

            for z in (low, high):
                reach = (FOOT + 0.7 if z == ARCADE else radius_at(min(max(z, LOW[1]), HIGH[1]))) + 0.1
                corners += [way(turn) * (reach - deep) + UP * z for turn in (first, second) for deep in (0.0, 0.8)]

            mesh.solid(corners)


def lehr(mesh: Mesh) -> dict:
    """The long hall behind the cone, where what was blown cools for three days: low walls, a roof half glass, and the
    slow iron table that carries the glass from the heat to the door."""
    wide, start, end, eave = 10.4, 12.9, 28.2, 4.4
    half, long = wide * 0.5, end - start
    rise = 4.2
    gable = [(0.0, eave), (0.9, eave), (0.9, eave + 1.1), (2.1, eave + 1.1), (2.1, eave + 2.3), (3.3, eave + 2.3), (3.3, eave + 3.5), (4.3, eave + 3.5), (4.3, eave + 5.0), (6.1, eave + 5.0), (6.1, eave + 3.5), (7.1, eave + 3.5), (7.1, eave + 2.3), (8.3, eave + 2.3), (8.3, eave + 1.1), (9.5, eave + 1.1), (9.5, eave), (wide, eave)]
    gable = [(u + 0.002 * step, z) for step, (u, z) in enumerate(gable)]
    door = {"at": half, "z": 0.0, "w": 3.0, "h": 2.4, "arch": 1.4, "steps": 10}
    rose = {"at": half, "z": 5.5, "w": 2.0, "h": 0.6, "arch": 1.0, "steps": 8}
    front = h.Wall(mesh, (half, end, 0.0), (-1, 0, 0), wide, gable, [door, rose], -0.5)
    front.stones(BRICK, 0.4, (0.55, 1.0), 0.045, mortar=srgb("6F4A3C"))
    front.reveal(front.openings[0], 0.6, "stone", STONE[1])
    front.reveal(front.openings[1], 0.35, "stone", STONE[1])

    for hole in front.openings:
        front.surround(hole, STONE, 0.34, 0.12)

    fan(mesh, front, front.openings[1], 3)
    back = h.Wall(mesh, (-half + 0.5, end - 0.6, 0.0), (1, 0, 0), wide - 1.0, [(0.0, eave), (half - 0.5, eave + rise), (wide - 1.0, eave)], [{**door, "at": half - 0.5}, {**rose, "at": half - 0.5}], -0.2)
    back.plane("stone", BRICK[3] * 0.9, 0.0, 1.4)

    for step in range(1, len(gable) - 1, 2):  # a cap on every step
        low, high = gable[step], gable[step + 1]

        if abs(low[1] - high[1]) < 0.01 or step >= len(gable) - 2:
            continue

    for left, right, z in ((0.0, 0.9, 0.0), (0.9, 2.1, 1.1), (2.1, 3.3, 2.3), (3.3, 4.3, 3.5), (4.3, 6.1, 5.0), (6.1, 7.1, 3.5), (7.1, 8.3, 2.3), (8.3, 9.5, 1.1), (9.5, 10.4, 0.0)):
        mesh.block("stone", front.at((left + right) * 0.5, eave + z + 0.08, -0.25), (right - left + 0.16, 0.75, 0.2), mesh.tone(STONE[2], 0.05), 0.05, [front.along, -front.out, UP])

    mesh.lathe("color_glass", front.at(half, eave + 5.65, -0.25), [(0.0, -0.45), (0.3, -0.3), (0.42, 0.0), (0.26, 0.35), (0.0, 0.6)], 10, PETALS[3])

    for side in (-1.0, 1.0):
        origin = (side * half, start if side > 0 else end, 0.0)
        holes = [{"at": long * (step + 0.5) / 4.0, "z": 1.5, "w": 2.1, "h": 0.8, "arch": 1.0, "steps": 8} for step in range(4)]
        face = h.Wall(mesh, origin, (0, side, 0), long, eave, holes, -0.5)
        face.stones(BRICK, 0.4, (0.55, 1.0), 0.045, mortar=srgb("6F4A3C"))
        inner = h.Wall(mesh, (side * (half - 0.5), end if side > 0 else start, 0.0), (0, -side, 0), long, eave, [{**hole, "at": long - hole["at"]} for hole in holes], -0.2)
        inner.plane("stone", BRICK[3] * 0.9, 0.0, 1.4)

        for number, hole in enumerate(face.openings):
            face.reveal(hole, 0.5, "stone", STONE[1])
            face.surround(hole, STONE, 0.28, 0.1)
            fan(mesh, face, hole, number + 2)

        for step in range(5):  # a buttress between the windows
            mesh.block("stone", face.at(long * step / 4.0, 1.7, 0.25), (0.75, 0.7, 4.4), mesh.tone(STONE[4], 0.05), 0.08, [face.along, -face.out, UP])

        climb = np.array([-side * (half + 0.5), 0.0, rise + 0.45])
        slope = h.Slope(((half + 0.5) * side, (start + end - 0.6) * 0.5, eave - 0.4), (0, side, 0), climb, float(np.linalg.norm(climb)), lambda share: -(long - 0.6) * 0.5, lambda share: (long - 0.6) * 0.5, 0.0, 0.08)
        lower = h.Slope(slope.origin, slope.along, climb * 0.46, slope.length * 0.46, slope.left, slope.right, 0.0, 0.08)
        lower.deck(mesh, TILES["teal"][1] * (0.5 if mesh.detail else 0.95), TIMBER)
        lower.tiles(mesh, TILES["teal"], 0.44, 0.4)

        for pane in range(12 if mesh.detail else 1):  # the upper half is glass
            count = 12 if mesh.detail else 1
            low = slope.left(0) + (long - 0.6) * pane / count
            high = slope.left(0) + (long - 0.6) * (pane + 1) / count
            ring = [slope.at(low, 0.45), slope.at(high, 0.45), slope.at(high, 1.0), slope.at(low, 1.0)]
            tint = PETALS[(pane * 2 + 3) % len(PETALS)] * 0.35 + np.array([0.8, 0.93, 0.9]) * 0.65
            mesh.polygon("color_glass", ring, tint)
            mesh.polygon("color_glass", ring[::-1], tint)

            if mesh.detail:
                mesh.beam(ring[0], ring[3], 0.09, 0.09, IRON * 1.2, slope.out, "iron", 0.015)

        mesh.beam(slope.at(slope.left(0), 0.45), slope.at(slope.right(0), 0.45), 0.16, 0.14, STONE[2], slope.out, "stone", 0.03)

        if mesh.detail:
            mesh.solid([face.at(u, z, away) for u in (0.0, long) for z in (-0.5, eave) for away in (0.0, -0.5)])
            mesh.solid([slope.at(s, share, away) for s in (slope.left(0), slope.right(0)) for share in (0.0, 1.0) for away in (0.0, -0.3)])

    mesh.beam((0, start, eave + rise + 0.08), (0, end - 0.6, eave + rise + 0.08), 0.3, 0.22, GILT * 0.7, key="ware", bevel=0.05)
    found = {"lamps": [h.bracket_lamp(mesh, front, half - 2.4, 3.3), h.bracket_lamp(mesh, front, half + 2.4, 3.3)], "glow": [(0.0, start + 3.5, 3.4), (0.0, end - 4.5, 3.4)]}

    if mesh.detail:
        cooling(mesh, start, end)

        for left, right, low, high in ((0.0, half - 1.5, -0.5, eave), (half + 1.5, wide, -0.5, eave), (half - 1.5, half + 1.5, 3.8, eave), (1.2, wide - 1.2, eave, eave + 2.3), (3.3, wide - 3.3, eave + 2.3, eave + 5.0)):
            mesh.solid([front.at(u, z, away) for u in (left, right) for z in (low, high) for away in (0.0, -0.6)])

        corners = [(-half + 0.4, start - 1.2, 0.05), (half - 0.4, start - 1.2, 0.05), (half - 0.4, end + 0.1, 0.05), (-half + 0.4, end + 0.1, 0.05)]
        mesh.polygon("paving", corners, srgb("8A7A64"))
        mesh.ground("Stone", corners, [(0, 1, 2), (0, 2, 3)])

    return found


def cooling(mesh: Mesh, start: float, end: float) -> None:
    """The iron table down the middle and what lies on it, hot at the south end and clear at the north."""
    low, high = start + 2.4, end - 4.2
    mesh.block("iron", (0.0, (low + high) * 0.5, 0.82), (1.9, high - low, 0.1), IRON * 1.6, 0.03)
    count = 11

    for step in range(count):
        y = low + (high - low) * (step + 0.5) / count
        mesh.tube("iron", [(-1.05, y, 0.72), (1.05, y, 0.72)], 0.1, IRON * 1.3, 8)

        for x in (-0.8, 0.8):
            mesh.block("iron", (x, y, 0.32), (0.12, 0.12, 0.72), IRON, 0.02)

        heat = max(0.0, 1.0 - step / 5.0)

        for part in range(3):
            tone = PETALS[(step + part) % len(PETALS)]
            size = mesh.random.uniform(0.9, 1.5)
            spot = (-0.55 + part * 0.55, y + mesh.random.uniform(-0.2, 0.2), 0.87)
            shape = [(0.09, 0.0), (0.17, 0.12), (0.16, 0.28), (0.06, 0.4), (0.1, 0.5)] if (step + part) % 2 else [(0.05, 0.0), (0.05, 0.1), (0.2, 0.22), (0.24, 0.4)]
            mesh.lathe("color_glass", spot, [(radius * size, z * size) for radius, z in shape], 9, tone + (HOT - tone) * heat)

    mesh.solid_box((-1.0, low, -0.1), (1.0, high, 1.1))

    for side in (-1.0, 1.0):
        for step in range(4):
            y = start + 2.6 + step * 3.0
            mesh.block("wood", (side * 4.2, y, 0.45), (0.9, 1.1, 0.8), mesh.tone(PALE_TIMBER), 0.03)
            mesh.leaves((side * 4.2, y, 0.9), (0.42, 0.5, 0.1), 40, [srgb("D9B864"), srgb("C9A24C")], 0.2, 0.0, "straw")

            for part in range(3):
                bottle(mesh, (side * 4.2 + mesh.random.uniform(-0.25, 0.25), y - 0.3 + part * 0.3, 0.86), 1.2, step + part)

            mesh.solid_box((side * 4.2 - 0.45, y - 0.55, -0.1), (side * 4.2 + 0.45, y + 0.55, 1.0))


PIECES = {"cone": cone, "lehr": lehr}
