"""What the fair on Old Barrow sells, cooks and sits on, as one model in the axes of her trunk (build_old_barrow.py)."""

import math

from mathutils import Matrix, Vector

import barrow_kit as kit
import outlaw_camp_goods as goods
from barrow_kit import Part, blend, mix, wobble
from build_town_houses import srgb

DECK_Y = 17.0
LANDING_Y = 13.2
WOOD = srgb("C49C70")
CLAY = srgb("B4623C")
# middle (x, z), floor, size, turn in degrees, ground, border and figure of each rug
RUGS = [
    ((-3.05, 3.35), DECK_Y, (2.9, 1.9), 28.0, "A8322C", "F0DDB4", "2F5F78"),
    ((3.1, 4.5), DECK_Y, (2.3, 1.5), -32.0, "2E6E72", "EBCF8E", "B8452E"),
    ((-1.9, -13.0), LANDING_Y, (1.9, 1.5), 4.0, "C98A2E", "7C2B28", "F3E6C8"),
]
# Spice baskets beside the fruit stall: x, z and the colour heaped in them.
SPICES = [(-4.35, 1.15, "D9861E"), (-3.75, 1.3, "B5301F"), (-3.15, 1.2, "E3BE3C"), (-3.45, 1.85, "6F8E3A"), (-4.05, 1.9, "7B3F1F")]
BOTTLES = ["3FA7A0", "B5488C", "D9A02E", "5577C4", "7DB04A", "C9452F"]
KETTLE_AT = (3.75, 2.05)


def rug(model: Part, middle: tuple, floor: float, size: tuple, turn: float, ground: str, border: str, figure: str) -> None:
    """Woven rug: two borders and a row of stepped diamonds, with fringes on the short sides."""
    ground, border, figure = (srgb(tone) for tone in (ground, border, figure))
    turned = Matrix.Rotation(math.radians(turn), 4, "Y")
    placed = Matrix.Translation((middle[0], floor + 0.035, middle[1])) @ turned
    back = placed.inverted()

    def shape(u: float, v: float) -> Vector:
        bump = 0.012 * wobble((u * 3.0, v * 2.0, middle[0]), 1.3)

        return blend(placed @ Vector(((u - 0.5) * size[0], bump, (v - 0.5) * size[1])))

    def tint(point, _normal) -> tuple:
        here = back @ Vector((point[0], point[2], -point[1]))
        edge = min(size[0] * 0.5 - abs(here.x), size[1] * 0.5 - abs(here.z))
        cell = size[1] * 0.62
        diamond = abs((here.x / cell + 0.5) % 1.0 - 0.5) + abs(here.z / cell)
        ring = math.floor(diamond * 9.0) % 3

        if edge < 0.07 or 0.17 < edge < 0.23:
            return border

        if edge < 0.17:
            return figure if math.floor((here.x + here.z) / 0.09) % 2 else ground

        return mix(ground, [figure, border, ground][ring], 0.92) if diamond < 0.5 else ground

    model.sheet("cloth", shape, 58, 38, tint)

    for side in (-0.5, 0.5):
        for index in range(22):
            along = (index / 21.0 - 0.5) * size[1]
            start = placed @ Vector((side * size[0], 0.0, along))
            model.rope([blend(start), blend(placed @ Vector((side * (size[0] + 0.2), -0.02, along + 0.02 * math.sin(index * 2.3))))], 0.012, border)


def heap(model: Part, x: float, z: float, tone: str) -> None:
    """Low basket with a cone of spice."""
    model.lathe("hide", blend((x, DECK_Y, z)), [(0.2, 0.0), (0.27, 0.16), (0.29, 0.26), (0.25, 0.27)], 14, model.tone(srgb("B98B4E")))
    model.lathe("cloth", blend((x, DECK_Y, z)), [(0.26, 0.24), (0.17, 0.35), (0.07, 0.46), (0.01, 0.49)], 14, model.tone(srgb(tone), 0.05))


def kettle(model: Part, x: float, z: float) -> None:
    """Stew over embers: a stone tray keeps the fire off the planks."""
    with goods.at(model, *blend((x, DECK_Y, z))):
        for index in range(9):
            turn = math.tau * index / 9.0
            model.blob("rock", (0.52 * math.cos(turn), 0.52 * math.sin(turn), 0.1), (0.2, 0.17, 0.15), model.tone(srgb("A79A86")), 0.14, 1, math.degrees(turn))

        model.lathe("rock", (0.0, 0.0, 0.0), [(0.5, 0.0), (0.5, 0.06), (0.05, 0.07)], 14, srgb("7D7264"))
        model.blob("ember", (0.0, 0.0, 0.09), (0.3, 0.3, 0.08), srgb("FF8A3A"), 0.3, 2)
        model.lathe("iron", (0.0, 0.0, 0.42), [(0.12, 0.0), (0.34, 0.08), (0.42, 0.26), (0.38, 0.44), (0.42, 0.48), (0.38, 0.48), (0.34, 0.4)], 18, srgb("4E4A48"))
        model.lathe("cloth", (0.0, 0.0, 0.82), [(0.36, 0.0), (0.2, 0.015), (0.01, 0.02)], 18, srgb("C6762C"))

        for turn in (10.0, 130.0, 250.0):
            way = Vector((math.cos(math.radians(turn)), math.sin(math.radians(turn)), 0.0))
            model.log(way * 0.78, -way * 0.08 + Vector((0.0, 0.0, 1.72)), 0.04, WOOD, 0.8, 7)

        model.rope([(0.0, 0.0, 1.58), (0.0, 0.0, 1.2)], 0.02, srgb("4E4A48"))

        for side in (-1.0, 1.0):
            model.rope([(0.0, 0.0, 1.2), (0.3 * side, 0.0, 1.05), (0.39 * side, 0.0, 0.88)], 0.018, srgb("4E4A48"))


def bottle(model: Part, x: float, y: float, z: float, tone: tuple, size: float) -> None:
    model.lathe("eye", blend((x, y, z)), [(radius * size, height * size) for radius, height in ((0.05, 0.0), (0.085, 0.03), (0.09, 0.1), (0.05, 0.17), (0.028, 0.2), (0.03, 0.27))], 10, tone)
    model.lathe("wood", blend((x, y + 0.26 * size, z)), [(0.026 * size, 0.0), (0.024 * size, 0.05 * size)], 7, WOOD)


def jar(model: Part, x: float, y: float, z: float, size: float) -> None:
    model.lathe("daub", blend((x, y, z)), [(radius * size, height * size) for radius, height in ((0.14, 0.0), (0.27, 0.16), (0.3, 0.36), (0.2, 0.56), (0.13, 0.62), (0.18, 0.7), (0.14, 0.7))], 16, model.tone(CLAY, 0.14))


def wares() -> None:
    model = Part("wares")
    model.reach = 1.2

    for one in RUGS:
        rug(model, *one)

    for x, z, tone in SPICES:
        heap(model, x, z, tone)

    kettle(model, *KETTLE_AT)

    # The glass stall: two rows on the counter of the stall that BarrowFair puts there.
    for index in range(12):
        x, z = 3.5 + 0.28 * (index % 2), -4.45 + 0.125 * index
        bottle(model, x, DECK_Y + 0.93, z, srgb(BOTTLES[index % 6]), model.random.uniform(1.0, 1.35))

    for x, y, z, size in ((-2.75, DECK_Y, -5.1, 1.0), (-3.35, DECK_Y, -4.95, 0.75), (2.35, DECK_Y, -5.5, 0.9), (5.9, LANDING_Y, -12.6, 1.0), (5.4, LANDING_Y, -12.35, 0.7), (1.45, 16.0, 10.75, 0.6)):
        jar(model, x, y, z, size)

    # Rolled rugs leaning on the cloth stall.
    for index, tone in enumerate(("A8322C", "2E6E72", "C98A2E", "5C4A7A")):
        z = -0.55 + 0.21 * index
        model.log(blend((4.75, DECK_Y, z)), blend((4.95, DECK_Y + 1.5, z + 0.04)), 0.1, model.tone(srgb(tone)), 1.0, 9)

    for x, z, size in ((4.15, -12.5, 0.34), (3.5, -12.35, 0.3), (3.85, -13.0, 0.26)):
        with goods.at(model, *blend((x, LANDING_Y, z))):
            goods.sack(model, 0.0, 0.0, 0.0, size)

    # A low table beside the kettle, with bowls.
    model.box("wood", blend((2.95, DECK_Y + 0.44, 3.15)), (1.1, 0.62, 0.07), WOOD, -32.0)

    for x, z in ((2.5, 3.05), (3.4, 3.25), (2.6, 3.4), (3.3, 2.9)):
        model.log(blend((x, DECK_Y, z)), blend((x, DECK_Y + 0.42, z)), 0.04, WOOD, 1.0, 6)

    for x, z in ((2.7, 3.05), (3.0, 3.25), (3.25, 3.1)):
        model.lathe("wood", blend((x, DECK_Y + 0.48, z)), [(0.06, 0.0), (0.12, 0.06), (0.13, 0.09), (0.1, 0.07)], 12, srgb("E2C08C"))

    print("WARES", model.finish(), "triangles")
