"""Build Glasshaven's first street: art/glasshaven/<piece>.gltf (seen near), <piece>_far.gltf (seen far, casts the shadows)
and plan.json (the world's ground under it, lamps, chimneys, water). Every piece is drawn where it stands: the origin is
the middle of the south gate.

    blender -b --factory-startup -P tools_src/build_glasshaven.py [-- piece ...]
    python tools_src/build_glasshaven.py [piece ...]      (with the bpy module; four pieces at a time)"""

import json
import math
import multiprocessing
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import numpy as np  # noqa: E402

import arches_sluice as sluice  # noqa: E402
import siege_works  # noqa: E402
import haven_alleys as alleys  # noqa: E402
import haven_arches as arches  # noqa: E402
import haven_buildings as houses  # noqa: E402
import haven_crafts as crafts  # noqa: E402
import haven_ground as ground  # noqa: E402
import haven_homes as homes  # noqa: E402
import haven_plan as plan  # noqa: E402
import haven_ruins as ruins  # noqa: E402
import haven_shops as shops  # noqa: E402
import haven_towers as towers  # noqa: E402
import haven_works as works  # noqa: E402
import haven_trees as trees
import haven_yards as yards  # noqa: E402
from haven_mesh import OUTPUT_DIR, Mesh  # noqa: E402

# Drawn once and repeated by the game along its own lines: nothing of theirs goes into plan.json.
# SMALL: seen near only, one surface each, hundreds of them (world/wilds_alley_parts.gd).
SMALL = {**alleys.WALL_PIECES, **crafts.CRAFT_PIECES, **yards.HOME_PIECES, **trees.TREES}
REPEATED = {**arches.PIECES, **ruins.PIECES, **towers.PIECES, **towers.FAR_SHAPES, **shops.PIECES, **SMALL}
# Drawn once too, but with a collision of their own; the game knows where they stand and where their fires burn.
TOWERS = {**towers.TOWERS, **sluice.PIECES, **siege_works.PIECES}
TOWER_AT = (16.6, 35.4, 5.0)
ARCH_AT = plan.mark(7.4, 61.4)

# name -> (x, y, height, turn, spec): turn 0 looks south, 90 east, 180 north, -90 west
HOMES = {
    "gate_inn": (-12.5, 6.8, 0.0, 90, {"wide": 8.6, "deep": 7.6, "stone": 3.0, "storeys": [2.6], "out": 0.5, "ridge": "side", "pitch": 0.6, "hip": 0.45, "plaster": "white", "tiles": "rust", "shutter": "green", "brace": ["cross"], "windows": [(0.14, 0.38, 0.62, 0.86)], "door": 0.5, "low": (0.2, 0.8), "door_color": "green", "lamp": 0.33, "chimney": (-2.4, 5.2, 4.4), "boxes": (0,), "bays": 8, "dormers": (0.0,), "vine": (1, 0.8, 5.0, 1.5)}),
    "well_house": (-14.6, 22.0, 1.7, 90, {"wide": 7.6, "deep": 7.6, "stone": 2.9, "storeys": [2.6, 2.5], "out": 0.3, "ridge": "front", "pitch": 0.72, "plaster": "sage", "tiles": "rust", "shutter": "red", "brace": ["arch", "fan"], "windows": [(0.24, 0.5, 0.76), (0.3, 0.7)], "door": 0.26, "low": (0.62, 0.84), "door_color": "ochre", "lamp": 0.45, "chimney": (2.2, 5.6, 4.6), "bays": 6, "boxes": (1,)}),
    "clock_house": (-1.5, 37.4, 6.2, 0, {"wide": 9.0, "deep": 7.2, "stone": 2.8, "storeys": [2.6, 2.5], "out": 0.35, "ridge": "side", "pitch": 0.66, "plaster": "rose", "tiles": "teal", "shutter": "blue", "brace": ["fan", "cross"], "windows": [(0.16, 0.38, 0.62, 0.84), (0.16, 0.38, 0.62, 0.84)], "door": 0.72, "low": (0.2, 0.45), "door_color": "blue", "lamp": 0.6, "chimney": (-3.2, 5.0, 4.2), "dormers": (-2.4, 0.0, 2.4), "bays": 8, "boxes": (0,)}),
    "weaver_house": (1.6, 48.0, 10.4, 0, {"wide": 7.0, "deep": 6.9, "stone": 2.7, "storeys": [2.6, 2.4], "out": 0.45, "ridge": "front", "pitch": 0.85, "plaster": "cream", "tiles": "clay", "shutter": "plum", "brace": ["cross", "arch"], "windows": [(0.25, 0.75), (0.5,)], "door": 0.3, "low": (0.72,), "door_color": "plum", "lamp": 0.5, "chimney": (-2.1, 4.4, 5.2), "bays": 6, "oriel": (0.5, 3.35, 2.5)}),
    "cottage": (15.2, 45.6, 9.2, 0, {"wide": 6.4, "deep": 5.2, "stone": 2.6, "storeys": [0.9], "out": 0.0, "ridge": "side", "pitch": 0.95, "hip": 0.5, "plaster": "white", "tiles": "honey", "brace": ["cross"], "windows": [()], "door": 0.5, "low": (0.2, 0.8), "door_color": "blue", "lamp": 0.36, "chimney": (2.2, 3.6, 4.4), "stack": (1.0, 0.8), "dormers": (0.0,), "bays": 6, "vine": (0, 0.16, 3.4, 1.4), "blooms": [homes.h.FLOWERS[2]], "leaves": 420}),
    "hill_house": (-14.8, 48.0, 8.6, 90, {"wide": 7.4, "deep": 7.4, "stone": 2.8, "storeys": [2.6], "out": 0.4, "ridge": "front", "pitch": 0.8, "plaster": "ochre", "tiles": "honey", "shutter": "green", "brace": ["arch"], "windows": [(0.24, 0.5, 0.76)], "door": 0.5, "low": (0.2, 0.8), "door_color": "red", "lamp": 0.66, "chimney": (-2.0, 5.0, 4.8), "bays": 6, "boxes": (0,)}),
    "inn": (-17.4, 76.0, 14.0, 90, {"wide": 12.4, "deep": 7.4, "stone": 3.3, "storeys": [2.7, 2.6], "out": 0.55, "ridge": "side", "pitch": 0.64, "plaster": "cream", "tiles": "clay", "shutter": "red", "brace": ["cross", "arch"], "windows": [(0.1, 0.3, 0.5, 0.7, 0.9), (0.1, 0.3, 0.5, 0.7, 0.9)], "door": 0.5, "low": (0.12, 0.3, 0.7, 0.88), "door_color": "green", "lamp": 0.4, "chimney": (-4.6, 5.0, 4.6), "dormers": (-4.0, -1.35, 1.35, 4.0), "bays": 11, "boxes": (0, 1), "vine": (0, 0.93, 6.0, 1.8)}),
    "chandler": (-10.6, 88.2, 14.0, 0, {"wide": 7.4, "deep": 7.4, "stone": 3.0, "storeys": [2.6, 2.5], "out": 0.5, "ridge": "front", "pitch": 0.9, "plaster": "sky", "tiles": "teal", "shutter": "ochre", "brace": ["fan", "cross"], "windows": [(0.25, 0.5, 0.75), (0.3, 0.7)], "door": 0.7, "low": (0.2, 0.42), "door_color": "ochre", "lamp": 0.56, "chimney": (2.2, 5.4, 5.6), "bays": 6, "boxes": (1,)}),
    "glass_shop": (-1.0, 88.6, 14.0, 0, {"wide": 9.6, "deep": 7.4, "stone": 3.2, "storeys": [2.7], "out": 0.5, "ridge": "side", "pitch": 0.75, "hip": 0.35, "plaster": "rose", "tiles": "rust", "shutter": "blue", "brace": ["cross"], "windows": [(0.12, 0.31, 0.69, 0.88)], "door": 0.5, "low": (0.16, 0.34, 0.66, 0.84), "door_color": "blue", "lamp": 0.42, "chimney": (3.4, 5.0, 4.8), "dormers": (-2.6, 2.6), "bays": 9, "oriel": (0.5, 3.95, 2.35), "sign": (0.93, houses.paint_flask), "low_arch": 0.45}),
    "corner_house": (-6.5, 63.6, 14.0, 180, {"wide": 7.2, "deep": 6.8, "stone": 2.9, "storeys": [2.6, 2.4], "out": 0.4, "ridge": "front", "pitch": 0.66, "plaster": "ochre", "tiles": "clay", "shutter": "plum", "brace": ["arch", "cross"], "windows": [(0.24, 0.5, 0.76), (0.24, 0.5, 0.76)], "door": 0.7, "low": (0.2, 0.42), "door_color": "red", "lamp": 0.56, "chimney": (-2.2, 5.0, 4.6), "bays": 6, "boxes": (0,)}),
}


def pavement(mesh: Mesh) -> dict:
    ground.street(mesh)
    ground.bakers_steps(mesh)

    for name, (polygon, level, paving) in plan.terraces().items():
        ground.terrace(mesh, name, polygon, level, paving)

    ground.tufts(mesh)

    return {}


def terraces(mesh: Mesh) -> dict:
    ground.walls(mesh, ground.Outside())

    return {}


def bend_house(mesh: Mesh) -> dict:
    mesh.place(14.75, 19.5, 2.6, 208)

    return houses.jettied(mesh)


def bakery(mesh: Mesh) -> dict:
    mesh.place(-3.6, 26.0, 1.7)

    return homes.bakery(mesh)


def tower_house(mesh: Mesh) -> dict:
    mesh.place(*TOWER_AT)
    end = works.on_line(works.GAP, works.OUTER - 0.2, 0.0) - np.array(TOWER_AT)

    return homes.tower_house(mesh, TOWER_AT[2], plan.CHANNEL, tuple(end[:2]))


def arch_house(mesh: Mesh) -> dict:
    way = plan.WAY[ARCH_AT]
    mesh.place(*plan.LINE[ARCH_AT], math.degrees(math.atan2(-way[0], way[1])))

    return homes.arch_house(mesh)


def workshop(mesh: Mesh) -> dict:
    mesh.place(15.4, 6.6, 0.0, 180)

    return works.workshop(mesh)


def dressing(mesh: Mesh) -> dict:
    """What people left about: lamps, washing, flags, the hay cart, garden beds."""
    lamps = []

    for x, y, side in ((0.0, 9.0, 1), (6.0, 18.6, 1), (22.0, 28.4, -1), (31.8, 34.8, 1), (35.6, 48.0, -1), (22.0, 55.8, -1)):
        number = plan.mark(x, y)
        spot = plan.beside(number, side * (plan.HALF + 0.12))
        toward = -side * plan.LEFT[number]
        lamps.append(homes.lamp_post(mesh, *spot, math.degrees(math.atan2(toward[1], toward[0]))))

    for x, y in ((-11.5, 71.0), (3.6, 73.4), (-8.0, 85.2)):
        toward = np.array(plan.SQUARE[:2]) - (x, y)
        lamps.append(homes.lamp_post(mesh, x, y, plan.SQUARE[2], math.degrees(math.atan2(toward[1], toward[0]))))

    homes.wash_line(mesh, (5.6, 42.2, 11.0), (12.6, 46.2, 11.8))
    homes.wash_line(mesh, (-9.6, 47.2, 14.4), (-1.8, 48.4, 15.0))
    homes.wash_line(mesh, (10.0, 53.0, 11.6), (17.8, 48.6, 11.4))
    homes.bunting(mesh, (1.3, 26.0, 7.2), (9.9, 21.4, 8.0))
    homes.bunting(mesh, (-13.2, 72.0, 18.4), (-8.2, 64.0, 18.6))
    homes.bunting(mesh, (-14.0, 80.0, 18.8), (-8.4, 88.0, 18.8))
    homes.garden_bed(mesh, 11.2, 44.0, 9.2, 2.2, 3.4)
    homes.garden_bed(mesh, 21.2, 45.4, 9.2, 2.2, 4.2)
    homes.garden_bed(mesh, -20.5, 41.2, 8.6, 5.0, 1.8)
    mesh.place(4.6, 77.8, plan.SQUARE[2], -40)
    homes.hay_cart(mesh)

    return {"lamps": lamps}


PIECES = {
    "pavement": (pavement, -100.0),
    "terraces": (terraces, -100.0),
    "city_wall": (works.city_wall, 0.0),
    "aqueduct": (lambda mesh: works.aqueduct(mesh, ground.Outside()), 0.0),
    "cistern": (works.cistern, plan.SQUARE[2]),
    "workshop": (workshop, 0.0),
    "fountain": (works.fountain, plan.SQUARE[2]),
    "bakery": (bakery, 1.7),
    "bend_house": (bend_house, 2.6),
    "tower_house": (tower_house, TOWER_AT[2]),
    "arch_house": (arch_house, float(plan.LINE[ARCH_AT][2])),
    "dressing": (dressing, -100.0),
}


def home(name: str, mesh: Mesh) -> dict:
    x, y, z, turn, spec = HOMES[name]
    mesh.place(x, y, z, turn)

    return homes.town_house(mesh, spec)


def build(name: str) -> tuple:
    started = time.time()
    draw, base = ({**REPEATED, **TOWERS}[name], -100.0) if name in REPEATED or name in TOWERS else PIECES[name] if name in PIECES else (lambda mesh: home(name, mesh), HOMES[name][2])
    base = 0.0 if name in SMALL else base
    reports, found = [], {}

    for detail in (True,) if name in shops.PIECES or name in towers.FAR_SHAPES or name in SMALL else (True, False):
        mesh = Mesh(name if detail else f"{name}_far", detail, base, name in SMALL)
        found = draw(mesh) or found

        if not detail or name in REPEATED:
            mesh.solids, mesh.grounds = [], []

        reports.append(mesh.finish())

    kept = {kind: [[round(float(value), 2) for value in (spot[0], spot[2], -spot[1])] for spot in spots] for kind, spots in found.items()}

    return name, reports, kept, time.time() - started


def main() -> None:
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [argument for argument in sys.argv[1:] if argument in PIECES or argument in HOMES or argument in REPEATED or argument in TOWERS]
    names = arguments or [*PIECES, *HOMES, *REPEATED, *TOWERS]
    path = OUTPUT_DIR / "plan.json"
    document = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {"pieces": {}}

    if "blender" in Path(sys.executable).name.lower() or len(names) == 1:
        results = [build(name) for name in names]
    else:
        with multiprocessing.Pool(4) as pool:
            results = pool.map(build, names, 1)

    for name, reports, kept, seconds in results:
        if name not in REPEATED and name not in TOWERS:
            document["pieces"][name] = kept

        print(f"BUILT {name}: near {reports[0]} far {reports[-1]['triangles']} in {seconds:.0f} s")

    document["pieces"] = {name: document["pieces"].get(name, {}) for name in [*PIECES, *HOMES]}
    grid = plan.world_grid()
    document["ground"] = {"cell": plan.CELL, "west": plan.GRID["x"][0], "south": plan.GRID["y"][0], "columns": grid.shape[1], "heights": [round(float(height), 2) for height in grid.ravel()]}
    document["street"] = [[round(float(point[0]), 2), round(float(point[2]), 2), round(float(-point[1]), 2)] for point in plan.LINE[::8]]
    path.write_text(json.dumps(document, separators=(",", ":")) + "\n", encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
