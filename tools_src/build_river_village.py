"""Village by the river (east village of floor 1): the colonial row houses painted in strong colours, the arcaded
mansion, the yellow and white church on its stairway, the eight-sided bandstand and the iron bridge.

Outputs art/town/river_village/<name>.gltf. House: origin in the middle of the facade, the body goes to +Y here
(Godot -Z), the street is toward -Y (Godot +Z). The lot of each model is its "size" in world/wilds_place_parts.gd.
The side walls are blind on purpose: the houses stand wall to wall.

Usage:
  blender -b --factory-startup -P tools_src/build_river_village.py -- [--preview=<folder>] [model_name ...]
"""

import itertools
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

from build_dome_village import preview  # noqa: E402
from build_town_houses import Opening  # noqa: E402
from dome_village_kit import ROOF_TILE, WHITE, WoodBuilder, frame_at, lathe, srgb  # noqa: E402

OUTPUT_DIR = Path(__file__).resolve().parent.parent / "art" / "town" / "river_village"
SIDES = (-1, 1)
IRON = srgb("2B2D30")
TILE = srgb("DDB9A0")
LIMEWASH = srgb("F6F1E4")


def palette(wall: str, frame: str, leaf: str, base: str, roof: str = "D9B49C") -> dict:
    return {name: srgb(value) for name, value in dict(wall=wall, frame=frame, leaf=leaf, base=base, roof=roof).items()}


# Cores das casas das fotos: rosa com rodapé cinza, ocre com rodapé de tijolo, branca de molduras azuis, coral com vinho.
COLORS = {
    "river_low_a": palette("D88BC4", "FBF7EE", "5A3426", "66747C"),
    "river_low_b": palette("E5B13A", "FBF3E0", "6A3B24", "8E4630"),
    "river_low_c": palette("7CC0D8", "FFFFFF", "2C5A86", "5B7280"),
    "river_low_d": palette("F6F1E6", "2F57A8", "2F57A8", "4F6C9C"),
    "river_tall_a": palette("E88C80", "FBEDE2", "7E2433", "B9675C"),
    "river_tall_b": palette("F3E2B4", "FFFFFF", "2E7358", "B79C66"),
    "river_tall_c": palette("8CC79C", "FDF8EC", "7B3F2C", "5F8F72"),
}


# ---------- openings ----------

def sash(b, opening: Opening, colors: dict, front: float, frame=None) -> None:
    """Tall sash window: thick flat frame, dark panes with white bars, stone sill."""
    b.prism(opening.outline(0.16), front - 0.08, front, "paint", colors["frame"], frame)
    b.prism(opening.outline(), front - 0.1, front - 0.08, "glass", WHITE, frame)
    low, high, half = opening.bottom, opening.spring, opening.width / 2.0

    for share in (-0.34, 0.0, 0.34):
        b.box((opening.u + share * opening.width - 0.018, front - 0.12, low), (opening.u + share * opening.width + 0.018, front - 0.1, high), "paint", WHITE, frame)

    for share in (0.2, 0.4, 0.6, 0.8, 1.0):
        rise = 0.03 if share == 0.6 else 0.016
        b.box((opening.u - half, front - 0.12, low + (high - low) * share - rise), (opening.u + half, front - 0.1, low + (high - low) * share + rise), "paint", WHITE, frame)

    b.box((opening.u - half - 0.22, front - 0.2, low - 0.2), (opening.u + half + 0.22, front, low - 0.08), "paint", colors["frame"], frame)


def leaves(b, opening: Opening, colors: dict, front: float, frame=None) -> None:
    """Two-leaf door of wide boards with a glazed light over it."""
    half, split = opening.width / 2.0, opening.bottom + (opening.spring - opening.bottom) * (0.8 if opening.top == "flat" else 0.97)

    b.prism(opening.outline(0.16), front - 0.08, front, "paint", colors["frame"], frame)
    b.prism(opening.outline(), front - 0.1, front - 0.08, "glass", WHITE, frame)
    b.box((opening.u - half, front - 0.15, split - 0.04), (opening.u + half, front - 0.08, split + 0.04), "paint", colors["frame"], frame)

    for side in SIDES:
        left, right = sorted((opening.u + side * 0.015, opening.u + side * half))
        b.box((left, front - 0.14, opening.bottom), (right, front - 0.1, split), "paint", colors["leaf"], frame)

        for low, high in ((0.06, 0.42), (0.48, 0.94)):
            b.box((left + 0.08, front - 0.165, opening.bottom + (split - opening.bottom) * low), (right - 0.08, front - 0.14, opening.bottom + (split - opening.bottom) * high), "paint", colors["leaf"], frame)

    b.box((opening.u - half - 0.2, front - 0.34, 0.0), (opening.u + half + 0.2, front, opening.bottom), "stone", srgb("A8A196"), frame)


def lantern(b, u: float, height: float, front: float, frame=None) -> None:
    """Black iron lantern on a curled bracket."""
    b.box((u - 0.03, front - 0.04, height - 0.4), (u + 0.03, front, height + 0.12), "metal", IRON, frame)
    b.beam((u, front - 0.02, height - 0.32), (u, front - 0.5, height - 0.1), 0.04, 0.04, "metal", IRON, frame)
    b.cylinder((u, front - 0.5, height - 0.1), 0.09, 0.3, 6, "glow_warm", WHITE, 0.14, frame)
    b.cylinder((u, front - 0.5, height + 0.2), 0.19, 0.14, 6, "metal", IRON, 0.03, frame)
    b.cylinder((u, front - 0.5, height - 0.15), 0.06, 0.06, 6, "metal", IRON, 0.1, frame)


# ---------- bodies ----------

def body(b, half: float, front: float, back: float, top: float, colors: dict) -> None:
    """Plastered box with a painted foot and flat pilasters on the corners."""
    b.box((-half, front, 0.0), (half, back, top), "plaster", colors["wall"])
    b.box((-half - 0.02, front - 0.05, 0.0), (half + 0.02, back + 0.03, 0.62), "plaster", colors["base"])

    for side in SIDES:
        left, right = sorted((side * half, side * (half - 0.38)))
        b.box((left, front - 0.07, 0.0), (right, front, top), "plaster", colors["frame"])


def cornice(b, half: float, front: float, height: float, colors: dict, reach: float = 0.34) -> None:
    b.side_prism([(front, height - 0.42), (front - 0.1, height - 0.36), (front - 0.12, height - 0.22), (front - reach, height - 0.06), (front - reach, height), (front, height)], -half, half, "paint", colors["frame"])


def tiled_roof(b, half: float, front: float, back: float, base: float, colors: dict, pitch: float = 27.0) -> float:
    """Ridge along the street with a wide front eave; gable walls in the colour of the house. Returns the ridge."""
    low, high, middle = front - 0.55, back + 0.4, (front + back) / 2.0
    rise = (high - low) / 2.0 * math.tan(math.radians(pitch))
    crest = (low + high) / 2.0

    for edge in (low, high):
        b.side_prism([(edge, base), (crest, base + rise), (crest, base + rise + 0.16), (edge, base + 0.16)], -half, half, "tiles", colors["roof"], uv=ROOF_TILE)

    for side in SIDES:
        left, right = sorted((side * half, side * (half - 0.2)))
        b.side_prism([(front, base - 0.05), (back, base - 0.05), (middle, base + rise - 0.06)], left, right, "plaster", colors["wall"])

    b.cylinder((-half, crest, base + rise + 0.12), 0.14, half * 2.0, 6, "tiles", colors["roof"], axis="X")
    count = round(half * 2.0 / 0.5)

    for index in range(count):
        u = -half + half * 2.0 * (index + 0.5) / count
        b.box((u - 0.05, front - 0.5, base - 0.1), (u + 0.05, front, base + 0.06), "paint", colors["leaf"])

    return base + rise


def back_windows(b, half: float, back: float, floors: tuple, colors: dict) -> None:
    frame = frame_at(0.0, back, 180.0)

    for floor, side in itertools.product(floors, SIDES):
        sash(b, Opening(side * half * 0.5, 1.0, floor + 1.05, 1.5), colors, 0.0, frame)


def build_low_house(b, colors: dict, name: str) -> None:
    """One storey, 4.3 m high walls, door and tall windows with thick white frames."""
    wide = name in ("river_low_a", "river_low_d")
    half, front, back, top = (3.9 if wide else 3.1), 0.5, 9.0, 4.3
    shape = "segment" if name in ("river_low_c", "river_low_d") else "flat"

    body(b, half, front, back, top, colors)
    cornice(b, half, front, top, colors)
    ridge = tiled_roof(b, half, front, back, top, colors)
    openings = [(-2.55, "sash"), (0.0, "door"), (2.55, "sash")] if wide else [(-1.35, "door"), (1.2, "sash")]

    for u, kind in openings:
        opening = Opening(u, 1.12 if kind == "door" else 1.05, 0.22 if kind == "door" else 1.05, 2.9 if kind == "door" else 2.05, shape)
        (leaves if kind == "door" else sash)(b, opening, colors, front)

    lantern(b, -1.3 if wide else -0.1, 2.9, front)
    back_windows(b, half, back, (0.0,), colors)
    b.box((half * 0.4, back - 2.6, ridge - 1.6), (half * 0.4 + 0.6, back - 2.0, ridge + 0.35), "plaster", colors["frame"])


def iron_rail(b, left: float, right: float, front: float, floor: float, frame=None) -> None:
    """Stone slab on two brackets with a thin iron rail."""
    b.box((left, front - 0.62, floor - 0.14), (right, front, floor), "paint", srgb("D8D0C0"), frame)
    b.box((left, front - 0.6, floor + 0.92), (right, front - 0.56, floor + 0.97), "metal", IRON, frame)
    b.box((left, front - 0.6, floor + 0.06), (right, front - 0.57, floor + 0.09), "metal", IRON, frame)
    count = round((right - left) / 0.16)

    for index in range(count + 1):
        u = left + 0.015 + (right - left - 0.03) * index / count
        b.box((u - 0.011, front - 0.59, floor), (u + 0.011, front - 0.568, floor + 0.94), "metal", IRON, frame)

    for end in (left + 0.25, right - 0.25):
        b.side_prism([(front, floor - 0.14), (front - 0.5, floor - 0.14), (front, floor - 0.6)], end - 0.07, end + 0.07, "paint", srgb("D8D0C0"), frame)

    for end in (left, right):
        b.box((end - 0.02, front - 0.6, floor + 0.92), (end + 0.02, front, floor + 0.97), "metal", IRON, frame)


def build_tall_house(b, colors: dict, name: str) -> None:
    """Two storeys: arched doors below, arched balcony doors above; the coral one ends in a parapet with pinnacles."""
    half, front, back, floor, top = 4.2, 0.7, 10.2, 3.95, 7.9
    axes = (-2.65, 0.0, 2.65)

    body(b, half, front, back, top, colors)
    b.box((-half - 0.02, front - 0.14, floor - 0.28), (half + 0.02, front, floor - 0.06), "paint", colors["frame"])
    cornice(b, half, front, top, colors, 0.42)

    for u in axes:
        kind = leaves if u <= 0.0 else sash
        kind(b, Opening(u, 1.3 if kind is leaves else 1.15, 0.2 if kind is leaves else 1.1, 3.0 if kind is leaves else 2.1, "round"), colors, front)
        leaves_or_sash = Opening(u, 1.1, floor + 0.1, 2.75, "round")
        sash(b, leaves_or_sash, colors, front)

    if name == "river_tall_b":
        iron_rail(b, -half + 0.45, half - 0.45, front, floor)
    else:
        for u in axes:
            iron_rail(b, u - 0.85, u + 0.85, front, floor)

    tiled_roof(b, half, front + (0.75 if name == "river_tall_a" else 0.0), back, top, colors)
    lantern(b, -1.33, 2.95, front)
    lantern(b, 1.33, 2.95, front)
    back_windows(b, half, back, (0.0, floor), colors)

    if name == "river_tall_a":
        parapet(b, half, front, top, colors)


def parapet(b, half: float, front: float, top: float, colors: dict) -> None:
    b.box((-half, front - 0.05, top), (half, front + 0.25, top + 0.95), "plaster", colors["wall"])
    b.box((-half - 0.04, front - 0.16, top + 0.95), (half + 0.04, front + 0.3, top + 1.1), "paint", colors["frame"])

    for index in range(5):
        u = -half + 0.24 + (half * 2.0 - 0.48) * index / 4.0
        b.box((u - 0.2, front - 0.12, top), (u + 0.2, front + 0.28, top + 1.2), "plaster", colors["frame"])
        lathe(b, [(0.2, top + 1.2), (0.08, top + 1.32), (0.2, top + 1.55), (0.12, top + 1.85), (0.02, top + 2.2)], 6, "paint", colors["frame"], (u, front + 0.08))


# ---------- landmarks ----------

def build_mansion(b, _colors, _name) -> None:
    """White river mansion with blue frames: two-storey block behind a long arcade on two levels (17 x 14 m)."""
    colors = palette("F7F3EA", "2E56A6", "2E56A6", "4C5358", "C9A48E")
    half, front, back, floor, top = 8.2, 4.2, 13.6, 3.7, 8.0

    body(b, half, front, back, top, {**colors, "base": srgb("F7F3EA")})
    b.box((-half - 0.1, front - 0.12, top - 0.9), (half + 0.1, back + 0.1, top - 0.72), "paint", colors["frame"])
    b.box((-half - 0.2, front - 0.2, top), (half + 0.2, back + 0.2, top + 0.22), "paint", LIMEWASH)
    rise = [(s * (half + 0.25), d, top + 0.2) for s, d in itertools.product(SIDES, (front - 0.25, back + 0.25))]
    middle = (front + back) / 2.0
    b.hull(rise + [(-half + 4.2, middle, top + 2.3), (half - 4.2, middle, top + 2.3)], "tiles", colors["roof"], uv=ROOF_TILE)

    for index in range(6):
        u = -half + 1.35 + index * 2.74
        sash(b, Opening(u, 1.05, floor + 1.15, 1.75, "segment"), colors, front)
        b.prism([(u, floor + 0.36), (u + 0.2, floor + 0.6), (u, floor + 0.84), (u - 0.2, floor + 0.6)], front - 0.05, front, "paint", colors["frame"])

    for side in SIDES:
        frame = frame_at(side * half, middle, 90.0 * side)

        for floor_at, away in itertools.product((0.0, floor), (-3.0, 0.0, 3.0)):
            sash(b, Opening(away, 1.05, floor_at + 1.15, 1.75, "segment"), colors, 0.0, frame)

    arcade(b, half, front, floor, colors)
    back_windows(b, half, back, (0.0, floor), colors)


def arcade(b, half: float, front: float, floor: float, colors: dict) -> None:
    """Covered gallery in front of the mansion: seven arches on each level, white balusters above, tiled lean-to."""
    face, bays = 0.5, 7
    step = half * 2.0 / bays

    b.box((-half, face, 0.0), (half, front, 0.16), "stone", srgb("A8A196"))
    b.box((-half, face - 0.06, floor - 0.35), (half, front, floor), "plaster", LIMEWASH)
    b.side_prism([(face - 0.5, floor + 2.75), (front, floor + 3.75), (front, floor + 3.9), (face - 0.5, floor + 2.9)], -half - 0.25, half + 0.25, "tiles", colors["roof"], uv=ROOF_TILE)
    b.box((-half, face, floor + 2.5), (half, face + 0.25, floor + 2.82), "plaster", LIMEWASH)
    b.box((-half, face + 0.04, floor + 0.92), (half, face + 0.2, floor + 1.04), "paint", LIMEWASH)

    for index in range(bays + 1):
        u = -half + min(max(index * step, 0.16), half * 2.0 - 0.16)
        b.box((u - 0.17, face, 0.0), (u + 0.17, face + 0.34, floor - 0.3), "plaster", LIMEWASH)
        b.box((u - 0.12, face, floor), (u + 0.12, face + 0.24, floor + 2.55), "plaster", LIMEWASH)

    for index in range(bays):
        left = -half + index * step
        spandrel(b, left + 0.16, left + step - 0.16, floor - 0.3, 0.62, face + 0.03, LIMEWASH)
        spandrel(b, left + 0.12, left + step - 0.12, floor + 2.52, 0.5, face + 0.03, colors["frame"])
        leaves(b, Opening(left + step / 2.0, 1.2, 0.16, 2.6, "segment"), colors, front) if index % 2 == 1 else None

        for post in range(6):
            u = left + step * (post + 0.5) / 6.0
            b.cylinder((u, face + 0.12, floor), 0.07, 0.94, 5, "paint", LIMEWASH, 0.05)


def spandrel(b, left: float, right: float, top: float, rise: float, depth: float, tint: tuple) -> None:
    """Wall over an arch between two posts."""
    middle, half = (left + right) / 2.0, (right - left) / 2.0
    curve = [(middle - half * math.cos(math.pi * step / 10.0), top - rise + (rise - 0.1) * math.sin(math.pi * step / 10.0)) for step in range(11)]

    for start, end in zip(curve, curve[1:]):
        b.prism([start, end, (end[0], top), (start[0], top)], depth, depth + 0.18, "paint", tint)


PLATFORM = 2.8  # altura do terreiro da igreja; 14 degraus de 20 cm
STEPS, TREAD, STAIR_HALF = 14, 0.38, 4.0
CHURCH_FRONT = 11.0  # da rua à porta


def build_church(b, _colors, _name) -> None:
    """Yellow church with white trims, its clock tower rising from the middle of the front under a spire, up a stone
    stairway on a terrace held by a dark stone wall with pale joints (30 x 38 m, 30 m tall)."""
    colors = palette("EFD58E", "FBF8EF", "4A3324", "E8E2D2", "D9B49C")
    terrace(b)

    with b.lifted(PLATFORM):
        nave(b, colors)
        tower(b, (0.0, CHURCH_FRONT + 2.35), colors)


def terrace(b) -> None:
    half, front, back = 15.0, STEPS * TREAD, 38.0
    b.box((-half, front, 0.0), (half, back, PLATFORM - 0.06), "plaster", srgb("D8D1C0"))
    b.box((-half, front, PLATFORM - 0.06), (half, back, PLATFORM), "stone", srgb("C2B8A4"))

    for index in range(STEPS):
        b.box((-STAIR_HALF, index * TREAD, 0.0), (STAIR_HALF, front + 0.1, PLATFORM * (index + 1) / STEPS), "stone", srgb("8E8A84" if index % 2 else "98948D"))

    for side in SIDES:
        left, right = sorted((side * STAIR_HALF, side * (STAIR_HALF + 0.5)))
        b.side_prism([(-0.1, 0.0), (front + 0.2, 0.0), (front + 0.2, PLATFORM + 0.5), (0.5, 0.9), (-0.1, 0.9)], left, right, "plaster", srgb("F0E2AE"))
        dark_stones(b, STAIR_HALF + 0.5, half, PLATFORM, frame_at(0.0, front, 0.0) if side > 0 else Matrix.Translation((-(half + STAIR_HALF + 0.5), front, 0.0)))
        dark_stones(b, -(back - front) / 2.0, (back - front) / 2.0, PLATFORM, frame_at(side * half, (front + back) / 2.0, 90.0 * side))

    dark_stones(b, -half, half, PLATFORM, frame_at(0.0, back, 180.0))


def dark_stones(b, start: float, end: float, top: float, frame) -> None:
    """Courses of dark stone laid on the pale wall: what shows between them is the joint."""
    rows, tones = 5, ("3F444A", "4B5056", "353A40")
    height = (top - 0.12) / rows

    for row in range(rows):
        count = round((end - start) / 1.15)
        shift = 0.5 * (row % 2)

        for index in range(count + 1):
            left = max(start, start + (index - shift) * (end - start) / count) + 0.05
            right = min(end, start + (index + 1 - shift) * (end - start) / count) - 0.05

            if right - left > 0.15:
                b.pane([(left, row * height + 0.06), (right, row * height + 0.06), (right, (row + 1) * height), (left, (row + 1) * height)], -0.03, "paint", srgb(tones[(index * 5 + row * 3) % 3]), frame, facing=-1)


def nave(b, colors: dict) -> None:
    half, front, back, top, ridge = 5.4, CHURCH_FRONT, 34.5, 8.2, 11.9
    b.box((-half, front, 0.0), (half, back, top), "plaster", colors["wall"])
    b.box((-half - 0.06, front - 0.08, 0.0), (half + 0.06, back + 0.06, 0.5), "plaster", colors["base"])
    b.prism([(-half, top), (half, top), (0.0, ridge)], front, front + 0.4, "plaster", colors["wall"])
    b.prism([(-half, top), (half, top), (0.0, ridge)], back - 0.4, back, "plaster", colors["wall"])
    b.box((-half - 0.12, front - 0.2, top - 0.24), (half + 0.12, front, top + 0.04), "paint", colors["frame"])

    for side in SIDES:
        b.prism([(side * (half + 0.55), top - 0.22), (0.0, ridge + 0.06), (0.0, ridge + 0.24), (side * (half + 0.55), top - 0.02)], front + 0.3, back + 0.4, "tiles", colors["roof"], uv=ROOF_TILE)
        b.beam((side * (half + 0.2), front - 0.1, top + 0.02), (0.0, front - 0.1, ridge + 0.18), 0.28, 0.24, "paint", colors["frame"])
        b.box((side * half - 0.2, front - 0.12, 0.0), (side * half + 0.2, front + 0.1, top), "plaster", colors["frame"])
        sash(b, Opening(side * 2.7, 1.15, 4.6, 2.3, "round"), colors, front)
        lathe(b, [(0.36, top), (0.22, top + 0.4), (0.34, top + 0.8), (0.14, top + 1.35), (0.03, top + 1.7)], 6, "paint", srgb("D9D0BC"), (side * (half - 0.1), front + 0.2))

        for along in (-7.5, -2.5, 2.5, 7.5):
            sash(b, Opening(along, 1.1, 4.0, 2.6), colors, 0.0, frame_at(side * half, (front + back) / 2.0, 90.0 * side))

    leaves(b, Opening(0.0, 2.0, 0.12, 3.7, "round"), colors, front - 0.02)


def tower(b, center: tuple, colors: dict) -> None:
    """Three storeys with yellow bands, open belfry, four clocks, a railed cornice and a yellow spire."""
    u, d = center
    half = 2.45
    levels = (0.0, 6.6, 11.6, 17.2)
    b.box((u - half, d - half, 0.0), (u + half, d + half, levels[2]), "plaster", colors["wall"])
    b.box((u - half + 0.5, d - half + 0.5, levels[2]), (u + half - 0.5, d + half - 0.5, levels[3]), "plaster", srgb("4A443C"))

    for height in levels[1:3]:
        b.box((u - half - 0.22, d - half - 0.22, height - 0.18), (u + half + 0.22, d + half + 0.22, height + 0.18), "paint", colors["frame"])

    for degrees in (0.0, 90.0, 180.0, 270.0):
        turn = math.radians(degrees)
        frame = frame_at(u + half * math.sin(turn), d - half * math.cos(turn), degrees)
        sash(b, Opening(0.0, 1.0, 2.4, 2.2, "round"), colors, 0.0, frame) if degrees else None
        sash(b, Opening(0.0, 1.1, 7.8, 2.5, "round"), colors, 0.0, frame)
        belfry_side(b, frame, half - (0.5 if degrees % 180.0 else 0.0), levels[2], levels[3], colors)

    b.box((u - half - 0.5, d - half - 0.5, levels[3]), (u + half + 0.5, d + half + 0.5, levels[3] + 0.4), "paint", colors["frame"])
    lathe(b, [(0.6, 13.0), (0.5, 13.3), (0.34, 13.9), (0.1, 14.1)], 10, "metal", srgb("6E5A34"), center, smooth=True)
    lathe(b, [(2.3, levels[3] + 0.4), (1.75, levels[3] + 2.0), (0.14, levels[3] + 8.2)], 4, "plaster", srgb("F3EBD6"), center)
    b.sphere((u, d, levels[3] + 8.3), 0.42, "metal", IRON)
    cross(b, center, levels[3] + 8.6, 1.9)

    for s, t in itertools.product(SIDES, SIDES):
        b.box((u + s * (half + 0.3) - 0.2, d + t * (half + 0.3) - 0.2, levels[3] + 0.4), (u + s * (half + 0.3) + 0.2, d + t * (half + 0.3) + 0.2, levels[3] + 1.7), "plaster", LIMEWASH)


def belfry_side(b, frame, half: float, low: float, high: float, colors: dict) -> None:
    """One wall of the open belfry: two piers, the wall over the arch with a clock, and the rail of the roof."""
    arch_half, spring = 0.72, low + 2.5

    for side in SIDES:
        left, right = sorted((side * half, side * arch_half))
        b.box((left, 0.0, low), (right, 0.5, high), "plaster", colors["wall"], frame)
        left, right = sorted((side * arch_half, side * (arch_half + 0.16)))
        b.box((left, -0.07, low + 0.7), (right, 0.0, spring), "paint", colors["frame"], frame)

    b.box((-arch_half, 0.0, low), (arch_half, 0.5, low + 0.7), "plaster", colors["wall"], frame)

    for step in range(8):
        points = [(-math.cos(math.pi * (step + extra) / 8.0), math.sin(math.pi * (step + extra) / 8.0)) for extra in (0, 1)]
        start, end = [(u * arch_half, spring + z * arch_half) for u, z in points]
        b.prism([start, end, (end[0], high), (start[0], high)], 0.0, 0.5, "plaster", colors["wall"], frame)
        outer = [(u * (arch_half + 0.16), spring + z * (arch_half + 0.16)) for u, z in points]
        b.prism([start, end, outer[1], outer[0]], -0.07, 0.0, "paint", colors["frame"], frame)

    clock = Opening(0.0, 1.5, high - 1.85, 1.5, "circle")
    b.prism(clock.outline(0.12), -0.1, 0.0, "paint", colors["frame"], frame)
    b.prism(clock.outline(-0.02), -0.13, -0.1, "paint", LIMEWASH, frame)
    b.beam((0.0, -0.15, high - 1.1), (0.0, -0.15, high - 0.6), 0.07, 0.03, "paint", IRON, frame)
    b.beam((0.0, -0.15, high - 1.1), (0.32, -0.15, high - 0.95), 0.08, 0.03, "paint", IRON, frame)
    b.box((-2.65, -0.42, high + 1.3), (2.65, -0.22, high + 1.45), "plaster", LIMEWASH, frame)

    for index in range(7):
        b.cylinder((-1.8 + index * 0.6, -0.32, high + 0.4), 0.1, 0.9, 5, "plaster", LIMEWASH, 0.07, frame)


def cross(b, center: tuple, bottom: float, height: float) -> None:
    u, d = center
    b.box((u - 0.05, d - 0.05, bottom), (u + 0.05, d + 0.05, bottom + height), "metal", IRON)
    b.box((u - height * 0.3, d - 0.045, bottom + height * 0.62), (u + height * 0.3, d + 0.045, bottom + height * 0.7), "metal", IRON)


def build_bandstand(b, _colors, _name) -> None:
    """Eight-sided bandstand: raised stone floor, dark posts, rail, tiled roof with a small lantern on top; the steps
    are on the street side (9 m across, 6.5 m tall)."""
    center, radius, wood = (0.0, 0.0), 3.9, srgb("5E3B2A")
    lathe(b, [(radius + 0.25, 0.0), (radius + 0.25, 0.72), (radius + 0.4, 0.74), (radius + 0.4, 0.88)], 8, "stone", srgb("C9BFAE"), center)
    lathe(b, [(radius + 0.95, 3.72), (radius + 0.98, 3.82), (2.2, 4.9), (0.9, 5.55)], 8, "tiles", TILE, center, uv=ROOF_TILE)
    lathe(b, [(0.2, 3.7), (radius + 0.9, 3.7), (radius + 0.96, 3.8)], 8, "paint", wood, center)
    lathe(b, [(0.75, 5.5), (0.75, 6.0), (1.05, 6.02), (0.1, 6.7), (0.03, 7.3)], 8, "tiles", TILE, center, uv=ROOF_TILE)

    for side in range(8):
        turn = math.pi / 8.0 + math.tau * side / 8.0
        post = Vector((math.sin(turn), -math.cos(turn), 0.0)) * radius
        b.box((post.x - 0.1, post.y - 0.1, 0.88), (post.x + 0.1, post.y + 0.1, 3.75), "paint", wood)
        middle = math.tau * side / 8.0
        rail_side(b, frame_at(math.sin(middle) * radius * 0.924, -math.cos(middle) * radius * 0.924, math.degrees(middle)), radius * 0.383, wood, side != 0)

    for index in range(4):
        b.box((-1.3, -radius * 0.924 - 0.5 - 0.36 * (index + 1), 0.0), (1.3, -radius * 0.924 - 0.5 - 0.36 * index + (0.0 if index else 0.2), 0.88 * (4 - index) / 5.0), "stone", srgb("B4AA99"))


def rail_side(b, frame, half: float, wood: tuple, has_rail: bool) -> None:
    for side in SIDES:
        b.beam((side * half, 0.0, 3.0), (side * half * 0.55, 0.0, 3.66), 0.1, 0.08, "paint", wood, frame)

    if not has_rail:
        return

    b.box((-half, -0.05, 1.72), (half, 0.05, 1.82), "paint", wood, frame)
    b.box((-half, -0.04, 0.98), (half, 0.04, 1.06), "paint", wood, frame)

    for index in range(9):
        u = -half + half * 2.0 * (index + 0.5) / 9.0
        b.box((u - 0.03, -0.025, 1.0), (u + 0.03, 0.025, 1.76), "paint", wood, frame)


BRIDGE_HALF = 10.0  # metade do vão: WildsRiverPlan.BRIDGE_LENGTH
BRIDGE_WIDTH = 1.9


def build_bridge(b, _colors, _name) -> None:
    """Iron truss bridge over the river (20 m long, 3.8 m wide), the deck along v: origin in the middle of the deck."""
    iron, rust = srgb("5C7A72"), srgb("4A635C")
    bays = 8
    step = BRIDGE_HALF * 2.0 / bays
    height = lambda index: 1.15 + 1.15 * math.sin(math.pi * index / bays)  # noqa: E731

    for index in range(40):
        d = -BRIDGE_HALF + index * 0.5
        b.box((-BRIDGE_WIDTH + 0.1, d + 0.02, 0.02), (BRIDGE_WIDTH - 0.1, d + 0.48, 0.12), "wood", srgb("C9B79E" if index % 3 else "B7A488"), uv=("band", 0.72, 0.98, 1.5))

    for side, index in itertools.product(SIDES, range(bays + 1)):
        u, d = side * BRIDGE_WIDTH, -BRIDGE_HALF + index * step
        b.box((u - 0.07, d - 0.07, -0.35), (u + 0.07, d + 0.07, height(index)), "metal", iron)

        if index == bays:
            continue

        b.beam((u, d, height(index)), (u, d + step, height(index + 1)), 0.16, 0.14, "metal", iron)
        b.beam((u, d, 0.0), (u, d + step, height(index + 1)), 0.06, 0.05, "metal", rust)
        b.beam((u, d, height(index)), (u, d + step, 0.0), 0.06, 0.05, "metal", rust)
        b.beam((u, d, 0.62), (u, d + step, 0.62), 0.05, 0.05, "metal", iron)

    for side in SIDES:
        b.box((side * BRIDGE_WIDTH - 0.1, -BRIDGE_HALF, -0.4), (side * BRIDGE_WIDTH + 0.1, BRIDGE_HALF, -0.02), "metal", iron)
        b.box((-BRIDGE_WIDTH - 0.5, side * 3.4 - 0.55, -4.2), (BRIDGE_WIDTH + 0.5, side * 3.4 + 0.55, -0.4), "stone", srgb("9A948A"))
        b.box((-BRIDGE_WIDTH - 0.7, side * 3.4 - 0.75, -0.75), (BRIDGE_WIDTH + 0.7, side * 3.4 + 0.75, -0.4), "stone", srgb("B5AEA2"))

    b.box((-0.03, -0.02, 0.0), (0.03, 0.02, 0.015), "glow_warm")


LANDMARKS = {"river_mansion": build_mansion, "river_church": build_church, "river_bandstand": build_bandstand, "river_bridge": build_bridge}
MODELS = {**{name: build_low_house if "low" in name else build_tall_house for name in COLORS}, **LANDMARKS}


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    folder = next((argument.removeprefix("--preview=") for argument in arguments if argument.startswith("--preview=")), "")

    for name in [argument for argument in arguments if not argument.startswith("--")] or MODELS:
        b = WoodBuilder(name)
        MODELS[name](b, COLORS.get(name), name)
        sidecar = b.finish(OUTPUT_DIR / f"{name}.gltf", {})
        (OUTPUT_DIR / f"{name}.json").unlink()
        triangles = sum(len(polygon.vertices) - 2 for item in bpy.context.scene.objects if item.type == "MESH" for polygon in item.data.polygons)
        print(f"BUILT {name}: {triangles} tris, aabb {sidecar['aabb_min']} .. {sidecar['aabb_max']}")

        if folder:
            preview(Path(folder), name)
