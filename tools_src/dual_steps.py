"""The hero with a weapon in each hand, on his feet: standing, walking, running and sprinting, his own way or round an
enemy, drawing both, putting both away and taking a blow. Studied from the front, from the side and from behind on a man
with a blade in each hand (Cal Kestis, Star Wars Jedi: Survivor) and on the knight of Elden Ring in its power stance; the
way of moving only.

He stands on both feet, well apart, the knees soft, the arms hanging open beside the hips and both blades ahead and down,
a little to his right. Walking he keeps them so, the chest a little to his right and the left arm the one ahead. Running
the arms open and swing little, both blades ahead and out, never across his legs. The first steps he had with two swords
were those of the buckler, the left fist at the chest and both blades up beside his face; the next ones kept the trunk of
the old run, which turns 60 degrees to either side, with the blades trailing: seen from the front he flailed.

A spear goes level at his side whatever the arm does, the point ahead. And who goes round an enemy keeps both points at
him.

The walk has its own legs, in longer steps than that of one sword (WALK.metres, which the game paces it by:
TwinPoses.WALK_GROUND); the run and the sprint those of tools_src/hero_strides.py. All of them in the time and with the
phase of the steps of any other weapon, so the clock of the game goes on with them.

Usage: python tools_src/dual_steps.py [out.glb]   (default art/animations/twin.glb)
Prints what the blades touch and how far the wrists bend. tools_src/hero_moves.py, tools_src/hero_dash.py and the clips of
the blows take the hero's two holds from the file it writes.
"""

import sys
from pathlib import Path

import numpy as np

from clip_poses import SIDES, Pose, Rig, ease, write
from clip_sheet import ROOT, Glb
from dual_gait import Arm, Carriage, Walk, running
from hero_strides import RUN, SPRINT
from hero_strides import posed as run_legs
from twin_pose import Body, made, through, way_of, worst

CLIPS = ROOT / "art/animations"
RATE = 60.0
WALK_SECONDS, WALK_PHASE = 4.0 / 3.0, 0.053
IDLE_SECONDS = 3.0

# Ready: on both feet, the left one ahead, the knees soft, the chest a little to his right.
GUARD = Body(
    hips=(0.0, 0.845, -0.02), square=(-0.175, 0.087, 0.0), chest=(-0.262, 0.175, 0.052),
    right=((-0.351, 0.929, -0.11), (-0.322, -0.853, -0.411), (-0.339, -0.318, 0.885)),
    left=((0.335, 0.924, 0.232), (0.464, -0.882, 0.085), (-0.569, -0.14, 0.811)),
    feet={"l": (0.235, 0.0, 0.14, 0.279, 0.0), "r": (-0.215, 0.0, -0.13, -0.593, 0.0)}, look=(0.0, -0.02),
)
# At ease: upright, both arms down.
REST = Body(
    hips=(0.0, 0.9, -0.01), square=(-0.07, 0.035, 0.0), chest=(-0.122, 0.07, 0.017),
    right=((-0.313, 0.95, -0.106), (-0.264, -0.916, -0.3), (-0.111, -0.565, 0.817)),
    left=((0.335, 0.942, 0.037), (0.357, -0.927, -0.119), (-0.444, -0.528, 0.723)),
    feet={"l": (0.17, 0.0, 0.07, 0.244, 0.0), "r": (-0.155, 0.0, -0.07, -0.419, 0.0)},
)
# the same with a spear in each hand: the shafts level, or nearly, the butts behind the hips
SPEARS = {
    "Guard": (((-0.351, 0.929, -0.11), (-0.322, -0.853, -0.411), (-0.08, -0.12, 1.0)), ((0.324, 0.92, 0.231), (0.434, -0.898, 0.077), (-0.12, -0.1, 1.0))),
    "Rest": (((-0.312, 0.95, -0.089), (-0.265, -0.917, -0.299), (-0.1, -0.2, 1.0)), ((0.327, 0.944, 0.052), (0.356, -0.927, -0.119), (-0.02, -0.2, 1.0))),
}

WALK = Walk(metres=1.6, stands=0.61, lands=0.52, hips=(0.84, 0.017, 0.036), square=-7, turn=6, lean=7, drop=3, feet=(0.122, 11))
# by the end of the name of the clip: his own way, round an enemy, with a spear in a hand
STEPS = {
    "": {
        "Walk": Carriage(lean=16, square=-15, tilt=4, turn=7, side=3, nod=1, shrug=4, arms={
            "l": Arm(swing=(0, 6, 0.03), ahead=(2, 0, 0), out=(31, 2, 0), inward=(20, 0, 0), bend=(32, 5, 0.08), thumb=(10, 0, 0), under=(32, 4, 0.1)),
            "r": Arm(swing=(0, 7, 0.03), ahead=(-29, 0, 0), out=(22, 2, 0), inward=(6, 0, 0), bend=(19, 5, 0.08), thumb=(-8, 0, 0), under=(24, 4, 0.1)),
        }),
        "Run": Carriage(lean=20, square=-4, tilt=2, turn=12, side=6, nod=2, shrug=8, arms={
            "l": Arm(swing=(0, 19, 0.02), ahead=(-16, 0, 0), out=(38, 4, 0), inward=(32, 0, 0), bend=(40, -12, 0), thumb=(-42, 17, 0.04), under=(43, 4, 0)),
            "r": Arm(swing=(0, 19, 0.02), ahead=(-17, 0, 0), out=(37, 4, 0), inward=(32, 0, 0), bend=(38, -12, 0), thumb=(-42, 17, 0.04), under=(43, 4, 0)),
        }),
        "Sprint": Carriage(lean=27, square=-4, tilt=2, turn=12, side=5, nod=2, shrug=8, arms={
            "l": Arm(swing=(0, 21, 0.02), ahead=(-30, 0, 0), out=(42, 4, 0), inward=(28, 0, 0), bend=(44, -12, 0), thumb=(-34, 15, 0.04), under=(40, 4, 0)),
            "r": Arm(swing=(0, 21, 0.02), ahead=(-31, 0, 0), out=(41, 4, 0), inward=(28, 0, 0), bend=(42, -12, 0), thumb=(-34, 15, 0.04), under=(40, 4, 0)),
        }),
    },
    "_Facing": {
        "Walk": Carriage(lean=14, square=-12, tilt=3, turn=5, side=3, nod=1, shrug=3, arms={
            "l": Arm(swing=(0, 4, 0.03), ahead=(4, 0, 0), out=(30, 2, 0), inward=(4, 0, 0), bend=(35, 4, 0.08), under=(33, 3, 0.1)),
            "r": Arm(swing=(0, 5, 0.03), ahead=(-20, 0, 0), out=(26, 2, 0), inward=(12, 0, 0), bend=(35, 4, 0.08), under=(28, 3, 0.1)),
        }),
        "Run": Carriage(lean=17, square=-7, tilt=3, turn=11, side=5, nod=2, shrug=7, arms={
            "l": Arm(swing=(0, 13, 0.02), ahead=(-9, 0, 0), out=(34, 3, 0), inward=(26, 0, 0), bend=(40, -8, 0), thumb=(-26, 9, 0.04), under=(42, 3, 0)),
            "r": Arm(swing=(0, 13, 0.02), ahead=(-15, 0, 0), out=(33, 3, 0), inward=(26, 0, 0), bend=(40, -8, 0), thumb=(-22, 9, 0.04), under=(42, 3, 0)),
        }),
    },
    "_Spears": {
        "Walk": Carriage(lean=14, square=-10, tilt=3, turn=5, side=3, nod=1, shrug=3, arms={
            "l": Arm((0.0, -0.14, 1.0), swing=(0, 6, 0.03), ahead=(-4, 0, 0), out=(28, 2, 0), inward=(14, 0, 0), bend=(30, 4, 0.08)),
            "r": Arm((0.12, -0.14, 1.0), swing=(0, 6, 0.03), ahead=(-22, 0, 0), out=(24, 2, 0), inward=(8, 0, 0), bend=(24, 4, 0.08)),
        }),
        "Run": Carriage(lean=19, square=-5, tilt=3, turn=11, side=5, nod=2, shrug=7, arms={
            "l": Arm((0.1, -0.1, 1.0), swing=(0, 14, 0.02), ahead=(-14, 0, 0), out=(36, 3, 0), inward=(22, 0, 0), bend=(40, -8, 0)),
            "r": Arm((0.14, -0.1, 1.0), swing=(0, 14, 0.02), ahead=(-19, 0, 0), out=(35, 3, 0), inward=(20, 0, 0), bend=(38, -8, 0)),
        }),
        "Sprint": Carriage(lean=27, square=-4, tilt=2, turn=13, side=5, nod=2, shrug=8, arms={
            "l": Arm((0.12, -0.06, 1.0), swing=(0, 16, 0.02), ahead=(-28, 0, 0), out=(40, 3, 0), inward=(20, 0, 0), bend=(44, -8, 0)),
            "r": Arm((0.14, -0.06, 1.0), swing=(0, 16, 0.02), ahead=(-31, 0, 0), out=(39, 3, 0), inward=(18, 0, 0), bend=(42, -8, 0)),
        }),
    },
}


def standing(body: Body, arms: tuple) -> Body:
    """The same body with its arms so."""
    return Body(body.hips, body.square, body.chest, *arms, body.feet, body.look)


def breathing(rig: Rig, grip: Pose, body: Body) -> list:
    """He stands: the weight goes a little from one foot to the other and back, the chest breathes twice and the points
    follow late."""
    poses = []

    for index in range(round(IDLE_SECONDS * RATE)):
        turn = 2.0 * np.pi * index / (IDLE_SECONDS * RATE)
        sway, air, late = np.sin(turn), np.sin(2.0 * turn), np.sin(2.0 * turn - 0.9) + np.sin(0.9)
        hips = np.array(body.hips) + (0.012 * sway, -0.006 * air, 0.006 * (np.cos(turn) - 1.0))
        chest = np.array(body.chest) + (0.02 * sway, -0.018 * air, 0.012 * sway)
        hands = {}

        for side in SIDES:
            where, elbow, blade = (np.array(value, float) for value in body.hands[side])
            moved = (0.006 * way_of(side) * air + 0.01 * sway, 0.008 * air, 0.004 * late)
            hands[side] = (where + moved, elbow, blade + (0.02 * way_of(side) * late, 0.028 * late + 0.012 * way_of(side) * sway, 0.0))

        poses.append(made(rig, grip, Body(hips, body.square, chest, hands["r"], hands["l"], body.feet, body.look)))

    return poses + poses[:1]


def walking(rig: Rig, grip: Pose, way: Carriage) -> list:
    frames = round(WALK_SECONDS * RATE)
    poses = [WALK.posed(rig, grip, index / frames - WALK_PHASE, way) for index in range(frames)]

    return poses + poses[:1]


def run(rig: Rig, tracks: dict, grip: Pose, gait, way: Carriage) -> list:
    frames = round(gait.seconds * RATE)
    poses = []

    for index in range(frames):
        stride = index / frames - gait.phase
        poses.append(running(run_legs(rig, rig.pose(tracks, index / RATE * 30.0), gait, stride), grip, gait, stride, way))

    return poses + poses[:1]


# Both hands cross to the opposite hip and come out together, each blade over its own side; away, they turn over and go
# back the same way. In frames (30 a second), the hand takes the hilt at the 9th of one and leaves it at the 14th of the
# other (WeaponPoses.DRAW_GRAB_SECONDS, SHEATHE_GRAB_SECONDS). (chest over, hand, elbow, blade), the hand out to its own
# side: below 0 it is on the other; None: that arm at ease (REST). The right arm goes over the left one.
EMPTY = (0.03, (0.3, 0.86, 0.06), (0.3, 0.0, -1.0), (0.1, -0.2, 1.0))
AT_THE_HIP = (0.34, (-0.1, 1.05, 0.2), (0.7, 0.1, 0.6), (-0.29, -0.42, -0.86))
AT_EASE = None
DRAW = (
    (0.0, EMPTY), (4.5, (0.16, (0.16, 1.0, 0.24), (0.8, 0.1, -0.2), (0.0, -0.5, 0.2))), (9.0, AT_THE_HIP),
    (12.0, (0.22, (0.06, 1.16, 0.4), (0.8, 0.2, 0.1), (-0.5, 0.0, 0.3))), (15.0, (0.02, (0.44, 1.2, 0.34), (0.8, -0.3, -0.3), (0.35, 0.5, 0.75))),
    (19.0, (-0.03, (0.52, 0.98, 0.08), (0.6, 0.1, -0.7), (0.75, -0.3, 0.55))), (30.0, AT_EASE),
)
SHEATHE = (
    (0.0, AT_EASE), (4.0, (0.02, (0.46, 1.08, 0.22), (0.7, 0.0, -0.6), (0.55, 0.45, 0.7))), (8.5, (0.16, (0.14, 1.2, 0.36), (0.8, 0.2, 0.0), (-0.6, 0.35, -0.1))),
    (11.5, (0.28, (-0.04, 1.14, 0.3), (0.75, 0.1, 0.4), (-0.4, -0.25, -0.75))), (14.0, AT_THE_HIP), (18.0, (0.2, (0.08, 1.0, 0.27), (0.8, 0.1, 0.0), (-0.1, -0.5, 0.0))),
    (28.0, EMPTY),
)


def crossed(rig: Rig, grip: Pose, keys: tuple, length: float) -> list:
    """Drawing and putting away: REST with both arms and the chest as in keys."""
    told = {side: tuple((at, key or at_ease(side)) for at, key in keys) for side in SIDES}
    poses = []

    for index in range(round(length / 30.0 * RATE) + 1):
        frame = index / RATE * 30.0
        over = float(through(tuple((at, (key[0],)) for at, key in told["r"]), frame)[0])
        hands = {}

        for side in SIDES:
            where, elbow, blade = through(tuple((at, key[1:]) for at, key in told[side]), frame)
            # where the arms cross, the left one is the lower and the nearer to him
            near = ease(0.2 - where[0], 0.0, 0.3) * (1.0 if side == "l" else 0.0)
            hands[side] = ((where - (0.0, 0.05 * near, 0.06 * near)) * (way_of(side), 1.0, 1.0), elbow * (way_of(side), 1.0, 1.0), blade * (way_of(side), 1.0, 1.0))

        body = Body(REST.hips, REST.square, (REST.chest[0], over, REST.chest[2]), hands["r"], hands["l"], REST.feet, (0.0, -0.5 * over))
        poses.append(made(rig, grip, body))

    return poses


def at_ease(side: str) -> tuple:
    """That arm in REST, told as in the keys."""
    return (REST.chest[1], *(np.array(part) * (way_of(side), 1.0, 1.0) for part in REST.hands[side]))


def flinch(rig: Rig, tracks: dict, guard: Pose, length: float) -> list:
    """A blow taken: the trunk of the one with one sword, both arms thrown open by it and back to the guard."""
    poses = []

    for index in range(round(length / 30.0 * RATE) + 1):
        frame = index / RATE * 30.0
        source, pose = rig.pose(tracks, frame), guard.copy()

        for bone in ("pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head"):
            pose.turns[rig.at[bone]] = source.turns[rig.at[bone]]

        pose.touch()
        thrown = ease(frame, 0.0, 3.5) * (1.0 - ease(frame, 4.5, length - 2.0))

        for side in SIDES:
            pose.bend(f"upperarm_{side}", (0.0, 0.0, 1.0), 0.32 * thrown * way_of(side))
            pose.bend(f"upperarm_{side}", (1.0, 0.0, 0.0), 0.22 * thrown)
            pose.bend(f"hand_{side}", (1.0, 0.0, 0.0), -0.5 * thrown)

        poses.append(pose)

    return poses


def steps(libraries: dict, rig: Rig) -> dict:
    """{name: poses} of every clip of this file."""
    melee = libraries["melee"]
    grip = rig.pose(melee.clip("Dual_Idle_Loop")[0], 0.0)
    gaits = {"Run": RUN, "Sprint": SPRINT}
    tracks = {name: melee.clip(f"{name}_Armed_Free_Loop")[0] for name in gaits}
    clips = {}

    for name, body in {"Guard": GUARD, "Rest": REST}.items():
        clips[f"{name}_Loop"] = breathing(rig, grip, body)
        clips[f"{name}_Spears_Loop"] = breathing(rig, grip, standing(body, SPEARS[name]))

    for end, table in STEPS.items():
        for name, way in table.items():
            made_step = walking(rig, grip, way) if name == "Walk" else run(rig, tracks[name], grip, gaits[name], way)
            clips[f"{name}_Dual{end}_Loop"] = made_step

    clips["Draw"] = crossed(rig, grip, DRAW, 30.0)
    clips["Sheathe"] = crossed(rig, grip, SHEATHE, 28.0)
    hit, length = melee.clip("Hit_Free")
    clips["Hit"] = flinch(rig, hit, clips["Guard_Loop"][0], length * 30.0)

    return clips


def main() -> None:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else CLIPS / "twin.glb"
    # the same skeleton, in a file with nothing but it
    rig = Rig(Glb(CLIPS / "boss_knight.glb"))
    clips = steps({"melee": Glb(CLIPS / "melee.glb")}, rig)

    for name, poses in clips.items():
        for length in (1.3,) if "Spears" in name else (0.34, 0.72, 1.41):
            print(f"{name:20s} {length:.2f} m  {worst(poses[::3], length)}")

    write(out, rig, clips, RATE)
    print(out, len(clips), "clips", f"{out.stat().st_size / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
