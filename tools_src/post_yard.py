"""The yard of the soldiers' road posts and the ground of the bandit fort (models of build_outlaw_camp.py): stable,
training ground, mess table, the cold fire and the leftovers of the fight in the taken post, and the floors laid on
the packed earth (cobbles, boards over the mud, gravel). Front toward -Y (Godot +Z), origin at the foot."""

import math

from mathutils import Matrix

from build_town_houses import srgb
from outlaw_camp_goods import BROWN_WOOD, DARK_WOOD, GREY_WOOD, IRON, LEATHER, PALE_WOOD, at, barrel, sack, tilted
from outlaw_camp_gear import SIDES, STEEL
from outlaw_camp_kit import Model, hex_mix
from post_fort import DRESSED, GOLD, LIME, ROYAL, SOOT, STONE, lime, rubble_tint

HAY, ASH, CLAY_JUG = (srgb(value) for value in ("E8CF8E", "8A8580", "C77F55"))


def stable(m: Model) -> None:
    """Stable for the patrol's horses, 12 x 5 m: whitewashed back wall on a stone footing, tiled lean-to roof on
    posts, stalls, a long trough, hay bales and a saddle on the rail."""
    m.box("stone", (0.0, 2.3, 0.35), (12.2, 0.5, 0.7), STONE)
    m.box("plaster", (0.0, 2.3, 1.95), (12.0, 0.4, 2.5), lime())
    m.box_collider((-6.1, 2.05, 0.0), (6.1, 2.55, 3.2))

    for x in (-6.0, -3.0, 0.0, 3.0, 6.0):
        m.log((x, -2.3, -0.05), (x, -2.3, 2.45), 0.11, m.tone(GREY_WOOD), 0.92, 8, bend=0.01)
        m.box_collider((x - 0.12, -2.42, 0.0), (x + 0.12, -2.18, 2.4))

    m.log((-6.3, -2.3, 2.45), (6.3, -2.3, 2.45), 0.12, BROWN_WOOD, 0.95, 8, bend=0.004)
    m.sheet("tiles", lambda u, v: ((u * 2.0 - 1.0) * 6.5, 2.6 - 5.5 * v, 3.35 - 0.95 * v), 12, 4, srgb("D98A62"), 0.06, 1.4)
    m.collider([(x, y, z) for x in (-6.5, 6.5) for y, z in ((2.6, 3.35), (-2.9, 2.4), (-2.9, 2.55), (2.6, 3.5))], "Roof")

    for x in (-3.0, 0.0, 3.0):
        for height in (0.45, 1.05):
            m.plank((x, 2.05, height), (x, -0.7, height), 0.22, 0.06, m.tone(BROWN_WOOD, 0.14), (0.0, 0.0, 1.0))

        m.log((x, -0.75, 0.0), (x, -0.75, 1.3), 0.07, GREY_WOOD, 0.9, 6)

    m.plank((-5.6, -1.6, 0.5), (5.6, -1.6, 0.5), 0.5, 0.08, DARK_WOOD, (0.0, 0.0, 1.0))

    for side in SIDES:
        m.plank((-5.6, -1.6 + side * 0.27, 0.32), (5.6, -1.6 + side * 0.27, 0.32), 0.38, 0.06, DARK_WOOD, (0.0, 1.0, 0.0))

    for x, y, z, turn in ((-4.6, 1.4, 0.0, 4.0), (-4.5, 1.4, 0.55, -6.0), (1.5, 1.5, 0.0, 10.0), (4.4, 1.2, 0.0, -3.0), (4.5, 1.3, 0.55, 8.0)):
        m.box("thatch", (x, y, z + 0.27), (1.1, 0.6, 0.54), HAY, turn, 0.04)

    for x in (-1.5, 2.2):
        m.blob("thatch", (x, 0.9, 0.12), (0.9, 0.7, 0.25), HAY, 0.25, 2)

    m.blob("wood", (4.4, -0.75, 1.36), (0.34, 0.24, 0.14), LEATHER, 0.1, 2)
    m.box("wood", (4.4, -0.75, 1.2), (0.6, 0.06, 0.4), LEATHER)
    barrel(m, -5.5, -1.1, 0.0, 0.32)


def training(m: Model) -> None:
    """Training ground: two straw dummies with an old helmet and a shield, an archery butt with arrows and a rack of
    practice spears."""
    for x in (-2.4, -0.4):
        m.log((x, 0.0, -0.2), (x, 0.0, 1.9), 0.07, GREY_WOOD, 0.9, 6)
        m.log((x - 0.6, 0.0, 1.35), (x + 0.6, 0.0, 1.38), 0.05, GREY_WOOD, 0.9, 6)
        m.blob("thatch", (x, 0.0, 1.2), (0.28, 0.22, 0.42), HAY, 0.18, 2)
        sack(m, x, 0.0, 1.62, 0.17)
        m.lathe("iron", (x, 0.0, 1.78), ((0.2, 0.0), (0.19, 0.08), (0.14, 0.18), (0.001, 0.22)), 10, IRON)
        m.lathe("wood", (x + 0.55, -0.12, 1.2), ((0.001, -0.03), (0.3, -0.03), (0.3, 0.03), (0.001, 0.03)), 12, ROYAL, Matrix.Rotation(math.radians(90.0), 4, "X"))
        m.blob("iron", (x + 0.55, -0.17, 1.2), (0.07, 0.04, 0.07), GOLD, 0.0, 1)
        m.box_collider((x - 0.2, -0.2, 0.0), (x + 0.2, 0.2, 1.9))

    with at(m, 2.4, 0.4, 0.0, -15.0):
        for x, y in ((-0.45, 0.25), (0.45, 0.25), (0.0, 0.7)):
            m.log((x, y, -0.1), (x * 0.4, 0.15, 1.75), 0.05, GREY_WOOD, 0.9, 6)

        rings = lambda point, _normal: (srgb("B83228"), LIME)[int(math.hypot(point.x - 2.4, point.z - 1.2) / 0.14) % 2]  # noqa: E731
        m.lathe("thatch", (0.0, 0.0, 1.2), ((0.001, -0.1), (0.5, -0.1), (0.5, 0.1), (0.001, 0.1)), 16, HAY, Matrix.Rotation(math.radians(80.0), 4, "X"))
        m.lathe("hide", (0.0, -0.11, 1.2), ((0.001, 0.0), (0.46, 0.0), (0.46, 0.01), (0.001, 0.01)), 16, rings, Matrix.Rotation(math.radians(80.0), 4, "X"))

        for dx, dz in ((0.1, 0.05), (-0.2, 0.18), (0.25, -0.22)):
            m.log((dx, -0.1, 1.2 + dz), (dx + 0.05, -0.75, 1.24 + dz), 0.012, PALE_WOOD, 1.0, 4, bend=0.0)

        m.collider([(x, y, z) for x in (-0.55, 0.55) for y in (-0.15, 0.75) for z in (0.0, 1.75)])

    for x in (3.9, 5.3):
        m.log((x, 1.2, -0.1), (x, 1.2, 1.4), 0.05, BROWN_WOOD, 0.9, 6)

    m.log((3.8, 1.2, 1.25), (5.4, 1.2, 1.25), 0.04, BROWN_WOOD, 0.9, 6)

    for step in range(4):
        x = 4.05 + step * 0.36
        m.log((x, 0.85, 0.0), (x + 0.05, 1.27, 2.4), 0.025, PALE_WOOD, 1.0, 5, 0.12)


def mess_table(m: Model) -> None:
    """The soldiers' long table on trestles with two benches, bowls, a jug and bread."""
    for side in SIDES:
        m.box("wood", (side * 1.3, 0.0, 0.38), (0.12, 0.7, 0.76), DARK_WOOD)
        m.plank((-1.7, side * 0.7, 0.45), (1.7, side * 0.7, 0.45), 0.3, 0.06, m.tone(BROWN_WOOD), (0.0, 0.0, 1.0))

        for x in (-1.4, 1.4):
            m.box("wood", (x, side * 0.7, 0.21), (0.08, 0.26, 0.42), DARK_WOOD)

    for step in range(3):
        m.plank((-1.7, -0.3 + step * 0.3, 0.8), (1.7, -0.3 + step * 0.3, 0.8), 0.3, 0.05, m.tone(BROWN_WOOD, 0.12), (0.0, 0.0, 1.0))

    for x, y in ((-1.1, -0.25), (-0.3, 0.25), (0.5, -0.2), (1.2, 0.22)):
        m.lathe("wood", (x, y, 0.83), ((0.06, 0.0), (0.1, 0.03), (0.12, 0.07), (0.11, 0.07), (0.05, 0.02)), 10, PALE_WOOD)

    m.lathe("wood", (0.1, 0.05, 0.83), ((0.08, 0.0), (0.12, 0.1), (0.1, 0.22), (0.05, 0.28), (0.06, 0.32)), 10, CLAY_JUG)
    m.blob("thatch", (-0.6, 0.05, 0.88), (0.17, 0.1, 0.07), srgb("C68B4E"), 0.12, 1)
    m.box_collider((-1.7, -0.45, 0.0), (1.7, 0.45, 0.83))


def fire_out(m: Model) -> None:
    """The soldiers' fire gone cold: a ring of stones, grey ash, charred logs and the cauldron knocked over."""
    m.lathe("gravel", (0.0, 0.0, 0.0), ((1.1, 0.0), (1.0, 0.04), (0.001, 0.06)), 14, ASH)

    for step in range(11):
        angle = math.tau * step / 11.0
        m.blob("stone", (math.cos(angle) * 1.05, math.sin(angle) * 1.05, 0.1), (0.2, 0.16, 0.14), hex_mix(STONE, SOOT, 0.35), 0.2, 1, step * 33.0)

    for turn in (10.0, 75.0, 140.0, 220.0):
        with at(m, 0.0, 0.0, 0.08, turn):
            m.log((0.05, 0.0, 0.02), (0.85, 0.1, 0.06), 0.07, SOOT, 0.8, 7)

    with at(m, 1.6, 0.6, 0.32, 40.0, tilted(95.0, "Y")):
        m.lathe("iron", (0.0, 0.0, -0.3), ((0.18, 0.0), (0.32, 0.1), (0.34, 0.3), (0.3, 0.46), (0.28, 0.46)), 12, IRON)

    for _ember in range(5):
        m.blob("stone", (m.random.uniform(-0.6, 0.6), m.random.uniform(-0.6, 0.6), 0.06), (0.1, 0.08, 0.05), SOOT, 0.3, 1)


def debris(m: Model) -> None:
    """What the fight left on the ground: a soldier's shield and helmet, a broken spear, arrows stuck in the earth, a
    sword and the planks of a smashed crate."""
    with at(m, -0.6, 0.2, 0.05, 20.0, tilted(84.0, "X")):
        m.lathe("wood", (0.0, 0.0, 0.0), ((0.001, -0.03), (0.38, -0.03), (0.38, 0.03), (0.001, 0.03)), 14, ROYAL)

    m.blob("iron", (-0.6, 0.23, 0.42), (0.08, 0.05, 0.08), GOLD, 0.0, 1)

    with at(m, 0.7, -0.5, 0.13, 30.0, tilted(70.0, "Y")):
        m.lathe("iron", (0.0, 0.0, 0.0), ((0.2, 0.0), (0.19, 0.08), (0.14, 0.18), (0.001, 0.22)), 10, STEEL)

    m.log((-1.6, -0.9, 0.04), (-0.4, -1.2, 0.05), 0.025, PALE_WOOD, 1.0, 5, bend=0.0)
    m.log((-0.25, -1.25, 0.04), (0.6, -1.0, 0.05), 0.025, PALE_WOOD, 1.0, 5, bend=0.0)
    m.hull("iron", [(0.6 + dx, -1.0 + dy, 0.05) for dx, dy in ((0.0, 0.03), (0.0, -0.03), (0.28, 0.04))] + [(0.62, -1.0, 0.07)], STEEL)

    for dx, dy, lean in ((1.5, 0.6, 0.3), (1.8, 0.2, -0.25), (-1.4, 0.8, 0.2), (0.2, 1.3, -0.3)):
        m.log((dx, dy, -0.1), (dx + lean, dy + lean * 0.5, 0.65), 0.012, PALE_WOOD, 1.0, 4, bend=0.0)
        m.box("hide", (dx + lean, dy + lean * 0.5, 0.6), (0.02, 0.08, 0.12), LIME)

    m.box("iron", (1.1, 1.0, 0.03), (0.06, 0.85, 0.02), STEEL, 25.0)
    m.box("iron", (0.93, 0.62, 0.04), (0.3, 0.05, 0.04), IRON, 25.0)

    for _plank in range(5):
        x, y = m.random.uniform(-2.0, -0.6), m.random.uniform(0.6, 1.6)
        m.plank((x, y, 0.03), (x + m.random.uniform(-0.6, 0.6), y + m.random.uniform(-0.4, 0.4), 0.04), 0.14, 0.03, m.tone(BROWN_WOOD, 0.2))


def cobbles(m: Model) -> None:
    """Six by six metres of stone pavement laid over the yard (tiles of these join on a 6 m grid)."""
    m.box("paving", (0.0, 0.0, 0.03), (6.0, 6.0, 0.1), hex_mix(STONE, DRESSED, 0.4))


def boardwalk(m: Model) -> None:
    """Planks across three sleepers over the mud of the yard, 6 x 2.2 m, one board missing and one sprung."""
    for y in (-0.85, 0.0, 0.85):
        m.log((-3.0, y, 0.06), (3.0, y, 0.07), 0.08, DARK_WOOD, 0.95, 6, bend=0.004)

    for step in range(20):
        if step == 13:
            continue

        x = -2.85 + step * 0.3
        lift = 0.05 if step == 6 else 0.0
        m.plank((x, -1.1, 0.16), (x + m.random.uniform(-0.03, 0.03), 1.1, 0.16 + lift), 0.27, 0.05, m.tone(GREY_WOOD, 0.16))


def gravel(m: Model) -> None:
    """A patch of gravel thrown on the mud, about 5 x 3.5 m, with a few bigger stones."""
    m.blob("gravel", (0.0, 0.0, -0.02), (2.6, 1.8, 0.08), hex_mix(STONE, srgb("A89A86"), 0.5), 0.22, 2)

    for _stone in range(9):
        angle, reach = m.random.uniform(0.0, math.tau), m.random.uniform(0.3, 1.0)
        m.blob("stone", (math.cos(angle) * reach * 2.2, math.sin(angle) * reach * 1.5, 0.04), (0.14, 0.11, 0.06), rubble_tint, 0.2, 1)


MODELS = {
    "post_stable": stable,
    "post_training": training,
    "post_table": mess_table,
    "post_fire_out": fire_out,
    "post_debris": debris,
    "cobbles": cobbles,
    "boardwalk": boardwalk,
    "gravel": gravel,
}
