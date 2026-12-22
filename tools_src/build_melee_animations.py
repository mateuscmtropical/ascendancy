"""Sword-and-buckler clips of the player and of the bandits: art/animations/melee.glb.

The guard, the three cuts of the combo, the plunge, the bandit's cut, the shield guard, the flinches and the armed
walk, run and shield walk are authored here in code from key poses (tools_src/sword_moves.py, solved by tools_src/sword_rig.py): the retargeted
libraries tried before (KayKit, UAL2) and the cuts captured from fencing video (tools_src/mocap/, kept as a tool
only) all swung the arm with a stiff upright body and the buckler held out wide. The armed walk, run and sprint
keep the legs and trunk of the library clip the unarmed character uses and carry the weapons on top; the shield
walk does the same over the library's crouched walk.

The dodges and the death still come from the KayKit Character Animations pack (CC0),
retargeted: each target bone of our 65-bone Universal rig gets the KayKit bone's world rotation change from its
T-pose rest applied on our own T-pose rest (the retarget of the vendored blender-animation skill). KayKit has no
fingers: the fingers keep the closed grip of the UAL1 clips (GRIP_ACTION_BY_SIDE).

Every clip is one action on the character armature, exported per action; Godot imports the file as the "melee"
AnimationLibrary and makes a clip named *_Loop loop under the name without the suffix.

Usage:
  blender -b --factory-startup -P tools_src/build_melee_animations.py [-- --review <folder> [view...] [clip...]]
Needs: python tools_src/fetch_assets.py (KayKit pack in tools/vendor/kaykit); without it the KayKit clips are
reused from the last melee.glb. --review writes working sheets (tools_src/sword_review.py) and exports nothing; the
view "none" draws nothing and prints the measures alone.
"""

import json
import math
import sys
import tempfile
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

PROJECT_DIR = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(PROJECT_DIR / "tools_src"))
sys.path.insert(0, str(PROJECT_DIR / ".claude" / "skills" / "blender-animation" / "scripts"))

import dual_moves  # noqa: E402
import heavy_holds  # noqa: E402
import retarget  # noqa: E402
import shield_holds  # noqa: E402
import sword_holds  # noqa: E402
import sword_moves  # noqa: E402
import sword_review  # noqa: E402
import sword_rig  # noqa: E402
import weapon_moves  # noqa: E402
from build_combat_animations import copy_library_pose, play_on_library, sample_action  # noqa: E402

RIG_SOURCE = PROJECT_DIR / "art" / "characters" / "adventurer_male.gltf"
GRIP_SOURCE = PROJECT_DIR / "art" / "animations" / "ual1.glb"
# fingers: the right hand closes on the sword as in the library's sword idle; the left one makes the fist of
# the punch guard around the buckler's central grip (the sword idle leaves it open, spread beside the shield)
GRIP_ACTION_BY_SIDE = {"_r": "Sword_Idle", "_l": "Punch_Jab"}
# the empty left hand of the clips without a buckler: the loose fingers of the library's idle
RELAXED_ACTION_BY_SIDE = {"_l": "Idle_Loop"}
# every authored and carried sword clip, of the three holds (sword_rig.SHIELD, FREE, TWO_HANDS), and the heavy
# two-handed ones of the club, the axe and the mace (heavy_holds)
AUTHORED = {**sword_moves.CLIPS, **sword_holds.CLIPS, **heavy_holds.CLIPS, **weapon_moves.CLIPS, **dual_moves.CLIPS}
CARRIED = {**sword_moves.CARRIED_CLIPS, **sword_holds.CARRIED_CLIPS, **heavy_holds.CARRIED_CLIPS}
CHAIN_FRAMES = {**sword_moves.CHAIN_FRAMES, **sword_holds.CHAIN_FRAMES, **heavy_holds.CHAIN_FRAMES, **weapon_moves.CHAIN_FRAMES, **dual_moves.CHAIN_FRAMES}
CUT_CLIPS = {*sword_moves.CUTS, *sword_holds.CUTS, *heavy_holds.CUTS, *weapon_moves.CUTS, *dual_moves.CUTS}
HOLDS = {**sword_holds.HOLDS, **heavy_holds.HOLDS, **weapon_moves.HOLDS, **dual_moves.HOLDS}
SWINGING_ARMS = {**sword_moves.SWINGING_ARMS, **sword_holds.SWINGING_ARMS}
STEADY_SHIELD = {**sword_moves.STEADY_SHIELD, **shield_holds.STEADY_SHIELD}
# The clips where weapons change place (WeaponPoses.GRAB_SECONDS_BY_ARMING and GRAB_SECONDS_BY_GRIP_CLIP): the frame
# the hand takes or lets go of them, which of them, and whether they come to the hand.
BOTH = ("sword", "buckler")
DRAW_GRAB = sword_moves.DRAW_GRAB_FRAME
SHEATHE_GRAB = sword_moves.SHEATHE_GRAB_FRAME
GRABS = {
    "Draw": (DRAW_GRAB, BOTH, True), "Sheathe": (SHEATHE_GRAB, BOTH, False),
    "Sword_Out": (DRAW_GRAB, ("sword",), True), "Sword_Away": (SHEATHE_GRAB, ("sword",), False),
    "Shield_Out": (DRAW_GRAB, ("buckler",), True), "Shield_Away": (SHEATHE_GRAB, ("buckler",), False),
    "Draw_Free": (DRAW_GRAB, ("sword",), True), "Sheathe_Free": (SHEATHE_GRAB, ("sword",), False),
    "Draw_Shield_Only": (DRAW_GRAB, ("buckler",), True), "Sheathe_Shield_Only": (SHEATHE_GRAB, ("buckler",), False),
}
KAYKIT_DIR = (
    PROJECT_DIR / "tools" / "vendor" / "kaykit" / "KayKit_Character_Animations_1.1" / "Animations" / "gltf" / "Rig_Medium"
)
LIBRARY_DIR = PROJECT_DIR / "art" / "animations"
OUTPUT_PATH = LIBRARY_DIR / "melee.glb"
FRAMES_PER_SECOND = 30
# our clip name: (KayKit file, action, keeps the hips travel). Only what the sword moves do not author: the
# dodges and the death.
MOVEMENT_ADVANCED = "Rig_Medium_MovementAdvanced.glb"
GENERAL = "Rig_Medium_General.glb"
CLIPS = {
    # the roll travels in code (PlayerDodge moves the body), so the clip stays in place
    "Dodge_Forward": (MOVEMENT_ADVANCED, "Dodge_Forward", False),
    "Dodge_Backward": (MOVEMENT_ADVANCED, "Dodge_Backward", False),
    "Dodge_Left": (MOVEMENT_ADVANCED, "Dodge_Left", False),
    "Dodge_Right": (MOVEMENT_ADVANCED, "Dodge_Right", False),
    "Death": (GENERAL, "Death_A", True),
}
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
# an in-place clip (a dodge) keeps the hips over the feet but lowers them as far as the legs bend: the lowest
# of these bones (each against its own rest height) stays on the ground, so the landing crouch plants a foot
# instead of hanging the bent legs in the air
REVIEW_TILES = 14
SPEED_BONE = "ball_l"
PLANTED_HEIGHT = 0.02
HIPS_BONE = "pelvis"
GROUND_BONES = ("foot_l", "foot_r", "ball_l", "ball_r")
# the character faces -Y at rest
REST_FORWARD = Vector((0.0, -1.0, 0.0))
# The library roll throws the body out flat at the height of the waist and lands it on its back, legs in the air: a
# fish dive (comparison A17). Elden Ring's and Dark Souls 3's rolls are a ball on the ground: the trunk curls, the
# knees come up to the chest and the shoulder takes the ground. Wherever the library trunk is laid over (TUCK_TILT,
# degrees from upright, fading in) the frame is folded by TUCK_DEGREES and let down until the body touches the ground;
# standing up at the end the clip is the library's. Numbers of Claude, the owner did not choose them.
TUCK_TILT = (25.0, 60.0)
# Degrees each bone (and all below it) turns about the body's side axis, hip to hip, through its joint. The joints of
# a body bend one way about that axis whatever the body's facing: + curls the spine and folds the knee, - brings
# the thigh up to the chest (at rest, about the axis from the right hip to the left one).
TUCK_DEGREES = {
    "spine_01": 20.0, "spine_02": 20.0, "spine_03": 16.0, "neck_01": 15.0,
    "thigh_l": -95.0, "thigh_r": -95.0, "calf_l": 80.0, "calf_r": 80.0,
}
# how far each of these bones' heads sits inside the body's skin (metres): the lowest of them is let down onto the ground
SKIN_RADII = {
    "Head": 0.12, "neck_01": 0.08, "spine_03": 0.14, "spine_01": 0.12, "pelvis": 0.12,
    "calf_l": 0.06, "calf_r": 0.06, "foot_l": 0.05, "foot_r": 0.05, "ball_l": 0.03, "ball_r": 0.03,
}
# The library jog leaves the back leg nearly straight behind the body while the foot is off the ground (comparison
# A05; Elden Ring's run kicks the heel up under the hips as soon as the toes leave). With the foot up off the ground
# (KICK_HEIGHT, metres, fading in) and behind the hips (KICK_BEHIND), the knee folds up to KICK_DEGREES more. The
# planted foot is never moved (+ folds the knee, as in TUCK_DEGREES). Numbers of Claude, the owner did not choose them.
KICK_HEIGHT = (0.04, 0.14)
KICK_BEHIND = (0.12, 0.32)
KICK_DEGREES = 35.0
# Running with the shield up the trunk keeps facing ahead behind it (comparison A21, the reference walks in guard
# with the buckler fixed in front): the library jog swings the chest round the vertical with the stride, and the
# buckler either swept across the body with it or, held in front, met the trunk with the forearm. The chest's swing
# from ahead is taken out by this share, turning the trunk above the hips about the vertical; the legs stay as they
# are. Number of Claude, the owner did not choose it.
STEADY_TRUNK_SHARE = 0.85
STEADY_TRUNK_ROOT = "spine_01"


def import_armature(path: Path):
    before = set(bpy.data.objects)

    bpy.ops.import_scene.gltf(filepath=str(path))

    return next(item for item in set(bpy.data.objects) - before if item.type == "ARMATURE")


def grip_fingers(armature, library, action_by_side: dict = GRIP_ACTION_BY_SIDE) -> dict:
    """Local rotation of every finger bone in its side's grip (action_by_side), on the character's own rest."""
    rotations = {}

    for side, action_name in action_by_side.items():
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





def reset_pose(armature) -> None:
    for bone in armature.pose.bones:
        bone.rotation_mode = "QUATERNION"
        bone.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        bone.location = (0.0, 0.0, 0.0)

    bpy.context.view_layer.update()


def action_curves(action):
    """Every F-curve of a (layered) action."""
    return [curve for layer in action.layers for strip in layer.strips for bag in strip.channelbags for curve in bag.fcurves]


def stretch_keys(curve, factor: float) -> None:
    for point in curve.keyframe_points:
        point.co.x *= factor
        point.handle_left.x *= factor
        point.handle_right.x *= factor


def export_at_substeps() -> None:
    """The file goes out at FRAMES_PER_SECOND * SUBSTEPS: every action's keys are spread to the finer frames (the
    authored sword moves were keyed between frames; the library and KayKit clips keep their length and the exporter
    samples them in between), so each clip keeps its length in seconds."""
    for action in bpy.data.actions:
        for curve in action_curves(action):
            stretch_keys(curve, sword_rig.SUBSTEPS)

    bpy.context.scene.render.fps = FRAMES_PER_SECOND * sword_rig.SUBSTEPS


def export_clips(armature) -> None:
    export_at_substeps()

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
    sources = {}
    bone_map_file = Path(tempfile.gettempdir()) / "melee_bone_map.json"
    bone_map_file.write_text(json.dumps(BONE_MAP), encoding="utf-8")

    for name, (kaykit_file, kaykit_action, keeps_hips) in CLIPS.items():
        if kaykit_file not in sources:
            sources[kaykit_file] = import_armature(KAYKIT_DIR / kaykit_file)
            sources[kaykit_file].animation_data_create()

        bake_clip(character, sources[kaykit_file], name, kaykit_action, keeps_hips, str(bone_map_file), fingers)

    bone_map_file.unlink()


def reuse_baked_clips() -> None:
    """Without the KayKit pack (an itch.io download that some machines can't reach): the KayKit clips come from the
    last melee.glb, exported from this same armature (same rest pose), as they are."""
    library_actions = set(bpy.data.actions)
    cache = import_armature(OUTPUT_PATH)

    # the libraries' own clips stay: the armed walk and run are baked over them afterwards
    for action in set(bpy.data.actions) - library_actions:
        if action.name not in CLIPS:
            bpy.data.actions.remove(action)
        else:
            action.use_fake_user = True

    bpy.data.objects.remove(cache, do_unlink=True)
    print(f"REUSED {sorted(name for name in CLIPS if name in bpy.data.actions)} from {OUTPUT_PATH.name}")


def drop_action(name: str) -> None:
    """A library brings clips with our names (Sword_Idle): ours would be baked as .001 and theirs exported."""
    action = bpy.data.actions.get(name)

    if action:
        bpy.data.actions.remove(action)


def library_frames(character, libraries: dict, library_file: str, action_name: str) -> list:
    """Frames of a library clip on the character, at our frame rate (sample_action gives twice as many)."""
    if library_file not in libraries:
        libraries[library_file] = import_armature(LIBRARY_DIR / library_file)
        libraries[library_file].animation_data_create()

    frames = sample_action(character, libraries[library_file], action_name)[::2]
    reset_pose(character)

    return frames


def foot_speed(frames: list) -> float:
    """Speed (m/s) the planted left foot slides back at: the speed the body walks at in this cycle."""
    backs = [frame[SPEED_BONE].translation.y for frame in frames]
    heights = [frame[SPEED_BONE].translation.z for frame in frames]
    floor = min(heights) + PLANTED_HEIGHT
    speeds = sorted((backs[i + 1] - backs[i]) * FRAMES_PER_SECOND for i in range(len(frames) - 1) if max(heights[i], heights[i + 1]) < floor)

    return speeds[len(speeds) // 2]


def retimed(frames: list, speed: float) -> list:
    """The same cycle played faster or slower, so its planted foot moves at `speed`."""
    count = max(round((len(frames) - 1) * foot_speed(frames) / speed), 4)
    moments = [index * (len(frames) - 1) / count for index in range(count + 1)]

    return [{name: frames[int(moment)][name].lerp(frames[min(int(moment) + 1, len(frames) - 1)][name], moment - int(moment)) for name in frames[0]} for moment in moments]


def smooth(edges: tuple, value: float) -> float:
    """0 below the first edge, 1 above the second, an S between."""
    low, high = edges
    share = min(max((value - low) / (high - low), 0.0), 1.0)

    return share * share * (3.0 - 2.0 * share)


def facing(armature, frame: dict) -> Vector:
    """Where the body faces in a frame: the rest forward turned as the hips are."""
    rest = armature.data.bones[HIPS_BONE].matrix_local.to_3x3().normalized()

    return (frame[HIPS_BONE].to_3x3().normalized() @ rest.inverted() @ REST_FORWARD).normalized()


def folded(armature, frame: dict, bone: str, degrees: float) -> dict:
    """The frame with `bone` and every bone below it turned `degrees` about the body's side axis (from the right hip
    to the left one) through its joint."""
    side = (frame["thigh_l"].translation - frame["thigh_r"].translation).normalized()
    pivot = frame[bone].translation.copy()
    names = {bone, *(child.name for child in armature.data.bones[bone].children_recursive)}
    turn = Matrix.Translation(pivot) @ Matrix.Rotation(math.radians(degrees), 4, side) @ Matrix.Translation(-pivot)

    return {name: turn @ matrix if name in names else matrix for name, matrix in frame.items()}


def tucked(armature, frame: dict) -> dict:
    """A frame of the library roll curled into a ball and let down onto the ground (TUCK_DEGREES)."""
    trunk = frame["neck_01"].translation - frame[HIPS_BONE].translation
    weight = smooth(TUCK_TILT, math.degrees(trunk.angle(Vector((0.0, 0.0, 1.0)), 0.0)))

    if weight <= 0.0:
        return frame

    for bone, degrees in TUCK_DEGREES.items():
        frame = folded(armature, frame, bone, degrees * weight)

    drop = weight * max(min(frame[name].translation.z - radius for name, radius in SKIN_RADII.items()), 0.0)
    down = Matrix.Translation((0.0, 0.0, -drop))

    return {name: matrix if name == "root" else down @ matrix for name, matrix in frame.items()}


def kicked(armature, frame: dict) -> dict:
    """A frame of the library jog with the knee of a foot that is up and behind the hips folded further (KICK_*)."""
    forward = facing(armature, frame)

    for side in ("l", "r"):
        ball = frame[f"ball_{side}"].translation
        behind = (frame[HIPS_BONE].translation - ball).dot(forward)
        weight = smooth(KICK_HEIGHT, ball.z) * smooth(KICK_BEHIND, behind)
        frame = folded(armature, frame, f"calf_{side}", KICK_DEGREES * weight) if weight > 0.0 else frame

    return frame


def steadied(armature, frame: dict) -> dict:
    """A frame with the trunk above the hips turned back toward ahead about the vertical (STEADY_TRUNK_SHARE)."""
    rest = armature.data.bones["spine_03"].matrix_local.to_3x3().normalized()
    chest_ahead = (frame["spine_03"].to_3x3().normalized() @ rest.inverted() @ REST_FORWARD).to_2d()
    swing = chest_ahead.angle_signed(REST_FORWARD.to_2d(), 0.0)
    pivot = frame[STEADY_TRUNK_ROOT].translation.copy()
    names = {STEADY_TRUNK_ROOT, *(child.name for child in armature.data.bones[STEADY_TRUNK_ROOT].children_recursive)}
    turn = Matrix.Translation(pivot) @ Matrix.Rotation(-swing * STEADY_TRUNK_SHARE, 4, "Z") @ Matrix.Translation(-pivot)

    return {name: turn @ matrix if name in names else matrix for name, matrix in frame.items()}


# library action: how its frames are reshaped before the weapons are carried over them
RESHAPE_BY_ACTION = {"Roll": tucked, "Jog_Fwd_Loop": kicked}
# our clip: how its frames are reshaped after that
RESHAPE_BY_CLIP = {"Block_Run_Loop": steadied, "Block_Run_Shield_2H_Loop": steadied}


def bake_sword_moves(character, fingers: dict, relaxed: dict, libraries: dict) -> None:
    carried = {}

    for name, (library_file, action_name, arm_keys, speed) in CARRIED.items():
        frames = library_frames(character, libraries, library_file, action_name)
        frames = retimed(frames, speed) if speed else frames
        print(f"STEP {name}: planted foot at {foot_speed(frames):.2f} m/s")
        # after the step speed: a roll let down onto the ground has no planted foot to measure
        reshape = RESHAPE_BY_ACTION.get(action_name)
        frames = [reshape(character, frame) for frame in frames] if reshape else frames
        own_reshape = RESHAPE_BY_CLIP.get(name)
        frames = [own_reshape(character, frame) for frame in frames] if own_reshape else frames
        carried[name] = (frames, [(share * (len(frames) - 1), arms) for share, arms in arm_keys])

    rig = sword_rig.SwordRig(character, fingers, relaxed)

    for name in AUTHORED:
        bake_authored_clip(rig, name)

    for name, (frames, keys) in carried.items():
        drop_action(name)
        sword_rig.bake(
            rig, name, keys, frames, SWINGING_ARMS.get(name, ()), hold=HOLDS.get(name, sword_rig.SHIELD),
            steady=STEADY_SHIELD.get(name),
        )


def bake_authored_clip(rig, name: str) -> None:
    drop_action(name)
    pinned = (CHAIN_FRAMES[name],) if name in CHAIN_FRAMES else ()
    sword_rig.bake(
        rig, name, AUTHORED[name], cut=name in CUT_CLIPS, pinned=pinned, hold=HOLDS.get(name, sword_rig.SHIELD),
        grab=GRABS.get(name),
    )


def review_frames(names: list) -> dict:
    """Every second frame of the asked clips, fewer of a long one (all the sword moves when none is asked)."""
    names = names or [*AUTHORED, *CARRIED]
    lasts = {name: int(bpy.data.actions[name].frame_range[1]) for name in names}

    return {name: list(range(0, last + 1, max(2, round(last / REVIEW_TILES)))) for name, last in lasts.items()}


def drawn_in(clip: str) -> tuple:
    """The weapons of sword_review.HELD a sheet of this clip shows."""
    pair = dual_moves.REVIEW_WEAPONS.get(clip, "espada_curta")
    by_hold = {
        sword_rig.SHIELD: ("espada_curta", "broquel"), sword_rig.FREE: ("espada_curta",), sword_rig.TWO_HANDS: ("espada_curta",),
        sword_rig.DUAL: (pair, f"{pair}:off"),
    }

    return by_hold.get(HOLDS.get(clip, sword_rig.SHIELD), ("broquel",))


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FRAMES_PER_SECOND
    character = import_armature(RIG_SOURCE)
    grip_library = import_armature(GRIP_SOURCE)
    grip_library.animation_data_create()
    finger_grip = grip_fingers(character, grip_library)
    relaxed_fingers = grip_fingers(character, grip_library, RELAXED_ACTION_BY_SIDE)
    reset_pose(character)

    if "--review" not in arguments and KAYKIT_DIR.exists():
        bake_kaykit_clips(character, finger_grip)
    elif "--review" not in arguments:
        reuse_baked_clips()

    # a review bakes only the clips it was asked for: a pose is seen in a minute instead of ten
    asked = arguments[arguments.index("--review") + 2 :] if "--review" in arguments else []
    views = [name for name in asked if name in (*sword_review.VIEWS, "none")] or list(sword_review.VIEWS)
    asked = [name for name in asked if name not in views]

    for name in [name for name in (*AUTHORED, *CARRIED) if asked and name not in asked]:
        AUTHORED.pop(name, None)
        CARRIED.pop(name, None)

    character.animation_data_create()
    character.animation_data.action = None
    reset_pose(character)
    bake_sword_moves(character, finger_grip, relaxed_fingers, {GRIP_SOURCE.name: grip_library})
    reset_pose(character)

    if "--review" in arguments:
        folder = arguments[arguments.index("--review") + 1]
        sword_review.render(character, review_frames(asked), folder, hides=lambda clip, _frame, weapon: weapon not in drawn_in(clip), views=[view for view in views if view != "none"])
        sys.exit(0)

    for action in list(bpy.data.actions):
        if action.name not in CLIPS and action.name not in AUTHORED and action.name not in CARRIED:
            bpy.data.actions.remove(action)

    export_clips(character)
    print("WROTE", OUTPUT_PATH)
