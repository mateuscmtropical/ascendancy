"""Unarmed combat clips (guard idle, kicks, uppercut, hook) authored by code on the 65-bone Universal rig.

The CC0 animation libraries bring a jab and a cross but no kicks. Each clip here is a short table of key poses
written in body terms (where the hips, hands and feet are, how the trunk turns and leans); every channel is
interpolated with its own spline, limbs are solved with two-bone IK and the result is baked to bone keys.
All clips start and end in the guard of the library's Punch_Jab, so they chain with it without a pop; the seated
clips of the couple on the plaza bench (SEATED_CLIPS) start from the library's Sitting_Idle instead.

The blows follow the classic animation principles: a wind-up against the blow before it (anticipation), few
frames into the strike and a short hold on it (timing), the trunk and the head arriving a few frames after the
hips (overlapping action, OVERLAP_LAG), and a dip that settles back into the guard (follow-through). Each kick
also comes as a flying kick for the fighter on the move (FLYING_KICKS): the same poses with the body off the ground.

The charged spells (CAST_CLIPS) come in three clips each: the charge (from the guard into the wound-up pose, coiling
more as it goes), a loop that holds that pose trembling, and the release (from the wound-up pose through the blow back
to the guard). The release reaches its blow at the instant the spell fires (features/player/spell_caster.gd).

The player's run (STRIDE_CLIPS) is the library's jog with the feet reaching less far: the same cycle, shorter steps.

Usage:
  blender -b --factory-startup -P tools_src/build_combat_animations.py
Output: art/animations/combat.glb (animations only), imported by Godot as the "combat" AnimationLibrary.
"""

import math
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

PROJECT_DIR = Path(__file__).resolve().parent.parent
RIG_SOURCE = PROJECT_DIR / "art" / "characters" / "adventurer_male.gltf"
GUARD_SOURCE = PROJECT_DIR / "art" / "animations" / "ual1.glb"
GUARD_ACTION = "Punch_Jab"
SEATED_ACTION = "Sitting_Idle_Loop"  # base of the seated clips, so they keep the library's seat height and legs
OUTPUT_PATH = PROJECT_DIR / "art" / "animations" / "combat.glb"
FRAMES_PER_SECOND = 60
SPINE = ("spine_01", "spine_02", "spine_03")
SIDES = ("l", "r")
# limb: (root bone, middle bone, end bone, bone whose head is the limb root)
LIMBS = {
    "hand_l": ("upperarm_l", "lowerarm_l", "hand_l"), "hand_r": ("upperarm_r", "lowerarm_r", "hand_r"),
    "foot_l": ("thigh_l", "calf_l", "foot_l"), "foot_r": ("thigh_r", "calf_r", "foot_r"),
}
POLE_OF_LIMB = {"hand_l": "elbow_l", "hand_r": "elbow_r", "foot_l": "knee_l", "foot_r": "knee_r"}
TURN_OF_END = {"hand_l": "fist_l", "hand_r": "fist_r", "foot_l": "sole_l", "foot_r": "sole_r"}
# How far a hand opens out of the guard's fist toward the flat hand of the rest pose: the share is the x of the channel.
OPEN_OF_SIDE = {"l": "open_l", "r": "open_r"}
# A toe on the ground gives back this share of the foot's pitch, so it stays flat when the heel lifts.
MOVED_BONES = ("root", "pelvis")
TOE_FLATTEN = 0.8
# Above this height over its guard position a foot is in the air and its toe follows it rigidly.
TOE_GROUND_HEIGHT = 0.12
# Seconds the trunk and the head trail the hips in a blow: the body unwinds from the ground up instead of
# turning as one block.
OVERLAP_LAG = {"chest": 0.03, "head": 0.05}
# Clips whose hands ride on the chest: their hand keys are offsets in the chest's frame, so a trunk that turns
# far (a kick turns the hips up to ~110 degrees) carries the guard round with it, as a fighter keeps the guard
# up when kicking, instead of leaving the hands where the guard was in the world and pulling the arms into the
# trunk. Elsewhere the hands are aimed in the world (punches and spells reach for a point ahead).
# Follow-through of the blows (docs/review/disney_referencias.md): where a channel arrives fast at a key and leaves
# it slower, it carries on past the key by this share of its arrival speed and springs back (settle_offset), zero
# on every key, so the blow still lands on its instant. Feet only swing when they arrive fast (a kick), never planted.
SETTLE_SHARE = {"hand_l": 0.3, "hand_r": 0.3, "foot_l": 0.25, "foot_r": 0.25, "chest": 0.2, "head": 0.35}
SETTLE_PERIOD_SECONDS = 0.2
SETTLE_DECAY_SECONDS = 0.083
# a key is a stop when the speed after it is under this share of the speed into it
SETTLE_SLOWDOWN = 0.5
# and the speed into it is at least this share of the channel's fastest stretch in the clip
SETTLE_FAST = 0.4
HANDS_RIDE_CHEST = {"Kick_Front", "Kick_Roundhouse", "Kick_Side", "Kick_Front_Flying", "Kick_Roundhouse_Flying", "Kick_Side_Flying"}


def turn(yaw: float, pitch: float, roll: float) -> Matrix:
    """World rotation from degrees: yaw to the character's left, pitch leaning forward, roll leaning left
    (the character faces -Y)."""
    return Matrix.Rotation(math.radians(yaw), 3, "Z") @ Matrix.Rotation(math.radians(pitch), 3, "X") @ Matrix.Rotation(math.radians(roll), 3, "Y")


def frame_of(direction: Vector, towards: Vector) -> Matrix:
    """Orthonormal frame with Y along direction and X as close to `towards` as it can be."""
    axis = direction.normalized()
    side = towards - axis * towards.dot(axis)
    side = side.normalized() if side.length > 1e-6 else axis.orthogonal().normalized()

    return Matrix((side, axis, side.cross(axis))).transposed()


def bend_point(root: Vector, end: Vector, first: float, second: float, pole: Vector) -> tuple:
    """Middle joint of a two-bone limb and its end as far as the limb reaches towards `end`."""
    reach = end - root
    distance = min(max(reach.length, abs(first - second) + 1e-4), first + second - 1e-4)
    axis = reach.normalized()
    along = (first * first - second * second + distance * distance) / (2.0 * distance)
    out = pole - axis * pole.dot(axis)
    out = out.normalized() if out.length > 1e-6 else axis.orthogonal().normalized()

    return root + axis * along + out * math.sqrt(max(first * first - along * along, 0.0)), root + axis * distance


def spline(keys: list, time: float):
    """Catmull-Rom through (time, value) keys with time-aware tangents; value is a float or a Vector."""
    if time <= keys[0][0]:
        return keys[0][1]

    if time >= keys[-1][0]:
        return keys[-1][1]

    index = next(i for i in range(len(keys) - 1) if keys[i][0] <= time < keys[i + 1][0])
    (t1, p1), (t2, p2) = keys[index], keys[index + 1]
    t0, p0 = keys[index - 1] if index > 0 else (t1 - (t2 - t1), p1)
    t3, p3 = keys[index + 2] if index + 2 < len(keys) else (t2 + (t2 - t1), p2)
    span = t2 - t1
    m1 = (p2 - p0) * (span / (t2 - t0))
    m2 = (p3 - p1) * (span / (t3 - t1))
    s = (time - t1) / span
    s2, s3 = s * s, s * s * s

    return p1 * (2 * s3 - 3 * s2 + 1) + m1 * (s3 - 2 * s2 + s) + p2 * (-2 * s3 + 3 * s2) + m2 * (s3 - s2)


def stops(keys: list, slowdown: float = SETTLE_SLOWDOWN) -> list:
    """(time, arrival speed, next key's time) of every key a Vector channel reaches fast (at least SETTLE_FAST of its
    fastest stretch in the clip) and leaves slower: the end of the blow, not the slow drift of a hold after it."""
    spans = [(t0, p0, t1, p1) for (t0, p0), (t1, p1) in zip(keys, keys[1:]) if t0 < t1 and isinstance(p1, Vector)]
    fastest = max(((p1 - p0).length / (t1 - t0) for t0, p0, t1, p1 in spans), default=0.0)
    found = []

    for (t0, p0, t1, p1), (_, _, t2, p2) in zip(spans, spans[1:]):
        arriving = (p1 - p0) / (t1 - t0)
        leaving = (p2 - p1) / (t2 - t1)

        if arriving.length >= fastest * SETTLE_FAST and leaving.length < arriving.length * slowdown:
            found.append((t1, arriving, t2))

    return found


def swing(after: float, span: float, pace: float, decay: float) -> float:
    """A damped swing that starts at zero with full speed and is faded out by the end of the span."""
    if after <= 0.0 or after >= span:
        return 0.0

    return math.sin(pace * after) * math.exp(-after / decay) * (1.0 - (after / span) ** 2)


def settle_offset(stops_found: list, time: float, share: float, period: float, decay: float) -> Vector:
    """The follow-through past each stop: on in the direction it arrived, then back, zero on every key."""
    pace = 2.0 * math.pi / period
    offset = Vector((0.0, 0.0, 0.0))

    for key_time, arriving, next_time in stops_found:
        offset += arriving * (share / pace) * swing(time - key_time, next_time - key_time, pace, decay)

    return offset


class Rig:
    """The armature in its guard pose: where every joint is, how every bone is turned, how long the limbs are."""

    def __init__(self, armature) -> None:
        self.armature = armature
        self.bones = [bone.name for bone in armature.data.bones]  # parents come before children
        self.parent = {bone.name: bone.parent.name if bone.parent else None for bone in armature.data.bones}
        self.rest_local = {bone.name: (bone.parent.matrix_local.inverted() @ bone.matrix_local if bone.parent else bone.matrix_local.copy()) for bone in armature.data.bones}
        self.guard_basis = {bone.name: bone.matrix_basis.copy() for bone in armature.pose.bones}
        self.guard = {bone.name: bone.matrix.copy() for bone in armature.pose.bones}
        self.guard_turn = {name: matrix.to_3x3().normalized() for name, matrix in self.guard.items()}
        self.joint = {name: matrix.translation.copy() for name, matrix in self.guard.items()}
        self.hands_ride_chest = False
        self.lengths = {limb: ((self.joint[middle] - self.joint[root]).length, (self.joint[end] - self.joint[middle]).length) for limb, (root, middle, end) in LIMBS.items()}
        self.guard_pole = {limb: self.joint[middle] - (self.joint[root] + self.joint[end]) / 2.0 for limb, (root, middle, end) in LIMBS.items()}
        self.guard_heading = {side: self.heading(self.joint[f"ball_{side}"] - self.joint[f"foot_{side}"]) for side in SIDES}
        self.toe_turns = {}
        self.finger_side = {}

        for name in self.bones:
            self.finger_side.update({name: side for side in SIDES if self.parent[name] == f"hand_{side}" or self.finger_side.get(self.parent[name]) == side})

    @staticmethod
    def heading(toe: Vector) -> float:
        """Degrees the toes point to the character's left of straight ahead."""
        return math.degrees(math.atan2(toe.x, -toe.y))

    def guard_channels(self) -> dict:
        channels = {"pelvis": self.joint["pelvis"].copy(), "hips": Vector((0.0, 0.0, 0.0)), "chest": Vector((0.0, 0.0, 0.0)), "head": Vector((0.0, 0.0, 0.0))}
        channels.update({channel: Vector((0.0, 0.0, 0.0)) for channel in OPEN_OF_SIDE.values()})

        for limb, (_, _, end) in LIMBS.items():
            channels[limb] = self.joint[end].copy()
            channels[POLE_OF_LIMB[limb]] = self.guard_pole[limb].normalized()
            channels[TURN_OF_END[limb]] = Vector((self.guard_heading[limb[-1]] if limb.startswith("foot") else 0.0, 0.0, 0.0))

        return channels

    def finger_basis(self, name: str, pose: dict) -> Matrix:
        """A bone keeps the guard's pose; a finger uncurls from the guard's fist by the share its hand is open."""
        side = self.finger_side.get(name)
        share = min(max(pose[OPEN_OF_SIDE[side]].x, 0.0), 1.0) if side else 0.0

        return self.guard_basis[name].lerp(Matrix.Identity(4), share) if share > 0.0 else self.guard_basis[name]

    def solve(self, pose: dict) -> dict:
        """Armature-space matrix of every bone for one set of channel values."""
        hips = turn(*pose["hips"])
        chest = pose["chest"]
        spine_turns = {name: hips @ turn(*(chest * ((index + 1) / len(SPINE)))) for index, name in enumerate(SPINE)}
        head_turn = turn(*pose["head"])
        turns = {"pelvis": hips, **spine_turns, "Head": head_turn, "neck_01": spine_turns[SPINE[-1]].to_quaternion().slerp(head_turn.to_quaternion(), 0.5).to_matrix()}
        turns.update({f"clavicle_{side}": spine_turns[SPINE[-1]] for side in SIDES})
        world = {}

        for name in self.bones:
            parent = self.parent[name]
            carried = world[parent] @ self.rest_local[name] if parent else self.rest_local[name].copy()

            if name == "pelvis":
                world[name] = Matrix.Translation(pose["pelvis"]) @ (hips @ self.guard_turn[name]).to_4x4()
            elif name in turns:
                world[name] = Matrix.Translation(carried.translation) @ (turns[name] @ self.guard_turn[name]).to_4x4()
            else:
                world[name] = carried @ self.finger_basis(name, pose)

            limb = next((key for key, chain in LIMBS.items() if chain[2] == name), None)

            if limb:
                self.solve_limb(limb, self.carried_hand(limb, pose, world), world)

        return world

    def carried_hand(self, limb: str, pose: dict, world: dict) -> dict:
        """The pose with a hand's target and elbow pole carried by how far the chest has turned from the guard."""
        if not (self.hands_ride_chest and limb.startswith("hand")):
            return pose

        chest = SPINE[-1]
        carry = world[chest] @ self.guard[chest].inverted()
        pole = POLE_OF_LIMB[limb]
        return {**pose, limb: carry @ pose[limb], pole: carry.to_3x3() @ pose[pole]}

    def solve_limb(self, limb: str, pose: dict, world: dict) -> None:
        """Re-aims the three bones of a limb once its end bone has been reached in the walk down the skeleton."""
        root, middle, end = LIMBS[limb]
        first, second = self.lengths[limb]
        root_point = world[root].translation.copy()
        middle_point, end_point = bend_point(root_point, pose[limb], first, second, pose[POLE_OF_LIMB[limb]])
        guard_frames = (frame_of(self.joint[middle] - self.joint[root], self.guard_pole[limb]), frame_of(self.joint[end] - self.joint[middle], self.guard_pole[limb]))
        pole = middle_point - (root_point + end_point) / 2.0
        pose_frames = (frame_of(middle_point - root_point, pole), frame_of(end_point - middle_point, pole))
        upper_turn = pose_frames[0] @ guard_frames[0].transposed()
        lower_turn = pose_frames[1] @ guard_frames[1].transposed()
        yaw, pitch, roll = pose[TURN_OF_END[limb]]
        side = limb[-1]
        from_guard = Matrix.Rotation(math.radians(-self.guard_heading[side]), 3, "Z")
        # a hand rides on its forearm, twists about it (yaw) and bends at the wrist about the elbow's hinge (pitch);
        # a foot is aimed in the world, whatever the shin does
        forearm = (self.joint[end] - self.joint[middle]).normalized()
        hinge = forearm.cross(self.guard_pole[limb]).normalized()
        hand_turn = lower_turn @ Matrix.Rotation(math.radians(yaw), 3, forearm) @ Matrix.Rotation(math.radians(pitch), 3, hinge)
        end_turn = hand_turn if limb.startswith("hand") else turn(yaw, pitch, roll) @ from_guard

        world[root] = Matrix.Translation(root_point) @ (upper_turn @ self.guard_turn[root]).to_4x4()
        world[middle] = Matrix.Translation(middle_point) @ (lower_turn @ self.guard_turn[middle]).to_4x4()
        world[end] = Matrix.Translation(end_point) @ (end_turn @ self.guard_turn[end]).to_4x4()

        if limb.startswith("foot"):
            grounded = min(max(1.0 - (end_point.z - self.joint[end].z) / TOE_GROUND_HEIGHT, 0.0), 1.0)
            self.toe_turns[f"ball_{side}"] = turn(yaw, pitch * (1.0 - TOE_FLATTEN * grounded), roll) @ from_guard

    def finish_toes(self, world: dict) -> None:
        for toe, toe_turn in self.toe_turns.items():
            foot = self.parent[toe]
            carried = world[foot] @ self.rest_local[toe]
            world[toe] = Matrix.Translation(carried.translation) @ (toe_turn @ self.guard_turn[toe]).to_4x4()
            leaf = next((name for name in self.bones if self.parent[name] == toe), None)

            if leaf:
                world[leaf] = world[toe] @ self.rest_local[leaf] @ self.guard_basis[leaf]

    def apply(self, world: dict, frame: int) -> None:
        for name in self.bones:
            parent = self.parent[name]
            carried = world[parent] @ self.rest_local[name] if parent else self.rest_local[name]
            bone = self.armature.pose.bones[name]

            bone.matrix_basis = carried.inverted() @ world[name]
            bone.keyframe_insert("rotation_quaternion", frame=frame)

            if name == "pelvis":
                bone.keyframe_insert("location", frame=frame)


def V(x: float, y: float, z: float) -> Vector:
    return Vector((x, y, z))


def clip_keys(rig: Rig, seconds: float, poses: list, base: dict | None = None, lag: dict | None = None, end_base: dict | None = None) -> dict:
    """Per channel, the (time, value) keys of a clip. A pose names only the channels it sets, as offsets from
    the guard (positions in metres: x to the character's left, y backwards, z up; turns in degrees). Two kinds
    of channel are absolute instead: limb poles (the direction the elbow or knee points) and soles (toe heading
    to the left of straight ahead, toes-down pitch, roll with the instep to the left). Every channel starts and
    ends in the guard. A looping clip (riding) gives a base pose instead: it starts and ends there, and its key
    poses are offsets from the base. `lag` delays the keys of the channels it names (seconds). A clip that goes from
    one pose to another (the charge and the release of a spell) gives `end_base` too: it starts in `base`, ends in
    `end_base` and its key poses are offsets from the guard."""
    guard = rig.guard_channels()
    lag = lag or {}
    poles = set(POLE_OF_LIMB.values())
    soles = {"sole_l", "sole_r"}
    absolutes = poles | soles
    base = base or {}

    def resting(pose: dict) -> dict:
        return {channel: (pose[channel].normalized() if channel in poles else pose[channel]) if channel in absolutes and channel in pose else value + pose.get(channel, Vector((0.0, 0.0, 0.0))) for channel, value in guard.items()}

    first = resting(base)
    last = first if end_base is None else resting(end_base)
    rest = first if end_base is None else guard
    keys = {channel: [(0.0, value)] for channel, value in first.items()}

    for time, pose in poses:
        for channel, value in pose.items():
            absolute = value.normalized() if channel in poles else value
            keys[channel].append((time + lag.get(channel, 0.0), absolute if channel in absolutes else rest[channel] + value))

    for channel, value in last.items():
        keys[channel].append((seconds, value))

    return keys


def open_clip(armature, name: str):
    action = bpy.data.actions.new(name)

    armature.animation_data_create()
    armature.animation_data.action = action

    return action


def close_clip(armature, name: str, action, seconds: float) -> None:
    track = armature.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 0, action)
    armature.animation_data.action = None
    print(f"CLIP {name} {seconds:.2f}s")


def bake_clip(rig: Rig, name: str, seconds: float, poses: list, base: dict | None = None, lag: dict | None = None, end_base: dict | None = None, settle: dict | None = None) -> None:
    """One clip, a key per frame. With `settle` (channel: share) the channels it names follow through their stops."""
    action = open_clip(rig.armature, name)
    rig.hands_ride_chest = name in HANDS_RIDE_CHEST
    keys = clip_keys(rig, seconds, poses, base, lag, end_base)
    settle = settle or {}
    found = {channel: stops(keys[channel]) for channel in settle if channel in keys}

    for frame in range(round(seconds * FRAMES_PER_SECOND) + 1):
        time = frame / FRAMES_PER_SECOND
        pose = {channel: spline(channel_keys, time) for channel, channel_keys in keys.items()}
        pose.update({
            channel: pose[channel] + settle_offset(found[channel], time, settle[channel], SETTLE_PERIOD_SECONDS, SETTLE_DECAY_SECONDS)
            for channel in found
        })
        world = rig.solve(pose)

        rig.finish_toes(world)
        rig.apply(world, frame)

    close_clip(rig.armature, name, action, seconds)


def shorten_stride(rig: Rig, world: dict, share: float) -> dict:
    """The same pose with each foot only `share` as far ahead of or behind its hip, at the same height: the knee
    bends to make up for it, the foot keeps its own turn and whatever hangs from the leg goes along."""
    shortened = dict(world)

    for side in SIDES:
        root, middle, end = LIMBS[f"foot_{side}"]
        hip, knee, foot = (world[name].translation for name in (root, middle, end))
        target = Vector((foot.x, hip.y + (foot.y - hip.y) * share, foot.z))
        new_knee, new_foot = bend_point(hip, target, (knee - hip).length, (foot - knee).length, knee - (hip + foot) / 2.0)
        upper_turn = (knee - hip).rotation_difference(new_knee - hip).to_matrix()
        lower_turn = (foot - knee).rotation_difference(new_foot - new_knee).to_matrix()

        shortened[root] = Matrix.Translation(hip) @ (upper_turn @ world[root].to_3x3()).to_4x4()
        shortened[middle] = Matrix.Translation(new_knee) @ (lower_turn @ world[middle].to_3x3()).to_4x4()
        shortened[end] = Matrix.Translation(new_foot) @ world[end].to_3x3().to_4x4()

    for name in rig.bones:
        parent = rig.parent[name]

        # a bone carried by one that moved keeps its place on it (toes, twist bones)
        if parent and shortened[name] is world[name] and shortened[parent] is not world[parent]:
            shortened[name] = shortened[parent] @ world[parent].inverted() @ world[name]

    return shortened


def bake_stride_clip(rig: Rig, name: str, frames: list, share: float) -> None:
    action = open_clip(rig.armature, name)

    for frame, world in enumerate(frames):
        rig.apply(shorten_stride(rig, world, share), frame)

    close_clip(rig.armature, name, action, (len(frames) - 1) / FRAMES_PER_SECOND)


# Key poses. Stance of the guard: left foot and left hand lead, right side behind; the target is in front (-Y).
# Guard soles: left foot heads -6 degrees, right foot -44 (turned out).
CLIPS = {
    # breathing and a small bounce, to stand in guard between blows
    "Fight_Idle_Loop": (1.4, [
        (0.35, {"pelvis": V(0.0, 0.0, -0.012), "hand_l": V(0.0, 0.005, -0.012), "hand_r": V(0.0, 0.0, -0.01), "chest": V(0.0, 1.5, 0.0)}),
        (0.70, {"pelvis": V(0.004, 0.0, 0.0), "hand_l": V(0.004, 0.0, 0.004), "hand_r": V(0.0, 0.0, 0.003)}),
        (1.05, {"pelvis": V(0.0, 0.0, -0.012), "hand_l": V(0.0, -0.005, -0.01), "hand_r": V(0.0, 0.0, -0.012), "chest": V(0.0, 1.5, 0.0)}),
    ]),
    # rear-leg push kick: weight over the lead leg, knee up, heel driven out by the hips, back the same way
    "Kick_Front": (0.90, [
        (0.10, {"pelvis": V(0.07, -0.03, -0.05), "hips": V(6.0, 4.0, 0.0), "chest": V(0.0, 7.0, 0.0), "foot_r": V(0.0, -0.02, 0.05), "sole_r": V(-40.0, 28.0, 0.0), "hand_r": V(0.03, 0.02, 0.03), "hand_l": V(0.0, 0.02, 0.02)}),
        (0.24, {"pelvis": V(0.11, -0.06, 0.02), "hips": V(14.0, -8.0, 0.0), "chest": V(0.0, 10.0, 0.0), "foot_r": V(0.14, -0.50, 0.58), "sole_r": V(-10.0, 30.0, 0.0), "knee_r": V(-0.05, -1.0, 0.75), "sole_l": V(12.0, 0.0, 0.0), "hand_r": V(0.05, 0.03, 0.05), "hand_l": V(0.02, 0.06, -0.02)}),
        (0.34, {"pelvis": V(0.11, -0.17, 0.03), "hips": V(18.0, -26.0, 0.0), "chest": V(0.0, 12.0, 0.0), "head": V(0.0, 4.0, 0.0), "foot_r": V(0.16, -1.36, 0.88), "sole_r": V(0.0, -35.0, 0.0), "knee_r": V(0.0, -0.4, 1.0), "sole_l": V(18.0, 0.0, 0.0), "hand_r": V(-0.10, 0.20, -0.22), "hand_l": V(0.02, 0.07, -0.03)}),
        (0.40, {"pelvis": V(0.11, -0.18, 0.03), "hips": V(18.0, -27.0, 0.0), "foot_r": V(0.16, -1.38, 0.89), "sole_r": V(0.0, -38.0, 0.0), "hand_r": V(-0.11, 0.22, -0.24)}),
        (0.54, {"pelvis": V(0.10, -0.07, 0.02), "hips": V(12.0, -8.0, 0.0), "chest": V(0.0, 8.0, 0.0), "foot_r": V(0.13, -0.55, 0.55), "sole_r": V(-10.0, 25.0, 0.0), "knee_r": V(-0.05, -1.0, 0.7), "sole_l": V(12.0, 0.0, 0.0), "hand_r": V(0.0, 0.08, -0.05)}),
        (0.72, {"pelvis": V(0.02, 0.0, -0.045), "hips": V(2.0, 0.0, 0.0), "chest": V(0.0, 5.0, 0.0), "foot_r": V(0.0, 0.0, 0.01), "sole_r": V(-40.0, 8.0, 0.0), "hand_r": V(0.0, 0.0, -0.03), "hand_l": V(0.0, 0.0, -0.03)}),
    ]),
    # rear-leg roundhouse: support foot turns out, hips roll over, the shin whips across at rib height
    "Kick_Roundhouse": (1.00, [
        (0.10, {"pelvis": V(0.08, -0.03, -0.05), "hips": V(18.0, 3.0, 0.0), "chest": V(-12.0, 5.0, 0.0), "sole_l": V(30.0, 0.0, 0.0), "foot_r": V(-0.02, -0.02, 0.05), "sole_r": V(-40.0, 30.0, 0.0), "hand_r": V(-0.04, -0.03, 0.03)}),
        (0.24, {"pelvis": V(0.13, -0.05, 0.03), "hips": V(58.0, -4.0, 14.0), "chest": V(-12.0, 0.0, 6.0), "head": V(0.0, 0.0, 6.0), "sole_l": V(75.0, 0.0, 0.0), "knee_l": V(0.97, -0.26, 0.1), "foot_r": V(-0.36, -0.22, 0.92), "sole_r": V(-60.0, 40.0, 40.0), "knee_r": V(-0.8, -0.9, 0.5), "hand_r": V(-0.05, -0.02, 0.0), "hand_l": V(-0.04, 0.05, 0.02)}),
        (0.33, {"pelvis": V(0.15, -0.10, 0.04), "hips": V(104.0, -6.0, 26.0), "chest": V(-26.0, 0.0, 8.0), "head": V(0.0, 0.0, 10.0), "sole_l": V(115.0, 0.0, 0.0), "knee_l": V(0.9, 0.42, 0.1), "foot_r": V(0.24, -1.28, 1.02), "sole_r": V(12.0, 12.0, 80.0), "knee_r": V(-0.3, -0.8, 0.6), "hand_r": V(-0.26, 0.26, -0.30), "elbow_r": V(-0.6, 0.6, -0.5), "hand_l": V(-0.10, 0.08, 0.03)}),
        (0.39, {"pelvis": V(0.15, -0.10, 0.04), "hips": V(112.0, -6.0, 26.0), "chest": V(-28.0, 0.0, 8.0), "sole_l": V(118.0, 0.0, 0.0), "foot_r": V(0.42, -1.18, 1.00), "sole_r": V(22.0, 12.0, 82.0), "hand_r": V(-0.30, 0.30, -0.34)}),
        (0.54, {"pelvis": V(0.12, -0.05, 0.03), "hips": V(64.0, -4.0, 14.0), "chest": V(-12.0, 0.0, 6.0), "head": V(0.0, 0.0, 6.0), "sole_l": V(80.0, 0.0, 0.0), "knee_l": V(0.98, -0.17, 0.1), "foot_r": V(-0.30, -0.28, 0.86), "sole_r": V(-55.0, 40.0, 40.0), "knee_r": V(-0.8, -0.9, 0.5), "hand_r": V(-0.10, 0.10, -0.10)}),
        (0.78, {"pelvis": V(0.02, 0.0, -0.05), "hips": V(4.0, 0.0, 0.0), "chest": V(4.0, 5.0, 0.0), "sole_l": V(-2.0, 0.0, 0.0), "foot_r": V(0.0, 0.0, 0.01), "sole_r": V(-42.0, 6.0, 0.0), "hand_r": V(0.0, 0.0, -0.03), "hand_l": V(0.0, 0.0, -0.03)}),
    ]),
    # lead-leg side kick: the body turns side-on, knee to the chest, heel thrust straight out, trunk leaning away
    "Kick_Side": (1.05, [
        (0.13, {"pelvis": V(-0.10, 0.10, -0.055), "hips": V(-35.0, 3.0, 0.0), "chest": V(6.0, 5.0, 0.0), "sole_r": V(-84.0, 0.0, 0.0), "knee_r": V(-0.99, -0.1, 0.1), "foot_l": V(-0.03, 0.03, 0.05), "sole_l": V(-36.0, 25.0, 0.0), "hand_l": V(-0.03, 0.04, -0.02)}),
        (0.28, {"pelvis": V(-0.17, 0.20, 0.02), "hips": V(-78.0, 0.0, -10.0), "chest": V(10.0, 0.0, -4.0), "head": V(0.0, 0.0, -6.0), "sole_r": V(-154.0, 0.0, 0.0), "knee_r": V(-0.44, 0.9, 0.1), "foot_l": V(-0.22, 0.02, 0.62), "sole_l": V(-88.0, 10.0, -25.0), "knee_l": V(0.3, -1.0, 0.9), "hand_l": V(-0.10, 0.06, -0.12), "hand_r": V(0.06, 0.02, 0.0)}),
        (0.38, {"pelvis": V(-0.19, 0.16, 0.03), "hips": V(-88.0, 0.0, -30.0), "chest": V(8.0, 0.0, -10.0), "head": V(0.0, 0.0, -14.0), "sole_r": V(-188.0, 0.0, 0.0), "knee_r": V(0.14, 0.99, 0.1), "foot_l": V(-0.22, -1.06, 0.92), "sole_l": V(-98.0, 0.0, -72.0), "knee_l": V(0.2, -0.6, 1.0), "hand_l": V(-0.12, -0.10, -0.26), "elbow_l": V(0.3, -0.2, -1.0), "hand_r": V(0.08, 0.04, -0.02)}),
        (0.45, {"pelvis": V(-0.19, 0.15, 0.03), "hips": V(-88.0, 0.0, -31.0), "sole_r": V(-190.0, 0.0, 0.0), "foot_l": V(-0.22, -1.08, 0.93), "sole_l": V(-98.0, 0.0, -75.0), "hand_l": V(-0.12, -0.11, -0.27)}),
        (0.60, {"pelvis": V(-0.16, 0.19, 0.02), "hips": V(-76.0, 0.0, -10.0), "chest": V(10.0, 0.0, -4.0), "head": V(0.0, 0.0, -6.0), "sole_r": V(-154.0, 0.0, 0.0), "knee_r": V(-0.44, 0.9, 0.1), "foot_l": V(-0.20, 0.0, 0.58), "sole_l": V(-88.0, 10.0, -25.0), "knee_l": V(0.3, -1.0, 0.9), "hand_l": V(-0.08, 0.04, -0.10)}),
        (0.84, {"pelvis": V(-0.01, 0.01, -0.05), "hips": V(-4.0, 0.0, 0.0), "chest": V(0.0, 5.0, 0.0), "sole_r": V(-48.0, 0.0, 0.0), "foot_l": V(0.0, 0.0, 0.01), "sole_l": V(-6.0, 6.0, 0.0), "hand_l": V(0.0, 0.0, -0.03), "hand_r": V(0.0, 0.0, -0.03)}),
    ]),
    # Lead jab and rear cross, in place of the library's (whose arm left the trunk by a hand's width and whose feet
    # and hips stayed put: from the game camera, behind, the blow did not read). The front foot steps half a pace,
    # the hips and the trunk turn behind the fist, the other hand rides forward with the body, and all of it comes
    # back to the guard. Same lengths and strike instants as the library's (FighterMoves: 0.21 and 0.29 s).
    # Seen from the side the arm still stopped bent and the step was a shuffle (comparison A20; Elden Ring's bare
    # fists lunge long, the trunk over the front knee, the arm straight): the fist reaches 10 cm further, the front
    # foot steps 12 cm longer and the trunk leans in 6 degrees more. Numbers of Claude, the owner did not choose them.
    "Punch_Jab": (0.87, [
        (0.08, {"pelvis": V(0.0, 0.03, -0.03), "hips": V(8.0, 0.0, 0.0), "chest": V(8.0, 2.0, 0.0), "hand_l": V(0.0, 0.06, -0.02)}),
        (0.14, {"foot_l": V(0.0, -0.18, 0.06)}),
        (0.21, {"pelvis": V(0.0, -0.24, -0.07), "hips": V(-26.0, 6.0, 0.0), "chest": V(-18.0, 14.0, 0.0), "hand_l": V(-0.06, -0.62, -0.03), "hand_r": V(0.04, -0.14, 0.0), "foot_l": V(0.0, -0.34, 0.0)}),
        (0.28, {"pelvis": V(0.0, -0.25, -0.08), "hips": V(-28.0, 6.0, 0.0), "chest": V(-20.0, 14.0, 0.0), "hand_l": V(-0.06, -0.59, -0.04), "hand_r": V(0.04, -0.14, 0.0), "foot_l": V(0.0, -0.34, 0.0)}),
        (0.50, {"pelvis": V(0.0, -0.12, -0.04), "hips": V(-8.0, 0.0, 0.0), "chest": V(-8.0, 3.0, 0.0), "hand_l": V(-0.02, -0.12, 0.0), "hand_r": V(0.02, -0.05, 0.0), "foot_l": V(0.0, -0.18, 0.05)}),
        (0.66, {"pelvis": V(0.0, 0.0, -0.02), "hand_l": V(0.0, 0.0, -0.02), "foot_l": V(0.0, 0.0, 0.0)}),
    ]),
    "Punch_Cross": (1.00, [
        (0.12, {"pelvis": V(-0.02, 0.04, -0.05), "hips": V(-14.0, 2.0, 0.0), "chest": V(-16.0, 4.0, 0.0), "hand_r": V(-0.03, 0.06, -0.02), "hand_l": V(0.0, 0.02, 0.0)}),
        (0.21, {"foot_l": V(0.0, -0.20, 0.07)}),
        (0.29, {"pelvis": V(0.02, -0.30, -0.09), "hips": V(40.0, 8.0, 0.0), "chest": V(48.0, 16.0, 0.0), "hand_r": V(0.16, -0.78, -0.03), "hand_l": V(-0.02, -0.16, 0.02), "foot_l": V(0.0, -0.38, 0.0), "foot_r": V(0.0, -0.08, 0.03)}),
        (0.36, {"pelvis": V(0.02, -0.31, -0.10), "hips": V(43.0, 8.0, 0.0), "chest": V(52.0, 16.0, 0.0), "hand_r": V(0.16, -0.74, -0.04), "hand_l": V(-0.02, -0.16, 0.02), "foot_l": V(0.0, -0.38, 0.0), "foot_r": V(0.0, -0.08, 0.03)}),
        (0.60, {"pelvis": V(0.0, -0.14, -0.05), "hips": V(12.0, 0.0, 0.0), "chest": V(14.0, 4.0, 0.0), "hand_r": V(0.04, -0.16, 0.0), "hand_l": V(0.0, -0.05, 0.0), "foot_l": V(0.0, -0.20, 0.06), "foot_r": V(0.0, 0.0, 0.0)}),
        (0.80, {"pelvis": V(0.0, 0.0, -0.02), "hand_r": V(0.0, 0.0, -0.02), "foot_l": V(0.0, 0.0, 0.0)}),
    ]),
    # rear uppercut: dip and coil to the rear side, then legs and hips throw the fist up the centre line
    "Punch_Uppercut": (0.70, [
        (0.11, {"pelvis": V(-0.03, 0.02, -0.13), "hips": V(-18.0, 6.0, -5.0), "chest": V(-12.0, 12.0, -10.0), "hand_r": V(0.02, -0.02, -0.30), "elbow_r": V(-0.3, 0.9, -0.4), "hand_l": V(-0.02, 0.05, 0.0)}),
        (0.21, {"pelvis": V(0.03, -0.05, 0.03), "hips": V(30.0, -4.0, 2.0), "chest": V(16.0, -8.0, 4.0), "head": V(0.0, -3.0, 0.0), "hand_r": V(0.25, -0.33, 0.11), "elbow_r": V(-0.3, 0.2, -1.0), "fist_r": V(60.0, 0.0, 0.0), "foot_r": V(0.02, -0.04, 0.05), "sole_r": V(-22.0, 34.0, 0.0), "hand_l": V(-0.05, 0.10, -0.02)}),
        (0.27, {"pelvis": V(0.03, -0.05, 0.04), "hips": V(34.0, -5.0, 2.0), "chest": V(18.0, -10.0, 4.0), "hand_r": V(0.26, -0.31, 0.19), "fist_r": V(60.0, 0.0, 0.0), "foot_r": V(0.02, -0.04, 0.06), "sole_r": V(-20.0, 38.0, 0.0)}),
        (0.44, {"pelvis": V(0.01, -0.01, -0.01), "hips": V(8.0, 0.0, 0.0), "chest": V(4.0, 0.0, 0.0), "hand_r": V(0.08, -0.08, 0.06), "fist_r": V(15.0, 0.0, 0.0), "foot_r": V(0.0, -0.01, 0.01), "sole_r": V(-40.0, 8.0, 0.0)}),
        (0.56, {"pelvis": V(0.0, 0.0, -0.03), "hips": V(-3.0, 0.0, 0.0), "chest": V(-3.0, 4.0, 0.0), "hand_r": V(0.0, 0.0, -0.035), "hand_l": V(0.0, 0.0, -0.02)}),
    ]),
    # lead hook: short coil, then the whole lead side turns in with the elbow up and the forearm level
    "Punch_Hook": (0.62, [
        (0.09, {"pelvis": V(0.03, 0.0, -0.03), "hips": V(12.0, 0.0, 0.0), "chest": V(10.0, 2.0, 0.0), "hand_l": V(0.10, 0.12, -0.03), "elbow_l": V(1.0, 0.4, -0.2), "hand_r": V(0.02, 0.03, 0.02)}),
        (0.18, {"pelvis": V(-0.02, -0.03, -0.01), "hips": V(-34.0, 0.0, 0.0), "chest": V(-30.0, 4.0, 0.0), "foot_l": V(0.0, 0.0, 0.03), "sole_l": V(-44.0, 18.0, 0.0), "hand_l": V(-0.13, -0.19, 0.0), "elbow_l": V(1.0, 0.1, 0.45), "fist_l": V(-50.0, 0.0, 0.0), "hand_r": V(0.04, 0.05, 0.04)}),
        (0.24, {"pelvis": V(-0.02, -0.03, -0.01), "hips": V(-42.0, 0.0, 0.0), "chest": V(-38.0, 4.0, 0.0), "sole_l": V(-50.0, 20.0, 0.0), "foot_l": V(0.0, 0.0, 0.03), "hand_l": V(-0.27, -0.13, 0.0), "elbow_l": V(1.0, 0.0, 0.45), "fist_l": V(-50.0, 0.0, 0.0)}),
        (0.40, {"pelvis": V(0.0, 0.0, -0.015), "hips": V(-8.0, 0.0, 0.0), "chest": V(-8.0, 0.0, 0.0), "sole_l": V(-12.0, 4.0, 0.0), "foot_l": V(0.0, 0.0, 0.005), "hand_l": V(-0.08, -0.02, 0.0), "fist_l": V(-10.0, 0.0, 0.0)}),
        (0.50, {"pelvis": V(0.0, 0.0, -0.025), "hips": V(3.0, 0.0, 0.0), "chest": V(4.0, 3.0, 0.0), "hand_l": V(0.02, 0.01, -0.03), "hand_r": V(0.0, 0.0, -0.02)}),
    ]),
}

# Flying kicks, for the fighter on the move (UnarmedFighter.FLYING_BY_KICK): the body cannot plant a foot while it
# travels, so it leaves the ground for the kick. Same six poses as the standing kick (wind-up, chamber, strike, hold,
# re-chamber, landing) with the hop on top: per pose, how far the hips rise and how far the support foot lifts and
# trails behind. The wind-up is the last stride of the run: a short dip while the support foot sweeps back under the
# body and pushes off on its toes (a foot planted for longer would skid, the body is travelling); the landing sinks to
# take the fall (squash). The 0.4 s in the air between them is what a 0.2 m hop lasts.
HOP = [(-0.04, 0.03, 0.28), (0.10, 0.12, 0.20), (0.20, 0.30, 0.16), (0.20, 0.31, 0.17), (0.08, 0.09, 0.05), (-0.07, 0.0, 0.0)]
HOP_TOES_DOWN = [35.0, 40.0, 45.0, 45.0, 20.0, 0.0]  # pitch of the support sole: pushing off, then hanging in the air
# standing clip -> (flying clip, support leg, which way that leg trails: x to the character's left, y backwards,
# how much of the tuck it takes: the roundhouse turns the hips over the leg, which needs more of it to read)
FLYING_KICKS = {
    "Kick_Front": ("Kick_Front_Flying", "l", V(0.0, 1.0, 0.0), 1.0),
    "Kick_Roundhouse": ("Kick_Roundhouse_Flying", "l", V(-0.7, 0.7, 0.0), 1.6),
    "Kick_Side": ("Kick_Side_Flying", "r", V(0.7, 0.7, 0.0), 1.0),
}


def flying(poses: list, support: str, trail: Vector, tuck: float, rig_heading: dict) -> list:
    """The key poses of a standing kick with the hop added: hips up, support foot tucked under and behind."""
    foot, sole = f"foot_{support}", f"sole_{support}"
    airborne = []

    for (time, pose), (rise, lift, back), toes_down in zip(poses, HOP, HOP_TOES_DOWN):
        heading = pose[sole].x if sole in pose else rig_heading[support]
        hop = {"pelvis": pose.get("pelvis", V(0.0, 0.0, 0.0)) + V(0.0, 0.0, rise), foot: pose.get(foot, V(0.0, 0.0, 0.0)) + trail * back + V(0.0, 0.0, lift * tuck)}

        hop[sole] = V(heading, toes_down, 0.0)
        airborne.append((time, {**pose, **hop}))

    return airborne




# Riding the Mula (features/mobs/mula_mount.gd): seated on its back, legs straddling the barrel with the knees
# forward and out, hands ahead on the broken chains of the neck. Offsets from the guard; poles and soles absolute.
RIDE_BASE = {
    "pelvis": V(-0.018, 0.0, 0.0), "chest": V(0.0, 8.0, 0.0),
    "foot_l": V(0.186, -0.2, 0.13), "knee_l": V(0.5, -1.0, 0.0), "sole_l": V(0.0, 10.0, 0.0),
    "foot_r": V(-0.241, -0.62, 0.13), "knee_r": V(-0.5, -1.0, 0.0), "sole_r": V(0.0, 10.0, 0.0),
    "hand_l": V(0.037, -0.25, -0.40), "elbow_l": V(0.6, 0.5, -0.6),
    "hand_r": V(0.081, -0.417, -0.305), "elbow_r": V(-0.6, 0.5, -0.6),
}
# The Saci (tools_src/build_saci.py) has no right leg: he stands on the left foot under his middle, the stump
# of the right thigh a little forward, arms loose and out for balance.
SACI_BASE = {
    "pelvis": V(0.09, -0.04, 0.07), "hips": V(0.0, 0.0, 0.0), "chest": V(0.0, -10.0, 0.0), "head": V(0.0, -32.0, 0.0),
    "foot_l": V(-0.12, 0.08, 0.0), "knee_l": V(0.2, -1.0, 0.0), "sole_l": V(0.0, 0.0, 0.0),
    "foot_r": V(0.04, -0.22, 0.12), "knee_r": V(-0.3, -1.0, 0.2), "sole_r": V(0.0, 30.0, 0.0),
    "hand_l": V(0.20, 0.25, -0.58), "elbow_l": V(0.5, 0.8, -0.2),
    "hand_r": V(-0.12, 0.08, -0.48), "elbow_r": V(-0.5, 0.8, -0.2),
}
# In the air (PlayerController AIRBORNE): stretched up like the reference game's leap, not a lunge. The trunk stays
# upright, the legs hang almost straight under the body with the toes pointed (the lead knee a little bent), both
# arms hang out to the sides about 40 degrees for balance, hands relaxed, wrists straight; the eyes look a little up.
# Offsets from the guard (hands: lead at (0.53, 0.0, 1.03), rear at (-0.53, 0.05, 1.0)); soles absolute.
JUMP_BASE = {
    "open_l": V(0.35, 0.0, 0.0), "open_r": V(0.35, 0.0, 0.0),
    "pelvis": V(0.0, 0.0, 0.0), "hips": V(4.0, 0.0, 0.0), "chest": V(-4.0, -3.0, 0.0), "head": V(2.0, -10.0, 0.0),
    "foot_l": V(0.0, -0.06, 0.14), "knee_l": V(0.3, -1.0, 0.2), "sole_l": V(-6.0, 40.0, 0.0),
    "foot_r": V(0.0, 0.08, 0.05), "knee_r": V(-0.3, -1.0, 0.0), "sole_r": V(-30.0, 45.0, 0.0),
    "hand_l": V(0.417, 0.27, -0.348), "elbow_l": V(0.2, 1.0, -0.3),
    "hand_r": V(-0.299, 0.153, -0.283), "elbow_r": V(-0.2, 1.0, -0.3),
}
# Looping clips from a base pose: name -> (seconds, base, key poses as offsets from the base).
LOOP_CLIPS = {
    # the Saci standing on his one leg: a small bob and the arms swinging for balance
    "Saci_Idle_Loop": (1.8, SACI_BASE, [
        (0.45, {"pelvis": V(0.012, 0.0, -0.015), "hand_l": V(0.03, 0.0, 0.04), "hand_r": V(-0.02, 0.0, 0.02), "chest": V(-3.0, 0.0, 2.0)}),
        (0.9, {"pelvis": V(0.0, 0.0, 0.0)}),
        (1.35, {"pelvis": V(-0.01, 0.0, -0.015), "hand_l": V(0.01, 0.0, 0.02), "hand_r": V(-0.04, 0.0, 0.04), "chest": V(3.0, 0.0, -2.0)}),
    ]),
    # one hop on the left foot: crouch, spring (the whole body leaves the ground, toes pointed), land soft
    "Saci_Hop_Loop": (0.5, SACI_BASE, [
        (0.09, {"pelvis": V(0.0, -0.02, -0.09), "chest": V(0.0, 8.0, 0.0), "hand_l": V(0.04, 0.08, -0.04), "hand_r": V(-0.04, 0.08, -0.04)}),
        (0.25, {"pelvis": V(0.0, -0.02, 0.16), "foot_l": V(0.0, 0.03, 0.17), "sole_l": V(0.0, -35.0, 0.0), "chest": V(0.0, -2.0, 0.0), "hand_l": V(0.10, -0.06, 0.18), "hand_r": V(-0.10, -0.06, 0.18), "foot_r": V(0.0, 0.0, 0.10)}),
        (0.40, {"pelvis": V(0.0, -0.01, -0.07), "chest": V(0.0, 6.0, 0.0), "hand_l": V(0.03, 0.04, -0.02), "hand_r": V(-0.03, 0.04, -0.02)}),
    ]),
    # hanging in the leap: the limbs drift a little (arms float up, the legs stretch), never a frozen pose
    "Jump_Air_Loop": (0.8, JUMP_BASE, [
        (0.4, {"hand_l": V(0.0, 0.0, 0.04), "hand_r": V(0.0, 0.0, 0.05), "foot_l": V(0.0, 0.0, -0.04), "foot_r": V(0.0, 0.0, -0.02), "chest": V(0.0, -2.0, 0.0)}),
    ]),
    # sitting still on the Mula: slow breathing
    "Ride_Idle_Loop": (2.4, RIDE_BASE, [
        (1.2, {"pelvis": V(0.0, 0.0, -0.008), "chest": V(0.0, 2.0, 0.0), "hand_l": V(0.0, 0.0, -0.01), "hand_r": V(0.0, 0.0, -0.01)}),
    ]),
    # galloping (and flying): the seat rises and falls once per stride, the trunk leans in, the hands ride along
    "Ride_Gallop_Loop": (0.6, RIDE_BASE, [
        (0.15, {"pelvis": V(0.0, -0.02, 0.05), "chest": V(0.0, 12.0, 0.0), "hand_l": V(0.0, -0.05, 0.03), "hand_r": V(0.0, -0.05, 0.03)}),
        (0.45, {"pelvis": V(0.0, 0.01, -0.03), "chest": V(0.0, 6.0, 0.0), "hand_l": V(0.0, 0.02, -0.03), "hand_r": V(0.0, 0.02, -0.03)}),
    ]),
}

# The couple on the plaza bench (tools_src/build_hub_scene.py, add_couple): she sits on his left, hip to hip, his
# right hand on the bench's iron armrest; they talk in turns of TALK_TURN seconds (WalkingNpc.talk_turn_seconds opens
# the mouth of whoever has the turn): he talks first, she listens, then she talks and he listens. Whoever listens
# looks at the other; whoever talks looks at the other and away. Offsets from the library's Sitting_Idle.
# He: sits back, the left arm around her shoulders (elbow low behind her back, hidden by her, outside her hair), the
# hand over her far shoulder; the right arm hangs at his side, the hand on the front curl of the armrest.
TALK_TURN = 4.0
EMBRACE_BASE = {
    "chest": V(4.0, -4.0, 4.0), "head": V(0.0, -10.0, 10.0),
    "hand_l": V(0.374, 0.044, 0.53), "elbow_l": V(-0.1, 1.0, -0.38), "fist_l": V(-106.0, 83.0, 0.0),
    "hand_r": V(-0.05, -0.054, 0.012), "elbow_r": V(-0.3, 1.0, -0.2), "fist_r": V(0.0, 40.0, 0.0),
}
# She: faces the plaza and leans into him (her near shoulder ahead of his arm), her head tilted against his; the right leg crossed over the left, both hands on that knee.
LEAN_BASE = {
    "chest": V(4.0, 2.0, -11.0), "head": V(-32.0, -14.0, -14.0),
    "foot_r": V(0.415, -0.14, 0.217), "knee_r": V(0.1, -0.3, 1.0), "sole_r": V(10.0, 30.0, 0.0),
    "hand_r": V(0.188, -0.126, 0.125), "elbow_r": V(-0.6, 0.3, -0.7),
    "hand_l": V(-0.068, -0.133, 0.143), "elbow_l": V(0.6, 0.3, -0.7),
}
STILL_HEAD = {"head": V(0.0, 0.0, 0.0)}
# The library's Sitting_Idle already turns the head ~15 degrees to the left; these turns allow for it and stop ~20
# degrees short of the other's face (the eyes do the rest).
HIM_AT_HER = V(47.0, 0.0, -6.0)
HER_AT_HIM = V(-65.0, 0.0, 6.0)
NODDING = 6.0  # degrees the listener's head dips at each nod
SEATED_CLIPS = {
    "Couple_Embrace_Loop": (2.0 * TALK_TURN, EMBRACE_BASE, [
        # talking: looks at her, away, at her again; the right hand lifts off the armrest with the words
        (0.6, {"head": HIM_AT_HER, "hand_r": V(0.0, -0.04, 0.06), "fist_r": V(-25.0, 0.0, 0.0)}),
        (1.4, {"hand_r": V(0.02, -0.06, 0.04), "fist_r": V(-10.0, 0.0, 0.0)}),
        (2.0, {"head": HIM_AT_HER, "chest": V(0.0, 1.5, 0.0)}),
        (2.6, {"head": V(-4.0, 2.0, 0.0), "hand_r": V(0.0, -0.04, 0.06), "fist_r": V(-25.0, 0.0, 0.0)}),
        (3.4, {"head": HIM_AT_HER, "hand_r": V(0.0, 0.0, 0.0), "fist_r": V(0.0, 0.0, 0.0)}),
        (TALK_TURN, {"head": HIM_AT_HER, "chest": V(0.0, 0.0, 0.0)}),
        # listening: looks at her and nods
        (5.0, {"head": HIM_AT_HER}), (5.3, {"head": HIM_AT_HER + V(0.0, NODDING, 0.0)}), (5.6, {"head": HIM_AT_HER}),
        (6.0, {"chest": V(0.0, 1.5, 0.0)}),
        (6.6, {"head": HIM_AT_HER}), (6.9, {"head": HIM_AT_HER + V(0.0, NODDING, 0.0)}), (7.2, {"head": HIM_AT_HER}),
        (7.6, STILL_HEAD),
    ]),
    "Couple_Lean_Loop": (2.0 * TALK_TURN, LEAN_BASE, [
        # listening: looks at him and nods
        (0.5, {"head": HER_AT_HIM}), (1.3, {"head": HER_AT_HIM + V(0.0, NODDING, 0.0)}), (1.6, {"head": HER_AT_HIM}),
        (2.0, {"chest": V(0.0, 1.5, 0.0)}),
        (2.8, {"head": HER_AT_HIM}), (3.1, {"head": HER_AT_HIM + V(0.0, NODDING, 0.0)}), (3.4, {"head": HER_AT_HIM}),
        (TALK_TURN, {"head": HER_AT_HIM, "hand_l": V(0.0, 0.0, 0.0), "fist_l": V(0.0, 0.0, 0.0), "chest": V(0.0, 0.0, 0.0)}),
        # talking: at him, away, at him again; the left hand lifts off her knee with the words
        (4.8, {"head": HER_AT_HIM, "hand_l": V(0.02, -0.04, 0.07), "fist_l": V(25.0, 0.0, 0.0)}),
        (5.6, {"head": V(4.0, 2.0, 0.0), "hand_l": V(0.04, -0.06, 0.05), "fist_l": V(10.0, 0.0, 0.0), "chest": V(0.0, 1.5, 0.0)}),
        (6.4, {"head": HER_AT_HIM, "hand_l": V(0.02, -0.04, 0.07), "fist_l": V(25.0, 0.0, 0.0)}),
        (7.4, {"head": HER_AT_HIM, "hand_l": V(0.0, 0.0, 0.0), "fist_l": V(0.0, 0.0, 0.0)}),
    ]),
}


# Charged spells (features/combat/explosion_spell.gd, cleave_spell.gd). Where the hands are in the guard, to write
# a spell pose as places in space (reach) instead of offsets.
GUARD_AT = {"hand_l": V(0.113, -0.27, 1.378), "hand_r": V(-0.231, -0.103, 1.283)}
NO_BASE = {}
OPEN_HAND, HALF_OPEN_HAND, SHUT_HAND = V(1.0, 0.0, 0.0), V(0.5, 0.0, 0.0), V(0.0, 0.0, 0.0)
BOTH_HANDS_OPEN = {"open_l": OPEN_HAND, "open_r": OPEN_HAND}
BOTH_HANDS_SHUT = {"open_l": SHUT_HAND, "open_r": SHUT_HAND}


def reach(hand: str, x: float, y: float, z: float) -> Vector:
    """Offset from the guard that puts a hand at this place (x to the character's left, y backwards, z up)."""
    return V(x, y, z) - GUARD_AT[hand]


# Both soles stay flat on the ground in every pose of a charge: feet wide, knees out over the toes, no foot offset
# above the ground (z 0) and no toe pitch.
EXPLOSION_STANCE = {
    "foot_l": V(0.2, -0.04, 0.0), "foot_r": V(-0.22, -0.1, 0.0), "sole_l": V(15.0, 0.0, 0.0), "sole_r": V(-25.0, 0.0, 0.0),
    "knee_l": V(0.8, -1.0, 0.0), "knee_r": V(-0.8, -1.0, 0.0),
}
CLEAVE_STANCE = {
    "foot_l": V(0.24, -0.2, 0.0), "foot_r": V(-0.26, 0.1, 0.0), "sole_l": V(10.0, 0.0, 0.0), "sole_r": V(-50.0, 0.0, 0.0),
    "knee_l": V(0.8, -1.0, 0.0), "knee_r": V(-0.9, -1.0, 0.0),
}
# Explosion, fully charged: wide planted stance, knees bent, the body arching back, head up and both arms open
# overhead in a wide V with the palms out, taking in the energy.
EXPLOSION_COILED = {
    **EXPLOSION_STANCE, **BOTH_HANDS_OPEN,
    "pelvis": V(0.0, 0.05, -0.13), "chest": V(0.0, -13.0, 0.0), "head": V(0.0, -14.0, 0.0),
    "hand_l": reach("hand_l", 0.5, 0.06, 1.86), "elbow_l": V(1.0, 0.5, -0.2), "fist_l": V(0.0, -30.0, 0.0),
    "hand_r": reach("hand_r", -0.5, 0.06, 1.86), "elbow_r": V(-1.0, 0.5, -0.2), "fist_r": V(0.0, -30.0, 0.0),
}
# Cleave, fully charged: low wide stance, weight on the rear leg, the trunk wound away from the target, the leading
# hand drawn back to the front of the opposite hip like a blade in its scabbard (within reach: farther back the arm
# stretched straight across the chest and crushed the shoulder guard) and the other hand held out low at its own side,
# bent and clear of the face (the wound trunk carries that shoulder far back: a hand set ahead of it pulled the arm
# straight); the head turns back so the eyes stay on the target.
CLEAVE_COILED = {
    **CLEAVE_STANCE, "open_l": OPEN_HAND,
    "open_r": HALF_OPEN_HAND,
    "pelvis": V(-0.05, 0.1, -0.2), "hips": V(-18.0, 4.0, 0.0), "chest": V(-32.0, 9.0, 0.0), "head": V(36.0, 4.0, 0.0),
    "hand_l": reach("hand_l", -0.2, -0.12, 0.98), "elbow_l": V(0.5, 0.9, -0.3),
    "hand_r": reach("hand_r", -0.38, 0.12, 0.98), "elbow_r": V(-0.8, -0.2, -0.6),
}
# Fireball: a fighter's stance with a firm base (left foot ahead, rear foot turned out and set back to brace, knees
# bent over the toes), the trunk upright. One hand, then both, held out flat in front of the chest with the palms
# facing the target, as if pushing against a wall; the ball grows in front of the palms (FireballSpell.hand_point).
FIREBALL_STANCE = {
    "foot_l": V(0.1, -0.18, 0.0), "foot_r": V(-0.14, 0.2, 0.0), "sole_l": V(5.0, 0.0, 0.0), "sole_r": V(-40.0, 0.0, 0.0),
    "knee_l": V(0.7, -1.0, 0.0), "knee_r": V(-0.7, -1.0, 0.0),
}
# forearm twisted palm-down and the wrist bent back: the open palm faces the target with the fingers up
PALM_TO_TARGET = {"l": V(-90.0, -60.0, 0.0), "r": V(90.0, -60.0, 0.0)}
# The leading hand held out alone, the left shoulder turned a little toward the target, the rear hand cupped low at the
# side of the chest, clear of the face; the head turns back so the eyes stay on the ball.
FIREBALL_ONE_HAND = {
    **FIREBALL_STANCE, "open_l": OPEN_HAND, "open_r": HALF_OPEN_HAND,
    "pelvis": V(0.0, -0.02, -0.1), "chest": V(-14.0, 6.0, 0.0), "head": V(12.0, -2.0, 0.0),
    "hand_l": reach("hand_l", 0.1, -0.6, 1.25), "elbow_l": V(0.9, 0.0, -0.6), "fist_l": PALM_TO_TARGET["l"],
    "hand_r": reach("hand_r", -0.22, -0.08, 1.02), "elbow_r": V(-1.0, 0.5, -0.4),
}
# Fully charged: the rear hand has joined the leading one, both palms flat and side by side, the trunk squared and
# leaning into the push, the rear leg braced long behind.
FIREBALL_COILED = {
    **FIREBALL_STANCE, **BOTH_HANDS_OPEN, "foot_r": V(-0.14, 0.27, 0.0),
    "pelvis": V(0.0, -0.05, -0.11), "chest": V(15.0, 11.0, 0.0), "head": V(-12.0, -7.0, 0.0),
    "hand_l": reach("hand_l", 0.2, -0.66, 1.24), "elbow_l": V(0.9, -0.1, -0.5), "fist_l": PALM_TO_TARGET["l"],
    "hand_r": reach("hand_r", -0.2, -0.72, 1.22), "elbow_r": V(-0.9, -0.1, -0.5), "fist_r": PALM_TO_TARGET["r"],
}
# name -> (seconds, pose it starts in, key poses as offsets from the guard, pose it ends in)
CAST_CLIPS = {
    # the feet set into the stance and the leading hand draws in, then shoots out palm first (the ball lights in
    # front of it); held out alone it presses a little further while the rear hand rises from the chest and joins it
    # (~1.25 s), and both palms push on together as the ball grows to its full size
    "Cast_Fireball_Charge": (2.0, NO_BASE, [
        (0.12, {**FIREBALL_STANCE, "foot_l": V(0.06, -0.1, 0.0), "foot_r": V(-0.08, 0.1, 0.0), "open_l": HALF_OPEN_HAND, "pelvis": V(0.0, 0.02, -0.07), "chest": V(-8.0, 0.0, 0.0), "hand_l": reach("hand_l", 0.12, -0.2, 1.17), "elbow_l": V(1.0, 0.2, -0.5)}),
        (0.3, {**FIREBALL_ONE_HAND, "pelvis": V(0.0, -0.04, -0.11), "hand_l": reach("hand_l", 0.1, -0.64, 1.26)}),
        (0.5, FIREBALL_ONE_HAND),
        (0.95, {**FIREBALL_ONE_HAND, "chest": V(-12.0, 8.0, 0.0), "hand_l": reach("hand_l", 0.12, -0.63, 1.25), "hand_r": reach("hand_r", -0.21, -0.36, 1.13), "elbow_r": V(-1.0, 0.1, -0.5), "open_r": OPEN_HAND}),
        (1.25, {**FIREBALL_COILED, "chest": V(12.0, 9.0, 0.0), "head": V(-10.0, -5.0, 0.0), "hand_l": reach("hand_l", 0.19, -0.64, 1.24), "hand_r": reach("hand_r", -0.19, -0.7, 1.22)}),
    ], FIREBALL_COILED),
    # the palms give a little (the elbows bend and the weight rocks back), then both arms drive straight through with
    # a slide of the front foot and the whole trunk behind them: the ball leaves at the end of the push (0.15 s,
    # FireballSpell.THROW_SECONDS); the arms hold out, the body rocks back off the effort and settles into the guard
    "Cast_Fireball_Release": (0.9, FIREBALL_COILED, [
        (0.08, {**FIREBALL_COILED, "foot_r": V(-0.14, 0.3, 0.0), "pelvis": V(0.0, 0.07, -0.13), "chest": V(-5.0, -6.0, 0.0), "head": V(4.0, 2.0, 0.0), "hand_l": reach("hand_l", 0.22, -0.34, 1.2), "elbow_l": V(1.0, 0.2, -0.3), "hand_r": reach("hand_r", -0.22, -0.32, 1.18), "elbow_r": V(-1.0, 0.2, -0.3)}),
        (0.15, {**FIREBALL_COILED, "foot_l": V(0.1, -0.36, 0.0), "foot_r": V(-0.14, 0.22, 0.0), "pelvis": V(0.0, -0.22, -0.13), "chest": V(15.0, 32.0, 0.0), "head": V(2.0, -20.0, 0.0), "hand_l": reach("hand_l", 0.15, -1.02, 1.22), "elbow_l": V(0.8, -0.2, -0.6), "hand_r": reach("hand_r", -0.15, -1.0, 1.2), "elbow_r": V(-0.8, -0.2, -0.6)}),
        (0.27, {**FIREBALL_COILED, "foot_l": V(0.1, -0.37, 0.0), "foot_r": V(-0.14, 0.22, 0.0), "pelvis": V(0.0, -0.23, -0.13), "chest": V(15.0, 34.0, 0.0), "head": V(2.0, -21.0, 0.0), "hand_l": reach("hand_l", 0.15, -1.05, 1.21), "hand_r": reach("hand_r", -0.15, -1.03, 1.19)}),
        (0.42, {**FIREBALL_STANCE, "foot_l": V(0.1, -0.28, 0.0), "open_l": HALF_OPEN_HAND, "open_r": HALF_OPEN_HAND, "pelvis": V(0.0, 0.0, -0.09), "chest": V(-4.0, 4.0, 0.0), "head": V(3.0, -2.0, 0.0), "hand_l": reach("hand_l", 0.19, -0.6, 1.23), "fist_l": V(-50.0, -35.0, 0.0), "elbow_l": V(0.9, 0.1, -0.5), "hand_r": reach("hand_r", -0.19, -0.52, 1.19), "fist_r": V(50.0, -35.0, 0.0), "elbow_r": V(-0.9, 0.1, -0.5)}),
        (0.62, {**BOTH_HANDS_SHUT, "foot_l": V(0.05, -0.12, 0.0), "foot_r": V(-0.07, 0.1, 0.0), "sole_r": V(-30.0, 0.0, 0.0), "knee_l": V(0.5, -1.0, 0.0), "knee_r": V(-0.5, -1.0, 0.0), "pelvis": V(0.0, 0.0, -0.06), "chest": V(-2.0, 2.0, 0.0), "hand_l": V(0.0, -0.06, 0.0), "hand_r": V(0.0, -0.04, -0.02)}),
        (0.78, {"pelvis": V(0.0, 0.0, -0.035), "chest": V(0.0, 2.0, 0.0), "foot_l": V(0.0, 0.0, 0.0), "foot_r": V(0.0, 0.0, 0.0), "hand_l": V(0.0, 0.0, -0.03), "hand_r": V(0.0, 0.0, -0.03)}),
    ], NO_BASE),
    # the feet step out wide, then the hands open up from the sides and rise over the head as the body arches back
    "Cast_Explosion_Charge": (2.5, NO_BASE, [
        (0.14, {**EXPLOSION_STANCE, "foot_l": V(0.1, -0.02, 0.0), "foot_r": V(-0.11, -0.05, 0.0), "pelvis": V(0.0, 0.0, -0.05), "hand_l": reach("hand_l", 0.3, -0.3, 1.2), "hand_r": reach("hand_r", -0.3, -0.25, 1.15)}),
        (0.50, {**EXPLOSION_STANCE, "open_l": HALF_OPEN_HAND, "open_r": HALF_OPEN_HAND, "pelvis": V(0.0, 0.03, -0.1), "chest": V(0.0, -4.0, 0.0), "head": V(0.0, -4.0, 0.0), "hand_l": reach("hand_l", 0.55, -0.1, 1.4), "elbow_l": V(1.0, 0.4, -0.5), "hand_r": reach("hand_r", -0.55, -0.1, 1.4), "elbow_r": V(-1.0, 0.4, -0.5)}),
        (1.40, {**EXPLOSION_STANCE, **BOTH_HANDS_OPEN, "pelvis": V(0.0, 0.04, -0.12), "chest": V(0.0, -9.0, 0.0), "head": V(0.0, -10.0, 0.0), "hand_l": reach("hand_l", 0.52, 0.03, 1.7), "elbow_l": V(1.0, 0.5, -0.3), "hand_r": reach("hand_r", -0.52, 0.03, 1.7), "elbow_r": V(-1.0, 0.5, -0.3)}),
    ], EXPLOSION_COILED),
    # one last lift of the arms and arch, then both palms are brought down and thrown at the target with the whole
    # trunk behind them (the push lands at 0.28 s, SpellCaster.PUSH_SECONDS) and held out, leaning a little further
    # in, through the silence; the blast (0.70 s, ExplosionSpell.HUSH_SECONDS) answers with a recoil that throws the
    # rear foot a step back under the weight, then it steps in again and settles into the guard
    "Cast_Explosion_Release": (1.45, EXPLOSION_COILED, [
        (0.12, {**EXPLOSION_STANCE, "pelvis": V(0.0, 0.07, -0.15), "chest": V(0.0, -17.0, 0.0), "head": V(0.0, -16.0, 0.0), "hand_l": reach("hand_l", 0.56, 0.1, 1.92), "elbow_l": V(1.0, 0.5, -0.2), "hand_r": reach("hand_r", -0.56, 0.1, 1.92), "elbow_r": V(-1.0, 0.5, -0.2)}),
        (0.20, {**EXPLOSION_STANCE, "pelvis": V(0.0, -0.08, -0.12), "chest": V(0.0, 14.0, 0.0), "head": V(0.0, 4.0, 0.0), "hand_l": reach("hand_l", 0.3, -0.5, 1.6), "elbow_l": V(1.0, 0.3, -0.5), "fist_l": V(0.0, -55.0, 0.0), "hand_r": reach("hand_r", -0.3, -0.5, 1.6), "elbow_r": V(-1.0, 0.3, -0.5), "fist_r": V(0.0, -55.0, 0.0)}),
        (0.28, {**EXPLOSION_STANCE, "pelvis": V(0.0, -0.2, -0.12), "chest": V(0.0, 34.0, 0.0), "head": V(0.0, 10.0, 0.0), "hand_l": reach("hand_l", 0.14, -0.98, 1.3), "elbow_l": V(0.8, 0.2, -0.7), "fist_l": V(0.0, -55.0, 0.0), "hand_r": reach("hand_r", -0.14, -0.98, 1.3), "elbow_r": V(-0.8, 0.2, -0.7), "fist_r": V(0.0, -55.0, 0.0)}),
        (0.38, {**EXPLOSION_STANCE, **BOTH_HANDS_OPEN, "pelvis": V(0.0, -0.21, -0.12), "chest": V(0.0, 36.0, 0.0), "head": V(0.0, 10.0, 0.0), "hand_l": reach("hand_l", 0.14, -1.0, 1.3), "fist_l": V(0.0, -55.0, 0.0), "hand_r": reach("hand_r", -0.14, -1.0, 1.3), "fist_r": V(0.0, -55.0, 0.0)}),
        (0.68, {**EXPLOSION_STANCE, **BOTH_HANDS_OPEN, "pelvis": V(0.0, -0.22, -0.125), "chest": V(0.0, 38.0, 0.0), "head": V(0.0, 10.0, 0.0), "hand_l": reach("hand_l", 0.14, -1.02, 1.3), "fist_l": V(0.0, -55.0, 0.0), "hand_r": reach("hand_r", -0.14, -1.02, 1.3), "fist_r": V(0.0, -55.0, 0.0)}),
        (0.76, {**EXPLOSION_STANCE, "foot_r": V(-0.21, 0.04, 0.08), "sole_r": V(-35.0, 0.0, 0.0), "pelvis": V(0.0, -0.06, -0.11), "chest": V(0.0, 14.0, 0.0), "head": V(0.0, 4.0, 0.0), "hand_l": reach("hand_l", 0.2, -0.8, 1.38), "elbow_l": V(0.9, 0.25, -0.6), "fist_l": V(0.0, -40.0, 0.0), "hand_r": reach("hand_r", -0.2, -0.8, 1.38), "elbow_r": V(-0.9, 0.25, -0.6), "fist_r": V(0.0, -40.0, 0.0)}),
        (0.88, {**EXPLOSION_STANCE, "foot_r": V(-0.2, 0.2, 0.0), "pelvis": V(0.0, 0.12, -0.13), "chest": V(0.0, -14.0, 0.0), "head": V(0.0, -9.0, 0.0), "hand_l": reach("hand_l", 0.3, -0.5, 1.5), "elbow_l": V(1.0, 0.3, -0.5), "fist_l": V(0.0, -25.0, 0.0), "hand_r": reach("hand_r", -0.3, -0.5, 1.48), "elbow_r": V(-1.0, 0.3, -0.5), "fist_r": V(0.0, -25.0, 0.0)}),
        (1.10, {**BOTH_HANDS_SHUT, "pelvis": V(0.0, 0.0, -0.06), "chest": V(0.0, 5.0, 0.0), "head": V(0.0, 0.0, 0.0), "foot_l": V(0.08, -0.01, 0.0), "foot_r": V(-0.15, 0.08, 0.06), "sole_l": V(8.0, 0.0, 0.0), "sole_r": V(-30.0, 0.0, 0.0), "knee_l": V(0.5, -1.0, 0.0), "knee_r": V(-0.5, -1.0, 0.0), "hand_l": V(0.03, 0.0, -0.05), "fist_l": V(0.0, 0.0, 0.0), "hand_r": V(-0.03, 0.0, -0.05), "fist_r": V(0.0, 0.0, 0.0)}),
        (1.26, {"pelvis": V(0.0, 0.0, -0.035), "chest": V(0.0, 3.0, 0.0), "foot_l": V(0.0, 0.0, 0.0), "foot_r": V(-0.05, -0.02, 0.0), "hand_l": V(0.0, 0.0, -0.03), "hand_r": V(0.0, 0.0, -0.03)}),
    ], NO_BASE),
    # the stance drops and widens, the weight goes back, the trunk winds away and the leading hand is drawn down past
    # the far hip while the other arm reaches out toward the target
    "Cast_Cleave_Charge": (1.5, NO_BASE, [
        (0.28, {**CLEAVE_STANCE, "foot_l": V(0.14, -0.1, 0.0), "foot_r": V(-0.15, 0.05, 0.0), "pelvis": V(-0.03, 0.05, -0.1), "hips": V(-12.0, 2.0, 0.0), "chest": V(-24.0, 5.0, 0.0), "head": V(26.0, 2.0, 0.0), "hand_l": reach("hand_l", -0.16, -0.2, 1.14), "elbow_l": V(0.5, 0.6, -0.3), "hand_r": reach("hand_r", -0.14, -0.3, 1.24), "elbow_r": V(-0.8, 0.0, -0.3)}),
        (0.75, {**CLEAVE_STANCE, "open_l": OPEN_HAND, "pelvis": V(-0.05, 0.09, -0.18), "hips": V(-16.0, 3.0, 0.0), "chest": V(-28.0, 8.0, 0.0), "head": V(32.0, 3.0, 0.0), "hand_l": reach("hand_l", -0.18, -0.12, 1.02), "elbow_l": V(0.5, 0.8, -0.3), "hand_r": reach("hand_r", -0.36, 0.1, 1.0), "elbow_r": V(-0.8, -0.1, -0.6)}),
    ], CLEAVE_COILED),
    # the hips open first and the leading hand cuts flat across at chest height with a step into it; the arm carries
    # on well past the shoulder line, the rear hand pulls back to the hip, and the body settles into the guard
    "Cast_Cleave_Release": (0.95, CLEAVE_COILED, [
        (0.06, {**CLEAVE_STANCE, "pelvis": V(-0.03, 0.04, -0.2), "hips": V(-24.0, 3.0, 0.0), "chest": V(-40.0, 10.0, 0.0), "head": V(44.0, 4.0, 0.0), "hand_l": reach("hand_l", -0.24, -0.06, 0.96), "elbow_l": V(0.5, 0.9, -0.3), "hand_r": reach("hand_r", -0.38, 0.14, 0.98)}),
        (0.12, {**CLEAVE_STANCE, "foot_l": V(0.2, -0.36, 0.0), "pelvis": V(0.02, -0.15, -0.17), "hips": V(14.0, 0.0, 0.0), "chest": V(4.0, 6.0, 0.0), "head": V(0.0, 2.0, 0.0), "hand_l": reach("hand_l", 0.0, -0.64, 1.34), "elbow_l": V(0.6, 0.2, -0.8), "fist_l": V(-70.0, 0.0, 0.0), "hand_r": reach("hand_r", -0.24, 0.1, 1.04), "elbow_r": V(-0.6, 0.8, -0.2)}),
        (0.20, {**CLEAVE_STANCE, "foot_l": V(0.2, -0.4, 0.0), "pelvis": V(0.04, -0.19, -0.16), "hips": V(34.0, 0.0, 0.0), "chest": V(48.0, 4.0, 0.0), "hand_l": reach("hand_l", 0.68, -0.5, 1.36), "elbow_l": V(0.8, 0.5, -0.4), "fist_l": V(-70.0, 0.0, 0.0), "hand_r": reach("hand_r", -0.22, 0.16, 1.0)}),
        (0.34, {**CLEAVE_STANCE, "open_l": OPEN_HAND, "foot_l": V(0.2, -0.4, 0.0), "pelvis": V(0.04, -0.18, -0.15), "hips": V(46.0, 0.0, 0.0), "chest": V(66.0, 3.0, 0.0), "hand_l": reach("hand_l", 0.95, -0.1, 1.3), "fist_l": V(-70.0, 0.0, 0.0), "hand_r": reach("hand_r", -0.2, 0.17, 1.0)}),
        (0.62, {"pelvis": V(0.02, -0.08, -0.07), "hips": V(14.0, 0.0, 0.0), "chest": V(18.0, 4.0, 0.0), "foot_l": V(0.1, -0.2, 0.0), "foot_r": V(-0.1, 0.05, 0.0), "sole_l": V(5.0, 0.0, 0.0), "sole_r": V(-45.0, 0.0, 0.0), "knee_l": V(0.5, -1.0, 0.0), "knee_r": V(-0.5, -1.0, 0.0), "hand_l": reach("hand_l", 0.4, -0.36, 1.36), "fist_l": V(-20.0, 0.0, 0.0), "hand_r": V(0.0, 0.04, -0.1), "elbow_r": V(-0.8, 0.6, -0.2)}),
        (0.80, {"open_l": SHUT_HAND, "pelvis": V(0.0, 0.0, -0.035), "hips": V(-2.0, 0.0, 0.0), "chest": V(-2.0, 4.0, 0.0), "foot_l": V(0.0, 0.0, 0.0), "foot_r": V(0.0, 0.0, 0.0), "hand_l": V(0.0, 0.0, -0.03), "fist_l": V(0.0, 0.0, 0.0), "hand_r": V(0.0, 0.0, -0.03)}),
    ], NO_BASE),
}
# The dragon leaves its portal at once (DragonClock.EXIT_FROM, 0.35 s): the blast's push, without the hold through the
# silence (0.38 to 0.68 s).
CAST_CLIPS["Cast_Dragon_Release"] = (1.15, EXPLOSION_COILED, [
    (moment if moment < 0.68 else moment - 0.3, pose) for moment, pose in CAST_CLIPS["Cast_Explosion_Release"][2] if moment != 0.68
], NO_BASE)
# The charged pose held for as long as the player keeps charging: a tremble of the hands and a short breath.
LOOP_CLIPS["Cast_Explosion_Hold_Loop"] = (0.5, EXPLOSION_COILED, [
    (0.12, {"pelvis": V(0.004, 0.0, -0.006), "hand_l": V(0.006, 0.004, 0.008), "hand_r": V(-0.006, 0.0, 0.006), "chest": V(0.0, 1.0, 0.0)}),
    (0.25, {"hand_l": V(-0.004, -0.004, -0.004), "hand_r": V(0.005, 0.004, -0.006)}),
    (0.38, {"pelvis": V(-0.004, 0.0, -0.005), "hand_l": V(0.004, 0.0, 0.007), "hand_r": V(-0.004, -0.003, 0.008), "chest": V(0.0, 1.0, 0.0)}),
])
# The push held against the swollen ball: palms leaning in and giving back, the trunk breathing into it.
LOOP_CLIPS["Cast_Fireball_Hold_Loop"] = (0.6, FIREBALL_COILED, [
    (0.15, {"pelvis": V(0.0, -0.006, -0.004), "hand_l": V(0.004, -0.018, 0.004), "hand_r": V(-0.004, -0.016, 0.006), "chest": V(0.0, 1.5, 0.0)}),
    (0.3, {"hand_l": V(-0.003, 0.004, -0.004), "hand_r": V(0.004, 0.006, -0.003)}),
    (0.45, {"pelvis": V(0.0, -0.004, -0.005), "hand_l": V(0.003, -0.012, 0.006), "hand_r": V(-0.003, -0.014, 0.004), "chest": V(0.0, 1.0, 0.0)}),
])
LOOP_CLIPS["Cast_Cleave_Hold_Loop"] = (0.5, CLEAVE_COILED, [
    (0.12, {"pelvis": V(0.0, 0.003, -0.005), "hand_l": V(-0.005, 0.004, 0.004), "hand_r": V(0.003, 0.0, 0.005), "chest": V(-1.0, 0.5, 0.0)}),
    (0.25, {"hand_l": V(0.004, -0.003, -0.004), "hand_r": V(-0.003, 0.003, -0.004)}),
    (0.38, {"pelvis": V(0.0, -0.003, -0.005), "hand_l": V(-0.004, 0.0, 0.005), "hand_r": V(0.003, -0.003, 0.004), "chest": V(-1.0, 0.5, 0.0)}),
])

# Player's run: (library clip, share of its stride kept). The library's jog covers 2.9 m a step; at the game's run
# speed that is under two steps a second, long bounds in slow motion. With the feet reaching this share as far the same
# cycle plays faster for the same ground speed (PlayerController.ANIMATION_SPEED_BY_STANCE, measured on the planted
# foot) and no foot slides.
STRIDE_CLIPS = {"Run_Loop": ("Jog_Fwd_Loop", 0.64)}


def local_matrix(bone, matrix_of) -> Matrix:
    return matrix_of(bone.parent).inverted() @ matrix_of(bone) if bone.parent else matrix_of(bone)


def copy_library_pose(armature, library) -> None:
    """Poses the character with the library's own local transforms, which is what the engine plays.

    The library skeleton rests in another stance (same bone axes, neck and chest set differently),
    and Blender would apply the action relative to each rest: the guard would come out bent by that
    difference and every clip would jump when chained with a library one. Only the moved bones
    (root, pelvis) take the position, the others keep the character's own proportions.
    """
    for bone in armature.pose.bones:
        rest_local = local_matrix(bone.bone, lambda rest_bone: rest_bone.matrix_local)
        library_local = local_matrix(library.pose.bones[bone.name], lambda pose_bone: pose_bone.matrix)
        from_rest = rest_local.inverted() @ library_local

        bone.rotation_mode = "QUATERNION"
        bone.rotation_quaternion = from_rest.to_quaternion()
        bone.location = from_rest.translation if bone.name in MOVED_BONES else Vector((0.0, 0.0, 0.0))

    bpy.context.view_layer.update()


def play_on_library(library, action_name: str):
    action = bpy.data.actions[action_name]
    library.animation_data.action = action

    if action.slots:
        library.animation_data.action_slot = action.slots[0]

    return action


def sample_action(armature, library, action_name: str) -> list:
    """Armature-space matrix of every bone of the character at each baked frame of a library clip."""
    first_frame, last_frame = play_on_library(library, action_name).frame_range
    library_rate = bpy.context.scene.render.fps
    frames = []

    for index in range(round((last_frame - first_frame) / library_rate * FRAMES_PER_SECOND) + 1):
        frame = first_frame + index * library_rate / FRAMES_PER_SECOND

        bpy.context.scene.frame_set(int(frame), subframe=frame - int(frame))
        bpy.context.view_layer.update()
        copy_library_pose(armature, library)
        frames.append({bone.name: bone.matrix.copy() for bone in armature.pose.bones})

    return frames


def load_rigs(base_actions: tuple, sampled_actions: set) -> tuple:
    """One Rig per base pose of the library (its first frame), all on the same character armature, and the frames
    of the library clips that others are made from."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(RIG_SOURCE))

    armature = next(scene_object for scene_object in bpy.data.objects if scene_object.type == "ARMATURE")
    rig_objects = set(bpy.data.objects)

    bpy.ops.import_scene.gltf(filepath=str(GUARD_SOURCE))

    library = next(scene_object for scene_object in set(bpy.data.objects) - rig_objects if scene_object.type == "ARMATURE")
    rigs = {}

    library.animation_data_create()

    for action_name in base_actions:
        action = play_on_library(library, action_name)

        bpy.context.scene.frame_set(int(action.frame_range[0]))
        bpy.context.view_layer.update()
        copy_library_pose(armature, library)
        rigs[action_name] = Rig(armature)

    frames_by_action = {action_name: sample_action(armature, library, action_name) for action_name in sampled_actions}

    for scene_object in set(bpy.data.objects) - rig_objects:
        bpy.data.objects.remove(scene_object, do_unlink=True)

    for action in list(bpy.data.actions):
        bpy.data.actions.remove(action)

    return rigs, frames_by_action


def export_clips(armature) -> None:
    for scene_object in list(bpy.data.objects):
        if scene_object.type == "MESH":
            bpy.data.objects.remove(scene_object, do_unlink=True)

    bpy.ops.object.select_all(action="DESELECT")
    armature.select_set(True)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT_PATH), export_format="GLB", use_selection=True, export_animations=True, export_animation_mode="NLA_TRACKS", export_force_sampling=True, export_optimize_animation_size=False, export_yup=True)


if __name__ == "__main__":
    base_rigs, library_frames = load_rigs((GUARD_ACTION, SEATED_ACTION), {source for source, _ in STRIDE_CLIPS.values()})
    combat_rig = base_rigs[GUARD_ACTION]

    bpy.context.scene.render.fps = FRAMES_PER_SECOND

    for standing_clip, (flying_clip, support_leg, trail_direction, tuck_share) in FLYING_KICKS.items():
        standing_seconds, standing_poses = CLIPS[standing_clip]
        CLIPS[flying_clip] = (standing_seconds, flying(standing_poses, support_leg, trail_direction, tuck_share, combat_rig.guard_heading))

    for clip_name, (clip_seconds, clip_poses) in CLIPS.items():
        bake_clip(combat_rig, clip_name, clip_seconds, clip_poses, lag=OVERLAP_LAG, settle=SETTLE_SHARE)

    for clip_name, (clip_seconds, clip_base, clip_poses) in LOOP_CLIPS.items():
        bake_clip(combat_rig, clip_name, clip_seconds, clip_poses, clip_base)

    for clip_name, (clip_seconds, clip_start, clip_poses, clip_end) in CAST_CLIPS.items():
        bake_clip(combat_rig, clip_name, clip_seconds, clip_poses, clip_start, OVERLAP_LAG, clip_end, SETTLE_SHARE)

    for clip_name, (clip_seconds, clip_base, clip_poses) in SEATED_CLIPS.items():
        bake_clip(base_rigs[SEATED_ACTION], clip_name, clip_seconds, clip_poses, clip_base)

    for clip_name, (source_action, stride_share) in STRIDE_CLIPS.items():
        bake_stride_clip(combat_rig, clip_name, library_frames[source_action], stride_share)

    export_clips(combat_rig.armature)
    print(f"BUILT {OUTPUT_PATH}")
