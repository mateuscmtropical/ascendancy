"""The living armour of the knight's dungeon (Creature.Species.LIVING_ARMOR): art/creatures/living_armor/
living_armor_body.glb, skinned to the hero's 65-bone skeleton so every sword-and-buckler clip of the bandit fits it.

It is hollow, like Dragon Quest's Restless Armour, D&D's Animated Armor and Alphonse of Fullmetal Alchemist: the plates
come from the forsworn knight's (boss_knight_armor.py, imported, never edited) and the hero's body they were shaped
on is deleted before export, so nothing is inside. The upper arms have no mail: between the shoulder cup and the elbow
there is only air, and through the neck and the eye slit one sees the void (M_ArmorVoid). Two cold blue sparks float
behind the slit (M_ArmorEyes): LivingArmorModel lights them when it wakes. No horns, spikes or cape: a plain bucket
helm, round shoulder cups and one rag of tabard, so the knight still stands apart from his garrison. Worn grey iron
with rusty rims; colours are the Claude's, linear.

Usage (Colab, ferramentas/colab/blender.sh, no packs):
  blender -b --factory-startup -P tools_src/build_living_armor.py [-- no-preview]

Without no-preview it also renders four conference views (Cycles, CPU) into docs/review/armaduras (not committed).
"""

import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy
from mathutils import Vector, noise

sys.path.insert(0, str(Path(__file__).resolve().parent))

import boss_knight_armor as armor  # noqa: E402
import build_apparel as apparel  # noqa: E402

OUTPUT = apparel.PROJECT_DIR / "art" / "creatures" / "living_armor" / "living_armor_body.glb"
REVIEW = apparel.PROJECT_DIR / "docs" / "review" / "armaduras"
VOID, EYES = "M_ArmorVoid", "M_ArmorEyes"
# linear colour, roughness, metal; the knight's own module globals are pointed at these before his plates are made
apparel.CLOTH.update({
    "M_ArmorPlate": ((0.17, 0.172, 0.18), 0.62, 0.75),  # the wear (vertex colour) darkens it to about half
    "M_ArmorRim": ((0.14, 0.06, 0.024), 0.8, 0.45),
    "M_ArmorMail": ((0.04, 0.04, 0.045), 0.75, 0.5),
    "M_ArmorCloth": ((0.025, 0.03, 0.022), 0.95, 0.0),
    "M_ArmorLeather": ((0.04, 0.025, 0.015), 0.8, 0.0),
    VOID: ((0.002, 0.002, 0.003), 1.0, 0.0),
    EYES: ((0.08, 0.32, 1.0), 0.5, 0.0),
})
armor.PLATE, armor.RIM, armor.MAIL = "M_ArmorPlate", "M_ArmorRim", "M_ArmorMail"
armor.TABARD, armor.LEATHER, armor.EYES = "M_ArmorCloth", "M_ArmorLeather", EYES
EYE_GLOW = 2.0
EYE_HALF = (0.008, 0.004)  # half width and half height of each spark, m
TRIANGLE_BUDGET = 9800
SMALL_PIECE = 260  # triangles; lighter pieces are left alone
SMALL_ISLAND = 200  # vertices; a buckle or a strap of the boot
KEPT = ("greva", "coxotes")  # the body's own few faces: any fewer and their ends turn into spikes
DENT_DEPTH = 0.03  # m, at the peak of the noise
UV_METERS = 0.6
NORMAL = apparel.PROJECT_DIR / "art" / "town" / "textures" / "T_Plaster_Normal.png"
SLIT = -0.105
SLIT_HALF = 0.012


def helm(armature, meshes: dict) -> list:
    """A bucket helm: straight walls, a flat crown, one slit across the face and the void behind it."""
    heads = [obj.matrix_world @ vertex.co for key, obj in meshes.items() if key.startswith("Head") for vertex in obj.data.vertices]
    low = Vector([min(point[axis] for point in heads) for axis in range(3)])
    high = Vector([max(point[axis] for point in heads) for axis in range(3)])
    center, top = (low + high) / 2.0, high.z
    half_x, half_y = (high.x - low.x) / 2.0 + 0.016, (high.y - low.y) / 2.0 + 0.016
    head = armor.only("Head")

    def wall(height: float, grow: float) -> list:
        return armor.hoop(center, half_x * grow, half_y * grow, top + height, 24)

    lower = [wall(-0.235, 0.88), wall(-0.17, 0.98), wall(SLIT - SLIT_HALF, 1.0)]
    upper = [wall(SLIT + SLIT_HALF, 1.0), wall(-0.01, 1.0), wall(0.018, 0.92), wall(0.03, 0.55), wall(0.034, 0.05)]

    return [
        armor.plate(armature, "elmo_baixo", lower, head, armor.PLATE),
        armor.plate(armature, "elmo_alto", upper, head, armor.PLATE),
        armor.plate(armature, "elmo_fundo", [wall(SLIT - 0.03, 0.9), wall(SLIT + 0.03, 0.9)], head, VOID, True, 0.0),
        armor.plate(armature, "elmo_aro", [wall(SLIT + SLIT_HALF, 1.03), wall(SLIT + 0.03, 1.035)], head, armor.RIM),
        armor.plate(armature, "elmo_gola", [wall(-0.241, 0.9), wall(-0.221, 0.92)], head, armor.RIM),
        *eyes(armature, center, half_y, top + SLIT),
    ]


def eyes(armature, center: Vector, half_y: float, height: float) -> list:
    """Two small sparks deep in the slit, the black of the void all round them."""
    wide, tall = EYE_HALF
    spots = [Vector((center.x + side * 0.032, center.y - half_y * 0.95, height)) for side in (-1.0, 1.0)]

    return [
        armor.plate(armature, "olho", [[spot + Vector((x * wide, 0.0, z)) for x in (-1.0, 0.0, 1.0)] for z in (-tall, tall)], armor.only("Head"), EYES, False, 0.0)
        for spot in spots
    ]


def shoulders(armature) -> list:
    """Two round cups a side, no spikes and no neck guard."""
    pieces = []

    for side in ("l", "r"):
        joint, elbow = apparel.bone_head(armature, f"upperarm_{side}"), apparel.bone_head(armature, f"lowerarm_{side}")
        out = Vector((math.copysign(1.0, joint.x), 0.0, 0.0))
        up = (Vector((0.0, 0.0, 1.0)) + out * 0.55).normalized()
        top, second = joint + Vector((out.x * 0.012, 0.0, 0.05)), joint + (elbow - joint).normalized() * 0.08 + out * 0.01
        held, swung = armor.only(f"upperarm_{side}", f"clavicle_{side}"), armor.only(f"upperarm_{side}")
        pieces += [
            armor.dome(armature, "ombro_a", top, up, 0.15, 0.09, held, armor.PLATE),
            armor.rim(armature, top, up, 0.15, 0.09, held),
            armor.dome(armature, "ombro_b", second, up.lerp(out, 0.45), 0.115, 0.07, swung, armor.PLATE),
        ]

    return pieces


def build() -> list:
    armature, meshes = apparel.load_body("Male")
    body, sleeves, legs, feet = (apparel.part(meshes, "Male", word) for word in ("Body", "Arms", "Legs", "Feet"))
    calf, pelvis = apparel.bone_head(armature, "calf_l").z, apparel.bone_head(armature, "pelvis")
    _, _, hip_y = apparel.body_ring([legs], pelvis.z, 0.05)

    armor.drop_trinkets(body)
    made = [
        *armor.trunk(armature, body, legs), *armor.limbs(armature, sleeves, legs, feet), *shoulders(armature),
        *helm(armature, meshes), armor.hanging_sheet(armature, "tabardo", pelvis, -(hip_y + 0.088), 0.115, calf - 0.05, 9),
    ]
    # hollow: the upper arms' mail and the whole body under the plates go; the trousers' end that
    # passed for greaves too, under the ones made here
    mail = [piece for piece in made if piece.name.startswith(("bracais", "grevas"))]
    made = [piece for piece in made if piece not in mail] + [greave(armature, feet, side) for side in ("l", "r")]
    cut_boots(next(piece for piece in made if piece.name.startswith("escarpes")), apparel.bone_head(armature, "foot_l").z + 0.06)

    for obj in mail + list(meshes.values()):
        bpy.data.objects.remove(obj, do_unlink=True)

    lighten(made)

    for piece in made:
        dent(piece)

    return [armature, export(armature, made)]


def greave(armature, boots, side: str):
    """A closed plate round the shin, from under the knee to the ankle, sized on the body's own boot."""
    knee, ankle = apparel.bone_head(armature, f"calf_{side}"), apparel.bone_head(armature, f"foot_{side}")
    spots = [boots.matrix_world @ vertex.co for vertex in boots.data.vertices]
    leg = [spot for spot in spots if spot.x * knee.x > 0.0]
    rows = [shin_hoop(leg, knee.lerp(ankle, share).z) for share in (0.04, 0.2, 0.42, 0.66, 0.84)]

    return armor.plate(armature, "greva", rows, armor.only(f"calf_{side}"), armor.PLATE)


def shin_hoop(leg: list, height: float) -> list:
    near = [spot for spot in leg if abs(spot.z - height) < 0.035]
    low_x, high_x = min(spot.x for spot in near), max(spot.x for spot in near)
    low_y, high_y = min(spot.y for spot in near), max(spot.y for spot in near)
    center = Vector(((low_x + high_x) / 2.0, (low_y + high_y) / 2.0, height))

    return armor.hoop(center, (high_x - low_x) / 2.0, (high_y - low_y) / 2.0, height, 14)


def cut_boots(boots, height: float) -> None:
    """Keeps only the foot: the boot's shaft and its loose buckles and straps, crushed into spikes by the decimation, go."""
    mesh = bmesh.new()
    mesh.from_mesh(boots.data)
    bmesh.ops.remove_doubles(mesh, verts=mesh.verts, dist=0.0005)
    left = set(mesh.verts)
    doomed = []

    while left:
        island = island_of(left.pop())
        left -= island
        doomed += [vertex for vertex in island if len(island) < SMALL_ISLAND or (boots.matrix_world @ vertex.co).z > height]

    bmesh.ops.delete(mesh, geom=doomed, context="VERTS")
    # only now the seam the shell pushed open: sooner, it would glue the buckles to the boot
    bmesh.ops.remove_doubles(mesh, verts=mesh.verts, dist=0.008 / boots.matrix_world.to_scale().x)
    mesh.to_mesh(boots.data)
    mesh.free()


def island_of(seed) -> set:
    found, edge = {seed}, [seed]

    while edge:
        edge = [edge_.other_vert(vertex) for vertex in edge for edge_ in vertex.link_edges if edge_.other_vert(vertex) not in found]
        found.update(edge)

    return found


def triangles_of(obj) -> int:
    return sum(len(polygon.vertices) - 2 for polygon in obj.data.polygons)


def lighten(pieces: list) -> None:
    """Brings the whole shell to about TRIANGLE_BUDGET: the heavy pieces share what the small ones leave."""
    heavy = [piece for piece in pieces if triangles_of(piece) > SMALL_PIECE and not piece.name.startswith(KEPT)]
    left = TRIANGLE_BUDGET - sum(triangles_of(piece) for piece in pieces if piece not in heavy)
    # the square root spares the middling pieces: the sabatons, by far the heaviest, give the most
    weight = sum(math.sqrt(triangles_of(piece)) for piece in heavy)

    for piece in heavy:
        before = triangles_of(piece)
        # the crisp edges come split: decimating them apart tears the sheet open, so they are welded first
        weld = piece.modifiers.new("Weld", "WELD")
        weld.merge_threshold = 0.0005

        with bpy.context.temp_override(object=piece, active_object=piece):
            armor.apply_first("Weld")
            modifier = piece.modifiers.new("Decimate", "DECIMATE")
            modifier.ratio = min(1.0, left * math.sqrt(before) / weight / before)
            armor.apply_first("Decimate")
            edge = piece.modifiers.new("Edge", "EDGE_SPLIT")
            edge.split_angle = armor.CREASE
            armor.apply_first("Edge")

        print(f"PIECE {piece.name} {before} -> {triangles_of(piece)}")


def dent(piece) -> None:
    """Shallow dents: the sheet sinks toward its own middle where a slow noise peaks."""
    if piece.data.materials[0].name != armor.PLATE:
        return

    points = [vertex.co for vertex in piece.data.vertices]
    middle = sum(points, Vector()) / len(points)

    for vertex in piece.data.vertices:
        depth = max(0.0, noise.noise(vertex.co * 11.0) - 0.25) * DENT_DEPTH
        vertex.co += (middle - vertex.co).normalized() * depth


def wear(shell) -> None:
    """Vertex colour (times the material's): dull iron, bare metal along the edges, rust in patches and running down."""
    mesh = shell.data
    colors = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    counted = {}

    for key in (key for polygon in mesh.polygons for key in polygon.edge_keys):
        counted[key] = counted.get(key, 0) + 1

    on_edge = {index for key, uses in counted.items() if uses == 1 for index in key}
    clean = {index for polygon in mesh.polygons if shell.material_slots[polygon.material_index].name in (VOID, EYES) for index in polygon.vertices}

    for vertex in mesh.vertices:
        colors.data[vertex.index].color = (1.0, 1.0, 1.0, 1.0) if vertex.index in clean else worn(vertex.co, vertex.index in on_edge)

    mesh.color_attributes.active_color = colors
    mesh.color_attributes.render_color_index = 0


def worn(spot: Vector, is_edge: bool) -> tuple:
    rust = noise.noise(spot * 9.0) + 0.5 * noise.noise(Vector((spot.x * 34.0, spot.y * 34.0, spot.z * 7.0)))
    share = min(1.0, max(0.0, (rust - 0.12) * 3.0))
    iron = (0.95 if is_edge else 0.5) + 0.16 * noise.noise(spot * 23.0)
    base, stain = Vector((iron, iron, iron)), Vector((0.52, 0.27, 0.13))

    return (*[min(1.0, max(0.05, value)) for value in base.lerp(stain, share)], 1.0)


def unwrap(shell) -> None:
    """Box mapping in repeats of UV_METERS, for the game's dent and scratch texture (LivingArmorModel)."""
    mesh = shell.data
    layer = mesh.uv_layers.new(name="UVMap")

    for polygon in mesh.polygons:
        axis = max(range(3), key=lambda index: abs(polygon.normal[index]))
        across, up = [(1, 2), (0, 2), (0, 1)][axis]
        for loop in polygon.loop_indices:
            spot = mesh.vertices[mesh.loops[loop].vertex_index].co
            layer.data[loop].uv = (spot[across] / UV_METERS, spot[up] / UV_METERS)


def export(armature, pieces: list):
    for obj in pieces:
        for layer in list(obj.data.uv_layers):
            obj.data.uv_layers.remove(layer)

        for attribute in list(obj.data.color_attributes):
            obj.data.color_attributes.remove(attribute)

    with bpy.context.temp_override(active_object=pieces[0], selected_editable_objects=pieces):
        bpy.ops.object.join()

    shell = pieces[0]
    shell.name = "LivingArmor"
    unwrap(shell)
    wear(shell)
    bpy.data.materials[VOID].node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0.0
    glow = bpy.data.materials[EYES].node_tree.nodes["Principled BSDF"]
    glow.inputs["Emission Color"].default_value = (*apparel.CLOTH[EYES][0], 1.0)
    glow.inputs["Emission Strength"].default_value = EYE_GLOW
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    shell.select_set(True)
    armature.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(OUTPUT), export_format="GLB", use_selection=True, export_skins=True, export_animations=False,
        export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False,
    )
    triangles = triangles_of(shell)
    print(f"BUILT living_armor_body: {triangles} triangles, {len(shell.material_slots)} materials")

    return shell


# ---------- conference renders ----------

VIEWS = {  # name: camera spot, aim, lens (mm)
    "front": (Vector((0.0, -4.4, 1.05)), Vector((0.0, 0.0, 0.92)), 50.0),
    "three_quarter": (Vector((2.9, -3.2, 1.35)), Vector((0.0, 0.0, 0.92)), 50.0),
    "side": (Vector((4.4, 0.0, 1.15)), Vector((0.0, 0.0, 0.95)), 50.0),
    "visor": (Vector((0.35, -1.25, 1.66)), Vector((0.0, 0.0, 1.6)), 70.0),
    "knees": (Vector((1.1, 1.3, 0.75)), Vector((0.0, 0.0, 0.5)), 60.0),
}


def light(name: str, kind: str, spot: Vector, energy: float, color: tuple, size: float = 1.0) -> None:
    data = bpy.data.lights.new(name, kind)
    data.energy, data.color = energy, color

    if kind == "AREA":
        data.size = size

    lamp = bpy.data.objects.new(name, data)
    lamp.location = spot
    lamp.rotation_euler = (-spot).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(lamp)


def show_wear() -> None:
    """Only for the render: the vertex colour and the normal texture the game adds."""
    for name in (armor.PLATE, armor.RIM):
        nodes, links = bpy.data.materials[name].node_tree.nodes, bpy.data.materials[name].node_tree.links
        shader = nodes["Principled BSDF"]
        tint, mix = nodes.new("ShaderNodeVertexColor"), nodes.new("ShaderNodeMix")
        image, bump = nodes.new("ShaderNodeTexImage"), nodes.new("ShaderNodeNormalMap")
        mix.data_type, mix.blend_type, mix.inputs["Factor"].default_value = "RGBA", "MULTIPLY", 1.0
        mix.inputs[6].default_value = shader.inputs["Base Color"].default_value
        tint.layer_name = "Color"
        image.image = bpy.data.images.load(str(NORMAL))
        image.image.colorspace_settings.name = "Non-Color"
        links.new(tint.outputs["Color"], mix.inputs[7])
        links.new(mix.outputs[2], shader.inputs["Base Color"])
        links.new(image.outputs["Color"], bump.inputs["Color"])
        links.new(bump.outputs["Normal"], shader.inputs["Normal"])


def preview() -> None:
    """Cycles on the CPU: a warm key, a cold rim from behind that shows through the hollow, a grey floor."""
    scene = bpy.context.scene
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    world = bpy.data.worlds.new("World")

    scene.collection.objects.link(camera)
    scene.camera = camera
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    scene.render.resolution_x, scene.render.resolution_y = 720, 960
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.02, 0.022, 0.026, 1.0)
    scene.world = world
    bpy.ops.mesh.primitive_plane_add(size=12.0)
    light("Key", "AREA", Vector((2.5, -3.0, 3.2)), 300.0, (1.0, 0.86, 0.7), 2.0)
    light("Rim", "AREA", Vector((-1.5, 3.2, 2.2)), 700.0, (0.6, 0.75, 1.0), 1.5)
    REVIEW.mkdir(parents=True, exist_ok=True)
    tiles = []

    for name, (spot, aim, lens) in VIEWS.items():
        camera.location = spot
        camera.rotation_euler = (aim - spot).to_track_quat("-Z", "Y").to_euler()
        camera.data.lens = lens
        scene.render.filepath = str(REVIEW / f"living_armor_{name}.png")
        bpy.ops.render.render(write_still=True)
        tiles.append(read_pixels(scene.render.filepath))
        print(f"RENDER {name}")

    write_sheet(tiles, REVIEW / "living_armor_sheet.png")


def read_pixels(path: str):
    image = bpy.data.images.load(path)
    pixels = numpy.empty(image.size[0] * image.size[1] * 4, dtype=numpy.float32)
    image.pixels.foreach_get(pixels)
    tile = pixels.reshape(image.size[1], image.size[0], 4)
    bpy.data.images.remove(image)

    return tile


def write_sheet(tiles: list, path: Path) -> None:
    """The views side by side in one picture (one file to bring back from the Colab)."""
    strip = numpy.concatenate(tiles, axis=1)
    sheet = bpy.data.images.new("sheet", strip.shape[1], strip.shape[0], alpha=True)
    sheet.pixels.foreach_set(strip.ravel())
    sheet.filepath_raw = str(path)
    sheet.file_format = "PNG"
    sheet.save()


if __name__ == "__main__":
    build()

    if "no-preview" not in sys.argv:
        show_wear()
        preview()
