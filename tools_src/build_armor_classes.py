"""The four living armours of the knight's keep, one body for each class (ArmorTactics, LivingArmorModel):

  warrior   the wall: a barrel of riveted iron, a bucket helm with a cross for a face, a tall guard on the shield
            shoulder. The widest and the squarest.
  assassin  the ribs of a suit with the dark showing between them, a hood over a mask, fins on the forearms and a
            long rag behind. The thinnest.
  archer    a scaled coat and a kettle hat, a hanging plate on the bow shoulder, the bolts at the hip and the pavise
            on the back, which is what shows of it from behind.
  mage      a mitre split in two with a ring behind it, a wide collar, sleeves like bells and a robe of long plates
            down to the floor, with a cold flame where the heart was.

All are hollow (armor_class_shapes.py) and wear the same worn iron, so they read as one garrison; the cloth changes:
moss, plum, rust and slate. The colours and the shapes are the Claude's. They stand on the hero's 65-bone skeleton,
so every clip of the bandit and of the hero fits.

Usage (the bpy 5.2 wheel):
  python tools_src/build_armor_classes.py [warrior assassin archer mage] [--preview=<folder>] [--no-export]
"""

import math
import random
import sys
from pathlib import Path

import bpy
import numpy
from mathutils import Vector, noise

sys.path.insert(0, str(Path(__file__).resolve().parent))

import build_apparel as apparel  # noqa: E402
from armor_class_shapes import (  # noqa: E402
    CLOTH, EYES, FRONT, LEATHER, PLATE, RIM, SIDE, SIDES, UP, VOID, Rig, arm_of, band, blade, boot, cuff, eyes, gloves, hoop, knuckles, leaf, leg_of, legs_follow, only, rag, ring_of, sheet, studs, tower, tube, void,
)
from boss_knight_shapes import SCALE, SHIELD, SMOOTH, lame, thorn  # noqa: E402

OUTPUT = apparel.PROJECT_DIR / "art" / "creatures" / "living_armor"
UV_METERS = 0.6
EYE_GLOW = 2.0
DENT_DEPTH = 0.022
# iron tone (times the vertex colour), rust (how much of it), the cloth
LOOKS = {
    "warrior": {"iron": (0.20, 0.20, 0.21), "rim": (0.15, 0.065, 0.026), "rust": 1.0, "cloth": (0.030, 0.040, 0.022)},
    "assassin": {"iron": (0.085, 0.085, 0.10), "rim": (0.19, 0.19, 0.21), "rust": 0.45, "cloth": (0.040, 0.016, 0.038)},
    "archer": {"iron": (0.17, 0.155, 0.13), "rim": (0.17, 0.10, 0.035), "rust": 0.8, "cloth": (0.085, 0.030, 0.014)},
    "mage": {"iron": (0.27, 0.28, 0.31), "rim": (0.21, 0.145, 0.05), "rust": 0.35, "cloth": (0.020, 0.032, 0.060)},
}
# a limb: t (0 root, 1 bend, 2 end) and radii: front, back, outside, inside
ARM = ((-0.10, 0.060, 0.060, 0.056, 0.056), (0.60, 0.050, 0.050, 0.046, 0.046), (1.00, 0.046, 0.046, 0.043, 0.043), (1.35, 0.050, 0.050, 0.045, 0.045), (2.05, 0.034, 0.034, 0.031, 0.031))
LEG = ((0.04, 0.098, 0.104, 0.084, 0.076), (0.50, 0.086, 0.088, 0.074, 0.066), (0.95, 0.060, 0.060, 0.050, 0.047), (1.25, 0.052, 0.080, 0.054, 0.050), (1.70, 0.044, 0.054, 0.040, 0.038), (2.00, 0.040, 0.044, 0.035, 0.035))


def sized(limb: tuple, by: float) -> tuple:
    return tuple((spot, *(radius * by for radius in radii)) for spot, *radii in limb)


def greaves(rig: Rig, sizes: tuple, wing: float, toes: tuple, lames: int, with_thigh: bool = True) -> list:
    """Thigh, knee, shin and foot of both legs. The back of the thigh stays open: the void shows there."""
    made = []

    for side, sign in SIDES.items():
        leg = leg_of(rig, side, sizes)
        made += [
            void(rig, "vazio_perna", leg.surface, [0.10, 0.5, 0.94], only(f"thigh_{side}"), -0.020, 8),
            cuff(rig, "greva", leg, ((1.06, 0.006), (1.22, 0.004), (1.55, 0.004), (1.90, 0.006), (1.97, 0.014))),
            cuff(rig, "greva_aro", leg, ((1.90, 0.013), (1.97, 0.020)), RIM),
            leaf(rig, "joelho", leg.surface, 0.0, 0.80, 1.24, 0.062, leg.hold, PLATE, lift=(0.014, 0.022), keel=0.026, shape=SHIELD, columns=5),
            leaf(rig, "joelho_asa", leg.surface, 84.0, 0.88, 1.12, wing, leg.hold, RIM, lift=(0.012, 0.030), keel=0.010, shape=SMOOTH, columns=3),
            leaf(rig, "canela_quilha", leg.surface, 0.0, 1.20, 1.92, 0.018, only(f"calf_{side}"), RIM, lift=(0.010, 0.010), keel=0.010, shape=SCALE, columns=3),
            *boot(rig, side, toes, lames),
        ]

        if with_thigh:
            made += [
                band(rig, "coxote", leg.surface, ((0.16, 0.006), (0.45, 0.004), (0.84, 0.008)), only(f"thigh_{side}"), PLATE, (-105.0, 120.0), 12),
                band(rig, "coxote_aro", leg.surface, ((0.14, 0.013), (0.20, 0.012)), only(f"thigh_{side}"), RIM, (-105.0, 120.0), 12),
            ]

    return made


def pauldron(rig: Rig, side: str, tiers: tuple, sides: int = 12) -> list:
    """Stacked cups: tiers = (how much it goes with the arm, radius, depth, slip along the arm). Drawn with the arm
    in the skeleton's pose, opened to the side."""
    sign = SIDES[side]
    joint, elbow = rig.head(f"upperarm_{side}"), rig.head(f"lowerarm_{side}")
    along = (elbow - joint).normalized()
    made = []

    for index, (swing, radius, depth, slip) in enumerate(tiers):
        top = (UP + SIDE * sign * (0.35 + 0.35 * swing)).normalized()
        middle = joint + along * slip + top * (0.012 - 0.004 * index)
        flat = top.cross(FRONT).normalized()
        deep = flat.cross(top).normalized()
        rows = []

        for share in (0.06, 0.4, 0.72, 1.0):
            angle = share * math.radians(94.0)
            rows.append([
                middle + top * math.cos(angle) * depth + (flat * math.cos(turn) + deep * math.sin(turn) * 1.12) * math.sin(angle) * radius
                for turn in (2.0 * math.pi * step / sides for step in range(sides + 1))
            ])

        hold = {f"clavicle_{side}": 1.0 - swing, f"upperarm_{side}": swing}
        made.append(sheet(rig, "ombreira", rows, [[(middle - point).normalized() * 0.006 for point in row] for row in rows], lambda _point, hold=hold: hold, PLATE))
        lip = [[point + (point - middle).normalized() * lift for point in row] for row, lift in ((rows[-2], 0.0), (rows[-1], 0.006))]
        lip = [[one.lerp(two, 0.68) + (one - middle).normalized() * 0.004 for one, two in zip(*lip)], lip[1]]
        made.append(sheet(rig, "ombreira_aro", lip, [[(middle - point).normalized() * 0.004 for point in row] for row in lip], lambda _point, hold=hold: hold, RIM))

    return made


def sleeve(rig: Rig, arm, cloth: str):
    """The padded sleeve under the plates, shoulder to elbow: without it the forearm floated."""
    return band(rig, "manga_forro", arm.surface, ((0.02, 0.000), (0.32, 0.006), (0.62, 0.000), (0.90, 0.004), (1.16, -0.004)), arm.hold, cloth, columns=10, thick=0.004)


# ---------- warrior ----------

WARRIOR_TRUNK = ((0.98, 0.150, 0.112, 0.122), (1.08, 0.146, 0.122, 0.116), (1.18, 0.164, 0.158, 0.128), (1.30, 0.186, 0.182, 0.142), (1.40, 0.190, 0.166, 0.146), (1.47, 0.168, 0.130, 0.132), (1.52, 0.120, 0.096, 0.108))
WARRIOR_HELM = ((1.530, 0.112, 0.128, 0.110), (1.60, 0.114, 0.132, 0.114), (1.70, 0.118, 0.134, 0.120), (1.80, 0.122, 0.132, 0.126), (1.835, 0.118, 0.126, 0.122), (1.852, 0.060, 0.064, 0.062), (1.858, 0.004, 0.004, 0.004))
WARRIOR_FOOT = ((0.070, 0.040, 0.070), (0.040, 0.046, 0.118), (-0.050, 0.052, 0.122), (-0.110, 0.060, 0.090), (-0.165, 0.066, 0.070), (-0.205, 0.062, 0.052), (-0.222, 0.050, 0.022))


def warrior(rig: Rig, sleeves) -> list:
    trunk, helm = tower(rig, WARRIOR_TRUNK, 0.022), tower(rig, WARRIOR_HELM, 0.020, 0.94, 0.004)
    head, spine = only("Head"), rig.spine
    drawn = rig.z
    made = [
        void(rig, "vazio_tronco", trunk, [drawn(height) for height in (0.99, 1.12, 1.28, 1.42, 1.50)], spine),
        band(rig, "couraca", trunk, tuple((drawn(height), lift) for height, lift in ((1.075, 0.004), (1.18, 0.004), (1.30, 0.006), (1.40, 0.006), (1.47, 0.006), (1.495, 0.012))), spine, PLATE, columns=26),
        # the second plate of the breast, over the first, and its riveted hem
        lame(rig, "peito", trunk, drawn(1.44), [(-96.0, drawn(1.30), 0.012), (-48.0, drawn(1.215), 0.016), (0.0, drawn(1.135), 0.024), (48.0, drawn(1.215), 0.016), (96.0, drawn(1.30), 0.012)], spine, PLATE, 0.0, 0.008, 0.014),
        band(rig, "couraca_aro", trunk, ((drawn(1.478), 0.014), (drawn(1.505), 0.020)), spine, RIM, columns=26),
        band(rig, "couraca_cinta", trunk, ((drawn(1.07), 0.010), (drawn(1.105), 0.012)), spine, RIM, columns=26),
        *studs(rig, "rebite", trunk, [(turn, drawn(1.405)) for turn in (-70.0, -46.0, -22.0, 22.0, 46.0, 70.0)] + [(turn, drawn(1.088)) for turn in range(-150, 151, 50)], 0.018, 0.009, spine),
        band(rig, "gorjal", tower(rig, ((1.47, 0.142, 0.118, 0.126), (1.53, 0.112, 0.104, 0.112), (1.585, 0.128, 0.122, 0.122))), ((drawn(1.475), 0.0), (drawn(1.53), 0.0), (drawn(1.585), 0.0)), only("spine_03", "neck_01"), PLATE),
        # the helm: walls, the face plate with its cross, the crown band
        void(rig, "vazio_elmo", helm, [drawn(height) for height in (1.54, 1.62, 1.70, 1.78, 1.83)], head),
        band(rig, "elmo_baixo", helm, ((drawn(1.535), 0.002), (drawn(1.60), 0.0), (drawn(1.682), 0.0)), head, PLATE, (9.0, 351.0)),
        band(rig, "elmo_alto", helm, ((drawn(1.704), 0.0), (drawn(1.80), 0.0), (drawn(1.835), 0.0), (drawn(1.852), 0.0), (drawn(1.858), 0.0)), head, PLATE),
        band(rig, "elmo_nuca", helm, ((drawn(1.676), 0.001), (drawn(1.71), 0.001)), head, PLATE, (74.0, 286.0), 16),
        band(rig, "elmo_coroa", helm, ((drawn(1.785), 0.006), (drawn(1.838), 0.010)), head, RIM),
        *[blade(rig, "elmo_cruz", [helm.point(turn, spot) + helm.normal(turn, spot) * 0.007 for turn, spot in ((sign * 13.0, drawn(high)) for high in (1.665, 1.60, 1.545))], [0.007, 0.009, 0.005], FRONT, head, RIM, 0.6) for sign in SIDES.values()],
        *[blade(rig, "elmo_fenda", [helm.point(turn, drawn(spot)) + helm.normal(turn, drawn(spot)) * 0.006 for turn in (sign * 10.0, sign * 40.0, sign * 72.0)], [0.006, 0.008, 0.005], FRONT, head, RIM, 0.6) for sign in SIDES.values() for spot in (1.676, 1.712)],
        *studs(rig, "rebite", helm, [(turn, drawn(1.812)) for turn in range(-150, 180, 30)], 0.010, 0.007, head),
        *eyes(rig, helm, 19.0, drawn(1.692), 0.013, 0.0060, 0.0, -0.006),
    ]

    # four hoops for a skirt, each out from under the one above
    skirt = tower(rig, ((0.74, 0.212, 0.182, 0.186), (0.90, 0.186, 0.150, 0.160), (1.00, 0.160, 0.124, 0.134), (1.10, 0.150, 0.120, 0.122)))
    made += [
        band(rig, "fraldao", skirt, ((drawn(high), 0.004), (drawn(high - 0.075), 0.016 + 0.004 * index)), legs_follow(rig, 0.18 * index), PLATE, columns=24)
        for index, high in enumerate((1.075, 1.015, 0.955, 0.895))
    ]
    made += [
        leaf(rig, "escarcela", skirt, sign * turn, drawn(0.90), drawn(low), width, legs_follow(rig, 0.85), PLATE, lift=(0.012, 0.030), keel=0.018, shape=SMOOTH, thick=0.008)
        for sign in SIDES.values() for turn, low, width in ((38.0, 0.640, 0.088), (98.0, 0.660, 0.080))
    ]
    front = skirt.point(0.0, drawn(1.05)) + FRONT * 0.052
    made.append(rag(rig, "tabardo", [front + SIDE * across for across in (-0.090, -0.054, -0.018, 0.018, 0.054, 0.090)], [Vector((0.0, -0.075, -0.62))] * 6, legs_follow(rig, 0.55), CLOTH, 3, 0.22))
    back = skirt.point(180.0, drawn(1.05)) - FRONT * 0.050
    made.append(rag(rig, "tabardo_tras", [back + SIDE * across for across in (0.080, 0.040, 0.0, -0.040, -0.080)], [Vector((0.0, 0.085, -0.50))] * 5, legs_follow(rig, 0.55), CLOTH, 5, 0.3))

    for side, sign in SIDES.items():
        arm = arm_of(rig, side, sized(ARM, 1.22))
        is_shield = side == "l"
        made += [
            sleeve(rig, arm, LEATHER),
            *pauldron(rig, side, ((0.30, 0.190, 0.132, -0.004), (0.55, 0.158, 0.096, 0.058), (0.85, 0.130, 0.070, 0.116)) if is_shield else ((0.30, 0.172, 0.120, 0.0), (0.65, 0.140, 0.086, 0.064))),
            cuff(rig, "cotoveleira", arm, ((0.955, 0.020), (1.02, 0.030), (1.12, 0.012))),
            leaf(rig, "cotovelo_disco", arm.surface, 150.0, 0.88, 1.16, 0.050, arm.hold, RIM, lift=(0.026, 0.026), keel=0.020, shape=SMOOTH, columns=5),
            cuff(rig, "bracal", arm, ((1.10, 0.006), (1.35, 0.006), (1.72, 0.008), (1.98, 0.026))),
            cuff(rig, "bracal_aro", arm, ((1.90, 0.026), (1.99, 0.034)), RIM),
            *knuckles(rig, side, 0.050, 0.010),
        ]

        if is_shield:
            # the tall guard that stands on the shield shoulder, by the helm
            joint = rig.head("upperarm_l")
            spots = [joint + Vector((x, y, 0.0)) for x, y in ((-0.040, -0.105), (-0.010, -0.080), (0.004, -0.030), (0.006, 0.030), (-0.006, 0.085))]
            rows = [[spot + Vector((lean, 0.0, 0.085 + rise * (1.0 - 0.18 * abs(index - 2)))) for index, spot in enumerate(spots)] for lean, rise in ((0.0, 0.0), (-0.006, 0.085), (0.010, 0.150))]
            made.append(sheet(rig, "guarda_ombro", rows, [[SIDE * -0.008] * 5 for _ in rows], lambda _point: {"clavicle_l": 0.7, "upperarm_l": 0.3}, PLATE))
            made.append(sheet(rig, "guarda_aro", [[point + SIDE * 0.004 for point in rows[2]], [point + Vector((0.006, 0.0, 0.014)) for point in rows[2]]], [[SIDE * -0.014] * 5] * 2, lambda _point: {"clavicle_l": 0.7, "upperarm_l": 0.3}, RIM))

    return made + greaves(rig, sized(LEG, 1.16), 0.060, WARRIOR_FOOT, 4) + [gloves(rig, sleeves)]


# ---------- assassin ----------

ASSASSIN_TRUNK = ((0.90, 0.132, 0.094, 0.106), (1.00, 0.124, 0.088, 0.102), (1.10, 0.098, 0.076, 0.080), (1.18, 0.094, 0.076, 0.078), (1.30, 0.126, 0.108, 0.102), (1.40, 0.148, 0.118, 0.116), (1.47, 0.132, 0.096, 0.106), (1.53, 0.074, 0.066, 0.074))
ASSASSIN_HEAD = ((1.555, 0.040, 0.076, 0.046), (1.61, 0.058, 0.096, 0.070), (1.67, 0.070, 0.100, 0.092), (1.73, 0.074, 0.094, 0.098), (1.78, 0.062, 0.074, 0.084), (1.815, 0.030, 0.036, 0.044), (1.825, 0.003, 0.003, 0.004))
ASSASSIN_FOOT = ((0.056, 0.024, 0.056), (0.034, 0.034, 0.104), (-0.030, 0.036, 0.120), (-0.080, 0.038, 0.090), (-0.130, 0.040, 0.066), (-0.180, 0.034, 0.048), (-0.230, 0.018, 0.034), (-0.275, 0.003, 0.012))


def assassin(rig: Rig, sleeves) -> list:
    trunk, skull = tower(rig, ASSASSIN_TRUNK, 0.010), tower(rig, ASSASSIN_HEAD, 0.016, 1.0, 0.004)
    head, spine, drawn = only("Head"), rig.spine, rig.z
    made = [
        void(rig, "vazio_tronco", trunk, [drawn(height) for height in (0.92, 1.05, 1.15, 1.28, 1.40, 1.49)], spine, -0.020),
        void(rig, "vazio_elmo", skull, [drawn(height) for height in (1.57, 1.64, 1.72, 1.79)], head),
        # breast bone and spine
        leaf(rig, "esterno", trunk, 0.0, drawn(1.45), drawn(1.12), 0.026, spine, PLATE, lift=(0.010, 0.014), keel=0.018, shape=SHIELD, columns=5),
        *(leaf(rig, "vertebra", trunk, 180.0, drawn(high), drawn(high - 0.075), 0.026, spine, RIM, lift=(0.010, 0.026), keel=0.014, shape=SHIELD, columns=3) for high in (1.47, 1.41, 1.35, 1.29, 1.23, 1.17, 1.11)),
        band(rig, "cinto", trunk, ((drawn(1.085), 0.008), (drawn(1.035), 0.012)), spine, LEATHER, columns=18),
        band(rig, "cinto_baixo", trunk, ((drawn(1.01), 0.010), (drawn(0.975), 0.016)), only("pelvis"), LEATHER, columns=18),
        # the mask: one smooth plate down to a point
        leaf(rig, "mascara", skull, 0.0, drawn(1.700), drawn(1.548), 0.058, head, PLATE, lift=(0.004, 0.016), keel=0.020, shape=((0.0, 0.70), (0.18, 0.98), (0.5, 0.86), (0.8, 0.46), (1.0, 0.05)), columns=7),
        leaf(rig, "testa", skull, 0.0, drawn(1.728), drawn(1.80), 0.056, head, PLATE, lift=(0.002, 0.002), keel=0.012, shape=SMOOTH, columns=7),
        *eyes(rig, skull, 22.0, drawn(1.712), 0.015, 0.0042, 0.006, 0.001),
    ]

    # ribs: strips that leave the dark between them, falling from the spine to the breast bone
    for step, (high, drop, reach) in enumerate(((1.435, 0.030, 0.006), (1.375, 0.045, 0.012), (1.315, 0.055, 0.012), (1.255, 0.060, 0.008), (1.200, 0.055, 0.004))):
        for sign in SIDES.values():
            turns = [172.0 - (172.0 - 14.0 - step * 6.0) * share / 8.0 for share in range(9)]
            rows = [
                [trunk.point(sign * turn, drawn(high - drop * share) + edge) + trunk.normal(sign * turn, drawn(high - drop * share)) * (0.006 + reach + swell)
                 for turn, share in zip(turns, (step_ / 8.0 for step_ in range(9)))]
                for edge, swell in ((0.013, 0.0), (0.0, 0.005), (-0.013, 0.0))
            ]
            inward = [[(Vector((0.0, 0.028, point.z)) - point).normalized() * 0.005 for point in row] for row in rows]
            made.append(sheet(rig, "costela", rows, inward, spine, PLATE))

    made += hood(rig, skull)
    made += scarf(rig)

    # knives across the belt, and two narrow strips front and back
    made += [
        blade(rig, "faca", [trunk.point(turn, drawn(high)) + trunk.normal(turn, drawn(high)) * 0.036 for high in (1.105, 1.045, 1.035, 0.86)], [0.010, 0.008, 0.022, 0.001], trunk.normal(turn, drawn(1.0)), only("pelvis"), RIM, 0.3)
        for turn in (-62.0, -46.0, -30.0)
    ]

    for name, turn, seed, length, wide in (("tira", 0.0, 2, 0.52, 0.040), ("tira_tras", 180.0, 7, 0.56, 0.055)):
        top = trunk.point(turn, drawn(1.0)) + trunk.normal(turn, drawn(1.0)) * 0.020
        way = 1.0 if turn == 0.0 else -1.0
        made.append(rag(rig, name, [top + SIDE * across * wide * way for across in (-1.0, -0.4, 0.4, 1.0)], [Vector((0.0, -0.02 * way, -length))] * 4, legs_follow(rig, 0.6), CLOTH, seed, 0.2))

    for side, sign in SIDES.items():
        arm = arm_of(rig, side, sized(ARM, 0.86))
        joint = rig.head(f"upperarm_{side}")
        hold = {f"clavicle_{side}": 0.55, f"upperarm_{side}": 0.45}
        made += [
            sleeve(rig, arm, CLOTH),
            *pauldron(rig, side, ((0.45, 0.098, 0.062, 0.004),), 10),
            blade(rig, "ombro_lamina", [joint + Vector((sign * x, y, z)) for x, y, z in ((-0.010, -0.050, 0.052), (0.035, -0.010, 0.080), (0.085, 0.060, 0.098), (0.105, 0.150, 0.090))], [0.030, 0.044, 0.030, 0.0], UP, lambda _point, hold=hold: hold, PLATE, 0.22),
            cuff(rig, "bracal", arm, ((1.08, 0.004), (1.35, 0.005), (1.70, 0.004), (1.98, 0.006))),
            cuff(rig, "bracal_tira", arm, ((1.30, 0.010), (1.38, 0.010)), LEATHER),
            cuff(rig, "bracal_tira", arm, ((1.66, 0.009), (1.74, 0.009)), LEATHER),
            *knuckles(rig, side, 0.030, 0.012),
        ]
        along = (arm.joints[2] - arm.joints[1]).normalized()

        # three fins on the outside of the forearm, laid back toward the elbow
        for spot, length in ((1.18, 0.130), (1.42, 0.105), (1.66, 0.080)):
            root = arm.surface.point(120.0, spot)
            made.append(blade(rig, "barbatana", [root, root + (UP * 0.55 - FRONT * 0.5 - along * 0.6) * length * 0.55, root + (UP * 0.45 - FRONT * 0.45 - along * 1.25) * length], [0.024, 0.017, 0.0], along.cross(UP), only(f"lowerarm_{side}"), RIM, 0.22))

    return made + greaves(rig, sized(LEG, 0.86), 0.034, ASSASSIN_FOOT, 3, False) + thigh_straps(rig, 0.86) + [gloves(rig, sleeves)]


def thigh_straps(rig: Rig, size: float) -> list:
    made = []

    for side in SIDES:
        leg = leg_of(rig, side, sized(LEG, size))
        held = only(f"thigh_{side}")
        made += [
            leaf(rig, "coxa", leg.surface, 24.0, 0.14, 0.86, 0.060, held, PLATE, lift=(0.008, 0.010), keel=0.014, shape=SHIELD),
            leaf(rig, "coxa_fora", leg.surface, 112.0, 0.10, 0.74, 0.052, held, PLATE, lift=(0.006, 0.012), keel=0.012, shape=SHIELD),
            cuff(rig, "coxa_tira", leg, ((0.36, 0.010), (0.42, 0.010)), LEATHER),
            cuff(rig, "coxa_tira", leg, ((0.62, 0.010), (0.67, 0.010)), LEATHER),
        ]

    return made


def hood(rig: Rig, skull) -> list:
    """A cowl that hangs open round the mask and ends in a peak over the brow, with its mantle on the shoulders."""
    drawn, head = rig.z, only("Head")
    rows = []

    for lift, height, back in ((0.0, 1.0, 0.0), (0.011, 0.985, 0.03), (0.016, 0.95, 0.07)):
        row = []

        for step in range(15):
            turn = math.radians(-128.0 + 256.0 * step / 14.0)
            peak = max(0.0, math.cos(turn)) ** 6
            wide, tall = 0.098 + lift, 0.150 + lift
            spot = Vector((math.sin(turn) * wide, -0.088 - 0.045 * peak + back, drawn(1.690) + math.cos(turn) * tall * height * (0.92 if math.cos(turn) > 0.0 else 1.15)))
            row.append(spot)

        rows.append(row)

    # and back over the skull to the nape
    for back, wide, tall, low in ((0.075, 0.108, 0.150, 1.688), (0.118, 0.092, 0.122, 1.664), (0.135, 0.040, 0.060, 1.640), (0.138, 0.004, 0.006, 1.625)):
        rows.append([Vector((math.sin(turn) * wide, back, drawn(low) + math.cos(turn) * tall)) for turn in (math.radians(-128.0 + 256.0 * step / 14.0) for step in range(15))])

    middle = Vector((0.0, 0.02, drawn(1.68)))
    cowl = sheet(rig, "capuz", rows, [[(middle - point).normalized() * 0.006 for point in row] for row in rows], head, CLOTH)
    cape = tower(rig, ((1.36, 0.215, 0.150, 0.165), (1.45, 0.190, 0.128, 0.146), (1.52, 0.122, 0.100, 0.116), (1.60, 0.094, 0.104, 0.112)))
    hem = [(-180.0 + 30.0 * step, drawn(1.385 - 0.035 * (step % 2) - 0.02 * math.cos(step)), 0.010) for step in range(13)]
    chest = {"spine_03": 0.8, "neck_01": 0.2}

    return [cowl, lame(rig, "mantelete", cape, drawn(1.585), hem, lambda _point: chest, CLOTH, 0.25, 0.005, 0.004, 3)]


def scarf(rig: Rig) -> list:
    """A roll round the neck and two long tails that fly behind the left shoulder."""
    drawn, neck = rig.z, only("spine_03", "neck_01")
    roll = tower(rig, ((1.50, 0.112, 0.112, 0.112), (1.535, 0.122, 0.128, 0.122), (1.575, 0.104, 0.112, 0.108)))
    made = [band(rig, "lenco", roll, ((drawn(1.505), 0.0), (drawn(1.525), 0.012), (drawn(1.552), 0.012), (drawn(1.572), 0.0)), neck, CLOTH, columns=18, thick=0.010)]

    for aside, length, seed in ((0.075, 0.74, 4), (0.020, 0.58, 9)):
        top = Vector((aside, 0.135, drawn(1.545)))
        fall = [Vector((0.050 + 0.02 * step, 0.16, -length)) for step in range(3)]
        made.append(rag(rig, "lenco_cauda", [top + SIDE * across for across in (0.034, 0.0, -0.034)], fall, tail_hold(rig), CLOTH, seed, 0.16, 10))

    return made


def tail_hold(rig: Rig):
    def hold(point: Vector, _row=None) -> dict:
        share = min(1.0, max(0.0, (rig.z(1.50) - point.z) / 0.5))

        return {"spine_03": 1.0 - 0.75 * share, "spine_01": 0.45 * share, "pelvis": 0.30 * share}

    return hold


# ---------- archer ----------

ARCHER_TRUNK = ((0.92, 0.152, 0.110, 0.122), (1.02, 0.142, 0.106, 0.116), (1.12, 0.136, 0.108, 0.106), (1.24, 0.150, 0.130, 0.116), (1.36, 0.166, 0.140, 0.126), (1.45, 0.158, 0.118, 0.122), (1.52, 0.094, 0.082, 0.092))
ARCHER_HAT = ((1.735, 0.196, 0.214, 0.206), (1.752, 0.150, 0.168, 0.160), (1.765, 0.116, 0.134, 0.122), (1.80, 0.110, 0.126, 0.118), (1.86, 0.086, 0.098, 0.092), (1.905, 0.036, 0.042, 0.040), (1.915, 0.003, 0.003, 0.003))
ARCHER_HEAD = ((1.52, 0.108, 0.108, 0.112), (1.58, 0.092, 0.104, 0.098), (1.66, 0.090, 0.108, 0.096), (1.76, 0.100, 0.112, 0.106))
ARCHER_FOOT = ((0.062, 0.032, 0.066), (0.036, 0.040, 0.112), (-0.036, 0.042, 0.122), (-0.092, 0.046, 0.090), (-0.150, 0.048, 0.066), (-0.200, 0.040, 0.048), (-0.236, 0.022, 0.024))


def archer(rig: Rig, sleeves) -> list:
    trunk, hat, face = tower(rig, ARCHER_TRUNK, 0.008), tower(rig, ARCHER_HAT, 0.0, 1.0, 0.004), tower(rig, ARCHER_HEAD, 0.014, 1.0, 0.004)
    head, spine, drawn = only("Head"), rig.spine, rig.z
    made = [
        void(rig, "vazio_tronco", trunk, [drawn(height) for height in (0.94, 1.10, 1.28, 1.42, 1.50)], spine),
        band(rig, "casaco", trunk, tuple((drawn(height), 0.002) for height in (1.00, 1.12, 1.24, 1.36, 1.45, 1.50)), spine, CLOTH, columns=22),
        # the hat, its brim and the rib over the crown
        band(rig, "chapeu", hat, tuple((drawn(height), 0.0) for height in (1.735, 1.752, 1.765, 1.80, 1.86, 1.905, 1.915)), head, PLATE, columns=26),
        band(rig, "chapeu_aro", hat, ((drawn(1.7345), 0.006), (drawn(1.742), 0.006)), head, RIM, columns=26, thick=0.010),
        band(rig, "chapeu_fita", hat, ((drawn(1.772), 0.004), (drawn(1.796), 0.004)), head, LEATHER, columns=22),
        *(blade(rig, "chapeu_quilha", [hat.point(turn, drawn(high)) + hat.normal(turn, drawn(high)) * 0.004 for high in (1.80, 1.86, 1.90, 1.914)], [0.008, 0.010, 0.008, 0.004], SIDE, head, RIM, 0.8) for turn in (0.0, 180.0)),
        void(rig, "vazio_elmo", face, [drawn(height) for height in (1.54, 1.62, 1.70, 1.755)], head, -0.018),
        # the bevor over mouth and chin, and the coif of small plates round the back
        band(rig, "babeira", face, ((drawn(1.655), 0.014), (drawn(1.62), 0.018), (drawn(1.57), 0.012), (drawn(1.525), 0.020)), head, PLATE, (-82.0, 82.0), 14),
        band(rig, "babeira_aro", face, ((drawn(1.662), 0.018), (drawn(1.645), 0.021)), head, RIM, (-82.0, 82.0), 14),
        *(leaf(rig, "coifa", face, turn, drawn(high), drawn(high - 0.080), 0.030, only("Head", "neck_01"), PLATE if (index + row) % 3 else LEATHER, lift=(0.010 + 0.004 * row, 0.020 + 0.006 * row), keel=0.004, shape=SMOOTH, columns=3) for row, high in enumerate((1.735, 1.675, 1.615)) for index, turn in enumerate(range(96, 265, 24))),
        *eyes(rig, face, 20.0, drawn(1.697), 0.012, 0.0058, 0.0, -0.004),
    ]

    # rows of plates sewn on the coat, each row between the plates of the one above
    for row, (high, count) in enumerate(((1.455, 13), (1.385, 14), (1.315, 14), (1.245, 13), (1.175, 12), (1.105, 12))):
        made += [
            leaf(rig, "escama", trunk, 360.0 * (index + 0.5 * (row % 2)) / count, drawn(high), drawn(high - 0.088), 0.036, spine, PLATE, lift=(0.006, 0.015), keel=0.006, shape=((0.0, 0.92), (0.6, 1.0), (1.0, 0.66)), columns=3)
            for index in range(count)
        ]

    made += [
        band(rig, "cinto", trunk, ((drawn(1.055), 0.018), (drawn(1.005), 0.020)), only("pelvis", "spine_01"), LEATHER, columns=20),
        leaf(rig, "fivela", trunk, 0.0, drawn(1.062), drawn(0.998), 0.030, only("pelvis", "spine_01"), RIM, lift=(0.024, 0.024), keel=0.004, shape=SMOOTH, columns=3),
        band(rig, "gola", tower(rig, ((1.47, 0.120, 0.100, 0.110), (1.54, 0.108, 0.100, 0.112))), ((drawn(1.475), 0.004), (drawn(1.535), 0.010)), only("spine_03", "neck_01"), LEATHER),
        *coat_skirt(rig), *quiver(rig), *pavise(rig),
    ]

    for side, sign in SIDES.items():
        arm = arm_of(rig, side, ARM)
        made += [
            sleeve(rig, arm, CLOTH),
            cuff(rig, "bracal", arm, ((1.12, 0.004), (1.40, 0.004), (1.80, 0.004), (1.98, 0.010)), PLATE if side == "l" else LEATHER),
            cuff(rig, "bracal_aro", arm, ((1.90, 0.010), (1.985, 0.015)), RIM),
            leaf(rig, "cotovelo", arm.surface, 130.0, 0.88, 1.16, 0.044, arm.hold, PLATE, lift=(0.016, 0.018), keel=0.018, shape=SMOOTH),
            *knuckles(rig, side, 0.036, 0.004, LEATHER if side == "r" else PLATE),
        ]

        if side == "r":
            made += pauldron(rig, side, ((0.45, 0.112, 0.070, 0.004),), 10)
            continue

        made += [*pauldron(rig, side, ((0.35, 0.128, 0.084, 0.0),), 12), *hanging_plate(rig, side)]

    return made + greaves(rig, LEG, 0.042, ARCHER_FOOT, 3, False) + [gloves(rig, sleeves)]


def hanging_plate(rig: Rig, side: str) -> list:
    """The big plate laced on the bow shoulder: five wide lames that hang over the upper arm down to the elbow. In
    the skeleton's pose the arm is out to the side, so it is laid along its top."""
    joint, elbow = rig.head(f"upperarm_{side}"), rig.head(f"lowerarm_{side}")
    along = (elbow - joint).normalized()
    made = []

    for index in range(5):
        start = joint + along * (0.030 + 0.052 * index)
        rows = []

        for share, rise in ((0.0, 0.074), (0.5, 0.080), (1.0, 0.088)):
            middle = start + along * 0.066 * share + UP * (rise + 0.003 * index)
            half = 0.112 + 0.006 * index
            rows.append([middle + FRONT * across * half - UP * (across ** 2) * 0.052 for across in (-1.0, -0.6, -0.2, 0.2, 0.6, 1.0)])

        hold = {f"upperarm_{side}": 1.0}
        made.append(sheet(rig, "sode", rows, [[UP * -0.006] * 6 for _ in rows], lambda _point, hold=hold: hold, PLATE))
        made.append(sheet(rig, "sode_aro", [[point + UP * 0.003 for point in rows[2]], [point + along * 0.010 + UP * 0.002 for point in rows[2]]], [[UP * -0.010] * 6] * 2, lambda _point, hold=hold: hold, RIM if index in (0, 4) else LEATHER))

    return made


def coat_skirt(rig: Rig) -> list:
    """The coat's skirts to the knee, open in front and behind, with a row of plates at the hip."""
    drawn = rig.z
    skirt = tower(rig, ((0.50, 0.255, 0.215, 0.225), (0.74, 0.212, 0.172, 0.182), (0.92, 0.170, 0.130, 0.142), (1.04, 0.150, 0.114, 0.124)))
    hold = legs_follow(rig, 0.85)
    made = []

    for sign in SIDES.values():
        turns = [sign * (12.0 + 156.0 * step / 12.0) for step in range(13)]
        rows = [
            [skirt.point(turn, drawn(1.03 + (low - 1.03) * share)) + skirt.normal(turn, drawn(1.0)) * (0.010 + 0.016 * share * math.sin(index * 1.9))
             for index, turn in enumerate(turns) for low in [0.565 + 0.028 * math.sin(index * 2.3 + sign)]]
            for share in (0.0, 0.2, 0.42, 0.62, 0.82, 1.0)
        ]
        made.append(sheet(rig, "saia", rows, [[(Vector((0.0, 0.028, point.z)) - point).normalized() * 0.005 for point in row] for row in rows], hold, CLOTH))

    made += [
        leaf(rig, "quadril", skirt, 360.0 * index / 12.0 + 15.0, drawn(1.01), drawn(0.895 - 0.04 * (index % 2)), 0.044, hold, PLATE, lift=(0.020, 0.032), keel=0.007, shape=((0.0, 0.9), (0.6, 1.0), (1.0, 0.6)), columns=3)
        for index in range(12)
    ]

    return made


def quiver(rig: Rig) -> list:
    """The bolt case at the right hip, open, with the vanes sticking out."""
    low, high = Vector((-0.235, 0.075, rig.z(0.66))), Vector((-0.205, 0.020, rig.z(0.985)))
    way = (high - low).normalized()
    across, deep = way.cross(FRONT).normalized(), None
    deep = way.cross(across).normalized()
    held = legs_follow(rig, 0.25)
    rows = [[low.lerp(high, share) + across * math.sin(turn) * wide + deep * math.cos(turn) * wide * 0.7 for turn in (2.0 * math.pi * step / 8.0 for step in range(8))] for share, wide in ((0.0, 0.036), (0.5, 0.042), (1.0, 0.052))]
    made = [tube(rig, "aljava", rows, held, LEATHER, True)]
    made += [tube(rig, "aljava_aro", [[point.lerp(low.lerp(high, share), -0.12) + way * lift for point in rows[row]] for lift in (-0.012, 0.012)], held, RIM, True) for row, share in ((2, 1.0), (1, 0.5))]
    rng = random.Random(4)

    for index in range(7):
        spot = high + across * rng.uniform(-0.030, 0.030) + deep * rng.uniform(-0.020, 0.020)
        tip = spot + way * rng.uniform(0.075, 0.115) + across * rng.uniform(-0.012, 0.012)
        made += [
            blade(rig, "virote", [spot - way * 0.02, tip], [0.004, 0.004], FRONT, held, LEATHER, 1.0),
            blade(rig, "pena", [tip - way * 0.052, tip - way * 0.034, tip - way * 0.004, tip], [0.003, 0.014, 0.014, 0.004], deep if index % 2 else across, held, CLOTH, 0.12),
        ]

    return made


def pavise(rig: Rig) -> list:
    """The tall shield slung on the back: boards bound in iron, with a keel down the middle."""
    drawn = rig.z
    middle, half, tall = Vector((-0.010, 0.225, drawn(1.13))), 0.205, 0.40
    held = lambda point, _row=None: {"spine_03": 0.6, "spine_01": 0.4}  # noqa: E731

    def at(across: float, up: float, lift: float = 0.0) -> Vector:
        bow = 0.052 * (1.0 - across ** 2) + 0.022 * max(0.0, 1.0 - abs(across) * 5.0)
        slim = 1.0 - 0.10 * max(0.0, -up) ** 2

        return middle + Vector((across * half * slim, bow + lift, up * tall + 0.02 * across)) + SIDE * up * 0.05

    turns = (-1.0, -0.6, -0.2, 0.0, 0.2, 0.6, 1.0)
    ups = (-1.0, -0.4, 0.2, 0.8, 1.0)
    rows = [[at(across, up - (0.10 * across ** 2 if up == 1.0 else 0.0)) for across in reversed(turns)] for up in ups]
    made = [sheet(rig, "pavês", rows, [[FRONT * 0.014] * 7 for _ in rows], held, LEATHER)]
    # iron: the frame, a bar across and the painted cloth strip down the keel
    for name, line, wide, cloth in (
        ("paves_ferro", [(across, 0.42) for across in turns], 0.020, RIM), ("paves_ferro", [(across, -0.48) for across in turns], 0.020, RIM),
        ("paves_aro", [(-0.985, up) for up in (-1.0, -0.4, 0.2, 0.9)], 0.014, PLATE), ("paves_aro", [(0.985, up) for up in (-1.0, -0.4, 0.2, 0.9)], 0.014, PLATE),
        ("paves_aro", [(across, 0.985 - 0.10 * across ** 2) for across in turns], 0.014, PLATE), ("paves_aro", [(across, -0.99) for across in turns], 0.014, PLATE),
        ("paves_quilha", [(0.0, up) for up in (-0.95, -0.4, 0.2, 0.92)], 0.026, CLOTH),
    ):
        made.append(blade(rig, name, [at(across, up, 0.004) for across, up in line], [wide] * len(line), -FRONT, held, cloth, 0.35))

    strap = [Vector((x, y, drawn(z))) for x, y, z in ((0.120, 0.150, 1.44), (0.110, 0.040, 1.50), (0.075, -0.098, 1.43), (0.0, -0.146, 1.32), (-0.090, -0.128, 1.18), (-0.150, -0.020, 1.09), (-0.130, 0.110, 1.06))]
    made.append(blade(rig, "correia", strap, [0.018] * len(strap), Vector((0.0, -0.8, 0.6)), rig.spine, LEATHER, 0.25))

    return made


# ---------- mage ----------

MAGE_TRUNK = ((0.95, 0.128, 0.096, 0.108), (1.05, 0.112, 0.090, 0.098), (1.15, 0.108, 0.092, 0.092), (1.28, 0.130, 0.120, 0.108), (1.39, 0.146, 0.126, 0.118), (1.46, 0.136, 0.104, 0.110), (1.53, 0.078, 0.070, 0.078))
MAGE_HEAD = ((1.545, 0.048, 0.080, 0.056), (1.60, 0.070, 0.100, 0.080), (1.68, 0.080, 0.106, 0.096), (1.75, 0.084, 0.102, 0.100), (1.80, 0.086, 0.094, 0.098))
MAGE_FOOT = ((0.050, 0.026, 0.050), (0.030, 0.036, 0.092), (-0.040, 0.038, 0.104), (-0.100, 0.040, 0.076), (-0.150, 0.036, 0.056), (-0.200, 0.022, 0.038), (-0.232, 0.004, 0.014))


def mage(rig: Rig, sleeves) -> list:
    trunk, skull = tower(rig, MAGE_TRUNK, 0.008), tower(rig, MAGE_HEAD, 0.018, 1.0, 0.004)
    head, spine, drawn = only("Head"), rig.spine, rig.z
    heart = drawn(1.315)
    made = [
        void(rig, "vazio_tronco", trunk, [drawn(height) for height in (0.97, 1.10, 1.26, 1.40, 1.50)], spine, -0.022),
        # the breast plate leaves a round window in front: two halves and what closes them above and below
        band(rig, "couraca", trunk, tuple((drawn(height), 0.004) for height in (1.10, 1.20, 1.30, 1.40, 1.47)), spine, PLATE, (33.0, 327.0), 22),
        band(rig, "couraca_alta", trunk, ((drawn(1.385), 0.007), (drawn(1.43), 0.007), (drawn(1.475), 0.007)), spine, PLATE, (-34.0, 34.0), 8),
        band(rig, "couraca_baixa", trunk, ((drawn(1.10), 0.007), (drawn(1.17), 0.007), (drawn(1.245), 0.007)), spine, PLATE, (-34.0, 34.0), 8),
        *window(rig, trunk, heart),
        band(rig, "cinta", trunk, ((drawn(1.115), 0.012), (drawn(1.07), 0.014)), spine, RIM, columns=20),
        # the face: a blank plate with one slit down the middle, the sparks to each side of it
        void(rig, "vazio_elmo", skull, [drawn(height) for height in (1.56, 1.64, 1.72, 1.79)], head),
        band(rig, "elmo_nuca", skull, tuple((drawn(height), 0.004) for height in (1.60, 1.68, 1.75, 1.80)), head, PLATE, (58.0, 302.0), 16),
        *(band(rig, "face", skull, tuple((drawn(height), 0.008) for height in (1.552, 1.60, 1.672)), head, PLATE, (sign * 3.0, sign * 72.0), 6) for sign in SIDES.values()),
        band(rig, "face_alta", skull, tuple((drawn(height), 0.008) for height in (1.712, 1.75, 1.80)), head, PLATE, (-64.0, 64.0), 12),
        band(rig, "elmo_aro", skull, ((drawn(1.785), 0.013), (drawn(1.808), 0.015)), head, RIM, columns=20),
        *eyes(rig, skull, 21.0, drawn(1.692), 0.014, 0.0070, -0.004, -0.002),
        *mitre(rig), *halo(rig), *high_collar(rig), *robe(rig),
    ]

    for side, sign in SIDES.items():
        arm = arm_of(rig, side, sized(ARM, 0.92))
        held = only(f"lowerarm_{side}")
        bell = ((1.02, 0.010), (1.30, 0.018), (1.58, 0.040), (1.80, 0.066), (1.94, 0.092))
        made += [
            sleeve(rig, arm, CLOTH),
            *pauldron(rig, side, ((0.30, 0.118, 0.070, 0.0), (0.65, 0.098, 0.052, 0.050)), 12),
            band(rig, "manga", arm.surface, bell, held, PLATE, columns=16),
            band(rig, "manga_aro", arm.surface, ((1.90, 0.090), (1.955, 0.100)), held, RIM, columns=16),
            band(rig, "manga_forro", arm.surface, tuple((spot, lift - 0.012) for spot, lift in bell[1:]), held, CLOTH, columns=14),
            # the cloth that hangs from the sleeve's mouth; the arm is out, so down is away from the body's front
            rag(rig, "manga_pano", [arm.surface.point(turn, 1.93) + arm.surface.normal(turn, 1.93) * 0.080 for turn in (232.0, 254.0, 276.0, 298.0)], [Vector((sign * 0.02, 0.0, -0.20))] * 4, held, CLOTH, 6, 0.3, 5),
            *knuckles(rig, side, 0.028, 0.008),
        ]

        for turn in (20.0, 90.0, 160.0, 230.0, 300.0):
            path = [arm.surface.point(turn, spot) + arm.surface.normal(turn, spot) * (lift + 0.004) for spot, lift in bell]
            made.append(blade(rig, "manga_nervura", path, [0.004, 0.005, 0.006, 0.007, 0.004], arm.surface.normal(turn, 1.5), held, RIM, 0.7))

    made += [piece for side in SIDES for piece in boot(rig, side, MAGE_FOOT, 2)]

    return made + [gloves(rig, sleeves)]


def window(rig: Rig, trunk, heart: float) -> list:
    """The ring round the hole in the breast, and the cold flame that turns inside (lit with the eyes)."""
    middle = Vector((0.0, trunk.point(0.0, heart).y - 0.004, heart))
    rows = [[point + Vector((0.0, abs(point.x) ** 2 * 3.2, 0.0)) for point in row] for row in ring_of(middle, 0.084, 0.013, 18, FRONT)]
    core = middle - FRONT * 0.045
    made = [tube(rig, "janela", rows, rig.spine, RIM, True)]

    for index in range(5):
        turn = 2.0 * math.pi * index / 5.0
        root = core + Vector((math.sin(turn) * 0.012, math.cos(turn) * 0.010, -0.030))
        made.append(blade(rig, "coracao", [root, root + Vector((math.sin(turn + 0.9) * 0.022, math.cos(turn + 0.9) * 0.012, 0.030)), root + Vector((math.sin(turn + 2.0) * 0.010, 0.0, 0.058 + 0.012 * (index % 2)))], [0.006, 0.010, 0.0], FRONT, rig.spine, EYES, 0.8))

    # four bars hold the flame in
    for turn in (45.0, 135.0, 225.0, 315.0):
        way = Vector((math.sin(math.radians(turn)), 0.0, math.cos(math.radians(turn))))
        made.append(blade(rig, "janela_garra", [middle + way * 0.082 + FRONT * 0.004, middle + way * 0.050 + FRONT * 0.014, middle + way * 0.020 + FRONT * 0.008], [0.008, 0.006, 0.0], FRONT, rig.spine, RIM, 0.8))

    return made


def mitre(rig: Rig) -> list:
    """Two tall leaves, front and back, open at the sides: the dark goes up between them."""
    drawn, head = rig.z, only("Head")
    made = [tube(rig, "vazio_mitra", [hoop(Vector((0.0, 0.006, 0.0)), 0.070 * wide, 0.074 * wide, drawn(height), 12) for height, wide in ((1.78, 1.0), (1.90, 0.85), (1.99, 0.40))], head, VOID)]

    for way, tall in ((-1.0, 2.120), (1.0, 2.070)):
        rows = []

        for share, wide, out in ((0.0, 0.090, 0.0), (0.25, 0.098, 0.012), (0.55, 0.082, 0.010), (0.80, 0.044, -0.012), (1.0, 0.002, -0.040)):
            height = drawn(1.795) + (drawn(tall) - drawn(1.795)) * share
            rows.append([Vector((across * wide, 0.004 + way * ((0.098 + out) * math.sqrt(max(0.0, 1.0 - (across * wide / 0.128) ** 2)) + 0.012 * (1.0 - abs(across))), height)) for across in (-1.0, -0.66, -0.33, 0.0, 0.33, 0.66, 1.0)])

        made += [
            sheet(rig, "mitra", rows, [[Vector((0.0, -way * 0.006, 0.0))] * 7 for _ in rows], head, PLATE),
            *(blade(rig, "mitra_aro", [row[edge] + Vector((0.0, way * 0.004, 0.004)) for row in rows], [0.007, 0.008, 0.008, 0.006, 0.003], Vector((0.0, way, 0.0)), head, RIM, 0.8) for edge in (0, 6)),
            blade(rig, "mitra_quilha", [row[3] + Vector((0.0, way * 0.004, 0.0)) for row in rows[:-1]], [0.010, 0.010, 0.007, 0.003], Vector((0.0, way, 0.0)), head, RIM, 0.6),
        ]

    return made


def halo(rig: Rig) -> list:
    """The ring behind the head, broken at one place, with short rays."""
    middle, head = Vector((0.0, 0.150, rig.z(1.780))), only("Head")
    rows = ring_of(middle, 0.205, 0.0085, 32, FRONT)
    made = [tube(rig, "halo", rows[3:31], head, RIM, True)]
    made += [blade(rig, "halo_haste", [Vector((sign * 0.070, 0.096, rig.z(1.77))), Vector((sign * 0.195, 0.148, rig.z(1.80)))], [0.007, 0.007], FRONT, head, RIM, 1.0) for sign in SIDES.values()]

    for index in range(3, 31, 3):
        turn = 2.0 * math.pi * index / 32.0
        way = SIDE * -math.sin(turn) + UP * math.cos(turn)
        way = (rows[index][0] - middle).normalized()
        made.append(blade(rig, "halo_raio", [middle + way * 0.208, middle + way * (0.240 if index % 2 else 0.268)], [0.0085, 0.0], FRONT, head, RIM, 0.6))

    return made


def high_collar(rig: Rig) -> list:
    """Tall plates that open like a fan behind the neck."""
    drawn = rig.z
    neck = tower(rig, ((1.45, 0.140, 0.112, 0.122), (1.52, 0.108, 0.096, 0.112), (1.60, 0.126, 0.120, 0.136), (1.72, 0.170, 0.156, 0.186)))
    hold = {"spine_03": 0.85, "neck_01": 0.15}
    made = [band(rig, "gola", neck, ((drawn(1.465), 0.002), (drawn(1.52), 0.002)), lambda _point: hold, RIM)]

    for turn, tall, wide in ((180.0, 1.720, 0.046), (142.0, 1.715, 0.046), (106.0, 1.680, 0.042), (72.0, 1.605, 0.036)):
        for sign in SIDES.values() if turn < 179.0 else (1.0,):
            made.append(leaf(rig, "gola_placa", neck, sign * turn, drawn(1.475), drawn(tall), wide, lambda _point: hold, PLATE, lift=(0.004, 0.012), keel=0.010, shape=((0.0, 0.80), (0.5, 1.0), (0.82, 0.86), (1.0, 0.12)), thick=0.006))

    return made


def robe(rig: Rig) -> list:
    """The robe to the floor: cloth, and over it long narrow plates joined two by two, with writs hung between."""
    drawn, hold = rig.z, legs_follow(rig, 0.80)
    skirt = tower(rig, ((0.05, 0.300, 0.255, 0.300), (0.40, 0.232, 0.196, 0.222), (0.72, 0.184, 0.152, 0.166), (0.95, 0.142, 0.110, 0.122), (1.09, 0.118, 0.098, 0.104)))
    turns = [360.0 * step / 28.0 for step in range(29)]
    rows = [
        [skirt.point(turn, drawn(height)) + skirt.normal(turn, drawn(0.7)) * (0.018 * fold * math.sin(index * math.pi / 2.0) if index % 28 else 0.0)
         for index, turn in enumerate(turns) for height in [1.08 + (0.075 + 0.03 * math.sin(index * 2.1) - 1.08) * share]]
        for share, fold in ((0.0, 0.0), (0.18, 0.3), (0.38, 0.6), (0.58, 0.8), (0.78, 1.0), (1.0, 1.2))
    ]
    made = [sheet(rig, "veste", rows, [[(Vector((0.0, 0.028, point.z)) - point).normalized() * 0.005 for point in row] for row in rows], hold, CLOTH)]

    for index in range(9):
        turn = 24.0 + 39.0 * index
        low = 0.30 + 0.05 * (index % 2)
        made += [
            leaf(rig, "faixa", skirt, turn, drawn(1.075), drawn(0.68), 0.040, hold, PLATE, lift=(0.016, 0.026), keel=0.010, shape=((0.0, 0.62), (0.5, 0.86), (0.9, 1.0), (1.0, 0.9)), columns=3),
            leaf(rig, "faixa_baixa", skirt, turn, drawn(0.70), drawn(low), 0.044, hold, PLATE, lift=(0.018, 0.034), keel=0.010, shape=((0.0, 0.90), (0.5, 0.96), (0.86, 0.9), (1.0, 0.10)), columns=3),
            leaf(rig, "faixa_no", skirt, turn, drawn(0.715), drawn(0.665), 0.030, hold, RIM, lift=(0.032, 0.032), keel=0.008, shape=SMOOTH, columns=3),
        ]

    # the writs: strips of cloth nailed at the belt
    for turn, length, seed in ((0.0, 0.62, 1), (-27.0, 0.36, 2), (52.0, 0.30, 5), (183.0, 0.66, 8)):
        normal = skirt.normal(turn, drawn(1.0))
        top = skirt.point(turn, drawn(1.07)) + normal * 0.040
        across = UP.cross(normal).normalized()
        wide = 0.044 if length > 0.5 else 0.026
        made.append(rag(rig, "voto", [top + across * share * wide for share in (-1.0, -0.33, 0.33, 1.0)], [normal * 0.17 * length / 0.6 - UP * length] * 4, hold, LEATHER, seed, 0.14, 7))

    return made


# ---------- finish and export ----------

MAKERS = {"warrior": warrior, "assassin": assassin, "archer": archer, "mage": mage}


def dye(name: str) -> None:
    look = LOOKS[name]
    apparel.CLOTH.update({
        PLATE: (look["iron"], 0.58, 0.78), RIM: (look["rim"], 0.62, 0.62), CLOTH: (look["cloth"], 0.95, 0.0), LEATHER: ((0.050, 0.030, 0.018), 0.8, 0.0),
        VOID: ((0.002, 0.002, 0.003), 1.0, 0.0), EYES: ((0.08, 0.32, 1.0), 0.5, 0.0),
    })


def dent(piece) -> None:
    """Shallow dents where a slow noise peaks, on the iron only."""
    if piece.data.materials[0].name != PLATE:
        return

    points = [vertex.co for vertex in piece.data.vertices]
    middle = sum(points, Vector()) / len(points)

    for vertex in piece.data.vertices:
        vertex.co += (middle - vertex.co).normalized() * max(0.0, noise.noise(vertex.co * 11.0) - 0.25) * DENT_DEPTH


def wear(shell, rust: float) -> None:
    """Vertex colour (times the material's): dull iron, bright edges, rust in patches; the cloth fades to its hem."""
    mesh = shell.data
    colors = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    uses, kind = {}, {}

    for polygon in mesh.polygons:
        name = shell.material_slots[polygon.material_index].name

        for index in polygon.vertices:
            kind[index] = name

        for key in polygon.edge_keys:
            uses[key] = uses.get(key, 0) + 1

    on_edge = {index for key, count in uses.items() if count == 1 for index in key}

    for vertex in mesh.vertices:
        name = kind.get(vertex.index, VOID)
        spot = shell.matrix_world @ vertex.co
        color = (1.0, 1.0, 1.0)

        if name in (PLATE, RIM):
            color = worn(spot, vertex.index in on_edge, rust)
        elif name in (CLOTH, LEATHER):
            shade = 0.62 + 0.38 * min(1.0, max(0.0, spot.z / 1.1)) + 0.22 * noise.noise(spot * 14.0)
            color = (shade, shade * 0.97, shade * 0.92)

        colors.data[vertex.index].color = (*color, 1.0)

    mesh.color_attributes.active_color = colors
    mesh.color_attributes.render_color_index = 0


def worn(spot: Vector, is_edge: bool, rust: float) -> tuple:
    stain = noise.noise(spot * 9.0) + 0.5 * noise.noise(Vector((spot.x * 34.0, spot.y * 34.0, spot.z * 7.0)))
    share = min(1.0, max(0.0, (stain - 0.12) * 3.0)) * rust
    iron = (1.0 if is_edge else 0.55) + 0.16 * noise.noise(spot * 23.0)
    base = Vector((iron, iron, iron)).lerp(Vector((0.52, 0.27, 0.13)), share)

    return tuple(min(1.0, max(0.05, value)) for value in base)


def unwrap(shell) -> None:
    """Box mapping in repeats of UV_METERS, for the game's dent texture (LivingArmorModel)."""
    mesh = shell.data
    layer = mesh.uv_layers.new(name="UVMap")

    for polygon in mesh.polygons:
        axis = max(range(3), key=lambda index: abs(polygon.normal[index]))
        across, up = [(1, 2), (0, 2), (0, 1)][axis]

        for loop in polygon.loop_indices:
            spot = mesh.vertices[mesh.loops[loop].vertex_index].co
            layer.data[loop].uv = (spot[across] / UV_METERS, spot[up] / UV_METERS)


def join(pieces: list, name: str):
    for piece in pieces:
        dent(piece)

        for layers in (piece.data.uv_layers, piece.data.color_attributes):
            for layer in list(layers):
                layers.remove(layer)

    with bpy.context.temp_override(active_object=pieces[0], selected_editable_objects=pieces):
        bpy.ops.object.join()

    pieces[0].name = "LivingArmor"
    unwrap(pieces[0])
    wear(pieces[0], LOOKS[name]["rust"])

    return pieces[0]


def build(name: str) -> tuple:
    dye(name)
    armature, meshes = apparel.load_body("Male")
    made = MAKERS[name](Rig(armature), apparel.part(meshes, "Male", "Arms"))

    for obj in meshes.values():
        bpy.data.objects.remove(obj, do_unlink=True)

    shell = join(made, name)
    glow = bpy.data.materials[EYES].node_tree.nodes["Principled BSDF"]
    glow.inputs["Emission Color"].default_value = (*apparel.CLOTH[EYES][0], 1.0)
    glow.inputs["Emission Strength"].default_value = EYE_GLOW
    bpy.data.materials[VOID].node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0.0
    triangles = sum(len(polygon.vertices) - 2 for polygon in shell.data.polygons)
    print(f"BUILT living_armor_{name}: {triangles} triangles, {len(shell.data.vertices)} vertices, {len(shell.material_slots)} materials")

    return armature, shell


def export(name: str, armature, shell) -> None:
    OUTPUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    shell.select_set(True)
    armature.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(OUTPUT / f"living_armor_{name}.glb"), export_format="GLB", use_selection=True, export_skins=True, export_animations=False,
        export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False,
    )


# ---------- conference renders ----------

VIEWS = ((0.0, -4.6, 1.15), (3.1, -3.4, 1.45), (4.6, 0.0, 1.25), (-2.2, 4.0, 1.5))


def preview(name: str, folder: Path) -> None:
    """Cycles on the CPU, four views in one strip: a warm key, a cold rim, the arms as the skeleton has them."""
    scene = bpy.context.scene
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    world = bpy.data.worlds.new("World")
    tiles = []

    scene.collection.objects.link(camera)
    scene.camera = camera
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 12
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = 480, 660
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.05, 0.055, 0.065, 1.0)
    scene.world = world
    bpy.ops.mesh.primitive_plane_add(size=14.0)
    bpy.context.object.data.materials.append(apparel.material(LEATHER))

    for label, spot, energy, color in (("Key", Vector((2.5, -3.2, 3.4)), 210.0, (1.0, 0.88, 0.74)), ("Rim", Vector((-1.8, 3.2, 2.6)), 380.0, (0.6, 0.75, 1.0))):
        data = bpy.data.lights.new(label, "AREA")
        data.energy, data.color, data.size = energy, color, 2.0
        lamp = bpy.data.objects.new(label, data)
        lamp.location = spot
        lamp.rotation_euler = (Vector((0.0, 0.0, 1.0)) - spot).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(lamp)

    for metal in (PLATE, RIM, CLOTH, LEATHER):
        nodes, links = bpy.data.materials[metal].node_tree.nodes, bpy.data.materials[metal].node_tree.links
        shader, tint, mix = nodes["Principled BSDF"], nodes.new("ShaderNodeVertexColor"), nodes.new("ShaderNodeMix")
        mix.data_type, mix.blend_type, mix.inputs["Factor"].default_value = "RGBA", "MULTIPLY", 1.0
        mix.inputs[6].default_value = shader.inputs["Base Color"].default_value
        tint.layer_name = "Color"
        links.new(tint.outputs["Color"], mix.inputs[7])
        links.new(mix.outputs[2], shader.inputs["Base Color"])

    folder.mkdir(parents=True, exist_ok=True)

    for index, view in enumerate(VIEWS):
        spot = Vector(view)
        camera.location = spot
        camera.rotation_euler = (Vector((0.0, 0.0, 1.05)) - spot).to_track_quat("-Z", "Y").to_euler()
        camera.data.lens = 58.0
        scene.render.filepath = str(folder / f"{name}_{index}.png")
        bpy.ops.render.render(write_still=True)
        image = bpy.data.images.load(scene.render.filepath)
        pixels = numpy.empty(image.size[0] * image.size[1] * 4, dtype=numpy.float32)
        image.pixels.foreach_get(pixels)
        tiles.append(pixels.reshape(image.size[1], image.size[0], 4))

    strip = numpy.concatenate(tiles, axis=1)
    whole = bpy.data.images.new("sheet", strip.shape[1], strip.shape[0], alpha=True)
    whole.pixels.foreach_set(strip.ravel())
    whole.filepath_raw = str(folder / f"{name}.png")
    whole.file_format = "PNG"
    whole.save()


if __name__ == "__main__":
    asked = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    shown = next((Path(word.split("=", 1)[1]) for word in asked if word.startswith("--preview=")), None)

    for chosen in [word for word in asked if word in MAKERS] or list(MAKERS):
        rig_object, body = build(chosen)

        if "--no-export" not in asked:
            export(chosen, rig_object, body)

        if shown:
            preview(chosen, shown)
