"""The named buildings of the first street: the bakery that closes the view from the gate, the tower house whose outside
stair is the high road, the house the street runs under, and the plain houses, each from its own list of parts."""

import math

import numpy as np

import haven_house as h
from haven_buildings import bays, fill_holes, four_walls, half_timber, hanging_sign, jetty, mesh_corner, paint_bread, steps
from haven_house import GREENS, IRON, PALE_TIMBER, PLASTER, SHUTTER, STONE, TILES, TIMBER, UP, Wall, srgb
from haven_mesh import Mesh, unit


def stone_storey(mesh: Mesh, low: tuple, high: tuple, top: float, openings: list, door_color=None, bottom: float = -0.6, colors=STONE, lamp_at: float = None) -> tuple:
    """Ground floor: coursed walls, dressed holes, quoins, the door. Returns (walls, lamps)."""
    walls = four_walls(mesh, low, high, 0.0, [top] * 4, openings, bottom)
    lamps = []

    for wall in walls:
        wall.stones(colors)

        for opening in wall.openings:
            wall.surround(opening)

            if opening.get("kind") == "door":
                wall.reveal(opening, 0.24, "stone", STONE[1])
                wall.door(opening, door_color)

        fill_holes(wall)

    for x, side_x in ((low[0], 0.0), (high[0], 1.0)):
        for y, side_y in ((low[1], 0.0), (high[1], 1.0)):
            mesh_corner(mesh, x, y, bottom, top, (side_x, side_y))

    if lamp_at is not None:
        lamps.append(h.bracket_lamp(mesh, walls[0], lamp_at, 2.6))

    mesh.solid_box((*low, bottom), (*high, top))

    return walls, lamps


def windows(length: float, shares: tuple, z: float = 0.88, w: float = 0.92, tall: float = 1.15) -> list:
    return [{"at": length * share, "z": z, "w": w, "h": tall} for share in shares]


def gable_top(length: float, storey: float, rise: float, hip: float = 0.0) -> list:
    if hip:
        cut = length * 0.5 * (1.0 - hip)

        return [(0.0, storey), (cut, storey + rise * (1.0 - hip)), (length - cut, storey + rise * (1.0 - hip)), (length, storey)]

    return [(0.0, storey), (length * 0.5, storey + rise), (length, storey)]


def town_house(mesh: Mesh, spec: dict) -> dict:
    """A plain house. spec: wide, deep, stone (height), storeys (list of heights), out (how far each hangs forward), ridge
    ('front': gable to the street, 'side': eave to the street), pitch, hip, plaster, tiles, shutter, brace, windows (shares
    of the front per storey), door (share), door_color, lamp, chimney (x, y, over the eave), dormers (x list), boxes
    (storeys with flowers), oriel (storey, share), vine (wall, share, height, width), bays."""
    wide, deep, stone_top = spec["wide"], spec["deep"], spec["stone"]
    half, plaster = wide * 0.5, PLASTER[spec["plaster"]]
    shutter = SHUTTER.get(spec.get("shutter"))
    door = {"at": wide * spec["door"], "z": 0.0, "w": 1.15, "h": 1.7, "arch": 0.5, "kind": "door"}
    low_windows = [{"at": wide * share, "z": 0.95, "w": 0.9, "h": 1.05, "arch": spec.get("low_arch", 0.35)} for share in spec.get("low", ())]
    flank = [{"at": deep * share, "z": 1.05, "w": 0.75, "h": 0.95} for share in (0.35, 0.72)]
    walls, lamps = stone_storey(mesh, (-half, 0.0), (half, deep), stone_top, [[door, *low_windows], flank, [], flank], SHUTTER[spec["door_color"]], lamp_at=wide * spec["lamp"])
    pitch, is_gabled = spec.get("pitch", 0.62), spec["ridge"] == "front"
    level, reach, upper = stone_top, 0.0, walls

    for number, tall in enumerate(spec["storeys"]):
        is_top = number == len(spec["storeys"]) - 1
        before, reach = reach, reach - spec["out"]

        if spec["out"] > 0.05:
            jetty(mesh, -half - 0.06, half + 0.06, reach, before, level)

        low, high = (-half - 0.06, reach), (half + 0.06, deep + 0.06)
        length, side = high[0] - low[0], high[1] - low[1]
        hip = spec.get("hip", 0.0)
        end_rise = (length if is_gabled else side) * pitch
        front, across = windows(length, spec["windows"][number]), windows(side, (0.32, 0.72)) if tall > 2.0 else windows(side, (0.5,), 0.75)
        attic = [{"at": (length if is_gabled else side) * 0.5, "z": tall + 0.7, "w": 0.85, "h": 1.0}] if is_top and end_rise > 2.4 and not hip else []
        gable = gable_top(length if is_gabled else side, tall, end_rise, hip) if is_top else tall
        tops = [gable, tall, gable, tall] if is_gabled else [tall, gable, tall, gable]
        holes = [front + (attic if is_gabled else []), across + ([] if is_gabled else attic), windows(length, (0.5,)) if tall > 2.0 else [], across + ([] if is_gabled else attic)]
        upper = four_walls(mesh, low, high, level, tops, holes)

        for index, wall in enumerate(upper):
            wall.plane("plaster", plaster)
            boxes = tuple(range(len(front))) if index == 0 and number in spec.get("boxes", ()) else ()
            fill_holes(wall, shutter if index in (0, 1, 3) and number == 0 else None, boxes, 0.1, False, plaster)
            half_timber(wall, 0.0, tall, bays(wall.length, spec.get("bays", 5) if index % 2 == 0 else max(4, round(side / 1.4))), 0.84, spec["brace"][number % len(spec["brace"])])

            if wall.top_at(wall.length * 0.5) > tall + 0.5:
                _gable_frame(wall, tall, end_rise * (1.0 - hip * 0.5))

        mesh.solid_box((*low, level), (*high, level + tall))
        level += tall

    middle = (0.0, (deep + 0.06 + reach) * 0.5)
    ridge, span = ((0, 1), wide + 0.12) if is_gabled else ((1, 0), deep + 0.06 - reach)
    length = deep + 0.06 - reach if is_gabled else wide + 0.12
    rise = span * pitch
    colors = TILES[spec["tiles"]]
    h.gable_roof(mesh, middle, ridge, length, span, level, rise, colors, 0.5, 0.45, spec.get("sag", 0.12), spec.get("hip", 0.0))
    _roof_solid(mesh, middle, ridge, length, span, level, rise)
    found = {"lamps": lamps, "smoke": []}

    if "chimney" in spec:
        x, y, over = spec["chimney"]
        found["smoke"].append(h.chimney(mesh, x, y, level - 0.4, level + over, spec.get("stack", (0.85, 0.7)), spec.get("taper", 0.0)))

    for x in spec.get("dormers", ()):
        front = reach + 0.35
        h.dormer(mesh, x, front, level + 0.35 + 0.35 * pitch, 1.75, 1.45, 2.9, plaster, colors)

    if "oriel" in spec:
        _oriel(mesh, spec["oriel"], wide, stone_top, spec, plaster, colors)

    if "vine" in spec:
        wall, share, tall, spread = spec["vine"]
        h.vine(mesh, walls[wall], walls[wall].length * share, -0.3, tall, spread, spec.get("leaves", 300), spec.get("blooms"))

    if "sign" in spec:
        hanging_sign(mesh, walls[0], wide * spec["sign"][0], 2.95, spec["sign"][1])

    return found


def _gable_frame(wall: Wall, tall: float, rise: float) -> None:
    """Collar beams and struts of a gable, thinning to the peak."""
    middle, half = wall.length * 0.5, wall.length * 0.5
    rails = [tall + rise * share for share in (0.26, 0.62)]
    posts = [middle - half * 0.42, middle, middle + half * 0.42]
    wall.frame(posts, rails, [(middle - half * 0.42, tall, middle - half * 0.68, tall + rise * 0.26), (middle + half * 0.42, tall, middle + half * 0.68, tall + rise * 0.26)], 0.18)


def _roof_solid(mesh: Mesh, middle: tuple, ridge: tuple, length: float, span: float, eave: float, rise: float) -> None:
    along = np.array([*ridge, 0.0])
    side, center = np.cross(along, UP), np.array([*middle, 0.0])
    foot = [center + along * a * (length * 0.5 + 0.3) + side * b * (span * 0.5 + 0.4) + UP * (eave - 0.2) for a in (-1, 1) for b in (-1, 1)]
    mesh.solid([*foot, *(center + along * a * (length * 0.5 + 0.3) + UP * (eave + rise) for a in (-1, 1))])


def _oriel(mesh: Mesh, oriel: tuple, wide: float, base: float, spec: dict, plaster, colors: list) -> None:
    """A window bay hung on the front, with its own little roof; oriel: (share of the front, height over the ground, tall)."""
    share, low, tall = oriel
    x, front, half, deep = wide * (share - 0.5), -spec["out"] - 0.8, 0.95, 0.85
    walls = four_walls(mesh, (x - half, front), (x + half, front + deep), low, [tall] * 4, [windows(half * 2, (0.28, 0.72), 0.8, 0.62, 1.2), windows(deep, (0.5,), 0.8, 0.5, 1.2), [], windows(deep, (0.5,), 0.8, 0.5, 1.2)])

    for number, wall in enumerate(walls):
        if number != 2:
            wall.plane("plaster", plaster * np.array([0.97, 0.9, 0.8]))
            fill_holes(wall, None, (), 0.07, False, plaster)
            wall.frame([0.07, wall.length * 0.5, wall.length - 0.07] if number == 0 else [0.07, wall.length - 0.07], [0.08, 0.7, tall - 0.08], (), 0.14)

    for step in range(4):
        size = 1.0 - step * 0.24
        mesh.block("wood", (x, front + deep - deep * size * 0.5 + 0.02, low - 0.1 - step * 0.2), (half * 2 * size, deep * size, 0.21), mesh.tone(TIMBER), 0.05)

    h.gable_roof(mesh, (x, front + deep * 0.5 + 0.25), (0, 1), deep + 0.5, half * 2, low + tall, 1.0, colors, 0.24, 0.24, 0.0, flare=0.05)
    mesh.solid_box((x - half, front, low - 0.6), (x + half, front + deep, low + tall))


# ---------- the bakery ----------

def bakery(mesh: Mesh) -> dict:
    """Gable to the gate, broad tapering chimney, an open shop front with the oven glowing behind the counter (10 x 8 m)."""
    half, deep, stone_top, floor = 5.0, 8.0, 3.3, 2.7
    shop = {"at": 3.35, "z": 0.0, "w": 3.5, "h": 1.75, "arch": 1.0, "kind": "shop"}
    door = {"at": 7.75, "z": 0.0, "w": 1.2, "h": 1.75, "arch": 0.5, "kind": "door"}
    flank = [{"at": 2.4, "z": 1.05, "w": 0.8, "h": 1.0}, {"at": 5.4, "z": 1.05, "w": 0.8, "h": 1.0}]
    walls = four_walls(mesh, (-half, 0.0), (half, deep), 0.0, [stone_top] * 4, [[shop, door], flank, [], flank], -0.6)

    for number, wall in enumerate(walls):
        wall.stones()

        for opening in wall.openings:
            wall.surround(opening, size=0.3 if opening is shop else 0.24)

        fill_holes(wall)
        thick = 0.32
        inner = Wall(mesh, wall.at(wall.length, 0.0, -thick), -wall.along, wall.length, stone_top, [{**opening, "at": wall.length - opening["at"]} for opening in wall.openings])
        inner.plane("plaster", PLASTER["cream"])

    for x, side_x in ((-half, 0.0), (half, 1.0)):
        for y, side_y in ((0.0, 0.0), (deep, 1.0)):
            mesh_corner(mesh, x, y, -0.6, stone_top, (side_x, side_y))

    walls[0].reveal(walls[0].openings[0], 0.34, "stone", STONE[1])
    walls[0].reveal(walls[0].openings[1], 0.34, "stone", STONE[1])
    _open_door(mesh, walls[0], walls[0].openings[1], SHUTTER["red"])
    lamps = [h.bracket_lamp(mesh, walls[0], 6.0, 2.85), mesh.world((0.0, 3.6, 2.5))]
    _bakery_room(mesh, half, deep, stone_top)
    hanging_sign(mesh, walls[0], 9.35, 3.05, paint_bread)
    _awning(mesh, (-half + 1.35, -0.05), (-half + 5.35, -0.05), 3.05, 1.5)
    reach = -0.55
    jetty(mesh, -half - 0.1, half + 0.1, reach, 0.0, stone_top)
    low, high = (-half - 0.1, reach), (half + 0.1, deep + 0.1)
    length, side = high[0] - low[0], high[1] - low[1]
    rise = length * 0.6
    holes = [windows(length, (0.17, 0.39, 0.61, 0.83)) + [{"at": length * 0.36, "z": floor + 0.75, "w": 0.95, "h": 1.2}, {"at": length * 0.64, "z": floor + 0.75, "w": 0.95, "h": 1.2}, {"at": length * 0.5, "z": floor + 3.15, "w": 0.75, "h": 0.6, "arch": 0.37}], windows(side, (0.25, 0.5, 0.75)), windows(length, (0.3, 0.7)), windows(side, (0.25, 0.75))]
    upper = four_walls(mesh, low, high, stone_top, [gable_top(length, floor, rise), floor, gable_top(length, floor, rise), floor], holes)

    for number, wall in enumerate(upper):
        wall.plane("plaster", PLASTER["cream"])
        fill_holes(wall, SHUTTER["blue"] if number == 0 else None, (4, 5) if number == 0 else ((0, 2) if number == 1 else ()), 0.1, False, PLASTER["cream"])
        half_timber(wall, 0.0, floor, bays(wall.length, 9 if number % 2 == 0 else 6), 0.84, "arch")

        if number % 2 == 0:
            wall.frame([length * share for share in (0.12, 0.265, 0.455, 0.545, 0.735, 0.88)], [floor + 0.66, floor + 2.15, floor + 2.95, floor + 4.3], [(length * 0.265, floor + 2.15, length * 0.455, floor + 2.95), (length * 0.735, floor + 2.15, length * 0.545, floor + 2.95), (length * 0.12, floor + 0.66, length * 0.265, floor + 2.15), (length * 0.88, floor + 0.66, length * 0.735, floor + 2.15)])

    eave = stone_top + floor
    h.gable_roof(mesh, (0.0, (high[1] + low[1]) * 0.5), (0, 1), side, length, eave, rise, TILES["clay"], 0.55, 0.55, 0.16)
    smoke = _bread_chimney(mesh, half + 0.75, 4.6, eave + 5.6)
    h.vine(mesh, walls[3], 4.0, -0.3, 6.5, 2.2, 420, h.FLOWERS[:1])
    mesh.solid_box((*low, stone_top), (*high, eave))
    _roof_solid(mesh, (0.0, (high[1] + low[1]) * 0.5), (0, 1), side, length, eave, rise)

    for wall in walls[1:]:
        ends = [wall.at(u, z, away) for u in (0.0, wall.length) for z in (-0.6, stone_top) for away in (0.0, -0.34)]
        mesh.solid(ends)

    for first, last, bottom in ((0.0, 1.6, -0.6), (5.1, 7.15, -0.6), (8.35, 10.0, -0.6), (0.0, 10.0, 2.6)):
        mesh.solid([walls[0].at(u, z, away) for u in (first, last) for z in (bottom, stone_top) for away in (0.0, -0.34)])

    return {"lamps": lamps, "smoke": [smoke], "fires": [mesh.world((2.7, 5.9, 1.2))]}


def _open_door(mesh: Mesh, wall: Wall, opening: dict, color) -> None:
    """The leaf folded back against the wall, for who walks in."""
    hinge = wall.at(opening["at"] + opening["w"] * 0.5, 0.0, 0.0)
    across = unit(wall.along * 0.96 + wall.out * 0.28)

    for board in range(5):
        middle = hinge + across * (0.12 + 0.235 * board) + wall.out * 0.08
        tall = opening["h"] + 0.42 * math.sin(math.pi * (board + 0.5) / 5)
        mesh.block("wood", middle + UP * tall * 0.5, (tall, 0.225, 0.07), mesh.tone(color, 0.1), 0.014, [UP, across, np.cross(UP, across)])

    for z in (0.35, 1.4):
        mesh.block("iron", hinge + across * 0.55 + UP * z + wall.out * 0.12, (1.0, 0.1, 0.07), IRON, 0.01, [across, np.cross(UP, across), UP])


def _bakery_room(mesh: Mesh, half: float, deep: float, top: float) -> None:
    """Oven, counter with loaves, flour sacks, shelves, a table."""
    floor = [(-half + 0.3, 0.0, 0.03), (half - 0.3, 0.0, 0.03), (half - 0.3, deep - 0.3, 0.03), (-half + 0.3, deep - 0.3, 0.03)]
    mesh.polygon("paving", floor, STONE[3])
    mesh.ground("Room", floor, [[0, 1, 2], [0, 2, 3]])
    mesh.polygon("wood", [(x, y, top - 0.03) for x, y, _z in floor[::-1]], TIMBER * 0.75)

    for x in np.arange(-half + 0.9, half - 0.5, 1.15):
        mesh.beam((x, 0.3, top - 0.16), (x, deep - 0.3, top - 0.16), 0.2, 0.24, mesh.tone(TIMBER), bevel=0.03)

    oven = Wall(mesh, (0.9, deep - 1.9, 0.0), (1, 0, 0), 3.6, 2.6, [{"at": 1.8, "z": 0.95, "w": 1.15, "h": 0.12, "arch": 0.5}])
    oven.stones([srgb(tone) for tone in ("B8705A", "A9634F", "C58268")], 0.2, (0.3, 0.5), 0.035)
    oven.head(oven.openings[0], STONE, 0.2, 0.09)
    oven.reveal(oven.openings[0], 0.4, "stone", srgb("5A3A30"))
    mesh.polygon("ember", [oven.at(u, z, -0.38) for u, z in oven.outline(oven.openings[0])][::-1], srgb("FF8A32"))
    left = Wall(mesh, (0.9, deep - 0.3, 0.0), (0, -1, 0), 1.6, 2.6)
    left.stones([srgb("B8705A"), srgb("A9634F")], 0.2, (0.3, 0.5), 0.035)
    mesh.block("stone", (2.7, deep - 2.05, 0.84), (1.6, 0.4, 0.12), STONE[2], 0.03)
    mesh.solid_box((0.9, deep - 1.95, 0.0), (4.6, deep, 2.6))
    counter = np.array([-1.65, 1.25, 0.0])
    mesh.block("wood", counter + UP * 0.95, (3.3, 0.8, 0.1), mesh.tone(PALE_TIMBER), 0.03)

    for board in range(9):
        mesh.block("wood", counter + np.array([-1.4 + 0.35 * board, -0.28, 0.45]), (0.9, 0.33, 0.06), mesh.tone(SHUTTER["blue"], 0.1), 0.012, [UP, (1, 0, 0), (0, -1, 0)])

    mesh.solid_box((-3.3, 0.85, 0.0), (0.0, 1.65, 1.0))

    for number in range(15 if mesh.detail else 4):
        spot = counter + np.array([-1.4 + 0.2 * number, mesh.random.uniform(-0.22, 0.22), 1.07])
        crust = mesh.tone(mesh.random.choice([srgb("D9963F"), srgb("C47F32"), srgb("E8B25E")]), 0.1)
        mesh.lathe("cloth", spot, [(0.0, -0.07), (0.1, -0.05), (0.125, 0.0), (0.09, 0.07), (0.0, 0.09)], 9, crust, squash=mesh.random.choice((1.0, 1.7)))

    for z in (1.2, 1.75, 2.3):
        mesh.block("wood", (-2.6, deep - 0.55, z), (3.6, 0.45, 0.06), mesh.tone(PALE_TIMBER), 0.015)

        for spot in np.arange(-4.2, -1.0, 0.36) if mesh.detail else ():
            mesh.lathe("cloth", (spot, deep - 0.55, z + 0.1), [(0.0, -0.07), (0.12, -0.05), (0.15, 0.0), (0.1, 0.08), (0.0, 0.1)], 9, mesh.tone(srgb("CC8838"), 0.14))

    for spot in ((-4.2, 4.4), (-4.1, 5.1), (-3.6, 4.8)):
        mesh.lathe("cloth", (*spot, 0.03), [(0.0, 0.0), (0.33, 0.03), (0.37, 0.3), (0.3, 0.62), (0.12, 0.74), (0.17, 0.86)], 10, mesh.tone(srgb("E6D9BC"), 0.06))


def _awning(mesh: Mesh, start: tuple, end: tuple, z: float, reach: float) -> None:
    """Striped cloth over the shop front, on two poles."""
    stripes = 9
    x0, x1 = start[0], end[0]

    for stripe in range(stripes):
        left, right = (x0 + (x1 - x0) * part / stripes for part in (stripe, stripe + 1))
        grid = np.array([[(x, start[1] - reach * v, z - 0.75 * v - 0.12 * math.sin(math.pi * v)) for x in (left, right)] for v in np.linspace(0, 1, 6)] + [[(x, start[1] - reach - 0.02, z - 1.02) for x in (left, right)]])
        mesh.sheet("cloth", grid, srgb("C8543F") if stripe % 2 == 0 else srgb("F3E8CF"), flip=True, both=True)

    for x in (x0 + 0.08, x1 - 0.08):
        mesh.beam((x, start[1] - reach + 0.05, 0.0), (x, start[1] - reach + 0.05, z - 0.8), 0.08, 0.08, mesh.tone(PALE_TIMBER), (0, 1, 0), bevel=0.015)

    mesh.beam((x0, start[1] - reach + 0.05, z - 0.8), (x1, start[1] - reach + 0.05, z - 0.8), 0.07, 0.07, mesh.tone(PALE_TIMBER), bevel=0.012)


def _bread_chimney(mesh: Mesh, x: float, y: float, high: float) -> np.ndarray:
    """The stack that names the house: wide as a room at the foot, narrowing in three steps up past the ridge."""
    levels = [(-0.6, 3.4, 2.6, 1.5), (3.4, 6.4, 2.0, 1.3), (6.4, high, 1.25, 1.1)]

    for low, top, wide, deep in levels:
        spots = [((x - deep / 2, y - wide / 2), (1, 0), deep), ((x + deep / 2, y - wide / 2), (0, 1), wide), ((x + deep / 2, y + wide / 2), (-1, 0), deep), ((x - deep / 2, y + wide / 2), (0, -1), wide)]

        for (ox, oy), (ax, ay), length in spots:
            Wall(mesh, (ox, oy, 0.0), (ax, ay, 0.0), length, top, bottom=low).stones(course=0.3, long=(0.35, 0.7))

        mesh.block("stone", (x, y, top + 0.05), (deep + 0.24, wide + 0.24, 0.2), mesh.tone(STONE[2]), 0.07)
        mesh.solid_box((x - deep / 2, y - wide / 2, low), (x + deep / 2, y + wide / 2, top))

    for way in (-0.32, 0.32):
        mesh.lathe("tile", (x, y + way, high + 0.14), [(0.2, 0.0), (0.16, 0.4), (0.2, 0.55), (0.13, 0.55), (0.12, 0.3)], 9, TILES["clay"][1])

    return mesh.world((x, y, high + 0.8))


# ---------- the tower house ----------

def tower_house(mesh: Mesh, base: float, deck: float, bridge_to: tuple) -> dict:
    """Tall and narrow, 6.4 m square, with a wooden stair round all four sides up to the aqueduct. The middle of the plan
    is the local origin; base and deck are heights over the gate, bridge_to the end of the bridge in local metres."""
    half, stone_top, climb = 3.2, 6.2, deck - base
    door = {"at": 4.7, "z": 0.0, "w": 1.15, "h": 1.7, "arch": 0.5, "kind": "door"}
    slit = lambda at, z: {"at": at, "z": z, "w": 0.55, "h": 0.9, "arch": 0.27}  # noqa: E731
    walls = four_walls(mesh, (-half, -half), (half, half), 0.0, [stone_top] * 4, [[slit(1.7, 4.2)], [door, slit(1.8, 1.3)], [slit(3.2, 1.4), slit(3.2, 5.0)], [slit(3.2, 1.6)]], -0.6)

    for wall in walls:
        wall.stones(course=0.34, long=(0.4, 0.9))

        for opening in wall.openings:
            wall.surround(opening, size=0.22)

        fill_holes(wall)

    walls[1].reveal(walls[1].openings[0], 0.24, "stone", STONE[1])
    walls[1].door(walls[1].openings[0], SHUTTER["plum"])
    lamps = [h.bracket_lamp(mesh, walls[1], 3.5, 2.7)]

    for x, side_x in ((-half, 0.0), (half, 1.0)):
        for y, side_y in ((-half, 0.0), (half, 1.0)):
            mesh_corner(mesh, x, y, -0.6, stone_top, (side_x, side_y), 0.36)

    level = stone_top

    for number, tall in enumerate((2.8, 2.8, 2.8, 2.9)):
        color = PLASTER["rose"] if number < 3 else PLASTER["cream"]
        grown = half + (0.35 if number == 3 else 0.0)
        holes = [windows(grown * 2, ((0.5,), (0.28, 0.72), (0.5,), (0.2, 0.5, 0.8))[number], w=0.85) for _ in range(4)]

        if number == 3:
            jetty_ring(mesh, half, grown, level)

        for index, wall in enumerate(four_walls(mesh, (-grown, -grown), (grown, grown), level, [tall] * 4, holes)):
            wall.plane("plaster", color)
            fill_holes(wall, SHUTTER["plum"] if number == 2 else None, (1,) if number == 3 else (), 0.1, False, color)
            half_timber(wall, 0.0, tall, bays(wall.length, 4), 0.84, ("cross", "fan", "arch", "cross")[number])

        level += tall

    _tower_roof(mesh, half + 0.35, level, 6.6)
    mesh.solid_box((-half, -half, -0.6), (half, half, level))
    _round_stair(mesh, half, climb, bridge_to)

    return {"lamps": [*lamps, h.lantern(mesh, (half + 1.95, -half - 1.75, climb + 2.35))]}


def jetty_ring(mesh: Mesh, inner: float, outer: float, z: float) -> None:
    ring = [(-outer, -outer), (outer, -outer), (outer, outer), (-outer, outer)]
    mesh.polygon("wood", [(x, y, z) for x, y in ring[::-1]], TIMBER * 0.7)

    for turn in range(4):
        angle = math.pi / 2 * turn
        out, along = np.array([math.sin(angle), -math.cos(angle), 0.0]), np.array([math.cos(angle), math.sin(angle), 0.0])

        for spot in np.linspace(-inner, inner, 9):
            mesh.beam(along * spot + out * (inner - 0.1) + UP * (z - 0.09), along * spot + out * (outer + 0.06) + UP * (z - 0.09), 0.13, 0.18, mesh.tone(TIMBER), bevel=0.02)


def _tower_roof(mesh: Mesh, half: float, eave: float, tall: float) -> None:
    """Four steep faces with a flared foot, a little lantern house on the point."""
    reach = half + 0.6

    for turn in range(4):
        angle = math.pi / 2 * turn
        out, along = np.array([math.sin(angle), -math.cos(angle), 0.0]), np.array([math.cos(angle), math.sin(angle), 0.0])
        climb = -out * reach + UP * (tall + 0.9)
        slope = h.Slope(out * reach + UP * (eave - 0.6), along, climb, float(np.linalg.norm(climb)), lambda share: -reach * (1 - share), lambda share: reach * (1 - share), 0.0, 0.45)
        slope.deck(mesh, np.mean(TILES["teal"], axis=0) * (0.45 if mesh.detail else 0.95), TIMBER)
        slope.tiles(mesh, TILES["teal"])
        slope.rafters(mesh, TIMBER, 0.7)
        corner = (out + along) * reach + UP * (eave - 0.5)
        h.ridge_tiles(mesh, corner, UP * (eave + tall + 0.35), TILES["teal"], 0.0, 0.13)

    mesh.lathe("iron", (0, 0, eave + tall + 0.1), [(0.2, 0.0), (0.1, 0.3), (0.05, 0.6), (0.05, 1.5), (0.0, 1.55)], 8, IRON * 1.4)
    mesh.lathe("color_glass", (0, 0, eave + tall + 1.0), [(0.0, -0.24), (0.17, -0.17), (0.24, 0.0), (0.17, 0.17), (0.0, 0.24)], 12, srgb("E0A03C"))


def _round_stair(mesh: Mesh, half: float, climb: float, bridge_to: tuple) -> None:
    """Four flights, one a side, from the south-east corner round by the west and back to it, then the bridge."""
    wide, middle = 1.25, half + 0.72
    corners = [(middle, -middle), (-middle, -middle), (-middle, middle), (middle, middle), (middle, -middle)]
    landing = 0.72

    for flight in range(4):
        (ax, ay), (bx, by) = corners[flight], corners[flight + 1]
        way = unit((bx - ax, by - ay, 0.0))
        out = np.cross(UP, way)
        out = out if out @ np.array([ax + bx, ay + by, 0.0]) > 0 else -out
        low, high = climb * flight / 4, climb * (flight + 1) / 4
        start, end = np.array([ax, ay, low]) + way * landing, np.array([bx, by, high]) - way * landing
        _flight(mesh, start, end, way, out, wide)
        _landing(mesh, np.array([bx, by, high]), flight, wide + 0.2, half)

    bridge(mesh, np.array([middle, -middle, climb]), np.array([*bridge_to, climb]), 1.3)


def _flight(mesh: Mesh, start, end, way, out, wide: float) -> None:
    count = 18
    rise, run = (end[2] - start[2]) / count, np.linalg.norm((end - start)[:2]) / count

    if not mesh.detail:
        mesh.beam(start, end, wide, 0.1, PALE_TIMBER)

    for step in range(count if mesh.detail else 0):
        middle = start + way * run * (step + 0.5) + UP * rise * (step + 1)
        mesh.block("wood", middle - UP * 0.03, (wide, run + 0.05, 0.07), mesh.tone(PALE_TIMBER, 0.12), 0.012, [out, way, np.cross(out, way)])

    for side in (-0.5, 0.5):
        shift = out * side * wide
        mesh.beam(start + shift - UP * 0.12, end + shift - UP * 0.1, 0.08, 0.3, mesh.tone(TIMBER), bevel=0.02)

    rail = out * wide * 0.5

    for step in range(0, count + 1, 3):
        foot = start + way * run * step + UP * rise * step + rail
        mesh.beam(foot, foot + UP * 1.0, 0.07, 0.07, mesh.tone(TIMBER), way, bevel=0.012)

    mesh.beam(start + rail + UP * 1.0, end + rail + UP * 1.0, 0.1, 0.08, mesh.tone(PALE_TIMBER), bevel=0.02)
    mesh.beam(start + rail + UP * 0.55, end + rail + UP * 0.55, 0.05, 0.05, mesh.tone(TIMBER), bevel=0.01)

    for share in (0.3, 0.75):
        top = start + (end - start) * share + rail - UP * 0.2
        mesh.beam(top - out * wide * 1.02 - UP * 1.0, top - out * 0.1, 0.12, 0.12, mesh.tone(TIMBER), way, bevel=0.02)

    corners = [start - out * wide / 2, start + out * wide / 2, end + out * wide / 2, end - out * wide / 2]
    normal = np.cross(np.subtract(corners[1], corners[0]), np.subtract(corners[3], corners[0]))
    corners = corners if normal[2] > 0 else corners[::-1]
    mesh.ground("WoodFloor", np.array(corners), [[0, 1, 2], [0, 2, 3]])
    mesh.solid([spot + rail + out * thick + UP * lift for spot in (start, end) for thick in (-0.03, 0.05) for lift in (0.0, 1.05)])


def _landing(mesh: Mesh, middle, flight: int, wide: float, half: float) -> None:
    for board in range(5):
        mesh.block("wood", middle + np.array([0.0, (board - 2) * wide / 5, -0.035]), (wide, wide / 5 - 0.012, 0.07), mesh.tone(PALE_TIMBER, 0.12), 0.012)

    mesh.block("wood", middle - UP * 0.17, (wide, wide, 0.18), TIMBER * 0.85, 0.02)
    ring = [middle + np.array([a, b, 0.0]) * wide * 0.5 for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    mesh.ground("WoodFloor", np.array(ring), [[0, 1, 2], [0, 2, 3]])
    out = unit((middle[0], middle[1], 0.0))
    post = middle + np.sign([middle[0], middle[1], 0.0]) * wide * 0.46
    mesh.beam((*post[:2], middle[2] - 3.4 if middle[2] > 4.0 else -0.5), post + UP * 1.05, 0.16, 0.16, mesh.tone(TIMBER), out, bevel=0.025)
    mesh.beam(middle * np.array([0.78, 0.78, 1.0]) - UP * 1.4, post - UP * 0.2, 0.14, 0.14, mesh.tone(TIMBER), bevel=0.02)

    if flight == 3:
        return

    x, y = np.sign(middle[:2])

    for a, b, along in ((0.0, y * wide * 0.46, (1.0, 0.0, 0.0)), (x * wide * 0.46, 0.0, (0.0, 1.0, 0.0))):
        spot = middle + np.array([a, b, 0.0])
        reach = np.array(along) * wide * 0.48
        mesh.beam(spot - reach + UP, spot + reach + UP, 0.1, 0.08, mesh.tone(PALE_TIMBER), bevel=0.02)
        mesh.beam(spot - reach + UP * 0.55, spot + reach + UP * 0.55, 0.05, 0.05, mesh.tone(TIMBER), bevel=0.01)
        mesh.solid([spot + reach * side + np.array([along[1], along[0], 0.0]) * thick + UP * lift for side in (-1, 1) for thick in (-0.04, 0.04) for lift in (0.0, 1.05)])


def bridge(mesh: Mesh, start, end, wide: float) -> None:
    """Planks on two beams that sag a little, rope rails."""
    length = np.linalg.norm(end - start)
    way = unit(end - start)
    across = np.cross(way, UP)
    count = round(length / 0.26)
    at = lambda share, side, lift: start + (end - start) * share + across * side + UP * (lift - 0.14 * math.sin(math.pi * share))  # noqa: E731

    for step in range(count):
        share = (step + 0.5) / count
        turn = mesh.random.uniform(-0.03, 0.03)
        along = unit(across + way * turn)
        mesh.block("wood", at(share, mesh.random.uniform(-0.05, 0.05), -0.035), (wide + mesh.random.uniform(-0.08, 0.12), 0.24, 0.06), mesh.tone(PALE_TIMBER, 0.16), 0.012, [along, np.cross(UP, along), UP])

    for side in (-0.42, 0.42):
        for first, second in zip(np.linspace(0, 1, 5), np.linspace(0, 1, 5)[1:]):
            mesh.beam(at(first, side * wide, -0.16), at(second, side * wide, -0.16), 0.12, 0.18, mesh.tone(TIMBER), bevel=0.02)

    for side in (-0.5, 0.5):
        for share in np.linspace(0.24, 0.88, 4):
            mesh.beam(at(share, side * wide, -0.1), at(share, side * wide, 1.0), 0.07, 0.07, mesh.tone(TIMBER), way, bevel=0.012)

        for lift in (0.55, 0.95):
            mesh.tube("cloth", [at(share, side * wide, lift - 0.07 * abs(math.sin(share * math.pi * 5))) for share in np.linspace(0.22, 0.98, 21)], 0.022, srgb("B79A62"), 5)

    grid = np.array([[at(share, side * wide, 0.0) for side in (-0.5, 0.5)] for share in np.linspace(-0.12, 1.12, 9)])
    grid[0, :, 2], grid[-1, :, 2] = start[2], end[2]
    points = grid.reshape(-1, 3)
    mesh.ground("WoodFloor", points, [triangle for row in range(8) for triangle in ((row * 2, row * 2 + 1, row * 2 + 3), (row * 2, row * 2 + 3, row * 2 + 2))])
    mesh.solid([at(share, side, lift) for share in (0.24, 0.9) for side in (0.52 * wide, 0.58 * wide) for lift in (0.0, 1.1)])
    mesh.solid([at(share, side, lift) for share in (0.24, 0.9) for side in (-0.58 * wide, -0.52 * wide) for lift in (0.0, 1.1)])


# ---------- the house over the street ----------

def arch_house(mesh: Mesh) -> dict:
    """The street runs through it: a vault between two stone legs, two timbered storeys over it, two dormers. The middle of
    the street at its front is the local origin (10 x 6.2 m)."""
    half, deep, top, floor = 5.0, 6.2, 5.3, 2.65
    vault = {"at": half, "z": -1.0, "w": 6.3, "h": 3.3, "arch": 2.25}

    for y, along in ((0.0, (1, 0, 0)), (deep, (-1, 0, 0))):
        face = Wall(mesh, (-half if along[0] > 0 else half, y, 0.0), along, half * 2, top, [vault], -4.8)
        face.stones(course=0.34, long=(0.45, 0.9))
        face.head(face.openings[0], [STONE[2], STONE[0]], 0.5, 0.14)
        _vault(mesh, face, deep * 0.5)

    for x, along in ((-half, (0, -1, 0)), (half, (0, 1, 0))):
        face = Wall(mesh, (x, deep if x < 0 else 0.0, 0.0), along, deep, top, [{"at": 3.2, "z": 1.7, "w": 0.75, "h": 1.0, "arch": 0.37}], -4.8)
        face.stones(course=0.34, long=(0.45, 0.9))
        face.surround(face.openings[0])
        fill_holes(face)
        mesh_corner(mesh, x, 0.0, -4.8, top, (0.0 if x < 0 else 1.0, 0.0), 0.36)
        mesh_corner(mesh, x, deep, -4.8, top, (0.0 if x < 0 else 1.0, 1.0), 0.36)
        inner, outer = sorted((math.copysign(3.15, x), x))
        mesh.solid_box((inner, 0.0, -4.8), (outer, deep, top))

    level, reach = top, 0.0

    for number in range(2):
        jetty(mesh, -half - 0.05, half + 0.05, reach - 0.5, reach, level)
        jetty(mesh, -half - 0.05, half + 0.05, deep - reach + 0.35, deep - reach, level)
        reach -= 0.5
        low, high = (-half - 0.05, reach), (half + 0.05, deep - reach * 0.7)
        length, side = high[0] - low[0], high[1] - low[1]
        rise = side * 0.56
        gable = gable_top(side, floor, rise) if number else floor
        holes = [windows(length, (0.14, 0.32, 0.5, 0.68, 0.86)), windows(side, (0.3, 0.7)), windows(length, (0.2, 0.5, 0.8)), windows(side, (0.3, 0.7))]

        for index, wall in enumerate(four_walls(mesh, low, high, level, [floor, gable, floor, gable], holes)):
            wall.plane("plaster", PLASTER["sky"] if number == 0 else PLASTER["white"])
            fill_holes(wall, SHUTTER["ochre"] if index % 2 == 0 and number == 0 else None, (0, 2, 4) if index == 0 and number == 1 else (), 0.1, False, PLASTER["white"])
            half_timber(wall, 0.0, floor, bays(wall.length, 10 if index % 2 == 0 else 5), 0.84, ("arch", "cross")[number])

            if number and index % 2 == 1:
                _gable_frame(wall, floor, rise)

        mesh.solid_box((*low, level), (*high, level + floor))
        level += floor

    middle = (0.0, (high[1] + low[1]) * 0.5)
    h.gable_roof(mesh, middle, (1, 0), length, side, level, rise, TILES["rust"], 0.5, 0.45, 0.2)
    _roof_solid(mesh, middle, (1, 0), length, side, level, rise)

    for x in (-2.7, 0.0, 2.7):
        h.dormer(mesh, x, low[1] + 0.45, level + 0.5, 1.7, 1.4, 2.7, PLASTER["white"], TILES["rust"])

    smoke = h.chimney(mesh, 3.6, deep * 0.5 + 1.2, level + 0.4, level + rise + 1.5)
    lamp = h.lantern(mesh, (0.0, 1.2, 4.35))
    mesh.tube("iron", [(0.0, 1.2, 4.3), (0.0, 1.2, 5.5)], 0.02, IRON, 5)
    front = Wall(mesh, (-half, 0.0, 0.0), (1, 0, 0), half * 2, top)
    lamps = [lamp, h.bracket_lamp(mesh, front, 1.25, 3.4), h.bracket_lamp(mesh, front, half * 2 - 1.25, 3.4)]
    h.vine(mesh, front, 9.2, -0.8, 6.5, 1.5, 300, h.FLOWERS[3:4])
    return {"lamps": lamps, "smoke": [smoke]}


def _vault(mesh: Mesh, face: Wall, depth: float) -> None:
    from haven_works import _soffit

    _soffit(mesh, face, face.openings[0], depth, STONE)


# ---------- things about ----------

def hay_cart(mesh: Mesh) -> None:
    """Two-wheeled cart heaped with hay: the soft end of the high road."""
    straw = [srgb(tone) for tone in ("E3C160", "D2AC4C", "EFD37C", "C79C40")]
    mesh.block("wood", (0, 0, 0.75), (3.0, 1.7, 0.12), TIMBER, 0.03)

    for side in (-1, 1):
        mesh.block("wood", (0, side * 0.86, 1.05), (3.0, 0.07, 0.55), mesh.tone(PALE_TIMBER), 0.02)
        mesh.beam((1.4, side * 0.5, 0.72), (3.1, side * 0.42, 0.35), 0.09, 0.1, mesh.tone(TIMBER), bevel=0.02)
        middle = np.array([-0.2, side * 1.02, 0.62])
        ring = [middle + np.array([0.6 * math.cos(angle), 0, 0.6 * math.sin(angle)]) for angle in np.linspace(0, math.tau, 17)]
        mesh.tube("wood", ring, 0.055, TIMBER, 6)

        for spoke in range(8):
            angle = math.tau * spoke / 8
            mesh.beam(middle, middle + np.array([0.58 * math.cos(angle), 0, 0.58 * math.sin(angle)]), 0.05, 0.05, mesh.tone(PALE_TIMBER), (0, 1, 0), bevel=0.01)

    grid = np.array([[(1.55 * (u * 2 - 1), 0.95 * (v * 2 - 1), 1.05 + 0.95 * (math.sin(math.pi * u) * math.sin(math.pi * v)) ** 0.55 + mesh.random.uniform(-0.05, 0.05)) for u in np.linspace(0, 1, 11)] for v in np.linspace(0, 1, 8)])
    mesh.sheet("straw", grid, straw[1])
    mesh.leaves((0, 0, 1.25), (1.6, 1.0, 0.85), 900, straw, 0.3, 0.0, "straw")
    mesh.solid_box((-1.5, -0.9, 0.0), (1.5, 0.9, 1.6))


def wash_line(mesh: Mesh, start, end) -> None:
    """A cord between two points with sheets and shirts on it."""
    start, end = np.asarray(start, dtype=float), np.asarray(end, dtype=float)
    at = lambda share: start + (end - start) * share - UP * 0.35 * math.sin(math.pi * share)  # noqa: E731
    mesh.tube("cloth", [at(share) for share in np.linspace(0, 1, 13)], 0.012, srgb("CDB98A"), 4)
    along = unit(end - start)
    out = np.cross(along, UP)
    share, length = 0.1, np.linalg.norm(end - start)

    while share < 0.88:
        wide, long = mesh.random.uniform(0.5, 1.1), mesh.random.uniform(0.6, 1.2)
        color = mesh.random.choice([srgb(tone) for tone in ("F4EEDF", "C96A55", "7FA8C0", "E7C46C", "F4EEDF", "93B07A")])
        spread = wide / length
        grid = np.array([[at(share + spread * u) - UP * long * v + out * 0.12 * math.sin(u * 5 + v * 2.5) * v for u in np.linspace(0, 1, 6)] for v in np.linspace(0, 1, 6)])
        mesh.sheet("cloth", grid, color, both=True)
        share += spread + 0.03


def bunting(mesh: Mesh, start, end) -> None:
    """Little flags of the town's colours across the street."""
    start, end = np.asarray(start, dtype=float), np.asarray(end, dtype=float)
    at = lambda share: start + (end - start) * share - UP * 0.7 * math.sin(math.pi * share)  # noqa: E731
    mesh.tube("cloth", [at(share) for share in np.linspace(0, 1, 15)], 0.014, srgb("CDB98A"), 4)
    count = round(np.linalg.norm(end - start) / 0.42)
    colors = [srgb(tone) for tone in ("7E2F3E", "D9A441", "4E8A8C", "F3E8CF")]

    for number in range(count):
        first, second = at((number + 0.15) / count), at((number + 0.85) / count)
        tip = (first + second) * 0.5 - UP * 0.42 + np.cross(unit(end - start), UP) * mesh.random.uniform(-0.1, 0.1)

        for ring in ([first, tip, second], [second, tip, first]):
            mesh.polygon("cloth", ring, colors[number % 4])


def lamp_post(mesh: Mesh, x: float, y: float, z: float, turn: float) -> np.ndarray:
    """Stone foot, turned timber post, an arm with a lantern."""
    way = np.array([math.cos(math.radians(turn)), math.sin(math.radians(turn)), 0.0])
    foot = np.array([x, y, z])
    mesh.block("stone", foot + UP * 0.25, (0.5, 0.5, 0.6), mesh.tone(STONE[2]), 0.07)
    mesh.block("wood", foot + UP * 1.85, (3.0, 0.16, 0.16), mesh.tone(TIMBER), 0.03, [UP, way, np.cross(UP, way)])
    mesh.beam(foot + UP * 3.2 - way * 0.2, foot + UP * 3.2 + way * 0.75, 0.1, 0.11, mesh.tone(TIMBER), bevel=0.02)
    mesh.beam(foot + UP * 2.6, foot + UP * 3.14 + way * 0.5, 0.07, 0.08, mesh.tone(TIMBER), bevel=0.015)
    mesh.solid_box((x - 0.2, y - 0.2, z), (x + 0.2, y + 0.2, z + 3.0))

    return h.lantern(mesh, foot + UP * 3.1 + way * 0.62)


def garden_bed(mesh: Mesh, x: float, y: float, z: float, wide: float, deep: float) -> None:
    """Raised bed of cabbages and beans in a plank frame."""
    mesh.block("stone", (x, y, z + 0.1), (wide, deep, 0.26), srgb("6B4B33"), 0.05)

    for side in (-1, 1):
        mesh.block("wood", (x, y + side * deep / 2, z + 0.15), (wide + 0.1, 0.07, 0.36), mesh.tone(PALE_TIMBER), 0.015)
        mesh.block("wood", (x + side * wide / 2, y, z + 0.15), (deep, 0.07, 0.36), mesh.tone(PALE_TIMBER), 0.015, [(0, 1, 0), (-1, 0, 0), UP])

    for a in np.arange(-wide / 2 + 0.3, wide / 2 - 0.1, 0.5):
        for b in np.arange(-deep / 2 + 0.3, deep / 2 - 0.1, 0.5):
            mesh.leaves((x + a, y + b, z + 0.36), (0.2, 0.2, 0.16), 22, [srgb("8FBF6A"), srgb("6FA35A"), srgb("A9CF82")], 0.2, 0.5)
