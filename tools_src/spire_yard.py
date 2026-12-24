"""What stands round the houses of Spirewick: the pale city wall in runs, its towers and its four gates, the wisteria walk,
the rows of lavender, the stalls of candles and of flowers, the pond with its lilies. Front along x, facing -y, ground at
z = 0. Numbers are Claude's, the owner chose none."""

import math

import numpy as np

import anchor_wall
import haven_house as h
import haven_works as works
from haven_house import GREENS, TIMBER, UP, Wall, srgb
from haven_mesh import Mesh, unit
from spire_homes import BLOOMS, ROSES
from spire_tower import GOLD, JOINT, LILAC, LIME, SLATE, WAX, frame, on

RUN, THICK, HIGH = 12.0, 1.7, 6.6  # one run of the city wall
GATE_WIDE, GATE_TOWER, GATE_AT = 9.0, 3.0, 7.3
CANVAS = (srgb("EDE3CF"), srgb("8C6F9C"))
FLOWERS = [srgb(tone) for tone in ("E5566D", "F2C14E", "F7F1E3", "B79AD6", "F08A5D", "7FA6DB")]


def merlon_row(mesh: Mesh, start: float, end: float, y: float, z: float) -> None:
    count = max(1, round((end - start) / 1.7))

    for number in range(count):
        x = start + (end - start) * (number + 0.5) / count
        mesh.block("stone", (x, y, z + 0.5), (1.02, 0.5, 1.0), mesh.tone(mesh.random.choice(LIME), 0.06), 0.05)
        mesh.block("stone", (x, y, z + 1.06), (1.16, 0.64, 0.14), mesh.tone(LILAC[2], 0.05), 0.04)


def wall_run(mesh: Mesh) -> dict:
    half = RUN * 0.5 + 0.05
    colors = (LIME, LILAC)

    for facing in (1, -1):
        face = Wall(mesh, (-half * facing, -THICK * 0.5 * facing, 0.0), (facing, 0, 0), half * 2, HIGH, [], -1.2)
        face.stones(LIME, 0.56, (0.6, 1.3), 0.06, mortar=JOINT)

    mesh.block("paving", (0, 0, HIGH - 0.05), (half * 2, THICK + 0.1, 0.24), LIME[1], 0.04)

    for z, tone in ((1.6, colors[1][2]), (HIGH - 0.35, colors[0][2])):
        for facing in (1, -1):
            mesh.block("stone", (0, -facing * (THICK * 0.5 + 0.04), z), (half * 2, 0.24, 0.26), mesh.tone(tone, 0.05), 0.05)

    merlon_row(mesh, -half, half, -THICK * 0.5 + 0.2, HIGH)

    for x in (-3.0, 3.0):  # buttresses with a sloped cap
        for facing in (1, -1):
            y = -facing * (THICK * 0.5 + 0.3)
            mesh.block("stone", (x, y, 1.5), (0.95, 0.85, 5.2), mesh.tone(LIME[1], 0.06), 0.08)
            mesh.block("stone", (x, y - facing * -0.1, 4.3), (0.85, 0.6, 1.1), mesh.tone(LILAC[1], 0.06), 0.16)

    if mesh.detail:
        for _ in range(5):  # moss roses that found a crack
            x = mesh.random.uniform(-5.4, 5.4)
            mesh.leaves((x, -THICK * 0.5 - 0.08, mesh.random.uniform(0.2, 5.6)), (0.5, 0.12, 0.4), 46, GREENS + ROSES[:2], 0.13, 0.3)

    mesh.solid_box((-half, -THICK * 0.5, -1.2), (half, THICK * 0.5, HIGH + 1.0))

    return {}


def wall_tower(mesh: Mesh) -> dict:
    reach, tall = 3.1, 10.2
    slit = {"at": reach * math.tan(math.pi / 12), "z": 7.4, "w": 0.7, "h": 1.0, "arch": 0.35, "steps": 5}
    faces = works.drum(mesh, 0, 0, reach, -1.2, tall, 12, LIME, 0.56, {side: [slit] for side in range(0, 12, 2)})

    for face in faces:
        for opening in face.openings:
            face.reveal(opening, 0.2, "stone", LILAC[1])
            face.window(opening, 0.2, panes=(1, 3))
            face.surround(opening, LILAC, 0.2, 0.08)

    for z, tone, deep in ((1.6, LILAC[2], 0.26), (6.7, LIME[2], 0.26), (tall - 0.2, LILAC[2], 0.5)):
        works.ring_course(mesh, 0, 0, reach + 0.05, z, 0.3, deep, 12, tone)

    h.cone_roof(mesh, (0, 0, tall), reach + 0.85, 7.4, SLATE, 14 if mesh.detail else 10, 0.3)
    mesh.solid([(reach * math.cos(turn), reach * math.sin(turn), z) for turn in np.linspace(0, math.tau, 13)[:-1] for z in (-1.2, tall)])
    mesh.solid([((reach + 0.8) * math.cos(turn), (reach + 0.8) * math.sin(turn), tall) for turn in np.linspace(0, math.tau, 9)[:-1]] + [(0, 0, tall + 7.4)])

    return {}


def wall_gate(mesh: Mesh) -> dict:
    """Two towers and a steep roof over one wide arch; a round window of coloured glass looks down the road."""
    deep, eave, half = 4.2, 11.6, GATE_AT
    arch = {"at": half, "z": 0.0, "w": GATE_WIDE, "h": 3.4, "arch": 3.7, "steps": 18, "kind": "arch"}
    rose = {"at": half, "z": 8.35, "w": 1.5, "h": 0.75, "arch": 0.75, "steps": 10, "kind": "rose"}
    lamps = []

    for facing in (1, -1):
        face = Wall(mesh, (-half * facing, -deep * 0.5 * facing, 0.0), (facing, 0, 0), half * 2, eave, [arch, rose], -1.0)
        face.stones(LIME, 0.52, (0.6, 1.2), 0.06, mortar=JOINT)
        face.surround(face.openings[0], LILAC, 0.55, 0.18)
        face.surround(face.openings[1], LILAC, 0.3, 0.12)
        face.reveal(face.openings[0], deep * 0.5 + 0.02, "stone", LIME[1])
        disc = [face.at(half + 0.75 * math.cos(turn), 9.1 + 0.75 * math.sin(turn), -0.14) for turn in np.linspace(0, math.tau, 15)[:-1]]
        mesh.polygon("spire_glass", disc, (0.0, 0.2, 0.5), [(0.5 + 0.5 * math.cos(turn), 0.5 - 0.5 * math.sin(turn)) for turn in np.linspace(0, math.tau, 15)[:-1]])

        for side in (-1, 1):
            if mesh.detail:
                lamps.append(h.bracket_lamp(mesh, face, half + side * 4.75, 4.2))

            top = face.at(half + side * 2.7, 9.9, 0.1)
            cloth = np.array([[top + face.along * (u - 0.5) * 1.15 - UP * 2.3 * v * (1.0 - 0.16 * abs(u - 0.5) * 2 * (v == 1.0)) + face.out * (0.06 + 0.05 * math.sin(v * 7 + u * 2) * v) for u in np.linspace(0, 1, 5)] for v in np.linspace(0, 1, 7)])
            mesh.sheet("cloth", cloth, np.array([GOLD if column in (0, 4) or row == 6 else srgb("6B4C86") for row in range(7) for column in range(5)]), both=True)

    h.gable_roof(mesh, (0, 0), (1, 0), half * 2 - 1.0, deep, eave, 5.0, SLATE, 0.55, 0.1, 0.0)

    for side in (-1, 1):
        x, tall = side * half, 13.8
        slit = {"at": GATE_TOWER * math.tan(math.pi / 12), "z": 8.0, "w": 0.7, "h": 1.1, "arch": 0.35, "steps": 5}
        low = {**slit, "z": 3.4}
        faces = works.drum(mesh, x, 0, GATE_TOWER, -1.0, tall, 12, LIME, 0.54, {spot: [slit if spot % 2 else low] for spot in (1, 3, 5, 7, 9, 11, 2, 10)})

        for face in faces:
            for opening in face.openings:
                face.reveal(opening, 0.2, "stone", LILAC[1])
                face.window(opening, 0.2, panes=(1, 3))
                face.surround(opening, LILAC, 0.2, 0.08)

        for z, tone, wide in ((1.6, LILAC[2], 0.3), (6.6, LIME[2], 0.28), (tall - 0.2, LILAC[2], 0.55)):
            works.ring_course(mesh, x, 0, GATE_TOWER + 0.05, z, 0.32, wide, 12, tone)

        h.cone_roof(mesh, (x, 0, tall), GATE_TOWER + 0.9, 9.2, SLATE, 14 if mesh.detail else 10, 0.35)
        mesh.solid([(x + (GATE_TOWER - 0.1) * math.cos(turn), (GATE_TOWER - 0.1) * math.sin(turn), z) for turn in np.linspace(0, math.tau, 13)[:-1] for z in (-1.0, tall + 5.0)])

    mesh.solid_box((-half, -deep * 0.5, 7.2), (half, deep * 0.5, eave + 2.0))

    if mesh.detail:
        lamps.append(h.lantern(mesh, (0, 0, 6.6)))
        mesh.tube("iron", [(0, 0, 7.1), (0, 0, 6.55)], 0.03, h.IRON, 4)

    return {"lamps": lamps}


def pergola(mesh: Mesh) -> dict:
    """Four metres of the wisteria walk: y runs along the path."""
    for side in (-1, 1):
        for y in (-1.6, 1.6):
            mesh.lathe("stone", (side * 1.95, y, -0.3), [(0.3, 0.0), (0.3, 0.55), (0.2, 0.7), (0.17, 2.75), (0.27, 2.9), (0.27, 3.05)], 10 if mesh.detail else 6, LILAC[2])
            mesh.solid_box((side * 1.95 - 0.2, y - 0.2, -0.3), (side * 1.95 + 0.2, y + 0.2, 2.8))

        mesh.beam((side * 1.95, -2.1, 2.86), (side * 1.95, 2.1, 2.86), 0.2, 0.2, h.PALE_TIMBER * 0.8)

    for step in range(7):
        y = -1.8 + step * 0.6
        mesh.beam((-2.5, y, 3.05), (2.5, y, 3.05), 0.1, 0.16, mesh.tone(h.PALE_TIMBER * 0.8))

    for _ in range(9):
        spot = (mesh.random.uniform(-2.0, 2.0), mesh.random.uniform(-1.7, 1.7), 3.24)
        mesh.leaves(spot, (1.0, 0.9, 0.2), 130, GREENS, 0.17, 0.2)

    for _ in range(64 if mesh.detail else 16):  # the hanging clusters, pale at the top
        x, y, long = mesh.random.uniform(-2.2, 2.2), mesh.random.uniform(-2.0, 2.0), mesh.random.uniform(0.45, 1.05)
        long *= 0.55 if abs(x) < 1.1 else 1.0

        for part in range(4 if mesh.detail else 1):
            share = part / 3.0
            mesh.leaves((x, y, 3.0 - long * share), (0.13 * (1.15 - share), 0.13 * (1.15 - share), long * 0.2), 9, [BLOOMS[1], BLOOMS[0], BLOOMS[2]][min(part, 2):min(part, 2) + 1], 0.11, 0.6)

    for side in (-1, 1):
        mesh.tube("wood", [(side * 1.75 + 0.1 * math.sin(z * 3), 1.6 + 0.12 * math.cos(z * 3), z) for z in np.linspace(-0.1, 3.0, 8)], 0.055, TIMBER * 0.7, 5)

    return {}


def lavender(mesh: Mesh) -> dict:
    """Five metres of one row."""
    count = 11 if mesh.detail else 5

    for step in range(count):
        x = -2.5 + 5.0 * (step + 0.5) / count
        wide = 0.34 if mesh.detail else 0.6
        mesh.leaves((x, 0, 0.2), (wide, 0.33, 0.22), 20, [srgb("7C8F6A"), srgb("93A57F")], 0.2, 1.4)
        mesh.leaves((x, 0, 0.46), (wide, 0.36, 0.2), 34, [srgb("7E62B0"), srgb("9A7FCB"), srgb("6B519C")], 0.17, 2.2)

    return {}


def stall(mesh: Mesh, kind: str) -> dict:
    """A market table under a striped awning; the seller stands behind, towards +y."""
    for x in (-1.45, 1.45):
        mesh.beam((x, -0.55, -0.2), (x, -0.55, 2.3), 0.09, 0.09, TIMBER)
        mesh.beam((x, 0.75, -0.2), (x, 0.75, 2.75), 0.09, 0.09, TIMBER)

    stripes = 11
    slope = np.array([[(-1.75 + 3.5 * u, 1.0 - 1.95 * v, 2.86 - 0.55 * v - 0.07 * math.sin(math.pi * v)) for u in np.linspace(0, 1, stripes + 1)] for v in np.linspace(0, 1, 5)])

    for stripe in range(stripes):
        tone = CANVAS[stripe % 2]
        mesh.sheet("cloth", slope[:, stripe:stripe + 2], tone, both=True)
        edge = slope[-1, stripe:stripe + 2]
        drop = np.array([edge, edge - UP * 0.15, edge - UP * 0.3])
        mesh.sheet("cloth", drop, tone, both=True)

    for level, y, z in ((0, -0.35, 0.82), (1, 0.12, 1.02)):
        for board in range(3):
            mesh.block("wood", (0, y + (board - 1) * 0.16, z), (2.9, 0.15, 0.05), mesh.tone(h.PALE_TIMBER), 0.012)

    mesh.block("cloth", (0, -0.62, 0.45), (2.86, 0.03, 0.78), CANVAS[1] * 0.9, 0.01)
    mesh.solid_box((-1.5, -0.65, 0.0), (1.5, 0.4, 1.05))
    lamps = []

    if kind == "candle":
        for index in range(46 if mesh.detail else 14):
            back = index % 2
            spot = np.array([mesh.random.uniform(-1.3, 1.3), (0.12 if back else -0.36) + mesh.random.uniform(-0.17, 0.17), 1.05 if back else 0.85])
            tall, wide = mesh.random.uniform(0.1, 0.42), mesh.random.uniform(0.03, 0.065)
            tone = [WAX, srgb("E6B35A"), srgb("B79AD6"), srgb("D98B8B"), srgb("9DBBA0")][mesh.random.randrange(5)]
            mesh.lathe("plaster", spot, [(wide * 1.1, 0.0), (wide, tall), (0.0, tall)], 7, tone)

            if index % 5 == 0:
                mesh.lathe("ember", spot + UP * tall, [(0.0, 0.0), (0.02, 0.03), (0.0, 0.1)], 5, srgb("FFC45E"))

        for x in np.linspace(-1.2, 1.2, 9):  # dipped pairs hung by the wick
            for side in (-0.05, 0.05):
                mesh.lathe("plaster", (x + side, 0.5, 1.75 + 0.05 * math.sin(x * 9)), [(0.0, 0.0), (0.028, 0.02), (0.022, 0.42), (0.0, 0.44)], 6, mesh.tone(WAX, 0.08))

        mesh.beam((-1.45, 0.5, 2.24), (1.45, 0.5, 2.24), 0.04, 0.04, TIMBER)
        lamps.append((0.0, -0.3, 1.35))
    else:
        for index in range(13):
            back = index % 2
            spot = np.array([-1.3 + 2.6 * index / 12.0, 0.14 if back else -0.36, 1.05 if back else 0.85])
            tone = FLOWERS[index % len(FLOWERS)]
            mesh.lathe("ware", spot, [(0.09, 0.0), (0.13, 0.2), (0.15, 0.22), (0.12, 0.23)], 9, srgb("B4694A") if index % 3 else srgb("6F87A8"))
            mesh.leaves(spot + UP * 0.32, (0.17, 0.17, 0.13), 26, GREENS, 0.13, 0.9)
            mesh.leaves(spot + UP * 0.44, (0.18, 0.18, 0.13), 34, [tone, tone * 0.85], 0.1, 0.4)

        for index in range(5):  # buckets of cut flowers at its foot
            spot = np.array([-1.35 + 0.68 * index, -0.95, 0.0])
            mesh.lathe("wood", spot, [(0.16, 0.0), (0.2, 0.34), (0.17, 0.34)], 9, h.PALE_TIMBER * 0.8)
            mesh.leaves(spot + UP * 0.5, (0.2, 0.2, 0.2), 30, GREENS, 0.16, 1.4)
            mesh.leaves(spot + UP * 0.68, (0.23, 0.23, 0.14), 44, [FLOWERS[(index * 2 + 1) % 6]], 0.12, 0.4)

    lamps.append(h.lantern(mesh, (1.45, -0.72, 2.2)))

    return {"lamps": lamps[:1]}


def basin(mesh: Mesh) -> dict:
    """The rim of the round pond, its lilies and reeds; the water comes from the game."""
    reach, sides = 7.0, 40

    for part in range(sides):
        middle = 360.0 * (part + 0.5) / sides
        mesh.block("stone", on(reach, middle, 0.12), (0.62, math.tau * reach / sides - 0.03, 0.62), mesh.tone(mesh.random.choice(LIME if part % 5 else LILAC), 0.07), 0.07, frame(middle))

    mesh.lathe("paving", (0, 0, 0), [(reach - 0.1, -0.02), (0.0, -0.03)], 24, srgb("5E7A78"), False)

    for _ in range(26):  # pads and a flower on every third
        reach_at, turn, size = 5.9 * math.sqrt(mesh.random.random()), mesh.random.uniform(0, 360), mesh.random.uniform(0.22, 0.42)
        spot = on(reach_at, turn, 0.3)

        if reach_at < 1.4:
            continue

        pad = [spot + on(size, angle + turn, 0.0) for angle in np.linspace(14, 346, 12)] + [spot]
        mesh.polygon("leaf", pad, mesh.tone(srgb("5C8A4E"), 0.12))

        if mesh.random.random() < 0.4:
            mesh.leaves(spot + UP * 0.1, (0.13, 0.13, 0.08), 18, [ROSES[1], ROSES[3]], 0.15, 1.2)

    for turn in (30, 48, 200, 215, 300):
        for _ in range(9):
            foot = on(5.9 + mesh.random.uniform(-0.4, 0.3), turn + mesh.random.uniform(-7, 7), 0.0)
            lean = np.array([mesh.random.uniform(-0.2, 0.2), mesh.random.uniform(-0.2, 0.2), mesh.random.uniform(0.9, 1.7)])
            mesh.tube("leaf", [foot, foot + lean * 0.6, foot + lean], 0.018, GREENS[0], 4)

    mesh.lathe("stone", (0, 0, -0.1), [(0.7, 0.0), (0.7, 0.5), (0.35, 0.65), (0.28, 1.4), (0.9, 1.75), (0.95, 1.9), (0.8, 1.86), (0.0, 1.8)], 16, LILAC[2])
    mesh.solid([on(reach + 0.3, 30.0 * side, z) for side in range(12) for z in (-0.2, 0.42)])
    mesh.solid([on(0.9, 60.0 * side, z) for side in range(6) for z in (0.0, 1.9)])

    return {}


def bell_frame(mesh: Mesh) -> dict:
    """The new bell of the foundry in its yoke of oak, still rough from the mould."""
    for x in (-2.0, 2.0):
        for y in (-1.5, 1.5):
            mesh.beam((x, y, -0.2), (x, 0.0, 3.9), 0.28, 0.28, mesh.tone(TIMBER))

        mesh.beam((x, -1.0, 1.2), (x, 1.0, 1.2), 0.18, 0.18, mesh.tone(TIMBER))
        mesh.solid([(x + across, y, z) for across in (-0.2, 0.2) for y, z in ((-1.6, 0.0), (1.6, 0.0), (0.0, 3.9))])

    mesh.beam((-2.5, 0.0, 3.8), (2.5, 0.0, 3.8), 0.34, 0.34, TIMBER)
    mesh.place(0.0, 0.0, 3.55)
    anchor_wall.bell(mesh)
    mesh.place(0.0, 0.0, 0.0)
    mesh.solid_box((-1.1, -1.1, 0.9), (1.1, 1.1, 3.4))
    mesh.lathe("paving", (0, 0, 0), [(2.9, -0.1), (2.9, 0.12), (0.0, 0.13)], 20, LILAC[1], False)

    for index in range(7):
        spot = on(mesh.random.uniform(1.9, 2.6), index * 51.0, 0.13)
        mesh.block("stone", spot + UP * 0.08, (0.4, 0.3, 0.2), mesh.tone(srgb("8C6B4A"), 0.1), 0.05, frame(index * 37.0))

    return {}


PIECES = {"bell_frame": bell_frame, "wall_run": wall_run, "wall_tower": wall_tower, "wall_gate": wall_gate, "pergola": pergola, "lavender": lavender, "stall_candle": lambda mesh: stall(mesh, "candle"), "stall_flower": lambda mesh: stall(mesh, "flower"), "basin": basin}
