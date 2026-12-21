"""Small things lying around the camps and the stronghold (models of build_outlaw_camp.py): a woodpile, log stools with a
bucket, bones, and cloth spread on the ground. Drawn many times per camp, so they stay light and carry no collision
except the woodpile."""

import math

from build_town_houses import srgb
from outlaw_camp_goods import BONE, BROWN_WOOD, CLOTHS, GREY_WOOD, IRON, PALE_WOOD, SACKING, at, bedroll, ring, skull, tilted
from outlaw_camp_gear import STEEL
from outlaw_camp_kit import Model

SPLIT = srgb("E8D2B0")


def woodpile(m: Model) -> None:
    """Split firewood stacked between stakes, a chopping block with the axe still in it, 2 m."""
    for x in (-0.95, 0.95):
        for y in (-0.28, 0.28):
            m.log((x, y, -0.1), (x + m.random.uniform(-0.04, 0.04), y, 1.15), 0.045, GREY_WOOD, 0.85, 5)

    for row, column in ((row, column) for row in range(5) for column in range(12 - row % 2)):
        x = -0.83 + column * 0.15 + (0.075 if row % 2 else 0.0) + m.random.uniform(-0.02, 0.02)
        z = 0.09 + row * 0.165
        reach = m.random.uniform(0.2, 0.26)

        with at(m, x, m.random.uniform(-0.04, 0.04), z, 0.0, tilted(m.random.uniform(0.0, 360.0), "Y")):
            m.log((0.0, -reach, 0.0), (0.0, reach, 0.0), m.random.uniform(0.07, 0.085), m.tone(SPLIT if (row + column) % 3 else BROWN_WOOD, 0.15), 0.95, 5, bend=0.0)

    m.log((1.55, -0.6, 0.0), (1.55, -0.6, 0.5), 0.26, GREY_WOOD, 0.95, 9, bend=0.0)

    with at(m, 1.55, -0.6, 0.62, 30.0, tilted(-24.0, "X")):
        m.log((0.0, 0.0, -0.1), (0.0, 0.0, 0.75), 0.022, PALE_WOOD, 1.0, 5, bend=0.0)
        m.box("iron", (0.0, 0.0, -0.12), (0.06, 0.24, 0.14), STEEL)

    for step in range(6):
        angle = step * 1.9
        m.box("wood", (1.55 + 0.45 * math.cos(angle), -0.6 + 0.45 * math.sin(angle), 0.02), (0.18, 0.06, 0.03), SPLIT, math.degrees(angle))

    m.box_collider((-1.0, -0.32, 0.0), (1.0, 0.32, 1.0))


def stools(m: Model) -> None:
    """Three log stools around nothing in particular, a bucket and a coil of rope, 2.4 m."""
    for x, y, height in ((-0.8, 0.2, 0.42), (0.5, 0.75, 0.46), (0.6, -0.55, 0.38)):
        m.log((x, y, -0.05), (x, y, height), m.random.uniform(0.18, 0.23), m.tone(GREY_WOOD), 0.97, 9, bend=0.0)

    m.lathe("wood", (-0.1, -0.15, 0.0), [(0.15, 0.0), (0.17, 0.02), (0.2, 0.3), (0.21, 0.32), (0.19, 0.3)], 12, BROWN_WOOD)
    m.lathe("iron", (-0.1, -0.15, 0.24), [(0.198, -0.02), (0.21, -0.02), (0.21, 0.02), (0.198, 0.02)], 12, IRON)
    m.lathe("iron", (-0.1, -0.15, 0.28), [(0.18, 0.0), (0.185, 0.005)], 12, srgb("4F7A88"))

    for turn in range(4):
        m.rope(ring((-0.55, -0.75, 0.03 + turn * 0.035), 0.24 - turn * 0.012, 10, "Z"), 0.022)

    m.lathe("wood", (0.5, 0.75, 0.46), [(0.05, 0.0), (0.07, 0.02), (0.08, 0.12), (0.075, 0.13)], 8, PALE_WOOD)


def bones(m: Model) -> None:
    """What is left after many meals: an ox skull, long bones and a ribcage half sunk in the dust, 2 m."""
    with at(m, 0.0, 0.0, 0.0, 0.0, tilted(-70.0, "X")):
        skull(m, -0.4, -0.05, 0.1, 0.9)

    for step in range(6):
        angle = step * 0.3 - 0.75
        m.tube("iron", [(0.4 + 0.08 * step, -0.4, 0.0), (0.4 + 0.08 * step + 0.3 * math.sin(angle), -0.1, 0.32), (0.4 + 0.08 * step + 0.42 * math.sin(angle), 0.3, 0.05)], [0.022, 0.02, 0.012], 5, BONE)

    m.tube("iron", [(0.3, -0.45, 0.04), (0.95, -0.4, 0.06)], [0.04, 0.04], 6, BONE)

    for x, y, turn in ((-0.9, 0.6, 20.0), (-0.2, 0.75, -50.0), (0.9, 0.7, 75.0)):
        with at(m, x, y, 0.04, turn):
            m.tube("iron", [(-0.28, 0.0, 0.0), (0.28, 0.0, 0.0)], [0.03, 0.03], 5, BONE)

            for end in (-0.3, 0.3):
                m.blob("iron", (end, 0.0, 0.0), (0.06, 0.05, 0.045), BONE, 0.1, 1)


def cloth_heap(m: Model) -> None:
    """A cloth spread on the ground with a bowl and a cup, a bedroll and a coil of rope, 2.4 m."""
    m.sheet("hide", lambda u, v: (u * 1.6 - 0.8, v * 1.3 - 0.65, 0.03 + 0.05 * math.sin(u * 7.0 + v * 3.0) * (1.0 - v)), 8, 6, CLOTHS[1], 0.02)
    m.lathe("wood", (-0.2, 0.1, 0.04), [(0.06, 0.0), (0.12, 0.03), (0.15, 0.08), (0.14, 0.09)], 12, BROWN_WOOD)
    m.lathe("wood", (0.25, -0.2, 0.04), [(0.04, 0.0), (0.05, 0.1), (0.045, 0.11)], 8, PALE_WOOD)
    m.blob("hide", (0.45, 0.25, 0.1), (0.18, 0.14, 0.09), SACKING, 0.12, 1)
    bedroll(m, 1.4, 0.1, 80.0, CLOTHS[2])

    for turn in range(3):
        m.rope(ring((-1.15, -0.5, 0.03 + turn * 0.035), 0.2 - turn * 0.015, 9, "Z"), 0.02)


MODELS = {"woodpile": woodpile, "stools": stools, "bones": bones, "cloth_heap": cloth_heap}
