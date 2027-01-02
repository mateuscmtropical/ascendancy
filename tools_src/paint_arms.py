"""The arms of the fourteen who swore, the sky of the star chamber and the tapestries of the hall, on the one sheet all of
them are hung from (tools_src/arms_sheet.py): art/dungeons/arms.png.

The beasts on them are the creatures of this very game, seen from the side (gallery_sculpture.cast) and drawn in three
tones, as a weaver does. The divisions of a shield and the rows of banners are those of the chapel of the Garter; who
bears what is the Claude's.

Usage: python tools_src/paint_arms.py [out.png]   (Pillow, numpy, and the bpy wheel for what gallery_sculpture imports)
"""

import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

from arms_sheet import ARMS, BEASTS, GAP, PLACES, SIZE
from clip_sheet import Glb, posed
from gallery_sculpture import ARMOR_MOVES, CREATURES, cast
from stone_figures import STANDING, joined, moved

OUT = Path(__file__).resolve().parents[1] / "art/dungeons/arms.png"
OVER = 2  # every drawing is made this much bigger than it lies in the sheet

GOLD, SILVER, RED, BLUE = (222, 168, 62), (218, 220, 224), (150, 22, 26), (26, 58, 138)
GREEN, PURPLE, BLACK, TEAL = (28, 92, 58), (84, 34, 104), (26, 24, 30), (18, 92, 104)
NIGHT, IVORY = (12, 22, 62), (226, 212, 176)

# the clip and the instant in which a beast is drawn, and how far it is turned for its best side
POSES = {
    "boar": ("boar/boar.glb", "Run", 0.25, 90.0), "wolf": ("wolf/wolf.glb", "Howl", 1.3, 90.0), "roc": ("roc/roc.glb", "Threat", 1.2, 0.0),
    "goblin": ("goblin/goblin.glb", "Attack", 0.3, 40.0), "brinebell": ("brinebell/brinebell.glb", None, 0.0, 0.0), "hoarskull": ("hoarskull/hoarskull.glb", None, 0.0, 0.0),
    "lockjaw": ("lockjaw/lockjaw.glb", None, 0.0, 30.0), "murkcap": ("murkcap/murkcap.glb", None, 0.0, 0.0), "shelltick": ("shelltick/shelltick.glb", None, 0.0, 50.0),
    "slime": ("slime/slime.glb", "Idle", 0.2, 20.0), "thresher": ("thresher/thresher_body.glb", None, 0.0, 90.0),
}
_beasts = {}


# ---------- the beasts ----------


def beast(name: str) -> tuple:
    """(mask, tone) of a creature in a square of 512: where it is and how light each part of it is."""
    if name not in _beasts:
        _beasts[name] = _drawn(*_shape(name))

    return _beasts[name]


def still(path: Path) -> tuple:
    """A creature that has no bones, as it was modelled."""
    source = Glb(path)
    world, shapes = posed(source, {}, 0.0), []

    for index, node in enumerate(source.nodes):
        for piece in source.json["meshes"][node["mesh"]]["primitives"] if "mesh" in node else ():
            points = source.read(piece["attributes"]["POSITION"]).astype(float) @ world[index][:3, :3].T + world[index][:3, 3]
            shapes.append((points, source.read(piece["indices"])[:, 0].astype(int).reshape(-1, 3), np.zeros(len(points))))

    return moved(joined(shapes), STANDING, (0.0, 0.0, 0.0))


def _shape(name: str) -> tuple:
    if name == "armor":
        points, faces, _ = cast(CREATURES / "living_armor/living_armor_warrior.glb", ARMOR_MOVES, "Warrior_Rush", 24 / 30, {"hand_r": ("espada_longa", None), "hand_l": ("escudo_do_juramento", None)}, ("M_ArmorEyes",), 0.014)
        turn = 55.0
    else:
        model, clip, seconds, turn = POSES[name]
        path = CREATURES / model
        points, faces, _ = cast(path, path, clip, seconds, {}, (), 0.01) if clip else still(path)
    angle = math.radians(turn)

    return np.stack([points[:, 0] * math.cos(angle) - points[:, 1] * math.sin(angle), points[:, 0] * math.sin(angle) + points[:, 1] * math.cos(angle), points[:, 2]], 1), np.asarray(faces)


def _drawn(points: np.ndarray, faces: np.ndarray) -> tuple:
    flat = points[:, [0, 2]]
    low, high = flat.min(0), flat.max(0)
    scale = 480.0 / (high - low).max()
    spots = (flat - (low + high) / 2.0) * scale * (1.0, -1.0) + 256.0
    corners = points[faces]
    ways = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    ways /= np.maximum(np.linalg.norm(ways, axis=1, keepdims=True), 1e-9)
    light = np.clip(0.5 + 0.5 * (ways @ np.array([-0.45, -0.45, 0.77])), 0.0, 1.0)
    mask, tone = Image.new("L", (512, 512), 0), Image.new("L", (512, 512), 0)
    on_mask, on_tone = ImageDraw.Draw(mask), ImageDraw.Draw(tone)

    for index in np.argsort(-corners[:, :, 1].mean(1)):
        outline = [tuple(spots[corner]) for corner in faces[index]]
        on_mask.polygon(outline, fill=255)
        on_tone.polygon(outline, fill=int(light[index] * 255))

    return mask, tone.filter(ImageFilter.GaussianBlur(3.0))


def put_beast(image: Image.Image, name: str, middle: tuple, size: float, hue: tuple, line: tuple = BLACK, flip: bool = False) -> None:
    """A beast in three tones of one colour inside a dark line."""
    mask, tone = (one.transpose(Image.FLIP_LEFT_RIGHT) if flip else one for one in beast(name))
    side = int(size)
    mask, tone = mask.resize((side, side), Image.LANCZOS), np.asarray(tone.resize((side, side), Image.LANCZOS), np.float32) / 255.0
    steps = np.where(tone > 0.62, 1.12, np.where(tone > 0.40, 0.82, 0.50))[..., None]
    body = Image.fromarray(np.clip(np.array(hue, np.float32) * steps, 0, 255).astype(np.uint8))
    at = (int(middle[0] - side / 2), int(middle[1] - side / 2))
    wide = mask.filter(ImageFilter.MaxFilter(2 * max(2, side // 90) + 1))
    image.paste(Image.new("RGB", (side, side), line), at, wide)
    image.paste(body, at, mask)


# ---------- what else is borne ----------


def star(middle: tuple, radius: float, points: int = 5, inner: float = 0.42, turn: float = -90.0) -> list:
    return [(middle[0] + (radius if i % 2 == 0 else radius * inner) * math.cos(math.radians(turn + 180.0 * i / points)), middle[1] + (radius if i % 2 == 0 else radius * inner) * math.sin(math.radians(turn + 180.0 * i / points))) for i in range(points * 2)]


class Field:
    """One drawing, measured from 0 to 1 across and as far down as it is long."""

    def __init__(self, name: str, hue: tuple):
        _, _, wide, tall = PLACES[name]
        self.wide, self.tall = wide * OVER, tall * OVER
        self.image = Image.new("RGB", (self.wide, self.tall), hue)
        self.draw = ImageDraw.Draw(self.image)
        self.long = tall / wide

    def at(self, points) -> list:
        return [(x * self.wide, y * self.wide) for x, y in points]

    def shape(self, points, hue: tuple, line: tuple = BLACK, edge: float = 0.008) -> None:
        spots = self.at(points)
        self.draw.polygon(spots, fill=hue)
        if line:
            self.draw.line(spots + spots[:2], fill=line, width=max(2, int(edge * self.wide)), joint="curve")

    def disc(self, x: float, y: float, radius: float, hue: tuple, line: tuple = BLACK, edge: float = 0.008) -> None:
        box = [((x - radius) * self.wide, (y - radius) * self.wide), ((x + radius) * self.wide, (y + radius) * self.wide)]
        self.draw.ellipse(box, fill=hue, outline=line, width=max(2, int(edge * self.wide)) if line else 0)

    def line(self, points, hue: tuple, edge: float) -> None:
        self.draw.line(self.at(points), fill=hue, width=max(1, int(edge * self.wide)), joint="curve")

    def beast(self, name: str, x: float, y: float, size: float, hue: tuple, line: tuple = BLACK, flip: bool = False) -> None:
        put_beast(self.image, name, (x * self.wide, y * self.wide), size * self.wide, hue, line, flip)

    def star(self, x: float, y: float, radius: float, hue: tuple, points: int = 5, inner: float = 0.42, line: tuple = BLACK) -> None:
        self.shape(star((x, y), radius, points, inner), hue, line)


def _wolf(f: Field) -> None:
    f.shape([(0, 1.25), (1, 0.80), (1, 2), (0, 2)], SILVER)
    f.beast("wolf", 0.5, 0.62, 0.74, SILVER)
    f.beast("wolf", 0.5, 1.33, 0.38, BLUE)


def _boar(f: Field) -> None:
    f.shape([(0, 0.0), (1, 0.0), (1, 0.30), (0, 0.30)], GOLD)
    for x in (0.24, 0.5, 0.76):
        f.star(x, 0.155, 0.085, RED, 6, 0.5)
    f.beast("boar", 0.5, 0.78, 0.80, GOLD)
    f.shape([(0.5, 1.10), (0.68, 1.30), (0.5, 1.50), (0.32, 1.30)], GOLD)


def _roc(f: Field) -> None:
    f.shape([(0, 0), (0.5, 0), (0.5, 0.86), (0, 0.86)], BLACK)
    f.shape([(0.5, 0.86), (1, 0.86), (1, 2), (0.5, 2)], BLACK)
    f.beast("roc", 0.5, 0.80, 0.94, RED, IVORY)


def keep(f: Field, x: float, y: float, s: float, hue: tuple) -> None:
    f.shape([(x - 0.20 * s, y + 0.34 * s), (x - 0.16 * s, y - 0.12 * s), (x - 0.24 * s, y - 0.18 * s), (x - 0.24 * s, y - 0.36 * s), (x - 0.14 * s, y - 0.36 * s), (x - 0.14 * s, y - 0.27 * s), (x - 0.05 * s, y - 0.27 * s), (x - 0.05 * s, y - 0.36 * s), (x + 0.05 * s, y - 0.36 * s), (x + 0.05 * s, y - 0.27 * s), (x + 0.14 * s, y - 0.27 * s), (x + 0.14 * s, y - 0.36 * s), (x + 0.24 * s, y - 0.36 * s), (x + 0.24 * s, y - 0.18 * s), (x + 0.16 * s, y - 0.12 * s), (x + 0.20 * s, y + 0.34 * s)], hue)
    f.shape([(x - 0.07 * s, y + 0.34 * s), (x - 0.07 * s, y + 0.14 * s), (x, y + 0.05 * s), (x + 0.07 * s, y + 0.14 * s), (x + 0.07 * s, y + 0.34 * s)], BLACK)
    f.shape([(x - 0.02 * s, y - 0.02 * s), (x - 0.02 * s, y - 0.11 * s), (x + 0.02 * s, y - 0.11 * s), (x + 0.02 * s, y - 0.02 * s)], BLACK)
    for row in (0.0, 0.10, 0.22):
        f.line([(x - 0.17 * s, y + row * s), (x - 0.08 * s, y + row * s)], BLACK, 0.005)
        f.line([(x + 0.08 * s, y + row * s), (x + 0.17 * s, y + row * s)], BLACK, 0.005)


def _tower(f: Field) -> None:
    f.shape([(0, 1.02), (1, 1.02), (1, 2), (0, 2)], SILVER)
    for row in range(3):
        f.line([(x / 20.0, 1.14 + 0.13 * row + 0.03 * math.sin(x * 1.25)) for x in range(21)], GREEN, 0.045)
    keep(f, 0.5, 0.60, 1.35, SILVER)


def _sun(f: Field) -> None:
    for index in range(8):
        if index % 2:
            turn = math.tau * index / 8.0
            f.shape([(0.5, 0.72), (0.5 + 2.4 * math.cos(turn), 0.72 + 2.4 * math.sin(turn)), (0.5 + 2.4 * math.cos(turn + math.tau / 8), 0.72 + 2.4 * math.sin(turn + math.tau / 8))], (150, 92, 20), None)
    f.star(0.5, 0.72, 0.42, GOLD, 16, 0.60)
    f.disc(0.5, 0.72, 0.19, GOLD)
    f.star(0.5, 0.72, 0.150, (196, 110, 28), 8, 0.52, None)
    f.disc(0.5, 0.72, 0.045, GOLD)


def _moons(f: Field) -> None:
    f.shape([(0, 0.55), (1, 1.15), (1, 1.42), (0, 0.82)], SILVER)
    for x, y, r, field in ((0.66, 0.42, 0.20, PURPLE), (0.32, 1.22, 0.20, PURPLE)):
        f.disc(x, y, r, SILVER)
        f.disc(x + 0.085, y - 0.055, r * 0.80, field, BLACK)
        f.star(x + 0.10, y - 0.06, 0.055, SILVER, 6, 0.45)
    f.star(0.5, 0.985, 0.095, PURPLE, 6, 0.45)


def _rose(f: Field) -> None:
    f.shape([(0.5, 0), (1, 0), (1, 2), (0.5, 2)], SILVER)

    def blossom(x: float, y: float, r: float, outer: tuple, inner: tuple) -> None:
        for index in range(5):
            turn = math.tau * (index + 0.5) / 5.0 - math.pi / 2.0
            f.shape(star((x + 1.02 * r * math.cos(turn), y + 1.02 * r * math.sin(turn)), r * 0.34, 2, 0.38, math.degrees(turn)), GREEN)
        for radius, size, hue, shift in ((0.58, 0.48, outer, 0.0), (0.30, 0.30, inner, 0.5)):
            for index in range(5):
                turn = math.tau * (index + shift) / 5.0 - math.pi / 2.0
                f.disc(x + radius * r * math.cos(turn), y + radius * r * math.sin(turn), size * r, hue)
        f.disc(x, y, r * 0.18, GOLD)

    blossom(0.5, 0.58, 0.36, IVORY, RED)
    blossom(0.25, 1.30, 0.15, IVORY, RED)
    blossom(0.75, 1.30, 0.15, RED, IVORY)


def _key(f: Field) -> None:
    f.shape([(0, 0), (1, 0), (0, 1.0)], RED)
    f.shape([(1, 0.72), (1, 2), (0, 2), (0, 1.72)], RED)
    for side in (-1, 1):
        across = [(0.5 + side * (0.30 - 0.62 * t), 0.36 + 0.92 * t) for t in (0.0, 1.0)]
        f.line(across, BLACK, 0.085)
        f.line(across, GOLD, 0.062)
        f.disc(0.5 + side * 0.34, 0.32, 0.125, GOLD)
        f.disc(0.5 + side * 0.34, 0.32, 0.055, BLACK)
        for t in (0.80, 0.94):
            x, y = 0.5 + side * (0.30 - 0.62 * t), 0.36 + 0.92 * t
            f.line([(x, y), (x - side * 0.13, y - 0.09)], BLACK, 0.072)
            f.line([(x, y), (x - side * 0.125, y - 0.086)], GOLD, 0.050)


def _oak(f: Field) -> None:
    f.shape([(0, 1.18), (0.5, 1.08), (1, 1.18), (1, 2), (0, 2)], GREEN)
    f.shape([(0.44, 1.16), (0.46, 0.84), (0.30, 0.66), (0.34, 0.62), (0.48, 0.74), (0.5, 0.5), (0.53, 0.74), (0.66, 0.60), (0.70, 0.65), (0.54, 0.84), (0.57, 1.16), (0.68, 1.24), (0.53, 1.20), (0.5, 1.30), (0.46, 1.20), (0.32, 1.24)], (96, 58, 26))
    for x, y, r in ((0.5, 0.36, 0.17), (0.28, 0.50, 0.15), (0.72, 0.50, 0.15), (0.36, 0.30, 0.13), (0.64, 0.30, 0.13), (0.5, 0.56, 0.12)):
        f.shape([(x + (r + 0.022 * math.cos(i * math.tau * 9 / 48)) * math.cos(i * math.tau / 48), y + (r + 0.022 * math.cos(i * math.tau * 9 / 48)) * math.sin(i * math.tau / 48)) for i in range(48)], GREEN)
    for x, y in ((0.34, 0.42), (0.66, 0.40), (0.5, 0.28), (0.5, 0.52), (0.24, 0.54), (0.77, 0.54)):
        f.disc(x, y, 0.030, GOLD, BLACK, 0.005)


def _moth(f: Field) -> None:
    for index in range(7):
        for row in range(11):
            f.shape([(index / 6.0, row * 0.17 - 0.03), (index / 6.0 + 0.035, row * 0.17 + 0.045), (index / 6.0, row * 0.17 + 0.12), (index / 6.0 - 0.035, row * 0.17 + 0.045)], (92, 74, 40), None)
    f.disc(0.5, 0.74, 0.43, SILVER)
    f.disc(0.5, 0.74, 0.39, TEAL)
    for side in (-1, 1):
        f.shape([(0.5 + side * x, 0.74 + y) for x, y in ((0.02, 0.02), (0.10, 0.06), (0.25, 0.10), (0.24, 0.20), (0.15, 0.27), (0.09, 0.20), (0.03, 0.10))], (176, 178, 190))
        f.shape([(0.5 + side * x, 0.74 + y) for x, y in ((0.02, -0.08), (0.14, -0.22), (0.27, -0.25), (0.35, -0.20), (0.33, -0.06), (0.24, 0.06), (0.10, 0.06), (0.02, 0.03))], SILVER)
        f.disc(0.5 + side * 0.22, 0.64, 0.055, GOLD)
        f.disc(0.5 + side * 0.22, 0.64, 0.026, BLACK)
        f.disc(0.5 + side * 0.15, 0.88, 0.030, GOLD)
        f.line([(0.5 + side * 0.015, 0.58), (0.5 + side * 0.05, 0.50), (0.5 + side * 0.11, 0.46)], SILVER, 0.012)
    f.shape([(0.5 + x, 0.74 + y) for x, y in ((0.0, -0.19), (0.035, -0.14), (0.042, 0.0), (0.03, 0.14), (0.0, 0.24), (-0.03, 0.14), (-0.042, 0.0), (-0.035, -0.14))], (92, 84, 100))


def _stars(f: Field) -> None:
    f.shape([(0.5, 0.42), (1, 0.92), (1, 1.24), (0.5, 0.74), (0, 1.24), (0, 0.92)], GOLD)
    for x, y, r in ((0.24, 0.34, 0.15), (0.76, 0.34, 0.15), (0.5, 1.22, 0.17)):
        f.star(x, y, r, IVORY, 8, 0.45)


def _flame(f: Field) -> None:
    f.shape([(0, 1.06), (1, 1.06), (1, 2), (0, 2)], BLACK)
    for s, hue in ((1.0, RED), (0.66, (222, 104, 28)), (0.36, GOLD)):
        raw = [(0.0, 0.50), (-0.30, 0.34), (-0.36, 0.08), (-0.22, -0.20), (-0.20, 0.02), (-0.08, -0.16), (-0.10, -0.52), (0.10, -0.24), (0.14, -0.06), (0.22, -0.30), (0.36, 0.02), (0.30, 0.34)]
        f.shape([(0.5 + x * s, 0.98 + (y - 0.50) * s + 0.10) for x, y in raw], hue)
    for x in (0.2, 0.5, 0.8):
        f.disc(x, 1.38, 0.07, GOLD)


def _jaws(f: Field) -> None:
    for row in range(4):
        y = 0.34 * row
        f.shape([(x / 20.0, y + 0.17 + 0.030 * math.sin(x * 0.95)) for x in range(21)] + [(x / 20.0, y + 0.34 + 0.030 * math.sin(x * 0.95)) for x in range(20, -1, -1)] , SILVER, BLACK, 0.006)
    f.beast("thresher", 0.5, 0.76, 0.94, GOLD)


def _aldric(f: Field) -> None:
    """The fourteenth: a sword that stands between two halves of a shield, in silver on black."""
    f.shape([(0.5, 0), (1, 0), (1, 2), (0.5, 2)], (62, 12, 18), None)
    for side in (-1, 1):
        f.shape([(0.5 + side * x, y) for x, y in ((0.055, 0.34), (0.37, 0.34), (0.36, 0.74), (0.26, 1.02), (0.055, 1.24))], SILVER if side < 0 else (156, 158, 166))
    f.shape([(0.5, 1.42), (0.465, 1.34), (0.465, 0.36), (0.535, 0.36), (0.535, 1.34)], SILVER)
    f.line([(0.5, 0.38), (0.5, 1.32)], (120, 122, 130), 0.012)
    f.shape([(0.33, 0.31), (0.67, 0.31), (0.67, 0.365), (0.33, 0.365)], GOLD)
    f.shape([(0.475, 0.17), (0.525, 0.17), (0.525, 0.31), (0.475, 0.31)], (70, 40, 24))
    f.disc(0.5, 0.15, 0.040, GOLD)


BORNE = {
    "wolf": (_wolf, BLUE), "boar": (_boar, RED), "roc": (_roc, GOLD), "tower": (_tower, GREEN), "sun": (_sun, (196, 132, 34)), "moons": (_moons, PURPLE), "rose": (_rose, RED),
    "key": (_key, BLACK), "oak": (_oak, IVORY), "moth": (_moth, BLACK), "stars": (_stars, BLUE), "flame": (_flame, TEAL), "jaws": (_jaws, BLUE), "aldric": (_aldric, BLACK),
}


# ---------- cloth ----------


def woven(image: Image.Image, trim: tuple, seed: int, border: float = 0.045) -> Image.Image:
    """Its border of gold braid, the threads, the fading at its foot and what the years did to it."""
    wide, tall = image.size
    draw = ImageDraw.Draw(image)
    edge = int(border * wide)
    for index, hue in enumerate((trim, tuple(int(one * 0.55) for one in trim), trim)):
        inset = index * edge // 3
        draw.rectangle([inset, inset, wide - 1 - inset, tall - 1 - inset], outline=hue, width=max(2, edge // 3 + 1))
    random = np.random.default_rng(seed)
    y, x = np.mgrid[0:tall, 0:wide].astype(np.float32)
    weave = 1.0 + 0.045 * np.sin(x * 1.57) * np.sin(y * 1.57) + 0.02 * np.sin(y * 0.8 + x * 0.1)
    coarse = Image.fromarray((random.random((tall // 48 + 2, wide // 48 + 2)) * 255).astype(np.uint8)).resize((wide, tall), Image.BICUBIC)
    stain = 0.86 + 0.24 * np.asarray(coarse, np.float32) / 255.0
    done = np.asarray(image, np.float32) * (weave * stain * (1.02 - 0.16 * (y / tall) ** 2))[..., None]

    return Image.fromarray(np.clip(done, 0, 255).astype(np.uint8))


def scattered_flowers(f: Field, seed: int, count: int) -> None:
    random = np.random.default_rng(seed)
    for _ in range(count):
        x, y = random.uniform(0.04, 0.96), random.uniform(0.04, f.long - 0.04)
        hue = (GOLD, IVORY, (196, 84, 70), (120, 148, 190))[random.integers(4)]
        for index in range(5):
            turn = math.tau * index / 5.0 + random.uniform(0, 1)
            f.disc(x + 0.010 * math.cos(turn), y + 0.010 * math.sin(turn), 0.0075, hue, None)
        f.disc(x, y, 0.005, (110, 60, 20), None)
        for side in (-1, 1):
            f.line([(x, y + 0.012), (x + side * 0.014, y + 0.032)], (52, 96, 52), 0.006)


def tree(f: Field, x: float, foot: float, tall: float, hue: tuple) -> None:
    f.line([(x, foot), (x + 0.008, foot - tall * 0.6)], (74, 48, 28), 0.020)
    for a, b, r in ((0.0, -1.0, 0.085), (-0.07, -0.78, 0.075), (0.07, -0.78, 0.075), (0.0, -0.62, 0.080)):
        f.disc(x + a * tall * 3.0, foot + b * tall, r * tall * 3.2, hue, BLACK, 0.004)
        for index in range(7):
            turn = index * 2.4
            f.disc(x + a * tall * 3.0 + 0.5 * r * tall * 3.0 * math.cos(turn), foot + b * tall + 0.5 * r * tall * 3.0 * math.sin(turn), 0.006, tuple(min(255, int(one * 1.5)) for one in hue), None)


def hunt() -> Image.Image:
    """Three armours of the house after a boar, among flowers: what he liked to be told of."""
    f = Field("hunt", (20, 52, 46))
    scattered_flowers(f, 5, 210)
    for x, foot, tall, hue in ((0.13, 0.62, 0.30, (44, 98, 54)), (0.50, 0.52, 0.27, (150, 92, 34)), (0.86, 0.66, 0.30, (52, 104, 58))):
        tree(f, x, foot, tall, hue)
    f.beast("roc", 0.50, 0.20, 0.25, GOLD)
    f.beast("boar", 0.69, 0.86, 0.47, (176, 112, 62))
    f.beast("wolf", 0.20, 0.96, 0.30, IVORY, BLACK, True)
    f.beast("armor", 0.34, 0.74, 0.46, (186, 190, 200), BLACK, True)

    return woven(f.image, GOLD, 3, 0.05)


def feast() -> Image.Image:
    """The day they swore: two armours before the gate they would hold, and the arms of all of them over it."""
    f = Field("feast", (74, 16, 24))
    scattered_flowers(f, 9, 190)
    f.shape([(0.0, 0.92), (0.3, 0.86), (0.7, 0.86), (1.0, 0.92), (1.0, 1.2), (0.0, 1.2)], (30, 66, 46))
    keep(f, 0.5, 0.62, 0.86, SILVER)
    for side in (-1, 1):
        keep(f, 0.5 + side * 0.21, 0.72, 0.50, (182, 184, 192))
        f.beast("armor", 0.5 + side * 0.29, 0.84, 0.36, GOLD, BLACK, side > 0)
    for index, name in enumerate(BORNE):
        turn = math.pi * (index + 0.5) / 14.0
        x, y = 0.5 - 0.42 * math.cos(turn), 0.50 - 0.38 * math.sin(turn)
        last = name == "aldric"
        f.shape([(x - 0.038, y - 0.045), (x + 0.038, y - 0.045), (x + 0.035, y + 0.018), (x, y + 0.058), (x - 0.035, y + 0.018)], BLACK if last else BORNE[name][1], SILVER if last else GOLD, 0.009)

    return woven(f.image, GOLD, 4, 0.05)


# ---------- the sky ----------


def heavens(name: str, beasts: tuple, seed: int) -> Image.Image:
    """Half of the sky in a round: its rings, its hours, and six beasts among their stars."""
    f = Field(name, NIGHT)
    random = np.random.default_rng(seed)
    for radius, hue in ((0.50, GOLD), (0.485, (22, 38, 92)), (0.435, GOLD), (0.428, (14, 30, 84))):
        f.disc(0.5, 0.5, radius, hue, None)
    for index in range(72):
        turn = math.tau * index / 72.0
        near = 0.440 if index % 6 == 0 else 0.460
        f.line([(0.5 + near * math.cos(turn), 0.5 + near * math.sin(turn)), (0.5 + 0.482 * math.cos(turn), 0.5 + 0.482 * math.sin(turn))], GOLD, 0.006 if index % 6 == 0 else 0.003)
    for radius in (0.14, 0.29):
        f.draw.ellipse([tuple((0.5 - radius) * f.wide for _ in "xy"), tuple((0.5 + radius) * f.wide for _ in "xy")], outline=(120, 104, 66), width=2)
    for index in range(6):
        turn = math.tau * index / 6.0
        f.line([(0.5 + 0.05 * math.cos(turn), 0.5 + 0.05 * math.sin(turn)), (0.5 + 0.428 * math.cos(turn), 0.5 + 0.428 * math.sin(turn))], (90, 84, 70), 0.0035)
    for _ in range(260):
        turn, away = random.uniform(0, math.tau), 0.42 * math.sqrt(random.random())
        f.disc(0.5 + away * math.cos(turn), 0.5 + away * math.sin(turn), random.uniform(0.001, 0.003), IVORY, None)
    for index, one in enumerate(beasts):
        turn = math.tau * (index + 0.5) / 6.0
        constellation(f, one, 0.5 + 0.285 * math.cos(turn), 0.5 + 0.285 * math.sin(turn), 0.235, random)
    f.star(0.5, 0.5, 0.060, GOLD, 8, 0.4)

    return f.image


def constellation(f: Field, name: str, x: float, y: float, size: float, random) -> None:
    """A beast in faint gold, and the stars that hold it, from one to the next round its outline."""
    mask, tone = beast(name)
    side = int(size * f.wide)
    small = mask.resize((side, side), Image.LANCZOS)
    at = (int(x * f.wide - side / 2), int(y * f.wide - side / 2))
    inner = ImageChops.multiply(small, tone.resize((side, side), Image.LANCZOS)).point(lambda one: int(one * 0.62))
    f.image.paste(Image.new("RGB", (side, side), (196, 150, 66)), at, inner)
    rim = ImageChops.subtract(small, small.filter(ImageFilter.MinFilter(3)))
    f.image.paste(Image.new("RGB", (side, side), GOLD), at, rim)
    found = np.argwhere(np.asarray(small) > 140)
    middle = found.mean(0)
    ways = np.arctan2(found[:, 0] - middle[0], found[:, 1] - middle[1])
    far = np.hypot(*(found - middle).T)
    spots = []
    for sector in range(9):
        inside = np.abs((ways - (sector / 9.0 * math.tau - math.pi) + math.pi) % math.tau - math.pi) < 0.33
        if inside.any():
            spots.append(found[inside][far[inside].argmax()] * 0.94 + middle * 0.06)
    marks = [((at[0] + spot[1]) / f.wide, (at[1] + spot[0]) / f.wide) for spot in spots]
    f.line(marks + marks[:1], (150, 168, 214), 0.0028 / size * 0.235)
    for index, (a, b) in enumerate(marks):
        f.star(a, b, size * (0.060 if index % 3 == 0 else 0.040), IVORY, 4 if index % 3 else 6, 0.34, None)


def sign(name: str, seed: int) -> Image.Image:
    f = Field(f"sign_{name}", NIGHT)
    random = np.random.default_rng(seed)
    f.disc(0.5, 0.5, 0.490, GOLD, None)
    f.disc(0.5, 0.5, 0.470, (16, 32, 88), None)
    for _ in range(46):
        turn, away = random.uniform(0, math.tau), 0.44 * math.sqrt(random.random())
        f.disc(0.5 + away * math.cos(turn), 0.5 + away * math.sin(turn), random.uniform(0.003, 0.008), IVORY, None)
    constellation(f, name, 0.5, 0.5, 0.74, random)

    return f.image


# ---------- what is read ----------


def page() -> Image.Image:
    """Two leaves of an open book, a beast at the head of one."""
    f = Field("page", (206, 184, 136))
    random = np.random.default_rng(2)
    f.line([(0.5, 0), (0.5, 1.1)], (120, 92, 56), 0.02)
    for side in (0.07, 0.56):
        for row in range(13):
            y = 0.12 + 0.064 * row
            if side < 0.5 and row < 5:
                continue
            f.line([(side, y), (side + random.uniform(0.28, 0.37), y)], (82, 56, 36), 0.012)
    f.shape([(0.07, 0.09), (0.44, 0.09), (0.44, 0.40), (0.07, 0.40)], RED)
    f.beast("roc", 0.255, 0.245, 0.30, GOLD)
    f.shape([(0.56, 0.085), (0.66, 0.085), (0.66, 0.185), (0.56, 0.185)], BLUE)

    return f.image


def line() -> Image.Image:
    """The tree of the house, from its founder down: all of it struck out, one by one."""
    f = Field("line", (196, 176, 130))
    rows = ((0.5,), (0.28, 0.72), (0.15, 0.40, 0.62, 0.86), (0.09, 0.23, 0.36, 0.50, 0.64, 0.78, 0.91))
    for row, places in enumerate(rows):
        y = 0.08 + 0.115 * row
        for x in places:
            if row:
                above = min(rows[row - 1], key=lambda one: abs(one - x))
                f.line([(x, y), (x, y - 0.055), (above, y - 0.055), (above, y - 0.115)], (104, 70, 40), 0.006)
    for row, places in enumerate(rows):
        y = 0.08 + 0.115 * row
        for index, x in enumerate(places):
            hue = (RED, BLUE, GREEN, PURPLE, TEAL)[(row * 2 + index) % 5]
            f.shape([(x - 0.032, y - 0.036), (x + 0.032, y - 0.036), (x + 0.030, y + 0.014), (x, y + 0.046), (x - 0.030, y + 0.014)], hue, GOLD, 0.006)
            f.line([(x - 0.034, y + 0.03), (x + 0.034, y - 0.03)], (30, 16, 14), 0.007)

    return f.image


def royal() -> Image.Image:
    """The diaper of the throne hall: crowns and lozenges of gold on a red nearly black."""
    f = Field("royal", (70, 10, 18))
    for row in range(5):
        for column in range(4):
            x, y = (column + 0.5 * (row % 2)) / 3.0, row / 4.0 * f.long
            f.shape([(x - 0.085, y + 0.05), (x - 0.10, y - 0.055), (x - 0.045, y - 0.01), (x, y - 0.075), (x + 0.045, y - 0.01), (x + 0.10, y - 0.055), (x + 0.085, y + 0.05)], GOLD)
    return woven(f.image, GOLD, 8, 0.0)


def main() -> None:
    sheet = Image.new("RGB", (SIZE, SIZE), (20, 16, 20))
    drawn = {}

    for index, (name, (draw, hue)) in enumerate(BORNE.items()):
        field = Field(name, hue)
        draw(field)
        drawn[name] = woven(field.image, SILVER if name in ("aldric", "sun") else GOLD, index)

    for index, name in enumerate(BEASTS):
        drawn[f"sign_{name}"] = sign(name, index)

    drawn |= {"sky_north": heavens("sky_north", BEASTS[:6], 21), "sky_south": heavens("sky_south", BEASTS[6:], 22), "hunt": hunt(), "feast": feast(), "page": page(), "line": line(), "royal": royal()}

    for name, image in drawn.items():
        left, top, wide, tall = PLACES[name]
        done = image.resize((wide, tall), Image.LANCZOS)
        # its edge goes on into the gap: from afar the sheet is read coarser than its pixels
        sheet.paste(done.resize((wide + GAP, tall + GAP), Image.NEAREST), (left - GAP // 2, top - GAP // 2))
        sheet.paste(done, (left, top))

    sheet.save(Path(sys.argv[1]) if len(sys.argv) > 1 else OUT, optimize=True)


if __name__ == "__main__":
    main()
