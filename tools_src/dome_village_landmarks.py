"""Landmarks of the village of the domes, built by build_dome_village.py: log church with pear dome and onion, its
separate bell tower, the domed portal, the painted egg and the tall umbrella pine.

Church and bell tower: origin in the middle of the front, body toward +Y. Portal, egg and pine: origin at the centre."""

import itertools
import math
import random

from mathutils import Vector

from dome_village_kit import BOARD_TILE, SHINGLE_TILE, WHITE, boards, door, frame_at, fringe, lathe, srgb, steps, wall, window

SIDES = (-1, 1)
WOOD = srgb("B07A45")
WOOD_DARK = srgb("7C5230")
SHINGLE = srgb("92785A")
SHINGLE_PALE = srgb("BC9563")
RIB = srgb("D2BC94")
STONE = srgb("B8AFA0")
ZINC = srgb("A9B7C0")
GOLD = srgb("D9B04A")
DARK_TRIM = {"trim": WOOD_DARK, "door": srgb("5A3A24"), "shutter": srgb("6E4A2E")}
STAR = ("..#...#..", ".###.###.", "####.####", "..#.#.#..", "####.####", ".###.###.", "..#...#..")
EGG_COLORS = {"red": "C2322E", "black": "26222A", "gold": "F0B93A", "white": "F6F1E4"}
EGG_RINGS, EGG_SIDES = 17, 36


def cross(b, center: tuple, bottom: float, height: float) -> None:
    u, d = center

    b.box((u - 0.07, d - 0.07, bottom), (u + 0.07, d + 0.07, bottom + height), "metal", GOLD)
    b.box((u - height * 0.28, d - 0.06, bottom + height * 0.62), (u + height * 0.28, d + 0.06, bottom + height * 0.72), "metal", GOLD)


def onion(b, center: tuple, bottom: float, radius: float, tint: tuple, tall: float = 2.6) -> float:
    """Onion dome on a neck of 0.62 radius, `tall` radii high; returns the height of its tip."""
    shape = ((0.62, 0.0), (0.7, 0.1), (0.95, 0.42), (1.0, 0.75), (0.93, 1.08), (0.7, 1.45), (0.4, 1.8), (0.17, 2.15), (0.05, 2.6))
    lathe(b, [(share * radius, bottom + rise / 2.6 * tall * radius) for share, rise in shape], 16, "metal", tint, center, smooth=True)

    return bottom + tall * radius


def hip_arm(b, center: tuple, degrees: float, length: float) -> None:
    """One arm of the cross, its outer wall at local d = 0: log walls, skirt roof at mid height, hipped roof."""
    frame = frame_at(*center, degrees)
    half, out, eave, ridge = 3.5, 0.55, 6.1, 9.3

    wall(b, (-half, 0.0, 0.6), (half, length, eave), WOOD, frame, sideways=True)
    b.box((-half - 0.1, -0.1, 0.0), (half + 0.1, length, 0.6), "stone", STONE, frame)
    eaves = [(side * (half + out), d, eave - 0.15) for side, d in itertools.product(SIDES, (-out, length))]
    b.hull(eaves + [(0.0, half * 0.75, ridge), (0.0, length, ridge)], "WoodShingles", SHINGLE, frame, SHINGLE_TILE)
    low = [(side * (half + 1.0), d, 2.35) for side, d in itertools.product(SIDES, (-1.0, length))]
    high = [(side * half, d, 3.25) for side, d in itertools.product(SIDES, (0.0, length))]
    b.hull(low + high, "WoodShingles", SHINGLE, frame, SHINGLE_TILE)
    b.box((-half - 1.0, -1.0, 2.27), (half + 1.0, length, 2.36), "paint", WOOD_DARK, frame)
    b.beam((0.0, half * 0.75, ridge + 0.03), (0.0, length, ridge + 0.03), 0.2, 0.2, "paint", SHINGLE_PALE, frame, uv=BOARD_TILE)

    for side in SIDES:
        b.box((side * half - 0.13, -0.13, 0.6), (side * half + 0.13, 0.13, eave), "paint", WOOD_DARK, frame)
        b.beam((side * (half + out), -out, eave - 0.1), (0.0, half * 0.75, ridge + 0.04), 0.16, 0.12, "paint", SHINGLE_PALE, frame, uv=BOARD_TILE)
        b.beam((side * (half + 0.75), -0.75, 2.3), (side * half, 0.0, 1.5), 0.14, 0.14, "paint", WOOD_DARK, frame, uv=BOARD_TILE)


def build_church(b, _colors) -> None:
    """Cross-shaped log church, octagonal drum, pear dome with ribs, thin neck and onion (17 x 19 m, 29 m tall)."""
    middle = 10.2
    heart = (0.0, middle)

    for center, degrees, length in (((0.0, 1.9), 0.0, 5.0), ((0.0, 18.4), 180.0, 5.0), ((7.4, middle), 90.0, 4.2), ((-7.4, middle), -90.0, 4.2)):
        hip_arm(b, center, degrees, length)

    wall(b, (-4.4, middle - 4.4, 0.0), (4.4, middle + 4.4, 7.2), WOOD, sideways=True)
    shoulder = [(s * reach, middle + t * reach, z) for (reach, z), s, t in itertools.product(((4.9, 6.6), (3.2, 8.7)), SIDES, SIDES)]
    b.hull(shoulder, "WoodShingles", SHINGLE, uv=SHINGLE_TILE)
    boards(lathe(b, [(4.5, 7.0), (4.5, 11.4)], 8, "BoardWall", WOOD, heart))
    lathe(b, [(4.5, 11.15), (5.0, 11.2), (5.0, 11.42), (4.7, 11.45)], 8, "paint", SHINGLE_PALE, heart)
    pear_dome(b, heart)
    boards(lathe(b, [(1.4, 18.5), (1.4, 21.9)], 8, "BoardWall", WOOD, heart))
    lathe(b, [(1.4, 18.45), (1.75, 18.5), (1.75, 18.75), (1.4, 18.85)], 8, "paint", SHINGLE_PALE, heart)
    lathe(b, [(1.4, 21.75), (1.7, 21.8), (1.7, 22.0), (1.3, 22.05)], 8, "paint", SHINGLE_PALE, heart)
    cross(b, heart, onion(b, heart, 22.0, 2.0, ZINC) - 0.2, 2.0)
    church_porch(b)

    for degrees in (45.0, 135.0, 225.0, 315.0):
        away = Vector((math.sin(math.radians(degrees)), -math.cos(math.radians(degrees)))) * 4.16
        window(b, 0.0, 9.0, 0.9, 1.4, DARK_TRIM, frame_at(away.x, middle + away.y, degrees), shutters=False)

    for side in SIDES:
        window(b, 0.0, 3.75, 1.0, 1.6, DARK_TRIM, frame_at(side * 7.4, middle, 90.0 * side), shutters=False)


def pear_dome(b, heart: tuple) -> None:
    """Eight shingled faces that swell and close on the neck, with a pale rib on every edge."""
    profile = [(4.75, 11.4), (5.05, 12.5), (4.98, 13.8), (4.5, 15.2), (3.6, 16.6), (2.4, 17.8), (1.5, 18.6)]
    lathe(b, profile, 8, "WoodShingles", SHINGLE_PALE, heart, uv=SHINGLE_TILE)

    for side, ((low_radius, low), (high_radius, high)) in itertools.product(range(8), list(zip(profile, profile[1:]))):
        turn = math.pi / 8.0 + math.tau * side / 8.0
        out = Vector((math.sin(turn), -math.cos(turn), 0.0))
        base = Vector((*heart, 0.0))
        b.beam(base + out * low_radius + Vector((0.0, 0.0, low)), base + out * high_radius + Vector((0.0, 0.0, high)), 0.2, 0.14, "paint", RIB, uv=BOARD_TILE)


def church_porch(b) -> None:
    """Gabled entrance in front of the first arm, with the dark doorway and stone steps."""
    wall(b, (-1.75, 0.2, 0.6), (1.75, 2.0, 4.1), WOOD, sideways=True)
    b.box((-1.85, 0.1, 0.0), (1.85, 2.0, 0.6), "stone", STONE)
    boards(b.prism([(-1.75, 4.1), (1.75, 4.1), (0.0, 5.75)], 0.2, 0.4, "BoardWall", WOOD))
    door(b, 0.0, 0.6, 1.7, 2.35, DARK_TRIM, front=0.2)
    steps(b, 0.0, 3.0, 0.6, 0.05, 3)

    for side in SIDES:
        b.prism([(side * 2.25, 3.62), (0.0, 5.78), (0.0, 5.94), (side * 2.25, 3.78)], -0.35, 2.4, "WoodShingles", SHINGLE, uv=SHINGLE_TILE)
        b.beam((side * 2.25, -0.38, 3.7), (0.0, -0.38, 5.86), 0.2, 0.07, "paint", SHINGLE_PALE, uv=BOARD_TILE)


def build_bell_tower(b, _colors) -> None:
    """Separate bell tower: boarded foot, open gallery with rail, bell, two tiers of shingle roof (6 x 6 m, 14 m)."""
    center = (0.0, 3.0)

    b.box((-2.1, 0.9, 0.0), (2.1, 5.1, 0.4), "stone", STONE)
    wall(b, (-1.9, 1.1, 0.4), (1.9, 4.9, 3.2), WOOD)
    door(b, 0.0, 0.4, 1.1, 1.9, DARK_TRIM, front=1.1)
    b.box((-2.75, 0.25, 3.2), (2.75, 5.75, 3.4), "paint", WOOD_DARK)
    lathe(b, [(0.02, 6.06), (4.55, 6.0), (4.0, 6.5), (2.9, 7.7), (1.55, 9.3)], 4, "WoodShingles", SHINGLE, center, uv=SHINGLE_TILE)
    lathe(b, [(0.02, 10.66), (2.0, 10.6), (1.35, 11.3), (0.75, 11.6), (0.8, 11.8), (0.05, 13.0)], 4, "WoodShingles", SHINGLE, center, uv=SHINGLE_TILE)
    lathe(b, [(0.75, 4.35), (0.6, 4.55), (0.42, 5.1), (0.3, 5.4), (0.08, 5.5)], 12, "metal", srgb("B98A3E"), center, smooth=True)
    b.box((-2.4, 2.9, 5.5), (2.4, 3.1, 5.7), "paint", WOOD_DARK)
    cross(b, center, 12.8, 1.3)

    for degrees in (0.0, 90.0, 180.0, 270.0):
        frame = frame_at(2.6 * math.sin(math.radians(degrees)), 3.0 - 2.6 * math.cos(math.radians(degrees)), degrees)
        bell_gallery_side(b, frame)


def bell_gallery_side(b, frame) -> None:
    b.box((-2.6, 0.0, 4.2), (2.6, 0.1, 4.32), "paint", WOOD_DARK, frame)
    b.box((-2.6, 0.02, 3.75), (2.6, 0.08, 3.85), "paint", WOOD_DARK, frame)
    b.box((-2.6, 0.0, 5.75), (2.6, 0.16, 6.05), "paint", WOOD_DARK, frame)
    b.box((-0.95, 1.6, 9.2), (-0.8, 1.75, 10.8), "paint", WOOD, frame)

    for u in (-2.5, -0.85, 0.85):
        b.box((u - 0.09, 0.0, 3.4), (u + 0.09, 0.18, 5.8), "paint", WOOD, frame)


def build_portal(b, _colors) -> None:
    """Town portal: white octagonal tower with an embroidered band and a zinc onion, a waisted brown pillar on the
    other side, and one long sloping shingle roof between them (14 m wide, opening of 9 m)."""
    tower = (5.6, 0.0)
    cream, teal, red, warm = srgb("F2EFE2"), srgb("5FBF9A"), srgb("C23B3B"), srgb("FFD9A0")
    reach = 1.45 * math.cos(math.pi / 8.0)

    lathe(b, [(1.5, 0.0), (1.5, 1.3)], 8, "plaster", teal, tower)
    lathe(b, [(1.45, 1.3), (1.45, 6.65)], 8, "plaster", cream, tower)
    lathe(b, [(1.45, 4.85), (1.5, 4.9), (1.5, 4.98), (1.45, 5.02)], 8, "paint", red, tower)
    lathe(b, [(1.45, 6.0), (1.5, 6.05), (1.5, 6.13), (1.45, 6.17)], 8, "paint", red, tower)

    for side in range(8):
        angle = math.tau * side / 8.0
        frame = frame_at(tower[0] + reach * math.sin(angle), -reach * math.cos(angle), math.degrees(angle))
        embroider(b, frame, 5.08, 0.115, red)

        if side % 2 == 0:
            window(b, 0.0, 2.1, 0.5, 1.3, {"trim": red}, frame, shutters=False)

    eaves = [(u, d, z) for (u, z), d in itertools.product(((-7.2, 7.0), (7.4, 6.5)), (-1.7, 1.7))]
    b.hull(eaves + [(-6.9, 0.0, 8.6), (7.1, 0.0, 8.1)], "WoodShingles", srgb("A2A6AC"), uv=SHINGLE_TILE)
    tip = onion(b, tower, 7.45, 1.8, srgb("C9D2D8"), 1.75)
    b.sphere((*tower, tip + 0.1), 0.24, "metal", GOLD, segments=8)
    pillar = [(-6.5, 0.0), (-5.1, 0.0), (-4.75, 3.6), (-5.2, 4.7), (-4.9, 7.0), (-6.7, 7.0), (-6.4, 4.7), (-6.85, 3.6)]
    b.prism(pillar, -0.6, 0.6, "BoardWall", srgb("A0543C"), uv=BOARD_TILE)
    b.box((-6.8, -0.75, 0.0), (-4.8, 0.75, 0.35), "stone", STONE)

    for depth in (-1.72, 1.72):
        fringe(b, (-7.2, 7.02), (7.4, 6.52), depth, cream, 0.4)

    for center in (-3.9, 3.4):
        b.box((center - 0.03, -0.03, 5.9), (center + 0.03, 0.03, 6.9), "metal", srgb("3A3A3C"))
        b.box((center - 0.2, -0.2, 5.35), (center + 0.2, 0.2, 5.95), "glow_warm", warm)


def embroider(b, frame, bottom: float, cell: float, tint: tuple) -> None:
    """The cross-stitch band: one little plate per stitch of STAR."""
    stitches = [(row, column) for row, line in enumerate(STAR) for column, mark in enumerate(line) if mark == "#"]
    size = cell * 0.88

    for row, column in stitches:
        u, z = (column - 4.5) * cell, bottom + row * cell
        b.pane([(u, z), (u + size, z), (u + size, z + size), (u, z + size)], -0.015, "paint", tint if row != 3 else srgb("2A2A2E"), frame, facing=-1)


def egg_colors(ring: int, side: int) -> tuple:
    """Colours of the two triangles of one cell: striped ends, gold rings, red and gold teeth, four stitched stars."""
    if ring in (2, 14):
        return "gold", "gold"

    if ring in (3, 13):
        return ("red", "gold") if side % 2 else ("gold", "red")

    if ring in (4, 12):
        return "black", "black"

    if ring < 2 or ring > 14:
        return ("white", "white") if side % 3 == 0 else ("red", "red")

    is_stitch = STAR[ring - 5][side % 9] == "#"
    star = "white" if side // 9 % 2 else "gold"

    return (star, star) if is_stitch else ("black", "black")


def egg_point(ring: int, side: int) -> tuple:
    share = ring / EGG_RINGS
    radius = 1.12 * math.sin(math.pi * share) ** 0.8 * (1.0 + 0.16 * math.cos(math.pi * share)) if 0 < ring < EGG_RINGS else 0.0
    angle = math.tau * (side % EGG_SIDES) / EGG_SIDES

    return radius * math.sin(angle), -radius * math.cos(angle), 1.15 + 3.3 * share


def build_egg(b, _colors) -> None:
    """Painted egg monument on a mound of cut stone (3.7 m wide, 4.5 m tall)."""
    lathe(b, [(1.85, 0.0), (1.7, 0.35), (1.0, 1.1), (0.55, 1.28)], 16, "stone", srgb("B5A68E"))
    b.box((-0.1, -0.1, 0.5), (0.1, 0.1, 0.7), "glass", WHITE)  # escondida: material sem tinta que puxa a fila

    for ring, side in itertools.product(range(EGG_RINGS), range(EGG_SIDES)):
        low, low_next, high_next, high = egg_point(ring, side), egg_point(ring, side + 1), egg_point(ring + 1, side + 1), egg_point(ring + 1, side)
        first, second = egg_colors(ring, side)

        if ring > 0:
            b.cell([low, low_next, high_next], srgb(EGG_COLORS[first]))

        if ring < EGG_RINGS - 1:
            b.cell([low, high_next, high], srgb(EGG_COLORS[second]))


def build_umbrella_pine(b, _colors) -> None:
    """Tall bare trunk with candle-holder branches that curve up to flat tufts (16 m, crown 11 m wide)."""
    dice = random.Random(31)
    tiers = [(height, reach, (index + dice.uniform(-0.2, 0.2)) / count) for height, count, reach in ((10.6, 8, 4.4), (12.2, 7, 4.3), (13.7, 5, 2.8)) for index in range(count)]

    lathe(b, [(0.5, -0.3), (0.36, 0.6), (0.3, 5.0), (0.24, 10.5), (0.14, 14.6)], 8, "bark", WHITE, smooth=True, uv=("world", 2.0))
    tuft(b, Vector((0.0, 0.0, 14.9)), 1.7, dice)

    for height, reach, share in tiers:
        angle = math.tau * share + height
        length = reach * dice.uniform(0.85, 1.1)
        away = Vector((math.cos(angle), math.sin(angle), 0.0))
        root = Vector((0.0, 0.0, height))
        knee = root + away * length * 0.6 - Vector((0.0, 0.0, 0.1))
        tip = root + away * length + Vector((0.0, 0.0, 1.25))
        b.beam(root, knee, 0.15, 0.15, "bark", WHITE, uv=("world", 2.0))
        b.beam(knee, tip, 0.1, 0.1, "bark", WHITE, uv=("world", 2.0))
        tuft(b, tip, 1.5, dice)
        tuft(b, knee.lerp(tip, 0.45) + away.cross(Vector((0.0, 0.0, 1.0))) * 0.9, 1.1, dice)


def tuft(b, center, size: float, dice) -> None:
    """Pompom of the umbrella pine: two spiky layers, dark under and light on top. Solid on purpose: cards with
    cut-out needles thin out and flicker far away."""
    layers = ((0.0, 1.0, -0.22, 0.12, "2E5230"), (0.16, 0.68, 0.0, 0.42, "5C8A3C"))

    for rise, reach, under, top, tint in layers:
        turn = dice.uniform(0.0, math.tau)
        rim = [center + Vector((math.cos(angle) * long, math.sin(angle) * long, (rise + 0.06 * (index % 2)) * size)) for index, angle, long in spikes(turn, reach * size)]

        for cap, order in ((under, -1), (top, 1)):
            tip = center + Vector((0.0, 0.0, (rise + cap) * size))

            for start, end in zip(rim, rim[1:] + rim[:1]):
                b.cell([tip, start, end][::order], srgb(tint))


def spikes(turn: float, reach: float) -> list:
    """(index, angle, length) of the 18 corners of a nine-point star."""
    return [(index, turn + math.tau * index / 18.0, reach * (1.0 if index % 2 == 0 else 0.66)) for index in range(18)]


def build_wheat(b, _colors) -> None:
    """Patch of ripe wheat, 2.4 x 1.2 m, repeated over the field."""
    dice = random.Random(7)
    up = Vector((0.0, 0.0, 1.0))

    for column, row in itertools.product(range(5), range(3)):
        root = Vector(((column - 2.0) * 0.48 + dice.uniform(-0.1, 0.1), (row - 1.0) * 0.4 + dice.uniform(-0.1, 0.1), -0.03))
        angle = dice.uniform(-0.9, 0.9)
        across = Vector((math.cos(angle), math.sin(angle), 0.0)) * 0.46
        lean = Vector((dice.uniform(-0.2, 0.2), dice.uniform(-0.3, 0.3), 0.0))
        b.card(root, across, up * dice.uniform(0.95, 1.15) + lean, (0.02, 0.0, 0.98, 0.99), "crop", WHITE, up)


MODELS = {
    "wheat_patch": build_wheat,
    "dome_church": build_church,
    "dome_bell_tower": build_bell_tower,
    "dome_portal": build_portal,
    "dome_egg": build_egg,
    "umbrella_pine": build_umbrella_pine,
}
