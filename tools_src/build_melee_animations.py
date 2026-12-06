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
import numpy as np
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
MOVEMENT_ADVANCED = "Rig_Medium_MovementAdvanced.glb"
GENERAL = "Rig_Medium_General.glb"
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
    # the roll travels in code (PlayerDodge moves the body), so the clip stays in place
    "Dodge_Forward": (MOVEMENT_ADVANCED, "Dodge_Forward", False),
    "Dodge_Backward": (MOVEMENT_ADVANCED, "Dodge_Backward", False),
    "Dodge_Left": (MOVEMENT_ADVANCED, "Dodge_Left", False),
    "Dodge_Right": (MOVEMENT_ADVANCED, "Dodge_Right", False),
    "Hit": (GENERAL, "Hit_A", True),
    "Death": (GENERAL, "Death_A", True),
}
# clips captured from fencing video (tools_src/mocap/, art/animations/mocap/, credits in CREDITS.md). Each one
# replaces the KayKit clip of the same name (the KayKit one is still baked, under GUARD_SOURCE_PREFIX, for the
# guard idle). Per clip: landmarks file; mirrored (left-handed fencer); yaw added to the turn that points the shield
# arm forward; source frames of the phase keys (guard, lead-in, strike, through, held follow-through,
# back) and the clip frames they land on; the blade's angle to the forearm read off the video at a few source
# frames (90 = cocked across it, as in the high guard; small = in line with the arm); frames blending in from the
# guard and back to it at the end.
MOCAP_DIR = PROJECT_DIR / "art" / "animations" / "mocap"
MOCAP_CLIPS = {
    # Marozzo's mandritto from the high guard: the blade drops in front, the right foot passes back and the hips
    # sink into the long tail (coda lunga e stretta), sword arm thrown back in line with the blade, buckler out front.
    "Slash_Diagonal": {
        "file": "qHQCWcjeo54_586_676.json",
        "mirrored": False,
        "yaw": 0.0,
        "source_keys": [598, 604, 611, 616, 628, 638, 650],
        "clip_keys": [0, 8, 12, 14, 20, 28, 38],
        "blade_degrees": {598: 95.0, 604: 95.0, 609: 60.0, 613: 30.0, 620: 15.0, 634: 15.0, 642: 35.0, 650: 60.0},
        "blend_in": 8,
        "blend_out": 10,
    },
    # Marozzo's riverso, the cut back the other way: the right foot passes back while the sword hand folds to the
    # left shoulder (blade hanging behind it), rises high, and the cut comes across from the left as the right
    # foot lunges forward, ending with the arm out in line with the blade, the back foot planted throughout.
    "Slash_Horizontal": {
        "file": "O0qB9dA0z6o_945_999.json",
        "mirrored": False,
        "yaw": 0.0,
        "source_keys": [955, 965, 973, 982, 991, 996, 999],
        "clip_keys": [0, 6, 10, 14, 20, 28, 38],
        "blade_degrees": {955: 60.0, 963: 95.0, 972: 90.0, 978: 50.0, 982: 20.0, 990: 10.0, 999: 15.0},
        "blend_in": 6,
        "blend_out": 10,
    },
    # Marozzo's mandritto from above while advancing: the blade is cocked straight up over the head, the right foot
    # lunges forward as it falls through the target, and it ends low in front, held, the buckler over the sword hand.
    "Chop": {
        "file": "qHQCWcjeo54_510_556.json",
        "mirrored": False,
        "yaw": 0.0,
        "source_keys": [519, 527, 531, 534, 538, 545, 552],
        "clip_keys": [0, 9, 14, 17, 23, 30, 38],
        "blade_degrees": {519: 80.0, 527: 95.0, 531: 70.0, 534: 20.0, 538: 20.0, 545: 25.0, 552: 40.0},
        "blend_in": 9,
        "blend_out": 8,
    },
}
GUARD_SOURCE_PREFIX = "KayKit_"
# landmark smoothing (Gaussian sigma in frames of the source video): the sword arm keeps its whip, the rest settles
MOCAP_SIGMA = 2.0
# a landmark further than this (m) from the median of the frames around it is a miss of up to DESPIKE_RADIUS frames
DESPIKE_RADIUS = 3
DESPIKE_LIMIT = 0.15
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
    from_name = GUARD_SOURCE_PREFIX + IDLE_FROM[0] if IDLE_FROM[0] in MOCAP_CLIPS else IDLE_FROM[0]
    start = channel_values(bpy.data.actions[from_name], IDLE_FROM[1])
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
    # KayKit's dodges are named like our clips: the baked one would come out as "Dodge_Forward.001" and the
    # cleanup before the export would keep the KayKit action, which has no channel for our bones (a T-pose)
    action.name = "KayKit_source_" + source_action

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


def guard_pose(armature) -> dict:
    """The guard idle's first frame as local quaternions per bone, plus the pelvis location: where a captured clip
    starts and ends."""
    values = channel_values(bpy.data.actions[IDLE_CLIP], 0)
    pose = {bone.name: Quaternion() for bone in armature.data.bones}

    for path, parts in values.items():
        bone_name = path.split('"')[1]

        if path.endswith("rotation_quaternion"):
            pose[bone_name] = Quaternion(parts)
        elif path.endswith("location") and bone_name == mocap_retarget.HIPS_BONE:
            pose[f"{bone_name}.location"] = parts

    return pose


def mocap_points(spec: dict):
    """The clip's landmarks in rig space, turned to face forward, smoothed and retimed, with the source frame
    shown on each clip frame."""
    landmarks = mocap_retarget.load_landmarks(str(MOCAP_DIR / spec["file"]))
    first = landmarks["first_frame"]
    points = mocap_retarget.to_rig_space(landmarks["world"], spec["mirrored"])
    yaw = mocap_retarget.facing_yaw(points) + spec["yaw"]
    points = mocap_retarget.despike(mocap_retarget.turned(points, yaw), DESPIKE_RADIUS, DESPIKE_LIMIT)
    points = mocap_retarget.smooth(points, MOCAP_SIGMA_BY_LANDMARK, MOCAP_SIGMA)
    times = mocap_retarget.source_times(spec["source_keys"], spec["clip_keys"])

    return mocap_retarget.resample(points, times - first), times


def bake_mocap_clip(armature, clip_name: str, spec: dict, fingers: dict) -> None:
    points, times = mocap_points(spec)
    blade_frames = sorted(spec["blade_degrees"])
    settings = {
        "hinge_sigma": HINGE_SIGMA,
        "blade_degrees": np.interp(times, blade_frames, [spec["blade_degrees"][frame] for frame in blade_frames]),
        "guard": guard_pose(armature),
        "blend_in": spec["blend_in"],
        "blend_out": spec["blend_out"],
        "skip": set(fingers),
    }

    armature.animation_data_create()
    armature.animation_data.action = None
    reset_pose(armature)
    action = mocap_retarget.build_action(armature, points, clip_name, settings)
    armature.animation_data.action = action
    armature.animation_data.action_slot = action.slots[0]
    key_constant(action, armature, fingers, (0, len(points) - 1))
    armature.animation_data.action = None
    print(f"CLIP {clip_name} from {spec['file']}: {len(points)} frames, keys {spec['source_keys']} -> {spec['clip_keys']}")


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


def bake_kaykit_clips(character, fingers: dict) -> None:
    """The KayKit clips and the guard idle built from them; a clip that is captured is baked under
    GUARD_SOURCE_PREFIX, only for the idle."""
    sources = {}
    bone_map_file = Path(tempfile.gettempdir()) / "melee_bone_map.json"
    bone_map_file.write_text(json.dumps(BONE_MAP), encoding="utf-8")

    for name, (kaykit_file, kaykit_action, keeps_hips) in CLIPS.items():
        if kaykit_file not in sources:
            sources[kaykit_file] = import_armature(KAYKIT_DIR / kaykit_file)
            sources[kaykit_file].animation_data_create()

        baked_name = GUARD_SOURCE_PREFIX + name if name in MOCAP_CLIPS else name
        bake_clip(character, sources[kaykit_file], baked_name, kaykit_action, keeps_hips, str(bone_map_file), fingers)

    bone_map_file.unlink()
    build_guard_idle(character)


def reuse_baked_clips() -> None:
    """Without the KayKit pack (an itch.io download that some machines can't reach): the KayKit clips and the
    guard idle come from the last melee.glb, exported from this same armature (same rest pose), as they are."""
    for action in list(bpy.data.actions):
        bpy.data.actions.remove(action)

    cache = import_armature(OUTPUT_PATH)

    for action in list(bpy.data.actions):
        if action.name in MOCAP_CLIPS or (action.name not in CLIPS and action.name != IDLE_CLIP):
            bpy.data.actions.remove(action)
        else:
            action.use_fake_user = True

    bpy.data.objects.remove(cache, do_unlink=True)
    print(f"REUSED {sorted(action.name for action in bpy.data.actions)} from {OUTPUT_PATH.name}")


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FRAMES_PER_SECOND
    character = import_armature(RIG_SOURCE)
    grip_library = import_armature(GRIP_SOURCE)
    grip_library.animation_data_create()
    finger_grip = grip_fingers(character, grip_library)
    reset_pose(character)

    if KAYKIT_DIR.exists():
        bake_kaykit_clips(character, finger_grip)
    else:
        reuse_baked_clips()

    for name, spec in MOCAP_CLIPS.items():
        bake_mocap_clip(character, name, spec, finger_grip)

    for action in list(bpy.data.actions):
        if action.name not in CLIPS and action.name not in MOCAP_CLIPS and action.name != IDLE_CLIP:
            bpy.data.actions.remove(action)

    export_clips(character)
    print("WROTE", OUTPUT_PATH)
