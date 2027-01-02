"""The collection of the lord of the living armours' keep, in its long gallery: art/dungeons/gallery_kit.glb.

  gallery_floor          4 m of polished paving: pale octagons with a dark stone at every corner
  gallery_west           five great landscapes over the arches, and what stands in the ten niches under them
  gallery_east           the twelve niches under the windows
  gallery_south          two long views over the last arches, and their six niches
  gallery_lake, _river   the two pictures on the wall of the archers' landing
  gallery_knight, _mage  an armour that charges and one that prays, in marble, on their pedestals
  gallery_roc            the great bird in bronze, with a rope round it: the middle of the gallery
  gallery_wolf           one that howls, in marble
  gallery_case_blades, _case_crown   what he kept under glass
  gallery_bench, _easel  where one sits to look, and the portrait nobody finished

The owner (01/01): "não entendi direito o que são esses muros [...] Nessa sala talvez seja interessante uma galeria de
arte, tipo museu, uma coleção de um nobre". The low walls were there for the hero to hide from the archers behind them;
now what stands in the middle does that. Everything in it is of this game: our own trailer painted over
(paint_gallery.py), our creatures and our armours. What to show and where is the Claude's.

Same rules as build_dungeon_kit.py: one node per piece, slots by name, -Y is Godot +Z, origin on the floor; what hangs on
a wall has its back to +Y, and the wall is y = 0.

Usage: python tools_src/build_dungeon_kit_gallery.py   (bpy 5.2 wheel)
"""

import math
import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

from build_dungeon_kit_halls import NICHE_DEEP  # noqa: E402
from build_dungeon_kit_hearth import spun  # noqa: E402
from build_dungeon_kit_sworn import OATH, moulded, rounded  # noqa: E402
from dungeon_bones import curve, tube, turned, vec  # noqa: E402
from dungeon_masonry import UV_SIZES, Piece, export_kit  # noqa: E402
from gallery_frames import SMALL, boss, bracket, canvas, grain, hung, lay_on, leaves  # noqa: E402
from gallery_sculpture import ARMOR_MOVES, CREATURES, STAFF_HOLD, bust, cast, pedestal, standing_on  # noqa: E402
from stone_figures import STANDING, Carved, hang, moved  # noqa: E402

UV_SIZES |= {"marble": 1.3, "pavement": 1.3, "bronze": 1.0, "gilt": 1.0, "glaze": 1.0, "case_glass": 1.0, "candle_glow": 1.0, "oil": None, "mahogany": UV_SIZES["wood"]}

GREAT, GREAT_HIGH, LEAN = (4.8, 2.7), 6.42, 4.0
UPRIGHT, UPRIGHT_HIGH = (1.2, 1.68), 2.28
PALE, DARK = vec(0.375, 0.362, 0.348), vec(0.062, 0.066, 0.078)  # of the paving
LIFT = 0.92  # a pedestal of the floor
SILL, STANDS = 0.51, 0.98  # of a niche: the shelf at its foot, and what the block on it holds
CARVED = 0.74  # how pale the marble of a figure is: any paler, and the light of a window takes the chisel out of it
HUES = {"blue": vec(0.055, 0.12, 0.34), "white": vec(0.80, 0.79, 0.72), "gold": vec(0.62, 0.42, 0.13), "clay": vec(0.46, 0.17, 0.075), "black": vec(0.035, 0.033, 0.04), "green": vec(0.10, 0.26, 0.19)}


# ---------- the floor ----------


def paving(piece: Piece) -> None:
    """The same whichever way it is turned: the plan turns its tiles at random."""
    cut, joint, edge, deep = 0.30, 0.012, 0.016, 0.014
    piece.prism("dark", [(-2, -2), (2, -2), (2, 2), (-2, 2)], -0.30, -deep, "Z", 1.0)

    for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        far = 1.0 - joint
        outline = [(-far + cut, -far), (far - cut, -far), (far, -far + cut), (far, far - cut), (far - cut, far), (-far + cut, far), (-far, far - cut), (-far, -far + cut)]
        _slab(piece, outline, (x, y), edge, deep, PALE * piece.random.uniform(0.86, 1.08) * (1.0, piece.random.uniform(0.985, 1.01), piece.random.uniform(0.96, 1.02)))

    small = cut - joint * 1.5

    for x in (-2, 0, 2):
        for y in (-2, 0, 2):
            outline = [(a, b) for a, b in ((0, -small), (small, 0), (0, small), (-small, 0)) if abs(x + a) <= 2.0 and abs(y + b) <= 2.0]
            outline = outline if len(outline) == 4 else _inside(outline, x, y)
            _slab(piece, outline, (x, y), edge if len(outline) == 4 else 0.0, deep, DARK * piece.random.uniform(0.85, 1.25))

    piece.solid((-2.0, -2.0, -0.45), (2.0, 2.0, 0.0))


def _inside(outline: list, x: float, y: float) -> list:
    """What of a dark stone is in this tile: a half at the side of it, a quarter at its corner."""
    points = outline + [(0.0, 0.0)] if len(outline) == 2 else outline
    middle = np.mean(points, 0)

    return sorted(points, key=lambda one: math.atan2(one[1] - middle[1], one[0] - middle[0]))


def _slab(piece: Piece, outline: list, place: tuple, edge: float, deep: float, hue: np.ndarray) -> None:
    """One stone, its edge taken off."""
    ring = np.array(outline, float)
    inner = ring * (1.0 - edge / np.abs(ring).max())
    count = len(ring)
    points = np.array([(x, y, -deep) for x, y in ring] + [(x, y, 0.0) for x, y in inner]) + (*place, 0.0)
    faces = [tuple(range(count, count * 2))] + [(i, (i + 1) % count, (i + 1) % count + count, i + count) for i in range(count)]
    lay_on(piece, "pavement", points, faces, np.concatenate([np.tile(hue * 0.45, (count, 1)), np.tile(hue, (count, 1))]))


# ---------- what stands in a niche ----------


def column(figure: Carved, tall: float, half: float, place: tuple) -> None:
    figure.put("marble", moved(pedestal((half, half), tall, (2, 2)), np.eye(3), place), tint=0.66, sharp=True)


VASES = {
    # (radius, height) from the foot up, how high its belt of pattern is, what it is painted with
    "urn": (((0.105, 0.0), (0.115, 0.02), (0.085, 0.05), (0.055, 0.10), (0.060, 0.14), (0.125, 0.20), (0.195, 0.31), (0.225, 0.44), (0.222, 0.55), (0.190, 0.64), (0.135, 0.70), (0.115, 0.75), (0.120, 0.79), (0.165, 0.84), (0.172, 0.855), (0.150, 0.85), (0.100, 0.80)), (0.36, 0.60), ("blue", "white", "gold")),
    "jar": (((0.100, 0.0), (0.110, 0.015), (0.130, 0.10), (0.185, 0.26), (0.222, 0.42), (0.225, 0.52), (0.200, 0.62), (0.140, 0.69), (0.095, 0.72), (0.085, 0.75), (0.092, 0.79), (0.100, 0.80), (0.082, 0.795), (0.070, 0.75)), (0.28, 0.58), ("white", "blue", "blue")),
    "amphora": (((0.075, 0.0), (0.090, 0.015), (0.080, 0.035), (0.040, 0.07), (0.065, 0.13), (0.130, 0.25), (0.185, 0.40), (0.198, 0.52), (0.178, 0.62), (0.110, 0.70), (0.062, 0.75), (0.052, 0.82), (0.056, 0.90), (0.092, 0.94), (0.098, 0.96), (0.075, 0.96), (0.045, 0.90)), (0.42, 0.63), ("clay", "black", "black")),
}


BUSTS = {"warrior_bust": "warrior", "mage_bust": "mage", "archer_bust": "archer", "assassin_bust": "assassin"}


def vase(piece: Piece, kind: str, place: tuple, size: float = 1.0) -> None:
    """Turned on a wheel and painted: a belt of waves between two rules, rays at its foot."""
    profile, (low, high), (ground, ink, trim) = VASES[kind]
    sides = 32
    line = curve(np.array(profile, float), 40)
    points, faces, _ = spun([tuple(one) for one in line], sides)
    around, up = np.arctan2(points[:, 1], points[:, 0]), points[:, 2]
    inked = np.zeros(len(points))
    middle = (low + high) / 2.0
    inked = np.maximum(inked, (np.abs(up - middle - 0.045 * np.sin(around * 8.0)) < 0.030) * 1.0)
    inked = np.maximum(inked, ((up < low - 0.05) & (up > 0.13) & (np.abs(np.sin(around * 10.0)) > (up - 0.13) / (low - 0.10))) * 1.0)
    ruled = np.maximum.reduce([np.abs(up - at) < 0.011 for at in (low, low - 0.03, high, high + 0.03)]) * 1.0
    hues = HUES[ground] * (1.0 - inked[:, None]) + HUES[ink] * inked[:, None]
    hues = hues * (1.0 - ruled[:, None]) + HUES[trim] * ruled[:, None]
    hues = np.where((up > line[:, 1].max() - 0.03)[:, None], HUES[trim], hues)
    lay_on(piece, "glaze", points * size + place, faces, hues, None, True)

    if kind != "jar":
        top, side = (0.86, 0.045) if kind == "amphora" else (0.74, 0.120)
        for way in (-1, 1):
            path = curve([(way * side, 0, top), (way * (side + 0.13), 0, top + 0.01), (way * 0.235, 0, top - 0.13), (way * 0.180, 0, high - 0.02)], 12)
            points, faces, _ = tube(path, np.full(12, 0.014), 7, (0, 1, 0))
            lay_on(piece, "glaze", points * size + place, faces, np.tile(HUES[trim], (len(points), 1)), None, True)


def on_column(piece: Piece, figure: Carved, kind: str, x: float) -> None:
    """A vase, or the bust of somebody he knew, on a block that stands on the sill of its niche: the plinth of the wall passes
    in front of the niches, and cut in two a column that stood on the floor."""
    piece.span("marble", (x - 1.18, -0.14, 0.455), (x + 1.18, NICHE_DEEP, SILL), 0.014, 0.56)
    column(figure, STANDS - SILL, 0.22, (x, 0.13, SILL))

    if kind in VASES:
        vase(piece, kind, (x, 0.13, STANDS), 1.3)
    else:
        figure.put("marble", moved(bust(BUSTS[kind]), turned(0.0, 0.0, 14.0 if x > 0 else -14.0), (x, 0.13, STANDS - 0.002), 1.34), tint=CARVED)


def trophy(piece: Piece, x: float) -> None:
    """A shield over two crossed swords, on the back of the niche."""
    for way in (-1, 1):
        hang(piece, "espada_longa", turned(0.0, way * 38.0) @ STANDING, (x - way * 0.46, NICHE_DEEP - 0.07 - 0.03 * (way > 0), 1.72), 1.28, 0.95)

    hang(piece, OATH, turned(-3.0) @ STANDING, (x, NICHE_DEEP - 0.20, 2.34), 1.45, 1.0)


def upright(piece: Piece, name: str, x: float, random) -> None:
    """A picture on the back of a niche between two candles, and the brass that says what it is."""
    wide, tall = UPRIGHT
    aside, low = wide / 2.0 + 0.40, -0.36
    hung(piece, name, UPRIGHT, (x, NICHE_DEEP, UPRIGHT_HIGH), SMALL, 1.0, 0.0, ((-aside, low + 0.3), (aside, low + 0.3)), 1.1, 0.55, (2.6, 2.7))
    for way in (-1, 1):
        bracket(piece, random, (x + way * aside, NICHE_DEEP, UPRIGHT_HIGH + low), (0.0,), 0.9)
    label(piece, (x, NICHE_DEEP - 0.012, UPRIGHT_HIGH - tall / 2.0 - 0.30))


def miniatures(piece: Piece, x: float, random) -> None:
    """Six small ones, as close as they will go."""
    names = ("nest", "mill", "farewell", "minaret", "arches", "bay")
    for index, name in enumerate(names):
        hung(piece, name, (0.50, 0.50), (x + (index % 2 - 0.5) * 0.80, NICHE_DEEP, 1.28 + (index // 2) * 0.78), SMALL, 0.72, 0.0, ((-0.9, 0.0), (0.9, 0.0)), 1.1, 0.6, (2.4, 2.9) if index == 2 else ())
    for way in (-1, 1):
        bracket(piece, random, (x + way * 1.02, NICHE_DEEP, 1.75), (0.0,), 0.9)


def label(piece: Piece, place: tuple) -> None:
    x, y, z = place
    piece.block("gilt", place, (0.40, 0.022, 0.11), chamfer=0.007, shade=0.95)
    for row, half in ((0.018, 0.13), (-0.018, 0.09)):
        piece.span("dark", (x - half, y - 0.0125, z + row - 0.005), (x + half, y - 0.0105, z + row + 0.005), 0.0)


def niches(piece: Piece, kinds: dict, seed: int) -> None:
    """kinds: {where along the wall: what is there}: a picture of the sheet, or one of these."""
    random, figure = np.random.default_rng(seed), Carved(seed)

    for x, kind in kinds.items():
        if kind in VASES or kind in BUSTS:
            on_column(piece, figure, kind, x)
        elif kind == "arms":
            trophy(piece, x)
        elif kind == "miniatures":
            miniatures(piece, x, random)
        else:
            upright(piece, kind, x, random)

    figure.give(piece)


def great(piece: Piece, name: str, x: float, random) -> None:
    """One of the landscapes over the arches, its head leaning into the gallery, between two brackets of three candles."""
    wide, tall = GREAT
    aside, low = wide / 2.0 + 0.66, -0.72
    hung(piece, name, GREAT, (x, 0.0, GREAT_HIGH), lean=LEAN, flames=((-aside, low + 0.35), (aside, low + 0.35)), far=2.9, least=0.52, halo=(7.3, 4.3))
    for way in (-1, 1):
        bracket(piece, random, (x + way * aside, 0.0, GREAT_HIGH + low), (-52.0, 0.0, 52.0), 1.25)


def west(piece: Piece) -> None:
    random = np.random.default_rng(3)
    for x, name in ((-16.0, "wheat"), (-8.0, "city"), (0.0, "tree"), (8.0, "autumn"), (16.0, "turtle")):
        great(piece, name, x, random)
    niches(piece, {-18.0: "warrior", -14.0: "urn", -10.0: "mage", -6.0: "archer_bust", -2.0: "miniatures", 2.0: "amphora", 6.0: "assassin", 10.0: "arms", 14.0: "archer", 18.0: "jar"}, 41)


def east(piece: Piece) -> None:
    niches(piece, {-22.0: "jar", -18.0: "tower", -14.0: "arms", -10.0: "aqueduct", -6.0: "urn", -2.0: "duel", 2.0: "warrior_bust", 6.0: "roc", 10.0: "amphora", 14.0: "arms", 18.0: "storm", 22.0: "urn"}, 43)


def south(piece: Piece) -> None:
    random = np.random.default_rng(7)
    for x, name in ((-6.0, "village"), (6.0, "orchard")):
        hung(piece, name, (5.0, 1.756), (x, 0.0, 6.12), grown=0.86, lean=3.0, flames=((-3.1, -0.1), (3.1, -0.1)), far=2.9, least=0.52, halo=(7.2, 3.6))
        for way in (-1, 1):
            bracket(piece, random, (x + way * 3.1, 0.0, 5.7), (-40.0, 40.0), 1.2)
    niches(piece, {-10.0: "amphora", -6.0: "mage_bust", -2.0: "arms", 2.0: "arms", 6.0: "assassin_bust", 10.0: "urn"}, 47)


def low_picture(piece: Piece, name: str) -> None:
    """On the rough stone under the landing, by the light of the braziers of its stair."""
    hung(piece, name, (2.7, 1.52), (0.0, 0.0, 1.66), grown=0.72, flames=((-1.9, 0.0), (1.9, 0.0)), far=1.9, least=0.2)
    label(piece, (0.0, -0.02, 0.58))


# ---------- what stands in the middle ----------


def sculpture(piece: Piece, slot: str, shape: tuple, half: float, size: float, turn: float = 0.0, lift: float = LIFT, block: str = "marble") -> None:
    """A figure on its pedestal, with the brass of its name."""
    figure = Carved(61)
    figure.put(block, pedestal((half, half), lift, (6, 6)), tint=0.62 if block == "marble" else 1.0, sharp=True)
    figure.put(slot, standing_on(shape, size, (0.0, 0.0, lift - 0.004), turn), tint=CARVED if slot == "marble" else 1.0)
    figure.give(piece)
    label(piece, (0.0, -half - 0.012, lift * 0.56))
    piece.solid((-half - 0.13, -half - 0.13, 0.0), (half + 0.13, half + 0.13, lift))
    piece.ring_solid(half * 0.86, lift, lift + 1.7, 8, math.pi / 8.0)


def knight(piece: Piece) -> None:
    arms = {"hand_r": ("espada_longa", None), "hand_l": ("escudo_do_juramento", None)}
    sculpture(piece, "marble", cast(CREATURES / "living_armor/living_armor_warrior.glb", ARMOR_MOVES, "Warrior_Rush", 24 / 30, arms, ("M_ArmorEyes",), 0.011), 0.74, 1.32, 18.0)


def mage(piece: Piece) -> None:
    arms = {"hand_r": ("cajado", STAFF_HOLD)}
    sculpture(piece, "marble", cast(CREATURES / "living_armor/living_armor_mage.glb", ARMOR_MOVES, "Mage_Mend", 1.0, arms, ("M_ArmorEyes",), 0.011), 0.74, 1.38, -14.0)


def wolf(piece: Piece) -> None:
    sculpture(piece, "marble", cast(CREATURES / "wolf/wolf.glb", CREATURES / "wolf/wolf.glb", "Howl", 1.3), 0.74, 1.35, 24.0, 0.8)


def roc(piece: Piece) -> None:
    """The bird of the tower, as it stands over its nest when somebody comes near."""
    drum = [(1.18, -0.05), (1.18, 0.12), (1.12, 0.17), (1.05, 0.20), (1.00, 0.26), (0.98, 0.32), (0.98, 0.72), (1.02, 0.77), (1.08, 0.80), (1.12, 0.84), (1.12, 0.94), (1.06, 0.98), (0.001, 0.985)]
    figure = Carved(67)
    points, faces, _ = spun(drum, 36)
    figure.put("marble", (points, faces, np.zeros(len(points))), tint=0.62, sharp=True)
    points, faces, hollow = cast(CREATURES / "roc/roc.glb", CREATURES / "roc/roc.glb", "Threat", 1.2, {}, (), 0.034)
    figure.put("bronze", standing_on((points, faces, hollow), 0.335, (0.0, 0.0, 0.98)), tint=1.0)
    figure.give(piece)
    label(piece, (0.0, -0.995, 0.52))
    piece.ring_solid(1.15, 0.0, 0.98, 12)
    piece.ring_solid(0.72, 0.98, 3.1, 8)
    _ropes(piece, 2.15, 8)


def _ropes(piece: Piece, far: float, count: int) -> None:
    """Brass posts in a ring, and a rope that hangs from one to the next."""
    for index in range(count):
        here, there = (math.tau * (index + step + 0.5) / count for step in (0, 1))
        x, y = far * math.cos(here), far * math.sin(here)
        points, faces, _ = spun([(0.15, 0.0), (0.152, 0.018), (0.12, 0.034), (0.045, 0.05), (0.022, 0.075), (0.020, 0.84), (0.034, 0.855), (0.034, 0.88), (0.022, 0.895), (0.046, 0.925), (0.050, 0.95), (0.040, 0.98), (0.001, 0.996)], 12)
        lay_on(piece, "gilt", points + (x, y, 0.0), faces, np.clip(0.6 + points[:, 2] * 0.5, 0.0, 1.0), None, True)
        ends = np.array([(x, y, 0.868), (far * math.cos(there), far * math.sin(there), 0.868)])
        share = np.linspace(0.0, 1.0, 11)[:, None]
        path = ends[0] * (1.0 - share) + ends[1] * share
        path[:, 2] -= 0.26 * (1.0 - (share[:, 0] * 2.0 - 1.0) ** 2)
        points, faces, _ = tube(path, np.full(11, 0.021), 7)
        lay_on(piece, "cloth", points, faces, np.full(len(points), 1.0), None, True)
    # over the eyes of an armour that walks round it (0.95), under the arrow that flies over the rope (1.0)
    piece.ring_solid(far + 0.04, 0.0, 0.98, count, math.pi / count)


def _case(piece: Piece, half: tuple, table: float, top: float) -> None:
    """A table of dark wood with a box of glass on it, its edges of brass."""
    wide, long = half
    foot = [(0.05, 0.0), (0.05, 0.09), (0.02, 0.12), (0.0, 0.14), (0.0, table - 0.12), (0.02, table - 0.10), (0.05, table - 0.07), (0.05, table - 0.02), (0.03, table)]
    points, faces, _ = moulded(half, foot, (6, 4))
    lay_on(piece, "mahogany", points, faces, np.clip(0.62 + 0.4 * points[:, 2] / table, 0.0, 1.0), grain(points, 0.1))

    for way in (-1, 1):  # a panel on each of its long sides, in a thread of brass
        for x in (-wide / 2.0, wide / 2.0):
            for low, high in (((x - wide * 0.40, 0.24), (x + wide * 0.40, 0.255)), ((x - wide * 0.40, table - 0.215), (x + wide * 0.40, table - 0.20)), ((x - wide * 0.40, 0.24), (x - wide * 0.40 + 0.015, table - 0.20)), ((x + wide * 0.40 - 0.015, 0.24), (x + wide * 0.40, table - 0.20))):
                piece.span("gilt", (low[0], min(way * long, way * (long + 0.008)), low[1]), (high[0], max(way * long, way * (long + 0.008)), high[1]), 0.0, 0.9)

    for x in (-1, 1):
        for y in (-1, 1):
            piece.span("gilt", (x * wide - 0.011, y * long - 0.011, table), (x * wide + 0.011, y * long + 0.011, top), 0.0, 1.0)

    for high in (table + 0.008, top):
        for way in (-1, 1):
            piece.span("gilt", (-wide - 0.012, way * long - 0.012, high - 0.01), (wide + 0.012, way * long + 0.012, high + 0.01), 0.0, 1.0)
            piece.span("gilt", (way * wide - 0.012, -long - 0.012, high - 0.01), (way * wide + 0.012, long + 0.012, high + 0.01), 0.0, 1.0)

    piece.span("case_glass", (-wide, -long, table + 0.01), (wide, long, top), 0.0, 1.0)
    piece.solid((-wide - 0.06, -long - 0.06, 0.0), (wide + 0.06, long + 0.06, top))


def _velvet(piece: Piece, half: tuple, low: float, high: float, edge: float = 0.03) -> None:
    points, faces, _ = rounded(half, low, high, edge, (6, 4))
    lay_on(piece, "cloth", points, faces, np.clip(0.75 + 0.5 * (points[:, 2] - low) / max(high - low, 0.01), 0.0, 1.15), None, True)


def case_blades(piece: Piece) -> None:
    """The blades of four people, laid side by side."""
    _case(piece, (0.95, 0.42), 0.92, 1.44)
    _velvet(piece, (0.86, 0.34), 0.92, 0.985)
    flat = np.array([[0.0, 1.0, 0.0], [0.0, 0.0, 1.0], [1.0, 0.0, 0.0]])  # the blade along +X, lying on its side

    for name, x, y, size in (("espada_longa", -0.60, -0.22, 1.0), ("espada_curta", -0.42, -0.06, 1.05), ("adaga", -0.62, 0.11, 1.5), ("adaga", 0.10, 0.11, 1.5), ("maca", -0.45, 0.25, 0.95)):
        hang(piece, name, flat, (x, y, 1.022), size, 1.0)


def case_crown(piece: Piece) -> None:
    """A crown nobody in the keep remembers the head of."""
    _case(piece, (0.44, 0.44), 1.06, 1.66)
    _velvet(piece, (0.27, 0.27), 1.06, 1.20, 0.07)
    where = vec(0.0, 0.0, 1.195)
    points, faces, _ = spun([(0.128, 0.0), (0.134, 0.004), (0.134, 0.050), (0.128, 0.054), (0.122, 0.050), (0.122, 0.004), (0.128, 0.0)], 32)
    lay_on(piece, "gilt", points + where, faces, np.full(len(points), 1.0), None, True)

    for index in range(8):
        turn = turned(0.0, 0.0, 45.0 * index)
        tall = index % 2 == 0
        points, faces, hues = leaves(3 if tall else 1, 120.0, 0.088 if tall else 0.055, 0.015, 0.012)
        for side in (1.0, -1.0):  # it is seen from within too
            lay_on(piece, "gilt", (points * (1.0, side, 1.0) + (0.0, -0.129, 0.046)) @ turn.T + where, faces if side > 0 else [face[::-1] for face in faces], hues, None, True)
        points, faces, _ = boss(0.013 if tall else 0.009, 0.012, 8)
        lay_on(piece, "crystal" if tall else "ember", (points + (0.0, -0.133, 0.027)) @ turn.T + where, faces, np.full(len(points), 0.9), None, True)


def bench(piece: Piece) -> None:
    leg = [(0.045, 0.0), (0.048, 0.02), (0.030, 0.05), (0.024, 0.10), (0.040, 0.17), (0.044, 0.22), (0.026, 0.28), (0.030, 0.34), (0.045, 0.36)]

    for x in (-0.84, 0.0, 0.84):
        for y in (-0.19, 0.19):
            points, faces, _ = spun(leg, 12)
            lay_on(piece, "mahogany", points + (x, y, 0.0), faces, np.full(len(points), 0.9), grain(points, 0.3), True)

    piece.span("mahogany", (-0.95, -0.27, 0.35), (0.95, 0.27, 0.42), 0.012, 1.0)
    piece.span("gilt", (-0.955, -0.275, 0.405), (0.955, 0.275, 0.418), 0.004, 0.9)
    _velvet(piece, (0.93, 0.25), 0.415, 0.52, 0.045)
    piece.solid((-0.96, -0.28, 0.0), (0.96, 0.28, 0.50))


def easel(piece: Piece) -> None:
    """The last portrait he asked for, a stool and the paints on it. Who sat for it was called to the gate."""
    lean = turned(-9.0)
    wide, tall = 0.92, 1.29

    for x in (-1, 1):
        piece.beam("wood", (x * 0.46, -0.30, 0.0), (x * 0.05, 0.06, 2.34), 0.055, 0.04, 0.95)
    piece.beam("wood", (0.0, 0.62, 0.0), (0.0, 0.07, 2.20), 0.05, 0.04, 0.85)
    piece.beam("wood", (-0.36, -0.20, 0.62), (0.36, -0.20, 0.62), 0.06, 0.05, 0.9)
    piece.beam("wood", (-0.52, -0.25, 0.80), (0.52, -0.25, 0.80), 0.13, 0.035, 1.0)
    middle = vec(0.0, -0.20, 0.83) + lean @ vec(0.0, 0.0, tall / 2.0)
    _bare(piece, "unfinished", wide, tall, lean, middle)

    for turn in (30.0, 150.0, 270.0):
        way = turned(0.0, 0.0, turn) @ vec(1.0, 0.0, 0.0)
        piece.beam("wood", vec(0.98, -0.34, 0.0) + way * 0.19, vec(0.98, -0.34, 0.50) + way * 0.10, 0.045, 0.045, 0.85)
    piece.lathe("wood", [(0.19, 0.0), (0.20, 0.012), (0.20, 0.04), (0.18, 0.05)], 16, (0.98, -0.34, 0.50), 1.0, True)
    points, faces, _ = spun([(0.15, 0.0), (0.155, 0.006), (0.15, 0.014), (0.001, 0.0145)], 20)
    lay_on(piece, "mahogany", points * (1.0, 0.74, 1.0) + (0.98, -0.34, 0.552), faces, np.full(len(points), 1.1), grain(points[:, [0, 2, 1]], 0.5))

    for index, hue in enumerate((vec(0.62, 0.05, 0.04), vec(0.05, 0.10, 0.36), vec(0.75, 0.68, 0.50), vec(0.05, 0.045, 0.05), vec(0.55, 0.33, 0.07))):
        points, faces, _ = boss(0.022, 0.012, 8)
        spot = turned(0.0, 0.0, 40.0 + 52.0 * index) @ vec(0.105, 0.0, 0.0) * (1.0, 0.74, 1.0) + (0.98, -0.34, 0.565)
        lay_on(piece, "glaze", points @ turned(-90.0).T + spot, faces, np.tile(hue, (len(points), 1)), None, True)

    piece.solid((-0.5, -0.34, 0.0), (0.5, 0.30, 2.1))
    piece.solid((0.79, -0.54, 0.0), (1.18, -0.14, 0.56))


def _bare(piece: Piece, name: str, wide: float, tall: float, turn: np.ndarray, middle: np.ndarray) -> None:
    """A canvas on its stretcher, without a frame."""
    points, faces, hues, spots = canvas(name, wide, tall, [], 1.0, 0.30)
    lay_on(piece, "oil", points @ turn.T + middle, faces, hues, spots)
    x, z = wide / 2.0, tall / 2.0
    box = np.array([(a * x, -0.029 if front else 0.0, b * z) for front in (1, 0) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    sides = [(0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0), (5, 4, 7, 6)]
    lay_on(piece, "canvas", box @ turn.T + middle, sides, np.full(8, 0.8))


PIECES = {
    "gallery_floor": paving, "gallery_west": west, "gallery_east": east, "gallery_south": south,
    "gallery_lake": lambda p: low_picture(p, "lake"), "gallery_river": lambda p: low_picture(p, "river"),
    "gallery_knight": knight, "gallery_mage": mage, "gallery_wolf": wolf, "gallery_roc": roc,
    "gallery_case_blades": case_blades, "gallery_case_crown": case_crown, "gallery_bench": bench, "gallery_easel": easel,
}


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for piece_name, build in PIECES.items():
        shaped = Piece(piece_name)
        build(shaped)
        shaped.finish(slots, 0.0)

    export_kit("gallery_kit.glb")
