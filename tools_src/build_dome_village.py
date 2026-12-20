"""Wooden village of the domes (west village of floor 1): the painted board houses. The landmarks (church, bell
tower, portal, painted egg, umbrella pine) are in dome_village_landmarks.py.

Outputs art/town/dome_village/<name>.gltf. House: origin in the middle of the facade, the body goes to +Y here
(Godot -Z), the street is toward -Y (Godot +Z). The lot of each model is its "size" in world/wilds_place_parts.gd.

Usage:
  blender -b --factory-startup -P tools_src/build_dome_village.py -- [--preview=<folder>] [model_name ...]
"""

import itertools
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

import dome_village_landmarks as landmarks  # noqa: E402
from dome_village_kit import (  # noqa: E402
    BOARD_TILE, ROOF_TILE, boards, door, frame_at, fringe, make_builder, srgb, steps, valance, wall, window,
)

OUTPUT_DIR = Path(__file__).resolve().parent.parent / "art" / "town" / "dome_village"
SIDES = (-1, 1)
FLOOR = 0.5  # assoalho sobre a base de pedra
EAVE_OUT = 0.65
SLAB = 0.13
TAN = {"steep": math.tan(math.radians(42.0)), "soft": math.tan(math.radians(36.0))}


def palette(wall_hex: str, accent: str, trim: str, shutter: str, base: str, roof: str) -> dict:
    names = dict(wall=wall_hex, accent=accent, trim=trim, shutter=shutter, base=base, roof=roof, door=shutter)

    return {name: srgb(value) for name, value in names.items()}


# A primeira cor de cada modelo sai de casa fotografada quando há foto: verde-água com varanda rosa, amarela com verde.
COLORS = {
    "dome_porch_a": palette("8FD3BE", "E0728C", "4FA38C", "23584A", "A9CF5A", "C9805C"),
    "dome_porch_b": palette("F0E6CE", "5E9CC8", "FFFFFF", "2F5F94", "C9BBA2", "B86B4C"),
    "dome_long_a": palette("F2CF68", "F2CF68", "3E9A72", "2F7D5C", "E0A45C", "C0714F"),
    "dome_long_b": palette("E58F6C", "E58F6C", "FBF3E2", "7A3B2E", "CDBFA6", "B4674A"),
    "dome_tall_a": palette("7FB2DC", "F4EEDF", "FFFFFF", "2C5688", "B9B2A6", "A95F45"),
    "dome_tall_b": palette("A9CC86", "F2DE9A", "FBF3E2", "8E3B32", "C9BBA2", "BE6E4E"),
    "dome_small_a": palette("F6F0E2", "F6F0E2", "B4473C", "A63D34", "B4473C", "C27450"),
    "dome_small_b": palette("D98CA6", "F3E3D3", "FBF3E2", "4A6B8A", "B9B2A6", "B0644A"),
}


def base_and_floor(b, half: float, front: float, back: float, color: tuple) -> None:
    b.box((-half - 0.04, front - 0.04, 0.0), (half + 0.04, back + 0.04, FLOOR - 0.12), "stone", color)
    b.box((-half - 0.07, front - 0.07, FLOOR - 0.12), (half + 0.07, back + 0.07, FLOOR), "paint", srgb("6B4A32"))


def corner_boards(b, half: float, front: float, back: float, top: float, tint: tuple) -> None:
    for u, d in itertools.product((-half, half), (front, back)):
        b.box((u - 0.09, d - 0.09, FLOOR), (u + 0.09, d + 0.09, top), "paint", tint)


def street_gable(b, half: float, front: float, back: float, eave: float, colors: dict) -> float:
    """Gable toward the street: wall triangles, two tiled slabs, rake boards and fringe. Returns the ridge height."""
    tan = TAN["steep"]
    ridge = eave + half * tan
    reach = half + EAVE_OUT
    low = eave - EAVE_OUT * tan
    face = front - EAVE_OUT

    for d in (front, back - 0.15):
        boards(b.prism([(-half, eave), (half, eave), (0.0, ridge)], d, d + 0.15, "BoardWall", colors["wall"]))

    for side in SIDES:
        edge = side * reach
        b.prism([(edge, low), (0.0, ridge), (0.0, ridge + SLAB), (edge, low + SLAB)], face, back + 0.5, "tiles", colors["roof"], uv=ROOF_TILE)
        b.prism([(edge, low - 0.04), (0.0, ridge - 0.04), (0.0, ridge), (edge, low)], face + 0.02, back + 0.48, "paint", colors["trim"])
        b.beam((edge, face - 0.03, low + 0.02), (0.0, face - 0.03, ridge + 0.02), 0.24, 0.06, "paint", colors["trim"], uv=BOARD_TILE)
        start, end = sorted([(edge, low - 0.06), (0.0, ridge - 0.06)])
        fringe(b, start, end, face - 0.03, colors["trim"], 0.34)
        span = (back - front) / 2.0 + 0.5
        fringe(b, (-span, low), (span, low), 0.0, colors["trim"], 0.24, frame_at(edge, (front + back) / 2.0, 90.0 * side))

    b.box((-0.1, face - 0.08, ridge - 0.45), (0.1, face + 0.04, ridge + 0.5), "paint", colors["trim"])
    b.cylinder((0.0, face, ridge + SLAB), 0.13, back - face + 0.5, 6, "tiles", colors["roof"], axis="Y")

    return ridge


def side_gable(b, half: float, front: float, back: float, eave: float, pitch: str, colors: dict, front_out: float = EAVE_OUT) -> float:
    """Ridge along the street; the front slope may run on over a porch. Returns the ridge height."""
    tan = TAN[pitch]
    middle = (front + back) / 2.0
    ridge = eave + (middle - front) * tan
    edge = half + 0.45

    for u in (-half, half - 0.15):
        boards(b.side_prism([(front, eave), (back, eave), (middle, ridge)], u, u + 0.15, "BoardWall", colors["wall"]))

    for limit in (front - front_out, back + EAVE_OUT):
        low = ridge - abs(limit - middle) * tan
        b.side_prism([(limit, low), (middle, ridge), (middle, ridge + SLAB), (limit, low + SLAB)], -edge, edge, "tiles", colors["roof"], uv=ROOF_TILE)
        b.side_prism([(limit, low - 0.04), (middle, ridge - 0.04), (middle, ridge), (limit, low)], -edge + 0.02, edge - 0.02, "paint", colors["trim"])
        b.box((-edge, limit - 0.03, low - 0.1), (edge, limit + 0.03, low + 0.1), "paint", colors["trim"])
        b.beam((-edge - 0.03, limit, low + 0.02), (-edge - 0.03, middle, ridge + 0.02), 0.06, 0.22, "paint", colors["trim"], uv=BOARD_TILE)
        b.beam((edge + 0.03, limit, low + 0.02), (edge + 0.03, middle, ridge + 0.02), 0.06, 0.22, "paint", colors["trim"], uv=BOARD_TILE)

    hang = ridge - (middle - front + front_out) * tan - 0.08
    fringe(b, (-edge, hang), (edge, hang), front - front_out - 0.03, colors["trim"], 0.32)
    for u in (-edge - 0.03, edge + 0.03):
        b.box((u - 0.06, middle - 0.1, ridge - 0.4), (u + 0.06, middle + 0.1, ridge + 0.4), "paint", colors["trim"])

    b.cylinder((-edge, middle, ridge + SLAB), 0.13, edge * 2.0, 6, "tiles", colors["roof"], axis="X")

    return ridge


def side_windows(b, half: float, front: float, back: float, colors: dict, floors: tuple = (FLOOR,)) -> None:
    """Two windows on each side wall and on the back one, on every floor: no blind walls."""
    middle, depth = (front + back) / 2.0, back - front
    walls = [(frame_at(side * half, middle, 90.0 * side), depth * 0.26) for side in SIDES] + [(frame_at(0.0, back, 180.0), half * 0.5)]

    for floor, (frame, away), side in itertools.product(floors, walls, SIDES):
        window(b, side * away, floor + 0.95, 1.05, 1.35, colors, frame, flowers=floor > 1.0)


def chimney(b, u: float, d: float, bottom: float, top: float) -> None:
    b.box((u - 0.32, d - 0.32, bottom), (u + 0.32, d + 0.32, top), "brick", srgb("B45A44"))
    b.box((u - 0.4, d - 0.4, top), (u + 0.4, d + 0.4, top + 0.14), "stone", srgb("C9BBA2"))


def porch(b, half: float, front: float, back: float, eave: float, colors: dict) -> None:
    """Raised floor, painted parapet, four posts with cut valances and steps in the middle bay."""
    width = half * 2.0 / 3.0

    base_and_floor(b, half - 0.02, front, back, colors["base"])
    b.box((-half - 0.08, front - 0.02, eave), (half + 0.08, front + 0.2, eave + 0.18), "paint", colors["trim"])
    steps(b, 0.0, width * 0.7, FLOOR, front - 0.05)

    for index in range(4):
        u = -half + index * width
        b.box((u - 0.08, front + 0.02, FLOOR), (u + 0.08, front + 0.18, eave), "paint", colors["trim"])

    for index in range(3):
        start = -half + index * width
        valance(b, start, start + width, eave, front + 0.08, colors["trim"])

    for start in (-half, half - width):
        b.box((start + 0.08, front + 0.03, FLOOR), (start + width - 0.08, front + 0.17, FLOOR + 0.82), "paint", colors["base"])
        b.box((start, front - 0.02, FLOOR + 0.82), (start + width, front + 0.22, FLOOR + 0.9), "paint", colors["trim"])


def build_porch_house(b, colors: dict) -> None:
    """Gable to the street with a lean-to porch across the whole front (9 x 11 m)."""
    half, front, back, eave = 3.95, 2.2, 10.3, 3.45
    roof_edge = half + 0.35

    porch(b, half, 0.1, front, 2.75, colors)
    base_and_floor(b, half, front, back, colors["base"])
    wall(b, (-half, front, FLOOR), (half, back, eave), colors["wall"])
    wall(b, (-half + 0.1, front - 0.03, FLOOR), (half - 0.1, front + 0.1, 3.2), colors["accent"])
    corner_boards(b, half, front, back, eave, colors["trim"])
    ridge = street_gable(b, half, front, back, eave, colors)
    b.side_prism([(-0.45, 2.75), (front, 3.75), (front, 3.75 + SLAB), (-0.45, 2.75 + SLAB)], -roof_edge, roof_edge, "tiles", colors["roof"], uv=ROOF_TILE)
    b.side_prism([(-0.45, 2.7), (front, 3.7), (front, 3.75), (-0.45, 2.75)], -roof_edge + 0.02, roof_edge - 0.02, "paint", colors["trim"])
    fringe(b, (-roof_edge, 2.76), (roof_edge, 2.76), -0.47, colors["trim"], 0.3)
    door(b, 0.0, FLOOR, 1.15, 2.05, colors, front=front - 0.03)

    for side in SIDES:
        window(b, side * half * 0.64, FLOOR + 0.9, 1.05, 1.3, colors, front=front - 0.03, shutters=False)

    window(b, 0.0, eave + 0.75, 1.0, 1.25, colors, front=front, flowers=True)
    side_windows(b, half, front, back, colors)
    chimney(b, half * 0.5, back - 2.4, eave + 1.0, ridge + 0.5)


def build_long_house(b, colors: dict) -> None:
    """Long front, ridge along the street, double door in the middle (11 x 8 m)."""
    half, front, back, eave = 4.95, 0.5, 7.2, 3.35

    base_and_floor(b, half, front, back, colors["base"])
    wall(b, (-half, front, FLOOR), (half, back, eave), colors["wall"])
    corner_boards(b, half, front, back, eave, colors["trim"])
    ridge = side_gable(b, half, front, back, eave, "steep", colors)
    door(b, 0.0, FLOOR, 1.2, 2.05, colors, front=front)
    steps(b, 0.0, 1.7, FLOOR, front - 0.05, 2)

    for side in SIDES:
        window(b, side * 2.9, FLOOR + 0.95, 1.5, 1.4, colors, front=front, flowers=True)
        window(b, 0.0, eave + 0.55, 0.9, 1.1, colors, frame_at(side * half, (front + back) / 2.0, 90.0 * side))

    side_windows(b, half, front, back, colors)
    chimney(b, -half * 0.55, back - 2.2, eave + 1.0, ridge + 0.55)


def build_tall_house(b, colors: dict) -> None:
    """Two storeys, gable to the street, balcony over the door (8 x 10 m)."""
    half, front, back, middle, eave = 3.5, 1.2, 9.4, 3.25, 5.9

    base_and_floor(b, half, front, back, colors["base"])
    wall(b, (-half, front, FLOOR), (half, back, middle), colors["wall"])
    wall(b, (-half, front, middle), (half, back, eave), colors["accent"])
    b.box((-half - 0.08, front - 0.08, middle - 0.1), (half + 0.08, back + 0.08, middle + 0.12), "paint", colors["trim"])
    corner_boards(b, half, front, back, eave, colors["trim"])
    street_gable(b, half, front, back, eave, {**colors, "wall": colors["accent"]})
    door(b, 0.0, FLOOR, 1.15, 2.05, colors, front=front)
    steps(b, 0.0, 1.8, FLOOR, front - 0.05, 2)
    balcony(b, middle, front, colors["trim"])
    door(b, 0.0, middle + 0.12, 0.95, 1.75, colors, front=front)
    window(b, 0.0, eave + 0.85, 0.8, 1.0, colors, front=front)
    side_windows(b, half, front, back, colors, (FLOOR, middle))

    for side in SIDES:
        window(b, side * 2.25, FLOOR + 0.9, 0.95, 1.35, colors, front=front, shutters=False, flowers=True)
        window(b, side * 2.45, middle + 0.85, 0.85, 1.35, colors, front=front, shutters=False)


def balcony(b, height: float, front: float, tint: tuple) -> None:
    """Balcony 3.2 m wide on two brackets, with rail, balusters and fringe."""
    b.box((-1.6, 0.08, height - 0.05), (1.6, front, height + 0.1), "paint", tint)
    b.box((-1.55, 0.12, height + 0.95), (1.55, 0.22, height + 1.05), "paint", tint)
    fringe(b, (-1.6, height - 0.03), (1.6, height - 0.03), 0.06, tint, 0.28)

    for index in range(11):
        u = -1.42 + index * 0.284
        b.box((u - 0.04, 0.14, height + 0.1), (u + 0.04, 0.19, height + 0.95), "paint", tint)

    for side in SIDES:
        b.box((side * 1.5 - 0.06, 0.1, height + 0.1), (side * 1.5 + 0.06, 0.22, height + 1.05), "paint", tint)
        b.box((side * 1.5 - 0.05, 0.16, height + 0.95), (side * 1.5 + 0.05, front, height + 1.05), "paint", tint)
        b.beam((side * 1.4, 0.3, height), (side * 1.4, front, height - 0.8), 0.12, 0.12, "paint", tint, uv=BOARD_TILE)


def build_small_house(b, colors: dict) -> None:
    """Little house whose front slope runs down over the porch (7 x 8.5 m)."""
    half, front, back, eave = 3.05, 1.9, 7.6, 4.0

    porch(b, half, 0.25, front, 2.55, colors)
    base_and_floor(b, half, front, back, colors["base"])
    wall(b, (-half, front, FLOOR), (half, back, eave), colors["wall"])
    corner_boards(b, half, front, back, eave, colors["trim"])
    ridge = side_gable(b, half, front, back, eave, "soft", colors, front_out=1.95)
    door(b, 0.0, FLOOR, 1.05, 1.9, colors, front=front)
    side_windows(b, half, front, back, colors)
    chimney(b, half * 0.5, back - 1.8, eave + 0.6, ridge + 0.5)

    for side in SIDES:
        window(b, side * 2.0, FLOOR + 0.85, 0.95, 1.2, colors, front=front, shutters=False, flowers=True)


HOUSES = {"dome_porch": build_porch_house, "dome_long": build_long_house, "dome_tall": build_tall_house, "dome_small": build_small_house}
MODELS = {**{name: HOUSES[name[:-2]] for name in COLORS}, **landmarks.MODELS}


def preview(folder: Path, name: str) -> None:
    """Quick CPU picture of the model just built, from the street corner."""
    scene = bpy.context.scene
    corners = [item.matrix_world @ Vector(corner) for item in scene.objects if item.type == "MESH" for corner in item.bound_box]
    low = Vector([min(corner[axis] for corner in corners) for axis in range(3)])
    high = Vector([max(corner[axis] for corner in corners) for axis in range(3)])
    middle, size = (low + high) / 2.0, (high - low).length
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    world = bpy.data.worlds.new("World")

    camera.location = middle + Vector((0.62, -1.0, 0.2)) * size * 1.45
    camera.rotation_euler = (middle - camera.location).to_track_quat("-Z", "Y").to_euler()
    sun.rotation_euler = (0.8, 0.2, 0.7)
    sun.data.energy = 3.5
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.72, 0.95, 1.0)
    scene.world, scene.camera = world, camera
    scene.collection.objects.link(camera)
    scene.collection.objects.link(sun)
    tint_preview()
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.render.resolution_x, scene.render.resolution_y = 800, 640
    scene.render.image_settings.file_format = "JPEG"
    scene.view_settings.view_transform = "Standard"
    scene.render.filepath = str(folder / f"{name}.jpg")
    bpy.ops.render.render(write_still=True)


def tint_preview() -> None:
    """Multiply the vertex colour into every material: Godot does it, the Blender material does not."""
    for material in bpy.data.materials:
        if not material.use_nodes:
            continue

        nodes, links = material.node_tree.nodes, material.node_tree.links
        socket = nodes["Principled BSDF"].inputs["Base Color"]
        mix, tint = nodes.new("ShaderNodeVectorMath"), nodes.new("ShaderNodeVertexColor")
        mix.operation = "MULTIPLY"
        mix.inputs[0].default_value = socket.default_value[:3]
        tint.layer_name = "Color"

        for link in list(socket.links):
            links.new(link.from_socket, mix.inputs[0])

        links.new(tint.outputs[0], mix.inputs[1])
        links.new(mix.outputs[0], socket)


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    folder = next((argument.removeprefix("--preview=") for argument in arguments if argument.startswith("--preview=")), "")

    for name in [argument for argument in arguments if not argument.startswith("--")] or MODELS:
        b = make_builder(name)
        MODELS[name](b, COLORS.get(name))
        sidecar = b.finish(OUTPUT_DIR / f"{name}.gltf", {})
        (OUTPUT_DIR / f"{name}.json").unlink()
        triangles = sum(len(polygon.vertices) - 2 for item in bpy.context.scene.objects if item.type == "MESH" for polygon in item.data.polygons)
        print(f"BUILT {name}: {triangles} tris, aabb {sidecar['aabb_min']} .. {sidecar['aabb_max']}")

        if folder:
            preview(Path(folder), name)
