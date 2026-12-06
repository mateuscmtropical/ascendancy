"""Sword-and-buckler clips for the player, retargeted from the KayKit Character Animations pack (CC0).

The libraries we had (UAL1/UAL2) bring three generic sword swings that swing the hips around and a shield
pose that lifts both arms over the head; KayKit's CombatMelee set has one-handed slashes, a stab, a jump
attack that strikes the ground and a real shield guard. Each target bone of our 65-bone Universal rig gets
the KayKit bone's world rotation change from its T-pose rest applied on our own T-pose rest (the
retarget of the vendored blender-animation skill), so the different bone rolls and proportions don't
matter. KayKit has no fingers: the fingers keep the closed grip of the UAL1 Sword_Idle (copied with the
library's own local transforms, as build_combat_animations.copy_library_pose does).

Every clip is baked on the character armature as one action (fake user) and exported per action (the NLA track
export of Blender 5 sampled the rest pose for these channelbag-written actions), so Godot imports
art/animations/melee.glb as the "melee" AnimationLibrary with the names in CLIPS.

Usage:
  blender -b --factory-startup -P tools_src/build_melee_animations.py
Needs: python tools_src/fetch_assets.py (KayKit pack in tools/vendor/kaykit).
"""

import json
import math
import sys
import tempfile
from pathlib import Path

import bpy
from mathutils import Quaternion, Vector

PROJECT_DIR = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(PROJECT_DIR / "tools_src"))
sys.path.insert(0, str(PROJECT_DIR / ".claude" / "skills" / "blender-animation" / "scripts"))

import mocap_retarget  # noqa: E402
import retarget  # noqa: E402
from build_combat_animations import copy_library_pose, play_on_library  # noqa: E402

RIG_SOURCE = PROJECT_DIR / "art" / "characters" / "adventurer_male.gltf"
GRIP_SOURCE = PROJECT_DIR / "art" / "animations" / "ual1.glb"
# fingers: the right hand closes on the sword as in the library's sword idle; the left one makes the fist of
# the punch guard around the buckler's central grip (the sword idle leaves it open, spread beside the shield)
GRIP_ACTION_BY_SIDE = {"_r": "Sword_Idle", "_l": "Punch_Jab"}
KAYKIT_DIR = (
    PROJECT_DIR / "tools" / "vendor" / "kaykit" / "KayKit_Character_Animations_1.1" / "Animations" / "gltf" / "Rig_Medium"
)
OUTPUT_PATH = PROJECT_DIR / "art" / "animations" / "melee.glb"
FRAMES_PER_SECOND = 30
# our clip name: (KayKit file, action, keeps the hips travel). The jump attack jumps 1.5 m by itself: in the game
# the jump is the body's, so its hips stay over the feet (ground_feet only lowers them). KayKit has no one-handed
# idle and its idles (Idle_A/B) stand twisted, far from where the swings start; the swings start stiff, arms out. The armed idle (IDLE_CLIP) is built
# from both ends of the sword work: GUARD_SHARE of the way from the first pose of the diagonal slash to the shield
# guard (knees bent, buckler forward), held with a slow breath in the chest, so a swing leaves it without a pop.
COMBAT_MELEE = "Rig_Medium_CombatMelee.glb"
IDLE_CLIP = "Sword_Idle"
IDLE_FROM = ("Slash_Diagonal", 0)
IDLE_TOWARD = ("Blocking", 16)
GUARD_SHARE = 0.35
BREATH_FRAMES = 90
BREATH_DEGREES = 1.5
BREATH_BONES = ("spine_02", "spine_03")
CLIPS = {
    "Slash_Diagonal": (COMBAT_MELEE, "Melee_1H_Attack_Slice_Diagonal", True),
    "Slash_Horizontal": (COMBAT_MELEE, "Melee_1H_Attack_Slice_Horizontal", True),
    "Chop": (COMBAT_MELEE, "Melee_1H_Attack_Chop", True),
    "Jump_Chop": (COMBAT_MELEE, "Melee_1H_Attack_Jump_Chop", False),
    "Blocking": (COMBAT_MELEE, "Melee_Blocking", True),
}
# clips captured from fencing video (tools_src/mocap/, art/animations/mocap/, credits in CREDITS.md):
# our clip name: (landmarks file, mirrored (left-handed fencer), turn to face -Y in degrees, source frames of the
# phase keys (guard, lead-in, strike, follow-through, back to guard), the clip frames they land on)
MOCAP_DIR = PROJECT_DIR / "art" / "animations" / "mocap"
# WIP: empty until slash 1 is approved; an entry here must also leave CLIPS (tools_src/mocap/README.md)
MOCAP_CLIPS = {}
# landmark smoothing (Gaussian sigma in frames of the source video): the sword arm keeps its whip, the rest settles
MOCAP_SIGMA = 2.0
MOCAP_SIGMA_BY_LANDMARK = {index: 1.2 for index in (12, 14, 16, 18, 20, 22)}
HINGE_SIGMA = 3.0
# our bone: KayKit bone (the spine of three follows KayKit's two, the middle one rides with the lower). The hands
# follow KayKit's handslot, the bone its weapons hang from (keyed apart from the hand in the swings): the sword
# and buckler, fixed in our hands with the slot's rest (WeaponHands.MAIN_GRIP_BASIS), turn exactly as KayKit's.
BONE_MAP = {
    "pelvis": "hips",
    "spine_01": "spine",
    "spine_02": "spine",
    "spine_03": "chest",
    "neck_01": "head",
    "Head": "head",
    "upperarm_l": "upperarm.l", "lowerarm_l": "lowerarm.l", "hand_l": "handslot.l",
    "upperarm_r": "upperarm.r", "lowerarm_r": "lowerarm.r", "hand_r": "handslot.r",
    "thigh_l": "upperleg.l", "calf_l": "lowerleg.l", "foot_l": "foot.l", "ball_l": "toes.l",
    "thigh_r": "upperleg.r", "calf_r": "lowerleg.r", "foot_r": "foot.r", "ball_r": "toes.r",
}
FINGER_WORDS = ("thumb", "index", "middle", "ring", "pinky")
# an in-place clip (the jump attack) keeps the hips over the feet but lowers them as far as the legs bend: the lowest
# of these bones (each against its own rest height) stays on the ground, so the landing crouch plants a foot
# instead of hanging the bent legs in the air
HIPS_BONE = "pelvis"
GROUND_BONES = ("foot_l", "foot_r", "ball_l", "ball_r")


def import_armature(path: Path):
    before = set(bpy.data.objects)

    bpy.ops.import_scene.gltf(filepath=str(path))

    return next(item for item in set(bpy.data.objects) - before if item.type == "ARMATURE")


def grip_fingers(armature, library) -> dict:
    """Local rotation of every finger bone in its side's grip (GRIP_ACTION_BY_SIDE), on the character's own rest."""
    rotations = {}

    for side, action_name in GRIP_ACTION_BY_SIDE.items():
        action = play_on_library(library, action_name)
        bpy.context.scene.frame_set(int(action.frame_range[0]))
        bpy.context.view_layer.update()
        copy_library_pose(armature, library)
        rotations.update({
            bone.name: bone.rotation_quaternion.copy()
            for bone in armature.pose.bones
            if bone.name.endswith(side) and any(word in bone.name.lower() for word in FINGER_WORDS)
        })

    return rotations


def key_constant(action, armature, rotations: dict, frames: tuple) -> None:
    slot = armature.animation_data.action_slot
    bag = retarget.anim_utils.action_ensure_channelbag_for_slot(action, slot)

    for bone_name, rotation in rotations.items():
        armature.pose.bones[bone_name].rotation_mode = "QUATERNION"

        for index in range(4):
            curve = bag.fcurves.ensure(f'pose.bones["{bone_name}"].rotation_quaternion', index=index, group_name=bone_name)
            curve.keyframe_points.add(2)
            curve.keyframe_points.foreach_set("co", [frames[0], rotation[index], frames[1], rotation[index]])
            curve.update()


def ground_feet(action, armature, frames: tuple) -> None:
    """Keys the hips down, every frame, by how far the lowest GROUND_BONES bone is off its rest height."""
    to_world = armature.matrix_world
    rest_heights = {name: (to_world @ armature.data.bones[name].head_local).z for name in GROUND_BONES}
    world_to_hips = (to_world.to_3x3() @ armature.data.bones[HIPS_BONE].matrix_local.to_3x3()).inverted()
    bag = retarget.anim_utils.action_ensure_channelbag_for_slot(action, armature.animation_data.action_slot)
    points = {index: [] for index in range(3)}

    for frame in range(frames[0], frames[1] + 1):
        bpy.context.scene.frame_set(frame)
        lift = min((to_world @ armature.pose.bones[name].head).z - rest_heights[name] for name in GROUND_BONES)
        drop = world_to_hips @ Vector((0.0, 0.0, -lift))

        for index in range(3):
            points[index] += [frame, drop[index]]

    for index, keys in points.items():
        curve = bag.fcurves.ensure(f'pose.bones["{HIPS_BONE}"].location', index=index, group_name=HIPS_BONE)
        curve.keyframe_points.clear()
        curve.keyframe_points.add(len(keys) // 2)
        curve.keyframe_points.foreach_set("co", keys)
        curve.update()


def channel_values(action, frame: int) -> dict:
    """Every animated channel of the action at the frame: {data path: [component values]}."""
    bag = retarget.anim_utils.action_ensure_channelbag_for_slot(action, action.slots[0])
    values = {}

    for curve in bag.fcurves:
        values.setdefault(curve.data_path, {})[curve.array_index] = curve.evaluate(frame)

    return {path: [parts[index] for index in sorted(parts)] for path, parts in values.items()}


def guard_channel(path: str, start: list, guard: list) -> tuple:
    """The idle's held value and its mid-breath value on one channel."""
    if not path.endswith("rotation_quaternion"):
        held = [a + (b - a) * GUARD_SHARE for a, b in zip(start, guard)]

        return held, held

    held = Quaternion(start).slerp(Quaternion(guard), GUARD_SHARE)
    breathes = path.split('"')[1] in BREATH_BONES
    breath = held @ Quaternion((1.0, 0.0, 0.0), math.radians(BREATH_DEGREES)) if breathes else held

    return list(held), list(breath)


def build_guard_idle(armature) -> None:
    start = channel_values(bpy.data.actions[IDLE_FROM[0]], IDLE_FROM[1])
    guard = channel_values(bpy.data.actions[IDLE_TOWARD[0]], IDLE_TOWARD[1])
    library_idle = bpy.data.actions.get(IDLE_CLIP)

    # the grip library has its own Sword_Idle: ours would be named .001, dropped as an extra action and the
    # library's exported in its place
    if library_idle:
        bpy.data.actions.remove(library_idle)

    idle = bpy.data.actions.new(IDLE_CLIP)
    slot = idle.slots.new(id_type="OBJECT", name=armature.name)
    bag = retarget.anim_utils.action_ensure_channelbag_for_slot(idle, slot)
    middle = BREATH_FRAMES // 2
    idle.use_fake_user = True

    for path, start_values in start.items():
        held, breath = guard_channel(path, start_values, guard.get(path, start_values))
        group = path.split('"')[1]

        for index, value in enumerate(held):
            curve = bag.fcurves.new(path, index=index, group_name=group)
            curve.keyframe_points.add(3)
            curve.keyframe_points.foreach_set("co", [0.0, value, middle, breath[index], BREATH_FRAMES, value])
            curve.update()

    print(f"CLIP {IDLE_CLIP}: {GUARD_SHARE:.0%} from {IDLE_FROM} toward {IDLE_TOWARD}, {len(start)} channels")


def bake_clip(armature, kaykit, clip_name: str, source_action: str, keeps_hips: bool, map_path: str, fingers: dict) -> None:
    action = play_on_library(kaykit, source_action)
    first, last = (int(round(value)) for value in action.frame_range)

    armature.animation_data_create()
    armature.animation_data.action = None
    reset_pose(armature)
    result = retarget.run(
        source=kaykit.name, target=armature.name, map=map_path, name=clip_name, frames=(first, last), in_place=not keeps_hips
    )
    baked = armature.animation_data.action
    key_constant(baked, armature, fingers, (first, last))

    if not keeps_hips:
        ground_feet(baked, armature, (first, last))

    baked.name = clip_name

    armature.animation_data.action = None
    print(f"CLIP {clip_name} from {source_action}: frames {first}-{last}, hips {result['hips']} "
          f"x{result['hips_scale']}, unmapped {result['unmapped_key_parts']}")


def bake_mocap_clip(armature, clip_name: str, spec: tuple, fingers: dict) -> None:
    file_name, mirrored, yaw_degrees, source_keys, clip_keys = spec
    landmarks = mocap_retarget.load_landmarks(str(MOCAP_DIR / file_name))
    points = mocap_retarget.to_rig_space(landmarks["world"], mirrored, yaw_degrees)
    points = mocap_retarget.smooth(points, MOCAP_SIGMA_BY_LANDMARK, MOCAP_SIGMA)
    points = mocap_retarget.retime(points, source_keys, clip_keys)

    armature.animation_data_create()
    armature.animation_data.action = None
    reset_pose(armature)
    action = mocap_retarget.build_action(armature, points, clip_name, HINGE_SIGMA)
    armature.animation_data.action = action
    armature.animation_data.action_slot = action.slots[0]
    key_constant(action, armature, fingers, (0, len(points) - 1))
    armature.animation_data.action = None
    print(f"CLIP {clip_name} from {file_name}: {len(points)} frames, keys {source_keys} -> {clip_keys}")


def reset_pose(armature) -> None:
    for bone in armature.pose.bones:
        bone.rotation_mode = "QUATERNION"
        bone.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        bone.location = (0.0, 0.0, 0.0)

    bpy.context.view_layer.update()


def export_clips(armature) -> None:
    for action in bpy.data.actions:
        print(f"ACTION {action.name}: frames {tuple(action.frame_range)}")

    for scene_object in list(bpy.data.objects):
        if scene_object != armature:
            bpy.data.objects.remove(scene_object, do_unlink=True)

    bpy.ops.object.select_all(action="DESELECT")
    armature.select_set(True)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.export_scene.gltf(
        filepath=str(OUTPUT_PATH), export_format="GLB", use_selection=True, export_animations=True,
        export_animation_mode="ACTIONS", export_force_sampling=True, export_optimize_animation_size=False,
        export_yup=True,
    )


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FRAMES_PER_SECOND
    character = import_armature(RIG_SOURCE)
    grip_library = import_armature(GRIP_SOURCE)
    grip_library.animation_data_create()
    finger_grip = grip_fingers(character, grip_library)
    reset_pose(character)
    sources = {}
    bone_map_file = Path(tempfile.gettempdir()) / "melee_bone_map.json"
    bone_map_file.write_text(json.dumps(BONE_MAP), encoding="utf-8")

    for name, (kaykit_file, kaykit_action, keeps_hips) in CLIPS.items():
        if kaykit_file not in sources:
            sources[kaykit_file] = import_armature(KAYKIT_DIR / kaykit_file)
            sources[kaykit_file].animation_data_create()

        bake_clip(character, sources[kaykit_file], name, kaykit_action, keeps_hips, str(bone_map_file), finger_grip)

    for name, spec in MOCAP_CLIPS.items():
        bake_mocap_clip(character, name, spec, finger_grip)

    build_guard_idle(character)

    for action in list(bpy.data.actions):
        if action.name not in CLIPS and action.name not in MOCAP_CLIPS and action.name != IDLE_CLIP:
            bpy.data.actions.remove(action)

    export_clips(character)
    bone_map_file.unlink()
    print("WROTE", OUTPUT_PATH)
