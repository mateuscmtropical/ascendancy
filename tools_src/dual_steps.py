"""The hero with a weapon in each hand, on his feet: standing, walking, running and sprinting, his own way or round an
enemy, drawing both, putting both away and taking a blow. Studied frame by frame on the power stance of Elden Ring (the
way of moving only): he stands with both arms low and a little open and the blades forward and down; walking they hardly
swing; running they trail behind him, out and low, and never by his head. The steps he had were those of the buckler: the
left fist at the chest and both blades up beside his face.

A spear does not trail, its butt would cross his chest: it goes level at his side, the point ahead. And who goes round an
enemy keeps both points at him.

The legs and the trunk are those of the same step with one sword (melee.glb, tools_src/hero_strides.py), so the clock of
the game goes on with any of them.

Usage: python tools_src/dual_steps.py [out.glb]   (default art/animations/twin.glb)
Prints what the blades touch and how far the wrists bend. tools_src/hero_moves.py, tools_src/hero_dash.py and the clips of
the blows take the hero's two holds from the file it writes.
"""

import sys
from pathlib import Path

import numpy as np

from clip_poses import SIDES, Pose, Rig, ease, slerp, write
from clip_sheet import ROOT, Glb
from hero_strides import RUN, SPRINT
from hero_strides import posed as run_legs
from twin_pose import Body, closed, held, made, rested, through, way_of, worst

CLIPS = ROOT / "art/animations"
RATE = 60.0
WALK_SECONDS, WALK_PHASE = 4.0 / 3.0, 0.053
IDLE_SECONDS = 3.0

# Ready: the left foot ahead, the knees soft, the chest a little to his right.
GUARD = Body(
    hips=(0.0, 0.84, 0.0), square=(-0.25, 0.08, 0.0), chest=(-0.35, 0.12, 0.0),
    right=((-0.4, 0.93, -0.05), (-0.6, 0.1, -0.8), (-0.35, -0.4, 0.85)), left=((0.36, 1.0, 0.24), (0.6, -0.1, -0.6), (0.25, -0.22, 0.94)),
    feet={"l": (0.13, 0.0, 0.3, 0.1, 0.0), "r": (-0.19, 0.0, -0.26, -0.6, 0.1)},
)
# At ease: upright, both arms down.
REST = Body(
    hips=(0.0, 0.905, 0.0), square=(0.05, 0.02, 0.0), chest=(0.0, 0.04, 0.0),
    right=((-0.37, 0.95, 0.12), (-0.5, 0.0, -0.8), (-0.4, -0.45, 0.8)), left=((0.37, 0.95, 0.12), (0.5, 0.0, -0.8), (0.4, -0.45, 0.8)),
    feet={"l": (0.15, 0.0, 0.08, 0.3, 0.0), "r": (-0.15, 0.0, -0.06, -0.3, 0.0)},
)
# the same with a spear in each hand: the shafts level, or nearly, the butts behind the hips
SPEARS = {
    "Guard": (((-0.38, 0.98, -0.02), (-0.6, 0.1, -0.8), (0.02, -0.1, 1.0)), ((0.34, 1.02, 0.22), (0.6, -0.1, -0.6), (-0.04, -0.08, 1.0))),
    "Rest": (((-0.36, 0.97, 0.06), (-0.5, 0.0, -0.8), (-0.1, -0.16, 1.0)), ((0.36, 0.97, 0.06), (0.5, 0.0, -0.8), (0.1, -0.16, 1.0))),
}


class Swing:
    """An arm in a step, where it is furthest back and where it is furthest ahead: the hand from its shoulder, where the
    elbow points and where the blade points, each (out to its own side, up, ahead). late: how much of the stride the blade
    comes after the hand; bounce: how much it dips at each foot that comes down."""

    def __init__(self, back, ahead, late=0.05, bounce=0.04):
        self.back, self.ahead, self.late, self.bounce = np.array(back, float), np.array(ahead, float), late, bounce

    def at(self, side: str, stride: float) -> np.ndarray:
        """stride: 0 = the left foot furthest ahead, and the left arm furthest back."""
        whole = 2.0 * np.pi * (stride + (0.0 if side == "l" else 0.5))
        shares = np.array([0.5 - 0.5 * np.cos(whole), 0.5 - 0.5 * np.cos(whole), 0.5 - 0.5 * np.cos(whole - 2.0 * np.pi * self.late)])
        told = self.back + (self.ahead - self.back) * shares[:, None]
        told[2, 1] -= self.bounce * np.cos(2.0 * whole - 4.0 * np.pi * (self.late + 0.1))

        return told * (way_of(side), 1.0, 1.0)


DOWN, OUT, ASIDE = (0.35, 0.0, -1.0), (0.95, 0.0, 0.1), (0.6, 0.0, -0.8)
# by the end of the name of the clip: his own way, round an enemy, with a spear in a hand
ARMS = {
    "": {
        "Walk": Swing(((0.15, -0.43, -0.02), DOWN, (0.28, -0.56, 0.8)), ((0.15, -0.42, 0.18), DOWN, (0.26, -0.46, 0.84)), bounce=0.02),
        "Run": Swing(((0.18, -0.34, -0.27), OUT, (0.6, -0.3, -0.74)), ((0.2, -0.42, 0.02), OUT, (0.66, -0.38, -0.65))),
        "Sprint": Swing(((0.17, -0.28, -0.32), OUT, (0.5, -0.1, -0.86)), ((0.19, -0.38, -0.08), OUT, (0.56, -0.24, -0.79))),
    },
    "_Facing": {
        "Walk": Swing(((0.2, -0.42, 0.03), ASIDE, (0.34, -0.34, 0.88)), ((0.18, -0.39, 0.16), ASIDE, (0.28, -0.24, 0.93)), bounce=0.02),
        "Run": Swing(((0.22, -0.39, 0.0), ASIDE, (0.4, -0.3, 0.87)), ((0.19, -0.34, 0.18), ASIDE, (0.32, -0.16, 0.93))),
    },
    "_Spears": {
        "Walk": Swing(((0.16, -0.43, -0.04), DOWN, (0.1, -0.15, 1.0)), ((0.16, -0.43, 0.12), DOWN, (0.08, -0.1, 1.0)), bounce=0.015),
        "Run": Swing(((0.2, -0.4, -0.12), ASIDE, (0.12, -0.12, 1.0)), ((0.2, -0.4, 0.08), ASIDE, (0.1, -0.04, 1.0)), bounce=0.02),
        "Sprint": Swing(((0.2, -0.4, -0.12), ASIDE, (0.12, -0.06, 1.0)), ((0.2, -0.38, 0.06), ASIDE, (0.1, 0.02, 1.0)), bounce=0.02),
    },
}


def swung(pose: Pose, arms: Swing, stride: float) -> Pose:
    for side in SIDES:
        spot, elbow, blade = arms.at(side, stride)
        rested(pose, side)
        held(pose, side, pose.place(f"upperarm_{side}") + spot, elbow, blade)

    return pose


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


def walk(rig: Rig, tracks: dict, grip: Pose, arms: Swing) -> list:
    frames = round(WALK_SECONDS * RATE)
    poses = [swung(closed(rig.pose(tracks, index / RATE * 30.0), grip), arms, index / frames - WALK_PHASE) for index in range(frames)]

    return poses + poses[:1]


def run(rig: Rig, tracks: dict, grip: Pose, gait, arms: Swing) -> list:
    frames = round(gait.seconds * RATE)
    poses = []

    for index in range(frames):
        stride = index / frames - gait.phase
        poses.append(swung(closed(run_legs(rig, rig.pose(tracks, index / RATE * 30.0), gait, stride), grip), arms, stride))

    return poses + poses[:1]


# Both hands cross to the opposite hip and come out together, each blade over its own side; away, they turn over and go
# back the same way. In frames (30 a second), the hand takes the hilt at the 9th of one and leaves it at the 14th of the
# other (WeaponPoses.DRAW_GRAB_SECONDS, SHEATHE_GRAB_SECONDS). (chest over, hand, elbow, blade), the hand out to its own
# side: below 0 it is on the other. The right arm goes over the left one.
EMPTY = (0.03, (0.3, 0.86, 0.06), (0.3, 0.0, -1.0), (0.1, -0.2, 1.0))
AT_THE_HIP = (0.34, (-0.1, 1.05, 0.2), (0.7, 0.1, 0.6), (-0.29, -0.42, -0.86))
AT_EASE = (0.04, (0.37, 0.95, 0.12), (0.5, 0.0, -0.8), (0.4, -0.45, 0.8))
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
    poses = []

    for index in range(round(length / 30.0 * RATE) + 1):
        frame = index / RATE * 30.0
        over = float(through(tuple((at, (key[0],)) for at, key in keys), frame)[0])
        where, elbow, blade = through(tuple((at, key[1:]) for at, key in keys), frame)
        hands = {}

        for side in SIDES:
            # where the arms cross, the left one is the lower and the nearer to him
            near = ease(0.2 - where[0], 0.0, 0.3) * (1.0 if side == "l" else 0.0)
            hands[side] = ((where - (0.0, 0.05 * near, 0.06 * near)) * (way_of(side), 1.0, 1.0), elbow * (way_of(side), 1.0, 1.0), blade * (way_of(side), 1.0, 1.0))

        body = Body(REST.hips, REST.square, (REST.chest[0], over, 0.0), hands["r"], hands["l"], REST.feet, (0.0, -0.5 * over))
        poses.append(made(rig, grip, body))

    return poses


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
    tracks = {name: melee.clip(f"{name}_Armed_Free_Loop")[0] for name in ("Walk", "Run", "Sprint")}
    gaits = {"Run": RUN, "Sprint": SPRINT}
    clips = {}

    for name, body in {"Guard": GUARD, "Rest": REST}.items():
        clips[f"{name}_Loop"] = breathing(rig, grip, body)
        clips[f"{name}_Spears_Loop"] = breathing(rig, grip, standing(body, SPEARS[name]))

    for end, table in ARMS.items():
        for name, arms in table.items():
            made_step = walk(rig, tracks[name], grip, arms) if name == "Walk" else run(rig, tracks[name], grip, gaits[name], arms)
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
