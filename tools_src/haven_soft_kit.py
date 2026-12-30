"""Cloth and plants for the back streets of Glasshaven: washing lines, sacks, vegetables and flowers (the hard goods are
in haven_prop_kit.py)."""

import math

import numpy as np

from haven_house import GREENS, UP
from haven_mesh import Mesh, smooth_step, srgb, unit
from haven_prop_kit import FRESH_WOOD, LINEN, ROPE, SACKING, WASHING, disc_of, hoop, put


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


def heap(mesh: Mesh, radius: float, tall: float, colors: list) -> None:
    """Wrung clothes thrown one over the other: crumpled layers, each its own colour."""
    for number, color in enumerate(colors):
        share = number / len(colors)
        phase, reach = mesh.random.uniform(0, 6), radius * (1.0 - 0.42 * share)
        middle = np.array([mesh.random.uniform(-0.2, 0.2), mesh.random.uniform(-0.2, 0.2), 0.0]) * radius
        tint, grid, tones = mesh.tone(color, 0.06), [], []

        for ring in np.linspace(0.0, 1.0, 7):
            spots, shades = [], []

            for angle in np.linspace(0, math.tau, 19):
                fold = math.sin(angle * 5 + phase + ring * 4) * 0.5 + math.sin(angle * 9 - phase * 2 + ring * 7) * 0.3
                away = reach * ring * (1.0 + 0.13 * fold * ring)
                rise = tall * (share + 0.42 * math.cos(ring * math.pi * 0.5) ** 0.8) + 0.055 * radius / 0.25 * fold * (0.35 + ring * 0.6)
                spots.append(middle + (math.cos(angle) * away, math.sin(angle) * away, rise))
                shades.append(np.clip(tint * (0.86 + 0.24 * fold - 0.18 * ring), 0, 1))

            grid.append(spots)
            tones.append(shades)

        mesh.sheet("fabric", np.array(grid), np.array(tones))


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
