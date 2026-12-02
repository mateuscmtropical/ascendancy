"""Model the gate of the village avenue, the dressing of the town wall and the signpost; export them to art/town/.

town_gate: portal with two arches (one per carriageway of the avenue), tiled top and a bell gable in the middle. Local
frame: X across the opening, -Y outside, Z up, origin on the ground at the middle of the opening. gate_wing: low wall
that opens from a pier to the road outside, along +X. town_wall: tiled coping, plinth and buttresses of the seven stretches of add_town_wall
(build_hub_scene.py), in world coordinates. signpost: oak post with three arrow boards.

Reuses the geometry helpers of build_cathedral.py.

Usage:
  blender -b --factory-startup -P tools_src/build_town_gate.py [-- town_gate gate_wing town_wall signpost]
"""

import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

from build_cathedral import (  # noqa: E402
    OUTPUT_DIR,
    carve,
    load_kit_image,
    make_box,
    make_cylinder,
    make_lathe,
    make_material,
    make_plain_material,
    make_profile_prism,
    make_span,
    make_sphere,
    make_voussoirs,
    map_uvs_per_face,
    merge_meshes_by_material,
    object_from_bmesh,
    segmental_arc,
    segmental_arch_profile,
)

# Plan of the opening (metres), from AVENUE_Z and TOWN_WALL_THICKNESS in build_hub_scene.py.
OPENING_HALF_WIDTH = 9.0
SIDE_PIER_WIDTH = 1.8
MIDDLE_PIER_WIDTH = 1.5
PIER_DEPTH = 2.0
ARCH_WALL_DEPTH = 1.3
SPRING_HEIGHT = 3.8
ARCH_RISE = 1.9
WALL_TOP = 6.9
ROOF_RISE = 0.85
ROOF_OVERHANG = 0.32
BELL_GABLE_WIDTH = 3.3
BELL_GABLE_TOP = 9.6
BELL_OPENING = (1.25, 1.35)  # largura e altura até a nascença do arco da sineira
PLINTH_HEIGHT = 0.85
QUOIN_HEIGHT = 0.42
WING_LENGTH = 6.0
WING_HEIGHT = 1.05
GROUND_SINK = 0.4  # entra no chão para o relevo nunca abrir fresta

CITY_MIN = (-102.0, -96.0)
CITY_MAX = (102.0, 88.0)
AVENUE_Z = (-66.0, -48.0)
FARM_GATE_Z = (-3.0, 3.0)
TOWN_WALL_THICKNESS = 1.2
TOWN_WALL_TOP = 4.5
STREET_DROP = 0.12
BUTTRESS_SPACING = 9.0
BUTTRESS_SIZE = (0.95, 0.6, 3.3)

TILE_SIZES = {"M_GateStone": 2.4, "M_GateTrim": 1.6, "M_GateRoof": 2.2, "M_GateWood": 1.4}


def tinted(material, tint: tuple):
    """Multiply the base texture of the material by a colour (exported as the glTF base colour factor)."""
    nodes, links = material.node_tree.nodes, material.node_tree.links
    shader = nodes["Principled BSDF"]
    texture = next(node for node in nodes if node.type == "TEX_IMAGE" and node.outputs["Color"].links and node.outputs["Color"].links[0].to_node == shader)
    mix = nodes.new("ShaderNodeMix")

    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0
    mix.inputs[7].default_value = (*tint, 1.0)
    links.new(texture.outputs["Color"], mix.inputs[6])
    links.new(mix.outputs[2], shader.inputs["Base Color"])

    return material


def build_materials() -> dict:
    textures = OUTPUT_DIR / "textures"
    stone_image = bpy.data.images.load(str(textures / "T_TownStone_BaseColor.png"))
    trim_image = bpy.data.images.load(str(textures / "T_CathedralTrim_BaseColor.png"))
    roof_image = bpy.data.images.load(str(textures / "T_RoundTiles_BaseColor.png"))
    wood_image = bpy.data.images.load(str(textures / "T_WoodTrim_BaseColor.png"))

    return {
        "stone": tinted(make_material("M_GateStone", stone_image, load_kit_image("T_UnevenBrick_Normal.png", False)), (0.82, 0.72, 0.56)),
        "trim": tinted(make_material("M_GateTrim", trim_image), (0.88, 0.92, 1.0)),
        "roof": make_material("M_GateRoof", roof_image, load_kit_image("T_RoundTiles_Normal.png", False)),
        "wood": make_material("M_GateWood", wood_image, load_kit_image("T_WoodTrim_Normal.png", False)),
        "iron": make_plain_material("M_GateIron", (0.05, 0.05, 0.06), 0.6, 0.5),
        "bronze": make_plain_material("M_GateBronze", (0.42, 0.26, 0.09), 0.8, 0.35),
        "glass": make_lantern_glass(),
    }


def make_lantern_glass():
    material = make_plain_material("M_GateLantern", (1.0, 0.82, 0.5), 0.0, 0.3)
    shader = material.node_tree.nodes["Principled BSDF"]

    shader.inputs["Emission Color"].default_value = (1.0, 0.72, 0.36, 1.0)
    shader.inputs["Emission Strength"].default_value = 1.2

    return material


def bevel(mesh_object, width: float) -> None:
    """Worn edge on a block: catches the light instead of ending in a knife edge."""
    modifier = mesh_object.modifiers.new("worn", "BEVEL")

    modifier.width = width
    modifier.segments = 1
    modifier.limit_method = "ANGLE"
    bpy.context.view_layer.objects.active = mesh_object
    bpy.ops.object.modifier_apply(modifier="worn")


def worn_span(name: str, minimum: tuple, maximum: tuple, material, width: float = 0.04):
    block = make_span(name, minimum, maximum, material)

    bevel(block, width)

    return block


def make_gable_roof(name: str, x_span: tuple, half_depth: float, eaves: float, rise: float, material) -> None:
    """Solid tiled gable along X."""
    profile = [(-half_depth, eaves - 0.1), (half_depth, eaves - 0.1), (half_depth, eaves), (0.0, eaves + rise), (-half_depth, eaves)]
    roof_bmesh = bmesh.new()
    ends = [[roof_bmesh.verts.new((x, y, z)) for y, z in profile] for x in x_span]

    roof_bmesh.faces.new(ends[0])
    roof_bmesh.faces.new(list(reversed(ends[1])))

    for index in range(len(profile)):
        following = (index + 1) % len(profile)

        roof_bmesh.faces.new([ends[0][index], ends[1][index], ends[1][following], ends[0][following]])

    bmesh.ops.recalc_face_normals(roof_bmesh, faces=roof_bmesh.faces)
    object_from_bmesh(name, roof_bmesh, material)

    ridge = make_cylinder(f"{name}Ridge", (0, 0, 0), 0.11, x_span[1] - x_span[0] + 0.1, 8, material)
    ridge.matrix_world = Matrix.Translation((x_span[0] - 0.05, 0.0, eaves + rise)) @ Matrix.Rotation(math.pi / 2.0, 4, "Y")


def build_pier(name: str, center_x: float, width: float, materials: dict) -> None:
    half_width, half_depth = width / 2.0, PIER_DEPTH / 2.0
    left, right = center_x - half_width, center_x + half_width
    quoin_count = int((WALL_TOP - PLINTH_HEIGHT) / QUOIN_HEIGHT)

    make_span(f"{name}Shaft", (left, -half_depth, -GROUND_SINK), (right, half_depth, WALL_TOP), materials["stone"])
    worn_span(f"{name}Plinth", (left - 0.14, -half_depth - 0.14, -GROUND_SINK), (right + 0.14, half_depth + 0.14, PLINTH_HEIGHT), materials["trim"], 0.07)
    worn_span(f"{name}Impost", (left - 0.12, -half_depth - 0.12, SPRING_HEIGHT - 0.28), (right + 0.12, half_depth + 0.12, SPRING_HEIGHT), materials["trim"])

    for index in range(quoin_count * 4):
        row, corner = divmod(index, 4)
        side_x, side_y = (1 if corner % 2 else -1), (1 if corner // 2 else -1)
        is_long = (row + corner + corner // 2) % 2
        reach_x, reach_y = (0.52, 0.34) if is_long else (0.34, 0.52)
        bottom = PLINTH_HEIGHT + row * QUOIN_HEIGHT
        corner_x, corner_y = center_x + side_x * (half_width + 0.035), side_y * (half_depth + 0.035)
        far_x, far_y = corner_x - side_x * reach_x, corner_y - side_y * reach_y

        if SPRING_HEIGHT - 0.3 < bottom + QUOIN_HEIGHT and bottom < SPRING_HEIGHT:
            continue

        worn_span(f"{name}Quoin{index}", (min(corner_x, far_x), min(corner_y, far_y), bottom + 0.015), (max(corner_x, far_x), max(corner_y, far_y), bottom + QUOIN_HEIGHT - 0.015), materials["trim"], 0.03)

    make_span(f"{name}-colonly", (left - 0.1, -half_depth - 0.1, -GROUND_SINK), (right + 0.1, half_depth + 0.1, WALL_TOP), None)


def build_arches(materials: dict) -> None:
    inner, outer = MIDDLE_PIER_WIDTH / 2.0, OPENING_HALF_WIDTH
    span = outer - inner
    center_height, radius, half_angle = segmental_arc(span, SPRING_HEIGHT, ARCH_RISE)
    wall = make_span("ArchWall", (-outer, -ARCH_WALL_DEPTH / 2.0, SPRING_HEIGHT - 0.6), (outer, ARCH_WALL_DEPTH / 2.0, WALL_TOP), materials["stone"])
    cutters = []

    for side in (-1, 1):
        middle = side * (inner + outer) / 2.0
        profile = [(x + middle, z) for x, z in segmental_arch_profile(span, SPRING_HEIGHT, ARCH_RISE, 20)]

        cutters.append(make_profile_prism(f"ArchCut{side}", profile, 6.0, Matrix.Translation((0.0, -3.0, 0.0)), materials["stone"]))

        for face in (0.0, math.pi):
            frame = Matrix.Translation((middle, 0.0, 0.0)) @ Matrix.Rotation(face, 4, "Z")

            make_voussoirs(f"Voussoir{side}{int(face)}", Vector((0.0, 0.0, center_height)), radius - 0.04, math.pi / 2.0 - half_angle, math.pi / 2.0 + half_angle, 21, 0.62, -ARCH_WALL_DEPTH / 2.0 - 0.09, 0.4, materials["trim"], frame)
            keystone = worn_span(f"Keystone{side}{int(face)}", (-0.3, -ARCH_WALL_DEPTH / 2.0 - 0.24, SPRING_HEIGHT + ARCH_RISE - 0.14), (0.3, -0.3, SPRING_HEIGHT + ARCH_RISE + 0.82), materials["trim"], 0.06)
            keystone.matrix_world = frame

    carve(wall, cutters)
    top_half = OPENING_HALF_WIDTH + SIDE_PIER_WIDTH + 0.1
    worn_span("StringCourse", (-top_half, -PIER_DEPTH / 2.0 - 0.16, WALL_TOP - 0.02), (top_half, PIER_DEPTH / 2.0 + 0.16, WALL_TOP + 0.2), materials["trim"])
    make_span("Lintel-colonly", (-outer, -ARCH_WALL_DEPTH / 2.0, SPRING_HEIGHT + ARCH_RISE), (outer, ARCH_WALL_DEPTH / 2.0, WALL_TOP), None)


def build_top(materials: dict) -> None:
    """Tiled gable over the arches, broken in the middle by the bell gable."""
    eaves = WALL_TOP + 0.22
    half_depth = PIER_DEPTH / 2.0 + ROOF_OVERHANG
    outer = OPENING_HALF_WIDTH + SIDE_PIER_WIDTH + ROOF_OVERHANG
    gable_half = BELL_GABLE_WIDTH / 2.0
    opening_width, opening_spring = BELL_OPENING
    sill = eaves + 0.75

    make_gable_roof("RoofWest", (-outer, -gable_half + 0.05), half_depth, eaves, ROOF_RISE, materials["roof"])
    make_gable_roof("RoofEast", (gable_half - 0.05, outer), half_depth, eaves, ROOF_RISE, materials["roof"])

    gable = make_span("BellGable", (-gable_half, -0.55, WALL_TOP), (gable_half, 0.55, BELL_GABLE_TOP), materials["stone"])
    profile = [(x, z + sill) for x, z in segmental_arch_profile(opening_width, opening_spring, opening_width / 2.0 - 0.02, 12)]
    carve(gable, [make_profile_prism("BellCut", profile, 4.0, Matrix.Translation((0.0, 2.0, 0.0)), materials["stone"])])
    worn_span("BellSill", (-gable_half - 0.12, -0.7, sill - 0.2), (gable_half + 0.12, 0.7, sill), materials["trim"])
    worn_span("BellCornice", (-gable_half - 0.16, -0.72, BELL_GABLE_TOP - 0.05), (gable_half + 0.16, 0.72, BELL_GABLE_TOP + 0.17), materials["trim"])
    make_gable_roof("BellRoof", (-gable_half - 0.3, gable_half + 0.3), 0.95, BELL_GABLE_TOP + 0.19, 0.6, materials["roof"])

    for side in (-1, 1):
        worn_span(f"BellPilaster{side}", (side * gable_half - 0.22, -0.64, WALL_TOP + 0.2), (side * gable_half + 0.22, 0.64, BELL_GABLE_TOP), materials["trim"])
        make_lathe(f"SidePinnacle{side}", (side * (OPENING_HALF_WIDTH + SIDE_PIER_WIDTH / 2.0), 0.0, eaves + ROOF_RISE - 0.1), [(0.3, 0.0), (0.3, 0.18), (0.16, 0.3), (0.13, 0.42), (0.28, 0.62), (0.3, 0.8), (0.2, 1.0), (0.05, 1.12), (0.0, 1.3)], 12, materials["trim"])

    bell_top = sill + opening_spring + 0.32
    make_lathe("Bell", (0.0, 0.0, bell_top - 0.95), [(0.0, 0.12), (0.4, 0.02), (0.44, 0.0), (0.41, 0.1), (0.3, 0.32), (0.25, 0.6), (0.17, 0.76), (0.0, 0.8)], 16, materials["bronze"])
    make_box("BellYoke", (0.0, 0.0, bell_top - 0.08), (opening_width + 0.1, 0.16, 0.18), materials["wood"])
    make_cylinder("BellClapper", (0.0, 0.0, bell_top - 1.06), 0.06, 0.2, 8, materials["iron"])

    vane_base = BELL_GABLE_TOP + 0.75
    make_cylinder("VaneRod", (0.0, 0.0, vane_base), 0.025, 1.25, 6, materials["iron"])
    make_sphere("VaneBall", (0.0, 0.0, vane_base + 0.42), 0.09, materials["bronze"])
    make_box("VaneTail", (-0.3, 0.0, vane_base + 1.0), (0.34, 0.02, 0.26), materials["iron"])
    make_box("VaneArm", (0.0, 0.0, vane_base + 1.0), (1.0, 0.025, 0.035), materials["iron"])
    tip = make_box("VaneTip", (0.0, 0.0, 0.0), (0.17, 0.025, 0.17), materials["iron"])
    tip.matrix_world = Matrix.Translation((0.5, 0.0, vane_base + 1.0)) @ Matrix.Rotation(math.pi / 4.0, 4, "Y")


def build_lantern(name: str, base: tuple, outward: float, materials: dict) -> None:
    """Iron lantern hanging from a bracket on a pier face; outward = -1 (outside, -Y) or 1."""
    x, y, z = base
    lamp_y = y + outward * 0.62

    make_box(f"{name}Plate", (x, y + outward * 0.03, z), (0.16, 0.06, 0.62), materials["iron"])
    make_box(f"{name}Arm", (x, (y + lamp_y) / 2.0, z + 0.22), (0.05, abs(lamp_y - y) + 0.1, 0.05), materials["iron"])
    brace = make_box(f"{name}Brace", (0, 0, 0), (0.035, 0.62, 0.035), materials["iron"])
    brace.matrix_world = Matrix.Translation((x, y + outward * 0.27, z + 0.02)) @ Matrix.Rotation(outward * math.radians(38.0), 4, "X")
    make_cylinder(f"{name}Chain", (x, lamp_y, z + 0.06), 0.015, 0.16, 5, materials["iron"])
    make_lathe(f"{name}Hood", (x, lamp_y, z - 0.08), [(0.24, 0.0), (0.2, 0.05), (0.06, 0.17), (0.0, 0.19)], 6, materials["iron"], False)
    make_lathe(f"{name}Glass", (x, lamp_y, z - 0.5), [(0.0, 0.0), (0.12, 0.0), (0.17, 0.42), (0.0, 0.42)], 6, materials["glass"], False)
    make_cylinder(f"{name}Foot", (x, lamp_y, z - 0.55), 0.13, 0.05, 6, materials["iron"])


def build_gate_wing(materials: dict) -> None:
    """Low wall from a pier to the field along +X, capped, with an end post and a stone ball."""
    worn_span("WingCap", (0.0, -0.33, WING_HEIGHT), (WING_LENGTH, 0.33, WING_HEIGHT + 0.15), materials["trim"], 0.05)
    worn_span("WingPost", (WING_LENGTH - 0.42, -0.42, -GROUND_SINK), (WING_LENGTH + 0.42, 0.42, WING_HEIGHT + 0.5), materials["trim"], 0.05)
    worn_span("WingPostCap", (WING_LENGTH - 0.52, -0.52, WING_HEIGHT + 0.5), (WING_LENGTH + 0.52, 0.52, WING_HEIGHT + 0.64), materials["trim"], 0.05)
    make_span("WingWall", (0.0, -0.24, -GROUND_SINK), (WING_LENGTH, 0.24, WING_HEIGHT), materials["stone"])
    make_sphere("WingBall", (WING_LENGTH, 0.0, WING_HEIGHT + 0.94), 0.34, materials["trim"])
    make_span("Wing-colonly", (0.0, -0.3, -GROUND_SINK), (WING_LENGTH + 0.42, 0.3, WING_HEIGHT + 0.15), None)


def build_town_gate(materials: dict) -> None:
    side_center = OPENING_HALF_WIDTH + SIDE_PIER_WIDTH / 2.0

    for name, center, width in (("WestPier", -side_center, SIDE_PIER_WIDTH), ("MiddlePier", 0.0, MIDDLE_PIER_WIDTH), ("EastPier", side_center, SIDE_PIER_WIDTH)):
        build_pier(name, center, width, materials)

    build_arches(materials)
    build_top(materials)

    for index, center in enumerate((-side_center, 0.0, side_center)):
        build_lantern(f"LanternOut{index}", (center, -PIER_DEPTH / 2.0, 3.0), -1, materials)
        build_lantern(f"LanternIn{index}", (center, PIER_DEPTH / 2.0, 3.0), 1, materials)


def wall_stretches() -> list:
    """(name, start, end, outward) of each stretch, in Godot x, z: the same plan as add_town_wall."""
    half = TOWN_WALL_THICKNESS / 2.0
    west, east = CITY_MIN[0] - half, CITY_MAX[0] + half
    north, south = CITY_MIN[1] - half, CITY_MAX[1] + half
    pier = SIDE_PIER_WIDTH + 0.1

    return [
        ("North", (west, north), (east, north), (0, -1)),
        ("South", (west, south), (east, south), (0, 1)),
        ("WestNorth", (west, CITY_MIN[1]), (west, AVENUE_Z[0] - pier), (-1, 0)),
        ("WestSouth", (west, AVENUE_Z[1] + pier), (west, CITY_MAX[1]), (-1, 0)),
        ("EastNorth", (east, CITY_MIN[1]), (east, AVENUE_Z[0] - pier), (1, 0)),
        ("EastMiddle", (east, AVENUE_Z[1] + pier), (east, FARM_GATE_Z[0]), (1, 0)),
        ("EastSouth", (east, FARM_GATE_Z[1]), (east, CITY_MAX[1]), (1, 0)),
    ]


def build_wall_stretch(name: str, start: tuple, end: tuple, outward: tuple, materials: dict) -> None:
    """Local frame: X along the stretch, -Y outside."""
    first, last = Vector((start[0], -start[1], 0.0)), Vector((end[0], -end[1], 0.0))
    outside = Vector((outward[0], -outward[1], 0.0))
    along = Vector((-outside.y, outside.x, 0.0))
    length = (last - first).length
    frame = Matrix.Translation((first + last) / 2.0) @ Matrix(((along.x, -outside.x, 0, 0), (along.y, -outside.y, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)))
    half, face = length / 2.0, -TOWN_WALL_THICKNESS / 2.0
    buttresses = max(int(length / BUTTRESS_SPACING), 1)
    width, depth, height = BUTTRESS_SIZE
    parts = [
        worn_span(f"{name}Plinth", (-half, face - 0.16, -STREET_DROP - GROUND_SINK), (half, face + 0.1, 0.62), materials["trim"], 0.06),
        worn_span(f"{name}Cornice", (-half, face - 0.12, TOWN_WALL_TOP - 0.02), (half, -face + 0.12, TOWN_WALL_TOP + 0.14), materials["trim"]),
    ]
    before = set(bpy.data.objects)

    make_gable_roof(f"{name}Tiles", (-half, half), TOWN_WALL_THICKNESS / 2.0 + 0.28, TOWN_WALL_TOP + 0.16, 0.42, materials["roof"])

    for index in range(buttresses):
        x = -half + length * (index + 0.5) / buttresses
        profile = [(-depth, -STREET_DROP - GROUND_SINK), (0.1, -STREET_DROP - GROUND_SINK), (0.1, height + 0.55), (-depth, height)]
        buttress_bmesh = bmesh.new()
        sides = [[buttress_bmesh.verts.new((x + offset, face + y, z)) for y, z in profile] for offset in (-width / 2.0, width / 2.0)]

        buttress_bmesh.faces.new(sides[0])
        buttress_bmesh.faces.new(list(reversed(sides[1])))

        for corner in range(4):
            following = (corner + 1) % 4
            buttress_bmesh.faces.new([sides[0][corner], sides[1][corner], sides[1][following], sides[0][following]])

        bmesh.ops.recalc_face_normals(buttress_bmesh, faces=buttress_bmesh.faces)
        bevel(object_from_bmesh(f"{name}Buttress{index}", buttress_bmesh, materials["stone"]), 0.05)
        worn_span(f"{name}ButtressFoot{index}", (x - width / 2.0 - 0.1, face - depth - 0.1, -STREET_DROP - GROUND_SINK), (x + width / 2.0 + 0.1, face, 0.7), materials["trim"], 0.06)
        make_span(f"{name}Buttress{index}-colonly", (x - width / 2.0, face - depth, -STREET_DROP), (x + width / 2.0, face, height), None)

    for part in parts + [scene_object for scene_object in bpy.data.objects if scene_object not in before]:
        part.matrix_world = frame @ part.matrix_world


def build_town_wall(materials: dict) -> None:
    for stretch in wall_stretches():
        build_wall_stretch(*stretch, materials)


def build_signpost(materials: dict) -> None:
    boards = ((2.35, math.radians(8.0), 1.15), (1.98, math.radians(196.0), 1.0), (1.62, math.radians(100.0), 0.9))

    make_lathe("Footing", (0.0, 0.0, -0.3), [(0.0, 0.0), (0.42, 0.0), (0.4, 0.42), (0.3, 0.5), (0.0, 0.5)], 7, materials["stone"], False)
    bevel(make_box("Post", (0.0, 0.0, 1.35), (0.17, 0.17, 2.7), materials["wood"]), 0.02)
    make_lathe("PostCap", (0.0, 0.0, 2.7), [(0.15, 0.0), (0.15, 0.05), (0.0, 0.2)], 4, materials["wood"], False)

    for index, (height, angle, length) in enumerate(boards):
        outline = [(0.08, -0.13), (length - 0.2, -0.13), (length, 0.0), (length - 0.2, 0.13), (0.08, 0.13), (-0.28, 0.11), (-0.28, -0.11)]
        tilt = Matrix.Rotation(math.radians((-3.0, 4.0, 2.0)[index]), 4, "Y")
        frame = Matrix.Rotation(angle, 4, "Z") @ Matrix.Translation((0.0, -0.1, height)) @ tilt

        bevel(make_profile_prism(f"Board{index}", outline, 0.05, frame, materials["wood"]), 0.012)

        for nail in (-0.06, 0.06):
            stud = make_sphere(f"Nail{index}{nail}", (0, 0, 0), 0.018, materials["iron"])
            stud.matrix_world = frame @ Matrix.Translation((0.0, -0.06, nail))

    make_cylinder("Signpost-colonly", (0, 0, 0), 0.2, 2.8, 8, None)


PROPS = {"town_gate": build_town_gate, "gate_wing": build_gate_wing, "town_wall": build_town_wall, "signpost": build_signpost}


def merge_wall_by_stretch() -> None:
    """One object per stretch and material, so a stretch out of sight is not drawn."""
    for name, *_ in wall_stretches():
        groups = {}

        for scene_object in [item for item in bpy.data.objects if item.name.startswith(name) and not item.name.endswith("-colonly")]:
            groups.setdefault(scene_object.data.materials[0].name, []).append(scene_object)

        for material_name, members in groups.items():
            with bpy.context.temp_override(active_object=members[0], selected_editable_objects=members):
                bpy.ops.object.join()

            members[0].name = f"Wall{name}{material_name.removeprefix('M_')}"


def build_prop(prop_name: str) -> Path:
    output_path = OUTPUT_DIR / f"{prop_name}.gltf"

    bpy.ops.wm.read_factory_settings(use_empty=True)
    PROPS[prop_name](build_materials())
    bpy.context.view_layer.update()

    for mesh_object in [item for item in bpy.data.objects if item.type == "MESH" and item.data.materials]:
        map_uvs_per_face(mesh_object, TILE_SIZES.get(mesh_object.data.materials[0].name, 2.0))

    if prop_name == "town_wall":
        merge_wall_by_stretch()
    else:
        merge_meshes_by_material(prop_name.title().replace("_", ""))

    bpy.ops.export_scene.gltf(filepath=str(output_path), export_format="GLTF_SEPARATE", export_texture_dir="textures", export_yup=True)
    print("TRIS", prop_name, sum(len(polygon.vertices) - 2 for item in bpy.data.objects if item.type == "MESH" and not item.name.endswith("-colonly") for polygon in item.data.polygons))

    return output_path


if __name__ == "__main__":
    script_arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

    for requested_prop in script_arguments or list(PROPS):
        print(f"BUILT {requested_prop} -> {build_prop(requested_prop)}")
