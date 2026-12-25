"""Pieces of the broken aqueduct (mini_southwest, Ironhide the elder boar): art/dungeons/ravine_kit.glb. Same rules as
build_dungeon_kit.py: one node per piece, surfaces by name (DungeonSurfaces), -Y here is +Z in the game.

  water_gate     the mouth: the last arch of the aqueduct, built against the rock, ivy over it
  aqueduct, aqueduct_end   what still stands of it in the yard, 10 m tall
  apple_tree, apple_heap, ferns, ivy_fall   the orchard that went wild where the roof fell in
  nest, hunters_end, water_spout, sluice   what he sleeps on, who came for him, and the old waterworks
  cradle, cradle_load, cradle_wreck   the piers of the hall, a piece of the vault still on top (FallingLoad)

Usage:
  blender -b --factory-startup -P tools_src/build_dungeon_kit_ravine.py
"""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

from build_dungeon_kit_citadel import skull, tusk  # noqa: E402
from build_dungeon_kit_mine import log  # noqa: E402
from dungeon_masonry import SINK, Piece, arched_wall, export_kit  # noqa: E402
from dungeon_organic import root, tube  # noqa: E402


def leaves(piece: Piece, center: tuple, reach: tuple, count: int, size: float, hang: bool = False) -> None:
    """Sprays of leaves on cards, one whole picture per card."""
    for _ in range(count):
        way = Vector([piece.random.gauss(0, 1) for _ in range(3)]).normalized()
        spot = Vector(center) + Vector([way[axis] * reach[axis] * piece.random.uniform(0.55, 1.0) for axis in range(3)])
        out = Vector((way.x, way.y, 0.15 if hang else way.z * 0.5 + 0.35)).normalized()
        across = out.cross(Vector((0, 0, 1))).normalized() if abs(out.z) < 0.95 else Vector((1, 0, 0))
        up = (across.cross(out) + Vector((0, 0, -0.9 if hang else 0.0))).normalized()
        wide = size * piece.random.uniform(0.75, 1.25)
        corners = [spot + across * a * wide * 0.5 + up * b * wide * 0.5 for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        piece.add("leaf", corners, [(0, 1, 2, 3)], piece.random.uniform(0.7, 1.15))
        piece.mesh.faces.ensure_lookup_table()

        for loop, spot_uv in zip(piece.mesh.faces[-1].loops, ((0, 1), (1, 1), (1, 0), (0, 0))):
            loop[piece.uv].uv = spot_uv


def ferns(piece: Piece) -> None:
    for clump in range(3):
        x, y = piece.random.uniform(-0.6, 0.6), piece.random.uniform(-0.6, 0.6)

        for index in range(9):
            turn = math.tau * index / 9 + clump
            long = piece.random.uniform(0.5, 0.95)
            out = Vector((math.cos(turn), math.sin(turn), 0))
            line = [(x, y, 0.0, 0.03)] + [(*(Vector((x, y, 0)) + out * long * share + Vector((0, 0, math.sin(share * 2.4) * long * 0.62))), 0.035 * (1.1 - share)) for share in (0.35, 0.7, 1.0)]
            tube(piece, "grass", line, 4, 2, 0.0, piece.random.uniform(0.55, 0.95))

            for step in range(1, 7):  # the small fronds
                share = step / 7
                spot = Vector((x, y, 0)) + out * long * share + Vector((0, 0, math.sin(share * 2.4) * long * 0.62))
                side = out.cross(Vector((0, 0, 1))) * long * 0.3 * (1.15 - share)
                piece.add("grass", [spot - side, spot + out * 0.05, spot + side, spot - out * 0.05], [(0, 1, 2, 3)], piece.random.uniform(0.55, 0.95))


def _course(piece: Piece, x: float, wide: float, deep: float, low: float, high: float, tall: float = 0.62) -> None:
    """A pier of big dressed blocks laid two by two."""
    z, row = low, 0

    while z < high - 0.05:
        rise = min(tall, high - z)

        for side in (-1, 1):
            share = 0.58 if row % 2 else 0.42
            long = wide * (share if side < 0 else 1 - share)
            middle = x - wide / 2 + long / 2 if side < 0 else x + wide / 2 - long / 2
            piece.block("ashlar", (middle, 0, z + rise / 2), (long * 0.985, deep + piece.random.uniform(-0.06, 0.06), rise * 0.97), (0, 0, piece.random.uniform(-0.7, 0.7)), 0.055, 0.02)

        z += rise
        row += 1


def _channel(piece: Piece, left: float, right: float, low: float, deep: float) -> None:
    """The water's bed on top: a sill, two kerbs and moss where the water ran."""
    count = max(1, round((right - left) / 1.1))
    long = (right - left) / count

    for index in range(count):
        x = left + (index + 0.5) * long
        piece.block("trim", (x, 0, low + 0.16), (long * 0.98, deep + 0.5, 0.32), (0, 0, piece.random.uniform(-0.5, 0.5)), 0.05, 0.015)

        for side in (-1, 1):
            if piece.random.random() < 0.88:
                piece.block("ashlar", (x, side * (deep / 2 - 0.1), low + 0.66), (long * 0.97, 0.36, 0.72), (piece.random.uniform(-1.5, 1.5), 0, piece.random.uniform(-1, 1)), 0.05, 0.02)

    piece.span("soil", (left, -deep / 2 + 0.25, low + 0.3), (right, deep / 2 - 0.25, low + 0.4))


def ivy_fall(piece: Piece, x: float = 0.0, y: float = 0.0, top: float = 0.0, long: float = 3.2, wide: float = 1.5) -> None:
    """Hangs down from the origin."""
    for index in range(6):
        away = (index - 2.5) * wide / 5
        drop = long * piece.random.uniform(0.55, 1.0)
        line = [(x + away, y, top + 0.1, 0.03), (x + away * 1.1, y - 0.12, top - drop * 0.4, 0.024), (x + away * 1.2, y - 0.06, top - drop, 0.008)]
        tube(piece, "root", line, 4, 3, 0.1)

        for step in range(int(drop / 0.28)):
            leaves(piece, (x + away * 1.1, y - 0.12, top - 0.1 - step * 0.28), (0.18, 0.12, 0.1), 1, 0.5, True)


def water_gate(piece: Piece) -> None:
    opening = piece.arch_ring(6.4, 2.3, 0.5, -1.25, 1.25, 0.75, count=8)
    line = [(-5.6, 6.9), (5.6, 6.9)]
    arched_wall(piece, -5.4, 5.4, SINK, line, opening, -1.0, 1.0, "ashlar")

    for side in (-1, 1):
        _course(piece, side * 4.7, 1.9, 2.9, -0.6, 7.0)
        piece.hull([Vector((side * x, y, z)) for x in (3.2, 5.6) for y in (-1.45, 1.45) for z in (-0.6, 7.0)])
        piece.block("trim", (side * 4.7, 0, 7.15), (2.3, 3.2, 0.36), chamfer=0.08)
        root(piece, [(side * 5.7, -1.6, -0.3), (side * 5.0, -1.7, 1.6), (side * 4.9, -1.65, 3.8), (side * 3.6, -1.6, 5.6), (side * 1.6, -1.4, 6.7)], 0.24, 0.05, 7, 5)

    piece.solid((-5.5, -1.3, 5.7), (5.5, 1.3, 8.0))
    _channel(piece, -5.8, 5.8, 7.2, 2.3)
    piece.block("trim", (0, -1.38, 6.05), (0.95, 0.5, 1.3), chamfer=0.08)  # the keystone: a boar's head, worn
    piece.block("trim", (0, -1.75, 5.95), (0.5, 0.6, 0.5), (-14, 0, 0), 0.12, 0.03)

    for side in (-1, 1):
        tusk(piece, [(side * 0.22, -1.95, 5.85), (side * 0.38, -2.05, 6.05), (side * 0.36, -2.0, 6.35)], 0.08, 6)

    for x, long in ((-3.4, 2.6), (-1.8, 1.5), (2.2, 1.9), (3.9, 3.4)):
        ivy_fall(piece, x, -1.5, 7.4, long, 1.6)


def aqueduct(piece: Piece) -> None:
    """One bay: piers 9 m apart, the arch springing at 5.6 m, the channel at 9.6 m."""
    opening = piece.arch_ring(6.8, 5.2, 0.5, -0.95, 0.95, 0.7, count=8)
    arched_wall(piece, -4.5, 4.5, 5.0, [(-4.5, 9.5), (4.5, 9.5)], opening, -0.8, 0.8, "ashlar")

    for side in (-1, 1):
        _course(piece, side * 4.4, 2.1, 2.3, -0.8, 5.2)
        piece.block("trim", (side * 4.4, 0, 5.3), (2.6, 2.7, 0.34), chamfer=0.08)
        piece.block("trim", (side * 4.4, 0, 0.1), (2.7, 2.9, 0.6), chamfer=0.1)
        piece.solid((side * 4.4 - 1.15, -1.25, -0.8), (side * 4.4 + 1.15, 1.25, 9.4))

    piece.solid((-4.5, -0.8, 8.9), (4.5, 0.8, 10.6))
    piece.proud_stones(-3.4, 3.4, 8.9, 9.3, -0.8, 6, material="ashlar")
    _channel(piece, -5.4, 5.4, 9.5, 2.0)
    ivy_fall(piece, -3.2, -1.15, 9.8, 3.6, 2.2)
    ivy_fall(piece, 3.6, -1.15, 9.8, 2.4, 1.4)
    ivy_fall(piece, 1.5, 1.15, 9.8, 2.8, 1.6)


def aqueduct_end(piece: Piece) -> None:
    """A pier with the start of an arch that fell."""
    _course(piece, 0, 2.1, 2.3, -0.8, 5.2)
    piece.block("trim", (0, 0, 5.3), (2.6, 2.7, 0.34), chamfer=0.08)
    piece.block("trim", (0, 0, 0.1), (2.7, 2.9, 0.6), chamfer=0.1)

    for index in range(5):
        lean = 0.17 * index
        piece.block("trim", (-1.05 - 0.1 * index - 0.75 * lean, 0, 5.8 + index * 0.62), (0.8, 1.8, 0.6), (0, -lean * 48, piece.random.uniform(-2, 2)), 0.05, 0.03)

    _course(piece, 0.15, 1.6, 1.7, 5.45, 8.0)
    piece.loose_top([(-0.7, 8.0), (0.2, 8.0), (0.2, 7.6), (0.9, 7.6)], 1.6, "ashlar")
    piece.scatter("ashlar", 16, (3.0, 2.4), (0.45, 1.0), 0.35, (-2.6, 0.2, 0))
    root(piece, [(1.4, -1.5, -0.3), (1.1, -1.35, 1.7), (0.3, -1.3, 3.4), (-0.5, -1.35, 5.3)], 0.2, 0.05, 7, 4)
    ivy_fall(piece, 0.6, -1.4, 5.6, 2.8, 1.4)
    piece.solid((-1.15, -1.25, -0.8), (1.15, 1.25, 7.8))


def apple_tree(piece: Piece) -> None:
    """An old tree that leans to the light, 5.5 m, with fruit."""
    root(piece, [(0, 0, -0.3), (0.12, 0.05, 0.9), (0.45, -0.1, 1.9), (0.5, -0.2, 2.8)], 0.36, 0.22, 9, 0)
    tips = [((-1.5, 0.5, 3.9), 0.16), ((1.9, -0.6, 4.1), 0.17), ((0.4, 1.3, 4.5), 0.14), ((0.9, -1.7, 3.7), 0.13), ((0.4, -0.2, 5.0), 0.12)]

    for spot, thick in tips:
        start = Vector((0.47, -0.15, 2.3 + piece.random.uniform(0, 0.5)))
        middle = start.lerp(Vector(spot), 0.5) + Vector((0, 0, 0.25))
        root(piece, [tuple(start), tuple(middle), spot], thick, 0.04, 6, 3)
        leaves(piece, spot, (1.15, 1.15, 0.75), 34, 0.85)

        for _ in range(5):
            fruit = Vector(spot) + Vector((piece.random.uniform(-1, 1), piece.random.uniform(-1, 1), piece.random.uniform(-0.75, -0.2)))
            piece.lathe("cloth", [(0.0, -0.08), (0.075, -0.03), (0.08, 0.02), (0.03, 0.07), (0.0, 0.05)], 7, tuple(fruit), piece.random.uniform(1.6, 2.4), True)

    for index in range(5):  # roots over the ground
        turn = math.tau * index / 5 + 0.4
        root(piece, [(math.cos(turn) * 0.2, math.sin(turn) * 0.2, 0.35), (math.cos(turn) * 0.75, math.sin(turn) * 0.75, 0.08), (math.cos(turn) * 1.4, math.sin(turn) * 1.4, -0.15)], 0.17, 0.05, 6)

    piece.ring_solid(0.38, -0.3, 2.6, 8)


def apple_loose(piece: Piece) -> None:
    """One apple on the ground, big enough to see it fall (features/floor/apple_bait.gd)."""
    piece.lathe("cloth", [(0.0, 0.0), (0.13, 0.05), (0.17, 0.14), (0.14, 0.24), (0.05, 0.27), (0.0, 0.23)], 10, shade=2.2, smooth=True)
    piece.beam("root", (0, 0, 0.22), (0.03, 0.01, 0.34), 0.02)


def apple_heap(piece: Piece) -> None:
    """Windfalls, some of them eaten."""
    for _ in range(26):
        turn, away = piece.random.uniform(0, math.tau), piece.random.random() ** 0.7
        piece.lathe("cloth", [(0.0, -0.08), (0.075, -0.03), (0.08, 0.02), (0.03, 0.07), (0.0, 0.05)], 7, (math.cos(turn) * away, math.sin(turn) * away, 0.07 + 0.12 * (1 - away) * piece.random.random()), piece.random.uniform(1.1, 2.4), True)

    leaves(piece, (0, 0, 0.06), (1.2, 1.2, 0.02), 10, 0.45)


def nest(piece: Piece) -> None:
    """Where he sleeps: torn branches and hay pressed into a ring of 4 m."""
    for index in range(46):
        turn = math.tau * index / 46 + piece.random.uniform(-0.1, 0.1)
        reach = piece.random.uniform(1.6, 2.2)
        lean = turn + math.pi / 2 + piece.random.uniform(-0.5, 0.5)
        middle = Vector((math.cos(turn) * reach, math.sin(turn) * reach, piece.random.uniform(0.08, 0.45)))
        way = Vector((math.cos(lean), math.sin(lean), piece.random.uniform(-0.15, 0.2))) * piece.random.uniform(0.6, 1.1)
        tube(piece, "root" if index % 3 else "canvas", [(*(middle - way), 0.06), (*middle, 0.05), (*(middle + way), 0.02)], 5, 2)

    piece.lathe("canvas", [(1.8, 0.02), (1.2, 0.12), (0.0, 0.08)], 14, shade=0.7)
    piece.scatter("bone", 9, (1.7, 1.7), (0.1, 0.26), 0.1)
    leaves(piece, (0, 0, 0.25), (2.1, 2.1, 0.15), 26, 0.55)


def hunters_end(piece: Piece) -> None:
    """Those who came for his hide: a broken cart, spears, a helmet nobody came back for."""
    piece.block("plank", (0.3, 0.1, 0.55), (2.1, 1.2, 0.1), (8, 17, 12), 0.02)

    for side in (-1, 1):
        piece.block("plank", (0.3, 0.1 + side * 0.6, 0.8), (2.1, 0.07, 0.4), (8, 17, 12), 0.02)

    for x, y, tilt in ((1.1, -0.75, 74), (-0.9, 1.1, 8)):
        frame = Matrix.Translation((x, y, 0.42 if tilt > 20 else 0.1)) @ Matrix.Rotation(math.radians(tilt), 4, "X")
        piece.lathe("wood", [(0.5, -0.05), (0.56, 0.0), (0.5, 0.05), (0.42, 0.04), (0.42, -0.04)], 14, shade=0.7, frame=frame)

        for spoke in range(6):
            turn = math.tau * spoke / 6
            piece.beam("wood", frame @ Vector((0, 0, 0)), frame @ Vector((math.cos(turn) * 0.46, math.sin(turn) * 0.46, 0)), 0.06, shade=0.7)

    for x, lean, tall in ((-1.6, 0.3, 1.9), (-1.2, -0.5, 1.2), (1.9, 0.5, 2.1)):
        log(piece, (x, -0.3, -0.2), (x + lean, -0.5, tall), 0.035)
        piece.beam("iron", (x + lean, -0.5, tall), (x + lean * 1.16, -0.53, tall + 0.3), 0.03, 0.1)

    skull(piece, (-0.5, -0.9, 0.15), 0.62, 30, 14)
    piece.lathe("iron", [(0.17, 0.0), (0.18, 0.12), (0.1, 0.24), (0.0, 0.27)], 10, (-0.95, -1.1, 0.0), 0.8, True)
    piece.solid((-0.8, -0.6, 0.0), (1.4, 0.8, 0.9))


def water_spout(piece: Piece) -> None:
    """On a wall, toward -Y: a stone face that still drips on moss."""
    piece.block("trim", (0, 0.1, 0), (1.7, 0.5, 1.9), chamfer=0.14, jitter=0.03)
    piece.lathe("trim", [(0.0, 0.32), (0.42, 0.22), (0.62, 0.0)], 12, shade=0.95, smooth=True, frame=Matrix.Translation((0, -0.12, 0.12)) @ Matrix.Rotation(math.radians(90), 4, "X"))
    piece.block("dark", (0, -0.42, -0.1), (0.3, 0.12, 0.2), chamfer=0.05, shade=1.0)

    for side in (-1, 1):
        piece.block("dark", (side * 0.2, -0.36, 0.3), (0.14, 0.1, 0.09), (0, side * 14, 0), 0.03, shade=1.0)

    piece.block("trim", (0, -0.5, -1.0), (1.5, 1.1, 0.3), chamfer=0.09)
    leaves(piece, (0, -0.2, 1.0), (0.9, 0.3, 0.25), 12, 0.5)


def sluice(piece: Piece) -> None:
    """A raised gate between two posts, its wheel rusted open."""
    for side in (-1, 1):
        _course(piece, side * 1.45, 0.8, 1.0, -0.6, 3.0, 0.5)
        piece.solid((side * 1.45 - 0.4, -0.5, -0.6), (side * 1.45 + 0.4, 0.5, 3.0))

    piece.block("trim", (0, 0, 3.15), (3.9, 1.1, 0.4), chamfer=0.08)

    for index in range(5):
        piece.block("plank", (-0.8 + index * 0.4, 0, 2.2), (0.38, 0.12, 1.5), (0, piece.random.uniform(-1.5, 1.5), 0), 0.02)

    for z in (1.7, 2.6):
        piece.block("rust", (0, -0.09, z), (2.0, 0.08, 0.14), chamfer=0.02)

    piece.beam("rust", (0, 0, 2.9), (0, 0, 4.2), 0.09)
    piece.lathe("rust", [(0.46, -0.04), (0.52, 0.0), (0.46, 0.04), (0.4, 0.0)], 14, (0, 0, 4.1), 0.9)
    piece.beam("rust", (-0.46, 0, 4.1), (0.46, 0, 4.1), 0.06)
    piece.beam("rust", (0, -0.46, 4.1), (0, 0.46, 4.1), 0.06)


def cradle(piece: Piece) -> None:
    """A pier of the hall, cracked at the foot by years of tusks."""
    _course(piece, 0, 1.6, 1.6, 0.9, 4.05, 0.52)
    _course(piece, 0, 1.35, 1.35, -0.6, 0.9, 0.5)
    piece.block("trim", (0, 0, 0.98), (1.85, 1.85, 0.2), chamfer=0.06)
    piece.scatter("ashlar", 10, (1.5, 1.5), (0.16, 0.4), 0.05)

    for index in range(6):  # scars
        turn = index * 1.05
        piece.block("dark", (math.cos(turn) * 0.7, math.sin(turn) * 0.7, 0.5 + 0.1 * (index % 3)), (0.05, 0.05, 0.6), (18, 12, math.degrees(turn)), 0.01, shade=1.0)

    piece.solid((-0.8, -0.8, -0.4), (0.8, 0.8, 4.0))


def cradle_load(piece: Piece) -> None:
    """A lump of the vault, arches leaving it to both sides, a bush on top."""
    piece.block("trim", (0, 0, 0.16), (2.0, 2.0, 0.34), chamfer=0.07)
    piece.block("ashlar", (0, 0, 0.8), (1.6, 1.6, 0.95), (0, 0, 3), 0.1, 0.04)

    for side in (-1, 1):
        for index in range(3):
            piece.block("trim", (side * (0.85 + index * 0.34), 0, 0.85 + index * 0.46), (0.6, 1.3, 0.55), (0, side * (18 + index * 13), piece.random.uniform(-3, 3)), 0.05, 0.03)

    piece.block("rubble", (0, 0, 1.6), (1.9, 1.5, 0.8), (3, -4, 8), 0.16, 0.08)
    leaves(piece, (0, 0, 2.1), (1.1, 0.9, 0.35), 24, 0.7)
    ivy_fall(piece, -0.3, -0.95, 0.4, 1.5, 1.2)


def cradle_wreck(piece: Piece) -> None:
    _course(piece, 0, 1.35, 1.35, -0.6, 0.7, 0.5)
    piece.scatter("ashlar", 22, (2.3, 2.3), (0.35, 0.95), 0.6)

    for spot, turn in (((1.2, 0.5, 0.35), (20, 34, 10)), ((-1.1, -0.7, 0.4), (-30, 15, 60)), ((0.2, -1.4, 0.3), (8, 60, 30))):
        piece.block("trim", spot, (0.9, 1.2, 0.6), turn, 0.06, 0.04)

    leaves(piece, (0.4, 0.3, 0.7), (1.2, 1.2, 0.3), 14, 0.6)
    piece.ring_solid(1.0, -0.2, 0.7, 8)


BUILDS = (water_gate, aqueduct, aqueduct_end, apple_tree, apple_loose, apple_heap, ferns, ivy_fall, nest, hunters_end, water_spout, sluice, cradle, cradle_load, cradle_wreck)

if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for build in BUILDS:
        piece = Piece(build.__name__)
        build(piece)
        piece.finish(slots)

    export_kit("ravine_kit.glb")
