"""The street, the terraces and their walls, and the bakers' steps of Glasshaven, from the plan in haven_plan.py."""

import math

import numpy as np
from mathutils import Vector
from mathutils.geometry import tessellate_polygon

import haven_plan as plan
from haven_house import FLOWERS, GREENS, UP, Wall, srgb
from haven_mesh import Mesh, unit

COBBLES = [srgb(tone) for tone in ("959391", "848485", "A8A29B", "7B7B7D", "9A9088")]
SLABS = [srgb(tone) for tone in ("C4BBAA", "B5AD9F", "CFC6B4")]
BULWARK = [srgb(tone) for tone in ("B3A999", "A29A8E", "C0B5A2", "938C84", "AB9F8A")]
FLAGS = [srgb(tone) for tone in ("BDB2A0", "ABA294", "C9BCA6", "9E978C", "B7A68E")]
BAND = [srgb(tone) for tone in ("B4705A", "A9634F", "C07E63")]
GRASS = srgb("7FA653")
PARAPET = 0.85
THICK = 0.36
SHARES = (0.04, 0.2, 0.35, 0.5, 0.65, 0.8, 0.96)


def lay(mesh: Mesh, corners: list, color, rise: float = 0.035, bevel: float = 0.022) -> None:
    """One paving stone: four corners against the clock seen from above."""
    corners = np.asarray(corners, dtype=float)
    normal = unit(np.cross(corners[1] - corners[0], corners[3] - corners[0]))
    mesh.stud("paving", corners, normal, rise * mesh.random.uniform(0.7, 1.25), bevel, color)


def street(mesh: Mesh) -> None:
    """Small stones either side of a line of slabs, a gutter along both curbs."""
    count = len(plan.LINE)
    ribbon = np.array([[plan.beside(index, across, -0.06 if abs(across) > 2.5 else -0.005) for across in (-plan.EDGE, -2.75, -2.55, -2.3, -1.1, 0.0, 1.1, 2.3, 2.55, 2.75, plan.EDGE)] for index in range(0, count, 4)])
    mesh.sheet("paving", ribbon[:, ::-1], np.mean(COBBLES, axis=0) * (0.55 if mesh.detail else 0.95), flip=False)
    walk = np.array([[plan.beside(index, across) for across in (plan.EDGE, 0.0, -plan.EDGE)] for index in range(0, count, 3)])
    collide(mesh, "Street", walk)
    end = plan.LINE[-1]
    mesh.polygon("paving", [end + (x, y, -0.02) for x, y in ((-6, -5), (6, -5), (6, 4), (-6, 4))], np.mean(FLAGS, axis=0) * 0.6)

    if not mesh.detail:
        return

    along = 0.0
    length = (count - 1) * plan.STEP

    while along < length - 0.2:
        row = mesh.random.uniform(0.3, 0.44)
        _street_row(mesh, along, min(along + row, length))
        along += row

    for start in np.arange(0.0, length - 0.5, 0.95):
        for side in (-1.0, 1.0):
            first, second = (street_point(start + part, side * (plan.HALF + plan.CURB * 0.5), 0.02) for part in (0.0, 0.93))

            mesh.beam(first, second, plan.CURB, 0.24, mesh.tone(mesh.random.choice(SLABS), 0.09), key="paving", bevel=0.035)

    for start in np.arange(0.0, length - 0.8, 0.8):
        ring = [street_point(start + part, side, 0.0) for part, side in ((0.02, 0.4), (0.02, -0.4), (0.78, -0.4), (0.78, 0.4))]
        lay(mesh, ring, mesh.tone(mesh.random.choice(SLABS), 0.09), 0.045, 0.03)


def street_point(along: float, across: float, lift: float) -> np.ndarray:
    spot = along / plan.STEP
    index = min(int(spot), len(plan.LINE) - 2)

    return plan.beside(index, across, lift) * (1.0 - spot + index) + plan.beside(index + 1, across, lift) * (spot - index)


def _street_row(mesh: Mesh, first: float, last: float) -> None:
    for low, high in ((-2.32, -0.42), (0.42, 2.32)):
        across = low

        while across < high - 0.05:
            wide = mesh.random.uniform(0.26, 0.52)
            end = high if high - across - wide < 0.2 else across + wide
            ring = [street_point(spot, side, 0.0) for spot, side in ((first + 0.01, end - 0.01), (first + 0.01, across + 0.01), (last - 0.01, across + 0.01), (last - 0.01, end - 0.01))]
            lay(mesh, ring, mesh.tone(mesh.random.choice(COBBLES), 0.14))
            across = end

    for side in (-1.0, 1.0):
        sides = sorted((side * 2.34, side * 2.74), reverse=True)
        ring = [street_point(spot, across, -0.055) for spot, across in ((first + 0.01, sides[0]), (first + 0.01, sides[1]), (last - 0.01, sides[1]), (last - 0.01, sides[0]))]
        lay(mesh, ring, mesh.tone(COBBLES[3] * 0.8, 0.1), 0.02)


def collide(mesh: Mesh, kind: str, grid: np.ndarray) -> None:
    rows, columns = grid.shape[:2]
    first = (np.arange(rows - 1)[:, None] * columns + np.arange(columns - 1)).ravel()
    mesh.ground(kind, grid.reshape(-1, 3), np.concatenate([np.stack([first, first + 1, first + columns + 1], 1), np.stack([first, first + columns + 1, first + columns], 1)]))


def signed_area(polygon: list) -> float:
    return 0.5 * sum(ax * by - bx * ay for (ax, ay), (bx, by) in zip(polygon, polygon[1:] + polygon[:1]))


def terrace(mesh: Mesh, name: str, polygon: list, level: float, paving: str) -> None:
    """The top of one terrace and its collision."""
    polygon = polygon if signed_area(polygon) > 0 else polygon[::-1]
    points = np.array([(x, y, level) for x, y in polygon])
    triangles = np.array([triangle if np.cross(points[triangle[1]] - points[triangle[0]], points[triangle[2]] - points[triangle[0]])[2] > 0 else triangle[::-1] for triangle in tessellate_polygon([[Vector(point) for point in points]])])
    is_lawn = paving == "lawn"
    base = GRASS if is_lawn else np.mean(FLAGS, axis=0) * (0.52 if mesh.detail else 0.95)
    mesh.add("lawn" if is_lawn else "paving", points, np.tile(UP, (len(points), 1)), triangles, base)
    mesh.ground("Bed" if is_lawn else "Terrace", points, triangles)

    if mesh.detail and not is_lawn:
        if paving == "rings":
            _rings(mesh, polygon, level)

        _flags(mesh, polygon, level, plan.SQUARE[2] == level and paving == "rings")


def _free(polygon: list, corners: list) -> bool:
    x, y = np.array(corners)[:, 0], np.array(corners)[:, 1]
    middle = np.array(corners).mean(axis=0)
    grown = middle + (np.array(corners) - middle) * 1.05

    if not plan.inside(polygon, grown[:, 0], grown[:, 1]).all():
        return False

    return bool((plan.street_at(x, y)[0] > plan.EDGE).all() or (y > 68.5).any()) and bool(not plan.stairs_at(x, y)[0].any())


def _flags(mesh: Mesh, polygon: list, level: float, has_rings: bool) -> None:
    xs, ys = [point[0] for point in polygon], [point[1] for point in polygon]
    y = min(ys)

    while y < max(ys):
        tall = mesh.random.uniform(0.42, 0.72)
        x = min(xs) - mesh.random.uniform(0.0, 0.5)

        while x < max(xs):
            wide = mesh.random.uniform(0.45, 1.0)
            ring = [(x + 0.012, y + 0.012, level), (x + wide - 0.012, y + 0.012, level), (x + wide - 0.012, y + tall - 0.012, level), (x + 0.012, y + tall - 0.012, level)]
            is_round = has_rings and min(math.hypot(px - plan.SQUARE[0], py - plan.SQUARE[1]) for px, py, _ in ring) < 11.05

            if not is_round and _free(polygon, ring):
                lay(mesh, ring, mesh.tone(mesh.random.choice(FLAGS), 0.12), 0.03)

            x += wide

        y += tall


def _rings(mesh: Mesh, polygon: list, level: float) -> None:
    """The round pavement of the square: grey stones, a red band every fifth ring."""
    radius = 2.6

    for ring in range(18):
        deep = 0.47
        count = max(12, round(math.tau * (radius + deep * 0.5) / 0.52))
        shift = mesh.random.random()

        for step in range(count):
            angles = [math.tau * (step + shift + part) / count for part in (0.02, 0.98)]
            corners = [(plan.SQUARE[0] + reach * math.cos(angle), plan.SQUARE[1] + reach * math.sin(angle), level) for reach, angle in ((radius + 0.01, angles[1]), (radius + 0.01, angles[0]), (radius + deep - 0.01, angles[0]), (radius + deep - 0.01, angles[1]))]

            if _free(polygon, corners):
                colors = BAND if ring % 5 == 2 else (SLABS if ring % 5 == 0 else FLAGS)
                lay(mesh, corners, mesh.tone(mesh.random.choice(colors), 0.11), 0.032)

        radius += deep


# ---------- walls ----------

class Outside:
    """Height of whatever lies past an edge: another terrace, the street, or the world's grass."""

    def __init__(self) -> None:
        self.grid = plan.world_grid()

    def grass(self, x: float, y: float) -> float:
        column, row = (x - plan.GRID["x"][0]) / plan.CELL, (y - plan.GRID["y"][0]) / plan.CELL
        left, low = int(np.clip(column, 0, self.grid.shape[1] - 2)), int(np.clip(row, 0, self.grid.shape[0] - 2))
        u, v = np.clip(column - left, 0, 1), np.clip(row - low, 0, 1)
        cell = self.grid[low:low + 2, left:left + 2]

        return float((cell[0, 0] * (1 - u) + cell[0, 1] * u) * (1 - v) + (cell[1, 0] * (1 - u) + cell[1, 1] * u) * v)

    def at(self, x: float, y: float) -> float:
        built = plan.built_height(x, y)[0]

        return self.grass(x, y) if math.isnan(built) else float(built)


def walls(mesh: Mesh, outside: Outside) -> None:
    """Every edge that stands over lower ground gets a wall down to it, with a parapet where a fall would hurt."""
    for polygon, level, _paving in plan.terraces().values():
        polygon = polygon if signed_area(polygon) > 0 else polygon[::-1]
        posts = set()

        for start, end in zip(polygon, polygon[1:] + polygon[:1]):
            for first, second in _runs(outside, start, end, level):
                if edge_wall(mesh, outside, first, second):
                    posts |= {tuple(np.round(spot, 2)) for spot in (first, second) if _turns_at(polygon, spot)}

        for spot in posts:
            mesh.block("stone", np.array(spot) + UP * (PARAPET * 0.5 - 0.1), (0.52, 0.52, PARAPET + 0.5), mesh.tone(BULWARK[2], 0.08), 0.05)
            mesh.block("stone", np.array(spot) + UP * (PARAPET + 0.22), (0.66, 0.66, 0.16), mesh.tone(SLABS[2], 0.06), 0.05)

    for side in (-1.0, 1.0):
        numbers = list(range(28, len(plan.LINE), 9))

        for first, second in zip(numbers, numbers[1:]):
            ends, joints = [plan.beside(number, side * plan.EDGE) for number in (first, second)], (first, second)
            edge_wall(mesh, outside, *(ends if side < 0 else ends[::-1]), joints if side < 0 else joints[::-1])


def _turns_at(polygon: list, spot) -> bool:
    """The parapet ends or turns a corner here (not just follows a curve)."""
    for before, corner, after in zip(polygon[-1:] + polygon[:-1], polygon, polygon[1:] + polygon[:1]):
        if math.dist(corner, spot[:2]) < 0.05:
            first, second = unit(np.subtract(corner, before)), unit(np.subtract(after, corner))

            return float(first @ second) < 0.88

    return True


def _runs(outside: Outside, start: tuple, end: tuple, level: float) -> list:
    """The edge cut where its wall changes: none, a curb, or a parapet."""
    start, end = np.array([*start, level]), np.array([*end, level])
    length = np.linalg.norm(end - start)

    if length < 0.12:
        return []

    out = np.cross((end - start) / length, UP)
    count = max(1, round(length / 1.0))
    kinds = []

    for step in range(count):
        spot = start + (end - start) * (step + 0.5) / count
        drop = level - outside.at(*(spot + out * 0.5)[:2])
        kinds.append((drop > 0.14) + (drop > 0.9) + 2 * (drop > 5.0) + 10 * is_passage(spot))

    cuts = [0, *(step for step in range(1, count) if kinds[step] != kinds[step - 1]), count]

    return [(start + (end - start) * first / count, start + (end - start) * last / count) for first, last in zip(cuts, cuts[1:])]


def is_passage(spot) -> bool:
    return any(math.hypot(spot[0] - x, spot[1] - y) < reach for x, y, reach in plan.PASSAGES)


def edge_wall(mesh: Mesh, outside: Outside, start: tuple, end: tuple, joints: tuple = (None, None)) -> bool:
    """One straight piece; the fall lies to the right of the way from start to end. Tells whether it has a parapet."""
    start, end = np.asarray(start, dtype=float), np.asarray(end, dtype=float)
    flat = end - start
    flat[2] = 0.0
    length = np.linalg.norm(flat)

    if length < 0.12:
        return False

    along = flat / length
    out = np.cross(along, UP)
    spots = [start + flat * share + out * 0.5 for share in SHARES]
    under = [outside.at(spot[0], spot[1]) for spot in spots]
    drops = [start[2] + (end[2] - start[2]) * share - low for share, low in zip(SHARES, under)]

    if max(drops) < 0.14:
        return False

    middle = (start + end) * 0.5
    rail = PARAPET if max(drops) > 0.9 and not is_passage(middle) else 0.0
    foot = start * (1, 1, 0)
    bottom = min(under) - 0.5
    face = Wall(mesh, foot, along, length, [(0.0, start[2] + rail), (length, end[2] + rail)], bottom=bottom)
    big = max(drops) > 3.0
    face.stones(BULWARK, 0.42 if big else 0.32, (0.5, 1.15) if big else (0.4, 0.85), 0.06, joints=joints)

    if rail:
        back = Wall(mesh, foot + flat - out * THICK, -along, length, [(0.0, end[2] + rail), (length, start[2] + rail)], bottom=min(start[2], end[2]) - 0.05)
        back.stones(BULWARK, 0.32, rise=0.04, joints=joints[::-1])

    _coping(mesh, start + UP * rail, end + UP * rail, out)
    low = min(start[2], end[2])
    inner, outer = -out * THICK, out * 0.02
    mesh.solid([spot + side + UP * (height - spot[2]) for spot, top in ((start, start[2]), (end, end[2])) for side in (inner, outer) for height in (min(bottom, low) + 0.2, top + rail + (0.1 if rail else 0.0))])

    return rail > 0.0


def _coping(mesh: Mesh, start, end, out) -> None:
    count = max(1, round(np.linalg.norm(end - start) / 0.9)) if mesh.detail else 1
    shift = -out * (THICK * 0.5) + UP * 0.05

    for step in range(count):
        first, second = (start + (end - start) * (step + part) / count + shift for part in (0.01, 0.99))
        mesh.beam(first, second, THICK + 0.14, 0.13, mesh.tone(SLABS[2], 0.09), key="stone", bevel=0.035)


def bakers_steps(mesh: Mesh) -> None:
    """The straight stair from the bakery to the square, with two landings."""
    (left, right), (south, north), (low, high) = plan.STAIRS["x"], plan.STAIRS["y"], plan.STAIRS["z"]
    count = 76
    run, rise = (north - south) / count, (high - low) / count

    for step in range(count):
        y, top = south + run * step, low + rise * (step + 1)
        split = [left, left + (right - left) * mesh.random.uniform(0.35, 0.65), right] if mesh.detail else [left, right]

        for first, second in zip(split, split[1:]):
            mesh.block("paving", ((first + second) * 0.5, y + run * 0.5 + 0.03, top - 0.3), (second - first - 0.012, run + 0.06, 0.6), mesh.tone(mesh.random.choice(SLABS), 0.1), 0.03)

    walk = np.array([[(x, y, z) for x in (left, right)] for y, z in ((south - 0.1, low), (north, high))])
    collide(mesh, "Steps", walk)


def tufts(mesh: Mesh) -> None:
    """Grass and little flowers in the corners: along the foot of walls and on the lawns."""
    if not mesh.detail:
        return

    for name, (polygon, level, paving) in plan.terraces().items():
        xs, ys = [point[0] for point in polygon], [point[1] for point in polygon]
        amount = 90 if paving == "lawn" else 0

        for _ in range(amount):
            x, y = mesh.random.uniform(min(xs), max(xs)), mesh.random.uniform(min(ys), max(ys))

            if plan.inside(polygon, x, y)[0] and plan.street_at(x, y)[0][0] > plan.EDGE + 0.5:
                size = mesh.random.uniform(0.12, 0.3)
                mesh.leaves((x, y, level + size * 0.4), (size, size, size), 14, GREENS, 0.16, 1.4)

                if mesh.random.random() < 0.4:
                    mesh.leaves((x, y, level + size), (size, size, size * 0.6), 7, [mesh.random.choice(FLOWERS)], 0.09)
