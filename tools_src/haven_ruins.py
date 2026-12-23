"""What time did to the Long Arches and what people put in its place: the wide arch over a road, the low wall, the trench
in the rock, the torn bays, the rope bridge, the fallen slab one walks down, the stumps and the timber stair. Drawn along x
from the middle of a pier, the floor of the channel at z = 0, as in haven_arches.py. Numbers are Claude's, the owner chose
none."""

import contextlib
import math

import numpy as np

import haven_house as h
import haven_plan as plan
import haven_works as works
from haven_house import GREENS, TIMBER, UP, Wall
from haven_mesh import Mesh, srgb, unit

BAY = 11.0
TOP = plan.CHANNEL  # the floor of the channel in the heights haven_works.py uses
TORN = 6.4  # reach of a torn end
LEAP = 3.5  # reach of the two torn ends one leaps between
SAG = 0.75
SLAB = 16.0
FLIGHT = 3.0  # height of one piece of the timber stair
ROPE = srgb("B79A6B")
WORN = [srgb(tone) for tone in ("A78866", "93755A", "B99A75", "856A52")]
ROOT = srgb("6E5A45")


@contextlib.contextmanager
def from_pier(mesh: Mesh, x: float = 0.0, turn: float = 0.0):
    """Draw the aqueduct's parts along x from the pier at x, or back from it with turn 180."""
    kept = works.HEAD, works.WAY, works.SIDE
    works.HEAD, works.WAY, works.SIDE = np.zeros(3), np.array([1.0, 0.0, 0.0]), np.array([0.0, -1.0, 0.0])
    mesh.place(x, 0.0, -TOP, turn)

    try:
        yield
    finally:
        works.HEAD, works.WAY, works.SIDE = kept
        mesh.place(0.0, 0.0, 0.0)


def wide(mesh: Mesh) -> None:
    """Two bays in one: a flat arch that leaves the road free under it."""
    with from_pier(mesh):
        works._arch(mesh, works.PIER * 0.88, BAY * 2 - works.PIER * 0.88, TOP - 5.9, works.DECK, 4.3, 18)
        works.channel(mesh, 0.0, BAY * 2, tufts=44, vines=5)

        for side in (-1.0, 1.0):  # the builders' link over the road
            path = [works.on_line(BAY + 0.62 * math.cos(angle), side * (works.OUTER + 0.14), TOP - 0.62 + 0.36 * math.sin(angle)) for angle in np.linspace(0, math.tau, 17)]
            mesh.tube("iron", path, 0.1, works.srgb("6B5B4E"), 6)


def wall(mesh: Mesh) -> None:
    """Where the ground comes near, the channel runs on a wall with a low culvert."""
    with from_pier(mesh):
        for side in (-1.0, 1.0):
            origin = works.on_line(0.0 if side > 0 else BAY, side * (works.OUTER + 0.12), 0.0)
            face = Wall(mesh, origin, works.WAY * side, BAY, TOP - 0.62, [{"at": BAY * 0.5, "z": TOP - 7.0, "w": 2.6, "h": 3.2, "arch": 1.3}], TOP - 7.0)
            face.stones(works.OLD, 0.44, (0.5, 1.1), 0.06)
            face.head(face.openings[0], [works.OLD[2], works.OLD[0]], 0.42, 0.1)
            works._soffit(mesh, face, face.openings[0], works.OUTER + 0.12, works.OLD)
            h.vine(mesh, face, 1.6 + 7.0 * mesh.random.random(), TOP - 5.0, TOP - 0.7, 1.8, 200)

        mesh.block("stone", works.on_line(BAY * 0.5, 0.0, TOP - 0.6), (BAY, works.OUTER * 2 + 0.6, 0.26), mesh.tone(works.OLD[2], 0.05), 0.06)
        works.channel(mesh, 0.0, BAY, tufts=26, vines=2)


def ditch(mesh: Mesh) -> None:
    """The channel cut in the rock: a paved bed between two kerbs one steps over."""
    count = 10 if mesh.detail else 1

    for side in (-1.0, 1.0):
        for step in range(count):
            first, second = (np.array([BAY * (step + part) / count, side * 1.34, 0.1 + mesh.random.uniform(-0.03, 0.03)]) for part in (0.01, 0.99))
            mesh.beam(first, second, 0.5, 0.5, mesh.tone(works.OLD[2], 0.1), key="stone", bevel=0.06)

    for along in range(count):
        for lane in range(3 if mesh.detail else 1):
            size = (BAY / count - 0.03, 2.2 / 3 - 0.03 if mesh.detail else 2.2, 0.5)
            mesh.block("paving", (BAY * (along + 0.5) / count, -0.733 + 0.733 * lane if mesh.detail else 0.0, -0.25 + mesh.random.uniform(-0.025, 0.02)), size, mesh.tone(mesh.random.choice(works.OLD), 0.12), 0.035)

    for _ in range(46 if mesh.detail else 0):
        size = mesh.random.uniform(0.12, 0.3)
        mesh.leaves((mesh.random.uniform(0.2, BAY - 0.2), mesh.random.choice((-1, 1)) * mesh.random.uniform(0.85, 1.9), size * 0.4), (size, size, size * 0.9), 15, GREENS, 0.17, 1.4)


def roots(mesh: Mesh, reach: float, count: int) -> None:
    """Roots and creepers that hang from a torn end into the open."""
    for _ in range(count if mesh.detail else 0):
        start = np.array([reach - mesh.random.uniform(0.0, 0.5), mesh.random.uniform(-1.4, 1.4), -mesh.random.uniform(0.1, 0.9)])
        long = mesh.random.uniform(0.9, 3.4)
        drift = np.array([mesh.random.uniform(-0.1, 0.35), mesh.random.uniform(-0.25, 0.25), 0.0])
        path = [start + drift * share + UP * (-long * share) + np.array([0.09 * math.sin(share * 7 + start[1] * 5), 0.07 * math.cos(share * 6), 0.0]) for share in np.linspace(0.0, 1.0, 7)]
        mesh.tube("wood", path, mesh.random.uniform(0.015, 0.035), mesh.tone(ROOT, 0.15), 4)

        for spot in path[2:]:
            mesh.leaves(spot, (0.13, 0.13, 0.2), 5, GREENS, 0.17, -0.6)


def torn(mesh: Mesh, x: float, turn: float, reach: float) -> None:
    """Half an arch that hangs from the pier at x, its channel open to the air."""
    with from_pier(mesh, x, turn):
        works._broken_end(mesh, works.PIER, reach)
        works.channel(mesh, 0.0, reach - 0.35, tufts=round(reach * 2.4), vines=2)
        mesh.place(x, 0.0, 0.0, turn)
        roots(mesh, reach, round(reach * 2))

        for _ in range(5 if mesh.detail else 0):
            size = [mesh.random.uniform(0.3, 0.7), mesh.random.uniform(0.3, 0.5), mesh.random.uniform(0.2, 0.4)]
            mesh.block("stone", (reach - mesh.random.uniform(0.3, 1.0), mesh.random.choice((-1, 1)) * mesh.random.uniform(0.9, 1.35), size[2] * 0.4), size, mesh.tone(mesh.random.choice(works.OLD), 0.1), 0.06)


def leap(mesh: Mesh) -> None:
    torn(mesh, 0.0, 0.0, LEAP)
    torn(mesh, BAY, 180.0, LEAP)


def rope_bridge(mesh: Mesh, start, end, sag: float, wide: float = 1.7) -> None:
    """Planks on two ropes, two more for the hands; some planks are gone, none so many that a foot falls through."""
    start, end = np.asarray(start, dtype=float), np.asarray(end, dtype=float)
    along, long = unit((end - start) * (1, 1, 0)), float(np.linalg.norm(end - start))
    side = np.cross(UP, along)

    def on(share: float, across: float, up: float) -> np.ndarray:
        return start + (end - start) * share + side * across + UP * (up - 4.0 * sag * share * (1.0 - share))

    count = round(long / 0.36)

    for step in range(count if mesh.detail else max(4, count // 8)):
        parts = count if mesh.detail else max(4, count // 8)
        share = (step + 0.5) / parts

        if mesh.detail and mesh.random.random() < 0.07:
            continue

        ahead = unit(on(share + 0.01, 0, 0) - on(share - 0.01, 0, 0))
        tilt = mesh.random.uniform(-0.05, 0.05)
        across = unit(side + ahead * tilt + UP * mesh.random.uniform(-0.03, 0.03))
        size = (wide + mesh.random.uniform(-0.12, 0.14), long / parts * 0.86, 0.06)
        mesh.block("wood", on(share, mesh.random.uniform(-0.04, 0.04), -0.03), size, mesh.tone(mesh.random.choice(WORN), 0.12), 0.012, [across, unit(np.cross(UP, across)), unit(np.cross(across, np.cross(UP, across)))])

    cords = max(8, round(long / 1.1))

    for edge in (-1.0, 1.0):
        low = [on(share, edge * wide * 0.44, -0.09) for share in np.linspace(0, 1, cords + 1)]
        high = [on(share, edge * (wide * 0.5 + 0.12), 1.02 - 0.12 * math.sin(math.pi * share)) for share in np.linspace(0, 1, cords + 1)]
        mesh.tube("wood", low, 0.045, ROPE, 5)
        mesh.tube("wood", high, 0.035, ROPE, 5)

        for first, second in zip(low[1:-1], high[1:-1]) if mesh.detail else ():
            mesh.tube("wood", [first, (first + second) * 0.5 + side * edge * 0.03, second], 0.016, ROPE * 0.9, 4)

        for spot, back in ((start, -1.0), (end, 1.0)):
            foot = spot + side * edge * (wide * 0.5 + 0.12) + along * back * 0.12
            mesh.beam(foot - UP * 0.5, foot + UP * 1.3, 0.2, 0.2, mesh.tone(TIMBER, 0.1), along, bevel=0.03)
            mesh.tube("wood", [foot + UP * 1.05 + np.array([0.13 * math.cos(angle), 0.13 * math.sin(angle), 0.04 * step]) for step, angle in enumerate(np.linspace(0, math.tau * 2, 13) if mesh.detail else ())] or [foot, foot + UP], 0.03, ROPE, 4)


def planks(mesh: Mesh) -> None:
    """Two bays fallen, a rope bridge from one torn end to the other."""
    torn(mesh, 0.0, 0.0, TORN)
    torn(mesh, BAY * 2, 180.0, TORN)
    rope_bridge(mesh, (TORN - 0.5, 0.0, 0.03), (BAY * 2 - TORN + 0.5, 0.0, 0.03), SAG)


def footbridge(mesh: Mesh) -> None:
    """The long one: from the city's broken end over the three stumps and the road to the first pier."""
    torn(mesh, FOOTBRIDGE + TORN - 0.5, 180.0, TORN)
    rope_bridge(mesh, (0.0, 0.0, 0.03), (FOOTBRIDGE, 0.0, 0.03), 3.4, 2.0)


FOOTBRIDGE = 50.0  # between the torn end of the city and that of the line, both 0.5 m in


def fallen(mesh: Mesh) -> None:
    """A length of channel that came down whole and lies on its end; the game tilts it until it meets the ground."""
    steps = 9

    for step in range(steps):
        middle = SLAB * (step + 0.5) / steps
        shift, sink = mesh.random.uniform(-0.1, 0.1), mesh.random.uniform(-0.07, 0.03)

        for layer, (thick, half) in enumerate(((0.42, 1.5), (0.5, 1.32))):
            size = (SLAB / steps - 0.05, half * 2, thick)
            mesh.block("paving" if layer == 0 else "stone", (middle, shift, sink - thick * 0.5 - 0.42 * layer), size, mesh.tone(works.OLD[3] if layer == 0 else mesh.random.choice(works.OLD), 0.1), 0.06)

        for side in (-1.0, 1.0):
            if mesh.random.random() < 0.66:
                tall = mesh.random.uniform(0.35, 0.95)
                mesh.block("stone", (middle + mesh.random.uniform(-0.1, 0.1), shift + side * 1.34, sink + tall * 0.5 - 0.05), (SLAB / steps - 0.12, 0.42, tall), mesh.tone(mesh.random.choice(works.OLD), 0.12), 0.06)

    for _ in range(30 if mesh.detail else 0):
        size = mesh.random.uniform(0.12, 0.3)
        mesh.leaves((mesh.random.uniform(0.3, SLAB - 0.3), mesh.random.choice((-1, 1)) * mesh.random.uniform(0.6, 1.3), size * 0.4), (size, size, size), 14, GREENS, 0.17, 1.4)


def rubble(mesh: Mesh, count: int, reach: tuple, tall: float) -> None:
    """Fallen stones, thick in the middle, with grass between."""
    for _ in range(count if mesh.detail else count // 4):
        angle, away = mesh.random.uniform(0, math.tau), math.sqrt(mesh.random.random())
        size = np.array([mesh.random.uniform(0.6, 1.7), mesh.random.uniform(0.5, 1.1), mesh.random.uniform(0.4, 0.9)]) * (1.0 if mesh.detail else 1.7)
        axis = unit((math.cos(angle * 3), math.sin(angle * 3), mesh.random.uniform(-0.4, 0.4)))
        across = unit(np.cross(UP, axis))
        spot = (reach[0] * away * math.cos(angle), reach[1] * away * math.sin(angle), tall * (1.0 - away) * mesh.random.uniform(0.3, 1.0) + size[2] * 0.1)
        mesh.block("stone", spot, size, mesh.tone(mesh.random.choice(works.OLD), 0.12), 0.09, [axis, across, np.cross(axis, across)])

    for _ in range(count if mesh.detail else 0):
        angle, away, size = mesh.random.uniform(0, math.tau), mesh.random.uniform(0.4, 1.1), mesh.random.uniform(0.2, 0.45)
        mesh.leaves((reach[0] * away * math.cos(angle), reach[1] * away * math.sin(angle), size * 0.5), (size, size, size), 16, GREENS, 0.2, 1.3)


def stump(mesh: Mesh, high: float) -> None:
    """A pier of a lost stretch, broken off at `high` over the ground (z = 0)."""
    with from_pier(mesh):
        mesh.place(0.0, 0.0, 0.0)
        works._pier(mesh, 0.0, -5.0, -0.7)
        works._ruin(mesh, 0.0, None, high)
        rubble(mesh, 12, (5.0, 4.0), 0.4)


def heap(mesh: Mesh) -> None:
    rubble(mesh, 46, (6.5, 3.6), 1.7)


def stair(mesh: Mesh) -> None:
    """One turn of the timber stair beside a pier: two flights, its top landing at z = 0. The next turn goes under it."""
    near, far, half = 2.15, 4.35, 2.3
    lanes = (far - 0.55, near + 0.55)

    for x in (-half, half):
        for y in (near, far):
            mesh.beam((x, y, -FLIGHT - 0.02), (x, y, 0.02), 0.2, 0.2, mesh.tone(TIMBER, 0.12), (1, 0, 0), bevel=0.03)
            mesh.beam((x, y, 0.0), (x, y, 1.05), 0.12, 0.12, mesh.tone(WORN[0], 0.12), (1, 0, 0), bevel=0.02)

        mesh.beam((x, near - 0.35, -FLIGHT * (0.0 if x < 0 else 0.5) - 0.16), (x, far + 0.12, -FLIGHT * (0.0 if x < 0 else 0.5) - 0.16), 0.16, 0.18, mesh.tone(TIMBER, 0.1))

    for y, sign in ((far + 0.08, 1.0), (near - 0.08, -1.0)):
        mesh.beam((-half * sign, y, -FLIGHT + 0.15), (half * sign, y, -0.3), 0.1, 0.13, mesh.tone(WORN[1], 0.12))

    for lane, (y, first, second, low) in enumerate(((lanes[0], -1.0, 1.0, -FLIGHT), (lanes[1], 1.0, -1.0, -FLIGHT * 0.5))):
        start, end = np.array([first * (half - 0.9), y, low]), np.array([second * (half - 0.9), y, low + FLIGHT * 0.5])

        for edge in (-0.5, 0.5):
            mesh.beam(start + (0, edge, -0.12), end + (0, edge, -0.12), 0.08, 0.24, mesh.tone(TIMBER, 0.1), (0, 0, 1))

        for step in range(7 if mesh.detail else 3):
            spot = start + (end - start) * (step + 0.5) / (7 if mesh.detail else 3)
            mesh.block("wood", spot + (0, 0, 0.02), (0.42 if mesh.detail else 0.9, 1.02, 0.06), mesh.tone(mesh.random.choice(WORN), 0.14), 0.012)

        edge = 0.55 if lane == 0 else -0.55
        mesh.beam((first * half, y + edge, low + 0.95), (second * half, y + edge, low + FLIGHT * 0.5 + 0.95), 0.08, 0.1, mesh.tone(WORN[2], 0.1))

    for x, z in ((half - 0.45, -FLIGHT * 0.5), (-half + 0.45, 0.0)):
        for step in range(5 if mesh.detail else 1):
            size = (0.9, (far - near) / 5 - 0.03, 0.07) if mesh.detail else (0.9, far - near, 0.07)
            y = near + (far - near) * (step + 0.5) / 5 if mesh.detail else (near + far) * 0.5
            mesh.block("wood", (x, y, z - 0.03), size, mesh.tone(mesh.random.choice(WORN), 0.14), 0.012)


def stair_head(mesh: Mesh) -> None:
    """From the top landing over the parapet: a gangplank and two steps down into the channel."""
    for step in range(3):
        start, end = ((-2.19 + 0.34 * step, y, 0.03) for y in (2.7, 0.85))
        mesh.beam(start, end, 0.31, 0.07, mesh.tone(mesh.random.choice(WORN), 0.12), bevel=0.012)

    for step in range(2):
        mesh.block("wood", (-1.85, 0.78 - 0.34 * step, -0.36 - 0.34 * step), (1.0, 0.36, 0.08), mesh.tone(mesh.random.choice(WORN), 0.12), 0.012)
        mesh.block("wood", (-1.85, 0.78 - 0.34 * step, -0.7 - 0.17 * step), (0.86, 0.1, 0.62 - 0.34 * step), mesh.tone(TIMBER, 0.12), 0.012)


def wall_end(mesh: Mesh) -> None:
    """Where the low wall was robbed for its stone: what is left goes down in rough steps toward +x."""
    steps = 11

    for step in range(steps):
        top = -0.12 - 0.5 * step
        x = 0.42 + 0.8 * step

        for lane, (y, wide) in enumerate(((-1.05, 1.15), (0.0, 1.05), (1.05, 1.15))):
            size = (0.86 + mesh.random.uniform(-0.05, 0.1), wide - 0.04, 0.62)
            high = top + mesh.random.uniform(-0.1, 0.06)
            mesh.block("stone", (x + mesh.random.uniform(-0.06, 0.06), y, high - 0.31), size, mesh.tone(mesh.random.choice(works.OLD), 0.12), 0.07)

        for side in (-1.0, 1.0):  # the sides of what still stands
            low = top - 0.5

            for course in range(3 if mesh.detail else 1):
                tall = 0.5 if mesh.detail else 6.0 + low
                mesh.block("stone", (x, side * 1.36, low - tall * (course + 0.5)), (0.84, 0.66, tall - 0.02), mesh.tone(mesh.random.choice(works.OLD), 0.12), 0.06)

        if mesh.detail and mesh.random.random() < 0.75:
            size = mesh.random.uniform(0.15, 0.36)
            mesh.leaves((x + 0.35, mesh.random.uniform(-1.3, 1.3), top - 0.3), (size, size, size), 18, GREENS, 0.18, 1.3)


PIECES = {
    "arches_wide": wide,
    "arches_wall": wall,
    "arches_wall_end": wall_end,
    "arches_ditch": ditch,
    "arches_leap": leap,
    "arches_planks": planks,
    "arches_footbridge": footbridge,
    "arches_fallen": fallen,
    "arches_stump_low": lambda mesh: stump(mesh, 4.6),
    "arches_stump_high": lambda mesh: stump(mesh, 8.4),
    "arches_heap": heap,
    "arches_stair": stair,
    "arches_stair_head": stair_head,
}
