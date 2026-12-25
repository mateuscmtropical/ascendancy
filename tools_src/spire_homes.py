"""The houses of Spirewick: pale plaster over lime stone, tall round-headed windows with painted shutters, iron balconies
and steep caps of lilac slate that end in a point, each a small echo of the Spire. Front along x, facing -y, floor at
z = 0. The table gives the game the plain shape of each (world/wilds_spire_parts.gd). Numbers are Claude's, the owner
chose none."""

import math

import numpy as np

import haven_house as h
import haven_works as works
from haven_buildings import fill_holes, four_walls, mesh_corner
from haven_homes import windows
from haven_house import GREENS, SHUTTER, UP, Wall, srgb
from haven_mesh import Mesh
from spire_tower import JOINT, LILAC, LIME, SLATE

PLASTER = {name: srgb(tone) for name, tone in {"chalk": "F2EADB", "butter": "F1DDA8", "shell": "EFC9B4", "mint": "C9DCC4", "wisteria": "CFC3DE", "sky": "BFD3DF"}.items()}
BLOOMS = [srgb(tone) for tone in ("B79AD6", "D3B6E6", "9C80C6", "E6D2F0")]
ROSES = [srgb(tone) for tone in ("E88AA0", "F4B9C2", "D8617E", "F8E3DC")]
IRON = srgb("2F3040")
# wide, deep, stone: height of the ground floor; storeys; pitch: metres up per metre of half the depth; cap: how the roof
# ends (tent: four slopes to a point, long: a ridge with hips); turret: side of a round corner tower or 0; balcony: the
# window it hangs from; vine: (side, colour)
HOMES = {
    "wick_corner": {"wide": 9.0, "deep": 8.4, "stone": 3.3, "storeys": [2.9, 2.6], "cap": "long", "pitch": 1.5, "turret": 1, "plaster": "butter", "shutter": "blue", "door": 0.3, "low": (0.62,), "windows": ((0.2, 0.5), (0.2, 0.5)), "balcony": 0.35, "chimney": (-3.0, 5.6, 5.4)},
    "wick_tall": {"wide": 6.6, "deep": 7.6, "stone": 3.2, "storeys": [2.8, 2.6], "cap": "tent", "pitch": 2.1, "turret": 0, "plaster": "shell", "shutter": "green", "door": 0.27, "low": (0.7,), "windows": ((0.28, 0.72), (0.28, 0.72)), "balcony": 0.5, "vine": (0.94, "BLOOMS"), "chimney": (2.2, 5.6, 5.8)},
    "wick_long": {"wide": 11.4, "deep": 7.4, "stone": 3.3, "storeys": [2.8], "cap": "long", "pitch": 1.35, "turret": 0, "plaster": "chalk", "shutter": "plum", "door": 0.5, "low": (0.16, 0.32, 0.68, 0.84), "windows": ((0.13, 0.32, 0.5, 0.68, 0.87),), "balcony": 0.5, "dormers": (-3.2, 0.0, 3.2), "chimney": (-4.4, 5.2, 4.6)},
    "wick_garden": {"wide": 7.6, "deep": 6.8, "stone": 3.0, "storeys": [2.5], "cap": "tent", "pitch": 1.6, "turret": 0, "plaster": "mint", "shutter": "ochre", "door": 0.68, "low": (0.27,), "windows": ((0.27, 0.68),), "vine": (0.06, "ROSES"), "chimney": (-2.4, 4.8, 3.9)},
    "wick_twin": {"wide": 9.4, "deep": 7.2, "stone": 3.2, "storeys": [2.7, 2.4], "cap": "twin", "pitch": 1.9, "turret": 0, "plaster": "wisteria", "shutter": "green", "door": 0.5, "low": (0.18, 0.82), "windows": ((0.2, 0.5, 0.8), (0.2, 0.5, 0.8)), "balcony": 0.5, "chimney": (0.0, 5.4, 3.6)},
    "wick_hall": {"wide": 12.6, "deep": 8.6, "stone": 3.7, "storeys": [3.2, 2.7], "cap": "long", "pitch": 1.5, "turret": -1, "plaster": "sky", "shutter": "red", "door": 0.56, "low": (0.3, 0.42, 0.72, 0.87), "windows": ((0.3, 0.44, 0.58, 0.72, 0.87), (0.3, 0.58, 0.87)), "balcony": 0.58, "dormers": (0.4, 3.6), "chimney": (4.6, 6.0, 5.8)},
}
# The same house in other clothes: a street of seven models should not look like one of seven houses.
HOMES |= {
    "wick_corner_b": {**HOMES["wick_corner"], "plaster": "wisteria", "shutter": "ochre", "turret": -1, "door": 0.7, "low": (0.38,), "chimney": (3.0, 5.6, 5.4), "vine": (0.96, "ROSES")},
    "wick_tall_b": {**HOMES["wick_tall"], "plaster": "sky", "shutter": "plum", "door": 0.73, "low": (0.3,), "vine": (0.06, "ROSES")},
    "wick_long_b": {**HOMES["wick_long"], "plaster": "butter", "shutter": "green", "vine": (0.03, "BLOOMS"), "dormers": (-2.0, 2.0)},
    "wick_garden_b": {**HOMES["wick_garden"], "plaster": "shell", "shutter": "blue", "door": 0.3, "low": (0.7,), "vine": (0.94, "BLOOMS")},
}
EAVE = 0.55


def balcony(mesh: Mesh, wall: Wall, u: float, z: float) -> None:
    """A stone shelf on two brackets with a belly of wrought iron, flowers at its feet."""
    half, deep = 0.95, 0.75
    out, along = wall.out, wall.along
    mesh.block("stone", wall.at(u, z - 0.07, deep * 0.5), (half * 2.2, deep + 0.1, 0.14), LIME[2], 0.03, [along, -out, UP])

    for side in (-1, 1):
        mesh.block("stone", wall.at(u + side * half * 0.75, z - 0.3, 0.24), (0.2, 0.5, 0.36), LILAC[1], 0.05, [along, -out, UP])

    corners = [wall.at(u - half, 0, 0.05), wall.at(u - half, 0, deep), wall.at(u + half, 0, deep), wall.at(u + half, 0, 0.05)]
    mesh.tube("iron", [corner + UP * (z + 0.92) for corner in corners], 0.03, IRON, 5)
    mesh.tube("iron", [corner + UP * (z + 0.12) for corner in corners], 0.02, IRON, 4)

    if not mesh.detail:
        return

    for start, end in zip(corners, corners[1:]):
        count = max(3, round(np.linalg.norm(end - start) / 0.15))

        for step in range(count):
            foot = start + (end - start) * step / count
            belly = np.cross(UP, end - start)
            belly = -belly / np.linalg.norm(belly)
            mesh.tube("iron", [foot + UP * (z + 0.1), foot + belly * 0.1 + UP * (z + 0.34), foot + UP * (z + 0.92)], 0.012, IRON, 4)

    mesh.leaves(wall.at(u, z + 0.16, deep - 0.12), (half * 0.9, 0.16, 0.16), 70, GREENS + ROSES, 0.1, 0.5)


def tent_roof(mesh: Mesh, middle: tuple, wide: float, deep: float, eave: float, rise: float) -> None:
    """Four steep slopes to a point, flared at the foot, a gilt spike on it."""
    over = 0.36
    drop = rise * over / (min(wide, deep) * 0.5)
    center = np.array([middle[0], middle[1], eave - drop + 0.3])
    rise += drop
    wide, deep = wide + over * 2, deep + over * 2

    for index in range(4):
        out = np.array([[0, -1, 0], [1, 0, 0], [0, 1, 0], [-1, 0, 0]][index], dtype=float)
        half, run = (wide * 0.5, deep * 0.5) if index % 2 == 0 else (deep * 0.5, wide * 0.5)
        slope = h.Slope(center + out * run, np.cross(UP, out), -out * run + UP * rise, math.hypot(run, rise), lambda share, half=half: -half * (1.0 - share), lambda share, half=half: half * (1.0 - share), 0.0, 0.0)
        slope.deck(mesh, np.mean(SLATE, axis=0) * (0.45 if mesh.detail else 0.95), h.TIMBER)
        slope.tiles(mesh, SLATE, 0.28, 0.3)

        if mesh.detail:
            h.ridge_tiles(mesh, center + out * run + np.cross(UP, out) * half, center + UP * rise, SLATE, 0.0, 0.13)

    spike(mesh, center + UP * rise)
    mesh.solid([center + np.array([x * wide * 0.5, y * deep * 0.5, 0.0]) for x in (-1, 1) for y in (-1, 1)] + [center + UP * rise])


def spike(mesh: Mesh, top) -> None:
    mesh.lathe("ware", top - UP * 0.15, [(0.13, 0.0), (0.08, 0.25), (0.15, 0.4), (0.15, 0.52), (0.05, 0.66), (0.03, 1.3), (0.0, 1.34)], 8, srgb("C99A3F"))


def turret(mesh: Mesh, x: float, y: float, foot: float, eave: float, plaster, lamps: list) -> None:
    """A round corner room on a stone corbel, windows all round, with a candle-snuffer cap."""
    reach, sides = 1.55, 10
    mesh.lathe("stone", (x, y, 0.0), [(0.25, foot - 1.5), (0.7, foot - 0.9), (reach + 0.1, foot - 0.1), (reach + 0.14, foot + 0.12)], 16, LILAC[0])
    chord = 2 * reach * math.tan(math.pi / sides)

    middle = foot + (eave - foot) * 0.52 if eave - foot > 4.0 else eave

    for side in range(sides):
        degrees = 360.0 * side / sides
        out = np.array([math.cos(math.radians(degrees)), math.sin(math.radians(degrees)), 0.0])
        along = np.cross(UP, out)
        start = np.array([x, y, 0.0]) + out * reach - along * chord * 0.5

        for low, high in ((foot, middle), (middle, eave)):
            if high - low < 1.0:
                continue

            hole = [{"at": chord * 0.5, "z": low + 0.75, "w": 0.6, "h": 1.0, "arch": 0.3, "steps": 5, "panes": (1, 3)}] if side % 2 == 0 else []
            face = Wall(mesh, start, along, chord, high, hole, low)
            face.plane("plaster", plaster)

            for opening in face.openings:
                face.reveal(opening, 0.12, "stone", LIME[1], 0.04)
                face.window(opening, 0.12, panes=(1, 3))
                face.surround(opening, LILAC, 0.14, 0.05)

    if middle < eave:
        works.ring_course(mesh, x, y, reach + 0.03, middle, 0.2, 0.16, sides, LIME[2])

    works.ring_course(mesh, x, y, reach + 0.05, eave - 0.1, 0.24, 0.2, sides, LILAC[2])
    h.cone_roof(mesh, (x, y, eave), reach + 0.45, 4.4, SLATE, 12 if mesh.detail else 8, 0.25)
    mesh.solid([(x + reach * math.cos(turn), y + reach * math.sin(turn), z) for turn in np.linspace(0, math.tau, 9)[:-1] for z in (foot, eave)])


def home(mesh: Mesh, spec: dict) -> dict:
    wide, deep, top = spec["wide"], spec["deep"], spec["stone"]
    half, plaster, shutter = wide * 0.5, PLASTER[spec["plaster"]], SHUTTER[spec["shutter"]]
    door = {"at": wide * spec["door"], "z": 0.0, "w": 1.3, "h": 1.9, "arch": 0.65, "kind": "door"}
    low = [{"at": wide * share, "z": 0.8, "w": 0.95, "h": 1.15, "arch": 0.48} for share in spec["low"]]
    flank = [{"at": deep * share, "z": 0.95, "w": 0.8, "h": 1.0, "arch": 0.4} for share in (0.32, 0.7)]
    walls = four_walls(mesh, (-half, 0.0), (half, deep), 0.0, [top] * 4, [[door, *low], flank, [], flank], -0.6)
    lamps, smoke = [], []

    for wall in walls:
        wall.stones(LIME, 0.42, (0.5, 1.0), 0.045, mortar=JOINT)

        for opening in wall.openings:
            wall.surround(opening, LILAC, 0.26, 0.1)

            if opening.get("kind") == "door":
                wall.reveal(opening, 0.26, "stone", LILAC[1])
                wall.door(opening, shutter)

        fill_holes(wall)

    lamps.append(h.bracket_lamp(mesh, walls[0], door["at"] + (1.2 if spec["door"] < 0.6 else -1.2), 2.7))
    level = top
    side_of_turret = spec["turret"]

    for number, tall in enumerate(spec["storeys"]):
        front = windows(wide, spec["windows"][number], 0.42 if number == 0 else 0.7, 0.95, 1.5 if number == 0 else 1.25)
        across = windows(deep, (0.32, 0.7), 0.7, 0.85, 1.25)
        upper = four_walls(mesh, (-half, 0.0), (half, deep), level, [tall] * 4, [front, across, windows(wide, (0.3, 0.7), 0.8, 0.85, 1.1), across])

        for index, wall in enumerate(upper):
            wall.plane("plaster", plaster)
            boxes = tuple(range(len(front))) if index == 0 and number == 1 else ()
            fill_holes(wall, shutter if index != 2 else None, boxes, 0.14, True)

            for spot in (0.0, tall - 0.22):  # string courses
                mesh.block("stone", wall.at(wall.length * 0.5, spot + 0.11, 0.05), (wall.length + 0.16, 0.18, 0.22), LILAC[2] if spot else LIME[2], 0.04, [wall.along, -wall.out, UP])

        for x, side_x in ((-half, 0.0), (half, 1.0)):
            for y, side_y in ((0.0, 0.0), (deep, 1.0)):
                mesh_corner(mesh, x, y, level, level + tall, (side_x, side_y), 0.26, LIME)

        if number == 0 and spec.get("balcony"):
            balcony(mesh, upper[0], wide * spec["balcony"], 0.28)

        level += tall

    mesh.solid_box((-half, 0.0, -0.6), (half, deep, level))
    middle, rise = (0.0, deep * 0.5), deep * 0.5 * spec["pitch"]

    if spec["cap"] == "tent":
        tent_roof(mesh, middle, wide, deep, level, rise)
    elif spec["cap"] == "twin":  # two points side by side
        for side in (-1, 1):
            tent_roof(mesh, (side * wide * 0.25, deep * 0.5), wide * 0.5, deep, level, rise)
    else:
        h.gable_roof(mesh, middle, (1, 0), wide, deep, level, rise, SLATE, EAVE, 0.45, 0.05, 1.0, 0.2)
        mesh.solid([(x * half, y, level) for x in (-1, 1) for y in (0.0, deep)] + [(x * (half - deep * 0.5), deep * 0.5, level + rise) for x in (-1, 1)])

        for side in (-1, 1):
            spike(mesh, (side * max(half - deep * 0.42, 0.4), deep * 0.5, level + rise + 0.05))

    for x in spec.get("dormers", ()):
        h.dormer(mesh, x, 0.9, level + 0.4, 1.3, 1.35, 2.2, plaster, SLATE)

    if side_of_turret:
        turret(mesh, side_of_turret * (half - 0.3), 0.35, top + 0.2, level + 0.7, plaster, lamps)

    if "chimney" in spec:
        x, y, over = spec["chimney"]
        smoke.append(h.chimney(mesh, x, y, level - 0.5, level + over, (0.85, 0.7), 0.0, LIME))

    if "vine" in spec:
        u, tone = spec["vine"]
        h.vine(mesh, walls[0], wide * u, 0.0, level - 0.4, 1.5, 420, {"BLOOMS": BLOOMS, "ROSES": ROSES}[tone])

    return {"lamps": lamps, "smoke": smoke}


PIECES = {name: (lambda mesh, spec=spec: home(mesh, spec)) for name, spec in HOMES.items()}
