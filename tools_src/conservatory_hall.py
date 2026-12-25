"""The Great Glasshouse of Glasshaven: a round hall 38 m wide under a glass dome, three long wings, and a gallery with
a winding stair inside. Iron painted ivory, ring beams gone green, gilt where it meets; the panes are a piece of their
own (haven_pane), because glass throws no shadow here.

Axes: x east, y north, z up; the origin is the middle of the lot, on the ground of the city. TOP is the floor of the
terrace the house stands on, and the hall is round (0, HALL_Y). Numbers are Claude's, the owner chose none."""

import math

import numpy as np

import haven_house as h
from haven_house import STONE, UP, srgb
from haven_mesh import Mesh, unit

IVORY, VERDIGRIS, GILT = srgb("EFE8D6"), srgb("4E8F84"), srgb("CF9F45")
TOP, HALL_Y = 5.4, 6.0
RADIUS, PANELS = 19.0, 32
STEP = 360.0 / PANELS
DOOR = 270.0  # the way in, over the grand stair
WINGS = (0.0, 90.0, 180.0)
WING_HALF, WING_EAVE, WING_CROWN = 8.95, 4.6, 12.0
WING_FROM, WING_TO = 16.7, 35.0
PLINTH = 1.05
DRUM = 16.5  # where the dome starts
WALK, WALK_IN, WALK_OUT = 12.2, 15.4, 18.75  # the gallery: height, inner and outer edge
DOME = ((19.0, 16.5), (18.75, 19.6), (17.9, 22.7), (16.4, 25.7), (14.2, 28.6), (11.4, 31.2), (8.2, 33.4), (4.9, 35.1), (3.0, 35.8))
LANTERN = ((3.0, 35.8), (3.0, 40.4), (2.35, 42.0), (1.3, 43.1), (0.35, 43.6))
STAIR_AT, STAIR_WIDE, STAIR_CORE = (12.7, 45.0), 2.7, 0.62  # radius and degrees of its middle; its own radii
STAIR_TURNS, STAIR_END = 3.0, 10.0  # degrees at which it arrives
LANDING = 80.0  # of the circle, from there on, is flat
PATCH = ("7FC8C0", "E8B45A", "D77F7A", "8FB8DE", "A8CF86")  # a few coloured panes at the foot of the dome


def on(reach: float, degrees: float, z: float) -> np.ndarray:
    angle = math.radians(degrees)

    return np.array([reach * math.cos(angle), reach * math.sin(angle), z])


def frame(degrees: float) -> list:
    out = on(1.0, degrees, 0.0)

    return [out, np.cross(UP, out), UP]


def apart(degrees: float, other: float) -> float:
    return (degrees - other + 180.0) % 360.0 - 180.0


def wing_of(degrees: float) -> float | None:
    """The wing that opens behind that panel of the hall, None where the hall has a wall."""
    return next((wing for wing in WINGS if abs(apart(degrees, wing)) < STEP * 2.4), None)


def vault(across: float) -> float:
    """Height of a wing's roof that far from its middle."""
    share = min(1.0, abs(across) / WING_HALF)

    return WING_EAVE + (WING_CROWN - WING_EAVE) * math.sqrt(1.0 - share * share)


def rib(mesh: Mesh, path: list, wide: float, deep: float, outward, color=IVORY, key: str = "ware") -> None:
    """A curved iron bar: straight lengths along the path. outward(point) tells which way its depth lies."""
    for start, end in zip(path, path[1:]):
        middle = (start + end) * 0.5
        along = unit(end - start)
        out = np.asarray(outward(middle), dtype=float)
        out = unit(out - along * (out @ along))
        mesh.block(key, middle, (np.linalg.norm(end - start) + deep * 0.12, wide, deep), color, 0.03, [along, np.cross(out, along), out])


def ring(mesh: Mesh, reach: float, z: float, wide: float, tall: float, color, parts: int = PANELS, skip=lambda _degrees: False) -> None:
    for part in range(parts):
        middle = DOOR + 360.0 * part / parts

        if not skip(middle):
            chord = 2.0 * (reach + wide * 0.5) * math.tan(math.pi / parts)
            mesh.block("ware", on(reach, middle, z), (wide, chord, tall), color, 0.04, frame(middle))


def away(point) -> np.ndarray:
    return np.array([point[0], point[1], 0.0])


# ---------- the round hall ----------

def drum(mesh: Mesh) -> None:
    mesh.place(0.0, HALL_Y, TOP)

    for part in range(PANELS):
        middle, corner = DOOR + STEP * part, DOOR + STEP * (part + 0.5)
        between_wings = wing_of(middle) is not None and wing_of(corner + STEP * 0.5) is not None
        foot = vault(RADIUS * math.sin(math.radians(apart(corner, wing_of(corner) or 0.0)))) if between_wings else 0.0
        rib(mesh, [on(RADIUS, corner, foot), on(RADIUS, corner, DRUM)], 0.3, 0.46, away, IVORY)

        if mesh.detail and not between_wings:
            mesh.block("stone", on(RADIUS, corner, PLINTH * 0.5 + 0.1), (0.86, 0.72, PLINTH + 0.2), mesh.tone(STONE[2], 0.06), 0.06, frame(corner))

        for z in (4.4, 8.4):  # cross bars, bent like a bow under the gallery
            if wing_of(middle) is None and part != 0:
                rib(mesh, [on(RADIUS, corner - STEP, z), on(RADIUS, corner, z)], 0.16, 0.2, away, VERDIGRIS)

        if wing_of(middle) is None and part != 0:
            plinth(mesh, middle)

    ring(mesh, RADIUS + 0.05, WALK - 0.05, 0.5, 0.42, VERDIGRIS, skip=lambda degrees: wing_of(degrees) is not None and abs(apart(degrees, wing_of(degrees))) < 1.0)
    ring(mesh, RADIUS + 0.12, DRUM + 0.1, 0.9, 0.62, VERDIGRIS)
    ring(mesh, RADIUS + 0.34, DRUM + 0.52, 0.8, 0.2, IVORY)

    if mesh.detail:
        for part in range(PANELS * 2):  # gilt drops under the cornice
            mesh.lathe("ware", on(RADIUS + 0.45, DOOR + STEP * 0.5 * part, DRUM - 0.42), [(0.0, -0.2), (0.12, -0.08), (0.14, 0.04), (0.07, 0.2)], 6, GILT)


def plinth(mesh: Mesh, middle: float) -> None:
    out, side, _up = frame(middle)
    wide = 2.0 * RADIUS * math.tan(math.radians(STEP * 0.5))
    face = h.Wall(mesh, on(RADIUS + 0.22, middle, 0.0) - side * wide * 0.5, side, wide, PLINTH)
    face.stones(STONE, 0.34, (0.5, 1.0), 0.05)
    back = h.Wall(mesh, on(RADIUS - 0.24, middle, 0.0) + side * wide * 0.5, -side, wide, PLINTH)
    back.stones(STONE, 0.34, (0.6, 1.2), 0.04)
    mesh.block("stone", on(RADIUS, middle, PLINTH + 0.05), (0.72, wide, 0.16), mesh.tone(STONE[2], 0.05), 0.05, [out, side, UP])


def dome(mesh: Mesh) -> None:
    mesh.place(0.0, HALL_Y, TOP)
    upward = lambda point: np.array([point[0], point[1], 9.0])  # noqa: E731
    rows = DOME if mesh.detail else DOME[::2]

    for part in range(PANELS):
        corner = DOOR + STEP * (part + 0.5)
        is_main = part % 2 == 0
        path = [on(reach, corner, z) for reach, z in (rows if is_main else rows[:-1])]
        rib(mesh, path, 0.32 if is_main else 0.17, 0.5 if is_main else 0.28, upward, IVORY)

    for reach, z in DOME[1:-1]:
        ring(mesh, reach, z, 0.2, 0.2, VERDIGRIS if z in (22.7, 31.2) else IVORY)

    ring(mesh, 3.15, 35.8, 0.7, 0.5, VERDIGRIS, 16)
    ring(mesh, 3.35, 36.15, 0.8, 0.16, GILT, 16)

    for part in range(8):
        rib(mesh, [on(reach, 45.0 * part, z) for reach, z in LANTERN], 0.2, 0.26, upward, IVORY)

    ring(mesh, 3.05, 40.4, 0.5, 0.36, VERDIGRIS, 16)
    mesh.lathe("ware", (0, 0, 43.5), [(0.5, 0.0), (0.62, 0.2), (0.3, 0.5), (0.16, 1.1), (0.34, 1.35), (0.16, 1.6), (0.1, 2.0)], 12, GILT)
    link = [np.array([0.95 * math.cos(turn), 0.0, 47.0 + 1.45 * math.sin(turn)]) for turn in np.linspace(0.0, math.tau, 25 if mesh.detail else 13)]
    mesh.tube("ware", link, 0.2, GILT, 8 if mesh.detail else 5)  # the sign of the Chain, for all the land to see


def hall_bodies(mesh: Mesh) -> None:
    """What stops a body: the wall panel by panel, the dome as a skin one can stand on."""
    mesh.place(0.0, HALL_Y, TOP)
    slab = lambda first, last, low, high: mesh.solid([on(reach, degrees, z) for reach in (RADIUS - 0.3, RADIUS + 0.35) for degrees in (first, last) for z in (low, high)])  # noqa: E731
    half = math.degrees(0.85 / RADIUS)

    for part in range(PANELS):
        middle = DOOR + STEP * part
        first, last, wing = middle - STEP * 0.5, middle + STEP * 0.5, wing_of(middle)

        if part == 0:
            slab(first, last, 4.3, DRUM)
        elif wing is None:
            slab(first, last, -0.5, DRUM)
        elif wing == 180.0 and abs(apart(middle, wing)) < 1.0:
            slab(first, middle - half, WING_CROWN - 0.4, DRUM)
            slab(middle + half, last, WING_CROWN - 0.4, DRUM)
            slab(first, last, 14.7, DRUM)
        else:
            low = min(vault(RADIUS * math.sin(math.radians(apart(side, wing)))) for side in (first, last))
            slab(first, last, max(low, WING_EAVE) + 0.2, DRUM)

    points = [on(reach + 0.2, 360.0 * side / 16, z) for reach, z in (*DOME[::2], (0.1, 36.2)) for side in range(17)]
    rows = len(points) // 17 - 1
    mesh.ground("Stone", points, [corner for row in range(rows) for side in range(16) for corner in ((row * 17 + side, row * 17 + side + 1, row * 17 + side + 18), (row * 17 + side, row * 17 + side + 18, row * 17 + side + 17))])


# ---------- the wings ----------

def wing(mesh: Mesh, turn: float) -> None:
    """Drawn to the east and turned: a long nave of glass on a stone plinth, a hoop every three metres."""
    mesh.place(0.0, HALL_Y, TOP, turn)
    has_walk, has_door = turn == 180.0, turn != 180.0
    hoops = np.linspace(WING_FROM + 0.4, WING_TO, 7)
    turns = np.linspace(0.0, math.pi, 15 if mesh.detail else 9)
    arc = [np.array([0.0, -WING_HALF * math.cos(angle), WING_EAVE + (WING_CROWN - WING_EAVE) * math.sin(angle)]) for angle in turns]

    for number, x in enumerate(hoops):
        shift = np.array([x, 0.0, 0.0])
        strong = number in (0, len(hoops) - 1)
        rib(mesh, [shift + (0, -WING_HALF, 0.0), *[shift + point for point in arc], shift + (0, WING_HALF, 0.0)], 0.3 if strong else 0.2, 0.42 if strong else 0.3, lambda point: np.array([0.0, point[1], max(point[2] - WING_EAVE, 0.0) * 1.3]), IVORY)

    long, middle = WING_TO - WING_FROM, (WING_TO + WING_FROM) * 0.5

    for number, point in enumerate(arc[1:-1]):
        if number % 2 == 0 and abs(point[1]) > 0.1:
            mesh.block("ware", point + (middle, 0, 0), (long, 0.14, 0.14), IVORY, 0.02)

    for side in (-1.0, 1.0):
        mesh.block("ware", (middle, side * WING_HALF, WING_EAVE), (long, 0.46, 0.34), VERDIGRIS, 0.04)
        mesh.block("ware", (middle, side * (WING_HALF + 0.22), WING_EAVE + 0.24), (long, 0.34, 0.14), IVORY, 0.03)
        mesh.block("ware", (middle, side * WING_HALF, 2.8), (long, 0.14, 0.14), IVORY, 0.02)
        side_wall(mesh, (WING_FROM, side * WING_HALF), (WING_TO, side * WING_HALF), side)
        mesh.solid_box((WING_FROM, side * WING_HALF - 0.32, -0.5), (WING_TO, side * WING_HALF + 0.32, WING_EAVE + 0.2))

    end_wall(mesh, has_door)
    ridge(mesh, has_walk)
    points = [(x, point[1] * 1.01, point[2] + 0.1) for x in (WING_FROM, WING_TO + 0.2) for point in arc[::2]]
    count = len(points) // 2
    mesh.ground("Stone", points, [corner for step in range(count - 1) for corner in ((step, step + 1, count + step + 1), (step, count + step + 1, count + step))])


def side_wall(mesh: Mesh, start: tuple, end: tuple, side: float) -> None:
    """The stone foot of a glass wall, both faces and the coping; side: which way is out along y."""
    long = end[0] - start[0]

    for way in (1.0, -1.0):
        out = side * way
        origin = (start[0] if out < 0 else end[0], start[1] + out * 0.24, 0.0)
        h.Wall(mesh, origin, (1.0 if out < 0 else -1.0, 0, 0), long, PLINTH).stones(STONE, 0.34, (0.5, 1.1), 0.05)

    for part in range(8 if mesh.detail else 1):
        count = 8 if mesh.detail else 1
        mesh.block("stone", (start[0] + long * (part + 0.5) / count, start[1], PLINTH + 0.05), (long / count - 0.02, 0.74, 0.16), mesh.tone(STONE[2], 0.06), 0.05)


def end_wall(mesh: Mesh, has_door: bool) -> None:
    """The glazed gable at the far end, with a double door left open."""
    gap = 1.5 if has_door else 0.0

    for side in (-1.0, 1.0):
        long = WING_HALF - gap
        middle = side * (gap + long * 0.5)
        origin = (WING_TO + 0.24, min(side * gap, side * WING_HALF), 0.0)
        h.Wall(mesh, origin, (0, 1, 0), long, PLINTH).stones(STONE, 0.34, (0.5, 1.1), 0.05)
        h.Wall(mesh, (WING_TO - 0.24, max(side * gap, side * WING_HALF), 0.0), (0, -1, 0), long, PLINTH).stones(STONE, 0.34, (0.5, 1.1), 0.05)
        mesh.block("stone", (WING_TO, middle, PLINTH + 0.05), (0.74, long, 0.16), mesh.tone(STONE[2], 0.06), 0.05)
        mesh.solid_box((WING_TO - 0.3, min(side * gap, side * WING_HALF), -0.5), (WING_TO + 0.3, max(side * gap, side * WING_HALF), 7.0))

        for across in (1.5, 4.0, 6.5):
            mesh.block("ware", (WING_TO, side * across, vault(across) * 0.5), (0.2, 0.18 if across > 2 else 0.28, vault(across)), IVORY, 0.03)

        if has_door and mesh.detail:
            leaf(mesh, side)

    for z in (3.6, 7.2):
        half = WING_HALF if z < WING_EAVE else WING_HALF * math.sqrt(1.0 - ((z - WING_EAVE) / (WING_CROWN - WING_EAVE)) ** 2)
        mesh.block("ware", (WING_TO, 0.0, z), (0.24, half * 2.0, 0.26), VERDIGRIS if z < 5 else IVORY, 0.03)

    mesh.solid_box((WING_TO - 0.3, -WING_HALF, 3.7), (WING_TO + 0.3, WING_HALF, 8.0))


def leaf(mesh: Mesh, side: float) -> None:
    """One half of the double door, standing open outward."""
    hinge = np.array([WING_TO + 0.12, side * 1.5, 0.0])
    way = unit((0.94, side * 0.34, 0.0))
    axes = [way, np.cross(UP, way), UP]

    for reach, z, size in ((0.7, 0.35, (1.36, 0.08, 0.6)), (0.7, 3.4, (1.36, 0.08, 0.16)), (0.7, 1.9, (1.36, 0.06, 0.1)), (0.06, 1.8, (0.12, 0.1, 3.4)), (1.34, 1.8, (0.12, 0.1, 3.4))):
        mesh.block("ware", hinge + way * reach + UP * z, size, VERDIGRIS, 0.02, axes)

    mesh.lathe("ware", hinge + way * 1.22 + UP * 1.35, [(0.0, -0.07), (0.07, 0.0), (0.0, 0.07)], 6, GILT)


def ridge(mesh: Mesh, has_walk: bool) -> None:
    """The top of a wing: a crest of gilt leaves, or, to the west, the plank walk to the clock tower."""
    if not has_walk:
        mesh.block("ware", ((WING_FROM + WING_TO) * 0.5 + 1.0, 0, WING_CROWN + 0.12), (WING_TO - WING_FROM - 2.0, 0.36, 0.24), VERDIGRIS, 0.04)

        for x in np.arange(RADIUS + 0.6, WING_TO + 0.1, 1.1 if mesh.detail else 3.3):
            mesh.lathe("ware", (x, 0, WING_CROWN + 0.22), [(0.07, 0.0), (0.16, 0.18), (0.13, 0.36), (0.0, 0.72)], 6, GILT, squash=0.4)

        return

    start, end = RADIUS - 0.4, WING_TO + 0.6

    for x in np.arange(start, end, 0.34 if mesh.detail else 4.0):
        mesh.block("wood", (x + 0.17, 0, WALK - 0.06), (0.31 if mesh.detail else 4.0, 1.7, 0.09), mesh.tone(h.PALE_TIMBER, 0.12), 0.015)

    mesh.ground("WoodFloor", [(start - 0.4, -0.85, WALK), (end, -0.85, WALK), (end, 0.85, WALK), (start - 0.4, 0.85, WALK)], [(0, 1, 2), (0, 2, 3)])

    for side in (-0.92, 0.92):
        for x in np.arange(RADIUS + 0.4, end, 1.5):
            mesh.beam((x, side, WALK - 0.5), (x, side, WALK + 1.05), 0.07, 0.07, IVORY, (1, 0, 0), "ware", 0.015)

        for z in (0.55, 1.05):
            mesh.beam((RADIUS + 0.2, side, WALK + z), (end, side, WALK + z), 0.05, 0.05, VERDIGRIS, UP, "ware", 0.012)

        mesh.solid_box((RADIUS + 0.2, side - 0.08, WALK - 0.4), (end, side + 0.08, WALK + 1.2))


# ---------- the gallery and its stair ----------

def gallery(mesh: Mesh) -> None:
    mesh.place(0.0, HALL_Y, TOP)
    parts = PANELS * 2
    way_up = STAIR_AT[1]

    for part in range(parts):
        first, last = DOOR + 360.0 * part / parts, DOOR + 360.0 * (part + 1) / parts
        middle = (first + last) * 0.5
        size = (WALK_OUT - WALK_IN, math.radians(last - first) * WALK_OUT, 0.16)

        for plank in range(5 if mesh.detail else 1):  # laid from the wall to the rail
            count = 5 if mesh.detail else 1
            turn = first + (last - first) * (plank + 0.5) / count
            mesh.block("wood", on((WALK_IN + WALK_OUT) * 0.5, turn, WALK - 0.09 - 0.004 * (plank % 2)), (size[0], size[1] / count, size[2]), mesh.tone(h.PALE_TIMBER, 0.1), 0.015, frame(turn))

        mesh.ground("WoodFloor", [on(reach, degrees, WALK) for reach, degrees in ((WALK_IN, first), (WALK_OUT, first), (WALK_OUT, last), (WALK_IN, last))], [(0, 1, 2), (0, 2, 3)])

        if abs(apart(middle, way_up)) > 5.4:
            rail(mesh, on(WALK_IN + 0.08, first, WALK), on(WALK_IN + 0.08, last, WALK), part)

    ring(mesh, WALK_IN + 0.06, WALK - 0.3, 0.2, 0.34, VERDIGRIS, parts)

    for part in range(PANELS):  # brackets under the walk, bowed like the arms of a fern
        corner = DOOR + STEP * (part + 0.5)

        if mesh.detail:
            curl = [on(RADIUS - 0.2 - 3.1 * share, corner, WALK - 0.3 - 2.3 * (1.0 - share) ** 2) for share in np.linspace(0.0, 1.0, 6)]
            rib(mesh, curl, 0.1, 0.16, lambda _point: UP, VERDIGRIS)


def rail(mesh: Mesh, start, end, number: int) -> None:
    along = unit(end - start)

    for z in (0.12, 1.02):
        mesh.beam(start + UP * z, end + UP * z, 0.06, 0.06, VERDIGRIS if z < 1 else GILT, UP, "ware", 0.014)

    if mesh.detail:
        for step in range(5):
            spot = start + (end - start) * (step + 0.5) / 5
            mesh.beam(spot, spot + UP * 1.0, 0.035, 0.035, IVORY, along, "ware", 0.008)

        if number % 2 == 0:
            mesh.beam(start, start + UP * 1.2, 0.09, 0.09, IVORY, along, "ware", 0.02)
            mesh.lathe("ware", start + UP * 1.2, [(0.05, 0.0), (0.09, 0.07), (0.0, 0.17)], 6, GILT)

    out = np.cross(along, UP) * 0.07
    mesh.solid([spot + way + lift for spot in (start, end) for way in (out, -out) for lift in (UP * -0.2, UP * 1.15)])


def stair(mesh: Mesh) -> None:
    """Three turns of iron steps round a post, from the garden to the gallery."""
    spot = on(*STAIR_AT, 0.0)
    mesh.place(spot[0], HALL_Y + spot[1], TOP)
    steps, start = 66, STAIR_END - 360.0 * STAIR_TURNS
    at = lambda share: (start + 360.0 * STAIR_TURNS * share, WALK * share)  # noqa: E731
    mesh.lathe("ware", (0, 0, 0), [(0.34, 0.0), (0.34, 0.25), (0.2, 0.4), (0.2, WALK + 1.2), (0.3, WALK + 1.3), (0.0, WALK + 1.75)], 12, IVORY)
    mesh.solid([on(0.24, 60.0 * side, z) for side in range(6) for z in (-0.2, WALK + 1.5)])
    count = steps if mesh.detail else steps // 3

    for step in range(count):
        (first, _low), (last, high) = at(step / count), at((step + 1) / count)
        tread = [on(0.2, first, high), on(STAIR_WIDE, first, high), on(STAIR_WIDE, last + 2.0, high), on(0.2, last + 2.0, high)]
        mesh.polygon("wood", tread, mesh.tone(h.PALE_TIMBER, 0.1), [(0, 0.75), (1.5, 0.75), (1.5, 0.95), (0, 0.95)])
        mesh.polygon("wood", [point - UP * 0.05 for point in tread][::-1], h.TIMBER, [(0, 0.75), (1.5, 0.75), (1.5, 0.95), (0, 0.95)])
        rib(mesh, [on(STAIR_WIDE, first, high - 0.12), on(STAIR_WIDE, last, high - 0.02)], 0.07, 0.3, lambda _point: UP, VERDIGRIS)

        if mesh.detail:
            mesh.beam(on(STAIR_WIDE - 0.04, last, high), on(STAIR_WIDE - 0.04, last, high + 1.0), 0.03, 0.03, IVORY, (1, 0, 0), "ware", 0.007)
            mesh.beam(on(0.2, last, high - 0.09), on(STAIR_WIDE, last, high - 0.09), 0.05, 0.07, IVORY, UP, "ware", 0.01)

    turns = np.linspace(0.0, 1.0, 70)
    mesh.tube("ware", [on(STAIR_WIDE - 0.04, at(share)[0], at(share)[1] + 1.04) for share in turns], 0.045, GILT, 6)
    parts = 54

    for near, far in ((0.2, 0.8), (0.8, STAIR_WIDE)):  # in two, or the fold by the post is too steep for a foot
        strip = [on(reach, at(part / parts)[0], at(part / parts)[1]) for part in range(parts + 1) for reach in (near, far)]
        mesh.ground("WoodFloor", strip, [corner for part in range(parts) for corner in ((part * 2, part * 2 + 1, part * 2 + 3), (part * 2, part * 2 + 3, part * 2 + 2))])

    for part in range(1, parts):
        (first, low), (last, high) = at(part / parts), at((part + 1) / parts)
        mesh.solid([on(reach, degrees, height + lift) for reach in (STAIR_WIDE - 0.06, STAIR_WIDE + 0.08) for degrees, height in ((first, low), (last, high)) for lift in (-0.1, 1.15)])

    landing(mesh)


def landing(mesh: Mesh) -> None:
    """The last steps open on a plate that reaches the gallery, which lies straight out from the hall's middle."""
    out = on(1.0, STAIR_AT[1], 0.0)
    ends = np.linspace(STAIR_END, STAIR_END + LANDING, 7)
    rim = [on(STAIR_WIDE, degrees, WALK) for degrees in ends]
    plate = [np.array([0.0, 0.0, WALK]), *rim]
    mesh.polygon("wood", plate, h.PALE_TIMBER, [(point[0] * 0.6, 0.85 + point[1] * 0.03) for point in plate])
    mesh.polygon("wood", [point - UP * 0.1 for point in plate][::-1], h.TIMBER, [(point[0] * 0.6, 0.85 + point[1] * 0.03) for point in plate][::-1])
    reach = WALK_IN + 0.3 - STAIR_AT[0]
    side = np.cross(UP, out)
    bridge = [out * low + side * way + UP * WALK for low, way in ((1.6, -1.45), (reach, -1.45), (reach, 1.45), (1.6, 1.45))]
    mesh.polygon("wood", [point + UP * 0.004 for point in bridge], h.PALE_TIMBER, [(0, 0.75), (1.0, 0.75), (1.0, 0.95), (0, 0.95)])
    mesh.ground("WoodFloor", plate, [(0, part, part + 1) for part in range(1, len(plate) - 1)])
    mesh.ground("WoodFloor", bridge, [(0, 1, 2), (0, 2, 3)])
    rail(mesh, on(0.3, STAIR_END + LANDING, WALK), on(STAIR_WIDE, STAIR_END + LANDING, WALK), 1)


def iron(mesh: Mesh) -> dict:
    drum(mesh)
    dome(mesh)
    hall_bodies(mesh)

    for turn in WINGS:
        wing(mesh, turn)

    gallery(mesh)
    stair(mesh)
    porch(mesh)

    return {}


def porch(mesh: Mesh) -> None:
    """The way in: a gilt arch before the panel left open over the grand stair."""
    mesh.place(0.0, HALL_Y - RADIUS, TOP)
    arc = [np.array([-2.0 * math.cos(turn), 0.0, 3.2 + 1.9 * math.sin(turn)]) for turn in np.linspace(0.0, math.pi, 13)]

    for y, wide in ((-0.1, 0.34), (-2.4, 0.3)):
        shift = np.array([0.0, y, 0.0])
        rib(mesh, [shift + (-2.0, 0, 0), *[shift + point for point in arc], shift + (2.0, 0, 0)], wide, 0.34, lambda point: np.array([point[0], 0.0, max(point[2] - 3.2, 0.0)]), IVORY if y > -1 else GILT)

    for step, point in enumerate(arc):
        if step % 3 == 0:
            mesh.beam(point, point + (0, -2.4, 0), 0.14, 0.14, VERDIGRIS, UP, "ware", 0.02)

    mesh.block("ware", (0, 0.1, 4.95 + 0.5), (4.0, 0.3, 0.24), VERDIGRIS, 0.03)
    link = [np.array([0.42 * math.cos(turn), -2.5, 5.75 + 0.62 * math.sin(turn)]) for turn in np.linspace(0.0, math.tau, 17)]
    mesh.tube("ware", link, 0.09, GILT, 6)


# ---------- the panes ----------

def pane(mesh: Mesh, corners: list, tint=(0.80, 0.93, 0.90)) -> None:
    """One sheet of glass, corners against the clock from outside; uv in metres, for the thin bars the shader draws."""
    corners = np.array(corners, dtype=float)
    across = unit(corners[1] - corners[0])
    normal = unit(np.cross(corners[1] - corners[0], corners[-1] - corners[0]))
    up = np.cross(normal, across)
    middle = (corners[0] + corners[1]) * 0.5
    mesh.polygon("pane", corners, tint, [((corner - middle) @ across, (corner - corners[0]) @ up) for corner in corners])


def hall_panes(mesh: Mesh) -> None:
    mesh.place(0.0, HALL_Y, TOP)
    glass = np.array([0.80, 0.93, 0.90])

    for part in range(PANELS):
        middle = DOOR + STEP * part
        first, last, wing_at = middle - STEP * 0.5, middle + STEP * 0.5, wing_of(middle)

        if part == 0:
            pane(mesh, [on(RADIUS, first, 5.5), on(RADIUS, last, 5.5), on(RADIUS, last, DRUM), on(RADIUS, first, DRUM)])
        elif wing_at is None:
            pane(mesh, [on(RADIUS, first, PLINTH), on(RADIUS, last, PLINTH), on(RADIUS, last, DRUM), on(RADIUS, first, DRUM)])
        else:
            foot = lambda degrees: max(vault(RADIUS * math.sin(math.radians(apart(degrees, wing_at)))), WING_EAVE)  # noqa: B023, E731
            is_way = wing_at == 180.0 and abs(apart(middle, wing_at)) < 1.0

            for share in range(3):
                one, two = first + (last - first) * share / 3, first + (last - first) * (share + 1) / 3
                low = 14.7 if is_way and share == 1 else None
                pane(mesh, [on(RADIUS, one, low or foot(one)), on(RADIUS, two, low or foot(two)), on(RADIUS, two, DRUM), on(RADIUS, one, DRUM)])

        for row, ((wide, low), (narrow, high)) in enumerate(zip(DOME, DOME[1:])):
            tint = h.srgb(PATCH[(part * 2 + row) % len(PATCH)]) if row in (0, 3) and part % 2 == row % 2 else glass
            pane(mesh, [on(wide, first, low), on(wide, last, low), on(narrow, last, high), on(narrow, first, high)], tint)

    for side in range(8):
        for (wide, low), (narrow, high) in zip(LANTERN, LANTERN[1:]):
            pane(mesh, [on(wide, 45.0 * side, low), on(wide, 45.0 * (side + 1), low), on(narrow, 45.0 * (side + 1), high), on(narrow, 45.0 * side, high)], h.srgb("F2CE84"))


def wing_panes(mesh: Mesh, turn: float) -> None:
    mesh.place(0.0, HALL_Y, TOP, turn)
    bays = np.linspace(WING_FROM + 0.4, WING_TO, 7)
    turns = np.linspace(0.0, math.pi, 11)
    arc = [(-WING_HALF * math.cos(angle), WING_EAVE + (WING_CROWN - WING_EAVE) * math.sin(angle)) for angle in turns]

    for near, far in zip(bays, bays[1:]):
        pane(mesh, [(near, -WING_HALF, PLINTH), (far, -WING_HALF, PLINTH), (far, -WING_HALF, WING_EAVE), (near, -WING_HALF, WING_EAVE)])
        pane(mesh, [(far, WING_HALF, PLINTH), (near, WING_HALF, PLINTH), (near, WING_HALF, WING_EAVE), (far, WING_HALF, WING_EAVE)])

        for (y, z), (after, high) in zip(arc, arc[1:]):
            pane(mesh, [(near, y, z), (far, y, z), (far, after, high), (near, after, high)])

    cuts = [-WING_HALF, -7.7, -6.5, -4.0, -1.5, 1.5, 4.0, 6.5, 7.7, WING_HALF]

    for left, right in zip(cuts, cuts[1:]):
        foot = 3.6 if turn != 180.0 and left == -1.5 else PLINTH
        pane(mesh, [(WING_TO, left, foot), (WING_TO, right, foot), (WING_TO, right, vault(right)), (WING_TO, left, vault(left))])


def panes(mesh: Mesh) -> dict:
    hall_panes(mesh)

    for turn in WINGS:
        wing_panes(mesh, turn)

    return {}


PIECES = {"glasshouse": iron, "glasshouse_panes": panes}
