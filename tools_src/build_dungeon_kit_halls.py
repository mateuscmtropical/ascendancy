"""The inside of the living armours' keep (boss_2), roofed and whole: art/dungeons/halls_kit.glb.

Vaulted halls 16, 24 and 32 m wide, made of bays 8 m long, and passages 8 m wide made of bays of 4 m (OathHalls puts
them together). A bay is two side walls, a pier at each end of them and one vault over it; a hall closes with an end
wall at each end. Every wall stands outside its hall: the inner face is the y = 0 of the piece, so a hall is as wide as
the plan says.

Same rules as build_dungeon_kit.py: one node per piece, slots by name, -Y (Godot +Z) is the outer side, origin on the
floor at the middle. References: the nave of Durham (pointed ribs on round shafts), the chapter house of Wells, the
great halls of Lothric and Leyndell (Dark Souls 3, Elden Ring). Shapes and measures are the Claude's.

Usage: python tools_src/build_dungeon_kit_halls.py   (bpy 5.2 wheel)
"""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

from dungeon_hall import tracery  # noqa: E402
from dungeon_masonry import UV_SIZES, Piece, export_kit  # noqa: E402

UV_SIZES["moonglass"] = 1.0
UV_SIZES["vault"] = 2.0

FOOT = -3.8  # walls go this far down: a hall may stand a storey above the next one
THICK = 1.2
POINT = 0.24  # how much of a gable there is in the round of every arch: 0 is an ellipse
HALLS = {16: 6.4, 24: 8.0, 32: 9.6}  # width of the hall -> rise of its vault
BAY, SPRING = 8.0, 8.0
PASSAGE, LOW_BAY, LOW_SPRING, LOW_RISE = 8.0, 4.0, 4.2, 3.0
DOOR = (4.2, 2.9, 0.8)  # wide, spring, point of the arch: the portcullis (4.2 x 5.4) fills it
DOOR_TOP = 6.02
NICHE = (2.7, 2.33, 0.75)  # the point of it stays under NICHE_TOP, where its wall ends
NICHE_DEEP, NICHE_TOP = 0.42, 4.25
WINDOW = (3.5, 4.95, 9.3, 0.9)  # wide, sill, spring, point
LANDING = 3.2  # a storey: how high the door over the archers' landing is, and how deep a stair goes


def swell(share: float, rise: float) -> float:
    """Height of an arch over its spring, share of the way from its middle (0) to its foot (1)."""
    share = min(abs(share), 1.0)

    return rise * ((1.0 - POINT) * math.sqrt(1.0 - share * share) + POINT * (1.0 - share))


def steps(count: int) -> list:
    """Shares from 0 to 1, close together near the foot, where the arch is steep."""
    return [math.sin(math.pi / 2.0 * index / count) for index in range(count + 1)]


def crown(half: float, spring: float, rise: float, count: int = 12) -> list:
    """The curve of an arch over a wall 2 * half wide, left to right, in (x, z)."""
    right = [(half * share, spring + swell(share, rise)) for share in steps(count)]

    return [(-x, z) for x, z in reversed(right[1:])] + right


def ring(piece: Piece, middle: float, size: tuple, front: float, back: float, thickness: float, count: int) -> list:
    """Voussoirs of a pointed arch round the x of its middle; its opening, right to left, in (x, z)."""
    wide, spring, point = size
    shift = Matrix.Translation((middle, 0.0, 0.0))
    half, radius = wide / 2.0, wide * point
    center = radius - half
    top = math.acos(center / radius)

    for side in (1, -1):
        for index in range(count):
            low, high = top * index / count, top * (index + 1) / count
            turn = (low + high) / 2.0
            reach = radius + thickness / 2.0
            spot = (side * (reach * math.cos(turn) - center), (front + back) / 2.0, spring + reach * math.sin(turn))
            piece.block("trim", spot, (thickness, back - front, reach * (high - low) * 0.985), (0, -side * math.degrees(turn), 0), 0.035, 0.006, frame=shift)
        turns = [top * index / count for index in range(count + 1)]
        band = [(side * (reach * math.cos(turn) - center), spring + reach * math.sin(turn)) for reach, turn in [(radius + 0.03, turn) for turn in turns] + [(radius + thickness - 0.04, turn) for turn in reversed(turns)]]
        piece.prism("trim", band, front + 0.05, back - 0.05, shade=0.55, frame=shift)

    curve = [(radius * math.cos(top * index / (count * 2)) - center, spring + radius * math.sin(top * index / (count * 2))) for index in range(count * 2 + 1)]

    return [(middle + x, z) for x, z in curve] + [(middle - x, z) for x, z in reversed(curve[:-1])]


def pierced(piece: Piece, left: float, right: float, low: float, top: list, opening: list, front: float, back: float, material: str = "ashlar") -> None:
    """A wall with an arch cut in it from its foot up; top goes left to right, opening right to left (ring)."""
    (first, _), (last, _) = opening[0], opening[-1]
    piece.prism(material, [(left, low), (last, low)] + opening[::-1] + [(first, low), (right, low)] + top[::-1], front, back)


def sheet(piece: Piece, material: str, grid: list, spots: list, shade: float = 1.0) -> None:
    """A curved ceiling from rows of points, seen from below; spots, the UV of each point in metres."""
    wide = len(grid[0])
    points = [point for row in grid for point in row]
    marks = [mark for row in spots for mark in row]
    faces = []

    for row in range(len(grid) - 1):
        for column in range(wide - 1):
            corner = row * wide + column
            quad = [corner, corner + 1, corner + wide + 1, corner + wide]
            loop = [index for place, index in enumerate(quad) if (Vector(points[index]) - Vector(points[quad[place - 1]])).length > 1e-5]
            if len(loop) > 2:
                a, b, c = (Vector(points[index]) for index in loop[:3])
                faces.append(loop if (b - a).cross(c - a).z < 0.0 else loop[::-1])

    before = len(piece.mesh.faces)
    piece.add(material, points, faces, shade, smooth=True)
    size = UV_SIZES[material]

    for face, indices in zip(list(piece.mesh.faces)[before:], faces):
        for loop, index in zip(face.loops, indices):
            loop[piece.uv].uv = (marks[index][0] / size, marks[index][1] / size)


def rib(piece: Piece, path: list, wide: float, deep: float, shade: float = 1.0) -> None:
    """A moulded rib under a vault along path (points in space): a square back and a keel below."""
    outline = [(-0.5, 0.12), (-0.5, -0.42), (-0.24, -0.78), (0.0, -1.0), (0.24, -0.78), (0.5, -0.42), (0.5, 0.12)]
    path = [Vector(point) for point in path]
    rows = []

    for index, point in enumerate(path):
        way = (path[min(index + 1, len(path) - 1)] - path[max(index - 1, 0)]).normalized()
        across = way.cross(Vector((0, 0, 1)))
        across = across.normalized() if across.length > 0.02 else rows[-1][1]
        rows.append((point, across, across.cross(way).normalized()))

    points = [tuple(point + across * (a * wide) + up * (b * deep)) for point, across, up in rows for a, b in outline]
    count = len(outline)
    faces = [(row * count + side, row * count + side + 1, (row + 1) * count + side + 1, (row + 1) * count + side) for row in range(len(rows) - 1) for side in range(count - 1)]
    middle = sum((Vector(points[index]) for index in faces[0]), Vector()) / 4.0
    a, b, c = (Vector(points[index]) for index in faces[0][:3])
    outward = (b - a).cross(c - a).dot(middle - rows[0][0] - rows[0][2] * (-0.4 * deep)) > 0.0
    piece.add("trim", points, faces if outward else [face[::-1] for face in faces], shade)


# ---------- the vault ----------


def vault(piece: Piece, span: float, rise: float, bay: float, spring: float, detail: int = 9) -> None:
    """One bay of a ribbed vault: two barrels crossing, so each side wall ends in an arch as high as the hall."""
    half, along = span / 2.0, bay / 2.0
    shares = steps(detail)
    lengths = {}

    for reach in (half, along):  # the way along each arch, for the courses of the stone
        run, total = [0.0], 0.0
        for one, two in zip(shares, shares[1:]):
            total += math.hypot((two - one) * reach, swell(two, rise) - swell(one, rise))
            run.append(total)
        lengths[reach] = run

    for side in (1, -1):
        for end in (1, -1):
            # Over the side wall: it curves along the hall and runs level towards the wall.
            level = [[(side * half * (share + (1.0 - share) * step / 4.0), end * along * share, spring + swell(share, rise)) for step in range(5)] for share in shares]
            marks = [[(point[0], end * run) for point in row] for row, run in zip(level, lengths[along])]
            sheet(piece, "vault", level, marks)
            # Over the nave: it curves across the hall and runs level towards the next bay.
            level = [[(side * half * share, end * along * (share + (1.0 - share) * step / 4.0), spring + swell(share, rise)) for step in range(5)] for share in shares]
            marks = [[(point[1], side * run) for point in row] for row, run in zip(level, lengths[half])]
            sheet(piece, "vault", level, marks)

    big = span > PASSAGE
    thin = 0.34 if big else 0.24
    fine = steps(12 if big else 8)

    for side in (1, -1):
        rib(piece, [(side * half * share, side * along * share, spring + swell(share, rise)) for share in fine[::-1]] + [(-side * half * share, -side * along * share, spring + swell(share, rise)) for share in fine[1:]], thin, thin * 1.15)
        rib(piece, [(side * (half - 0.05), along * share, spring + swell(share, rise)) for share in [-one for one in fine[::-1]] + fine[1:]], thin * 0.8, thin * 0.8)

    rib(piece, [(half * share, along, spring + swell(share, rise)) for share in [-one for one in fine[::-1]] + fine[1:]], thin * 1.75, thin * 1.5)
    top = spring + rise
    size = 0.62 if big else 0.36
    piece.lathe("trim", [(size * 0.2, -size * 0.95), (size * 0.62, -size * 0.8), (size * 0.72, -size * 0.55), (size, -size * 0.42), (size, 0.05)], 12, (0, 0, top), smooth=False)
    piece.lathe("gold", [(size * 0.1, -size * 1.12), (size * 0.34, -size * 1.0), (size * 0.36, -size * 0.86)], 8, (0, 0, top), 0.9)


def pier(piece: Piece, spring: float, foot: float = 0.0) -> None:
    """Three shafts against the wall between two bays, from the floor (foot) to where the ribs spring."""
    big = spring > LOW_SPRING
    thick = 0.36 if big else 0.24
    half_way = (foot + spring) / 2.0
    piece.prism("trim", [(-1.5 * thick, -0.3), (1.5 * thick, -0.3), (1.5 * thick, 0.42 * thick), (0.9 * thick, 1.5 * thick), (-0.9 * thick, 1.5 * thick), (-1.5 * thick, 0.42 * thick)], foot - 0.6, foot + 0.42, "Z", 0.95)
    piece.prism("trim", [(-1.35 * thick, -0.3), (1.35 * thick, -0.3), (1.35 * thick, 0.3 * thick), (0.8 * thick, 1.32 * thick), (-0.8 * thick, 1.32 * thick), (-1.35 * thick, 0.3 * thick)], foot + 0.42, foot + 0.6, "Z", 0.85)

    for x, y, radius in ((-1.02 * thick, 0.1 * thick, 0.42 * thick), (1.02 * thick, 0.1 * thick, 0.42 * thick), (0.0, 0.42 * thick, 0.78 * thick)):
        cap = radius * 1.75
        profile = [(radius * 1.3, foot + 0.55), (radius * 1.3, foot + 0.66), (radius, foot + 0.8), (radius, half_way - 0.12), (radius * 1.2, half_way - 0.05), (radius * 1.2, half_way + 0.05), (radius, half_way + 0.12), (radius, spring - 0.85), (radius * 1.22, spring - 0.8), (radius * 1.05, spring - 0.72), (cap, spring - 0.26)]
        piece.lathe("trim", profile, 10, (x, y, 0.0), 1.0, True)

    piece.prism("trim", [(-2.1 * thick, -0.3), (2.1 * thick, -0.3), (2.1 * thick, 0.9 * thick), (1.3 * thick, 2.0 * thick), (-1.3 * thick, 2.0 * thick), (-2.1 * thick, 0.9 * thick)], spring - 0.28, spring + 0.02, "Z", 1.05)
    piece.solid((-1.3 * thick, -0.2, FOOT), (1.3 * thick, 1.1 * thick, spring))


# ---------- the walls ----------


def foot_of_wall(piece: Piece, half: float, doors: float = 0.0, foot: float = 0.0) -> None:
    """Plinth and string course along the inside of a wall, broken by a door 2 * doors wide."""
    for left, right in ([(-half, -doors), (doors, half)] if doors else [(-half, half)]):
        piece.span("trim", (left, -0.1, foot - 0.1), (right, 0.16, foot + 0.34), 0.05, 0.95)
        piece.span("trim", (left, -0.1, foot + 0.34), (right, 0.1, foot + 0.46), 0.04, 0.85)


def niches(piece: Piece, middles: tuple, left: float, right: float) -> None:
    """Blind arches along the foot of a wall: the wall behind them is NICHE_DEEP further back."""
    borders = [left] + [(one + two) / 2.0 for one, two in zip(middles, middles[1:])] + [right]

    for middle, low, high in zip(middles, borders, borders[1:]):
        opening = ring(piece, middle, NICHE, -NICHE_DEEP + 0.02, 0.07, 0.26, 5)
        pierced(piece, low, high, FOOT, [(low, NICHE_TOP), (high, NICHE_TOP)], opening, -NICHE_DEEP, 0.0)
        for side in (-1, 1):
            foot = middle + side * (NICHE[0] / 2.0 + 0.02)
            piece.lathe("trim", [(0.17, 0.0), (0.17, 0.16), (0.105, 0.26), (0.1, NICHE[1] - 0.3), (0.18, NICHE[1] - 0.05), (0.18, NICHE[1] + 0.04)], 8, (foot, 0.03, 0.0), 1.05, True)

    piece.span("trim", (left, -NICHE_DEEP, NICHE_TOP - 0.02), (right, 0.16, NICHE_TOP + 0.2), 0.05)
    piece.span("trim", (left, -NICHE_DEEP, NICHE_TOP + 0.2), (right, 0.08, NICHE_TOP + 0.32), 0.03, 0.85)


def side(piece: Piece, rise: float, kind: str) -> None:
    """One bay of the side of a hall: arcade below, and under the arch of the vault a tall window, a plain wall or a door."""
    half = BAY / 2.0
    top = [(-half - 0.02, SPRING)] + [(x, z + 0.3) for x, z in crown(half, SPRING, rise)][1:-1] + [(half + 0.02, SPRING)]

    if kind == "door":
        opening = ring(piece, 0.0, DOOR, -THICK - 0.05, 0.14, 0.4, 8)
        pierced(piece, -half, half, FOOT, [(-half, DOOR_TOP + 0.9), (half, DOOR_TOP + 0.9)], opening, -THICK, 0.0)
        piece.prism("ashlar", [(-half, DOOR_TOP + 0.9), (half, DOOR_TOP + 0.9)] + top[::-1], -THICK, 0.0)
        door_frame(piece)
        foot_of_wall(piece, half, DOOR[0] / 2.0 + 0.42)
        piece.span("trim", (-half, -0.1, DOOR_TOP + 0.75), (half, 0.16, DOOR_TOP + 0.98), 0.05)
        crest(piece, (0.0, 0.0, SPRING + rise * 0.36), 1.5)
        solid_door(piece, half, SPRING + rise)
        return

    wide, sill, spring, point = WINDOW
    piece.solid((-half, -THICK, FOOT), (half, 0.0, SPRING + rise))

    if kind == "upper":  # the floor of the landing stands LANDING up this wall: it would cut the arcade in two
        piece.prism("ashlar", [(-half, FOOT), (half, FOOT), (half, sill), (-half, sill)], -THICK, 0.0)
        foot_of_wall(piece, half, foot=LANDING)
    else:
        piece.prism("ashlar", [(-half, FOOT), (half, FOOT), (half, NICHE_TOP), (-half, NICHE_TOP)], -THICK, -NICHE_DEEP)
        niches(piece, (-half / 2.0, half / 2.0), -half, half)
        foot_of_wall(piece, half)

    if kind == "plain":
        piece.prism("ashlar", [(-half, NICHE_TOP), (half, NICHE_TOP)] + top[::-1], -THICK, 0.0)
        crest(piece, (0.0, 0.0, SPRING + rise * 0.3), 1.5)
        return

    if kind == "window":
        piece.prism("ashlar", [(-half, NICHE_TOP), (half, NICHE_TOP), (half, sill), (-half, sill)], -THICK, 0.0)

    opening = ring(piece, 0.0, (wide, spring, point), -0.34, 0.1, 0.34, 8)
    pierced(piece, -half, half, sill, top, opening, -THICK, 0.0)
    glaze(piece, wide, sill, spring, point)

    for edge in (-1, 1):
        piece.lathe("trim", [(0.2, sill), (0.2, sill + 0.2), (0.12, sill + 0.32), (0.12, spring - 0.42), (0.21, spring - 0.1), (0.21, spring + 0.02)], 8, (edge * (wide / 2.0 + 0.06), 0.02, 0.0), 1.05, True)

    piece.block("trim", (0, 0.0, sill - 0.08), (wide + 0.9, 0.5, 0.24), chamfer=0.05)


def glaze(piece: Piece, wide: float, sill: float, spring: float, point: float) -> None:
    """The stone bars of a lancet window and the glass behind them."""
    half, radius = wide / 2.0, wide * point
    center = radius - half
    top = math.acos(center / radius)
    curve = [(radius * math.cos(top * index / 8) - center, spring + radius * math.sin(top * index / 8)) for index in range(9)]
    outline = [(-half, sill), (half, sill)] + curve + [(-x, z) for x, z in reversed(curve[:-1])]
    frame = Matrix.Translation((0.0, -0.5, 0.0))
    bars = Piece(piece.name + "Bars")
    tracery(bars, wide, sill, spring, point, 2, 0.13)
    join(piece, bars, frame)
    piece.beam("trim", (-half, -0.5, (sill + spring) / 2.0), (half, -0.5, (sill + spring) / 2.0), 0.13, 0.18, 1.0)
    piece.prism("moonglass", outline, -0.62, -0.58)


def join(piece: Piece, other: Piece, frame: Matrix) -> None:
    """Everything in other, moved by frame, as part of piece."""
    for face in list(other.mesh.faces):
        slot = other.slots[face.material_index]
        points = [tuple(loop.vert.co) for loop in face.loops]
        piece.add(slot, points, [tuple(range(len(points)))], 1.0, frame)


def crest(piece: Piece, at: tuple, size: float) -> None:
    """The mark of the oath in relief: a shield split down the middle, a sword through it."""
    x, y, z = at
    outline = [(-0.62, 0.8), (0.0, 0.92), (0.62, 0.8), (0.62, -0.05), (0.36, -0.62), (0.0, -0.95), (-0.36, -0.62), (-0.62, -0.05)]
    piece.prism("trim", [(x + a * size * 1.16, z + b * size * 1.14) for a, b in outline], y - 0.02, y + 0.1, shade=0.7)
    piece.prism("trim", [(x + a * size, z + b * size) for a, b in outline], y, y + 0.2, shade=1.05)
    piece.block("iron", (x, y + 0.24, z - 0.05 * size), (0.13 * size, 0.09, 1.9 * size), chamfer=0.03, shade=1.2)
    piece.block("gold", (x, y + 0.26, z + 0.62 * size), (0.6 * size, 0.11, 0.1 * size), chamfer=0.03, shade=0.9)
    piece.lathe("gold", [(0.09 * size, -0.05), (0.09 * size, 0.09)], 8, (0, 0, 0), 0.9, frame=Matrix.Translation((x, y + 0.24, z + 0.96 * size)) @ Matrix.Rotation(-math.pi / 2.0, 4, "X"))


def door_frame(piece: Piece, foot: float = 0.0) -> None:
    """Jambs of a portal: shafts in two steps on the inner side, dressed stones on the outer."""
    half = DOOR[0] / 2.0

    for edge in (-1, 1):
        for out, radius in ((0.1, 0.13), (0.36, 0.11)):
            piece.lathe("trim", [(radius * 1.6, 0.0), (radius * 1.6, 0.3), (radius, 0.42), (radius, DOOR[1] - 0.4), (radius * 1.7, DOOR[1] - 0.08), (radius * 1.7, DOOR[1] + 0.03)], 8, (edge * (half + out), 0.05, foot), 1.05, True)
        piece.quoins(edge * half, edge, -THICK - 0.05, 0.6, foot, foot + DOOR[1])


def solid_door(piece: Piece, half: float, tall: float, foot: float = 0.0) -> None:
    gap = DOOR[0] / 2.0
    piece.solid((-half, -THICK, FOOT), (-gap, 0.0, tall))
    piece.solid((gap, -THICK, FOOT), (half, 0.0, tall))
    piece.solid((-gap, -THICK, foot + DOOR_TOP - 0.5), (gap, 0.0, tall))
    piece.solid((-gap, -THICK, FOOT), (gap, 0.0, foot - 0.05))


def low_side(piece: Piece, lit: bool, foot: float = 0.0) -> None:
    """4 m of the side of a passage: one blind arch, or a plain wall for a torch. foot: how far below the spring's own
    floor it stands, beside the foot of a stair; there it has no plinth where it is lit, for the stair goes down it."""
    half = LOW_BAY / 2.0
    top = [(-half - 0.02, LOW_SPRING)] + [(x, z + 0.2) for x, z in crown(half, LOW_SPRING, LOW_RISE, 8)][1:-1] + [(half + 0.02, LOW_SPRING)]
    low = FOOT + min(foot, 0.0)

    if lit:
        piece.prism("ashlar", [(-half, low), (half, low)] + top[::-1], -THICK, 0.0)
        piece.span("trim", (-half, -0.1, 2.9), (half, 0.09, 3.06), 0.04)
    else:
        piece.prism("ashlar", [(-half, low), (half, low)] + top[::-1], -THICK, -0.3)
        opening = ring(piece, 0.0, (2.5, 2.9, 0.78), -0.3, 0.07, 0.26, 5)
        pierced(piece, -half, half, low, top, opening, -0.3, 0.0)

    if foot == 0.0 or not lit:
        piece.span("trim", (-half, -0.32, foot - 0.1), (half, 0.16, foot + 0.34), 0.05, 0.95)
        piece.span("trim", (-half, -0.32, foot + 0.34), (half, 0.1, foot + 0.46), 0.04, 0.85)

    piece.solid((-half, -THICK, low), (half, 0.0, LOW_SPRING + LOW_RISE))


def wheel(piece: Piece, middle: float, radius: float, petals: int, front: float, back: float, blind: bool) -> None:
    """A rose window: a ring of dressed stones, a hub, petals between two rings of bars, and the glass, or a wall."""
    count = petals * 3

    for index in range(count):
        turn = math.tau * (index + 0.5) / count
        reach = radius + 0.24
        piece.block("trim", (reach * math.cos(turn), (front + back) / 2.0, middle + reach * math.sin(turn)), (0.48, back - front, math.tau * reach / count * 0.985), (0, -math.degrees(turn), 0), 0.035, 0.006)

    def bar(points: list, wide: float) -> None:
        for one, two in zip(points, points[1:]):
            piece.beam("trim", (one[0], -0.5, middle + one[1]), (two[0], -0.5, middle + two[1]), wide, wide * 1.4, 1.0)

    def circle(x: float, z: float, size: float, sides: int) -> list:
        return [(x + size * math.cos(math.tau * index / sides), z + size * math.sin(math.tau * index / sides)) for index in range(sides + 1)]

    bar(circle(0.0, 0.0, radius * 0.24, 16), 0.16)
    bar(circle(0.0, 0.0, radius * 0.985, 40), 0.16)

    for index in range(petals):
        turn = math.tau * index / petals
        bar([(radius * 0.24 * math.cos(turn), radius * 0.24 * math.sin(turn)), (radius * 0.72 * math.cos(turn), radius * 0.72 * math.sin(turn))], 0.14)
        half_way = turn + math.pi / petals
        bar(circle(radius * 0.8 * math.cos(half_way), radius * 0.8 * math.sin(half_way), radius * 0.17, 12), 0.11)

    glass = [(radius * math.cos(math.tau * index / 40), middle + radius * math.sin(math.tau * index / 40)) for index in range(40)]
    piece.prism("ashlar" if blind else "moonglass", glass, -THICK if blind else -0.62, -0.58, shade=0.8 if blind else 1.0)


def end(piece: Piece, span: int, kind: str) -> None:
    """The end of a hall under the arch of its vault: a door or an arcade below, a wheel of glass above. The wheel is
    blind over a door at the foot of a stair: the vault of that passage reaches above the sill of the glass. Over a
    door a storey up there is only room for a small one, right under the vault."""
    half, rise = span / 2.0, HALLS[span]
    radius, middle, petals = (2.2, 12.6, 8) if kind == "high" else {16: (2.0, 9.6, 8), 24: (3.0, 11.0, 10), 32: (4.3, 12.2, 12)}[span]
    outline = [(x, z + 0.3) for x, z in crown(half + 0.02, SPRING, rise, 14)]
    share = next(step / 1000.0 for step in range(1000, -1, -1) if SPRING + 0.3 + swell(step / 1000.0, rise) >= middle)
    edge = (half + 0.02) * share
    low = [(half + 0.02, SPRING)] + [point for point in outline[::-1] if point[0] > edge and point[1] < middle] + [(edge, middle)]
    high = [(edge, middle)] + [point for point in outline[::-1] if abs(point[0]) < edge and point[1] > middle] + [(-edge, middle)]
    arc = [(radius * math.cos(math.pi * index / 20), radius * math.sin(math.pi * index / 20)) for index in range(21)]
    lower = low + [(x, middle - z) for x, z in arc] + [(-x, z) for x, z in reversed(low)]

    if kind != "arcade":
        foot = LANDING if kind == "high" else 0.0
        low_end = foot if foot else FOOT
        opening = ring(piece, 0.0, (DOOR[0], DOOR[1] + foot, DOOR[2]), -THICK - 0.05, 0.14, 0.4, 8)
        sill = [(-half - 0.02, FOOT), (half + 0.02, FOOT), (half + 0.02, foot), (-half - 0.02, foot)]
        piece.prism("ashlar", [(-half - 0.02, low_end), (opening[-1][0], low_end)] + opening[::-1] + [(opening[0][0], low_end), (half + 0.02, low_end)] + lower, -THICK, 0.0)
        door_frame(piece, foot)

        if foot:
            piece.prism("ashlar", sill, -THICK, 0.0)
        else:
            foot_of_wall(piece, half, DOOR[0] / 2.0 + 0.42)

        for left, right in ((-half, -DOOR[0] / 2.0 - 0.75), (DOOR[0] / 2.0 + 0.75, half)):
            piece.span("trim", (left, -0.1, foot + NICHE_TOP), (right, 0.16, foot + NICHE_TOP + 0.22), 0.05)

        solid_door(piece, half, SPRING + rise, foot)
    else:
        count = span // 4
        piece.prism("ashlar", [(-half - 0.02, FOOT), (half + 0.02, FOOT), (half + 0.02, NICHE_TOP), (-half - 0.02, NICHE_TOP)], -THICK, -NICHE_DEEP)
        niches(piece, tuple(-half + 2.0 + 4.0 * index for index in range(count)), -half, half)
        piece.prism("ashlar", [(-half - 0.02, NICHE_TOP), (half + 0.02, NICHE_TOP)] + lower, -THICK, 0.0)
        foot_of_wall(piece, half)
        piece.solid((-half, -THICK, FOOT), (half, 0.0, SPRING + rise))

    piece.prism("ashlar", high + [(-x, middle + z) for x, z in arc], -THICK, 0.0)

    for left, right in ((-half, -1.8), (1.8, half)) if kind == "high" else ((-half, half),):  # into the stones of the arch
        piece.span("trim", (left, -0.1, SPRING - 0.14), (right, 0.14, SPRING + 0.08), 0.05)

    wheel(piece, middle, radius, petals, -0.36, 0.12, kind in ("blind", "high"))


# ---------- what stands in the halls ----------


def torus(piece: Piece, material: str, radius: float, thick: float, frame: Matrix, sides: int = 36, shade: float = 1.0, flat: float = 1.0) -> None:
    """A ring of metal lying in the plane z = 0 of frame; flat widens it into a hoop."""
    corners = [(thick * math.cos(math.tau * index / 6), thick * flat * math.sin(math.tau * index / 6)) for index in range(6)]
    points = [((radius + a) * math.cos(math.tau * step / sides), (radius + a) * math.sin(math.tau * step / sides), b) for step in range(sides) for a, b in corners]
    faces = [(step * 6 + one, ((step + 1) % sides) * 6 + one, ((step + 1) % sides) * 6 + (one + 1) % 6, step * 6 + (one + 1) % 6) for step in range(sides) for one in range(6)]
    piece.add(material, points, faces, shade, frame, True)


def corona(piece: Piece) -> None:
    """An iron crown of candles hung from the vault; the origin is the hook, the ring 5.4 m below."""
    drop, radius = -5.4, 1.75

    for turn in range(8):
        link = drop + 1.7 + (3.7 / 8.0) * (turn + 0.5)
        piece.block("rust", (0, 0, link), (0.09, 0.05, 0.42), (0, 0, 90 * (turn % 2)), 0.02, shade=0.8)

    piece.lathe("iron", [(0.05, drop + 1.35), (0.16, drop + 1.5), (0.05, drop + 1.72)], 8)
    torus(piece, "iron", radius, 0.05, Matrix.Translation((0, 0, drop)), 32, 1.0, 2.2)
    torus(piece, "gold", radius + 0.02, 0.03, Matrix.Translation((0, 0, drop + 0.13)), 32, 0.9)
    torus(piece, "iron", radius * 0.45, 0.04, Matrix.Translation((0, 0, drop)), 20, 1.0, 1.6)

    for index in range(4):
        turn = math.tau * index / 4.0
        way = Vector((math.cos(turn), math.sin(turn), 0.0))
        piece.beam("rust", way * radius + Vector((0, 0, drop + 0.05)), (0, 0, drop + 1.5), 0.045, 0.045, 0.8, 0.0)
        piece.beam("iron", way * radius + Vector((0, 0, drop)), -way * radius + Vector((0, 0, drop)), 0.05, 0.07, 0.9, 0.0)

    for index in range(12):
        turn = math.tau * (index + 0.5) / 12.0
        x, y = radius * math.cos(turn), radius * math.sin(turn)
        piece.lathe("iron", [(0.05, drop + 0.08), (0.13, drop + 0.15), (0.13, drop + 0.18)], 8, (x, y, 0.0))
        piece.lathe("bone", [(0.055, drop + 0.17), (0.05, drop + 0.17 + 0.2 + 0.07 * (index % 3))], 6, (x, y, 0.0), 1.1)
        piece.lathe("lamp", [(0.012, 0.0), (0.034, 0.05), (0.024, 0.11), (0.003, 0.19)], 6, (x, y, drop + 0.38 + 0.07 * (index % 3)), 1.0, True)


def doors(piece: Piece) -> None:
    """The way out: two leaves of oak and iron that fill a doorway, shut."""
    wide, spring, point = DOOR
    half, radius = wide / 2.0, wide * point
    center = radius - half
    top = math.acos(center / radius)
    curve = [(radius * math.cos(top * index / 8) - center, spring + radius * math.sin(top * index / 8)) for index in range(9)]
    boards = 5

    for side_of in (-1, 1):
        for board in range(boards):
            left, right = half * board / boards + 0.012, half * (board + 1) / boards - 0.012
            high = [spring + math.sqrt(max(radius * radius - (x + center) ** 2, 0.0)) for x in (left, right)]
            ends = [(side_of * left, 0.0), (side_of * right, 0.0), (side_of * right, high[1]), (side_of * left, high[0])]
            piece.prism("plank", ends if side_of > 0 else ends[::-1], -0.09 - 0.012 * (board % 2), 0.05 + 0.012 * (board % 2), shade=0.86 + 0.07 * ((board * 3) % 4))

        for height in (0.55, 2.0, 3.45):
            piece.span("iron", (min(side_of * 0.06, side_of * (half - 0.08)), -0.13, height), (max(side_of * 0.06, side_of * (half - 0.08)), 0.1, height + 0.2), 0.02, 1.1)
            for bolt in range(4):
                piece.lathe("rust", [(0.055, 0.0), (0.05, 0.03), (0.0, 0.045)], 6, frame=Matrix.Translation((side_of * (0.3 + 0.48 * bolt), 0.1, height + 0.1)) @ Matrix.Rotation(-math.pi / 2.0, 4, "X"))

        torus(piece, "iron", 0.17, 0.025, Matrix.Translation((side_of * 0.3, 0.14, 1.5)) @ Matrix.Rotation(math.radians(80), 4, "X"), 16)

    for one, two in zip(curve, curve[1:]):
        for side_of in (-1, 1):
            piece.beam("iron", (side_of * one[0] * 0.985, -0.02, one[1] - 0.04), (side_of * two[0] * 0.985, -0.02, two[1] - 0.04), 0.1, 0.24, 1.0)

    piece.solid((-half, -0.2, -0.1), (half, 0.15, DOOR_TOP))


def plinth(piece: Piece) -> None:
    """What an empty suit of armour stands on along a hall."""
    piece.span("trim", (-0.85, -0.85, -0.2), (0.85, 0.85, 0.14), 0.05, 0.9)
    piece.span("ashlar", (-0.72, -0.72, 0.14), (0.72, 0.72, 0.4), 0.04)
    piece.span("trim", (-0.8, -0.8, 0.4), (0.8, 0.8, 0.5), 0.04, 1.05)
    piece.solid((-0.8, -0.8, -0.2), (0.8, 0.8, 0.5))


def breastwork(piece: Piece) -> None:
    """A low wall to take cover behind in the gallery: 3.4 m long, up to the chest."""
    piece.span("trim", (-1.8, -0.46, -0.2), (1.8, 0.46, 0.22), 0.05, 0.9)
    piece.span("ashlar", (-1.66, -0.34, 0.2), (1.66, 0.34, 1.08), 0.03)
    piece.span("trim", (-1.8, -0.46, 1.06), (1.8, 0.46, 1.28), 0.06, 1.05)

    for edge in (-1, 1):
        piece.span("trim", (edge * 1.62 - 0.26, -0.5, -0.1), (edge * 1.62 + 0.26, 0.5, 1.4), 0.06, 1.0)
        piece.lathe("trim", [(0.24, 1.38), (0.3, 1.5), (0.24, 1.68), (0.02, 1.84)], 8, (edge * 1.62, 0.0, 0.0), 1.05)

    piece.solid((-1.9, -0.5, -0.2), (1.9, 0.5, 1.4))


def armillary(piece: Piece) -> None:
    """The great sphere of the star chamber: rings of brass round a cold star, 5.4 m high on a stone drum."""
    piece.lathe("trim", [(1.75, -0.2), (1.75, 0.22), (1.6, 0.3), (1.6, 0.42)], 20, shade=0.9)
    piece.lathe("ashlar", [(1.35, 0.4), (1.3, 1.05)], 20)
    piece.lathe("trim", [(1.45, 1.02), (1.45, 1.18), (1.1, 1.3), (0.5, 1.42)], 20, shade=1.05)
    piece.lathe("iron", [(0.3, 1.3), (0.2, 1.5), (0.14, 1.85), (0.22, 1.98)], 10)
    heart = Matrix.Translation((0.0, 0.0, 3.55))
    tilted = heart @ Matrix.Rotation(math.radians(23), 4, "Y")
    rings = ((1.72, 0.055, 1.5, 0.0, 0.0), (1.6, 0.045, 2.4, 90.0, 0.0), (1.6, 0.045, 2.4, 90.0, 60.0), (1.6, 0.045, 2.4, 90.0, 120.0), (1.2, 0.035, 2.0, 0.0, 40.0), (0.86, 0.03, 1.6, 62.0, 15.0))

    for radius, thick, flat, lean, turn in rings:
        frame = tilted @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(lean), 4, "X")
        torus(piece, "gold", radius, thick, frame, 40, 1.0, flat)

    torus(piece, "iron", 1.82, 0.07, heart @ Matrix.Rotation(math.pi / 2.0, 4, "X"), 40, 0.9, 1.4)
    piece.beam("iron", tilted @ Vector((0, 0, -1.8)), tilted @ Vector((0, 0, 1.8)), 0.05, 0.05, 1.0, 0.0)
    star = Matrix.Translation((0.0, 0.0, 3.55))
    piece.lathe("sliver", [(0.02, -0.52), (0.2, -0.14), (0.26, 0.0), (0.2, 0.14), (0.02, 0.52)], 8, frame=star)

    for index, (radius, turn) in enumerate(((1.2, 0.8), (1.2, 3.6), (0.86, 2.1))):
        spot = tilted @ Matrix.Rotation(turn, 4, "Z") @ Vector((radius, 0.0, 0.0))
        piece.lathe("crystal", [(0.02, -0.12), (0.12, 0.0), (0.02, 0.12)], 8, tuple(spot), 1.0 + 0.1 * index, True)

    piece.ring_solid(1.62, -0.2, 1.3, 12)
    piece.ring_solid(0.5, 1.3, 5.3, 8)


ENDS = (("door", 16), ("arcade", 24), ("blind", 24), ("high", 24), ("arcade", 32), ("door", 32))
PIECES = {
    **{f"halls_vault_{span}": (lambda p, span=span, rise=rise: vault(p, span, rise, BAY, SPRING)) for span, rise in HALLS.items()},
    "halls_vault_8": lambda p: vault(p, PASSAGE, LOW_RISE, LOW_BAY, LOW_SPRING, 7),
    **{f"halls_side_{kind}_{span}": (lambda p, rise=rise, kind=kind: side(p, rise, kind)) for span, rise in HALLS.items() for kind in ("window", "plain", "door")},
    "halls_side_upper_24": lambda p: side(p, HALLS[24], "upper"),
    "halls_low_side": lambda p: low_side(p, False),
    "halls_low_side_lit": lambda p: low_side(p, True),
    "halls_low_side_deep": lambda p: low_side(p, False, -LANDING),
    "halls_low_side_stair": lambda p: low_side(p, True, -LANDING),
    **{f"halls_end_{kind}_{span}": (lambda p, span=span, kind=kind: end(p, span, kind)) for kind, span in ENDS},
    "halls_pier": lambda p: pier(p, SPRING),
    "halls_low_pier": lambda p: pier(p, LOW_SPRING),
    "halls_low_pier_deep": lambda p: pier(p, LOW_SPRING, -LANDING),
    "halls_doors": doors,
    "halls_corona": corona,
    "halls_plinth": plinth,
    "halls_breastwork": breastwork,
    "halls_armillary": armillary,
}


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    slots = {}

    for piece_name, build in PIECES.items():
        shaped = Piece(piece_name)
        build(shaped)
        shaped.finish(slots, 0.0)

    export_kit("halls_kit.glb")
