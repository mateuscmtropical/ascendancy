"""The houses of Glasshaven's first street, each with its own silhouette. Local axes: front along x at y = 0, facing -y."""

import math

import numpy as np

import haven_house as h
from haven_house import FLOWERS, GREENS, IRON, PALE_TIMBER, PLASTER, SHUTTER, STONE, TILES, TIMBER, UP, Wall, srgb
from haven_mesh import Mesh, unit


def four_walls(mesh: Mesh, low: tuple, high: tuple, z: float, tops: list, openings: list, bottom: float = 0.0) -> list:
    """Front, right, back and left faces of a box, each seen from outside. tops and openings in the same order."""
    wide, deep = high[0] - low[0], high[1] - low[1]
    spots = [((low[0], low[1], z), (1, 0, 0), wide), ((high[0], low[1], z), (0, 1, 0), deep), ((high[0], high[1], z), (-1, 0, 0), wide), ((low[0], high[1], z), (0, -1, 0), deep)]

    return [Wall(mesh, origin, along, length, top, holes, bottom) for (origin, along, length), top, holes in zip(spots, tops, openings)]


def fill_holes(wall: Wall, shutter=None, boxes=(), depth: float = 0.16, stone: bool = True, plaster=None) -> None:
    """Windows of one face, with what hangs on them. boxes: which ones carry flowers."""
    for number, opening in enumerate(wall.openings):
        if opening.get("kind", "window") != "window":
            continue

        wall.reveal(opening, depth, "stone" if stone else "plaster", STONE[1] if stone else plaster * 0.8, 0.05 if stone else 0.0)
        wall.window(opening, depth, panes=opening.get("panes", (2, 3)))

        if shutter is not None and not opening["arch"]:
            wall.shutters(opening, shutter)

        if number in boxes:
            wall.flower_box(opening)
        elif stone:
            wall.sill(opening)
        else:
            wall.sill(opening, "wood", TIMBER)


def bays(length: float, count: int) -> list:
    return [0.1 + (length - 0.2) * step / count for step in range(count + 1)]


def half_timber(wall: Wall, low: float, high: float, posts: list, rail: float, style: str = "cross", extra: tuple = ()) -> None:
    """Posts, sill, rail and head of one storey, with braces in the closed bays."""
    braces = []

    for left, right in zip(posts, posts[1:]):
        if any(left - 0.05 < hole["at"] < right + 0.05 and hole["z"] < high for hole in wall.openings):
            has_door = any(left - 0.05 < hole["at"] < right + 0.05 and hole["z"] < rail - 0.4 for hole in wall.openings)

            if low + 0.25 < rail and not has_door:
                braces.append((left, low, (left + right) * 0.5, rail) if style == "fan" else ((left + right) * 0.5, low, (left + right) * 0.5, rail))
            continue

        if style == "cross":
            braces += [(left, low, right, high), (right, low, left, high)]
        elif style == "fan":
            braces.append((left, low, right, high) if (left + right) * 0.5 < wall.length * 0.5 else (right, low, left, high))
        else:
            middle = (left + right) * 0.5
            braces += [(left, rail, middle, high), (right, rail, middle, high)]

    wall.frame(posts, [low + 0.08, rail, high - 0.08, *extra], braces)


def jetty(mesh: Mesh, left: float, right: float, front: float, back: float, z: float) -> None:
    """Joist ends and curved brackets under a storey that hangs from y = back out to y = front."""
    count = max(2, round((right - left) / 0.62))
    mesh.polygon("wood", [(left, front, z), (left, back, z), (right, back, z), (right, front, z)], TIMBER * 0.7)
    way = 1.0 if back > front else -1.0

    if not mesh.detail:
        return

    for step in range(count + 1):
        x = left + 0.1 + (right - left - 0.2) * step / count
        mesh.beam((x, front - 0.07 * way, z - 0.08), (x, back + 0.1 * way, z - 0.08), 0.13, 0.16, mesh.tone(TIMBER), bevel=0.02)

    for step in range(0, count + 1, 3):
        x = left + 0.1 + (right - left - 0.2) * step / count
        spots = [(x, back + (front - back) * 0.86 * (1 - math.cos(angle)), z - 0.95 + 0.8 * math.sin(angle)) for angle in np.linspace(0, math.pi / 2, 5)]

        for first, second in zip(spots, spots[1:]):
            mesh.beam(first, second, 0.14, 0.15, mesh.tone(TIMBER), (0, -way, 0.3), bevel=0.025)


def steps(mesh: Mesh, x: float, wide: float, count: int, high: float, front: float = 0.0, run: float = 0.34) -> None:
    """Stone steps up to a door whose sill is at `high` over the ground at 0."""
    for step in range(count):
        top = high * (count - step) / count
        mesh.block("stone", (x, front - run * (step + 0.5), top * 0.5 - 0.2), (wide + 0.12 * step, run + 0.02, top + 0.4), mesh.tone(STONE[2], 0.07), 0.035)

    mesh.solid([(x - wide / 2, front, -0.3), (x + wide / 2, front, -0.3), (x - wide / 2, front, high), (x + wide / 2, front, high), (x - wide / 2, front - run * count, -0.3), (x + wide / 2, front - run * count, -0.3)])


def hanging_sign(mesh: Mesh, wall: Wall, u: float, z: float, paint) -> None:
    """Iron arm with a board; paint(mesh, middle, along) draws the trade on both faces."""
    mesh.beam(wall.at(u, z, 0.0), wall.at(u, z, 1.15), 0.05, 0.05, IRON, key="iron", bevel=0.012)
    curl = [wall.at(u, z - 0.5 + 0.5 * math.sin(angle), 0.02 + 0.6 * (1 - math.cos(angle))) for angle in np.linspace(0, math.pi / 2, 7)]
    mesh.tube("iron", curl, 0.018, IRON, 5)

    for away in (0.4, 1.0):
        mesh.tube("iron", [wall.at(u, z - 0.02, away), wall.at(u, z - 0.2, away)], 0.012, IRON, 4)

    middle = wall.at(u, z - 0.55, 0.7)
    mesh.block("wood", middle, (0.82, 0.68, 0.06), mesh.tone(PALE_TIMBER), 0.03, [wall.out, UP, np.cross(wall.out, UP)])

    for side in (-1.0, 1.0):
        paint(mesh, middle + wall.along * side * 0.045, wall.out * side, wall.along * side)


def paint_bread(mesh: Mesh, middle, across, out) -> None:
    for spot, turn in ((-0.16, 0.4), (0.02, 0.4), (0.2, 0.4)):
        along = unit(across * math.cos(turn + 0.6) + UP * math.sin(turn + 0.6))
        mesh.block("cloth", middle + across * spot, (0.42, 0.13, 0.06), srgb("E2A34A"), 0.03, [along, np.cross(out, along), out])


def paint_flask(mesh: Mesh, middle, across, out) -> None:
    turn = np.array([across, UP, out])

    for size, spot, color in (((0.26, 0.26, 0.05), -0.08, "4FB3C8"), ((0.1, 0.22, 0.05), 0.14, "9ADBE4"), ((0.16, 0.05, 0.06), 0.25, "D8B26A")):
        mesh.block("color_glass" if spot < 0.2 else "cloth", middle + UP * spot, size, srgb(color), 0.03, turn)


# ---------- the jettied house on the bend ----------

def jettied(mesh: Mesh) -> dict:
    """Three storeys, each hanging further over the street, gable to the front (7 x 8 m)."""
    wide, deep, stone_top, floor = 7.0, 8.0, 3.1, 2.75
    half = wide * 0.5
    plaster, colors = PLASTER["ochre"], TILES["clay"]
    door = {"at": 1.35, "z": 0.0, "w": 1.25, "h": 1.75, "arch": 0.5, "kind": "door"}
    ground = four_walls(
        mesh, (-half, 0.0), (half, deep), 0.0, [stone_top] * 4,
        [
            [door, {"at": 3.75, "z": 0.95, "w": 1.0, "h": 1.0, "arch": 0.4}, {"at": 5.65, "z": 0.95, "w": 1.0, "h": 1.0, "arch": 0.4}],
            [{"at": 2.2, "z": 1.1, "w": 0.8, "h": 1.0}, {"at": 5.6, "z": 1.1, "w": 0.8, "h": 1.0}],
            [], [{"at": 4.0, "z": 1.1, "w": 0.8, "h": 1.0}],
        ], -0.6,
    )

    for wall in ground:
        wall.stones(rise=0.05)

        for opening in wall.openings:
            wall.surround(opening)

        fill_holes(wall)

    for x in (-half, half):
        for y in (0.0, deep):
            mesh_corner(mesh, x, y, -0.6, stone_top, (0.0 if x < 0 else 1.0, 0.0 if y == 0.0 else 1.0))

    ground[0].reveal(door, 0.24, "stone", STONE[1])
    ground[0].door(door, SHUTTER["green"], 0.2)
    lamps = [h.bracket_lamp(mesh, ground[0], 2.35, 2.55)]
    reach = 0.0

    for storey in range(2):
        low = stone_top + storey * floor
        before, reach = reach, reach - 0.62
        spread = 0.14 * (storey + 1)
        jetty(mesh, -half - spread, half + spread, reach, before, low)
        box = ((-half - spread, reach), (half + spread, deep + spread))
        length, side = box[1][0] - box[0][0], box[1][1] - box[0][1]
        front = [{"at": length * share, "z": 0.85, "w": 0.95, "h": 1.2} for share in (0.26, 0.5, 0.74)]
        flank = [{"at": side * share, "z": 0.9, "w": 0.85, "h": 1.1} for share in ((0.3, 0.7) if storey else (0.5,))]
        gable = [(0.0, floor), (length * 0.5, floor + length * 0.66), (length, floor)]
        attic = [{"at": length * 0.5, "z": floor + 0.75, "w": 0.95, "h": 1.15}] if storey else []
        tops = [gable if storey else floor, floor, gable if storey else floor, floor]
        walls = four_walls(mesh, *box, low, tops, [front + attic, flank, [{"at": length * 0.5, "z": 0.9, "w": 0.9, "h": 1.1}], flank])

        for number, wall in enumerate(walls):
            wall.plane("plaster", plaster)
            fill_holes(wall, SHUTTER["green"] if number == 0 and not storey else None, (0, 1, 2) if number == 0 and storey else (), 0.1, False, plaster)
            half_timber(wall, 0.0, floor, bays(wall.length, 6 if number % 2 == 0 else 6), 0.82, ("fan", "cross")[storey])

            if storey and number % 2 == 0:
                rails = [floor + 0.62, floor + 2.0, floor + 3.0]
                wall.frame([length * share for share in (0.2, 0.335, 0.5, 0.665, 0.8)], rails, [(length * 0.2, floor, length * 0.335, floor + 0.62), (length * 0.8, floor, length * 0.665, floor + 0.62), (length * 0.335, floor + 2.0, length * 0.5, floor + 3.0), (length * 0.665, floor + 2.0, length * 0.5, floor + 3.0)])

    eave = stone_top + 2 * floor
    h.gable_roof(mesh, (0.0, (deep + 0.28 + reach) * 0.5), (0, 1), deep + 0.28 - reach, wide + 0.56, eave, (wide + 0.56) * 0.66, colors, 0.45, 0.5, 0.12)
    smoke = h.chimney(mesh, 1.9, 5.4, eave, eave + 5.0)
    h.vine(mesh, ground[1], 6.6, -0.3, 5.0, 1.6, 320)
    mesh.solid_box((-half, 0.0, -0.6), (half, deep, stone_top))
    mesh.solid_box((-half - 0.28, reach, stone_top), (half + 0.28, deep + 0.28, eave))
    mesh.solid([(-half - 0.6, reach - 0.4, eave), (half + 0.6, reach - 0.4, eave), (-half - 0.6, deep + 0.6, eave), (half + 0.6, deep + 0.6, eave), (0, reach - 0.4, eave + 5.0), (0, deep + 0.6, eave + 5.0)])

    return {"lamps": lamps, "smoke": [smoke]}


def mesh_corner(mesh: Mesh, x: float, y: float, low: float, high: float, side: tuple, size: float = 0.3, colors=STONE) -> None:
    """Quoins at a corner; side: 0 or 1 for each axis, 0 where the wall lies toward larger values."""
    if not mesh.detail:
        return

    z, turn = low, 0

    while z < high - 0.12:
        tall = min(0.36, high - z)
        long = (size * 1.75, size) if turn % 2 else (size, size * 1.75)
        middle = [spot + (long[axis] * 0.5 - 0.075) * (1.0 if side[axis] == 0.0 else -1.0) for axis, spot in enumerate((x, y))]
        mesh.block("stone", (*middle, z + tall * 0.5), (long[0], long[1], tall - 0.02), mesh.tone(colors[(turn * 2) % len(colors)] * 1.04, 0.06), 0.03)
        z += tall
        turn += 1
