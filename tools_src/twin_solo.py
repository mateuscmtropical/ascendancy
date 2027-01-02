"""One weapon striking alone while the other hand holds its own: the one-handed blows of melee.glb (tools_src/dual_moves.py)
and the ways back after the last one (tools_src/sword_finish.py), out of the stance two weapons have now and home to it
(tools_src/dual_steps.py). They were made when the second weapon waited by the ribs with its blade up before his face, and
every one of them went through that guard: seen after a step or a blow of both, he changed stance to strike.

What is theirs: the trunk, the legs, the arm that strikes and every time (features/combat/move_times.gd). What is new: the
arm that waits hangs low at his side (tools_src/twin_wait.py); a blow that starts in the guard leaves from the new one; and
once the next blow may come he steps home to the new one.

Usage: python tools_src/twin_solo.py [out.glb]   (default art/animations/twin_solo.glb)
Prints what the blades touch and how far the wrists bend. tools_src/sword_flow.py takes the flick of the sword from it.
"""

import sys
from pathlib import Path

import numpy as np

from clip_poses import SIDES, Pose, Rig, ease, write
from clip_sheet import ROOT, Glb
from sword_flow import joined, put_foot, raised, stepped
from twin_pose import worst
from twin_wait import GIVES_WAY, Stance, waiting

CLIPS = ROOT / "art/animations"
FPS, RATE = 30.0, 60.0
# which arm strikes, by the end of the name
STRIKES = {"_Dual": "r", "_Off": "l"}
# Each blow: the frame the next may come at, and in how many he leaves the guard (none: it goes on from a blow, a run or a roll)
BLOWS = {
    "Slash_Diagonal": (18.0, 3.5), "Slash_Horizontal": (17.0, 0.0), "Slash_Rising": (22.0, 0.0), "Chop": (27.0, 0.0), "Chop_High": (25.0, 0.0),
    "Smash": (28.0, 4.5), "Smash_Side": (24.0, 0.0), "Thrust": (16.0, 3.5), "Stab_Quick": (13.0, 0.0), "Thrust_Long": (20.0, 0.0),
    "Slice": (15.0, 0.0), "Heavy_Slash": (46.0, 5.0), "Heavy_Thrust": (46.0, 5.0), "Heavy_Smash": (46.0, 5.0), "Run_Slash": (27.0, 0.0),
    "Roll_Slash": (19.0, 0.0),
}
# Each way back: where it is kept, the frame its gesture is over at and the one he is home at
FINISHES = {"Finish_Chop": (27.0, 36.0), "Finish_Spear": (29.0, 38.0), "Finish_Dagger": (23.0, 32.0), "Finish_Club": (34.0, 46.0)}
# the blows of a spear go home to the stance of a spear
SPEARS = ("Thrust", "Thrust_Long", "Heavy_Thrust", "Finish_Spear")
# after these the blade comes home over the leg in front, and not through it
OVER_THE_LEG = ("Slash_Diagonal_Dual", "Slice_Dual", "Roll_Slash_Dual")
# how much the arm that waits gives way where it is not as in the others (GIVES_WAY of tools_src/twin_wait.py): less before the
# backhand, which starts on its side
GIVES = {
    "Slash_Horizontal_Dual": (0.6, 0.12), "Slash_Horizontal_Off": (0.75, 0.12), "Smash_Side_Off": (0.6, 0.05), "Slice_Dual": (0.85, 0.23),
    "Roll_Slash_Dual": (0.85, 0.23), "Roll_Slash_Off": (0.85, 0.26),
}
# a foot nearer than this (m) to where the old guard had it stands in the guard
AT_HOME = 0.045


def frames_of(length: float) -> np.ndarray:
    return np.arange(round(length * RATE / FPS) + 1) * FPS / RATE


def standing(poses: list, old: Pose, stance: Stance, until: int) -> list:
    """The feet that stand where the old guard had them, where this one has them: one that steps comes off it as it goes."""
    for side in SIDES:
        bone = f"ball_{side}"
        places = np.array([pose.place(bone) for pose in poses])
        move = (stance.pose.place(bone) - old.place(bone)) * (1.0, 0.0, 1.0)

        if np.linalg.norm((places[0] - old.place(bone))[[0, 2]]) > AT_HOME:
            continue

        gone = np.linalg.norm((places - places[0])[:, [0, 2]], axis=1)
        far = gone[: until + 1].max()
        left = 1.0 - np.maximum.accumulate(np.clip(gone / far, 0.0, 1.0)) if far > AT_HOME else np.ones(len(poses))

        for pose, place, share in zip(poses, places, left):
            put_foot(pose, side, place + move * share, pose.turn(f"foot_{side}"))

    return poses


def made(name: str, poses: list, side: str, old: Pose, stance: Stance, home: float, length: float, leaves: float) -> list:
    """The blow of that arm between two guards. home: the frame he goes home from; leaves: in how many he leaves the guard."""
    frames, told = frames_of(length), []
    poses = standing(poses[: len(frames)], old, stance, round(home * RATE / FPS))
    end = poses[round(home * RATE / FPS)].copy()

    for at, g in enumerate(frames):
        if g > home:
            share = ease(g, home, length)
            pose = stepped(end, stance.pose, share, 0.07)
            told.append(raised(pose, share) if name in OVER_THE_LEG else pose)
        else:
            told.append(joined(stance.pose, poses[at], ease(g, 0.0, leaves)) if g < leaves else poses[at])

    return waiting(told, "l" if side == "r" else "r", stance, RATE, GIVES.get(name, GIVES_WAY), before=stance.pose if leaves else None)


def main() -> None:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else CLIPS / "twin_solo.glb"
    asked = sys.argv[2:]
    libraries = {name: Glb(CLIPS / f"{name}.glb") for name in ("melee", "sword_finish", "twin")}
    rig = Rig(libraries["melee"])
    old = rig.pose(libraries["melee"].clip("Dual_Idle_Loop")[0], 0.0)
    guards = {end: Stance(rig.pose(libraries["twin"].clip(f"Guard{end}_Loop")[0], 0.0)) for end in ("", "_Spears")}
    clips = {}

    def add(name: str, library: str, side: str, home: float, length: float, leaves: float = 0.0) -> None:
        tracks, _ = libraries[library].clip(name)
        stance = guards["_Spears" if name.rsplit("_", 1)[0] in SPEARS else ""]
        clips[name] = made(name, [rig.pose(tracks, g) for g in frames_of(length)], side, old, stance, home, length, leaves)
        print(f"{name:22s} {worst(clips[name][::2], 1.28 if stance is guards['_Spears'] else 0.75)}", flush=True)

    for name, (home, leaves) in BLOWS.items():
        for end, side in STRIKES.items():
            if not asked or name + end in asked:
                add(name + end, "melee", side, home, round(libraries["melee"].clip(name + end)[1] * FPS), leaves)

    for name, (home, length) in FINISHES.items():
        if not asked or f"{name}_Dual" in asked:
            add(f"{name}_Dual", "sword_finish", "r", home, length)

    write(out, rig, clips, RATE)
    print(out, len(clips), "clips", f"{out.stat().st_size / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
