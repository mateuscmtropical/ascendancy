"""The throne hall of the living armours' keep as the court of a king who had gold to spare: art/dungeons/court_kit.glb.

  court_floor           4 m of black marble in fillets of brass
  court_vault           a bay of the vault, a red nearly black sown with gold
  court_north, _south   in every niche a mosaic of gold with the arms of one of the sworn and two candles; on every pier,
                        behind his statue, a long cloth of the crown, slit at its foot
  court_west            over the throne: a glory of blades round the wheel of glass, the mosaics of the end wall and the
                        two great cloths of who sits there
  court_east            the mosaics of the wall one comes in by

The throne, its dais and what Aldric does on them are not of this kit. The owner (02/01): "acho que pode melhorar todas
as salas". References: the gold grounds of Ravenna and of the throne hall of Neuschwanstein. Shapes by Claude.

Usage: python tools_src/build_dungeon_kit_court.py   (bpy 5.2 wheel)
"""

import math
import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

from arms_sheet import SWORN  # noqa: E402
from build_dungeon_kit_halls import NICHE_DEEP, vault  # noqa: E402
from dungeon_bones import turned, vec  # noqa: E402
from dungeon_masonry import Piece, export_kit  # noqa: E402
from gallery_frames import bracket, lay_on  # noqa: E402
from hall_arts import IVORY, JET, banner, block_of, crest, framed_squares, mosaic, niche_half, painted_vault, pinnacle, rod, shield, shine  # noqa: E402

GOLD, WINE, AZURE, PEARL = vec(1.0, 1.0, 1.0), vec(0.34, 0.035, 0.05), vec(0.05, 0.13, 0.42), vec(0.72, 0.70, 0.64)
HIGH = 2.28  # of the middle of a shield in its niche


def ground(x: float, z: float) -> tuple:
    """A border of wine and pearl, a ring of azure round the shield, rays of two golds from it."""
    edge = min(niche_half(z), niche_half(z + 0.10)) - abs(x)
    far = math.hypot(x, (z - HIGH) * 0.92)
    if edge < 0.16 or z < 0.66:
        return "glaze", WINE
    if edge < 0.27 or z < 0.77:
        return "glaze", PEARL
    if 0.86 < far < 0.98:
        return "glaze", AZURE
    ray = math.cos(math.atan2(x, z - HIGH) * 12.0)
    if far >= 0.98 and ray > 0.72:
        return "glaze", vec(0.56, 0.16, 0.05)

    return "gilt", GOLD * (0.98 if ray > 0.0 else 0.72)


def niche(piece: Piece, x: float, name: str, random, seed: int) -> None:
    deep = NICHE_DEEP - 0.012
    mosaic(piece, x, deep, 0.50, 4.02, ground, seed)
    shield(piece, name, (x, deep - 0.06, HIGH), 1.16, None, 0.85, name == SWORN[-1])
    for side in (-1, 1):
        bracket(piece, random, (x + side * 0.88, deep, 1.42), (0.0,), 1.05)
    shine(piece, (x, deep - 0.018, 2.0), 2.62, 2.9, ((-0.88, -0.15), (0.88, -0.15)), 0.95)
    block_of(piece, "marble", (1.20, 0.17), [(0.0, 0.0), (0.03, 0.03), (0.03, 0.055), (0.0, 0.07)], (x, NICHE_DEEP - 0.19, 0.455), 0.10)


def cloth(piece: Piece, x: float, seed: float) -> None:
    """Of the crown, from the capital of a pier to over the helm of who stands before it."""
    off = -0.86
    rod(piece, (x - 0.98, off + 0.03, 7.62), (x + 0.98, off + 0.03, 7.62), 0.034)
    crest(piece, (x, off, 7.66), 0.34, 7, 190.0)
    slit = lambda at: 0.86 + 0.14 * np.abs(np.sin(at * 8.2 + seed)) ** 0.6 - 0.10 * np.exp(-(((at - 0.62) / 0.05) ** 2))  # noqa: E731
    banner(piece, (("aldric", 0.56), ("royal", 0.44)), (x, off, 7.60), 1.72, 3.55, seed=seed, folds=0.07, tail=0.12, torn=slit)


def side(piece: Piece, places: dict, piers: tuple, seed: int) -> None:
    random = np.random.default_rng(seed)
    for index, (x, name) in enumerate(places.items()):
        niche(piece, x, name, random, seed * 31 + index)
    for index, x in enumerate(piers):
        cloth(piece, x, seed + index * 1.9)


def round_of(names: tuple, places: tuple) -> dict:
    return {x: names[index % len(names)] for index, x in enumerate(places)}


def west(piece: Piece) -> None:
    random, middle = np.random.default_rng(23), 12.2
    for index, x in enumerate((-14.0, -10.0, -6.0, 6.0, 10.0, 14.0)):
        niche(piece, x, SWORN[(index * 2 + 1) % 13], random, 900 + index)

    for index in range(56):  # the glory: a sword for every season he has sat there
        way = turned(0.0, 360.0 / 56.0 * index)
        near, long = 4.55, (6.35, 5.35, 5.85, 5.35)[index % 4]
        wide = (0.15, 0.095, 0.12, 0.095)[index % 4]
        if long + middle > 17.2 and abs(math.sin(math.tau * index / 56.0)) < 0.25:
            long = 5.0
        blade = np.array([(-wide, 0.0, near), (0.0, -0.09, near), (wide, 0.0, near), (wide * 0.8, 0.0, long - 0.35), (0.0, -0.05, long - 0.35), (-wide * 0.8, 0.0, long - 0.35), (0.0, 0.0, long)]) @ way.T + (0.0, -0.16, middle)
        lay_on(piece, "gilt", blade, [(0, 1, 4, 5), (1, 2, 3, 4), (5, 4, 6), (4, 3, 6)], np.array([0.5, 1.0, 0.5, 0.55, 1.05, 0.55, 1.0]))
    angles = math.tau * np.arange(65) / 64
    for radius, thick in ((4.50, 0.10), (4.86, 0.055)):
        ring = [np.stack([(radius + a) * np.sin(angles), np.full(65, -0.16 - b), middle + (radius + a) * np.cos(angles)], 1) for a, b in ((-thick, 0.0), (0.0, thick), (thick, 0.0))]
        faces = [(r * 65 + i, r * 65 + i + 1, (r + 1) * 65 + i + 1, (r + 1) * 65 + i) for r in range(2) for i in range(64)]
        lay_on(piece, "gilt", np.concatenate(ring), faces, np.repeat([0.5, 1.05, 0.6], 65), None, False)

    for x in (-9.9, 9.9):
        rod(piece, (x - 1.95, -0.22, 9.9), (x + 1.95, -0.22, 9.9), 0.055)
        for way in (-1, 1):
            pinnacle(piece, (x + way * 1.95, -0.22, 9.85), 0.7, 0.08)
        slit = lambda at: 0.84 + 0.16 * np.abs(np.sin(at * 7.0 + x)) ** 0.5 - 0.20 * np.exp(-(((at - 0.3) / 0.04) ** 2))  # noqa: B023, E731
        banner(piece, "aldric", (x, -0.24, 9.86), 3.5, 5.4, seed=x, folds=0.11, tail=0.10, torn=slit)


def east(piece: Piece) -> None:
    for index, x in enumerate((-11.4, 11.4)):
        rod(piece, (x - 1.0, -0.15, 9.3), (x + 1.0, -0.15, 9.3), 0.036)
        banner(piece, (("aldric", 0.5), ("royal", 0.5)), (x, -0.16, 9.27), 1.8, 4.4, seed=x, folds=0.07, tail=0.14)


NORTH = (-26.0, -22.0, -18.0, -14.0, -10.0, -6.0, -2.0, 2.0, 6.0, 10.0, 14.0, 18.0, 22.0, 26.0)
SOUTH = (26.0, 22.0, 10.0, 6.0, 2.0, -2.0, -6.0, -10.0, -14.0, -18.0, -22.0, -26.0)
PIECES = {
    "court_floor": lambda p: framed_squares(p, JET, vec(0.085, 0.030, 0.034), IVORY * 1.05),
    "court_vault": lambda p: painted_vault(p, lambda q: vault(q, 32, 9.6, 8.0, 8.0), "court_vault", 0.7),
    "court_north": lambda p: side(p, round_of(SWORN, NORTH), (-20.0, -12.0, -4.0, 4.0, 12.0, 20.0), 3),
    "court_south": lambda p: side(p, round_of(SWORN[3:] + SWORN[:3], SOUTH), (20.0, 12.0, 4.0, -4.0, -12.0, -20.0), 5),
    "court_west": west, "court_east": east,
}


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for piece_name, build in PIECES.items():
        shaped = Piece(piece_name)
        build(shaped)
        shaped.finish(slots, 0.0)

    export_kit("court_kit.glb")
