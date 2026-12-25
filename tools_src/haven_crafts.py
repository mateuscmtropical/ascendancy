"""What stands in the yards of Glasshaven where a trade is worked: the cooper's fire, the potter's kiln, the dyer's vats
and cloths, the wheelwright's cart, the mason's block, the sawyer's trestle. The household yards are in haven_yards.py.

The origin is on the ground in the middle of the piece, its front toward -y, z up."""

import math

import numpy as np

import haven_prop_kit as kit
import haven_soft_kit as soft
from haven_house import IRON, PALE_TIMBER, STONE, TIMBER, UP
from haven_mesh import Mesh, srgb, unit
from haven_prop_kit import BARK, CLAY, FRESH_WOOD, GREY_WOOD, OAK, OLD_WOOD, STEEL, put

BRICK = [srgb(tone) for tone in ("B0674A", "9E5A42", "C27B58", "A86E54")]
SOOT = srgb("3B3432")
EMBER = np.ones(3)
DYES = [srgb(tone) for tone in ("2F5F8F", "A8382F", "D9A034", "5E7F3A", "7A4470")]


def trestle(mesh: Mesh, x: float, y: float, tall: float, wide: float = 0.6, color=OLD_WOOD) -> None:
    """Saw-horse across y: a beam on four splayed legs."""
    mesh.beam((x, y - wide / 2, tall), (x, y + wide / 2, tall), 0.09, 0.1, mesh.tone(color, 0.1))

    for side in (-1, 1):
        for lean in (-1, 1):
            foot = (x + lean * 0.2, y + side * wide * 0.52, 0.0)
            mesh.beam(foot, (x + lean * 0.03, y + side * wide * 0.36, tall), 0.05, 0.06, mesh.tone(color, 0.1), (0, 1, 0), bevel=0.012)


def fire(mesh: Mesh, at, radius: float, count: int = 14) -> None:
    """Glowing coals with a few charred billets over them."""
    at = np.asarray(at, dtype=float)

    for _ in range(count):
        angle, reach = mesh.random.uniform(0, math.tau), radius * math.sqrt(mesh.random.random())
        size = radius * mesh.random.uniform(0.2, 0.36)
        spot = at + (math.cos(angle) * reach, math.sin(angle) * reach, mesh.random.uniform(0.0, 0.05))
        turn = unit([mesh.random.gauss(0, 1) for _ in range(3)])
        side = unit(np.cross(turn, UP + 0.01))
        mesh.block("ember" if mesh.random.random() < 0.62 else "stone", spot, (size, size * 0.8, size * 0.7), mesh.tone(EMBER * 0.8, 0.2) if mesh.random.random() < 0.8 else SOOT, 0.02, [turn, side, np.cross(turn, side)])

    for number in range(3):
        angle = math.tau * number / 3 + 0.5
        way = np.array([math.cos(angle), math.sin(angle), 0.0])
        kit.pole(mesh, at + way * radius * 0.95, at - way * radius * 0.2 + UP * radius * 0.75, radius * 0.13, SOOT * 1.6, 6)


def yard_cooper(mesh: Mesh) -> None:
    """A cask being raised over its cresset: the staves still spread like a skirt, the fire inside; the shaving horse beside."""
    count = 15

    for number in range(count):
        angle = math.tau * number / count
        way, side = np.array([math.cos(angle), math.sin(angle), 0.0]), np.array([-math.sin(angle), math.cos(angle), 0.0])
        low, middle, top = way * 0.52 + UP * 0.12, way * 0.44 + UP * 0.6, way * 0.3 + UP * 1.02
        tint = mesh.tone(OAK, 0.15)

        for start, end, wide in ((low, middle, 0.125), (middle - (middle - low) * 0.02, top, 0.118)):
            along = unit(end - start)
            mesh.block("wood", (start + end) / 2, (np.linalg.norm(end - start), wide, 0.028), tint, 0.006, [along, side, np.cross(along, side)])

    for z, radius in ((0.98, 0.33), (0.76, 0.4)):
        kit.hoop(mesh, z, radius, 0.05, -0.2, 24)

    mesh.lathe("iron", (0, 0, 0.0), [(0.0, 0.05), (0.2, 0.05), (0.24, 0.3), (0.22, 0.3), (0.17, 0.09)], 12, IRON, False)
    fire(mesh, (0, 0, 0.3), 0.19)
    _shaving_horse(mesh, 1.45, 0.05, 78)

    with put(mesh, (-1.2, 0.35, 0.0)):
        mesh.lathe("wood", (0, 0, 0), [(0.27, 0.0), (0.25, 0.1), (0.25, 0.56), (0.0, 0.56)], 11, BARK * 1.1)
        kit.disc(mesh, (0, 0, 0.562), UP, 0.25, FRESH_WOOD * 0.85, 11)
        mesh.beam((-0.16, -0.05, 0.6), (0.2, 0.08, 0.6), 0.028, 0.03, PALE_TIMBER, bevel=0.006)
        mesh.block("iron", (0.2, 0.08, 0.6), (0.06, 0.2, 0.06), STEEL * 0.45, 0.012)

    for number in range(3):
        with put(mesh, (-1.25 + 0.06 * number, -0.55 - 0.05 * number, 0.025 + 0.03 * number), 0, 3 * number):
            kit.hoop(mesh, 0.0, 0.32 - 0.03 * number, 0.045, 0.1)

    kit.scraps(mesh, (0.85, -0.85), (2.1, 0.8), 70, [FRESH_WOOD, FRESH_WOOD * 0.9, OAK], 0.055)
    kit.scraps(mesh, (-0.9, -1.0), (0.8, -0.5), 16, [FRESH_WOOD, OAK], 0.05)


def _shaving_horse(mesh: Mesh, x: float, y: float, turn: float) -> None:
    """The bench one rides, foot on the clamp, drawknife on the stave."""
    with put(mesh, (x, y, 0.0), turn):
        mesh.beam((-0.8, 0, 0.5), (0.8, 0, 0.5), 0.2, 0.09, mesh.tone(OLD_WOOD, 0.08))
        for along in (-0.68, 0.62):
            for side in (-1, 1):
                mesh.beam((along + 0.08 * math.copysign(1, along), side * 0.27, 0.0), (along, side * 0.07, 0.48), 0.06, 0.055, mesh.tone(OLD_WOOD, 0.1), (1, 0, 0), bevel=0.012)

        mesh.block("wood", (0.4, 0, 0.7), (0.95, 0.17, 0.045), mesh.tone(OAK, 0.1), 0.01, [unit((1, 0, -0.18)), (0, 1, 0), unit((0.18, 0, 1))])
        mesh.beam((0.72, 0, 0.5), (0.72, 0, 0.68), 0.15, 0.06, OLD_WOOD, (1, 0, 0))
        for side in (-1, 1):
            mesh.beam((0.3, side * 0.13, 0.1), (0.38, side * 0.13, 0.92), 0.045, 0.05, mesh.tone(TIMBER, 0.08), (0, 1, 0), bevel=0.01)
        mesh.beam((0.38, -0.17, 0.86), (0.38, 0.17, 0.86), 0.1, 0.1, TIMBER)
        mesh.beam((0.3, -0.22, 0.12), (0.3, 0.22, 0.12), 0.06, 0.06, TIMBER)
        mesh.beam((-0.1, -0.05, 0.83), (0.92, 0.02, 0.69), 0.1, 0.025, mesh.tone(FRESH_WOOD, 0.08), bevel=0.004)
        mesh.block("iron", (0.06, 0, 0.845), (0.05, 0.34, 0.012), STEEL * 0.8, 0.003)
        for side in (-1, 1):
            mesh.tube("wood", [(0.06, side * 0.17, 0.845), (-0.06, side * 0.2, 0.85)], 0.017, PALE_TIMBER, 6)
        mesh.block("fabric", (-0.52, 0, 0.565), (0.36, 0.26, 0.05), srgb("7C5A3E"), 0.02)


def yard_staves(mesh: Mesh) -> None:
    """Staves laid up crosswise to season, as tall as a man, and the finished casks waiting for the cart."""
    for course in range(17):
        z = 0.12 + course * 0.092
        size = 0.52 - 0.004 * course

        for side in (-1, 1):
            for lane in (0.0, 0.11, 0.22):
                middle = side * (size - lane - 0.05)
                start, end = (np.array([-size, middle, z]), np.array([size, middle, z])) if course % 2 else (np.array([middle, -size, z]), np.array([middle, size, z]))
                drift = np.array([mesh.random.uniform(-0.02, 0.02), mesh.random.uniform(-0.02, 0.02), 0.0])
                mesh.beam(start + drift, end + drift, 0.095, 0.03, mesh.tone(OAK if (course + side) % 4 else GREY_WOOD, 0.18), bevel=0.005)

    for x, y in ((-0.45, -0.45), (0.45, -0.45), (-0.45, 0.45), (0.45, 0.45)):
        mesh.block("stone", (x, y, 0.04), (0.2, 0.2, 0.1), mesh.tone(STONE[3], 0.08), 0.03)

    for x, y, radius, tall in ((-1.05, -0.3, 0.33, 0.9), (-1.1, 0.48, 0.33, 0.9), (-1.02, -1.0, 0.25, 0.62), (0.1, -1.05, 0.22, 0.55)):
        with put(mesh, (x, y, 0.0), mesh.random.uniform(0, 360)):
            kit.barrel(mesh, radius, tall, mesh.tone(OAK, 0.06))

    with put(mesh, (-1.08, 0.1, 0.9 + 0.27), 20, 90):
        kit.barrel(mesh, 0.25, 0.62, OAK)

    kit.scraps(mesh, (-0.8, -0.9), (0.9, -0.55), 20, [FRESH_WOOD, OAK], 0.05)


def yard_kiln(mesh: Mesh) -> None:
    """The potter's beehive of brick, sooted round its vent, coals in the stoke hole, billets stacked against its flank."""
    courses, reach, tall = 15, 1.18, 2.15

    for course in range(courses):
        share, after = course / courses, (course + 1) / courses
        low, high = (reach * math.cos(value * math.pi * 0.5) ** 0.55 if value < 0.92 else 0.3 for value in (share * 0.93, after * 0.93))
        count = max(9, round(math.tau * low / 0.3))
        z0, z1 = tall * share, tall * after

        for number in range(count):
            first, last = (math.tau * (number + grow + 0.5 * (course % 2)) / count for grow in (0.02, 0.98))
            middle = (first + last) * 0.5
            is_mouth = z1 < 0.78 and abs(math.remainder(middle + math.pi / 2, math.tau)) < 0.36 * (1.1 if z0 < 0.55 else 0.7)

            if is_mouth:
                continue

            corners = [np.array([math.cos(angle) * radius, math.sin(angle) * radius, z]) for angle, radius, z in ((first, low, z0 + 0.008), (last, low, z0 + 0.008), (last, high, z1 - 0.004), (first, high, z1 - 0.004))]
            way = unit((math.cos(middle), math.sin(middle), (low - high) / (z1 - z0)))
            soot = 1.0 - 0.72 * max(0.0, share - 0.62) / 0.38
            near = max(0.0, 1.0 - math.hypot(math.remainder(middle + math.pi / 2, math.tau) * 1.1, z0 - 0.85) / 0.6)
            mesh.stud("stone", corners, way, 0.035, 0.02, mesh.tone(mesh.random.choice(BRICK), 0.12) * soot * (1.0 - 0.6 * near))

    mesh.lathe("stone", (0, 0, 0), [(reach * 0.96, 0.0), (reach * 0.93, 0.6), (reach * 0.8, 1.2), (reach * 0.55, 1.75), (0.27, 2.1)], 20, srgb("6E5A4C"))
    mesh.lathe("stone", (0, 0, tall - 0.12), [(0.36, 0.0), (0.34, 0.42), (0.28, 0.44), (0.24, 0.4), (0.22, 0.05)], 12, SOOT * 1.5, False)
    mouth = -reach * 0.98

    for side in (-1, 1):
        mesh.block("stone", (side * 0.48, mouth - 0.04, 0.34), (0.2, 0.34, 0.68), mesh.tone(STONE[1], 0.06), 0.03)
    mesh.block("stone", (0, mouth - 0.04, 0.77), (1.24, 0.36, 0.2), mesh.tone(STONE[3], 0.06), 0.035)
    mesh.block("stone", (0, mouth - 0.02, 0.05), (0.8, 0.5, 0.1), SOOT * 2.0, 0.02)
    mesh.polygon("stone", [(-0.4, mouth + 0.16, 0.0), (0.4, mouth + 0.16, 0.0), (0.4, mouth + 0.16, 0.7), (-0.4, mouth + 0.16, 0.7)], SOOT * 0.5)

    for spot in (-0.18, 0.02, 0.2):
        fire(mesh, (spot, mouth + 0.0, 0.14), 0.15, 8)

    with put(mesh, (0.62, mouth - 0.42, 0.42), 24, -12):
        kit.board(mesh, (0, 0, 0.0), (0.7, 0.04, 0.72), IRON * 1.6, 0.01, width=0.24)
        mesh.tube("iron", [(-0.12, -0.03, 0.1), (-0.12, -0.09, 0.12), (0.12, -0.09, 0.12), (0.12, -0.03, 0.1)], 0.013, IRON, 5)

    with put(mesh, (-1.25, -0.52, 0.0), -58):
        kit.stack_logs(mesh, -0.55, 0.55, 0.0, lambda x: 0.72 - 0.25 * abs(x), 0.0, 0.5, 0.075)

    for x, y, kind, size in ((1.32, -0.1, "jar", 1.0), (1.36, 0.36, "vase", 1.1), (1.05, -0.86, "crock", 0.8)):
        with put(mesh, (x, y, 0.0)):
            kit.pot(mesh, kind, CLAY, size)

    kit.scraps(mesh, (-0.6, -1.9), (1.2, -1.35), 26, [CLAY, SOOT * 2, CLAY * 0.7], 0.05)


def yard_potter(mesh: Mesh) -> None:
    """The kick wheel with a jar half thrown, the clay under its wet cloth, a board of bowls drying on trestles."""
    with put(mesh, (-0.75, 0.1, 0.0)):
        for x, y in ((-0.42, -0.4), (0.42, -0.4), (-0.42, 0.42), (0.42, 0.42)):
            mesh.beam((x, y, 0.0), (x, y, 0.78), 0.075, 0.075, mesh.tone(OLD_WOOD, 0.1), (0, 1, 0))
        for y in (-0.4, 0.42):
            mesh.beam((-0.46, y, 0.72), (0.46, y, 0.72), 0.06, 0.09, mesh.tone(OLD_WOOD, 0.1))
        kit.board(mesh, (0, -0.33, 0.79), (0.98, 0.24, 0.035), OLD_WOOD)
        kit.board(mesh, (0, 0.42, 0.62), (0.86, 0.26, 0.045), OLD_WOOD)
        mesh.lathe("stone", (0, 0, 0.12), [(0.0, 0.0), (0.38, 0.0), (0.4, 0.03), (0.4, 0.08), (0.38, 0.11), (0.0, 0.11)], 22, srgb("9C968A"))
        mesh.tube("iron", [(0, 0, 0.0), (0, 0, 0.82)], 0.02, IRON, 6)
        mesh.lathe("wood", (0, 0, 0.82), [(0.0, 0.0), (0.17, 0.0), (0.17, 0.035), (0.0, 0.036)], 18, OLD_WOOD)
        wet = srgb("8F7F6E")
        mesh.lathe("ware", (0, 0, 0.855), [(0.075, 0.0), (0.12, 0.05), (0.125, 0.14), (0.095, 0.2), (0.105, 0.225), (0.092, 0.225), (0.08, 0.2), (0.105, 0.13), (0.09, 0.04)], 18, wet)
        with put(mesh, (0.36, -0.33, 0.808)):
            kit.pot(mesh, "bowl", CLAY, 0.8)
        with put(mesh, (-0.3, -0.34, 0.808)):
            soft.heap(mesh, 0.09, 0.08, [wet, wet * 1.1])

    for x in (0.55, 1.75):
        trestle(mesh, x, 0.05, 0.66, 0.6)
    kit.board(mesh, (1.15, 0.05, 0.735), (1.75, 0.5, 0.04), GREY_WOOD)

    for number in range(12):
        x, y = 0.42 + (number // 2) * 0.29, -0.07 + 0.26 * (number % 2)
        with put(mesh, (x + mesh.random.uniform(-0.02, 0.02), y, 0.755)):
            kit.pot(mesh, "bowl" if number < 7 else "jug", mesh.tone(srgb("A89C8A") if number < 9 else CLAY, 0.05), 0.78 if number < 7 else 0.7)

    kit.board(mesh, (1.15, 0.1, 0.2), (1.1, 0.4, 0.035), OLD_WOOD)

    with put(mesh, (-0.1, -0.72, 0.0)):
        kit.crate(mesh, (0.66, 0.5, 0.2), OLD_WOOD, 2)
        with put(mesh, (0, 0, 0.08)):
            soft.heap(mesh, 0.27, 0.26, [srgb("85766A"), srgb("8F7F70"), srgb("7C8C8A")])
    with put(mesh, (0.55, -0.72, 0.0), 30):
        kit.bucket(mesh, 0.15, 0.27, GREY_WOOD, srgb("9A8E80"))

    kit.scraps(mesh, (-1.3, -0.8), (0.6, 0.6), 22, [srgb("8F7F6E"), CLAY], 0.045)


def yard_vats(mesh: Mesh) -> None:
    """Three dye vats in a row, the middle one on its fire; paddles across them, a wet hank on the pole."""
    for number, (x, y) in enumerate(((-1.45, 0.12), (0.0, -0.05), (1.45, 0.16))):
        dye = DYES[number]
        base = 0.36 if number == 1 else 0.1

        if number == 1:
            for step in range(9):
                angle = math.tau * (step + 0.5) / 9

                if abs(math.remainder(angle + math.pi / 2, math.tau)) < 0.4:
                    continue

                with put(mesh, (x + math.cos(angle) * 0.56, y + math.sin(angle) * 0.56, 0.17), math.degrees(angle)):
                    mesh.block("stone", (0, 0, 0), (0.24, 0.36, 0.36), mesh.tone(mesh.random.choice(STONE), 0.08), 0.045)
            fire(mesh, (x, y - 0.42, 0.06), 0.24, 16)
            fire(mesh, (x, y - 0.05, 0.06), 0.3, 10)
        else:
            for spot in (-0.36, 0.36):
                mesh.beam((x + spot, y - 0.5, 0.05), (x + spot, y + 0.5, 0.05), 0.12, 0.1, mesh.tone(OLD_WOOD, 0.1))

        with put(mesh, (x, y, base), number * 40):
            kit.tub(mesh, 0.66, 0.78, OLD_WOOD, dye, 0.86)
            kit.staves(mesh, [(0.672, 0.6), (0.672, 0.782)], dye * 0.55 + OLD_WOOD * 0.4, 20)

            for _ in range(7):
                angle, reach = mesh.random.uniform(0, math.tau), mesh.random.uniform(0.1, 0.5)
                mesh.lathe("ware", (math.cos(angle) * reach, math.sin(angle) * reach, 0.672), [(0.06, 0.0), (0.05, 0.012), (0.0, 0.016)], 9, np.clip(dye * 1.5 + 0.06, 0, 1))

        way = np.array([math.cos(0.7 + number), math.sin(0.7 + number), 0.0])
        rim = np.array([x, y, base + 0.8])
        kit.pole(mesh, rim - way * 0.3 - UP * 0.2, rim + way * 1.0 + UP * 0.32, 0.022, PALE_TIMBER)

    for x in (-0.74, 0.72):
        mesh.beam((x, 0.75, 0.0), (x, 0.75, 1.72), 0.08, 0.08, mesh.tone(TIMBER, 0.1), (0, 1, 0))
        mesh.beam((x, 0.72, 1.7), (x, 0.4, 1.78), 0.05, 0.06, mesh.tone(TIMBER, 0.1))
    kit.pole(mesh, (-1.15, 0.72, 1.76), (1.12, 0.72, 1.76), 0.028, OLD_WOOD)

    for number, x in enumerate(np.linspace(-0.9, 0.92, 9)):
        dye, long = DYES[number % 5], mesh.random.uniform(0.5, 0.72)

        for strand in range(5):
            bow = 0.05 * math.sin(strand * 2.1 + number)
            across = x + (strand - 2) * 0.017
            loop = [(across, 0.72 - 0.035 * math.sin(math.pi * share) - 0.03, 1.79 - long * share) for share in (0, 0.5, 1)] + [(across + bow * 0.3, 0.72 + 0.05, 1.79 - long * share) for share in (0.98, 0.5, 0)]
            mesh.tube("fabric", loop, 0.013, mesh.tone(dye, 0.12), 4)

    with put(mesh, (0.75, -0.75, 0.0), 15):
        kit.bucket(mesh, 0.17, 0.3, OAK, DYES[1])
    with put(mesh, (-0.72, -0.62, 0.0)):
        kit.basket(mesh, 0.24, 0.2)
        with put(mesh, (0, 0, 0.1)):
            soft.heap(mesh, 0.2, 0.16, [srgb("F1E9D8"), srgb("E3D3AE")])


def yard_cloths(mesh: Mesh) -> None:
    """The drying frame, over three metres tall, long lengths of new cloth hanging from its rail to the knee."""
    top = 3.25

    for x in (-2.5, 0.0, 2.5):
        mesh.beam((x, 0, -0.1), (x, 0, top + 0.25), 0.12, 0.12, mesh.tone(TIMBER, 0.08), (0, 1, 0))
        for side in (-1, 1):
            mesh.beam((x, side * 0.75, 0.0), (x, side * 0.05, 1.5), 0.07, 0.08, mesh.tone(TIMBER, 0.1), (1, 0, 0))
        mesh.beam((x, -0.42, top), (x, 0.42, top), 0.08, 0.09, mesh.tone(TIMBER, 0.08))

    for y in (-0.36, 0.36):
        kit.pole(mesh, (-2.75, y, top + 0.07), (2.75, y, top + 0.07), 0.036, OLD_WOOD)

    tints = [DYES[0], DYES[0] * 1.6 + 0.08, DYES[2], DYES[1], DYES[1] * 1.3 + 0.1, DYES[3], DYES[4], srgb("F1E9D8")]
    lengths = [(-2.3, 0.86, -0.36), (-1.36, 1.05, -0.36), (0.18, 0.92, -0.36), (1.2, 1.1, -0.36), (-2.05, 1.15, 0.36), (-0.75, 0.62, 0.36), (0.3, 1.0, 0.36), (1.45, 0.95, 0.36)]

    for (x, wide, y), tint in zip(lengths, tints):
        long, phase = mesh.random.uniform(2.2, 2.65), mesh.random.uniform(0, 6)
        grid, tones = [], []

        for v in np.linspace(0, 1, 9):
            row, shade = [], []

            for u in np.linspace(0, 1, 13):
                fold = math.sin(u * 13 + phase + v * 1.3) * (0.03 + 0.05 * v) + 0.1 * v * v * math.sin(u * 3 + phase * 2)
                row.append((x + u * wide * (1 - 0.06 * v), y + fold - 0.04, top + 0.11 - long * v))
                shade.append(np.clip(tint * (0.86 + 0.26 * math.sin(u * 13 + phase + v * 1.3 + 0.9)) * (0.92 + 0.12 * v), 0, 1))

            grid.append(row)
            tones.append(shade)

        mesh.sheet("fabric", np.array(grid), np.array(tones))
        folded = [[(x + u * wide, y - 0.045 + 0.09 * back, top + 0.11 - 0.32 * back * share) for u in np.linspace(0, 1, 5)] for back, share in ((0, 0), (0.5, -0.05), (1, 0.4), (1, 1))]
        mesh.sheet("fabric", np.array(folded), tint * 0.9)


def yard_cart(mesh: Mesh) -> None:
    """The wheelwright's work of the day: a cart up on trestles, one wheel off and lying against it, tools on its bed."""
    with put(mesh, (0.0, 0.1, 0.72), 90, 0, 0, 1.5):
        kit.board(mesh, (0, 0.05, 0.12), (0.8, 1.25, 0.03), GREY_WOOD)

        for side in (-1, 1):
            kit.pole(mesh, (side * 0.36, 0.68, 0.075), (side * 0.3, -1.4, 0.03), 0.03, TIMBER)
            for high in (0.2, 0.36):
                mesh.beam((side * 0.41, -0.6, high), (side * 0.43, 0.7, high), 0.02, 0.075, mesh.tone(OLD_WOOD, 0.12), bevel=0.006)
            for y in (-0.52, -0.1, 0.3, 0.64):
                mesh.beam((side * 0.4, y, 0.08), (side * 0.445, y, 0.46), 0.035, 0.03, mesh.tone(TIMBER, 0.1), (0, 1, 0), bevel=0.006)

        kit.pole(mesh, (-0.62, 0, 0.03), (0.62, 0, 0.03), 0.032, OLD_WOOD)
        with put(mesh, (-0.54, 0.0, 0.03), 90):
            kit.wheel(mesh, 0.44, srgb("7F4A3A"), 10)

    for x in (-0.62, 0.72):
        trestle(mesh, x, 0.1, 0.72, 1.0)

    with put(mesh, (0.35, -1.25, 0.64), 6, -14):
        kit.wheel(mesh, 0.66, srgb("7F4A3A"), 10)
    with put(mesh, (1.55, -0.55, 0.0), 24):
        kit.crate(mesh, (0.6, 0.34, 0.24), OLD_WOOD, 2)
        for number in range(4):
            mesh.beam((-0.18 + 0.11 * number, 0.05, 0.1), (-0.2 + 0.13 * number, -0.05, 0.46), 0.028, 0.028, mesh.tone(PALE_TIMBER, 0.1), (1, 0, 0), bevel=0.006)
        mesh.block("iron", (0.05, -0.03, 0.42), (0.18, 0.06, 0.06), STEEL * 0.5, 0.01)
    with put(mesh, (-1.35, -0.75, 0.0)):
        kit.bucket(mesh, 0.13, 0.22, OLD_WOOD, SOOT)

    kit.scraps(mesh, (-0.9, -1.2), (1.4, 0.6), 34, [FRESH_WOOD, OAK], 0.05)


def yard_wheels(mesh: Mesh) -> None:
    """A wheel on its stand getting its spokes, new ones in a row on the rail, felloes sawn and stacked."""
    with put(mesh, (-0.55, -0.35, 0.0)):
        for number in range(3):
            angle = math.tau * number / 3 + 0.6
            mesh.beam((math.cos(angle) * 0.42, math.sin(angle) * 0.42, 0.0), (math.cos(angle) * 0.1, math.sin(angle) * 0.1, 0.6), 0.075, 0.075, mesh.tone(OLD_WOOD, 0.1), (0, 0.1, 1))
        with put(mesh, (0, 0, 0.72)):
            mesh.lathe("wood", (0, 0, 0), [(0.0, -0.14), (0.08, -0.14), (0.12, -0.04), (0.12, 0.04), (0.08, 0.14), (0.0, 0.14)], 12, OAK)
            for number in range(10):
                if number in (3, 4):
                    continue
                angle = math.tau * number / 10
                way = np.array([math.cos(angle), math.sin(angle), 0.0])
                mesh.beam(way * 0.1, way * 0.52, 0.055, 0.045, mesh.tone(FRESH_WOOD, 0.1), bevel=0.012)

    for x in (0.35, 1.75):
        mesh.beam((x, 0.72, 0.0), (x, 0.72, 0.95), 0.09, 0.09, mesh.tone(TIMBER, 0.1), (0, 1, 0))
    kit.pole(mesh, (0.2, 0.7, 0.9), (1.9, 0.7, 0.9), 0.04, OLD_WOOD)

    for number, (x, radius, color) in enumerate(((0.35, 0.56, OAK), (0.78, 0.56, FRESH_WOOD), (1.2, 0.52, srgb("7F4A3A")), (1.62, 0.56, OAK))):
        with put(mesh, (x, 0.42 + 0.02 * number, radius * 0.98), 58, 0), put(mesh, (0, 0, 0), 0, -9):
            kit.wheel(mesh, radius, color, 10)

    for course in range(4):
        for lane in range(3):
            bow = [(1.0 + lane * 0.3 + 0.1 * math.cos(turn), -0.62 + 0.36 * math.sin(turn) * 1.3, 0.05 + course * 0.085) for turn in np.linspace(-1.1, 1.1, 6)]
            for start, end in zip(bow, bow[1:]):
                mesh.beam(start, end, 0.1, 0.075, mesh.tone(FRESH_WOOD, 0.08), bevel=0.01)

    kit.scraps(mesh, (-1.3, -1.0), (0.8, 0.4), 40, [FRESH_WOOD, OAK], 0.05)


def yard_mason(mesh: Mesh) -> None:
    """The mason's banker with a capital half cut out of its block, a stone hanging in the sheerlegs, chips all round."""
    for x in (-0.95, -0.35):
        mesh.block("stone", (x, 0.0, 0.26), (0.36, 0.62, 0.52), mesh.tone(STONE[3], 0.06), 0.04)
    kit.board(mesh, (-0.65, 0, 0.56), (1.2, 0.8, 0.09), OLD_WOOD, 0.02)

    with put(mesh, (-0.65, 0.0, 0.605)):
        fresh = srgb("E2D6BC")
        mesh.lathe("stone", (0, 0, 0), [(0.2, 0.0), (0.2, 0.06), (0.175, 0.08), (0.19, 0.2), (0.25, 0.3), (0.29, 0.34)], 18, fresh)
        mesh.block("stone", (0, 0, 0.42), (0.62, 0.62, 0.16), fresh, 0.02)
        for number in range(8):
            angle = math.tau * number / 8 + 0.39
            way = np.array([math.cos(angle), math.sin(angle), 0.0])
            if number < 5:
                curl = [way * reach + UP * z for reach, z in ((0.2, 0.08), (0.235, 0.2), (0.3, 0.29), (0.335, 0.27), (0.325, 0.23))]
                mesh.tube("stone", curl, 0.035, fresh * 0.97, 6)
            else:
                mesh.block("stone", way * 0.24 + UP * 0.2, (0.16, 0.14, 0.26), fresh * 0.94, 0.012, [way, np.cross(UP, way), UP])

    mesh.lathe("wood", (-0.12, -0.24, 0.605), [(0.0, 0.0), (0.06, 0.0), (0.075, 0.1), (0.0, 0.11)], 10, OAK)
    mesh.tube("wood", [(-0.12, -0.24, 0.71), (-0.12, -0.24, 0.86)], 0.015, PALE_TIMBER, 6)
    for number in range(3):
        mesh.tube("iron", [(-0.2 - 0.06 * number, -0.33, 0.615), (-0.12 - 0.06 * number, -0.14, 0.615)], 0.01, STEEL * 0.6, 5)

    head = np.array([1.0, 0.35, 2.75])
    for foot in ((0.3, -0.35, 0.0), (1.75, -0.3, 0.0), (1.05, 1.15, 0.0)):
        kit.pole(mesh, foot, head + (head - foot) * 0.05, 0.05, OLD_WOOD)
    mesh.tube("fabric", [head + UP * 0.02 + (math.cos(turn) * 0.09, math.sin(turn) * 0.09, turn * 0.012) for turn in np.linspace(0, 19, 40)], 0.016, kit.ROPE, 4)
    for side in (-0.03, 0.03):
        mesh.tube("fabric", [head + (side, 0, -0.05), (head[0] + side, head[1], 1.45)], 0.011, kit.ROPE, 4)
    mesh.block("iron", (head[0], head[1], 1.4), (0.05, 0.05, 0.12), IRON, 0.01)
    mesh.block("stone", (head[0], head[1], 0.98), (0.7, 0.46, 0.42), mesh.tone(STONE[2], 0.04), 0.03, [unit((1, 0.35, 0)), unit((-0.35, 1, 0)), UP])
    for side in (-1, 1):
        mesh.tube("fabric", [(head[0], head[1], 1.36), (head[0] + side * 0.27, head[1] + side * 0.1, 1.2), (head[0] + side * 0.27, head[1] + side * 0.1, 0.76)], 0.014, kit.ROPE, 4)

    for x, y, z, size in ((-1.5, 0.5, 0.18, (0.62, 0.42, 0.36)), (-1.42, 0.46, 0.53, (0.5, 0.4, 0.3)), (0.15, 0.95, 0.2, (0.7, 0.45, 0.4)), (-0.55, 0.95, 0.16, (0.55, 0.4, 0.32))):
        turn = mesh.random.uniform(-0.2, 0.2)
        mesh.block("stone", (x, y, z), size, mesh.tone(mesh.random.choice(STONE[:3]), 0.06), 0.03, [(math.cos(turn), math.sin(turn), 0), (-math.sin(turn), math.cos(turn), 0), UP])

    kit.scraps(mesh, (-1.5, -0.95), (0.4, 0.6), 60, [srgb("E2D6BC"), STONE[0]], 0.055)


def yard_saw(mesh: Mesh) -> None:
    """A trunk on the sawyer's horses with the long saw left in the cut, the chopping block and its axe, split billets."""
    for x in (-0.8, 0.55):
        for side in (-1, 1):
            mesh.beam((x, side * 0.42, 0.0), (x, -side * 0.24, 0.98), 0.08, 0.08, mesh.tone(OLD_WOOD, 0.1), (1, 0, 0))
        mesh.beam((x - 0.02, -0.3, 0.32), (x - 0.02, 0.3, 0.32), 0.05, 0.07, mesh.tone(OLD_WOOD, 0.1))

    trunk = [(share, 0.02 * math.sin(share * 2), 0.86 + 0.015 * share) for share in np.linspace(-1.35, 1.2, 8)]
    mesh.tube("wood", trunk, 0.2, BARK * 1.05, 12)
    kit.disc(mesh, trunk[0], (-1, 0, 0), 0.2, FRESH_WOOD, 12)
    kit.disc(mesh, trunk[-1], (1, 0, 0), 0.2, FRESH_WOOD, 12)
    blade = [[(-0.1, y, 0.93 + 0.02 * math.cos(y * 2) + high) for y in np.linspace(-0.85, 0.85, 12)] for high in (0.0, 0.17)]
    mesh.sheet("iron", np.array(blade), STEEL * 0.6, both=True)
    for side in (-1, 1):
        mesh.tube("wood", [(-0.1, side * 0.86, 0.9), (-0.1, side * 0.87, 1.34)], 0.02, PALE_TIMBER, 6)

    with put(mesh, (1.55, -0.35, 0.0)):
        mesh.lathe("wood", (0, 0, 0), [(0.32, 0.0), (0.28, 0.12), (0.27, 0.5), (0.0, 0.5)], 12, BARK)
        kit.disc(mesh, (0, 0, 0.502), UP, 0.27, FRESH_WOOD * 0.9, 12)
        kit.split_log(mesh, (-0.42, 0.1, 0.075), 0.4, 0.085, 0.4)

    for _ in range(13):
        with put(mesh, (1.55 + mesh.random.uniform(-0.75, 0.6), 0.55 + mesh.random.uniform(-0.3, 0.4), 0.07 + mesh.random.choice((0.0, 0.0, 0.12))), mesh.random.uniform(0, 180)):
            kit.split_log(mesh, (0, 0, 0), 0.42, 0.078, mesh.random.uniform(0, 6))

    for spot in ((-0.12, 0.0), (-0.1, -0.3), (-0.05, 0.25)):
        kit.scraps(mesh, (spot[0] - 0.3, spot[1] - 0.25), (spot[0] + 0.3, spot[1] + 0.25), 26, [FRESH_WOOD, FRESH_WOOD * 0.85], 0.035)
    kit.scraps(mesh, (1.0, -0.8), (2.2, 0.2), 26, [FRESH_WOOD, BARK], 0.05)


CRAFT_PIECES = {
    "yard_cooper": yard_cooper,
    "yard_staves": yard_staves,
    "yard_kiln": yard_kiln,
    "yard_potter": yard_potter,
    "yard_vats": yard_vats,
    "yard_cloths": yard_cloths,
    "yard_cart": yard_cart,
    "yard_wheels": yard_wheels,
    "yard_mason": yard_mason,
    "yard_saw": yard_saw,
}
