"""What the sworn left in the living armours' keep: art/dungeons/sworn_kit.glb.

  sworn_colossus    the first captain on one knee, 6 m of stone, the face struck off his helm
  sworn_tomb        the chest of a knight's tomb: a row of pointed arches with a shield in each
  sworn_effigy      its lid, the knight asleep on it with his sword
  sworn_tomb_empty  one opened from inside: the lid went over the foot and broke, nobody within
  sworn_rack        a rack of the arms they still keep
  sworn_shields     five shields on a ledge: four were split the day they broke the oath, the last is whole
  sworn_night       the dark behind the boards of the way out, which let the sky through their joints

The owner (31/12): "algumas coisas ainda tem o 3D ruim de dentro da dungeon". What these replace (oath_kit, weapon_rack)
was made of boxes, with bricks drawn on the body of the statue. Same rules as build_dungeon_kit.py: one node per piece,
slots by name, -Y is Godot +Z, origin on the ground. References: the tombs of medieval knights and the kneeling statues
of Dark Souls and Elden Ring. The shapes are the Claude's; the bodies and the weapons are the game's own.

Usage: python tools_src/build_dungeon_kit_sworn.py   (bpy 5.2 wheel)
"""

import math
import sys
from functools import partial
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

from clip_poses import carried  # noqa: E402
from dungeon_bones import tube, turned, unit, vec  # noqa: E402
from dungeon_masonry import SINK, Piece, export_kit  # noqa: E402
from dungeon_remains import noise, plate  # noqa: E402
from stone_figures import CLOTH, LYING, STANDING, Armour, Carved, above, at_rest, broken, hang, joined, kneeling, lowest, moved, scar, severed, stone_sword, worn  # noqa: E402

TOMB = (0.62, 1.25, 0.95)  # half width, half length, height: the ones of oath_tomb_box, which the halls were laid for
COLOSSUS = 4.15
STONE = "statue"
RIM = "M_ArmorRim"
POINT_DOWN = np.diag([-1.0, 1.0, -1.0]) @ STANDING  # a weapon whose blade ran along +Y, hanging from its hand
SLAB = 0.76  # the stone of a lid, under a knight of a paler one
DROP = 4.0  # degrees the blade of a knight who lies goes down from his hands to his shins
ARMOUR = None


def armour() -> Armour:
    global ARMOUR
    ARMOUR = ARMOUR or Armour()

    return ARMOUR


# ---------- a mason's mouldings ----------


def moulded(half: tuple, profile: list, steps: tuple = (1, 1)) -> tuple:
    """A block with the same moulding all round: profile of (how far out, height) from its foot to its top, which closes
    it. steps: how many parts each side is cut in, for the shade to fall on it."""
    wide, long = half
    ring = []

    for start, end, count in (((-1, -1), (1, -1), steps[0]), ((1, -1), (1, 1), steps[1]), ((1, 1), (-1, 1), steps[0]), ((-1, 1), (-1, -1), steps[1])):
        ring += [(start[0] + (end[0] - start[0]) * i / count, start[1] + (end[1] - start[1]) * i / count) for i in range(count)]

    points, faces, size = [], [], len(ring)

    for out, high in profile:
        points += [(x * (wide + out), y * (long + out), high) for x, y in ring]

    for row in range(len(profile) - 1):
        faces += [[row * size + i, row * size + (i + 1) % size, (row + 1) * size + (i + 1) % size, (row + 1) * size + i] for i in range(size)]

    points, faces = np.array(points, float), faces
    top, sides = _table(points[-size:], steps, len(points))

    return np.concatenate([points, top]), faces + sides, np.zeros(len(points) + len(top))


def _table(ring: np.ndarray, steps: tuple, first: int) -> tuple:
    """The flat top inside a ring, cut in as many parts as its sides."""
    low, high = ring.min(0), ring.max(0)
    x, y = np.meshgrid(np.linspace(low[0], high[0], steps[0] + 1), np.linspace(low[1], high[1], steps[1] + 1))
    points = np.stack([x, y, np.full(x.shape, ring[0][2])], -1).reshape(-1, 3)
    wide = steps[0] + 1

    return points, [[first + r * wide + c, first + r * wide + c + 1, first + (r + 1) * wide + c + 1, first + (r + 1) * wide + c] for r in range(steps[1]) for c in range(steps[0])]


def rounded(half: tuple, low: float, high: float, edge: float, steps: tuple = (1, 1)) -> tuple:
    """A slab with its edges worn round."""
    turns = np.linspace(0.0, math.pi / 2.0, 4)
    foot = [(edge * (math.sin(a) - 1.0), low + edge * (1.0 - math.cos(a))) for a in turns]
    head = [(edge * (math.cos(a) - 1.0), high - edge * (1.0 - math.sin(a))) for a in turns]

    return moulded(half, foot + head, steps)


def arch_way(half: float, top: float, foot: float, count: int = 7) -> np.ndarray:
    """A pointed arch on its two shafts, from foot to foot, in the plane of x and z."""
    rise = half * 1.36
    radius = (half * half + rise * rise) / (2.0 * half)
    spread = np.linspace(0.0, math.acos((radius - half) / radius), count)
    right = [(half, foot), (half, (foot + top - rise) / 2.0)] + [(half - radius + radius * math.cos(a), top - rise + radius * math.sin(a)) for a in spread]

    return np.array([(x, 0.0, z) for x, z in right] + [(-x, 0.0, z) for x, z in right[-2::-1]])


def inside_arch(x: np.ndarray, z: np.ndarray, half: float, top: float) -> np.ndarray:
    """What of a wall is under such an arch."""
    rise = half * 1.36
    radius = (half * half + rise * rise) / (2.0 * half)
    high = np.maximum(z - (top - rise), 0.0)

    return (np.abs(x) < half) & (high < rise) & (np.hypot(np.abs(x) - half + radius, high) < radius)


def heater(size: float, out: float = 0.09) -> tuple:
    """A knight's shield carved on a wall, seen from -Y: a flat top, two sides that meet in a point, a keel; its edge goes
    down into the wall."""
    rows = np.array([0.0, 0.0, 0.12, 0.28, 0.44, 0.58, 0.72, 0.84, 0.94, 1.0, 1.0])
    half = 0.43 * np.array([1.0, 1.0, 1.0, 0.985, 0.93, 0.84, 0.69, 0.50, 0.25, 0.05, 0.05])
    across = np.array([-1.0, -1.0, -0.72, -0.36, -0.07, 0.0, 0.07, 0.36, 0.72, 1.0, 1.0])
    spots = np.empty((len(rows), len(across), 3))

    for r, (row, wide) in enumerate(zip(rows, half)):
        for c, x in enumerate(across):
            edge = r in (0, len(rows) - 1) or c in (0, len(across) - 1)
            belly = out * (1.0 - 0.45 * (x * wide / 0.43) ** 2) + (0.035 if abs(x) < 0.01 else 0.0)
            spots[r, c] = (x * wide * (1.05 if edge else 1.0), 0.02 if edge else -belly, 0.5 - row + (0.02 if r == 0 else -0.02 if r == len(rows) - 1 else 0.0))

    return plate(spots * size, None, 0.0)


# ---------- the first captain ----------


def colossus(piece: Piece) -> None:
    pose, grip = kneeling(armour().sources)
    figure = Carved(5)
    parts = armour().shapes(pose, STANDING)
    parts[CLOTH] = _cloak_down(parts[CLOTH])
    where, way = STANDING @ pose.place("Head"), unit(STANDING @ carried(pose.turn("Head"), vec(0.06, 0.16, 1.0)))

    for shape in parts.values():
        figure.put(STONE, _faceless(worn(shape), where, way), tint=1.0)

    figure.put(STONE, moved(scar(0.118, 0.150, 4, 15, 0.020), _facing(way), where + way * 0.098 + vec(0, 0, 0.098)), tint=0.94, sharp=True)
    figure.put(STONE, worn(above(moved(stone_sword(), POINT_DOWN, STANDING @ grip, 0.86), -0.03), 0.002), tint=1.0)
    _raise(figure, COLOSSUS, (0.0, 0.55, 1.15))
    _base(figure)
    figure.give(piece)
    piece.scatter("rock", 7, (1.3, 0.5), (0.12, 0.34), 0.1, (1.7, -3.35, 0.0))
    piece.solid((-2.5, -2.7, SINK), (2.5, 2.7, 1.15))
    piece.solid((-1.25, -1.95, 1.1), (1.25, 2.3, 4.2))
    piece.solid((-0.9, -1.5, 4.2), (0.9, 0.9, 6.3))


def _facing(way: np.ndarray) -> np.ndarray:
    """Turn of what is seen from -Y so that it is seen from `way`, upright."""
    back = -unit(way)
    side = unit(np.cross(back, (0.0, 0.0, 1.0)))

    return np.stack([side, back, np.cross(side, back)], 1)


def _faceless(shape: tuple, where: np.ndarray, way: np.ndarray) -> tuple:
    """The front of the helm struck off: with hammers, and not by time."""
    near = np.linalg.norm(shape[0] - where - (0, 0, 0.10), axis=1) < 0.27
    gone = severed(shape, way, float((where + way * 0.100) @ way), 0.010, 0.05)
    faces = np.asarray(shape[1])
    kept = ~near[faces].all(1)

    return np.where(near[:, None], gone[0], shape[0]), np.concatenate([faces[kept], [side for side in gone[1] if near[side].all()]]).astype(int), shape[2]


def _cloak_down(shape: tuple) -> tuple:
    """The cloak of a statue comes down to its base and lies there; the one they fight in ends at the knee. No plume."""
    points, faces, hollow = shape[0].copy(), np.asarray(shape[1]), shape[2]
    masks = armour().cloth()
    cloak = masks["cloak"]
    top, hem = points[cloak, 2].max(), np.quantile(points[cloak, 2], 0.04)
    down = np.clip((top - points[:, 2]) / (top - hem), 0.0, 1.15) * cloak
    fold = np.sin(points[:, 0] * 44.0) * 0.5 + np.sin(points[:, 0] * 71.0 + 1.0) * 0.3
    points[:, 2] -= down**1.35 * (hem - 0.012)
    points[:, 1] += down**2 * (0.10 + 0.05 * fold)
    points[:, 0] *= 1.0 + 0.16 * down**2
    points[:, 2] = np.maximum(points[:, 2], np.where(cloak, 0.004 + 0.012 * (1.0 + fold), points[:, 2]))

    return points, faces[~masks["plume"][faces].any(1)], hollow


def _raise(figure: Carved, size: float, place: tuple) -> None:
    """All that is there so far, grown and set on its base."""
    figure.parts = [(slot, points * size + place, *more) for slot, points, *more in figure.parts]


def _base(figure: Carved) -> None:
    profile = [(0.22, SINK), (0.22, 0.20), (0.20, 0.26), (0.10, 0.30), (0.06, 0.34), (0.02, 0.37), (0.0, 0.40), (0.0, 0.86), (0.03, 0.89), (0.10, 0.93), (0.13, 0.98), (0.15, 1.00), (0.15, 1.11), (0.12, 1.15)]
    figure.put(STONE, moulded((2.30, 2.45), profile, (18, 18)), tint=0.92, sharp=True)


# ---------- the tombs ----------


def tomb(piece: Piece) -> None:
    figure = Carved(9)
    _chest(figure)
    figure.give(piece)
    _chest_solid(piece)


def _chest_solid(piece: Piece) -> None:
    half, long, tall = TOMB
    piece.solid((-half - 0.1, -long - 0.1, 0.0), (half + 0.1, long + 0.1, tall))


def _chest(figure: Carved) -> None:
    """Four walls of arches, a moulded foot and the dark within."""
    half, long, _tall = TOMB
    foot = [(0.15, SINK), (0.15, 0.07), (0.145, 0.10), (0.10, 0.115), (0.085, 0.13), (0.075, 0.155), (0.045, 0.175), (0.0, 0.185), (-0.05, 0.19)]
    head = [(-0.05, 0.755), (0.0, 0.76), (0.022, 0.775), (0.030, 0.795), (0.030, 0.845), (0.022, 0.87)]
    figure.put(STONE, _ring((half, long), foot, 26), sharp=True, tint=0.94)
    figure.put(STONE, _ring((half, long), head, 26), sharp=True, tint=1.0)
    figure.put(STONE, _ring((half, long), [(0.022, 0.87), (-0.13, 0.872), (-0.13, 0.20)], 4), sharp=True, tint=0.8)
    figure.put(STONE, moulded((half - 0.12, long - 0.12), [(0.0, 0.20), (0.0, 0.215)]), sharp=True, tint=0.30)

    for side, count, wide, out in ((0, 5, long * 2, half), (90, 2, half * 2, long), (180, 5, long * 2, half), (270, 2, half * 2, long)):
        turn = turned(0.0, 0.0, 90.0 + side)
        figure.put(STONE, moved(_arcade(wide - 0.02, count, side), turn, turn @ vec(0.0, -(out - 0.012), 0.0)), tint=1.0)


def _ring(half: tuple, profile: list, steps: int) -> tuple:
    points, faces, _ = moulded(half, profile, (steps // 2, steps))
    last = (len(profile)) * (steps // 2 + steps) * 2

    return points[:last], [side for side in faces if max(side) < last], np.zeros(last)


def _arcade(wide: float, count: int, side: int) -> tuple:
    """A wall of pointed arches with a shield in each, seen from -Y, from 0.19 to 0.755 high."""
    bay, top = wide / count, 0.728
    half = bay * 0.395
    x, z = np.meshgrid(np.linspace(-wide / 2, wide / 2, count * 14 + 1), np.linspace(0.185, 0.76, 15))
    within = inside_arch((x + wide / 2) % bay - bay / 2, z, half, top)
    shapes = [plate(np.stack([x, np.where(within, 0.034, 0.0), z], -1)[::-1], None, 0.0)]

    for index in range(count):
        middle = -wide / 2 + bay * (index + 0.5)
        arch = arch_way(half, top, 0.215)
        shapes.append(moved(tube(arch, [0.0205] * len(arch), 8, (0, 1, 0)), np.eye(3), (middle, -0.002, 0.0)))
        for foot in (-1, 1):
            for low, high, deep in ((0.187, 0.222, 0.030), (top - half * 1.36 - 0.016, top - half * 1.36 + 0.012, 0.027)):
                shapes.append(moved(rounded((deep, deep), low, high, 0.008), np.eye(3), (middle + foot * half, -0.004, 0.0)))
        lean = turned(0.0, (3.0, -2.5, 0.0, 4.0, -3.5)[(index + side // 90) % 5], 0.0)
        shapes.append(moved(heater(0.30), lean, (middle, 0.030, 0.405)))

    return joined(shapes)


def effigy(piece: Piece) -> None:
    figure = Carved(13)
    figure.put(STONE, _slab(), tint=SLAB, sharp=True)

    for shape, tint, sharp in _asleep():
        figure.put(STONE, above(shape, 0.064), tint=tint, sharp=sharp)

    figure.give(piece)


def _slab() -> tuple:
    half, long, _tall = TOMB
    profile = [(-0.04, -0.08), (0.03, -0.078), (0.045, -0.06), (0.05, -0.035), (0.062, -0.022), (0.08, -0.01), (0.085, 0.01), (0.085, 0.045), (0.078, 0.06), (0.06, 0.07)]

    return moulded((half, long), profile, (18, 34))


def _asleep() -> list:
    """The knight on the lid, his head to +Y on two pillows: [(shape, tint, sharp)]; the first ones are the shells of his
    armour, and the next is his sword, which lies on him from his hands to his shins."""
    pose, grip = at_rest(armour().sources)
    parts = armour().shapes(pose, LYING)
    parts[CLOTH], parts[RIM] = _lies(parts[CLOTH]), _medal(parts[RIM])
    place = vec(0.0, -0.90, 0.222)
    sword = moved(stone_sword(1.9), turned(DROP) @ np.diag([1.0, -1.0, -1.0]), grip, 0.90)
    found = [(moved(worn(shape), LYING, place), 1.0, False) for shape in parts.values()]
    found.append((moved(worn(sword, 0.002), LYING, place), 1.0, False))
    found.append((moved(_cushion(), turned(4.0, 0.0, -2.0), place + (0.0, 1.74, -0.160), 1.16), 0.9, False))
    found.append((moved(_cushion(), turned(15.0, 0.0, 5.0), place + (0.0, 1.75, -0.078)), 1.0, False))
    found.append((moved(rounded((0.20, 0.045), -0.16, 0.07, 0.018), np.eye(3), place + (0.0, -0.062, 0.0)), 0.95, False))

    return found


def _fallen(points: np.ndarray) -> np.ndarray:
    """What hangs before a man who stands, when he lies: down on his thighs."""
    low = np.clip((1.02 - points[:, 1]) / 0.5, 0.0, 1.0)

    return np.stack([points[:, 0], points[:, 1], 0.155 + (points[:, 2] - 0.155) * (1.0 - 0.75 * low)], 1)


def _medal(shape: tuple) -> tuple:
    """The gold on the tabard goes down with it."""
    points = shape[0].copy()
    on = (np.abs(points[:, 0]) < 0.13) & (points[:, 1] > 0.62) & (points[:, 1] < 0.80) & (points[:, 2] > 0.15)
    points[on] = _fallen(points[on])

    return points, *shape[1:]


def _lies(shape: tuple) -> tuple:
    """Cloth on a man who lies: the tabard down on his knees, the cloak spread under him on the stone. No plume."""
    points, faces, hollow = shape[0].copy(), np.asarray(shape[1]), shape[2]
    masks = armour().cloth()
    tabard, cloak = masks["tabard"], masks["cloak"]
    low = np.clip((1.02 - points[:, 1]) / 0.5, 0.0, 1.0)
    points[tabard] = _fallen(points[tabard])
    folds = 0.008 * (1.0 + np.sin(points[:, 0] * 52.0) * 0.6 + np.sin(points[:, 0] * 83.0 + points[:, 1] * 9.0) * 0.4)
    points[cloak, 2] = (-0.150 + folds)[cloak]
    points[cloak, 0] *= (1.25 + 0.35 * low)[cloak]
    corners = points[faces]
    # pressed flat, its two sides would be in one place: only the one that looks up stays
    under = cloak[faces].all(1) & (np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])[:, 2] <= 0.0)

    return points, faces[~masks["plume"][faces].any(1) & ~under], hollow


def _cushion() -> tuple:
    """A stone pillow with its four corners pulled out."""
    x, y = np.meshgrid(np.linspace(-1.0, 1.0, 15), np.linspace(-1.0, 1.0, 11))
    pinch = 1.0 - 0.10 * (1.0 - np.abs(x) ** 3) * np.abs(y) ** 3 - 0.10 * (1.0 - np.abs(y) ** 3) * np.abs(x) ** 3
    swell = np.clip((1.0 - np.abs(x) ** 3.2) * (1.0 - np.abs(y) ** 3.2), 0.0, 1.0) ** 0.42
    dent = 0.030 * np.exp(-((x / 0.42) ** 2 + (y / 0.60) ** 2))
    above_, under = (np.stack([x * 0.33 * pinch, y * 0.21 * pinch, high], -1) for high in (swell * 0.095 - dent, swell * -0.055))

    return joined([plate(above_[::-1], None, 0.0), plate(under, None, 0.0)])


def tomb_empty(piece: Piece) -> None:
    """The lid slid over the foot and broke across the knight's hips: his trunk still leans on the chest, his legs are on
    the ground beyond."""
    figure = Carved(17)
    _chest(figure)
    _half_lid(figure, vec(0.0, -1.0, 0.0), turned(40.0, 0.0, 1.5), vec(0.02, -2.33, 0.065))
    _half_lid(figure, vec(0.0, 1.0, 0.0), turned(-1.5, 2.0, -9.0), vec(-0.07, -2.56, 0.10))
    figure.give(piece)
    piece.scatter("rock", 9, (0.6, 0.35), (0.05, 0.15), 0.05, (0.0, -2.42, 0.0))
    _chest_solid(piece)
    half, long, _tall = TOMB
    piece.solid((-half - 0.05, -long - 0.95, 0.0), (half + 0.05, -long, 0.80))
    piece.solid((-half - 0.05, -long - 2.40, 0.0), (half + 0.05, -long - 0.95, 0.38))


def _half_lid(figure: Carved, away: np.ndarray, turn: np.ndarray, place: np.ndarray) -> None:
    """The lid without what lies to `away` of its break, turned about the middle of the break and put there."""
    at = -0.05
    far = at * away[1]
    pivot = vec(0.0, at, 0.0)

    def lay(shape: tuple, tint: float, sharp: bool) -> None:
        figure.put(STONE, moved((shape[0] - pivot, *shape[1:]), turn, place), tint=tint, sharp=sharp)

    lay(broken(_slab(), away, far, 0.045, 0.16), SLAB, True)
    shells = len(armour().parts)

    for index, (shape, tint, sharp) in enumerate(_asleep()):
        if index == shells and away[1] > 0:
            continue  # the sword broke with the trunk, and its point is not on the legs any more
        shape = above((severed if index < shells else broken)(shape, away, far, 0.020, 0.07), 0.064)
        if len(shape[1]):
            lay(shape, tint, sharp)

    lay(moved(scar(0.215, 0.135, 6 if away[1] < 0 else 9, 18, 0.022, 0.06), _facing(away), vec(0.0, at - away[1] * 0.004, 0.205)), 0.9, True)


# ---------- arms ----------

OATH = "escudo_do_juramento"
LEDGE = 0.42  # how high the shields on the wall stand
SHIELDS, APART, SHIELD_SIZE = 5, 1.18, 1.95  # big and few, to be told for shields from the door of the hall
WORN = 0.72  # how much of the light of a new weapon these still give


def rack(piece: Piece) -> None:
    """Two feet, two posts and two rails of oak, and the arms on it: nobody took them when the keep fell."""
    for side in (-1, 1):
        x = side * 0.90
        piece.block("wood", (x, -0.02, 0.055), (0.13, 0.66, 0.11), chamfer=0.022)
        piece.block("wood", (x, 0.10, 0.70), (0.11, 0.10, 1.32), chamfer=0.016)
        piece.block("wood", (x, 0.10, 1.375), (0.15, 0.14, 0.05), chamfer=0.018)
        piece.beam("wood", (x, -0.27, 0.10), (x, 0.07, 0.62), 0.07, 0.07, 0.9, 0.012)
        for high in (0.17, 1.13):
            piece.block("iron", (x, 0.10, high), (0.125, 0.115, 0.045), chamfer=0.006)

    piece.block("wood", (0.0, 0.045, 1.20), (1.94, 0.075, 0.11), chamfer=0.014)
    piece.block("wood", (0.0, -0.13, 0.145), (1.80, 0.20, 0.045), chamfer=0.012)
    piece.block("wood", (0.0, -0.235, 0.185), (1.80, 0.032, 0.075), chamfer=0.008)

    # (weapon, where its hand is, which way it leans, point up, size)
    for name, x, high, lean, up, size in (
        ("lanca", -0.70, 0.975, 2.0, True, 1.0), ("espada_longa", -0.44, 1.140, -1.5, False, 1.0), ("lanca", -0.20, 0.975, -2.5, True, 1.0),
        ("espada_longa", 0.06, 1.135, 1.0, False, 1.0), ("maca", 0.30, 0.79, 1.5, True, 1.05), ("machado", 0.50, 0.79, -2.0, True, 1.05), ("espada_curta", 0.72, 0.905, 2.0, False, 1.0),
    ):
        tip = turned(-5.0 if up else -4.0, lean) @ (STANDING if up else POINT_DOWN)
        hang(piece, name, tip, (x, -0.030 - (1.20 - high) * 0.085, high), size, WORN)
        for side in (-1, 1):
            piece.lathe("iron", [(0.010, 0.0), (0.010, 0.085), (0.014, 0.09), (0.014, 0.10), (0.0, 0.104)], 8, smooth=True, frame=_peg((x + side * 0.055 + math.radians(lean) * (1.20 - high), 0.01, 1.215)))

    hang(piece, OATH, turned(-16.0, -6.0, 9.0) @ STANDING, (-0.60, -0.345, 0.335), 1.18, WORN)
    hang(piece, "broquel", turned(-14.0, 20.0, -12.0) @ STANDING, (0.66, -0.330, 0.285), 1.25, WORN)
    piece.solid((-1.0, -0.35, 0.0), (1.0, 0.2, 1.4))


def _peg(at: tuple):
    from mathutils import Matrix

    return Matrix.Translation(at) @ Matrix.Rotation(math.radians(96.0), 4, "X")


def shields(piece: Piece) -> None:
    """Five of them on a ledge of stone. Hangs on +Y."""
    random = np.random.default_rng(14)
    stone = Carved(21)
    profile = [(-0.15, -0.24), (-0.09, -0.225), (-0.07, -0.165), (-0.03, -0.112), (0.0, -0.098), (0.0, 0.0)]

    stone.put(STONE, moved(moulded((2.98, 0.17), profile, (42, 2)), np.eye(3), (0.0, 0.03, LEDGE)), tint=1.0, sharp=True)
    stone.give(piece)

    for index in range(SHIELDS):
        place = vec((index - (SHIELDS - 1) / 2) * APART, 0.02, LEDGE)
        if index == SHIELDS - 1:
            _stand(piece, turned(-5.0) @ STANDING, place, 1.0)
        else:
            _split(piece, place, index, random)


def _stand(piece: Piece, turn: np.ndarray, place: np.ndarray, tint: float, cut=None) -> None:
    """A shield, or what is left of it, with its lowest point on the ledge."""
    hang(piece, OATH, turn, place - (0.0, 0.0, lowest(OATH, turn, SHIELD_SIZE, cut)), SHIELD_SIZE, tint, cut)


def _split(piece: Piece, place: np.ndarray, index: int, random) -> None:
    """One blow from the top to the point: two halves that no longer meet, or only one of them."""
    way = unit((1.0, random.uniform(-0.22, 0.22), 0.0))
    far = random.uniform(-0.035, 0.035)

    for side in (-1, 1):
        if (index, side) == (1, -1):
            continue  # somebody took it with him
        slid = (index, side) == (3, 1)
        lean = side * (random.uniform(3.0, 7.0) + 7.0 * slid)
        turn = turned(-5.0 + random.uniform(-2.0, 2.0), lean, random.uniform(-5.0, 5.0)) @ STANDING
        cut = partial(broken, way=way * -side, far=far * -side, rough=0.016, grain=0.045, least=4e-5)
        _stand(piece, turn, place + (side * (0.04 + 0.06 * slid), random.uniform(-0.015, 0.015), 0.0), WORN * random.uniform(0.9, 1.05), cut)


def night(piece: Piece) -> None:
    piece.span("dark", (-2.25, -0.20, -0.1), (2.25, -0.14, 6.15), 0.0, 1.0)


PIECES = {"sworn_colossus": colossus, "sworn_tomb": tomb, "sworn_effigy": effigy, "sworn_tomb_empty": tomb_empty, "sworn_rack": rack, "sworn_shields": shields, "sworn_night": night}

DAMP = ("sworn_colossus", "sworn_tomb", "sworn_tomb_empty")  # those that stand on the ground


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for piece_name, build in PIECES.items():
        shaped = Piece(piece_name)
        build(shaped)
        shaped.finish(slots, 0.9 if piece_name in DAMP else 0.0)

    export_kit("sworn_kit.glb")
