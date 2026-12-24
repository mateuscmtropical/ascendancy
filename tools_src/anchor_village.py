"""Anchorfoot, the village at the foot of the Anchor Wall: stone below and timber above, slate and rust-red tiles, a
smithy that hammers old chain, and the stone that holds its four terraces. Front toward -y, origin on the ground at the
door. Numbers are Claude's, the owner chose none."""

import math

import numpy as np

import haven_homes as homes
import haven_house as h
import haven_works as works
from haven_house import IRON, PALE_TIMBER, STONE, TILES, TIMBER, UP, Wall, srgb
from haven_mesh import Mesh

ROCKY = [srgb(tone) for tone in ("A39C8D", "918B7D", "B3AB9A", "857F73", "9C907E")]
TERRACE = 8.0
DEEP = 13.0  # how far a terrace wall goes down
CLIMB, RUN = 12.0, 17.4  # the long stair
STEPS = 50

HOUSES = {
    "house_gable": {"wide": 6.8, "deep": 6.6, "stone": 3.0, "storeys": [2.5, 2.4], "out": 0.5, "ridge": "front", "pitch": 0.95, "plaster": "cream", "tiles": "rust", "shutter": "red", "brace": ["cross", "arch"], "windows": [(0.25, 0.75), (0.5,)], "door": 0.3, "low": (0.72,), "door_color": "red", "lamp": 0.5, "chimney": (-2.1, 4.4, 5.6), "bays": 6, "boxes": (0,)},
    "house_long": {"wide": 10.4, "deep": 6.8, "stone": 3.2, "storeys": [2.5], "out": 0.55, "ridge": "side", "pitch": 0.85, "plaster": "ochre", "tiles": "clay", "shutter": "green", "brace": ["fan"], "windows": [(0.12, 0.31, 0.5, 0.69, 0.88)], "door": 0.42, "low": (0.16, 0.66, 0.86), "door_color": "green", "lamp": 0.3, "chimney": (3.4, 4.6, 5.0), "stack": (1.3, 1.0), "dormers": (-2.8, 0.0, 2.8), "bays": 9, "vine": (0, 0.94, 5.4, 1.6)},
    "house_tall": {"wide": 6.2, "deep": 6.0, "stone": 3.4, "storeys": [2.5, 2.4, 2.3], "out": 0.42, "ridge": "front", "pitch": 1.05, "plaster": "white", "tiles": "rust", "shutter": "plum", "brace": ["arch", "cross", "fan"], "windows": [(0.28, 0.72), (0.28, 0.72), (0.5,)], "door": 0.68, "low": (0.27,), "door_color": "plum", "lamp": 0.5, "chimney": (2.0, 4.0, 5.8), "bays": 5, "oriel": (0.5, 3.6, 2.4)},
    "house_low": {"wide": 7.2, "deep": 5.6, "stone": 2.8, "storeys": [0.9], "out": 0.0, "ridge": "side", "pitch": 1.0, "hip": 0.5, "plaster": "ochre", "tiles": "clay", "brace": ["cross"], "windows": [()], "door": 0.5, "low": (0.2, 0.8), "door_color": "blue", "lamp": 0.36, "chimney": (2.5, 3.8, 4.8), "stack": (1.1, 0.9), "dormers": (-1.5, 1.5), "bays": 6, "vine": (0, 0.12, 3.6, 1.5)},
    "house_wide": {"wide": 8.6, "deep": 7.4, "stone": 3.1, "storeys": [2.6, 2.4], "out": 0.45, "ridge": "side", "pitch": 0.8, "plaster": "rose", "tiles": "rust", "shutter": "blue", "brace": ["cross", "fan"], "windows": [(0.16, 0.38, 0.62, 0.84), (0.16, 0.38, 0.62, 0.84)], "door": 0.5, "low": (0.18, 0.82), "door_color": "blue", "lamp": 0.36, "chimney": (-3.1, 4.8, 5.0), "dormers": (-2.2, 2.2), "bays": 8, "boxes": (0, 1)},
}  # fmt: skip


def smithy(mesh: Mesh, tiles: list | None = None) -> dict:
    """An open forge: a deep roof on posts, the hearth and its fat chimney, the anvil, and a piece of link on trestles."""
    wide, deep, high = 9.6, 7.0, 3.5
    back = Wall(mesh, (wide / 2, deep, 0.0), (-1, 0, 0), wide, high + 0.3, bottom=-1.0)
    front = Wall(mesh, (-wide / 2, deep - 0.6, 0.0), (1, 0, 0), wide, high + 0.3, bottom=-1.0)

    for face in (back, front):
        face.stones(ROCKY, 0.42, (0.5, 1.1))

    mesh.solid_box((-wide / 2, deep - 0.6, -1.0), (wide / 2, deep, high))

    for x in (-4.5, 0.0, 4.5):
        for y in (0.2, 3.4):
            mesh.beam((x, y, -0.4), (x, y, high), 0.32, 0.32, mesh.tone(TIMBER), (0, 1, 0), bevel=0.05)
            mesh.block("stone", (x, y, 0.1), (0.62, 0.62, 0.7), mesh.tone(STONE[1]), 0.06)
            mesh.solid_box((x - 0.2, y - 0.2, 0.0), (x + 0.2, y + 0.2, high))

            for way in (-1, 1):
                if abs(x + way) < 4.6:
                    mesh.beam((x, y, high - 1.1), (x + way * 1.0, y, high - 0.1), 0.18, 0.18, mesh.tone(TIMBER), (0, 1, 0), bevel=0.03)

    for y in (0.2, 3.4):
        mesh.beam((-wide / 2 - 0.3, y, high), (wide / 2 + 0.3, y, high), 0.32, 0.32, mesh.tone(TIMBER), bevel=0.05)

    h.gable_roof(mesh, (0.0, deep * 0.5, 0.0), (1.0, 0.0, 0.0), wide, deep + 0.4, high + 0.1, 3.4, tiles or TILES["clay"], over=0.7)
    mesh.solid([(x, y, z) for x in (-wide / 2, wide / 2) for y, z in ((-0.6, high), (deep + 0.6, high), (deep * 0.5, high + 3.4))])
    hearth = np.array([-2.4, deep - 1.7, 0.0])
    mesh.block("stone", hearth + UP * 0.45, (2.6, 2.0, 0.9), mesh.tone(ROCKY[1], 0.06), 0.09)

    for x, y, size in ((-1.1, 0.0, (0.5, 2.0, 1.3)), (1.1, 0.0, (0.5, 2.0, 1.3)), (0.0, 0.8, (2.6, 0.5, 1.3))):
        mesh.block("stone", hearth + np.array([x, y, 1.5]), size, mesh.tone(ROCKY[0], 0.06), 0.09)

    mesh.block("stone", hearth + UP * 2.35, (2.9, 2.2, 0.5), mesh.tone(works.OLD[2], 0.06), 0.1)
    mesh.solid_box(hearth + np.array([-1.35, -1.0, 0.0]), hearth + np.array([1.35, 1.1, 2.6]))

    for lump in range(26 if mesh.detail else 6):
        spot = hearth + np.array([mesh.random.uniform(-0.75, 0.75), mesh.random.uniform(-0.7, 0.4), 0.95])
        mesh.block("ember", spot, (0.26, 0.24, 0.2), srgb(mesh.random.choice(("FF8A2A", "E2571B", "FFB64A"))), 0.05)

    smoke = h.chimney(mesh, float(hearth[0]), float(hearth[1]), 2.6, high + 5.4, (1.6, 1.4), 0.25, ROCKY)
    mesh.lathe("wood", (0.9, 2.6, 0.0), [(0.0, 0.7), (0.4, 0.7), (0.44, 0.0)], 12, TIMBER)
    mesh.block("iron", (0.9, 2.6, 0.92), (0.95, 0.34, 0.26), IRON, 0.05)
    mesh.block("iron", (0.9, 2.6, 0.76), (0.42, 0.26, 0.2), IRON, 0.04)
    mesh.beam((1.35, 2.6, 0.95), (1.85, 2.6, 0.98), 0.2, 0.18, IRON, key="iron", bevel=0.06)
    mesh.solid_box((0.45, 2.2, 0.0), (1.4, 3.0, 1.05))
    path = [(3.0 + 1.5 * math.cos(angle), 2.2 + 0.75 * math.sin(angle), 0.95) for angle in np.linspace(0.6, math.tau - 0.4, 19)]
    mesh.tube("iron", path, 0.24, srgb("9A5A36"), 8)

    for x in (2.1, 3.9):
        mesh.beam((x, 1.2, 0.62), (x, 3.2, 0.62), 0.2, 0.2, mesh.tone(PALE_TIMBER), bevel=0.03)

        for y in (1.4, 3.0):
            mesh.beam((x - 0.35, y, 0.0), (x, y, 0.6), 0.12, 0.12, mesh.tone(TIMBER), (0, 1, 0), bevel=0.02)
            mesh.beam((x + 0.35, y, 0.0), (x, y, 0.6), 0.12, 0.12, mesh.tone(TIMBER), (0, 1, 0), bevel=0.02)

    mesh.solid_box((1.4, 1.2, 0.0), (4.6, 3.2, 1.2))

    for number, x in enumerate(np.linspace(0.6, 4.2, 7)):
        long = 0.7 + 0.25 * (number % 3)
        mesh.beam((x, deep - 0.72, 2.5), (x, deep - 0.72, 2.5 - long), 0.06, 0.06, PALE_TIMBER, (0, 1, 0), bevel=0.01)
        mesh.block("iron", (x, deep - 0.74, 2.5 - long), (0.24, 0.12, 0.14), IRON, 0.02)

    return {"smoke": [smoke], "fires": [hearth + np.array([0.0, -0.3, 1.2])], "lamps": [(3.6, 0.2, 2.7)]}


def verge(mesh: Mesh) -> dict:
    """The same wall under the edge of the road: its walk is short, not to stand on the road."""
    return terrace(mesh, ((1.25, 0.96),))


def terrace(mesh: Mesh, slabs: tuple = ((1.9, 2.27), (4.2, 2.27))) -> dict:
    """What holds a terrace: 8 m of rough stone, its walk at the origin and the drop toward -y, with a low parapet."""
    half = TERRACE * 0.5
    face = Wall(mesh, (-half, 0.0, 0.0), (1, 0, 0), TERRACE, 0.1, bottom=-DEEP)
    face.stones(ROCKY, 0.62, (0.7, 1.6), 0.09)
    behind = Wall(mesh, (half, 0.7, 0.0), (-1, 0, 0), TERRACE, 0.1, bottom=-1.2)
    behind.stones(ROCKY, 0.62, (0.7, 1.6), 0.05)

    for number in range(5):
        x = -half + TERRACE * (number + 0.5) / 5
        mesh.block("stone", (x, 0.35, 0.42), (TERRACE / 5 - 0.03, 0.62, 0.7), mesh.tone(mesh.random.choice(ROCKY), 0.08), 0.07)
        mesh.block("stone", (x, 0.35, 0.84), (TERRACE / 5 - 0.02, 0.8, 0.16), mesh.tone(works.OLD[2], 0.06), 0.04)

    for number in range(4):
        x = -half + TERRACE * (number + 0.5) / 4

        for y, deep in slabs:
            mesh.block("paving", (x, y, -0.2), (TERRACE / 4 - 0.03, deep, 0.44), mesh.tone(mesh.random.choice(ROCKY), 0.1), 0.04)

    back = slabs[-1][0] + slabs[-1][1] * 0.5
    mesh.ground("Stone", [(-half, 0.6, 0.02), (half, 0.6, 0.02), (half, back, 0.02), (-half, back, 0.02)], [(0, 1, 2), (0, 2, 3)])
    mesh.solid_box((-half, 0.0, -DEEP), (half, 0.7, 0.9))
    h.vine(mesh, face, TERRACE * 0.7, -6.0, -0.2, 1.6, 160)

    return {}


def long_stair(mesh: Mesh) -> dict:
    """Twelve metres up along +x, between two terraces; the origin is the middle of its foot."""
    wide = 3.2
    rise, run = CLIMB / STEPS, RUN / STEPS

    for step in range(STEPS if mesh.detail else 10):
        size = 1 if mesh.detail else 5
        x, z = run * size * (step + 0.5), rise * size * (step + 1)
        mesh.block("paving", (x, 0.0, z - 0.3), (run * size + 0.04, wide, 0.6), mesh.tone(mesh.random.choice(ROCKY), 0.1), 0.035)

    for side, along, start in ((-1, 1, 0.0), (1, -1, RUN)):
        slope = [(0.0, 0.1), (RUN, CLIMB + 0.1)] if along > 0 else [(0.0, CLIMB + 0.1), (RUN, 0.1)]
        face = Wall(mesh, (start, side * wide * 0.5, 0.0), (along, 0, 0), RUN, slope, bottom=-1.0)
        face.stones(ROCKY, 0.62, (0.7, 1.5), 0.08)
        inner = side * (wide * 0.5 - 0.22)
        mesh.beam((-0.2, inner + side * 0.1, 0.12), (RUN + 0.1, inner + side * 0.1, CLIMB + 0.12), 0.62, 0.95, mesh.tone(works.OLD[2], 0.06), key="stone", bevel=0.05)
        mesh.solid([(x, side * (wide * 0.5 + shift), z + lift) for x, z in ((0.0, 0.0), (RUN, CLIMB)) for shift in (-0.45, 0.0) for lift in (-1.0, 0.65)])

    end = Wall(mesh, (RUN, -wide * 0.5, 0.0), (0, 1, 0), wide, CLIMB, bottom=-1.0)
    end.stones(ROCKY, 0.62, (0.7, 1.5), 0.08)
    half = wide * 0.5 - 0.3
    mesh.ground("Stone", [(0.0, -half, 0.05), (RUN, -half, CLIMB), (RUN, half, CLIMB), (0.0, half, 0.05)], [(0, 1, 2), (0, 2, 3)])
    mesh.solid([(0.0, -half, -1.0), (0.0, half, -1.0), (0.0, -half, 0.0), (0.0, half, 0.0), (RUN, -half, -1.0), (RUN, half, -1.0), (RUN, -half, CLIMB - 0.05), (RUN, half, CLIMB - 0.05)])

    return {}


PIECES = {
    **{name: (lambda mesh, spec=spec: homes.town_house(mesh, spec)) for name, spec in HOUSES.items()},
    "smithy": smithy,
    "terrace": terrace, "verge": verge,
    "long_stair": long_stair,
}
