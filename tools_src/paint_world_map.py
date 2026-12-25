"""Paint the first floor's map as an ink and wash drawing on parchment: art/map/floor1.webp.

The land comes from tools_src/world_map_data.gd (heights, forest, mountains, water, roads, places); this file only
draws it. Names are written by the game (features/map/world_map_screen.gd), and only once a place is found.

    godot --headless --path . -s tools_src/world_map_data.gd -- --out=<folder>
    python3 tools_src/paint_world_map.py <folder> art/map/floor1.webp
"""

import json
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

SIZE = 4096
FINE = 2  # the ink is drawn this many times larger and brought down
INK = (62, 42, 24)
PAPER = np.array([236, 219, 178], np.float32)
MEADOW = np.array([205, 207, 141], np.float32)
WOOD = np.array([152, 172, 108], np.float32)
STONE = np.array([205, 186, 152], np.float32)
SNOW = np.array([240, 236, 226], np.float32)
WATER = np.array([126, 170, 178], np.float32)
DEEP = np.array([88, 138, 156], np.float32)
ROOFS = ((184, 82, 56), (201, 122, 62), (96, 112, 140), (160, 66, 58), (120, 134, 92))
WALLS = (243, 232, 205)

rng = random.Random(1201)
noise_rng = np.random.default_rng(1201)


def spots_of(points) -> np.ndarray:
    """World metres (x, z) to pixels of the fine canvas."""
    return (np.asarray(points, np.float64) + 5000.0) / 10000.0 * SIZE * FINE


def noise(cells: int) -> np.ndarray:
    field = Image.fromarray(noise_rng.random((cells, cells)).astype(np.float32))

    return np.asarray(field.resize((SIZE, SIZE), Image.BICUBIC))


def stretched(field: np.ndarray, order=Image.BICUBIC) -> np.ndarray:
    return np.asarray(Image.fromarray(field.astype(np.float32)).resize((SIZE, SIZE), order))


def mix(low, high, share: np.ndarray) -> np.ndarray:
    share = np.clip(share, 0.0, 1.0)[..., None]

    return low * (1.0 - share) + high * share


def smooth(low: float, high: float, field: np.ndarray) -> np.ndarray:
    share = np.clip((field - low) / (high - low), 0.0, 1.0)

    return share * share * (3.0 - 2.0 * share)


class Land:
    def __init__(self, folder: Path) -> None:
        self.plan = json.loads((folder / "plan.json").read_text(encoding="utf-8"))
        side, wet = self.plan["side"], self.plan["water_side"]
        shares = np.fromfile(folder / "shares.u8", np.uint8).reshape(side, side, 2).astype(np.float32) / 255.0
        self.height = np.fromfile(folder / "height.f32", np.float32).reshape(side, side)
        self.forest = shares[..., 0]
        self.mountain = np.clip(shares[..., 1] * 1.6, 0.0, 1.0)
        water = np.fromfile(folder / "water.u8", np.uint8).reshape(wet, wet).astype(np.float32) / 255.0
        self.water = stretched(ndimage.gaussian_filter(water, 0.9)) > 0.2
        self.from_water = ndimage.distance_transform_edt(~self.water)
        self.in_water = ndimage.distance_transform_edt(self.water)
        self.kept = np.zeros((SIZE, SIZE), bool)  # roads and places: nothing grows on them

    def at(self, field: np.ndarray, x: float, y: float) -> float:
        side = field.shape[0]

        return float(field[min(int(y / SIZE * side), side - 1), min(int(x / SIZE * side), side - 1)])

    def keep(self, points: np.ndarray, reach: float) -> None:
        image = Image.fromarray(self.kept.astype(np.uint8))
        draw = ImageDraw.Draw(image)
        flat = [tuple(point / FINE) for point in points]

        if len(flat) > 1:
            draw.line(flat, fill=1, width=round(reach * 2), joint="curve")

        for x, y in flat[:: max(1, len(flat) // 200)]:
            draw.ellipse((x - reach, y - reach, x + reach, y + reach), fill=1)

        self.kept = np.asarray(image).astype(bool)


def wash(land: Land) -> np.ndarray:
    """The colour under the ink: paper, meadow, wood, stone, snow and water, blotted like watercolour."""
    blot = noise(24) * 0.35 + noise(90) * 0.35 + noise(400) * 0.3
    grain = noise(1400)
    forest = stretched(ndimage.gaussian_filter(land.forest, 2.2))
    stone = stretched(ndimage.gaussian_filter(land.mountain, 2.5))
    height = stretched(ndimage.gaussian_filter(land.height, 1.4))
    ground = mix(PAPER, MEADOW, 0.35 + 0.75 * blot)
    ground = mix(ground, WOOD, smooth(0.25, 0.75, forest + (blot - 0.5) * 0.5) * 0.85)
    ground = mix(ground, STONE, smooth(0.15, 0.7, stone + (blot - 0.5) * 0.4) * 0.95)
    ground = mix(ground, SNOW, smooth(150.0, 215.0, height + (blot - 0.5) * 50.0) * 0.9)
    south, east = np.gradient(height, 10000.0 / SIZE)
    shade = np.clip(-(east * -0.7 + south * -0.7), -0.8, 0.8)
    ground = ground * (1.0 + 0.16 * shade - 0.05 * np.abs(shade))[..., None]
    # Water: pale at the shore, with the tide lines of old charts running round it.
    away = land.in_water
    sea = mix(WATER, DEEP, smooth(4.0, 150.0, away) * 0.75 + (blot - 0.5) * 0.35)

    for number in range(6):
        ring = 9.0 + number * 9.0 + number * number * 2.2
        line = np.exp(-(((away - ring + (blot - 0.5) * 5.0) / 1.1) ** 2)) * (0.55 - number * 0.08)
        sea = mix(sea, np.array([226, 226, 204], np.float32), line)

    # A stream is too thin for an ink line on both banks: it gets a darker blue instead.
    broad = np.clip(ndimage.maximum_filter(away, 9) / 5.0, 0.0, 1.0) ** 2
    edge = np.exp(-((away - 1.0) ** 2) / 3.0) * land.water
    sea = mix(sea, np.array([70, 116, 134], np.float32), (1.0 - broad) * 0.8)
    sea = mix(sea, np.array(INK, np.float32), edge * 0.62 * broad)
    shore = smooth(16.0, 0.0, land.from_water)
    ground = mix(ground, np.array([222, 200, 146], np.float32), shore * 0.55)
    painted = np.where(land.water[..., None], sea, ground)

    return painted * (0.95 + 0.07 * grain + 0.05 * blot)[..., None]


def tint(color, share: float) -> tuple:
    return tuple(int(max(0, min(255, value * share))) for value in color)


class Pen:
    """Ink and flat colour on the fine canvas. Sizes are in pixels of the finished map."""

    def __init__(self) -> None:
        self.image = Image.new("RGBA", (SIZE * FINE, SIZE * FINE), (*INK, 0))
        self.draw = ImageDraw.Draw(self.image)
        self.at = (0.0, 0.0)
        self.scale = 1.0

    def points(self, shape) -> list:
        return [(self.at[0] + x * self.scale * FINE, self.at[1] + y * self.scale * FINE) for x, y in shape]

    def fill(self, shape, color, edge: float = 1.1) -> None:
        points = self.points(shape)
        self.draw.polygon(points, fill=(*color, 255))

        if edge:
            self.draw.line([*points, points[0], points[1]], fill=(*INK, 255), width=max(1, round(edge * FINE)), joint="curve")

    def line(self, shape, width: float = 1.0, color=INK, alpha: int = 255) -> None:
        self.draw.line(self.points(shape), fill=(*color, alpha), width=max(1, round(width * FINE)), joint="curve")

    def disc(self, x: float, y: float, reach: float, color, edge: float = 1.0) -> None:
        (left, top), (right, low) = self.points(((x - reach, y - reach), (x + reach, y + reach)))
        self.draw.ellipse((left, top, right, low), fill=(*color, 255), outline=(*INK, 255) if edge else None, width=max(1, round(edge * FINE)))

    def box(self, x: float, y: float, wide: float, tall: float, color, edge: float = 1.1) -> None:
        self.fill(((x - wide / 2, y), (x + wide / 2, y), (x + wide / 2, y - tall), (x - wide / 2, y - tall)), color, edge)


def peak(pen: Pen, size: float, snow: float) -> None:
    """A mountain as the old maps draw it: light flank, dark flank with hatching, a broken ridge between them."""
    tall, wide = size * rng.uniform(1.0, 1.25), size * rng.uniform(0.75, 0.95)
    lean = rng.uniform(-0.12, 0.12) * size
    top = (lean, -tall)
    left = [(-wide, 0.0), (-wide * 0.62, -tall * 0.36), (-wide * 0.45, -tall * 0.44), (-wide * 0.2, -tall * 0.8)]
    right = [(wide * 0.22, -tall * 0.74), (wide * 0.42, -tall * 0.5), (wide * 0.66, -tall * 0.3), (wide, 0.0)]
    ridge = [top, (lean + size * 0.1, -tall * 0.72), (lean - size * 0.06, -tall * 0.5), (lean + size * 0.12, -tall * 0.27), (lean + size * 0.02, 0.0)]
    light, dark = tint((232, 217, 186), rng.uniform(0.95, 1.03)), tint((176, 152, 122), rng.uniform(0.94, 1.05))
    pen.fill([*left, *ridge], light, 0)
    pen.fill([*ridge, *right[::-1]], dark, 0)

    if snow > 0.05:
        low = -tall * (1.0 - 0.5 * snow)
        cap = [top, (lean + size * 0.2, low * 0.98), (lean + size * 0.1, low * 0.9), (lean, low * 1.02), (lean - size * 0.1, low * 0.88), (lean - size * 0.22, low * 1.0)]
        pen.fill(cap, (250, 248, 242), 0)

    for number in range(4):
        share = 0.24 + number * 0.19
        start = (lean + size * 0.07 + wide * 0.8 * share * 0.45, -tall * (1.0 - share))
        pen.line((start, (start[0] + size * 0.1, start[1] + tall * 0.24)), 0.7, INK, 170)

    pen.line(ridge[:4], 0.8, INK, 190)
    pen.line([*left, top, *right], 1.35)


def hill(pen: Pen, size: float) -> None:
    arc = [(size * math.cos(turn), -size * 0.55 * math.sin(turn)) for turn in np.linspace(math.pi, 0.0, 12)]
    pen.line(arc, 0.9, INK, 200)
    pen.line([(size * 0.45, -size * 0.3), (size * 0.72, -size * 0.06)], 0.7, INK, 130)


def tree(pen: Pen, size: float, is_pine: bool) -> None:
    pen.line(((0.0, 0.0), (0.0, -size * 0.5)), 1.0)
    green = tint((118, 146, 84) if is_pine else (142, 164, 92), rng.uniform(0.88, 1.12))

    if is_pine:
        pen.fill(((-size * 0.42, -size * 0.28), (0.0, -size * 1.45), (size * 0.42, -size * 0.28)), green, 0.8)
        pen.line(((size * 0.08, -size * 1.0), (size * 0.22, -size * 0.42)), 0.7, INK, 140)

        return

    pen.disc(0.0, -size * 0.82, size * 0.48, green, 0.8)
    pen.line([(size * 0.1 + size * 0.24 * math.cos(turn), -size * 0.8 + size * 0.26 * math.sin(turn)) for turn in np.linspace(-0.6, 1.2, 6)], 0.7, INK, 140)


def house(pen: Pen, x: float, y: float, size: float, roof=None) -> None:
    roof = roof or rng.choice(ROOFS)
    wide, tall, deep = size, size * 0.6, size * 0.55
    pen.box(x, y, wide, tall, WALLS, 0.9)
    pen.fill(((x + wide / 2, y), (x + wide / 2 + deep, y - deep * 0.35), (x + wide / 2 + deep, y - deep * 0.35 - tall), (x + wide / 2, y - tall)), tint(WALLS, 0.82), 0.9)
    pen.fill(((x - wide / 2 - 0.6, y - tall), (x, y - tall - size * 0.62), (x + wide / 2 + 0.6, y - tall)), tint(WALLS, 0.97), 0.9)
    pen.fill(((x, y - tall - size * 0.62), (x + deep, y - tall - size * 0.62 - deep * 0.35), (x + wide / 2 + deep, y - tall - deep * 0.35), (x + wide / 2, y - tall)), roof, 0.9)
    pen.box(x, y, size * 0.2, size * 0.32, INK, 0)


def tower(pen: Pen, x: float, y: float, wide: float, tall: float, roof, stone=(222, 208, 180), point: float = 1.3) -> None:
    pen.box(x, y, wide, tall, stone, 1.0)
    pen.fill(((x + wide * 0.12, y), (x + wide / 2, y), (x + wide / 2, y - tall), (x + wide * 0.12, y - tall)), tint(stone, 0.8), 0)
    pen.line(((x - wide / 2, y), (x - wide / 2, y - tall), (x + wide / 2, y - tall), (x + wide / 2, y)), 1.0)
    pen.fill(((x - wide * 0.68, y - tall), (x, y - tall - wide * point), (x + wide * 0.68, y - tall)), roof, 1.0)
    pen.line(((x, y - tall * 0.7), (x, y - tall * 0.55)), 1.2)


def rampart(pen: Pen, wide: float, deep: float, is_front: bool, stone=(214, 198, 166)) -> None:
    """Half of a round city wall: the far half is drawn before the houses, the near half after them."""
    turns = np.linspace(0.0, math.pi, 25) if is_front else np.linspace(math.pi, math.tau, 25)
    rim = [(wide * math.cos(turn), deep * math.sin(turn)) for turn in turns]
    tall = 7.0
    pen.fill([*rim, *[(x, y - tall) for x, y in rim[::-1]]], stone if is_front else tint(stone, 0.85), 1.1)

    for x, y in rim[1:-1:2]:
        pen.box(x, y - tall, 2.6, 2.2, stone, 0.6)

    for x, y in rim[:: 6]:
        tower(pen, x, y + 1.0, 6.4, 12.0, (150, 84, 62), stone, 1.1)

    if is_front:
        pen.fill([(-3.6, deep), (-3.6, deep - 4.6), (-2.0, deep - 6.4), (2.0, deep - 6.4), (3.6, deep - 4.6), (3.6, deep)], INK, 0)


def city(pen: Pen, wide: float, deep: float, houses: int, middle, clear: float, roofs=ROOFS) -> None:
    rampart(pen, wide, deep, False)
    found = []

    for _ in range(houses * 30):
        turn, reach = rng.uniform(0, math.tau), math.sqrt(rng.random())
        spot = (wide * 0.86 * reach * math.cos(turn), deep * 0.8 * reach * math.sin(turn) + 1.0)

        if len(found) < houses and abs(spot[0]) + abs(spot[1]) * 1.6 > clear and all(math.dist(spot, other) > 8.4 for other in found):
            found.append(spot)

    is_middle_drawn = False

    for spot in sorted(found, key=lambda one: one[1]):
        if spot[1] > 2.0 and not is_middle_drawn:
            middle(pen)
            is_middle_drawn = True

        house(pen, *spot, rng.uniform(6.6, 8.6), rng.choice(roofs))

    if not is_middle_drawn:
        middle(pen)

    rampart(pen, wide, deep, True)


def glass_dome(pen: Pen) -> None:
    glass = (150, 200, 206)

    for x, tall in ((-13, 26), (13, 26)):
        tower(pen, x, 4, 6, tall, glass, (232, 226, 206), 2.0)

    pen.box(0, 6, 24, 13, (236, 226, 200))
    dome = [(12.5 * math.cos(turn), -7 - 17 * math.sin(turn)) for turn in np.linspace(0, math.pi, 17)]
    pen.fill(dome, glass)

    for share in (-0.55, 0.0, 0.55):
        pen.line([(12.5 * share * math.cos(turn), -7 - 17 * math.sin(turn)) for turn in np.linspace(0, math.pi / 2, 8)], 0.8)

    pen.line(((0, -24), (0, -33)), 1.2)
    pen.disc(0, -34, 2.0, (232, 178, 74))


def candle(pen: Pen) -> None:
    pen.fill(((-9, 5), (-6.0, -12), (-4.6, -40), (4.6, -40), (6.0, -12), (9, 5)), (244, 234, 208), 1.2)
    pen.fill(((2, 5), (1.6, -40), (4.6, -40), (6.0, -12), (9, 5)), (214, 196, 162), 0)

    for step in range(6):
        y = -2 - step * 6.4
        half = 7.2 - step * 0.55
        pen.line(((-half, y), (half, y - 3.4)), 0.9)
        pen.disc(-1.6, y - 1.6, 1.0, (232, 168, 66), 0)

    pen.box(0, -40, 11, 3, (214, 196, 162))
    flame = [(0, -60), (4.2, -51), (3.4, -45.5), (0, -43), (-3.4, -45.5), (-4.2, -51)]
    pen.fill(flame, (240, 176, 66))
    pen.fill([(x * 0.45, -44 + (y + 44) * 0.55) for x, y in flame], (252, 232, 160), 0)


def cathedral(pen: Pen) -> None:
    pen.box(3, 6, 20, 12, WALLS)
    pen.fill(((-7, -6), (-3, -14), (17, -14), (13, -6)), (96, 112, 140))
    tower(pen, -9, 6, 8, 24, (96, 112, 140), (236, 224, 196), 2.2)
    pen.disc(3, 0, 2.2, (150, 200, 206), 0.8)


def village(pen: Pen, mark) -> None:
    for x, y in ((-15, -5), (2, -9), (15, -4), (-9, 7), (9, 8)):
        house(pen, x, y, rng.uniform(8.0, 9.6))

    mark(pen)


def windmill(pen: Pen) -> None:
    pen.at = (pen.at[0] + 34 * FINE * pen.scale, pen.at[1] - 12 * FINE * pen.scale)
    pen.fill(((-5, 6), (-3.4, -13), (3.4, -13), (5, 6)), WALLS)
    pen.fill(((-4.4, -13), (0, -19), (4.4, -13)), (160, 66, 58))

    for turn in (0.5, 0.5 + math.pi / 2, 0.5 + math.pi, 0.5 + math.pi * 1.5):
        tip = (15 * math.cos(turn), -13 + 15 * math.sin(turn))
        aside = (3.2 * math.cos(turn + math.pi / 2), 3.2 * math.sin(turn + math.pi / 2))
        pen.fill(((0, -13), tip, (tip[0] + aside[0], tip[1] + aside[1]), (aside[0] * 0.6, -13 + aside[1] * 0.6)), (246, 236, 208), 0.8)


def fountain(pen: Pen) -> None:
    pen.disc(0, 1, 4.4, (150, 200, 206), 1.0)
    pen.line(((0, 1), (0, -5)), 1.2)
    pen.line(((-2.6, -1), (-1.8, -5), (0, -6.4), (1.8, -5), (2.6, -1)), 0.8, (70, 120, 140))


def post(pen: Pen, flag, fallen: bool) -> None:
    for x in (-14, 14):
        tower(pen, x, 5, 6.5, 10, (120, 100, 78))

    pen.fill(((-14, 6), (14, 6), (14, -1), (8, -1), (6, 1.8 if fallen else -1), (2, 3 if fallen else -1), (-14, -1)), (206, 190, 160))
    pen.box(0, 2, 11, 23, (222, 208, 180))
    pen.fill(((1.5, 2), (5.5, 2), (5.5, -21), (1.5, -21)), (186, 168, 136), 0)

    for x in (-4.4, 0, 4.4):
        pen.box(x, -21, 2.6, 2.8, (222, 208, 180), 0.8)

    pen.line(((0, -23), (0, -37)), 1.2)
    pen.fill(((0, -37), (11, -34), (0, -30)), flag)


def tents(pen: Pen) -> None:
    for x, y, size in ((-11, -2, 8), (10, -3, 8.5), (0, 5, 9.5)):
        pen.fill(((x - size, y), (x, y - size * 1.25), (x + size, y)), (190, 120, 84))
        pen.fill(((x - size * 0.22, y), (x, y - size * 1.25), (x + size * 0.3, y)), INK, 0)

    pen.line(((17, 4), (17, -20)), 1.3)
    pen.fill(((17, -20), (29, -17), (17, -12)), (166, 44, 36))


def stronghold(pen: Pen) -> None:
    for x in range(-30, 31, 4):
        pen.fill(((x - 2, 9), (x - 2, -6), (x, -10), (x + 2, -6), (x + 2, 9)), (150, 112, 76), 0.8)

    for x in (-30, 30):
        tower(pen, x, 10, 8, 22, (120, 78, 54), (160, 122, 84), 1.0)

    pen.fill(((-5, 9), (-5, 0), (0, -4), (5, 0), (5, 9)), INK, 0)
    pen.at = (pen.at[0], pen.at[1] - 13 * FINE * pen.scale)
    tents(pen)


def chain_wall(pen: Pen) -> None:
    """Anchorfoot: the wall across the gorge and the great chain that climbs out of the map."""
    for number in range(7):
        x, y = 3 + number * 6.5, -34 - number * 10.0
        reach = (3.4, 5.6) if number % 2 else (1.8, 5.8)
        ring = [(x + reach[0] * math.cos(turn) * 0.9 + reach[1] * math.sin(turn) * 0.5, y - reach[1] * math.sin(turn)) for turn in np.linspace(0, math.tau, 15)]
        pen.line(ring, 2.0 - number * 0.14, INK, 255 - number * 26)

    pen.box(0, 8, 46, 34, (200, 184, 154))
    pen.fill(((8, 8), (23, 8), (23, -26), (8, -26)), (168, 150, 120), 0)

    for x in range(-21, 22, 6):
        pen.box(x, -26, 3.6, 3.4, (200, 184, 154), 0.8)

    pen.fill([(-6, 8), (-6, -3), (-3.6, -7.5), (0, -9), (3.6, -7.5), (6, -3), (6, 8)], INK, 0)
    pen.disc(0, -17, 4.2, (120, 108, 92), 1.4)
    pen.disc(0, -17, 1.9, (200, 184, 154), 1.0)

    for x, y in ((-15, 17), (0, 20), (15, 17)):
        house(pen, x, y, 7.6, (160, 88, 60))


def held_link(pen: Pen) -> None:
    """Holdfast: the great tree that grew through a link of the chain, with roofs among its roots."""
    link = [(13 + 13 * math.cos(turn) - 9 * math.sin(turn), -19 - 17 * math.sin(turn) - 5 * math.cos(turn)) for turn in np.linspace(0, math.tau, 25)]
    pen.line(link, 5.6, INK)
    pen.line(link, 3.6, (178, 104, 66))

    for x, y, reach in ((-24, -47, 13), (25, -50, 13), (-12, -61, 14), (13, -64, 15), (0, -52, 15)):
        pen.disc(x, y, reach, (104, 164, 146), 1.1)
        pen.disc(x - reach * 0.25, y - reach * 0.3, reach * 0.55, (140, 192, 166), 0)

    pen.fill(((-14, 7), (-6, -2), (-4.5, -26), (-15, -42), (-9, -42), (0, -31), (10, -44), (16, -44), (5, -25), (6, -2), (15, 7), (4, 3), (0, 6), (-5, 3)), (138, 112, 86), 1.1)

    for x, y in ((-24, 13), (-8, 17), (9, 17), (25, 12)):
        house(pen, x, y, 8.0, (84, 140, 138))


def cave(pen: Pen) -> None:
    pen.fill([(-15, 7), (-12, -6), (-5, -15), (4, -16), (12, -8), (16, 7)], (186, 164, 134))
    pen.fill([(-6, 7), (-6, -2), (-3, -7), (3, -7), (6, -2), (6, 7)], INK, 0)


def island(pen: Pen) -> None:
    ring = [(26 * math.cos(turn), -4 - 30 * math.sin(turn)) for turn in np.linspace(0.15, math.pi - 0.15, 19)]
    pen.line(ring, 6.0, INK)
    pen.line(ring, 3.8, (164, 142, 112))
    pen.at = (pen.at[0] - 9 * FINE, pen.at[1] + 6 * FINE)
    tree(pen, 14, False)
    pen.at = (pen.at[0] + 15 * FINE, pen.at[1] + 4 * FINE)
    tree(pen, 11, True)


def boat(pen: Pen) -> None:
    pen.fill(((-11, -3), (11, -3), (7, 3), (-7, 3)), (170, 118, 74))
    pen.line(((0, -3), (0, -21)), 1.1)
    pen.fill(((1, -20), (10, -6), (1, -5)), (246, 236, 208), 0.9)


def halt(pen: Pen) -> None:
    pen.line(((0, 2), (0, -13)), 1.4)
    pen.fill(((-1, -13), (8, -13), (11, -10.5), (8, -8), (-1, -8)), (206, 160, 100), 0.9)


def larger(scale: float, draw):
    def drawn(pen: Pen) -> None:
        pen.scale = scale
        draw(pen)
        pen.scale = 1.0

    return drawn


GLASS_ROOFS = ((92, 126, 150), (184, 82, 56), (201, 122, 62), (110, 150, 156))
SPIRE_ROOFS = ((176, 86, 60), (190, 104, 68), (160, 74, 56), (140, 120, 150))
PLACES = {
    "Big city": (larger(2.0, lambda pen: city(pen, 66, 43, 58, glass_dome, 24, GLASS_ROOFS)), 146),
    "Medium city": (larger(1.8, lambda pen: city(pen, 46, 31, 32, candle, 14, SPIRE_ROOFS)), 96),
    "West village": (larger(1.4, lambda pen: village(pen, windmill)), 52),
    "East village": (larger(1.4, lambda pen: village(pen, fountain)), 44),
}
KINDS = {
    "POST": (larger(1.35, lambda pen: post(pen, (62, 88, 134), False)), 34),
    "POST_TAKEN": (larger(1.35, lambda pen: post(pen, (166, 44, 36), True)), 34),
    "CAMP": (tents, 28),
    "STRONGHOLD": (larger(1.3, stronghold), 54),
    "DUNGEON": (cave, 26),
}


def drawings(land: Land, root: Path) -> list:
    """Every place as (y, x, how it is drawn), and the ground each one keeps clear."""
    found = [((0.0, 0.0), larger(1.5, lambda pen: city(pen, 36, 24, 18, cathedral, 16)), 64)]
    lake = json.loads((root / "world/floors/floor1_layout.json").read_text(encoding="utf-8"))["lake"]

    for place in land.plan["places"]:
        draw, reach = PLACES.get(place["name"]) or KINDS[place["kind"]]
        found.append(((place["x"], place["z"]), draw, reach))

    found.append(((3947.0, 4235.0), larger(1.4, chain_wall), 56))
    found.append(((-720.0, -2262.0), larger(1.5, held_link), 60))
    found.append(((lake["x"], lake["z"]), island, 0))
    found.append(((lake["x"] - 330, lake["z"] - 420), boat, 0))
    found.extend(((stop["x"] + 40, stop["z"]), halt, 12) for stop in land.plan["halts"])
    marks = []

    for spot, draw, reach in found:
        x, y = spots_of(spot)

        if reach:
            land.keep(np.array([[x, y - reach * 0.3 * FINE]]), reach)

        marks.append((y, x, draw))

    return marks


def rounded(points: np.ndarray) -> np.ndarray:
    kernel = np.ones(5) / 5.0
    padded = np.pad(points, ((2, 2), (0, 0)), "edge")

    return np.stack([np.convolve(padded[:, axis], kernel, "valid") for axis in (0, 1)], 1)


def dashes(points: np.ndarray, on: float, off: float) -> list:
    steps = np.linalg.norm(np.diff(points, axis=0), axis=1)
    along = np.concatenate(([0.0], np.cumsum(steps)))
    found, start = [], 0.0

    while start < along[-1]:
        stops = np.linspace(start, min(start + on, along[-1]), 5)
        found.append([(np.interp(stop, along, points[:, 0]), np.interp(stop, along, points[:, 1])) for stop in stops])
        start += on + off

    return found


# FarmBelts.Crop, in its order: wheat, pale, barley, stubble, flax, lavender, poppy, pasture, orchard, greens, yard, burnt
CROPS = ((226, 184, 92), (238, 212, 140), (196, 192, 104), (216, 184, 122), (140, 162, 190), (170, 142, 190), (204, 128, 92), (178, 196, 118), (160, 184, 112), (170, 146, 98), (206, 190, 138), (128, 112, 96))
FURROWED = (0, 1, 2, 4, 5, 6, 9)


def farms(land: Land, pen: Pen, root: Path) -> None:
    """The quilt of fields round the towns and posts, with their furrows (world/farm_belts.gd)."""
    pen.at = (0.0, 0.0)

    for belt in json.loads((root / "world/floors/floor1_farms.json").read_text(encoding="utf-8"))["belts"]:
        turn, plot = belt["turn"], np.array(belt["plot"])

        def on_map(cell, share) -> tuple:
            grid = (np.array(cell[:2]) + share) * plot
            spot = grid

            for _ in range(4):  # the wobble of FarmBelts.Belt.from_grid
                spot = grid - np.array([math.sin(spot[1] * 0.031) * 6.0, math.sin(spot[0] * 0.027) * 4.5])

            world = (spot[0] * math.cos(turn) - spot[1] * math.sin(turn), spot[0] * math.sin(turn) + spot[1] * math.cos(turn))

            return tuple(spots_of(np.array(world) + belt["at"]))

        for cell in belt["cells"]:
            corners = [on_map(cell, share) for share in ((0.03, 0.04), (0.97, 0.04), (0.97, 0.96), (0.03, 0.96))]
            pen.draw.polygon(corners, fill=(*CROPS[cell[2]], 235))
            pen.draw.line([*corners, corners[0]], fill=(*INK, 120), width=round(0.8 * FINE), joint="curve")
            land.keep(np.array([on_map(cell, (0.0, 0.5)), on_map(cell, (1.0, 0.5))]), 9)

            for row in range(1, 5) if cell[2] in FURROWED else ():
                pen.draw.line([on_map(cell, (0.08, row / 5)), on_map(cell, (0.92, row / 5))], fill=(*INK, 80), width=round(0.6 * FINE))

            for tree_at in ((0.2, 0.35), (0.5, 0.3), (0.8, 0.35), (0.3, 0.75), (0.65, 0.75)) if cell[2] == 8 else ():
                x, y = on_map(cell, tree_at)
                pen.draw.ellipse((x - 2.6 * FINE, y - 2.6 * FINE, x + 2.6 * FINE, y + 2.6 * FINE), fill=(116, 148, 78, 255), outline=(*INK, 200))


def roads(land: Land, pen: Pen) -> None:
    pen.at = (0.0, 0.0)

    for road in land.plan["roads"]:
        points = rounded(spots_of(road["points"]))
        land.keep(points, {"road": 9, "path": 6, "barrow": 10}[road["kind"]])
        line = [tuple(point) for point in points]

        if road["kind"] == "road":
            pen.draw.line(line, fill=(*INK, 235), width=round(5.4 * FINE), joint="curve")
            pen.draw.line(line, fill=(238, 214, 158, 255), width=round(3.2 * FINE), joint="curve")
        elif road["kind"] == "path":
            for dash in dashes(points, 7 * FINE, 5 * FINE):
                pen.draw.line(dash, fill=(104, 70, 38, 255), width=round(1.9 * FINE))
        else:  # where the walking hill has worn its ring
            for dash in dashes(points, 20 * FINE, 9 * FINE):
                pen.draw.line(dash, fill=(176, 112, 48, 150), width=round(4.6 * FINE))


def arches(land: Land, pen: Pen, root: Path) -> None:
    for line in json.loads((root / "world/floors/floor1_arches.json").read_text(encoding="utf-8"))["lines"]:
        points = spots_of([pier[:2] for pier in line["piers"]])

        if len(points) < 3:
            continue

        land.keep(points, 9)
        steps = np.concatenate(([0.0], np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=1))))
        count = max(2, int(steps[-1] / (9.0 * FINE)))
        stops = [np.array([np.interp(stop, steps, points[:, axis]) for axis in (0, 1)]) for stop in np.linspace(0, steps[-1], count)]

        for low, high in zip(stops, stops[1:]):
            deck = [low - (0, 8 * FINE), high - (0, 8 * FINE)]
            pen.draw.polygon([tuple(low), tuple(deck[0]), tuple(deck[1]), tuple(high)], fill=(226, 208, 172, 255))
            middle = (low + high) * 0.5
            half = np.linalg.norm(high - low) * 0.32
            pen.draw.pieslice((middle[0] - half, middle[1] - 5.6 * FINE, middle[0] + half, middle[1] + 5.6 * FINE), 180, 360, fill=(*INK, 210))
            pen.draw.line([tuple(deck[0]), tuple(deck[1])], fill=(*INK, 255), width=round(1.5 * FINE))
            pen.draw.line([tuple(low), tuple(deck[0])], fill=(*INK, 255), width=round(1.1 * FINE))


def scatter(land: Land) -> list:
    """Mountains, hills and trees: (y, x, how it is drawn), none on water, road or place."""
    from_kept = ndimage.distance_transform_edt(~land.kept)
    found = []

    def sown(step: float, reach: float, sow) -> None:
        for row in range(int(SIZE / step) + 1):
            for column in range(int(SIZE / step) + 1):
                x = (column + (row % 2) * 0.5 + rng.uniform(-0.3, 0.3)) * step
                y = (row + rng.uniform(-0.3, 0.3)) * step

                if not (0 <= x < SIZE and 0 <= y < SIZE):
                    continue

                if from_kept[int(y), int(x)] > reach and land.from_water[int(y), int(x)] > reach * 0.6:
                    drawn = sow(x, y)

                    if drawn is not None:
                        found.append((y * FINE, x * FINE, drawn))

    def rock(x: float, y: float):
        share, height = land.at(land.mountain, x, y), land.at(land.height, x, y)

        if share < 0.55 or rng.random() > 0.92:
            return None

        size = 13.0 + 21.0 * min(max(height - 40.0, 0.0) / 190.0, 1.0) * rng.uniform(0.75, 1.1)

        return lambda pen: peak(pen, size, min(max((height - 130.0) / 110.0, 0.0), 1.0))

    def knoll(x: float, y: float):
        if not 0.12 < land.at(land.mountain, x, y) < 0.55 or rng.random() > 0.6:
            return None

        return lambda pen: hill(pen, rng.uniform(7.0, 12.0))

    def wood(x: float, y: float):
        share = land.at(land.forest, x, y) * (1.0 - land.at(land.mountain, x, y))

        if share < 0.42 or rng.random() > 0.35 + share * 0.6:
            return None

        is_pine = land.at(land.height, x, y) > 55.0 or rng.random() < 0.3

        return lambda pen: tree(pen, rng.uniform(8.0, 11.0), is_pine)

    def lone(x: float, y: float):
        if land.at(land.forest, x, y) > 0.4 or land.at(land.mountain, x, y) > 0.1 or rng.random() > 0.16:
            return None

        return lambda pen: tree(pen, rng.uniform(7.0, 9.0), False)

    sown(31.0, 22.0, rock)
    sown(34.0, 16.0, knoll)
    sown(15.0, 9.0, wood)
    sown(58.0, 14.0, lone)

    return found


def main() -> None:
    folder, out = Path(sys.argv[1]), Path(sys.argv[2])
    root = Path(__file__).resolve().parent.parent
    land, pen = Land(folder), Pen()
    marks = drawings(land, root)
    farms(land, pen, root)
    roads(land, pen)
    arches(land, pen, root)

    for y, x, draw in sorted(marks + scatter(land), key=lambda one: one[0]):
        pen.at = (x, y)
        draw(pen)

    ink = np.asarray(pen.image.convert("RGBa").resize((SIZE, SIZE), Image.LANCZOS).convert("RGBA")).astype(np.float32)
    share = ink[..., 3:] / 255.0
    painted = wash(land)
    grain = (0.93 + 0.12 * noise(1100) * 0.6 + 0.12 * noise(260) * 0.4)[..., None]
    painted = painted * (1.0 - share) + ink[..., :3] * grain * share
    Image.fromarray(np.clip(painted, 0, 255).astype(np.uint8)).save(out, quality=88, method=6)
    print("PAINTED", out, out.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main()
