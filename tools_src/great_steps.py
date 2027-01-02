"""The hero with a great sword (the ones worn on the back: WeaponMounts.BACK_WEAPONS), on his feet: at ease, on guard, walking,
running and sprinting, his own way or round an enemy. Studied on the warrior of the video the owner sent (2027-01-02:
"exemplo de movimentação e combo com a espada grande"); the way of moving only. Such a blade is never held up before the
face, as a short one is: its weight is always behind him.

Standing, it lies on his right shoulder, a little lower behind him than before, one hand on the hilt at the height of his
chin and the other arm loose, as the warrior stands at 8.8 and at 13.2 s ("deveria ficar apoiada no ombro dele quando
parada, igual no vídeo"): at ease, walking, and on guard too, where he is very wide and low with his left side to the enemy,
and round that enemy. Running, one hand lets it trail behind him, the point just over the ground, his trunk thrown ahead
against its weight.

The legs, the time and the phase of each step are those of tools_src/dual_steps.py and tools_src/hero_strides.py, so the clock of
the game goes on with them.

Usage: python tools_src/great_steps.py [out.glb]   (default art/animations/great_steps.glb)
Prints what the blade touches and how far the wrists bend.
"""

import sys
from pathlib import Path

import numpy as np

from clip_poses import Pose, Rig, about, back, carried, times, unit, write
from clip_sheet import ROOT, Glb
from dual_gait import Arm, Carriage, Walk, running, wave
from dual_steps import RATE, WALK, WALK_PHASE, WALK_SECONDS, breathing, flinch
from hero_strides import RUN, SPRINT
from hero_strides import posed as run_legs
from twin_pose import Body, blade_of, held, over_the_floor, worst

CLIPS = ROOT / "art/animations"
# metres from the grip to the point, and how far over the ground the point stays
BLADE, CLEAR = 1.415, 0.07

# Ready: very wide, the weight on the back leg, the left side ahead. (The sword arms here are where on_the_shoulder leaves them.)
GUARD = Body(
    hips=(-0.03, 0.74, -0.06), square=(-0.62, 0.06, 0.0), chest=(-0.8, 0.1, -0.06),
    right=((-0.176, 1.039, 0.136), (-0.5, -0.8, 0.2), (-0.2, 0.62, -0.76)),
    left=((0.3, 0.8, 0.2), (0.7, 0.0, -0.6), (0.3, -0.4, 0.85)),
    feet={"l": (0.18, 0.0, 0.42, 0.05, 0.0), "r": (-0.22, 0.0, -0.44, -1.1, 0.0)}, look=(0.0, 0.0),
)
# At ease: upright, the left arm down.
REST = Body(
    hips=(0.0, 0.89, -0.01), square=(-0.3, 0.0, 0.0), chest=(-0.42, -0.02, -0.05),
    right=((-0.17, 1.195, 0.216), (-0.5, -0.8, 0.2), (-0.14, 0.62, -0.77)),
    left=((0.33, 0.93, -0.04), (0.357, -0.5, -0.6), (-0.3, -0.4, 0.85)),
    feet={"l": (0.2, 0.0, 0.16, 0.15, 0.0), "r": (-0.19, 0.0, -0.1, -0.7, 0.0)},
)
# The blade on the shoulder: where the middle of it is over it, from the joint of the arm, in the axes of the chest; how far (m)
# from there the hilt is; how far (rad) the blade lies over from standing on its edge; and where the elbow points.
TOUCH, FROM_THERE, LIES, ELBOW = (-0.005, 0.145, 0.05), 0.44, -0.35, (-0.5, -0.8, 0.2)
# which way it lies in each
LYING = {"Guard": (-0.2, 0.62, -0.76), "Rest": (-0.14, 0.62, -0.77), "Walk": (-0.15, 0.6, -0.78), "Walk_Facing": (-0.18, 0.6, -0.78), "Run_Facing": (-0.18, 0.55, -0.82)}

LEGS = {
    "Walk": WALK,
    "Walk_Facing": Walk(metres=1.6, stands=0.61, lands=0.5, hips=(0.77, 0.014, 0.03), square=-24, turn=5, lean=8, drop=2, feet=(0.15, 14)),
}
FREE_ARM = {
    "Walk": Arm(swing=(0, 15, 0.03), ahead=(-2, 0, 0), out=(20, 2, 0), inward=(10, 0, 0), bend=(20, 8, 0.08), under=(14, 4, 0.1)),
    "Run": Arm(swing=(0, 34, 0.02), ahead=(-4, 0, 0), out=(24, 3, 0), inward=(24, 0, 0), bend=(74, -12, 0), under=(20, 4, 0)),
    "Sprint": Arm(swing=(0, 44, 0.02), ahead=(-6, 0, 0), out=(24, 3, 0), inward=(24, 0, 0), bend=(82, -14, 0), under=(20, 4, 0)),
}
# (the left side goes first here, and the arm keeps clear of its thigh)
FREE_ARM["Walk_Facing"] = Arm(swing=(4, 8, 0.03), ahead=(4, 0, 0), out=(38, 2, 0), inward=(18, 0, 0), bend=(42, 5, 0.08), under=(14, 3, 0.1))
FREE_ARM["Run_Facing"] = Arm(swing=(-6, 14, 0.02), ahead=(4, 0, 0), out=(44, 3, 0), inward=(20, 0, 0), bend=(62, -8, 0), under=(18, 4, 0))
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
    "Run": ((-0.22, -0.42, -0.06), (-0.6, 0.2, -0.8), (-0.26, -0.56, -0.8)),
    "Sprint": ((-0.22, -0.4, -0.1), (-0.6, 0.2, -0.8), (-0.24, -0.52, -0.82)),
}
# how far the hand and the blade go with the weight (m, and of a length of 1), up and down and to the sides
SWAYS = {"Run": (0.02, 0.05), "Sprint": (0.02, 0.05)}
# for how long (s) a blow taken has it off the shoulder
JOLTED = 0.3
# how far (of a length of 1) a blade on the shoulder swings about it at each step
RIDES = 0.025


def chest_of(pose: Pose) -> np.ndarray:
    """How the chest is turned from standing straight."""
    return times(pose.turn("spine_03"), back(pose.rig.rest_world[1][pose.rig.at["spine_03"]]))


def on_the_shoulder(pose: Pose, way: tuple, over: float = 0.0) -> Pose:
    """The blade laid on his right shoulder, that way, wherever that shoulder is: it takes the weight and the hand only keeps
    the hilt from tipping. over: how far (m) it is off it."""
    chest = chest_of(pose)
    way = unit(np.array(way, float))
    lower = np.array((0.0, -0.08, 0.0))

    for _ in range(12):
        hilt = pose.place("upperarm_r") + carried(chest, np.array(TOUCH) + (-over, over, 0.0)) - way * FROM_THERE
        held(pose, "r", hilt + lower, ELBOW, way)
        laid_over(pose)
        lower = lower + hilt - blade_of(pose, "r")[0]

    return pose


def laid_over(pose: Pose, share: float = 1.0) -> Pose:
    """That share of how far the blade lies over, once held() has it."""
    return pose.lay("hand_r", times(about(blade_of(pose, "r")[1], LIES * share), pose.turn("hand_r")))


def riding(name: str, stride: float) -> np.ndarray:
    """The way of a blade on the shoulder at that moment of a stride: what is heavy comes late."""
    return np.array(LYING[name]) + (RIDES * wave(stride, 0.15), RIDES * wave(2.0 * stride, 0.3), 0.0)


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


def stepped(rig: Rig, tracks: dict, grip: Pose, name: str) -> list:
    """One step of the table, a whole cycle and its first pose again."""
    gait = {"Run": RUN, "Sprint": SPRINT}.get(name.split("_")[0])
    arm = FREE_ARM[name]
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

        poses.append(on_the_shoulder(pose, riding(name, stride)) if name in LYING else with_sword(pose, name, stride))

    return poses + poses[:1]


def steps(melee: Glb, rig: Rig) -> dict:
    """{name: poses} of every clip of this file."""
    grip = rig.pose(melee.clip("Dual_Idle_Loop")[0], 0.0)
    open_hand = rig.pose(melee.clip("Idle_Armed_Free_Loop")[0], 0.0)
    tracks = {name: melee.clip(f"{name}_Armed_Free_Loop")[0] for name in ("Run", "Sprint")}
    clips = {name: [on_the_shoulder(pose, LYING[name]) for pose in breathing(rig, grip, body)] for name, body in (("Guard", GUARD), ("Rest", REST))}
    clips.update({name: stepped(rig, tracks, grip, name) for name in TRUNKS})
    clips = {f"{name}_Loop": relaxed(poses, open_hand) for name, poses in clips.items()}
    hit, length = melee.clip("Hit_Free")
    struck = flinch(rig, hit, clips["Guard_Loop"][0], length * 30.0)
    # a blow taken jolts it off the shoulder and it falls back there
    jolts = [0.07 * np.sin(np.pi * np.sqrt(min(index / RATE / JOLTED, 1.0))) for index in range(len(struck))]
    # and as the chest is thrown back the blade goes with it, or it would cut into it
    still = back(chest_of(clips["Guard_Loop"][0]))
    ways = [carried(times(chest_of(pose), still), np.array(LYING["Guard"])) for pose in struck]
    clips["Hit"] = relaxed([on_the_shoulder(pose, way, jolt) for pose, way, jolt in zip(struck, ways, jolts)], open_hand)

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
