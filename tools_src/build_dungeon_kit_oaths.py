"""The hall of oaths of the living armours' keep as the chapel of an order: art/dungeons/oaths_kit.glb.

  oaths_floor            4 m of paving: pale and dark lozenges
  oaths_star             the star of the fourteen, inlaid in the floor before the first captain: one point of it is black
  oaths_north, _south    the stalls of the fourteen in the niches of the long walls, and over each the banner of who sat
                         in it; the last of them lost his: cut down, his shield scored, his candles out
  oaths_altar            the gilt screen behind the captain: an arch and a candle for each of them
  oaths_lectern          the book they swore on, held by a bird of brass

The owner (02/01): "acho que pode melhorar todas as salas, curti aquela imagem" (the sheet of the museum). Reference: the
stalls, the plates and the banners of the Garter in the chapel of Saint George at Windsor. What is on them is of this
game; the shapes are the Claude's. Same rules as build_dungeon_kit_gallery.py.

Usage: python tools_src/build_dungeon_kit_oaths.py   (bpy 5.2 wheel)
"""

import math
import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

from arms_sheet import SWORN  # noqa: E402
from build_dungeon_kit_hearth import candle  # noqa: E402
from build_dungeon_kit_sworn import rounded  # noqa: E402
from dungeon_bones import turned, vec  # noqa: E402
from dungeon_masonry import Piece, export_kit  # noqa: E402
from gallery_frames import boss, bracket, lay_on, leaves  # noqa: E402
from gallery_sculpture import CREATURES, cast, standing_on  # noqa: E402
from hall_arts import CRIMSON, IVORY, JET, NIGHT, SLATE, banner, block_of, crest, lozenges, medal, panel, paver, pinnacle, pointed, polar, rod, sector, shield, shine, timber, wooden  # noqa: E402
from stone_figures import STANDING, Carved, helm, lay  # noqa: E402

NORTH = (-14.0, -10.0, -6.0, -2.0, 2.0, 6.0, 10.0, 14.0)  # where each stall is, from the middle of its wall
SOUTH = (14.0, 10.0, 6.0, 2.0, -2.0, -6.0)
HIGH = 8.05  # of the head of a banner: its foot is over anything a camera does
LAST = SWORN[-1]


def star(piece: Piece) -> None:
    """Fourteen points, each half of it in the light and half in the dark, as on a chart of the winds."""
    top, gap, far, near, step = 0.021, 0.022, 4.15, 1.95, 360.0 / 14.0
    medal(piece, 5.45, 0.58)

    for index in range(28):
        start = index * step / 2.0
        paver(piece, _shrunk(sector(5.0, 5.36, start, start + step / 2.0, 3), gap * 0.6), CRIMSON * 0.66 if index % 2 else IVORY * 0.56, "pavement", top, 0.012, 0.006)

    for index in range(14):
        turn, black = index * step, index == 0
        tip, valleys, heart = polar(4.82, turn), (polar(near, turn + step / 2.0), polar(near, turn - step / 2.0)), (0.0, 0.0)
        for side, valley in enumerate(valleys):
            hue = JET * 0.8 if black else (IVORY * 0.66 if side else CRIMSON * 0.62)
            paver(piece, _shrunk([polar(0.92, turn), tip, valley, polar(0.92, turn + (0.5 - side) * step)], gap * 0.45), hue, "pavement", top, 0.012, 0.006)
        rim = [polar(4.90, turn + step * share) for share in (0.08, 0.3, 0.5, 0.7, 0.92)]
        paver(piece, _shrunk([polar(near + 0.02, turn + step / 2.0), *rim], gap), NIGHT * 0.8, "pavement", top, 0.012, 0.006)

    paver(piece, [polar(0.80, 20.0 * i) for i in range(18)], NIGHT * 0.8, "pavement", top, 0.012, 0.01)
    for index in range(8):
        turn = 45.0 * index
        reach = 0.66 if index % 2 == 0 else 0.40
        for side in (-1, 1):
            paver(piece, [(0.0, 0.0), polar(0.15, turn + side * 22.5), polar(reach, turn)], 1.0 if side > 0 else 0.55, "gilt", top + 0.004, 0.005, 0.002)


def _shrunk(outline: list, gap: float) -> list:
    """Smaller all round, for the brass under it to show between two stones."""
    ring = np.array(outline, float)
    middle = ring.mean(0)
    away = ring - middle

    return [tuple(one) for one in middle + away * (1.0 - gap / np.maximum(np.linalg.norm(away, axis=1, keepdims=True), gap * 2.0))]


# ---------- the stalls ----------


def stall(piece: Piece, name: str, x: float, random) -> None:
    """A seat of dark oak under a canopy, as deep as its niche and a step more: his shield on the back of it, his helm on top."""
    gone = name == LAST
    front, back, low, roof = -0.60, 0.32, 0.50, 2.86
    block_of(piece, "mahogany", (0.96, 0.47), [(0.06, 0.0), (0.06, 0.08), (0.03, 0.12), (0.0, 0.14)], (x, -0.14, 0.0), 0.9)
    timber(piece, (x - 0.84, -0.46, 0.14), (x + 0.84, back, low), shade=0.85)
    timber(piece, (x - 0.86, -0.50, low - 0.05), (x + 0.86, back, low + 0.02), shade=1.05)

    for index in range(4):  # the front of the seat, a row of blind arches
        pointed(piece, (x - 0.60 + 0.40 * index, -0.462), 0.155, 0.17, 0.44, 0.011, "gilt", 0.75)

    points, faces, _ = rounded((0.74, 0.34), low + 0.01, low + 0.12, 0.045, (6, 4))
    lay_on(piece, "cloth", points + (x, -0.10, 0.0), faces, np.full(len(points), 1.3), None, True)
    timber(piece, (x - 0.90, back - 0.05, low), (x + 0.90, back + 0.04, roof), shade=0.80)
    timber(piece, (x - 0.62, back - 0.075, 1.22), (x + 0.62, back - 0.04, 2.60), shade=0.62)
    for side in (-1, 1):
        timber(piece, (x + side * 0.67 - 0.035, back - 0.10, low + 0.10), (x + side * 0.67 + 0.035, back - 0.04, roof - 0.05), "gilt", 0.85)
        arm = sorted((x + side * 0.84, x + side * 0.96))
        timber(piece, (arm[0], front + 0.08, 0.14), (arm[1], back, 1.02), shade=0.92)
        timber(piece, (arm[0] - 0.02, front + 0.04, 1.02), (arm[1] + 0.02, back, 1.08), shade=1.15)
        wooden(piece, [(0.050, 0.0), (0.056, 0.03), (0.034, 0.06), (0.030, 0.45), (0.046, 0.50), (0.046, 0.56), (0.030, 0.60), (0.028, 1.66), (0.050, 1.70), (0.066, 1.78)], (x + side * 0.90, front + 0.10, 1.08), 10)
        for high in (1.62, 2.72):
            wooden(piece, [(0.036, 0.0), (0.052, 0.012), (0.052, 0.034), (0.036, 0.046)], (x + side * 0.90, front + 0.10, high), 10, "gilt")

    timber(piece, (x - 0.58, back - 0.09, 1.24), (x + 0.58, back - 0.07, 1.27), "gilt", 0.9)
    timber(piece, (x - 0.26, back - 0.092, 1.30), (x + 0.26, back - 0.072, 1.39), "gilt", 1.0, 0.006)
    shield(piece, name, (x, back - 0.085, 1.99), 1.02, turned(0.0, 9.0 if gone else 0.0), 0.10 if gone else 0.95, gone)
    _canopy(piece, x, front, back, roof)

    if not gone:
        _helmet(piece, x, roof + 0.20)
        shine(piece, (x, back - 0.060, 1.85), 1.76, 1.9, ((-0.78, -0.05), (0.78, -0.05)), 0.75)
    for side in (-1, 1):
        _arm_of_light(piece, random, x + side * 0.90, front + 0.07, 1.46, not gone)

    piece.solid((x - 0.98, front, 0.0), (x + 0.98, 0.0, 3.0))


def _arm_of_light(piece: Piece, random, x: float, y: float, z: float, lit: bool) -> None:
    if lit:
        bracket(piece, random, (x, y, z), (0.0,), 0.85)
        return
    points, faces, hues = boss(0.05, 0.05)
    lay_on(piece, "gilt", points + (x, y, z), faces, hues * 0.5, None, True)


def _canopy(piece: Piece, x: float, front: float, back: float, roof: float) -> None:
    """Over the seat: three arches that hang, a cornice of leaves and four spires."""
    timber(piece, (x - 1.00, front + 0.02, roof), (x + 1.00, back, roof + 0.13), shade=1.0)
    timber(piece, (x - 1.03, front - 0.01, roof + 0.11), (x + 1.03, back, roof + 0.17), "gilt", 0.95, 0.018)
    timber(piece, (x - 1.02, front, roof - 0.03), (x + 1.02, front + 0.05, roof + 0.01), "gilt", 0.85, 0.01)

    for index in range(3):
        middle = x - 0.60 + 0.60 * index
        pointed(piece, (middle, front + 0.05), 0.285, roof - 0.46, roof - 0.04, 0.020)
        pointed(piece, (middle, front + 0.05), 0.20, roof - 0.34, roof - 0.13, 0.012, "gilt", 0.75)
        if index:
            pinnacle(piece, (middle - 0.30, front + 0.05, roof - 0.56), 0.12, 0.030)

    for index in range(9):
        points, faces, hues = leaves(3, 70.0, 0.145, 0.030, 0.028)
        lay_on(piece, "gilt", points + (x - 0.88 + 0.22 * index, front + 0.01, roof + 0.155), faces, hues, None, True)
    for side in (-1, 1):
        pinnacle(piece, (x + side * 0.97, front + 0.06, roof + 0.16), 0.72, 0.055)
        pinnacle(piece, (x + side * 0.97, -0.08, roof + 0.16), 0.50, 0.045)


def _helmet(piece: Piece, x: float, high: float) -> None:
    """His helm on a cushion, looking at who walks by."""
    points, faces, _ = rounded((0.25, 0.21), 0.0, 0.13, 0.06, (4, 4))
    lay_on(piece, "cloth", points + (x, -0.22, high - 0.05), faces, np.full(len(points), 1.3), None, True)
    lay(piece, helm(), turned(12.0) @ STANDING, (x, -0.22, high + 0.14), 1.28, 0.95)


def flag(piece: Piece, name: str, x: float, seed: float) -> None:
    """His banner across the wall, for who comes along the carpet to read it."""
    rod(piece, (x, -0.02, HIGH + 0.02), (x, -2.25, HIGH + 0.40), 0.034)
    points, faces, hues = leaves(5, 160.0, 0.26, 0.07, 0.05)
    lay_on(piece, "gilt", points + (x, -0.02, HIGH), faces, hues, None, True)
    across = np.array([[0.0, 1.0, 0.0], [-1.0, 0.0, 0.0], [0.0, 0.0, 1.0]])  # from the wall out, seen from both sides
    torn = (lambda at: 0.13 + 0.10 * np.sin(at * 9.0) * np.sin(at * 23.0 + 1.0) + 0.16 * np.clip(at - 0.55, 0.0, 1.0)) if name == LAST else None
    banner(piece, name, (x, -1.22, HIGH + 0.17), 1.62, 2.75, across, rise=-0.272, seed=seed, folds=0.06, torn=torn)


def stalls(piece: Piece, places: tuple, names: tuple, seed: int) -> None:
    random = np.random.default_rng(seed)
    for index, (x, name) in enumerate(zip(places, names)):
        stall(piece, name, x, random)
        flag(piece, name, x, index * 1.7)


# ---------- behind the captain ----------


def altar(piece: Piece) -> None:
    """Fourteen arches of gilt wood that grow towards the middle, the arms of one of them in each, a candle before it."""
    random, bay = np.random.default_rng(19), 1.20
    figure = Carved(29)
    figure.give(piece) if figure.parts else None
    block_of(piece, "marble", (8.62, 0.42), [(0.14, 0.0), (0.14, 0.16), (0.10, 0.22), (0.02, 0.27), (0.0, 0.32), (0.0, 1.02), (0.03, 1.07), (0.10, 1.13), (0.12, 1.16), (0.12, 1.24)], (0.0, -0.44, 0.0), 0.40, (28, 2))

    for index in range(14):
        x = (index - 6.5) * bay
        near = 1.0 - abs(index - 6.5) / 6.5
        top, last = 3.55 + 1.35 * near**1.3, index == 13
        half = bay / 2.0 - 0.07
        timber(piece, (x - half, -0.34, 1.24), (x + half, -0.24, top + 0.10), "gilt", 0.50)
        panel(piece, "royal", (x, -0.345, (1.30 + top) / 2.0), half * 1.86, top - 1.36, 0.12 if last else 0.62, (0.02, 0.02, 0.98, 0.98))
        pointed(piece, (x, -0.40), half - 0.03, 1.26, top, 0.036)
        pointed(piece, (x, -0.38), half - 0.12, 1.30, top - 0.14, 0.018, "gilt", 0.75)
        shield(piece, SWORN[index], (x, -0.40, 1.24 + (top - 1.24) * 0.47), 0.86, None, 0.08 if last else 0.95, last)
        timber(piece, (x - half, -0.44, top + 0.06), (x + half, -0.24, top + 0.16), "gilt", 0.95, 0.02)
        for row in range(5):  # what fills the gable, pierced
            wide = half * (1.0 - row / 5.0)
            timber(piece, (x - wide, -0.36, top + 0.16 + 0.17 * row), (x + wide, -0.28, top + 0.335 + 0.17 * row), "gilt", 0.55 + 0.07 * row, 0.012)
        crest(piece, (x, -0.36, top + 1.02), 0.34, 7, 190.0)
        for side in (-1, 1):
            rod(piece, (x + side * half, -0.41, top + 0.14), (x + side * 0.04, -0.41, top + 1.03), 0.024)
        pinnacle(piece, (x - bay / 2.0, -0.42, 1.24), top + 0.75 - 1.24 + 0.5 * near, 0.058)
        candle(piece, random, vec(x, -0.74, 1.245), 0.045, 0.34 + 0.12 * random.random(), not last)
        if not last:
            shine(piece, (x, -0.43, 1.95), bay * 1.25, 2.3, ((0.0, -0.35),), 0.80)

    pinnacle(piece, (7.0 * bay, -0.42, 1.24), 3.0, 0.058)
    _rays(piece, 6.95)
    piece.solid((-8.8, -0.9, 0.0), (8.8, 0.0, 4.6))


def _rays(piece: Piece, high: float) -> None:
    """What is over the head of the captain: a sword that stands in a sun, and that was the oath."""
    for index in range(28):
        turn = math.tau * index / 28.0
        long = (1.12, 0.74)[index % 2]
        way = turned(0.0, math.degrees(turn))
        points = np.array([(-0.055, 0.0, 0.40), (0.0, -0.045, 0.40), (0.055, 0.0, 0.40), (0.0, 0.0, long)]) @ way.T + (0.0, -0.36, high)
        lay_on(piece, "gilt", points, [(0, 1, 3), (1, 2, 3)], np.array([0.6, 1.05, 0.6, 1.0]))
    points, faces, hues = boss(0.46, 0.10, 28)
    lay_on(piece, "gilt", points + (0.0, -0.34, high), faces, hues * 0.9, None, True)
    shield(piece, LAST, (0.0, -0.46, high), 0.52, None, 0.8)


def lectern(piece: Piece) -> None:
    """The bird of the tower, in brass, with the book open on its back."""
    wooden(piece, [(0.34, 0.0), (0.35, 0.03), (0.30, 0.07), (0.16, 0.12), (0.07, 0.20), (0.055, 0.30), (0.09, 0.36), (0.10, 0.40), (0.055, 0.46), (0.045, 0.70), (0.075, 0.76), (0.085, 0.79), (0.05, 0.83), (0.12, 0.90), (0.14, 0.93), (0.02, 0.95)], (0.0, 0.0, 0.0), 20, "gilt", 0.92)
    points, faces, hollow = cast(CREATURES / "roc/roc.glb", CREATURES / "roc/roc.glb", "Threat", 1.2, {}, (), 0.16)
    figure = Carved(67)
    figure.put("gilt", standing_on((points, faces, hollow), 0.085, (0.0, 0.0, 0.93)), tint=1.0)
    figure.give(piece)
    lean = turned(-38.0) @ np.array([[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]])
    middle = vec(0.0, 0.10, 1.47)
    for side in (-1, 1):
        cover = np.array([(x, y, z) for y in (-0.035, 0.035) for x, z in ((0.0, -0.20), (side * 0.29, -0.20), (side * 0.29, 0.20), (0.0, 0.20))]) @ lean.T + middle + (0.0, 0.035, 0.0)
        faces = [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3)]
        lay_on(piece, "mahogany", cover, faces if side > 0 else [face[::-1] for face in faces], np.full(8, 0.7), np.zeros((8, 2)) + 0.55)
    panel(piece, "page", tuple(middle + lean @ vec(0.0, -0.012, 0.0)), 0.56, 0.38, 0.75, turn=lean)
    piece.ring_solid(0.32, 0.0, 1.7, 8)


PIECES = {
    "oaths_floor": lambda p: lozenges(p, IVORY * 0.54, SLATE * 0.95), "oaths_star": star,
    "oaths_north": lambda p: stalls(p, NORTH, (*SWORN[:7], LAST), 51), "oaths_south": lambda p: stalls(p, SOUTH, SWORN[7:13], 53),
    "oaths_altar": altar, "oaths_lectern": lectern,
}


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for piece_name, build in PIECES.items():
        shaped = Piece(piece_name)
        build(shaped)
        shaped.finish(slots, 0.0)

    export_kit("oaths_kit.glb")
