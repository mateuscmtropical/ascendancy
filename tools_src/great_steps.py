"""The hero with a great sword (the ones worn on the back: WeaponMounts.BACK_WEAPONS), on his feet: at ease, on guard, walking,
running and sprinting, his own way or round an enemy. Studied on the warrior of the video the owner sent (2027-01-02:
"exemplo de movimentação e combo com a espada grande"); the way of moving only. Such a blade is never held up before the
face, as a short one is: its weight is always behind him.

On guard he stands very wide and low, his left side to the enemy, both fists at his right ribs and the blade up behind
his shoulder. At ease and walking it lies on his right shoulder, held by one hand. Running, one hand lets it trail behind him,
the point just over the ground, his trunk thrown ahead against its weight; round an enemy he keeps the guard.

The legs, the time and the phase of each step are those of tools_src/dual_steps.py and tools_src/hero_strides.py, so the clock of
the game goes on with them.

Usage: python tools_src/great_steps.py [out.glb]   (default art/animations/great_steps.glb)
Prints what the blade touches and how far the wrists bend.
"""

import sys
from pathlib import Path

import numpy as np

import two_hands
from clip_poses import Pose, Rig, write
from clip_sheet import ROOT, Glb
from dual_gait import Arm, Carriage, Walk, running, wave
from dual_steps import RATE, WALK, WALK_PHASE, WALK_SECONDS, breathing, flinch
from hero_strides import RUN, SPRINT
from hero_strides import posed as run_legs
from twin_pose import Body, held, over_the_floor, worst

CLIPS = ROOT / "art/animations"
# metres from the grip to the point, and how far over the ground the point stays
BLADE, CLEAR = 1.415, 0.07
# the same of a clip that comes round: so many cycles are solved for the one in the middle to have no seam
CYCLES = 3

# Ready: very wide, the weight on the back leg, the left side ahead, the blade up behind the right shoulder.
GUARD = Body(
    hips=(-0.04, 0.72, -0.08), square=(-0.62, 0.1, 0.0), chest=(-0.8, 0.16, -0.04),
    right=((-0.3, 1.1, 0.02), (-0.75, -0.5, -0.45), (-0.3, 0.86, -0.42)),
    left=((-0.26, 1.02, 0.06), (0.3, -0.8, 0.5), (-0.3, 0.86, -0.42)),
    feet={"l": (0.16, 0.0, 0.4, 0.05, 0.0), "r": (-0.2, 0.0, -0.44, -1.1, 0.0)}, look=(0.0, 0.0),
)
# At ease: upright, the blade on the right shoulder, the left arm down.
REST = Body(
    hips=(0.0, 0.89, -0.01), square=(-0.16, 0.02, 0.0), chest=(-0.2, 0.0, -0.03),
    right=((-0.25, 1.3, 0.24), (-0.5, -0.8, 0.1), (-0.14, 0.5, -0.86)),
    left=((0.33, 0.93, 0.02), (0.357, -0.927, -0.119), (-0.3, -0.4, 0.85)),
    feet={"l": (0.18, 0.0, 0.1, 0.2, 0.0), "r": (-0.17, 0.0, -0.08, -0.5, 0.0)},
)

LEGS = {
    "Walk": WALK,
    "Walk_Facing": Walk(metres=1.6, stands=0.61, lands=0.5, hips=(0.77, 0.014, 0.03), square=-24, turn=5, lean=8, drop=2, feet=(0.15, 14)),
}
FREE_ARM = {
    "Walk": Arm(swing=(0, 15, 0.03), ahead=(-2, 0, 0), out=(20, 2, 0), inward=(10, 0, 0), bend=(20, 8, 0.08), under=(14, 4, 0.1)),
    "Run": Arm(swing=(0, 34, 0.02), ahead=(-4, 0, 0), out=(24, 3, 0), inward=(24, 0, 0), bend=(74, -12, 0), under=(20, 4, 0)),
    "Sprint": Arm(swing=(0, 44, 0.02), ahead=(-6, 0, 0), out=(24, 3, 0), inward=(24, 0, 0), bend=(82, -14, 0), under=(20, 4, 0)),
}
TRUNKS = {
    "Walk": dict(lean=5, square=-8, tilt=-3, turn=6, side=3, nod=1, shrug=4),
    "Run": dict(lean=27, square=-20, tilt=0, turn=8, side=4, nod=2, shrug=7),
    "Sprint": dict(lean=35, square=-20, tilt=0, turn=8, side=4, nod=2, shrug=8),
    "Walk_Facing": dict(lean=12, square=-46, tilt=-2, turn=3, side=2, nod=1, shrug=2),
    "Run_Facing": dict(lean=18, square=-44, tilt=-2, turn=5, side=3, nod=2, shrug=3),
}
# The sword hand from its shoulder, where its elbow points and where the blade does, along the stride, all as the ground lies:
# (at rest, how far it goes with the step, how far with each foot that comes down)
CARRIED = {
    "Walk": ((-0.06, -0.11, 0.24), (-0.5, -0.8, 0.1), (-0.14, 0.5, -0.86)),
    "Run": ((-0.22, -0.42, -0.06), (-0.6, 0.2, -0.8), (-0.26, -0.56, -0.8)),
    "Sprint": ((-0.22, -0.4, -0.1), (-0.6, 0.2, -0.8), (-0.24, -0.52, -0.82)),
    "Walk_Facing": ((-0.06, -0.1, 0.22), (-0.7, -0.8, -0.2), (-0.22, 0.86, -0.46)),
    "Run_Facing": ((-0.06, -0.1, 0.2), (-0.7, -0.8, -0.2), (-0.22, 0.8, -0.55)),
}
# how far the hand and the blade go with the weight (m, and of a length of 1), up and down and to the sides
SWAYS = {"Walk": (0.012, 0.03), "Run": (0.02, 0.05), "Sprint": (0.02, 0.05), "Walk_Facing": (0.008, 0.03), "Run_Facing": (0.016, 0.05)}
BOTH_HANDS = ("Guard", "Walk_Facing", "Run_Facing")


def with_sword(pose: Pose, name: str, stride: float) -> Pose:
    """The sword arm of that step, at that moment of its stride: what is heavy comes late."""
    where, elbow, blade = (np.array(part, float) for part in CARRIED[name])
    far, turned = SWAYS[name]
    down, side = wave(2.0 * stride, 0.3), wave(stride, 0.15)
    where = where + (far * 0.6 * side, -far * down, far * side)
    blade = blade + (turned * side, turned * 0.6 * down, 0.0)

    return over_the_sword(held(pose, "r", pose.place("upperarm_r") + where, elbow, blade))


def over_the_sword(pose: Pose) -> Pose:
    """The point over the ground, by the sword arm alone."""
    left = {bone: pose.turns[pose.rig.at[bone]].copy() for bone in ("clavicle_l", "upperarm_l", "lowerarm_l", "hand_l")}
    over_the_floor(pose, BLADE, CLEAR)

    for bone, turn in left.items():
        pose.turns[pose.rig.at[bone]] = turn

    pose.touch()

    return pose


def relaxed(poses: list, open_hand: Pose) -> list:
    """The left hand as it hangs, and not a fist."""
    for pose in poses:
        for name in pose.rig.children("hand_l")[1:]:
            pose.turns[pose.rig.at[name]] = open_hand.turns[pose.rig.at[name]]

        pose.touch()

    return poses


def gripped(poses: list, fingers: Pose) -> list:
    """A loop with both hands on the hilt."""
    once = poses[:-1]
    solved = two_hands.on_hilt(once * CYCLES + once[:1], fingers, None, None)[len(once):2 * len(once)]

    return solved + solved[:1]


def stepped(rig: Rig, tracks: dict, grip: Pose, name: str) -> list:
    """One step of the table, a whole cycle and its first pose again."""
    gait = {"Run": RUN, "Sprint": SPRINT}.get(name.split("_")[0])
    arm = FREE_ARM.get(name, FREE_ARM["Walk"])
    way = Carriage(arms={"l": arm, "r": arm}, **TRUNKS[name])
    frames = round((gait.seconds if gait else WALK_SECONDS) * RATE)
    poses = []

    for index in range(frames):
        if gait:
            stride = index / frames - gait.phase
            pose = running(run_legs(rig, rig.pose(tracks[name.split("_")[0]], index / RATE * 30.0), gait, stride), grip, gait, stride, way)
        else:
            stride = index / frames - WALK_PHASE
            pose = LEGS[name].posed(rig, grip, stride, way)

        poses.append(with_sword(pose, name, stride))

    return poses + poses[:1]


def steps(melee: Glb, rig: Rig) -> dict:
    """{name: poses} of every clip of this file."""
    grip = rig.pose(melee.clip("Dual_Idle_Loop")[0], 0.0)
    fingers, open_hand = (rig.pose(melee.clip(clip)[0], 0.0) for clip in ("Sword_Idle_2H_Loop", "Idle_Armed_Free_Loop"))
    tracks = {name: melee.clip(f"{name}_Armed_Free_Loop")[0] for name in ("Run", "Sprint")}
    clips = {"Guard": breathing(rig, grip, GUARD), "Rest": breathing(rig, grip, REST)}
    clips.update({name: stepped(rig, tracks, grip, name) for name in TRUNKS})

    clips = {f"{name}_Loop": gripped(poses, fingers) if name in BOTH_HANDS else relaxed(poses, open_hand) for name, poses in clips.items()}
    hit, length = melee.clip("Hit_Free")
    guard = clips["Guard_Loop"][0]
    clips["Hit"] = two_hands.on_hilt(flinch(rig, hit, guard, length * 30.0), fingers, guard, guard)

    return clips


def main() -> None:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else CLIPS / "great_steps.glb"
    # the same skeleton, in a file with nothing but it
    rig = Rig(Glb(CLIPS / "boss_knight.glb"))
    clips = steps(Glb(CLIPS / "melee.glb"), rig)

    for name, poses in clips.items():
        print(f"{name:20s} {worst(poses[::3], BLADE)}")

    write(out, rig, clips, RATE)
    print(out, len(clips), "clips", f"{out.stat().st_size / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
