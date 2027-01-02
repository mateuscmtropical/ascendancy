"""The blow out of a jump (UnarmedFighter.request_plunge) with every hold (the owner, 2027-01-02: "o pulo durante o ataque está
muito ruim também, não tem preparação, antecipação, nem depois do pulo"). Timed frame by frame on the jumping attacks of Elden
Ring (light greatsword and greatsword, two hands) and on the leap attack of Dark Souls 3; the way of moving only:

  he gathers in the air (0.27 s): the knees come up under him, the trunk opens back and the blade goes over and behind his head;
  he falls on it: the front leg reaches for the ground and the chest throws the arms after it, the blade the last to come;
  it lands with him, or nearly, and everything goes down with it: he ends in a deep crouch, his chest over the knee;
  he stays there a moment under the weight and comes up through the legs, the blade last, into the guard.

The one he had went straight down at the press of the button, curled as he was, and stood up at once.

Frames are 30 a second. Until COCKED the clip goes by itself; then the game holds it there and runs it on to LANDS in the last of
the fall (features/player/plunge_legs.gd); from there on it goes by itself again and strikes at STRIKES.

Usage: python tools_src/leap_chop.py [out.glb]   (default art/animations/leap_chop.glb)
Prints what the blade touches and how far the wrists bend.
"""

import sys
from pathlib import Path

import numpy as np

import two_hands
from arm_paths import along, steadied
from clip_poses import RATE, SIDES, Pose, Rig, about, back, carried, ease, times, write
from clip_sheet import ROOT, Glb
from great_flow import let_go, on_the_hilt
from great_steps import chest_of
from sword_flow import TRUNK, heading, stepping
from twin_pose import blade_of, held, leaned, rested, through, way_of, worst

CLIPS = ROOT / "art/animations"
FILE_RATE, FPS = 60.0, 30.0
COCKED, LANDS, STRIKES, RISES, LENGTH = 8.0, 19.8, 22.0, 31.0, 45.0
# how far over the ground the point is where it lands (m)
GROUND = 0.03
# the blade is on its way down from here on, and how soft (s) what the arm takes it off its way is given back
CUTS_FROM, DRIFT = 15.5, 0.03
# over the last frames what is left of the guard comes in
SETTLES = 9.0

# (left, up, ahead) of the hips; (turned to his left, thrown ahead, leaned to his left) of the hips and of the chest
HIPS = ((0.0, (0.0, 0.93, 0.0)), (COCKED, (-0.02, 0.95, -0.05)), (14.0, (0.0, 0.95, 0.0)), (LANDS, (0.02, 0.78, 0.06)), (STRIKES, (0.03, 0.55, 0.1)), (25.0, (0.03, 0.42, 0.1)), (RISES, (0.03, 0.45, 0.09)), (37.0, (0.02, 0.62, 0.04)))
SQUARE = ((0.0, (-0.1, 0.1, 0.0)), (COCKED, (-0.45, -0.1, 0.0)), (14.0, (-0.25, -0.05, 0.0)), (LANDS, (0.0, 0.2, 0.0)), (STRIKES, (0.1, 0.34, 0.0)), (25.0, (0.12, 0.42, 0.0)), (RISES, (0.12, 0.4, 0.0)), (37.0, (0.0, 0.2, 0.0)))
CHEST = ((0.0, (-0.2, 0.2, 0.0)), (COCKED, (-0.7, -0.26, -0.05)), (14.0, (-0.4, -0.32, 0.0)), (LANDS, (0.05, 0.26, 0.0)), (STRIKES, (0.18, 0.7, 0.0)), (25.0, (0.22, 1.02, 0.0)), (RISES, (0.2, 0.95, 0.0)), (37.0, (0.0, 0.5, 0.0)))
# the hand from its shoulder (out to its own side, up, ahead), where its elbow points and where its blade does, as the chest looks
RIGHT = (
    (0.0, ((0.08, -0.22, 0.28), (0.7, -0.7, -0.2), (0.1, 0.5, 0.85))), (4.0, ((0.1, 0.12, 0.3), (0.8, -0.3, 0.1), (0.15, 0.9, -0.3))), (COCKED, ((0.02, 0.36, 0.06), (0.8, 0.1, 0.6), (0.05, -0.3, -0.95))),
    (14.0, ((-0.02, 0.42, 0.12), (0.8, 0.0, 0.6), (0.0, -0.05, -1.0))), (17.6, ((-0.05, 0.4, 0.27), (0.8, -0.1, 0.4), (0.0, 0.8, -0.6))), (LANDS, ((-0.07, 0.12, 0.44), (0.8, -0.3, 0.2), (0.0, 0.97, 0.22))),
    (STRIKES, ((-0.08, -0.28, 0.41), (0.75, -0.5, 0.0), (0.0, -0.3, 0.95))), (25.0, ((-0.07, -0.34, 0.34), (0.7, -0.5, -0.1), (0.0, -0.3, 0.95))), (RISES, ((-0.06, -0.33, 0.34), (0.7, -0.5, -0.1), (0.0, -0.28, 0.96))),
    (37.0, ((0.02, -0.24, 0.32), (0.7, -0.5, -0.2), (0.06, 0.45, 0.88))),
)
# the other arm, with nothing that matters in it: it opens ahead for balance and is thrown back by the blow
LEFT = (
    (0.0, ((0.22, -0.12, 0.2), (0.5, -0.8, -0.2), (0.0, 0.2, 1.0))), (COCKED, ((0.14, 0.12, 0.38), (0.8, -0.6, 0.1), (-0.3, 0.85, -0.3))), (14.0, ((0.24, 0.14, 0.32), (0.8, -0.6, 0.1), (-0.3, 0.9, -0.1))),
    (LANDS, ((0.36, 0.0, 0.1), (0.6, -0.6, -0.4), (0.0, 0.1, 1.0))), (STRIKES, ((0.38, -0.05, -0.16), (0.5, 0.2, -0.8), (0.1, -0.4, 0.9))), (25.0, ((0.34, 0.04, -0.26), (0.5, 0.3, -0.8), (0.1, -0.5, 0.8))),
    (RISES, ((0.34, -0.04, -0.22), (0.5, 0.2, -0.8), (0.1, -0.5, 0.8))), (37.0, ((0.28, -0.24, 0.04), (0.6, -0.4, -0.6), (0.0, 0.0, 1.0))),
)
# with a buckler it stays before him
SHIELD = LEFT[:4] + (
    (STRIKES, ((0.24, -0.14, 0.2), (0.8, -0.3, -0.4), (0.0, 0.3, 1.0))), (25.0, ((0.26, -0.1, 0.18), (0.8, -0.2, -0.5), (0.0, 0.2, 1.0))), (RISES, ((0.26, -0.12, 0.2), (0.8, -0.2, -0.5), (0.0, 0.2, 1.0))),
    (37.0, ((0.18, -0.14, 0.26), (0.8, -0.4, -0.3), (0.0, 0.4, 1.0))),
)
# of each foot: (left, high, ahead, turned to his left, heel up); None: as the guard has it
FEET = {
    "l": ((0.0, (0.12, 0.25, 0.14, 0.0, 0.5)), (COCKED, (0.13, 0.52, 0.26, 0.0, 0.35)), (14.0, (0.14, 0.38, 0.38, 0.0, 0.05)), (LANDS, (0.15, 0.015, 0.44, 0.05, -0.1)), (21.0, (0.15, 0.0, 0.46, 0.05, 0.0)), (37.0, (0.15, 0.0, 0.46, 0.05, 0.0)), (43.0, None), (LENGTH, None)),
    "r": ((0.0, (-0.14, 0.12, -0.2, -0.2, 1.0)), (COCKED, (-0.15, 0.38, -0.2, -0.15, 1.3)), (14.0, (-0.16, 0.3, -0.32, -0.2, 1.2)), (LANDS, (-0.18, 0.02, -0.34, -0.3, 0.8)), (21.0, (-0.18, 0.0, -0.36, -0.35, 0.75)), (RISES, (-0.18, 0.0, -0.36, -0.35, 0.7)), (37.0, None), (LENGTH, None)),
}
# a foot that goes to where the guard has it does it in a low step: (from, to)
STEPS, LIFT = {"l": (37.0, 43.0), "r": (RISES, 37.0)}, 0.05


class Kind:
    """One of the clips. guard: (library, clip) it ends in; blade: how long (m); left: what the other arm does: "free", "shield",
    "hilt" or "blade"."""

    def __init__(self, library: str, guard: str, blade: float, left: str):
        self.library, self.guard, self.blade, self.left = library, guard, blade, left


SWORD, GREAT, HEAVY = 0.95, 1.415, 0.8
KINDS = {
    "Leap": Kind("melee", "Sword_Idle_Loop", SWORD, "shield"),
    "Leap_Free": Kind("melee", "Sword_Idle_Free_Loop", SWORD, "free"),
    "Leap_2H": Kind("melee", "Sword_Idle_2H_Loop", SWORD, "hilt"),
    "Leap_Heavy_2H": Kind("melee", "Guard_Heavy_2H_Loop", HEAVY, "hilt"),
    "Leap_Dual": Kind("twin", "Guard_Loop", SWORD, "blade"),
    "Leap_Dual_Long": Kind("twin", "Guard_Loop", GREAT, "blade"),
    "Leap_Great": Kind("great_steps", "Guard_Loop", GREAT, "hilt"),
    "Leap_Long": Kind("melee", "Sword_Idle_Loop", GREAT, "shield"),
    "Leap_Long_Free": Kind("melee", "Sword_Idle_Free_Loop", GREAT, "free"),
}


def told_of(guard: Pose) -> dict:
    """The guard in the numbers of these tables."""
    rig, rest = guard.rig, guard.rig.rest_world
    told = {"hips": tuple(guard.place("pelvis"))}

    for name, bone in (("square", "pelvis"), ("chest", "spine_03")):
        turned, up = heading(guard, bone)
        told[name] = (turned, -up, 0.0)

    away = about((0, 1, 0), -told["chest"][0])

    for side in SIDES:
        mirror = np.array((way_of(side), 1.0, 1.0))
        shoulder, elbow, hand = (guard.place(f"{bone}_{side}") for bone in ("upperarm", "lowerarm", "hand"))
        ways = (hand - shoulder, elbow - (shoulder + hand) / 2.0, blade_of(guard, side)[1])
        told[side] = tuple(carried(away, way) * mirror for way in ways)
        ball, foot = rig.at[f"ball_{side}"], guard.turn(f"foot_{side}")
        ahead = carried(times(foot, back(rest[1][rig.at[f"foot_{side}"]])), np.array((0.0, 0.0, 1.0)))
        place = guard.place(f"ball_{side}")
        told[f"foot_{side}"] = (place[0], max(place[1] - rest[0][ball][1], 0.0), place[2], float(np.arctan2(ahead[0], ahead[2])), 0.0)

    return told


def foot_at(side: str, home: tuple, g: float) -> np.ndarray:
    foot = through(tuple((at, home if where is None else where) for at, where in FEET[side]), g)
    start, end = STEPS[side]
    foot[1] += LIFT * np.sin(np.pi * np.clip((g - start) / (end - start), 0.0, 1.0))

    return foot


def leaping(rig: Rig, guard: Pose, told: dict, kind: Kind, g: float) -> tuple:
    """He at that frame, each hand where its own table has it, and of each hand with a blade (where, its elbow, its blade)."""
    rest = rig.rest_world[1]
    hips, square, chest = (through((*keys, (LENGTH, told[name])), g) for name, keys in (("hips", HIPS), ("square", SQUARE), ("chest", CHEST)))
    pose = guard.copy()
    stepping(pose, hips, times(leaned(*square), rest[rig.at["pelvis"]]), {side: foot_at(side, told[f"foot_{side}"], g) for side in SIDES})

    for bone, part in zip(TRUNK, (0.33, 0.66, 1.0)):
        pose.lay(bone, times(leaned(*(square + (chest - square) * part)), rest[rig.at[bone]]))

    # his eyes are on where it is going to land
    look = np.array((0.15 * chest[0], 0.12 + 0.25 * chest[1], 0.0))

    for bone, part in (("neck_01", 0.5), ("Head", 0.92)):
        pose.lay(bone, times(leaned(*(chest + (look - chest) * part)), rest[rig.at[bone]]))

    facing = about((0, 1, 0), chest[0])
    ways = {}
    other = {"shield": SHIELD, "blade": RIGHT}.get(kind.left, LEFT)

    for side, keys in (("r", RIGHT), ("l", other)):
        where, elbow, blade = through((*keys, (LENGTH, told[side])), g)
        mirror = np.array((way_of(side), 1.0, 1.0))
        rested(pose, side)
        # the shoulder goes up with a hand over it and ahead with one that reaches
        pose.bend(f"clavicle_{side}", (0, 1, 0), -way_of(side) * 0.3 * np.clip(where[2] / 0.45, -0.5, 1.0))
        pose.bend(f"clavicle_{side}", tuple(carried(facing, np.array((0.0, 0.0, 1.0)))), way_of(side) * 0.38 * ease(where[1], -0.1, 0.42))
        hand = pose.place(f"upperarm_{side}") + carried(facing, where * mirror)

        if side == "r" or kind.left == "blade":
            blade = on_the_ground(blade, hand[1], kind.blade, g)
            ways[side] = (hand, carried(facing, elbow * mirror), carried(facing, blade * mirror))

        held(pose, side, hand, carried(facing, elbow * mirror), carried(facing, blade * mirror))

    return pose, ways


def on_the_ground(blade: np.ndarray, high: float, length: float, g: float) -> np.ndarray:
    """However long it is, its point is on the ground from a moment after it strikes to where he rises."""
    share = ease(g, STRIKES - 1.0, 25.0) * (1.0 - ease(g, RISES - 1.0, RISES + 4.0))
    blade = blade / np.linalg.norm(blade)
    down = float(np.clip((GROUND - high) / length, -0.95, 0.5))
    flat = np.array((blade[0], 0.0, blade[2])) / max(np.hypot(blade[0], blade[2]), 1e-6)
    laid = flat * np.sqrt(1.0 - down * down) + np.array((0.0, down, 0.0))
    # and never under it
    low = np.clip((GROUND - high) / length, -1.0, 1.0)
    made = blade + (laid - blade) * share

    return made if made[1] > low else laid


def edged(poses: list, ways: list, frames: np.ndarray, kind: Kind) -> None:
    """The edge of each blade goes ahead of it on its way down; before and after it the arm has it as it likes."""
    edges = np.array([ease(g, CUTS_FROM - 3.0, CUTS_FROM) * (1.0 - ease(g, STRIKES + 1.0, STRIKES + 5.0)) for g in frames])
    lands = np.array([1.0 - ease(abs(g - STRIKES), 0.6, 3.0) for g in frames])

    for side in ways[0]:
        hands, elbows, blades = (np.array([way[side][at] for way in ways]) for at in range(3))
        blades /= np.linalg.norm(blades, axis=1, keepdims=True)
        along(poses, side, hands, elbows, blades, RATE, edges=edges, lands=lands, single=True)
        steadied(poses, side, blades, DRIFT * RATE)


def built(rig: Rig, libraries: dict, kind: Kind) -> list:
    guard = rig.pose(libraries[kind.library].clip(kind.guard)[0], 0.0)
    fingers = rig.pose(libraries["melee"].clip("Sword_Idle_2H_Loop")[0], 0.0)
    told = told_of(guard)
    frames = np.arange(round(LENGTH / FPS * RATE) + 1) * FPS / RATE
    found = [leaping(rig, guard, told, kind, g) for g in frames]
    poses = [pose for pose, _ in found]
    edged(poses, [ways for _, ways in found], frames, kind)

    for pose, g in zip(poses, frames):
        share = ease(g, LENGTH - SETTLES, LENGTH)
        feet = {side: (pose.place(f"foot_{side}").copy(), pose.turn(f"foot_{side}").copy()) for side in SIDES}
        mixed = pose.mixed(guard, share)
        pose.turns, pose.hips = mixed.turns, mixed.hips
        pose.touch()

        if 0.0 < share < 1.0:
            for side in SIDES:
                pose.foot(side, *feet[side])

    if kind.left != "hilt":
        return poses

    if kind.library != "great_steps":
        return two_hands.on_hilt(poses, fingers, None, guard)

    return let_go(two_hands.on_hilt(poses, fingers, None, on_the_hilt(guard, fingers)), guard, -1)


def main() -> None:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else CLIPS / "leap_chop.glb"
    libraries = {name: Glb(CLIPS / f"{name}.glb") for name in ("melee", "twin", "great_steps")}
    rig = Rig(Glb(CLIPS / "boss_knight.glb"))
    clips = {name: built(rig, libraries, kind) for name, kind in KINDS.items()}

    for name, poses in clips.items():
        print(f"{name:16s} {worst(poses[::2], KINDS[name].blade)}", flush=True)

    every = round(RATE / FILE_RATE)
    write(out, rig, {name: poses[::every] for name, poses in clips.items()}, FILE_RATE)
    print(out, len(clips), "clips", f"{out.stat().st_size / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
