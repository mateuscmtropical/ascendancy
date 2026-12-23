"""What leans on the walls of Glasshaven's back streets, alleys and yards: firewood, casks, washtubs, a potter's rack, a
bench with its cat, the back door itself. world/wilds_alley_parts.gd tells the game their size.

The origin is on the ground at the foot of the wall: the wall is the plane y = 0, the street toward -y, x to the right
of who faces it, z up."""

import math

import numpy as np

import haven_house as h
import haven_prop_kit as kit
from haven_house import FLOWERS, GREENS, IRON, PALE_TIMBER, SHUTTER, STONE, TIMBER, UP
from haven_mesh import Mesh, srgb, unit
from haven_prop_kit import CLAY, FRESH_WOOD, GREY_WOOD, OAK, OLD_WOOD, STRAW, put

WATER = srgb("6E9AA6")
FLOUR = srgb("EFE5CF")
APPLE = srgb("C5392F")
FUR = {"ginger": srgb("D08A45"), "cream": srgb("F2E3C8"), "grey": srgb("6F6C70")}


def _lean_roof(mesh: Mesh, left: float, right: float, back: float, front: float, high: float, low: float) -> None:
    """Shingles laid in courses from the wall outward."""
    courses = 5
    slope = unit((0.0, front - back, low - high))
    up = np.cross((1.0, 0.0, 0.0), slope) * -1.0
    length = math.hypot(front - back, low - high)

    for course in range(courses):
        x = left - 0.08 - (0.07 if course % 2 else 0.0)

        while x < right + 0.06:
            wide = mesh.random.uniform(0.11, 0.19)
            away = length * (course + 0.62) / courses
            middle = np.array([x + wide * 0.5, back, high]) + slope * away + up * (0.02 + 0.012 * (course % 2) + mesh.random.uniform(0, 0.01))
            mesh.block("wood", middle, (length / courses * 1.45, wide - 0.008, 0.016), mesh.tone(GREY_WOOD, 0.2), 0.004, [slope, (1, 0, 0), np.cross(slope, (1, 0, 0))])
            x += wide


def wall_logs(mesh: Mesh) -> None:
    """Roofed rack of split logs, the chopping block with its axe before it."""
    for x in (-1.22, 0.02, 1.22):
        mesh.beam((x, -0.66, -0.05), (x, -0.66, 1.5), 0.085, 0.085, mesh.tone(TIMBER, 0.1), (0, 1, 0))
        mesh.beam((x, -0.05, -0.05), (x, -0.05, 1.86), 0.085, 0.085, mesh.tone(TIMBER, 0.1), (0, 1, 0))
        mesh.beam((x, 0.0, 1.86), (x, -0.8, 1.45), 0.07, 0.08, mesh.tone(TIMBER, 0.1))

    for y in (-0.56, -0.16):
        mesh.beam((-1.28, y, 0.1), (1.28, y, 0.1), 0.08, 0.09, mesh.tone(OLD_WOOD, 0.1))

    kit.stack_logs(mesh, -1.17, -0.03, 0.15, 1.36, -0.38, 0.5, 0.072)
    kit.stack_logs(mesh, 0.07, 1.17, 0.15, lambda x: 1.12 - 0.55 * max(0.0, x - 0.35), -0.38, 0.5, 0.08)
    _lean_roof(mesh, -1.3, 1.3, 0.0, -0.95, 1.95, 1.5)


def wall_rain(mesh: Mesh) -> None:
    """Rain butt under its downpipe, a dipper on the rim, the watering can and a wet stone below."""
    with put(mesh, (0.0, -0.42, 0.12)):
        kit.barrel(mesh, 0.36, 0.95, OLD_WOOD, WATER, 0.9)

    for x, y in ((-0.24, -0.26), (0.22, -0.28), (0.0, -0.64)):
        mesh.block("stone", (x, y, 0.05), (0.3, 0.24, 0.14), mesh.tone(STONE[3], 0.1), 0.04)

    mesh.tube("iron", [(0.02, -0.07, 3.0), (0.02, -0.07, 1.75), (0.02, -0.12, 1.55), (0.02, -0.3, 1.38), (0.02, -0.36, 1.26)], 0.045, srgb("6C7F74"), 8)

    for z in (2.75, 1.85):
        mesh.block("iron", (0.02, -0.04, z), (0.16, 0.09, 0.035), IRON, 0.006)

    mesh.tube("wood", [(0.1, -0.62, 1.12), (0.36, -0.78, 1.2)], 0.012, OLD_WOOD, 5)

    with put(mesh, (0.62, -0.42, 0.0), 30):
        kit.bucket(mesh, 0.15, 0.27, GREY_WOOD, WATER * 0.9)

    with put(mesh, (-0.6, -0.34, 0.0), 200):
        _watering_can(mesh)

    kit.flowers(mesh, (0.44, -0.12, 0.1), (0.16, 0.09, 0.14), [FLOWERS[2]], 26)
    kit.blades(mesh, (-0.36, -0.1, 0.0), 9, 0.26, 0.02, GREENS, 0.5)


def _watering_can(mesh: Mesh) -> None:
    tin = srgb("7F9089")
    mesh.lathe("iron", (0, 0, 0), [(0.0, 0.0), (0.12, 0.0), (0.115, 0.13), (0.1, 0.25), (0.085, 0.25), (0.0, 0.2)], 14, tin)
    mesh.tube("iron", [(0.1, 0, 0.06), (0.24, 0, 0.18), (0.32, 0, 0.3)], 0.017, tin, 7)
    mesh.lathe("iron", (0.325, 0, 0.29), [(0.015, 0.0), (0.045, 0.045), (0.0, 0.05)], 10, tin)
    mesh.tube("iron", [(-0.1, 0, 0.06), (-0.19, 0, 0.16), (-0.12, 0, 0.27), (0.04, 0, 0.3), (0.08, 0, 0.24)], 0.01, tin, 5)


def wall_casks(mesh: Mesh) -> None:
    """Three casks lying on their chocks, one on top; staves and hoops of the next ones by the wall."""
    for x, z in ((-0.62, 0.42), (0.14, 0.42), (-0.24, 1.0)):
        with put(mesh, (x, -0.06, z), 0, 90, mesh.random.uniform(-40, 40)):
            kit.barrel(mesh, 0.345, 0.88, OAK)

    for y in (-0.24, -0.74):
        mesh.beam((-1.05, y, 0.05), (0.6, y, 0.05), 0.09, 0.1, mesh.tone(OLD_WOOD, 0.1))

        for x in (-1.0, -0.24, 0.52):
            mesh.block("wood", (x, y, 0.15), (0.16, 0.09, 0.12), mesh.tone(OLD_WOOD, 0.1), 0.02)

    for number in range(9):
        x = 0.8 + number * 0.075
        tall = mesh.random.uniform(0.98, 1.16)
        mesh.beam((x, -0.4 - 0.03 * (number % 3), 0.0), (x + mesh.random.uniform(-0.03, 0.03), -0.06, tall), 0.07, 0.02, mesh.tone(OAK, 0.18), (0, -1, 0.3), bevel=0.005)

    for number, (x, z, radius) in enumerate(((0.95, 1.62, 0.26), (1.05, 1.6, 0.3), (1.16, 1.64, 0.22))):
        ring = [(x + math.cos(angle) * radius, -0.05 - 0.022 * number, z + math.sin(angle) * radius) for angle in np.linspace(0, math.tau, 25)]
        mesh.tube("iron", ring, 0.011, kit.HOOP, 4)

    mesh.block("wood", (1.05, -0.05, 1.88), (0.5, 0.09, 0.06), TIMBER, 0.01)
    kit.scraps(mesh, (0.7, -0.75), (1.5, -0.1), 26, [FRESH_WOOD, OAK], 0.05)


def wall_pots(mesh: Mesh) -> None:
    """The potter's drying rack: raw clay on the top shelf, glazed ware below, a crock of slip and shards at its foot."""
    for x in (-1.0, 1.0):
        for y in (-0.06, -0.5):
            mesh.beam((x, y, 0.0), (x, y, 1.62), 0.06, 0.06, mesh.tone(TIMBER, 0.1), (0, 1, 0))
        for z in (0.25, 1.1):
            mesh.beam((x, -0.06, z), (x, -0.5, z + 0.3), 0.04, 0.05, mesh.tone(TIMBER, 0.1))

    glazes = [srgb("4F8E8A"), srgb("D8A94A"), srgb("5B7DA5"), srgb("7FA66B")]

    for level, z in enumerate((0.34, 0.86, 1.38)):
        kit.board(mesh, (0, -0.28, z), (2.14, 0.5, 0.035), OLD_WOOD)
        x = -0.86

        while x < 0.9:
            kind = mesh.random.choice(("jar", "crock", "bowl", "jug", "flowerpot") if level else ("jar", "crock", "crock"))
            size = {"jar": 0.76, "crock": 0.86, "bowl": 1.0, "jug": 1.0, "flowerpot": 1.0}[kind] * mesh.random.uniform(0.88, 1.05)
            wide = 2 * max(radius for radius, _z in kit.POTS[kind]) * size
            raw = level == 2
            with put(mesh, (x + wide / 2, -0.27 + mesh.random.uniform(-0.06, 0.06), z + 0.018), mesh.random.uniform(0, 360)):
                kit.pot(mesh, kind, srgb("A89C8A") if raw else CLAY, size, None if raw or mesh.random.random() < 0.35 else mesh.random.choice(glazes))
            x += wide + mesh.random.uniform(0.02, 0.09)

    with put(mesh, (1.32, -0.36, 0.0)):
        kit.pot(mesh, "vase", CLAY * 0.9, 1.35, glazes[0])

    kit.scraps(mesh, (-1.0, -0.85), (1.3, -0.5), 18, [CLAY, CLAY * 0.7], 0.05)


def wall_herbs(mesh: Mesh) -> None:
    """Three steps of potted herbs and flowers, beans climbing the wall behind."""
    for step, (y, z) in enumerate(((-0.18, 0.72), (-0.42, 0.42), (-0.64, 0.12))):
        kit.board(mesh, (0, y, z), (1.7, 0.25, 0.035), GREY_WOOD)
        for x in (-0.78, 0.78):
            mesh.beam((x, y, 0.0), (x, y, z), 0.05, 0.05, mesh.tone(OLD_WOOD, 0.1), (0, 1, 0), bevel=0.01)

        for x in np.linspace(-0.66, 0.66, 5):
            size = mesh.random.uniform(0.68, 0.9)
            with put(mesh, (x + mesh.random.uniform(-0.04, 0.04), y, z + 0.018)):
                kit.pot(mesh, "flowerpot", mesh.tone(CLAY, 0.12), size)
            top = (x, y, z + 0.25 * size)
            lot = mesh.random.random()

            if lot < 0.35:
                kit.blades(mesh, top, 12, 0.26, 0.016, [srgb("7FA66B"), srgb("9DBE7E")], 0.6)
            elif lot < 0.7:
                kit.flowers(mesh, (top[0], top[1], top[2] + 0.08), (0.12, 0.12, 0.1), [mesh.random.choice(FLOWERS)], 26)
            else:
                mesh.leaves((top[0], top[1], top[2] + 0.07), (0.12, 0.12, 0.1), 34, [srgb("8FA98A"), srgb("A9C09B")], 0.07)

    for x in np.linspace(-0.8, 0.8, 6):
        mesh.tube("wood", [(x, -0.02, 0.6), (x, -0.03, 2.1)], 0.009, OLD_WOOD, 4)

    for z in (1.1, 1.55, 2.0):
        mesh.tube("wood", [(-0.86, -0.03, z), (0.86, -0.03, z)], 0.009, OLD_WOOD, 4)

    for x in (-0.64, -0.16, 0.32, 0.64):
        kit.climber(mesh, [(x + 0.06 * math.sin(z * 5 + x * 9), -0.05, z) for z in np.linspace(0.75, mesh.random.uniform(1.7, 2.1), 8)], 24)

    kit.flowers(mesh, (0.1, -0.06, 1.7), (0.6, 0.05, 0.3), [FLOWERS[0], FLOWERS[2]], 24)


def wall_sacks(mesh: Mesh) -> None:
    """Flour come from the mill, cabbages in a crate, onions in a basket."""
    for x, y, turn, tilt in ((-0.78, -0.28, 0, -7), (-0.3, -0.27, 60, -6), (-0.54, -0.72, 20, 0)):
        with put(mesh, (x, y, 0.0), 0, tilt), put(mesh, (0, 0, 0), turn):
            kit.sack(mesh, 0.25, 0.66)

    with put(mesh, (-0.02, -0.7, 0.0), 40):
        kit.sack(mesh, 0.23, 0.46, kit.SACKING * 0.9, True, FLOUR)

    with put(mesh, (0.62, -0.32, 0.0), 6):
        kit.crate(mesh, (0.72, 0.5, 0.32))
    with put(mesh, (0.6, -0.31, 0.34), -5):
        kit.crate(mesh, (0.7, 0.48, 0.3), OLD_WOOD)

    for x in (0.38, 0.6, 0.83):
        for y in (-0.41, -0.2):
            kit.cabbage(mesh, (x, y, 0.56), 0.13, mesh.random.choice([None, srgb("8E6B94")]))

    with put(mesh, (0.72, -0.86, 0.0)):
        kit.basket(mesh, 0.2, 0.2)
        for _ in range(16):
            angle, reach = mesh.random.uniform(0, 6.3), mesh.random.uniform(0, 0.17)
            mesh.lathe("ware", (math.cos(angle) * reach, math.sin(angle) * reach, 0.15 + 0.06 * (1 - reach / 0.17)), [(0.0, 0.0), (0.035, 0.012), (0.045, 0.035), (0.03, 0.06), (0.006, 0.085)], 9, mesh.tone(srgb("C98A4B"), 0.12))


def wall_tools(mesh: Mesh) -> None:
    """The gardener's rail: rake, shovel, hoe, fork and besom, the ladder hung flat, the grindstone below it."""
    kit.board(mesh, (0, -0.035, 1.42), (2.5, 0.05, 0.12), TIMBER)

    for number, (kind, x) in enumerate((("rake", -1.05), ("shovel", -0.72), ("hoe", -0.44), ("fork", -0.18))):
        with put(mesh, (x, -0.24, 0.0), 0, -7, mesh.random.uniform(-3, 3)):
            kit.handled(mesh, kind, 1.5 - 0.05 * (number % 2))
        mesh.tube("wood", [(x - 0.05, -0.04, 1.42), (x - 0.05, -0.17, 1.44)], 0.011, OLD_WOOD, 5)

    with put(mesh, (0.08, -0.2, 0.0), 0, -6, 3):
        kit.broom(mesh, 1.46)

    for z in (1.86, 2.2):
        kit.pole(mesh, (-1.15, -0.09, z), (1.2, -0.09, z), 0.028, OLD_WOOD)
    for x in np.linspace(-0.98, 1.0, 8):
        kit.pole(mesh, (x, -0.09, 1.86), (x, -0.09, 2.2), 0.017, PALE_TIMBER, 5)
    for x in (-0.6, 0.65):
        mesh.tube("iron", [(x, 0.0, 1.8), (x, -0.15, 1.8), (x, -0.15, 1.88)], 0.012, IRON, 5)

    for x in (0.62, 1.12):
        for y in (-0.16, -0.62):
            mesh.beam((x, y * 1.05, 0.0), (x, -0.39 + (y + 0.39) * 0.45, 0.62), 0.055, 0.06, mesh.tone(OLD_WOOD, 0.1), (1, 0, 0))
        mesh.beam((x, -0.62, 0.6), (x, -0.14, 0.6), 0.06, 0.06, mesh.tone(OLD_WOOD, 0.1))

    with put(mesh, (0.87, -0.39, 0.62), 90, 90):
        mesh.lathe("stone", (0, 0, 0), [(0.0, -0.055), (0.29, -0.055), (0.3, -0.045), (0.3, 0.045), (0.29, 0.055), (0.0, 0.055)], 22, srgb("A9A69C"))
    mesh.tube("iron", [(0.55, -0.39, 0.62), (1.24, -0.39, 0.62), (1.24, -0.39, 0.44), (1.34, -0.39, 0.44)], 0.014, IRON, 6)


def cat(mesh: Mesh, fur=FUR["ginger"], belly=FUR["cream"]) -> None:
    """Asleep in a ring, nose under the tail."""
    grid, tones = [], []
    turn = np.linspace(-0.5, 4.3, 15)

    for number, angle in enumerate(turn):
        share = number / (len(turn) - 1)
        thick = 0.088 * math.sin(math.pi * min(1.0, 0.18 + share * 0.86)) ** 0.6
        middle = np.array([math.cos(angle) * 0.115, math.sin(angle) * 0.1, thick * 0.86])
        way = np.array([math.cos(angle), math.sin(angle), 0.0])
        ring = [middle + way * math.cos(turned) * thick + UP * math.sin(turned) * thick * 0.92 for turned in np.linspace(0, math.tau, 11)]
        grid.append(ring)
        stripe = 0.72 if number % 3 == 0 else 1.0
        tones.append([(fur * stripe if math.sin(turned) > -0.2 else belly) for turned in np.linspace(0, math.tau, 11)])

    mesh.sheet("fabric", np.array(grid), np.array(tones), both=True)
    head = np.array([math.cos(4.55) * 0.12, math.sin(4.55) * 0.12, 0.075])
    mesh.lathe("fabric", head, [(0.0, -0.05), (0.05, -0.034), (0.066, 0.0), (0.056, 0.032), (0.03, 0.05), (0.0, 0.055)], 12, fur)

    for side in (-1, 1):
        ear = head + np.array([0.0, side * 0.038, 0.04])
        mesh.polygon("fabric", [ear + (-0.0, -0.022, 0), ear + (0.0, 0.022, 0), ear + (0, side * 0.012, 0.045)], fur * 0.8)

    mesh.lathe("fabric", head + (0.055, 0, -0.012), [(0.0, -0.02), (0.026, 0.0), (0.0, 0.02)], 8, belly)
    tail = [(math.cos(angle) * 0.2, math.sin(angle) * 0.18, 0.03) for angle in np.linspace(3.2, 5.4, 9)]
    mesh.tube("fabric", tail, 0.022, fur * 0.85, 7)


def wall_bench(mesh: Mesh) -> None:
    """A plank on two stones where the street sits of an evening: a folded blanket, a jug, the cat."""
    for x in (-0.68, 0.7):
        mesh.block("stone", (x, -0.3, 0.19), (0.3, 0.36, 0.42), mesh.tone(STONE[1], 0.08), 0.05)

    kit.board(mesh, (0, -0.3, 0.43), (1.95, 0.42, 0.065), OLD_WOOD, 0.02, width=0.22)

    for layer, tint in enumerate((srgb("A8483E"), srgb("E3D3AE"), srgb("4C7AA0"))):
        mesh.block("fabric", (0.68, -0.3, 0.483 + layer * 0.034), (0.4 - layer * 0.015, 0.34, 0.036), tint, 0.016)

    with put(mesh, (-0.72, -0.26, 0.463), 60):
        kit.pot(mesh, "jug", CLAY, 0.72, srgb("5B7DA5"))
    with put(mesh, (0.66, -0.3, 0.585), 25):
        cat(mesh)
    with put(mesh, (-1.18, -0.28, 0.0)):
        kit.pot(mesh, "crock", CLAY * 0.9, 1.0)
        kit.flowers(mesh, (0, 0, 0.42), (0.21, 0.21, 0.17), [FLOWERS[0], FLOWERS[1]], 60)


def wall_wash(mesh: Mesh) -> None:
    """Two tubs on their trestle, the ribbed board, soap, the wrung heap in its basket."""
    for x in (-0.95, 0.75):
        for y in (-0.22, -0.7):
            mesh.beam((x, y * 1.08, 0.0), (x, y, 0.5), 0.06, 0.06, mesh.tone(OLD_WOOD, 0.1), (1, 0, 0))
    kit.board(mesh, (-0.1, -0.46, 0.52), (2.0, 0.56, 0.05), GREY_WOOD)

    with put(mesh, (-0.62, -0.46, 0.545)):
        kit.tub(mesh, 0.31, 0.32, OAK, srgb("BFD6D9"))
        for _ in range(9):
            angle, reach = mesh.random.uniform(0, 6.3), mesh.random.uniform(0.02, 0.22)
            mesh.lathe("ware", (math.cos(angle) * reach, math.sin(angle) * reach, 0.245), [(0.05, 0.0), (0.045, 0.022), (0.0, 0.034)], 8, srgb("F3F5F2"))
    with put(mesh, (0.14, -0.46, 0.545)):
        kit.tub(mesh, 0.3, 0.3, OLD_WOOD, srgb("8FB4BE"))

    with put(mesh, (-0.62, -0.44, 0.6), 0, -22):
        kit.board(mesh, (0, 0, 0.28), (0.3, 0.03, 0.56), PALE_TIMBER)
        for z in np.linspace(0.08, 0.44, 11):
            mesh.tube("iron", [(-0.12, -0.022, z), (0.12, -0.022, z)], 0.009, kit.STEEL * 0.7, 5)

    mesh.block("ware", (0.6, -0.5, 0.57), (0.11, 0.07, 0.045), srgb("E9DDAE"), 0.014)

    with put(mesh, (1.12, -0.42, 0.0), 20):
        kit.basket(mesh, 0.25, 0.26, wide=1.3)
        for tint in (0, 1, 2, 4, 5):
            angle = tint * 1.3
            with put(mesh, (0.13 * math.cos(angle), 0.09 * math.sin(angle), 0.2)):
                kit.sack(mesh, 0.13, 0.16, kit.WASHING[tint])


def wall_cart(mesh: Mesh) -> None:
    """A handcart tipped up on its tail against the wall, a spare wheel and coiled rope by it."""
    with put(mesh, (-0.3, -0.72, 0.42), 0, 0, 0), put(mesh, (0, 0, 0), 0, 62):
        handcart(mesh)

    with put(mesh, (1.02, -0.2, 0.44), 0, -12):
        kit.wheel(mesh, 0.44)

    for turn in range(4):
        ring = [(0.95 + math.cos(angle) * (0.2 - 0.012 * turn), -0.62 + math.sin(angle) * (0.2 - 0.012 * turn), 0.03 + 0.04 * turn) for angle in np.linspace(0, math.tau, 19)]
        mesh.tube("fabric", ring, 0.02, mesh.tone(kit.ROPE, 0.08), 5)


def handcart(mesh: Mesh) -> None:
    """Two wheels under a slatted bed, shafts toward -y; the axle is the origin."""
    kit.board(mesh, (0, 0.05, 0.12), (0.8, 1.25, 0.035), GREY_WOOD)

    for side in (-1, 1):
        kit.pole(mesh, (side * 0.36, 0.68, 0.075), (side * 0.3, -1.35, 0.1), 0.032, TIMBER)
        kit.board(mesh, (side * 0.4, 0.05, 0.27), (0.028, 1.25, 0.2), OLD_WOOD)

        for y in (-0.5, 0.05, 0.6):
            mesh.block("wood", (side * 0.425, y, 0.23), (0.36, 0.05, 0.035), mesh.tone(TIMBER, 0.1), 0.008, [UP, (0, 1, 0), (-1, 0, 0)])

        with put(mesh, (side * 0.53, 0.0, 0.0), 90):
            kit.wheel(mesh, 0.4, OLD_WOOD, 8)

    kit.board(mesh, (0, 0.67, 0.27), (0.8, 0.028, 0.2), OLD_WOOD)
    kit.pole(mesh, (-0.34, -1.24, 0.1), (0.34, -1.24, 0.1), 0.026, PALE_TIMBER)
    kit.pole(mesh, (-0.56, 0, 0), (0.56, 0, 0), 0.03, OLD_WOOD)


def wall_junk(mesh: Mesh) -> None:
    """What nobody threw away: planks on end, a split crate, a cracked jar, nettles growing through."""
    for number in range(6):
        x = -0.75 + number * 0.13
        tall = mesh.random.uniform(1.2, 2.05)
        mesh.beam((x, -0.38 + 0.03 * (number % 2), 0.0), (x + mesh.random.uniform(-0.1, 0.14), -0.04, tall), 0.13, 0.03, mesh.tone(GREY_WOOD, 0.22), (0, -1, 0.25), bevel=0.006)

    with put(mesh, (0.32, -0.36, 0.0), 14):
        kit.crate(mesh, (0.62, 0.46, 0.36), GREY_WOOD)
    with put(mesh, (0.44, -0.3, 0.44), -20, 14, 8):
        kit.crate(mesh, (0.5, 0.38, 0.28), OLD_WOOD)
    with put(mesh, (0.88, -0.4, 0.12), 40, 78):
        kit.pot(mesh, "jar", CLAY * 0.8, 1.0)
    with put(mesh, (-0.98, -0.24, 0.36), 0, -14):
        kit.wheel(mesh, 0.36, GREY_WOOD, 7)

    for x, y in ((-0.5, -0.55), (0.0, -0.22), (0.66, -0.62), (-1.1, -0.4), (0.95, -0.12)):
        kit.blades(mesh, (x, y, 0.0), 11, mesh.random.uniform(0.3, 0.52), 0.035, [srgb("6C8F4A"), srgb("587A3E")], 0.45)


def back_door(mesh: Mesh) -> None:
    """The kitchen door: worn steps, stone jambs, a plank hood on brackets and the lantern that stays lit at night."""
    color = SHUTTER[mesh.random.choice(["green", "blue"])] * 0.8
    _door(mesh, color)


def back_door_red(mesh: Mesh) -> None:
    _door(mesh, SHUTTER["red"] * 0.75, True)


def _door(mesh: Mesh, color, has_vine: bool = False) -> None:
    half, tall = 0.46, 1.92

    for number in range(6):
        left = -half + 2 * half * number / 6
        mesh.block("wood", (left + half / 6, -0.05, 0.22 + tall / 2), (tall, 2 * half / 6 - 0.008, 0.05), mesh.tone(color, 0.13), 0.01, [UP, (1, 0, 0), (0, 1, 0)])

    for z in (0.5, 1.78):
        mesh.block("iron", (-0.06, -0.082, z), (0.76, 0.014, 0.065), IRON, 0.005)
        for x in (-0.36, -0.1, 0.16):
            mesh.lathe("iron", (x, -0.095, z - 0.012), [(0.0, 0.0), (0.018, 0.006), (0.018, 0.018), (0.0, 0.024)], 6, IRON * 1.4)

    ring = [(0.34 + 0.055 * math.cos(angle), -0.1, 1.16 + 0.055 * math.sin(angle)) for angle in np.linspace(0, math.tau, 11)]
    mesh.tube("iron", ring, 0.011, IRON * 1.6, 5)

    for side in (-1, 1):
        for step in range(6):
            wide = 0.26 if step % 2 else 0.18
            mesh.block("stone", (side * (half + wide / 2), -0.06, 0.2 + tall * (step + 0.5) / 6), (wide, 0.18, tall / 6 - 0.015), mesh.tone(mesh.random.choice(STONE), 0.08), 0.022)

    mesh.block("stone", (0, -0.06, 0.2 + tall + 0.13), (2 * half + 0.56, 0.2, 0.26), mesh.tone(STONE[2], 0.05), 0.03)
    mesh.block("stone", (0, -0.42, 0.04), (1.42, 0.84, 0.16), mesh.tone(STONE[1], 0.06), 0.045)
    mesh.block("stone", (0.02, -0.24, 0.16), (1.14, 0.48, 0.13), mesh.tone(STONE[0], 0.06), 0.045)

    for side in (-1, 1):
        x = side * 0.78
        mesh.beam((x, -0.02, 2.02), (x, -0.02, 2.66), 0.08, 0.07, mesh.tone(TIMBER, 0.08), (0, 1, 0))
        mesh.beam((x, 0.0, 2.6), (x, -0.86, 2.36), 0.07, 0.08, mesh.tone(TIMBER, 0.08))
        mesh.beam((x, -0.04, 2.08), (x, -0.6, 2.42), 0.06, 0.06, mesh.tone(TIMBER, 0.08))

    _lean_roof(mesh, -0.86, 0.86, 0.0, -1.0, 2.72, 2.42)
    h.lantern(mesh, (-0.42, -0.72, 2.36))
    mesh.block("iron", (0.62, -0.62, 0.17), (0.02, 0.16, 0.12), IRON, 0.004)

    with put(mesh, (0.9, -0.3, 0.0), 30):
        kit.pot(mesh, "crock", CLAY, 0.85, srgb("D8A94A"))
    with put(mesh, (-0.92, -0.26, 0.0), 0, -9):
        kit.broom(mesh, 1.36)

    if has_vine:
        stem = [(0.74 + 0.05 * math.sin(z * 4), -0.08, z) for z in np.linspace(0.0, 2.9, 10)] + [(0.3, -0.12, 3.0), (-0.3, -0.1, 3.05), (-0.8, -0.1, 2.95)]
        kit.climber(mesh, stem, 60, GREENS, 0.13)
        kit.climber(mesh, stem, 16, [FLOWERS[0], FLOWERS[3]], 0.09)


def alley_lamp(mesh: Mesh) -> None:
    """Lantern on its curled bracket, for the corner of an alley. The bracket's foot is 2.7 m up the wall."""
    mesh.block("iron", (0, -0.015, 2.62), (0.07, 0.025, 0.46), IRON, 0.008)
    mesh.tube("iron", [(0, 0, 2.78), (0, -0.3, 2.84), (0, -0.55, 2.78)], 0.017, IRON, 7)
    curl = [(0, -0.03 - 0.4 * (1 - math.cos(angle)), 2.46 + 0.33 * math.sin(angle)) for angle in np.linspace(0, math.pi / 2, 9)]
    mesh.tube("iron", curl, 0.012, IRON, 6)
    knot = [(0, -0.17 - 0.06 * math.sin(turn) * (1 - turn / 9), 2.68 + 0.06 * math.cos(turn) * (1 - turn / 9)) for turn in np.linspace(0, 7.5, 15)]
    mesh.tube("iron", knot, 0.009, IRON, 5)
    mesh.tube("iron", [(0, -0.52, 2.79), (0, -0.52, 2.62)], 0.007, IRON, 5)
    h.lantern(mesh, (0, -0.52, 2.62))


def alley_arch(mesh: Mesh) -> None:
    """Stone brace between the two houses of an alley, 3 m apart (x), ivy over it and a lantern under its crown."""
    half, spring, rise, thick, deep = 1.55, 3.0, 0.62, 0.42, 0.62
    count = 15

    for step in range(count):
        first, second = math.pi * (step + 0.03) / count, math.pi * (step + 0.97) / count
        ring = [(-math.cos(angle) * (half + grow), spring + math.sin(angle) * (rise + grow * 0.9)) for angle, grow in ((first, 0.0), (second, 0.0), (second, thick), (first, thick))]
        color = mesh.tone(mesh.random.choice(STONE), 0.1)
        front = [np.array([x, -deep / 2, z]) for x, z in ring]
        back = [np.array([x, deep / 2, z]) for x, z in ring]
        mesh.stud("stone", front[::-1] if np.cross(front[1] - front[0], front[2] - front[0])[1] > 0 else front, (0, -1, 0), 0.03, 0.025, color)
        mesh.stud("stone", back if np.cross(back[1] - back[0], back[2] - back[0])[1] > 0 else back[::-1], (0, 1, 0), 0.03, 0.025, color)
        mesh.polygon("stone", [front[1], front[0], back[0], back[1]], color * 0.82)
        mesh.polygon("stone", [front[3], front[2], back[2], back[3]], color * 1.05)

    for side in (-1, 1):
        mesh.block("stone", (side * 1.42, 0, spring - 0.1), (0.3, 0.74, 0.2), mesh.tone(STONE[2], 0.05), 0.03)
        mesh.block("stone", (side * 1.46, 0, spring - 0.3), (0.2, 0.58, 0.2), mesh.tone(STONE[1], 0.05), 0.03)

    for x in np.linspace(-1.5, 1.5, 12):
        z = spring + math.sqrt(max(0.0, 1 - (x / 2.0) ** 2)) * (rise + thick * 0.95)
        mesh.leaves((x, mesh.random.uniform(-0.2, 0.2), z + 0.03), (0.22, 0.36, 0.1), 26, GREENS, 0.13)

    for x in (-1.1, -0.55, 0.9):
        low = mesh.random.uniform(0.35, 0.8)
        kit.climber(mesh, [(x + 0.03 * math.sin(z * 9), -0.36, spring + 0.7 - z) for z in np.linspace(0, low, 5)], 12, GREENS, 0.11)

    mesh.tube("iron", [(0, 0, spring + rise), (0, 0, spring + 0.32)], 0.009, IRON, 5)
    h.lantern(mesh, (0, 0, spring + 0.32))


def alley_line(mesh: Mesh) -> None:
    """Two short lines of small washing from wall to wall of an alley, 3 m apart (x)."""
    kit.washing(mesh, (-1.5, -0.45, 3.7), (1.5, -0.3, 3.8), 0.12, "hkach")
    kit.washing(mesh, (-1.5, 0.5, 4.3), (1.5, 0.35, 4.15), 0.13, "tchk")

    for x, y, z in ((-1.5, -0.45, 3.7), (1.5, -0.3, 3.8), (-1.5, 0.5, 4.3), (1.5, 0.35, 4.15)):
        mesh.tube("iron", [(x + math.copysign(0.03, x), y, z + 0.02), (x - math.copysign(0.04, x), y, z)], 0.012, IRON, 5)


def street_line(mesh: Mesh) -> None:
    """The long line across a back street, 11.6 m from house to house (x)."""
    kit.washing(mesh, (-5.8, 0, 5.15), (5.8, 0.1, 5.05), 0.5, "sshtachscthhks")


def street_line_small(mesh: Mesh) -> None:
    kit.washing(mesh, (-5.8, 0, 5.0), (5.8, -0.1, 5.2), 0.55, "hatckhhsaccths")


WALL_PIECES = {
    "wall_logs": wall_logs,
    "wall_rain": wall_rain,
    "wall_casks": wall_casks,
    "wall_pots": wall_pots,
    "wall_herbs": wall_herbs,
    "wall_sacks": wall_sacks,
    "wall_tools": wall_tools,
    "wall_bench": wall_bench,
    "wall_wash": wall_wash,
    "wall_cart": wall_cart,
    "wall_junk": wall_junk,
    "back_door": back_door,
    "back_door_red": back_door_red,
    "alley_lamp": alley_lamp,
    "alley_arch": alley_arch,
    "alley_line": alley_line,
    "street_line": street_line,
    "street_line_small": street_line_small,
}
