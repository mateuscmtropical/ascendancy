"""What people built on the Great Lake: the plank jetty with its lamp and nets, the rope ferry to the island, a rowboat
pulled up on the shore, and the lantern heron that lives there. Water at z = 0 for the boats, deck at z = 0 for the
jetty. Front toward -y. Numbers are Claude's, the owner chose none."""

import math

import numpy as np

from haven_house import IRON, PALE_TIMBER, TIMBER, UP, srgb
from haven_mesh import Mesh
from spire_tower import on

BOARD = [srgb(tone) for tone in ("8A7763", "79674F", "9A8870", "6C5C4A")]
HULL = [srgb(tone) for tone in ("6E4B33", "7C563A", "644330")]
TEAL, CREAM = srgb("2E6A72"), srgb("E2D3AE")
ROPE, NET = srgb("B79C6C"), srgb("8C7A56")
RUN, HALF = 6.0, 1.5  # one length of jetty, half of its width
LONG, WIDE = 5.4, 2.2  # half of the ferry
DECK = 0.62  # the ferry's deck over the water


def planks(mesh: Mesh, low: tuple, high: tuple, z: float) -> None:
    """A floor of planks laid across x, with gaps and uneven ends."""
    count = max(1, round((high[1] - low[1]) / 0.3))

    for number in range(count if mesh.detail else 1):
        deep = (high[1] - low[1]) / (count if mesh.detail else 1)
        over = mesh.random.uniform(-0.05, 0.08) if mesh.detail else 0.0
        mesh.block("wood", ((low[0] + high[0]) * 0.5, low[1] + deep * (number + 0.5), z - 0.04 + mesh.random.uniform(-0.008, 0.008)), (high[0] - low[0] + over * 2, deep - 0.022, 0.08), mesh.tone(mesh.random.choice(BOARD)), 0.012)

    mesh.ground("WoodFloor", [(low[0], low[1], z), (high[0], low[1], z), (high[0], high[1], z), (low[0], high[1], z)], [(0, 1, 2), (0, 2, 3)])


def pile(mesh: Mesh, x: float, y: float, top: float, reach: float = 0.15) -> None:
    lean = mesh.random.uniform(-0.05, 0.05)
    mesh.tube("wood", [(x + lean * 3, y, -7.0), (x, y, top)], reach, mesh.tone(TIMBER), 8)
    mesh.lathe("iron", (x, y, top - 0.18), [(reach + 0.02, 0.0), (reach + 0.02, 0.1)], 8, IRON)
    mesh.block("wood", (x, y, top + 0.02), (reach * 1.7, reach * 1.7, 0.05), mesh.tone(PALE_TIMBER), 0.02)


def coil(mesh: Mesh, x: float, y: float, z: float) -> None:
    turns = np.linspace(0, math.tau * 3.2, 40 if mesh.detail else 12)
    mesh.tube("straw", [(x + (0.2 + 0.012 * turn) * math.cos(turn), y + (0.2 + 0.012 * turn) * math.sin(turn), z + 0.04 + 0.01 * (turn % 2)) for turn in turns], 0.028, ROPE, 5)


def lamp_pole(mesh: Mesh, x: float, y: float, foot: float, tall: float, toward: float) -> tuple:
    mesh.beam((x, y, foot), (x, y, foot + tall), 0.12, 0.12, mesh.tone(TIMBER), (0, 1, 0))
    mesh.beam((x, y, foot + tall - 0.12), (x + 0.62 * toward, y, foot + tall + 0.02), 0.08, 0.08, mesh.tone(TIMBER))
    mesh.beam((x, y, foot + tall - 0.55), (x + 0.4 * toward, y, foot + tall - 0.07), 0.06, 0.06, mesh.tone(TIMBER))
    glass = np.array([x + 0.55 * toward, y, foot + tall - 0.42])
    mesh.tube("iron", [glass + UP * 0.4, glass + UP * 0.2], 0.012, IRON, 4)
    mesh.lathe("iron", glass, [(0.0, 0.24), (0.13, 0.17), (0.14, 0.14)], 8, IRON)
    mesh.lathe("lantern", glass, [(0.09, -0.12), (0.12, 0.0), (0.09, 0.14)], 8, srgb("FFD28A"))
    mesh.lathe("iron", glass, [(0.0, -0.17), (0.11, -0.15), (0.1, -0.11)], 8, IRON)

    return tuple(glass)


def rails(mesh: Mesh, start, end, high: float = 1.0) -> None:
    start, end = np.asarray(start, dtype=float), np.asarray(end, dtype=float)
    count = max(1, round(np.linalg.norm(end - start) / 1.7))

    for number in range(count + 1):
        foot = start + (end - start) * number / count
        mesh.beam(foot - UP * 0.1, foot + UP * high, 0.09, 0.09, mesh.tone(TIMBER), (0, 1, 0))

    mesh.beam(start + UP * (high - 0.03), end + UP * (high - 0.03), 0.08, 0.1, mesh.tone(TIMBER))
    slack = [start + (end - start) * share + UP * (high * 0.55 - 0.1 * math.sin(math.pi * share * count) ** 2) for share in np.linspace(0, 1, count * 6 + 1)]
    mesh.tube("straw", slack, 0.022, ROPE, 5)
    mesh.solid([point + UP * lift + np.array([side, side, 0]) for point in (start, end) for lift in (0.0, high) for side in (-0.05, 0.05)])


def jetty(mesh: Mesh) -> dict:
    planks(mesh, (-HALF, -RUN * 0.5), (HALF, RUN * 0.5), 0.0)

    for x in (-1.1, 0.0, 1.1):
        mesh.beam((x, -RUN * 0.5, -0.19), (x, RUN * 0.5, -0.19), 0.16, 0.2, mesh.tone(TIMBER))

    for y in (-1.6, 1.6):
        mesh.beam((-HALF - 0.1, y, -0.38), (HALF + 0.1, y, -0.38), 0.2, 0.2, mesh.tone(TIMBER))
        mesh.beam((-HALF, y, -2.4), (HALF, y, -0.5), 0.09, 0.14, mesh.tone(TIMBER))

        for x in (-HALF + 0.05, HALF - 0.05):
            pile(mesh, x, y, 0.1 if y > 0 else 0.55)

    mesh.solid_box((-HALF, -RUN * 0.5, -0.3), (HALF, RUN * 0.5, -0.05))

    return {}


def jetty_head(mesh: Mesh) -> dict:
    """The wider end where the ferry lies: bollards, a lamp, a net hung to dry, a creel of fish."""
    wide = 3.4
    planks(mesh, (-wide, -RUN * 0.5), (wide, RUN * 0.5), 0.0)

    for x in (-2.9, -1.0, 1.0, 2.9):
        mesh.beam((x, -RUN * 0.5, -0.19), (x, RUN * 0.5, -0.19), 0.16, 0.2, mesh.tone(TIMBER))

    for y in (-2.5, 2.5):
        mesh.beam((-wide - 0.1, y, -0.38), (wide + 0.1, y, -0.38), 0.2, 0.2, mesh.tone(TIMBER))

        for x in (-wide + 0.1, 0.0, wide - 0.1):
            if x or y > 0:
                pile(mesh, x, y, 0.62 if x else 0.02, 0.17)

    mesh.solid_box((-wide, -RUN * 0.5, -0.3), (wide, RUN * 0.5, -0.05))
    rails(mesh, (-wide + 0.1, -2.5, 0.0), (-wide + 0.1, 2.5, 0.0))
    rails(mesh, (wide - 0.1, -2.5, 0.0), (wide - 0.1, 0.2, 0.0))
    lamps = [lamp_pole(mesh, -2.75, -2.55, 0.0, 2.9, 1.0), lamp_pole(mesh, 2.75, -2.55, 0.0, 2.9, -1.0)]

    for x in (2.75, 2.75):  # the net on its frame
        mesh.beam((x, 1.0, 0.0), (x, 1.0, 1.9), 0.09, 0.09, mesh.tone(TIMBER), (0, 1, 0))

    mesh.beam((2.75, 1.0, 1.85), (0.9, 2.55, 1.85), 0.08, 0.08, mesh.tone(TIMBER))
    mesh.beam((0.9, 2.55, 0.0), (0.9, 2.55, 1.9), 0.09, 0.09, mesh.tone(TIMBER), (0, 1, 0))
    corners = np.array([2.75, 1.0]), np.array([0.9, 2.55])
    strands = 13 if mesh.detail else 4

    for number in range(strands):
        for way in (-1, 1):
            share = number / (strands - 1)
            path = []

            for drop in np.linspace(0, 1, 6):
                spot = corners[0] + (corners[1] - corners[0]) * min(max(share + way * drop * 0.28, 0.0), 1.0)
                path.append((*spot, 1.82 - drop * (1.25 + 0.25 * math.sin(share * math.pi))))

            mesh.tube("straw", path, 0.011, NET, 3)

    coil(mesh, -2.3, 1.2, 0.0)
    mesh.lathe("straw", (-2.5, -0.4, 0.0), [(0.0, 0.0), (0.24, 0.0), (0.33, 0.42), (0.3, 0.44), (0.24, 0.3), (0.0, 0.3)], 12, srgb("B48E4F"))

    for number in range(5 if mesh.detail else 2):
        turn = number * 1.3
        nose = np.array([-2.5, -0.4, 0.36]) + np.array([0.16 * math.cos(turn), 0.16 * math.sin(turn), 0.05 * number * 0.4])
        mesh.tube("steel", [nose, nose + np.array([math.cos(turn) * 0.12, math.sin(turn) * 0.12, 0.05]), nose + np.array([math.cos(turn) * 0.26, math.sin(turn) * 0.26, 0.02])], 0.04, srgb("9FB2B8"), 6)

    for x, y, tip in ((-3.2, 0.9, -5.6), (3.2, -1.3, 5.4)):  # rods resting on the rail
        mesh.tube("wood", [(x * 0.75, y, 0.35), (x, y, 1.02), (tip, y + 0.2, 2.0)], 0.018, srgb("A88B54"), 5)
        mesh.tube("straw", [(tip, y + 0.2, 2.0), (tip * 1.02, y + 0.2, -0.9)], 0.004, CREAM, 3)
        mesh.lathe("ware", (tip * 1.02, y + 0.2, -0.95), [(0.0, 0.0), (0.05, 0.05), (0.0, 0.12)], 6, srgb("B4442F"))

    return {"lamps": lamps}


def hull(mesh: Mesh, long: float, wide: float, high: float, deep: float, rake: float, colors: list, rounds: int = 13) -> None:
    """A clinker hull: strakes from keel to gunwale, both sides, square enough at the ends to stand on."""
    strakes = 5

    for side in (-1, 1):
        rows = []

        for row in range(strakes + 1):
            share = row / strakes
            line = []

            for step in np.linspace(-1, 1, rounds):
                fullness = (1.0 - abs(step) ** 3.2 * rake)
                x = side * wide * fullness * (0.62 + 0.38 * share ** 0.6)
                y = long * step * (0.86 + 0.14 * share)
                rise = abs(step) ** 3 * 0.3 * rake
                line.append((x, y, -deep + (high + deep) * share + rise * share))

            rows.append(line)

        for row in range(strakes):
            grid = np.array([rows[row], rows[row + 1]])
            mesh.sheet("wood", grid.copy(), mesh.tone(colors[row % len(colors)], 0.1) * 0.8, flip=side < 0, both=True)
            grid[0, :, 0] += side * 0.025
            mesh.sheet("wood", grid, mesh.tone(colors[row % len(colors)], 0.1), flip=side < 0, both=True)

        mesh.tube("wood", rows[-1], 0.07, mesh.tone(colors[0], 0.05) * 0.8, 6)

    for end in (-1, 1):  # flat ends
        grid = []

        for row in range(strakes + 1):
            share = row / strakes
            x = wide * (1.0 - rake) * (0.62 + 0.38 * share ** 0.6)
            y = end * long * (0.86 + 0.14 * share)
            z = -deep + (high + deep) * share + 0.3 * rake * share
            grid.append([(-x, y, z), (x, y, z)])

        mesh.sheet("wood", np.array(grid), mesh.tone(colors[1], 0.08), both=True)


def ferry(mesh: Mesh) -> dict:
    """A broad flat boat, open at both ends, with a canvas awning over the benches and a lantern at each corner post."""
    hull(mesh, LONG, WIDE, DECK - 0.02, 0.5, 0.16, HULL)
    planks(mesh, (-WIDE + 0.08, -LONG + 0.02), (WIDE - 0.08, LONG - 0.02), DECK)
    mesh.solid_box((-WIDE, -LONG, -0.4), (WIDE, LONG, DECK - 0.05))
    lamps = []

    for x in (-WIDE + 0.12, WIDE - 0.12):
        rails(mesh, (x, -LONG + 0.9, DECK), (x, LONG - 0.9, DECK), 0.95)

        for y in (-1.9, 1.9):
            mesh.beam((x, y, DECK), (x, y, DECK + 2.5), 0.12, 0.12, mesh.tone(TIMBER), (0, 1, 0))
            mesh.solid_box((x - 0.07, y - 0.07, DECK), (x + 0.07, y + 0.07, DECK + 2.5))

        mesh.beam((x, -2.3, DECK + 2.45), (x, 2.3, DECK + 2.45), 0.1, 0.1, mesh.tone(TIMBER))
        side = 1.0 if x > 0 else -1.0
        bench = (WIDE - 0.52) * side
        mesh.block("wood", (bench, 0.0, DECK + 0.46), (0.42, 3.0, 0.07), mesh.tone(PALE_TIMBER), 0.02)

        for y in (-1.3, 1.3):
            mesh.block("wood", (bench, y, DECK + 0.22), (0.36, 0.09, 0.42), mesh.tone(TIMBER), 0.02)

        mesh.solid_box((bench - 0.21, -1.5, DECK), (bench + 0.21, 1.5, DECK + 0.5))

    wide = WIDE + 0.25
    awning = np.array([[(wide * u, 2.4 * v, DECK + 2.48 + 0.55 * (1 - u * u) - 0.1 * math.cos(v * math.pi * 2.5) ** 2 * (1 - u * u)) for u in np.linspace(-1, 1, 13)] for v in np.linspace(-1, 1, 11)])
    stripes = np.array([CREAM if (column // 2) % 2 else TEAL for _row in range(11) for column in range(13)])
    mesh.sheet("cloth", awning, stripes, both=True)

    for side in (-1, 1):
        fringe = np.array([[(side * wide, 2.4 * v, DECK + 2.48 - 0.26 * drop * (0.75 + 0.25 * abs(math.sin(v * math.pi * 4)))) for v in np.linspace(-1, 1, 25)] for drop in (0.0, 1.0)])
        mesh.sheet("cloth", fringe, TEAL, both=True)

    for y in (-LONG + 0.75, LONG - 0.75):
        side = 1.0 if y > 0 else -1.0
        lamps.append(lamp_pole(mesh, (WIDE - 0.16) * side, y, DECK, 2.2, -side))

    # the steering oar at the back left, and the ring the rope runs through
    mesh.tube("wood", [(-WIDE + 0.35, LONG - 1.2, DECK + 1.25), (-WIDE - 0.3, LONG + 0.4, 0.35), (-WIDE - 0.75, LONG + 1.5, -0.4)], 0.045, mesh.tone(PALE_TIMBER), 7)
    mesh.block("wood", (-WIDE - 0.85, LONG + 1.75, -0.55), (0.06, 0.75, 0.3), mesh.tone(PALE_TIMBER), 0.03)
    coil(mesh, 1.3, LONG - 1.3, DECK)
    mesh.block("wood", (-1.35, -LONG + 1.5, DECK + 0.25), (0.7, 0.55, 0.5), mesh.tone(srgb("8C6A45")), 0.03)
    mesh.solid_box((-1.7, -LONG + 1.2, DECK), (-1.0, -LONG + 1.8, DECK + 0.5))

    return {"lamps": lamps}


def rowboat(mesh: Mesh) -> dict:
    hull(mesh, 2.1, 0.78, 0.42, 0.18, 0.55, [TEAL, srgb("275A62"), CREAM], 11)

    for y in (-0.9, 0.25, 1.15):
        mesh.block("wood", (0.0, y, 0.26), (1.25, 0.26, 0.05), mesh.tone(PALE_TIMBER), 0.015)

    mesh.block("wood", (0.0, 0.0, -0.08), (0.8, 3.0, 0.05), mesh.tone(BOARD[1]), 0.01)

    for side in (-1, 1):
        mesh.tube("wood", [(side * 0.2, -1.5, 0.42), (side * 0.55, 0.9, 0.5)], 0.028, mesh.tone(PALE_TIMBER), 6)
        mesh.block("wood", (side * 0.6, 1.25, 0.5), (0.17, 0.7, 0.03), mesh.tone(PALE_TIMBER), 0.01)

    mesh.solid([(x, y, z) for x in (-0.75, 0.75) for y in (-1.9, 1.9) for z in (-0.1, 0.42)])

    return {}




def heron(mesh: Mesh, is_flying: bool = False) -> dict:
    """The lantern heron: slate back, white throat, and a pouch under the bill that glows at night."""
    slate, white, dark = srgb("6C8794"), srgb("E8E6DA"), srgb("2B3942")
    body = [((0.0, 0.42, 0.98), 0.02), ((0.0, 0.3, 1.02), 0.1), ((0.0, 0.08, 1.08), 0.165), ((0.0, -0.14, 1.12), 0.15), ((0.0, -0.28, 1.2), 0.09)]

    if is_flying:
        body = [((0.0, y, 1.0 + (z - 1.0) * 0.2), reach) for (_x, y, z), reach in body]
        neck = [(0, -0.26, 1.04), (0, -0.4, 1.0), (0, -0.36, 1.14), (0, -0.5, 1.2)]
    else:
        neck = [(0, -0.26, 1.2), (0, -0.44, 1.26), (0, -0.4, 1.44), (0, -0.3, 1.58), (0, -0.34, 1.74), (0, -0.46, 1.8)]

    sides = 10

    for (low, low_reach), (high, high_reach) in zip(body, body[1:]):  # rings joined into a body
        rings = []

        for middle, reach in ((low, low_reach), (high, high_reach)):
            rings.append([(middle[0] + reach * 0.8 * math.cos(turn), middle[1], middle[2] + reach * math.sin(turn)) for turn in np.linspace(0, math.tau, sides + 1)])

        colors = np.array([white if math.sin(turn) < -0.4 else slate for _ring in rings for turn in np.linspace(0, math.tau, sides + 1)])
        mesh.sheet("fabric", np.array(rings), colors, both=True)

    mesh.tube("fabric", neck, 0.042, white, 7)
    head = np.array(neck[-1], dtype=float)
    mesh.lathe("fabric", head - UP * 0.055, [(0.0, 0.0), (0.055, 0.03), (0.06, 0.065), (0.0, 0.12)], 8, white)
    mesh.tube("fabric", [head + np.array([0, -0.02, 0.04]), head + np.array([0, 0.14, 0.05]), head + np.array([0, 0.3, -0.02])], 0.014, dark, 4)
    mesh.tube("ware", [head + np.array([0, -0.04, 0]), head + np.array([0, -0.2, -0.015])], 0.02, srgb("D9A441"), 5)
    mesh.tube("ware", [head + np.array([0, -0.2, -0.015]), head + np.array([0, -0.34, -0.035])], 0.009, srgb("D9A441"), 4)
    glow = head + np.array([0.0, -0.09, -0.09])
    mesh.lathe("lantern", glow - UP * 0.06, [(0.0, 0.0), (0.05, 0.03), (0.055, 0.07), (0.025, 0.11)], 8, srgb("FFE2A0"))

    if is_flying:
        for side in (-1, 1):
            span = np.array([[(side * reach, 0.05 + chord * (0.42 - 0.24 * reach) + 0.12 * reach * reach, 1.1 + 0.32 * math.sin(reach * 1.7) - 0.05 * chord) for reach in np.linspace(0.08, 1.05, 9)] for chord in np.linspace(-0.35, 1.0, 5)])
            colors = np.array([dark if row == 4 or column > 6 else slate for row in range(5) for column in range(9)])
            mesh.sheet("fabric", span, colors, both=True)
            mesh.tube("ware", [(side * 0.05, 0.3, 0.98), (side * 0.05, 0.95, 0.96)], 0.012, srgb("6B5B3E"), 4)
    else:
        for side in (-1, 1):
            wing = np.array([[(side * (0.135 + 0.03 * math.sin(math.pi * u)), -0.2 + 0.72 * u, 1.2 - 0.16 * u - 0.2 * v * math.sin(math.pi * (0.15 + 0.8 * u))) for u in np.linspace(0, 1, 8)] for v in np.linspace(0, 1, 4)])
            colors = np.array([dark if column > 5 or row == 3 else slate for row in range(4) for column in range(8)])
            mesh.sheet("fabric", wing, colors, both=True)

        mesh.tube("ware", [(0.05, 0.05, 0.95), (0.06, 0.1, 0.5), (0.05, 0.02, -0.4)], 0.013, srgb("6B5B3E"), 5)
        mesh.tube("ware", [(-0.05, 0.05, 0.95), (-0.07, -0.12, 0.72), (-0.05, 0.08, 0.62)], 0.013, srgb("6B5B3E"), 5)

    return {"lamps": [tuple(glow)]}


def lamp_post(mesh: Mesh) -> dict:
    """One lamp by the path from the halt to the jetty, in a ring of stones."""
    mesh.solid_box((-0.1, -0.1, -0.5), (0.1, 0.1, 2.9))

    for number in range(7):
        angle = number * math.tau / 7
        size = 0.13 + 0.04 * math.sin(number * 2.3)
        x, y = 0.27 * math.cos(angle), 0.27 * math.sin(angle)
        mesh.lathe("stone", (x, y, -0.12), [(0.0, 0.0), (size, 0.02), (size * 0.95, 0.16), (size * 0.5, 0.26), (0.0, 0.28)], 7, srgb("8F8B80"))

    return {"lamps": [lamp_pole(mesh, 0.0, 0.0, -0.5, 2.9, 1.0)]}


def rod(mesh: Mesh) -> dict:
    """A fishing rod leaning on the rail, its line in the water. The one who fishes stands at the origin, facing -y."""
    butt, rail, tip = (0.4, -0.12, 0.02), (0.4, -0.75, 1.07), (0.4, -2.3, 2.95)
    bent = [butt, rail, (0.4, -1.45, 2.12), (0.4, -1.95, 2.68), tip]
    mesh.tube("wood", bent, 0.017, srgb("9A7440"), 5)
    mesh.tube("straw", [tip, (0.4, -2.45, 1.0), (0.4, -2.75, -0.93)], 0.006, srgb("E8E2D0"), 3)
    mesh.lathe("wood", (0.4, -2.75, -0.98), [(0.0, 0.0), (0.05, 0.05), (0.05, 0.09), (0.0, 0.14)], 8, srgb("C23B2C"))

    return {}


PIECES = {
    "lamp_post": lamp_post,
    "rod": rod,
    "jetty": jetty,
    "jetty_head": jetty_head,
    "ferry": ferry,
    "rowboat": rowboat,
    "heron": heron,
    "heron_flying": lambda mesh: heron(mesh, True),
}
