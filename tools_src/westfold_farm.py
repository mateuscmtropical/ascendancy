"""The farmstead under the link of Westfold: thatched cottage and barn, ricks, granary on stone feet, fence, crow post.
Numbers are Claude's, the owner chose none."""

import math

import numpy as np

import haven_homes as homes
import haven_house as h
from haven_buildings import bays, fill_holes, four_walls, half_timber
from haven_house import GREENS, PALE_TIMBER, PLASTER, STONE, TILES, TIMBER, UP, srgb
from haven_mesh import Mesh, unit

STRAW = [srgb(tone) for tone in ("E3C160", "D2AC4C", "EFD37C", "C79C40")]
COTTAGE = {"wide": 9.4, "deep": 6.2, "stone": 2.55, "storeys": [0.75], "out": 0.0, "ridge": "side", "pitch": 0.98, "hip": 0.5, "plaster": "white", "tiles": "thatch", "brace": ["cross"], "windows": [()], "door": 0.42, "low": (0.17, 0.68, 0.87), "door_color": "blue", "lamp": 0.54, "chimney": (3.1, 4.3, 4.3), "stack": (1.1, 0.9), "dormers": (-1.6,), "bays": 9, "sag": 0.22, "vine": (0, 0.96, 3.3, 1.3), "blooms": [h.FLOWERS[0], h.FLOWERS[2]], "leaves": 420}


def cottage(mesh: Mesh) -> dict:
    found = homes.town_house(mesh, COTTAGE)

    for x in (-4.0, 1.6, 3.6):
        for _ in range(7 if mesh.detail else 2):
            spot = (x + mesh.random.uniform(-0.6, 0.6), -0.5 + mesh.random.uniform(-0.2, 0.2), 0.25)
            mesh.leaves(spot, (0.28, 0.24, 0.34), 20, GREENS + [h.FLOWERS[mesh.random.randrange(5)]] * 2, 0.17)

    return found


def barn(mesh: Mesh) -> dict:
    """Low walls, a roof almost to the ground, the doors standing open on the hay."""
    wide, deep, tall, rise = 8.2, 12.0, 2.5, 5.4
    half = wide * 0.5
    gate = {"at": half, "z": 0.0, "w": 3.2, "h": 3.2, "kind": "gate"}
    walls = four_walls(mesh, (-half, 0.0), (half, deep), 0.0, [homes.gable_top(wide, tall, rise, 0.4), tall, homes.gable_top(wide, tall, rise, 0.4), tall], [[gate], [], [], []], -1.4)

    for number, wall in enumerate(walls):
        wall.plane("plaster", PLASTER["ochre"] * 0.92)

        for low, high in ((-1.4, 0.75),):
            for left, right in wall._free(low, high):
                h.Wall(mesh, wall.at(left, 0.0, 0.06), wall.along, right - left, high, (), low).stones(STONE, 0.36, (0.4, 0.8), 0.05)

        half_timber(wall, 0.75, tall, bays(wall.length, 6 if number % 2 == 0 else 8), 1.6, "fan")

    front = walls[0]

    for u in (gate["at"] - 1.7, gate["at"] + 1.7):
        mesh.beam(front.at(u, -0.4, 0.05), front.at(u, 3.4, 0.05), 0.26, 0.24, TIMBER, front.out)

    mesh.beam(front.at(gate["at"] - 2.0, 3.35, 0.06), front.at(gate["at"] + 2.0, 3.35, 0.06), 0.3, 0.24, TIMBER, front.out)

    for side in (-1, 1):  # the leaves, folded back
        hinge = np.array([side * 1.62, -0.12, 0.0])
        way = unit((side * 0.94, -0.34, 0.0))

        for board in range(5):
            mesh.block("wood", hinge + way * (0.16 + board * 0.31) + UP * 1.6, (0.29, 0.07, 3.05), mesh.tone(srgb("9C4A38"), 0.14), 0.014, [way, np.cross(UP, way), UP])

        for z in (0.5, 2.7):
            mesh.beam(hinge + way * 0.05 + UP * z + np.cross(UP, way) * 0.06, hinge + way * 1.52 + UP * z + np.cross(UP, way) * 0.06, 0.05, 0.16, TIMBER, np.cross(UP, way))

    # the inside: hay to the eaves, dark behind
    mesh.polygon("wood", [(-half + 0.1, 5.4, -0.2), (half - 0.1, 5.4, -0.2), (half - 0.1, 5.4, 4.4), (-half + 0.1, 5.4, 4.4)], TIMBER * 0.4)
    mesh.polygon("stone", [(-half, 0.0, 0.02), (half, 0.0, 0.02), (half, 5.4, 0.02), (-half, 5.4, 0.02)], srgb("8F7A56"))

    if mesh.detail:
        grid = np.array([[(-half + 0.2 + (wide - 0.4) * u, 1.9 + 3.4 * v, 0.1 + 2.7 * v ** 0.6 * (0.75 + 0.35 * math.sin(u * 5.0 + 1.0)) + mesh.random.uniform(-0.08, 0.08)) for u in np.linspace(0, 1, 14)] for v in np.linspace(0, 1, 8)])
        mesh.sheet("straw", grid, STRAW[1])
        mesh.leaves((0.0, 3.6, 1.0), (3.6, 1.7, 1.4), 900, STRAW, 0.34, 0.0, "straw")

    h.gable_roof(mesh, (0.0, deep * 0.5), (0, 1), deep, wide, tall, rise, TILES["thatch"], 0.75, 0.5, 0.26, 0.4)
    mesh.solid_box((-half, 0.0, -1.4), (-1.7, deep, tall))
    mesh.solid_box((1.7, 0.0, -1.4), (half, deep, tall))
    mesh.solid_box((-half, 3.6, -1.4), (half, deep, tall))
    mesh.solid([(side * (half + 0.6), y, tall - 0.7) for side in (-1, 1) for y in (-0.3, deep + 0.3)] + [(0.0, y, tall + rise) for y in (1.2, deep - 1.2)] + [(side * (half + 0.6), y, tall - 0.1) for side in (-1, 1) for y in (-0.3, deep + 0.3)])

    return {"lamps": [h.bracket_lamp(mesh, front, gate["at"] + 2.6, 2.4)]}


def rick(mesh: Mesh) -> dict:
    """A round stack with a combed cap, higher than a rider: soft enough to land on."""
    sides, bumps = (22, 0.12) if mesh.detail else (18, 0.0)
    profile = [(1.95, -0.5), (2.05, 0.2), (2.35, 1.3), (2.55, 2.3), (2.75, 2.55), (2.3, 3.05), (1.5, 3.9), (0.7, 4.7), (0.16, 5.15), (0.0, 5.2)]
    grid = np.array([[(radius * math.cos(a) * (1 + bumps * 0.35 * math.sin(a * 3 + row * 0.7)), radius * math.sin(a) * (1 + bumps * 0.35 * math.sin(a * 3 + row * 0.7)), z + mesh.random.uniform(-bumps, bumps) * 0.5) for a in np.linspace(0, math.tau, sides + 1)] for row, (radius, z) in enumerate(profile)])
    grid[:, -1] = grid[:, 0]
    shades = np.array([[mesh.tone(mesh.random.choice(STRAW), 0.08) * (0.82 if row < 4 else 1.0) for _ in range(sides + 1)] for row in range(len(profile))])
    mesh.sheet("straw", grid, shades)

    if mesh.detail:
        for _ in range(1500):
            row = mesh.random.uniform(0.6, len(profile) - 2.0)
            low = int(row)
            share = row - low
            radius = profile[low][0] * (1 - share) + profile[low + 1][0] * share
            z = profile[low][1] * (1 - share) + profile[low + 1][1] * share
            a = mesh.random.uniform(0, math.tau)
            out = np.array([math.cos(a), math.sin(a), 0.0])
            along = np.array([-math.sin(a), math.cos(a), 0.0])
            spot = out * (radius + 0.1) + UP * z
            tip = spot - UP * mesh.random.uniform(0.25, 0.5) + out * (0.16 if row > 4 else 0.05) + along * mesh.random.uniform(-0.12, 0.12)
            mesh.add("straw", [spot - along * 0.016, spot + along * 0.016, tip], np.tile(unit(out + UP * 0.4), (3, 1)), [[0, 2, 1]], mesh.tone(mesh.random.choice(STRAW), 0.2) * 1.05)

        for turn in range(4):  # ropes weighted with stones
            a = math.pi / 2 * turn + 0.4
            path = [(radius * 1.05 * math.cos(a), radius * 1.05 * math.sin(a), z + 0.06) for radius, z in profile[8:2:-1]]
            mesh.tube("cloth", path, 0.03, srgb("A88A52"), 5)
            mesh.block("stone", (path[-1][0] * 1.02, path[-1][1] * 1.02, path[-1][2] - 0.3), (0.26, 0.22, 0.3), STONE[3], 0.07)

    for low, high in ((0, 4), (4, 9)):
        mesh.solid([(radius * math.cos(a), radius * math.sin(a), z) for radius, z in profile[low:high + 1:2] + [profile[high]] for a in np.linspace(0, math.tau, 10, endpoint=False)])

    return {}


def granary(mesh: Mesh) -> dict:
    """A plank box on nine stone mushrooms no rat can climb, with loose steps."""
    half, deep, low = 2.1, 3.6, 1.0

    for x in (-half + 0.3, 0.0, half - 0.3):
        for y in (0.3, deep * 0.5, deep - 0.3):
            mesh.lathe("stone", (x, y, -0.8), [(0.3, 0.0), (0.2, 1.4), (0.46, 1.45), (0.4, 1.62), (0.12, 1.75), (0.0, 1.76)], 10, mesh.tone(STONE[2]))

    door = {"at": half, "z": 0.05, "w": 1.0, "h": 1.75, "kind": "door"}
    walls = four_walls(mesh, (-half, 0.0), (half, deep), low, [homes.gable_top(half * 2, 2.2, 2.3), 2.2, homes.gable_top(half * 2, 2.2, 2.3), 2.2], [[door], [], [], []])

    for wall in walls:
        wall.plane("plaster", TIMBER * 0.9)
        count = 9 if mesh.detail else 0

        for board in range(count):
            z = 0.12 + board * 0.25

            for left, right in wall._free(z - 0.1, z + 0.1):
                mesh.beam(wall.at(left, z, 0.03), wall.at(right, z, 0.03), 0.07, 0.235, mesh.tone(PALE_TIMBER, 0.15), UP, bevel=0.014)

        for opening in wall.openings:
            wall.reveal(opening, 0.1, "plaster", TIMBER)
            wall.door(opening, srgb("7FA05C"))

        wall.frame([0.08, wall.length - 0.08], [0.06, 2.12], (), 0.17)

    mesh.block("wood", (0.0, deep * 0.5, low - 0.1), (half * 2 + 0.3, deep + 0.3, 0.22), TIMBER, 0.03)
    h.gable_roof(mesh, (0.0, deep * 0.5), (0, 1), deep, half * 2, low + 2.2, 2.3, TILES["thatch"], 0.4, 0.4, 0.08)

    for step in range(3):
        mesh.block("wood", (0.0, -0.95 + step * 0.32, 0.22 + step * 0.27), (1.2, 0.32, 0.08), mesh.tone(PALE_TIMBER), 0.015)

    for side in (-0.5, 0.5):
        mesh.beam((side, -1.2, -0.1), (side, 0.0, 0.92), 0.08, 0.2, TIMBER)

    mesh.solid_box((-half, 0.0, 0.0), (half, deep, low + 2.3))
    mesh.solid([(side * (half + 0.4), y, low + 1.9) for side in (-1, 1) for y in (-0.3, deep + 0.3)] + [(0.0, y, low + 4.6) for y in (-0.3, deep + 0.3)])
    mesh.solid([(x, y, z) for x in (-0.6, 0.6) for y, z in ((-1.3, -0.1), (0.0, -0.1), (0.0, 1.0))])

    return {}


def fence(mesh: Mesh) -> dict:
    """One bay of split rails, 3 m, from (0, 0) along x; ends meet the next post."""
    for x in (0.0, 1.5):
        mesh.beam((x, 0, -0.7), (x + mesh.random.uniform(-0.03, 0.03), 0, 1.15), 0.13, 0.12, mesh.tone(TIMBER, 0.15), (0, 1, 0), bevel=0.03)

    for z in (0.38, 0.72, 1.02):
        mesh.beam((-0.12, 0.07, z + mesh.random.uniform(-0.04, 0.04)), (3.1, 0.07, z + mesh.random.uniform(-0.04, 0.04)), 0.07, 0.12, mesh.tone(PALE_TIMBER, 0.18), (0, -1, 0), bevel=0.025)

    mesh.solid_box((-0.1, -0.08, -0.7), (3.1, 0.12, 1.1))

    return {}


def crow_post(mesh: Mesh) -> dict:
    """The cross a thresher leaves behind when it walks: stake, arm, a twist of straw."""
    mesh.beam((0, 0, -0.6), (0.03, 0, 2.15), 0.1, 0.1, mesh.tone(TIMBER), (0, 1, 0), bevel=0.025)
    mesh.beam((-0.95, 0.06, 1.5), (0.95, 0.06, 1.56), 0.08, 0.09, mesh.tone(PALE_TIMBER), (0, 1, 0), bevel=0.02)
    mesh.tube("cloth", [(0.09 * math.cos(a), 0.09 * math.sin(a), 1.46 + a * 0.012) for a in np.linspace(0, 14, 30)], 0.022, srgb("B79A62"), 5)
    mesh.leaves((0, 0, 0.1), (0.35, 0.35, 0.16), 60, STRAW, 0.26, 0.4, "straw")

    return {}


def threshing_floor(mesh: Mesh) -> dict:
    """A round of worn flags let into the yard, a low kerb and sheaves propped in threes."""
    radius, random = 4.6, mesh.random

    for ring, count in ((0.55, 5), (1.45, 11), (2.4, 18), (3.35, 25), (4.25, 31)):
        for number in range(count):
            angle = math.tau * (number + 0.5 * random.random()) / count
            out, along = np.array([math.cos(angle), math.sin(angle), 0.0]), np.array([-math.sin(angle), math.cos(angle), 0.0])
            mesh.block("paving", out * ring + UP * (-0.28 + random.uniform(-0.02, 0.02)), (0.9, math.tau * ring / count * 0.93, 0.8), mesh.tone(random.choice(STONE), 0.1), 0.035, [out, along, UP])

    ring = [(radius * math.cos(a), radius * math.sin(a), 0.11) for a in np.linspace(0, math.tau, 16, endpoint=False)]
    mesh.ground("Stone", np.array([(0.0, 0.0, 0.11), *ring]), [[0, step + 1, (step + 1) % 16 + 1] for step in range(16)])
    mesh.solid([(x, y, z) for x, y, z in ring] + [(x, y, -0.6) for x, y, _z in ring])

    for x, y in ((2.6, 1.6), (-2.4, 2.4), (0.4, -2.9)):
        for lean in range(3):
            angle = math.tau * lean / 3
            foot = np.array([x + 0.42 * math.cos(angle), y + 0.42 * math.sin(angle), 0.1])
            top = np.array([x + 0.06 * math.cos(angle), y + 0.06 * math.sin(angle), 1.15])
            mesh.leaves((foot + top) * 0.5, (0.17, 0.17, 0.5), 60, STRAW, 0.4, 3.0, "straw")
            mesh.leaves(top + UP * 0.12, (0.26, 0.26, 0.2), 40, [srgb("F2CB62"), srgb("E3B040")], 0.24, 2.0)

    return {}
