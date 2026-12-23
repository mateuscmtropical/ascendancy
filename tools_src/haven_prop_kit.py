"""Pieces the back streets of Glasshaven are furnished with: barrels, wheels, baskets, pots, split logs, washing, sacks,
wattle, plants. Each is drawn upright at the origin of the frame it is given (put), so any of them can lie or lean.

x to the right of who looks from the street, y toward the wall, z up, metres."""

import math
from contextlib import contextmanager

import numpy as np

from haven_house import GREENS, IRON, PALE_TIMBER, TIMBER, UP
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

    mesh.polygon("wood", points, color, uv)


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
    cut = mesh.tone(FRESH_WOOD, 0.14)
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


def cord(mesh: Mesh, start, end, sag: float, radius: float = 0.011) -> callable:
    start, end = np.asarray(start, dtype=float), np.asarray(end, dtype=float)
    at = lambda share: start + (end - start) * share - UP * sag * 4.0 * share * (1.0 - share)  # noqa: E731
    mesh.tube("fabric", [at(share) for share in np.linspace(0, 1, 15)], radius, ROPE, 4)

    return at


def washing(mesh: Mesh, start, end, sag: float = 0.22, kinds: str = "", gap: float = 0.09) -> None:
    """A full line: s sheet, h shirt, t trousers, a apron, c cloth, k stockings; drawn by lot when not told."""
    at = cord(mesh, start, end, sag)
    length = float(np.linalg.norm(np.subtract(end, start)))
    kinds = kinds or "".join(mesh.random.choice("shhtackcs") for _ in range(40))
    share, number = 0.05, 0
    wide = {"s": 1.35, "h": 0.62, "t": 0.46, "a": 0.56, "c": 0.42, "k": 0.2}

    while number < len(kinds) and share + wide[kinds[number]] / length < 0.96:
        kind = kinds[number]
        _garment(mesh, at, share, wide[kind] * mesh.random.uniform(0.92, 1.05), length, kind)
        share += (wide[kind] + gap * mesh.random.uniform(0.6, 2.0)) / length
        number += 1


def _garment(mesh: Mesh, at, share: float, wide: float, length: float, kind: str) -> None:
    color = mesh.tone(LINEN if kind == "s" and mesh.random.random() < 0.6 else mesh.random.choice(WASHING), 0.06)
    long = {"s": 1.25, "h": 0.72, "t": 0.92, "a": 0.7, "c": 0.5, "k": 0.42}[kind] * mesh.random.uniform(0.9, 1.08)
    phase, sway = mesh.random.uniform(0, 6), mesh.random.uniform(-0.05, 0.09)
    along = unit(at(share + 0.01) - at(share))
    out = np.cross(along, UP)
    folds = 2.0 + wide * 2.6

    def spot(u: float, v: float, inset: float = 0.0) -> np.ndarray:
        hung = at(share + wide / length * u)
        ripple = 0.045 * math.sin(u * folds * 3.1 + phase) * (0.35 + v) + sway * v * v + 0.012 * math.sin(v * 9 + u * 4)

        return hung - UP * (long * v + 0.012 * math.sin(math.pi * u)) + out * ripple + along * inset

    def cloth(low_u, high_u, low_v, high_v, columns: int, rows: int, tint, shift=None) -> None:
        grid, tones = [], []

        for v in np.linspace(low_v, high_v, rows):
            left, right = low_u(v) if callable(low_u) else low_u, high_u(v) if callable(high_u) else high_u
            shares = np.linspace(left, right, columns)
            grid.append([spot(u, v) + (0 if shift is None else shift(u, v)) for u in shares])
            tones.append([np.clip(tint * (0.84 + 0.2 * math.sin(u * folds * 3.1 + phase + 0.8) + (0.0 if v < high_v - 0.02 else -0.12)), 0, 1) for u in shares])

        mesh.sheet("fabric", np.array(grid), np.array(tones))

    if kind in "sc":
        cloth(0.0, 1.0, 0.0, 1.0, 11 if kind == "s" else 6, 7, color)
        stripe = mesh.random.choice(WASHING[1:])
        cloth(0.0, 1.0, 0.86, 0.93, 11 if kind == "s" else 6, 2, stripe, lambda _u, _v: out * 0.004)
        cloth(0.0, 1.0, 0.86, 0.93, 11 if kind == "s" else 6, 2, stripe, lambda _u, _v: out * -0.004)
    elif kind == "h":
        cloth(lambda v: 0.2 - 0.04 * v, lambda v: 0.8 + 0.04 * v, 0.0, 1.0, 6, 7, color)
        cloth(lambda v: 0.02 - 0.1 * v, 0.21, 0.0, 0.62, 3, 5, color * 0.93, lambda u, v: -along * 0.05 * v)
        cloth(0.79, lambda v: 0.98 + 0.1 * v, 0.0, 0.62, 3, 5, color * 0.93, lambda u, v: along * 0.05 * v)
    elif kind == "t":
        cloth(0.05, 0.95, 0.0, 0.34, 6, 3, color)
        cloth(0.05, lambda v: 0.5 - 0.05 * v, 0.33, 1.0, 4, 5, color * 0.96)
        cloth(lambda v: 0.5 + 0.05 * v, 0.95, 0.33, 1.0, 4, 5, color * 0.96)
    elif kind == "a":
        cloth(lambda v: 0.3 * smooth_step(0.4, 0.25, v), lambda v: 1.0 - 0.3 * smooth_step(0.4, 0.25, v), 0.0, 1.0, 6, 8, color)
        cloth(0.3, 0.7, 0.5, 0.72, 3, 3, color * 0.85, lambda _u, _v: out * 0.006)
    else:
        for left in (0.0, 0.56):
            cloth(left, lambda v, edge=left: edge + 0.42 + 0.25 * smooth_step(0.75, 0.95, v), 0.0, 1.0, 3, 6, color)

    for u in (0.06, 0.94) if wide < 1.0 else (0.03, 0.35, 0.67, 0.97):
        mesh.block("wood", spot(u, 0.02), (0.075, 0.016, 0.022), FRESH_WOOD, 0.004, [UP, along, np.cross(UP, along)])


def sack(mesh: Mesh, wide: float = 0.26, tall: float = 0.6, color=SACKING, is_open: bool = False, content=None) -> None:
    """Full sack slumped on its seat, tied or with the mouth rolled down."""
    phase = mesh.random.uniform(0, 6)
    tint = mesh.tone(color, 0.1)
    rows = [(0.0, 0.0), (0.82, 0.0), (1.05, 0.12), (1.08, 0.35), (0.98, 0.6), (0.72, 0.8)]
    rows += [(0.78, 0.84), (0.84, 0.88), (0.74, 0.9), (0.64, 0.82)] if is_open else [(0.26, 0.88), (0.2, 0.91), (0.34, 0.99), (0.4, 1.02), (0.1, 0.97)]
    grid, tones = [], []

    for reach, height in rows:
        angles = np.linspace(0, math.tau, 15)
        lump = [1.0 + 0.055 * math.sin(3 * angle + phase + height * 4) + 0.03 * math.sin(7 * angle - phase) for angle in angles]
        grid.append([(math.cos(angle) * reach * wide * swell, math.sin(angle) * reach * wide * 0.84 * swell, height * tall + 0.012 * math.sin(4 * angle + phase)) for angle, swell in zip(angles, lump)])
        tones.append([tint * (0.8 + 0.25 * height + 0.12 * math.sin(7 * angle - phase)) for angle in angles])

    mesh.sheet("fabric", np.array(grid), np.clip(np.array(tones), 0, 1))

    if is_open:
        disc_of(mesh, "ware", (0, 0, tall * 0.84), wide * 0.68, content if content is not None else srgb("E9D9B4"), 12)
    else:
        with put(mesh, (0, 0, 0)):
            hoop(mesh, tall * 0.9, wide * 0.21, 0.03, 0.0, 10, "fabric", ROPE)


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


# ---------- what grows ----------

def cabbage(mesh: Mesh, at, size: float = 0.2, color=None) -> None:
    """Rosette of broad curled leaves round a tight heart."""
    greens = [srgb(tone) for tone in ("9CC48A", "7FB07A", "B9D69A")] if color is None else [color, color * 0.85]
    at = np.asarray(at, dtype=float)

    for ring, (count, lean, reach) in enumerate(((7, 0.25, 1.0), (6, 0.75, 0.8), (4, 1.25, 0.5))):
        for number in range(count):
            angle = math.tau * (number + 0.5 * ring) / count + mesh.random.uniform(-0.2, 0.2)
            way = np.array([math.cos(angle), math.sin(angle), 0.0])
            side = np.array([-way[1], way[0], 0.0])
            grid, tones = [], []

            for v in np.linspace(0, 1, 4):
                away, rise = reach * size * v * math.cos(lean * 0.9), size * (0.15 + v * math.sin(lean) * 0.9 + 0.12 * v * v)
                half = size * 0.42 * math.sin(math.pi * (0.12 + 0.75 * v))
                grid.append([at + way * (away + 0.03 * size * abs(u)) + side * half * u + UP * (rise + size * 0.16 * u * u + 0.02 * math.sin(u * 9 + number)) for u in (-1, -0.4, 0.4, 1)])
                tones.append([mesh.tone(greens[ring % len(greens)], 0.05) * (0.75 + 0.35 * v + (0.12 if abs(u) < 0.5 else 0)) for u in (-1, -0.4, 0.4, 1)])

            mesh.sheet("leaf", np.array(grid), np.clip(np.array(tones), 0, 1))


def blades(mesh: Mesh, at, count: int, tall: float, wide: float, colors: list, spread: float = 0.5) -> None:
    """Leeks, onions, reeds: long blades that bow outward."""
    at = np.asarray(at, dtype=float)

    for number in range(count):
        angle = math.tau * number / count + mesh.random.uniform(-0.4, 0.4)
        way = np.array([math.cos(angle), math.sin(angle), 0.0])
        side = np.array([-way[1], way[0], 0.0])
        high, bow = tall * mesh.random.uniform(0.75, 1.1), spread * mesh.random.uniform(0.6, 1.2)
        color = mesh.tone(mesh.random.choice(colors), 0.1)
        grid = [[at + way * (0.015 + bow * tall * v * v) + side * wide * edge * (1.0 - v * 0.92) + UP * high * (v - 0.25 * bow * v * v) for edge in (-0.5, 0.5)] for v in np.linspace(0, 1, 4)]
        mesh.sheet("leaf", np.array(grid), np.array([[np.clip(color * shade, 0, 1)] * 2 for shade in (0.6, 0.85, 1.0, 1.1)]))


def pumpkin(mesh: Mesh, at, size: float = 0.17, color=srgb("E08A2E")) -> None:
    grid, tones = [], []

    for v in np.linspace(0.02, 0.98, 8):
        ring, shade = [], []

        for angle in np.linspace(0, math.tau, 25):
            rib = 0.88 + 0.12 * abs(math.cos(angle * 4))
            reach = math.sin(math.pi * v) ** 0.7 * size * rib
            ring.append(np.asarray(at) + (math.cos(angle) * reach, math.sin(angle) * reach, size * (0.78 - 0.78 * math.cos(math.pi * v) - (0.18 if v > 0.9 else 0.0))))
            shade.append(np.clip(color * (0.45 + 0.6 * rib), 0, 1))

        grid.append(ring)
        tones.append(shade)

    mesh.sheet("ware", np.array(grid), np.array(tones))
    top = np.asarray(at) + UP * size * 1.4
    mesh.tube("wood", [top, top + (0.01, 0, 0.05), top + (0.04, 0.01, 0.085)], 0.016, srgb("7C8A4A"), 5)


def flowers(mesh: Mesh, at, size: tuple, colors: list, count: int = 30, greens: list = GREENS) -> None:
    mesh.leaves(at, size, count, greens, 0.1)
    mesh.leaves(np.asarray(at) + (0, 0, size[2] * 0.35), (size[0] * 1.02, size[1] * 1.02, size[2]), count // 2, colors, 0.075, 0.1)


def climber(mesh: Mesh, points: list, count: int, colors: list = GREENS, leaf: float = 0.1) -> None:
    """Leaves along a stem that goes through the points."""
    mesh.tube("wood", points, 0.009, srgb("6E7A45"), 4)

    for spot in np.linspace(0, len(points) - 1.001, count):
        first = int(spot)
        middle = np.asarray(points[first]) + (np.asarray(points[first + 1]) - points[first]) * (spot - first)
        mesh.leaves(middle, (0.09, 0.09, 0.08), 4, colors, leaf)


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
