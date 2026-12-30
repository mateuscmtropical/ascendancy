"""The Anchor Wall: 90 m of giant stones across the ravine of the Key Road, in three lifts that stand back one from the
other, with the ring the great chain pulls on. Two stair towers lead from the road to the walk behind the ring and on to
the bells at the top; behind the ring lies the room of the binders.

Axes: x to the right seen from the village, y into the wall, z up from the road in the gate. Numbers are Claude's, the
owner chose none."""

import math

import numpy as np

import haven_house as h
import haven_towers as towers
import haven_works as works
from haven_house import TIMBER, UP, Wall, srgb
from haven_mesh import Mesh, noise, unit
from westfold_link import INNER, MIDDLE, section, weathered

HALF = 64.0
FOOT = -8.0
LEDGE, SHELF, TOP = 34.0, 62.0, 90.0
FACES = ((FOOT, LEDGE, 0.0), (LEDGE, SHELF, 4.0), (SHELF, TOP, 7.5))  # low, high, how far back it stands
BACK = 20.0
GATE = {"at": HALF, "z": FOOT, "w": 14.0, "h": 12.0 - FOOT, "arch": 7.0, "steps": 12}
DOOR = {"at": HALF, "z": LEDGE, "w": 3.2, "h": 3.2, "arch": 1.1}
ROOM = (5.5, 8.5, 6.4)  # half width, depth, height
GIANT = [srgb(tone) for tone in ("9C978A", "8B877B", "ACA698", "7D7A70", "978E7E", "A39A88")]
COURSE, LONG, RISE = 2.3, (2.6, 5.2), 0.17
WAY_UP = 46.0  # x of the stair towers, left and right
LOW_TOWER, HIGH_TOWER = -6.5, -2.2  # y of their middles
PULL = np.array([0.0, -0.5, math.sqrt(0.75)])  # where the chain pulls
STAPLE = np.array([0.0, -3.0, 40.0])
END_TOWER = (60.0, 8.0, 11.0, 97.0)  # x, y, radius, top
BELLS = (-30.0, 0.0, 30.0)
BELL_Y = 14.0
BANNERS = ((-30.0, 2), (0.0, 3), (30.0, 1))  # x, how many links: the order of the bell above it


def start_of(rise: float, end: float) -> float:
    """Where a winding stair must begin to end at `end` degrees."""
    return (end - math.degrees(rise / towers.CLIMB / ((towers.DRUM + towers.WALK) * 0.5))) % 360.0


def bar(mesh: Mesh, centers, outs, side, is_closed: bool = False, lift: float = 60.0) -> None:
    """Sweeps the bar of the chain along `centers`; outs: outward at each; side: across the plane it bends in."""
    ring = section(mesh.detail)
    grid = np.array([[center + out * a + side * b for a, b in ring] for center, out in zip(centers, outs)])
    rows, columns = grid.shape[:2]
    flat = grid.reshape(-1, 3)
    middle = np.repeat(np.asarray(centers), columns, axis=0)
    away = flat - middle
    away /= np.linalg.norm(away, axis=1, keepdims=True)
    dents = 0.55 * (noise(flat, 0.16, 21) - 0.5) + 0.34 * (noise(flat, 0.45, 22) - 0.5) + 0.12 * (noise(flat, 1.1, 23) - 0.5)
    grid = (flat + away * dents[:, None] * (1.0 if mesh.detail else 0.6)).reshape(rows, columns, 3)

    if is_closed:
        grid[-1] = grid[0]

    normals = np.cross(np.gradient(grid, axis=1), np.gradient(grid, axis=0)).reshape(-1, 3)
    normals[::columns] = normals[columns - 1::columns] = normals[::columns] + normals[columns - 1::columns]

    if is_closed:
        normals[:columns] = normals[-columns:] = normals[:columns] + normals[-columns:]

    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-9)
    points = grid.reshape(-1, 3)
    normals *= np.sign(np.sum(normals * (points - middle), axis=1).mean())
    corners = np.array([[row * columns + column + shift for shift in (0, 1, columns, columns + 1)] for row in range(rows - 1) for column in range(columns - 1)])
    triangles = np.concatenate([corners[:, [0, 3, 1]], corners[:, [0, 2, 3]]])
    sample = triangles[len(triangles) // 3]
    turned = np.cross(points[sample[1]] - points[sample[0]], points[sample[2]] - points[sample[0]]) @ normals[sample[0]]
    mesh.add("link", points, normals, triangles if turned > 0 else triangles[:, ::-1], weathered(points + UP * lift, normals))
    step = max(1, len(centers) // 14)

    for first in range(0, len(centers) - 1, step):
        last = min(first + step, len(centers) - 1)
        mesh.solid([centers[spot] + outs[spot] * a + side * b for spot in (first, last) for a in (-4.4, 4.4) for b in (-4.4, 4.4)])


def arc(middle, first, second, start: float, end: float, detail: bool) -> tuple:
    """Centres of the bar and outward directions on a bend; first and second: the axes of its plane."""
    count = max(4, round(abs(end - start) / (3.0 if detail else 12.0)))
    outs = [first * math.cos(math.radians(angle)) + second * math.sin(math.radians(angle)) for angle in np.linspace(start, end, count + 1)]

    return [np.asarray(middle) + out * MIDDLE for out in outs], outs


def link(mesh: Mesh) -> dict:
    """One whole link of the chain, standing on z, its middle at the origin."""
    x, z = np.array([1.0, 0.0, 0.0]), UP
    straight = 20.5
    upper, lower = arc(z * straight, x, z, 0.0, 180.0, mesh.detail), arc(-z * straight, x, z, 180.0, 360.0, mesh.detail)
    rows = 12 if mesh.detail else 3
    left = [(-x * MIDDLE + z * (straight - 2 * straight * step / rows), -x) for step in range(1, rows)]
    right = [(x * MIDDLE + z * (-straight + 2 * straight * step / rows), x) for step in range(1, rows + 1)]
    centers = [*upper[0], *(spot for spot, _out in left), *lower[0], *(spot for spot, _out in right)]
    outs = [*upper[1], *(out for _spot, out in left), *lower[1], *(out for _spot, out in right)]
    bar(mesh, centers, outs, np.array([0.0, 1.0, 0.0]), True)

    return {}


def gate_link(mesh: Mesh) -> dict:
    """A spare link that fell long ago and sank to its waist: the way into the village passes under it."""
    x = np.array([1.0, 0.0, 0.0])
    lean = unit((0.0, 0.16, 1.0))
    centers, outs = arc((0.0, 0.0, -2.0), x, lean, -32.0, 212.0, mesh.detail)
    bar(mesh, centers, outs, np.cross(lean, x), lift=0.0)
    top = np.array([0.0, 0.0, -2.0]) + lean * INNER
    lamps = []

    for shift, drop in ((-2.6, 2.4), (2.4, 3.3)):
        hook = top + x * shift + UP * 0.6
        mesh.tube("iron", [hook, hook - UP * (drop + 0.6)], 0.045, h.IRON, 5)
        lamps.append(h.lantern(mesh, hook - UP * (drop + 0.6)))

    for degrees, count in ((40.0, 60), (78.0, 90), (118.0, 90), (150.0, 60)):
        out = x * math.cos(math.radians(degrees)) + lean * math.sin(math.radians(degrees))
        mesh.leaves(np.array([0.0, 0.0, -2.0]) + out * (MIDDLE + 4.6), (3.4, 3.6, 0.7), count * 3, h.GREENS, 0.3, 0.2)

    return {"lamps": lamps}


def giant_face(mesh: Mesh, origin, along, length: float, low: float, high: float, openings=(), joints=(None, None), course: float = COURSE) -> Wall:
    face = Wall(mesh, origin, along, length, high, openings, low)
    face.stones(GIANT, course, tuple(size * course / COURSE for size in LONG), RISE, joints=joints)

    return face


def cornice(mesh: Mesh, y: float, z: float) -> None:
    """The moulded band at the head of a lift, on corbels."""
    count = round(HALF * 2 / 4.0)

    for number in range(count):
        x = -HALF + (number + 0.5) * HALF * 2 / count
        mesh.block("stone", (x, y + 0.5, z - 0.5), (HALF * 2 / count - 0.05, 2.4, 1.0), mesh.tone(works.OLD[2], 0.08), 0.12)
        mesh.block("stone", (x, y + 0.2, z - 1.5), (1.1, 1.5, 1.1), mesh.tone(works.OLD[1], 0.08), 0.12)


def buttress(mesh: Mesh, x: float, y: float, low: float, lifts: list) -> None:
    """Lifts of (top, how far it stands out), each narrower than the one under it, with a sloping head."""
    wide = 5.4

    for top, reach in lifts:
        rows = max(1, round((top - low) / COURSE))

        for row in range(rows if mesh.detail else 1):
            tall = (top - low) / (rows if mesh.detail else 1)
            z = low + tall * (row + 0.5)
            parts = ((-0.25, 0.5), (0.25, 0.5)) if row % 2 and mesh.detail else ((0.0, 1.0),)

            for middle, share in parts:
                color = mesh.tone(mesh.random.choice(GIANT), 0.1)
                mesh.block("stone", (x + wide * middle, y - reach * 0.5 + 0.4, z), (wide * share - 0.05, reach + 0.8, tall - 0.04), color, 0.16)

        mesh.solid_box((x - wide * 0.5, y - reach, low), (x + wide * 0.5, y + 0.4, top))
        head = [(x - wide * 0.5 - 0.15, y - reach - 0.2, top), (x + wide * 0.5 + 0.15, y - reach - 0.2, top), (x + wide * 0.5 + 0.15, y + 0.3, top + 1.6), (x - wide * 0.5 - 0.15, y + 0.3, top + 1.6)]
        mesh.stud("stone", head, unit((0.0, -1.6, reach + 0.5)), 0.2, 0.1, mesh.tone(works.OLD[2], 0.06))
        low, wide = top, wide - 0.7


def tunnel(mesh: Mesh, face: Wall) -> None:
    """The passage of the road: giant voussoirs, and the bars of the gate drawn up into its slot."""
    points, rows = face.outline(face.openings[0]), 9 if mesh.detail else 1

    for first, second in zip(points, points[1:]):
        parts = max(1, round(math.dist(first, second) / 2.4)) if mesh.detail else 1

        for part in range(parts):
            ends = [np.array(first) + (np.array(second) - np.array(first)) * share for share in (part / parts, (part + 1) / parts)]

            for row in range(rows):
                near, far = -BACK * row / rows, -BACK * (row + 1) / rows
                corners = [face.at(*ends[0], near), face.at(*ends[0], far), face.at(*ends[1], far), face.at(*ends[1], near)]
                mesh.stud("stone", corners, unit(np.cross(corners[1] - corners[0], corners[3] - corners[0])), 0.08, 0.07, mesh.tone(mesh.random.choice(GIANT) * 0.95, 0.1))

    for bar_x in np.arange(-6.3, 6.4, 1.05):
        drop = 12.4 + 6.6 * math.sqrt(max(0.0, 1.0 - (bar_x / 7.0) ** 2))
        mesh.beam((bar_x, 2.4, 11.0), (bar_x, 2.4, max(drop, 12.6)), 0.24, 0.24, h.IRON, (0, 1, 0), "iron", 0.04)
        mesh.beam((bar_x, 2.4, 10.3), (bar_x, 2.4, 11.0), 0.14, 0.14, h.IRON, (0, 1, 0), "iron", 0.04)

    for z in (11.6, 13.4):
        mesh.beam((-6.9, 2.4, z), (6.9, 2.4, z), 0.2, 0.3, h.IRON, UP, "iron", 0.04)


def round_tower(mesh: Mesh, x: float) -> None:
    """The towers that shoulder the rock at both ends."""
    _x, y, radius, top = END_TOWER
    sides = 18
    chord = 2 * radius * math.tan(math.pi / sides)

    for side in range(sides):
        angle = math.tau * side / sides
        out = np.array([math.cos(angle), math.sin(angle), 0.0])
        along = np.cross(UP, out)
        middle = np.array([x, y, 0.0])
        giant_face(mesh, middle + out * radius - along * chord * 0.5, along, chord, FOOT, top, (), (side + 40, (side + 1) % sides + 40))
        frame = [along, out, UP]

        for z, tall, deep in ((LEDGE, 1.0, 1.2), (SHELF, 1.0, 1.2), (top, 1.2, 2.2)):
            mesh.block("stone", middle + out * (radius + 0.2) + UP * z, (chord + 0.35, deep, tall), mesh.tone(works.OLD[2], 0.07), 0.12, frame)

        mesh.block("stone", middle + out * (radius + 0.5) + UP * (top + 1.7), (chord * 0.62, 0.9, 2.2), mesh.tone(works.OLD[0], 0.08), 0.12, frame)

    mesh.solid([np.array([x + radius * math.cos(math.tau * side / sides), y + radius * math.sin(math.tau * side / sides), z]) for side in range(sides) for z in (FOOT, top + 0.5)])
    mesh.lathe("stone", (x, y, 0.0), [(radius, top + 0.55), (0.0, top + 0.6)], sides, works.OLD[1])
    pole = np.array([x, y, top + 0.6])
    mesh.beam(pole, pole + UP * 11.0, 0.3, 0.3, TIMBER, (1, 0, 0), bevel=0.05)
    works.banner(mesh, pole + UP * 10.6 + np.array([2.0 * np.sign(-x), 0.0, 0.0]), (1, 0, 0), (0, -1, 0), 3.4, 6.4)


def ledges(mesh: Mesh) -> None:
    """The walk behind the ring, the narrow shelf over it and the walk of the bells."""
    for z, near, far, kind in ((LEDGE, 0.0, 4.2, 2.6), (SHELF, 4.0, 7.7, 2.6), (TOP, 7.5, BACK, 3.1)):
        columns, rows = round(HALF * 2 / kind), max(1, round((far - near) / kind))

        for column in range(columns if mesh.detail else 1):
            for row in range(rows if mesh.detail else 1):
                wide, deep = HALF * 2 / (columns if mesh.detail else 1), (far - near) / (rows if mesh.detail else 1)
                spot = (-HALF + wide * (column + 0.5), near + deep * (row + 0.5), z - 0.2 + mesh.random.uniform(-0.02, 0.012))
                mesh.block("paving", spot, (wide - 0.04, deep - 0.04, 0.4), mesh.tone(mesh.random.choice(works.OLD), 0.1), 0.05)

        mesh.ground("Stone", [(-HALF, near, z), (HALF, near, z), (HALF, far, z), (-HALF, far, z)], [(0, 1, 2), (0, 2, 3)])

    for start, end in ((-52.0, -WAY_UP - 3.6), (-WAY_UP + 3.6, -19.0), (19.0, WAY_UP - 7.4)):
        parapet(mesh, start, end, 0.35, LEDGE)

    for start, end in ((-50.0, WAY_UP - 2.9), (WAY_UP + 0.1, 51.0)):
        parapet(mesh, start, end, 7.9, TOP)

    parapet(mesh, -50.0, 50.0, BACK - 0.4, TOP)


def parapet(mesh: Mesh, start: float, end: float, y: float, z: float) -> None:
    works.merlons(mesh, (start, y), (end, y), z, 0.7, 1.7, 1.1, 1.0)
    mesh.solid_box((start, y - 0.35, z), (end, y + 0.35, z + 1.0))


def ring(mesh: Mesh) -> None:
    """The ring lies on the wall as a knocker on a door, its head pulled out by the chain; two straps hold its foot."""
    x = np.array([1.0, 0.0, 0.0])
    centers, outs = arc(STAPLE + PULL * MIDDLE, x, PULL, 0.0, 360.0, mesh.detail)
    bar(mesh, centers, outs, np.cross(x, PULL), True)

    for side in (-7.6, 7.6):
        color = mesh.tone(srgb("5C5650"), 0.06)
        path = [np.array([side, y, z]) for y, z in ((5.4, 49.6), (-4.6, 49.6), (-9.8, 44.6), (-9.8, 36.4), (-5.6, 32.4), (1.0, 32.4))]

        for first, second in zip(path, path[1:]):
            way = unit(second - first)
            mesh.beam(first - way * 0.35, second + way * 0.35, 3.2, 1.1, color, np.cross(way, x), "iron", 0.16)

        for y, z, out in ((4.9, 51.4, 0), (-0.2, 30.4, 1)):
            mesh.block("iron", (side, y - 1.1, z), (4.4, 0.9, 3.2), color, 0.16)

            for bolt_x in (-1.4, 1.4):
                mesh.lathe("iron", (side + bolt_x, y - 1.75, z + 0.7 * (1 - 2 * out)), [(0.0, -0.5), (0.5, -0.3), (0.5, 0.3), (0.0, 0.5)], 8, h.IRON)


def room(mesh: Mesh) -> dict:
    """The room of the binders: on its back wall, the island that rises on four chains."""
    half, deep, tall = ROOM
    front, back = FACES[1][2] + 1.6, FACES[1][2] + 1.6 + deep

    for origin, along, length in (((half, front, 0.0), (0, 1, 0), deep), ((half, back, 0.0), (-1, 0, 0), half * 2), ((-half, back, 0.0), (0, -1, 0), deep)):
        wall = Wall(mesh, origin, np.negative(along), length, LEDGE + tall, (), LEDGE)
        wall.origin = np.asarray(origin, dtype=float) + np.asarray(along, dtype=float) * length
        wall.stones(works.OLD, 0.8, (1.0, 2.0), 0.05)

    mesh.block("paving", (0.0, (front + back) * 0.5, LEDGE - 0.2), (half * 2, deep, 0.42), works.OLD[2], 0.03)
    mesh.block("stone", (0.0, (front + back) * 0.5, LEDGE + tall + 0.3), (half * 2 + 0.6, deep + 0.6, 0.6), works.OLD[3], 0.05)
    mesh.ground("Stone", [(-half, 3.9, LEDGE), (half, 3.9, LEDGE), (half, back, LEDGE), (-half, back, LEDGE)], [(0, 1, 2), (0, 2, 3)])
    draw = lambda points, color, away: mesh.polygon("cloth", [(x, back - away, LEDGE + 0.4 + z) for x, z in points], color)
    draw([(-4.2, 0.4), (4.2, 0.4), (4.2, 5.2), (-4.2, 5.2)], srgb("C9B48C"), 0.12)
    draw([(-4.0, 0.6), (4.0, 0.6), (4.0, 1.5), (-4.0, 1.5)], srgb("4C7F93"), 0.14)
    draw([(-2.0, 2.9), (-1.2, 2.2), (-0.3, 1.8), (0.6, 2.1), (1.5, 2.4), (2.1, 2.9)], srgb("7A5B42"), 0.15)
    draw([(-2.2, 2.9), (2.3, 2.9), (1.7, 3.3), (0.7, 3.5), (0.2, 4.1), (-0.3, 3.5), (-1.5, 3.3)], srgb("6B8C4A"), 0.16)

    for start, end in (((-1.9, 2.8), (-3.6, 5.1)), ((2.0, 2.8), (3.7, 5.1)), ((-1.0, 3.2), (-1.7, 5.1)), ((1.1, 3.2), (1.8, 5.1))):
        mesh.beam((start[0], back - 0.18, LEDGE + 0.4 + start[1]), (end[0], back - 0.18, LEDGE + 0.4 + end[1]), 0.1, 0.05, works.WINE, (0, 1, 0), "cloth", 0.01)

    return {"room": [(0.0, front + deep * 0.62, LEDGE)], "lamps": [(-half + 0.6, back - 1.0, LEDGE + 3.4), (half - 0.6, back - 1.0, LEDGE + 3.4)]}


def belfry(mesh: Mesh, x: float) -> None:
    mesh.block("stone", (x, BELL_Y, TOP + 0.2), (4.2, 4.2, 0.4), works.OLD[2], 0.06)
    mesh.solid_box((x - 2.1, BELL_Y - 2.1, TOP), (x + 2.1, BELL_Y + 2.1, TOP + 0.4))

    for side_x in (-1.7, 1.7):
        for side_y in (-1.7, 1.7):
            foot = np.array([x + side_x, BELL_Y + side_y, TOP + 0.4])
            mesh.beam(foot, foot + UP * 4.8, 0.36, 0.36, mesh.tone(TIMBER), (1, 0, 0), bevel=0.04)
            mesh.beam(foot + UP * 3.4, foot + np.array([-side_x * 0.55, 0.0, 4.7]), 0.2, 0.2, mesh.tone(TIMBER), (0, 1, 0), bevel=0.03)
            mesh.solid_box(foot - 0.2, foot + np.array([0.2, 0.2, 4.8]))

    for side in (-1.7, 0.0, 1.7):
        mesh.beam((x - 2.1, BELL_Y + side, TOP + 5.3), (x + 2.1, BELL_Y + side, TOP + 5.3), 0.32, 0.36, mesh.tone(TIMBER), bevel=0.04)

    h.cone_roof(mesh, (x, BELL_Y, TOP + 5.4), 3.3, 2.7, h.TILES["rust"], 4)


def bell(mesh: Mesh) -> dict:
    """The bell alone, hanging from the origin: the game swings it."""
    bronze = srgb("8C6B3A")
    mesh.lathe("iron", (0.0, 0.0, 0.0), [(0.12, 0.0), (0.12, -0.35), (0.5, -0.42), (0.68, -0.8), (0.74, -1.5), (0.95, -2.0), (1.22, -2.3), (1.16, -2.36), (0.86, -2.0), (0.62, -1.4), (0.0, -0.7)], 20, bronze)
    mesh.lathe("iron", (0.0, 0.0, 0.0), [(0.0, -0.9), (0.06, -0.95), (0.07, -2.0), (0.22, -2.2), (0.2, -2.44), (0.0, -2.52)], 8, h.IRON)
    mesh.beam((-1.6, 0.0, 0.05), (1.6, 0.0, 0.05), 0.3, 0.3, TIMBER, bevel=0.04)

    return {}


def long_banner(mesh: Mesh, x: float, links: int) -> None:
    """Wine cloth down the upper lift; its links say when the bell over it is rung."""
    wide, long, y, z = 5.2, 19.0, FACES[2][2] - 0.55, TOP - 3.0
    rows = 16
    grid = np.array([[(x + wide * (u - 0.5), y - 0.1 - 0.35 * math.sin(v * 5 + u * 2.0) * v, z - long * v) for u in np.linspace(0, 1, 7)] for v in np.linspace(0, 1, rows + 1)])
    grid[-1, 3] += UP * wide * 0.4
    mesh.sheet("cloth", grid, works.WINE, both=True)
    mesh.beam((x - wide * 0.6, y - 0.1, z), (x + wide * 0.6, y - 0.1, z), 0.24, 0.24, TIMBER, bevel=0.05)

    for number in range(links):
        lift = z - long * 0.42 + (links - 1) * 1.5 - number * 3.0
        path = [(x + wide * 0.2 * math.cos(angle), y - 0.62, lift + 1.9 * math.sin(angle)) for angle in np.linspace(0, math.tau, 19)]
        mesh.tube("cloth", path, 0.26, works.OCHRE, 6)


def windows(xs, z: float, wide: float, tall: float) -> list:
    return [{"at": HALF + x, "z": z, "w": wide, "h": tall, "arch": wide * 0.5} for x in xs]


def wall(mesh: Mesh) -> dict:
    x = np.array([1.0, 0.0, 0.0])
    left = lambda y: np.array([-HALF, y, 0.0])
    lit = windows([side * spot for side in (-1, 1) for spot in (12.5, 18.5, 24.5, 33.0, 39.0)], 52.5, 1.9, 3.0)
    slits = windows([side * spot for side in (-1, 1) for spot in (10.0, 19.0, 41.0, 48.0)], 73.0, 1.0, 3.2)
    faces = [giant_face(mesh, left(y), x, HALF * 2, low, high, holes) for (low, high, y), holes in zip(FACES, ([GATE], [DOOR, *lit], slits))]
    behind = giant_face(mesh, np.array([HALF, BACK, 0.0]), -x, HALF * 2, FOOT, TOP, [GATE], course=3.2)

    for face in faces[1:]:
        for opening in face.openings:
            if opening["w"] < 3.0:
                face.surround(opening, works.OLD, 0.5, 0.3)
                face.reveal(opening, 0.9, "stone", GIANT[3])
                face.window(opening, 0.9, TIMBER, (2, 3))

    faces[1].surround(faces[1].openings[0], works.OLD, 0.55, 0.3)
    faces[1].reveal(faces[1].openings[0], 1.7, "stone", GIANT[1])

    for face in (faces[0], behind):
        face.head(face.openings[0], works.OLD, 1.7, 0.45)

    tunnel(mesh, faces[0])
    cornice(mesh, 0.0, LEDGE - 0.35)
    cornice(mesh, FACES[1][2], SHELF - 0.35)
    cornice(mesh, FACES[2][2], TOP - 0.35)

    for side in (-1.0, 1.0):
        buttress(mesh, side * 12.0, 0.0, FOOT, [(14.0, 5.6), (24.0, 3.6), (30.0, 1.9)])
        buttress(mesh, side * 30.0, 0.0, FOOT, [(10.0, 5.0), (20.0, 3.2), (28.0, 1.7)])
        buttress(mesh, side * 28.7, FACES[1][2], LEDGE, [(44.0, 1.3), (56.0, 0.8)])
        round_tower(mesh, side * END_TOWER[0])

    ledges(mesh)
    ring(mesh)
    found = room(mesh)

    for spot in BELLS:
        belfry(mesh, spot)

    for spot, links in BANNERS:
        long_banner(mesh, spot, links)

    h.vine(mesh, faces[0], HALF - 38.0, -2.0, 24.0, 7.0, 900)
    h.vine(mesh, faces[0], HALF + 21.0, 0.0, 30.0, 6.0, 900)
    h.vine(mesh, faces[1], HALF + 36.0, LEDGE + 1.0, 58.0, 4.0, 500)
    solids(mesh)
    found["lamps"] += [h.bracket_lamp(mesh, faces[0], HALF + side * 8.6, 4.4) for side in (-1.0, 1.0)]

    return found


def solids(mesh: Mesh) -> None:
    half, deep, tall = ROOM
    front, back = FACES[1][2], FACES[1][2] + 1.6 + deep
    boxes = [
        ((-HALF, 0.0, FOOT), (-7.0, BACK, LEDGE)), ((7.0, 0.0, FOOT), (HALF, BACK, LEDGE)), ((-7.0, 0.0, 19.0), (7.0, BACK, LEDGE)),
        ((-HALF, front, LEDGE), (-half, BACK, SHELF)), ((half, front, LEDGE), (HALF, BACK, SHELF)),
        ((-half, back, LEDGE), (half, BACK, SHELF)), ((-half, front, LEDGE + tall), (half, back, SHELF)),
        ((-half, front, LEDGE), (-1.6, front + 1.6, LEDGE + tall)), ((1.6, front, LEDGE), (half, front + 1.6, LEDGE + tall)),
        ((-1.6, front, LEDGE + 4.3), (1.6, front + 1.6, LEDGE + tall)),
        ((-HALF, FACES[2][2], SHELF), (HALF, BACK, TOP)),
    ]  # fmt: skip

    for low, high in boxes:
        mesh.solid_box(low, high)

    for side in (-1.0, 1.0):
        mesh.solid([(side * x, y, z) for x, z in ((7.0, 12.0), (7.0, 19.0), (3.6, 19.0), (6.0, 15.6)) for y in (0.0, BACK)])


def stair_low(mesh: Mesh) -> dict:
    """From the road to the walk behind the ring. The origin is the wall's."""
    mesh.place(-WAY_UP, LOW_TOWER, 0.0)
    towers.shaft(mesh, FOOT, LEDGE + 3.2, (6.0, 16.0, 26.0))
    towers.climb(mesh, start_of(LEDGE, 90.0), 0.0, LEDGE)
    h.cone_roof(mesh, (0.0, 0.0, LEDGE + 3.3), 5.7, 5.2, h.TILES["rust"], 16)
    lamp = towers.spot_on(towers.DRUM + 0.4, start_of(LEDGE, 90.0) - 24.0, 2.6)
    mesh.place(0.0, 0.0, 0.0)

    return {"lamps": [lamp + np.array([-WAY_UP, LOW_TOWER, 0.0])]}


def stair_high(mesh: Mesh) -> dict:
    """From the walk behind the ring to the bells."""
    mesh.place(WAY_UP, HIGH_TOWER, 0.0)
    towers.shaft(mesh, FOOT, TOP + 3.4, (12.0, 24.0, 46.0, 58.0, 72.0, 84.0))
    towers.gallery(mesh, LEDGE, [(10.0, 170.0)], [])
    towers.climb(mesh, start_of(TOP - LEDGE, 90.0), LEDGE, TOP)
    h.cone_roof(mesh, (0.0, 0.0, TOP + 3.5), 5.7, 6.4, h.TILES["rust"], 16)
    # The stair arrives going left: the landing starts where it ends, so there is no lip to climb.
    mesh.block("paving", (-1.4, 7.2, TOP - 0.25), (3.4, 7.2, 0.5), works.OLD[2], 0.06)
    mesh.ground("Stone", [(-3.1, 3.6, TOP), (0.3, 3.6, TOP), (0.3, 10.8, TOP), (-3.1, 10.8, TOP)], [(0, 1, 2), (0, 2, 3)])
    mesh.place(0.0, 0.0, 0.0)

    return {}


def door(mesh: Mesh) -> dict:
    """The slab that shuts the room: it sinks when the bells are rung in order."""
    wide, tall = DOOR["w"] + 0.1, DOOR["h"] + DOOR["arch"]
    mesh.block("stone", (0.0, 0.0, tall * 0.5), (wide, 0.5, tall), GIANT[3], 0.05)
    mesh.solid_box((-wide * 0.5, -0.25, 0.0), (wide * 0.5, 0.25, tall))

    for number in range(3):
        path = [(0.3 * math.cos(angle), -0.27, tall * 0.5 + 1.0 - number + 0.6 * math.sin(angle)) for angle in np.linspace(0, math.tau, 17)]
        mesh.tube("iron", path, 0.07, works.OCHRE, 6)

    return {}


PIECES = {"wall": wall, "stair_low": stair_low, "stair_high": stair_high, "door": door, "bell": bell, "link": link, "gate_link": gate_link}
