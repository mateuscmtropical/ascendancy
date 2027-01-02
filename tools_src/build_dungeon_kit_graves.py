"""The crypt of the living armours' keep as the burial place of an order: art/dungeons/graves_kit.glb.

  graves_floor_a, _b, _c   4 m of dark flags with two ledger stones in them: a cross and a sword, a shield, a skull,
                           inlaid in brass
  graves_west, _east       the niches: skulls to the arch, hooded mourners with the arms of a dead man, banks of candles
  graves_south             the wall behind the tomb of Aldric, in black and brass: thirteen shields, and a bare place
  graves_bearer            one of those who stand round that tomb, and have waited longer than he was meant to
  graves_lamp              a lantern on a chain with a cold flame; graves_lamp_dead: the fourteenth, never lit

The owner (02/01): "acho que pode melhorar todas as salas". References: the tomb of Philippe Pot (the hooded bearers and
their shields), the ledgers of Flemish churches and the chapel of bones of Evora. Shapes by Claude.

Usage: python tools_src/build_dungeon_kit_graves.py   (bpy 5.2 wheel)
"""

import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).resolve().parent))

from arms_sheet import SWORN  # noqa: E402
from build_dungeon_kit_halls import NICHE_DEEP, torus  # noqa: E402
from build_dungeon_kit_hearth import candle  # noqa: E402
from dungeon_bones import SKULL_SIZE, _skull, skin, turned, vec  # noqa: E402
from dungeon_masonry import Piece, export_kit  # noqa: E402
from gallery_frames import lay_on  # noqa: E402
from gallery_sculpture import coarser  # noqa: E402
from hall_arts import JET, SLATE, block_of, crest, niche_half, paver, pinnacle, pointed, polar, shield, shine, timber, wooden  # noqa: E402

STONE = vec(0.24, 0.245, 0.26)
BLACK = vec(0.060, 0.062, 0.072)
SKULL = None


# ---------- underfoot ----------


def ledgers(piece: Piece, marks: tuple) -> None:
    """Two gravestones side by side in a border of dark flags."""
    random, joint = piece.random, 0.014
    piece.prism("dark", [(-2, -2), (2, -2), (2, 2), (-2, 2)], -0.30, -0.016, "Z", 1.0)
    for side in (-1, 1):
        for index in range(4):
            low = -2.0 + index
            paver(piece, [(side * 2.0 - side * joint / 2, low + joint), (side * 2.0 - side * joint / 2, low + 1.0 - joint), (side * 1.78, low + 1.0 - joint), (side * 1.78, low + joint)], SLATE * random.uniform(0.75, 1.2))
            paver(piece, [(-1.76 + 0.88 * index + joint, side * 2.0 - side * joint / 2), (-1.76 + 0.88 * (index + 1) - joint, side * 2.0 - side * joint / 2), (-1.76 + 0.88 * (index + 1) - joint, side * 1.72), (-1.76 + 0.88 * index + joint, side * 1.72)], SLATE * random.uniform(0.75, 1.2))
    for side, mark in zip((-1, 1), marks):
        x, hue = side * 0.88, STONE * random.uniform(0.8, 1.15)
        paver(piece, [(x - 0.86, -1.70), (x + 0.86, -1.70), (x + 0.86, 1.70), (x - 0.86, 1.70)], hue, "marble", 0.0, 0.016, 0.03)
        _rule(piece, x, 0.74, 1.58, 0.022)
        _rule(piece, x, 0.69, 1.53, 0.008)
        mark(piece, x)
    piece.solid((-2.0, -2.0, -0.45), (2.0, 2.0, 0.0))


def _strip(piece: Piece, one: tuple, two: tuple, thick: float, hue: float = 0.72) -> None:
    start, end = np.array(one, float), np.array(two, float)
    side = np.array((-(end - start)[1], (end - start)[0]))
    side = side / np.linalg.norm(side) * thick
    paver(piece, [start - side, end - side, end + side, start + side], hue, "gilt", 0.003, 0.006, 0.002)


def _rule(piece: Piece, x: float, half: float, long: float, thick: float) -> None:
    corners = [(x - half, -long), (x + half, -long), (x + half, long), (x - half, long)]
    for one, two in zip(corners, corners[1:] + corners[:1]):
        _strip(piece, one, two, thick / 2.0)


def cross(piece: Piece, x: float) -> None:
    """A cross with its ends in leaves, on three steps, and his sword along it."""
    _strip(piece, (x, -0.95), (x, 1.05), 0.040)
    _strip(piece, (x - 0.42, 0.55), (x + 0.42, 0.55), 0.040)
    for a, b in ((0.0, 1.10), (-0.47, 0.55), (0.47, 0.55)):
        for index in range(3):
            turn = math.degrees(math.atan2(b - 0.55, a)) - 55.0 + 55.0 * index
            dx, dy = polar(0.17, turn)
            paver(piece, [(x + a, b), (x + a + dx * 0.6 - dy * 0.28, b + dy * 0.6 + dx * 0.28), (x + a + dx, b + dy), (x + a + dx * 0.6 + dy * 0.28, b + dy * 0.6 - dx * 0.28)], 0.8, "gilt", 0.003, 0.006, 0.002)
    for row, half in enumerate((0.40, 0.28, 0.16)):
        _strip(piece, (x - half, -1.25 + 0.13 * row), (x + half, -1.25 + 0.13 * row), 0.052)
    _strip(piece, (x + 0.34, 0.30), (x + 0.34, -0.85), 0.026)
    _strip(piece, (x + 0.20, 0.30), (x + 0.48, 0.30), 0.022)
    _strip(piece, (x + 0.34, 0.33), (x + 0.34, 0.47), 0.016)


def arms(name: str):
    def put(piece: Piece, x: float) -> None:
        shield(piece, name, (x, 0.42, -0.062), 0.98, turned(-90.0), 0.22)
        for row in range(5):
            half = (0.52, 0.46, 0.50, 0.38, 0.44)[row]
            _strip(piece, (x - half, -0.42 - 0.20 * row), (x + half, -0.42 - 0.20 * row), 0.018, 0.55)
        for a in (-0.5, 0.5):
            paver(piece, [(x + a, 1.18), (x + a + 0.10, 1.28), (x + a, 1.38), (x + a - 0.10, 1.28)], 0.8, "gilt", 0.003, 0.006, 0.002)
    return put


def death(piece: Piece, x: float) -> None:
    """A skull over two bones, and under it an hourglass."""
    def patch(outline: list, hue, slot: str = "gilt") -> None:
        paver(piece, [(x + a, b) for a, b in outline], hue, slot, 0.003 if slot == "gilt" else 0.005, 0.006, 0.002)

    for side in (-1, 1):
        _strip(piece, (x - side * 0.48, 0.02), (x + side * 0.48, 0.52), 0.045)
        for a, b in ((-side * 0.50, 0.0), (side * 0.50, 0.54)):
            patch([polar(0.085, one * 45.0) + np.array((a, b)) for one in range(8)], 0.75)
    patch([(0.0, 1.16), (-0.24, 1.08), (-0.36, 0.88), (-0.35, 0.66), (-0.22, 0.54), (-0.17, 0.34), (0.17, 0.34), (0.22, 0.54), (0.35, 0.66), (0.36, 0.88), (0.24, 1.08)], 0.85)
    for side in (-1, 1):
        patch([(side * 0.15 + a, 0.74 + b) for a, b in ((0.09, 0.0), (0.05, 0.08), (-0.05, 0.08), (-0.09, 0.0), (-0.04, -0.08), (0.05, -0.07))], JET * 0.6, "marble")
        patch([(side * 0.05 - 0.008, 0.36), (side * 0.05 + 0.008, 0.36), (side * 0.05 + 0.008, 0.48), (side * 0.05 - 0.008, 0.48)], JET * 0.6, "marble")
    patch([(0.0, 0.66), (-0.045, 0.55), (0.045, 0.55)], JET * 0.6, "marble")
    for a, b in ((-1, 1), (1, -1)):
        patch([(-0.20, -0.75 + 0.34 * a), (0.20, -0.75 + 0.34 * a), (0.0, -0.75)], 0.8)
        _strip(piece, (x - 0.26, -0.75 + 0.37 * a), (x + 0.26, -0.75 + 0.37 * a), 0.03)


# ---------- the dead ----------


def skull() -> tuple:
    """Of a man, in a couple of hundred faces: there are many of them, and nobody looks at one for long."""
    global SKULL
    if SKULL is None:
        points, faces, hollow = skin(_skull, (-0.11, -0.13, -0.12), (0.11, 0.13, 0.13), 0.0125)
        faces = np.array([tri for face in faces for tri in ((face[0], face[1], face[2]), (face[0], face[2], face[3]))])
        points, faces, hollow = coarser((points * SKULL_SIZE, faces, hollow), 0.037)
        # the back of it is against the wall
        SKULL = points, faces[points[faces][:, :, 1].mean(1) < 0.035], hollow
    return SKULL


def bones(piece: Piece, x: float, random) -> None:
    """Skulls in rows to the point of the arch, the ends of long bones between them, a shelf of oak every third row."""
    deep = NICHE_DEEP - 0.16
    timber(piece, (x - 1.30, NICHE_DEEP - 0.03, 0.0), (x + 1.30, NICHE_DEEP - 0.005, 4.05), "dark", 1.0)
    points, faces, hollow = skull()
    z, row = 0.60, 0
    while z < 3.80:
        half = niche_half(z + 0.16) - 0.13
        if row % 4 == 3:
            _ends(piece, x, deep, z - 0.02, half + 0.06, random)
            z += 0.20
            row += 1
            continue
        count = int(2.0 * half / 0.205) + 1
        for index in range(count):
            at = (index - (count - 1) / 2.0) * (2.0 * half / max(count - 1, 1)) if count > 1 else 0.0
            way = turned(random.uniform(-9, 9), random.uniform(-8, 8), random.uniform(-24, 24))
            size = random.uniform(0.95, 1.12)
            hue = np.clip((1.0 - 0.80 * hollow) * random.uniform(0.62, 1.0), 0.0, 1.0)[:, None] * vec(0.92, 0.84, 0.70)
            lay_on(piece, "bone", points * size @ way.T + (x + at, deep + random.uniform(-0.03, 0.03), z + 0.125), faces, hue, None, True)
        z += 0.235
        row += 1


def _ends(piece: Piece, x: float, deep: float, z: float, half: float, random) -> None:
    at = -half
    while at < half:
        for low in (0.0, 0.085):
            radius = random.uniform(0.034, 0.046)
            turns = 8
            ring = [(x + at + 0.04 * (low > 0) + radius * math.cos(math.tau * i / turns), z + low + radius * (1.0 + 0.25 * math.cos(2 * math.tau * i / turns)) * math.sin(math.tau * i / turns)) for i in range(turns)]
            points = np.array([(x + at + 0.04 * (low > 0), deep - 0.085, z + low)] + [(a, deep - 0.055, b) for a, b in ring] + [(a, deep + 0.12, b) for a, b in ring])
            faces = [(0, 1 + i, 1 + (i + 1) % turns) for i in range(turns)] + [(1 + i, 9 + i, 9 + (i + 1) % turns, 1 + (i + 1) % turns) for i in range(turns)]
            lay_on(piece, "bone", points, faces, np.array([0.55] + [0.85] * 8 + [0.3] * 8)[:, None] * vec(0.92, 0.84, 0.70) * random.uniform(0.7, 1.0), None, True)
        at += 0.088


# ---------- who mourns them ----------


def mourner(piece: Piece, place: tuple, name: str, size: float = 1.0, turn: float = 0.0, slot: str = "marble", hue: np.ndarray = None, light: float = 0.3) -> None:
    """A man in a cloak to the ground, his hood over his face, a shield before him. His front is -Y."""
    hue = BLACK * 1.5 if hue is None else hue
    #       height, half width, half depth, how far forward, how deep its folds
    rows = (
        (0.00, 0.43, 0.40, -0.02, 0.060), (0.04, 0.415, 0.385, -0.02, 0.060), (0.22, 0.375, 0.335, -0.02, 0.052), (0.50, 0.335, 0.285, -0.02, 0.042), (0.80, 0.310, 0.250, -0.02, 0.032), (1.05, 0.305, 0.235, -0.02, 0.022), (1.25, 0.315, 0.225, -0.01, 0.014),
        (1.38, 0.285, 0.205, 0.00, 0.010), (1.46, 0.215, 0.180, -0.01, 0.008), (1.52, 0.165, 0.175, -0.03, 0.006), (1.60, 0.158, 0.190, -0.05, 0.005), (1.70, 0.155, 0.200, -0.065, 0.005), (1.79, 0.135, 0.180, -0.060, 0.004), (1.86, 0.090, 0.125, -0.040, 0.002), (1.895, 0.030, 0.045, -0.015, 0.0),
    )
    sides = 44
    around = math.tau * np.arange(sides) / sides
    points, shades = [], []
    for high, wide, long, out, fold in rows:
        wave = np.sin(around * 11.0 + high * 1.3) * 0.6 + np.sin(around * 7.0 + 1.0 + high * 0.8) * 0.4
        grow = 1.0 + fold / wide * wave
        x, y = np.sin(around) * wide * grow, -np.cos(around) * long * grow + out
        front = np.exp(-((np.minimum(around, math.tau - around) / 0.62) ** 2))
        if 1.50 < high < 1.84:  # the opening of the hood: its edge comes forward, its dark goes back
            y = y + front * 0.16 - np.exp(-(((np.minimum(around, math.tau - around) - 0.78) / 0.20) ** 2)) * 0.055
        points.append(np.stack([x, y, np.full(sides, high)], 1))
        shade = 0.72 + 0.34 * wave * min(fold / 0.03, 1.0)
        shades.append(np.where((high > 1.50) & (high < 1.84), shade * (1.0 - 0.93 * front), shade))
    points = np.concatenate(points + [np.array([(0.0, 0.01, 1.905)])])
    shades = np.clip(np.concatenate(shades + [np.array([0.9])]), 0.03, 1.3)
    faces = [(r * sides + i, r * sides + (i + 1) % sides, (r + 1) * sides + (i + 1) % sides, (r + 1) * sides + i) for r in range(len(rows) - 1) for i in range(sides)]
    faces += [((len(rows) - 1) * sides + i, (len(rows) - 1) * sides + (i + 1) % sides, len(rows) * sides) for i in range(sides)]
    way = turned(0.0, 0.0, turn)
    lay_on(piece, slot, points * size @ way.T + vec(*place), faces, shades[:, None] * hue, None, True)
    shield(piece, name, tuple(way @ (vec(0.0, -0.335, 0.94) * size) + vec(*place)), 0.62 * size, way @ turned(4.0), light, name == SWORN[-1])
    for side_of in (-1, 1):  # his hands on the edge of it
        hand = np.array([(0.0, 0.0, 0.055), (0.040, -0.020, 0.0), (0.0, -0.045, 0.0), (-0.040, -0.020, 0.0), (0.0, 0.0, -0.075)])
        lay_on(piece, slot, (hand + (side_of * 0.235, -0.335, 1.13)) * size @ way.T + vec(*place), [(0, 3, 2), (0, 2, 1), (4, 2, 3), (4, 1, 2)], np.tile(hue * 1.6, (5, 1)), None, True)


def bearer(piece: Piece) -> None:
    block_of(piece, "marble", (0.46, 0.44), [(0.05, 0.0), (0.05, 0.10), (0.02, 0.13), (0.0, 0.17)], (0, 0, 0), 0.16)
    mourner(piece, (0.0, 0.0, 0.17), SWORN[-1], 1.10)
    piece.ring_solid(0.50, 0.0, 2.2, 8)


def standing(piece: Piece, x: float, name: str, random) -> None:
    """In his niche, two candles at his feet."""
    block_of(piece, "marble", (0.62, 0.34), [(0.04, 0.0), (0.04, 0.06), (0.0, 0.10), (0.0, 0.36), (0.04, 0.40), (0.04, 0.46)], (x, 0.04, 0.0), 0.17)
    mourner(piece, (x, 0.05, 0.46), name, 1.30, 0.0, "marble", STONE * 1.1, 0.75)
    for side in (-1, 1):
        for index in range(3):
            at = vec(x + side * (0.80 + 0.17 * (index % 2)), 0.20 - 0.15 * index, 0.46)
            candle(piece, random, at, 0.040, random.uniform(0.14, 0.42), True)
        timber(piece, (x + side * 0.94 - 0.30, -0.16, 0.0), (x + side * 0.94 + 0.30, NICHE_DEEP - 0.02, 0.455), "iron", 0.9)
    piece.solid((x - 1.25, -0.34, 0.0), (x + 1.25, 0.0, 2.6))
    shine(piece, (x, NICHE_DEEP - 0.012, 1.75), 2.62, 3.1, ((-0.90, -0.75), (0.90, -0.75)), 0.90)


def bank(piece: Piece, x: float, random) -> None:
    """Candles on four steps of iron, for whoever still came: more wax than light."""
    for row in range(4):
        y, z = -0.30 + 0.17 * row, 0.34 + 0.23 * row
        timber(piece, (x - 1.06, y - 0.075, z - 0.02), (x + 1.06, y + 0.075, z), "iron", 1.1, 0.004)
        for side in (-1, 1):
            timber(piece, (x + side * 1.04 - 0.02, y - 0.02, 0.0), (x + side * 1.04 + 0.02, y + 0.02, z), "iron", 0.9, 0.004)
        count = 9
        for index in range(count):
            if random.random() < 0.18:
                continue
            at = vec(x - 0.94 + 1.88 * index / (count - 1) + random.uniform(-0.03, 0.03), y + random.uniform(-0.02, 0.02), z)
            candle(piece, random, at, random.uniform(0.026, 0.038), random.uniform(0.05, 0.26), random.random() < 0.72)
    shine(piece, (x, NICHE_DEEP - 0.012, 1.55), 2.62, 2.9, ((-0.6, -0.35), (0.0, -0.3), (0.6, -0.35)), 0.95)
    shield(piece, SWORN[random.integers(13)], (x, NICHE_DEEP - 0.07, 2.35), 1.05, None, 0.85)
    piece.solid((x - 1.1, -0.38, 0.0), (x + 1.1, 0.0, 1.1))


def niches(piece: Piece, kinds: dict, seed: int) -> None:
    random = np.random.default_rng(seed)
    for x, kind in kinds.items():
        if kind == "bones":
            bones(piece, x, random)
        elif kind == "bank":
            bank(piece, x, random)
        else:
            standing(piece, x, kind, random)


# ---------- behind the one who never came ----------


def south(piece: Piece) -> None:
    random, bay = np.random.default_rng(31), 1.34
    block_of(piece, "marble", (9.75, 0.30), [(0.12, 0.0), (0.12, 0.14), (0.06, 0.20), (0.0, 0.26), (0.0, 0.86), (0.05, 0.92), (0.10, 0.96), (0.10, 1.04)], (0.0, -0.32, 0.0), 0.15, (28, 2))
    timber(piece, (-9.55, -0.24, 1.04), (9.55, -0.12, 4.62), "marble", 0.06)
    timber(piece, (-9.72, -0.34, 4.62), (9.72, -0.10, 4.84), "marble", 0.15, 0.04)
    timber(piece, (-9.70, -0.36, 4.80), (9.70, -0.14, 4.87), "gilt", 0.75, 0.02)
    for index in range(14):
        x, last = (index - 6.5) * bay, index == 7
        name = SWORN[index if index < 7 else index - 1] if not last else ""
        pointed(piece, (x, -0.27), bay / 2.0 - 0.09, 1.06, 4.42, 0.038, "gilt", 0.75)
        if last:  # where his would be there are four holes and the mark of a chisel
            for a, b in ((-0.22, 3.05), (0.22, 3.05), (-0.16, 2.45), (0.16, 2.45)):
                wooden(piece, [(0.03, 0.0), (0.03, 0.02)], (x + a, -0.26, b), 8, "iron", 0.5)
        else:
            shield(piece, name, (x, -0.28, 2.72), 0.98, None, 0.85)
            shine(piece, (x, -0.262, 1.95), bay * 1.1, 2.4, ((0.0, -0.55),), 0.85)
        if not last:
            candle(piece, random, vec(x, -0.50, 1.045), 0.046, 0.26 + 0.20 * random.random(), True)
        crest(piece, (x, -0.26, 4.86), 0.40, 5, 130.0)
    for index in range(15):
        pinnacle(piece, ((index - 7) * bay, -0.28, 4.86), 0.72, 0.055)


def lamp(piece: Piece, lit: bool) -> None:
    """Its origin is the hook in the vault, and it hangs 9 m under it."""
    drop = -9.0
    for index in range(20):
        high = drop + 0.95 + index * (8.0 / 20.0)
        piece.block("iron", (0, 0, high + 0.2), (0.050, 0.026, 0.40), (0, 0, 90 * (index % 2)), 0.01, shade=0.8)
    for high, radius, thick in ((drop, 0.25, 0.024), (drop + 0.52, 0.25, 0.024), (drop + 0.60, 0.19, 0.016)):
        torus(piece, "gilt", radius, thick, Matrix.Translation((0, 0, high)), 20, 0.7)
    for index in range(6):
        a, b = polar(0.25, 60.0 * index)
        piece.beam("gilt", (a, b, drop), (a, b, drop + 0.52), 0.022, 0.022, 0.7, 0.004)
        piece.beam("gilt", (a, b, drop + 0.52), (0, 0, drop + 0.95), 0.018, 0.018, 0.65, 0.004)
    wooden(piece, [(0.001, -0.20), (0.035, -0.17), (0.05, -0.12), (0.03, -0.08), (0.24, -0.01), (0.24, 0.02), (0.001, 0.03)], (0, 0, drop), 16, "gilt", 0.7)
    wooden(piece, [(0.055, 0.0), (0.05, 0.16), (0.001, 0.17)], (0, 0, drop + 0.03), 10, "bone", 0.9)
    if lit:
        wooden(piece, [(0.008, 0.0), (0.050, 0.05), (0.058, 0.10), (0.036, 0.19), (0.001, 0.32)], (0, 0, drop + 0.20), 10, "sliver", 1.0)


PIECES = {
    "graves_floor_a": lambda p: ledgers(p, (cross, arms("wolf"))), "graves_floor_b": lambda p: ledgers(p, (death, cross)), "graves_floor_c": lambda p: ledgers(p, (arms("rose"), death)),
    "graves_west": lambda p: niches(p, {18.0: "wolf", 14.0: "bones", 10.0: "bank", 6.0: "bones", 2.0: "boar", -2.0: "bones", -6.0: "bank", -10.0: "bones", -14.0: "tower", -18.0: "bones"}, 81),
    "graves_east": lambda p: niches(p, {-18.0: "bones", -14.0: "roc", -10.0: "bones", -6.0: "bank", -2.0: "oak", 2.0: "bones", 14.0: "bones", 18.0: "sun"}, 83),
    "graves_south": south, "graves_bearer": bearer, "graves_lamp": lambda p: lamp(p, True), "graves_lamp_dead": lambda p: lamp(p, False),
}


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for piece_name, build in PIECES.items():
        shaped = Piece(piece_name)
        build(shaped)
        shaped.finish(slots, 0.0)

    export_kit("graves_kit.glb")
