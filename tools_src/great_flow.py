"""The blows of a great sword in both hands (features/player/great_flow.gd) out of the tables of tools_src/great_blows.py, each one
going on with what is left of the swing of the one before it, as those of two weapons (tools_src/twin_flow.py), and both hands
on the hilt all the way (tools_src/two_hands.py).

Usage: python tools_src/great_flow.py [out.glb]   (default art/animations/great_flow.glb)
Prints what the blade touches and how far the wrists bend.
"""

import sys
from copy import copy
from pathlib import Path

import numpy as np

import two_hands
from arm_paths import along, softened, steadied
from clip_poses import RATE, Pose, Rig, about, back, between, ease, slerp, times, write
from clip_sheet import ROOT, Glb
from great_blows import AGAIN, ALONE, COMBO, FINISHES
from great_steps import BLADE, GUARD
from twin_flow import ANEW, FILE_RATE, FPS, FINISH, HELD, ON, Played, Stance, frames_of, standing_in
from twin_pose import at_least, blade_of, nearest, worst
from twin_pose import through as passing

CLIPS = ROOT / "art/animations"
# so heavy a blade neither starts nor stops in less than this, and nor does what the arm takes it off its way (s)
WEIGHT, DRIFT = 0.7 / 30.0, 1.6 / 30.0
# in how many keys the left hand comes to the hilt, or leaves it
LOOSE = 26
STILL = np.array((0.0, 0.0, 0.0, 1.0))
# out of the guard the blade leaves the shoulder it lies on: for so many keys the hand goes up and out as far as keeps it this
# clear (m) of the neck, the head and the back, and is on its way this many keys before
LEAVES, AIR, AHEAD_OF_IT = 48, 0.015, 9
OUT = np.array((-0.55, 0.83, 0.0))


def over_the_ground(hands: np.ndarray, blades: np.ndarray, floor: np.ndarray) -> None:
    """The blades no lower than lets their points stay so far over the ground."""
    for hand, way, clear in zip(hands, blades, floor):
        high = at_least(way[1], min((clear - hand[1]) / BLADE, 0.0), 0.02)
        way[:] = np.array((way[0], 0.0, way[2])) / max(np.hypot(way[0], way[2]), 1e-6) * np.sqrt(max(1.0 - high * high, 0.0)) + np.array((0.0, high, 0.0))


def poses_of(rig: Rig, grip: Pose, fingers: Pose, guard: Pose, blow: Played, first: Pose | None) -> list:
    """The blow out of the pose first (none: out of a run or of a dodge) and back to the guard."""
    frames = frames_of(blow.blow.length)
    told = [standing_in(rig, grip, blow, g) for g in frames]
    poses, strike = [pose for pose, _ in told], blow.blow.strike
    hands, elbows, blades = (np.array([ways["r"][at] for _, ways in told]) for at in range(3))
    blades /= np.linalg.norm(blades, axis=1, keepdims=True)
    blades = softened(blades, WEIGHT * RATE)
    blades /= np.linalg.norm(blades, axis=1, keepdims=True)
    floor = np.array([float(passing((*blow.blow.floor, (999.0, blow.blow.floor[-1][1])), g)) for g in frames])
    over_the_ground(hands, blades, floor)
    lands = np.array([1.0 - ease(abs(g - strike), 0.6, 3.0) for g in frames]) * (strike > 0)
    along(poses, "r", hands, elbows, blades, RATE, edges=np.ones(len(frames)) * (strike > 0), lands=lands, single=False)
    steadied(poses, "r", blades, DRIFT * RATE)

    if first:
        met(poses, first, 0)

    met(poses, guard, -1)

    if first is guard:
        off_the_shoulder(poses)

    gripped = on_the_hilt(guard, fingers)
    held = two_hands.on_hilt(poses, fingers, gripped if first is guard else first, gripped)

    if first is guard:
        let_go(held, guard, 0)

    return let_go(held, guard, -1)


def off_the_shoulder(poses: list) -> None:
    inside = np.zeros(LEAVES + AHEAD_OF_IT * 2)

    for key, pose in enumerate(poses[1:LEAVES], 1):
        near = nearest(pose, "r", BLADE)
        inside[key + AHEAD_OF_IT] = max(AIR - min(near["trunk"], near["head"]), 0.0)

    window = np.hanning(AHEAD_OF_IT * 2 + 3)[1:-1]
    widest = np.array([inside[max(at - AHEAD_OF_IT, 0) : at + AHEAD_OF_IT + 1].max() for at in range(len(inside))])
    far = np.convolve(widest, window / window.sum(), "same")[AHEAD_OF_IT:]

    for key, pose in enumerate(poses[:LEAVES]):
        # it starts where the guard has it
        away = OUT * far[key] * ease(key, 0.0, 4.0)
        hand, turn, elbow = pose.place("hand_r"), pose.turn("hand_r"), pose.place("lowerarm_r") - pose.place("upperarm_r")
        pose.reach(("upperarm_r", "lowerarm_r", "hand_r"), hand + away, elbow)
        pose.lay("hand_r", turn)


def on_the_hilt(guard: Pose, fingers: Pose) -> Pose:
    """The guard as it would be with the left hand on the hilt too."""
    both = two_hands.with_arms([guard.copy() for _ in range(3)], np.zeros((3, 3)), fingers, None, None)[1]
    pose = guard.copy()

    for bone in left_arm(guard.rig):
        pose.turns[bone] = both.turns[bone]

    pose.touch()

    return pose


def left_arm(rig: Rig) -> list:
    return [rig.at[name] for name in rig.children("clavicle_l")]


def let_go(poses: list, guard: Pose, at: int) -> list:
    """The left arm, loose in the guard, comes to the hilt where the blow starts (at 0) or leaves it where it ends (at -1)."""
    bones = (*left_arm(guard.rig), guard.rig.at["clavicle_r"])

    for key, own in enumerate(poses if at == 0 else list(reversed(poses))):
        share = 1.0 - ease(key, 0.0, LOOSE)

        if share <= 0.0:
            break

        hand, turn, elbow = own.place("hand_r"), own.turn("hand_r"), own.place("lowerarm_r") - own.place("upperarm_r")

        for bone in bones:
            own.turns[bone] = slerp(own.turns[bone], guard.turns[bone], share)

        own.touch()
        own.reach(("upperarm_r", "lowerarm_r", "hand_r"), hand, elbow)
        own.lay("hand_r", turn)

    return poses


def met(poses: list, pose: Pose, at: int) -> None:
    """The sword hand comes from that pose, or goes to it, where the blow starts (at 0) or ends (at -1): where both arms hold the
    hilt there, and with the same edge. What is missing is turned about the blade itself, that keeps its way."""
    off = pose.place("hand_r") - poses[at].place("hand_r")
    was, way = blade_of(poses[at], "r")[1], blade_of(pose, "r")[1]
    swing = between(was, way)
    left = times(pose.turn("hand_r"), back(times(swing, poses[at].turn("hand_r"))))
    roll = 2.0 * float(np.arctan2(left[:3] @ way, left[3]))
    roll -= 2.0 * np.pi * round(roll / (2.0 * np.pi))

    for key, own in enumerate(poses if at == 0 else reversed(poses)):
        share = 1.0 - ease(key, 0.0, two_hands.JOINED)

        if share <= 0.0:
            break

        hand, elbow = own.place("hand_r"), own.place("lowerarm_r") - own.place("upperarm_r")
        turn = times(about(blade_of(own, "r")[1], roll * share), own.turn("hand_r"))
        own.reach(("upperarm_r", "lowerarm_r", "hand_r"), hand + off * share, elbow)
        own.lay("hand_r", times(slerp(STILL, swing, share), turn))


def built(rig: Rig, melee: Glb) -> dict:
    """{name: poses}: the combo, each blow after the one before it and out of the guard, the first one after the last, the way
    home from that one, and the blows outside it."""
    grip, fingers = (rig.pose(melee.clip(clip)[0], 0.0) for clip in ("Dual_Idle_Loop", "Sword_Idle_2H_Loop"))
    guard = Stance(rig, grip, GUARD)
    ready = rig.pose(Glb(CLIPS / "great_steps.glb").clip("Guard_Loop")[0], 0.0)
    clips, shown, before = {}, {}, None

    def made(name: str, blow, *after, **more) -> Played:
        played = Played(blow, guard, *after, **more)
        first = ready if blow.tables["hips"][0][0] > 0.0 else None

        if after:
            came = next(clip for clip, its in shown.items() if its is after[0])
            first = clips[came][round(played.at * RATE / FPS)]

        clips[name] = poses_of(rig, grip, fingers, ready, played, first)
        shown[name] = played

        return played

    for name, blow in COMBO.items():
        if before:
            made(name + ANEW, blow, anew=True)

        before = made(name, blow, *((before,) if before else ()))

    first, last = next(iter(COMBO)), before
    light = shown[first]
    again = copy(COMBO[first])
    again.tables = {**again.tables, "r": (*((g, tuple(told)) for g, *told in AGAIN), *(key for key in again.tables["r"] if key[0] > AGAIN[-1][0]))}
    made(first + ON, again, last)
    made(FINISH + name, FINISHES[name][1], last, FINISHES[name][0])

    for name, blow in ALONE.items():
        made(name, blow, *((light, HELD) if name == "Great_Heavy" else ()))

    return clips


def main() -> None:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else CLIPS / "great_flow.glb"
    rig = Rig(Glb(CLIPS / "boss_knight.glb"))
    clips = built(rig, Glb(CLIPS / "melee.glb"))

    for name, poses in clips.items():
        print(f"{name:24s} {worst(poses[::2], BLADE)}", flush=True)

    every = round(RATE / FILE_RATE)
    write(out, rig, {name: poses[::every] for name, poses in clips.items()}, FILE_RATE)
    print(out, len(clips), "clips", f"{out.stat().st_size / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
