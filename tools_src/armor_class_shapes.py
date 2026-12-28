"""Shared pieces of the living armour of the warrior (build_living_armor_warrior.py), on the plate shapes of the knight
(boss_knight_shapes.py): closed bands, limbs, hands, feet, rags and the void inside the shell.

Every suit is hollow. What closes the gaps between the plates is the void (M_ArmorVoid, black and unlit in the
game), never mail: from the shoulder to the elbow there is nothing at all.

Blender axes: the body looks to -Y, its left is +X. Metres, on the hero's male body ("drawn" heights, Rig.z).
"""

import math
import random

from mathutils import Vector, noise

import build_apparel as apparel
from boss_knight_limbs import Limb
from boss_knight_shapes import FRONT, UP, Rig, Surface, blade, hoop, leaf, only, sheet, tube

PLATE, RIM, CLOTH, LEATHER = "M_ArmorPlate", "M_ArmorRim", "M_ArmorCloth", "M_ArmorLeather"
VOID, EYES = "M_ArmorVoid", "M_ArmorEyes"
SIDES = {"l": 1.0, "r": -1.0}
CORE_Y = 0.028
SIDE = Vector((1.0, 0.0, 0.0))


def tower(rig: Rig, sizes: tuple, keel: float = 0.0, square: float = 1.0, middle: float = CORE_Y) -> Surface:
    """A trunk, head or skirt round the body's axis: sizes = (drawn height, half width, front, back)."""
    rings = [(rig.z(height), Vector((0.0, middle, rig.z(height))), front, back, half, half) for height, half, front, back in sizes]

    return Surface(rings, FRONT, SIDE, keel, square)


def band(rig: Rig, name: str, surface: Surface, rows: tuple, weights, cloth: str, turns: tuple = (-180.0, 180.0), columns: int = 24, thick: float = 0.006):
    """A sheet round the surface between two angles: rows = (spot, lift). -180 to 180 closes it at the back."""
    start, end = turns
    steps = [start + (end - start) * step / columns for step in range(columns + 1)]
    outer = [[surface.point(turn, spot) + surface.normal(turn, spot) * lift for turn in steps] for spot, lift in rows]
    inward = [[surface.normal(turn, spot) * -thick for turn in steps] for spot, _ in rows]

    return sheet(rig, name, outer, inward, weights, cloth)


def studs(rig: Rig, name: str, surface: Surface, spots: list, lift: float, size: float, weights, cloth: str = RIM) -> list:
    """Rivets: flat little pyramids sitting on the plate at (angle, spot)."""
    made = []

    for turn, spot in spots:
        normal = surface.normal(turn, spot)
        base = surface.point(turn, spot) + normal * lift
        across = normal.cross(UP).normalized()
        rise = across.cross(normal)
        ring = [base + across * math.cos(angle) * size + rise * math.sin(angle) * size for angle in (0.8, 2.36, 3.93, 5.5)]
        made.append(tube(rig, name, [ring, [point.lerp(base, 0.55) + normal * size * 0.8 for point in ring]], weights, cloth, True))

    return made


def void(rig: Rig, name: str, surface: Surface, spots: list, weights, lift: float = -0.012, sides: int = 12):
    return tube(rig, name, surface.rows(spots, sides, lift), weights, VOID)


def eyes(rig: Rig, skull: Surface, turn: float, height: float, wide: float, tall: float, lean: float = 0.0, deep: float = 0.004) -> list:
    """Two sparks in the dark, `lean` of them raised at the outer end."""
    head = only("Head")
    made = []

    for sign in SIDES.values():
        spot = skull.point(sign * turn, height) + skull.normal(sign * turn, height) * deep
        across = SIDE * sign
        path = [spot - across * wide - UP * lean, spot, spot + across * wide + UP * lean]
        made.append(blade(rig, "olho", path, [tall * 0.5, tall, tall * 0.35], FRONT, head, EYES, 0.7))

    return made


def arm_of(rig: Rig, side: str, sizes: tuple) -> Limb:
    return Limb(rig, ("upperarm", "lowerarm", "hand"), side, sizes, UP)


def leg_of(rig: Rig, side: str, sizes: tuple) -> Limb:
    return Limb(rig, ("thigh", "calf", "foot"), side, sizes, SIDE * SIDES[side])


def cuff(rig: Rig, name: str, limb: Limb, rows: tuple, cloth: str = PLATE, turns: tuple = (-180.0, 180.0), columns: int = 14):
    """A closed plate round a limb, held by the bone it sits on."""
    bone = limb.bones[1] if rows[0][0] >= 0.95 else limb.bones[0]

    return band(rig, name, limb.surface, rows, only(bone), cloth, turns, columns, 0.005)


def gloves(rig: Rig, sleeves):
    """The hero's own hands, a little thicker: grips and gestures stay right."""
    return apparel.shell(rig.armature, sleeves, "luvas", 0.004, lambda group, point, slot: apparel.is_hand(group), LEATHER)


def knuckles(rig: Rig, side: str, width: float, reach: float, cloth: str = PLATE) -> list:
    """The back of the hand in one plate, and a short one over each finger's root."""
    wrist, knuckle = rig.head(f"hand_{side}"), rig.head(f"middle_01_{side}")
    along = (knuckle - wrist).normalized()
    held = only(f"hand_{side}")
    made = [
        blade(rig, "dorso", [wrist + UP * 0.020 - along * 0.01, wrist.lerp(knuckle, 0.55) + UP * 0.030, knuckle + UP * 0.024 + along * reach], [width * 0.7, width, width * 0.55], UP, held, cloth, 0.28)
    ]

    for finger in ("index", "middle", "ring", "pinky"):
        one, two = rig.head(f"{finger}_01_{side}"), rig.head(f"{finger}_02_{side}")
        made.append(blade(rig, "falange", [one + UP * 0.010, one.lerp(two, 0.5) + UP * 0.016, two + UP * 0.010], [0.010, 0.012, 0.008], UP, only(f"{finger}_01_{side}"), cloth, 0.6))

    return made


def boot(rig: Rig, side: str, sizes: tuple, lames: int, cloth: str = PLATE, bend: float = -0.143) -> list:
    """A sabaton: sizes = (y from the ankle, half width, height), closed, with `lames` ridges over the toes."""
    ankle = rig.head(f"foot_{side}")
    base = Vector((ankle.x, ankle.y, 0.0))

    def hold(point: Vector, _row=None) -> dict:
        share = min(1.0, max(0.0, 0.5 - (point.y - ankle.y - bend) / 0.04))

        return {f"foot_{side}": 1.0 - share, f"ball_{side}": share}

    def section(back: float, wide: float, tall: float, lift: float = 0.0) -> list:
        edge = wide + lift

        return [
            base + Vector((across * edge, back, 0.004 + (tall + lift) * rise))
            for across, rise in ((-0.92, 0.0), (-1.0, 0.38), (-0.62, 0.80), (0.0, 1.0), (0.62, 0.80), (1.0, 0.38), (0.92, 0.0))
        ]

    def size_at(back: float) -> tuple:
        step = next((index for index in range(len(sizes) - 1) if sizes[index + 1][0] <= back), len(sizes) - 2)
        one, two = sizes[step], sizes[step + 1]
        share = (back - one[0]) / (two[0] - one[0])

        return one[1] + (two[1] - one[1]) * share, one[2] + (two[2] - one[2]) * share

    made = [tube(rig, "bota", [section(*row) for row in sizes], hold, cloth, True)]
    first, last = sizes[1][0], sizes[-1][0] * 0.82

    for index in range(lames):
        start = first + (last - first) * index / lames
        end = start + (last - first) / lames * 1.25
        rows = [section(start, *size_at(start), 0.003), section(end, *size_at(max(end, sizes[-1][0])), 0.008)]
        center = base + Vector((0.0, (start + end) / 2.0, 0.02))
        made.append(sheet(rig, "escarpe", rows, [[(center - point).normalized() * 0.005 for point in row] for row in rows], hold, cloth))

    return made


def rag(rig: Rig, name: str, top: list, fall: list, weights, cloth: str, seed: int, bite: float = 0.10, rows: int = 9, thick: float = 0.004):
    """A hanging cloth: top = its points across, fall = the step from top to hem of each one. The hem is torn into
    tongues and the folds deepen toward it."""
    rng = random.Random(seed)
    columns = len(top)
    hem = [1.0 - bite * (abs(math.sin(column * 1.7 + seed)) * 0.7 + rng.random() * 0.5) for column in range(columns)]
    across = (top[-1] - top[0]).normalized()
    out = across.cross(UP).normalized()
    outer = []

    for row in range(rows):
        share = row / (rows - 1)
        outer.append([
            point + step * share * hem[column] + out * (math.sin(column * 1.9 + seed) * 0.016 * share + noise.noise(point * 5.0 + UP * share * 2.0) * 0.012 * share)
            for column, (point, step) in enumerate(zip(top, fall))
        ])

    return sheet(rig, name, outer, [[out * -thick] * columns for _ in outer], weights, cloth)


def legs_follow(rig: Rig, reach: float = 0.8):
    """Weights of what hangs from the hips over the legs: the lower and the more to the side, the more it goes with
    the thigh, and under the knee with the shin."""
    knee = rig.head("calf_l").z

    def hold(point: Vector, _row=None) -> dict:
        side = "l" if point.x > 0.0 else "r"
        aside = min(1.0, abs(point.x) / 0.10)
        fall = min(1.0, max(0.0, (rig.z(0.98) - point.z) / 0.26)) * reach * (0.45 + 0.55 * aside)
        under = min(1.0, max(0.0, (knee + 0.05 - point.z) / 0.22)) * 0.6

        return {"pelvis": 1.0 - fall, f"thigh_{side}": fall * (1.0 - under), f"calf_{side}": fall * under}

    return hold


def ring_of(center: Vector, radius: float, thick: float, count: int, flat: Vector) -> list:
    """Points of a hoop's cross sections, standing in the plane that faces `flat`."""
    across = flat.cross(UP).normalized()
    rows = []

    for index in range(count + 1):
        angle = 2.0 * math.pi * index / count
        way = across * math.sin(angle) + UP * math.cos(angle)
        spot = center + way * radius
        rows.append([spot + way * thick, spot + flat * thick * 0.7, spot - way * thick, spot - flat * thick * 0.7])

    return rows


__all__ = [
    "CLOTH", "CORE_Y", "EYES", "FRONT", "LEATHER", "Limb", "PLATE", "RIM", "Rig", "SIDE", "SIDES", "Surface", "UP", "VOID", "Vector", "arm_of", "band", "blade", "boot", "cuff",
    "eyes", "gloves", "hoop", "knuckles", "leaf", "leg_of", "legs_follow", "only", "rag", "ring_of", "sheet", "studs", "tower", "tube", "void",
]
