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
from arm_paths import along
from clip_poses import RATE, Pose, Rig, back, ease, slerp, times, write
from clip_sheet import ROOT, Glb
from great_blows import AGAIN, ALONE, COMBO, FINISHES
from great_steps import BLADE, GUARD
from twin_flow import ANEW, FILE_RATE, FPS, FINISH, HELD, ON, Played, Stance, frames_of, standing_in
from twin_pose import at_least, blade_of, worst
from twin_pose import through as passing

CLIPS = ROOT / "art/animations"
# so heavy a blade neither starts nor stops in less than this, and nor does what the arm takes it off its way (frames)
WEIGHT, DRIFT = 0.7, 1.6
STILL = np.array((0.0, 0.0, 0.0, 1.0))


def over_the_ground(hands: np.ndarray, blades: np.ndarray, floor: np.ndarray) -> None:
    """The blades no lower than lets their points stay so far over the ground."""
    for hand, way, clear in zip(hands, blades, floor):
        high = at_least(way[1], min((clear - hand[1]) / BLADE, 0.0), 0.02)
        way[:] = np.array((way[0], 0.0, way[2])) / max(np.hypot(way[0], way[2]), 1e-6) * np.sqrt(max(1.0 - high * high, 0.0)) + np.array((0.0, high, 0.0))


def softened(rows: np.ndarray, spread: float) -> np.ndarray:
    """The rows with no jolt shorter than so many frames (30 a second); the first and the last stay where they are."""
    reach = min(round(3.0 * spread * RATE / 30.0), len(rows) - 1)
    weights = np.exp(-0.5 * (np.arange(-reach, reach + 1) / (spread * RATE / 30.0)) ** 2)
    before, after = 2.0 * rows[0] - rows[reach:0:-1], 2.0 * rows[-1] - rows[-2:-reach - 2:-1]
    longer = np.concatenate((before, rows, after))

    return np.stack([np.convolve(column, weights / weights.sum(), "valid") for column in longer.T], axis=1)


def steadied(poses: list, blades: np.ndarray) -> None:
    """What the arm took the blade off its way, with no jolt: an arm that turns its elbow in the middle of a swing stopped
    the blade for a frame. The wrist gives the difference."""
    got = np.array([blade_of(pose, "r")[1] for pose in poses])

    for pose, was, way in zip(poses, got, blades + softened(got - blades, DRIFT)):
        way = way / np.linalg.norm(way)
        axis = np.cross(was, way)
        size = np.linalg.norm(axis)

        if size > 1e-6:
            pose.bend("hand_r", axis / size, float(np.arctan2(size, was @ way)))


def poses_of(rig: Rig, grip: Pose, fingers: Pose, guard: Pose, blow: Played, first: Pose | None) -> list:
    """The blow out of the pose first (none: out of a run or of a dodge) and back to the guard."""
    frames = frames_of(blow.blow.length)
    told = [standing_in(rig, grip, blow, g) for g in frames]
    poses, strike = [pose for pose, _ in told], blow.blow.strike
    hands, elbows, blades = (np.array([ways["r"][at] for _, ways in told]) for at in range(3))
    blades /= np.linalg.norm(blades, axis=1, keepdims=True)
    blades = softened(blades, WEIGHT)
    blades /= np.linalg.norm(blades, axis=1, keepdims=True)
    floor = np.array([float(passing((*blow.blow.floor, (999.0, blow.blow.floor[-1][1])), g)) for g in frames])
    over_the_ground(hands, blades, floor)
    lands = np.array([1.0 - ease(abs(g - strike), 0.6, 3.0) for g in frames]) * (strike > 0)
    along(poses, "r", hands, elbows, blades, RATE, edges=np.ones(len(frames)) * (strike > 0), lands=lands, single=False)
    steadied(poses, blades)

    if first:
        met(poses, first, 0)

    met(poses, guard, -1)

    return two_hands.on_hilt(poses, fingers, first, guard)


def met(poses: list, pose: Pose, at: int) -> None:
    """The sword hand comes from that pose, or goes to it, where the blow starts (at 0) or ends (at -1): where both arms hold the
    hilt there, and with the same edge."""
    off = pose.place("hand_r") - poses[at].place("hand_r")
    turned = times(pose.turn("hand_r"), back(poses[at].turn("hand_r")))

    for key, own in enumerate(poses if at == 0 else reversed(poses)):
        share = 1.0 - ease(key, 0.0, two_hands.JOINED)

        if share <= 0.0:
            break

        hand, elbow = own.place("hand_r"), own.place("lowerarm_r") - own.place("upperarm_r")
        turn = times(slerp(STILL, turned, share), own.turn("hand_r"))
        own.reach(("upperarm_r", "lowerarm_r", "hand_r"), hand + off * share, elbow)
        own.lay("hand_r", turn)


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
