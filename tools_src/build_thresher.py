"""The Thresher (Creature.Species.THRESHER), the straw man of Westfold: art/creatures/thresher/thresher_body.glb, skinned
to the hero's 65-bone skeleton so his clips fit it. Sackcloth stuffed with straw, a stitched grin, a hat gone to pieces and
a reaping hook bound to each wrist. Everything is drawn here, no third-party part; the hero's body is only read for the
bones and deleted. Sizes and colours are Claude's, the owner chose none.

    blender -b --factory-startup -P tools_src/build_thresher.py [-- no-preview]"""

import math
import random
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

import build_apparel as apparel  # noqa: E402

OUTPUT = apparel.PROJECT_DIR / "art" / "creatures" / "thresher" / "thresher_body.glb"
PREVIEW = Path("thresher_preview.png")
LOOKS = {  # linear colour (times the vertex colour), roughness, metal
    "M_ThresherCloth": ((1.0, 1.0, 1.0), 1.0, 0.0),
    "M_ThresherStraw": ((1.0, 1.0, 1.0), 1.0, 0.0),
    "M_ThresherIron": ((0.22, 0.2, 0.2), 0.5, 0.7),
    "M_ThresherDark": ((0.012, 0.008, 0.006), 1.0, 0.0),
    "M_ThresherEyes": ((1.0, 0.36, 0.05), 0.6, 0.0),
}
CLOTH, STRAW, IRON, DARK, EYES = LOOKS
# the game's own surfaces (bake_westfold_looks.py); they read UVs, since a projection would slide over a moving body
GAME_LOOKS = {CLOTH: "thresher_sack", STRAW: "thresher_straw", IRON: "thresher_iron"}
IMPORT_TEXT = """[remap]

importer="scene"
importer_version=1
type="PackedScene"

[params]

meshes/ensure_tangents=true
meshes/generate_lods=true
meshes/create_shadow_meshes=true
animation/import=false
_subresources={
"materials": {
%s
}
}
"""
linear = lambda tone: np.array([(int(tone[at:at + 2], 16) / 255.0) ** 2.2 for at in (0, 2, 4)])  # noqa: E731
SACK = linear("B08F5C")
SHIRT = linear("4E5A74")
TROUSERS = linear("6B5238")
PATCHES = [linear(tone) for tone in ("B9863F", "7E8F6A", "8C4A38")]
STRAWS = [linear(tone) for tone in ("E6C463", "CFA648", "F0D581", "B98C39")]
ROPE = linear("C9AE74")
dice = random.Random(77)


class Body:
    """Points, colours, weights and faces of every material, before they become one mesh."""

    def __init__(self, armature) -> None:
        self.armature = armature
        self.points, self.colors, self.weights, self.faces, self.slots = [], [], [], [], []

    def bone(self, name: str) -> np.ndarray:
        return np.array(apparel.bone_head(self.armature, name))

    def add(self, slot: str, points, faces, color, weights) -> None:
        """weights: {bone: share} for all of it, or one per point."""
        first = len(self.points)
        points = np.asarray(points, dtype=float)
        colors = np.broadcast_to(np.asarray(color, dtype=float), (len(points), 3))
        self.points += points.tolist()
        self.colors += [tone * dice.uniform(0.93, 1.07) for tone in colors]
        self.weights += [weights] * len(points) if isinstance(weights, dict) else list(weights)
        self.faces += [[first + index for index in face] for face in faces]
        self.slots += [list(LOOKS).index(slot)] * len(faces)

    def rings(self, slot: str, rows: list, color, weights: list, closed: bool = False) -> None:
        """A skin through rows of the same count of points, one weight a row; the seam is shared."""
        count = len(rows[0])
        faces = [[row * count + side, row * count + (side + 1) % count, (row + 1) * count + (side + 1) % count, (row + 1) * count + side] for row in range(len(rows) - 1) for side in range(count)]

        if closed:
            faces += [list(range(count))[::-1], [(len(rows) - 1) * count + side for side in range(count)]]

        colors = np.asarray(color, dtype=float)
        colors = np.repeat(colors, count, axis=0) if colors.ndim == 2 else colors
        self.add(slot, np.concatenate(rows), faces, colors, [share for share in weights for _ in range(count)])

    def strand(self, start, end, wide: float, weights: dict, color=None, sag: float = 0.0) -> None:
        """One straw: a thin blade, bent in the middle."""
        start, end = np.asarray(start, dtype=float), np.asarray(end, dtype=float)
        along = end - start
        side = np.cross(along, [dice.gauss(0, 1) for _ in range(3)])
        side = side / max(np.linalg.norm(side), 1e-6) * wide
        middle = (start + end) * 0.5 + np.array([0, 0, -sag]) + side * dice.uniform(-2, 2)
        tone = (dice.choice(STRAWS) if color is None else color) * dice.uniform(0.75, 1.15)
        self.add(STRAW, [start - side, start + side, middle + side * 0.8, middle - side * 0.8, end], [[0, 1, 2, 3], [3, 2, 4]], tone, weights)

    def burst(self, foot, way, count: int, length: float, spread: float, weights: dict, wide: float = 0.0045, root: float = 0.04) -> None:
        """Straw stuffed in a cuff, spilling along `way`."""
        way = np.asarray(way, dtype=float) / np.linalg.norm(way)

        for _ in range(count):
            off = np.array([dice.gauss(0, 1) for _ in range(3)])
            off -= way * (off @ way)
            start = foot + off / max(np.linalg.norm(off), 1e-6) * root * dice.uniform(0.2, 1.0)
            tip = start + (way + off * spread * dice.uniform(0.3, 1.0)) * length * dice.uniform(0.6, 1.15)
            self.strand(start, tip, wide, weights, sag=dice.uniform(-0.01, 0.03))


def hoop(center, wide: float, deep: float, sides: int, lumps: float = 0.0, axis=None) -> np.ndarray:
    """A ring round `center`; axis: what it goes round (up, if none)."""
    axis = np.array([0.0, 0.0, 1.0]) if axis is None else np.asarray(axis, dtype=float) / np.linalg.norm(axis)
    first = np.cross(axis, (0.0, 1.0, 0.0)) if abs(axis[1]) < 0.9 else np.cross(axis, (1.0, 0.0, 0.0))
    first /= np.linalg.norm(first)
    second = np.cross(axis, first)

    return np.array([np.asarray(center) + (first * math.cos(turn) * wide + second * math.sin(turn) * deep) * (1.0 + dice.uniform(-lumps, lumps)) for turn in np.linspace(0, math.tau, sides, endpoint=False)])


def between(low: str, high: str, share: float) -> dict:
    share = min(1.0, max(0.0, share))

    return {low: 1.0} if share <= 0.0 else {high: 1.0} if share >= 1.0 else {low: 1.0 - share, high: share}


def trunk(body: Body) -> None:
    """The shirt: pinched by a rope at the waist, its hem in rags over the hips."""
    hip, chest, neck = body.bone("pelvis"), body.bone("spine_03"), body.bone("neck_01")
    spine = [("pelvis", hip[2]), ("spine_01", body.bone("spine_01")[2]), ("spine_02", body.bone("spine_02")[2]), ("spine_03", chest[2]), ("spine_03", neck[2])]
    tall = neck[2] - hip[2]
    rows, weights = [], []

    for share, wide, deep in ((-0.42, 0.235, 0.175), (-0.24, 0.215, 0.16), (-0.02, 0.17, 0.125), (0.05, 0.15, 0.108), (0.13, 0.172, 0.13), (0.35, 0.2, 0.145), (0.6, 0.205, 0.14), (0.82, 0.18, 0.12), (0.95, 0.105, 0.085), (1.03, 0.062, 0.06)):
        height = hip[2] + tall * share
        ring = hoop((hip[0], hip[1] + (neck[1] - hip[1]) * max(share, 0.0), height), wide, deep, 20, 0.05)

        if share < -0.4:
            ring[:, 2] += np.array([(0.0 if side % 2 else 0.09) + dice.uniform(-0.03, 0.03) for side in range(20)])

        rows.append(ring)
        above = next((number for number in range(1, 5) if height < spine[number][1]), 4)
        low, high = spine[above - 1], spine[above]
        weights.append(between(low[0], high[0], (height - low[1]) / max(high[1] - low[1], 1e-4)) if low[0] != high[0] else {low[0]: 1.0})

    body.rings(CLOTH, rows, [SHIRT * tone for tone in (0.7, 0.85, 0.9, 0.8, 1.0, 1.05, 1.0, 1.0, 0.9, 0.8)], weights)
    rope(body, (hip[0], hip[1] + 0.004, hip[2] + tall * 0.05), 0.158, 0.116, {"spine_01": 1.0})
    body.burst((hip[0] + 0.05, hip[1] - 0.13, hip[2] + tall * 0.04), (0.2, -0.4, -1.0), 7, 0.2, 0.2, {"pelvis": 1.0}, 0.004, 0.012)

    for number, (x, share, size) in enumerate(((0.07, 0.42, 0.055), (-0.09, 0.62, 0.05), (-0.05, 0.2, 0.045))):
        patch(body, np.array([x, 0.0, hip[2] + tall * share]), size, PATCHES[number], "spine_02" if share < 0.5 else "spine_03")

    # split seams: straw comes out of the chest and the back
    for x, y, share in ((-0.13, -0.09, 0.3), (0.12, 0.1, 0.5), (0.02, -0.135, 0.72)):
        body.burst((x, y + hip[1], hip[2] + tall * share), (x * 3, y * 6, -0.3), 12, 0.11, 0.5, {"spine_02": 1.0}, 0.0035, 0.03)

    body.burst((neck[0], neck[1], neck[2] + 0.01), (0, 0, -0.35), 6, 0.05, 0.6, {"neck_01": 1.0})

    for turn in np.linspace(0, math.tau, 46, endpoint=False):  # the ruff
        way = np.array([math.cos(turn), math.sin(turn) * 0.9, dice.uniform(-0.5, 0.25)])
        start = neck + np.array([way[0] * 0.05, way[1] * 0.05, 0.035])
        body.strand(start, start + way * dice.uniform(0.1, 0.2), 0.006, {"neck_01": 0.5, "spine_03": 0.5}, sag=-0.01)


def patch(body: Body, spot: np.ndarray, size: float, color, bone: str) -> None:
    """A square of other cloth on the front, big stitches round it."""
    front = min(point[1] for point, weight in zip(body.points, body.weights) if abs(point[0] - spot[0]) < 0.06 and abs(point[2] - spot[2]) < 0.09 and bone in weight or abs(point[2] - spot[2]) < 0.05 and abs(point[0]) < 0.1)
    turn = dice.uniform(-0.3, 0.3)
    corners = [np.array([spot[0] + size * (a * math.cos(turn) - b * math.sin(turn)), front - 0.006 + abs(spot[0]) * 0.25, spot[2] + size * (a * math.sin(turn) + b * math.cos(turn))]) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    body.add(CLOTH, corners, [[0, 1, 2, 3]], color, {bone: 1.0})

    for first, second in zip(corners, corners[1:] + corners[:1]):
        for share in (0.2, 0.5, 0.8):
            middle = first + (second - first) * share
            inward = (np.mean(corners, axis=0) - middle) * 0.3
            body.strand(middle - inward + (0, -0.003, 0), middle + inward + (0, -0.003, 0), 0.0025, {bone: 1.0}, ROPE)


def rope(body: Body, center, wide: float, deep: float, weights: dict, thick: float = 0.011, axis=None) -> None:
    path = hoop(center, wide, deep, 18, 0.02, axis)
    rows = []

    for index, spot in enumerate(path):
        along = path[(index + 1) % 18] - path[index - 1]
        rows.append(hoop(spot, thick, thick, 5, 0.0, along))

    rows.append(rows[0])
    body.rings(CLOTH, rows, ROPE, [weights] * len(rows))


def tube(body: Body, spots: list, slot: str, color, sides: int = 12, lumps: float = 0.06) -> None:
    """A sleeve or a trouser leg. spots: (point, radius, weights), from the body outwards."""
    rows = []

    for index, (spot, radius, _weights) in enumerate(spots):
        along = spots[min(index + 1, len(spots) - 1)][0] - spots[max(index - 1, 0)][0]
        rows.append(hoop(spot, radius, radius, sides, lumps, along))

    body.rings(slot, rows, [np.asarray(color) * dice.uniform(0.85, 1.08) for _ in rows], [weights for _spot, _radius, weights in spots])


def arm(body: Body, side: str) -> None:
    shoulder, elbow, wrist = (body.bone(f"{name}_{side}") for name in ("upperarm", "lowerarm", "hand"))
    upper, lower, hand = f"upperarm_{side}", f"lowerarm_{side}", f"hand_{side}"
    way = (wrist - elbow) / np.linalg.norm(wrist - elbow)
    at = lambda a, b, share: a + (b - a) * share  # noqa: E731
    out = np.array([math.copysign(1.0, shoulder[0]), 0.0, 0.0])
    tube(body, [
        (shoulder - out * 0.14 + (0, 0, -0.015), 0.07, {"spine_03": 1.0}), (shoulder - out * 0.06 + (0, 0, 0.0), 0.09, {f"clavicle_{side}": 1.0}), (shoulder, 0.088, {f"clavicle_{side}": 0.4, upper: 0.6}), (at(shoulder, elbow, 0.3), 0.072, {upper: 1.0}),
        (at(shoulder, elbow, 0.75), 0.06, {upper: 1.0}), (elbow, 0.062, {upper: 0.5, lower: 0.5}), (at(elbow, wrist, 0.3), 0.056, {lower: 1.0}), (at(elbow, wrist, 0.68), 0.064, {lower: 1.0}), (at(elbow, wrist, 0.86), 0.05, {lower: 1.0}),
    ], CLOTH, SHIRT)
    cuff = at(elbow, wrist, 0.84)
    rope(body, at(elbow, wrist, 0.74), 0.062, 0.062, {lower: 1.0}, 0.009, way)
    body.burst(cuff, way, 46, 0.25, 0.34, {lower: 0.35, hand: 0.65}, 0.006, 0.042)
    hook(body, cuff + way * 0.02, way, out, {hand: 1.0})
    # the elbow's worn through
    body.burst(elbow + (0, 0.05, 0), (0, 1, -0.4), 10, 0.09, 0.6, {upper: 0.5, lower: 0.5}, 0.004, 0.03)


def hook(body: Body, grip: np.ndarray, way: np.ndarray, out: np.ndarray, weights: dict) -> None:
    """A reaping hook: a stub of handle bound in the straw, then a blade that sweeps out and curls forward."""
    forward = np.array([0.0, -0.35, -0.94])  # the way the palm looks: the blade shows whole from the front
    handle = [(grip - way * 0.06, 0.016), (grip + way * 0.12, 0.018)]
    rows = [hoop(spot, radius, radius, 6, 0.0, way) for spot, radius in handle]
    body.rings(CLOTH, rows, linear("5B4030"), [weights] * 2, True)
    base = grip + way * 0.12
    rows, count = [], 11

    for step in range(count):
        share = step / (count - 1.0)
        turn = -0.5 + share * 3.5
        spine = base + way * (0.22 * math.sin(turn) + 0.11) + forward * (0.22 * (1.0 - math.cos(turn)) - 0.026)
        inward = base + way * 0.12 + forward * 0.2 - spine
        inward /= np.linalg.norm(inward)
        wide = 0.066 * math.sin(math.pi * min(1.0, share * 0.8 + 0.2)) ** 0.7 + 0.004
        thick = np.cross(way, forward) * 0.005 * (1.0 - share * 0.6)
        rows.append(np.array([spine - thick, spine + inward * wide, spine + thick]))

    faces = [[row * 3 + a, row * 3 + b, (row + 1) * 3 + b, (row + 1) * 3 + a] for row in range(count - 1) for a, b in ((0, 1), (1, 2), (2, 0))]
    tones = np.tile([[0.7, 0.62, 0.58], [2.6, 2.6, 2.6], [0.7, 0.62, 0.58]], (count, 1))
    body.add(IRON, np.concatenate(rows), faces, np.asarray(tones) * LOOKS[IRON][0], weights)


def leg(body: Body, side: str) -> None:
    hip, knee, ankle = (body.bone(f"{name}_{side}") for name in ("thigh", "calf", "foot"))
    thigh, calf, foot = f"thigh_{side}", f"calf_{side}", f"foot_{side}"
    at = lambda a, b, share: a + (b - a) * share  # noqa: E731
    tube(body, [
        (hip + (0, 0, 0.05), 0.105, {"pelvis": 0.6, thigh: 0.4}), (at(hip, knee, 0.25), 0.1, {thigh: 1.0}), (at(hip, knee, 0.7), 0.082, {thigh: 1.0}), (knee, 0.078, {thigh: 0.5, calf: 0.5}),
        (at(knee, ankle, 0.35), 0.074, {calf: 1.0}), (at(knee, ankle, 0.7), 0.082, {calf: 1.0}), (at(knee, ankle, 0.82), 0.066, {calf: 1.0}),
    ], CLOTH, TROUSERS)
    rope(body, at(knee, ankle, 0.76), 0.076, 0.076, {calf: 1.0}, 0.009, ankle - knee)
    body.burst(at(knee, ankle, 0.8), (0, -0.12, -1.0), 44, 0.2, 0.32, {foot: 1.0}, 0.007, 0.05)
    front = min(point[1] for point in body.points[-300:])
    spot = np.array([knee[0], knee[1] - 0.083, knee[2] - 0.01])
    corners = [spot + np.array([a * 0.045, abs(a) * 0.02, b * 0.05]) for a, b in ((-1, -1), (1, -0.8), (0.9, 1), (-1, 0.9))]
    body.add(CLOTH, corners, [[0, 1, 2, 3]], PATCHES[0 if side == "l" else 2] * (1.0 if front < 1.0 else 0.9), {thigh: 0.4, calf: 0.6})


def head(body: Body) -> None:
    """A sack tied at the neck: flat black eyes, a stitched grin, what is left of a hat."""
    base = body.bone("Head")
    center = base + (0.0, -0.012, 0.105)
    held = {"Head": 1.0}
    rows = [hoop((center[0], center[1] + bend, base[2] + height), wide, deep, 18, 0.03) for height, wide, deep, bend in ((-0.055, 0.075, 0.075, 0.012), (-0.02, 0.058, 0.06, 0.01), (0.02, 0.1, 0.105, 0.0), (0.075, 0.126, 0.132, -0.004), (0.13, 0.13, 0.136, -0.004), (0.185, 0.112, 0.118, 0.0), (0.225, 0.07, 0.075, 0.004), (0.245, 0.02, 0.02, 0.004))]
    body.rings(CLOTH, rows, [SACK * tone for tone in (0.75, 0.7, 0.9, 1.0, 1.05, 1.0, 0.9, 0.85)], [held] * 8)
    rope(body, (center[0], center[1] + 0.01, base[2] - 0.02), 0.064, 0.066, held, 0.01)
    face = lambda x, z, lift=0.0: np.array([center[0] + x, center[1] - 0.004 - 0.136 * math.sqrt(max(0.0, 1.0 - (x / 0.13) ** 2)) * (1.0 - max(0.0, abs(z - 0.115) - 0.03) * 1.6) - 0.006 - lift, base[2] + z])  # noqa: E731

    for side in (-1.0, 1.0):
        turns = np.linspace(0, math.tau, 9, endpoint=False)
        ring = [face(side * 0.05 + 0.031 * math.cos(turn), 0.122 + 0.034 * math.sin(turn) + side * 0.004) for turn in turns]
        body.add(DARK, ring, [list(range(9))[::-1]], np.ones(3), held)
        spark = [face(side * 0.047 + 0.012 * math.cos(turn), 0.12 + 0.012 * math.sin(turn), 0.004) for turn in turns]
        body.add(EYES, spark, [list(range(9))[::-1]], np.ones(3), held)

    mouth = [(x, 0.066 + 0.55 * (abs(x) ** 1.5) * 1.6) for x in np.linspace(-0.082, 0.082, 13)]

    for (x0, z0), (x1, z1) in zip(mouth, mouth[1:]):
        body.add(DARK, [face(x0, z0 - 0.004, 0.001), face(x1, z1 - 0.004, 0.001), face(x1, z1 + 0.004, 0.001), face(x0, z0 + 0.004, 0.001)], [[0, 1, 2, 3]], np.ones(3), held)

    for number, (x, z) in enumerate(mouth[1:-1]):
        lean = 0.006 * (1 if number % 2 else -1)
        body.add(DARK, [face(x - 0.002 - lean, z - 0.017, 0.003), face(x + 0.002 - lean, z - 0.017, 0.003), face(x + 0.002 + lean, z + 0.017, 0.003), face(x - 0.002 + lean, z + 0.017, 0.003)], [[0, 1, 2, 3]], np.ones(3), held)

    hat(body, center + (0.0, 0.006, 0.075), held)
    body.burst(center + (0, 0.09, 0.04), (0, 0.5, -1.0), 34, 0.19, 0.4, held, 0.006, 0.09)


def hat(body: Body, foot: np.ndarray, held: dict) -> None:
    """Plaited straw: a wide brim bitten all round, a crown that has folded over."""
    sides = 26
    bite = [dice.uniform(0.82, 1.05) for _ in range(sides)]
    bite[4], bite[5], bite[17] = 0.62, 0.7, 0.66
    brim = lambda radius, height, edge: np.array([foot + np.array([math.cos(turn) * radius * (bite[side] if edge else 1.0), math.sin(turn) * radius * (bite[side] if edge else 1.0) * 0.96, height + (0.03 * math.sin(turn * 2.0 + 0.6) - 0.075 * math.sin(turn) - 0.02 * dice.random()) * (1.0 if edge else 0.3)]) for side, turn in enumerate(np.linspace(0, math.tau, sides, endpoint=False))])  # noqa: E731
    rows = [brim(0.33, -0.055, True), brim(0.24, -0.012, False), brim(0.145, 0.012, False)]
    lean = np.array([0.0, 0.0, 0.0])

    for radius, height, push in ((0.137, 0.05, 0.0), (0.112, 0.12, 0.01), (0.078, 0.19, 0.04), (0.05, 0.235, 0.1), (0.022, 0.24, 0.16), (0.004, 0.225, 0.19)):
        lean = np.array([push * 0.75, push * 0.5, 0.0])
        rows.append(np.array([foot + lean + np.array([math.cos(turn) * radius, math.sin(turn) * radius, height + dice.uniform(-0.004, 0.004)]) for turn in np.linspace(0, math.tau, sides, endpoint=False)]))

    tones = [STRAWS[1] * tone for tone in (0.7, 0.85, 0.7, 0.8, 0.9, 0.95, 1.0, 1.0, 1.0)]
    body.rings(STRAW, rows, tones, [held] * len(rows))
    band = [np.array([spot * 1.0 for spot in row]) for row in (rows[3], rows[3] * 0.5 + rows[4] * 0.5)]
    middle = foot + (0, 0, 0.07)
    body.rings(CLOTH, [middle + (row - middle) * np.array([1.035, 1.035, 1.0]) for row in band], linear("3A4433"), [held] * 2)

    feather = middle + np.array([-0.12, -0.05, 0.02])  # a crow's, in the band

    for share in np.linspace(0.0, 1.0, 9):
        spine = feather + np.array([-0.05, 0.03, 0.2]) * share
        body.strand(spine, spine + np.array([-0.035, 0.0, 0.06]), 0.009, held, linear("20222C"))
        body.strand(spine, spine + np.array([0.012, 0.02, 0.07]), 0.009, held, linear("262A38"))

    for side, turn in enumerate(np.linspace(0, math.tau, sides * 3, endpoint=False)):
        radius = 0.33 * bite[side // 3]
        spot = foot + np.array([math.cos(turn) * radius * 0.97, math.sin(turn) * radius * 0.93, -0.052 + 0.03 * math.sin(turn * 2.0 + 0.6) - 0.075 * math.sin(turn)])
        body.strand(spot, spot + np.array([math.cos(turn), math.sin(turn), dice.uniform(-0.9, 0.3)]) * dice.uniform(0.03, 0.1), 0.005, held)


def assemble(body: Body):
    mesh = bpy.data.meshes.new("Thresher")
    mesh.from_pydata(body.points, [], body.faces)
    shell = bpy.data.objects.new("Thresher", mesh)
    bpy.context.scene.collection.objects.link(shell)

    for name, (color, rough, metal) in LOOKS.items():
        look = bpy.data.materials.new(name)
        look.use_nodes = True
        look.use_backface_culling = False
        shader = look.node_tree.nodes["Principled BSDF"]
        shader.inputs["Base Color"].default_value = (*color, 1.0)
        shader.inputs["Roughness"].default_value = rough
        shader.inputs["Metallic"].default_value = metal
        mesh.materials.append(look)

    glow = bpy.data.materials[EYES].node_tree.nodes["Principled BSDF"]
    glow.inputs["Emission Color"].default_value = (*LOOKS[EYES][0], 1.0)
    glow.inputs["Emission Strength"].default_value = 2.0
    mesh.polygons.foreach_set("material_index", body.slots)
    mesh.polygons.foreach_set("use_smooth", [list(LOOKS)[slot] in (CLOTH, STRAW) for slot in body.slots])
    colors = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    colors.data.foreach_set("color", np.concatenate([np.clip(np.array(body.colors), 0, 3), np.ones((len(body.colors), 1))], axis=1).ravel())
    mesh.color_attributes.active_color = colors
    mesh.color_attributes.render_color_index = 0
    names = sorted({bone for weights in body.weights for bone in weights})
    groups = {bone: shell.vertex_groups.new(name=bone) for bone in names}

    for index, weights in enumerate(body.weights):
        for bone, share in weights.items():
            groups[bone].add([index], share, "REPLACE")

    shell.matrix_world = body.armature.matrix_world @ body.armature.matrix_world.inverted()
    shell.parent = body.armature
    shell.matrix_parent_inverse = body.armature.matrix_world.inverted()
    shell.modifiers.new("Armature", "ARMATURE").object = body.armature
    mesh.update()
    wrap(mesh)

    return shell


def wrap(mesh) -> None:
    """UVs in metres, each face laid flat along the axis it faces most: v runs up, as the straw does."""
    layer = mesh.uv_layers.new(name="UVMap")

    for face in mesh.polygons:
        away = max(range(3), key=lambda axis: abs(face.normal[axis]))
        across, up = ((1, 2), (0, 2), (0, 1))[away]

        for corner in face.loop_indices:
            spot = mesh.vertices[mesh.loops[corner].vertex_index].co
            layer.data[corner].uv = (spot[across], 1.0 - spot[up])


def write_import() -> None:
    target = OUTPUT.with_name(OUTPUT.name + ".import")
    paths = {name: f"res://art/materials/{look}.tres" for name, look in GAME_LOOKS.items()}
    entries = [f'"{name}": {{\n"use_external/enabled": true,\n"use_external/fallback_path": "{path}",\n"use_external/path": "{path}"\n}}' for name, path in paths.items()]

    if not target.exists() or not all(path in target.read_text(encoding="utf-8") for path in paths.values()):
        target.write_text(IMPORT_TEXT % ",\n".join(entries), encoding="utf-8", newline="\n")


def build():
    armature, meshes = apparel.load_body("Male")
    body = Body(armature)
    print(f"HANDS {body.bone('upperarm_l').round(2)} {body.bone('lowerarm_l').round(2)} {body.bone('hand_l').round(2)} HEAD {body.bone('Head').round(2)} FOOT {body.bone('foot_l').round(2)}")
    trunk(body)

    for side in ("l", "r"):
        arm(body, side)
        leg(body, side)

    head(body)

    for obj in meshes.values():
        bpy.data.objects.remove(obj, do_unlink=True)

    shell = assemble(body)
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    shell.select_set(True)
    armature.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_format="GLB", use_selection=True, export_skins=True, export_animations=False, export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    write_import()
    print(f"BUILT thresher: {sum(len(face) - 2 for face in body.faces)} triangles")

    return shell


def preview(shell) -> None:
    """Three quick views in one picture (Cycles, CPU)."""
    scene = bpy.context.scene
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    scene.collection.objects.link(camera)
    scene.camera = camera
    scene.render.engine = "CYCLES"
    scene.cycles.device, scene.cycles.samples = "CPU", 24
    scene.render.resolution_x, scene.render.resolution_y = 620, 720
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.35, 0.45, 0.6, 1.0)
    scene.world = world
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = (0.9, 0.2, 0.5)
    scene.collection.objects.link(sun)

    for look in shell.data.materials:
        nodes, links = look.node_tree.nodes, look.node_tree.links
        tint, mix = nodes.new("ShaderNodeVertexColor"), nodes.new("ShaderNodeMix")
        mix.data_type, mix.blend_type, mix.inputs["Factor"].default_value = "RGBA", "MULTIPLY", 1.0
        mix.inputs[6].default_value = nodes["Principled BSDF"].inputs["Base Color"].default_value
        tint.layer_name = "Color"
        links.new(tint.outputs["Color"], mix.inputs[7])
        links.new(mix.outputs[2], nodes["Principled BSDF"].inputs["Base Color"])

    tiles = []

    for spot, aim, lens in (((0.6, -4.6, 1.2), (0, 0, 1.0), 50.0), ((3.0, -3.0, 1.5), (0, 0, 1.0), 50.0), ((0.35, -1.5, 1.75), (0, 0, 1.68), 55.0)):
        camera.location = spot
        camera.rotation_euler = (Vector(aim) - Vector(spot)).to_track_quat("-Z", "Y").to_euler()
        camera.data.lens = lens
        scene.render.filepath = str(Path("thresher_tile.png").resolve())
        bpy.ops.render.render(write_still=True)
        image = bpy.data.images.load(scene.render.filepath)
        pixels = np.empty(image.size[0] * image.size[1] * 4, dtype=np.float32)
        image.pixels.foreach_get(pixels)
        tiles.append(pixels.reshape(image.size[1], image.size[0], 4))
        bpy.data.images.remove(image)

    strip = np.concatenate(tiles, axis=1)
    sheet = bpy.data.images.new("sheet", strip.shape[1], strip.shape[0], alpha=True)
    sheet.pixels.foreach_set(strip.ravel())
    sheet.filepath_raw = str(PREVIEW.resolve())
    sheet.file_format = "PNG"
    sheet.save()


if __name__ == "__main__":
    made = build()

    if "no-preview" not in sys.argv:
        preview(made)
