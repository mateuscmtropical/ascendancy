"""Working sheets of the sword clips: the character with sword and buckler in the hands, seen from behind (the
game camera) and from the side, one PNG per frame (tile them with ffmpeg). Called by build_melee_animations.py
with `-- --review <folder> [clip...]`. The weapons sit in the hands as WeaponHands puts them."""

from pathlib import Path

import bpy
from mathutils import Matrix, Vector

PROJECT_DIR = Path(__file__).resolve().parent.parent
# Blender axes of a weapon model to its glTF axes (the ones WeaponHands' grip bases are written in)
TO_GLTF = Matrix(((1.0, 0.0, 0.0), (0.0, 0.0, 1.0), (0.0, -1.0, 0.0)))
SWORD_BASIS = Matrix(((0.0, 0.0, 1.0), (1.0, 0.0, 0.0), (0.0, 1.0, 0.0)))
MAIN_OFFSET, OFF_OFFSET = Vector((-0.02, 0.08, 0.0)), Vector((0.02, 0.08, 0.0))
# weapon: (hand bone, WeaponHands grip basis as rows, grip offset); "x:off" is a second x, for the left hand
HELD = {
    "espada_curta": ("hand_r", SWORD_BASIS, MAIN_OFFSET), "espada_curta:off": ("hand_l", SWORD_BASIS, OFF_OFFSET),
    "adaga": ("hand_r", SWORD_BASIS, MAIN_OFFSET), "adaga:off": ("hand_l", SWORD_BASIS, OFF_OFFSET),
    "broquel": ("hand_l", Matrix(((0.0, 0.0, -1.0), (-1.0, 0.0, 0.0), (0.0, 1.0, 0.0))), Vector((0.02, 0.08, 0.0))),
}
# view: (camera position, point it looks at); the character faces -Y
VIEWS = {"behind": (Vector((-0.9, 3.6, 1.9)), Vector((0.0, -0.3, 1.0))), "side": (Vector((-4.2, -0.3, 1.1)), Vector((0.0, -0.3, 0.95))), "front": (Vector((0.0, -4.4, 1.4)), Vector((0.0, -0.3, 1.0)))}
SIZE = (360, 420)
OFF_WEAPON = "broquel"


def hold_weapons() -> list:
    """The weapons of HELD in the scene; "adaga:off" is a second adaga."""
    held = []

    for weapon, (bone, basis, offset) in HELD.items():
        before = set(bpy.data.objects)

        bpy.ops.import_scene.gltf(filepath=str(PROJECT_DIR / "art" / "weapons" / f"{weapon.split(':')[0]}.glb"))
        mesh = next(item for item in set(bpy.data.objects) - before if item.type == "MESH")
        mesh.name = weapon
        held.append((mesh, bone, Matrix.Translation(offset) @ (basis @ TO_GLTF).to_4x4()))

    return held


def add_cameras() -> dict:
    cameras = {}

    for view, (position, target) in VIEWS.items():
        camera = bpy.data.objects.new(view, bpy.data.cameras.new(view))
        camera.location = position
        camera.rotation_euler = (target - position).to_track_quat("-Z", "Y").to_euler()
        camera.data.lens = 50.0
        bpy.context.scene.collection.objects.link(camera)
        cameras[view] = camera

    return cameras


def render(armature, clip_frames: dict, folder: str, without_buckler: tuple = (), without_sword: tuple = (), hides=None) -> None:
    """clip_frames: {action name: [frames]}; the clips named in without_buckler are drawn with the sword alone and
    those in without_sword with the buckler alone; hides(clip, frame, weapon), if given, says so frame by frame."""
    scene = bpy.context.scene
    cameras = add_cameras()

    own = {armature, *armature.children_recursive}

    # the libraries bring their own mannequins
    for other in bpy.data.objects:
        other.hide_render = other.type in ("MESH", "ARMATURE") and other not in own

    held = hold_weapons()
    bpy.ops.mesh.primitive_plane_add(size=12.0)
    scene.view_settings.view_transform = "Standard"
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x, scene.render.resolution_y = SIZE
    scene.display.shading.light = "FLAT"
    scene.display.shading.color_type = "TEXTURE"
    scene.display.shading.show_shadows = True

    for name, frames in clip_frames.items():
        action = bpy.data.actions[name]
        armature.animation_data.action = action
        armature.animation_data.action_slot = action.slots[0]

        for mesh, _, _ in held:
            mesh.hide_render = name in (without_buckler if mesh.name == OFF_WEAPON else without_sword)

        for index, frame in enumerate(frames):
            scene.frame_set(int(frame), subframe=frame - int(frame))
            bpy.context.view_layer.update()

            for mesh, bone, local in held:
                mesh.hide_render = hides(name, frame, mesh.name) if hides else mesh.hide_render
                mesh.matrix_world = armature.matrix_world @ armature.pose.bones[bone].matrix @ local

            for view, camera in cameras.items():
                scene.camera = camera
                scene.render.filepath = str(Path(folder) / f"{name}_{view}_{index:02d}.png")
                bpy.ops.render.render(write_still=True)

    armature.animation_data.action = None

