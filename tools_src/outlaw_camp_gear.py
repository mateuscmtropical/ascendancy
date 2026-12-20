"""Tents, wagons, loot and the things around the fire of the outlaw camps (models of build_outlaw_camp.py)."""

import math

from build_town_houses import srgb
from outlaw_camp_goods import (BROWN_WOOD, CLOTHS, DARK_WOOD, GREY_WOOD, IRON, LEATHER, PALE_WOOD, at, barrel, bedroll, chest,
                               cloth_tint, crate, pannier, ring, sack, tilted, wheel)
from outlaw_camp_kit import Model

SIDES = (-1.0, 1.0)
HIDES = tuple(srgb(value) for value in ("B98A5E", "8F6340", "D0A878", "A87650", "C49A6C"))
TAN, CANVAS, MEAT, STEEL = (srgb(value) for value in ("D8BE94", "E6D6B4", "8E3A2C", "B8BCC0"))
JERKY = srgb("5A3322")  # charque seco: marrom-avermelhado escuro (dono, 20/12)


# ---------- tents ----------

def ridge_tent(m: Model) -> None:
    """Long tent of patched hides over a ridge pole, the front flaps tied back, 4 x 5 m."""
    length, half, top = 2.4, 1.9, 2.35
    tint = cloth_tint(HIDES)

    for side in SIDES:
        def slope(u: float, v: float, side=side) -> tuple:
            sag = 0.22 * math.sin(math.pi * v) * (0.6 + 0.4 * math.sin(u * 9.4)) + 0.12 * math.sin(math.pi * u) * (1.0 - v)

            return (side * (half * v + 0.06), (u * 2.0 - 1.0) * length * (1.0 - 0.04 * v), top * (1.0 - v) - sag + 0.03)

        def flap(u: float, v: float, side=side) -> tuple:
            inner = half * v * 0.55

            return (side * (inner + u * (half * v - inner)), -length - 0.28 * (1.0 - u) * math.sin(v * 2.6), top * (1.0 - v) + 0.06 * (1.0 - u) * v + 0.03)

        m.sheet("hide", slope, 12, 8, tint, 0.035)
        m.sheet("hide", flap, 4, 7, HIDES[1], 0.03)

        for y in (-length, length):
            m.log((side * 1.35, y, -0.15), (-side * 0.42, y, top + 0.62), 0.06, GREY_WOOD, 0.85, 7)

        for y in (-1.9, 0.0, 1.9):
            m.rope([(side * (half - 0.05), y, 0.2), (side * (half + 0.75), y * 1.1, 0.05)], 0.014)
            m.log((side * (half + 0.7), y * 1.1, -0.1), (side * (half + 0.82), y * 1.1, 0.3), 0.035, BROWN_WOOD, 0.8, 5)

    m.log((0.0, -length - 0.35, top + 0.05), (0.0, length + 0.35, top + 0.05), 0.07, GREY_WOOD, 0.9, 7, bend=0.01)
    m.sheet("hide", lambda u, v: ((u * 2.0 - 1.0) * half * v * 0.97, length - 0.05, top * (1.0 - v) + 0.02), 6, 6, HIDES[3], 0.03)
    bedroll(m, -0.7, 0.6, 4.0, CLOTHS[0])
    bedroll(m, 0.75, 0.7, -6.0, CLOTHS[2])
    chest(m, 0.0, 1.85, 0.0, 4.0)
    m.collider([(side * half, y, 0.0) for side in SIDES for y in (-0.4, length)] + [(0.0, y, top) for y in (-0.4, length)])


def round_tent(m: Model) -> None:
    """Round tent striped in red and tan around a ring of poles, smoke hole at the top, 5 m across."""
    radius, top, sides = 2.5, 3.9, 20
    gap = 0.085  # fração da volta aberta na porta (número do Claude, dono não escolheu)

    def stripes(point, _normal) -> tuple:
        return CLOTHS[0] if int((math.atan2(point.y, point.x) / math.tau + 1.0) * 10.0 + 0.5) % 2 else TAN

    def cone(u: float, v: float) -> tuple:
        angle = math.tau * (gap * v + u * (1.0 - 2.0 * gap * v)) - math.pi / 2.0
        spread = (0.16 + (radius - 0.16) * v ** 1.12) * (1.0 - 0.06 * abs(math.sin(angle * 5.0)) * v)

        return (spread * math.cos(angle), spread * math.sin(angle), top * (1.0 - v) + 0.04)

    m.sheet("hide", cone, sides * 2, 9, stripes, 0.03)

    for step in range(8):
        angle = math.tau * (step + 0.5) / 8.0 - math.pi / 2.0
        x, y = math.cos(angle), math.sin(angle)
        m.log((2.42 * x, 2.42 * y, 0.0), (-0.42 * x, -0.42 * y, top + 0.75), 0.045, GREY_WOOD, 0.7, 6)

    for side in SIDES:
        def flap(u: float, v: float, side=side) -> tuple:
            return (side * (0.3 + 0.95 * v + u * 0.42 * v), -radius * v * 0.9 - 0.12 - 0.3 * u * v, (top - 0.8) * (1.0 - v) + 0.05)

        m.sheet("hide", flap, 3, 7, MEAT, 0.03)
        m.rope([(side * 1.6, -2.55, 0.5), (side * 2.3, -3.3, 0.05)], 0.014)

    m.rope(ring((0.0, 0.0, top - 0.12), 0.26, 10, "Z"), 0.035)
    bedroll(m, 0.9, 0.5, 50.0, CLOTHS[3])
    bedroll(m, -0.9, 0.5, -50.0, CLOTHS[4])
    pannier(m, 0.0, 1.5)
    circle = [(radius * 0.95 * math.cos(math.tau * step / 10), max(-1.1, radius * 0.95 * math.sin(math.tau * step / 10)), 0.0) for step in range(10)]
    m.collider([*circle, (0.0, 0.0, top)])


def awning(m: Model) -> None:
    """Sagging canvas on four poles over bedrolls and a barrel table, 4.6 x 3.4 m."""
    corners = ((-2.2, -1.6, 1.95), (2.2, -1.6, 2.15), (2.2, 1.6, 1.35), (-2.2, 1.6, 1.25))

    for x, y, z in corners:
        m.log((x, y, -0.1), (x * 1.02, y * 1.02, z + 0.2), 0.06, GREY_WOOD, 0.85, 7)
        m.rope([(x, y, z), (x * 1.42, y * 1.55, 0.04)], 0.014)
        m.log((x * 1.4, y * 1.52, -0.1), (x * 1.45, y * 1.6, 0.28), 0.035, BROWN_WOOD, 0.8, 5)

    def canvas(u: float, v: float) -> tuple:
        height = (corners[0][2] * (1 - u) + corners[1][2] * u) * (1 - v) + (corners[3][2] * (1 - u) + corners[2][2] * u) * v

        return (u * 5.0 - 2.5, v * 3.8 - 1.9, height + 0.1 - 0.34 * math.sin(math.pi * u) * math.sin(math.pi * v))

    m.sheet("hide", canvas, 14, 10, cloth_tint((CLOTHS[1], CLOTHS[1], TAN, CLOTHS[2])), 0.035)
    bedroll(m, -1.35, 0.3, 3.0, CLOTHS[4])
    bedroll(m, 1.4, 0.35, -5.0, CLOTHS[3])
    barrel(m, 0.1, 0.5, 0.0, 0.32)
    m.lathe("wood", (0.1, 0.5, 0.8), [(0.55, 0.0), (0.56, 0.03), (0.55, 0.06)], 16, GREY_WOOD)
    pannier(m, 0.0, 1.4, 0.0, 90.0)
    m.box_collider((-0.4, 0.0, 0.0), (0.6, 1.8, 0.9))


# ---------- wagons and goods ----------

def wagon_body(m: Model, half: float = 0.95, length: float = 1.9) -> None:
    """Bed with plank sides; the floor is at z 0.75."""
    for step in range(6):
        x = (step - 2.5) * half / 2.95
        m.plank((x, -length, 0.75), (x, length, 0.75), half / 3.05, 0.06, m.tone(GREY_WOOD, 0.14))

    for side, level in ((side, level) for side in SIDES for level in (0.92, 1.18, 1.44)):
        m.plank((side * half, -length, level), (side * half, length, level), 0.24, 0.05, m.tone(BROWN_WOOD, 0.14), (1.0, 0.0, 0.0))
        m.plank((-half, side * length, level), (half, side * length, level), 0.24, 0.05, m.tone(BROWN_WOOD, 0.14), (0.0, 1.0, 0.0))

    for side in SIDES:
        for y in (-length * 0.8, 0.0, length * 0.8):
            m.plank((side * (half + 0.05), y, 0.65), (side * (half + 0.05), y, 1.62), 0.1, 0.06, DARK_WOOD, (1.0, 0.0, 0.0))

        m.log((side * 0.5, -length, 0.64), (side * 0.5, length, 0.64), 0.07, DARK_WOOD, 1.0, 6)


def wagon_wreck(m: Model) -> None:
    """Covered wagon thrown on its side: bare hoops, torn canvas, a broken wheel and the load spilled on the ground."""
    tears = [m.random.uniform(0.35, 1.0) for _ in range(15)]

    def canvas(u: float, v: float) -> tuple:
        angle = math.pi * v * tears[int(u * 14)]

        return (1.03 * math.cos(angle), u * 2.4 - 1.7, 1.5 + 1.28 * math.sin(angle) - 0.08 * abs(math.sin(u * 7.2)))

    with at(m, -0.6, 0.2, 1.02, 0.0, tilted(82.0, "Y")):
        wagon_body(m)
        m.sheet("hide", canvas, 14, 9, cloth_tint((CANVAS, TAN)), 0.02)

        for y in (-1.6, -0.55, 0.55, 1.6):
            m.tube("wood", [(math.cos(math.pi * step / 10), y, 1.5 + 1.25 * math.sin(math.pi * step / 10)) for step in range(11)], [0.035] * 11, 5, GREY_WOOD)

        for x, y, broken in ((-1.2, -1.2, 4), (-1.2, 1.2, 0), (1.2, 1.2, 0)):
            with at(m, x * 0.98, y, 0.55):
                wheel(m, 0.62, broken)

        for y in (-1.2, 1.2):
            m.log((-1.2, y, 0.55), (1.2, y, 0.55), 0.06, DARK_WOOD, 1.0, 6)

        m.log((0.3, -1.9, 0.6), (0.75, -4.0, 0.35), 0.06, GREY_WOOD, 0.85, 7)

    with at(m, 2.7, -2.2, 0.16, 35.0, tilted(78.0, "Y")):
        wheel(m, 0.62, 2)

    for x, y, size in ((2.5, -0.4, 0.36), (3.0, 0.3, 0.34), (2.6, 0.9, 0.38), (3.5, -0.6, 0.3)):
        sack(m, x, y, 0.0, size, True)

    crate(m, 3.5, 1.1, 0.0, (0.8, 0.6, 0.55), 33.0, True)
    barrel(m, 2.4, 2.0, 0.0, 0.34, True, 60.0)
    m.box_collider((-0.1, -1.8, 0.0), (2.2, 2.2, 2.0))
    m.box_collider((2.2, -0.8, 0.0), (3.8, 1.6, 0.55))


def loot_cart(m: Model) -> None:
    """Two-wheeled cart resting on its shafts, heaped with stolen crates, sacks and a rolled carpet."""
    with at(m, 0.0, 0.0, 0.16, 0.0, tilted(9.0, "X")):
        wagon_body(m, 0.85, 1.4)

        for side in SIDES:
            with at(m, side * 1.05, 0.1, 0.52):
                wheel(m, 0.66)

            m.log((side * 0.6, -1.3, 0.68), (side * 0.5, -3.4, 0.45), 0.06, GREY_WOOD, 0.9, 7)

        m.log((-1.1, 0.1, 0.52), (1.1, 0.1, 0.52), 0.06, DARK_WOOD, 1.0, 6)
        crate(m, -0.35, 0.75, 0.78, (0.85, 0.75, 0.7), 6.0)
        crate(m, 0.4, -0.2, 0.78, (0.75, 0.7, 0.6), -8.0)
        crate(m, -0.3, 0.6, 1.5, (0.7, 0.55, 0.45), 25.0)
        sack(m, -0.35, -0.3, 0.8, 0.36)
        sack(m, 0.45, 0.7, 0.8, 0.38)
        sack(m, -0.2, -0.85, 0.8, 0.34)
        m.lathe("hide", (0.5, -1.0, 1.62), [(0.14, 0.0), (0.16, 0.02), (0.16, 2.1), (0.14, 2.12)], 12, CLOTHS[0], tilted(-84.0, "X"))

    m.box_collider((-1.2, -1.5, 0.0), (1.2, 1.5, 1.9))


def loot_pile(m: Model) -> None:
    """Crates, barrels, sacks and rawhide panniers around an open strongbox, 3.4 x 2.4 m."""
    crate(m, -1.0, 0.5, 0.0, (1.0, 0.8, 0.8), 5.0)
    crate(m, 0.1, 0.7, 0.0, (0.9, 0.75, 0.7), -10.0)
    crate(m, -0.7, 0.6, 0.83, (0.8, 0.6, 0.5), 18.0)
    barrel(m, 1.1, 0.7, 0.0, 0.4)
    barrel(m, 1.5, -0.1, 0.0, 0.34)
    pannier(m, 0.5, -0.2, 0.0, 12.0)
    pannier(m, 0.2, 0.7, 0.72, -14.0)
    chest(m, -0.55, -0.55, 0.0, -14.0)

    for x, y, size in ((-1.6, -0.3, 0.38), (-1.35, -0.85, 0.34), (0.35, -0.95, 0.34)):
        sack(m, x, y, 0.0, size)

    sack(m, 1.15, -0.85, 0.0, 0.34, True)
    m.lathe("iron", (-0.1, -0.95, 0.0), [(0.16, 0.0), (0.18, 0.03), (0.05, 0.05), (0.04, 0.2), (0.13, 0.3), (0.14, 0.38)], 12, srgb("E8B23A"))
    m.box_collider((-1.8, -0.7, 0.0), (1.8, 1.1, 1.0))


def pack_saddles(m: Model) -> None:
    """Hitching rail with two pack saddles, panniers on the ground and a trough, 5 m."""
    def draped(x: float, width: float, reach: float, top: float, drop: float):
        return lambda u, v: (x + (u - 0.5) * width, reach * math.sin((v - 0.5) * 2.7), top + 0.16 * abs(u - 0.5) - drop * (2.0 * abs(v - 0.5)) ** 1.5)

    for x in (-2.3, 0.0, 2.3):
        m.log((x, 0.0, -0.2), (x, 0.0, 1.2), 0.1, GREY_WOOD, 0.85, 8)

    m.log((-2.6, 0.0, 1.12), (2.6, 0.0, 1.16), 0.08, GREY_WOOD, 0.9, 8)

    for x, color in ((-1.3, CLOTHS[0]), (0.9, CLOTHS[4])):
        m.sheet("hide", draped(x, 0.95, 0.42, 1.27, 0.55), 5, 8, color, 0.05)
        m.sheet("hide", draped(x, 0.62, 0.32, 1.36, 0.36), 5, 6, LEATHER, 0.08)

    pannier(m, -1.3, -0.75, 0.0, 6.0)
    pannier(m, 1.0, -0.8, 0.0, -12.0)
    pannier(m, 0.1, -0.7, 0.0, 80.0)
    m.box("wood", (1.2, 0.95, 0.28), (2.2, 0.6, 0.5), GREY_WOOD, 0.0, 0.03)
    m.box("iron", (1.2, 0.95, 0.5), (2.0, 0.44, 0.08), srgb("6FA3B8"))
    m.box_collider((-2.5, -0.15, 0.0), (2.5, 0.15, 1.25))
    m.box_collider((0.1, 0.65, 0.0), (2.3, 1.25, 0.55))


# ---------- around the fire ----------

def fire_pit(m: Model) -> None:
    """Cooking fire: ring of blackened stones, burning logs, iron pot on a tripod, log seats, 5 m."""
    m.lathe("rock", (0.0, 0.0, 0.0), [(1.15, 0.0), (0.9, 0.05), (0.3, 0.07)], 16, srgb("3A332E"))

    for step in range(12):
        angle, size = math.tau * step / 12.0, m.random.uniform(0.17, 0.26)
        m.blob("rock", (math.cos(angle), math.sin(angle), 0.1), (size * 1.2, size, size), m.tone(srgb("9A8478"), 0.2), 0.16, 2, math.degrees(angle) + 90.0)

    for step in range(6):
        angle = math.tau * step / 6.0 + 0.2
        m.log((0.62 * math.cos(angle), 0.62 * math.sin(angle), 0.08), (0.08 * math.cos(angle), 0.08 * math.sin(angle), 0.46), 0.08, srgb("4A3A30"), 0.8, 7)

    for _ in range(7):
        m.blob("ember", (m.random.uniform(-0.32, 0.32), m.random.uniform(-0.32, 0.32), 0.1), (0.13, 0.11, 0.07), srgb("FF8A3A"), 0.2, 1)

    for step in range(3):
        angle = math.tau * step / 3.0 + 0.5
        m.log((math.cos(angle), math.sin(angle), 0.0), (-0.07 * math.cos(angle), -0.07 * math.sin(angle), 2.1), 0.045, BROWN_WOOD, 0.85, 6, bend=0.01)

    m.tube("iron", [(0.0, 0.0, 1.95), (0.0, 0.0, 1.25)], [0.015, 0.015], 4, IRON)
    m.lathe("iron", (0.0, 0.0, 0.78), [(0.12, 0.0), (0.27, 0.07), (0.32, 0.2), (0.27, 0.36), (0.3, 0.4), (0.27, 0.4), (0.2, 0.3)], 14, srgb("3C3836"))
    m.tube("iron", [(0.28 * math.cos(math.pi * step / 8), 0.0, 1.16 + 0.12 * math.sin(math.pi * step / 8)) for step in range(9)], [0.015] * 9, 4, IRON)

    for x, y, turn, length in ((-2.3, 0.3, 82.0, 1.9), (2.2, -0.5, 100.0, 1.7), (0.3, 2.35, 4.0, 2.1)):
        with at(m, x, y, 0.0, turn):
            m.log((-length / 2, 0.0, 0.24), (length / 2, 0.0, 0.26), 0.25, GREY_WOOD, 0.92, 11, bend=0.01)
            m.box_collider((-length / 2, -0.24, 0.0), (length / 2, 0.24, 0.5))

    sack(m, -2.5, 1.7, 0.0, 0.3)
    barrel(m, 2.5, 1.2, 0.0, 0.3)
    m.collider([(1.1 * math.cos(math.tau * step / 8), 1.1 * math.sin(math.tau * step / 8), z) for step in range(8) for z in (0.0, 0.35)])


def meat_rack(m: Model) -> None:
    """Drying rack with strips of meat beside a hide stretched on a frame, 5 m."""
    for x, side in ((x, side) for x in (-2.4, 0.0) for side in SIDES):
        m.log((x, side * 0.5, -0.1), (x, -side * 0.12, 2.05), 0.05, GREY_WOOD, 0.85, 6)

    for lift, y in ((1.85, 0.0), (1.2, 0.26), (1.2, -0.26)):
        m.log((-2.7, y, lift), (0.3, y, lift), 0.035, BROWN_WOOD, 0.9, 6)

    for lift, y, step in ((lift, y, step) for lift, y in ((1.85, 0.0), (1.2, 0.26), (1.2, -0.26)) for step in range(9)):
        x, drop = -2.2 + step * 0.25, m.random.uniform(0.42, 0.62)
        m.sheet("hide", lambda u, v: (x + (u - 0.5) * 0.15, y + 0.03 * math.sin(v * 5.0 + step), lift + 0.02 - v * drop), 2, 4, m.tone(JERKY, 0.18), 0.03)

    for x in (0.95, 2.45):
        m.log((x, 0.0, -0.1), (x + m.random.uniform(-0.1, 0.1), 0.25, 2.2), 0.06, GREY_WOOD, 0.85, 7)

    for height in (0.3, 2.0):
        m.log((0.75, 0.03 + height * 0.11, height), (2.65, 0.03 + height * 0.11, height), 0.045, BROWN_WOOD, 0.9, 6)

    def hide(u: float, v: float) -> tuple:
        waist = 1.0 - 0.28 * math.sin(math.pi * v)
        legs = 1.0 - 0.22 * math.sin(math.pi * u)

        return (1.7 + (u - 0.5) * 1.3 * waist, 0.16 - 0.05 * math.sin(math.pi * u), 1.15 + (0.5 - v) * 1.55 * legs)

    m.sheet("hide", hide, 8, 8, cloth_tint((srgb("E3C69A"), srgb("B07C50"))), 0.02)

    for x, z in ((1.05, 1.9), (2.35, 1.9), (1.05, 0.42), (2.35, 0.42)):
        m.rope([(x, 0.15, z), (x + math.copysign(0.14, x - 1.7), 0.15, z + math.copysign(0.14, z - 1.0))], 0.012)

    m.box_collider((-2.5, -0.4, 0.0), (0.2, 0.4, 2.0))
    m.box_collider((0.85, -0.05, 0.0), (2.6, 0.35, 2.1))


def cage(m: Model) -> None:
    """Prisoner's cage of lashed poles, empty, its door hanging open."""
    half, height = 1.0, 2.1

    for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        m.log((x * half, y * half, -0.1), (x * half, y * half, height + 0.2), 0.09, GREY_WOOD, 0.9, 8)

    for turn in (90.0, 180.0, 270.0):
        with at(m, 0.0, 0.0, 0.0, turn):
            for step in range(6):
                m.log((-0.75 + step * 0.3, -half, 0.0), (-0.75 + step * 0.3, -half, height), 0.04, m.tone(BROWN_WOOD, 0.15), 0.95, 6)

            for level in (0.12, 1.1, height):
                m.log((-half - 0.15, -half, level), (half + 0.15, -half, level), 0.06, GREY_WOOD, 0.95, 6)

            m.box_collider((-1.1, -1.1, 0.0), (1.1, -0.9, height))

    with at(m, -half, -half, 0.0, -62.0):
        for step in range(6):
            m.log((0.2 + step * 0.3, 0.0, 0.1), (0.2 + step * 0.3, 0.0, height - 0.1), 0.04, m.tone(BROWN_WOOD, 0.15), 0.95, 6)

        for level in (0.25, 1.8):
            m.log((0.05, 0.0, level), (1.85, 0.0, level), 0.05, GREY_WOOD, 0.95, 6)

    for step in range(7):
        m.log((-1.15, -0.9 + step * 0.3, height + 0.08), (1.15, -0.9 + step * 0.3, height + 0.08), 0.06, m.tone(GREY_WOOD, 0.15), 0.95, 6)

    m.blob("thatch", (0.2, 0.3, 0.05), (0.7, 0.55, 0.14), srgb("F0DFB4"), 0.2, 2)
    m.rope([(0.3, 0.9, 1.1), (0.35, 0.6, 0.5), (0.2, 0.4, 0.15)], 0.02, IRON)


def torch(m: Model) -> None:
    """Pole with an iron basket of embers at 2.2 m."""
    m.log((0.0, 0.0, -0.2), (0.0, 0.0, 2.1), 0.07, GREY_WOOD, 0.8, 8, bend=0.01)
    m.lathe("iron", (0.0, 0.0, 2.05), [(0.05, 0.0), (0.11, 0.06), (0.14, 0.17), (0.12, 0.17), (0.08, 0.08)], 10, IRON)
    m.lathe("ember", (0.0, 0.0, 2.16), [(0.08, 0.0), (0.12, 0.07), (0.085, 0.2), (0.04, 0.33), (0.004, 0.46)], 7, srgb("FFB45A"))
    m.rope(ring((0.0, 0.0, 1.7), 0.08, 7, "Z"), 0.02)
    m.box_collider((-0.1, -0.1, 0.0), (0.1, 0.1, 2.3))


def weapon_rack(m: Model) -> None:
    """Spears and two painted round shields on a rail, 2.4 m."""
    for x, side in ((x, side) for x in SIDES for side in SIDES):
        m.log((x * 1.05, side * 0.35, -0.1), (x, -side * 0.05, 1.35), 0.055, GREY_WOOD, 0.9, 6)

    m.log((-1.25, 0.0, 1.25), (1.25, 0.0, 1.27), 0.05, BROWN_WOOD, 0.95, 6)

    for x in (-0.8, -0.45, 0.35, 0.75):
        tip = m.random.uniform(2.1, 2.5)
        m.log((x, -0.4, 0.0), (x + 0.05, 0.1, tip), 0.025, PALE_WOOD, 0.9, 5, bend=0.005)
        m.lathe("iron", (x + 0.05, 0.1, tip), [(0.02, -0.04), (0.055, 0.06), (0.04, 0.16), (0.004, 0.36)], 6, STEEL)

    for x, color in ((-0.1, CLOTHS[0]), (0.95, CLOTHS[4])):
        with at(m, x, -0.42, 0.42, 0.0, tilted(72.0, "X")):
            m.lathe("wood", (0.0, 0.0, 0.0), [(0.42, 0.0), (0.44, 0.03), (0.3, 0.07), (0.12, 0.1)], 16, color)
            m.lathe("iron", (0.0, 0.0, 0.08), [(0.13, 0.0), (0.11, 0.06), (0.04, 0.1)], 10, STEEL)

    m.box_collider((-1.2, -0.4, 0.0), (1.2, 0.35, 1.3))


MODELS = {
    "ridge_tent": ridge_tent, "round_tent": round_tent, "awning": awning, "wagon_wreck": wagon_wreck, "loot_cart": loot_cart,
    "loot_pile": loot_pile, "pack_saddles": pack_saddles, "fire_pit": fire_pit, "meat_rack": meat_rack, "cage": cage,
    "torch": torch, "weapon_rack": weapon_rack,
}
