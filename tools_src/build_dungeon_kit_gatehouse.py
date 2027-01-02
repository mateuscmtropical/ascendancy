"""The gatehouse of the living armours' shut castle (boss_2): art/dungeons/gatehouse_kit.glb.

The gate of the thirteen swords stood low between a stable and a round tower. Here are a tall tower for its left side, a
turret that grows out of the corner of the round one, and the bridge between them: a deep pointed arch over the gate, with
the fourteen shields of the oath above it, one of them torn off. SealedKeep puts them round the gate (FRONT). The gate
itself and the swords before it are in gate_of_swords.py; the banners of the oath (dungeon_banner.py) hang from the turret
and along the halls inside.

Same rules as build_dungeon_kit.py: one node per piece, slots by name, -Y (Godot +Z) is the outer side. The towers have
their origin at their middle, on the ground; the bridge has the origin of the gate. References: the gatehouses of
Harlech and Leyndell's outer wall (Elden Ring), Lothric's lit windows (Dark Souls 3). Shapes and measures are the
Claude's.

Usage: python tools_src/build_dungeon_kit_gatehouse.py   (bpy 5.2 wheel)
"""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).resolve().parent))

from build_dungeon_kit_halls import crest, join, pierced, ring  # noqa: E402
from dungeon_banner import oath_banner  # noqa: E402
from dungeon_masonry import Piece, export_kit, shield  # noqa: E402
from gate_of_swords import PIECES as GATE  # noqa: E402

FOOT = -3.8  # towers go this far down: the ground before the gate is not all flat
SIDES = 8
FLAT = math.pi / SIDES  # turns the octagon so that a face, and not a corner, looks out
QUOIN_ROW = 0.62

# The bridge, in the space of the gate: from the tower on the left to the wall of the round one on the right.
LEFT, RIGHT = -4.7, 4.15
FRONT, BACK = -3.35, -1.05
ARCH = (7.6, 5.4, 0.64)  # wide, spring, point: the outermost swords stand 3.9 m from the middle
ARCH_MIDDLE = -0.15
ARCH_TOP = 10.2
WALL_TOP = 13.6


def on_face(index: int, radius: float) -> Matrix:
    """The frame of a face of the octagon: -Y looks out of it, and y = 0 is the wall."""
    return Matrix.Rotation(math.tau * index / SIDES, 4, "Z") @ Matrix.Translation((0.0, -radius * math.cos(FLAT), 0.0))


def band(piece: Piece, radius: float, low: float, tall: float, out: float = 0.14, material: str = "trim") -> None:
    piece.lathe(material, [(radius + out * 0.4, low), (radius + out, low + tall * 0.3), (radius + out, low + tall * 0.8), (radius + out * 0.2, low + tall)], SIDES, turn=FLAT, shade=0.96)


def corners(piece: Piece, radius: float, low: float, high: float) -> None:
    """Dressed stones, long and short by turns, up the eight corners."""
    rows = int((high - low) / QUOIN_ROW)

    for index in range(SIDES * rows):
        corner, row = divmod(index, rows)
        turn = math.tau * corner / SIDES + FLAT
        wide = 0.92 if (row + corner) % 2 else 0.66
        spot = (radius * math.cos(turn), radius * math.sin(turn), low + (row + 0.5) * QUOIN_ROW)
        piece.block("trim", spot, (0.34, wide, QUOIN_ROW - 0.03), (0, 0, math.degrees(turn)), 0.035, 0.012)


def slit(piece: Piece, frame: Matrix, low: float, tall: float) -> None:
    """An arrow loop: a dark cut between two dressed stones and a sill."""
    piece.prism("dark", [(-0.11, low), (0.11, low), (0.11, low + tall), (-0.11, low + tall)], -0.05, 0.2, frame=frame)
    piece.block("dark", (0.0, 0.06, low + tall * 0.55), (0.62, 0.24, 0.16), chamfer=0.0, frame=frame)

    for side in (-1, 1):
        piece.block("trim", (side * 0.27, -0.03, low + tall / 2.0), (0.30, 0.22, tall + 0.3), chamfer=0.05, frame=frame)
    piece.block("trim", (0.0, -0.06, low - 0.2), (1.0, 0.34, 0.2), chamfer=0.05, frame=frame)


def lit_window(piece: Piece, frame: Matrix, low: float, wide: float, tall: float) -> None:
    """A lancet with a cold light behind its bars: somebody is still in there."""
    half, spring = wide / 2.0, low + tall
    glass = [(-half, low), (half, low), (half, spring), (half * 0.6, spring + half * 0.95), (0.0, spring + half * 1.5), (-half * 0.6, spring + half * 0.95), (-half, spring)]
    piece.prism("sliver", glass, -0.03, 0.12, frame=frame)
    piece.block("iron", (0.0, -0.06, low + tall / 2.0 + 0.2), (0.07, 0.07, tall + half * 2.0), chamfer=0.0, frame=frame)

    for row in range(2):
        piece.block("iron", (0.0, -0.06, low + tall * (0.33 + 0.4 * row)), (wide, 0.06, 0.06), chamfer=0.0, frame=frame)
    for side in (-1, 1):
        piece.block("trim", (side * (half + 0.16), -0.08, low + tall / 2.0), (0.32, 0.36, tall), chamfer=0.05, frame=frame)
        piece.block("trim", (side * (half * 0.62 + 0.1), -0.08, spring + half * 0.92), (half * 1.9, 0.36, 0.3), (0, side * 52, 0), 0.05, frame=frame)
    piece.block("trim", (0.0, -0.14, low - 0.16), (wide + 0.9, 0.5, 0.24), chamfer=0.06, frame=frame)


def battlement(piece: Piece, radius: float, low: float, teeth: int) -> None:
    """A walk that leans out on corbels, with its parapet and the merlons over it."""
    for index in range(teeth * 2):
        turn = math.tau * (index + 0.5) / (teeth * 2)
        reach = radius * math.cos(FLAT) + 0.24
        for step in range(3):
            piece.block("trim", ((reach + step * 0.16) * math.cos(turn), (reach + step * 0.16) * math.sin(turn), low - 0.96 + step * 0.32), (0.5 + step * 0.32, 0.34, 0.31), (0, 0, math.degrees(turn)), 0.05)

    piece.lathe("ashlar", [(radius + 0.62, low), (radius + 0.68, low + 0.16), (radius + 0.68, low + 1.3), (radius + 0.2, low + 1.3), (radius + 0.2, low + 0.1)], SIDES * 2, turn=FLAT, shade=0.97)
    band(piece, radius + 0.62, low + 0.02, 0.26, 0.1)

    for index in range(teeth):
        turn = math.tau * (index + 0.5) / teeth
        reach = radius + 0.40
        tall = 1.05 + piece.random.uniform(-0.05, 0.05)
        piece.block("ashlar", (reach * math.cos(turn), reach * math.sin(turn), low + 1.3 + tall / 2.0), (0.5, 1.15, tall), (0, 0, math.degrees(turn)), 0.05, 0.02)
        piece.block("trim", (reach * math.cos(turn), reach * math.sin(turn), low + 1.36 + tall), (0.62, 1.27, 0.16), (0, 0, math.degrees(turn)), 0.05)


def spire(piece: Piece, radius: float, low: float, tall: float) -> None:
    """A witch's hat of slate in courses, lead along its corners, an iron vane at the point."""
    shares = [(1.06, 0.0), (0.98, 0.03), (0.72, 0.18), (0.50, 0.40), (0.28, 0.68), (0.05, 0.97)]
    piece.lathe("slate", [(radius * share, low + tall * high) for share, high in shares], SIDES * 2, turn=FLAT)

    for course in range(1, 9):
        high = course / 9.5
        wide = next(near[0] + (far[0] - near[0]) * (high - near[1]) / (far[1] - near[1]) for near, far in zip(shares, shares[1:]) if near[1] <= high <= far[1])
        piece.lathe("slate", [(radius * wide + 0.10, low + tall * high - 0.10), (radius * wide + 0.02, low + tall * high + 0.12)], SIDES * 2, turn=FLAT, shade=0.8)

    top = low + tall
    piece.lathe("iron", [(0.22, top * 1.0 - tall * 0.05), (0.26, top - tall * 0.02), (0.08, top + 0.1), (0.05, top + 2.6), (0.01, top + 2.9)], 6)
    piece.lathe("gold", [(0.02, top + 0.62), (0.2, top + 0.78), (0.2, top + 0.92), (0.02, top + 1.08)], 8, smooth=True)
    piece.prism("cloth", [(0.05, top + 1.5), (1.5, top + 1.72), (1.15, top + 1.95), (1.6, top + 2.25), (0.05, top + 2.45)], -0.02, 0.02)


def tower(piece: Piece) -> None:
    """The gate's own tower, left of it: nine metres wide and thirty high."""
    radius, eaves = 4.45, 18.2

    piece.lathe("ashlar", [(5.05, FOOT), (5.05, 0.3), (4.62, 1.7), (radius, 1.9)], SIDES, turn=FLAT)
    piece.lathe("ashlar", [(radius, 1.8), (radius - 0.12, eaves + 0.3)], SIDES, turn=FLAT)
    band(piece, radius + 0.1, 1.72, 0.34)
    band(piece, radius - 0.03, 7.4, 0.3)
    band(piece, radius - 0.08, 13.2, 0.3)
    corners(piece, radius - 0.13, 2.1, eaves - 1.0)

    # Only the faces that look out of the castle: the others are against the stable.
    for face in (-2, -1, 0, 1, 2):
        frame = on_face(face, radius)
        lit_window(piece, frame, 14.6, 0.9, 1.7)
        # A banner hangs down the one in front.
        if face:
            slit(piece, frame, 9.3 + 0.5 * (face % 2), 1.7)
            slit(piece, frame, 3.6 + 0.6 * (face % 2), 1.5)

    battlement(piece, radius - 0.1, eaves, 12)
    spire(piece, radius - 0.35, eaves + 0.7, 10.6)
    # As wide as the dressed stones stand out, and turned with them: the camera stopped inside a corner.
    piece.ring_solid(5.05, FOOT, 1.8, SIDES, FLAT)
    piece.ring_solid(radius + 0.25, 1.8, eaves + 1.6, SIDES, FLAT)


def turret(piece: Piece) -> None:
    """Grows out of the corner of the round tower, over the gate's right side."""
    radius, low, eaves = 2.35, 9.6, 16.0

    piece.lathe("trim", [(0.3, low - 3.4), (0.9, low - 2.6), (1.5, low - 1.5), (radius + 0.1, low)], SIDES, turn=FLAT, shade=0.9)
    piece.lathe("ashlar", [(radius, low), (radius - 0.05, eaves + 0.3)], SIDES, turn=FLAT)
    band(piece, radius + 0.06, low - 0.06, 0.3)
    corners(piece, radius - 0.1, low + 0.3, eaves - 1.0)

    for face in range(SIDES):
        lit_window(piece, on_face(face, radius), 12.4, 0.62, 1.3)

    battlement(piece, radius - 0.1, eaves, 7)
    spire(piece, radius - 0.2, eaves + 0.7, 7.0)
    piece.ring_solid(radius + 0.25, low, eaves + 1.6, SIDES, FLAT)


def bridge(piece: Piece) -> None:
    """The arch before the gate, the wall over it with the fourteen shields, and the walk on top."""
    opening = ring(piece, ARCH_MIDDLE, ARCH, FRONT - 0.12, BACK + 0.1, 0.72, 11)
    ring(piece, ARCH_MIDDLE, (ARCH[0] + 1.62, ARCH[1], 0.60), FRONT - 0.24, FRONT + 0.1, 0.22, 13)
    pierced(piece, LEFT, RIGHT, FOOT, [(LEFT, WALL_TOP), (RIGHT, WALL_TOP)], opening, FRONT, BACK)

    # The jambs in courses, as the rest of the castle.
    for index in range(20):
        side, row = (-1 if index % 2 else 1), index // 2
        edge = ARCH_MIDDLE + side * ARCH[0] / 2.0
        piece.block("trim", (edge + side * (0.24 if row % 2 else 0.14), (FRONT + BACK) / 2.0, 0.27 + row * 0.54), (0.62 if row % 2 else 0.42, BACK - FRONT + 0.2, 0.52), chamfer=0.05, jitter=0.01)

    # Over the old gate: the wall that shuts the back of the arch, with the arms of the fourteen.
    piece.span("ashlar", (LEFT, -0.92, 6.7), (RIGHT, 0.4, WALL_TOP - 0.4), 0.0)
    piece.span("ashlar", (LEFT, FRONT + 0.1, WALL_TOP - 0.9), (RIGHT, 0.4, WALL_TOP), 0.0)
    # crest() stands out of an inner wall: turned about, it stands out of this one.
    arms = Piece("arms")
    crest(arms, (0.0, 0.0, 0.0), 1.35)
    join(piece, arms, Matrix.Translation((ARCH_MIDDLE, -0.94, 8.55)) @ Matrix.Rotation(math.pi, 4, "Z"))

    # Fourteen swore. The last shield was torn off: the stone behind it was never dressed again.
    piece.block("trim", (ARCH_MIDDLE - 0.1, FRONT - 0.06, 10.62), (RIGHT - LEFT - 0.2, 0.3, 0.2), chamfer=0.06)
    for index in range(14):
        x = LEFT + 0.62 + index * (RIGHT - LEFT - 1.24) / 13.0
        if index == 13:
            piece.prism("dark", [(x - 0.2, 11.2), (x + 0.2, 11.2), (x + 0.22, 11.86), (x - 0.22, 11.86)], FRONT - 0.02, FRONT + 0.1)
            for nail in (-1, 1):
                piece.block("rust", (x + nail * 0.17, FRONT - 0.05, 11.78), (0.05, 0.12, 0.05), (0, 20, 0), 0.0)
        else:
            shield(piece, (x, FRONT - 0.05, 11.5 + 0.02 * (index % 3)), 0.44)
    piece.block("trim", (ARCH_MIDDLE - 0.1, FRONT - 0.08, 12.2), (RIGHT - LEFT - 0.2, 0.34, 0.2), chamfer=0.06)

    for index in range(12):
        x = LEFT + 0.4 + index * (RIGHT - LEFT - 0.8) / 11.0
        for step in range(3):
            piece.block("trim", (x, FRONT - 0.12 - step * 0.14, 12.66 + step * 0.3), (0.34, 0.4 + step * 0.28, 0.29), chamfer=0.05)
    piece.span("ashlar", (LEFT, FRONT - 0.62, WALL_TOP), (RIGHT, FRONT - 0.16, WALL_TOP + 1.15), 0.05)
    piece.block("trim", ((LEFT + RIGHT) / 2.0, FRONT - 0.4, WALL_TOP + 0.08), (RIGHT - LEFT, 0.66, 0.24), chamfer=0.06)
    for index in range(5):
        x = LEFT + 0.95 + index * (RIGHT - LEFT - 1.9) / 4.0
        piece.block("ashlar", (x, FRONT - 0.4, WALL_TOP + 1.65), (1.1, 0.48, 1.05), chamfer=0.05, jitter=0.015)
        piece.block("trim", (x, FRONT - 0.4, WALL_TOP + 2.24), (1.22, 0.6, 0.16), chamfer=0.05)

    half = ARCH[0] / 2.0
    piece.solid((LEFT, FRONT, FOOT), (ARCH_MIDDLE - half, BACK, ARCH_TOP))
    piece.solid((ARCH_MIDDLE + half, FRONT, FOOT), (RIGHT, BACK, ARCH_TOP))
    piece.solid((LEFT, FRONT - 0.6, ARCH_TOP), (RIGHT, 0.4, WALL_TOP + 1.2))
    piece.solid((LEFT, -0.92, 6.7), (RIGHT, 0.4, ARCH_TOP))


PIECES = {
    "gate_tower": tower,
    "gate_turret": turret,
    "gate_bridge": bridge,
    "oath_banner_a": lambda p: oath_banner(p, "a"),
    "oath_banner_b": lambda p: oath_banner(p, "b"),
} | GATE


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for piece_name, build in PIECES.items():
        shaped = Piece(piece_name)
        build(shaped)
        shaped.finish(slots, 0.0)

    export_kit("gatehouse_kit.glb")
