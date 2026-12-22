"""Renders the parts of Old Barrow standing, for a look before the game (build_old_barrow.py --preview <folder>)."""

import math
from pathlib import Path

import bpy
from mathutils import Vector

FOLDER = Path(__file__).resolve().parent.parent / "art" / "old_barrow"
# part -> places (x, y, z in game axes, turn around y, turn around x, scale)
POSE = {
    "shell": [((0, 0, 0), 0, 0, 1)],
    "belly": [((0, 0, 0), 0, 0, 1)],
    "deck": [((0, 0, 0), 0, 0, 1)],
    "neck": [((0, 6.2, 14.4), 0, 6, 1.0), ((0, 6.0, 16.2), 0, 10, 0.94), ((0, 5.7, 17.9), 0, 14, 0.88)],
    "head": [((0, 5.35, 19.4), 0, 8, 1)],
    "jaw": [((0, 4.6, 20.3), 0, 12, 1)],
    "lid": [((1.2, 5.75, 21.95), 0, -2, 1), ((-1.2, 5.75, 21.95), 0, -2, 1)],
    "leg_upper": [((x, 8.8, z), 0, turn, 1) for x, z, turn in ((6.2, 9.0, -14), (-6.2, 9.0, 12), (6.2, -9.0, 10), (-6.2, -9.0, -12))],
    "leg_lower": [((x, 4.4, z), 0, turn, 1) for x, z, turn in ((6.2, 10.1, 8), (-6.2, 8.1, 4), (6.2, -9.8, 6), (-6.2, -8.0, 8))],
    "foot": [((x, 0.9, z), 0, 0, 1) for x, z in ((6.2, 9.6), (-6.2, 7.9), (6.2, -10.2), (-6.2, -8.5))],
    "tail": [((0, 9.3 - 0.45 * index, -17.4 - 2.0 * index), 0, -12, 2.0 - 0.2 * index) for index in range(7)],
    "tail_club": [((0, 6.1, -31.6), 0, -10, 1.0)],
    "basket": [((5.2, 3.0, -20.6), 0, 0, 1)],
    "bell": [((0, 16, 10.6), 0, 0, 1)],
}
VIEWS = {
    "side": ((44, 10, 6), (0, 8, 0), 34),
    "front": ((16, 5, 40), (0, 8, 8), 34),
    "face": ((7, 5.5, 29), (0, 5.4, 20.5), 40),
    "rear": ((-18, 15, -42), (0, 9, -8), 34),
    "deck": ((17, 27, -22), (0, 16, 0), 34),
    "ground": ((10, 1.7, 30), (0, 9, 6), 24),
}


def blend(point) -> Vector:
    return Vector((point[0], -point[2], point[1]))


def painted() -> bpy.types.Material:
    material = bpy.data.materials.new("Painted")
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    tint = nodes.new("ShaderNodeVertexColor")
    tint.layer_name = "Color"
    nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.95
    links.new(tint.outputs[0], nodes["Principled BSDF"].inputs["Base Color"])

    return material


def render(folder: Path) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene, paint = bpy.context.scene, painted()

    for name, places in POSE.items():
        bpy.ops.import_scene.gltf(filepath=str(FOLDER / f"{name}.gltf"))
        source = next(item for item in bpy.context.selected_objects if item.type == "MESH")
        layer = source.data.color_attributes[0]
        layer.name = "Color"
        source.data.materials.clear()
        source.data.materials.append(paint)

        for index, (spot, turn, tilt, scale) in enumerate(places):
            item = source if index == 0 else source.copy()
            if index:
                scene.collection.objects.link(item)
            item.rotation_mode = "XYZ"
            item.location, item.rotation_euler, item.scale = blend(spot), (math.radians(tilt), 0.0, math.radians(turn)), (scale,) * 3

    bpy.ops.mesh.primitive_plane_add(size=300)
    ground = bpy.data.materials.new("Ground")
    ground.use_nodes = True
    ground.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.2, 0.34, 0.08, 1.0)
    bpy.context.object.data.materials.append(ground)
    # A person for scale.
    bpy.ops.mesh.primitive_cylinder_add(radius=0.3, depth=1.8, location=blend((9, 0.9, 20)))
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy, sun.data.angle, sun.rotation_euler = 4.0, 0.03, (math.radians(48), 0, math.radians(40))
    scene.collection.objects.link(sun)
    scene.world = bpy.data.worlds.new("Sky")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.45, 0.62, 0.9, 1.0)
    scene.world.node_tree.nodes["Background"].inputs[1].default_value = 0.8
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    camera.data.clip_end = 1000
    scene.collection.objects.link(camera)
    scene.camera = camera
    scene.render.engine = "CYCLES"
    scene.cycles.samples, scene.cycles.use_denoising = 24, False
    scene.view_settings.view_transform = "Standard"
    use_gpu(scene)
    scene.render.resolution_x, scene.render.resolution_y = 1280, 720

    for name, (eye, target, lens) in VIEWS.items():
        camera.location, camera.data.lens = blend(eye), lens
        camera.rotation_euler = (blend(target) - blend(eye)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = str(folder / f"barrow_{name}.png")
        bpy.ops.render.render(write_still=True)
        print("PREVIEW", name)


def use_gpu(scene) -> None:
    options = bpy.context.preferences.addons["cycles"].preferences

    for kind in ("OPTIX", "CUDA"):
        try:
            options.compute_device_type = kind
        except TypeError:
            continue
        options.get_devices()

        for device in options.devices:
            device.use = True

        if any(device.type == kind for device in options.devices):
            scene.cycles.device = "GPU"
            return
