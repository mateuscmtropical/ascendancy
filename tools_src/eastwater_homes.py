"""The houses of Eastwater, the village that lives on the rain it keeps: whitewashed rooms under cones of grey stone laid
dry, course on course, as the shepherds of a dry coast in the south of Europe have built them for centuries. Every house
sends its rain down a gutter to a jar by the door. No other place on the floor has these roofs.

Local axes: the front along x at y = 0, looking to -y; the lot of each is its "size" in world/wilds_water_parts.gd.
Numbers are Claude's, the owner chose none."""

import math

import numpy as np

import haven_house as h
from haven_house import FLOWERS, GREENS, IRON, PALE_TIMBER, SHUTTER, TIMBER, UP, srgb
from haven_mesh import Mesh, unit

LIME = srgb("F6F1E4")
CREAM = srgb("F0E4CB")
GREY = [srgb(tone) for tone in ("A8A49A", "98958C", "B7B2A6", "8B8880", "A39C8C")]
ROCK = [srgb(tone) for tone in ("D8CDB4", "C9BC9F", "E2D8C2", "BDAF92")]
CHALK = srgb("FBF8EE")
CLAY = [srgb(tone) for tone in ("C4693F", "B45A36", "D07C4E")]
SEA, LEAF, SUN = SHUTTER["blue"], srgb("4F9A86"), SHUTTER["ochre"]
WALL = 0.55


def way(turn: float) -> np.ndarray:
    return np.array([math.cos(turn), math.sin(turn), 0.0])


# ---------- what is painted in chalk on the cones: (across, up), both 0 to 1 over the mark ----------

def drop(across: float, up: float) -> bool:
    return math.hypot(across, up - 0.32) < 0.32 or (0.32 <= up < 1.0 and abs(across) < 0.32 * (1.0 - up) / 0.68)


def sun(across: float, up: float) -> bool:
    away, turn = math.hypot(across, up - 0.5), math.atan2(up - 0.5, across)

    return away < 0.22 or (0.3 < away < 0.5 and math.cos(turn * 8.0) > 0.1)


def link(across: float, up: float) -> bool:
    away = math.hypot(across * 1.5, up - 0.5)

    return 0.27 < away < 0.5


def tree(across: float, up: float) -> bool:
    return abs(across) < 0.07 or any(abs(up - level - abs(across) * 0.9) < 0.08 and abs(across) < 0.42 for level in (0.1, 0.36, 0.62))


def cap(mesh: Mesh, x: float, y: float, z: float, radius: float, tall: float, mark=None, facing: float = -math.pi / 2) -> None:
    """A cone of stones laid dry, white at the tip, with a ball on it. mark: what is drawn on the side `facing`."""
    middle = np.array([x, y, 0.0])
    profile = lambda share: radius * (1.0 - share) ** 0.86 * (1.0 + 0.1 * math.sin(math.pi * share)) + 0.1  # noqa: E731

    if not mesh.detail:
        shares = [0.0, 0.14, 0.2, 0.28, 0.36, 0.44, 0.52, 0.6, 0.68, 0.86]
        parts = 20

        for ring, (share, after) in enumerate(zip(shares, shares[1:])):
            for part in range(parts):  # painted as a mosaic, for the mark to be seen from the street
                first, second = (facing + math.tau * (part + side) / parts for side in (0.0, 1.0))
                turn = math.tau * (part + 0.5) / parts
                away = (turn + math.pi) % math.tau - math.pi
                has_mark = mark is not None and 0.2 <= share < 0.68 and abs(away) < 1.2 and mark(away * profile(share) / (tall * 0.5), ((share + after) * 0.5 - 0.2) / 0.52)
                corners = [middle + way(first) * profile(share) + UP * (z + tall * share), middle + way(second) * profile(share) + UP * (z + tall * share), middle + way(second) * profile(after) + UP * (z + tall * after), middle + way(first) * profile(after) + UP * (z + tall * after)]
                mesh.polygon("stone", corners, CHALK if has_mark else GREY[(part * 2 + ring) % 5] * 0.95)

        mesh.lathe("plaster", middle, [(profile(0.84) + 0.03, z + tall * 0.84), (0.16, z + tall * 1.02), (0.3, z + tall * 1.02 + 0.3), (0.0, z + tall * 1.02 + 0.62)], 8, CHALK)

        return

    mesh.lathe("stone", middle, [(profile(share) - 0.05, z + tall * share) for share in np.linspace(0.0, 0.97, 12)], 24, GREY[3] * 0.55)
    courses = max(8, round(tall / 0.23))

    for course in range(courses):
        share, after = course / courses, (course + 1) / courses
        low, high = profile(share), profile(after)
        count = max(8, round(math.tau * low / 0.46))
        is_white = share > 0.84

        for part in range(count):
            first, second = (math.tau * (part + side + 0.5 * (course % 2)) / count for side in (0.02, 0.98))
            turn = (first + second) * 0.5
            lift = mesh.random.uniform(-0.015, 0.03)
            corners = [middle + way(first) * (low + lift) + UP * (z + tall * share + 0.008), middle + way(second) * (low + lift) + UP * (z + tall * share + 0.008), middle + way(second) * high + UP * (z + tall * after), middle + way(first) * high + UP * (z + tall * after)]
            color = mesh.tone(mesh.random.choice(GREY), 0.13)

            if mark is not None and 0.2 < share < 0.72:
                away = (turn - facing + math.pi) % math.tau - math.pi
                across = away * low / (tall * 0.5)

                if abs(away) < 1.2 and mark(across, (share - 0.2) / 0.52):
                    color = CHALK * mesh.random.uniform(0.92, 1.0)

            mesh.stud("stone", corners, unit(way(turn) + UP * 0.62), 0.05, 0.02, CHALK * mesh.random.uniform(0.94, 1.0) if is_white else color)

    top = z + tall
    mesh.lathe("plaster", middle, [(0.24, top - 0.12), (0.17, top + 0.02), (0.12, top + 0.16), (0.34, top + 0.22), (0.34, top + 0.28), (0.1, top + 0.33), (0.2, top + 0.44), (0.25, top + 0.58), (0.18, top + 0.74), (0.0, top + 0.82)], 10, CHALK)


def room(mesh: Mesh, low: tuple, high: tuple, top: float, holes=((), (), (), ()), color=LIME, door=SEA) -> list:
    """Four whitewashed walls with a foot of bare stone and a coping. holes: front, right, back, left."""
    wide, deep = high[0] - low[0], high[1] - low[1]
    spots = [((low[0], low[1], 0), (1, 0, 0), wide), ((high[0], low[1], 0), (0, 1, 0), deep), ((high[0], high[1], 0), (-1, 0, 0), wide), ((low[0], high[1], 0), (0, -1, 0), deep)]
    faces = []

    for (origin, along, length), found in zip(spots, holes):
        face = h.Wall(mesh, origin, along, length, top, found, -0.6)
        face.plane("plaster", color, 0.0, 1.1)
        faces.append(face)

        for hole in face.openings:
            face.reveal(hole, 0.26, "plaster", color * 0.94, 0.0)

            if hole.get("kind") == "door":
                face.door(hole, door, 0.22)
                frame(face, hole)
            elif hole.get("kind") != "open":
                face.window(hole, 0.18, frame=door, panes=(2, 2))
                face.sill(hole, "stone", ROCK[2])

                if hole["w"] > 0.7 and mesh.detail:
                    face.shutters(hole, door)

        if mesh.detail:
            u = 0.0

            while u < length - 0.05:  # the foot of the wall
                size = min(mesh.random.uniform(0.5, 0.95), length - u)

                if not any(hole["z"] < 0.4 and abs(u + size * 0.5 - hole["at"]) < hole["w"] * 0.5 + size * 0.5 for hole in face.openings):
                    mesh.stud("stone", [face.at(u + 0.01, -0.6), face.at(u + size - 0.01, -0.6), face.at(u + size - 0.01, 0.42 + mesh.random.uniform(-0.06, 0.08)), face.at(u + 0.01, 0.42 + mesh.random.uniform(-0.06, 0.08))], face.out, 0.07, 0.03, mesh.tone(mesh.random.choice(ROCK), 0.1))

                u += size

            mesh.block("stone", face.at(length * 0.5, top + 0.02, -0.08), (length + 0.2, 0.42, 0.13), mesh.tone(GREY[2], 0.05), 0.04, [face.along, -face.out, UP])

    mesh.polygon("stone", [(low[0], low[1], top), (high[0], low[1], top), (high[0], high[1], top), (low[0], high[1], top)], GREY[0])

    return faces


def inside(mesh: Mesh, top: float, faces: list, thick: float) -> None:
    """The other side of the walls of an open room, with the same holes."""
    for face in faces:
        length = float(face.length)
        holes = [{**hole, "at": length - hole["at"]} for hole in face.openings]
        start = face.at(length, 0.0, -thick)

        if holes:
            h.Wall(mesh, start, -np.asarray(face.along), length, top, holes, -0.1).plane("plaster", LIME * 0.95, 0.0, 1.2)


def frame(face: h.Wall, hole: dict) -> None:
    """Dressed stones round a door, set flush in the lime."""
    face.surround(hole, ROCK, 0.24, 0.06)

    if face.mesh.detail:
        face.mesh.block("stone", face.at(hole["at"], 0.0, 0.22), (hole["w"] + 0.6, 0.6, 0.26), face.mesh.tone(ROCK[2], 0.05), 0.04, [face.along, -face.out, UP])


def jar(mesh: Mesh, x: float, y: float, size: float = 1.0, tone: int = 0) -> None:
    """A big clay jar for the rain."""
    mesh.lathe("tile", (x, y, 0), [(radius * size, z * size) for radius, z in ((0.2, 0.0), (0.38, 0.28), (0.44, 0.6), (0.34, 0.92), (0.22, 1.02), (0.28, 1.12), (0.22, 1.12), (0.18, 1.0))], 12 if mesh.detail else 6, CLAY[tone % 3])

    if mesh.detail:
        mesh.lathe("tile", (x, y, 0), [(0.445 * size, 0.56 * size), (0.47 * size, 0.62 * size), (0.445 * size, 0.68 * size)], 12, CLAY[tone % 3] * 1.15)


def gutter(mesh: Mesh, start, end, spot) -> None:
    """Half pipes of clay along a wall and down to the jar at `spot`."""
    if not mesh.detail:
        return

    start, end = np.asarray(start, dtype=float), np.asarray(end, dtype=float)
    count = max(2, round(np.linalg.norm(end - start) / 0.45))

    for step in range(count):
        first, second = start + (end - start) * step / count, start + (end - start) * (step + 1.06) / count
        mesh.tube("tile", [first, second], 0.075, mesh.tone(CLAY[step % 3], 0.08), 7)

    mesh.tube("tile", [end, end - UP * 0.25, np.array([spot[0], spot[1], 1.5]), np.array([spot[0], spot[1], 1.16])], 0.065, CLAY[1], 7)


def bench(mesh: Mesh, face: h.Wall, u: float, wide: float) -> None:
    if mesh.detail:
        mesh.block("plaster", face.at(u, 0.2, 0.24), (wide, 0.46, 0.5), LIME * 0.97, 0.06, [face.along, -face.out, UP])
        mesh.block("stone", face.at(u, 0.47, 0.26), (wide + 0.1, 0.54, 0.08), mesh.tone(ROCK[2], 0.05), 0.03, [face.along, -face.out, UP])


def pots(mesh: Mesh, spots: list) -> None:
    for number, (x, y, z) in enumerate(spots if mesh.detail else []):
        mesh.lathe("tile", (x, y, z), [(0.13, 0.0), (0.19, 0.26), (0.21, 0.3), (0.16, 0.3), (0.0, 0.26)], 9, mesh.tone(CLAY[number % 3], 0.08))
        mesh.leaves((x, y, z + 0.42), (0.22, 0.22, 0.2), 40, GREENS, 0.12)
        mesh.leaves((x, y, z + 0.52), (0.2, 0.2, 0.15), 18, [FLOWERS[number % len(FLOWERS)]], 0.09)


def small_gable(mesh: Mesh, face: h.Wall, middle: float, top: float, wide: float, tall: float, mark=None) -> None:
    """The white brow over the door that these houses turn to the street."""
    gable = [(middle - wide * 0.5, top), (middle, top + tall), (middle + wide * 0.5, top)]
    ring = [face.at(u, z, 0.03) for u, z in gable]
    back = [face.at(u, z, -0.45) for u, z in gable]
    mesh.polygon("plaster", [ring[0], ring[2], ring[1]], LIME)
    mesh.polygon("plaster", [back[0], back[1], back[2]], LIME * 0.95)

    for first, second in ((0, 1), (1, 2)):
        middle_of = (ring[first] + ring[second] + back[first] + back[second]) * 0.25 + UP * 0.05
        along = unit(ring[second] - ring[first])
        mesh.block("stone", middle_of, (float(np.linalg.norm(ring[second] - ring[first])) + 0.12, 0.62, 0.12), GREY[2], 0.03, [along, -face.out, np.cross(along, -face.out)])

    if mark is not None and mesh.detail:
        for step in range(12):
            turn = math.tau * step / 12
            mesh.block("ware", face.at(middle + 0.27 * math.cos(turn), top + tall * 0.36 + 0.27 * math.sin(turn), 0.05), (0.13, 0.05, 0.07), mark, 0.01, [face.along * math.cos(turn) + UP * math.sin(turn), -face.out, np.cross(face.along * math.cos(turn) + UP * math.sin(turn), -face.out)])


def arched(at: float, kind: str, wide: float = 1.15, tall: float = 1.75, z: float = 0.1) -> dict:
    return {"at": at, "z": z, "w": wide, "h": tall, "arch": wide * 0.5, "kind": kind, "steps": 8}


def pane(at: float, z: float = 1.25, wide: float = 0.75, tall: float = 0.85) -> dict:
    return {"at": at, "z": z, "w": wide, "h": tall}


# ---------- the houses ----------

def trullo_pair(mesh: Mesh) -> dict:
    """A large cone and a small one set back beside it, a jar where the two roofs send their rain. 9 x 8.4."""
    main = room(mesh, (-4.3, 0.0), (1.5, 6.4), 2.9, ([arched(3.6, "door"), pane(1.3)], [pane(5.2)], [pane(1.6), pane(4.2)], [pane(2.0), pane(4.4)]), LIME, SEA)
    side = room(mesh, (1.5, 1.6), (4.3, 5.6), 2.5, ([pane(1.4, 1.15, 0.8, 0.9)], [pane(2.0)], [pane(1.4)], []), CREAM, SEA)
    small_gable(mesh, main[0], 3.6, 2.96, 2.4, 1.25, SEA)
    cap(mesh, -1.4, 3.3, 2.95, 2.85, 4.4, drop)
    cap(mesh, 2.95, 3.6, 2.55, 1.6, 2.9)
    bench(mesh, main[0], 1.35, 1.7)
    gutter(mesh, (4.4, 5.4, 2.42), (4.4, 1.5, 2.3), (3.9, 1.05))
    jar(mesh, 3.9, 1.05)
    jar(mesh, 2.2, 1.15, 0.7, 1)
    pots(mesh, [(0.35, -0.25, 0.0), (-4.1, -0.3, 0.0), (2.9, 1.35, 0.0)])

    if mesh.detail:
        h.vine(mesh, main[0], 5.0, 0.2, 2.9, 0.7, 300, [srgb("D6447E"), srgb("E8609A")])

    return {}


def trullo_three(mesh: Mesh) -> dict:
    """A family's house: a gabled front between two cones, a third behind. 11 x 9."""
    left = room(mesh, (-5.3, 0.7), (-1.6, 5.2), 2.6, ([pane(1.8)], [], [pane(1.8)], [pane(2.2)]), LIME, LEAF)
    right = room(mesh, (1.6, 0.7), (5.3, 5.2), 2.6, ([pane(1.9)], [pane(2.2)], [pane(1.8)], []), LIME, LEAF)
    heart = room(mesh, (-1.6, 0.0), (1.6, 8.4), 3.0, ([arched(1.6, "door", 1.3, 1.85)], [pane(6.6)], [pane(1.6)], [pane(1.8)]), CREAM, LEAF)
    small_gable(mesh, heart[0], 1.6, 3.06, 3.2, 1.75, SUN)
    cap(mesh, -3.45, 2.95, 2.65, 1.95, 3.5, sun)
    cap(mesh, 3.45, 2.95, 2.65, 1.95, 3.5, link)
    cap(mesh, 0.0, 5.8, 3.05, 2.2, 4.3, None)
    bench(mesh, left[0], 1.8, 2.2)
    gutter(mesh, (1.75, 0.55, 2.55), (5.2, 0.55, 2.4), (5.0, 0.15))
    jar(mesh, 5.0, 0.15, 1.05, 1)
    pots(mesh, [(-1.25, -0.35, 0.0), (1.25, -0.35, 0.0), (2.3, 0.35, 0.0)])

    if mesh.detail:
        h.vine(mesh, right[0], 0.4, 0.2, 2.6, 0.6, 220, [srgb("F2C24B"), srgb("F5DE8A")])

    return {}


def trullo_porch(mesh: Mesh) -> dict:
    """One great cone behind a porch of two arches with a flat roof to dry figs on. 7.6 x 8.4."""
    room(mesh, (-3.4, 2.3), (3.4, 8.2), 2.8, ([arched(4.9, "door"), pane(1.6)], [pane(2.0), pane(4.4)], [pane(2.0), pane(4.8)], [pane(1.6), pane(4.0)]), CREAM, SUN)
    front = room(mesh, (-3.5, 0.0), (3.5, 2.3), 2.7, ([arched(1.85, "open", 2.3, 1.15, 0.0), arched(5.15, "open", 2.3, 1.15, 0.0)], [arched(1.15, "open", 1.3, 1.5, 0.0)], [], [arched(1.15, "open", 1.3, 1.5, 0.0)]), LIME, SUN)
    cap(mesh, 0.0, 5.2, 2.85, 3.1, 4.9, tree)

    inside(mesh, 2.62, front, 0.26)

    if mesh.detail:
        mesh.polygon("stone", [(-3.3, 0.2, 0.06), (3.3, 0.2, 0.06), (3.3, 2.3, 0.06), (-3.3, 2.3, 0.06)], ROCK[1])
        mesh.polygon("plaster", [(-3.4, 0.0, 2.62), (-3.4, 2.3, 2.62), (3.4, 2.3, 2.62), (3.4, 0.0, 2.62)], LIME * 0.8)

        for hole in front[0].openings:
            front[0].head(hole, ROCK, 0.24, 0.06)

        for x in (-2.4, -0.8, 0.9):  # trays of figs
            mesh.block("wood", (x, 1.2, 2.86), (1.3, 1.5, 0.07), mesh.tone(PALE_TIMBER), 0.02)
            mesh.leaves((x, 1.2, 2.93), (0.5, 0.6, 0.05), 46, [srgb("6B3E5A"), srgb("8A5470"), srgb("C98A3E")], 0.13, 0.0, "fabric")

    jar(mesh, 3.05, -0.35, 1.0, 2)
    gutter(mesh, (3.62, 2.2, 2.6), (3.62, 0.0, 2.45), (3.05, -0.35))
    pots(mesh, [(0.0, -0.25, 0.0), (-3.3, -0.3, 0.0)])

    return {}


def trullo_long(mesh: Mesh) -> dict:
    """A long house with a roof one walks on, a stair up its side, and one cone at the end. 11 x 7.9."""
    house = room(mesh, (-5.3, 0.0), (2.0, 5.8), 3.1, ([arched(2.1, "door"), pane(4.2), pane(6.1)], [], [pane(1.6), pane(5.2)], [pane(2.6)]), LIME, SEA)
    room(mesh, (2.0, 0.5), (5.3, 5.0), 2.6, ([arched(1.65, "door", 1.05, 1.6)], [pane(2.2)], [pane(1.6)], []), CREAM, SEA)
    cap(mesh, 3.65, 2.75, 2.65, 1.95, 3.8, drop)

    for (start, end) in (((-5.3, 0.0), (2.0, 0.0)), ((2.0, 5.8), (-5.3, 5.8)), ((-5.3, 4.6), (-5.3, 0.0)), ((2.0, 0.0), (2.0, 5.8))):  # the parapet
        start, end = np.array([*start, 3.38]), np.array([*end, 3.38])
        along = unit(end - start)
        mesh.block("plaster", (start + end) * 0.5 + np.cross(along, UP) * -0.12, (float(np.linalg.norm(end - start)), 0.24, 0.6), LIME, 0.05, [along, np.cross(UP, along), UP])

    if mesh.detail:
        for step in range(11):  # the stair, against the back
            mesh.block("stone", (-4.9 + step * 0.42, 6.35, 0.28 * (step + 1) * 0.5 - 0.1), (0.44, 1.0, 0.28 * (step + 1) + 0.2), mesh.tone(ROCK[step % 4], 0.05), 0.03)

        for x, tone in ((-4.4, SEA), (-3.3, CHALK), (-2.2, srgb("E8B04A")), (-1.1, CHALK), (0.0, srgb("C4574A"))):  # washing
            mesh.sheet("fabric", np.array([[(x + u * 0.85, 2.6 + 0.12 * math.sin(u * 5 + v * 2), 5.05 - v * 1.05) for u in np.linspace(0, 1, 5)] for v in np.linspace(0, 1, 5)]), tone, both=True)

        for x in (-4.9, 1.5):
            mesh.beam((x, 2.6, 3.1), (x, 2.6, 5.2), 0.09, 0.09, mesh.tone(TIMBER))

        mesh.tube("straw", [(-4.9, 2.6, 5.12), (-1.7, 2.6, 5.02), (1.5, 2.6, 5.12)], 0.014, srgb("B79A66"), 4)
        h.vine(mesh, house[0], 3.2, 0.2, 3.3, 0.55, 260, [srgb("D6447E"), srgb("F0A0C0")])

    bench(mesh, house[0], 5.15, 2.4)
    jar(mesh, 1.55, -0.45, 1.05)
    gutter(mesh, (-5.0, -0.12, 3.0), (1.5, -0.12, 2.85), (1.55, -0.45))
    pots(mesh, [(-4.3, -0.3, 0.0), (-5.0, -0.3, 0.0), (4.7, 0.2, 0.0)])

    return {}


def trullo_tall(mesh: Mesh) -> dict:
    """Two floors, a balcony on the street and the highest cone of the village. 8.4 x 9."""
    house = room(mesh, (-3.7, 0.0), (3.0, 6.8), 5.5, ([arched(4.7, "door"), pane(1.7), arched(3.35, "door", 1.0, 1.6, 3.0), pane(1.2, 3.7), pane(5.5, 3.7)], [pane(2.0), pane(4.8), pane(3.4, 3.8)], [pane(1.8), pane(4.8), pane(3.3, 3.8)], [pane(2.0), pane(4.8), pane(3.4, 3.8)]), LIME, LEAF)
    room(mesh, (-3.0, 6.8), (2.2, 8.8), 2.4, ([], [], [pane(2.6)], []), CREAM, LEAF)
    cap(mesh, -0.35, 3.4, 5.55, 3.2, 5.2, link)
    face = house[0]
    mesh.block("stone", face.at(3.35, 2.92, 0.5), (3.6, 1.0, 0.16), mesh.tone(ROCK[2], 0.05), 0.04, [face.along, -face.out, UP])

    if mesh.detail:
        for u in (1.8, 3.35, 4.9):
            mesh.block("stone", face.at(u, 2.68, 0.3), (0.24, 0.6, 0.34), mesh.tone(ROCK[1], 0.05), 0.05, [face.along, -face.out, UP])

        for step in range(15):
            spot = face.at(1.6 + step * 0.25, 3.0, 0.94)
            mesh.tube("iron", [spot, spot + UP * 0.45 + face.out * 0.08, spot + UP * 0.95], 0.016, IRON, 5)

        for z in (0.06, 0.95):
            mesh.beam(face.at(1.55, 3.0 + z, 0.94), face.at(5.15, 3.0 + z, 0.94), 0.05, 0.05, IRON, key="iron", bevel=0.01)

        h.vine(mesh, face, 6.0, 0.2, 5.2, 0.6, 380, [srgb("D6447E"), srgb("E8609A")])

    small_gable(mesh, face, 3.35, 5.56, 2.6, 1.3, SEA)
    bench(mesh, face, 1.7, 2.0)
    jar(mesh, 3.55, 0.6, 1.15, 1)
    jar(mesh, 3.6, 1.6, 0.75, 2)
    gutter(mesh, (3.12, 6.6, 5.4), (3.12, 0.7, 5.2), (3.55, 0.6))
    pots(mesh, [(1.9, -0.3, 0.0), (0.15, -0.3, 0.0), (-1.6, -0.75, 3.0), (1.0, -0.75, 3.0)])

    return {}


PIECES = {"trullo_pair": trullo_pair, "trullo_three": trullo_three, "trullo_porch": trullo_porch, "trullo_long": trullo_long, "trullo_tall": trullo_tall}
