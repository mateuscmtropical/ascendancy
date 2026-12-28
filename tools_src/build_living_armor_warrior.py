"""The warrior of the knight's keep: a great helm with a cross for a face and a torn red plume, a barrel of layered
iron under the colours of the keep (a gold lozenge on dark red), a half cape down the back, and the oath shield.

The other three classes have their own generators (build_living_armor_assassin.py, _archer.py, _mage.py); this one
stands on the same 65 bones as living_armor_body.glb, which stays as the rig they are all fitted to. Hollow like them:
what shows between the plates is the void (armor_class_shapes.py). Maps from armor_maps.py. The shapes and the colours
are the Claude's.

Usage (the bpy 5.2 wheel): python tools_src/build_living_armor_warrior.py [--preview=<folder>] [--no-export]
"""

import math
import sys
from pathlib import Path

import bpy
import numpy
from mathutils import Vector, noise

sys.path.insert(0, str(Path(__file__).resolve().parent))

import armor_maps  # noqa: E402
import build_apparel as apparel  # noqa: E402
from armor_class_shapes import (  # noqa: E402
    CLOTH, EYES, FRONT, LEATHER, PLATE, RIM, SIDE, SIDES, UP, VOID, Rig, arm_of, band, blade, boot, cuff, eyes, gloves, knuckles, leaf, leg_of, legs_follow, only, ring_of, sheet, studs, tower, tube, void,
)
from boss_knight_shapes import SCALE, SHIELD, SMOOTH, lame  # noqa: E402

BODY = apparel.PROJECT_DIR / "art" / "creatures" / "living_armor" / "living_armor_warrior.glb"
BOARD = apparel.PROJECT_DIR / "art" / "weapons" / "escudo_do_juramento.glb"
UV_METERS = 0.6
EYE_GLOW = 2.0
DENT_DEPTH = 0.022
IRON, BRASS, WOOL, HIDE = (0.33, 0.335, 0.35), (0.40, 0.27, 0.10), (0.155, 0.020, 0.016), (0.085, 0.048, 0.028)
# a limb: t (0 root, 1 bend, 2 end) and radii: front, back, outside, inside
ARM = ((-0.10, 0.060, 0.060, 0.056, 0.056), (0.60, 0.050, 0.050, 0.046, 0.046), (1.00, 0.046, 0.046, 0.043, 0.043), (1.35, 0.050, 0.050, 0.045, 0.045), (2.05, 0.034, 0.034, 0.031, 0.031))
LEG = ((0.04, 0.098, 0.104, 0.084, 0.076), (0.50, 0.086, 0.088, 0.074, 0.066), (0.95, 0.060, 0.060, 0.050, 0.047), (1.25, 0.052, 0.080, 0.054, 0.050), (1.70, 0.044, 0.054, 0.040, 0.038), (2.00, 0.040, 0.044, 0.035, 0.035))
TRUNK = ((0.98, 0.150, 0.112, 0.122), (1.08, 0.146, 0.122, 0.116), (1.18, 0.164, 0.158, 0.128), (1.30, 0.186, 0.182, 0.142), (1.40, 0.190, 0.166, 0.146), (1.47, 0.168, 0.130, 0.132), (1.52, 0.120, 0.096, 0.108))
HELM = ((1.530, 0.112, 0.128, 0.110), (1.60, 0.114, 0.132, 0.114), (1.70, 0.118, 0.134, 0.120), (1.80, 0.122, 0.132, 0.126), (1.835, 0.118, 0.126, 0.122), (1.852, 0.060, 0.064, 0.062), (1.858, 0.004, 0.004, 0.004))
FOOT = ((0.070, 0.040, 0.070), (0.040, 0.046, 0.118), (-0.050, 0.052, 0.122), (-0.110, 0.060, 0.090), (-0.165, 0.066, 0.070), (-0.205, 0.062, 0.052), (-0.222, 0.050, 0.022))
SKIRT = ((0.74, 0.212, 0.182, 0.186), (0.90, 0.186, 0.150, 0.160), (1.00, 0.160, 0.124, 0.134), (1.10, 0.150, 0.120, 0.122))


def sized(limb: tuple, by: float) -> tuple:
    return tuple((spot, *(radius * by for radius in radii)) for spot, *radii in limb)


def greaves(rig: Rig, sizes: tuple, wing: float, toes: tuple, lames: int, with_thigh: bool = True) -> list:
    """Thigh, knee, shin and foot of both legs. The back of the thigh stays open: the padded hose shows there."""
    made = []

    for side, sign in SIDES.items():
        leg = leg_of(rig, side, sizes)
        made += [
            tube(rig, "forro_perna", leg.surface.rows([0.08, 0.5, 0.80, 1.00, 1.14], 10, -0.012), leg.hold, LEATHER),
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



# ---------- the plates ----------

def cuirass(rig: Rig, trunk) -> list:
    drawn, spine = rig.z, rig.spine
    made = [
        void(rig, "vazio_tronco", trunk, [drawn(height) for height in (0.99, 1.12, 1.28, 1.42, 1.50)], spine),
        band(rig, "couraca", trunk, tuple((drawn(height), lift) for height, lift in ((1.075, 0.004), (1.18, 0.004), (1.30, 0.006), (1.40, 0.006), (1.47, 0.006), (1.495, 0.012))), spine, PLATE, columns=26),
        # the breast over the first plate, in two layers, with a keel
        lame(rig, "peito_baixo", trunk, drawn(1.33), [(-92.0, drawn(1.20), 0.012), (-46.0, drawn(1.135), 0.016), (0.0, drawn(1.075), 0.022), (46.0, drawn(1.135), 0.016), (92.0, drawn(1.20), 0.012)], spine, PLATE, 0.0, 0.008, 0.012),
        lame(rig, "peito", trunk, drawn(1.45), [(-100.0, drawn(1.33), 0.014), (-48.0, drawn(1.245), 0.018), (0.0, drawn(1.165), 0.026), (48.0, drawn(1.245), 0.018), (100.0, drawn(1.33), 0.014)], spine, PLATE, 0.0, 0.009, 0.018),
        leaf(rig, "peito_quilha", trunk, 0.0, drawn(1.44), drawn(1.18), 0.017, spine, RIM, lift=(0.026, 0.044), keel=0.012, shape=SCALE, columns=3),
        # the back: two shoulder plates and five that ride down the spine
        lame(rig, "costas", trunk, drawn(1.45), [(92.0, drawn(1.30), 0.012), (136.0, drawn(1.235), 0.018), (180.0, drawn(1.19), 0.022), (224.0, drawn(1.235), 0.018), (268.0, drawn(1.30), 0.012)], spine, PLATE, 0.25, 0.008, 0.014),
        *(leaf(rig, "espinhaco", trunk, 180.0, drawn(high), drawn(high - 0.082), 0.040, spine, RIM if index % 2 else PLATE, lift=(0.020, 0.026), keel=0.010, shape=SHIELD, columns=5) for index, high in enumerate((1.46, 1.40, 1.34, 1.28, 1.22, 1.16))),
        band(rig, "couraca_aro", trunk, ((drawn(1.478), 0.016), (drawn(1.505), 0.024)), spine, RIM, columns=26),
        band(rig, "gorjal", tower(rig, ((1.47, 0.142, 0.118, 0.126), (1.53, 0.112, 0.104, 0.112), (1.585, 0.128, 0.122, 0.122))), ((drawn(1.475), 0.0), (drawn(1.53), 0.0), (drawn(1.585), 0.0)), only("spine_03", "neck_01"), PLATE),
        band(rig, "gorjal_aro", tower(rig, ((1.55, 0.118, 0.110, 0.116), (1.60, 0.134, 0.128, 0.128))), ((drawn(1.572), 0.003), (drawn(1.594), 0.006)), only("spine_03", "neck_01"), RIM),
        *studs(rig, "rebite", trunk, [(turn, drawn(1.425)) for turn in (-84.0, -64.0, -44.0, -24.0, 24.0, 44.0, 64.0, 84.0)], 0.024, 0.010, spine),
        *studs(rig, "rebite", trunk, [(turn, drawn(1.41)) for turn in (110.0, 132.0, 154.0, 206.0, 228.0, 250.0)], 0.020, 0.010, spine),
        # the belt, its buckle and what hangs from it
        band(rig, "cinto", trunk, ((drawn(1.052), 0.020), (drawn(1.076), 0.024), (drawn(1.100), 0.020)), spine, LEATHER, columns=26, thick=0.010),
        leaf(rig, "fivela", trunk, 0.0, drawn(1.108), drawn(1.044), 0.040, spine, RIM, lift=(0.030, 0.030), keel=0.006, shape=((0.0, 0.8), (0.5, 1.0), (1.0, 0.8)), columns=5),
        *studs(rig, "rebite", trunk, [(turn, drawn(1.076)) for turn in range(-160, 181, 26) if abs(turn) > 20], 0.025, 0.007, spine),
    ]

    # the round guards over the armpits
    for sign in SIDES.values():
        middle = trunk.point(sign * 50.0, drawn(1.415)) + trunk.normal(sign * 50.0, drawn(1.415)) * 0.036
        made += disc(rig, "axila", middle, trunk.normal(sign * 50.0, drawn(1.415)), 0.056, only("spine_03"))

    return made


def disc(rig: Rig, name: str, middle: Vector, way: Vector, size: float, weights) -> list:
    """A domed plate with a brass lip and a boss."""
    across = way.cross(UP).normalized()
    rise = across.cross(way).normalized()
    ring = lambda radius, out, sides: [middle + way * out + (across * math.cos(math.tau * step / sides) + rise * math.sin(math.tau * step / sides)) * radius for step in range(sides)]

    return [
        tube(rig, name, [ring(size, 0.0, 14), ring(size * 0.94, 0.007, 14), ring(size * 0.5, 0.016, 14)], weights, PLATE, True),
        tube(rig, name + "_aro", [ring(size * 1.05, 0.001, 14), ring(size * 1.05, 0.009, 14), ring(size * 0.90, 0.011, 14)], weights, RIM, True),
        tube(rig, name + "_pino", [ring(size * 0.32, 0.013, 8), ring(size * 0.24, 0.024, 8), ring(size * 0.04, 0.032, 8)], weights, RIM, True),
    ]


def great_helm(rig: Rig) -> list:
    """Walls, a slit that goes round the front, the brass cross and the holes to breathe through."""
    helm, head, drawn = tower(rig, HELM, 0.020, 0.94, 0.004), only("Head"), rig.z
    made = [
        void(rig, "vazio_elmo", helm, [drawn(height) for height in (1.54, 1.62, 1.70, 1.78, 1.83)], head),
        band(rig, "elmo_baixo", helm, ((drawn(1.535), 0.004), (drawn(1.60), 0.0), (drawn(1.682), 0.0)), head, PLATE, (7.0, 353.0)),
        band(rig, "elmo_alto", helm, ((drawn(1.704), 0.0), (drawn(1.80), 0.0), (drawn(1.835), 0.0), (drawn(1.852), 0.0), (drawn(1.858), 0.0)), head, PLATE),
        band(rig, "elmo_nuca", helm, ((drawn(1.560), 0.006), (drawn(1.64), 0.007), (drawn(1.735), 0.005)), head, PLATE, (78.0, 282.0), 16),
        band(rig, "elmo_nuca_aro", helm, ((drawn(1.728), 0.009), (drawn(1.750), 0.009)), head, RIM, (78.0, 282.0), 16),
        band(rig, "elmo_coroa", helm, ((drawn(1.785), 0.006), (drawn(1.838), 0.011)), head, RIM),
        band(rig, "elmo_barra", helm, ((drawn(1.535), 0.010), (drawn(1.558), 0.008)), head, RIM, (7.0, 353.0)),
        *studs(rig, "rebite", helm, [(turn, drawn(1.812)) for turn in range(-150, 180, 30)], 0.013, 0.008, head),
        *studs(rig, "rebite", helm, [(turn, drawn(1.640)) for turn in (92.0, 122.0, 152.0, 208.0, 238.0, 268.0)], 0.012, 0.007, head),
        *studs(rig, "respiro", helm, [(sign * turn, drawn(high)) for sign in SIDES.values() for turn, high in ((24.0, 1.640), (36.0, 1.640), (48.0, 1.640), (24.0, 1.612), (36.0, 1.612), (48.0, 1.612), (24.0, 1.584), (36.0, 1.584))], 0.0005, 0.0055, head, VOID),
        *eyes(rig, helm, 19.0, drawn(1.692), 0.014, 0.0072, 0.0, -0.005),
        # the comb that holds the plume
        blade(rig, "crista", [Vector((0.0, y, drawn(z))) for y, z in ((-0.095, 1.846), (-0.050, 1.874), (0.010, 1.880), (0.070, 1.872), (0.118, 1.838))], [0.016, 0.020, 0.022, 0.020, 0.012], SIDE, head, RIM, 0.42),
    ]

    for sign in SIDES.values():
        rib = [helm.point(sign * 11.0, drawn(high)) + helm.normal(sign * 11.0, drawn(high)) * 0.008 for high in (1.678, 1.62, 1.545)]
        made.append(blade(rig, "elmo_cruz", rib, [0.009, 0.011, 0.007], FRONT, head, RIM, 0.6))

        for spot in (1.674, 1.714):
            brow = [helm.point(sign * turn, drawn(spot)) + helm.normal(sign * turn, drawn(spot)) * 0.007 for turn in (0.0 if spot > 1.7 else 10.0, 24.0, 48.0, 74.0)]
            made.append(blade(rig, "elmo_fenda", brow, [0.008, 0.008, 0.009, 0.005], FRONT, head, RIM, 0.6))

    return made + plume(rig)


def plume(rig: Rig) -> list:
    """Horsehair, once red: locks that stand on the comb and fall down the nape, some of them cut short."""
    made, head = [], only("Head")

    for index in range(17):
        share = index / 16.0
        sway = math.sin(index * 2.4) * 0.5 + math.sin(index * 5.1) * 0.5
        root = Vector((0.0, -0.080 + 0.185 * share, rig.z(1.868 - 0.020 * abs(share - 0.45) * 2.0)))
        fall = (0.62 + 0.38 * math.sin(math.pi * min(1.0, share + 0.25))) * (0.62 if index % 5 == 3 else 1.0)
        path = [
            root,
            root + Vector((sway * 0.010, 0.030, 0.056 - 0.018 * share)),
            root + Vector((sway * 0.022, 0.092, 0.058 - 0.050 * share)),
            root + Vector((sway * 0.034, 0.140, -0.010 - 0.080 * share)) * fall,
            root + Vector((sway * 0.040, 0.158, -0.120 - 0.110 * share)) * fall,
            root + Vector((sway * 0.052, 0.166, -0.215 - 0.120 * share)) * fall,
        ]
        made.append(blade(rig, "penacho", path, [0.012, 0.021, 0.024, 0.021, 0.015, 0.0], SIDE, head, CLOTH, 0.62))

    return made


def tassets(rig: Rig) -> list:
    """Four hoops for a skirt, each out from under the one above, and four plates on the thighs."""
    skirt, drawn = tower(rig, SKIRT), rig.z
    made = []

    for index, high in enumerate((1.075, 1.015, 0.955, 0.895)):
        made.append(band(rig, "fraldao", skirt, ((drawn(high), 0.004), (drawn(high - 0.075), 0.016 + 0.004 * index)), legs_follow(rig, 0.18 * index), PLATE, columns=24))
        made.append(band(rig, "fraldao_aro", skirt, ((drawn(high - 0.064), 0.018 + 0.004 * index), (drawn(high - 0.078), 0.022 + 0.004 * index)), legs_follow(rig, 0.18 * index), RIM, columns=24))

    for sign in SIDES.values():
        for turn, low, width in ((38.0, 0.640, 0.088), (98.0, 0.660, 0.080)):
            hold = legs_follow(rig, 0.85)
            made += [
                leaf(rig, "escarcela", skirt, sign * turn, drawn(0.90), drawn(low), width, hold, PLATE, lift=(0.014, 0.032), keel=0.018, shape=SMOOTH, thick=0.008),
                leaf(rig, "escarcela_sob", skirt, sign * turn, drawn(0.84), drawn(low - 0.035), width * 1.10, hold, RIM, lift=(0.008, 0.026), keel=0.016, shape=SMOOTH, thick=0.006),
                *studs(rig, "rebite", skirt, [(sign * turn - 7.0, drawn(0.868)), (sign * turn + 7.0, drawn(0.868))], 0.030, 0.009, hold),
            ]

    return made


# ---------- the cloth ----------

def cape_spot(rig: Rig, side: float, down: float, bite: float = 0.0) -> Vector:
    """side -1 to 1, down 0 to 1: gathered at the shoulders, open and folded at the hem."""
    wide = 0.205 + 0.125 * down ** 0.8
    fold = (0.010 + 0.030 * down) * math.sin(side * math.pi * 3.6 + 0.7 + 0.5 * down) + 0.012 * down * math.sin(side * 9.0 + 2.0)
    deep = 0.232 - 0.100 * side * side + 0.095 * down ** 1.3 + fold

    return Vector((side * wide + fold * 0.35, deep, rig.z(1.492 - 0.030 * side * side) - 0.93 * down * (1.0 - bite)))


def cape_hold(rig: Rig):
    lower = legs_follow(rig, 0.42)

    def hold(point: Vector, _row=None) -> dict:
        share = min(1.0, max(0.0, (rig.z(1.40) - point.z) / 0.46))
        made = {bone: value * share for bone, value in lower(point).items()}
        made["spine_03"] = made.get("spine_03", 0.0) + (1.0 - share) * (1.0 - 0.25 * share)
        made["spine_01"] = (1.0 - share) * 0.25 * share

        return made

    return hold


def cape(rig: Rig) -> list:
    columns, rows, hold = 27, 13, cape_hold(rig)
    sides = [-1.0 + 2.0 * step / (columns - 1) for step in range(columns)]
    # what the years tore: a jagged hem and three long rents
    bites = [0.05 + 0.10 * abs(math.sin(step * 2.3)) + 0.05 * abs(math.sin(step * 5.7)) + {6: 0.26, 7: 0.10, 15: 0.34, 16: 0.13, 22: 0.24}.get(step, 0.0) for step in range(columns)]
    outer = [[cape_spot(rig, side, row / (rows - 1), bite) for side, bite in zip(sides, bites)] for row in range(rows)]
    cloth = sheet(rig, "capa", outer, [[FRONT * 0.007] * columns for _ in outer], hold, CLOTH)
    made = [cloth]
    away = Vector((0.0, 0.013, 0.0))

    # the lozenge of the keep in brass thread
    corners = [(0.0, 0.17), (0.40, 0.385), (0.0, 0.60), (-0.40, 0.385)]
    for scale, thread in ((1.0, 0.010), (0.70, 0.006)):
        points = [(side * scale, 0.385 + (down - 0.385) * scale) for side, down in corners]

        for one, two in zip(points, points[1:] + points[:1]):
            path = [cape_spot(rig, one[0] + (two[0] - one[0]) * step / 12.0, one[1] + (two[1] - one[1]) * step / 12.0) + away for step in range(13)]
            made.append(blade(rig, "capa_losango", path, [thread] * 13, -FRONT, hold, RIM, 0.35))

    middle = [[cape_spot(rig, side * 0.15 * (1.0 - abs(level)), 0.385 + level * 0.082) + away for side in (-1.0, 0.0, 1.0)] for level in (-0.98, -0.5, 0.0, 0.5, 0.98)]
    made.append(sheet(rig, "capa_centro", middle, [[FRONT * 0.004] * 3 for _ in middle], hold, RIM))

    # the roll at the neck, and the brooches with the chain of the oath between them
    roll = [[cape_spot(rig, side, 0.0) + Vector((0.0, math.cos(turn) * 0.026, 0.006 + math.sin(turn) * 0.022)) for turn in (math.tau * step / 6.0 for step in range(6))] for side in sides[::2]]
    made.append(tube(rig, "capa_gola", roll, only("spine_03"), CLOTH, True))

    return made + chain(rig)


def chain(rig: Rig) -> list:
    made, hold = [], only("spine_03")
    ends = [Vector((sign * 0.150, -0.128, rig.z(1.462))) for sign in SIDES.values()]

    for spot in ends:
        made += disc(rig, "broche", spot, (FRONT + UP * 0.35).normalized(), 0.030, hold)

    for index in range(1, 13):
        share = index / 13.0
        spot = ends[0].lerp(ends[1], share)
        spot += UP * -0.075 * 4.0 * share * (1.0 - share) + FRONT * (0.018 + 0.086 * math.sin(math.pi * share))
        made.append(tube(rig, "corrente", ring_of(spot, 0.0125, 0.0036, 8, FRONT if index % 2 else (UP + FRONT * 0.4).normalized().cross(SIDE)), hold, RIM, True))

    return made


def tabard(rig: Rig, skirt) -> list:
    """The colours at the front, from the belt to the knees."""
    drawn, hold = rig.z, legs_follow(rig, 0.55)
    base = skirt.point(0.0, drawn(1.05)) + FRONT * 0.054
    columns, rows = 11, 10

    def spot(side: float, down: float, bite: float = 0.0) -> Vector:
        fold = (0.004 + 0.018 * down) * math.sin(side * 7.5 + 0.6)

        return base + SIDE * side * (0.098 + 0.030 * down) + FRONT * (0.085 * down + fold - 0.020 * side * side) - UP * 0.66 * down * (1.0 - bite)

    sides = [-1.0 + 2.0 * step / (columns - 1) for step in range(columns)]
    bites = [0.10 * abs(math.sin(step * 2.9 + 1.0)) + {3: 0.24, 8: 0.16}.get(step, 0.0) for step in range(columns)]
    outer = [[spot(side, row / (rows - 1), bite) for side, bite in zip(sides, bites)] for row in range(rows)]
    made = [sheet(rig, "tabardo", outer, [[-FRONT * 0.006] * columns for _ in outer], hold, CLOTH)]
    points = [(0.0, 0.22), (0.62, 0.42), (0.0, 0.62), (-0.62, 0.42)]

    for one, two in zip(points, points[1:] + points[:1]):
        path = [spot(one[0] + (two[0] - one[0]) * step / 4.0, one[1] + (two[1] - one[1]) * step / 4.0) + FRONT * 0.006 for step in range(5)]
        made.append(blade(rig, "tabardo_losango", path, [0.008] * 5, FRONT, hold, RIM, 0.35))

    return made


# ---------- the whole ----------

def warrior(rig: Rig, sleeves) -> list:
    trunk = tower(rig, TRUNK, 0.022)
    made = cuirass(rig, trunk) + great_helm(rig) + tassets(rig) + cape(rig) + tabard(rig, tower(rig, SKIRT))

    for side, sign in SIDES.items():
        arm = arm_of(rig, side, sized(ARM, 1.22))
        is_shield = side == "l"
        made += [
            sleeve(rig, arm, LEATHER),
            *pauldron(rig, side, ((0.30, 0.182, 0.128, -0.004), (0.55, 0.156, 0.096, 0.056), (0.80, 0.134, 0.074, 0.108), (0.95, 0.112, 0.052, 0.150)) if is_shield else ((0.30, 0.168, 0.118, 0.0), (0.60, 0.144, 0.090, 0.056), (0.90, 0.120, 0.064, 0.106))),
            *(band(rig, "brafoneira", arm.surface, ((low, 0.010), (low + 0.17, 0.016)), arm.hold, PLATE, columns=12, thick=0.005) for low in (0.52, 0.70)),
            cuff(rig, "cotoveleira", arm, ((0.955, 0.020), (1.02, 0.032), (1.12, 0.012))),
            leaf(rig, "cotovelo_disco", arm.surface, 150.0, 0.84, 1.20, 0.060, arm.hold, RIM, lift=(0.028, 0.028), keel=0.022, shape=SMOOTH, columns=5),
            cuff(rig, "bracal", arm, ((1.10, 0.006), (1.35, 0.006), (1.72, 0.008), (1.98, 0.028))),
            leaf(rig, "bracal_quilha", arm.surface, 90.0, 1.18, 1.92, 0.024, arm.hold, PLATE, lift=(0.012, 0.026), keel=0.012, shape=SHIELD, columns=3),
            cuff(rig, "bracal_tira", arm, ((1.36, 0.011), (1.43, 0.011)), LEATHER),
            cuff(rig, "bracal_aro", arm, ((1.90, 0.026), (1.99, 0.036)), RIM),
            *knuckles(rig, side, 0.050, 0.010),
        ]

        if is_shield:
            made += shoulder_wall(rig)

    return made + greaves(rig, sized(LEG, 1.16), 0.064, FOOT, 4) + [gloves(rig, sleeves)]


def shoulder_wall(rig: Rig) -> list:
    """The tall guard that stands on the shield shoulder, by the helm."""
    joint = rig.head("upperarm_l")
    hold = lambda _point: {"clavicle_l": 0.7, "upperarm_l": 0.3}
    spots = [joint + Vector((x, y, 0.0)) for x, y in ((-0.040, -0.110), (-0.010, -0.080), (0.004, -0.030), (0.006, 0.030), (-0.006, 0.085))]
    rows = [[spot + Vector((lean, 0.0, 0.085 + rise * (1.0 - 0.18 * abs(index - 2)))) for index, spot in enumerate(spots)] for lean, rise in ((0.0, 0.0), (-0.006, 0.085), (0.010, 0.150))]
    lip = [[point + SIDE * 0.004 for point in rows[2]], [point + Vector((0.006, 0.0, 0.016)) for point in rows[2]]]

    return [
        sheet(rig, "guarda_ombro", rows, [[SIDE * -0.008] * 5 for _ in rows], hold, PLATE),
        sheet(rig, "guarda_aro", lip, [[SIDE * -0.014] * 5] * 2, hold, RIM),
    ]


# ---------- the shield ----------

def oath_shield() -> None:
    """A heater a little hollow, held by the grip like the buckler (the board looks to +Z in the game)."""
    tall, high, half = 0.57, 0.335, 0.212
    outline = lambda down: half * (1.0 if down < 0.42 else math.sqrt(max(0.0, 1.0 - ((down - 0.42) / 0.58) ** 2)) ** 0.92)
    curve = lambda across, down: 0.100 - 0.062 * (across / half) ** 2 - 0.020 * (down - 0.4) ** 2
    objects = []
    downs = [0.0, 0.10, 0.20, 0.30, 0.42, 0.54, 0.65, 0.75, 0.84, 0.91, 0.96, 0.988, 1.0]

    def place(across: float, down: float, lift: float = 0.0) -> tuple:
        # Blender (x, -z, y) of the game's axes
        return (across, -(curve(across, down) + lift), high - tall * down)

    def add(name: str, points: list, faces: list, material: str, uvs: list) -> None:
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(points, [], faces)
        layer = mesh.uv_layers.new(name="UVMap")

        for loop in mesh.loops:
            layer.data[loop.index].uv = uvs[loop.vertex_index]

        mesh.materials.append(apparel.material(material))
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
        mesh.update()
        made = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(made)
        objects.append(made)

    grid = [[(max(outline(down), 0.002) * (-1.0 + step / 6.0), down) for step in range(13)] for down in downs]
    spots = [spot for row in grid for spot in row]
    face = [(row * 13 + step, (row + 1) * 13 + step, (row + 1) * 13 + step + 1, row * 13 + step + 1) for row in range(len(downs) - 1) for step in range(12)]
    uvs = [(0.5 + across / half * 0.5, 1.0 - down) for across, down in spots]
    add("frente", [place(*spot) for spot in spots], face, "M_ShieldFace", uvs)
    add("verso", [place(across, down, -0.016) for across, down in spots], [tuple(reversed(one)) for one in face], LEATHER, [(across / 0.3, down * 2.0) for across, down in spots])

    # an iron lip that wraps the edge, rivets on it, two straps and a boss
    edge = [(across, 0.0) for across in [outline(0.0) * (-1.0 + step / 5.0) for step in range(10)]] + [(outline(down), down) for down in downs[:-1]] + [(0.0, 1.0)] + [(-outline(down), down) for down in reversed(downs[1:-1])]
    count, points = len(edge), []

    for across, down in edge:
        inward = Vector((-across, 0.40 - down)).normalized()
        for reach, lift in ((-0.006, -0.020), (-0.012, 0.0), (-0.004, 0.012), (0.016, 0.011), (0.022, 0.0)):
            points.append(place(across + inward.x * reach, down + inward.y * reach / tall, lift))

    add("aro", points, [(index * 5 + step, index * 5 + step + 1, ((index + 1) % count) * 5 + step + 1, ((index + 1) % count) * 5 + step) for index in range(count) for step in range(4)], RIM, [((index // 5) * 0.08, (index % 5) * 0.03) for index in range(len(points))])

    def bead(across: float, down: float, size: float, tip: float, material: str, sides: int = 6) -> None:
        rings = [[place(across + math.cos(math.tau * step / sides) * size * wide, down + math.sin(math.tau * step / sides) * size * wide / tall, lift) for step in range(sides)] for wide, lift in ((1.0, 0.0), (0.92, tip * 0.45), (0.55, tip * 0.8), (0.05, tip))]
        flat = [spot for ring in rings for spot in ring]
        add("rebite", flat, [(row * sides + step, (row + 1) * sides + step, (row + 1) * sides + (step + 1) % sides, row * sides + (step + 1) % sides) for row in range(3) for step in range(sides)], material, [(spot[0] * 1.6, spot[2] * 1.6) for spot in flat])

    for across, down in edge[::2]:
        inward = Vector((-across, 0.40 - down)).normalized()
        bead(across + inward.x * 0.007, down + inward.y * 0.007 / tall, 0.0085, 0.021, PLATE)

    for down in (0.17, 0.70):
        wide = outline(down) * 0.93
        strap = [(across, down + shift) for shift in (-0.026, 0.026) for across in [wide * (-1.0 + step / 5.0) for step in range(11)]]
        add("cinta", [place(*spot, 0.006) for spot in strap], [(step, step + 11, step + 12, step + 1) for step in range(10)], PLATE, [(spot[0] / 0.6, spot[1]) for spot in strap])

        for across in (-0.75, -0.38, 0.38, 0.75):
            bead(wide * across, down, 0.011, 0.018, RIM)

    bead(0.0, 0.44, 0.062, 0.050, PLATE, 16)
    bead(0.0, 0.44, 0.026, 0.074, RIM, 8)
    bpy.ops.object.select_all(action="DESELECT")

    for made in objects:
        made.select_set(True)

    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    objects[0].name = "escudo_do_juramento"
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.set_sharpness_by_angle(angle=math.radians(38.0))
    bpy.ops.object.mode_set(mode="OBJECT")
    marks = [bpy.data.objects.new(name, None) for name in ("grip_main", "board_back", "face_center")]
    marks[1].location, marks[2].location = (0.0, -0.075, 0.0), (0.0, -0.17, 0.0)

    for mark in marks:
        bpy.context.scene.collection.objects.link(mark)
        mark.select_set(True)

    print(f"BUILT escudo_do_juramento: {sum(len(polygon.vertices) - 2 for polygon in objects[0].data.polygons)} triangles")
    bpy.ops.export_scene.gltf(filepath=str(BOARD), export_format="GLB", use_selection=True, export_yup=True, export_vertex_color="NONE")
    maps = armor_maps.smaller(armor_maps.iron())
    armor_maps.dress(BOARD, {"M_ShieldFace": (armor_maps.painted_board(), 1.0), PLATE: (maps, 0.7), RIM: (maps, 0.5), LEATHER: (armor_maps.smaller(armor_maps.hide()), 0.6)})


# ---------- finish and export ----------

def dye() -> None:
    apparel.CLOTH.update({
        PLATE: (IRON, 1.0, 0.86), RIM: (BRASS, 0.95, 0.85), CLOTH: (WOOL, 1.0, 0.0), LEATHER: (HIDE, 1.0, 0.0),
        VOID: ((0.002, 0.002, 0.003), 1.0, 0.0), EYES: ((0.08, 0.32, 1.0), 0.5, 0.0), "M_ShieldFace": ((1.0, 1.0, 1.0), 1.0, 1.0),
    })


def dent(piece) -> None:
    """Shallow dents where a slow noise peaks, on the iron only."""
    if piece.data.materials[0].name != PLATE:
        return

    points = [vertex.co for vertex in piece.data.vertices]
    middle = sum(points, Vector()) / len(points)

    for vertex in piece.data.vertices:
        vertex.co += (middle - vertex.co).normalized() * max(0.0, noise.noise(vertex.co * 11.0) - 0.25) * DENT_DEPTH


def wear(shell) -> None:
    """Vertex colour (times the maps): dull iron, bright edges, soot low on the plates; the cloth fades to its hem."""
    mesh = shell.data
    colors = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    uses, kind = {}, {}
    place = [tuple(round(value, 4) for value in vertex.co) for vertex in mesh.vertices]

    for polygon in mesh.polygons:
        name = shell.material_slots[polygon.material_index].name

        for index in polygon.vertices:
            kind[index] = name

        for key in polygon.edge_keys:
            key = tuple(sorted(place[index] for index in key))
            uses[key] = uses.get(key, 0) + 1

    # By place, not by index: the sharp corners have their vertices split, and every one looked like a rim.
    rims = {spot for key, count in uses.items() if count == 1 for spot in key}
    on_edge = {vertex.index for vertex in mesh.vertices if place[vertex.index] in rims}

    for vertex in mesh.vertices:
        name = kind.get(vertex.index, VOID)
        spot = shell.matrix_world @ vertex.co
        color = (1.0, 1.0, 1.0)

        if name in (PLATE, RIM):
            tone = (0.92 if vertex.index in on_edge else 0.62) + 0.14 * noise.noise(spot * 9.0) - 0.10 * max(0.0, 0.5 - spot.z)
            color = (tone, tone * (0.985 if name == PLATE else 0.96), tone * (0.97 if name == PLATE else 0.90))
        elif name in (CLOTH, LEATHER):
            shade = 0.60 + 0.40 * min(1.0, max(0.0, (spot.z - 0.35) / 1.0)) + 0.18 * noise.noise(spot * 11.0)
            color = (shade, shade * 0.95, shade * 0.90)

        colors.data[vertex.index].color = (*(min(1.0, max(0.05, value)) for value in color), 1.0)

    mesh.color_attributes.active_color = colors
    mesh.color_attributes.render_color_index = 0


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


def build() -> tuple:
    armature, meshes = apparel.load_body("Male")
    pieces = warrior(Rig(armature), apparel.part(meshes, "Male", "Arms"))

    for obj in meshes.values():
        bpy.data.objects.remove(obj, do_unlink=True)

    for piece in pieces:
        dent(piece)

        for layers in (piece.data.uv_layers, piece.data.color_attributes):
            for layer in list(layers):
                layers.remove(layer)

    with bpy.context.temp_override(active_object=pieces[0], selected_editable_objects=pieces):
        bpy.ops.object.join()

    shell = pieces[0]
    shell.name = "LivingArmor"
    unwrap(shell)
    wear(shell)
    glow = bpy.data.materials[EYES].node_tree.nodes["Principled BSDF"]
    glow.inputs["Emission Color"].default_value = (*apparel.CLOTH[EYES][0], 1.0)
    glow.inputs["Emission Strength"].default_value = EYE_GLOW
    bpy.data.materials[VOID].node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0.0
    triangles = sum(len(polygon.vertices) - 2 for polygon in shell.data.polygons)
    print(f"BUILT living_armor_warrior: {triangles} triangles, {len(shell.data.vertices)} vertices, {len(shell.material_slots)} materials")

    return armature, shell


def export(armature, shell) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    shell.select_set(True)
    armature.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(BODY), export_format="GLB", use_selection=True, export_skins=True, export_animations=False, export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False,
    )
    maps = armor_maps.iron()
    armor_maps.dress(BODY, {PLATE: (maps, 0.75), RIM: (maps, 0.45), CLOTH: (armor_maps.damask(), 0.8), LEATHER: (armor_maps.smaller(armor_maps.hide()), 0.7)})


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
    shown = next((Path(word.split("=", 1)[1]) for word in sys.argv if word.startswith("--preview=")), None)
    dye()
    skeleton, body = build()

    if "--no-export" not in sys.argv:
        export(skeleton, body)

    if shown:
        preview("warrior", shown)

    if "--no-export" not in sys.argv:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        oath_shield()
