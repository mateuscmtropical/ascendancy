"""Those who came before the hero into the living armours' keep: art/dungeons/fallen_kit.glb.

  fallen_seated   a knight who sat down against the wall and never got up; the origin is at the foot of the wall behind him
  fallen_lying    one shot through the chest, on his back, still reaching for his sword
  fallen_heap     what is left of an older one, swept together

The owner (31/12): "algumas coisas ainda tem o 3D ruim de dentro da dungeon, tipo esqueletos". The bones they replace were
sticks and balls of one white. Same rules as build_dungeon_kit.py: one node per piece, slots by name, -Y is Godot +Z,
origin on the ground. References: the corpses of Dark Souls and Elden Ring, which tell what killed them. The poses and
the shapes are the Claude's.

Usage: python tools_src/build_dungeon_kit_fallen.py   (bpy 5.2 wheel)
"""

import math
import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

from dungeon_bones import RIB_DROP, SKULL_SIZE, SPINE, forearm, hand, limb, rib, teeth, thick, turned, vec, vertebra  # noqa: E402
from dungeon_masonry import Piece, export_kit  # noqa: E402
from dungeon_remains import Remains, bolt, facing, greave, helm, lay, rag, shoulder_plate, sword  # noqa: E402

DOWN, UP, FRONT, BACK = vec(0, 0, -1), vec(0, 0, 1), vec(0, -1, 0), vec(0, 1, 0)


def put_all(remains: Remains, parts: list, frame: tuple, size: float = 1.0) -> None:
    for slot, shape, sharp in parts:
        remains.put(slot, shape, frame, size=size, tint=1.0, sharp=sharp)


def laid(way, place, flat=UP) -> tuple:
    """Frame of a sword that lies with its point to `way` and its flat to `flat`."""
    along = np.asarray(way, float) / np.linalg.norm(way)
    up = np.asarray(flat, float) - along * np.dot(flat, along)
    up /= np.linalg.norm(up)

    return np.stack([np.cross(up, along), up, along], 1), np.asarray(place, float)


def spread(across: np.ndarray, along: np.ndarray, high, random, folds: float) -> np.ndarray:
    """Cloth on the floor: rows along, columns across; high(x, y) is what it lies on."""
    x, y = np.meshgrid(across, along)
    waves = folds * (np.sin(x * 21.0 + y * 6.0) + 0.7 * np.sin(y * 17.0 - x * 9.0 + 1.3)) * 0.5 + folds * 0.9

    return np.stack([x + random.normal(0, 0.006, x.shape), y + random.normal(0, 0.006, x.shape), high(x, y) + np.maximum(waves, 0.004)], -1)


def seated(piece: Piece) -> None:
    remains = Remains(11, 0.0)
    pelvis = (turned(-34.0, 3.0, 4.0), vec(0.0, -0.245, 0.088))
    found = lay(remains, {
        "pelvis": pelvis,
        "spine": [(0.004, -0.088, 0.262), (0.014, -0.066, 0.400), (0.032, -0.100, 0.530), (0.052, -0.158, 0.618), (0.066, -0.215, 0.668)],
        "chest": (0.05, -1.0, 0.02),
        "head": turned(44.0, 17.0, 14.0),
        "jaw": 15.0,
        "ribs": {(1, 7): 0.55, (-1, 4): 0.72},
        "arms": {
            1: {"wrist": (0.165, -0.560, 0.425), "pole": (0.75, 0.25, -0.35), "palm": (-0.15, -0.35, -0.9), "fingers": (-0.10, -0.85, -0.55), "curls": (26, 34, 20)},
            -1: {"wrist": (-0.340, -0.318, 0.062), "pole": (-0.55, 0.85, 0.1), "palm": (0.05, -0.16, -1.0), "fingers": (-0.18, -1.0, -0.10), "curls": (24, 52, 34)},
        },
        "legs": {
            1: {"ankle": (0.185, -0.700, 0.078), "pole": (0.12, -0.35, 1.0), "toes": (0.16, -1.0, -0.02), "sole": (0, 0, 1)},
            -1: {"ankle": (-0.215, -1.020, 0.062), "pole": (-0.55, -0.1, 0.9), "toes": (-0.72, -0.45, 0.62), "sole": (-0.1, -1.0, 0.35)},
        },
    })
    remains.put("rust", shoulder_plate(), (found["girdle"][0] @ turned(0, 10, 0), found[1]["shoulder"] + vec(-0.006, 0, 0.004)), tint=1.0)
    remains.put("iron", greave(), found[-1]["shin"], True, tint=1.0)
    remains.put("iron", helm(), (turned(-96.0, 12.0, -38.0), vec(0.395, -0.330, 0.119)), size=0.93, tint=1.0)
    put_all(remains, sword(), laid((-0.95, -0.30, 0.0), (-0.440, -0.445, 0.024)))
    _seated_cloth(remains)
    remains.give(piece)
    piece.solid((-0.30, -0.42, 0.0), (0.30, 0.0, 0.78))


def _seated_cloth(remains: Remains) -> None:
    """The cloak he leaned on: down the wall behind him and out under him; and what hung from his belt."""
    random = remains.random
    across = np.linspace(-0.40, 0.44, 15)
    fall = np.array([(-0.022, 0.56), (-0.018, 0.46), (-0.016, 0.34), (-0.020, 0.22), (-0.034, 0.11), (-0.075, 0.030), (-0.160, 0.008), (-0.260, 0.006), (-0.370, 0.006), (-0.470, 0.006), (-0.560, 0.006)])
    narrow = np.array([0.62, 0.74, 0.84, 0.92, 1.0, 1.08, 1.12, 1.15, 1.12, 1.05, 0.95])
    folds = 0.010 * (1.0 + np.sin(across * 24.0)) + 0.008 * (1.0 + np.sin(across * 41.0 + 1.0))
    cloak = np.array([[(x * wide + 0.015, y - fold * (0.9 if high > 0.02 else 0.15), high + (fold if high < 0.05 else 0.0)) for x, fold in zip(across, folds)] for (y, high), wide in zip(fall, narrow)])
    remains.put("cloth", rag(cloak, random, 1.0), tint=1.0)
    belt = np.array([[(x * (1.0 + 0.5 * s), -0.300 - 0.30 * s, 0.150 - 0.135 * min(s * 1.6, 1.0) + 0.012 * math.sin(x * 60 + s * 5) + 0.012) for x in np.linspace(-0.072, 0.072, 7)] for s in np.linspace(0, 1, 8)])
    remains.put("cloth", rag(belt, random, 1.0), tint=0.9)


def lying(piece: Piece) -> None:
    remains = Remains(23)
    pelvis = (facing((0.06, 0.0, 1.0), (0.04, 1.0, 0.0)), vec(0.0, -0.10, 0.092))
    found = lay(remains, {
        "pelvis": pelvis,
        "spine": [(0.006, 0.110, 0.052), (0.000, 0.250, 0.040), (-0.016, 0.385, 0.052), (-0.030, 0.470, 0.062), (-0.036, 0.535, 0.068)],
        "chest": (-0.05, 0.05, 1.0),
        "head": facing((0.78, -0.10, 0.62), (-0.12, 1.0, 0.10)),
        "jaw": 21.0,
        "ribs": {(1, 5): 0.5, (1, 6): 0.62, (-1, 8): 0.6},
        "arms": {
            1: {"wrist": (0.055, 0.175, 0.262), "pole": (0.9, -0.25, -0.5), "palm": (-0.45, 0.25, -0.85), "fingers": (-0.80, 0.45, 0.05), "curls": (30, 40, 24)},
            -1: {"wrist": (-0.560, 0.690, 0.030), "pole": (-0.5, -0.6, 0.15), "palm": (0.05, 0.1, 1.0), "fingers": (-0.75, 0.65, 0.02), "curls": (16, 26, 18)},
        },
        "legs": {
            1: {"ankle": (0.060, -0.580, 0.056), "pole": (0.95, -0.15, 0.42), "toes": (0.80, -0.50, 0.25), "sole": (0.1, 1.0, 0.1)},
            -1: {"ankle": (-0.200, -0.880, 0.056), "pole": (-0.30, 0.0, 1.0), "toes": (-0.50, -0.25, 0.80), "sole": (0.1, 1.0, 0.1)},
        },
    })
    chest = found["chest"]

    for spot, way in (((0.045, -0.155, -0.02), (0.20, -0.72, 0.52)), ((-0.050, -0.150, 0.06), (0.05, -0.80, 0.48)), ((0.075, -0.120, 0.095), (0.34, -0.72, 0.42))):
        frame = (facing(chest[0][:, 2], chest[0] @ vec(*way)), chest[0] @ vec(*spot) + chest[1])
        put_all(remains, bolt(), frame)

    remains.put("iron", greave(), found[-1]["shin"], True, tint=1.0)
    remains.put("rust", greave(), found[1]["shin"], tint=1.0)
    remains.put("rust", shoulder_plate(), (found["girdle"][0] @ turned(0, 20, 0), found[-1]["shoulder"] + vec(0.004, 0, 0.006)), True, tint=1.0)
    remains.put("rust", helm(), (turned(-84.0, 0.0, 128.0), vec(0.330, 0.660, 0.117)), size=0.93, tint=1.0)
    put_all(remains, sword(seed=8), laid((-0.55, 1.0, 0.0), (-0.905, 0.900, 0.018)))
    x, y = np.linspace(-0.36, 0.30, 13), np.linspace(-0.42, 0.40, 15)
    remains.put("cloth", rag(spread(x, y, lambda one, two: 0.0 * one, remains.random, 0.010)[::-1], remains.random, 1.0), tint=0.95)
    lap = spread(np.linspace(-0.15, 0.15, 9), np.linspace(-0.36, -0.02, 9), lambda one, two: 0.178 * np.exp(-((one / 0.155) ** 6)) * np.clip((two + 0.42) / 0.20, 0.0, 1.0), remains.random, 0.010)
    remains.put("cloth", rag(lap[::-1], remains.random, 1.0), tint=1.0)
    remains.give(piece)


def heap(piece: Piece) -> None:
    remains = Remains(37)
    random = remains.random
    size = SKULL_SIZE
    head = (turned(-16.0, 9.0, -24.0), vec(0.055, -0.150, 0.124))
    remains.put("bone", thick("skull"), head, size=size, tint=1.05)
    remains.put("bone", teeth((0, -0.060), (0.027, 0.027), -0.094, -0.072, 14), head, size=size, tint=0.95)
    jaw = (turned(62.0, 0.0, 70.0), vec(-0.235, -0.215, 0.105))
    remains.put("bone", thick("jaw"), jaw, size=size)
    remains.put("bone", teeth((0, -0.056), (0.026, 0.026), -0.088, -0.106, 14), jaw, size=size, tint=0.95)
    remains.put("bone", thick("pelvis"), (turned(-52.0, 8.0, 30.0), vec(-0.055, 0.135, 0.108)))

    for name, top, end, front in (
        ("thigh", (-0.330, -0.070, 0.030), (0.075, 0.070, 0.055), UP), ("thigh", (0.340, 0.120, 0.034), (-0.060, -0.060, 0.082), (0, 1, 0.4)),
        ("shin", (-0.170, 0.300, 0.030), (0.160, 0.170, 0.028), UP), ("upper_arm", (0.300, -0.235, 0.026), (0.230, 0.055, 0.024), UP), ("shin", (-0.420, 0.140, 0.030), (-0.270, -0.200, 0.026), (1, 0, 0.3)),
    ):
        remains.put("bone", thick(name), limb(top, end, front))

    for index in range(9):
        spin, away = random.uniform(0, math.tau), random.uniform(0.10, 0.36)
        lean = facing((math.cos(spin) * 0.15, math.sin(spin) * 0.15, 1.0), (math.cos(spin), math.sin(spin), 0.0))
        remains.put("bone", rib(2 + index % 7, random.uniform(0.6, 1.0)), (lean @ turned(-90.0), vec(math.cos(spin * 1.7) * away * 0.7, math.sin(spin * 1.7) * away * 0.55 + 0.03, 0.016 + 0.05 * max(0.0, 0.3 - away) + RIB_DROP[2 + index % 7] * 0.08)), index % 2 == 0)

    for index in range(11):
        spin, away = random.uniform(0, math.tau), random.uniform(0.18, 0.44)
        turn = turned(*random.uniform(-90, 90, 2), math.degrees(spin))
        remains.put("bone", vertebra(*SPINE[index % 2][1:]), (turn, vec(math.cos(spin) * away, math.sin(spin) * away * 0.75, 0.017)))

    wrist = (facing(DOWN, (-0.5, -0.9, 0.0)), vec(0.335, -0.075, 0.018))
    remains.put("bone", hand((8, 12, 8)), wrist)
    remains.put("bone", forearm(limb((0.420, 0.170, 0.020), wrist[1], UP), wrist, 1))
    remains.put("rust", helm(), (turned(-100.0, 0.0, 205.0), vec(-0.390, 0.320, 0.113)), size=0.93, tint=1.0)
    x, y = np.linspace(-0.34, 0.34, 12), np.linspace(-0.26, 0.34, 11)
    remains.put("cloth", rag(spread(x, y, lambda one, two: 0.0 * one, random, 0.011)[::-1], random, 1.0), tint=0.9)
    remains.give(piece)


PIECES = {"fallen_seated": seated, "fallen_lying": lying, "fallen_heap": heap}


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for piece_name, build in PIECES.items():
        shaped = Piece(piece_name)
        build(shaped)
        shaped.finish(slots, 0.0)

    export_kit("fallen_kit.glb")
