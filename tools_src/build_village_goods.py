"""What a village leaves out of doors: haystack, goods on the stalls, well, washing line, flower bed, flower tub and
sidewalk, and the trees of the villages (umbrella pine, shade tree). Used by every village of floor 1
(features/wilds/wilds_place_shapes.gd). Pure Python, no Blender.

Usage: python tools_src/build_village_goods.py [--preview=<folder>] [name ...]
"""

import itertools
import math
import random
import sys
from pathlib import Path

import numpy

sys.path.insert(0, str(Path(__file__).resolve().parent))

from village_sculpt import UP, Sculpt, point, round_point, unit  # noqa: E402

OUTPUT_DIR = Path(__file__).resolve().parent.parent / "art" / "town" / "village_goods"
WOOD, DARK_WOOD, PALE_WOOD = "85603C", "5C4129", "B08A5A"
STONE, PALE_STONE = "A79E90", "C2B8A6"
STRAW = ("E3BC5C", "D2A544", "F0D07E", "C29238")
LEAVES = ("4E8A36", "3C7430", "6BA344")
TABLE = 0.84  # altura do tampo da banca (art/props/Stall_Empty)


def build_haystack(s: Sculpt) -> None:
    """Uneven mound of hay around a pole, combed downward, with loose straw and a fork left in it."""
    sides = 13
    profile = [(1.42, 0.0), (1.5, 0.28), (1.36, 0.75), (1.18, 1.2), (0.86, 1.65), (0.48, 2.02), (0.16, 2.24)]
    lean = [1.0 + 0.1 * math.sin(side * 1.7) + s.dice.uniform(-0.06, 0.06) for side in range(sides)]
    rings = [[round_point(math.tau * (side + 0.35 * (row % 2)) / sides, radius * lean[side] * s.dice.uniform(0.95, 1.05), height + s.dice.uniform(-0.05, 0.05)) for side in range(sides)] for row, (radius, height) in enumerate(profile)]

    for low, high in zip(rings, rings[1:]):
        for side in range(sides):
            after = (side + 1) % sides
            out = (low[side] + low[after]) * (1, 0, 1)
            s.face([low[after], low[side], high[side], high[after]], s.dice.choice(STRAW[:2]), out + UP * 0.9)

    s.face(list(reversed(rings[-1])), STRAW[2], UP)

    for _index in range(150):
        angle, share = s.dice.uniform(0.0, math.tau), s.dice.random() ** 0.8
        row = min(int(share * 6.0), 5)
        radius = profile[row][0] + (profile[row + 1][0] - profile[row][0]) * (share * 6.0 - row)
        height = profile[row][1] + (profile[row + 1][1] - profile[row][1]) * (share * 6.0 - row)
        root = round_point(angle, radius * 0.97, height + 0.12)
        s.leaf(root, round_point(angle + s.dice.uniform(-0.5, 0.5), 0.55, -0.55), s.dice.uniform(0.3, 0.55), 0.055, s.dice.choice(STRAW), 0.1, round_point(angle, 0.6, 0.8))

    for _index in range(26):
        angle = s.dice.uniform(0.0, math.tau)
        s.leaf(round_point(angle, s.dice.uniform(1.4, 1.75), 0.04), round_point(angle + s.dice.uniform(-1.2, 1.2), 1.0, 0.05), 0.45, 0.06, s.dice.choice(STRAW), 0.0)

    s.stick((0.0, 2.0, 0.0), (0.04, 2.75, 0.02), 0.05, DARK_WOOD)
    s.stick((1.05, 0.0, 1.35), (0.8, 1.75, 0.85), 0.028, WOOD)

    for prong in (-0.09, 0.0, 0.09):
        s.stick((0.8 + prong, 1.72, 0.85), (0.76 + prong * 1.1, 2.08, 0.75), 0.014, "6E6E70", 4)


def basket(s: Sculpt, x: float, z: float, radius: float, height: float) -> None:
    s.at(x, TABLE, z)
    s.lathe([(radius * 0.74, 0.0), (radius * 0.88, height * 0.5), (radius, height)], 9, "B98A4C", is_capped=False)
    s.lathe([(radius * 1.08, height * 0.82), (radius * 1.1, height), (radius * 0.9, height * 1.02)], 9, "8F6534", is_capped=False)
    s.lathe([(radius * 0.92, height * 0.75), (radius * 0.4, height * 0.95)], 9, "5F4426")


def heap(s: Sculpt, x: float, z: float, radius: float, top: float, size: float, colors: tuple, count: int) -> None:
    """Fruit piled in a basket: a ring, a smaller ring and one on top."""
    s.at()

    for index in range(count):
        layer = 0 if index < count * 0.62 else 1 if index < count - 1 else 2
        angle = index * 2.4 + layer
        reach = (radius * 0.66, radius * 0.3, 0.0)[layer] * s.dice.uniform(0.88, 1.08)
        middle = (x + math.cos(angle) * reach, TABLE + top + size * (0.35 + layer * 0.85), z + math.sin(angle) * reach)
        s.ball(middle, (size, size * s.dice.uniform(0.9, 1.0), size), s.dice.choice(colors), 6, 3)


def build_fruit_stall(s: Sculpt) -> None:
    """Baskets of apples, oranges and greens, pumpkins at the foot."""
    for x, z, fruit in ((-0.6, 0.1, ("C8352C", "D9503A", "B52B2B")), (-0.02, 0.14, ("F09A2E", "E8842A", "F5AD45")), (0.58, 0.08, ("8DB24A", "7CA33C", "A8C560"))):
        basket(s, x, z, 0.26, 0.17)
        heap(s, x, z, 0.26, 0.16, 0.088, fruit, 11)

    for x, colors in ((-0.36, ("7A4FA0",)), (0.28, ("F2D04C",))):
        heap(s, x, -0.22, 0.17, 0.02, 0.07, colors, 7)

    for x, size in ((-0.72, 0.2), (-0.34, 0.15)):
        s.at(x, 0.0, 0.72)
        s.ball((0.0, size * 0.72, 0.0), (size, size * 0.76, size), "E07B28", 8, 3)
        s.stick((0.0, size * 1.4, 0.0), (0.03, size * 1.85, 0.0), 0.02, "6B7A34", 4)


def build_bread_stall(s: Sculpt) -> None:
    """Loaves on a cloth, long loaves in a basket, cheese with a slice cut out."""
    s.at(0.0, TABLE)
    s.box((1.2, 0.015, 0.78), (-0.22, 0.008, 0.02), "F2ECDD")
    s.face([point(-0.8, 0.0, 0.43), point(0.36, 0.0, 0.43), point(0.36, 0.0, 0.45), point(-0.8, 0.0, 0.45)], "F2ECDD")
    s.face([point(-0.8, -0.2, 0.46), point(-0.22, -0.28, 0.47), point(-0.22, 0.01, 0.45), point(-0.8, 0.01, 0.45)], "F2ECDD", (0, 0.4, 1))
    s.face([point(-0.22, -0.28, 0.47), point(0.36, -0.2, 0.46), point(0.36, 0.01, 0.45), point(-0.22, 0.01, 0.45)], "E9E0CC", (0, 0.4, 1))

    for x, z, lift in ((-0.62, 0.16, 0.0), (-0.3, 0.2, 0.0), (0.02, 0.16, 0.0), (-0.48, -0.12, 0.0), (-0.14, -0.1, 0.0), (-0.36, 0.05, 0.13), (-0.1, 0.06, 0.13)):
        s.at(x, TABLE + 0.015 + lift, z, s.dice.uniform(-0.3, 0.3))
        s.ball((0.0, 0.065, 0.0), (0.16, 0.085, 0.105), s.dice.choice(("B8783A", "A86A30", "C88C4C")), 8, 3)

        for cut in (-0.06, 0.02, 0.1):
            s.face([point(cut - 0.02, 0.146, 0.05), point(cut + 0.015, 0.146, 0.05), point(cut + 0.03, 0.146, -0.05), point(cut - 0.005, 0.146, -0.05)], "EBCB92")

    basket(s, 0.62, -0.1, 0.19, 0.24)
    s.at(0.62, TABLE, -0.1)

    for index in range(6):
        angle = index * 1.05
        s.stick(round_point(angle, 0.07, 0.1), round_point(angle, 0.15, 0.56 + 0.05 * (index % 2)), 0.042, s.dice.choice(("C08442", "AE7034")), 6, 0.03)

    s.at(0.6, TABLE, 0.24)
    s.lathe([(0.15, 0.0), (0.16, 0.05), (0.15, 0.11)], 10, "E9C25A")


def build_cloth_stall(s: Sculpt) -> None:
    """Bolts of cloth in a pile, one unrolled over the front, pots."""
    bolts = ("B8473F", "3F6C9B", "E2B44C", "4E8A5C", "8B5A93", "EFE6D2", "C96F3B")

    for index, color in enumerate(bolts):
        row, place = (0, index) if index < 4 else (1, index - 4)
        x = -0.72 + place * 0.2 + row * 0.1
        s.at(x, TABLE + 0.095 + row * 0.165, -0.02)
        s.stick((0.0, 0.0, -0.36), (0.0, 0.0, 0.34), 0.098, color, 8)
        s.stick((0.0, 0.0, 0.34), (0.0, 0.0, 0.37), 0.04, PALE_WOOD, 6)

    s.at(0.36, TABLE)
    folds = [(0.0, -0.3), (0.02, 0.1), (0.015, 0.45), (-0.16, 0.49), (-0.42, 0.485), (-0.55, 0.51)]

    for strip in range(6):
        left, right, tint = -0.27 + strip * 0.09, -0.18 + strip * 0.09, "3F8C8C" if strip % 2 else "58A8A2"
        wave = [0.012 * (-1) ** (strip + step) for step in (0, 1)]

        for (low_y, low_z), (high_y, high_z) in zip(folds[1:], folds):
            s.face([point(left, low_y, low_z + wave[0]), point(right, low_y, low_z + wave[1]), point(right, high_y, high_z + wave[1]), point(left, high_y, high_z + wave[0])], tint)

    for x, z, size, color in ((0.74, 0.18, 0.1, "B5623B"), (0.76, -0.14, 0.13, "8E4B32")):
        s.at(x, TABLE, z)
        s.lathe([(size * 0.6, 0.0), (size, size * 0.9), (size * 0.8, size * 1.7), (size * 0.45, size * 2.0), (size * 0.6, size * 2.3)], 9, color)


def build_well(s: Sculpt) -> None:
    """Round well of loose stones, two posts, windlass with rope and bucket, small shingle roof."""
    for course in range(4):
        for index in range(11):
            angle = math.tau * (index + 0.5 * (course % 2)) / 11.0
            wide = s.dice.uniform(0.47, 0.53)
            middle = round_point(angle, 0.86 + s.dice.uniform(-0.02, 0.03), 0.12 + course * 0.22)
            s.at(*middle, yaw=math.pi / 2.0 - angle)
            s.box((wide, 0.21, 0.28), (0.0, 0.0, 0.0), s.dice.choice((STONE, PALE_STONE, "938B80")), 0.9)

    for index in range(9):
        angle = math.tau * index / 9.0
        s.at(*round_point(angle, 0.86, 0.94), yaw=math.pi / 2.0 - angle)
        s.box((0.62, 0.1, 0.36), (0.0, 0.0, 0.0), PALE_STONE, 0.92)

    s.at()
    s.face([round_point(-math.tau * side / 11.0, 0.74, 0.45) for side in range(11)], "1E3A46")

    for side in (-1.0, 1.0):
        s.box((0.14, 2.2, 0.14), (side * 0.98, 1.1, 0.0), DARK_WOOD)
        s.stick((side * 0.98, 1.75, 0.0), (side * 0.6, 2.12, 0.0), 0.045, WOOD, 4)

    s.stick((-0.98, 1.5, 0.0), (1.14, 1.5, 0.0), 0.085, WOOD, 7)
    s.stick((1.14, 1.5, 0.0), (1.14, 1.2, 0.12), 0.03, DARK_WOOD, 4)
    s.stick((1.1, 1.2, 0.12), (1.36, 1.2, 0.12), 0.03, PALE_WOOD, 5)

    for turn in range(5):
        s.stick((-0.2 + turn * 0.06, 1.5, 0.0), (-0.15 + turn * 0.06, 1.5, 0.0), 0.105, "CDB88C", 7)

    s.stick((0.08, 1.46, 0.09), (0.08, 1.2, 0.1), 0.014, "CDB88C", 4)
    s.at(0.08, 0.92, 0.1)
    s.lathe([(0.12, 0.0), (0.16, 0.24)], 8, PALE_WOOD, is_capped=False)
    s.lathe([(0.15, 0.05), (0.165, 0.09)], 8, "5A5A5E", is_capped=False)
    s.lathe([(0.15, 0.2), (0.02, 0.21)], 8, "3E7488")

    for side in (-1.0, 1.0):
        for row in range(4):
            for column in range(6):
                low, high = 0.86 - row * 0.21, 0.86 - row * 0.21 - 0.27
                x = -1.2 + column * 0.4 + 0.2 * (row % 2) - 0.1
                y_low, y_high = 2.78 - low * 0.68 + row * 0.012, 2.78 - max(high, 0.0) * 0.68 + row * 0.012
                s.at(yaw=0.0 if side > 0 else math.pi)
                s.face([point(x, y_low, low), point(x + 0.39, y_low - 0.015, low), point(x + 0.39, y_high, max(high, 0.0)), point(x, y_high, max(high, 0.0))], s.dice.choice(("A4553A", "94492F", "B5654A")), both_sides=True)

    s.at()
    s.stick((-1.34, 2.8, 0.0), (1.34, 2.8, 0.0), 0.06, DARK_WOOD, 5)


def garment(s: Sculpt, x: float, width: float, drop: float, color: str, top: float) -> None:
    """Cloth hanging from the line, with folds that open toward the hem."""
    columns, rows = 6, 3
    edge = lambda column, row: point(x + width * (column / columns - 0.5) * (1.0 - 0.04 * row), top - drop * row / rows, 0.05 * row / rows * math.sin(column * 2.1 + x) + 0.02 * row)  # noqa: E731

    for column in range(columns):
        tint = s.shade(color, 0.09)

        for row in range(rows):
            s.face([edge(column, row + 1), edge(column + 1, row + 1), edge(column + 1, row), edge(column, row)], tint, (0.35 * math.cos(column * 2.1 + x), 0.45, 1.0), both_sides=True)

    for side in (-0.42, 0.42):
        s.box((0.025, 0.09, 0.04), (x + width * side, top + 0.02, 0.0), PALE_WOOD)


def build_clothesline(s: Sculpt) -> None:
    """Two leaning posts, a rope that sags with the wet washing, and a laundry basket."""
    sag = lambda x: 2.0 - 0.2 * (1.0 - (x / 2.4) ** 2)  # noqa: E731

    for side in (-1.0, 1.0):
        s.stick((side * 2.5, -0.1, 0.0), (side * 2.4, 2.12, 0.0), 0.06, DARK_WOOD, 6, 0.05)
        s.stick((side * 3.0, 0.0, 0.0), (side * 2.42, 1.95, 0.0), 0.015, "CDB88C", 4)

    for step in range(8):
        left, right = -2.4 + step * 0.6, -1.8 + step * 0.6
        s.stick((left, sag(left), 0.0), (right, sag(right), 0.0), 0.014, "E0D2AE", 4)

    garment(s, -1.55, 1.15, 1.25, "F4F0E6", sag(-1.5))
    garment(s, -0.45, 0.62, 0.8, "5B88B4", sag(-0.45))
    garment(s, -0.86, 0.16, 0.36, "5B88B4", sag(-0.86))
    garment(s, -0.05, 0.16, 0.36, "5B88B4", sag(-0.05))
    garment(s, 0.62, 0.9, 1.1, "C9574A", sag(0.6))
    garment(s, 1.45, 0.5, 0.95, "E8D9B4", sag(1.45))
    garment(s, 2.02, 0.3, 0.6, "7E9E5C", sag(2.0))
    s.at(1.2, 0.0, 0.7)
    s.lathe([(0.24, 0.0), (0.34, 0.3)], 9, "B98A4C", is_capped=False)
    s.lathe([(0.36, 0.26), (0.36, 0.31), (0.3, 0.31)], 9, "8F6534", is_capped=False)
    s.ball((0.0, 0.28, 0.0), (0.29, 0.12, 0.29), "F0EADB", 7, 2)


def rosette(s: Sculpt, x: float, y: float, z: float, count: int, length: float) -> None:
    for index in range(count):
        angle = index * 2.4 + x * 5.0
        s.leaf((x, y, z), round_point(angle, 1.0, s.dice.uniform(0.35, 1.1)), length * s.dice.uniform(0.8, 1.15), length * 0.42, s.dice.choice(LEAVES), 0.35)


def salvia(s: Sculpt, x: float, y: float, z: float, height: float, colors: tuple) -> None:
    """Flower spike: whorls of small petals, shorter toward the tip."""
    s.stick((x, y, z), (x, y + height * 0.6, z), 0.012, "4E7A36", 3)

    for whorl in range(5):
        level = y + height * (0.42 + whorl * 0.13)

        for petal in range(4 if whorl < 4 else 3):
            angle = petal * math.tau / 4.0 + whorl * 0.8
            s.leaf((x, level, z), round_point(angle, 1.0, 0.75 + whorl * 0.3), 0.11 - whorl * 0.012, 0.085, s.dice.choice(colors), 0.1, is_simple=True)


def build_flower_bed(s: Sculpt) -> None:
    """Bed edged with rough stones, red salvia between green and a low line of yellow."""
    s.box((2.2, 0.16, 0.8), (0.0, 0.08, 0.0), "5A4030")

    for side in (-1.0, 1.0):
        for index in range(5):
            s.at(-0.96 + index * 0.48, 0.1, side * 0.45, s.dice.uniform(-0.05, 0.05))
            s.box((0.46, s.dice.uniform(0.2, 0.26), 0.16), (0.0, 0.0, 0.0), s.dice.choice((STONE, PALE_STONE)), 0.86)

        s.at(side * 1.16, 0.1, 0.0, math.pi / 2.0)
        s.box((0.82, 0.22, 0.15), (0.0, 0.0, 0.0), STONE, 0.86)

    s.at()

    for index in range(14):
        x, z = -0.94 + index * 0.145, (-0.2, 0.1, -0.02)[index % 3]
        rosette(s, x, 0.15, z, 6, 0.24)
        salvia(s, x, 0.16, z, s.dice.uniform(0.46, 0.62), ("D8232A", "C4161F", "EA3B38"))

    for index in range(9):
        blossom(s, -0.92 + index * 0.23, 0.27, 0.3, 0.055, "F6C93A")


def blossom(s: Sculpt, x: float, y: float, z: float, size: float, color: str, way=UP) -> None:
    """Five petals and an eye, tipped toward `way`."""
    for petal in range(5):
        s.leaf((x, y, z), round_point(petal * math.tau / 5.0, 1.0, 0.25) + numpy.asarray(way) * 0.35, size, size * 0.85, color, 0.1, way)

    s.ball((x, y + size * 0.2, z), (size * 0.25,) * 3, "F3D35A", 4, 1)


def build_flower_tub(s: Sculpt) -> None:
    """Half barrel full of leaves and mixed flowers."""
    s.lathe([(0.36, 0.0), (0.44, 0.22), (0.46, 0.46)], 12, WOOD, is_capped=False)
    s.lathe([(0.475, 0.34), (0.485, 0.41)], 12, "57585C", is_capped=False)
    s.lathe([(0.415, 0.07), (0.43, 0.13)], 12, "57585C", is_capped=False)
    s.lathe([(0.44, 0.42), (0.2, 0.5)], 12, "4A3526")

    s.ball((0.0, 0.5, 0.0), (0.4, 0.24, 0.4), "3A6E2C", 9, 3)

    for index in range(40):
        angle, reach = index * 2.4, 0.42 * math.sqrt((index + 0.5) / 40.0)
        s.leaf(round_point(angle, reach * 0.9, 0.72 - reach * 0.55), round_point(angle, 0.5 + reach * 2.0, 0.75 - reach), s.dice.uniform(0.2, 0.3), 0.17, s.dice.choice(LEAVES), 0.25, round_point(angle, 0.5, 0.9), is_simple=True)

    for index in range(13):
        angle, reach = index * 2.4 + 0.6, 0.38 * math.sqrt((index + 0.4) / 13.0)
        color = ("E8506E", "F7F1E4", "F3B73C", "D8343A")[index % 4]
        way = round_point(angle, reach * 1.6, 0.9)
        blossom(s, *round_point(angle, reach + 0.06, 0.9 - reach * 0.62), 0.1, color, way)


def build_fence(s: Sculpt) -> None:
    """One metre of picket fence along x (the game stretches it): a post, two rails and pointed pickets."""
    s.box((0.055, 1.15, 0.13), (-0.47, 0.5, 0.0), DARK_WOOD)

    for height in (0.36, 0.76):
        for z, order in ((0.025, 1), (-0.025, -1)):
            s.face([point(-0.5, height - 0.05, z), point(0.5, height - 0.05, z), point(0.5, height + 0.05, z), point(-0.5, height + 0.05, z)][::order], WOOD)

        s.face([point(-0.5, height + 0.05, 0.025), point(0.5, height + 0.05, 0.025), point(0.5, height + 0.05, -0.025), point(-0.5, height + 0.05, -0.025)], WOOD)

    for index in range(6):
        x, top, color = -0.32 + index * 0.15, 0.9 + s.dice.uniform(-0.04, 0.05), s.shade(PALE_WOOD, 0.08)
        outline = [(x - 0.026, 0.06), (x + 0.026, 0.06), (x + 0.026, top), (x, top + 0.09), (x - 0.026, top)]

        for z, order in ((0.065, 1), (0.03, -1)):
            s.face([point(side, height, z) for side, height in outline][::order], color)


def build_sidewalk(s: Sculpt) -> None:
    """Two metres of sidewalk along x, 1.4 m deep, 12 cm above the roadway (+z): curb stones with a cut edge and two
    rows of flags over dark joints."""
    height, start = 0.12, -1.0
    s.face([point(-1.0, height - 0.02, 0.6), point(1.0, height - 0.02, 0.6), point(1.0, height - 0.02, -0.7), point(-1.0, height - 0.02, -0.7)], "6F675C")
    s.face([point(1.0, -0.1, -0.7), point(-1.0, -0.1, -0.7), point(-1.0, height, -0.7), point(1.0, height, -0.7)], STONE)

    for length in (0.62, 0.74, 0.64):
        low, high, top = start + 0.008, start + length - 0.008, height + s.dice.uniform(0.01, 0.025)
        color = s.shade(s.dice.choice(("CBC2B2", "BDB4A5", "D4CCBD")), 0.04)
        outline = [(0.7, -0.12), (0.7, top - 0.04), (0.66, top), (0.46, top), (0.46, height - 0.03)]

        for (z_low, y_low), (z_high, y_high) in zip(outline, outline[1:]):
            s.face([point(low, y_low, z_low), point(high, y_low, z_low), point(high, y_high, z_high), point(low, y_high, z_high)], color)

        start += length

    for end in (-1.0, 1.0):
        s.face([point(end, -0.12, 0.69 * end), point(end, -0.12, -0.7 * end), point(end, height, -0.7 * end), point(end, height, 0.69 * end)], STONE)

    for back, front, cuts in ((-0.7, -0.13, (-1.0, -0.36, 0.38, 1.0)), (-0.13, 0.46, (-1.0, -0.62, 0.06, 0.7, 1.0))):
        for left, right in zip(cuts, cuts[1:]):
            tilt = s.dice.uniform(-0.004, 0.004)
            s.face([point(left + 0.012, height + tilt, front - 0.012), point(right - 0.012, height - tilt, front - 0.012), point(right - 0.012, height - tilt, back + 0.012), point(left + 0.012, height + tilt, back + 0.012)], s.dice.choice(("B9AD9B", "AC9F8D", "C4B9A8", "B4A48F")))


def pine_tuft(s: Sculpt, middle, size: float) -> None:
    """Flat pompom of needles: a ragged star on top of a wider one, over a belly lit as foliage and not as a ceiling."""
    middle, turn = numpy.asarray(middle, dtype=float), s.dice.uniform(0.0, math.tau)
    star = lambda reach, height, step: [middle + round_point(math.tau * index / 18.0 + step, reach * size * (1.0 if index % 2 == 0 else 0.68) * s.dice.uniform(0.92, 1.08), height * size) for index in range(18)]  # noqa: E731
    low, high = star(1.0, 0.04, turn), star(0.7, 0.24, turn + 0.17)
    belly, crown, top = middle - UP * 0.2 * size, middle + UP * 0.3 * size, middle + UP * 0.56 * size

    for start, end in zip(range(18), [*range(1, 18), 0]):
        out = unit((low[start] + low[end]) / 2.0 - middle)
        s.face([belly, low[start], low[end]], "4C7A3C", out + UP * 0.35)
        s.face([crown, low[end], low[start]], "528442", out * 0.6 + UP)
        s.face([top, high[end], high[start]], "6E9C48", out * 0.5 + UP)


def pine_branches() -> list:
    """(height, angle, length) of the branches: the same ones in the near and in the far model."""
    dice = random.Random(23)

    return [(height, math.tau * (index + dice.uniform(-0.2, 0.2)) / count + height, reach * dice.uniform(0.88, 1.1)) for height, count, reach in ((10.7, 8, 4.4), (12.2, 7, 3.9), (13.5, 5, 2.5)) for index in range(count)]


def build_umbrella_pine_far(s: Sculpt) -> None:
    """The umbrella pine seen from afar, and the shape of its shadow: the same crown with one plain disc a branch."""
    s.lathe([(0.5, -0.3), (0.3, 5.0), (0.14, 14.6)], 5, "6E5A48", is_capped=False)
    pine_disc(s, point(0.0, 14.8, 0.0), 1.8)

    for height, angle, length in pine_branches():
        pine_disc(s, round_point(angle, length * 0.94, height + 1.1), 2.0)


def pine_disc(s: Sculpt, middle, size: float) -> None:
    rim = [middle + round_point(math.tau * index / 8.0 + size, size * s.dice.uniform(0.8, 1.0), 0.0) for index in range(8)]

    for start, end in zip(rim, [*rim[1:], rim[0]]):
        out = unit((start + end) / 2.0 - middle)
        s.face([middle - UP * 0.2 * size, start, end], "4C7A3C", out + UP * 0.35)
        s.face([middle + UP * 0.5 * size, end, start], "649145", out * 0.5 + UP)


def build_umbrella_pine(s: Sculpt) -> None:
    """Tall bare trunk with candle-holder branches that curve up to flat tufts (16 m, crown 11 m wide)."""
    s.lathe([(0.52, -0.3), (0.37, 0.6), (0.31, 5.0), (0.24, 10.5), (0.14, 14.6)], 8, "6E5A48", is_capped=False)
    pine_tuft(s, (0.0, 14.8, 0.0), 1.8)

    for height, angle, length in pine_branches():
        away, root = round_point(angle, 1.0, 0.0), point(0.0, height, 0.0)
        knee, tip = root + away * length * 0.6 - UP * 0.1, root + away * length + UP * 1.2
        s.stick(root, knee, 0.085, "6A5645", 4, 0.07)
        s.stick(knee, tip, 0.07, "6A5645", 4, 0.04)
        pine_tuft(s, tip, 1.75)
        pine_tuft(s, knee + (tip - knee) * 0.4 + round_point(angle + math.pi / 2.0, 1.0, 0.1), 1.3)


TREE_TONES = ("3C6C2E", "467A33", "548A3A", "629A42", "72AA4A")


SHADE_LUMPS = ((0.0, 6.3, 0.0, 1.9), (1.7, 5.0, 0.4, 1.7), (-1.5, 5.1, 0.9, 1.75), (0.3, 4.7, -1.7, 1.7), (0.5, 4.4, 1.7, 1.55), (-1.2, 4.5, -1.1, 1.5))


def build_shade_tree_far(s: Sculpt) -> None:
    """The shade tree seen from afar, and the shape of its shadow: the same lumps as plain faceted balls."""
    s.lathe([(0.36, -0.2), (0.2, 3.8)], 5, "6B5240", is_capped=False)

    for x, y, z, size in SHADE_LUMPS:
        crown_ball(s, x, y, z, size)


def build_shade_tree(s: Sculpt) -> None:
    """Broad yard tree, 8 m tall with a full crown 6.5 m wide."""
    s.lathe([(0.42, -0.2), (0.28, 0.5), (0.24, 2.4), (0.18, 3.6)], 7, "6B5240", 0.08, is_capped=False)
    heart = point(0.0, 5.0, 0.0)

    for x, y, z, size in SHADE_LUMPS:
        s.stick((0.0, 2.6, 0.0), (x * 0.7, y - size * 0.6, z * 0.7), 0.09, "6B5240", 4, 0.05)
        foliage_lump(s, point(x, y, z), size, heart)


FRUIT_LUMPS = ((0.0, 3.9, 0.0, 1.25), (1.0, 3.2, 0.3, 1.1), (-0.9, 3.3, 0.5, 1.1), (0.2, 3.1, -1.0, 1.05))


def build_fruit_tree(s: Sculpt) -> None:
    """Low yard tree, 5 m tall, with a round crown hung with red and orange fruit."""
    s.lathe([(0.24, -0.2), (0.17, 0.4), (0.15, 1.8), (0.11, 2.4)], 6, "6B5240", 0.08, is_capped=False)
    heart = point(0.0, 3.3, 0.0)

    for x, y, z, size in FRUIT_LUMPS:
        s.stick((0.0, 1.7, 0.0), (x * 0.6, y - size * 0.6, z * 0.6), 0.06, "6B5240", 4, 0.035)
        foliage_lump(s, point(x, y, z), size, heart)

    for index in range(26):
        x, y, z, size = FRUIT_LUMPS[index % 4]
        way = round_point(index * 2.4, 0.8, s.dice.uniform(-0.75, 0.25))
        s.ball(tuple(point(x, y, z) + unit(way) * size * 0.9), (0.11, 0.11, 0.11), s.dice.choice(("C8352C", "D9503A", "E8842A")), 4, 1)


def build_fruit_tree_far(s: Sculpt) -> None:
    """The fruit tree seen from afar, and the shape of its shadow."""
    s.lathe([(0.22, -0.2), (0.12, 2.6)], 5, "6B5240", is_capped=False)

    for x, y, z, size in FRUIT_LUMPS:
        crown_ball(s, x, y, z, size)


def crown_ball(s: Sculpt, x: float, y: float, z: float, size: float) -> None:
    """Faceted lump of a far crown: three rings of seven and a tip, each face its own green."""
    rows = [[point(x, y, z) + round_point(math.tau * (side + 0.5 * row) / 7.0, reach * size * s.dice.uniform(0.92, 1.1), height * size) for side in range(7)] for row, (reach, height) in enumerate(((0.62, -0.62), (1.06, -0.12), (0.82, 0.5)))]
    crown = [*zip(rows, rows[1:]), (rows[2], [point(x, y + size * 0.92, z)] * 7)]

    for row, side in itertools.product(range(3), range(7)):
        low, high = crown[row]
        after = (side + 1) % 7
        corners = [low[after], low[side], high[side], high[after]][:4 if row < 2 else 3]
        s.face(corners, s.dice.choice(TREE_TONES[row:row + 3]), unit(sum(corners) / len(corners) - point(0.0, y - 0.4, 0.0)) + UP * 0.5)


def foliage_lump(s: Sculpt, middle, size: float, heart) -> None:
    """Dark ball under a skin of ragged leaf stars that overlap like shingles; light comes from the heart of the crown."""
    s.ball(tuple(middle), (size * 0.84, size * 0.74, size * 0.84), "35602C", 7, 2)

    for index in range(11):
        height = 1.0 - (index + 0.5) * 2.0 / 13.0
        way = round_point(index * 2.4 + size, math.sqrt(1.0 - height * height), height)
        root = middle + way * size * (0.9, 0.78, 0.9)
        light = way + unit(root - heart) * 0.8 + UP * 0.5
        leaf_star(s, root, way, size * s.dice.uniform(0.5, 0.66), TREE_TONES[min(int((height + 0.75) * 3.2), 4)], light)


def leaf_star(s: Sculpt, root, way, reach: float, tone: str, light) -> None:
    """Five-point cap laid on the crown, its points bent back over it and some longer than others."""
    across = unit(numpy.cross(way, (0.31, 0.2, 0.93)))
    other, turn = numpy.cross(way, across), s.dice.uniform(0.0, math.tau)
    rim = []

    for index in range(10):
        angle, long = turn + math.tau * index / 10.0, reach * (s.dice.uniform(0.95, 1.25) if index % 2 == 0 else 0.62)
        rim.append(root + (across * math.cos(angle) + other * math.sin(angle)) * long - way * long * 0.5)

    for index in range(10):
        s.face([root + way * reach * 0.14, rim[index], rim[(index + 1) % 10]], tone, light)


MODELS = {
    "haystack": build_haystack,
    "stall_fruit": build_fruit_stall,
    "stall_bread": build_bread_stall,
    "stall_cloth": build_cloth_stall,
    "well": build_well,
    "clothesline": build_clothesline,
    "flower_bed": build_flower_bed,
    "flower_tub": build_flower_tub,
    "fence": build_fence,
    "sidewalk": build_sidewalk,
    "umbrella_pine": build_umbrella_pine,
    "shade_tree": build_shade_tree,
    "umbrella_pine_far": build_umbrella_pine_far,
    "shade_tree_far": build_shade_tree_far,
    "fruit_tree": build_fruit_tree,
    "fruit_tree_far": build_fruit_tree_far,
}


def build_all(models: dict) -> None:
    """Build the models named in the arguments (all of them without any)."""
    folder = next((argument.removeprefix("--preview=") for argument in sys.argv if argument.startswith("--preview=")), "")
    wanted = [argument for argument in sys.argv[1:] if not argument.startswith("--")]

    for seed, (name, build) in enumerate(models.items()):
        if wanted and name not in wanted:
            continue

        sculpt = Sculpt(seed + 11)
        build(sculpt)
        sculpt.save(OUTPUT_DIR / f"{name}.gltf")
        print(f"BUILT {name}: {sculpt.triangle_count()} tris")

        if folder:
            sculpt.preview(Path(folder) / f"{name}.jpg")


if __name__ == "__main__":
    build_all(MODELS)
