"""Models of the bandit camps: a drovers' stop among sandstone pillars, taken over by outlaws (bmesh -> glTF).

Origin of each model = centre of its foot, front toward -Y (Godot +Z). Textures T_Sandstone_* and T_Hide_* are made by
outlaw_camp_kit.py, rocks come from outlaw_camp_rocks.py, tents and wagons from outlaw_camp_gear.py.

Usage:
  blender -b --factory-startup -P tools_src/build_outlaw_camp.py [-- model ... --preview=<folder>]
"""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

import outlaw_camp_clutter as clutter  # noqa: E402
import outlaw_camp_gear as gear  # noqa: E402
import outlaw_fort as fort  # noqa: E402
import outlaw_camp_rocks as rocks  # noqa: E402
from build_town_houses import srgb  # noqa: E402
from outlaw_camp_gear import HIDES, SIDES  # noqa: E402
from outlaw_camp_goods import BROWN_WOOD, CLOTHS, DARK_WOOD, GREY_WOOD, IRON, at, barrel, cloth_tint, crate, ragged_banner, ring, sack, skull, tilted  # noqa: E402
from outlaw_camp_kit import OUTPUT_DIR, Model, hex_mix  # noqa: E402

CLAY, PALE_CLAY, STRAW, OLD_STRAW = (srgb(value) for value in ("C98A5C", "E0B184", "E4D6DC", "A89CA0"))


def thatch_slope(m: Model, ridge: tuple, eave: tuple, half: float, courses: int = 6) -> None:
    """Courses of straw from ridge to eave, (d, z) each, overlapping and with a ragged lower edge."""
    top = Vector((0.0, *ridge))
    down = Vector((0.0, *eave)) - top
    out = Vector((0.0, -down.z, down.y)).normalized()
    out = out if out.z > 0.0 else -out

    for course in reversed(range(courses)):
        start, reach = course / courses, min(1.06, (course + 1.45) / courses) - course / courses
        fringe = [m.random.uniform(-0.05, 0.1) * 1.6 / courses for _ in range(19)]

        def shape(u: float, v: float, start=start, reach=reach, fringe=fringe) -> Vector:
            spot = top + down * (start + reach * v + fringe[int(u * 18.0)] * v) + out * (0.05 + 0.13 * v)

            return spot + Vector(((u * 2.0 - 1.0) * (half + 0.06 * v), 0.0, -0.14 * math.sin(math.pi * u)))

        m.sheet("thatch", shape, 18, 2, hex_mix(STRAW, OLD_STRAW, m.random.uniform(0.25, 0.75)), 0.1, 1.2)


def daub_wall(m: Model, start: tuple, end: tuple, height: float, bare: tuple = ()) -> None:
    """Wattle and daub from start to end (x, y); `bare`: (from, to, low, high) shares where the clay fell off the lattice."""
    first, last = Vector((*start, 0.0)), Vector((*end, 0.0))
    along = (last - first).normalized()
    side = Vector((-along.y, along.x, 0.0))
    length = (last - first).length
    columns, rows = max(4, int(length / 0.34)), max(4, int(height / 0.34))
    seed = m.random.uniform(0.0, 40.0)
    clay = lambda point, _normal: hex_mix(CLAY, PALE_CLAY, 0.5 + 0.5 * math.sin(point.z * 2.1 + point.x))  # noqa: E731

    def spot(face: float, column: int, row: int) -> Vector:
        wave = 0.02 * math.sin(column * 1.7 + seed) + 0.018 * math.sin(row * 2.3 + column * 0.8 + seed)

        return first + along * length * column / columns + side * face * (0.1 + wave) + Vector((0.0, 0.0, height * row / rows))

    def is_covered(column: int, row: int) -> bool:
        u, v = (column + 0.5) / columns, (row + 0.5) / rows

        return not any(low_u < u < high_u and low_v < v < high_v for low_u, high_u, low_v, high_v in bare)

    cells = [(column, row) for row in range(rows) for column in range(columns) if is_covered(column, row)]
    faces = [[corner, corner + 1, corner + columns + 2, corner + columns + 1] for column, row in cells for corner in [row * (columns + 1) + column]]

    # One closed slab, rim and all: as two loose sheets the normals of the inner one came out backwards and it was not drawn.
    points = [spot(face, column, row) for face in SIDES for row in range(rows + 1) for column in range(columns + 1)]
    back = len(points) // 2
    edges = {(quad[index], quad[(index + 1) % 4]) for quad in faces for index in range(4)}
    rim = [[one, other, other + back, one + back] for one, other in sorted(edges) if (other, one) not in edges]
    m.add("daub", points, faces + [[corner + back for corner in quad[::-1]] for quad in faces] + [quad[::-1] for quad in rim], clay, smooth=80.0)

    for low_u, high_u, low_v, high_v in bare:
        for step in range(int((high_u - low_u) * length / 0.26) + 1):
            foot = first + along * (low_u * length + step * 0.26)
            m.log(foot + Vector((0.0, 0.0, max(0.0, low_v - 0.06) * height)), foot + Vector((0.0, 0.0, min(1.0, high_v + 0.06) * height)), 0.028, GREY_WOOD, 0.9, 5)

        for step in range(int((high_v - low_v) * height / 0.24) + 1):
            lift = side * 0.04 + Vector((0.0, 0.0, low_v * height + step * 0.24))
            m.log(first + along * length * low_u + lift, first + along * length * high_u + lift, 0.024, GREY_WOOD, 0.9, 5)


def rancho(m: Model, has_door: bool = True) -> None:
    """Drovers' shelter of clay and straw, 9.4 x 6 m: a closed room on the left, an open shed full of loot on the right."""
    wall, eave, ridge = 2.5, 2.25, 4.5
    daub_wall(m, (-4.2, -1.1), (-2.75, -1.1), wall, ((0.1, 0.75, 0.35, 0.85),))
    daub_wall(m, (-1.65, -1.1), (0.2, -1.1), wall)
    daub_wall(m, (-4.2, 2.3), (4.2, 2.3), wall, ((0.62, 0.86, 0.3, 0.95),))
    daub_wall(m, (-4.2, -1.1), (-4.2, 2.3), wall, ((0.3, 0.6, 0.5, 0.95),))
    daub_wall(m, (0.2, -1.1), (0.2, 2.3), wall)

    for x in (-4.3, -1.4, 1.5, 4.3):
        m.log((x, -2.75, -0.1), (x, -2.75, eave + 0.1), 0.13, m.tone(GREY_WOOD), 0.85, 9, bend=0.02)
        m.log((x, 2.35, -0.1), (x, 2.35, wall + 0.15), 0.12, m.tone(GREY_WOOD), 0.85, 8, bend=0.01)
        m.log((x, -2.9, eave + 0.02), (x, 0.0, ridge - 0.12), 0.08, DARK_WOOD, 0.9, 7)
        m.log((x, 2.75, eave + 0.2), (x, 0.0, ridge - 0.12), 0.08, DARK_WOOD, 0.9, 7)
        m.box_collider((x - 0.14, -2.89, 0), (x + 0.14, -2.61, eave))

    for y, z in ((-2.75, eave + 0.12), (2.35, wall + 0.18), (0.0, ridge - 0.08)):
        m.log((-4.9, y, z), (4.9, y, z), 0.1, GREY_WOOD, 0.9, 8, bend=0.006)

    thatch_slope(m, (0.06, ridge), (-3.35, eave - 0.12), 4.95)
    thatch_slope(m, (-0.06, ridge), (3.0, eave + 0.12), 4.95)
    m.log((-5.0, 0.0, ridge + 0.14), (5.0, 0.0, ridge + 0.14), 0.16, OLD_STRAW, 1.0, 8, bend=0.012)

    for side in SIDES:
        m.hull("daub", [(side * 4.2 + thick, y, z) for thick in (-0.06, 0.06) for y, z in ((-1.1, wall), (2.3, wall), (0.0, ridge - 0.25))], CLAY)

    if has_door:
        with at(m, -2.7, -1.12, 0.0, -28.0):  # porta de tábuas entreaberta
            for step in range(5):
                m.plank((0.11 + step * 0.21, 0.0, 0.04), (0.11 + step * 0.21, 0.0, 2.02), 0.2, 0.05, m.tone(DARK_WOOD, 0.2), (0.0, 1.0, 0.0))

            for height in (0.4, 1.6):
                m.plank((0.02, -0.05, height), (1.05, -0.05, height), 0.12, 0.04, GREY_WOOD, (0.0, 1.0, 0.0))

    skull(m, -0.7, -1.32, 2.0, 0.85)
    crate(m, 1.2, 1.5, 0.0, (0.9, 0.8, 0.75), 8.0)
    crate(m, 2.2, 1.6, 0.0, (0.9, 0.8, 0.75), -6.0)
    crate(m, 1.6, 1.55, 0.78, (0.8, 0.6, 0.5), 20.0)
    barrel(m, 3.6, 1.6, 0.0, 0.4)
    barrel(m, 3.5, 0.7, 0.0, 0.36)
    m.box("wood", (-3.1, -2.1, 0.46), (1.7, 0.42, 0.08), GREY_WOOD)

    for x, y in ((2.6, 0.6), (2.9, 0.9), (0.9, 0.4)):
        sack(m, x, y)

    for x in (-3.8, -2.4):
        m.log((x, -2.1, 0.0), (x, -2.1, 0.44), 0.1, BROWN_WOOD)

    for low, high in (((-4.35, -1.25, 0), (-2.75, -0.95, wall)), ((-1.65, -1.25, 0), (0.35, -0.95, wall)), ((-4.35, 2.15, 0), (4.35, 2.45, wall)),
                      ((-4.35, -1.25, 0), (-4.05, 2.45, wall)), ((0.05, -1.25, 0), (0.35, 2.45, wall)), ((0.7, 1.0, 0), (4.1, 2.2, 1.0))):
        m.box_collider(low, high)

    m.collider([(x, y, z) for x in (-4.9, 4.9) for y, z in ((-3.3, eave), (0.0, ridge + 0.2), (3.0, eave + 0.2), (-3.2, eave + 0.2))], "Roof")


def lodge(m: Model) -> None:
    """The rancho the leader of a camp keeps for himself: the same shelter with the doorway open for camp_door, his banner
    and trophies outside, and a room with a bed of hides, a table and what he keeps."""
    rancho(m, False)
    m.log((-2.86, -1.24, 0.0), (-2.86, -1.24, 2.3), 0.09, DARK_WOOD, 0.95, 7, bend=0.004)
    m.log((-1.54, -1.24, 0.0), (-1.54, -1.24, 2.3), 0.09, DARK_WOOD, 0.95, 7, bend=0.004)
    m.box("wood", (-2.2, -1.12, 2.29), (1.5, 0.3, 0.34), DARK_WOOD, 0.0, 0.02)
    skull(m, -2.2, -1.42, 2.42, 1.3)
    ragged_banner(m, (-4.15, -1.36, 2.35), 0.95, 1.7, CLOTHS[0])

    for x, height in ((-1.35, 0.9), (-1.1, 0.55)):  # escudos tomados, encostados na parede
        with at(m, x, -1.38, height, 0.0, tilted(80.0, "X")):
            m.lathe("wood", (0.0, 0.0, 0.0), [(0.36, 0.0), (0.38, 0.03), (0.26, 0.08), (0.1, 0.11)], 16, CLOTHS[3 if height > 0.6 else 4])
            m.lathe("iron", (0.0, 0.0, 0.08), [(0.11, 0.0), (0.09, 0.06), (0.04, 0.09)], 10, IRON)

    for step in range(11):  # o assoalho e a pele no meio dele
        m.plank((-4.08, -0.96 + step * 0.316, 0.015), (0.08, -0.96 + step * 0.316, 0.015), 0.306, 0.07, m.tone(GREY_WOOD, 0.16))

    m.sheet("hide", lambda u, v: (-2.5 + u * 1.5 + 0.12 * math.sin(v * 9.0), -0.7 + v * 1.5 + 0.1 * math.sin(u * 8.0), 0.075), 8, 8, cloth_tint(HIDES), 0.02)
    m.box("wood", (-3.35, 1.2, 0.2), (1.2, 1.9, 0.3), BROWN_WOOD, 0.0, 0.02)  # a cama
    m.sheet("hide", lambda u, v: (-3.98 + u * 1.28, 2.1 - v * 1.86, 0.42 + 0.05 * math.sin(u * 7.0 + v * 5.0)), 8, 10, cloth_tint(HIDES), 0.09)
    m.blob("hide", (-3.35, 1.9, 0.53), (0.42, 0.2, 0.13), CLOTHS[0], 0.1)

    for x, y in ((-0.55, -0.35), (-0.1, -0.35), (-0.55, 0.15), (-0.1, 0.15)):  # a mesa
        m.log((x - 0.1, y, 0.0), (x - 0.1, y, 0.72), 0.05, BROWN_WOOD, 0.95, 6)

    m.box("wood", (-0.42, -0.1, 0.76), (0.78, 0.8, 0.07), GREY_WOOD, 0.0, 0.015)
    m.lathe("iron", (-0.6, 0.12, 0.8), [(0.1, 0.0), (0.1, 0.02), (0.02, 0.03), (0.02, 0.12)], 10, IRON)
    m.lathe("ember", (-0.6, 0.12, 0.92), [(0.03, 0.0), (0.025, 0.06), (0.005, 0.12)], 7, srgb("FFC46A"))
    m.lathe("iron", (-0.3, -0.25, 0.8), [(0.05, 0.0), (0.03, 0.05), (0.06, 0.14), (0.055, 0.14), (0.02, 0.06)], 10, srgb("D9A441"))
    sack(m, -3.75, -0.62, 0.0, 0.3)

    for low, high in (((-3.98, 0.24, 0.0), (-2.72, 2.12, 0.5)), ((-0.82, -0.5, 0.0), (0.0, 0.3, 0.8))):
        m.box_collider(low, high)


def camp_door(m: Model) -> None:
    """A door leaf, 1.1 x 2.1 m, hinged on the origin and running along +X: boards, two straps, a big lock and a ring."""
    for step in range(5):
        m.plank((0.12 + step * 0.215, 0.0, 0.03), (0.12 + step * 0.215, 0.0, 2.1), 0.212, 0.06, m.tone(DARK_WOOD, 0.2), (0.0, 1.0, 0.0))

    for height in (0.42, 1.68):
        m.box("iron", (0.54, -0.042, height), (1.06, 0.022, 0.1), IRON)
        m.plank((0.03, 0.05, height), (1.07, 0.05, height), 0.14, 0.05, m.tone(BROWN_WOOD, 0.1), (0.0, 1.0, 0.0))

        for step in range(4):
            m.lathe("iron", (0.14 + step * 0.27, -0.05, height), [(0.024, 0.0), (0.018, 0.014), (0.004, 0.02)], 7, IRON, tilted(90.0, "X"))

    m.plank((0.08, 0.05, 0.5), (1.02, 0.05, 1.6), 0.13, 0.045, m.tone(BROWN_WOOD, 0.1), (0.0, 1.0, 0.0))
    m.box("iron", (0.95, -0.055, 1.02), (0.17, 0.05, 0.25), IRON, 0.0, 0.012)
    m.box("iron", (0.95, -0.084, 1.0), (0.028, 0.012, 0.07), srgb("17140F"))
    m.tube("iron", ring((0.95, -0.1, 1.26), 0.065, 12, "Y"), [0.012] * 13, 6, IRON)
    m.box_collider((0.0, -0.07, 0.0), (1.1, 0.07, 2.1))


def camp_key(m: Model) -> None:
    """The key of the leader's house, 0.24 m, lying along X: a skull-shaped bow, a collared shank and three teeth."""
    brass = srgb("B98A3A")
    m.tube("iron", ring((-0.075, 0.0, 0.0), 0.036, 14, "Y"), [0.0085] * 15, 8, brass)

    for z in (-0.013, 0.013):
        m.blob("iron", (-0.082, 0.0, z), (0.009, 0.006, 0.009), srgb("5A3F1C"), 0.0, 1)

    m.tube("iron", [(-0.04, 0.0, 0.0), (0.12, 0.0, 0.0)], [0.0085, 0.0075], 9, brass)

    for x, radius in ((-0.035, 0.015), (-0.018, 0.012), (0.105, 0.011)):
        m.lathe("iron", (x, 0.0, 0.0), [(radius * 0.7, -0.005), (radius, 0.0), (radius * 0.7, 0.005)], 10, brass, tilted(90.0, "Y"))

    for x, drop in ((0.075, 0.034), (0.09, 0.024), (0.112, 0.038)):
        m.box("iron", (x, 0.0, -drop / 2.0 - 0.004), (0.01, 0.008, drop), brass)


def watch_tower(m: Model) -> None:
    """Lookout of raw logs, deck at 5.2 m under a hide roof, ladder at the front."""
    deck, half, foot = 5.2, 1.15, 1.75
    peak = deck + 3.3

    for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        m.log((x * foot, y * foot, -0.2), (x * half, y * half, deck + 2.3), 0.16, m.tone(GREY_WOOD), 0.7, 9, bend=0.012)
        m.collider([(x * foot + dx, y * foot + dy, 0.0) for dx in (-0.2, 0.2) for dy in (-0.2, 0.2)] + [(x * half + dx, y * half + dy, deck) for dx in (-0.15, 0.15) for dy in (-0.15, 0.15)])

    for low, high, turn in ((low, high, turn) for low, high in ((0.5, 2.5), (2.6, 4.8)) for turn in range(4)):
        low_half, high_half = (foot + (half - foot) * height / (deck + 2.3) for height in (low, high))

        with at(m, 0.0, 0.0, 0.0, turn * 90.0):
            m.log((-low_half, -low_half, low), (high_half, -high_half, high), 0.07, BROWN_WOOD, 0.9, 6)
            m.log((-high_half - 0.2, -high_half - 0.1, high), (high_half + 0.2, -high_half - 0.1, high), 0.08, BROWN_WOOD, 0.9, 6)

    for step in range(11):
        m.plank((-1.6, -1.5 + step * 0.3, deck), (1.6, -1.5 + step * 0.3, deck), 0.28, 0.08, m.tone(GREY_WOOD, 0.18))

    for turn in range(4):
        with at(m, 0.0, 0.0, 0.0, turn * 90.0):
            m.log((-1.6, -1.35, deck + 1.0), (1.6, -1.35, deck + 1.0), 0.06, BROWN_WOOD, 0.9, 6)
            m.sheet("hide", lambda u, v: ((u * 2.0 - 1.0) * 1.95 * v, -1.95 * v, peak - 1.35 * v - 0.2 * math.sin(math.pi * v) - 0.16 * math.sin(math.pi * u) * v), 8, 5, cloth_tint(HIDES), 0.04)
            m.log((0.0, 0.0, peak), (-1.95, -1.95, peak - 1.35), 0.05, BROWN_WOOD, 0.8, 6)

            for step in range(7 if turn else 0):
                m.plank((-1.2 + step * 0.4, -1.4, deck + 0.02), (-1.2 + step * 0.4, -1.4, deck + m.random.uniform(0.83, 1.15)), 0.3, 0.04, m.tone(GREY_WOOD, 0.2), (0.0, 1.0, 0.0))

    for x in (-0.32, 0.32):
        m.log((x, -2.75, 0.0), (x, -1.5, deck + 0.9), 0.055, GREY_WOOD, 0.95, 6)

    for step in range(14):
        share = (step + 0.6) / 15.5
        y, z = -2.75 + 1.25 * share, (deck + 0.9) * share
        m.log((-0.42, y, z), (0.42, y, z), 0.04, BROWN_WOOD, 1.0, 6, bend=0.0)

    m.log((1.2, 1.2, peak - 1.2), (1.2, 1.2, peak + 2.0), 0.05, GREY_WOOD, 0.7, 6)
    m.log((1.1, 1.2, peak + 1.8), (2.4, 1.2, peak + 1.8), 0.03, GREY_WOOD, 0.8, 5)
    ragged_banner(m, (1.25, 1.2, peak + 1.78), 1.1, 1.5, CLOTHS[0])
    barrel(m, 0.95, 0.9, deck + 0.04, 0.3)
    m.box_collider((-1.6, -1.65, deck - 0.05), (1.6, 1.65, deck + 0.05))


def gate(m: Model) -> None:
    """Portal of the camp: two crooked trunks, a beam with ox skulls, torn red cloth and two lanterns. The way is 5 m wide."""
    for side in SIDES:
        m.log((side * 3.0, 0.0, -0.3), (side * 2.75, 0.0, 5.3), 0.26, GREY_WOOD, 0.72, 11, 0.0, 0.02)
        m.log((side * 3.5, 0.3, -0.2), (side * 2.9, 0.05, 3.2), 0.16, BROWN_WOOD, 0.8, 8)
        m.log((side * 1.9, 0.0, 4.75), (side * 2.8, 0.0, 3.7), 0.1, BROWN_WOOD, 0.9, 7)
        m.rope(ring((side * 2.8, 0.0, 4.72), 0.3, 9, "Z"), 0.04)
        m.rope(ring((side * 2.8, 0.0, 4.6), 0.3, 9, "Z"), 0.04)
        m.log((side * 3.0, -0.2, 3.1), (side * 2.6, -0.8, 3.2), 0.05, BROWN_WOOD, 0.9, 6)
        m.box("ember", (side * 2.6, -0.8, 2.82), (0.17, 0.17, 0.26), srgb("FFC070"))
        m.box("iron", (side * 2.6, -0.8, 2.99), (0.25, 0.25, 0.06), IRON)
        m.box("iron", (side * 2.6, -0.8, 2.66), (0.23, 0.23, 0.05), IRON)
        skull(m, side * 1.5, -0.24, 4.9, 1.15)
        m.box_collider((side * 3.1 - 0.5, -0.35, 0.0), (side * 3.1 + 0.5, 0.4, 5.0))

    m.log((-3.9, 0.0, 4.75), (3.9, 0.0, 4.95), 0.2, GREY_WOOD, 0.85, 10, 0.0, 0.008)
    skull(m, 0.0, -0.26, 5.0, 1.7)
    ragged_banner(m, (-1.15, -0.1, 4.62), 0.95, 1.5, CLOTHS[0])
    ragged_banner(m, (0.25, -0.1, 4.66), 0.9, 1.3, CLOTHS[0])


def palisade(m: Model) -> None:
    """Four metres of uneven sharpened trunks lashed to two rails."""
    for step in range(11):
        x = -1.85 + step * 0.37
        tip = (x + m.random.uniform(-0.1, 0.1), m.random.uniform(-0.16, 0.16), m.random.uniform(2.7, 3.7))
        m.log((x, m.random.uniform(-0.05, 0.05), -0.4), tip, m.random.uniform(0.17, 0.22), m.tone(GREY_WOOD, 0.16), 0.9, 8, 0.45, 0.01)

    for height in (0.9, 2.1):
        m.log((-2.15, 0.28, height), (2.15, 0.28, height + m.random.uniform(-0.15, 0.15)), 0.09, BROWN_WOOD, 0.9, 7)

    m.box_collider((-2.05, -0.22, 0.0), (2.05, 0.3, 3.2))


def stakes(m: Model) -> None:
    """Sharpened stakes leaning outward over a log, 3 m."""
    m.log((-1.6, 0.1, 0.35), (1.6, 0.1, 0.4), 0.11, BROWN_WOOD, 0.9, 8)

    for step in range(8):
        x = -1.4 + step * 0.4
        m.log((x, 0.75, -0.1), (x + m.random.uniform(-0.12, 0.12), -1.0, m.random.uniform(1.35, 1.75)), 0.07, m.tone(GREY_WOOD, 0.16), 0.9, 7, 0.35)

    m.collider([(x, y, z) for x in (-1.6, 1.6) for y, z in ((0.7, 0.0), (-0.2, 0.0), (-0.95, 1.4), (0.2, 0.7))])


MODELS = {**rocks.MODELS, **gear.MODELS, **clutter.MODELS, **fort.MODELS, "rancho": rancho, "lodge": lodge, "camp_door": camp_door, "camp_key": camp_key, "watch_tower": watch_tower, "gate": gate, "palisade": palisade, "stakes": stakes}


def preview(path: Path, model_name: str) -> None:
    """Quick picture of the model just built, on a floor, from the front corner."""
    scene = bpy.context.scene
    corners = [Vector(corner) for corner in bpy.data.objects[model_name].bound_box]
    low, high = (Vector([pick(corner[axis] for corner in corners) for axis in range(3)]) for pick in (min, max))
    middle, size = (low + high) / 2.0, (high - low).length
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    floor = bpy.data.meshes.new("Floor")
    grass = bpy.data.materials.new("Floor")
    world = bpy.data.worlds.new("World")

    floor.from_pydata([(-40, -40, 0), (40, -40, 0), (40, 40, 0), (-40, 40, 0)], [], [[0, 1, 2, 3]])
    floor.materials.append(grass)
    grass.use_nodes = world.use_nodes = True
    grass.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.2, 0.28, 0.09, 1.0)
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.72, 0.95, 1.0)
    camera.location = middle + Vector((0.55, -1.0, 0.24)) * size * 1.35
    camera.rotation_euler = (middle - camera.location).to_track_quat("-Z", "Y").to_euler()
    sun.rotation_euler = (0.8, 0.2, 0.7)
    sun.data.energy = 3.5
    scene.world, scene.camera = world, camera

    for item in (camera, sun, bpy.data.objects.new("Floor", floor)):
        scene.collection.objects.link(item)

    for item in scene.objects:
        item.hide_render = "colonly" in item.name

    scene.render.engine = "CYCLES"
    scene.cycles.samples = 20
    scene.render.resolution_x, scene.render.resolution_y = 720, 560
    scene.render.image_settings.file_format = "JPEG"
    scene.view_settings.view_transform = "Standard"
    scene.render.filepath = str(path / f"{model_name}.jpg")
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    folder = next((argument.removeprefix("--preview=") for argument in arguments if argument.startswith("--preview=")), "")

    for name in [argument for argument in arguments if not argument.startswith("--")] or MODELS:
        model = Model(name)
        MODELS[name](model)
        print(f"BUILT {name}: {model.finish()} tris -> {OUTPUT_DIR / name}.gltf")

        if folder:
            preview(Path(folder).resolve(), name)
