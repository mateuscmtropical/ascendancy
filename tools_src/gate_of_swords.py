"""The gate of the thirteen swords of the living armours' castle, two pieces of build_dungeon_kit_gatehouse.py:

  gate_doors   two leaves of oak cut to the arch, hung on wrought iron, in the stones that hold them
  gate_vigil   the thirteen swords planted before it in two wings, each with the helm of who laid it down; one fell

What they replace (oath_gate of build_dungeon_kit_oath.py) was made of boxes: boards that climbed to the arch in steps, a
corner of the castle's own wall through the middle of them, and helms like buckets, in the way of whoever goes in. Here
the swords are the game's and the helms are those of the knights inside (stone_figures.py). Origin of the gate, -Y out.

References: the ironwork of the doors of Notre-Dame, the helms left on swords of a soldier's grave. Shapes and measures
are the Claude's.
"""

import math
from functools import partial

import numpy as np
from mathutils import Matrix

from build_dungeon_kit_halls import torus
from dungeon_bones import tube, turned, vec
from dungeon_masonry import SINK, UV_SIZES, Piece
from dungeon_remains import noise, plate
from stone_figures import STANDING, Arms, helm, lay

UV_SIZES["plank"] = (0.74, 0.96, 1.2, 0.27)  # one board takes the strip once: no fold in its grain

HALF, SPRING, POINT = 3.0, 3.1, 0.62  # of the opening, as arch_ring() takes them
REACH = HALF * 2.0 * POINT
FACE = -0.74  # the outer side of the leaves: a corner of the castle's wall comes to -0.57 behind them
BOARDS = 6
STRAPS = (0.78, 2.42, 4.02)  # how high the hinges run
NAILED = (1.6, 3.22, 4.72)
OUTWARD = Matrix.Rotation(math.pi / 2.0, 4, "X")  # what grew up grows out of the door

SWORD, HAND = "espada_longa", 1.0  # how high the hand of a planted one is
SWORD_SIZE, HELM_SIZE = 1.3, 1.08
GUARD = 0.10  # from its hand down to where a helm rests
POINT_DOWN = np.diag([-1.0, 1.0, -1.0]) @ STANDING
RUST = np.array([0.60, 0.42, 0.30])
WORN = 0.82
## Where each is planted: none nearer than 1.7 m to the middle, for that is the way in and what the camera looks along.
LEFT_WING = ((-1.85, -1.75), (-2.95, -1.95), (-2.25, -2.85), (-3.20, -3.10), (-2.0, -4.0), (-2.95, -4.3), (-2.35, -5.25))
RIGHT_WING = ((1.9, -1.7), (2.85, -2.05), (2.15, -2.95), (3.0, -3.3), (2.05, -4.2), (2.9, -4.75))
PLUMED, RAGGED = (0, 3, 6, 8, 11), (1, 2, 4, 6, 7, 9, 10, 12)
FALLEN = 5  # this one leans, and its helm is on the ground


def crown(x: float) -> float:
    """How high the arch is over x."""
    return SPRING + math.sqrt(max(REACH**2 - (abs(x) + REACH - HALF) ** 2, 0.0))


# ---------- the doors ----------


def gate_doors(piece: Piece) -> None:
    """Without solids: those of the gate that stood here are still in the plan of the castle."""
    for side in (-1, 1):
        for row in range(11):
            wide = 0.95 if row % 2 else 0.80
            piece.block("trim", (side * (HALF + wide / 2.0 - 0.02), 0.0, SINK + 0.6 + row * 0.52), (wide, 1.9 + 0.12 * (row % 2), 0.50), chamfer=0.05, jitter=0.012)

    piece.arch_ring(HALF * 2.0, SPRING, POINT, -0.95, 0.95, 0.6, "trim", 8)
    piece.span("trim", (-HALF - 0.05, -1.35, SINK), (HALF + 0.05, FACE + 0.1, 0.06), 0.04, 0.9)
    _leaf(piece, -1)
    _leaf(piece, 1)
    piece.span("iron", (-0.06, FACE - 0.05, 0.08), (0.06, FACE + 0.04, crown(0.0) - 0.02), 0.02, 0.95)


def _leaf(piece: Piece, side: int) -> None:
    edges = np.linspace(0.02, HALF, BOARDS + 1)
    _board(piece, side, edges[0], edges[-1], FACE + 0.10, FACE + 0.13, "dark", 1.0)

    for index, (near, far) in enumerate(zip(edges, edges[1:])):
        proud = 0.016 * (index % 2)
        _board(piece, side, near + 0.007, far - 0.007, FACE - proud, FACE + 0.11, "plank", 0.80 + 0.075 * ((index * 5 + (side > 0) * 2) % 4))
        for high in NAILED:
            if high < crown(far) - 0.35:
                _nail(piece, side * (near + far) / 2.0, high, FACE - proud, 0.034)

    for high in STRAPS:
        _hinge(piece, side, high)

    hold = Matrix.Translation((side * 0.40, FACE, 1.46))
    piece.lathe("iron", [(0.135, -0.01), (0.135, 0.022), (0.10, 0.04), (0.045, 0.055), (0.040, 0.085), (0.0, 0.10)], 14, smooth=True, frame=hold @ OUTWARD)
    torus(piece, "iron", 0.165, 0.021, Matrix.Translation((side * 0.40, FACE - 0.085, 1.31)) @ Matrix.Rotation(math.radians(81.0), 4, "X"), 20)


def _board(piece: Piece, side: int, near: float, far: float, front: float, back: float, material: str, shade: float) -> None:
    """From the ground into the stones of the arch, its top cut as the arch goes."""
    across = np.linspace(near, far, 4)
    outline = [(side * near, 0.06), (side * far, 0.06)] + [(side * x, crown(x) + 0.07) for x in across[::-1]]
    piece.prism(material, outline, front, back, shade=shade)


def _nail(piece: Piece, x: float, high: float, face: float, size: float) -> None:
    piece.lathe("iron", [(size, -0.01), (size * 0.92, size * 0.35), (size * 0.5, size * 0.72), (0.0, size * 0.82)], 7, smooth=True, frame=Matrix.Translation((x, face, high)) @ OUTWARD)


def _hinge(piece: Piece, side: int, high: float) -> None:
    """A strap that thins from the stones to a spearhead near the middle, with curls of iron off it above and below."""
    end = min(HALF, HALF if high < SPRING else math.sqrt(REACH**2 - (high + 0.13 - SPRING) ** 2) - REACH + HALF)
    half = [(end, 0.125), (0.86, 0.066), (0.80, 0.135), (0.47, 0.0)]
    outline = [(side * x, high + up) for x, up in half] + [(side * x, high - up) for x, up in half[-2::-1]]
    piece.prism("iron", outline, FACE - 0.055, FACE + 0.02)

    for x in np.arange(0.98, end - 0.1, 0.40):
        _nail(piece, side * float(x), high, FACE - 0.055, 0.046)

    for middle, size in ((1.38, 1.0), (2.12, 0.84)):
        for up in (-1, 1):
            if middle + 0.3 * size < end and high + up * 0.62 * size < crown(middle + 0.3) - 0.05:
                _curl(piece, side, middle, high, up, size)


def _curl(piece: Piece, side: int, middle: float, high: float, up: int, size: float) -> None:
    share = np.linspace(0.0, 1.0, 17)
    turn = -math.pi / 2.0 - math.radians(415.0) * share
    far = size * (0.255 * (1.0 - share) + 0.045 * share)
    path = np.stack([side * (middle + far * np.cos(turn)), np.full(len(share), FACE - 0.028), high + up * (0.30 * size + far * np.sin(turn))], 1)
    points, faces, _ = tube(path, np.stack([0.034 * size * (1.0 - 0.45 * share), np.full(len(share), 0.026)], 1), 6, (0.0, 1.0, 0.0))
    faces = faces if side * up > 0 else [face[::-1] for face in faces]
    piece.add("iron", points.tolist(), faces, 1.0, None, True)
    piece.lathe("iron", [(0.05 * size, -0.01), (0.045 * size, 0.03), (0.0, 0.05)], 8, smooth=True, frame=Matrix.Translation(path[-1]) @ OUTWARD)


# ---------- the swords ----------


def gate_vigil(piece: Piece) -> None:
    helm_ = helm()
    bare = [part for part in helm_ if part[0] != "cloth"]

    for index, (x, y) in enumerate(LEFT_WING + RIGHT_WING):
        aside = -1.0 if x < 0.0 else 1.0
        nod, lean, yaw = piece.random.uniform(-5.0, 3.0), piece.random.uniform(-4.5, 4.5), -aside * piece.random.uniform(8.0, 30.0)
        nod, lean = (-9.0, -19.0) if index == FALLEN else (nod, lean)
        stand = turned(nod, lean, yaw)
        foot = vec(x, y, 0.0)
        hand = foot + stand @ vec(0.0, 0.0, HAND)
        lay(piece, Arms.of(SWORD), stand @ POINT_DOWN, hand, SWORD_SIZE, _rusted)
        worn_by = helm_ if index in PLUMED else bare

        if index == FALLEN:
            lay(piece, bare, turned(-12.0, 97.0, 38.0) @ STANDING, foot + vec(0.10, -0.52, 0.150), HELM_SIZE, _rusted)
        else:
            tilt = turned(nod + piece.random.uniform(-3.0, 9.0), lean + piece.random.uniform(-7.0, 7.0), yaw + piece.random.uniform(-16.0, 16.0))
            lay(piece, worn_by, tilt @ STANDING, hand - stand @ vec(0.0, 0.0, GUARD), HELM_SIZE, _rusted)

        if index in RAGGED:
            _rag(piece, hand + stand @ vec(0.13 * (-1) ** index, 0.0, -0.145), yaw, 0.44 + 0.05 * (index % 4), index)

        piece.scatter("rock", 5, (0.20, 0.20), (0.05, 0.15), 0.02, (x, y, 0.0))
        piece.solid((x - 0.17, y - 0.17, -0.1), (x + 0.17, y + 0.17, 1.2))


def _rusted(points: np.ndarray, tint: float = WORN) -> np.ndarray:
    """What is left of the light of steel out in the rain, in blotches."""
    share = np.clip((noise(points, 0.075) - 0.44) * 2.6, 0.0, 0.85)[:, None]

    return tint * (1.0 - share + share * RUST)


def _rag(piece: Piece, knot: np.ndarray, yaw: float, long: float, seed: int) -> None:
    """A strip of cloak tied to the guard, torn at its end: not so deep that a fold of it turns its back (test_halls_kit)."""
    down, across = np.linspace(0.0, 1.0, 10)[:, None], np.linspace(-0.5, 0.5, 6)[None, :]
    torn = np.random.default_rng(seed).uniform(0.82, 1.08, 6)[None, :]
    x = across * (0.10 + 0.07 * np.sqrt(down)) + 0.035 * np.sin(down * 4.2 + seed) * down
    y = -0.045 - 0.030 * np.sin(down * 5.0 + across * 7.0 + seed * 1.7) * (0.3 + down)
    z = -long * down * (1.0 - down**3 + down**3 * torn)
    points, faces, _ = plate(np.stack([x, y, z * np.ones_like(x)], -1), None, 0.0)
    places = points[: len(points) // 2] @ turned(0.0, 0.0, yaw).T + knot
    piece.add("cloth", places.tolist(), faces, 0.9, None, True)
    piece.block("cloth", tuple(knot + (0.0, 0.0, 0.01)), (0.105, 0.105, 0.085), (0, 12, yaw), 0.03, shade=0.75)


PIECES = {"gate_doors": gate_doors, "gate_vigil": gate_vigil}
