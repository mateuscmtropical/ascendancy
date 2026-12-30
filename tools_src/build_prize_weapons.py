"""The weapons only the bosses of floor 1 give (features/floor/boss_prizes.gd), one model each, so the prize
looks like what its owner fought with and not like the shop's: Grashnak's cleaver with a crown around its
neck, the sword the slime ate, the guardian's spear with its reef, Varric's sword with its sealed papers,
the alpha's fang, the club with half a tusk in it and the foreman's sledge. The knight's own sword is made
by build_boss_knight.py.

Same rules as the starter weapons (build_starter_weapons.py, where the shapes, the export and the painted
texture come from): the grip at the origin, the length along +Z, the edge to +X, the flat to -Y, and the
markers grip_main, grip_off, blade_base and blade_tip where the shop's weapon of that kind has them, so
every clip and the reach stay right.

Every weapon needs one material that is never tinted (glow()): the join leads with it, because Godot's
import drops the vertex colours of the first surface (build_town_houses.untinted_first).

Usage:
  blender -b --factory-startup -P tools_src/build_prize_weapons.py [-- name...]
"""

import math
import random
import sys
import tempfile
from pathlib import Path

from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

import build_more_weapons as shop  # noqa: E402
import build_starter_weapons as base  # noqa: E402
import build_town_houses as town  # noqa: E402
from shop_props_arms import gem, hull  # noqa: E402
from shop_props_common import lathe, ring  # noqa: E402

FLAT = Matrix.Identity(4)
GOLD, BRASS, SILVER = "D9A93F", "B08A46", "C9CEDA"
IVORY, IVORY_OLD = "E9DEC3", "B79E74"
BLACK_IRON, BLACK_EDGE = "4B4A57", "AEB4C2"
GLOW = "prize_glow"  # one own material a weapon, with its colour


def glow(b: town.Builder, name: str, colour: str, strength: float, roughness: float = 0.25) -> None:
    """The weapon's own plain material, lit when strength is above zero."""
    b.materials[GLOW] = town.plain_material(name, town.srgb(colour), roughness, 0.0, strength)


def smooth(piece) -> None:
    base.SMOOTH_PIECES.append(piece)


def plate(b: town.Builder, outline: list, thick: float, tint: str, material: str = "metal") -> None:
    """A flat plate: the outline (x, z), thick to both sides in Y."""
    base.loft(b, [[(x, y, z) for x, z in outline] for y in (-thick, thick)], material, tint)


def bevel(b: town.Builder, pairs: list, thick: float, tint: str, material: str = "metal") -> None:
    """A ground edge: from each (inner, outer) pair of (x, z), full thickness inside down to nothing outside."""
    rings = [[(inner[0], -thick, inner[1]), (outer[0], 0.0, outer[1]), (inner[0], thick, inner[1])] for inner, outer in pairs]

    base.loft(b, rings, material, tint)


def spike(b: town.Builder, root: tuple, tip: tuple, wide: float, tint: str, material: str = "metal", sides: int = 6) -> None:
    """A straight cone from root to tip."""
    way = Vector(tip) - Vector(root)
    frame = Matrix.Translation(root) @ way.to_track_quat("Z", "Y").to_matrix().to_4x4()

    smooth(lathe(b, [(wide, 0.0), (wide * 0.62, way.length * 0.5), (0.0004, way.length)], sides, material, tint, frame))


def horn(b: town.Builder, spots: list, tint_root: str, sides: int = 8) -> None:
    """A curved horn or tusk through the spots (point, radius); the last third in the weapon's own material."""
    rings = []

    for index, (spot, radius) in enumerate(spots):
        before = Vector(spots[max(index - 1, 0)][0])
        after = Vector(spots[min(index + 1, len(spots) - 1)][0])
        turn = (after - before).to_track_quat("Z", "Y").to_matrix()
        rings.append([
            tuple(Vector(spot) + turn @ Vector((radius * math.cos(angle), radius * math.sin(angle), 0.0)))
            for angle in (math.tau * side / sides for side in range(sides))
        ])

    split = len(rings) * 2 // 3
    base.loft(b, rings[:split + 1], "paint", tint_root, smooth=True)
    base.loft(b, rings[split:], GLOW, base.NO_TINT, smooth=True)


def drop(b: town.Builder, centre: tuple, radius: float, stretch: float, material: str, tint: str) -> None:
    """A hanging drop or a bead: round, `stretch` times longer upward."""
    steps = [(math.sin(math.pi * step / 8), -math.cos(math.pi * step / 8)) for step in range(9)]
    profile = [(max(radius * r, 0.0003), radius * h * (stretch if h > 0.0 else 1.0)) for r, h in steps]

    smooth(lathe(b, profile, 10, material, tint, Matrix.Translation(centre)))


def leather(b: town.Builder, low: float, high: float, radius: float, turns: int, tint: str = base.NO_TINT) -> None:
    """The grip in turns of leather, tinted."""
    rows = [(0.0, low), (radius, low)]

    for turn in range(turns):
        middle = low + (high - low) * (turn + 0.5) / turns
        rows += [(radius, middle - 0.005), (radius * 1.14, middle), (radius, middle + 0.005)]

    smooth(lathe(b, rows + [(radius, high), (0.0, high)], 12, "madeira", tint, FLAT, uv=base.band_uv("couro")))


def cloth(b: town.Builder, spots: list, wide: float, tint: str, side: float) -> None:
    """A strip of cloth or paper hanging in the XZ plane at Y = side, through the (x, y, z) spots."""
    rings = []

    for x, y, z in spots:
        rings.append([(x - wide, side + y - 0.0011, z), (x + wide, side + y - 0.0011, z), (x + wide, side + y + 0.0011, z), (x - wide, side + y + 0.0011, z)])

    base.loft(b, rings, "paint", tint)


# ---------- Crownsplitter: the king's cleaver ----------

def king_cleaver(b: town.Builder) -> dict:
    dice = random.Random(5)
    glow(b, "M_PrizeRuby", "C0242C", 0.35, 0.1)
    low, neck = -shop.AXE_MAIN, 0.225
    haft = [(low, 0.018, 0.0, 0.0), (low + 0.02, 0.021, 0.0, 0.0)] + [
        (z, 0.018, dice.uniform(-0.001, 0.001), dice.uniform(-0.001, 0.001)) for z in (-0.05, 0.05, 0.13)
    ] + [(neck, 0.022, 0.0, 0.0), (neck + 0.07, 0.024, 0.0, 0.0)]

    base.loft(b, base.round_rings(haft, 12), "madeira", "B79A88", base.band_uv("carvalho"), smooth=True)
    leather(b, low + 0.03, 0.09, 0.0205, 7, "D0B0A4")
    drop(b, (0.0, 0.0, low - 0.012), 0.027, 1.0, "metal", BRASS)
    # a butcher's blade grown to an axe: thick back with a bite out of it, the belly heavy to the tip
    plate(b, [(-0.036, 0.215), (-0.040, 0.40), (-0.012, 0.425), (-0.034, 0.452), (-0.046, 0.555), (0.020, 0.578), (0.118, 0.560), (0.130, 0.48), (0.108, 0.36), (0.066, 0.262), (0.030, 0.215)],
          0.0105, BLACK_IRON)
    bevel(b, [((0.026, 0.216), (0.044, 0.196)), ((0.064, 0.264), (0.100, 0.250)), ((0.088, 0.312), (0.121, 0.305)), ((0.0885, 0.318), (0.108, 0.316)), ((0.093, 0.326), (0.130, 0.324)),
              ((0.108, 0.36), (0.147, 0.355)), ((0.123, 0.43), (0.166, 0.432)), ((0.129, 0.48), (0.172, 0.492)), ((0.127, 0.525), (0.166, 0.552)), ((0.117, 0.560), (0.150, 0.592))],
          0.0104, BLACK_EDGE)
    bevel(b, [((0.117, 0.559), (0.150, 0.592)), ((0.020, 0.577), (0.022, 0.592)), ((-0.045, 0.554), (-0.052, 0.562))], 0.0104, BLACK_EDGE)

    for z in (0.27, 0.35):  # the bolts that hold the blade to the haft
        for side in (-1.0, 1.0):
            gem(b, FLAT, (0.004, side * 0.0215, z), 0.0125, "metal", BRASS, (1.0, 0.8, 1.0))

    # what it is named for: somebody's crown, split and hammered around the neck
    crown = Matrix.Translation((0.0, 0.0, 0.178)) @ Matrix.Rotation(math.radians(9.0), 4, "Y")
    smooth(lathe(b, [(0.0255, -0.014), (0.0315, -0.014), (0.0335, 0.0), (0.0315, 0.016), (0.0255, 0.016)], 16, "metal", GOLD, crown, closed=True))

    for index in range(7):
        around = math.tau * (index + 0.5) / 7
        reach = 0.030 if index != 2 else 0.012  # one point is gone
        root = crown @ Vector((0.0295 * math.cos(around), 0.0295 * math.sin(around), 0.014))
        tip = crown @ Vector((0.040 * math.cos(around), 0.040 * math.sin(around), 0.014 + reach))
        spike(b, tuple(root), tuple(tip), 0.0085, GOLD, sides=5)

        if index % 2 == 0:
            gem(b, crown, (0.0335 * math.cos(around), 0.0335 * math.sin(around), 0.0), 0.0066, GLOW, base.NO_TINT)

    return {"grip_main": (0.0, 0.0, 0.0), "grip_off": (0.0, 0.0, shop.AXE_OFF - shop.AXE_MAIN), "blade_base": (0.0, 0.0, 0.46 - 0.12), "blade_tip": (0.0, 0.0, 0.67 - 0.12)}


# ---------- Mireglass: what the slime left of a sword ----------

def slime_sword(b: town.Builder) -> dict:
    glow(b, "M_PrizeMire", "6FB05E", 0.16, 0.06)
    low, length = base.GUARD_TOP, base.SWORD_BLADE
    # share of the blade, half width left and right of the steel, then of the glass edge
    rows = [
        (0.0, 0.020, 0.021, 0.034, 0.035), (0.07, 0.019, 0.018, 0.033, 0.031), (0.12, 0.011, 0.017, 0.026, 0.032), (0.17, 0.017, 0.018, 0.034, 0.033),
        (0.26, 0.018, 0.010, 0.033, 0.024), (0.31, 0.017, 0.007, 0.032, 0.020), (0.37, 0.016, 0.016, 0.031, 0.033), (0.47, 0.009, 0.017, 0.024, 0.032),
        (0.52, 0.006, 0.016, 0.019, 0.031), (0.58, 0.014, 0.014, 0.030, 0.029), (0.70, 0.013, 0.006, 0.027, 0.018), (0.76, 0.011, 0.011, 0.025, 0.026),
        (0.86, 0.006, 0.007, 0.017, 0.018), (0.94, 0.003, 0.003, 0.008, 0.009), (1.0, 0.0, 0.0, 0.0, 0.0),
    ]
    core, right, left = [], [], []

    for share, steel_left, steel_right, edge_left, edge_right in rows:
        z, thick = low + share * length, 0.0052 - 0.002 * share

        if edge_left <= 0.0:
            core.append([(0.0, 0.0, z)])
            right.append([(0.0, 0.0, z)])
            left.append([(0.0, 0.0, z)])
            continue

        core.append([(steel_right, -thick, z), (0.0, -thick * 0.6, z), (-steel_left, -thick, z), (-steel_left, thick, z), (0.0, thick * 0.6, z), (steel_right, thick, z)])
        right.append([(steel_right, -thick * 0.9, z), (edge_right, 0.0, z), (steel_right, thick * 0.9, z)])
        left.append([(-steel_left, thick * 0.9, z), (-edge_left, 0.0, z), (-steel_left, -thick * 0.9, z)])

    base.loft(b, core, "metal", "5C7468")
    base.loft(b, right, GLOW, base.NO_TINT)
    base.loft(b, left, GLOW, base.NO_TINT)

    # the guard: one arm whole, the other eaten to a stump and dripping
    base.bar(b, [(-0.104, 0.071, 0.012, 0.008), (-0.07, 0.072, 0.0095, 0.008), (-0.03, 0.072, 0.0095, 0.0105), (0.0, 0.072, 0.012, 0.013), (0.03, 0.072, 0.0085, 0.009), (0.052, 0.069, 0.005, 0.005), (0.060, 0.066, 0.002, 0.002)], "566A60")
    drop(b, (0.056, 0.0, 0.056), 0.0105, 1.9, GLOW, base.NO_TINT)
    drop(b, (0.040, 0.004, 0.060), 0.006, 1.8, GLOW, base.NO_TINT)
    drop(b, (-0.098, 0.0, 0.055), 0.006, 2.0, GLOW, base.NO_TINT)
    leather(b, base.GRIP_BOTTOM, base.GRIP_HALF, 0.0165, 7, "7E9A80")
    # the pommel: a bead of slime in four iron claws
    drop(b, (0.0, 0.0, base.POMMEL_Z), 0.024, 1.0, GLOW, base.NO_TINT)

    for index in range(4):
        around = math.tau * (index + 0.5) / 4
        points = [(0.012, base.GRIP_BOTTOM + 0.004, 0.006), (0.024, base.POMMEL_Z + 0.013, 0.005), (0.0265, base.POMMEL_Z - 0.003, 0.004), (0.017, base.POMMEL_Z - 0.021, 0.0008)]
        horn_rings = []

        for reach, z, half in points:
            out = Vector((math.cos(around), math.sin(around), 0.0))
            across = Vector((-out.y, out.x, 0.0))
            middle = out * reach + Vector((0.0, 0.0, z))
            horn_rings.append([tuple(middle + across * half), tuple(middle + out * 0.005), tuple(middle - across * half), tuple(middle - out * 0.002)])

        base.loft(b, horn_rings, "metal", "566A60")

    return {"grip_main": (0.0, 0.0, 0.0), "grip_off": (0.0, 0.0, base.OFF_HAND_Z), "blade_base": (0.0, 0.0, low), "blade_tip": (0.0, 0.0, low + length)}


# ---------- Tidewarden: the guardian's spear ----------

VERDIGRIS, WET_BRONZE, FOAM = "5E9C92", "7C6F4C", "D3EEE4"


def coral(b: town.Builder, root: tuple, way: tuple, length: float, dice: random.Random, depth: int = 0) -> None:
    here, heading = Vector(root), Vector(way).normalized()
    tip = here + heading * length
    spike(b, tuple(here), tuple(tip), 0.0062 - 0.0014 * depth, "D9694F" if depth == 0 else "EE9A7C", "paint", 5 - min(depth, 1))

    if depth < 2:
        for share in (0.45, 0.72):
            bend = heading + Vector((dice.uniform(-0.8, 0.8), dice.uniform(-0.8, 0.8), dice.uniform(0.0, 0.7)))
            coral(b, tuple(here + heading * length * share), tuple(bend), length * 0.55, dice, depth + 1)


def tide_spear(b: town.Builder) -> dict:
    dice = random.Random(17)
    glow(b, "M_PrizeTide", "63E6E0", 1.6, 0.2)
    foot, top = -base.SPEAR_MAIN, base.SOCKET_TOP - base.SPEAR_MAIN
    shaft = [(foot + 0.06, 0.0185, 0.0, 0.0)] + [(foot + s, 0.0195 - 0.0025 * s / 1.66, dice.uniform(-0.0012, 0.0012), dice.uniform(-0.0012, 0.0012)) for s in (0.3, 0.6, 0.9, 1.2, 1.5, 1.70)]

    base.loft(b, base.round_rings(shaft, 12), "madeira", "6FA9B4", base.band_uv("freixo"), smooth=True)
    leather(b, -0.11, 0.11, 0.0195, 6, "7FA3A6")
    leather(b, base.SPEAR_OFF - base.SPEAR_MAIN - 0.07, base.SPEAR_OFF - base.SPEAR_MAIN + 0.07, 0.0205, 4, "7FA3A6")
    # the foot: a pearl in a bronze cup
    smooth(lathe(b, [(0.0, foot + 0.02), (0.012, foot + 0.02), (0.024, foot + 0.045), (0.022, foot + 0.075), (0.019, foot + 0.08)], 12, "metal", WET_BRONZE, FLAT))
    drop(b, (0.0, 0.0, foot + 0.018), 0.018, 1.0, "metal", "EDE6F0")

    for z, wide in ((0.42, 0.0215), (0.68, 0.0210)):  # bronze rings on the shaft
        smooth(lathe(b, [(0.0165, z - 0.018), (wide, z - 0.014), (wide + 0.003, z), (wide, z + 0.014), (0.0165, z + 0.018)], 12, "metal", VERDIGRIS, FLAT, closed=True))

    smooth(lathe(b, [(0.018, top - 0.17), (0.0255, top - 0.165), (0.022, top - 0.145), (0.0215, top - 0.05), (0.028, top - 0.036), (0.028, top - 0.018), (0.016, top)], 14, "metal", WET_BRONZE, FLAT))
    # the head: a long leaf over two waves that break outward
    leaf = [(0.0, 0.013, 0.0052), (0.10, 0.030, 0.0050), (0.22, 0.043, 0.0048), (0.36, 0.045, 0.0046), (0.52, 0.036, 0.0043), (0.70, 0.024, 0.0040), (0.86, 0.012, 0.0034), (1.0, 0.0, 0.0)]
    core, right, left = [], [], []

    for share, half, thick in leaf:
        z = top - 0.01 + share * (base.SPEAR_HEAD + 0.01)

        if half <= 0.0:
            for rows in (core, right, left):
                rows.append([(0.0, 0.0, z)])
            continue

        inner = half * 0.58
        core.append([(inner, -thick, z), (0.0, -thick * 1.5, z), (-inner, -thick, z), (-inner, thick, z), (0.0, thick * 1.5, z), (inner, thick, z)])
        right.append([(inner, -thick, z), (half, 0.0, z), (inner, thick, z)])
        left.append([(-inner, thick, z), (-half, 0.0, z), (-inner, -thick, z)])

    base.loft(b, core, "metal", VERDIGRIS)
    base.loft(b, right, "metal", FOAM)
    base.loft(b, left, "metal", FOAM)

    for side in (-1.0, 1.0):  # the light down the middle of the leaf, on both faces
        rows = [(top + 0.012, 0.0025), (top + 0.05, 0.0075), (top + 0.12, 0.0055), (top + 0.20, 0.0014)]
        base.loft(b, [[(-half, side * 0.0066, z), (0.0, side * 0.0092, z), (half, side * 0.0066, z)] for z, half in rows], GLOW, base.NO_TINT)

    for way in (-1.0, 1.0):
        pairs = [((0.018, -0.030), (0.020, -0.052)), ((0.046, -0.018), (0.056, -0.040)), ((0.070, 0.008), (0.088, -0.006)), ((0.078, 0.040), (0.101, 0.040)), ((0.069, 0.066), (0.086, 0.082)), ((0.052, 0.074), (0.056, 0.092)), ((0.046, 0.067), (0.041, 0.074))]
        bevel(b, [((way * inner[0], top + inner[1]), (way * outer[0], top + outer[1])) for inner, outer in pairs], 0.0062, FOAM)
        inside = [((0.018, -0.030), (0.016, -0.012)), ((0.046, -0.018), (0.036, -0.002)), ((0.070, 0.008), (0.054, 0.016)), ((0.078, 0.040), (0.062, 0.040)), ((0.069, 0.066), (0.058, 0.058)), ((0.052, 0.074), (0.050, 0.064))]
        bevel(b, [((way * inner[0], top + inner[1]), (way * outer[0], top + outer[1])) for inner, outer in inside], 0.0062, VERDIGRIS)

    # the years on the lake's bed
    for angle, height, length in ((0.9, top - 0.13, 0.075), (2.5, top - 0.11, 0.055), (4.3, top - 0.145, 0.085), (5.6, 0.425, 0.05)):
        out = Vector((math.cos(angle), math.sin(angle), 0.0))
        coral(b, tuple(out * 0.021 + Vector((0.0, 0.0, height))), (out.x, out.y, 0.75), length, dice)

    for _index in range(9):
        angle, z = dice.uniform(0.0, math.tau), dice.choice((0.40, 0.67, top - 0.16, top - 0.05)) + dice.uniform(-0.03, 0.03)
        out, size = Vector((math.cos(angle), math.sin(angle), 0.0)), dice.uniform(0.005, 0.0085)
        root = out * 0.019 + Vector((0.0, 0.0, z))
        frame = Matrix.Translation(root) @ out.to_track_quat("Z", "Y").to_matrix().to_4x4()
        smooth(lathe(b, [(size, 0.0), (size * 0.75, size * 0.9), (size * 0.4, size * 1.1), (size * 0.3, size * 0.5)], 5, "paint", "D5D2C2", frame))

    return {"grip_main": (0.0, 0.0, 0.0), "grip_off": (0.0, 0.0, base.SPEAR_OFF - base.SPEAR_MAIN), "blade_base": (0.0, 0.0, top), "blade_tip": (0.0, 0.0, top + base.SPEAR_HEAD)}


# ---------- Captain's Warrant: Varric's sword ----------

def captain_sword(b: town.Builder) -> dict:
    half = 0.085
    low, length = half + 0.026, 0.86
    glow(b, "M_PrizeSeal", "9E1F27", 0.0, 0.35)
    stations = [(0.0, 0.028, 0.028, 0.0058, 1.0), (0.10, 0.027, 0.027, 0.0056, 1.0), (0.104, 0.036, 0.036, 0.0055, 0.45), (0.3, 0.034, 0.034, 0.0053, 0.45), (0.6, 0.030, 0.030, 0.005, 0.5), (0.80, 0.0255, 0.0255, 0.0046, 0.7), (0.92, 0.015, 0.015, 0.004, 0.95), (1.0, 0.0, 0.0, 0.0, 1.0)]
    # an S: one arm of the guard goes up to catch, the other down over the knuckles
    guard = [(-0.142, half - 0.030, 0.013, 0.010), (-0.128, half - 0.016, 0.011, 0.009), (-0.095, half + 0.004, 0.0095, 0.009), (-0.04, half + 0.012, 0.0105, 0.012), (0.0, half + 0.013, 0.014, 0.0155),
             (0.04, half + 0.014, 0.0105, 0.012), (0.095, half + 0.022, 0.0095, 0.009), (0.128, half + 0.042, 0.011, 0.009), (0.142, half + 0.056, 0.013, 0.010)]

    base.blade(b, [(low + share * length, *rest) for share, *rest in stations])
    base.bar(b, guard, BRASS)
    drop(b, (-0.144, 0.0, half - 0.040), 0.0135, 1.0, "metal", GOLD)
    drop(b, (0.144, 0.0, half + 0.066), 0.0135, 1.0, "metal", GOLD)
    leather(b, -half, half, 0.0172, 8, "D0605A")

    for z in (-half + 0.004, half - 0.004):
        ring(b, (0.0, 0.0, z), 0.0175, 0.0035, "metal", GOLD, FLAT, 14, 6)

    # the pommel is a stolen seal: a thick coin with a raised rim and a star
    disc = base.wheel_frame((0.0, 0.0, -half - 0.036), "+Y")
    smooth(lathe(b, [(0.0, -0.007), (0.026, -0.007), (0.028, -0.011), (0.036, -0.011), (0.039, 0.0), (0.036, 0.011), (0.028, 0.011), (0.026, 0.007), (0.0, 0.007)], 20, "metal", GOLD, disc))

    for side in (-1.0, 1.0):
        star = []

        for index in range(10):
            reach = 0.019 if index % 2 == 0 else 0.008
            star.append((reach * math.sin(math.tau * index / 10), -half - 0.036 + reach * math.cos(math.tau * index / 10)))

        base.loft(b, [[(x, side * 0.0065, z) for x, z in star], [(x * 0.5, side * 0.0105, z * 0.5 + (-half - 0.036) * 0.5) for x, z in star]], GLOW, base.NO_TINT)

    # the warrant: a folded paper bound to the base of the blade by a red ribbon and its wax
    for side in (-1.0, 1.0):
        cloth(b, [(0.0, 0.0, low + 0.012), (0.002, side * 0.0015, low + 0.05), (-0.001, 0.0, low + 0.078)], 0.0215, "E6D8B4", side * 0.0085)

        for index in range(3):
            line = low + 0.026 + 0.013 * index
            cloth(b, [(0.0, 0.0, line), (0.0, 0.0, line + 0.003)], 0.014, "6A5642", side * 0.0104)

        wax = Matrix.Translation((0.006, side * 0.0095, low + 0.018)) @ Matrix.Rotation(-side * math.pi / 2.0, 4, "X")
        smooth(lathe(b, [(0.0135, 0.0), (0.0145, 0.003), (0.012, 0.0055), (0.009, 0.004), (0.0, 0.004)], 11, GLOW, base.NO_TINT, wax))

    base.loft(b, [[(x * 1.18, y, z) for x, y in ((0.024, -0.0112), (-0.024, -0.0112), (-0.027, 0.0), (-0.024, 0.0112), (0.024, 0.0112), (0.027, 0.0))] for z in (low + 0.055, low + 0.064)], "paint", "A81F26")
    cloth(b, [(0.026, 0.0, low + 0.060), (0.036, 0.004, low + 0.03), (0.031, 0.009, low - 0.015), (0.040, 0.006, low - 0.055)], 0.0062, "A81F26", 0.012)
    cloth(b, [(0.024, 0.0, low + 0.060), (0.024, -0.004, low + 0.02), (0.033, -0.008, low - 0.02), (0.027, -0.004, low - 0.038)], 0.0062, "C2323A", -0.013)

    return {"grip_main": (0.0, 0.0, 0.0), "grip_off": (0.0, 0.0, -half), "blade_base": (0.0, 0.0, low), "blade_tip": (0.0, 0.0, low + length)}


# ---------- Alpha's Fang ----------

def wolf_fang(b: town.Builder) -> dict:
    glow(b, "M_PrizeFrost", "A9E6FF", 1.1, 0.12)
    half = 0.045
    low, length = half + 0.02, 0.27
    rows, split = [], 6

    for step in range(12):  # a fang bows forward and comes back to the point
        share = step / 11.0
        wide = 0.0245 * (1.0 - share ** 1.9) * (1.0 + 0.10 * math.sin(math.pi * share)) + 0.0002
        thick = 0.0125 * (1.0 - share ** 1.6) + 0.0002
        lean = 0.030 * math.sin(math.pi * share * 0.92) - 0.014 * share
        z = low - 0.004 + share * (length + 0.004)
        rows.append([(lean + wide, 0.0, z), (lean + wide * 0.45, -thick * 0.72, z), (lean - wide * 0.35, -thick, z), (lean - wide, -thick * 0.45, z), (lean - wide, thick * 0.45, z), (lean - wide * 0.35, thick, z), (lean + wide * 0.45, thick * 0.72, z)])

    base.loft(b, rows[:4], "paint", IVORY_OLD, smooth=True)
    base.loft(b, rows[3:split + 1], "paint", IVORY, smooth=True)
    base.loft(b, rows[split:split + 2], "paint", "CFE6EC", smooth=True)
    base.loft(b, rows[split + 1:], GLOW, base.NO_TINT, smooth=True)

    for index, (share, side, size) in enumerate(((0.34, 1.0, 0.030), (0.46, -1.0, 0.036), (0.55, 1.0, 0.028), (0.62, -1.0, 0.024))):  # frost that grows off its back
        z, lean = low + share * length, 0.030 * math.sin(math.pi * share * 0.92) - 0.014 * share
        spike(b, (lean - 0.014, side * 0.006, z), (lean - 0.014 - size * 0.75, side * (0.010 + 0.003 * index), z + size), 0.0055, base.NO_TINT, GLOW, 4)

    # silver jaws that hold it
    smooth(lathe(b, [(0.0, half - 0.004), (0.019, half - 0.004), (0.025, half + 0.006), (0.023, half + 0.018), (0.0, half + 0.02)], 14, "metal", SILVER, FLAT))

    for index in range(6):
        around = math.tau * (index + 0.5) / 6
        out = Vector((math.cos(around), math.sin(around) * 0.62, 0.0))
        spike(b, tuple(out * 0.0245 + Vector((0.0, 0.0, half + 0.010))), tuple(out * 0.0255 + Vector((0.004, 0.0, half + 0.055))), 0.0068, SILVER, sides=5)

    leather(b, -half, half, 0.0150, 5, "7C8494")
    dice = random.Random(9)

    for index in range(26):  # his own fur around the neck and the foot of the grip
        around, up = math.tau * index / 13.0 + dice.uniform(-0.1, 0.1), index >= 13
        out = Vector((math.cos(around), math.sin(around), 0.0))
        root = out * 0.013 + Vector((0.0, 0.0, half - 0.004 if up else -half + 0.010))
        tip = out * dice.uniform(0.026, 0.034) + Vector((0.0, 0.0, root.z - dice.uniform(0.024, 0.036)))
        spike(b, tuple(root), tuple(tip), 0.0062, "AEB6C6" if index % 3 else "E4EAF2", "paint", 4)

    gem(b, FLAT, (0.0, 0.0, -half - 0.028), 0.0145, GLOW, base.NO_TINT, (1.0, 1.0, 1.7))

    return {"grip_main": (0.0, 0.0, 0.0), "grip_off": (0.0, 0.0, -half), "blade_base": (0.0, 0.0, half + 0.02), "blade_tip": (0.0, 0.0, half + 0.02 + length)}


# ---------- Tuskbreaker ----------

def tusk_club(b: town.Builder) -> dict:
    dice = random.Random(41)
    glow(b, "M_PrizeIvory", IVORY, 0.0, 0.3)
    shift = -base.CLUB_MAIN
    marks = (0.0, 0.012, 0.03, 0.05) + tuple(s + base.CLUB_HANDLE_EXTRA for s in (0.24, 0.30, 0.36, 0.42, 0.47, 0.52, 0.56, 0.6, 0.64, 0.68, 0.705, 0.725))
    body = [(s + shift, base.club_radius(s) * (1.0 if s < 0.3 else 1.14), 0.0, 0.0) for s in marks]
    top = base.CLUB_LENGTH + shift

    base.loft(b, base.round_rings(body[:5], 14) + base.round_rings(body[5:], 14, dice, 0.10), "madeira", "C4B2A0", base.band_uv("carvalho"), smooth=True)
    leather(b, 0.055 + shift, base.CLUB_HEAD - 0.03 + shift, 0.0198, 8, "9A7A66")

    for low, high in ((0.40, 0.432), (0.60, 0.632)):  # two iron hoops, the upper one sprung by the blow
        rows = [(s + base.CLUB_HANDLE_EXTRA + shift, base.club_radius(s + base.CLUB_HANDLE_EXTRA) * 1.2 + 0.005, 0.0, 0.0) for s in (low, high)]
        base.loft(b, base.round_rings(rows, 16), "metal", BLACK_IRON, smooth=True)

    for index in range(9):  # blunt iron studs
        around, s = math.tau * index / 9 * 2.0, (0.46, 0.515, 0.57)[index % 3] + base.CLUB_HANDLE_EXTRA
        reach = base.club_radius(s) * 1.14
        out = Vector((math.cos(around), math.sin(around), 0.0))
        spike(b, tuple(out * (reach - 0.004) + Vector((0.0, 0.0, s + shift))), tuple(out * (reach + 0.022) + Vector((0.0, 0.0, s + shift))), 0.0095, BLACK_EDGE, sides=5)

    # half of the tusk that lost, driven right through the head
    z = 0.545 + base.CLUB_HANDLE_EXTRA + shift
    horn(b, [((-0.090, 0.004, z - 0.040), 0.0195), ((-0.084, 0.004, z - 0.036), 0.0225), ((-0.045, 0.002, z - 0.024), 0.0225), ((0.0, 0.0, z - 0.010), 0.0225), ((0.045, 0.0, z + 0.006), 0.0215), ((0.075, 0.0, z + 0.022), 0.0190), ((0.100, 0.0, z + 0.044), 0.0155), ((0.118, 0.0, z + 0.070), 0.0112), ((0.129, 0.0, z + 0.098), 0.0060), ((0.133, 0.0, z + 0.122), 0.0006)],
         IVORY_OLD)

    for index in range(5):  # the broken end
        around = math.tau * index / 5
        root = (-0.088, 0.004 + 0.012 * math.cos(around), z - 0.039 + 0.012 * math.sin(around))
        spike(b, root, (root[0] - dice.uniform(0.012, 0.028), root[1] * 1.1, root[2] - 0.006), 0.0085, IVORY_OLD, "paint", 4)

    for index in range(8):  # splinters where it went in and came out
        side, around = (-1.0 if index < 4 else 1.0), math.tau * (index % 4 + 0.5) / 4
        root = (side * 0.050, 0.021 * math.cos(around), z + side * 0.012 + 0.024 * math.sin(around))
        spike(b, root, (root[0] + side * 0.018, root[1] * 1.7, root[2] + 0.018 * math.sin(around)), 0.0062, "C09A6C", "paint", 4)

    return {"grip_main": (0.0, 0.0, 0.0), "grip_off": (0.0, 0.0, base.CLUB_OFF - base.CLUB_MAIN), "blade_base": (0.0, 0.0, base.CLUB_STRIKE + shift), "blade_tip": (0.0, 0.0, top)}


# ---------- Foreman's Maul ----------

def foreman_sledge(b: town.Builder) -> dict:
    dice = random.Random(13)
    glow(b, "M_PrizeOre", "58A8FF", 1.7, 0.15)
    low = -shop.MACE_MAIN
    top = shop.MACE_LENGTH - shop.MACE_MAIN
    middle = top - 0.066
    haft = [(low, 0.016, 0.0, 0.0), (low + 0.015, 0.0205, 0.0, 0.0), (0.0, 0.0165, 0.0, 0.0), (0.2, 0.018, 0.001, 0.0), (top + 0.014, 0.020, 0.0, 0.0)]

    base.loft(b, base.round_rings(haft, 10), "madeira", "C0A48C", base.band_uv("carvalho"), smooth=True)
    leather(b, low + 0.03, 0.075, 0.0185, 7, "A88C78")
    smooth(lathe(b, [(0.0, low - 0.012), (0.016, low - 0.010), (0.0205, low + 0.004), (0.018, low + 0.012)], 12, "metal", BRASS, FLAT))

    # the head lies across the haft: an eight-sided iron block, waisted, its two faces hammered pale
    def slice_at(x: float, wide: float, tall: float) -> list:
        corners = [(1.0, 0.55), (0.55, 1.0), (-0.55, 1.0), (-1.0, 0.55), (-1.0, -0.55), (-0.55, -1.0), (0.55, -1.0), (1.0, -0.55)]

        return [(x, wide * across, middle + tall * up) for across, up in corners]

    base.loft(b, [slice_at(-0.092, 0.045, 0.050), slice_at(-0.078, 0.049, 0.054), (slice_at(-0.040, 0.040, 0.045)), slice_at(0.040, 0.040, 0.045), slice_at(0.078, 0.049, 0.054), slice_at(0.092, 0.045, 0.050)], "metal", BLACK_IRON)

    for side in (-1.0, 1.0):
        base.loft(b, [slice_at(side * 0.0915, 0.0445, 0.0495), slice_at(side * 0.101, 0.038, 0.043)], "metal", BLACK_EDGE)
        base.loft(b, [slice_at(side * 0.036, 0.0445, 0.0495), slice_at(side * 0.052, 0.0465, 0.0515)], "metal", BRASS)

    # the hours, cut in the haft: four strokes and one across, then again
    for group in range(2):
        for stroke in range(4):
            z = 0.115 + 0.055 * group + 0.0095 * stroke
            b.box((-0.0125, -0.0205, z), (0.0125, -0.0150, z + 0.0032), "paint", town.srgb("33241C"))

        cut = Matrix.Translation((0.0, -0.0196, 0.131 + 0.055 * group)) @ Matrix.Rotation(math.radians(58.0), 4, "Y")
        b.box((-0.020, -0.0014, -0.0016), (0.020, 0.0014, 0.0016), "paint", town.srgb("33241C"), frame=cut)

    # ore he never reported, grown into the iron
    for angle, x, size in ((1.2, 0.016, 0.062), (2.0, -0.020, 0.050), (1.7, 0.030, 0.034), (2.75, 0.012, 0.044), (3.3, -0.014, 0.034), (0.35, -0.010, 0.046), (-0.2, 0.018, 0.032), (0.5, 0.068, 0.030), (2.6, -0.068, 0.036), (3.9, 0.066, 0.028)):
        out = Vector((dice.uniform(-0.25, 0.25), math.cos(angle), math.sin(angle)))
        root = Vector((x, 0.036 * math.cos(angle), middle + 0.041 * math.sin(angle)))
        tip = root + out.normalized() * size
        spike(b, tuple(root), tuple(root + (tip - root) * 0.72), 0.0125, base.NO_TINT, GLOW, 5)
        spike(b, tuple(root), tuple(tip), 0.0088, base.NO_TINT, GLOW, 5)

    hull(b, [(x, y, top + 0.014 + z) for x in (-0.012, 0.012) for y in (-0.006, 0.006) for z in (0.0, 0.010)], "metal", town.srgb(BRASS))

    return {"grip_main": (0.0, 0.0, 0.0), "grip_off": (0.0, 0.0, shop.MACE_OFF - shop.MACE_MAIN), "blade_base": (0.0, 0.0, middle - 0.06), "blade_tip": (0.0, 0.0, top)}


WEAPONS = {
    "machado_do_rei": king_cleaver,
    "espada_do_brejo": slime_sword,
    "lanca_do_guardiao": tide_spear,
    "espada_do_capitao": captain_sword,
    "adaga_do_alfa": wolf_fang,
    "clava_da_presa": tusk_club,
    "marreta_do_capataz": foreman_sledge,
}


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="armas_") as texture_dir:
        for weapon_name, build in base.requested(WEAPONS).items():
            builder = town.Builder(weapon_name)
            builder.materials["madeira"] = town.textured_material("M_WeaponWood", base.painted_texture(Path(texture_dir)), roughness=0.85)
            base.SMOOTH_PIECES.clear()
            base.export(builder, weapon_name, build(builder))
