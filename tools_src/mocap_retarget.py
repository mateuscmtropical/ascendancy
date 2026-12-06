"""WIP, not run yet (see tools_src/mocap/README.md). Monocular motion capture (MediaPipe Pose landmarks) onto the player's Universal rig, in Blender.

The landmarks (art/animations/mocap/*.json, from tools_src/mocap/analyze_window.py) are 33 body points per frame in
metres around the hips. Each bone gets the world rotation change of a frame built from two landmark directions
(its own direction plus a hinge or side direction) against the same frame on the rig's T-pose rest, the
retarget of the vendored blender-animation skill: bone rolls and proportions don't matter. The spine spreads the
twist between the hips and shoulder lines; the sword hand follows the knuckle line, which in a hammer grip runs
along the hilt. MediaPipe gives no position: the lowest foot is put on the ground and the planted foot stays where
it landed, so the hips drop and step with the legs.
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
PINKY_L, PINKY_R, INDEX_L, INDEX_R = 17, 18, 19, 20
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
# a foot counts as planted below this lift (m) over its rest height
PLANT_LIFT = 0.03


def load_landmarks(path: str) -> dict:
    data = json.loads(open(path, encoding="utf-8").read())
    data["world"] = np.array(data["world"], dtype=np.float64)

    return data


def to_rig_space(world: np.ndarray, mirror: bool, yaw_degrees: float) -> np.ndarray:
    """MediaPipe world (x right, y down, z away from the camera) to the rig's Z-up space, turned to face -Y."""
    points = world[:, MIRROR] * np.array([-1.0, 1.0, 1.0]) if mirror else world
    points = np.stack([points[..., 0], points[..., 2], -points[..., 1]], axis=-1)
    angle = math.radians(yaw_degrees)
    turn = np.array([[math.cos(angle), -math.sin(angle), 0.0], [math.sin(angle), math.cos(angle), 0.0], [0, 0, 1]])

    return points @ turn.T


def smooth(points: np.ndarray, sigma_by_landmark: dict, default_sigma: float) -> np.ndarray:
    """Zero-phase Gaussian low-pass over time, per landmark (frames, 33, 3); edges reflect."""
    out = points.copy()

    for landmark in range(points.shape[1]):
        sigma = sigma_by_landmark.get(landmark, default_sigma)
        radius = int(math.ceil(sigma * 3))
        kernel = np.exp(-0.5 * (np.arange(-radius, radius + 1) / sigma) ** 2)
        kernel /= kernel.sum()
        padded = np.pad(points[:, landmark], ((radius, radius), (0, 0)), mode="reflect")
        out[:, landmark] = np.stack([np.convolve(padded[:, axis], kernel, mode="valid") for axis in range(3)], axis=-1)

    return out


def retime(points: np.ndarray, source_keys: list, target_keys: list) -> np.ndarray:
    """Resamples the frames so source key frame i lands on target frame i (piecewise linear in time)."""
    target_frames = np.arange(target_keys[0], target_keys[-1] + 1)
    source_times = np.interp(target_frames, target_keys, source_keys)
    lower = np.clip(np.floor(source_times).astype(int), 0, len(points) - 1)
    upper = np.clip(lower + 1, 0, len(points) - 1)
    weight = (source_times - lower)[:, None, None]

    return points[lower] * (1.0 - weight) + points[upper] * weight


def frame_of(primary: Vector, secondary: Vector) -> Matrix:
    """Orthonormal 3x3 whose Y is primary and X the secondary made perpendicular to it."""
    y_axis = primary.normalized()
    x_axis = (secondary - y_axis * secondary.dot(y_axis)).normalized()

    return Matrix((x_axis, y_axis, x_axis.cross(y_axis))).transposed()


def hinge_normals(upper: np.ndarray, lower: np.ndarray, sigma: float) -> np.ndarray:
    """Bend-plane normal per frame, weighted by how bent the limb is (a straight limb has no plane)."""
    normals = np.cross(upper, lower)
    lengths = np.linalg.norm(normals, axis=1, keepdims=True)
    weights = lengths / (np.linalg.norm(upper, axis=1, keepdims=True) * np.linalg.norm(lower, axis=1, keepdims=True))
    unit = normals / np.maximum(lengths, 1e-9) * weights**2
    smoothed = smooth(unit[:, None, :], {}, sigma)[:, 0]

    return smoothed / np.maximum(np.linalg.norm(smoothed, axis=1, keepdims=True), 1e-9)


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
        "hand_r": frame_of(FORWARD, rig.between("hand_r", "middle_01_r")),
        "hand_l": frame_of(rig.between("hand_l", "middle_01_l"), rig.between("pinky_01_l", "index_01_l")),
    }

    for side in ("l", "r"):
        targets[f"upperarm_{side}"] = frame_of(rig.between(f"upperarm_{side}", f"lowerarm_{side}"), Vector(HINGE_REST[f"arm_{side}"]))
        targets[f"lowerarm_{side}"] = frame_of(rig.between(f"lowerarm_{side}", f"hand_{side}"), Vector(HINGE_REST[f"arm_{side}"]))
        targets[f"thigh_{side}"] = frame_of(rig.between(f"thigh_{side}", f"calf_{side}"), Vector(HINGE_REST[f"leg_{side}"]))
        targets[f"calf_{side}"] = frame_of(rig.between(f"calf_{side}", f"foot_{side}"), Vector(HINGE_REST[f"leg_{side}"]))
        targets[f"foot_{side}"] = frame_of(rig.between(f"foot_{side}", f"ball_{side}"), Vector(HINGE_REST[f"leg_{side}"]))

    return targets


def live_targets(points: np.ndarray, hinge_sigma: float) -> list:
    """Per frame, bone name: frame (3x3) from the landmarks, matching rest_targets."""
    p = points
    hinges = {
        "arm_l": hinge_normals(p[:, ELBOW_L] - p[:, SHOULDER_L], p[:, WRIST_L] - p[:, ELBOW_L], hinge_sigma),
        "arm_r": hinge_normals(p[:, ELBOW_R] - p[:, SHOULDER_R], p[:, WRIST_R] - p[:, ELBOW_R], hinge_sigma),
        "leg_l": hinge_normals(p[:, KNEE_L] - p[:, HIP_L], p[:, ANKLE_L] - p[:, KNEE_L], hinge_sigma),
        "leg_r": hinge_normals(p[:, KNEE_R] - p[:, HIP_R], p[:, ANKLE_R] - p[:, KNEE_R], hinge_sigma),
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
            # hammer grip: the hilt runs along the knuckles, out past the index finger
            "hand_r": frame_of(v[INDEX_R] - v[PINKY_R], v[WRIST_R] - v[ELBOW_R]),
            "hand_l": frame_of(v[WRIST_L] - v[ELBOW_L], v[INDEX_L] - v[PINKY_L]),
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


def solve_pose(armature, world: dict, pelvis_offset: Vector) -> tuple:
    """Pose-bone quaternions giving each driven bone its armature-space rotation (the others keep their rest
    relative to the parent), and the armature-space head of every bone with the pelvis moved by pelvis_offset."""
    pose = {}
    local = {}

    for bone in armature.data.bones:
        rest_relative = bone.parent.matrix_local.inverted() @ bone.matrix_local if bone.parent else bone.matrix_local
        parent_pose = pose[bone.parent.name] if bone.parent else Matrix.Identity(4)
        unposed = parent_pose @ rest_relative
        target = world.get(bone.name, unposed.to_3x3())
        basis = (unposed.to_3x3().inverted() @ target).to_quaternion().normalized()
        moved = Matrix.Translation(pelvis_offset) if bone.name == "pelvis" else Matrix.Identity(4)
        pose[bone.name] = moved @ unposed @ basis.to_matrix().to_4x4()
        local[bone.name] = basis

    return local, {name: matrix.translation.copy() for name, matrix in pose.items()}


def ground_offsets(heads_by_frame: list, rest_heads: dict) -> list:
    """Pelvis offset per frame: the lowest foot on the ground, the planted (lowest) foot kept where it stands."""
    offsets = []
    planted = None
    across = Vector((0.0, 0.0, 0.0))

    for index, heads in enumerate(heads_by_frame):
        lift = {name: heads[name].z - rest_heads[name].z for name in GROUND_BONES}
        lowest = min(lift.values())
        side_lift = {side: min(lift[f"foot_{side}"], lift[f"ball_{side}"]) for side in ("l", "r")}
        lower_side = min(side_lift, key=side_lift.get)

        # hysteresis: the planted foot changes only when it lifts clear of the other one
        if planted is None or side_lift[planted] - side_lift[lower_side] > PLANT_LIFT:
            planted = lower_side

        if index:
            previous = heads_by_frame[index - 1][f"foot_{planted}"]
            slide = heads[f"foot_{planted}"] - previous
            across = across - Vector((slide.x, slide.y, 0.0))

        offsets.append(across + Vector((0.0, 0.0, -lowest)))

    return offsets


def key_action(armature, name: str, locals_by_frame: list, offsets: list):
    """One action (fake user) with every frame's rotations, quaternion hemisphere kept, and the pelvis location."""
    action = bpy.data.actions.new(name)
    slot = action.slots.new(id_type="OBJECT", name=armature.name)
    bag = anim_utils.action_ensure_channelbag_for_slot(action, slot)
    pelvis_rest = armature.data.bones["pelvis"].matrix_local.to_3x3().inverted()
    action.use_fake_user = True

    for bone in armature.data.bones:
        rotations = [frame[bone.name] for frame in locals_by_frame]

        for previous, current in zip(rotations, rotations[1:]):
            current.make_compatible(previous)

        path = f'pose.bones["{bone.name}"].rotation_quaternion'
        armature.pose.bones[bone.name].rotation_mode = "QUATERNION"

        for index in range(4):
            curve = bag.fcurves.new(path, index=index, group_name=bone.name)
            curve.keyframe_points.add(len(rotations))
            curve.keyframe_points.foreach_set("co", [v for frame, q in enumerate(rotations) for v in (frame, q[index])])
            curve.update()

    locations = [pelvis_rest @ offset for offset in offsets]

    for index in range(3):
        curve = bag.fcurves.new('pose.bones["pelvis"].location', index=index, group_name="pelvis")
        curve.keyframe_points.add(len(locations))
        curve.keyframe_points.foreach_set("co", [v for frame, at in enumerate(locations) for v in (frame, at[index])])
        curve.update()

    return action


def build_action(armature, points: np.ndarray, name: str, hinge_sigma: float):
    """Bakes the (smoothed, retimed, rig-space) landmark frames as an action on the armature, from frame 0."""
    rig = RigFrames(armature)
    rest = rest_targets(rig)
    rest_rotation = {bone.name: bone.matrix_local.to_3x3() for bone in armature.data.bones}
    zero = Vector((0.0, 0.0, 0.0))
    solved = [solve_pose(armature, world_rotations(rest, live, rest_rotation), zero) for live in live_targets(points, hinge_sigma)]
    offsets = ground_offsets([heads for _, heads in solved], rig.head)

    return key_action(armature, name, [local for local, _ in solved], offsets)
