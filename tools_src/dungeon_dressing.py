"""Dressing of the castle kit (see build_dungeon_kit.py): fallen stone and timber, camp gear, chest, lever, tombs, ivy."""

import math

from mathutils import Matrix, Vector

from dungeon_masonry import Piece, shield
from dungeon_organic import tube


def rubble(piece: Piece, reach: float, heap: float, count: int, size: tuple) -> None:
    """Heap of fallen masonry: dust and small stones at the rim, the body of the heap under the blocks."""
    piece.lathe("soil", [(reach * 1.05, -0.2), (reach * 0.8, heap * 0.22), (reach * 0.45, heap * 0.62), (0.15, heap * 0.8)], 11, ragged=0.1)
    piece.scatter("rubble", count, (reach, reach), size, heap)
    piece.scatter("rubble", count // 2, (reach * 1.35, reach * 1.35), (0.1, 0.22))
    piece.hull([Vector((radius * reach * math.cos(math.tau * i / 10), radius * reach * math.sin(math.tau * i / 10), z)) for i in range(10) for radius, z in ((1.0, -0.2), (0.95, 0.1), (0.4, heap * 0.95))])


def beams(piece: Piece) -> None:
    """Charred roof timbers heaped where the roof came down."""
    for index in range(9):
        turn, length = piece.random.uniform(-0.6, 0.6) + (1.5 if index % 4 == 3 else 0.0), piece.random.uniform(2.2, 4.4)
        x, y, low = piece.random.uniform(-0.8, 0.8), piece.random.uniform(-0.9, 0.9), 0.12 + index * 0.07
        reach = (math.cos(turn) * length / 2.0, math.sin(turn) * length / 2.0)
        piece.beam("wood", (x - reach[0], y - reach[1], low), (x + reach[0], y + reach[1], low + piece.random.uniform(0.0, 0.9)), 0.22, shade=piece.random.uniform(0.35, 0.8))

    piece.scatter("rubble", 14, (2.0, 1.5), (0.15, 0.4))
    piece.solid((-1.8, -0.9, 0.0), (1.8, 0.9, 0.7))


def truss(piece: Piece, span: float) -> None:
    """King-post truss of the lost roof, still across the walls; origin at the wall top."""
    half, rise = span / 2.0, span * 0.34
    piece.beam("wood", (-half, 0, 0), (half, 0, 0), 0.28, 0.32, 0.75)
    piece.beam("wood", (0, 0, 0), (0, 0, rise), 0.24, shade=0.7)

    for side in (-1, 1):
        piece.beam("wood", (side * half, 0, 0.1), (0, 0, rise + 0.1), 0.24, 0.28, 0.75)
        piece.beam("wood", (0, 0, rise * 0.25), (side * half * 0.5, 0, rise * 0.5), 0.18, shade=0.65)


def plank_bridge(piece: Piece) -> None:
    """Planks thrown over the gap of the wall walk; top at z = 0."""
    for side in (-0.45, 0.45):
        piece.beam("wood", (-2.9, side, -0.16), (2.9, side, -0.16), 0.18, shade=0.7)
    for index in range(19):
        if index in (6, 13):
            continue
        piece.block("plank", (-2.7 + index * 0.3, piece.random.uniform(-0.06, 0.06), -0.03), (0.26, piece.random.uniform(1.35, 1.6), 0.06), (piece.random.uniform(-1.5, 1.5), 0, piece.random.uniform(-4, 4)), 0.015, shade=piece.random.uniform(0.6, 0.95))
    for x in (-2.7, 2.7):
        for side in (-0.75, 0.75):
            piece.beam("wood", (x, side, -0.2), (x, side * 1.05, 1.0), 0.12, shade=0.7)
    piece.solid((-2.95, -0.75, -0.25), (2.95, 0.75, 0.0))


def chest(piece: Piece) -> None:
    piece.span("wood", (-0.55, -0.35, 0.06), (0.55, 0.35, 0.5), 0.02)
    for x in (-0.45, 0.0, 0.45):
        piece.span("gold", (x - 0.05, -0.37, 0.04), (x + 0.05, 0.37, 0.51), 0.01, 0.8)
    for side in (-1, 1):
        piece.block("iron", (side * 0.57, 0, 0.3), (0.04, 0.3, 0.06), chamfer=0.01)
    piece.span("dark", (-0.48, -0.28, 0.4), (0.48, 0.28, 0.505), 0.0)
    piece.solid((-0.58, -0.38, 0.0), (0.58, 0.38, 0.75))


def chest_lid(piece: Piece) -> None:
    """Barrel lid, hinge on the origin (back edge)."""
    arc = [(-0.36 + 0.36 * math.cos(math.pi * step / 6), 0.26 * math.sin(math.pi * step / 6)) for step in range(7)]
    piece.prism("wood", arc, -0.56, 0.56, "X", 1.0)
    for x in (-0.45, 0.0, 0.45):
        piece.prism("gold", [(-0.36 + (a + 0.36) * 1.06, b * 1.08) for a, b in arc], x - 0.05, x + 0.05, "X", 0.8)
    piece.block("gold", (0, -0.76, 0.0), (0.16, 0.06, 0.2), chamfer=0.02)


def lever(piece: Piece) -> None:
    piece.block("trim", (0, 0, 0.3), (0.7, 0.9, 0.6), chamfer=0.06)
    piece.span("iron", (-0.16, -0.4, 0.58), (0.16, 0.4, 0.66), 0.02)
    for side in (-1, 1):
        piece.lathe("iron", [(0.3, 0.0), (0.3, 0.06)], 10, (0, 0, 0), frame=Matrix.Translation((side * 0.14, 0, 0.66)) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
    piece.solid((-0.4, -0.5, 0), (0.4, 0.5, 1.2))


def lever_arm(piece: Piece) -> None:
    piece.beam("iron", (0, 0, 0), (0, 0, 1.0), 0.07)
    piece.lathe("wood", [(0.05, 0.85), (0.08, 0.95), (0.08, 1.15), (0.05, 1.22)], 8)


def brazier(piece: Piece) -> None:
    for index in range(3):
        turn = math.tau * index / 3
        piece.beam("iron", (0.42 * math.cos(turn), 0.42 * math.sin(turn), 0), (0.2 * math.cos(turn), 0.2 * math.sin(turn), 0.95), 0.06)
    piece.lathe("iron", [(0.14, 0.78), (0.36, 0.92), (0.46, 1.16), (0.4, 1.16), (0.3, 1.0)], 10)
    piece.scatter("ember", 12, (0.28, 0.28), (0.1, 0.16), 0.1, (0, 0, 1.04))
    piece.solid((-0.42, -0.42, 0), (0.42, 0.42, 1.2))


def torch(piece: Piece) -> None:
    """Wall torch: the wall is at y = 0, the torch leans out to -Y."""
    piece.block("iron", (0, -0.03, 0), (0.14, 0.06, 0.4), chamfer=0.02)
    piece.beam("iron", (0, -0.04, -0.1), (0, -0.28, 0.02), 0.04)
    piece.beam("wood", (0, -0.22, -0.25), (0, -0.36, 0.36), 0.07, shade=0.8)
    piece.lathe("iron", [(0.05, 0.0), (0.1, 0.08), (0.11, 0.2)], 8, (0, -0.36, 0.28))
    piece.lathe("ember", [(0.08, 0.18), (0.09, 0.24), (0.03, 0.3)], 8, (0, -0.36, 0.28))


def banner(piece: Piece, length: float, torn: float) -> None:
    """Cloth hanging from a rod on the wall (y = 0), top at z = 0, its foot in rags."""
    columns, rows, half = 6, 8, 0.75
    foot = [length - piece.random.uniform(0.0, torn) for _ in range(columns + 1)]
    points = [(-half + 2 * half * c / columns, -0.14 - 0.05 * math.sin(c * 1.9) * (r / rows) - 0.06 * math.sin(r * 0.8), -foot[c] * r / rows) for r in range(rows + 1) for c in range(columns + 1)]
    faces = [(r * (columns + 1) + c, (r + 1) * (columns + 1) + c, (r + 1) * (columns + 1) + c + 1, r * (columns + 1) + c + 1) for r in range(rows) for c in range(columns) if (r, c) not in ((5, 4), (6, 4), (6, 5), (3, 1))]

    piece.add("cloth", points, faces, 1.0)
    piece.beam("wood", (-0.95, -0.12, 0.02), (0.95, -0.12, 0.02), 0.07, shade=0.7)
    for side in (-0.8, 0.8):
        piece.beam("iron", (side, 0.0, 0.06), (side, -0.16, 0.06), 0.05)
    piece.add("gold", [(-0.28, -0.24, -1.0), (0.0, -0.25, -1.5), (0.28, -0.24, -1.0), (0.0, -0.25, -0.5)], [(0, 1, 2, 3)], 1.0)


def tomb(piece: Piece, opened: bool) -> None:
    piece.block("trim", (0, 0, 0.12), (1.3, 2.5, 0.28), chamfer=0.05)
    piece.block("trim", (0, 0, 0.55), (1.02, 2.2, 0.75), chamfer=0.04, shade=0.9)
    for index in range(6):
        side, row = (-1 if index % 2 else 1), index // 2
        piece.block("trim", (side * 0.53, -0.72 + row * 0.72, 0.55), (0.08, 0.5, 0.5), chamfer=0.03, shade=1.0)
    lid = Matrix.Translation((0.42, 0.25, 0.86)) @ Matrix.Rotation(math.radians(24), 4, "Y") @ Matrix.Rotation(math.radians(13), 4, "Z") if opened else Matrix.Translation((0, 0, 1.0))
    piece.block("trim", (0, 0, 0), (1.16, 2.36, 0.18), chamfer=0.06, frame=lid)
    piece.block("trim", (0, 0.1, 0.12), (0.16, 1.7, 0.1), chamfer=0.03, frame=lid)
    piece.block("trim", (0, 0.5, 0.12), (0.7, 0.16, 0.1), chamfer=0.03, frame=lid)
    if opened:
        piece.span("dark", (-0.4, -1.0, 0.86), (0.4, 1.0, 0.935), 0.0)
    piece.solid((-0.6, -1.25, 0), (0.6, 1.25, 1.05))


def throne(piece: Piece) -> None:
    """Broken throne on three steps, facing -Y."""
    for index, (width, depth) in enumerate(((7.0, 4.4), (5.6, 3.4), (4.2, 2.5))):
        piece.span("trim", (-width / 2, -depth / 2, index * 0.18 - 0.1), (width / 2, depth / 2 + 0.6, index * 0.18 + 0.18), 0.05, 0.95 - 0.06 * index)
        piece.solid((-width / 2, -depth / 2, -0.1), (width / 2, depth / 2 + 0.6, index * 0.18 + 0.18))
    piece.block("trim", (0, 0.5, 0.95), (1.5, 1.2, 0.8), chamfer=0.06)
    piece.block("cloth", (0, 0.44, 1.36), (1.1, 0.9, 0.1), chamfer=0.04, shade=0.7)
    for side in (-1, 1):
        piece.block("trim", (side * 0.82, 0.5, 1.4 if side < 0 else 1.2), (0.28, 1.2, 1.3 if side < 0 else 0.9), chamfer=0.06)
    piece.prism("trim", [(-0.95, 0.6), (0.95, 0.6), (0.95, 2.4), (0.55, 2.7), (0.35, 2.3), (0.05, 3.3), (-0.4, 3.9), (-0.6, 3.5), (-0.95, 3.6)], 1.05, 1.4)
    piece.block("trim", (1.7, 0.1, 0.7), (0.8, 0.4, 1.0), (20, 60, 30), 0.08, 0.05)
    piece.solid((-1.0, -0.1, 0.5), (1.0, 1.4, 2.6))


def stakes(piece: Piece) -> None:
    """Barricade of sharpened stakes, points toward -Y."""
    piece.beam("wood", (-1.7, 0.1, 0.55), (1.7, 0.1, 0.6), 0.16, shade=0.7)
    for index in range(7):
        x = -1.5 + index * 0.5 + piece.random.uniform(-0.08, 0.08)
        tip = (x + piece.random.uniform(-0.15, 0.15), -0.95, piece.random.uniform(1.3, 1.6))
        piece.beam("wood", (x, 0.7, -0.1), tip, 0.13, shade=piece.random.uniform(0.6, 0.95))
        piece.beam("plank", tip, tuple(a + (b - a) * 0.14 for a, b in zip(tip, (tip[0] * 2 - x, -2.6, 3.0))), 0.07, shade=1.0)
    for side in (-1.6, 1.6):
        piece.beam("wood", (side, -0.5, 0), (side, 0.55, 1.15), 0.14, shade=0.7)
    piece.solid((-1.7, -0.7, 0), (1.7, 0.6, 1.2))


def tent(piece: Piece) -> None:
    """Bandit tent: sagging cloth over a ridge pole, mouth toward -Y."""
    half, length, height, rows, columns = 1.5, 1.9, 2.1, 5, 6
    points = []

    for row in range(rows + 1):
        y = -length + 2 * length * row / rows
        for column in range(columns * 2 + 1):
            share = abs(column - columns) / columns
            sag = 0.16 * math.sin(math.pi * share) + 0.06 * math.sin(math.pi * row / rows)
            points.append(((1 if column > columns else -1) * half * share, y, height * (1 - share) - sag + 0.05))

    wide = columns * 2 + 1
    faces = [(r * wide + c, r * wide + c + 1, (r + 1) * wide + c + 1, (r + 1) * wide + c) for r in range(rows) for c in range(wide - 1) if (r, c) != (1, 9)]
    piece.add("canvas", points, faces, 1.0)
    piece.add("canvas", [(-half, length, 0.05), (half, length, 0.05), (0, length, height - 0.05)], [(0, 1, 2)], 0.8)
    piece.beam("wood", (0, -length - 0.35, height - 0.02), (0, length + 0.2, height - 0.02), 0.09, shade=0.7)
    for side in (-1, 1):
        piece.beam("wood", (side * 0.75, -length - 0.1, 0), (-side * 0.12, -length - 0.1, height + 0.25), 0.09, shade=0.7)
        piece.beam("wood", (side * 0.75, length + 0.05, 0), (-side * 0.12, length + 0.05, height + 0.25), 0.09, shade=0.7)
        for y in (-1.5, 0.0, 1.5):
            piece.beam("canvas", (side * half, y, 0.05), (side * (half + 0.6), y, 0.0), 0.025, shade=0.7)
    piece.block("cloth", (0.2, 0.4, 0.12), (1.0, 2.2, 0.16), (0, 0, 4), 0.06, shade=0.5)
    piece.block("canvas", (0.2, 1.3, 0.25), (0.7, 0.4, 0.18), (0, 0, 8), 0.07)
    piece.hull([Vector((x, y, z)) for y in (-length, length) for x, z in ((-half, 0), (half, 0), (0, height))])


def weapon_rack(piece: Piece) -> None:
    for side in (-1, 1):
        piece.beam("wood", (side * 0.9, -0.3, 0), (side * 0.9, 0.0, 1.3), 0.09)
        piece.beam("wood", (side * 0.9, 0.35, 0), (side * 0.9, 0.0, 1.3), 0.09)
    for y, z in ((0.0, 1.22), (-0.14, 0.6)):
        piece.beam("wood", (-1.0, y, z), (1.0, y, z), 0.08)
    for index, x in enumerate((-0.6, -0.25, 0.15, 0.55)):
        lean = (x + 0.06, 0.02, 1.95 if index % 2 else 1.55)
        piece.beam("wood" if index % 2 else "iron", (x, -0.34, 0.03), lean, 0.04)
        if index % 2:
            piece.block("iron", (lean[0], lean[1] + 0.02, lean[2] + 0.1), (0.1, 0.03, 0.36), chamfer=0.014)
        else:
            piece.block("iron", (x + 0.045, -0.06, 1.15), (0.3, 0.06, 0.05), (14, 0, 0), 0.01)
    shield(piece, (0.95, -0.36, 0.5), 0.5)
    piece.solid((-1.0, -0.35, 0), (1.0, 0.35, 1.3))


def gibbet(piece: Piece) -> None:
    """Hanging cage beside the road: the bandits' warning."""
    piece.beam("wood", (0, 0, -0.4), (0.08, 0, 4.6), 0.24, shade=0.7)
    piece.beam("wood", (-0.4, 0, 4.4), (1.8, 0, 4.4), 0.2, shade=0.7)
    piece.beam("wood", (0.1, 0, 3.3), (1.1, 0, 4.3), 0.14, shade=0.7)
    piece.beam("iron", (1.5, 0, 4.4), (1.5, 0, 3.7), 0.04)
    for index in range(8):
        turn = math.tau * index / 8
        x, y = 1.5 + 0.42 * math.cos(turn), 0.42 * math.sin(turn)
        piece.beam("iron", (x, y, 1.9), (x, y, 3.2), 0.035)
        piece.beam("iron", (x, y, 3.2), (1.5, 0, 3.7), 0.035)
    for z in (1.9, 2.55, 3.2):
        piece.lathe("iron", [(0.45, 0), (0.45, 0.05), (0.39, 0.05)], 8, (1.5, 0, z))
    piece.scatter("bone", 7, (0.3, 0.3), (0.12, 0.2), 0.1, (1.5, 0, 1.98))
    piece.solid((-0.2, -0.2, 0), (0.25, 0.2, 4.5))


def well(piece: Piece) -> None:
    for row in range(3):
        for index in range(12):
            turn = math.tau * (index + 0.5 * (row % 2)) / 12
            if (row, index) in ((2, 3), (2, 4)):
                continue
            piece.block("rubble", (1.05 * math.cos(turn), 1.05 * math.sin(turn), 0.15 + row * 0.3), (0.36, 0.56, 0.29), (0, 0, math.degrees(turn)), 0.05, 0.02)
    piece.lathe("dark", [(0.88, 0.0), (0.88, 0.12)], 12)
    for side in (-1, 1):
        piece.beam("wood", (side * 1.15, 0, 0), (side * 1.15, 0, 2.3), 0.16, shade=0.7)
    piece.beam("wood", (-1.3, 0, 1.9), (1.3, 0, 1.9), 0.16, shade=0.75)
    piece.beam("canvas", (0.1, 0, 1.9), (0.1, 0, 0.8), 0.03, shade=0.7)
    piece.ring_solid(1.25, 0, 0.9)


def campfire(piece: Piece) -> None:
    for index in range(10):
        turn = math.tau * index / 10
        piece.block("rubble", (0.62 * math.cos(turn), 0.62 * math.sin(turn), 0.1), (0.24, 0.34, 0.24), (0, 0, math.degrees(turn)), 0.06, 0.03, 0.7)
    for index in range(5):
        turn = math.tau * index / 5 + 0.3
        piece.beam("wood", (0.5 * math.cos(turn), 0.5 * math.sin(turn), 0.06), (-0.08 * math.cos(turn), -0.08 * math.sin(turn), 0.42), 0.12, shade=0.35)
    piece.scatter("ember", 10, (0.34, 0.34), (0.08, 0.14), 0.1)
    for side in (-1, 1):
        piece.beam("wood", (side * 0.95, 0, 0), (side * 0.95, 0, 1.15), 0.07)
    piece.beam("iron", (-1.05, 0, 1.1), (1.05, 0, 1.1), 0.04)
    piece.lathe("iron", [(0.1, 0.0), (0.24, 0.08), (0.28, 0.26), (0.22, 0.4), (0.25, 0.43)], 10, (0, 0, 0.62))
    for x, y, turn in ((-1.9, 0.6, 70), (0.4, 1.9, 5), (1.9, -0.5, 100)):
        piece.beam("wood", (x - 0.75 * math.cos(math.radians(turn)), y - 0.75 * math.sin(math.radians(turn)), 0.2), (x + 0.75 * math.cos(math.radians(turn)), y + 0.75 * math.sin(math.radians(turn)), 0.2), 0.36, shade=0.7, chamfer=0.1)


def long_bone(piece: Piece, start: tuple, end: tuple, thick: float) -> None:
    """A limb bone: a waisted shaft between two pairs of knuckles."""
    first, last = Vector(start), Vector(end)
    way = (last - first).normalized()
    side = way.cross(Vector((0, 0, 1))).normalized() * thick * 0.55
    shades = piece.random.uniform(0.82, 1.0)
    tube(piece, "bone", [(*first, thick), (*first.lerp(last, 0.2), thick * 0.62), (*first.lerp(last, 0.5), thick * 0.5), (*first.lerp(last, 0.8), thick * 0.6), (*last, thick)], 6, 1, 0.08, shades)

    for end_at in (first, last):
        for knuckle in (-1, 1):
            ball = Matrix.Translation(end_at + side * knuckle)
            piece.lathe("bone", [(thick * 0.45, -thick * 0.85), (thick * 1.05, 0.0), (thick * 0.45, thick * 0.9)], 6, shade=shades, smooth=True, frame=ball)


def old_skull(piece: Piece, spot: tuple, turn: float, tilt: float) -> None:
    """A man's skull, 0.19 m wide, looking to -Y before it is turned and tipped."""
    frame = Matrix.Translation(spot) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(tilt), 4, "X")
    dome = frame @ Matrix.Diagonal((0.82, 1.08, 0.95, 1.0))
    piece.lathe("bone", [(0.0, -0.075), (0.07, -0.06), (0.108, 0.0), (0.104, 0.055), (0.066, 0.1), (0.0, 0.115)], 10, shade=1.0, smooth=True, frame=dome)
    piece.block("bone", (0, -0.085, -0.062), (0.1, 0.07, 0.07), (8, 0, 0), 0.02, shade=0.95, frame=frame)
    piece.block("bone", (0, -0.104, 0.028), (0.15, 0.03, 0.026), (0, 0, 0), 0.01, shade=1.0, frame=frame)
    piece.block("dark", (0, -0.122, -0.036), (0.026, 0.012, 0.034), (0, 0, 0), 0.005, shade=1.0, frame=frame)

    for side in (-1, 1):
        piece.block("dark", (side * 0.04, -0.107, -0.002), (0.046, 0.03, 0.042), (0, side * 10, 0), 0.012, shade=1.0, frame=frame)
        piece.block("bone", (side * 0.072, -0.07, -0.032), (0.026, 0.08, 0.024), (0, 0, side * 14), 0.008, shade=0.92, frame=frame)

    for tooth in range(6):
        piece.block("bone", (-0.035 + tooth * 0.014, -0.117, -0.1), (0.011, 0.012, 0.022), chamfer=0.003, shade=1.05, frame=frame)


def bones(piece: Piece) -> None:
    """Somebody who came before: the ribs still stand out of the ground, the rest lies where it fell."""
    for index in range(13):  # the spine, bone by bone: it sags where it leaves the ribs
        along = index / 12
        spot = (-0.44 + 0.86 * along, 0.09 * along * along - 0.03 * math.sin(math.pi * along), 0.075 + 0.03 * math.sin(math.pi * min(along * 1.4, 1.0)) - 0.05 * along * along)
        wide = 0.05 + 0.02 * along
        turn = piece.random.uniform(-9, 9)
        piece.block("bone", spot, (0.052, wide, wide * 0.85), (0, 0, turn), 0.012, shade=piece.random.uniform(0.82, 0.95))
        piece.block("bone", (spot[0] + 0.012, spot[1], spot[2] + wide * 0.62), (0.022, 0.016, 0.045), (0, 24, turn), 0.005, shade=0.95)

    for index in range(6):
        along = -0.33 + index * 0.095
        wide = 0.15 + 0.045 * math.sin(math.pi * (index + 0.7) / 6.5)

        for side in (-1, 1):
            if (index, side) in ((1, 1), (5, -1)):
                continue

            lean = piece.random.uniform(-0.03, 0.03)
            rib = [(along, 0.0, 0.09, 0.017), (along + 0.02 + lean, side * wide * 0.75, 0.2, 0.015), (along + 0.05 + lean, side * wide * 1.15, 0.13, 0.013), (along + 0.07 + lean, side * wide * 1.05, -0.03, 0.01)]
            tube(piece, "bone", rib, 5, 3, 0.06, piece.random.uniform(0.86, 1.0))


    for side in (-1, 1):  # the pelvis: a wing each side that closes low in front
        wing = [(0.42, 0.1, 0.07, 0.03), (0.4, 0.1 + side * 0.1, 0.13, 0.034), (0.47, 0.1 + side * 0.15, 0.1, 0.03), (0.55, 0.1 + side * 0.1, 0.03, 0.022), (0.57, 0.1 + side * 0.02, 0.03, 0.016)]
        tube(piece, "bone", wing, 6, 3, 0.1, 0.92)

    old_skull(piece, (-0.66, 0.2, 0.08), -62.0, -24.0)
    long_bone(piece, (0.5, -0.06, 0.035), (0.86, -0.28, 0.03), 0.03)
    long_bone(piece, (0.88, -0.24, 0.03), (0.74, 0.12, 0.03), 0.026)
    long_bone(piece, (0.55, 0.26, 0.035), (0.95, 0.34, 0.03), 0.03)
    long_bone(piece, (-0.28, -0.3, 0.03), (-0.02, -0.46, 0.03), 0.024)
    long_bone(piece, (-0.36, 0.36, 0.03), (-0.6, 0.52, 0.025), 0.022)

    for _ in range(7):  # the small ones of hands and feet
        x, y, turn = piece.random.uniform(-0.8, 1.0), piece.random.uniform(-0.55, 0.55), piece.random.uniform(0, math.pi)
        reach = (0.05 * math.cos(turn), 0.05 * math.sin(turn))
        piece.beam("bone", (x - reach[0], y - reach[1], 0.012), (x + reach[0], y + reach[1], 0.016), 0.02, chamfer=0.006)


def candles(piece: Piece) -> None:
    for _ in range(9):
        x, y, height = piece.random.uniform(-0.4, 0.4), piece.random.uniform(-0.3, 0.3), piece.random.uniform(0.08, 0.34)
        piece.lathe("bone", [(0.055, 0.0), (0.045, 0.02), (0.04, height)], 7, (x, y, 0.0))
        piece.lathe("ember", [(0.012, 0.0), (0.022, 0.03), (0.003, 0.09)], 5, (x, y, height))


def ivy(piece: Piece, width: float, height: float, count: int) -> None:
    """Ivy climbing a wall (y = 0) from the ground: leaf cards thinning out toward the top, over a few stems."""
    corners = ((0, 0), (1, 0), (1, 1), (0, 1))

    for index in range(5):
        x = piece.random.uniform(-width * 0.3, width * 0.3)
        top = (x + piece.random.uniform(-0.6, 0.6), -0.04, height * piece.random.uniform(0.5, 0.95))
        piece.beam("wood", (x, -0.04, 0), top, 0.05, shade=0.5)

    for _ in range(count):
        rise = piece.random.random() ** 1.35
        spread = width / 2.0 * (1.0 - 0.75 * rise) * (0.75 + 0.25 * math.sin(rise * 9.0))
        x, z, size = piece.random.gauss(0, 0.5) * spread, rise * height, piece.random.uniform(0.42, 0.8)
        frame = Matrix.Translation((x, -0.1 - piece.random.uniform(0.0, 0.14), z)) @ Matrix.Rotation(piece.random.uniform(-0.5, 0.5), 4, "Z") @ Matrix.Rotation(piece.random.uniform(-0.2, 0.55), 4, "X") @ Matrix.Rotation(piece.random.uniform(0, math.tau), 4, "Y")
        start = len(piece.mesh.faces)
        piece.add("leaf", [((a - 0.5) * size, 0.0, (b - 0.5) * size) for a, b in corners], [(0, 1, 2, 3)], piece.random.uniform(0.6, 1.0), frame)
        piece.mesh.faces.ensure_lookup_table()
        for loop, uv in zip(piece.mesh.faces[start].loops, corners):
            loop[piece.uv].uv = uv


def tuft(piece: Piece, count: int, reach: float, height: float, center: tuple = (0.0, 0.0)) -> None:
    """Grass and weeds between the stones: bent blades, two triangles each."""
    for _ in range(count):
        away, turn, lean = piece.random.random() ** 0.7 * reach, piece.random.uniform(0, math.tau), piece.random.uniform(0, math.tau)
        x, y, tall = center[0] + away * math.cos(turn), center[1] + away * math.sin(turn), height * piece.random.uniform(0.5, 1.15) * (1.15 - 0.5 * away / reach)
        across = (0.022 * math.cos(lean + 1.57), 0.022 * math.sin(lean + 1.57))
        bend = (math.cos(lean) * tall * 0.35, math.sin(lean) * tall * 0.35)
        points = [(x - across[0], y - across[1], 0.0), (x + across[0], y + across[1], 0.0), (x + across[0] + bend[0] * 0.35, y + across[1] + bend[1] * 0.35, tall * 0.6), (x + bend[0], y + bend[1], tall), (x - across[0] + bend[0] * 0.35, y - across[1] + bend[1] * 0.35, tall * 0.6)]
        piece.add("grass", points, [(0, 1, 2, 4), (4, 2, 3)], piece.random.uniform(0.75, 1.1))


DRESSING = {
    "rubble_s": lambda p: rubble(p, 1.0, 0.35, 16, (0.2, 0.45)),
    "rubble_m": lambda p: rubble(p, 1.9, 0.9, 34, (0.3, 0.75)),
    "rubble_l": lambda p: rubble(p, 3.0, 1.9, 64, (0.4, 1.05)),
    "beams": beams,
    "truss": lambda p: truss(p, 12.6),
    "plank_bridge": plank_bridge,
    "chest": chest,
    "chest_lid": chest_lid,
    "lever": lever,
    "lever_arm": lever_arm,
    "brazier": brazier,
    "torch": torch,
    "banner": lambda p: banner(p, 3.6, 0.9),
    "banner_short": lambda p: banner(p, 2.4, 1.1),
    "tomb": lambda p: tomb(p, False),
    "tomb_open": lambda p: tomb(p, True),
    "throne": throne,
    "stakes": stakes,
    "tent": tent,
    "weapon_rack": weapon_rack,
    "gibbet": gibbet,
    "well": well,
    "campfire": campfire,
    "bones": bones,
    "candles": candles,
    "ivy_a": lambda p: ivy(p, 4.2, 5.2, 150),
    "ivy_b": lambda p: ivy(p, 2.6, 3.2, 80),
    "tuft_a": lambda p: tuft(p, 70, 0.8, 0.34),
    "tuft_b": lambda p: tuft(p, 34, 0.4, 0.5),
    "tuft_c": lambda p: tuft(p, 80, 0.9, 0.95),
}
