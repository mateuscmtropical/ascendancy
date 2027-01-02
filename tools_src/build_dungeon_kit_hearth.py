"""The fires of the living armours' halls: art/dungeons/hearth_kit.glb.

  hall_brazier   three forged legs, a hammered bowl with a crown of points and a heap of coals in it
  hall_torch     an iron basket on an arm; the wall is at y = 0 and the torch leans out to -Y
  hall_fire      the watch-fire of the way in: a bowl on its pillar, logs burning across it
  hall_candles   wax that has run down and pooled, with a flame on each wick that is still lit

The owner (31/12): "algumas coisas ainda tem o 3D ruim de dentro da dungeon, tipo esqueletos e lava". The embers of the
old pieces (dungeon_dressing.py) were flat orange facets, like a pool of lava in a bowl. Here every coal is a lump of
its own, and its colour is not a colour: red is how hot each point is, green the ash on it and blue the seed of the
lump, for art/shaders/hot_coals.gdshader, candle_wax.gdshader and candle_flame.gdshader. The flame itself is drawn by
the game (features/floor/hall_flames.gd).

Same rules as build_dungeon_kit.py: one node per piece, slots by name, -Y is Godot +Z, origin on the ground. References:
the braziers and the bonfires of Dark Souls and Elden Ring. Shapes and measures are the Claude's.

Usage: python tools_src/build_dungeon_kit_hearth.py   (bpy 5.2 wheel)
"""

import math
import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

from dungeon_bones import curve, joined, tube, turned, unit, vec  # noqa: E402
from dungeon_masonry import SINK, Piece, export_kit  # noqa: E402
from dungeon_remains import noise, write  # noqa: E402

GOLDEN = math.pi * (3.0 - math.sqrt(5.0))
UP = vec(0, 0, 1)
COAL_FACES = 9  # planes that break each lump
CRUMB = 0.04  # lumps smaller than this need fewer faces


# ---------- iron ----------


def spun(profile: list, sides: int, dents: float = 0.0, seed: float = 0.0) -> tuple:
    """Turned about the upright axis from (radius, height), the outside going up and then the inside going down; dents:
    how far the hammer left it out of round."""
    around = math.tau * np.arange(sides) / sides
    points = []

    for radius, height in profile:
        ring = np.stack([radius * np.cos(around), radius * np.sin(around), np.full(sides, height)], 1)
        points.append(ring * (1.0 + dents * (noise(ring + seed, 0.06) - 0.5)[:, None] * (1, 1, 0)))

    rows = len(profile) - 1
    faces = [(r * sides + s, r * sides + (s + 1) % sides, (r + 1) * sides + (s + 1) % sides, (r + 1) * sides + s) for r in range(rows) for s in range(sides)]

    return np.concatenate(points), faces, np.zeros(len(points) * sides)


def hoop(radius: float, height: float, thick: float, sides: int = 28, tall: float = None) -> tuple:
    """A band bent into a ring."""
    tall = thick if tall is None else tall

    return spun([(radius - thick, height - tall), (radius + thick, height - tall), (radius + thick, height + tall), (radius - thick, height + tall), (radius - thick, height - tall)], sides)


def spike(foot, tip, wide: float, deep: float, out) -> tuple:
    """A point of sheet iron: four faces from its foot to its tip, widest a third of the way up."""
    foot, tip = np.asarray(foot, float), np.asarray(tip, float)
    across, out = unit(np.cross(UP, out)), unit(np.asarray(out, float))
    waist = foot + (tip - foot) * 0.34
    rings = [[spot + across * wide * size, spot + out * deep, spot - across * wide * size, spot - out * deep] for spot, size in ((foot, 0.55), (waist, 1.0))]
    points = np.array([*rings[0], *rings[1], tip])
    faces = [(s, (s + 1) % 4, (s + 1) % 4 + 4, s + 4) for s in range(4)] + [(s + 4, (s + 1) % 4 + 4, 8) for s in range(4)]

    return points, faces, np.zeros(9)


def round_about(shape: tuple, turn: float) -> tuple:
    return shape[0] @ turned(0.0, 0.0, turn).T, shape[1], shape[2]


def forge(piece: Piece, shape: tuple, smooth: bool = False, soot: float = None, slot: str = "iron") -> None:
    """Iron, black with soot above that height."""
    points = shape[0]
    hues = 0.74 + 0.42 * noise(points, 0.07)

    if soot is not None:
        hues = hues * (1.0 - 0.6 * np.clip((points[:, 2] - soot) / 0.12, 0.0, 1.0))

    write(piece, slot, points, shape[1], np.repeat(hues[:, None], 3, 1), smooth)


# ---------- what burns ----------


def _balls() -> tuple:
    """An icosahedron, for the small lumps, and the same split once (80 faces), for the others."""
    golden = (1.0 + math.sqrt(5.0)) / 2.0
    points = [unit(one) for one in [(-1, golden, 0), (1, golden, 0), (-1, -golden, 0), (1, -golden, 0), (0, -1, golden), (0, 1, golden), (0, -1, -golden), (0, 1, -golden), (golden, 0, -1), (golden, 0, 1), (-golden, 0, -1), (-golden, 0, 1)]]
    coarse = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    middles, faces = {}, []

    def between(one: int, two: int) -> int:
        key = (min(one, two), max(one, two))
        if key not in middles:
            middles[key] = len(points)
            points.append(unit(points[one] + points[two]))
        return middles[key]

    for a, b, c in coarse:
        ab, bc, ca = between(a, b), between(b, c), between(c, a)
        faces += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]

    return (np.array(points[:12]), coarse), (np.array(points), faces)


SMALL_BALL, BALL = _balls()


def lump(random, size: float) -> tuple:
    """A piece of charcoal: a ball with flat faces broken out of it, longer than it is high."""
    ball, sides = SMALL_BALL if size < CRUMB else BALL
    ways = random.normal(0.0, 1.0, (COAL_FACES, 3))
    ways /= np.linalg.norm(ways, axis=1, keepdims=True)
    reach = np.maximum(ball @ ways.T, 1e-3)
    points = ball * np.minimum(1.0, (random.uniform(0.52, 0.86, COAL_FACES) / reach).min(1))[:, None]

    return points * size * np.array((1.35, 1.0, 0.85)) * random.uniform(0.85, 1.15, 3), sides


def normals(points: np.ndarray, faces: list) -> np.ndarray:
    total = np.zeros_like(points)

    for side in faces:
        way = np.cross(points[side[1]] - points[side[0]], points[side[2]] - points[side[0]])
        for index in side:
            total[index] += way

    return total / np.maximum(np.linalg.norm(total, axis=1, keepdims=True), 1e-12)


def coals(piece: Piece, random, spots: list, top) -> None:
    """A lump at each (place, size). top(x, y): how high the heap goes there; the deeper a point is in it, the hotter,
    and what looks up from the top of it is grey with ash."""
    for place, size in spots:
        points, faces = lump(random, size)
        points = points @ turned(*random.uniform(-35.0, 35.0, 2), random.uniform(0.0, 360.0)).T + place
        ways = normals(points, faces)
        deep = np.clip((top(points[:, 0], points[:, 1]) - points[:, 2]) / (size * 1.5), 0.0, 1.0)
        heat = np.clip(deep * 0.95 - 0.28 * np.clip(ways[:, 2], 0.0, 1.0) + random.uniform(-0.12, 0.2), 0.0, 1.0)
        ash = np.clip(ways[:, 2], 0.0, 1.0) * random.uniform(0.15, 1.0) * (1.0 - 0.7 * heat)
        write(piece, "coals", points, faces, np.stack([heat, ash, np.full(len(points), random.random())], 1), False)


def heap(random, count: int, radius: float, base: float, high: float, sizes: tuple) -> tuple:
    """Places for a round heap of `count` lumps, evenly spread, and the height of its top over (x, y)."""
    def top(x, y):
        return base + high * np.clip(1.0 - (x * x + y * y) / radius**2, 0.0, 1.0) + sizes[1] * 0.7

    spots = []

    for index in range(count):
        away, turn = radius * 0.9 * math.sqrt((index + 0.5) / count), index * GOLDEN + random.uniform(-0.3, 0.3)
        x, y = away * math.cos(turn), away * math.sin(turn)
        spots.append((vec(x, y, top(x, y) - sizes[1] * random.uniform(0.7, 1.25)), random.uniform(*sizes)))

    return spots, top


def crumbs(random, count: int, radius: float, base: float, high: float) -> list:
    """The small ones that fell between the others."""
    ways = [(radius * math.sqrt(random.random()), random.uniform(0.0, math.tau)) for _ in range(count)]

    return [(vec(away * math.cos(turn), away * math.sin(turn), base + high * (1.0 - (away / radius) ** 2)), random.uniform(0.020, 0.036)) for away, turn in ways]


def bed(piece: Piece, random, radius: float, base: float, high: float) -> None:
    """The ash and the glow the lumps lie in."""
    away, sides = np.linspace(0.0, 1.0, 6), 20
    points = np.array([(radius * r * math.cos(math.tau * s / sides), radius * r * math.sin(math.tau * s / sides), base + high * (1.0 - r * r) + random.uniform(-0.008, 0.008)) for r in away for s in range(sides)])
    faces = [(r * sides + s, (r + 1) * sides + s, (r + 1) * sides + (s + 1) % sides, r * sides + (s + 1) % sides) for r in range(1, 5) for s in range(sides)]
    faces += [(0, sides + s, sides + (s + 1) % sides) for s in range(sides)]
    share = np.repeat(away, sides)
    hues = np.stack([0.62 - 0.27 * share, 0.10 + 0.35 * share, np.full(len(points), 0.37)], 1)
    write(piece, "coals", points, faces, hues, True)


def log(piece: Piece, random, start, end, thick: float, hot_from: float, hot_to: float) -> None:
    """A log burnt through between those shares of its length: cracked there, and hot where it looks down."""
    path = curve([start, (np.asarray(start) * 0.5 + np.asarray(end) * 0.5) + random.uniform(-0.02, 0.02, 3), end], 13)
    share = np.linspace(0.0, 1.0, 13)
    burnt = np.clip(np.minimum(share - hot_from, hot_to - share) / 0.12, 0.0, 1.0)
    points, faces, _ = tube(path, thick * (1.0 - 0.24 * burnt + random.uniform(-0.05, 0.05, 13)), 9)
    shares = np.append(np.repeat(share, 9), (0.0, 1.0))
    burns = np.append(np.repeat(burnt, 9), (0.0, 0.0))
    middle = np.stack([np.interp(shares, share, path[:, axis]) for axis in range(3)], 1)
    points = middle + (points - middle) * (0.86 + 0.28 * noise(points * (1, 1, 1.4), 0.028))[:, None]
    ways = normals(points, [side[:3] for side in faces])
    heat = np.clip(burns * (0.42 - 0.5 * ways[:, 2]) + random.uniform(-0.05, 0.05), 0.0, 1.0)
    ash = np.clip(ways[:, 2] * 1.1, 0.0, 1.0) * burns * 0.9
    write(piece, "coals", points, faces, np.stack([heat, ash, np.full(len(points), random.random())], 1), True)


# ---------- candles ----------


def candle(piece: Piece, random, place, radius: float, high: float, is_lit: bool) -> None:
    """Wax that ran down its side in a few runs, hollow at the top, with its wick; the colour is (glow, shade, seed)."""
    sides, seed = 12, random.random()
    around = math.tau * np.arange(sides) / sides
    levels = np.append(np.linspace(0.0, 0.8, 7), (0.9, 0.97, 1.0))
    runs = [(random.uniform(0.0, math.tau), random.uniform(0.24, 0.42), random.uniform(0.25, 1.0), random.uniform(0.10, 0.24)) for _ in range(5)]
    lip = 1.0 + 0.06 * np.sin(around * 2.0 + seed * 9.0) * min(0.12 / high, 1.0)
    points, glows, shades = [], [], []

    for level in levels:
        out = np.ones(sides)
        for turn, wide, long, more in runs:
            near = np.exp(-(((around - turn + math.pi) % math.tau - math.pi) / wide) ** 2)
            fall = 1.0 - level
            out += near * more * np.clip((long - fall) / 0.10, 0.0, 1.0) * (1.0 + 0.9 * math.exp(-(((long - fall) - 0.07) / 0.06) ** 2))
        foot = 1.0 + 0.35 * math.exp(-level * high / 0.014)
        rim = 0.93 if level == 1.0 else 1.0
        points.append(np.stack([np.cos(around) * radius * out * foot * rim, np.sin(around) * radius * out * foot * rim, level * high * (lip if level > 0.85 else np.ones(sides))], 1))
        depth = (1.0 - level) * high
        glows.append(np.full(sides, (0.9 * math.exp(-depth / 0.030) + 0.20 * math.exp(-depth / 0.11)) if is_lit else 0.0))
        shades.append(np.clip(0.60 + 0.34 * level + 0.55 * (out - 1.0), 0.0, 1.0))

    for share, sink, glow in ((0.72, 0.006, 1.0), (0.30, 0.014, 0.85)):
        points.append(np.stack([np.cos(around) * radius * share, np.sin(around) * radius * share, np.full(sides, high - sink)], 1))
        glows.append(np.full(sides, glow if is_lit else 0.0))
        shades.append(np.full(sides, 0.95))

    rows = len(points) - 1
    points, glow, shade = np.concatenate(points), np.concatenate(glows), np.concatenate(shades)
    faces = [(r * sides + s, r * sides + (s + 1) % sides, (r + 1) * sides + (s + 1) % sides, (r + 1) * sides + s) for r in range(rows) for s in range(sides)]
    faces.append(tuple(rows * sides + s for s in range(sides)))
    write(piece, "wax", points + place, faces, np.stack([glow, shade, np.full(len(points), seed)], 1), True)

    bend = random.uniform(-0.006, 0.006, 2)
    wick = tube([vec(0, 0, high - 0.016), vec(0, 0, high), vec(*bend, high + 0.016)], [0.0035, 0.0032, 0.0026], 5, (0, 1, 0))
    tips = np.clip((wick[0][:, 2] - high - 0.006) / 0.008, 0.0, 1.0) * (1.0 if is_lit else 0.0)
    write(piece, "wax", wick[0] + place, wick[1], np.stack([tips, np.full(len(tips), 0.06), np.full(len(tips), seed)], 1), True)

    if is_lit:
        candle_flame(piece, np.asarray(place) + vec(*bend, high + 0.006), 0.085 + 0.03 * random.random(), seed)


def candle_flame(piece: Piece, foot: np.ndarray, high: float, seed: float) -> None:
    """A drop of fire; the colour is (share of its height, 0, seed)."""
    shares = np.array([0.0, 0.06, 0.16, 0.28, 0.42, 0.58, 0.74, 0.88, 1.0])
    wide = np.array([0.02, 0.55, 0.86, 1.0, 0.94, 0.72, 0.45, 0.20, 0.01]) * high * 0.155
    sides = 8
    around = math.tau * np.arange(sides) / sides
    points = np.concatenate([np.stack([np.cos(around) * w, np.sin(around) * w, np.full(sides, s * high)], 1) for s, w in zip(shares, wide)])
    faces = [(r * sides + s, r * sides + (s + 1) % sides, (r + 1) * sides + (s + 1) % sides, (r + 1) * sides + s) for r in range(len(shares) - 1) for s in range(sides)]
    hues = np.stack([np.repeat(shares, sides), np.zeros(len(points)), np.full(len(points), seed)], 1)
    write(piece, "candle_flame", points + foot, faces, hues, True)


def pool(piece: Piece, random, spots: list) -> None:
    """The wax on the floor round the feet of the candles: one puddle with a rounded edge."""
    sides, rows = 44, np.array([0.0, 0.45, 0.80, 0.95, 1.0])
    around = math.tau * np.arange(sides) / sides
    ways = np.stack([np.cos(around), np.sin(around)], 1)
    far = np.array([max((way @ spot + math.sqrt(max(reach**2 - (way[0] * spot[1] - way[1] * spot[0]) ** 2, 0.0)) if abs(way[0] * spot[1] - way[1] * spot[0]) < reach else 0.0) for spot, reach in spots) for way in ways])
    far = np.maximum(far, 0.16)

    for _ in range(6):
        far = (np.roll(far, 1) + far * 2.0 + np.roll(far, -1)) / 4.0

    far = far * (1.0 + 0.07 * np.sin(around * 7.0) * np.sin(around * 3.0 + 1.0))
    high = 0.016 * np.sqrt(1.0 - rows**2 * 0.999)
    points = np.concatenate([np.column_stack([ways * (far * row)[:, None], np.full(sides, rise)]) for row, rise in zip(rows, high)])
    faces = [(r * sides + s, (r + 1) * sides + s, (r + 1) * sides + (s + 1) % sides, r * sides + (s + 1) % sides) for r in range(1, len(rows) - 1) for s in range(sides)]
    faces += [(0, sides + s, sides + (s + 1) % sides) for s in range(sides)]
    shade = np.repeat([0.72, 0.70, 0.66, 0.60, 0.50], sides)
    write(piece, "wax", points, faces, np.stack([np.full(len(points), 0.03), shade, np.full(len(points), 0.5)], 1), True)


# ---------- the pieces ----------


def brazier(piece: Piece) -> None:
    random = np.random.default_rng(5)
    leg = curve([(0.50, 0, 0.035), (0.455, 0, 0.012), (0.40, 0, 0.055), (0.27, 0, 0.30), (0.165, 0, 0.52), (0.205, 0, 0.74), (0.34, 0, 0.90), (0.475, 0, 1.02), (0.545, 0, 1.15), (0.585, 0, 1.17), (0.590, 0, 1.13)], 30)
    wide = np.interp(np.linspace(0, 1, 30), [0.0, 0.06, 0.5, 0.9, 1.0], [0.026, 0.040, 0.032, 0.026, 0.016])
    blade = tube(leg, np.stack([wide, wide * 0.72], 1), 4, (0, 1, 0))

    for index in range(3):
        forge(piece, round_about(blade, 120.0 * index + 30.0), soot=1.05)

    forge(piece, hoop(0.190, 0.53, 0.017, 24, 0.034))
    forge(piece, hoop(0.300, 0.245, 0.014, 24, 0.018))
    bowl = [(0.02, 0.765), (0.10, 0.770), (0.22, 0.800), (0.33, 0.862), (0.415, 0.945), (0.462, 1.030), (0.470, 1.040), (0.486, 1.045), (0.492, 1.085), (0.480, 1.092), (0.500, 1.120), (0.514, 1.138), (0.508, 1.154), (0.488, 1.154), (0.470, 1.130), (0.440, 1.050), (0.370, 0.965)]
    forge(piece, spun(bowl, 36, 0.05), True, 1.06)
    forge(piece, spun([(0.0, 0.70), (0.030, 0.705), (0.044, 0.730), (0.030, 0.755), (0.022, 0.775)], 12), True)

    for index in range(12):
        turn, tall = math.tau * index / 12 + 0.26, 0.145 if index % 2 == 0 else 0.085
        out = vec(math.cos(turn), math.sin(turn), 0)
        forge(piece, spike(out * 0.500 + UP * 1.135, out * (0.500 + tall * 0.36) + UP * (1.135 + tall), 0.036 if index % 2 == 0 else 0.026, 0.008, out), soot=1.13)

    bed(piece, random, 0.445, 1.040, 0.05)
    spots, top = heap(random, 60, 0.450, 1.050, 0.135, (0.052, 0.086))
    coals(piece, random, spots + crumbs(random, 46, 0.43, 1.062, 0.05), top)
    piece.solid((-0.42, -0.42, 0.0), (0.42, 0.42, 1.2))


def torch(piece: Piece) -> None:
    random = np.random.default_rng(9)
    plate = [(0.0, -0.33), (0.042, -0.235), (0.060, -0.20), (0.060, 0.135), (0.042, 0.17), (0.0, 0.265), (-0.042, 0.17), (-0.060, 0.135), (-0.060, -0.20), (-0.042, -0.235)]
    piece.prism("iron", plate, -0.022, 0.03, "Y", 0.85)

    for height in (-0.145, 0.085):
        forge(piece, (spun([(0.0, -0.002), (0.017, 0.0), (0.014, 0.009), (0.0, 0.013)], 8)[0] @ turned(90.0).T + vec(0, -0.022, height), *spun([(0.0, 0.0), (0.017, 0.0), (0.014, 0.009), (0.0, 0.013)], 8)[1:]), True)

    arm = curve([(0, -0.02, -0.10), (0, -0.10, -0.125), (0, -0.23, -0.10), (0, -0.325, -0.03), (0, -0.36, 0.07), (0, -0.36, 0.145)], 16)
    forge(piece, tube(arm, np.linspace(0.019, 0.015, 16), 4, (1, 0, 0)))
    brace = curve([(0, -0.02, 0.05), (0, -0.09, 0.075), (0, -0.20, 0.045), (0, -0.285, -0.055), (0, -0.262, -0.075), (0, -0.245, -0.058)], 16)
    forge(piece, tube(brace, np.linspace(0.011, 0.007, 16), 4, (1, 0, 0)))
    middle = vec(0, -0.36, 0)

    def set_out(shape: tuple) -> tuple:
        return shape[0] + middle, shape[1], shape[2]

    forge(piece, set_out(spun([(0.0, 0.115), (0.026, 0.118), (0.040, 0.135), (0.066, 0.165), (0.082, 0.205), (0.072, 0.205), (0.050, 0.175), (0.0, 0.165)], 14, 0.04)), True, 0.2)

    for index in range(7):
        turn = 360.0 * index / 7
        bar = curve([(0.070, 0, 0.19), (0.094, 0, 0.27), (0.112, 0, 0.37), (0.132, 0, 0.455), (0.158, 0, 0.490)], 9)
        forge(piece, set_out(round_about(tube(bar, np.linspace(0.0095, 0.005, 9), 4, (0, 1, 0)), turn)), soot=0.3)

    forge(piece, set_out(hoop(0.101, 0.300, 0.006, 21, 0.011)), soot=0.2)
    forge(piece, set_out(hoop(0.129, 0.432, 0.006, 21, 0.011)), soot=0.3)
    rows = [(0.050, 0.235, 5, 0.046), (0.062, 0.300, 6, 0.046), (0.072, 0.365, 7, 0.047), (0.060, 0.425, 6, 0.045), (0.016, 0.455, 2, 0.044)]
    spots = [(vec(math.cos(index * math.tau / count + high * 9.0) * away, math.sin(index * math.tau / count + high * 9.0) * away - 0.36, high + random.uniform(-0.01, 0.01)), size * random.uniform(0.85, 1.1)) for away, high, count, size in rows for index in range(count)]
    coals(piece, random, spots, lambda x, y: 0.50 - 1.6 * (x * x + (y + 0.36) ** 2) ** 0.5)


def watch_fire(piece: Piece) -> None:
    random = np.random.default_rng(14)
    piece.span("trim", (-0.6, -0.6, SINK), (0.6, 0.6, 0.20), 0.05)
    piece.span("trim", (-0.5, -0.5, 0.20), (0.5, 0.5, 0.32), 0.05, 0.9)
    piece.lathe("ashlar", [(0.40, 0.30), (0.335, 0.38), (0.30, 0.46), (0.285, 1.05), (0.30, 1.10), (0.37, 1.20), (0.39, 1.27)], 12)
    forge(piece, hoop(0.298, 0.78, 0.012, 24, 0.035))
    bowl = [(0.02, 1.262), (0.20, 1.268), (0.40, 1.318), (0.56, 1.412), (0.665, 1.535), (0.706, 1.630), (0.716, 1.640), (0.735, 1.646), (0.742, 1.690), (0.728, 1.698), (0.742, 1.724), (0.756, 1.742), (0.750, 1.760), (0.728, 1.760), (0.706, 1.735), (0.670, 1.640), (0.560, 1.520)]
    forge(piece, spun(bowl, 44, 0.04), True, 1.66)

    for index in range(4):
        strut = curve([(0.300, 0, 0.80), (0.345, 0, 1.00), (0.50, 0, 1.26), (0.690, 0, 1.50), (0.775, 0, 1.69), (0.812, 0, 1.725), (0.826, 0, 1.690)], 20)
        wide = np.linspace(0.024, 0.013, 20)
        forge(piece, round_about(tube(strut, np.stack([wide, wide * 0.7], 1), 4, (0, 1, 0)), 90.0 * index + 45.0), soot=1.6)

    for index in range(16):
        turn, tall = math.tau * (index + 0.5) / 16, 0.17 if index % 2 == 0 else 0.095
        out = vec(math.cos(turn), math.sin(turn), 0)
        forge(piece, spike(out * 0.742 + UP * 1.740, out * (0.742 + tall * 0.34) + UP * (1.740 + tall), 0.042 if index % 2 == 0 else 0.030, 0.009, out), soot=1.72)

    bed(piece, random, 0.66, 1.620, 0.05)
    spots, top = heap(random, 76, 0.665, 1.632, 0.11, (0.056, 0.096))
    coals(piece, random, spots + crumbs(random, 60, 0.64, 1.642, 0.05), top)

    log(piece, random, vec(-0.84, -0.20, 1.790), vec(0.62, 0.20, 1.800), 0.074, 0.14, 0.95)
    log(piece, random, vec(0.40, -0.76, 1.790), vec(-0.22, 0.60, 1.815), 0.068, 0.16, 0.95)

    for turn, away, past, high, thick in ((18.0, 0.66, 0.16, 2.115, 0.058), (104.0, 0.70, 0.10, 2.090, 0.052), (166.0, 0.62, 0.20, 2.150, 0.050), (236.0, 0.68, 0.12, 2.120, 0.056), (322.0, 0.64, 0.15, 2.060, 0.050)):
        way = vec(math.cos(math.radians(turn)), math.sin(math.radians(turn)), 0)
        log(piece, random, way * away + UP * 1.760, -way * past + UP * high, thick, 0.10, 0.90)

    piece.solid((-0.6, -0.6, 0.0), (0.6, 0.6, 0.3))
    piece.ring_solid(0.72, 0.3, 1.75, 8)


def candles(piece: Piece) -> None:
    random = np.random.default_rng(31)
    standing = [
        (-0.055, 0.035, 0.050, 0.345, True), (0.075, 0.090, 0.040, 0.235, True), (0.030, -0.075, 0.044, 0.165, True), (-0.165, -0.060, 0.038, 0.205, True), (-0.150, 0.130, 0.042, 0.120, True),
        (0.185, -0.020, 0.036, 0.130, True), (0.285, 0.115, 0.040, 0.180, True), (-0.290, 0.040, 0.036, 0.085, True), (0.150, -0.170, 0.034, 0.060, False), (-0.060, -0.190, 0.038, 0.090, True), (0.020, 0.195, 0.036, 0.050, False),
    ]
    pool(piece, random, [(vec(x, y), radius + 0.055) for x, y, radius, _, _ in standing])

    for x, y, radius, high, is_lit in standing:
        candle(piece, random, vec(x, y, 0.008), radius, high, is_lit)


PIECES = {"hall_brazier": brazier, "hall_torch": torch, "hall_fire": watch_fire, "hall_candles": candles}


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for piece_name, build in PIECES.items():
        shaped = Piece(piece_name)
        build(shaped)
        shaped.finish(slots, 0.0)

    export_kit("hearth_kit.glb")
