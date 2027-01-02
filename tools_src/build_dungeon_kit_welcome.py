"""The entrance of the living armours' keep as the hall where its lord received people: art/dungeons/welcome_kit.glb.

  welcome_floor          4 m of paving: pale and wine-red lozenges with a stud of dark stone between them
  welcome_north          on both sides of the gate, two tapestries: the hunt, and the day they swore
  welcome_west           what is under the windows: the tree of his house with everybody in it struck out, a book of guests
                         nobody has signed for long, his hunting pieces
  welcome_east           a high clock-case, and arms over a chest
  welcome_boar, _wolf    heads of beasts on a board of oak

The owner (02/01): "acho que pode melhorar todas as salas". References: the tapestries of the Lady and the Unicorn for
their grounds of flowers, and the halls of hunting lodges. What is on them is of this game; shapes by Claude.

Usage: python tools_src/build_dungeon_kit_welcome.py   (bpy 5.2 wheel)
"""

import math
import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

from build_dungeon_kit_halls import NICHE_DEEP  # noqa: E402
from build_dungeon_kit_hearth import candle  # noqa: E402
from build_dungeon_kit_sworn import OATH  # noqa: E402
from dungeon_bones import turned, vec  # noqa: E402
from dungeon_masonry import Piece, export_kit  # noqa: E402
from gallery_frames import bracket, lay_on, moulding, SMALL  # noqa: E402
from gallery_sculpture import CREATURES, cast  # noqa: E402
from hall_arts import CRIMSON, IVORY, JET, ball, banner, block_of, lozenges, panel, rod, shine, timber, wooden  # noqa: E402
from stone_figures import STANDING, hang, severed  # noqa: E402


def tapestry(piece: Piece, name: str, x: float, random) -> None:
    """Three metres and a half of wool on a pole, a candle arm on each side of it."""
    wide, tall, head = 3.5, 3.95, 8.35
    rod(piece, (x - wide / 2.0 - 0.18, -0.16, head), (x + wide / 2.0 + 0.18, -0.16, head), 0.045)
    for index in range(8):
        at = x - wide / 2.0 + wide * (index + 0.5) / 8.0
        timber(piece, (at - 0.05, -0.215, head - 0.10), (at + 0.05, -0.105, head + 0.06), "cloth", 1.3, 0.01)
    banner(piece, name, (x, -0.16, head - 0.03), wide, tall, tail=0.0, folds=0.030, light=0.55, seed=x)
    for side in (-1, 1):
        bracket(piece, random, (x + side * (wide / 2.0 + 0.24), 0.0, 5.05), (-35.0, 35.0), 1.2)
    shine(piece, (x, -0.012, 6.1), 5.2, 5.2, ((-2.0, -0.7), (2.0, -0.7)), 1.7)


def north(piece: Piece) -> None:
    random = np.random.default_rng(41)
    tapestry(piece, "hunt", -5.35, random)
    tapestry(piece, "feast", 5.35, random)


def framed(piece: Piece, name: str, middle: tuple, wide: float, tall: float, light: float = 0.8) -> None:
    points, faces, hues = moulding(wide, tall, SMALL, 0.8)
    lay_on(piece, "gilt", points + vec(*middle), faces, hues)
    panel(piece, name, (middle[0], middle[1] - 0.03, middle[2]), wide, tall, light)


def line_of_his_house(piece: Piece, x: float, random) -> None:
    framed(piece, "line", (x, NICHE_DEEP, 2.05), 1.96, 0.98)
    for side in (-1, 1):
        bracket(piece, random, (x + side * 0.95, NICHE_DEEP, 1.12), (0.0,), 0.9)
    shine(piece, (x, NICHE_DEEP - 0.010, 1.95), 2.62, 2.8, ((-0.95, -0.55), (0.95, -0.55)), 0.9)
    _bench(piece, x)


def _bench(piece: Piece, x: float) -> None:
    for side in (-1, 1):
        timber(piece, (x + side * 0.82 - 0.05, -0.26, 0.0), (x + side * 0.82 + 0.05, 0.16, 0.44), shade=0.9)
    timber(piece, (x - 1.0, -0.30, 0.44), (x + 1.0, 0.18, 0.50), shade=1.1)
    timber(piece, (x - 0.96, -0.27, 0.50), (x + 0.96, 0.15, 0.58), "cloth", 1.2, 0.035)
    piece.solid((x - 1.0, -0.30, 0.0), (x + 1.0, 0.1, 0.55))


def book_of_guests(piece: Piece, x: float, random) -> None:
    """A table with a cloth, the book open on it, a pen, two candles."""
    block_of(piece, "mahogany", (0.95, 0.34), [(0.02, 0.0), (0.02, 0.10), (-0.06, 0.14), (-0.06, 0.74), (0.0, 0.78), (0.06, 0.82), (0.06, 0.88)], (x, -0.08, 0.0), 0.95, (4, 2))
    timber(piece, (x - 0.42, -0.50, 0.88), (x + 0.42, 0.28, 0.892), "cloth", 1.35, 0.004)
    timber(piece, (x - 0.42, -0.51, 0.46), (x + 0.42, -0.495, 0.89), "cloth", 1.2, 0.004)
    lean = turned(-66.0)
    panel(piece, "page", (x, -0.14, 1.04), 0.76, 0.52, 0.95, turn=lean)
    timber(piece, (x - 0.40, -0.36, 0.892), (x + 0.40, 0.08, 0.935), "mahogany", 0.6)
    for side in (-1, 1):
        wooden(piece, [(0.085, 0.0), (0.09, 0.015), (0.03, 0.05), (0.022, 0.12), (0.04, 0.16), (0.022, 0.20), (0.022, 0.30), (0.060, 0.34), (0.060, 0.355), (0.02, 0.36)], (x + side * 0.72, -0.06, 0.88), 14, "gilt")
        candle(piece, random, vec(x + side * 0.72, -0.06, 1.235), 0.026, 0.22 - 0.06 * side, True)
    shine(piece, (x, NICHE_DEEP - 0.010, 1.85), 2.62, 2.8, ((-0.72, -0.35), (0.72, -0.35)), 0.95)
    hang(piece, OATH, turned(-3.0) @ STANDING, (x, NICHE_DEEP - 0.20, 2.62), 1.55, 1.0)
    for way in (-1, 1):
        hang(piece, "lanca", turned(0.0, way * 52.0) @ STANDING, (x, NICHE_DEEP - 0.07 - 0.03 * (way > 0), 2.45), 0.92, 0.95)
    piece.solid((x - 1.0, -0.48, 0.0), (x + 1.0, 0.1, 1.2))


def west(piece: Piece) -> None:
    random = np.random.default_rng(43)
    line_of_his_house(piece, -2.0, random)
    book_of_guests(piece, 2.0, random)
    _bench(piece, 6.0)


def trophy(piece: Piece, name: str) -> None:
    """The head of one he killed, or said he did: cut at the neck, on a board."""
    model, clip, seconds, way, far, size, lift = {
        "boar": ("boar/boar.glb", "Idle", 0.2, (0.0, 1.0, 0.0), None, 1.0, 0.0), "wolf": ("wolf/wolf.glb", "Howl", 0.0, (0.0, 1.0, 0.0), None, 1.25, 0.0),
    }[name]
    shape = cast(CREATURES / model, CREATURES / model, clip, seconds, {}, (), 0.012)
    points = shape[0]
    long = float(np.ptp(points[:, 1]))
    far = points[:, 1].min() + long * (0.36 if name == "boar" else 0.34)
    points, faces, hollow = severed(shape, way, far, 0.001, 0.05)
    faces = np.asarray(faces)
    kept = points[:, 1] < far - 0.002
    faces = faces[kept[faces].any(1)]
    used = np.unique(faces)
    middle = vec((points[used, 0].min() + points[used, 0].max()) / 2.0, far, (points[used, 2].min() + points[used, 2].max()) / 2.0)
    grown = (points - middle) * size * (1.55 if name == "boar" else 1.35)
    lay_on(piece, "bronze", grown + (0.0, -0.05, lift), faces, np.clip(0.95 - 0.5 * hollow, 0.2, 1.0), None, True)
    reach = float(np.ptp(grown[used][:, 2])) * 0.5 + 0.16
    outline = [(reach * 0.82 * math.sin(one), reach * (math.cos(one) if math.cos(one) > 0 else 1.25 * math.cos(one))) for one in np.linspace(0, math.tau, 20, endpoint=False)]
    piece.prism("mahogany", outline, -0.07, 0.0, shade=0.95)
    piece.prism("gilt", [(a * 1.06, b * 1.06) for a, b in outline], -0.045, 0.0, shade=0.8)


def east(piece: Piece) -> None:
    random = np.random.default_rng(47)
    line = -6.0
    framed(piece, "sky_north", (line, NICHE_DEEP, 2.1), 1.5, 1.5, 0.8)
    for side in (-1, 1):
        bracket(piece, random, (line + side * 1.02, NICHE_DEEP, 1.55), (0.0,), 0.9)
    shine(piece, (line, NICHE_DEEP - 0.010, 1.95), 2.62, 2.8, ((-1.0, -0.2), (1.0, -0.2)), 0.9)
    _bench(piece, line)
    book_of_arms(piece, -2.0)


def book_of_arms(piece: Piece, x: float) -> None:
    """A chest of oak, and a fan of blades over it."""
    block_of(piece, "mahogany", (0.92, 0.32), [(0.03, 0.0), (0.03, 0.10), (0.0, 0.13), (0.0, 0.62), (0.03, 0.66), (0.03, 0.70), (-0.02, 0.80), (-0.12, 0.86)], (x, -0.02, 0.0), 1.0, (4, 2))
    for a in (-0.62, 0.0, 0.62):
        timber(piece, (x + a - 0.05, -0.372, 0.02), (x + a + 0.05, -0.345, 0.72), "gilt", 0.7, 0.006)
    ball(piece, "gilt", (x, -0.385, 0.58), 0.05)
    for index in range(7):
        lean = -63.0 + 21.0 * index
        hang(piece, "espada_longa", turned(0.0, lean) @ STANDING, (x + 0.34 * math.sin(math.radians(lean)), NICHE_DEEP - 0.07, 1.42 + 0.34 * math.cos(math.radians(lean))), 1.25, 0.95)
    hang(piece, "broquel", turned(-3.0) @ STANDING, (x, NICHE_DEEP - 0.16, 1.48), 1.5, 1.0)
    piece.solid((x - 0.95, -0.36, 0.0), (x + 0.95, 0.1, 0.9))


PIECES = {
    "welcome_floor": lambda p: lozenges(p, vec(0.205, 0.175, 0.140), vec(0.100, 0.028, 0.025), JET * 1.3), "welcome_north": north, "welcome_west": west, "welcome_east": east,
    "welcome_boar": lambda p: trophy(p, "boar"), "welcome_wolf": lambda p: trophy(p, "wolf"),
}


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for piece_name, build in PIECES.items():
        shaped = Piece(piece_name)
        build(shaped)
        shaped.finish(slots, 0.0)

    export_kit("welcome_kit.glb")
