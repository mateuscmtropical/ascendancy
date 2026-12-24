"""The bandit stronghold (models of build_outlaw_camp.py): a town walled in raw logs like the iron-works town of the
anime, a double palisade with a walk on top, corner towers, a gate over a ditch, sheds, a corral, a forge and the chief's
hall on the rock. Same kit and colours as the camps; front of every model toward -Y (Godot +Z), origin at its foot."""

import math

from mathutils import Vector

from build_town_houses import srgb
from outlaw_camp_goods import BROWN_WOOD, CLOTHS, DARK_WOOD, GREY_WOOD, IRON, LEATHER, PALE_WOOD, at, barrel, chest, crate, pannier, ragged_banner, sack, skull, tilted
from outlaw_camp_gear import SIDES, STEEL
from outlaw_camp_kit import Model, hex_mix
from outlaw_camp_rocks import stone_tint

WALL_LENGTH, WALK = 8.0, 3.5  # o pedaço de muro e a altura da passarela (números do Claude, dono não escolheu)
CLAY, SOOT, HAY = (srgb(value) for value in ("B97A52", "3A3330", "E8CF8E"))


def board_roof(m: Model, ridge: tuple, eave: tuple, half: float, tint=GREY_WOOD, width: float = 0.34) -> None:
    """Boards running down one slope, (y, z) of the ridge and of the eave, from x -half to half; logs hold them down."""
    top, low = Vector((0.0, *ridge)), Vector((0.0, *eave))
    down = low - top
    out = Vector((0.0, -down.z, down.y)).normalized()
    out = out if out.z > 0.0 else -out
    count = int(half * 2.0 / width)

    for step in range(count):
        x = -half + (step + 0.5) * half * 2.0 / count
        lift = out * (0.05 if step % 2 else 0.11)
        sag = m.random.uniform(-0.04, 0.12)
        m.plank(top + lift + Vector((x, 0.0, 0.0)) - down * 0.03, low + lift + Vector((x, 0.0, 0.0)) + down * (0.04 + sag), width * 1.12, 0.05, m.tone(tint, 0.16), out)

    for share in (0.28, 0.7):
        spot = top + down * share + out * 0.22
        m.log(spot + Vector((-half - 0.1, 0.0, 0.0)), spot + Vector((half + 0.1, 0.0, 0.0)), 0.08, DARK_WOOD, 0.9, 6, bend=0.008)


def hip_roof(m: Model, deck: float, eave_half: float, peak: float, tint=GREY_WOOD) -> None:
    """Four-sided roof of boards from an eave square at `deck` to the apex, over a dark core that closes the gaps."""
    apex = Vector((0.0, 0.0, peak))
    corners = [Vector((x * eave_half, y * eave_half, deck)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    m.hull("wood", [apex - Vector((0.0, 0.0, 0.12))] + [corner * 0.97 + Vector((0.0, 0.0, deck * 0.03 + 0.05)) for corner in corners], DARK_WOOD)

    for index, corner in enumerate(corners):
        following = corners[(index + 1) % 4]
        outward = ((corner + following) / 2.0 - Vector((0.0, 0.0, deck))).normalized()
        count = int(eave_half * 2.0 / 0.36)

        for step in range(count):
            foot = corner.lerp(following, (step + 0.5) / count)
            m.plank(apex.lerp(foot, 0.05), foot + outward * 0.12 - Vector((0.0, 0.0, 0.08)), 0.42, 0.05, m.tone(tint, 0.16), outward + Vector((0.0, 0.0, 1.2)))

        m.log(apex, corner + (corner - apex).normalized() * 0.25, 0.07, DARK_WOOD, 0.85, 6, bend=0.0)


def plank_wall(m: Model, start: tuple, end: tuple, low: float, high: float, tint=GREY_WOOD, width: float = 0.42, gaps: tuple = ()) -> None:
    """Upright boards from start to end (x, y), `gaps`: shares of the length left open (door, window)."""
    first, last = Vector((*start, 0.0)), Vector((*end, 0.0))
    along = (last - first).normalized()
    side = Vector((-along.y, along.x, 0.0))
    count = max(1, int((last - first).length / width))

    for step in range(count):
        share = (step + 0.5) / count

        if any(lower < share < upper for lower, upper in gaps):
            continue

        foot = first.lerp(last, share)
        top = high + m.random.uniform(-0.12, 0.08)
        m.plank(foot + Vector((0.0, 0.0, low)), foot + Vector((0.0, 0.0, top)), width * 1.04, 0.09, m.tone(tint, 0.14), side)


def tower_body(m: Model, half: float, clad: float, deck: float, peak: float) -> None:
    """Square tower: four big posts, boards up to `clad`, crossed braces above, a deck with a breastwork and a board roof."""
    for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        m.log((x * half, y * half, -0.5), (x * (half - 0.12), y * (half - 0.12), deck + 2.15), 0.27, m.tone(GREY_WOOD), 0.85, 9, bend=0.006)

    for turn in range(4):
        with at(m, 0.0, 0.0, 0.0, turn * 90.0):
            plank_wall(m, (-half, -half - 0.05), (half, -half - 0.05), -0.3, clad, GREY_WOOD, 0.46)
            m.log((-half, -half - 0.12, clad + 0.1), (half, -half - 0.12, deck - 0.2), 0.09, BROWN_WOOD, 0.9, 6)
            m.log((half, -half - 0.12, clad + 0.1), (-half, -half - 0.12, deck - 0.2), 0.09, BROWN_WOOD, 0.9, 6)
            m.log((-half - 0.4, -half - 0.2, deck - 0.12), (half + 0.4, -half - 0.2, deck - 0.12), 0.13, DARK_WOOD, 0.9, 7)
            plank_wall(m, (-half - 0.45, -half - 0.5), (half + 0.45, -half - 0.5), deck - 0.1, deck + 1.25, BROWN_WOOD, 0.36, ((0.42, 0.58),))
            m.log((-half - 0.5, -half - 0.56, deck + 1.22), (half + 0.5, -half - 0.56, deck + 1.22), 0.07, DARK_WOOD, 0.9, 6)

    for step in range(int((half + 0.5) * 2.0 / 0.32)):
        y = -half - 0.45 + step * 0.32
        m.plank((-half - 0.5, y, deck), (half + 0.5, y, deck), 0.3, 0.08, m.tone(GREY_WOOD, 0.18))

    hip_roof(m, deck + 2.1, half + 1.05, peak)
    m.box_collider((-half - 0.1, -half - 0.1, 0.0), (half + 0.1, half + 0.1, deck))
    m.box_collider((-half - 0.5, -half - 0.5, deck - 0.1), (half + 0.5, half + 0.5, deck + 1.2))
    m.collider([(x * (half + 1.05), y * (half + 1.05), deck + 2.1) for x in SIDES for y in SIDES] + [(0.0, 0.0, peak)], "Roof")


# ---------- walls ----------

def wall_body(m: Model) -> None:
    """Eight metres of double palisade: tall sharpened logs outside, a lower row inside and a board walk between them."""
    half = WALL_LENGTH / 2.0

    for step in range(19):
        x = -half + (step + 0.5) * WALL_LENGTH / 19 + m.random.uniform(-0.05, 0.05)
        tip = m.random.uniform(5.6, 6.4)
        m.log((x, -1.2 + m.random.uniform(-0.04, 0.04), -0.6), (x + m.random.uniform(-0.06, 0.06), -1.2, tip), m.random.uniform(0.19, 0.24), m.tone(GREY_WOOD, 0.16), 0.9, 8, 0.5, 0.006)

    for z in (1.4, 3.2, 4.9):
        m.log((-half - 0.1, -0.92, z), (half + 0.1, -0.92, z + m.random.uniform(-0.1, 0.1)), 0.1, BROWN_WOOD, 0.95, 7, bend=0.004)

    for step in range(15):
        x = -half + (step + 0.5) * WALL_LENGTH / 15
        m.log((x, 1.25, -0.4), (x, 1.25, WALK - 0.08 + m.random.uniform(-0.05, 0.05)), 0.17, m.tone(GREY_WOOD, 0.14), 0.95, 7, bend=0.004)

    for y in (-0.85, 1.12):
        m.log((-half - 0.1, y, WALK - 0.14), (half + 0.1, y, WALK - 0.14), 0.12, DARK_WOOD, 0.98, 7, bend=0.002)

    m.log((-half, 1.0, 1.2), (half, 1.0, 1.25), 0.09, BROWN_WOOD, 0.95, 6)

    for step in range(26):
        x = -half + (step + 0.5) * WALL_LENGTH / 26
        m.plank((x, -0.9, WALK), (x, 1.45, WALK + m.random.uniform(-0.02, 0.02)), 0.29, 0.07, m.tone(GREY_WOOD, 0.2), band=(0.73, 0.97))

    skull(m, m.random.uniform(-2.5, 2.5), -1.52, 4.1, 0.9)


def fort_wall(m: Model) -> None:
    wall_body(m)


def fort_wall_ladder(m: Model) -> None:
    """The same wall with a ladder up to the walk and a spear rack at its foot."""
    wall_body(m)

    for x in (-0.3, 0.3):
        m.log((x + 1.2, 2.75, 0.0), (x + 1.2, 1.4, WALK + 0.9), 0.05, GREY_WOOD, 0.95, 6)

    for step in range(12):
        share = (step + 0.7) / 13.0
        m.log((0.8, 2.75 - 1.35 * share, (WALK + 0.9) * share), (1.6, 2.75 - 1.35 * share, (WALK + 0.9) * share), 0.035, BROWN_WOOD, 1.0, 5, bend=0.0)

    for x in (-2.2, -1.9, -1.6):
        m.log((x, 1.55, 0.0), (x + 0.05, 1.42, 2.4), 0.025, PALE_WOOD, 0.9, 5, bend=0.004)
        m.lathe("iron", (x + 0.05, 1.42, 2.4), [(0.02, -0.04), (0.05, 0.06), (0.035, 0.15), (0.004, 0.33)], 6, STEEL)

    barrel(m, -1.0, 1.75, 0.0, 0.34)


def fort_tower(m: Model) -> None:
    """Corner tower, 5.2 m square and 12 m to the apex, on blocks of the red sandstone, a banner on top."""
    tower_body(m, 2.6, WALK + 0.6, 7.2, 11.4)

    for step in range(14):
        angle = math.tau * step / 14.0
        size = m.random.uniform(0.45, 0.75)
        m.blob("rock", (3.0 * math.cos(angle) * 1.05, 3.0 * math.sin(angle) * 1.05, 0.1), (size * 1.3, size, size * 0.8), stone_tint(4.0), 0.16, 2, math.degrees(angle))

    m.log((0.0, 0.0, 11.2), (0.0, 0.0, 14.0), 0.06, GREY_WOOD, 0.75, 6)
    m.log((0.0, 0.0, 13.8), (1.5, 0.0, 13.8), 0.035, GREY_WOOD, 0.8, 5)
    ragged_banner(m, (0.05, 0.0, 13.78), 1.4, 1.9, CLOTHS[0])


def fort_gatehouse(m: Model) -> None:
    """Gate of the stronghold, 15 m wide: two towers, a covered walk over a 5 m way and heavy doors swung inward."""
    for side in SIDES:
        with at(m, side * 4.7, 0.0):
            tower_body(m, 2.1, WALK + 0.7, 6.4, 9.6)
            m.log((side * 1.4, -1.0, 9.4), (side * 1.4, -1.0, 12.0), 0.05, GREY_WOOD, 0.75, 6)
            ragged_banner(m, (side * 1.4 - 0.65, -1.05, 11.8), 1.3, 2.1, CLOTHS[0])

        m.box("ember", (side * 2.85, -2.6, 3.0), (0.2, 0.2, 0.3), srgb("FFC070"))
        m.box("iron", (side * 2.85, -2.6, 3.2), (0.28, 0.28, 0.06), IRON)
        m.log((side * 2.7, -2.15, 3.1), (side * 2.85, -2.6, 3.05), 0.04, IRON, 1.0, 5)

        with at(m, side * 2.6, 0.5, 0.0, -side * 70.0):
            for step in range(6):
                m.plank((-side * (0.22 + step * 0.42), 0.0, 0.05), (-side * (0.22 + step * 0.42), 0.0, 5.0 + m.random.uniform(-0.1, 0.1)), 0.42, 0.12, m.tone(DARK_WOOD, 0.16), (0.0, 1.0, 0.0))

            for height in (0.7, 2.5, 4.3):
                m.plank((0.0, -0.09, height), (-side * 2.5, -0.09, height), 0.2, 0.06, IRON, (0.0, 1.0, 0.0), key="iron")

            m.collider([(-side * x, y, z) for x in (0.0, 2.55) for y in (-0.15, 0.15) for z in (0.0, 5.0)], "Door")

    for y in (-0.7, 0.7):
        m.log((-2.9, y, 5.6), (2.9, y, 5.62), 0.26, DARK_WOOD, 0.95, 10, bend=0.0)

    for step in range(10):
        y = -1.55 + step * 0.32
        m.plank((-2.7, y, 6.0), (2.7, y, 6.0), 0.3, 0.08, m.tone(GREY_WOOD, 0.18))

    plank_wall(m, (-2.6, -1.6), (2.6, -1.6), 5.4, 7.3, BROWN_WOOD, 0.36)
    m.log((-2.7, -1.66, 7.25), (2.7, -1.66, 7.25), 0.07, DARK_WOOD, 0.9, 6)

    for x in (-1.6, 0.0, 1.6):
        skull(m, x, -1.85, 6.55, 1.2 if x == 0.0 else 0.95)

    board_roof(m, (0.0, 8.4), (-2.1, 7.4), 2.6, BROWN_WOOD)
    board_roof(m, (0.0, 8.4), (2.1, 7.4), 2.6, BROWN_WOOD)

    for x in (-2.5, 2.5):
        m.log((x, -1.6, 6.0), (x, -1.6, 7.5), 0.1, GREY_WOOD, 0.9, 7)
        m.log((x, 1.6, 6.0), (x, 1.6, 7.5), 0.1, GREY_WOOD, 0.9, 7)

    m.box_collider((-2.9, -1.7, 5.3), (2.9, 1.7, 6.1))


def fort_bridge(m: Model) -> None:
    """Board bridge over the ditch, 15 m by 4 m, on three trestles, rails both sides."""
    for x in (-1.6, -0.55, 0.55, 1.6):
        m.log((x, -7.5, 0.12), (x, 7.5, 0.12), 0.16, DARK_WOOD, 0.95, 7, bend=0.002)

    for step in range(46):
        y = -7.3 + step * 0.325

        if step in (17, 31):
            continue

        m.plank((-2.0 + m.random.uniform(-0.08, 0.08), y, 0.32), (2.0 + m.random.uniform(-0.08, 0.08), y, 0.32), 0.3, 0.08, m.tone(GREY_WOOD, 0.2))

    for y in (-2.7, 0.0, 2.7):
        for side in SIDES:
            m.log((side * 1.75, y, -3.4), (side * 1.7, y, 0.05), 0.17, m.tone(GREY_WOOD), 0.95, 8)

        m.log((-1.95, y, -0.1), (1.95, y, -0.1), 0.15, DARK_WOOD, 0.95, 7)
        m.log((-1.7, y, -3.0), (1.7, y, -0.4), 0.08, BROWN_WOOD, 0.95, 6)
        m.log((1.7, y, -3.0), (-1.7, y, -0.4), 0.08, BROWN_WOOD, 0.95, 6)

    for side in SIDES:
        for y in (-7.0, -3.5, 0.0, 3.5, 7.0):
            m.log((side * 2.1, y, 0.0), (side * 2.1, y, 1.35), 0.1, GREY_WOOD, 0.85, 7)

        for z in (0.7, 1.2):
            m.log((side * 2.13, -7.2, z), (side * 2.13, 7.2, z + m.random.uniform(-0.06, 0.06)), 0.06, BROWN_WOOD, 0.95, 6)

        m.box_collider((side * 2.1 - 0.12, -7.2, 0.0), (side * 2.1 + 0.12, 7.2, 1.3))

    m.collider([(x, y, z) for x in (-2.1, 2.1) for y, z in ((-7.6, -0.05), (-6.4, 0.38), (6.4, 0.38), (7.6, -0.05), (-6.4, -0.3), (6.4, -0.3))], "Deck")


# ---------- yard ----------

def fort_shed(m: Model) -> None:
    """Lean-to storehouse, 9 x 5 m, open to the yard and full of what the band took from the roads."""
    for x in (-4.3, -1.45, 1.45, 4.3):
        m.log((x, -2.3, -0.1), (x, -2.3, 2.75), 0.14, m.tone(GREY_WOOD), 0.85, 8, bend=0.01)
        m.log((x, 2.3, -0.1), (x, 2.3, 3.75), 0.14, m.tone(GREY_WOOD), 0.85, 8, bend=0.01)
        m.log((x, -2.6, 2.65), (x, 2.6, 3.7), 0.08, DARK_WOOD, 0.95, 6)
        m.box_collider((x - 0.15, -2.45, 0.0), (x + 0.15, -2.15, 2.7))

    m.log((-4.7, -2.3, 2.7), (4.7, -2.3, 2.72), 0.12, BROWN_WOOD, 0.95, 7)
    m.log((-4.7, 2.3, 3.7), (4.7, 2.3, 3.72), 0.12, BROWN_WOOD, 0.95, 7)
    board_roof(m, (2.75, 3.95), (-2.9, 2.75), 4.9)
    plank_wall(m, (-4.4, 2.42), (4.4, 2.42), -0.1, 3.6)

    for side in SIDES:
        for z in (0.35, 0.95, 1.55):
            m.plank((side * 4.4, -2.2, z), (side * 4.4, 2.3, z + m.random.uniform(-0.05, 0.05)), 0.28, 0.06, m.tone(BROWN_WOOD, 0.16), (1.0, 0.0, 0.0))

    crate(m, -3.5, 1.6, 0.0, (1.0, 0.8, 0.8), 4.0)
    crate(m, -2.5, 1.7, 0.0, (0.9, 0.8, 0.75), -6.0)
    crate(m, -3.1, 1.65, 0.8, (0.85, 0.7, 0.65), 12.0)
    crate(m, -3.3, 0.6, 0.0, (0.8, 0.7, 0.6), 30.0, True)
    barrel(m, -1.0, 1.8, 0.0, 0.42)
    barrel(m, -0.15, 1.8, 0.0, 0.42)
    barrel(m, -0.6, 1.75, 1.05, 0.38)
    barrel(m, 0.4, 0.6, 0.0, 0.38, True, 70.0)
    chest(m, 1.6, 1.5, 0.0, -8.0)
    pannier(m, 2.7, 1.8, 0.0, 4.0)
    pannier(m, 2.7, 1.8, 0.72, -10.0)
    pannier(m, 3.6, 1.0, 0.0, 70.0)

    for x, y, size in ((1.0, 0.5, 0.36), (1.5, 0.2, 0.34), (3.4, -0.2, 0.38), (-1.9, 0.6, 0.34)):
        sack(m, x, y, 0.0, size)

    m.lathe("hide", (2.0, -1.2, 0.17), [(0.15, 0.0), (0.17, 0.02), (0.17, 2.2), (0.15, 2.22)], 12, CLOTHS[4], tilted(90.0, "Y"))
    m.lathe("hide", (2.1, -0.85, 0.17), [(0.15, 0.0), (0.17, 0.02), (0.17, 2.0), (0.15, 2.02)], 12, CLOTHS[0], tilted(84.0, "Y"))
    m.box_collider((-4.5, 2.2, 0.0), (4.5, 2.6, 3.6))
    m.box_collider((-4.0, 0.2, 0.0), (4.0, 2.2, 1.0))
    m.collider([(x, y, z) for x in (-4.8, 4.8) for y, z in ((-2.9, 2.7), (2.8, 3.9), (2.8, 4.05), (-2.9, 2.85))], "Roof")


def fort_corral(m: Model) -> None:
    """Rail-fenced corral, 16 x 11 m, with a hay stack, a log trough and a small shelter for the tack."""
    half = (8.0, 5.5)
    sides = (((-half[0], -half[1]), (-1.6, -half[1])), ((1.6, -half[1]), (half[0], -half[1])), ((half[0], -half[1]), (half[0], half[1])),
             ((half[0], half[1]), (-half[0], half[1])), ((-half[0], half[1]), (-half[0], -half[1])))

    for start, end in sides:
        first, last = Vector((*start, 0.0)), Vector((*end, 0.0))
        posts = max(1, round((last - first).length / 2.1))

        for step in range(posts + 1):
            foot = first.lerp(last, step / posts)
            m.log(foot - Vector((0.0, 0.0, 0.2)), foot + Vector((0.0, 0.0, 1.45 + m.random.uniform(-0.08, 0.08))), 0.11, m.tone(GREY_WOOD), 0.85, 7)

        for z in (0.6, 1.2):
            m.log(first + Vector((0.0, 0.0, z)), last + Vector((0.0, 0.0, z + m.random.uniform(-0.06, 0.06))), 0.06, m.tone(BROWN_WOOD), 0.95, 6, bend=0.004)

        middle, along = (first + last) / 2.0, (last - first)
        across = Vector((-along.y, along.x, 0.0)).normalized() * 0.12
        m.collider([middle + along * 0.5 * s + across * t + Vector((0.0, 0.0, z)) for s in SIDES for t in SIDES for z in (0.0, 1.4)], "Fence")

    m.blob("thatch", (5.4, 3.0, 0.5), (1.5, 1.2, 1.0), HAY, 0.18, 2)
    m.blob("thatch", (4.0, 3.7, 0.3), (0.9, 0.8, 0.6), hex_mix(HAY, srgb("B79A5E"), 0.4), 0.2, 2)
    m.box_collider((3.9, 1.8, 0.0), (6.9, 4.3, 1.4))

    with at(m, -4.0, -3.6, 0.0, 8.0):
        m.box("wood", (0.0, 0.0, 0.3), (2.6, 0.62, 0.55), GREY_WOOD, 0.0, 0.08)
        m.box("iron", (0.0, 0.0, 0.54), (2.4, 0.42, 0.06), srgb("5F8FA0"))
        m.box_collider((-1.3, -0.32, 0.0), (1.3, 0.32, 0.6))

    for x, y in ((-7.6, 2.4), (-4.6, 2.4), (-7.6, 5.2), (-4.6, 5.2)):
        m.log((x, y, -0.1), (x, y, 2.6 if y > 3.0 else 2.1), 0.1, GREY_WOOD, 0.85, 7)

    board_roof(m, (5.4, 2.75), (2.0, 2.15), 1.75)

    m.sheet("hide", lambda u, v: (-6.6 + u * 0.9, 5.35 + 0.45 * math.sin((v - 0.5) * 2.7), 1.35 - 0.5 * (2.0 * abs(v - 0.5)) ** 1.5), 5, 8, LEATHER, 0.06)
    m.sheet("hide", lambda u, v: (1.0 + u * 1.0, -5.5 + 0.4 * math.sin((v - 0.5) * 2.7), 1.33 - 0.55 * (2.0 * abs(v - 0.5)) ** 1.5), 5, 8, CLOTHS[4], 0.04)
    pannier(m, -6.6, 4.3, 0.0, 10.0)
    sack(m, -5.4, 4.6, 0.0, 0.34)
    sack(m, -5.1, 4.1, 0.0, 0.32, True)
    barrel(m, -7.2, 3.4, 0.0, 0.34)
    m.log((6.9, 2.0, 0.0), (7.4, 1.6, 1.9), 0.03, PALE_WOOD, 0.9, 5)

    for step in range(9):
        m.log((6.65 + step * 0.07, 1.82 + step * 0.04, 1.75), (6.6 + step * 0.07, 1.6 + step * 0.04, 2.05), 0.01, PALE_WOOD, 0.9, 4)


def fort_forge(m: Model) -> None:
    """The forge under a big board roof: a clay furnace with its chimney through the ridge, bellows, anvil, quench barrel."""
    for x, y in ((x, y) for x in (-4.8, 0.0, 4.8) for y in (-3.6, 3.6)):
        m.log((x, y, -0.1), (x, y, 3.25), 0.16, m.tone(GREY_WOOD), 0.85, 8, bend=0.008)
        m.box_collider((x - 0.17, y - 0.17, 0.0), (x + 0.17, y + 0.17, 3.2))

    for y in (-3.6, 3.6):
        m.log((-5.4, y, 3.2), (5.4, y, 3.22), 0.13, BROWN_WOOD, 0.95, 7)

    for x in (-4.8, -2.4, 0.0, 2.4, 4.8):
        for y in (-1.0, 1.0):
            m.log((x, y * 4.4, 2.95), (x, 0.0, 5.45), 0.08, DARK_WOOD, 0.95, 6)

    board_roof(m, (-0.05, 5.55), (-4.6, 2.95), 5.6)
    board_roof(m, (0.05, 5.55), (4.6, 2.95), 5.6)
    m.log((-5.8, 0.0, 5.66), (5.8, 0.0, 5.66), 0.12, DARK_WOOD, 0.95, 7, bend=0.004)
    m.collider([(x, y, z) for x in (-5.7, 5.7) for y, z in ((-4.7, 2.9), (0.0, 5.7), (4.7, 2.9), (0.0, 5.5))], "Roof")
    furnace = (-1.7, 0.9)
    m.lathe("daub", (*furnace, 0.0), [(1.55, 0.0), (1.65, 0.3), (1.5, 1.4), (1.15, 2.25), (0.8, 2.8), (0.62, 3.3)], 18, CLAY)
    m.lathe("daub", (*furnace, 3.2), [(0.62, 0.0), (0.55, 1.2), (0.5, 2.6), (0.58, 2.7)], 12, hex_mix(CLAY, SOOT, 0.45))
    m.box("ember", (furnace[0], furnace[1] - 1.42, 0.55), (0.75, 0.3, 0.5), srgb("FF8A3A"))
    m.box("rock", (furnace[0], furnace[1] - 1.55, 0.92), (1.0, 0.3, 0.2), SOOT)

    for step in range(16):
        angle = math.tau * step / 16.0
        size = m.random.uniform(0.25, 0.4)
        m.blob("rock", (furnace[0] + 1.75 * math.cos(angle), furnace[1] + 1.75 * math.sin(angle), 0.1), (size * 1.2, size, size * 0.8), stone_tint(3.0), 0.16, 2, math.degrees(angle))

    m.collider([(furnace[0] + 1.6 * math.cos(math.tau * step / 8), furnace[1] + 1.6 * math.sin(math.tau * step / 8), z) for step in range(8) for z in (0.0, 2.6)], "Furnace")

    with at(m, 0.6, 1.9, 0.0, -20.0):
        m.box("wood", (0.0, 0.0, 0.25), (1.6, 0.9, 0.12), DARK_WOOD)
        m.sheet("hide", lambda u, v: ((u - 0.5) * 1.5, (v - 0.5) * 0.8, 0.32 + 0.3 * math.sin(math.pi * u) * (0.8 + 0.2 * math.sin(math.pi * v))), 8, 5, LEATHER, 0.03)
        m.box("wood", (0.0, 0.0, 0.7), (1.6, 0.9, 0.1), DARK_WOOD)
        m.log((0.8, 0.0, 0.7), (1.9, 0.0, 1.1), 0.05, GREY_WOOD, 0.9, 6)
        m.log((-0.8, 0.0, 0.3), (-1.7, -0.3, 0.45), 0.08, IRON, 0.9, 6)

    with at(m, 2.0, -0.8):
        m.log((0.0, 0.0, 0.0), (0.0, 0.0, 0.72), 0.32, BROWN_WOOD, 0.95, 10, bend=0.0)
        m.hull("iron", [(x, y, z) for x, y, z in ((-0.42, -0.14, 0.95), (0.42, -0.14, 0.95), (-0.42, 0.14, 0.95), (0.42, 0.14, 0.95), (0.62, 0.0, 0.92),
                                                   (-0.2, -0.1, 0.72), (0.2, -0.1, 0.72), (-0.2, 0.1, 0.72), (0.2, 0.1, 0.72))], IRON)
        m.log((-0.1, 0.05, 0.97), (0.3, 0.1, 1.0), 0.025, PALE_WOOD, 1.0, 5)
        m.box("iron", (0.35, 0.1, 1.0), (0.12, 0.08, 0.08), IRON)
        m.box_collider((-0.35, -0.35, 0.0), (0.35, 0.35, 0.95))

    barrel(m, 3.0, 0.2, 0.0, 0.42)
    m.lathe("iron", (3.0, 0.2, 1.0), [(0.36, 0.0), (0.37, 0.02)], 14, srgb("3F5A66"))

    with at(m, 3.4, 2.4, 0.0, 15.0):
        for x in (-0.3, 0.3):
            m.log((x, 0.0, 0.0), (x, 0.0, 0.95), 0.05, GREY_WOOD, 0.95, 6)

        m.lathe("rock", (0.0, 0.0, 0.95), [(0.45, -0.07), (0.47, 0.0), (0.45, 0.07)], 16, srgb("9C8C7C"), tilted(90.0, "Y"))

    for step in range(9):
        m.blob("rock", (-4.0 + m.random.uniform(-0.6, 0.6), 2.7 + m.random.uniform(-0.4, 0.4), 0.15), (0.35, 0.3, 0.22), SOOT, 0.25, 1, step * 40.0)

    for step in range(6):
        m.box("iron", (3.6, -2.6 + step * 0.13, 0.05 + (step % 2) * 0.09), (1.2, 0.1, 0.08), IRON, 4.0 * (step % 3))

    m.log((4.75, -3.45, 1.6), (4.75, -1.8, 1.6), 0.04, GREY_WOOD, 1.0, 5)

    for y in (-3.2, -2.8, -2.4, -2.0):
        m.log((4.72, y, 1.6), (4.72, y, 0.9), 0.02, PALE_WOOD, 1.0, 4)
        m.box("iron", (4.72, y, 0.85), (0.06, 0.16, 0.1), IRON)


def hall_room(m: Model, floor: float) -> None:
    """What is inside the longhouse: the chief's table and high seat on the right, his bed on the left, stores at the back."""
    for step in range(20):
        for start, end in ((-7.4, -2.6), (-2.58, 2.58), (2.6, 7.4)):
            m.plank((start, -3.8 + step * 0.4, floor + 0.02), (end, -3.8 + step * 0.4, floor + 0.02), 0.39, 0.05, m.tone(GREY_WOOD, 0.16))

    m.sheet("hide", lambda u, v: (-1.3 + u * 2.6 + 0.2 * math.sin(v * 9.0), -2.2 + v * 3.4 + 0.15 * math.sin(u * 8.0), floor + 0.065), 10, 12, srgb("B98A5E"), 0.02)

    for x in (-5.2, 5.2):
        m.log((x, 0.0, floor), (x, 0.0, floor + 6.4), 0.2, m.tone(BROWN_WOOD), 0.95, 9, bend=0.004)

    m.box("wood", (4.2, 1.5, floor + 0.78), (3.8, 1.1, 0.09), GREY_WOOD, 0.0, 0.02)

    for x in (2.7, 5.7):
        m.box("wood", (x, 1.5, floor + 0.38), (0.14, 0.9, 0.74), BROWN_WOOD)

    for y in (0.55, 2.45):
        m.box("wood", (4.0, y, floor + 0.44), (3.0, 0.34, 0.07), m.tone(BROWN_WOOD))

        for x in (2.8, 5.2):
            m.box("wood", (x, y, floor + 0.21), (0.1, 0.28, 0.42), m.tone(DARK_WOOD))

    m.box("wood", (6.7, 1.5, floor + 0.28), (0.8, 0.9, 0.56), DARK_WOOD, 0.0, 0.02)  # o assento do chefe
    m.box("wood", (7.05, 1.5, floor + 1.1), (0.12, 0.95, 1.7), DARK_WOOD, 0.0, 0.02)
    m.sheet("hide", lambda u, v: (6.96 - v * 0.72 - max(0.0, v - 0.45) * 0.1, 1.1 + u * 0.8, floor + (1.75 - v * 2.4 if v < 0.48 else 0.6)), 6, 10, LEATHER, 0.05)

    for x, y, height in ((3.1, 1.35, 0.14), (3.5, 1.75, 0.1), (4.9, 1.3, 0.14)):
        m.lathe("iron", (x, y, floor + 0.83), [(0.05, 0.0), (0.03, 0.04), (0.06, height), (0.05, height), (0.02, 0.05)], 10, srgb("D9A441"))

    for x, y in ((4.2, 1.5), (-6.7, 2.9)):
        m.lathe("iron", (x, y, floor + 0.83), [(0.12, 0.0), (0.12, 0.02), (0.02, 0.03), (0.02, 0.16)], 10, IRON)
        m.lathe("ember", (x, y, floor + 0.99), [(0.035, 0.0), (0.03, 0.07), (0.005, 0.14)], 7, srgb("FFC46A"))

    m.box("wood", (-6.7, 2.9, floor + 0.4), (0.7, 0.7, 0.86), BROWN_WOOD, 0.0, 0.02)
    m.box("wood", (-6.1, 1.2, floor + 0.22), (2.3, 1.7, 0.36), BROWN_WOOD, 0.0, 0.02)  # a cama
    m.sheet("hide", lambda u, v: (-7.22 + v * 2.3, 0.35 + u * 1.7, floor + 0.47 + 0.05 * math.sin(u * 7.0 + v * 6.0)), 10, 10, LEATHER, 0.1)
    m.blob("hide", (-6.95, 1.2, floor + 0.6), (0.22, 0.6, 0.14), CLOTHS[0], 0.1)

    crate(m, -1.6, 3.3, floor, (0.9, 0.8, 0.75), 6.0)
    crate(m, -2.6, 3.35, floor, (0.9, 0.8, 0.75), -4.0)
    crate(m, -2.1, 3.3, floor + 0.76, (0.8, 0.6, 0.5), 14.0)
    barrel(m, 6.9, -3.2, floor, 0.4)
    barrel(m, 6.0, -3.3, floor, 0.36)
    pannier(m, -6.6, -2.9, floor, 20.0)
    sack(m, -5.7, -3.2, floor)

    for x in (-4.3, -3.7, -3.1):  # lanças na parede dos fundos
        m.log((x, 3.78, floor), (x + 0.12, 3.86, floor + 2.3), 0.022, PALE_WOOD, 0.95, 6, bend=0.0)
        m.lathe("iron", (x + 0.12, 3.86, floor + 2.3), [(0.03, 0.0), (0.05, 0.08), (0.004, 0.3)], 6, STEEL)

    for low, high in (((2.3, 0.95, floor), (6.1, 2.05, floor + 0.83)), ((6.3, 1.0, floor), (7.2, 2.0, floor + 1.9)), ((-7.3, 0.35, floor), (-4.95, 2.05, floor + 0.5)),
                      ((-3.1, 2.9, floor), (-1.1, 3.8, floor + 1.2)), ((5.6, -3.7, floor), (7.3, -2.8, floor + 0.95))):
        m.box_collider(low, high)


def fort_hall(m: Model) -> None:
    """The chief's longhouse, 15 x 8 m on a stone footing: board walls, a steep board roof with crossed horns, a porch, a
    doorway for two leaves of camp_door and one long room inside."""
    floor, wall, eave, ridge = 1.0, 3.8, 3.5, 8.2

    for x, y in ((x, y) for x in (-7.0, -3.5, 0.0, 3.5, 7.0) for y in (-3.7, 0.0, 3.7)):
        m.blob("rock", (x, y, 0.35), (0.55, 0.5, 0.55), stone_tint(3.0), 0.14, 2, x * 17.0)

    m.box("wood", (0.0, 0.0, floor - 0.12), (15.2, 8.2, 0.26), DARK_WOOD)

    for x in (-7.5, -2.5, 2.5, 7.5):
        for y in (-4.0, 4.0):
            m.log((x, y, floor - 0.3), (x, y, wall + 0.3), 0.24, m.tone(GREY_WOOD), 0.9, 9, bend=0.004)

    plank_wall(m, (-7.5, -4.0), (7.5, -4.0), floor, wall, GREY_WOOD, 0.4, ((0.43, 0.57), (0.18, 0.25), (0.75, 0.82)))
    plank_wall(m, (7.5, 4.0), (-7.5, 4.0), floor, wall, GREY_WOOD, 0.4)
    plank_wall(m, (-7.5, 4.0), (-7.5, -4.0), floor, wall, GREY_WOOD, 0.4)
    plank_wall(m, (7.5, -4.0), (7.5, 4.0), floor, wall, GREY_WOOD, 0.4)

    for side in SIDES:
        m.hull("wood", [(side * 7.52 + thick, y, z) for thick in (-0.05, 0.05) for y, z in ((-4.0, wall), (4.0, wall), (0.0, ridge - 0.3))], BROWN_WOOD)
        board_roof(m, (side * 0.06, ridge), (side * 5.1, eave), 8.4)

        with at(m, side * 8.35, 0.0, ridge - 0.15):
            m.plank((0.0, -0.2, -0.2), (0.0, -2.2, 1.6), 0.26, 0.08, DARK_WOOD, (1.0, 0.0, 0.0))
            m.plank((0.0, 0.2, -0.2), (0.0, 2.2, 1.6), 0.26, 0.08, DARK_WOOD, (1.0, 0.0, 0.0))

        skull(m, side * 8.0, 0.0, ridge - 1.2, 1.3)

    m.log((-8.6, 0.0, ridge + 0.1), (8.6, 0.0, ridge + 0.1), 0.15, DARK_WOOD, 0.95, 8, bend=0.003)

    for side in SIDES:
        m.log((side * 1.22, -4.1, floor - 0.1), (side * 1.22, -4.1, wall), 0.13, DARK_WOOD, 0.95, 8, bend=0.003)

    m.box("wood", (0.0, -4.08, floor + 2.56), (2.6, 0.16, 0.5), DARK_WOOD, 0.0, 0.02)
    skull(m, 0.0, -4.35, floor + 2.75, 1.5)

    for step in range(int(15.0 / 0.32)):
        x = -7.4 + step * 0.32
        m.plank((x, -4.0, floor + 0.02), (x, -6.0, floor + 0.02), 0.3, 0.07, m.tone(GREY_WOOD, 0.18), band=(0.73, 0.97))

    for x in (-7.4, -3.0, 3.0, 7.4):
        m.log((x, -5.9, -0.3), (x, -5.9, eave - 0.2), 0.16, m.tone(GREY_WOOD), 0.9, 8)

    m.log((-7.8, -5.9, eave - 0.25), (7.8, -5.9, eave - 0.25), 0.13, BROWN_WOOD, 0.95, 7)
    board_roof(m, (-4.6, eave + 0.6), (-6.4, eave - 0.3), 7.9, BROWN_WOOD)

    for step in range(4):
        m.box("wood", (0.0, -6.2 - step * 0.34, floor - 0.25 * (step + 1) + 0.12), (2.6, 0.36, 0.24), m.tone(BROWN_WOOD, 0.1))

    for side in SIDES:
        with at(m, side * 1.8, -7.0):
            m.log((0.0, 0.0, 0.0), (0.0, 0.0, 1.0), 0.08, IRON, 0.9, 6)
            m.lathe("iron", (0.0, 0.0, 1.0), [(0.06, 0.0), (0.32, 0.12), (0.36, 0.28), (0.32, 0.28), (0.1, 0.14)], 12, IRON)
            m.lathe("ember", (0.0, 0.0, 1.14), [(0.26, 0.0), (0.2, 0.18), (0.05, 0.38)], 8, srgb("FFB45A"))

        ragged_banner(m, (side * 5.2 - 0.6, -6.05, eave - 0.35), 1.2, 2.2, CLOTHS[0])

        with at(m, side * 3.8, -4.15, floor + 1.7, 0.0, tilted(84.0, "X")):
            m.lathe("wood", (0.0, 0.0, 0.0), [(0.5, 0.0), (0.52, 0.03), (0.36, 0.08), (0.14, 0.12)], 16, CLOTHS[4] if side > 0 else CLOTHS[3])
            m.lathe("iron", (0.0, 0.0, 0.1), [(0.15, 0.0), (0.12, 0.07), (0.05, 0.11)], 10, STEEL)

    barrel(m, -6.6, -5.3, floor, 0.36)
    hall_room(m, floor)
    m.box_collider((-7.6, -4.1, 0.0), (7.6, 4.1, floor))

    for low, high in (((-7.6, -4.15, floor), (-1.1, -3.9, wall)), ((1.1, -4.15, floor), (7.6, -3.9, wall)), ((-1.1, -4.15, floor + 2.3), (1.1, -3.9, wall)),
                      ((-7.6, 3.9, floor), (7.6, 4.15, wall)), ((-7.65, -4.1, floor), (-7.4, 4.1, wall)), ((7.4, -4.1, floor), (7.65, 4.1, wall))):
        m.box_collider(low, high)

    m.box_collider((-7.6, -6.1, 0.0), (7.6, -4.0, floor))
    m.collider([(x, y, z) for x in (-1.3, 1.3) for y, z in ((-7.6, 0.0), (-6.0, floor), (-6.0, 0.0))], "Steps")
    m.collider([(x, y, z) for x in (-8.5, 8.5) for y, z in ((-5.2, eave), (0.0, ridge + 0.2), (5.2, eave), (0.0, wall))], "Roof")


MODELS = {
    "fort_wall": fort_wall, "fort_wall_ladder": fort_wall_ladder, "fort_tower": fort_tower, "fort_gatehouse": fort_gatehouse,
    "fort_bridge": fort_bridge, "fort_shed": fort_shed, "fort_corral": fort_corral, "fort_forge": fort_forge, "fort_hall": fort_hall,
}
