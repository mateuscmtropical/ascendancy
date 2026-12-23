"""Pieces the back streets of Glasshaven are furnished with: barrels, wheels, baskets, pots, split logs, wattle, tools
(cloth and plants are in haven_soft_kit.py). Each is drawn upright at the origin of the frame it is given (put), so any of them can lie or lean.

x to the right of who looks from the street, y toward the wall, z up, metres."""

import math
from contextlib import contextmanager

import numpy as np

from haven_house import IRON, PALE_TIMBER, UP
from haven_mesh import Mesh, smooth_step, srgb, unit

OLD_WOOD = srgb("8B745C")
GREY_WOOD = srgb("9C8F7D")
FRESH_WOOD = srgb("D9B27C")
BARK = srgb("6B5440")
OAK = srgb("A97B4E")
WICKER = srgb("C49A5E")
STRAW = [srgb(tone) for tone in ("E3C160", "D2AC4C", "EFD37C", "C79C40")]
ROPE = srgb("C9AF7C")
CLAY = srgb("C0714A")
LINEN = srgb("F1E9D8")
SOIL = srgb("5E4330")
SACKING = srgb("CDB48A")
HOOP = srgb("4A4846")
STEEL = srgb("B9BEC4")
WASHING = [srgb(tone) for tone in ("F4EEDF", "C96A55", "7FA8C0", "E7C46C", "F1E9D8", "93B07A", "B58BB4", "DDE6EA")]
# Corners (u, v from the bottom) of the four big end grains of the wood sheet.
END_GRAINS = [(0.185, 0.315), (0.35, 0.485), (0.68, 0.815), (0.85, 0.98)]
END_BAND = (0.235, 0.36)
END_SHADE = 0.52  # that part of the sheet is twice as light as the boards
GRAIN = 1.6


@contextmanager
def put(mesh: Mesh, at, turn: float = 0.0, tilt: float = 0.0, roll: float = 0.0, size: float = 1.0):
    """Draw from `at`: first rolled about y, then tilted about x, then turned about z (degrees, against the clock)."""
    kept = mesh.frame
    a, b, c = (math.radians(angle) for angle in (turn, tilt, roll))
    about_z = np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]])
    about_x = np.array([[1, 0, 0], [0, math.cos(b), -math.sin(b)], [0, math.sin(b), math.cos(b)]])
    about_y = np.array([[math.cos(c), 0, math.sin(c)], [0, 1, 0], [-math.sin(c), 0, math.cos(c)]])
    step = np.eye(4)
    step[:3, :3] = about_z @ about_x @ about_y * size
    step[:3, 3] = at
    mesh.frame = kept @ step

    try:
        yield mesh
    finally:
        mesh.frame = kept


def board(mesh: Mesh, center, size: tuple, color, bevel: float = 0.012, spread: float = 0.1, width: float = 0.17) -> None:
    """Joinery with the grain along its longest side; wide pieces are planks side by side, each a little off."""
    order = sorted(range(3), key=lambda side: -size[side])
    long, wide, thick = (size[side] for side in order)
    turn = np.eye(3)[order]
    count = max(1, round(wide / width))

    for number in range(count):
        away = wide * ((number + 0.5) / count - 0.5)
        slack = mesh.random.uniform(-0.012, 0.012) if count > 1 else 0.0
        middle = np.asarray(center, dtype=float) + turn[1] * away + turn[0] * slack
        mesh.block("wood", middle, (long, wide / count - (0.006 if count > 1 else 0.0), thick), mesh.tone(color, spread), bevel, turn)


def pole(mesh: Mesh, start, end, radius: float, color, sides: int = 7) -> None:
    """Round timber with its ends closed, not quite straight."""
    start, end = np.asarray(start, dtype=float), np.asarray(end, dtype=float)
    along = unit(end - start)
    side = unit(np.cross(along, (0.31, 0.95, 0.12)))
    bow = np.linalg.norm(end - start) * 0.012 * mesh.random.uniform(-1, 1)
    path = [start + (end - start) * share + side * bow * math.sin(math.pi * share) for share in np.linspace(0, 1, 5)]
    mesh.tube("wood", path, radius, mesh.tone(color, 0.1), sides)

    for spot, way in ((start, -along), (end, along)):
        disc(mesh, spot, way, radius, FRESH_WOOD * 0.85, sides)


def disc(mesh: Mesh, center, way, radius: float, color, sides: int = 10, squash=None) -> None:
    """Round end of a log: its rings come from the wood sheet."""
    way = unit(way)
    side = unit(np.cross(way, (0.0, 0.0, 1.0) if abs(way[2]) < 0.9 else (1.0, 0.0, 0.0)))
    other = np.cross(way, side)
    left, right = END_GRAINS[mesh.random.randrange(4)]
    points, uv = [], []

    for step in range(sides):
        angle = math.tau * step / sides
        reach = radius * (squash[step] if squash is not None else 1.0)
        points.append(np.asarray(center) + (side * math.cos(angle) + other * math.sin(angle)) * reach)
        uv.append((left + (right - left) * (0.5 + 0.5 * math.cos(angle)), END_BAND[0] + (END_BAND[1] - END_BAND[0]) * (0.5 + 0.5 * math.sin(angle))))

    mesh.polygon("wood", points, np.asarray(color) * END_SHADE, uv)


def _stave_uv(mesh: Mesh, heights) -> np.ndarray:
    start, low = mesh.random.random(), mesh.random.uniform(0.74, 0.9)

    return np.array([(start + height / GRAIN, low + 0.06 * side) for height in heights for side in (0, 1)])


def staves(mesh: Mesh, profile: list, color, count: int, inside: bool = False, hollow: float = 0.0) -> None:
    """Coopered wall: profile [(radius, z)] from the bottom up, one plank per side, the joints cut in."""
    rows = len(profile)

    for number in range(count):
        first, last = math.tau * (number + 0.03) / count, math.tau * (number + 0.97) / count
        middle = (first + last) * 0.5
        points, normals = [], []

        for index, (radius, z) in enumerate(profile):
            before, after = profile[max(index - 1, 0)], profile[min(index + 1, rows - 1)]
            slope = (after[0] - before[0]) / max(after[1] - before[1], 1e-6)

            for angle in (first, last):
                lean = middle + (angle - middle) * 0.75
                points.append((math.cos(angle) * radius, math.sin(angle) * radius, z))
                normals.append(unit((math.cos(lean), math.sin(lean), -slope)))

        triangles = [corner for row in range(rows - 1) for corner in ((row * 2, row * 2 + 1, row * 2 + 3), (row * 2, row * 2 + 3, row * 2 + 2))]
        tint, uv = mesh.tone(color, 0.16), _stave_uv(mesh, [z for _radius, z in profile])
        mesh.add("wood", points, normals, triangles, tint, uv)

        if inside:
            inner = [(x * (1 - hollow), y * (1 - hollow), z) for x, y, z in points]
            mesh.add("wood", inner, -np.array(normals), np.array(triangles)[:, ::-1], tint * 0.62, uv)
            rim = [points[-2], points[-1], inner[-1], inner[-2]]
            mesh.polygon("wood", rim, tint * 1.12, [(0.1, 0.8), (0.16, 0.8), (0.16, 0.83), (0.1, 0.83)])


def hoop(mesh: Mesh, z: float, radius: float, high: float = 0.045, lean: float = 0.0, sides: int = 20, key: str = "iron", color=HOOP) -> None:
    angles = np.linspace(0, math.tau, sides + 1)
    grid = [[(math.cos(angle) * reach, math.sin(angle) * reach, height) for angle in angles] for reach, height in ((radius - 0.006, z - high * 0.5), (radius + 0.008, z - high * 0.42), (radius + 0.008 + lean * high, z + high * 0.42), (radius - 0.006 + lean * high, z + high * 0.5))]
    mesh.sheet(key, np.array(grid), mesh.tone(color, 0.12))


def barrel(mesh: Mesh, radius: float = 0.31, tall: float = 0.86, color=OAK, content=None, level: float = 0.9) -> None:
    """Standing cask; with a content (water, apples to be put on top) it is open."""
    bulge = [(radius * (0.8 + 0.2 * math.sin(math.pi * (0.06 + 0.88 * share))), tall * share) for share in np.linspace(0, 1, 7)]
    staves(mesh, bulge, color, 14, content is not None, 0.07)
    reach = lambda share: radius * (0.8 + 0.2 * math.sin(math.pi * (0.06 + 0.88 * share)))  # noqa: E731

    for share, lean in ((0.05, 0.3), (0.24, 0.16), (0.76, -0.16), (0.95, -0.3)):
        hoop(mesh, tall * share, reach(share), 0.05, lean)

    if content is None:
        with put(mesh, (0, 0, tall - 0.035), mesh.random.uniform(0, 180)):
            _lid(mesh, reach(0.97) * 0.94, color)
        mesh.lathe("wood", (radius * 0.3, 0.05, tall - 0.03), [(0.03, 0.0), (0.026, 0.035), (0.0, 0.036)], 8, FRESH_WOOD)
    else:
        disc_of(mesh, "ware", (0, 0, tall * level), reach(level) * 0.92, content)


def disc_of(mesh: Mesh, key: str, center, radius: float, color, sides: int = 16) -> None:
    ring = [np.asarray(center) + (math.cos(angle) * radius, math.sin(angle) * radius, 0.0) for angle in np.linspace(0, math.tau, sides + 1)[:-1]]
    mesh.polygon(key, ring, color)


def _lid(mesh: Mesh, radius: float, color, boards: int = 5) -> None:
    """Round head made of straight planks."""
    for number in range(boards):
        left, right = (radius * (2.0 * share / boards - 1.0) * 0.999 for share in (number, number + 1))
        right -= 0.006
        shares = np.linspace(left, right, 4)
        top = [(x, math.sqrt(max(radius**2 - x**2, 0.0))) for x in shares]
        ring = [(x, -y, 0.0) for x, y in top] + [(x, y, 0.0) for x, y in reversed(top)]
        start = mesh.random.random()
        mesh.polygon("wood", ring, mesh.tone(color, 0.14), [(start + y / GRAIN, 0.8 + (x - left) * 0.6) for x, y, _z in ring])


def wheel(mesh: Mesh, radius: float = 0.55, color=OLD_WOOD, spokes: int = 10) -> None:
    """Cart wheel standing in the x-z plane, its axle along y: hub, spokes, joined felloes and an iron tyre."""
    thick, deep = radius * 0.13, 0.075
    felloes = 5
    sides = 25

    for number in range(felloes):
        angles = np.linspace(math.tau * (number + 0.012) / felloes, math.tau * (number + 0.988) / felloes, sides // felloes + 2)
        section = [(radius - thick, -deep / 2), (radius, -deep / 2), (radius, deep / 2), (radius - thick, deep / 2), (radius - thick, -deep / 2)]
        tint = mesh.tone(color, 0.1)

        for (r0, y0), (r1, y1) in zip(section, section[1:]):
            points = [(math.cos(angle) * r, y, math.sin(angle) * r) for angle in angles for r, y in ((r0, y0), (r1, y1))]
            flat = unit((0.0, -1.0, 0.0)) if y0 == y1 < 0 else unit((0.0, 1.0, 0.0)) if y0 == y1 else None
            normals = [flat if flat is not None else np.array([math.cos(angle), 0, math.sin(angle)]) * (1 if r0 == radius else -1) for angle in angles for _ in (0, 1)]
            triangles = [corner for row in range(len(angles) - 1) for corner in ((row * 2, row * 2 + 1, row * 2 + 3), (row * 2, row * 2 + 3, row * 2 + 2))]
            first = np.cross(np.subtract(points[1], points[0]), np.subtract(points[3], points[0]))
            triangles = triangles if first @ normals[0] > 0 else [corner[::-1] for corner in triangles]
            uv = [(angle * radius / GRAIN, 0.8 + 0.07 * side) for angle in angles for side in (0, 1)]
            mesh.add("wood", points, normals, triangles, tint, uv)

    angles = np.linspace(0, math.tau, sides + 1)
    tyre = [[(math.cos(angle) * reach, y, math.sin(angle) * reach) for angle in angles] for reach, y in ((radius, -deep * 0.55), (radius + 0.014, -deep * 0.5), (radius + 0.014, deep * 0.5), (radius, deep * 0.55))]
    mesh.sheet("iron", np.array(tyre), HOOP, flip=True, both=True)

    for number in range(spokes):
        angle = math.tau * (number + 0.5) / spokes
        way = np.array([math.cos(angle), 0.0, math.sin(angle)])
        mesh.beam(way * 0.06, way * (radius - thick + 0.01), radius * 0.075, 0.05, mesh.tone(color * 1.08, 0.1), (0.0, 1.0, 0.0), bevel=0.012)

    with put(mesh, (0, 0, 0), 0.0, 90.0):
        mesh.lathe("wood", (0, 0, 0), [(0.0, -0.13), (0.055, -0.13), (0.06, -0.1), (0.085, -0.03), (0.085, 0.03), (0.06, 0.1), (0.055, 0.13), (0.0, 0.13)], 10, mesh.tone(color * 0.9, 0.05))

        for z in (-0.095, 0.095):
            hoop(mesh, z, 0.064, 0.03, 0.0, 12)


def basket(mesh: Mesh, radius: float = 0.24, tall: float = 0.24, color=WICKER, flare: float = 1.25, handles: bool = True, wide: float = 1.0) -> None:
    """Woven willow: the rods go in and out of the stakes, a braid round the rim."""
    rows, sides = max(6, round(tall / 0.026)), 26
    grid, tones = [], []
    tint = mesh.tone(color, 0.12)

    for row in range(rows + 1):
        share = row / rows
        reach = radius * (1.0 + (flare - 1.0) * smooth_step(0.0, 1.0, share))
        ring, shade = [], []

        for side in range(sides + 1):
            angle = math.tau * side / sides
            weave = 0.007 if (side + row) % 2 else -0.004
            ring.append((math.cos(angle) * (reach + weave) * wide, math.sin(angle) * (reach + weave), tall * share))
            shade.append(tint * ((1.1 if (side + row) % 2 else 0.72) * (0.8 + 0.2 * share)))

        grid.append(ring)
        tones.append(shade)

    grid, tones = np.array(grid), np.array(tones)
    mesh.sheet("ware", grid, tones, both=False)
    mesh.sheet("ware", grid * np.array([0.95, 0.95, 1.0]), tones * 0.6, flip=True)
    rim = [(math.cos(angle) * radius * flare * wide, math.sin(angle) * radius * flare, tall + 0.008 * math.sin(angle * 13)) for angle in np.linspace(0, math.tau, 40)]
    mesh.tube("ware", rim, 0.018, tint * 0.95, 5)

    for side in (-1, 1) if handles else ():
        loop = [(side * (radius * flare * wide + 0.02), math.cos(angle) * 0.075, tall + math.sin(angle) * 0.075) for angle in np.linspace(0, math.pi, 7)]
        mesh.tube("ware", loop, 0.011, tint * 0.9, 5)


POTS = {
    "jar": [(0.0, 0.0), (0.1, 0.0), (0.17, 0.12), (0.185, 0.24), (0.14, 0.38), (0.09, 0.44), (0.09, 0.48), (0.115, 0.5), (0.1, 0.5), (0.07, 0.46), (0.06, 0.3)],
    "crock": [(0.0, 0.0), (0.13, 0.0), (0.16, 0.05), (0.165, 0.28), (0.14, 0.33), (0.155, 0.36), (0.135, 0.36), (0.12, 0.3), (0.12, 0.12), (0.0, 0.11)],
    "bowl": [(0.0, 0.0), (0.06, 0.0), (0.07, 0.02), (0.14, 0.08), (0.17, 0.14), (0.155, 0.14), (0.12, 0.09), (0.0, 0.05)],
    "flowerpot": [(0.0, 0.0), (0.1, 0.0), (0.135, 0.2), (0.155, 0.2), (0.155, 0.25), (0.13, 0.25), (0.12, 0.21), (0.0, 0.2)],
    "jug": [(0.0, 0.0), (0.075, 0.0), (0.12, 0.09), (0.12, 0.18), (0.07, 0.28), (0.06, 0.33), (0.075, 0.36), (0.06, 0.36), (0.045, 0.32), (0.05, 0.2)],
    "vase": [(0.0, 0.0), (0.07, 0.0), (0.1, 0.05), (0.14, 0.2), (0.12, 0.32), (0.05, 0.42), (0.045, 0.52), (0.08, 0.56), (0.065, 0.56), (0.035, 0.5), (0.04, 0.4)],
}


def pot(mesh: Mesh, kind: str, color=CLAY, size: float = 1.0, glaze=None) -> None:
    """Thrown clay with the marks of the fingers; the upper part may be glazed."""
    profile = [(radius * size, z * size) for radius, z in POTS[kind]]
    tint = mesh.tone(color, 0.1)
    mesh.lathe("ware", (0, 0, 0), profile, 14, tint)
    top = max(z for _radius, z in profile)
    outer = [(radius, z) for radius, z in profile[1 : int(np.argmax([z for _radius, z in profile])) + 1]]

    if glaze is not None:
        upper = [(radius + 0.003, z) for radius, z in outer if z > top * 0.42]
        mesh.lathe("ware", (0, 0, 0), upper, 14, mesh.tone(glaze, 0.06))

    if kind == "jug":
        loop = [(-(0.055 + 0.075 * math.sin(angle)) * size, 0.0, (0.24 - 0.09 * math.cos(angle)) * size) for angle in np.linspace(0, math.pi, 8)]
        mesh.tube("ware", loop, 0.013 * size, tint, 5)


def split_log(mesh: Mesh, center, length: float, radius: float, turn: float) -> None:
    """Firewood lying along y: a wedge or a round, bark outside, the pale cut at its end."""
    corners = mesh.random.choice([3, 4, 5, 7])
    reach = [radius * mesh.random.uniform(0.82, 1.08) for _ in range(corners)]
    ring = [np.array([math.cos(turn + math.tau * step / corners) * reach[step], 0.0, math.sin(turn + math.tau * step / corners) * reach[step]]) for step in range(corners)]
    center = np.asarray(center, dtype=float)
    ends = [center - (0, length * 0.5, 0), center + (0, length * 0.5, 0)]
    cut = mesh.tone(mesh.random.choice([FRESH_WOOD, FRESH_WOOD, OAK, GREY_WOOD]), 0.2, 0.05) * END_SHADE
    left, right = END_GRAINS[mesh.random.randrange(4)]
    face = [(left + (right - left) * (0.5 + 0.5 * spot[0] / radius), 0.3 + 0.06 * spot[2] / radius) for spot in ring]
    mesh.polygon("wood", [ends[0] + spot for spot in ring], cut, face)

    for step in range(corners):
        first, second = ring[step], ring[(step + 1) % corners]
        tint = mesh.tone(BARK if step % 2 == 0 else FRESH_WOOD * 0.8, 0.14)
        start, low = mesh.random.random(), 0.76 if step % 2 else 0.5
        mesh.polygon("wood", [ends[0] + second, ends[0] + first, ends[1] + first, ends[1] + second], tint, [(start, low), (start, low + 0.08), (start + length / GRAIN, low + 0.08), (start + length / GRAIN, low)])


def stack_logs(mesh: Mesh, left: float, right: float, low: float, high, y: float, length: float = 0.42, radius: float = 0.075) -> None:
    """Firewood stacked between two uprights; high: a number or the top as a function of x."""
    row, z = 0, low + radius

    while z < (high if np.isscalar(high) else max(high(x) for x in np.linspace(left, right, 9))):
        x = left + radius * (1.0 + row % 2)

        while x < right - radius * 0.6:
            size = radius * mesh.random.uniform(0.82, 1.18)

            if z + size * 0.5 < (high if np.isscalar(high) else high(x)):
                split_log(mesh, (x, y + mesh.random.uniform(-0.03, 0.03), z + mesh.random.uniform(-0.01, 0.01)), length * mesh.random.uniform(0.92, 1.06), size, mesh.random.uniform(0, 6))

            x += radius * 1.92

        z += radius * 1.68
        row += 1


def crate(mesh: Mesh, size: tuple = (0.62, 0.44, 0.34), color=GREY_WOOD, slats: int = 3) -> None:
    """Slatted box with corner posts, open on top."""
    wide, deep, high = size

    for x in (-1, 1):
        for y in (-1, 1):
            mesh.block("wood", (x * (wide / 2 - 0.03), y * (deep / 2 - 0.03), high / 2), (high, 0.05, 0.05), mesh.tone(color * 0.85, 0.1), 0.008, [(0, 0, 1), (1, 0, 0), (0, 1, 0)])

    board(mesh, (0, 0, 0.03), (wide - 0.04, deep - 0.04, 0.03), color * 0.7)

    for number in range(slats):
        z = high * (number + 0.5) / slats
        thick = high / slats - 0.022

        for side in (-1, 1):
            tilt = mesh.random.uniform(-0.006, 0.006)
            mesh.block("wood", (0, side * deep / 2, z + tilt), (wide, 0.022, thick), mesh.tone(color, 0.15), 0.006)
            mesh.block("wood", (side * wide / 2, 0, z - tilt), (deep, 0.022, thick), mesh.tone(color, 0.15), 0.006, [(0, 1, 0), (-1, 0, 0), UP])


def wattle(mesh: Mesh, path: list, high: float = 0.55, step: float = 0.32) -> None:
    """Fence of hazel rods woven round stakes driven along the path."""
    path = [np.asarray(point, dtype=float) for point in path]

    for start, end in zip(path, path[1:]):
        length = float(np.linalg.norm(end - start))
        along = unit(end - start)
        out = np.cross(along, UP)
        count = max(2, round(length / step))
        spots = [start + (end - start) * number / count for number in range(count + 1)]

        for spot in spots:
            top = high * mesh.random.uniform(1.0, 1.2)
            mesh.tube("wood", [spot - UP * 0.1, spot + UP * top], 0.022, mesh.tone(BARK, 0.14), 5)

        rods = round(high / 0.062)

        for row in range(rods):
            side = 1 if row % 2 else -1
            z = 0.05 + row * high / rods
            line = [spots[0] + (end - start) * share / (count * 2) + out * (0.026 * side * math.cos(math.pi * share / 2)) + UP * (z + mesh.random.uniform(-0.008, 0.008)) for share in range(count * 2 + 1)]
            mesh.tube("wood", line, 0.018 * mesh.random.uniform(0.85, 1.15), mesh.tone(OLD_WOOD if row % 3 else BARK, 0.18), 4)


# ---------- tools ----------

def broom(mesh: Mesh, tall: float = 1.42) -> None:
    """Besom standing on its twigs."""
    mesh.tube("wood", [(0, 0, 0.34), (0.006, 0, tall * 0.7), (0, 0, tall)], 0.014, OLD_WOOD, 6)

    for number in range(26):
        angle, reach = mesh.random.uniform(0, math.tau), mesh.random.uniform(0.02, 0.105)
        foot = (math.cos(angle) * reach, math.sin(angle) * reach * 0.6, mesh.random.uniform(0.0, 0.03))
        mesh.tube("wood", [(math.cos(angle) * 0.018, math.sin(angle) * 0.018, 0.5), (foot[0] * 0.55, foot[1] * 0.55, 0.25), foot], 0.006, mesh.tone(WICKER * 0.8, 0.2), 3)

    for z in (0.4, 0.46):
        hoop(mesh, z, 0.032, 0.022, 0.0, 8, "fabric", ROPE)


def handled(mesh: Mesh, kind: str, tall: float = 1.45) -> None:
    """Shovel, rake, hoe or fork, head down."""
    mesh.tube("wood", [(0, 0, 0.18), (0.004, 0, tall * 0.6), (0, 0, tall)], 0.016, mesh.tone(PALE_TIMBER, 0.12), 6)

    if kind == "shovel":
        grid = [[(x * wide, 0.025 * abs(x) - 0.012, z) for x in (-1, -0.5, 0, 0.5, 1)] for wide, z in ((0.03, 0.0), (0.09, 0.05), (0.105, 0.16), (0.1, 0.26), (0.03, 0.3))]
        mesh.sheet("iron", np.array(grid), STEEL * 0.55, both=True)
    elif kind == "rake":
        mesh.block("wood", (0, 0, 0.17), (0.5, 0.04, 0.045), OLD_WOOD, 0.01)
        for x in np.linspace(-0.22, 0.22, 9):
            mesh.tube("wood", [(x, 0, 0.16), (x, 0.01, 0.06)], 0.007, OLD_WOOD, 4)
    elif kind == "hoe":
        mesh.block("iron", (0, -0.07, 0.17), (0.19, 0.16, 0.014), STEEL * 0.5, 0.004)
    else:
        for x in (-0.09, -0.03, 0.03, 0.09):
            mesh.tube("iron", [(x * 0.2, 0, 0.32), (x, 0, 0.25), (x, 0.012, 0.0)], 0.007, STEEL * 0.5, 4)


def bucket(mesh: Mesh, radius: float = 0.16, tall: float = 0.28, color=OAK, content=None) -> None:
    staves(mesh, [(radius * 0.8, 0.0), (radius, tall)], color, 12, True, 0.09)
    disc_of(mesh, "ware", (0, 0, tall * (0.82 if content is not None else 0.08)), radius * 0.9, content if content is not None else OLD_WOOD * 0.6, 12)

    for share in (0.18, 0.8):
        hoop(mesh, tall * share, radius * (0.8 + 0.2 * share), 0.03, 0.12, 16)

    bail = [(math.cos(angle) * radius, 0.05 * math.sin(angle), tall + math.sin(angle) * radius * 0.85) for angle in np.linspace(0, math.pi, 9)]
    mesh.tube("iron", bail, 0.007, IRON, 4)


def tub(mesh: Mesh, radius: float, tall: float, color=OLD_WOOD, content=None, level: float = 0.8) -> None:
    """Wide coopered vat, open."""
    staves(mesh, [(radius * 0.92, 0.0), (radius * 0.96, tall * 0.5), (radius, tall)], color, 20, True, 0.06)
    disc_of(mesh, "ware", (0, 0, tall * level), radius * 0.91, content if content is not None else srgb("8FB4BE"), 20)

    for share in (0.14, 0.82):
        hoop(mesh, tall * share, radius * (0.92 + 0.08 * share), 0.05, 0.05, 24)


def stool(mesh: Mesh, tall: float = 0.42, radius: float = 0.17) -> None:
    with put(mesh, (0, 0, tall)):
        _lid(mesh, radius, OLD_WOOD, 3)
        mesh.lathe("wood", (0, 0, 0), [(radius * 0.94, -0.045), (radius, -0.03), (radius, 0.0)], 14, OLD_WOOD * 0.9)

    for number in range(3):
        angle = math.tau * number / 3 + 0.4
        way = np.array([math.cos(angle), math.sin(angle), 0.0])
        mesh.tube("wood", [way * radius * 0.55 + UP * (tall - 0.03), way * radius * 1.05], 0.019, OLD_WOOD, 6)


def scraps(mesh: Mesh, low: tuple, high: tuple, count: int, colors: list, size: float = 0.05) -> None:
    """Chips, straws or shavings lying about on the ground."""
    for _ in range(count):
        x, y = mesh.random.uniform(low[0], high[0]), mesh.random.uniform(low[1], high[1])
        angle, half = mesh.random.uniform(0, math.tau), size * mesh.random.uniform(0.5, 1.3)
        way = np.array([math.cos(angle), math.sin(angle), 0.0])
        side = np.array([-way[1], way[0], 0.0]) * mesh.random.uniform(0.12, 0.4)
        middle = np.array([x, y, 0.012 + mesh.random.uniform(0, 0.012)])
        mesh.polygon("ware", [middle - way * half - side * half, middle + way * half - side * half, middle + way * half + side * half + UP * 0.008, middle - way * half + side * half], mesh.tone(mesh.random.choice(colors), 0.15))
