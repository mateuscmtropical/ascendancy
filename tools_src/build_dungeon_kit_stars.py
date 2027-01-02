"""The star chamber of the living armours' keep as the observatory of its lord: art/dungeons/stars_kit.glb.

  stars_floor        4 m of night-blue marble, a stud of brass where four slabs meet
  stars_dial         the great clock in the floor, 26 m across: its hours, its twelve beasts, its two hands, stopped
  stars_vault        a bay of the vault, ultramarine, with stars in gold leaf
  stars_armillary    the sphere of brass on its drum, a cold star in it
  stars_orrery       the sun and the seven that go round it, hung over the sphere
  stars_north, _south, _east   shelves of books, globes, charts and glasses in the niches
  stars_west         the two halves of the sky, on both sides of the door of the king's way

The owner (02/01): "acho que pode melhorar todas as salas". References: the clock of Prague, the vault of the
Sainte-Chapelle, the globes and the library of Strahov. Same rules as build_dungeon_kit_gallery.py; shapes by Claude.

Usage: python tools_src/build_dungeon_kit_stars.py   (bpy 5.2 wheel)
"""

import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).resolve().parent))

from arms_sheet import BEASTS, uv  # noqa: E402
from build_dungeon_kit_halls import NICHE_DEEP, torus, vault  # noqa: E402
from build_dungeon_kit_hearth import spun  # noqa: E402
from dungeon_bones import tube, turned, vec  # noqa: E402
from dungeon_masonry import Piece, export_kit  # noqa: E402
from gallery_frames import bracket, lay_on  # noqa: E402
from hall_arts import CRIMSON, IVORY, NIGHT, ball, banner, clipped, medal, niche_half, painted_vault, panel, paver, pinnacle, polar, rod, roundel, sector, shine, timber, wooden  # noqa: E402

LAPIS = vec(0.038, 0.050, 0.098)
HOURS = ("XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI")
BOOKS = (vec(0.55, 0.12, 0.10), vec(0.12, 0.20, 0.42), vec(0.14, 0.32, 0.20), vec(0.42, 0.26, 0.12), vec(0.30, 0.12, 0.30), vec(0.70, 0.58, 0.36), vec(0.16, 0.14, 0.15))


# ---------- underfoot ----------


def night_paving(piece: Piece) -> None:
    piece.prism("dark", [(-2, -2), (2, -2), (2, 2), (-2, 2)], -0.30, -0.014, "Z", 1.0)
    far, cut = 0.992, 0.20
    for x in (-1, 1):
        for y in (-1, 1):
            outline = [(-far + cut, -far), (far - cut, -far), (far, -far + cut), (far, far - cut), (far - cut, far), (-far + cut, far), (-far, far - cut), (-far, -far + cut)]
            paver(piece, [(x + a, y + b) for a, b in outline], LAPIS * piece.random.uniform(0.7, 1.15))
    for a in (-2, 0, 2):
        for b in (-2, 0, 2):
            outline = clipped([(a + 0.185 * x, b + 0.185 * y) for x, y in ((0, -1), (1, 0), (0, 1), (-1, 0))])
            if len(outline) > 2:
                paver(piece, outline, 0.8, "gilt")
    piece.solid((-2.0, -2.0, -0.45), (2.0, 2.0, 0.0))


def dial(piece: Piece) -> None:
    top, over = 0.022, 0.027
    medal(piece, 13.05, 0.58, high=0.016, lip=0.14)

    for index in range(144):
        paver(piece, sector(12.62, 12.98, 2.5 * index + 0.12, 2.5 * index + 2.38, 2), IVORY * 0.6 if index % 2 else NIGHT * 1.2, "pavement", top, 0.012, 0.004)
    for index in range(12):
        turn = 90.0 - 30.0 * index
        for part in range(2):
            start = turn - 15.0 + 15.0 * part
            paver(piece, sector(11.25, 12.54, start + 0.06, start + 14.94, 6), LAPIS * piece.random.uniform(0.85, 1.1), "pavement", top, 0.012, 0.005)
            paver(piece, sector(10.98, 11.17, start + 0.06, start + 14.94, 6), CRIMSON * 0.8, "pavement", top, 0.012, 0.005)
            paver(piece, sector(6.98, 10.90, start + 0.08, start + 14.92, 6), NIGHT * piece.random.uniform(1.0, 1.35), "pavement", top, 0.012, 0.005)
        _hour(piece, HOURS[index], turn, 11.90, over)
        x, y = polar(8.95, turn)
        roundel(piece, f"sign_{BEASTS[index]}", (x, y, over), 1.50, 0.42, turned(0.0, 0.0, turn - 90.0) @ turned(-90.0), 0.05)
    for index in range(72):
        paver(piece, sector(6.52, 6.90, 5.0 * index + 0.15, 5.0 * index + 4.85, 2), (IVORY * 0.6, CRIMSON * 0.75)[index % 2], "pavement", top, 0.012, 0.005)
    for index in range(24):
        turn, half, long = 15.0 * index, 7.5, (6.30, 5.0)[index % 2]
        near = 2.2
        paver(piece, [polar(near, turn - half * 0.9), polar(near, turn), polar(long, turn)], (IVORY * 0.66, CRIMSON * 0.8)[index % 2], "pavement", top, 0.012, 0.004)
        paver(piece, [polar(near, turn), polar(near, turn + half * 0.9), polar(long, turn)], (IVORY * 0.34, CRIMSON * 0.45)[index % 2], "pavement", top, 0.012, 0.004)
        rim = [polar(6.44, turn + half * share * 2.0) for share in (0.04, 0.5, 0.96)]
        paver(piece, [polar(near + 0.2, turn + half)] + rim, NIGHT * 1.15, "pavement", top - 0.002, 0.010, 0.004)
    _hand(piece, 96.0, 10.7, 0.15, over + 0.010)  # a little before twelve
    _hand(piece, 121.0, 6.6, 0.24, over + 0.006)


def _hour(piece: Piece, text: str, turn: float, radius: float, high: float) -> None:
    """A number of bars of brass, its foot to the middle of the dial."""
    wide = {"I": 0.16, "V": 0.44, "X": 0.44}
    total = sum(wide[one] for one in text)
    at, half, thick = -total / 2.0, 0.40, 0.042
    way = math.radians(turn - 90.0)

    def bar(one: tuple, two: tuple) -> None:
        start, end = np.array(one), np.array(two)
        side = np.array((-(end - start)[1], (end - start)[0]))
        side = side / np.linalg.norm(side) * thick
        corners = [start - side, end - side, end + side, start + side]
        placed = [(a * math.cos(way) - (b + radius) * math.sin(way), a * math.sin(way) + (b + radius) * math.cos(way)) for a, b in corners]
        paver(piece, placed, 1.0, "gilt", high, 0.008, 0.003)

    for one in text:
        middle = at + wide[one] / 2.0
        if one == "I":
            bar((middle, -half), (middle, half))
        elif one == "V":
            bar((middle, -half), (middle - 0.15, half))
            bar((middle, -half), (middle + 0.15, half))
        else:
            bar((middle - 0.15, -half), (middle + 0.15, half))
            bar((middle + 0.15, -half), (middle - 0.15, half))
        at += wide[one]


def _hand(piece: Piece, turn: float, long: float, wide: float, high: float) -> None:
    way = vec(math.cos(math.radians(turn)), math.sin(math.radians(turn)))
    side = vec(-way[1], way[0])
    shape = [way * 2.3 - side * wide, way * (long * 0.80) - side * wide * 0.45, way * (long * 0.84) - side * wide * 1.5, way * long, way * (long * 0.84) + side * wide * 1.5, way * (long * 0.80) + side * wide * 0.45, way * 2.3 + side * wide]
    half = [tuple(one) for one in shape]
    paver(piece, [half[0], half[1], (way * (long * 0.84))[:2], tuple(way * 2.3)], 1.0, "gilt", high, 0.016, 0.004)
    paver(piece, [tuple(way * 2.3), (way * (long * 0.84))[:2], half[5], half[6]], 0.7, "gilt", high, 0.016, 0.004)
    paver(piece, [half[2], half[3], (way * (long * 0.84))[:2]], 1.0, "gilt", high, 0.016, 0.004)
    paver(piece, [(way * (long * 0.84))[:2], half[3], half[4]], 0.7, "gilt", high, 0.016, 0.004)


# ---------- over the head ----------


def planet(piece: Piece, at, radius: float, bands: tuple, seed: int) -> None:
    """A ball of glazed clay with its belts."""
    random = np.random.default_rng(seed)
    turns = np.linspace(-math.pi / 2.0, math.pi / 2.0, 15)
    points, faces, _ = spun([(max(radius * math.cos(one), 0.0005), radius * math.sin(one)) for one in turns], 22)
    share = points[:, 2] / radius * 0.5 + 0.5 + 0.03 * np.sin(np.arctan2(points[:, 1], points[:, 0]) * 3.0 + seed)
    hues = np.array([bands[int(min(max(one, 0.0), 0.999) * len(bands))] for one in share]) * random.uniform(0.9, 1.1, (len(points), 1))
    lay_on(piece, "glaze", points + vec(*at), faces, hues, None, True)


def orrery(piece: Piece) -> None:
    """The origin is the sun; what it hangs from is 7.2 m over it. Nothing of it is lower than three metres under."""
    rod(piece, (0, 0, 7.2), (0, 0, 0.5), 0.07)
    for high in (2.2, 4.4, 6.4):
        wooden(piece, [(0.07, 0.0), (0.16, 0.05), (0.20, 0.13), (0.16, 0.21), (0.07, 0.26)], (0, 0, high), 14, "gilt")
    ball(piece, "lamp", (0, 0, 0), 0.46, 0.55, 20)
    for index in range(20):
        way = turned(0.0, 360.0 / 20.0 * index)
        long = (1.22, 0.86)[index % 2]
        for lay in (np.eye(3), turned(0.0, 0.0, 90.0)):
            points = np.array([(-0.085, 0.0, 0.50), (0.085, 0.0, 0.50), (0.0, 0.0, long)]) @ way.T @ lay.T
            for face in ((0, 1, 2), (0, 2, 1)):
                lay_on(piece, "gilt", points, [face], np.array([0.7, 0.7, 1.0]))

    tilts = ((0.0, 0.0), (7.0, 20.0), (-6.0, 70.0), (9.0, 130.0), (-8.0, 200.0), (6.0, 260.0), (-5.0, 320.0))
    worlds = (
        (1.95, 0.17, ((0.52, 0.40, 0.30), (0.60, 0.48, 0.36))), (2.9, 0.28, ((0.80, 0.66, 0.36), (0.72, 0.52, 0.24), (0.84, 0.72, 0.44))), (3.9, 0.34, ((0.80, 0.84, 0.88), (0.06, 0.26, 0.50), (0.10, 0.36, 0.20), (0.05, 0.24, 0.50), (0.08, 0.30, 0.48), (0.80, 0.84, 0.88))),
        (4.95, 0.27, ((0.56, 0.14, 0.08), (0.66, 0.20, 0.09), (0.50, 0.11, 0.07))), (6.15, 0.66, ((0.62, 0.44, 0.28), (0.82, 0.70, 0.50), (0.56, 0.30, 0.16), (0.84, 0.74, 0.56), (0.60, 0.36, 0.20), (0.80, 0.68, 0.48))),
        (7.35, 0.50, ((0.72, 0.60, 0.36), (0.80, 0.70, 0.46), (0.66, 0.52, 0.30))), (8.4, 0.36, ((0.20, 0.50, 0.58), (0.26, 0.58, 0.66))),
    )
    for index, ((radius, size, bands), (lean, turn)) in enumerate(zip(worlds, tilts)):
        frame = Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(lean), 4, "X")
        torus(piece, "gilt", radius, 0.030, frame, 72, 0.85, 1.9)
        angle = 0.9 + 2.3 * index
        at = frame @ vec_of(radius * math.cos(angle), radius * math.sin(angle), 0.0)
        planet(piece, tuple(at), size, tuple(vec(*one) for one in bands), index + 5)
        rod(piece, (0, 0, 0.9 - 0.22 * index), tuple(at), 0.022)
        if index == 5:
            tilted = Matrix.Translation(at) @ Matrix.Rotation(math.radians(24.0), 4, "X")
            for ring_at, flat in ((0.80, 0.06), (0.98, 0.05)):
                torus(piece, "gilt", ring_at, 0.075, tilted, 40, 0.8, flat)
        if index == 2:
            planet(piece, (at[0] + 0.58, at[1] + 0.1, at[2] + 0.22), 0.10, (vec(0.7, 0.7, 0.72),), 3)


def vec_of(x: float, y: float, z: float):
    from mathutils import Vector

    return Vector((x, y, z))


def armillary(piece: Piece) -> None:
    """Rings of brass round a cold star, on a drum of dark marble."""
    def turned_of(slot: str, profile: list, hue) -> None:
        points, faces, _ = spun(profile, 32)
        lay_on(piece, slot, points, faces, np.tile(hue, (len(points), 1)))

    turned_of("marble", [(1.75, -0.2), (1.75, 0.20), (1.68, 0.26), (1.56, 0.30), (1.50, 0.38)], IVORY * 1.1)
    turned_of("marble", [(1.36, 0.36), (1.32, 0.44), (1.30, 1.00)], NIGHT * 1.5)
    turned_of("marble", [(1.42, 1.00), (1.50, 1.06), (1.50, 1.16), (1.36, 1.22), (1.06, 1.30), (0.55, 1.42), (0.001, 1.44)], IVORY * 1.1)
    for high in (0.44, 0.96):
        torus(piece, "gilt", 1.335, 0.028, Matrix.Translation((0, 0, high)), 40, 0.95)
    for index in range(12):
        way = turned(0.0, 0.0, 30.0 * index)
        roundel(piece, f"sign_{BEASTS[index]}", tuple(way @ vec(0.0, -1.325, 0.70)), 0.20, 0.7, way, 0.03)
    wooden(piece, [(0.34, 1.40), (0.26, 1.48), (0.14, 1.56), (0.10, 1.72), (0.18, 1.80), (0.20, 1.86), (0.10, 1.94)], (0, 0, 0), 18, "gilt")

    heart = Matrix.Translation((0.0, 0.0, 3.55))
    tilted = heart @ Matrix.Rotation(math.radians(23), 4, "Y")
    for radius, thick, flat, lean, turn in ((1.74, 0.060, 3.4, 0.0, 0.0), (1.60, 0.040, 2.4, 90.0, 0.0), (1.60, 0.040, 2.4, 90.0, 60.0), (1.60, 0.040, 2.4, 90.0, 120.0), (1.24, 0.030, 2.0, 0.0, 40.0), (0.90, 0.026, 1.8, 62.0, 15.0), (0.62, 0.020, 1.8, 30.0, 80.0)):
        torus(piece, "gilt", radius, thick, tilted @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(lean), 4, "X"), 56, 0.95, flat)
    torus(piece, "gilt", 1.86, 0.075, heart @ Matrix.Rotation(math.pi / 2.0, 4, "X"), 56, 0.8, 1.6)
    torus(piece, "gilt", 1.95, 0.060, heart, 56, 0.9, 1.0)
    for index in range(4):  # what bears the horizon
        way = turned(0.0, 0.0, 45.0 + 90.0 * index)
        path = np.array([(0.30, 0.0, 1.50), (0.95, 0.0, 1.62), (1.55, 0.0, 2.20), (1.90, 0.0, 3.50)]) @ way.T
        points, faces, _ = tube(path, np.linspace(0.05, 0.035, 4), 8)
        lay_on(piece, "gilt", points, faces, np.full(len(points), 0.8), None, True)
    rod(piece, tuple(tilted @ vec_of(0, 0, -1.85)), tuple(tilted @ vec_of(0, 0, 1.85)), 0.028)
    for lean in (0.0, 90.0):  # the star: two long points crossed by two short ones
        for long, wide, turn in ((0.62, 0.13, 0.0), (0.40, 0.11, 45.0)):
            way = turned(0.0, turn + lean)
            for side in (np.eye(3), turned(0.0, 0.0, 90.0)):
                points = np.array([(0.0, 0.0, long), (wide, 0.0, 0.0), (0.0, 0.0, -long), (-wide, 0.0, 0.0)]) @ way.T @ side.T + (0.0, 0.0, 3.55)
                lay_on(piece, "sliver", points, [(0, 1, 2, 3), (3, 2, 1, 0)], np.ones(4))
    ball(piece, "sliver", (0, 0, 3.55), 0.16)
    piece.ring_solid(1.62, -0.2, 1.3, 12)
    piece.ring_solid(0.5, 1.3, 5.3, 8)


# ---------- in the niches ----------


def shelf(piece: Piece, x: float, random) -> None:
    """Books from the floor to where the arch lets them, and what would not lie down between them."""
    half, front, back = 1.16, -0.20, NICHE_DEEP - 0.02
    levels = (0.12, 0.80, 1.38, 1.96, 2.52, 3.02)
    timber(piece, (x - half, back - 0.05, 0.0), (x + half, back, 3.48), shade=0.42)
    for side in (-1, 1):
        edge = sorted((x + side * (half - 0.07), x + side * half))
        timber(piece, (edge[0], front, 0.0), (edge[1], back, 3.02), shade=0.95)
        timber(piece, (edge[0] + 0.015, front - 0.012, 0.14), (edge[1] - 0.015, front + 0.01, 2.98), "gilt", 0.8, 0.004)
    for level in levels:
        wide = min(half, niche_half(level) - 0.06)
        timber(piece, (x - wide, front, level - 0.045), (x + wide, back, level), shade=1.05)
        if level < levels[-1]:
            timber(piece, (x - wide + 0.02, front - 0.010, level - 0.034), (x + wide - 0.02, front + 0.01, level - 0.010), "gilt", 0.75, 0.003)
    timber(piece, (x - half - 0.04, front - 0.05, 0.0), (x + half + 0.04, back, 0.085), shade=0.9)

    for low, high in zip(levels, levels[1:] + (3.52,)):
        wide = min(half - 0.08, niche_half(high if high < 3.4 else 3.3) - 0.14)
        at = -wide
        while at < wide - 0.05:
            pick = random.random()
            if pick < 0.06:
                _roll(piece, random, x + at, low, front)
                at += 0.34
                continue
            if pick < 0.10:
                at += random.uniform(0.06, 0.16)
                continue
            thick = random.uniform(0.045, 0.10)
            tall = min(random.uniform(0.30, 0.46), high - low - 0.08)
            _book(piece, random, x + at, low, thick, tall, front + random.uniform(0.02, 0.09), back - 0.05)
            at += thick + 0.004
    for side in (-1, 1):
        pinnacle(piece, (x + side * (half - 0.035), front + 0.05, 3.02), 0.40, 0.045)
    piece.solid((x - half, front, 0.0), (x + half, 0.0, 3.0))


def _book(piece: Piece, random, x: float, z: float, thick: float, tall: float, front: float, back: float) -> None:
    hue = BOOKS[random.integers(len(BOOKS))] * random.uniform(0.7, 1.25)
    points = np.array([(x, back, z), (x, front + 0.012, z), (x + thick / 2.0, front, z), (x + thick, front + 0.012, z), (x + thick, back, z)])
    points = np.concatenate([points, points + (0.0, 0.0, tall)])
    faces = [(0, 1, 6, 5), (1, 2, 7, 6), (2, 3, 8, 7), (3, 4, 9, 8), (5, 6, 7, 8, 9)]
    hues = np.tile(hue, (10, 1))
    lay_on(piece, "bone", points, faces, hues)
    if thick > 0.055 and random.random() < 0.7:
        for share in (0.16, 0.80):
            high = z + tall * share
            band = np.array([(x - 0.001, front + 0.010, high), (x + thick / 2.0, front - 0.003, high), (x + thick + 0.001, front + 0.010, high)])
            lay_on(piece, "gilt", np.concatenate([band, band + (0, 0, 0.018)]), [(0, 1, 4, 3), (1, 2, 5, 4)], np.full(6, 0.95))


def _roll(piece: Piece, random, x: float, z: float, front: float) -> None:
    """Charts, rolled, one over the other."""
    for a, b in ((0.05, 0.05), (0.15, 0.05), (0.25, 0.05), (0.10, 0.135), (0.20, 0.135), (0.15, 0.22)):
        points, faces, _ = spun([(0.001, 0.0), (0.020, 0.0), (0.046, 0.0), (0.046, 0.46)], 10)
        lay_on(piece, "bone", points @ turned(-90.0).T + (x + a, front + 0.03, z + b), faces, np.tile((0.95, 0.86, 0.66), (len(points), 1)) * random.uniform(0.8, 1.05), None, True)


def globe(piece: Piece, x: float, half: str) -> None:
    """The sky on a ball, in a horizon of brass, on four legs."""
    y, high, radius = -0.18, 1.42, 0.64
    turns = np.linspace(-math.pi / 2.0, math.pi / 2.0, 21)
    points, faces, _ = spun([(max(radius * math.cos(one), 0.0005), radius * math.sin(one)) for one in turns], 32)
    lean = turned(-16.0, 12.0)
    spots = np.array([uv(half, 0.5 + 0.43 * a / radius, 0.5 + 0.43 * c / radius) for a, _, c in points])
    lay_on(piece, "arms", points @ lean.T + (x, y, high), faces, np.tile((0.75, 0.0, 0.0), (len(points), 1)), spots, True)
    at = Matrix.Translation((x, y, high))
    torus(piece, "gilt", radius + 0.05, 0.030, at, 48, 0.95, 0.8)
    torus(piece, "gilt", radius + 0.035, 0.018, at @ Matrix.Rotation(math.radians(90.0), 4, "Y") @ Matrix.Rotation(math.radians(12.0), 4, "X"), 48, 0.85, 1.6)
    leg = [(0.060, 0.0), (0.066, 0.03), (0.034, 0.07), (0.030, 0.30), (0.056, 0.42), (0.060, 0.50), (0.034, 0.60), (0.032, 1.16), (0.055, 1.24), (0.055, 1.38)]
    for index in range(4):
        a, b = polar(radius + 0.04, 45.0 + 90.0 * index)
        wooden(piece, leg, (x + a, y + b, 0.0), 12)
    for turn in (45.0, 135.0):
        a, b = polar(radius + 0.04, turn)
        piece.beam("mahogany", (x + a, y + b, 0.34), (x - a, y - b, 0.34), 0.05, 0.05, 0.9)
    wooden(piece, [(0.05, 0.0), (0.12, 0.03), (0.12, 0.06), (0.04, 0.10), (0.03, 0.42), (0.05, 0.44)], (x, y, 0.34), 12, "gilt")
    piece.solid((x - 0.72, y - 0.72, 0.0), (x + 0.72, 0.0, 2.1))


def chart(piece: Piece, x: float, name: str, random) -> None:
    """A beast of the sky in a round frame, two candles for it, and a desk with what was being written under it."""
    roundel(piece, name, (x, NICHE_DEEP - 0.05, 2.42), 0.94, 0.95, None, 0.10)
    for side in (-1, 1):
        bracket(piece, random, (x + side * 1.06, NICHE_DEEP, 1.72), (0.0,), 0.9)
    shine(piece, (x, NICHE_DEEP - 0.006, 2.25), 2.62, 2.9, ((-1.06, -0.25), (1.06, -0.25)), 0.95)
    timber(piece, (x - 0.72, -0.34, 0.0), (x + 0.72, NICHE_DEEP - 0.05, 0.09), shade=0.9)
    timber(piece, (x - 0.64, -0.26, 0.09), (x + 0.64, NICHE_DEEP - 0.08, 0.86), shade=0.72)
    for index in range(3):
        timber(piece, (x - 0.58 + 0.40 * index, -0.275, 0.18), (x - 0.22 + 0.40 * index, -0.255, 0.78), shade=1.05)
        ball(piece, "gilt", (x - 0.40 + 0.40 * index, -0.290, 0.50), 0.020, 1.0, 8)
    timber(piece, (x - 0.74, -0.38, 0.86), (x + 0.74, NICHE_DEEP - 0.05, 0.92), shade=1.15)
    timber(piece, (x - 0.745, -0.385, 0.872), (x + 0.745, -0.37, 0.908), "gilt", 0.9, 0.004)
    lean = turned(-62.0)
    panel(piece, "page", (x - 0.16, -0.10, 1.03), 0.60, 0.42, 0.85, turn=lean)
    points = np.array([(a * 0.32, 0.012, c * 0.225) for a, c in ((-1, -1), (1, -1), (1, 1), (-1, 1))] + [(a * 0.32, 0.20, c * 0.225) for a, c in ((-1, -1), (1, -1), (1, 1), (-1, 1))]) @ lean.T + (x - 0.16, -0.10, 1.03)
    lay_on(piece, "mahogany", points, [(0, 1, 2, 3), (0, 4, 5, 1), (1, 5, 6, 2), (3, 7, 4, 0)], np.full(8, 0.6), np.zeros((8, 2)) + 0.55)
    _roll_flat(piece, x + 0.42, -0.14, 0.965)
    piece.solid((x - 0.74, -0.38, 0.0), (x + 0.74, 0.0, 1.1))


def _roll_flat(piece: Piece, x: float, y: float, z: float) -> None:
    for a, turn, hue in ((0.0, 12.0, 0.95), (0.09, -18.0, 0.80)):
        points, faces, _ = spun([(0.001, 0.0), (0.040, 0.0), (0.040, 0.40), (0.001, 0.40)], 10)
        lay_on(piece, "bone", (points - (0, 0, 0.2)) @ turned(90.0).T @ turned(0.0, 0.0, turn).T + (x + a, y, z), faces, np.tile((0.95, 0.86, 0.66), (len(points), 1)) * hue, None, True)


def glass(piece: Piece, x: float) -> None:
    """A long glass of brass on three legs, to the window over the other wall."""
    y = -0.28
    for turn in (90.0, 210.0, 330.0):
        a, b = polar(0.50, turn)
        piece.beam("mahogany", (x + a, y + b, 0.0), (x + a * 0.12, y + b * 0.12, 1.34), 0.055, 0.055, 1.0)
        ball(piece, "gilt", (x + a, y + b, 0.03), 0.040, 0.9, 8)
    ball(piece, "gilt", (x, y, 1.40), 0.095, 0.95)
    profile = [(0.001, -0.78), (0.050, -0.78), (0.058, -0.74), (0.040, -0.70), (0.048, -0.66), (0.048, -0.20), (0.066, -0.18), (0.066, -0.13), (0.060, -0.11), (0.060, 0.42), (0.082, 0.45), (0.082, 0.50), (0.076, 0.52), (0.076, 1.04), (0.096, 1.07), (0.096, 1.16), (0.080, 1.17), (0.074, 1.10), (0.001, 1.10)]
    points, faces, _ = spun(profile, 18)
    lay_on(piece, "gilt", points @ turned(42.0).T @ turned(0.0, 0.0, 14.0).T + (x, y, 1.52), faces, np.clip(0.75 + 0.2 * np.sin(points[:, 2] * 9.0), 0.0, 1.0), None, True)
    piece.solid((x - 0.45, y - 0.45, 0.0), (x + 0.45, 0.0, 1.7))


def niches(piece: Piece, kinds: dict, seed: int) -> None:
    random = np.random.default_rng(seed)
    for x, kind in kinds.items():
        if kind == "shelf":
            shelf(piece, x, random)
        elif kind == "glass":
            glass(piece, x)
        elif kind.startswith("sky"):
            globe(piece, x, kind)
        else:
            chart(piece, x, f"sign_{kind}", random)


def east(piece: Piece) -> None:
    niches(piece, {-14.0: "shelf", -10.0: "sky_north", -6.0: "shelf", -2.0: "wolf", 2.0: "roc", 6.0: "shelf", 10.0: "sky_south", 14.0: "shelf"}, 73)
    for x, name in ((-11.6, "stars"), (-7.2, "moons"), (7.2, "moth"), (11.6, "sun")):
        rod(piece, (x - 1.1, -0.14, 9.35), (x + 1.1, -0.14, 9.35), 0.036)
        banner(piece, name, (x, -0.15, 9.33), 2.0, 4.1, seed=x, folds=0.07, tail=0.14)


def west(piece: Piece) -> None:
    random = np.random.default_rng(7)
    for x, name in ((-9.6, "sky_south"), (9.6, "sky_north")):
        roundel(piece, name, (x, -0.10, 6.85), 2.45, 0.9, None, 0.16)
        for turn in range(12):
            way = turned(0.0, 30.0 * turn)
            points = np.array([(-0.11, -0.02, 2.62), (0.0, -0.10, 2.62), (0.11, -0.02, 2.62), (0.0, -0.02, (3.16, 2.94)[turn % 2])]) @ way.T + (x, -0.05, 6.85)
            lay_on(piece, "gilt", points, [(0, 1, 3), (1, 2, 3)], np.array([0.6, 1.0, 0.6, 1.0]))
        for side in (-1, 1):
            bracket(piece, random, (x + side * 3.0, 0.0, 5.35), (-45.0, 0.0, 45.0), 1.35)
        shine(piece, (x, -0.012, 6.7), 8.2, 6.6, ((-3.0, -1.0), (3.0, -1.0)), 2.2)


PIECES = {
    "stars_floor": night_paving, "stars_dial": dial, "stars_vault": lambda p: painted_vault(p, lambda q: vault(q, 32, 9.6, 8.0, 8.0), "night_vault"),
    "stars_armillary": armillary, "stars_orrery": orrery,
    "stars_north": lambda p: niches(p, {-18.0: "shelf", -14.0: "boar", -10.0: "shelf", -6.0: "sky_north", -2.0: "thresher", 2.0: "shelf", 6.0: "glass", 10.0: "goblin", 14.0: "shelf", 18.0: "sky_south"}, 71),
    "stars_south": lambda p: niches(p, {18.0: "shelf", 14.0: "hoarskull", 10.0: "glass", 6.0: "shelf", 2.0: "lockjaw", -2.0: "sky_south", -6.0: "shelf", -10.0: "armor"}, 72),
    "stars_east": east, "stars_west": west,
}


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for piece_name, build in PIECES.items():
        shaped = Piece(piece_name)
        build(shaped)
        shaped.finish(slots, 0.0)

    export_kit("stars_kit.glb")
