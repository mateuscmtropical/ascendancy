"""What the yards of Glasshaven are lived in with: the laundry's copper and lines, kitchen beds, hives, the hen house, the
tavern's vine, the well, a lean-to. The yards with a trade are in haven_crafts.py.

The origin is on the ground in the middle of the piece, its front toward -y, z up; yard_shed stands against a wall, like
the pieces of haven_alleys.py."""

import math

import numpy as np

import haven_house as h
import haven_prop_kit as kit
import haven_soft_kit as soft
from haven_alleys import WATER, handcart, lean_roof
from haven_crafts import SOOT, fire, trestle
from haven_house import FLOWERS, GREENS, IRON, PALE_TIMBER, STONE, TIMBER, UP
from haven_mesh import Mesh, srgb, unit
from haven_prop_kit import BARK, CLAY, FRESH_WOOD, GREY_WOOD, OAK, OLD_WOOD, SOIL, STRAW, put

COPPER = srgb("B9714A")
GRAPE = srgb("5C3A63")


def _ring_wall(mesh: Mesh, reach: float, low: float, courses: int, tall: float, thick: float, gap=None) -> None:
    """Round wall of rough stones; gap: (angle, half width) left open."""
    for course in range(courses):
        count = max(8, round(math.tau * reach / 0.36))

        for number in range(count):
            angle = math.tau * (number + 0.5 * (course % 2)) / count + mesh.random.uniform(-0.03, 0.03)

            if gap is not None and abs(math.remainder(angle - gap[0], math.tau)) < gap[1]:
                continue

            way = np.array([math.cos(angle), math.sin(angle), 0.0])
            size = (thick, math.tau * reach / count * mesh.random.uniform(0.9, 0.99), tall / courses * mesh.random.uniform(0.9, 1.0))
            mesh.block("stone", way * reach + UP * (low + tall * (course + 0.5) / courses), size, mesh.tone(mesh.random.choice(STONE), 0.1), 0.045, [way, np.cross(UP, way), UP])


def yard_copper(mesh: Mesh) -> None:
    """The wash copper on its round hearth, sheets on the boil, the stick across; a stool, a pail, wood for the fire."""
    _ring_wall(mesh, 0.5, 0.0, 3, 0.66, 0.24, (-math.pi / 2, 0.42))
    fire(mesh, (0, -0.4, 0.05), 0.2, 14)
    fire(mesh, (0, -0.08, 0.05), 0.24, 8)
    mesh.block("stone", (0, -0.5, 0.6), (0.62, 0.26, 0.14), mesh.tone(STONE[2], 0.05), 0.03)
    bowl = [(0.0, 0.3), (0.3, 0.36), (0.47, 0.62), (0.52, 0.86), (0.57, 0.88), (0.57, 0.9), (0.51, 0.9), (0.47, 0.74)]
    mesh.lathe("iron", (0, 0, 0), bowl, 24, COPPER)
    kit.disc_of(mesh, "ware", (0, 0, 0.8), 0.49, srgb("DCE6E4"), 20)

    with put(mesh, (0.08, 0.05, 0.76)):
        soft.heap(mesh, 0.3, 0.1, [srgb("F4EEDF"), srgb("E8E4DA")])
    kit.pole(mesh, (-0.2, -0.1, 0.7), (0.72, 0.42, 1.42), 0.02, PALE_TIMBER)

    with put(mesh, (-0.98, -0.12, 0.0), 40):
        kit.stool(mesh)
    with put(mesh, (0.95, -0.35, 0.0), 10):
        kit.bucket(mesh, 0.17, 0.3, OAK, WATER)
    with put(mesh, (-0.72, 0.72, 0.0), 40):
        kit.stack_logs(mesh, -0.45, 0.45, 0.0, lambda x: 0.4 - 0.2 * abs(x), 0.0, 0.42, 0.065)
    with put(mesh, (0.8, 0.55, 0.0), -20):
        kit.basket(mesh, 0.25, 0.25, wide=1.35)
        with put(mesh, (0, 0, 0.13)):
            soft.heap(mesh, 0.27, 0.22, [kit.WASHING[tint] for tint in (0, 7, 3, 0)])


def yard_lines(mesh: Mesh) -> None:
    """Three lines between two crossed posts, the middle one held up by a prop: sheets one can walk through."""
    for x in (-3.0, 3.0):
        mesh.beam((x, 0, -0.2), (x, 0, 2.15), 0.11, 0.11, mesh.tone(TIMBER, 0.08), (0, 1, 0))
        mesh.beam((x, -1.05, 2.1), (x, 1.05, 2.1), 0.09, 0.09, mesh.tone(TIMBER, 0.08))
        for side in (-1, 1):
            mesh.beam((x, 0, 1.55), (x, side * 0.6, 2.08), 0.06, 0.06, mesh.tone(TIMBER, 0.08), (1, 0, 0), bevel=0.012)

    for y, kinds in ((-0.95, "hthackhtc"), (0.0, "sshsc"), (0.95, "cahkthhak")):
        soft.washing(mesh, (-2.97, y, 2.14), (2.97, y, 2.14), 0.16, kinds)

    kit.pole(mesh, (0.12, 0.35, 0.0), (0.0, 0.0, 2.06), 0.022, PALE_TIMBER)
    with put(mesh, (2.2, -1.5, 0.0), 14):
        kit.basket(mesh, 0.26, 0.26, wide=1.35)
        with put(mesh, (0, 0, 0.13)):
            soft.heap(mesh, 0.28, 0.2, [kit.WASHING[tint] for tint in (1, 0, 5)])


def _bed(mesh: Mesh, left: float, right: float, front: float, back: float, high: float = 0.2) -> None:
    """Raised soil inside woven hazel."""
    soft_soil = []

    for v in np.linspace(0, 1, 7):
        soft_soil.append([(left + (right - left) * u, front + (back - front) * v, high * (0.72 + 0.2 * abs(math.sin(v * math.pi * 3)) + 0.05 * math.sin(u * 17 + v * 9))) for u in np.linspace(0, 1, 13)])

    tones = [[np.clip(SOIL * (0.8 + 0.3 * abs(math.sin(v * math.pi * 3)) + mesh.random.uniform(-0.08, 0.08)), 0, 1) for _u in range(13)] for v in np.linspace(0, 1, 7)]
    mesh.sheet("stone", np.array(soft_soil), np.array(tones))
    corners = [(left, front, 0), (right, front, 0), (right, back, 0), (left, back, 0), (left, front, 0)]
    kit.wattle(mesh, corners, high + 0.06, 0.34)


def yard_beds(mesh: Mesh) -> None:
    """Two woven beds with a path between: cabbages in rows, leeks and onions; a hoe left standing."""
    _bed(mesh, -2.2, -0.35, -1.2, 1.2)
    _bed(mesh, 0.35, 2.2, -1.2, 1.2)

    for x in (-1.9, -1.28, -0.66):
        for y in (-0.85, -0.28, 0.28, 0.85):
            soft.cabbage(mesh, (x + mesh.random.uniform(-0.04, 0.04), y, 0.18), mesh.random.uniform(0.17, 0.23), srgb("8E6B94") if x < -1.5 else None)

    for row, x in enumerate((0.6, 1.0, 1.4)):
        for y in np.linspace(-0.98, 0.98, 9):
            tall = 0.42 if row < 2 else 0.26
            soft.blades(mesh, (x, y, 0.17), 7, tall * mesh.random.uniform(0.85, 1.1), 0.035 if row < 2 else 0.016, [srgb("8FB98A"), srgb("6E9E74")] if row < 2 else [srgb("9DBE7E")], 0.4)

    for y in np.linspace(-0.95, 0.95, 6):
        mesh.leaves((1.9, y, 0.27), (0.17, 0.17, 0.12), 26, [srgb("6FA84F"), srgb("7FB05A")], 0.1)
        mesh.lathe("ware", (1.9, y, 0.155), [(0.0, 0.0), (0.035, 0.02), (0.04, 0.045), (0.0, 0.06)], 8, srgb("C5392F"))

    with put(mesh, (0.0, 0.7, 0.0), 0, -4, 7):
        kit.handled(mesh, "hoe", 1.42)
    with put(mesh, (0.02, -0.85, 0.0)):
        kit.basket(mesh, 0.17, 0.15)
        soft.cabbage(mesh, (0.0, 0.0, 0.08), 0.13)
    soft.flowers(mesh, (-2.4, 1.32, 0.16), (0.2, 0.16, 0.18), [FLOWERS[1], FLOWERS[4]], 50)


def yard_beans(mesh: Mesh) -> None:
    """Three wigwams of beans over a sprawl of pumpkins, marigolds along the edge."""
    _bed(mesh, -2.1, 2.1, -1.15, 1.15, 0.17)

    for x in (-1.4, 0.0, 1.4):
        head = np.array([x + 0.03, 0.42, 2.12])

        for number in range(6):
            angle = math.tau * number / 6 + 0.3
            foot = np.array([x + math.cos(angle) * 0.46, 0.42 + math.sin(angle) * 0.46, 0.1])
            top = head + (head - foot) * 0.1
            kit.pole(mesh, foot, top, 0.014, OLD_WOOD, 5)
            climb = [foot + (top - foot) * share + (0.03 * math.sin(share * 19), 0.03 * math.cos(share * 19), 0) for share in np.linspace(0, mesh.random.uniform(0.72, 0.95), 7)]
            soft.climber(mesh, climb, 13, GREENS, 0.15)
            soft.climber(mesh, climb[1:], 3, [FLOWERS[0], FLOWERS[2]], 0.07)

        mesh.tube("fabric", [head + (math.cos(turn) * 0.05, math.sin(turn) * 0.05, turn * 0.006) for turn in np.linspace(0, 12, 20)], 0.01, kit.ROPE, 4)

    vines = ((-1.8, -0.5), (-0.7, -0.85), (0.5, -0.55), (1.6, -0.8))

    for number, (x, y) in enumerate(vines):
        soft.pumpkin(mesh, (x, y, 0.13), mesh.random.uniform(0.15, 0.23), mesh.random.choice([srgb("E08A2E"), srgb("D9762A"), srgb("C9B25A")]))
        mesh.tube("wood", [(x + share, y + 0.12 * math.sin(share * 5 + number), 0.16) for share in np.linspace(0, 0.85, 7)], 0.012, srgb("7C8A4A"), 4)

        for share in np.linspace(0.1, 0.85, 4):
            _broad_leaf(mesh, (x + share, y + 0.12 * math.sin(share * 5 + number), 0.18), mesh.random.uniform(0.13, 0.19))

    for x in np.linspace(-1.9, 1.9, 9):
        soft.flowers(mesh, (x, -1.02, 0.24), (0.13, 0.1, 0.1), [FLOWERS[1], FLOWERS[4]], 22)


def _broad_leaf(mesh: Mesh, at, size: float) -> None:
    angle = mesh.random.uniform(0, math.tau)
    way = np.array([math.cos(angle), math.sin(angle), 0.0])
    side = np.array([-way[1], way[0], 0.0])
    tint = mesh.tone(mesh.random.choice(GREENS), 0.12)
    grid = [[np.asarray(at) + way * size * 2 * (v - 0.5) + side * size * u * math.sin(math.pi * (0.1 + 0.8 * v)) + UP * (0.09 + 0.05 * abs(u) - 0.06 * v) for u in (-1, -0.4, 0.4, 1)] for v in np.linspace(0, 1, 5)]
    mesh.sheet("leaf", np.array(grid), np.array([[np.clip(tint * (1.1 - 0.2 * abs(u)), 0, 1) for u in (-1, -0.4, 0.4, 1)] for _v in range(5)]))


def yard_skeps(mesh: Mesh) -> None:
    """Straw hives on a bench under a little roof, lavender at their foot."""
    for x in (-1.1, 1.1):
        mesh.beam((x, 0.3, 0.0), (x, 0.3, 1.68), 0.075, 0.075, mesh.tone(TIMBER, 0.1), (0, 1, 0))
        mesh.beam((x, -0.3, 0.0), (x, -0.3, 1.4), 0.075, 0.075, mesh.tone(TIMBER, 0.1), (0, 1, 0))
    kit.board(mesh, (0, 0, 0.56), (2.3, 0.62, 0.05), OLD_WOOD)

    with put(mesh, (0, 0.42, 0.0)):
        lean_roof(mesh, -1.18, 1.18, 0.0, -0.95, 1.78, 1.4)

    for x in (-0.72, 0.0, 0.72):
        size, tint = mesh.random.uniform(0.92, 1.04), mesh.random.choice(STRAW)

        for ring in range(12):
            share = ring / 12
            reach = 0.27 * size * math.sqrt(max(0.02, 1.0 - share**2.3))
            coil = [(x + math.cos(angle) * reach, math.sin(angle) * reach, 0.6 + 0.5 * size * share) for angle in np.linspace(0, math.tau, 19)]
            mesh.tube("ware", coil, 0.026 * size, mesh.tone(tint, 0.09), 5)

        mesh.lathe("ware", (x, 0, 0.6 + 0.5 * size), [(0.05, -0.03), (0.03, 0.03), (0.0, 0.05)], 8, tint)
        mesh.block("ware", (x, -0.265 * size, 0.63), (0.1, 0.05, 0.05), SOOT, 0.01)

    for x in np.linspace(-1.05, 1.05, 6):
        soft.blades(mesh, (x, -0.55, 0.0), 13, 0.4, 0.014, [srgb("8E7FB5"), srgb("9C8CC4"), srgb("7FA07A")], 0.35)


def yard_coop(mesh: Mesh) -> None:
    """The hen house on its legs, a ladder of slats to the door, nest boxes on its side; trough and straw below."""
    paint = srgb("8FA58A")

    for x in (-0.75, 0.75):
        for y in (-0.42, 0.52):
            mesh.beam((x, y, 0.0), (x, y, 1.42), 0.085, 0.085, mesh.tone(TIMBER, 0.08), (0, 1, 0))

    for number in range(8):
        z = 0.56 + number * 0.105
        for y in (-0.44, 0.54):
            if y < 0 and z < 1.12:
                for left, right in ((-0.78, -0.48), (-0.12, 0.78)):
                    mesh.block("wood", ((left + right) / 2, y, z), (right - left, 0.03, 0.1), mesh.tone(paint, 0.12), 0.008)
            else:
                mesh.block("wood", (0, y, z), (1.56, 0.03, 0.1), mesh.tone(paint, 0.12), 0.008)
        for x in (-0.78, 0.78):
            mesh.block("wood", (x, 0.05, z), (0.98, 0.03, 0.1), mesh.tone(paint, 0.12), 0.008, [(0, 1, 0), (-1, 0, 0), UP])

    kit.board(mesh, (0, 0.05, 0.5), (1.6, 1.0, 0.04), OLD_WOOD)
    mesh.block("ware", (-0.3, -0.4, 0.82), (0.34, 0.02, 0.56), SOOT * 1.2, 0.004)

    for side in (-1, 1):
        middle, low = np.array([0.0, 0.05, 1.86]), np.array([0.0, 0.05 + side * 0.78, 1.32])
        slope = unit(low - middle)
        for course in range(4):
            x = -0.98 - 0.06 * (course % 2)
            while x < 0.96:
                wide = mesh.random.uniform(0.12, 0.2)
                away = np.linalg.norm(low - middle) * (course + 0.6) / 4
                lift = np.array([0, -slope[2] * side, slope[1] * side]) * (0.02 + 0.012 * (course % 2))
                mesh.block("wood", middle + slope * away + (x + wide / 2, 0, 0) + lift, (0.36, wide - 0.008, 0.018), mesh.tone(GREY_WOOD, 0.2), 0.004, [slope, (1, 0, 0), np.cross(slope, (1, 0, 0))])
                x += wide
        for x in (-0.79, 0.79):
            mesh.polygon("wood", [(x, 0.05, 1.8), (x, 0.05 + side * 0.5, 1.4), (x, 0.05, 1.4)][:: 1 if side * x < 0 else -1], paint * 0.9, [(0.1, 0.8), (0.4, 0.9), (0.4, 0.8)])

    mesh.beam((-0.98, 0.05, 1.88), (0.98, 0.05, 1.88), 0.12, 0.05, OLD_WOOD)
    mesh.beam((-0.3, -0.44, 0.54), (-0.3, -1.32, 0.02), 0.3, 0.03, mesh.tone(OLD_WOOD, 0.05))
    for share in np.linspace(0.1, 0.92, 7):
        spot = np.array([-0.3, -0.44 - 0.88 * share, 0.565 - 0.52 * share])
        mesh.block("wood", spot, (0.3, 0.03, 0.025), PALE_TIMBER, 0.005)

    with put(mesh, (0.95, 0.05, 0.62)):
        mesh.block("wood", (0.04, 0, 0.12), (0.8, 0.36, 0.26), mesh.tone(paint * 0.85, 0.05), 0.012, [(0, 1, 0), (-1, 0, 0), UP])
        mesh.block("wood", (0.05, 0, 0.28), (0.88, 0.44, 0.03), mesh.tone(GREY_WOOD, 0.1), 0.008, [(0, 1, 0), unit((-1, 0, 0.3)), unit((0.3, 0, 1))])

    with put(mesh, (0.55, -1.05, 0.0), 12):
        kit.board(mesh, (0, 0, 0.1), (0.95, 0.2, 0.03), OLD_WOOD)
        for side in (-1, 1):
            mesh.beam((-0.48, side * 0.1, 0.16), (0.48, side * 0.13, 0.16), 0.02, 0.14, mesh.tone(OLD_WOOD, 0.1), bevel=0.005)
            mesh.block("wood", (side * 0.48, 0, 0.12), (0.26, 0.022, 0.24), OLD_WOOD, 0.006, [(0, 1, 0), (-1, 0, 0), UP])
        mesh.block("ware", (0, 0, 0.17), (0.9, 0.18, 0.04), srgb("D9B45C"), 0.01)

    kit.scraps(mesh, (-1.2, -1.6), (1.3, 0.2), 90, STRAW, 0.07)


def yard_pergola(mesh: Mesh) -> None:
    """The tavern's arbour: vine and grapes over a long table laid for the evening, a lantern hung from the middle beam."""
    for x in (-2.1, 0.0, 2.1):
        for y in (-1.35, 1.35):
            mesh.beam((x, y, -0.1), (x, y, 2.45), 0.13, 0.13, mesh.tone(TIMBER, 0.08), (0, 1, 0))
            mesh.beam((x, y, 1.95), (x, y * 0.6, 2.42), 0.07, 0.08, mesh.tone(TIMBER, 0.08), (1, 0, 0), bevel=0.015)
        mesh.beam((x, -1.7, 2.5), (x, 1.7, 2.5), 0.11, 0.14, mesh.tone(TIMBER, 0.08))

    for y in np.linspace(-1.5, 1.5, 7):
        kit.pole(mesh, (-2.45, y, 2.61), (2.45, y, 2.61), 0.035, OLD_WOOD, 6)

    for x, y in ((-2.1, 1.35), (2.1, -1.35), (0.0, 1.35)):
        stem = [(x + 0.1 * math.cos(z * 4), y + 0.1 * math.sin(z * 4), z) for z in np.linspace(0, 2.6, 9)]
        mesh.tube("wood", stem, 0.035, BARK, 6)
        soft.climber(mesh, stem[4:], 9, GREENS, 0.17)

    for _ in range(30):
        x, y = mesh.random.uniform(-2.3, 2.3), mesh.random.uniform(-1.5, 1.5)
        mesh.leaves((x, y, 2.7), (0.42, 0.36, 0.1), 15, [*GREENS, srgb("A8B04A")], 0.21, 0.0)

    for _ in range(13):
        x, y, long = mesh.random.uniform(-2.0, 2.0), mesh.random.choice(np.linspace(-1.5, 1.5, 7)), mesh.random.uniform(0.16, 0.26)
        tint = mesh.tone(GRAPE if mesh.random.random() < 0.7 else srgb("A9B65A"), 0.1)

        for step in range(4):
            wide = 0.055 * (1.0 - step / 4.6)
            mesh.lathe("ware", (x, y, 2.52 - long * step / 3), [(0.0, -wide * 0.8), (wide, -wide * 0.1), (0.0, wide * 0.8)], 6, tint * mesh.random.uniform(0.85, 1.15))

    h.lantern(mesh, (0, 0, 2.38))
    mesh.tube("iron", [(0, 0, 2.38), (0, 0, 2.48)], 0.008, IRON, 5)

    for x in (-1.15, 1.15):
        trestle(mesh, x, 0.0, 0.68, 0.66)
        for side in (-1, 1):
            mesh.block("wood", (x, side * 0.8, 0.2), (0.4, 0.3, 0.06), mesh.tone(OLD_WOOD, 0.1), 0.012, [UP, (0, 1, 0), (-1, 0, 0)])
    kit.board(mesh, (0, 0, 0.76), (3.2, 0.82, 0.055), OAK, 0.014, width=0.2)
    for side in (-1, 1):
        kit.board(mesh, (0, side * 0.8, 0.43), (3.0, 0.32, 0.05), OLD_WOOD)

    _laid(mesh)

    with put(mesh, (-1.9, -1.0, 0.0), 30):
        kit.barrel(mesh, 0.33, 0.9, OAK)
        with put(mesh, (0, 0, 0.9)):
            kit.pot(mesh, "jug", CLAY, 0.8, srgb("5B7DA5"))


def _laid(mesh: Mesh) -> None:
    """Mugs, a jug, bread on its board, a bowl of apples."""
    for x, y in ((-1.3, -0.25), (-0.6, 0.27), (0.35, -0.27), (1.2, 0.22), (0.9, -0.24), (-0.2, 0.28)):
        with put(mesh, (x, y, 0.788), mesh.random.uniform(0, 360)):
            kit.staves(mesh, [(0.045, 0.0), (0.042, 0.13)], OAK, 9, True, 0.12)
            kit.disc_of(mesh, "ware", (0, 0, 0.115), 0.036, srgb("E9D3A0"), 9)
            for z in (0.03, 0.1):
                kit.hoop(mesh, z, 0.045, 0.014, 0, 10)
            mesh.tube("wood", [(0.045, 0, 0.11), (0.085, 0, 0.1), (0.085, 0, 0.04), (0.045, 0, 0.03)], 0.008, OLD_WOOD, 5)

    with put(mesh, (-0.95, 0.02, 0.788)):
        kit.pot(mesh, "jug", CLAY, 0.85, srgb("4F8E8A"))
    kit.board(mesh, (0.05, 0.0, 0.8), (0.46, 0.26, 0.022), FRESH_WOOD)
    crust = srgb("B8763A")
    mesh.lathe("ware", (0.0, 0.0, 0.81), [(0.0, 0.0), (0.12, 0.0), (0.135, 0.035), (0.1, 0.085), (0.0, 0.105)], 14, crust)
    mesh.block("ware", (0.19, 0.03, 0.835), (0.05, 0.13, 0.06), crust * 1.25, 0.018)
    with put(mesh, (0.75, 0.03, 0.788)):
        kit.pot(mesh, "bowl", CLAY, 1.1)
        for number in range(6):
            angle = math.tau * number / 5
            reach = 0.075 if number < 5 else 0.0
            mesh.lathe("ware", (math.cos(angle) * reach, math.sin(angle) * reach, 0.09 + 0.05 * (number == 5)), [(0.0, 0.0), (0.035, 0.012), (0.045, 0.045), (0.02, 0.075), (0.0, 0.068)], 9, mesh.tone(srgb("C5392F") if number % 2 else srgb("A9B65A"), 0.08))


def yard_well(mesh: Mesh) -> None:
    """Rough stone round, a windlass under four courses of shingle, the pail on its kerb, ferns where it drips."""
    _ring_wall(mesh, 0.78, 0.0, 4, 0.84, 0.3)

    for step in range(11):
        first, last = math.tau * step / 11, math.tau * (step + 0.96) / 11
        middle = (first + last) / 2
        way = np.array([math.cos(middle), math.sin(middle), 0.0])
        mesh.block("stone", way * 0.79 + UP * 0.88, (0.42, 0.48, 0.11), mesh.tone(STONE[2], 0.07), 0.035, [way, np.cross(UP, way), UP])
    kit.disc_of(mesh, "ware", (0, 0, 0.35), 0.66, WATER * 0.35, 18)

    for side in (-1, 1):
        mesh.beam((side * 0.86, 0, 0.6), (side * 0.86, 0, 2.3), 0.13, 0.13, mesh.tone(TIMBER, 0.08), (0, 1, 0))
        mesh.beam((side * 0.86, -0.72, 2.12), (side * 0.86, 0.72, 2.12), 0.09, 0.1, mesh.tone(TIMBER, 0.08))
        for lean in (-1, 1):
            mesh.beam((side * 0.86, lean * 0.74, 2.12), (side * 0.86, 0, 2.72), 0.08, 0.08, mesh.tone(TIMBER, 0.08), (1, 0, 0))
        with put(mesh, (0, 0, 0), 0 if side < 0 else 180, 0):
            lean_roof(mesh, -1.02, 1.02, 0.0, -0.95, 2.8, 2.08)

    mesh.beam((-1.05, 0, 2.86), (1.05, 0, 2.86), 0.13, 0.05, OLD_WOOD)
    kit.pole(mesh, (-0.98, 0, 1.55), (0.98, 0, 1.55), 0.075, OLD_WOOD, 9)
    mesh.tube("iron", [(0.98, 0, 1.55), (1.14, 0, 1.55), (1.14, 0.02, 1.25), (1.32, 0.02, 1.25)], 0.017, IRON, 6)
    mesh.tube("fabric", [(0.3 - 0.04 * turn / 6.28, math.cos(turn) * 0.09, 1.55 + math.sin(turn) * 0.09) for turn in np.linspace(0, 6.28 * 9, 80)], 0.016, kit.ROPE, 4)
    mesh.tube("fabric", [(0.05, -0.09, 1.55), (0.1, -0.3, 1.3), (0.2, -0.62, 1.32)], 0.012, kit.ROPE, 4)
    with put(mesh, (0.2, -0.76, 0.935), 20):
        kit.bucket(mesh, 0.15, 0.27, OAK, WATER)

    for x, y in ((-0.95, -0.42), (0.98, 0.42), (-0.5, 0.95), (0.55, -1.0)):
        soft.blades(mesh, (x, y, 0.0), 13, 0.32, 0.035, [srgb("6FA84F"), srgb("588F46")], 0.7)


def yard_shed(mesh: Mesh) -> None:
    """Lean-to on the back of a house, open to the yard: a workbench with its vice, shelves, a grindstone's wear in the floor."""
    for x in (-1.9, 0.0, 1.9):
        mesh.beam((x, -2.2, -0.05), (x, -2.2, 2.08), 0.13, 0.13, mesh.tone(TIMBER, 0.08), (0, 1, 0))
        mesh.beam((x, 0.0, 2.72), (x, -2.4, 2.1), 0.09, 0.12, mesh.tone(TIMBER, 0.08))
        for side in (-1, 1):
            if abs(x + side * 0.5) < 1.9:
                mesh.beam((x, -2.2, 1.6), (x + side * 0.5, -2.2, 2.06), 0.06, 0.07, mesh.tone(TIMBER, 0.08), (0, 1, 0), bevel=0.015)
    mesh.beam((-2.05, -2.2, 2.12), (2.05, -2.2, 2.12), 0.13, 0.12, mesh.tone(TIMBER, 0.08))
    lean_roof(mesh, -2.1, 2.1, 0.0, -1.35, 2.86, 2.5)
    with put(mesh, (0, -1.25, 0)):
        lean_roof(mesh, -2.1, 2.1, 0.0, -1.4, 2.5, 2.12)

    for x in (-1.45, 0.35):
        for y in (-0.16, -0.66):
            mesh.beam((x, y, 0.0), (x, y, 0.8), 0.09, 0.09, mesh.tone(OLD_WOOD, 0.1), (0, 1, 0))
    kit.board(mesh, (-0.55, -0.41, 0.85), (2.2, 0.66, 0.08), OAK, 0.016, width=0.22)
    kit.board(mesh, (-0.55, -0.41, 0.24), (1.85, 0.5, 0.035), OLD_WOOD)
    mesh.block("wood", (-1.3, -0.78, 0.68), (0.4, 0.07, 0.3), mesh.tone(OLD_WOOD, 0.1), 0.012)
    mesh.tube("wood", [(-1.3, -0.82, 0.7), (-1.3, -0.98, 0.7)], 0.022, PALE_TIMBER, 7)
    mesh.block("wood", (-0.6, -0.5, 0.94), (0.26, 0.07, 0.07), OAK, 0.012)
    mesh.block("iron", (-0.58, -0.5, 0.985), (0.03, 0.05, 0.04), kit.STEEL * 0.7, 0.004)
    mesh.beam((-0.2, -0.32, 0.905), (0.45, -0.45, 0.905), 0.13, 0.03, FRESH_WOOD, bevel=0.005)

    for level in (1.35, 1.75):
        kit.board(mesh, (-0.6, -0.13, level), (1.9, 0.24, 0.03), OLD_WOOD)
        x = -1.45
        while x < 0.25:
            with put(mesh, (x, -0.13, level + 0.015), mesh.random.uniform(0, 360)):
                kit.pot(mesh, mesh.random.choice(("jar", "crock", "jug")), mesh.tone(CLAY, 0.15), mesh.random.uniform(0.42, 0.6), mesh.random.choice([None, srgb("4F8E8A"), srgb("D8A94A")]))
            x += mesh.random.uniform(0.2, 0.34)

    for number, x in enumerate((0.62, 0.78, 0.95, 1.12)):
        mesh.tube("iron", [(x, 0, 1.75), (x, -0.05, 1.75)], 0.008, IRON, 4)
        mesh.tube("wood", [(x, -0.04, 1.72), (x, -0.04, 1.42)], 0.015, PALE_TIMBER, 6)
        mesh.block("iron", (x, -0.045, 1.38), (0.07 + 0.03 * (number % 2), 0.03, 0.09), kit.STEEL * 0.5, 0.006)

    with put(mesh, (1.35, -0.4, 0.0), 14):
        kit.barrel(mesh, 0.27, 0.72, OLD_WOOD, SOOT)
        for number in range(6):
            angle = number * 1.1
            mesh.beam((math.cos(angle) * 0.08, math.sin(angle) * 0.08, 0.2), (math.cos(angle) * 0.2, math.sin(angle) * 0.2, mesh.random.uniform(1.05, 1.35)), 0.04, 0.025, mesh.tone(OAK, 0.15), (1, 0, 0), bevel=0.005)

    h.lantern(mesh, (0.95, -1.9, 2.02))
    kit.scraps(mesh, (-1.6, -1.6), (0.7, -0.8), 60, [FRESH_WOOD, OAK], 0.05)


def yard_fence(mesh: Mesh) -> None:
    """Three metres of woven hazel to keep hens out of the beds."""
    kit.wattle(mesh, [(-1.5, 0.0, 0.0), (1.5, 0.0, 0.0)], 0.78, 0.36)

    for x in (-1.1, 0.4, 1.2):
        soft.blades(mesh, (x, -0.1, 0.0), 9, 0.28, 0.02, GREENS, 0.6)


def yard_handcart(mesh: Mesh) -> None:
    """A handcart standing on its shafts, loaded with what the yard sends out."""
    with put(mesh, (0, 0.1, 0.4), 0, 9):
        handcart(mesh)
        with put(mesh, (-0.18, 0.4, 0.14), 20):
            soft.sack(mesh, 0.2, 0.5)
        with put(mesh, (0.2, 0.36, 0.14), -10):
            kit.barrel(mesh, 0.17, 0.42, OAK)
        with put(mesh, (0.02, -0.2, 0.14), 4):
            kit.crate(mesh, (0.6, 0.4, 0.24), GREY_WOOD, 2)
            for x in (-0.17, 0.02, 0.2):
                soft.cabbage(mesh, (x, 0.0, 0.12), 0.12)


HOME_PIECES = {
    "yard_copper": yard_copper,
    "yard_lines": yard_lines,
    "yard_beds": yard_beds,
    "yard_beans": yard_beans,
    "yard_skeps": yard_skeps,
    "yard_coop": yard_coop,
    "yard_pergola": yard_pergola,
    "yard_well": yard_well,
    "yard_shed": yard_shed,
    "yard_fence": yard_fence,
    "yard_handcart": yard_handcart,
}
