"""The set pieces of the living armours' keep (boss_2): art/dungeons/oath_kit.glb, one or two of each in the whole place.

The kit tells what the keep is about: fourteen swore, one shut the gate. The gate barred from inside with thirteen
swords planted before it, thirteen opened tombs and one that was never used, fourteen shields of which thirteen are
split, a table laid for fourteen. And what works in the place: the lift's headframe (seen from every yard), the hanging
crucible, the drain's mouths, the three watch-fires, and the traps (SwingingBlade, BoltTrap, SpikeBed).

Same rules as build_dungeon_kit.py: one node per piece, slots by name, -Y is Godot +Z, origin on the ground at the
middle. References: the kneeling giants of Anor Londo (Dark Souls), the lift wheels of Stormveil (Elden Ring), the
pendulums of Sen's Fortress (Dark Souls). Shapes and measures are the Claude's.

Usage: python tools_src/build_dungeon_kit_oath.py   (bpy 5.2 wheel)
"""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

from dungeon_masonry import SINK, UV_SIZES, Piece, export_kit  # noqa: E402

UV_SIZES["rubble"] = 1.0
UV_SIZES["wood"] = (0.44, 0.66, 1.2, 0.27)
UV_SIZES["plank"] = (0.74, 0.96, 1.2, 0.27)
UV_SIZES["sewage"] = 1.0

GATE_HALF, GATE_TALL = 3.0, 3.7
TOMB = (0.62, 1.25, 0.95)  # half width, half length, height


def sword(piece: Piece, foot: tuple, tip_down: float, lean: tuple = (0.0, 0.0), size: float = 1.0, slot: str = "iron") -> None:
    """Planted point down: `foot` is where it enters, `tip_down` how much of it is under."""
    way = Vector((lean[0], lean[1], 1.0)).normalized()
    side = Vector((1.0, 0.0, -lean[0])).normalized()
    foot = Vector(foot)

    def at(high: float) -> Vector:
        return foot + way * high * size

    piece.beam(slot, at(-tip_down), at(0.86), 0.075 * size, 0.022 * size, 1.3, 0.0)
    piece.beam("rust", at(0.88) - side * 0.17 * size, at(0.88) + side * 0.17 * size, 0.05 * size, 0.05 * size, 1.0, 0.0)
    piece.beam("wood", at(0.88), at(1.10), 0.042 * size, 0.042 * size, 0.6, 0.0)
    piece.block("rust", at(1.13), (0.07 * size, 0.07 * size, 0.07 * size), chamfer=0.015)


def helm(piece: Piece, at: tuple, size: float = 1.0, turn: tuple = (0, 0, 0), slot: str = "iron") -> None:
    """A bucket helm with its slit, set down on something."""
    frame = Matrix.Translation(at) @ Matrix.Rotation(math.radians(turn[2]), 4, "Z") @ Matrix.Rotation(math.radians(turn[0]), 4, "X") @ Matrix.Scale(size, 4)
    piece.lathe(slot, [(0.125, 0.0), (0.135, 0.12), (0.135, 0.24), (0.11, 0.31), (0.03, 0.335)], 10, shade=1.1, frame=frame)
    piece.block("dark", (0, -0.128, 0.19), (0.19, 0.03, 0.026), chamfer=0.0, frame=frame)
    piece.block("rust", (0, -0.134, 0.13), (0.026, 0.03, 0.26), chamfer=0.0, frame=frame)
    piece.lathe("rust", [(0.142, 0.225), (0.142, 0.255)], 10, frame=frame)


def chain(piece: Piece, start: tuple, end: tuple, link: float = 0.22, slot: str = "rust") -> None:
    """Flat links turned one against the next."""
    start, end = Vector(start), Vector(end)
    count = max(2, round((end - start).length / (link * 0.74)))
    step = (end - start) / count

    for index in range(count):
        middle = start + step * (index + 0.5)
        frame = Matrix.Translation(middle) @ step.to_track_quat("X", "Z").to_matrix().to_4x4() @ Matrix.Rotation(math.pi / 2 * (index % 2), 4, "X")
        for side in (-1, 1):
            piece.block(slot, (0, side * link * 0.24, 0), (link, link * 0.16, link * 0.16), chamfer=0.0, shade=0.9, frame=frame)
            piece.block(slot, (side * link * 0.42, 0, 0), (link * 0.16, link * 0.5, link * 0.16), chamfer=0.0, shade=0.8, frame=frame)


def wheel(piece: Piece, center: tuple, radius: float, thick: float, teeth: int, slot: str = "rust", spokes: int = 6, frame: Matrix = None) -> None:
    """A toothed wheel standing in the plane that faces -Y."""
    where = (frame or Matrix.Identity(4)) @ Matrix.Translation(center)
    sides = max(14, teeth)

    for index in range(sides):
        one, two = (math.tau * (index + step) / sides for step in (0, 1))
        ring = [(math.cos(turn) * reach, math.sin(turn) * reach) for turn, reach in ((one, radius), (two, radius), (two, radius * 0.84), (one, radius * 0.84))]
        piece.prism(slot, ring, -thick / 2, thick / 2, "Y", 0.8 + 0.2 * (index % 2), where)

    for index in range(teeth):
        turn = math.tau * index / teeth
        spin = where @ Matrix.Rotation(-turn, 4, "Y")
        piece.block(slot, (radius * 1.06, 0, 0), (radius * 0.16, thick * 0.9, radius * 0.17), chamfer=0.02, shade=1.05, frame=spin)

    for index in range(spokes):
        turn = math.tau * index / spokes
        spin = where @ Matrix.Rotation(-turn, 4, "Y")
        piece.block("wood" if slot == "rust" else slot, (radius * 0.46, 0, 0), (radius * 0.84, thick * 0.6, radius * 0.11), chamfer=0.02, shade=0.7, frame=spin)

    hub = where @ Matrix.Rotation(math.pi / 2, 4, "X")
    piece.lathe("iron", [(radius * 0.17, -thick * 0.9), (radius * 0.17, thick * 0.9)], 10, frame=hub)


# ---------- the story ----------


def colossus(piece: Piece) -> None:
    """The first captain, 6.4 m on one knee, both hands on the sword and the face struck off the helm."""
    piece.span("trim", (-2.6, -3.0, SINK), (2.6, 2.6, 0.35), 0.08, 0.9)
    piece.span("ashlar", (-2.3, -2.7, 0.3), (2.3, 2.3, 1.0), 0.06, 0.95)
    piece.span("trim", (-2.45, -2.85, 0.95), (2.45, 2.45, 1.15), 0.06, 1.0)
    big = Matrix.Translation((0.0, 0.35, 1.12)) @ Matrix.Scale(4.4, 4)
    stone = dict(frame=big)

    def limb(start: tuple, end: tuple, one: float, two: float, sides: int = 14, slot: str = "ashlar", shade: float = 1.0) -> None:
        start, end = Vector(start), Vector(end)
        way = big @ Matrix.Translation(start) @ (end - start).to_track_quat("Z", "Y").to_matrix().to_4x4()
        long = (end - start).length
        piece.lathe(slot, [(one * 0.86, -one * 0.25), (one, long * 0.12), ((one + two) * 0.52, long * 0.55), (two, long * 0.95), (two * 0.8, long + two * 0.2)], sides, shade=shade, smooth=True, frame=way)

    # legs: the left foot planted, the right knee down
    limb((0.13, 0.02, 0.52), (0.17, -0.40, 0.53), 0.125, 0.095)
    limb((0.17, -0.40, 0.53), (0.17, -0.35, 0.06), 0.092, 0.065)
    piece.block("trim", (0.17, -0.44, 0.045), (0.13, 0.31, 0.09), chamfer=0.02, **stone)
    piece.block("trim", (0.17, -0.47, 0.545), (0.15, 0.075, 0.17), (12, 0, 0), 0.03, **stone)
    limb((-0.13, 0.04, 0.50), (-0.16, -0.10, 0.09), 0.125, 0.095)
    limb((-0.16, -0.10, 0.09), (-0.16, 0.38, 0.08), 0.090, 0.060)
    piece.block("trim", (-0.16, 0.44, 0.07), (0.12, 0.12, 0.15), chamfer=0.02, **stone)
    for side, high in ((0.17, 0.40), (0.17, 0.30), (0.17, 0.20)):
        piece.lathe("trim", [(0.078, -0.012), (0.094, 0.0), (0.080, 0.014)], 14, smooth=True, frame=big @ Matrix.Translation((side, -0.375, high)))
    piece.prism("trim", [(-0.022, 0.10), (0.022, 0.10), (0.014, 0.46), (-0.014, 0.46)], -0.475, -0.42, "Y", 1.0, big @ Matrix.Translation((0.17, 0.0, 0.0)))
    # trunk, bent a little over the sword
    lean = big @ Matrix.Translation((0, 0.03, 0.46)) @ Matrix.Rotation(math.radians(13), 4, "X") @ Matrix.Diagonal((1.22, 0.86, 1.0, 1.0))
    piece.lathe("ashlar", [(0.19, -0.02), (0.165, 0.14), (0.185, 0.24), (0.225, 0.40), (0.225, 0.52), (0.17, 0.62), (0.08, 0.68)], 24, smooth=True, frame=lean)
    piece.lathe("trim", [(0.20, 0.10), (0.21, 0.125), (0.20, 0.155)], 24, smooth=True, frame=lean)
    for turn, tall in ((-60, 0.30), (-25, 0.33), (25, 0.33), (60, 0.30)):
        spin = big @ Matrix.Translation((0, 0.03, 0.56)) @ Matrix.Rotation(math.radians(turn), 4, "Z")
        piece.block("trim", (0, -0.21, -tall * 0.45), (0.125, 0.045, tall), (-14, 0, 0), 0.02, frame=spin)
    # the plates over it: a keel down the breast, two ribs under it, the gorget
    piece.prism("trim", [(-0.030, 0.17), (0.030, 0.17), (0.012, 0.55), (-0.012, 0.55)], -0.245, -0.16, "Y", 1.0, lean)
    for high, wide in ((0.19, 0.205), (0.25, 0.215)):
        piece.lathe("trim", [(wide - 0.02, high), (wide, high + 0.012), (wide + 0.004, high + 0.03), (wide - 0.015, high + 0.042)], 24, smooth=True, frame=lean)
    piece.lathe("trim", [(0.19, 0.555), (0.185, 0.60), (0.125, 0.66), (0.135, 0.70), (0.11, 0.70)], 24, smooth=True, frame=lean)
    # arms, down to the hands on the pommel
    for side in (-1, 1):
        shoulder, elbow, hand = (side * 0.27, -0.10, 1.03), (side * 0.30, -0.33, 0.78), (side * 0.045, -0.555, 0.80)
        limb(shoulder, elbow, 0.080, 0.066)
        limb(elbow, hand, 0.070, 0.046)
        cap = big @ Matrix.Translation(shoulder) @ Matrix.Rotation(math.radians(side * 24), 4, "Y")
        piece.lathe("trim", [(0.150, -0.07), (0.158, 0.0), (0.12, 0.085), (0.03, 0.125)], 18, smooth=True, frame=cap)
        piece.lathe("trim", [(0.118, -0.18), (0.134, -0.125), (0.128, -0.12), (0.146, -0.07)], 18, smooth=True, frame=cap)
        # lames down the upper arm, a cop on the elbow, a cuff at the wrist
        arm, fore = Vector(elbow) - Vector(shoulder), Vector(hand) - Vector(elbow)
        for start, way, rings in ((shoulder, arm, ((0.50, 0.092), (0.66, 0.088))), (elbow, fore, ((-0.10, 0.082), (0.0, 0.094), (0.66, 0.066), (0.76, 0.072)))):
            for share, radius in rings:
                ring = big @ Matrix.Translation(Vector(start) + way * share) @ way.to_track_quat("Z", "Y").to_matrix().to_4x4()
                piece.lathe("trim", [(radius * 0.86, -0.020), (radius, -0.012), (radius * 1.03, 0.012), (radius * 0.86, 0.024)], 14, smooth=True, frame=ring)
        piece.block("trim", (side * 0.035, -0.565, 0.795), (0.085, 0.10, 0.075), chamfer=0.02, **stone)
    # the helm, bowed, its face struck away
    head = big @ Matrix.Translation((0, -0.205, 1.12)) @ Matrix.Rotation(math.radians(20), 4, "X")
    piece.lathe("ashlar", [(0.10, -0.03), (0.125, 0.03), (0.13, 0.15), (0.125, 0.24), (0.09, 0.29), (0.02, 0.305)], 20, smooth=True, frame=head)
    piece.lathe("trim", [(0.137, 0.20), (0.137, 0.235)], 20, smooth=True, frame=head)
    for x, z, size in ((0.0, 0.12, 0.085), (0.045, 0.07, 0.06), (-0.05, 0.075, 0.07), (0.02, 0.17, 0.06), (-0.04, 0.155, 0.055)):
        piece.block("rock", (x, -0.118, z), (size, 0.04, size), (0, piece.random.uniform(0, 60), 0), 0.01, 0.008, shade=0.7, frame=head)
    # the sword, and the cloak down his back in long folds
    piece.block("rock", (0, -0.57, 0.36), (0.075, 0.030, 0.80), chamfer=0.012, shade=1.2, **stone)
    piece.block("trim", (0, -0.57, 0.70), (0.40, 0.055, 0.05), chamfer=0.015, **stone)
    piece.block("trim", (0, -0.57, 0.85), (0.07, 0.07, 0.07), (0, 45, 0), 0.02, **stone)
    for index in range(18):
        x = -0.289 + index * 0.034
        out = 0.028 * (1.0 + math.sin(index * 1.35)) - 0.9 * x * x
        piece.prism("ashlar", [(0.13 - out * 0.3, 1.08), (0.24 + out, 0.60), (0.47 + out, 0.0), (0.36 + out, 0.0), (0.10, 0.62), (0.05, 1.04)], x - 0.018, x + 0.018, "X", 0.8 + 0.12 * math.sin(index * 1.35), big)
    piece.scatter("rock", 9, (1.2, 0.8), (0.14, 0.4), 0.1, (1.5, -3.6, 0.0))
    piece.solid((-2.5, -2.9, SINK), (2.5, 2.5, 1.15))
    piece.solid((-1.4, -2.4, 1.1), (1.4, 2.0, 5.0))


def oath_gate(piece: Piece) -> None:
    """Seven metres of gate in the thickness of a wall. Outside (-Y) thirteen swords stand before it, each with a helm;
    inside (+Y) the beam is still in its brackets."""
    for side in (-1, 1):
        low, high = sorted((side * GATE_HALF, side * (GATE_HALF + 0.85)))
        for row in range(11):
            tall = 0.52
            wide = 0.95 if row % 2 else 0.80
            piece.block("trim", (side * (GATE_HALF + wide / 2 - 0.02), 0.0, SINK + 0.6 + row * tall), (wide, 1.9 + 0.12 * (row % 2), tall - 0.02), chamfer=0.05, jitter=0.012)
        piece.solid((low, -1.0, SINK), (high, 1.0, 6.2))

    piece.arch_ring(GATE_HALF * 2.0, GATE_TALL - 0.6, 0.62, -0.95, 0.95, 0.6, "trim", 8)
    # the leaves, each of seven oak boards, iron across them
    for side in (-1, 1):
        for index in range(7):
            x = side * (0.22 + index * 0.425)
            top = GATE_TALL - 0.6 + math.sqrt(max(0.0, 3.72 ** 2 - (abs(x) + 0.72) ** 2)) - 0.06
            piece.span("plank", (x - 0.205, -0.52, 0.03), (x + 0.205, 0.50 + 0.02 * (index % 2), top), 0.015, piece.random.uniform(0.45, 0.65))
        for high in (0.7, 2.2, 3.7):
            low, far = sorted((side * 0.06, side * (GATE_HALF - 0.04)))
            piece.span("iron", (low, -0.60, high - 0.10), (far, -0.49, high + 0.10), 0.02, 1.1)
            piece.span("iron", (low, 0.49, high - 0.10), (far, 0.57, high + 0.10), 0.02, 1.1)
            for index in range(6):
                piece.block("rust", (side * (0.3 + index * 0.5), -0.61, high), (0.10, 0.07, 0.10), (0, 45, 0), 0.02)
    piece.solid((-GATE_HALF, -0.6, SINK), (GATE_HALF, 0.6, 6.2))
    # inside: the beam, its brackets and the chain round them
    piece.beam("wood", (-2.9, 0.80, 1.62), (2.9, 0.80, 1.56), 0.42, 0.40, 0.6, 0.04)
    for x in (-2.4, -0.8, 0.8, 2.4):
        piece.block("iron", (x, 0.80, 1.36), (0.20, 0.60, 0.10), chamfer=0.02)
        piece.block("iron", (x, 1.08, 1.58), (0.20, 0.09, 0.62), chamfer=0.02)
    chain(piece, (-1.3, 1.12, 1.85), (1.35, 1.12, 1.30), 0.30)
    chain(piece, (-1.25, 1.10, 1.25), (1.25, 1.12, 1.88), 0.30)
    # outside: the marks of whoever asked to be let in, and what they left
    for index in range(16):
        x, z = piece.random.uniform(-2.7, 2.7), piece.random.uniform(0.7, 2.2)
        piece.block("dark", (x, -0.53, z), (0.028, 0.02, piece.random.uniform(0.25, 0.6)), (0, piece.random.uniform(-32, 32), 0), 0.0)
    for index in range(13):
        turn = math.radians(-78 + index * 13.0)
        reach = 3.3 + 0.5 * (index % 2)
        x, y = math.sin(turn) * reach * 1.12, -1.7 - math.cos(turn) * reach * 0.75
        lean = (piece.random.uniform(-0.12, 0.12), piece.random.uniform(-0.05, 0.14))
        sword(piece, (x, y, 0.0), 0.25, lean, 1.18)
        helm(piece, (x + lean[0] * 1.3, y + lean[1] * 1.3, 1.24), 1.15, (piece.random.uniform(-12, 4), 0, piece.random.uniform(-25, 25) + math.degrees(turn) * 0.3 + 180.0))


def shield_wall(piece: Piece) -> None:
    """A board with fourteen shields in two rows; thirteen are split, the last was never used. Hangs on +Y."""
    piece.span("wood", (-1.85, 0.02, 0.55), (1.85, 0.12, 2.75), 0.02, 0.5)
    for high in (0.5, 1.65, 2.8):
        piece.beam("wood", (-1.95, -0.02, high), (1.95, -0.02, high), 0.10, 0.14, 0.7)

    for index in range(14):
        x, z = -1.5 + (index % 7) * 0.5, 2.22 if index < 7 else 1.12
        whole = index == 13
        outline = [(-0.19, 0.25), (-0.20, -0.02), (-0.12, -0.20), (0.0, -0.31), (0.12, -0.20), (0.20, -0.02), (0.19, 0.25)]
        if whole:
            piece.prism("gold", [(x + a * 1.08, z + b * 1.08) for a, b in outline], -0.055, 0.03, "Y", 0.9)
            piece.prism("cloth", [(x + a * 0.92, z + b * 0.92) for a, b in outline], -0.075, 0.0, "Y", 1.3)
            piece.block("gold", (x, -0.085, z), (0.035, 0.03, 0.42), chamfer=0.0)
            piece.block("gold", (x, -0.085, z + 0.08), (0.26, 0.03, 0.035), chamfer=0.0)
            continue
        cut = piece.random.uniform(-0.05, 0.05)
        for side in (-1, 1):
            half = [(max(min(a, 9), cut + 0.012) if side > 0 else min(a, cut - 0.012), b) for a, b in outline]
            tilt = Matrix.Translation((x + side * 0.02, 0, z)) @ Matrix.Rotation(math.radians(side * piece.random.uniform(2, 9)), 4, "Y")
            if side < 0 and index % 4 == 1:
                continue  # half of it is gone
            piece.prism("iron", half, -0.055, 0.0, "Y", 1.0 + 0.3 * (index % 3 == 0), tilt)
            piece.prism("rust", [(a * 0.86, b * 0.86) for a, b in half], -0.07, -0.02, "Y", piece.random.uniform(0.7, 1.1), tilt)


def lying_knight(piece: Piece, high: float, slot: str = "trim") -> None:
    """The stone knight on a lid, hands on the sword that lies along him; head at +Y."""
    lift = Matrix.Translation((0, 0, high))
    piece.block(slot, (0, 0.30, 0.11), (0.52, 0.62, 0.24), chamfer=0.09, frame=lift)
    piece.block(slot, (0, -0.12, 0.10), (0.42, 0.34, 0.20), chamfer=0.07, frame=lift)
    for side in (-1, 1):
        piece.beam(slot, (side * 0.12, -0.20, high + 0.09), (side * 0.10, -0.98, high + 0.07), 0.17, 0.16, 1.0, 0.05)
        piece.block(slot, (side * 0.11, -1.03, 0.13), (0.13, 0.10, 0.24), chamfer=0.03, frame=lift)
        piece.beam(slot, (side * 0.33, 0.48, high + 0.10), (side * 0.30, 0.10, high + 0.14), 0.13, 0.13, 1.0, 0.04)
        piece.beam(slot, (side * 0.30, 0.10, high + 0.15), (side * 0.03, 0.18, high + 0.27), 0.10, 0.10, 1.0, 0.03)
    piece.block("ashlar", (0, 0.86, 0.06), (0.50, 0.34, 0.12), chamfer=0.04, frame=lift)
    head = Matrix.Translation((0, 0.74, high + 0.18)) @ Matrix.Rotation(math.radians(-90), 4, "X")
    piece.lathe(slot, [(0.11, -0.06), (0.135, 0.02), (0.135, 0.16), (0.10, 0.23)], 8, frame=head)
    piece.block("rock", (0, -0.26, 0.29), (0.06, 1.10, 0.03), chamfer=0.01, shade=1.2, frame=lift)
    piece.block("rock", (0, 0.24, 0.29), (0.32, 0.05, 0.05), chamfer=0.01, shade=1.2, frame=lift)


def tomb_box(piece: Piece) -> None:
    half, long, tall = TOMB
    piece.span("trim", (-half - 0.14, -long - 0.14, SINK), (half + 0.14, long + 0.14, 0.14), 0.04, 0.9)
    for side in (-1, 1):
        low, high = sorted((side * (half - 0.13), side * half))
        piece.span("ashlar", (low, -long, 0.1), (high, long, tall - 0.12), 0.02, 0.95)
        low, high = sorted((side * (long - 0.13), side * long))
        piece.span("ashlar", (-half, low, 0.1), (half, high, tall - 0.12), 0.02, 0.9)
        for index in range(5):
            piece.block("trim", (side * (half + 0.02), -1.0 + index * 0.5, 0.46), (0.08, 0.30, 0.56), chamfer=0.03)
    piece.span("dark", (-half + 0.1, -long + 0.1, 0.12), (half - 0.1, long - 0.1, 0.2), 0.0)
    piece.solid((-half - 0.1, -long - 0.1, 0.0), (half + 0.1, long + 0.1, tall))


def tomb_lid(piece: Piece) -> None:
    half, long, _tall = TOMB
    piece.block("trim", (0, 0, 0.0), (half * 2 + 0.16, long * 2 + 0.16, 0.16), chamfer=0.04)
    lying_knight(piece, 0.07)


def tomb_empty(piece: Piece) -> None:
    """Opened from inside: the lid slid over the foot and broke on the ground, nobody within."""
    tomb_box(piece)
    half, long, tall = TOMB
    # from the rim of the foot (-Y) down to the ground, in two pieces that no longer meet
    for start, end, drop, tip in (((0.0, -long + 0.12), (0.03, -long - 1.10), 0.0, 1.5), ((0.05, -long - 1.22), (-0.06, -long - 2.36), 0.02, -4.0)):
        high = [tall + 0.03 - 0.40 * (-long + 0.12 - y) - drop for y in (start[1], end[1])]
        way = Vector((end[0] - start[0], end[1] - start[1], high[1] - high[0]))
        side = Matrix.Translation(((start[0] + end[0]) / 2, (start[1] + end[1]) / 2, sum(high) / 2)) @ way.to_track_quat("-Y", "Z").to_matrix().to_4x4() @ Matrix.Rotation(math.radians(tip), 4, "Y")
        piece.block("trim", (0, 0, 0), (half * 2 + 0.10, way.length, 0.15), chamfer=0.04, jitter=0.02, frame=side)
        # what is left of the knight carved on it: the trunk on one, the legs on the other
        piece.block("trim", (0, 0.05, 0.12), (0.46 if drop == 0.0 else 0.32, way.length * 0.8, 0.16), chamfer=0.07, frame=side)
    piece.scatter("rock", 6, (0.5, 0.5), (0.07, 0.18), 0.05, (0.0, -long - 1.2, 0.0))
    piece.solid((-half - 0.05, -long - 1.2, 0.0), (half + 0.05, -long, 0.75))
    piece.solid((-half - 0.05, -long - 2.3, 0.0), (half + 0.05, -long - 1.2, 0.32))


def feast_table(piece: Piece) -> None:
    """Seven metres laid for fourteen: thirteen places never touched, the head of the table drunk dry."""
    for index in range(3):
        y = -0.36 + index * 0.36
        for start, end in ((-3.5, 0.2 - 0.3 * index), (0.22 - 0.3 * index, 3.5)):
            piece.span("plank", (start, y - 0.175, 0.80), (end, y + 0.175, 0.87), 0.01, piece.random.uniform(0.6, 0.85))
    for x in (-2.9, 0.0, 2.9):
        for side in (-1, 1):
            piece.beam("wood", (x, side * 0.42, 0.0), (x, side * 0.12, 0.80), 0.12, 0.12, 0.6)
        piece.beam("wood", (x, -0.45, 0.74), (x, 0.45, 0.74), 0.12, 0.12, 0.6)
    piece.span("cloth", (-3.2, -0.17, 0.872), (3.0, 0.17, 0.884), 0.0, 1.2)
    piece.solid((-3.5, -0.55, 0.0), (3.5, 0.55, 0.88))

    for index in range(14):
        if index == 13:
            x, y, turn = -3.2, 0.0, 90
        else:
            x, y, turn = -2.6 + (index % 7) * 0.88 + 0.44 * (index >= 7), (-0.36 if index < 7 else 0.36), 0 if index < 7 else 180
        piece.lathe("iron", [(0.13, 0.875), (0.15, 0.895)], 9, (x, y, 0), 1.2)
        side = 0.21
        piece.lathe("gold", [(0.045, 0.875), (0.018, 0.90), (0.018, 0.95), (0.05, 0.99), (0.055, 1.06)], 7, (x + side, y * 0.75, 0))
        # a stool pushed straight under, or thrown back
        away = 0.86 if index % 5 else 1.35
        base = Matrix.Translation((x if index < 13 else -4.1, (math.copysign(away, y) if index < 13 else 0.0), 0.0))
        if not index % 5:
            base = base @ Matrix.Translation((0, 0, 0.18)) @ Matrix.Rotation(math.radians(80 + index), 4, "Y")
        piece.lathe("plank", [(0.19, 0.42), (0.19, 0.47)], 8, shade=0.8, frame=base)
        for leg in range(3):
            turn_ = math.tau * leg / 3
            foot = base @ Vector((math.cos(turn_) * 0.19, math.sin(turn_) * 0.19, 0.0))
            piece.beam("wood", foot, base @ Vector((math.cos(turn_) * 0.10, math.sin(turn_) * 0.10, 0.43)), 0.04, 0.04, 0.7, 0.0)
    piece.lathe("bone", [(0.05, 0.88), (0.13, 0.92), (0.10, 1.02), (0.0, 1.05)], 7, (0.35, 0.02, 0))
    for x in (-1.9, -0.5, 1.3, 2.5):
        for step in range(3):
            piece.lathe("bone", [(0.022, 0.88), (0.022, 0.98 + 0.05 * step)], 6, (x + step * 0.07 - 0.07, 0.03 * (step - 1), 0))


# ---------- what works ----------


def headframe(piece: Piece) -> None:
    """Over the lift's shaft (8 x 8 m): four raking legs, two wheels and the chains that go down the well."""
    for x in (-1, 1):
        for y in (-1, 1):
            piece.beam("wood", (x * 4.45, y * 4.45, 0.0), (x * 1.5, y * 1.9, 6.6), 0.42, 0.42, 0.6, 0.05)
            piece.block("trim", (x * 4.45, y * 4.45, 0.12), (0.85, 0.85, 0.5), chamfer=0.08)
            piece.solid((x * 4.45 - 0.35, y * 4.45 - 0.35, 0.0), (x * 4.45 + 0.35, y * 4.45 + 0.35, 2.4))
    for high, reach_x, reach_y in ((2.6, 3.28, 3.45), (6.6, 1.5, 1.9)):
        for side in (-1, 1):
            piece.beam("wood", (-reach_x - 0.3, side * reach_y, high), (reach_x + 0.3, side * reach_y, high), 0.30, 0.34, 0.65, 0.04)
            piece.beam("wood", (side * reach_x, -reach_y - 0.3, high + 0.2), (side * reach_x, reach_y + 0.3, high + 0.2), 0.30, 0.30, 0.55, 0.04)
    for side in (-1, 1):
        piece.beam("wood", (-3.2, side * 3.42, 2.7), (1.5, side * 1.95, 6.5), 0.20, 0.20, 0.55, 0.03)
        piece.beam("wood", (3.2, side * 3.42, 2.7), (-1.5, side * 1.95, 6.5), 0.20, 0.20, 0.5, 0.03)
    for x in (-0.75, 0.75):
        wheel(piece, (0, 0, 0), 1.75, 0.22, 18, frame=Matrix.Translation((x, 0, 7.0)) @ Matrix.Rotation(math.pi / 2, 4, "Z"))
        for side in (-1, 1):
            chain(piece, (x, side * 1.62, 7.0), (x, side * 1.62, -0.2), 0.34)
            for low in range(4):
                piece.beam("rust", (x, side * 1.62, -0.2 - low * 4.0), (x, side * 1.62, -4.2 - low * 4.0), 0.07, 0.07, 0.8, 0.0)
    piece.beam("iron", (-1.7, 0, 7.0), (1.7, 0, 7.0), 0.20, 0.20, 1.0, 0.04)
    for side in (-1, 1):
        piece.beam("wood", (side * 1.5, 0, 6.6), (side * 1.5, 0, 7.4), 0.35, 0.35, 0.6, 0.04)
    # a little roof over the wheels, half its slates gone
    for side in (-1, 1):
        for row in range(4):
            for column in range(5):
                if piece.random.random() < 0.28:
                    continue
                piece.block("slate", (-1.9 + column * 0.95, side * (0.38 + row * 0.62), 9.72 - row * 0.44), (0.9, 0.78, 0.06), (side * -35, 0, piece.random.uniform(-3, 3)), 0.0)
        for x in (-2.1, 0.0, 2.1):
            piece.beam("wood", (x, side * 2.55, 8.05), (x, 0.0, 9.85), 0.14, 0.14, 0.6, 0.0)
        for x in (-1.5, 1.5):
            piece.beam("wood", (x, side * 1.9, 6.6), (x, side * 1.9, 8.55), 0.18, 0.18, 0.6, 0.0)
    piece.beam("wood", (-2.4, 0, 9.88), (2.4, 0, 9.88), 0.16, 0.16, 0.6, 0.0)
    for x in (-1.5, 1.5):
        piece.beam("wood", (x, -1.9, 8.5), (x, 1.9, 8.5), 0.16, 0.16, 0.6, 0.0)


def crucible(piece: Piece) -> None:
    """The armourers' melt still hot after all these years, hung from a crane over its mould."""
    piece.block("trim", (0.0, 1.55, 0.15), (1.2, 1.2, 0.6), chamfer=0.08)
    piece.beam("wood", (0.0, 1.55, 0.2), (0.0, 1.55, 4.3), 0.36, 0.36, 0.6, 0.05)
    piece.beam("wood", (0.0, 1.9, 4.05), (0.0, -0.9, 4.25), 0.28, 0.30, 0.6, 0.04)
    piece.beam("wood", (0.0, 1.5, 2.6), (0.0, 0.1, 4.05), 0.20, 0.20, 0.6, 0.03)
    chain(piece, (0, -0.35, 4.1), (0, -0.35, 2.65), 0.24)
    for side in (-1, 1):
        chain(piece, (0, -0.35, 2.65), (side * 0.55, -0.35, 2.05), 0.18)
    pot = Matrix.Translation((0, -0.35, 1.15)) @ Matrix.Rotation(math.radians(9), 4, "X")
    piece.lathe("iron", [(0.34, 0.0), (0.56, 0.14), (0.62, 0.55), (0.60, 0.86), (0.68, 0.92), (0.52, 0.92)], 12, shade=0.9, frame=pot)
    piece.lathe("ember", [(0.52, 0.86), (0.50, 0.935)], 12, frame=pot)
    piece.lathe("rust", [(0.65, 0.50), (0.65, 0.60)], 12, frame=pot)
    # the mould: a trough shaped like a breastplate, still glowing, and slag round it
    piece.span("trim", (-0.95, -1.25, SINK), (0.95, 0.55, 0.42), 0.06, 0.8)
    piece.prism("ember", [(-0.45, -1.0), (0.45, -1.0), (0.62, -0.45), (0.38, 0.25), (-0.38, 0.25), (-0.62, -0.45)], 0.40, 0.435, "Z")
    piece.beam("ember", (0.0, -0.88, 1.98), (0.0, -0.86, 0.43), 0.055, 0.055, 1.0, 0.0)
    for index in range(7):
        turn = index * 0.9
        piece.block("rust", (math.cos(turn) * 1.25, -0.35 + math.sin(turn) * 1.2, 0.05), (0.28, 0.2, 0.14), (0, 8, index * 40), 0.03, 0.03)
    wheel(piece, (0.55, 1.55, 1.35), 0.42, 0.10, 10, "iron", 4)
    piece.solid((-0.98, -1.28, 0.0), (0.98, 0.58, 2.1))
    piece.solid((-0.6, 0.95, 0.0), (0.6, 2.15, 4.0))


def drain_mouth(piece: Piece) -> None:
    """A culvert in a wall (+Y), iron teeth over it, and what still falls out of it into the canal."""
    for index in range(10):
        turn = math.pi * index / 9.0
        piece.block("trim", (math.cos(turn) * 0.92, -0.12, 1.45 + math.sin(turn) * 0.92), (0.34, 0.5, 0.32), (0, -math.degrees(turn), 0), 0.04, 0.01)
    piece.lathe("dark", [(0.76, -0.02), (0.76, 0.02)], 14, frame=Matrix.Translation((0, 0.03, 1.45)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
    piece.span("trim", (-1.05, -0.5, 0.62), (1.05, 0.1, 0.82), 0.04)
    for index in range(4):
        x = -0.48 + index * 0.32
        piece.beam("rust", (x, -0.2, 0.8), (x, -0.2, 1.45 + math.sqrt(max(0.0, 0.8 ** 2 - x ** 2))), 0.05, 0.05, 1.0, 0.0)
    fall = [(-0.42, 0.80), (-0.60, 0.74), (-0.72, 0.45), (-0.78, 0.0), (-0.68, 0.0), (-0.62, 0.42), (-0.52, 0.66), (-0.42, 0.70)]
    piece.prism("sewage", fall, -0.62, 0.62, "X", 1.0)
    piece.prism("sewage", [(math.cos(math.tau * i / 14) * 1.15, -0.95 + math.sin(math.tau * i / 14) * 0.7) for i in range(14)], 0.13, 0.155, "Z")


def fire_bowl(piece: Piece) -> None:
    """A watch-fire on its pillar: the iron bowl laid with wood, cold (OathFire lights it)."""
    piece.span("trim", (-0.6, -0.6, SINK), (0.6, 0.6, 0.28), 0.06)
    piece.lathe("ashlar", [(0.42, 0.25), (0.30, 0.42), (0.27, 1.10), (0.38, 1.28)], 8)
    piece.lathe("iron", [(0.22, 1.26), (0.52, 1.40), (0.70, 1.66), (0.74, 1.70), (0.64, 1.70), (0.45, 1.50)], 12)
    for index in range(3):
        turn = math.tau * index / 3
        piece.beam("iron", (math.cos(turn) * 0.34, math.sin(turn) * 0.34, 0.9), (math.cos(turn) * 0.66, math.sin(turn) * 0.66, 1.62), 0.05, 0.05, 1.0, 0.0)
    for index in range(7):
        turn = index * 0.95
        piece.beam("wood", (math.cos(turn) * 0.42, math.sin(turn) * 0.42, 1.60), (-math.cos(turn) * 0.16, -math.sin(turn) * 0.16, 1.98), 0.09, 0.09, 0.4, 0.0)
    piece.solid((-0.55, -0.55, 0.0), (0.55, 0.55, 1.7))


# ---------- traps ----------


def blade_frame(piece: Piece) -> None:
    """The beam a pendulum hangs from, across a one-square way (3.2 m between its walls); the blade swings in front."""
    for side in (-1, 1):
        piece.beam("wood", (side * 1.46, 0.30, 0.0), (side * 1.46, 0.30, 3.05), 0.24, 0.26, 0.6, 0.03)
        piece.beam("wood", (side * 1.46, 0.30, 2.2), (side * 0.8, 0.30, 3.0), 0.14, 0.14, 0.6, 0.02)
        piece.solid((side * 1.46 - 0.13, 0.16, 0.0), (side * 1.46 + 0.13, 0.44, 3.0))
        piece.beam("iron", (side * 0.2, 0.36, 3.02), (side * 0.2, -0.12, 2.95), 0.07, 0.16, 1.0, 0.0)
    piece.beam("wood", (-1.62, 0.30, 3.12), (1.62, 0.30, 3.12), 0.26, 0.28, 0.6, 0.03)
    piece.beam("iron", (-0.28, 0, 2.95), (0.28, 0, 2.95), 0.09, 0.09, 1.0, 0.0)
    piece.block("dark", (0.0, 0.0, 0.004), (2.9, 0.16, 0.012), chamfer=0.0)  # the groove it has worn


def blade(piece: Piece) -> None:
    """The pendulum, hung from its origin: a shaft and a crescent with its edge down and to both sides."""
    piece.beam("iron", (0, 0, 0.10), (0, 0, -1.85), 0.075, 0.075, 1.0, 0.0)
    piece.block("iron", (0, 0, 0), (0.16, 0.20, 0.20), chamfer=0.03)
    piece.block("rust", (0, 0, -1.78), (0.20, 0.14, 0.32), chamfer=0.03)
    outer = [(math.sin(math.radians(turn)) * 0.66, -1.78 - math.cos(math.radians(turn)) * 0.68) for turn in range(-84, 85, 14)]
    inner = [(math.sin(math.radians(turn)) * 0.42, -1.72 - math.cos(math.radians(turn)) * 0.34) for turn in range(84, -85, -28)]
    piece.prism("iron", outer + inner, -0.035, 0.035, "Y", 1.5)
    edge = [(x * 1.06, -1.78 + (z + 1.78) * 1.07) for x, z in outer]
    piece.prism("rust", edge + outer[::-1], -0.012, 0.012, "Y", 1.6)


def bolt_mouth(piece: Piece) -> None:
    """Three slits in a stone face, an iron mouth round each. Hangs on +Y, shoots to -Y."""
    piece.span("trim", (-0.95, -0.22, 0.55), (0.95, 0.12, 1.75), 0.05, 0.8)
    for x in (-0.58, 0.0, 0.58):
        piece.lathe("rust", [(0.19, -0.05), (0.21, 0.03), (0.15, 0.09)], 8, frame=Matrix.Translation((x, -0.22, 1.15)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
        piece.block("dark", (x, -0.31, 1.15), (0.17, 0.03, 0.17), (0, 45, 0), 0.0)
        for side in (-1, 1):
            piece.beam("bone", (x + side * 0.08, -0.33, 1.26), (x + side * 0.03, -0.35, 1.17), 0.035, 0.035, 1.0, 0.0)


def bolt_plate(piece: Piece) -> None:
    """The stone that gives under a foot, a hand's width proud of the paving."""
    piece.span("rust", (-0.86, -0.66, -0.12), (0.86, 0.66, 0.012), 0.0, 0.8)
    piece.span("trim", (-0.80, -0.60, -0.10), (0.80, 0.60, 0.055), 0.03, 1.25)
    for x, y in ((-0.55, -0.38), (0.55, -0.38), (-0.55, 0.38), (0.55, 0.38)):
        piece.block("dark", (x, y, 0.056), (0.12, 0.12, 0.012), (0, 0, 45), 0.0)


def bolt(piece: Piece) -> None:
    piece.beam("wood", (0, 0.42, 0), (0, -0.30, 0), 0.032, 0.032, 0.8, 0.0)
    piece.prism("iron", [(-0.045, -0.28), (0.045, -0.28), (0.0, -0.48)], -0.012, 0.012, "Z", 1.3)
    for turn in (0, 90):
        piece.block("cloth", (0, 0.32, 0), (0.12, 0.16, 0.008), (0, turn, 0), 0.0)


def spike_bed(piece: Piece) -> None:
    """A grating three metres across, each hole with its spike under it."""
    piece.span("rust", (-1.5, -0.95, -0.2), (1.5, 0.95, 0.015), 0.0, 0.7)
    for index in range(6):
        x = -1.25 + index * 0.5
        for row in range(4):
            piece.block("dark", (x, -0.72 + row * 0.48, 0.017), (0.17, 0.17, 0.012), (0, 0, 45), 0.0)
    for side in (-1, 1):
        piece.span("iron", (-1.55, side * 0.98 - 0.06, -0.1), (1.55, side * 0.98 + 0.06, 0.05), 0.01)
        piece.span("iron", (side * 1.53 - 0.06, -1.0, -0.1), (side * 1.53 + 0.06, 1.0, 0.05), 0.01)


def spikes(piece: Piece) -> None:
    for index in range(6):
        for row in range(4):
            tall = 0.95 + piece.random.uniform(-0.06, 0.06)
            piece.lathe("iron", [(0.055, -0.1), (0.045, tall * 0.6), (0.0, tall)], 5, (-1.25 + index * 0.5, -0.72 + row * 0.48, 0), 1.25)


# ---------- the outline of the place ----------


def bartizan(piece: Piece) -> None:
    """A round turret hung on an outer corner: 6.4 m from its corbels to its broken tip; origin at the walk's height."""
    piece.lathe("trim", [(0.25, -2.4), (0.6, -1.9), (0.75, -1.5), (1.05, -1.05), (1.18, -0.6), (1.35, -0.2), (1.35, 0.0)], 10, shade=0.9)
    piece.lathe("rubble", [(1.25, -0.05), (1.22, 2.3)], 10, shade=0.95)
    piece.lathe("trim", [(1.42, 2.2), (1.42, 2.45)], 10)
    for index in range(5):
        turn = math.tau * (index + 0.5) / 5
        spin = Matrix.Rotation(turn, 4, "Z")
        piece.block("dark", (0, -1.20, 1.25), (0.16, 0.12, 0.95), chamfer=0.0, frame=spin)
        piece.block("trim", (0, -1.22, 0.70), (0.42, 0.16, 0.14), chamfer=0.02, frame=spin)
    piece.lathe("slate", [(1.62, 2.38), (1.05, 3.35), (0.55, 4.45), (0.10, 5.5)], 10, shade=0.95)
    piece.beam("iron", (0, 0, 5.3), (0, 0, 6.5), 0.06, 0.06, 1.0, 0.0)
    piece.prism("cloth", [(0.02, 6.4), (1.05, 6.25), (0.62, 6.08), (1.0, 5.82), (0.02, 5.92)], -0.015, 0.015, "Y")


def hoarding(piece: Piece) -> None:
    """Four metres of boarded gallery hung outside a parapet (-Y), from which they dropped stones."""
    for x in (-1.85, 0.0, 1.85):
        piece.beam("wood", (x, 0.35, -0.12), (x, -1.45, -0.12), 0.18, 0.22, 0.6, 0.0)
        piece.beam("wood", (x, -0.1, -1.25), (x, -1.25, -0.2), 0.14, 0.14, 0.6, 0.0)
        piece.beam("wood", (x, -1.38, 0.0), (x, -1.38, 2.0), 0.14, 0.14, 0.6, 0.0)
    for index in range(9):
        x = -1.78 + index * 0.445
        top = 1.9 if index not in (2, 6) else 1.15
        piece.span("plank", (x - 0.215, -1.50, -0.06), (x + 0.215, -1.44, top + piece.random.uniform(-0.05, 0.05)), 0.0, piece.random.uniform(0.6, 0.95))
    piece.span("plank", (-2.0, -1.45, -0.05), (2.0, 0.3, 0.03), 0.0, 0.7)
    for column in range(6):
        for row in range(3):
            if piece.random.random() < 0.12:
                continue
            piece.block("slate", (-1.67 + column * 0.667, -1.45 + row * 0.62, 2.06 + row * 0.30), (0.64, 0.74, 0.05), (26, 0, piece.random.uniform(-3, 3)), 0.0)


def rose_window(piece: Piece) -> None:
    """The gable over the throne, 13 m wide: a round window half fallen, some of its glass still in it. Origin on top of
    the hall's wall."""
    middle, radius = 5.2, 3.7
    count = 22

    for index in range(count):
        if index in (3, 4, 5, 6):
            continue  # that side fell in
        turn = math.tau * index / count
        spin = Matrix.Translation((0, 0, middle)) @ Matrix.Rotation(-turn, 4, "Y")
        piece.block("trim", (radius + 0.36, 0, 0), (0.75, 0.95 + 0.08 * (index % 2), math.tau * (radius + 0.36) / count * 0.97), chamfer=0.05, jitter=0.015, frame=spin)
    for index in range(12):
        if index in (2, 3):
            continue
        turn = math.tau * index / 12
        spin = Matrix.Translation((0, 0, middle)) @ Matrix.Rotation(-turn, 4, "Y")
        long = radius - 0.85 if index not in (1, 4) else 1.2
        piece.block("trim", (0.85 + long / 2, 0, 0), (long, 0.34, 0.24), chamfer=0.04, frame=spin)
        if index not in (1, 4):
            lobe = Matrix.Translation((0, 0, middle)) @ Matrix.Rotation(-turn - math.tau / 24, 4, "Y")
            piece.block("trim", (radius - 0.42, 0, 0), (0.26, 0.30, 1.35), chamfer=0.05, frame=lobe)
            if index in (0, 5, 6, 8, 9, 11):
                piece.prism("crystal", [(1.0, -0.12), (radius - 0.55, -0.62), (radius - 0.55, 0.62), (1.0, 0.12)], -0.02, 0.02, "Y", piece.random.uniform(0.7, 1.2), lobe)
    for index in range(10):
        spin = Matrix.Translation((0, 0, middle)) @ Matrix.Rotation(-math.tau * index / 10, 4, "Y")
        piece.block("trim", (0.80, 0, 0), (0.26, 0.40, 0.50), chamfer=0.04, frame=spin)
    # the wall round it, stepping up from both ends
    for side in (-1, 1):
        for row in range(12 if side < 0 else 7):
            low = row * 0.72
            across = max(0.0, (radius + 0.55) ** 2 - (low + 0.36 - middle) ** 2) ** 0.5
            far = 6.6 - row * 0.40
            near = across if across > 0.0 else 0.0
            if far - near < 0.3:
                continue
            piece.block("ashlar", (side * (near + far) / 2.0, 0, low + 0.36), (far - near + 0.1, 0.85, 0.71), chamfer=0.05, jitter=0.02)
            piece.block("trim", (side * (far + 0.02), 0, low + 0.42), (0.5, 1.05, 0.5), (0, 0, piece.random.uniform(-3, 3)), 0.05, 0.02)
    piece.span("trim", (-6.9, -0.6, -0.1), (6.9, 0.6, 0.16), 0.05)
    piece.scatter("trim", 7, (1.6, 0.35), (0.3, 0.6), 0.25, (4.6, 0.0, 0.15))


PIECES = {
    "oath_colossus": colossus,
    "oath_gate": oath_gate,
    "oath_shields": shield_wall,
    "oath_tomb_box": tomb_box,
    "oath_tomb_lid": tomb_lid,
    "oath_tomb_empty": tomb_empty,
    "oath_table": feast_table,
    "oath_headframe": headframe,
    "oath_crucible": crucible,
    "oath_drain": drain_mouth,
    "oath_fire": fire_bowl,
    "trap_blade_frame": blade_frame,
    "trap_blade": blade,
    "trap_bolt_mouth": bolt_mouth,
    "trap_plate": bolt_plate,
    "trap_bolt": bolt,
    "trap_spike_bed": spike_bed,
    "trap_spikes": spikes,
    "keep_bartizan": bartizan,
    "keep_hoarding": hoarding,
    "oath_rose": rose_window,
}


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for piece_name, build in PIECES.items():
        shaped = Piece(piece_name)
        build(shaped)
        shaped.finish(slots, 0.0)

    export_kit("oath_kit.glb")
