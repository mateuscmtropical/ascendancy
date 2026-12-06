"""Monocular motion capture (MediaPipe Pose landmarks) onto the player's Universal rig, in Blender.

The landmarks (art/animations/mocap/*.json, from tools_src/mocap/analyze_window.py) are 33 body points per frame in
metres around the hips. Each bone gets the world rotation change of a frame built from two landmark directions
(its own direction plus a hinge or side direction) against the same frame on the rig's T-pose rest, the
retarget of the vendored blender-animation skill: bone rolls and proportions don't matter. The spine spreads the
twist between the hips and shoulder lines.

The hands don't follow their landmarks: at sword speed the knuckle points of a fist seen from the side swing 5 to
160 degrees from frame to frame. Each hand keeps its rest turn on the forearm, so it rolls with the elbow's bend
plane, and the sword hand bends at the wrist by the blade angle read off the source video at a few frames (the
blade, cocked across the forearm in the high guard, comes in line with the arm through the cut). On the rest pose
the blade points forward, across the forearm, in the elbow's bend plane (WeaponHands.MAIN_GRIP_BASIS).

MediaPipe gives no position: the lowest foot is put on the ground and the planted foot stays where it landed, so
the hips drop and step with the legs. The clip leaves the game's guard and comes back to it: the first and last
frames blend from and to the guard pose, the hips' travel included.
"""

import json
import math

import bpy

import numpy as np
from bpy_extras import anim_utils
from mathutils import Matrix, Quaternion, Vector

# MediaPipe Pose landmark indices
NOSE, EAR_L, EAR_R = 0, 7, 8
SHOULDER_L, SHOULDER_R, ELBOW_L, ELBOW_R, WRIST_L, WRIST_R = 11, 12, 13, 14, 15, 16
HIP_L, HIP_R, KNEE_L, KNEE_R, ANKLE_L, ANKLE_R = 23, 24, 25, 26, 27, 28
TOE_L, TOE_R = 31, 32
MIRROR = [0, 4, 5, 6, 1, 2, 3, 8, 7, 10, 9, 12, 11, 14, 13, 16, 15, 18, 17, 20, 19, 22, 21, 24, 23, 26, 25, 28, 27,
          30, 29, 32, 31]
# hinge normal of each limb on the T-pose rest (character faces -Y, its left is +X): the elbow bends the forearm
# forward, the knee the shin backward
HINGE_REST = {"arm_l": (0.0, 0.0, -1.0), "arm_r": (0.0, 0.0, 1.0), "leg_l": (1.0, 0.0, 0.0), "leg_r": (1.0, 0.0, 0.0)}
FORWARD = Vector((0.0, -1.0, 0.0))
UP = Vector((0.0, 0.0, 1.0))
# the spine bones take this share of the turn from the pelvis to the chest
SPINE_SHARES = {"spine_01": 1.0 / 3.0, "spine_02": 2.0 / 3.0}
# the pelvis leans this share of the trunk's lean (the rest bends in the spine)
PELVIS_LEAN_SHARE = 0.5
NECK_SHARE = 0.5
GROUND_BONES = ("foot_l", "foot_r", "ball_l", "ball_r")
HIPS_BONE = "pelvis"
SWORD_HAND = "hand_r"
SWORD_FOREARM = "lowerarm_r"
# a foot counts as planted below this lift (m) over the other one
PLANT_LIFT = 0.03


def load_landmarks(path: str) -> dict:
    with open(path, encoding="utf-8") as source:
        data = json.load(source)

    data["world"] = np.array(data["world"], dtype=np.float64)

    return data


def to_rig_space(world: np.ndarray, mirror: bool) -> np.ndarray:
    """MediaPipe world (x right, y down, z away from the camera) to the rig's Z-up space (a fencer facing the
    camera faces -Y)."""
    points = world[:, MIRROR] * np.array([-1.0, 1.0, 1.0]) if mirror else world

    return np.stack([points[..., 0], points[..., 2], -points[..., 1]], axis=-1)


def facing_yaw(points: np.ndarray) -> float:
    """Degrees to turn the points about Z so the shield arm, held out at the opponent through the whole window,
    points forward (-Y) on average: the guard's hips stand sideways to the attack and would turn it."""
    reach = (points[:, WRIST_L] - points[:, SHOULDER_L]).mean(axis=0)

    return -math.degrees(math.atan2(reach[0], -reach[1]))


def turned(points: np.ndarray, yaw_degrees: float) -> np.ndarray:
    angle = math.radians(yaw_degrees)
    turn = np.array([[math.cos(angle), -math.sin(angle), 0.0], [math.sin(angle), math.cos(angle), 0.0], [0, 0, 1]])

    return points @ turn.T


def despike(points: np.ndarray, radius: int, limit: float) -> np.ndarray:
    """Replaces a landmark that jumps more than limit (m) off the median of its 2 * radius + 1 neighbouring frames
    with that median (a miss of up to radius frames): at sword speed a blurred wrist is sometimes put behind the
    elbow for a few frames, which the Gaussian would only spread over its neighbours."""
    padded = np.pad(points, ((radius, radius), (0, 0), (0, 0)), mode="edge")
    windows = np.stack([padded[offset:offset + len(points)] for offset in range(2 * radius + 1)])
    median = np.median(windows, axis=0)
    jumps = np.linalg.norm(points - median, axis=-1, keepdims=True) > limit

    return np.where(jumps, median, points)


def smooth(points: np.ndarray, sigma_by_landmark: dict, default_sigma: float) -> np.ndarray:
    """Zero-phase Gaussian low-pass over time, per landmark (frames, landmarks, 3); edges reflect."""
    out = points.copy()

    for landmark in range(points.shape[1]):
        sigma = sigma_by_landmark.get(landmark, default_sigma)
        radius = int(math.ceil(sigma * 3))
        kernel = np.exp(-0.5 * (np.arange(-radius, radius + 1) / sigma) ** 2)
        kernel /= kernel.sum()
        padded = np.pad(points[:, landmark], ((radius, radius), (0, 0)), mode="reflect")
        out[:, landmark] = np.stack([np.convolve(padded[:, axis], kernel, mode="valid") for axis in range(3)], axis=-1)

    return out


def source_times(source_keys: list, clip_keys: list) -> np.ndarray:
    """Source frame (fractional) shown on every clip frame: source key i lands on clip frame i, linear between."""
    return np.interp(np.arange(clip_keys[0], clip_keys[-1] + 1), clip_keys, source_keys)


def resample(points: np.ndarray, times: np.ndarray) -> np.ndarray:
    """The points at fractional frame indices (linear between neighbours)."""
    lower = np.clip(np.floor(times).astype(int), 0, len(points) - 1)
    upper = np.clip(lower + 1, 0, len(points) - 1)
    weight = (times - lower)[:, None, None]

    return points[lower] * (1.0 - weight) + points[upper] * weight


def frame_of(primary: Vector, secondary: Vector) -> Matrix:
    """Orthonormal 3x3 whose Y is primary and X the secondary made perpendicular to it."""
    y_axis = primary.normalized()
    x_axis = (secondary - y_axis * secondary.dot(y_axis)).normalized()

    return Matrix((x_axis, y_axis, x_axis.cross(y_axis))).transposed()


def hinge_normals(upper: np.ndarray, lower: np.ndarray, rest: tuple, sigma: float) -> np.ndarray:
    """Bend-plane normal per frame, weighted by how bent the limb is (a straight limb has no plane: it keeps the
    smoothed plane of its bent neighbours, or the rest one if it is never bent)."""
    normals = np.cross(upper, lower)
    lengths = np.linalg.norm(normals, axis=1, keepdims=True)
    weights = lengths / (np.linalg.norm(upper, axis=1, keepdims=True) * np.linalg.norm(lower, axis=1, keepdims=True))
    unit = normals / np.maximum(lengths, 1e-9) * weights**2
    smoothed = smooth(unit[:, None, :], {}, sigma)[:, 0]
    lengths = np.linalg.norm(smoothed, axis=1, keepdims=True)

    return np.where(lengths > 1e-4, smoothed / np.maximum(lengths, 1e-9), np.array(rest))


def pelvis_up(trunk_up: Vector) -> Vector:
    """The pelvis leans PELVIS_LEAN_SHARE of the trunk's lean; the spine bends the rest."""
    return UP.lerp(trunk_up.normalized(), PELVIS_LEAN_SHARE)


class RigFrames:
    """Rest frames of the rig, built from its joint positions as the landmark frames are built from the points."""

    def __init__(self, armature):
        self.bones = armature.data.bones
        self.head = {bone.name: bone.head_local.copy() for bone in self.bones}

    def between(self, start: str, end: str) -> Vector:
        return self.head[end] - self.head[start]

    def middle(self, first: str, second: str) -> Vector:
        return (self.head[first] + self.head[second]) / 2


def rest_targets(rig: RigFrames) -> dict:
    """Bone name: rest frame (3x3) of the landmark-driven bones."""
    trunk_up = rig.middle("upperarm_l", "upperarm_r") - rig.middle("thigh_l", "thigh_r")
    targets = {
        "pelvis": frame_of(rig.between("thigh_r", "thigh_l"), pelvis_up(trunk_up)),
        "spine_03": frame_of(rig.between("upperarm_r", "upperarm_l"), trunk_up),
        "Head": frame_of(Vector((1.0, 0.0, 0.0)), FORWARD),
    }

    for side in ("l", "r"):
        arm, leg = Vector(HINGE_REST[f"arm_{side}"]), Vector(HINGE_REST[f"leg_{side}"])
        targets[f"upperarm_{side}"] = frame_of(rig.between(f"upperarm_{side}", f"lowerarm_{side}"), arm)
        targets[f"lowerarm_{side}"] = frame_of(rig.between(f"lowerarm_{side}", f"hand_{side}"), arm)
        targets[f"thigh_{side}"] = frame_of(rig.between(f"thigh_{side}", f"calf_{side}"), leg)
        targets[f"calf_{side}"] = frame_of(rig.between(f"calf_{side}", f"foot_{side}"), leg)
        targets[f"foot_{side}"] = frame_of(rig.between(f"foot_{side}", f"ball_{side}"), leg)

    return targets


def live_targets(points: np.ndarray, hinge_sigma: float) -> list:
    """Per frame, bone name: frame (3x3) from the landmarks, matching rest_targets."""
    p = points
    hinges = {
        "arm_l": hinge_normals(p[:, ELBOW_L] - p[:, SHOULDER_L], p[:, WRIST_L] - p[:, ELBOW_L], HINGE_REST["arm_l"], hinge_sigma),
        "arm_r": hinge_normals(p[:, ELBOW_R] - p[:, SHOULDER_R], p[:, WRIST_R] - p[:, ELBOW_R], HINGE_REST["arm_r"], hinge_sigma),
        "leg_l": hinge_normals(p[:, KNEE_L] - p[:, HIP_L], p[:, ANKLE_L] - p[:, KNEE_L], HINGE_REST["leg_l"], hinge_sigma),
        "leg_r": hinge_normals(p[:, KNEE_R] - p[:, HIP_R], p[:, ANKLE_R] - p[:, KNEE_R], HINGE_REST["leg_r"], hinge_sigma),
    }
    limbs = {
        "upperarm": ("arm", SHOULDER_L, ELBOW_L, SHOULDER_R, ELBOW_R),
        "lowerarm": ("arm", ELBOW_L, WRIST_L, ELBOW_R, WRIST_R),
        "thigh": ("leg", HIP_L, KNEE_L, HIP_R, KNEE_R),
        "calf": ("leg", KNEE_L, ANKLE_L, KNEE_R, ANKLE_R),
        "foot": ("leg", ANKLE_L, TOE_L, ANKLE_R, TOE_R),
    }
    frames = []

    for index in range(len(p)):
        v = [Vector(point) for point in p[index]]
        trunk_up = (v[SHOULDER_L] + v[SHOULDER_R]) / 2 - (v[HIP_L] + v[HIP_R]) / 2
        targets = {
            "pelvis": frame_of(v[HIP_L] - v[HIP_R], pelvis_up(trunk_up)),
            "spine_03": frame_of(v[SHOULDER_L] - v[SHOULDER_R], trunk_up),
            "Head": frame_of(v[EAR_L] - v[EAR_R], v[NOSE] - (v[EAR_L] + v[EAR_R]) / 2),
        }

        for bone, (limb, start_l, end_l, start_r, end_r) in limbs.items():
            targets[f"{bone}_l"] = frame_of(v[end_l] - v[start_l], Vector(hinges[f"{limb}_l"][index]))
            targets[f"{bone}_r"] = frame_of(v[end_r] - v[start_r], Vector(hinges[f"{limb}_r"][index]))

        frames.append(targets)

    return frames


def world_rotations(rest: dict, live: dict, rest_rotation: dict) -> dict:
    """Armature-space rotation (3x3) of every driven bone: its landmark frame's change from rest, on its rest."""
    change = {name: (live[name] @ rest[name].transposed()).to_quaternion() for name in rest}
    change.update({name: change["pelvis"].slerp(change["spine_03"], share) for name, share in SPINE_SHARES.items()})
    change["neck_01"] = change["spine_03"].slerp(change["Head"], NECK_SHARE)

    return {name: rotation.to_matrix() @ rest_rotation[name] for name, rotation in change.items()}


def rest_relative(bone) -> Matrix:
    return bone.parent.matrix_local.inverted() @ bone.matrix_local if bone.parent else bone.matrix_local.copy()


def solve_pose(armature, world: dict) -> dict:
    """Pose-bone quaternions giving each driven bone its armature-space rotation; the others keep their rest
    relative to the parent."""
    pose = {}
    local = {}

    for bone in armature.data.bones:
        parent_pose = pose[bone.parent.name] if bone.parent else Matrix.Identity(4)
        unposed = parent_pose @ rest_relative(bone)
        target = world.get(bone.name, unposed.to_3x3())
        basis = (unposed.to_3x3().inverted() @ target).to_quaternion().normalized()
        pose[bone.name] = unposed @ basis.to_matrix().to_4x4()
        local[bone.name] = basis

    return local


def posed_matrices(armature, local: dict, pelvis_location: Vector) -> dict:
    """Armature-space matrix of every bone for local quaternions and the pelvis' pose location."""
    pose = {}

    for bone in armature.data.bones:
        parent_pose = pose[bone.parent.name] if bone.parent else Matrix.Identity(4)
        moved = Matrix.Translation(pelvis_location) if bone.name == HIPS_BONE else Matrix.Identity(4)
        pose[bone.name] = parent_pose @ rest_relative(bone) @ moved @ local[bone.name].to_matrix().to_4x4()

    return pose


def wrist_turn(armature, degrees: float) -> Quaternion:
    """Local turn of the sword hand that brings the blade from across the forearm (rest) to this many degrees
    from the forearm's line, in the elbow's bend plane."""
    bones = armature.data.bones
    forearm = (bones[SWORD_HAND].head_local - bones[SWORD_FOREARM].head_local).normalized()
    axis = FORWARD.cross(forearm).normalized()
    to_local = bones[SWORD_HAND].matrix_local.to_3x3().inverted()

    return Quaternion(to_local @ axis, math.radians(90.0 - degrees))


def blend_weights(count: int, blend_in: int, blend_out: int) -> np.ndarray:
    """Share of the capture on every frame: smooth in from the guard over blend_in frames, back over blend_out."""
    frames = np.arange(count, dtype=np.float64)
    rise = np.clip(frames / max(blend_in, 1), 0.0, 1.0)
    fall = np.clip((count - 1 - frames) / max(blend_out, 1), 0.0, 1.0)
    shares = np.minimum(rise, fall)

    return shares * shares * (3.0 - 2.0 * shares)


def ground_offsets(armature, locals_by_frame: list, start: Vector) -> list:
    """Pelvis offset (armature space) per frame: the lowest foot on the ground, the planted (lowest) foot kept
    where it stands, starting from the start offset across the ground."""
    rest_heads = {name: armature.data.bones[name].head_local for name in GROUND_BONES}
    offsets = []
    planted = None
    across = Vector((start.x, start.y, 0.0))
    previous = None

    for local in locals_by_frame:
        pose = posed_matrices(armature, local, Vector())
        heads = {name: pose[name].translation for name in GROUND_BONES}
        lift = {name: heads[name].z - rest_heads[name].z for name in GROUND_BONES}
        side_lift = {side: min(lift[f"foot_{side}"], lift[f"ball_{side}"]) for side in ("l", "r")}
        lower_side = min(side_lift, key=side_lift.get)

        # hysteresis: the planted foot changes only when it lifts clear of the other one
        if planted is None or side_lift[planted] - side_lift[lower_side] > PLANT_LIFT:
            planted = lower_side

        if previous is not None:
            slide = heads[f"ball_{planted}"] - previous[f"ball_{planted}"]
            across = across - Vector((slide.x, slide.y, 0.0))

        offsets.append(across + Vector((0.0, 0.0, -min(lift.values()))))
        previous = heads

    return offsets


def key_action(armature, name: str, locals_by_frame: list, pelvis_locations: list, skip: set):
    """One action (fake user) with every frame's rotations, quaternion hemisphere kept, and the pelvis location."""
    action = bpy.data.actions.new(name)
    slot = action.slots.new(id_type="OBJECT", name=armature.name)
    bag = anim_utils.action_ensure_channelbag_for_slot(action, slot)
    action.use_fake_user = True

    for bone in armature.data.bones:
        if bone.name in skip:
            continue

        rotations = [frame[bone.name].copy() for frame in locals_by_frame]

        for previous, current in zip(rotations, rotations[1:]):
            current.make_compatible(previous)

        path = f'pose.bones["{bone.name}"].rotation_quaternion'
        armature.pose.bones[bone.name].rotation_mode = "QUATERNION"

        for index in range(4):
            curve = bag.fcurves.new(path, index=index, group_name=bone.name)
            curve.keyframe_points.add(len(rotations))
            curve.keyframe_points.foreach_set("co", [v for frame, q in enumerate(rotations) for v in (frame, q[index])])
            curve.update()

    for index in range(3):
        curve = bag.fcurves.new(f'pose.bones["{HIPS_BONE}"].location', index=index, group_name=HIPS_BONE)
        curve.keyframe_points.add(len(pelvis_locations))
        curve.keyframe_points.foreach_set(
            "co", [v for frame, at in enumerate(pelvis_locations) for v in (frame, at[index])]
        )
        curve.update()

    return action


def build_action(armature, points: np.ndarray, name: str, settings: dict):
    """Bakes the (smoothed, retimed, rig-space) landmark frames as an action on the armature, from frame 0.

    settings: hinge_sigma, blade_degrees (per frame), guard (bone: local quaternion, plus the pelvis location
    under HIPS_BONE + ".location"), blend_in, blend_out, skip (bones left to other keys)."""
    rig = RigFrames(armature)
    rest = rest_targets(rig)
    rest_rotation = {bone.name: bone.matrix_local.to_3x3() for bone in armature.data.bones}
    guard = settings["guard"]
    shares = blend_weights(len(points), settings["blend_in"], settings["blend_out"])
    captured = [solve_pose(armature, world_rotations(rest, live, rest_rotation))
                for live in live_targets(points, settings["hinge_sigma"])]

    for local, degrees in zip(captured, settings["blade_degrees"]):
        local[SWORD_HAND] = local[SWORD_HAND] @ wrist_turn(armature, degrees)

    blended = [
        {bone: guard.get(bone, Quaternion()).slerp(rotation, share) for bone, rotation in local.items()}
        for local, share in zip(captured, shares)
    ]
    from_pelvis = armature.data.bones[HIPS_BONE].matrix_local.to_3x3()
    guard_travel = from_pelvis @ Vector(guard.get(f"{HIPS_BONE}.location", (0.0, 0.0, 0.0)))
    offsets = ground_offsets(armature, blended, guard_travel)
    # the planted foot stays put from the guard on; what the steps drifted away from the guard's stance is
    # given back while the clip blends out (the back foot is stepping home then); the height always comes
    # from the feet on the ground
    drift = guard_travel - offsets[-1]
    middle = len(offsets) // 2
    pelvis_locations = []

    for index, (offset, share) in enumerate(zip(offsets, shares)):
        travel = offset + drift * (1.0 - share) if index > middle else offset.copy()
        travel.z = offset.z
        pelvis_locations.append(from_pelvis.inverted() @ travel)

    return key_action(armature, name, blended, pelvis_locations, settings["skip"])
