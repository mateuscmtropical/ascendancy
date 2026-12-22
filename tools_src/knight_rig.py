"""The solver of sword_rig.py as the forsworn knight needs it: the hero's clips do not go through here.

- The left hand on the hilt keeps its knuckles near those of the right one. Squared to its own forearm (sword_hand)
  it turned half round the hilt whenever the blade crossed the forearm's line: a wrung wrist, and a snap.
- Where the left arm does not reach the hilt, the sword comes to it (solve_once).
- A clip may change hold on the way (holds): the change of weapon within a blow.
- The samples are kept until the clip is whole, so its ends can be set on the pose of the clip it runs out of or into,
  and no arm bone turns more than MOST_TURN_DEGREES between two samples (finish).
"""

import math

import bpy
from mathutils import Matrix, Quaternion, Vector

from sword_rig import (
    FOREARM_CLEAR, FOREARM_SHARE, FOREARM_SHARES, MAIN_GRIP, OFF_GRIP, SUBSTEPS, SWING_FIST_DEGREES,
    TWO_HANDS, SwordRig, bend_point, elbow_swing, frame_from, smooth_share, sword_hand,
)

# the most the left knuckles turn round the hilt from the right ones
KNUCKLES_APART_DEGREES = 40.0
# the left palm may be this far from its place on the hilt before the sword is brought to it (m)
GRIP_SLACK = 0.008
MOST_TURN_DEGREES = 50.0
# samples a change of hold takes to settle
CHANGE_SAMPLES = 12
ARM_BONES = ("clavicle", "upperarm", "lowerarm", "hand")


def palm_turn(hand_turn: Matrix, lower_turn: Matrix) -> float:
    """The turn (radians) of the fist round the forearm read on the palm's side (the hand's +X), which a fist tilted
    toward the forearm's line does not change (the thumb's side does)."""
    palm = lower_turn.transposed() @ hand_turn.col[0]

    return math.atan2(-palm.z, palm.x)


def spin_between(one: Quaternion, other: Quaternion) -> float:
    angle = math.degrees(one.rotation_difference(other).angle) % 360.0

    return min(angle, 360.0 - angle)


def near(turn: Quaternion, other: Quaternion) -> Quaternion:
    return -turn if turn.dot(other) < 0.0 else turn


class KnightRig(SwordRig):
    def __init__(self, armature, finger_grip: dict) -> None:
        super().__init__(armature, finger_grip)
        self.rest_palm = {side: palm_turn(self.rest_local[f"hand_{side}"].to_3x3(), Matrix.Identity(3)) for side in ("l", "r")}
        # (frame, hold) of a clip that changes hold on the way
        self.holds = ()
        # per clip, per sample: {bone: turn}, and the pelvis' place under "place"
        self.clips = {}
        self.samples, self.frames = [], []
        # how far the left palm was left from the hilt at the last sample, and the worst of the clip before it
        self.reach_gap = Vector()
        self.gap_before = 0.0

    # -- solving ----------------------------------------------------------------------------------------------

    def solve_once(self, pose: dict, core: dict | None = None, swinging: tuple = ()) -> dict:
        self.hold = next((hold for frame, hold in reversed(self.holds) if self.sample >= frame * SUBSTEPS), self.hold)

        if self.hold != TWO_HANDS:
            return super().solve_once(pose, core, swinging)

        kept = dict(self.swing), dict(self.last_aim), {hand: len(log) for hand, log in self.wrist_log.items()}
        world = super().solve_once(pose, core, swinging)
        gap = self.reach_gap
        over = gap.length - GRIP_SLACK

        if over <= 0.0:
            return world

        chest_turn = world["spine_03"].to_3x3().normalized() @ self.guard_turn["spine_03"].transposed()
        self.swing, self.last_aim = kept[0], kept[1]

        for hand, length in kept[2].items():
            del self.wrist_log[hand][length:]
        self.off_gap = self.gap_before

        return super().solve_once({**pose, "sword": pose["sword"] - chest_turn.transposed() @ gap * (over / gap.length)}, core, swinging)

    def second_turn(self, blade: Vector, forearm: Vector, knuckles: Vector) -> Matrix:
        across = forearm - blade * forearm.dot(blade)
        turn = math.atan2(blade.dot(knuckles.cross(across)), knuckles.dot(across)) if across.length > 1e-6 else 0.0
        apart = math.radians(KNUCKLES_APART_DEGREES) * math.sin(turn) * smooth_share(across.length)

        return sword_hand(blade, Matrix.Rotation(apart, 3, blade) @ knuckles)

    def second_arm(self, side: str, point: Vector, blade: Vector, shoulder: Vector, elbow: Vector, wrist: Vector, hand_turn: Matrix, world: dict) -> tuple:
        """The second arm with its elbow swung round the shoulder-wrist line until the fist on the hilt is not wrung
        round the forearm nor the forearm in the trunk (elbow_swing). The palm stays on `point`."""
        grip = OFF_GRIP if side == "l" else MAIN_GRIP
        lengths = self.lengths[f"hand_{side}"]
        knuckles = world["hand_r" if side == "l" else "hand_l"].to_3x3().col[1].normalized()
        pole = elbow - (shoulder + wrist) / 2.0

        def palm_on_hilt(pole: Vector) -> tuple:
            forearm = (point - shoulder).normalized()

            for _ in range(8):
                turned = self.second_turn(blade, forearm, knuckles)
                middle, end = bend_point(shoulder, point - turned @ grip, *lengths, pole)
                forearm = (end - middle).normalized()

            return middle, end, turned

        elbow, wrist, _ = palm_on_hilt(pole)

        def strain(elbow_now: Vector) -> float:
            forearm = (wrist - elbow_now).normalized()
            hinge = (elbow_now - (shoulder + wrist) / 2.0).cross(wrist - shoulder)
            fist = abs(math.degrees(palm_turn(self.second_turn(blade, forearm, knuckles), frame_from(hinge, forearm))))
            sunk = max(self.trunk.push_out(world, elbow_now.lerp(wrist, share), FOREARM_CLEAR).length for share in FOREARM_SHARES)

            return max(fist - SWING_FIST_DEGREES, 0.0) / 90.0 + sunk * 10.0

        last = self.swing["second"]
        due = tuple(
            (at - self.sample, turns["second"]) for at, turns in self.swing_due.items()
            if at >= self.sample and last is not None and turns["second"] is not None
        )
        # twice: this arm crosses the body faster than the one that holds the sword
        first = elbow_swing(shoulder, elbow, wrist, strain, last, due)
        self.swing["second"] = first if last is None else elbow_swing(shoulder, elbow, wrist, strain, first, due)
        turn = Matrix.Rotation(math.radians(self.swing["second"]), 3, wrist - shoulder)
        elbow, wrist, hand_turn = palm_on_hilt(turn @ (elbow - (shoulder + wrist) / 2.0))
        self.reach_gap = point - (wrist + hand_turn @ grip)
        self.gap_before = self.off_gap

        return elbow, wrist, hand_turn

    def second_lower_hinge(self, side: str, hand_turn: Matrix, hinge: Vector, forearm: Vector) -> Vector:
        """The forearm goes part of the way round with the fist, as in solve_arm."""
        twist = palm_turn(hand_turn, frame_from(hinge, forearm)) - self.rest_palm[side]
        twist = (twist + math.pi) % (2.0 * math.pi) - math.pi

        return Matrix.Rotation(twist * FOREARM_SHARE, 3, forearm) @ hinge

    def second_fist(self, hand_turn: Matrix, shoulder: Vector, elbow: Vector, wrist: Vector) -> float:
        hinge = (elbow - (shoulder + wrist) / 2.0).cross(wrist - shoulder)

        return abs(math.degrees(palm_turn(hand_turn, frame_from(hinge, (wrist - elbow).normalized()))))

    # -- keying -----------------------------------------------------------------------------------------------

    def apply(self, world: dict, frame: float) -> None:
        sample = {}

        for name in self.bones:
            parent = self.parent[name]
            carried = world[parent] @ self.rest_local[name] if parent else self.rest_local[name]
            basis = carried.inverted() @ world[name]
            sample[name] = basis.to_quaternion()

            if name == "pelvis":
                sample["place"] = basis.to_translation()

        self.samples.append(sample)
        self.frames.append(frame)

    def finish(self, name: str, pinned: tuple = (), start: dict | None = None, end: dict | None = None) -> None:
        """Keys the clip just baked. `start` and `end` are samples of other clips it must begin and end on."""
        samples, frames = self.samples, self.frames
        self.samples, self.frames = [], []
        last = len(samples) - 1

        for frame, _ in self.holds[1:]:
            changed = round(frame * SUBSTEPS)
            offset_from(samples, changed, samples[changed - 1], min(CHANGE_SAMPLES, last - changed))

        if start:
            offset_from(samples, 0, start, last)

        if end:
            samples.reverse()
            offset_from(samples, 0, end, last)
            samples.reverse()

        fixed = {0, last, *(round(frame * SUBSTEPS) for frame in pinned)}
        spread = [spread_snaps(samples, tuple(f"{bone}_{side}" for bone in ARM_BONES), fixed) for side in ("r", "l")]
        self.clips[name] = samples
        self.armature.animation_data.action = bpy.data.actions[name]

        for sample, frame in zip(samples, frames):
            self.key(sample, frame)

        self.armature.animation_data.action = None
        print(f"SPREAD {name}: snaps spread r {spread[0]}, l {spread[1]}")

    def key(self, sample: dict, frame: float) -> None:
        for name in self.bones:
            bone = self.armature.pose.bones[name]
            bone.rotation_quaternion = sample[name]
            bone.keyframe_insert("rotation_quaternion", frame=frame)

        pelvis = self.armature.pose.bones["pelvis"]
        pelvis.location = sample["place"]
        pelvis.keyframe_insert("location", frame=frame)


def offset_from(samples: list, first: int, wanted: dict, count: int) -> None:
    """Makes samples[first] the `wanted` one and lets that offset go over the next `count` samples."""
    offsets = {bone: samples[first][bone].inverted() @ wanted[bone] for bone in wanted if bone != "place"}
    moved = wanted["place"] - samples[first]["place"]

    for index in range(first, first + count + 1):
        share = 1.0 - smooth_share((index - first) / max(count, 1))
        sample = dict(samples[index])
        sample.update({bone: sample[bone] @ Quaternion().slerp(near(offset, Quaternion()), share) for bone, offset in offsets.items()})
        sample["place"] = sample["place"] + moved * share
        samples[index] = sample


def fastest(samples: list, bones: tuple) -> tuple:
    """The biggest turn of one of the bones between two samples (degrees), and the first of the two."""
    steps = [max(spin_between(now[bone], then[bone]) for bone in bones) for now, then in zip(samples, samples[1:])]
    most = max(range(len(steps)), key=steps.__getitem__)

    return steps[most], most


def spread_snaps(samples: list, bones: tuple, fixed: set) -> list:
    """Where a bone of the arm turns too far between two samples, the arm goes from one side of it to the other over
    more samples, never moving a `fixed` one. Returns (sample, degrees before) of each."""
    found = []
    room = 1

    for _ in range(40):
        turn, at = fastest(samples, bones)

        if turn <= MOST_TURN_DEGREES:
            break

        room = room + 1 if found and abs(found[-1][0] - at) <= room + 2 else 2
        found.append((at, round(turn)))
        first = max([at - room, *(index for index in fixed if index <= at)])
        last = min([at + 1 + room, *(index for index in fixed if index > at)])
        ends = samples[first], samples[last]

        for index in range(first + 1, last):
            share = (index - first) / (last - first)
            samples[index] = {
                **samples[index], **{bone: ends[0][bone].slerp(near(ends[1][bone], ends[0][bone]), share) for bone in bones},
            }

    return found
