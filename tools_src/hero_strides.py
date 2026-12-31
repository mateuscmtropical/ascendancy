"""The run and the sprint of the hero with the steps of a runner. The clips the game had (Quaternius, CC0) leap: the hips
go up and down 22 cm and each foot is on the ground for a seventh of the stride, so at the hero's speed he floated a
quarter of a second at every step. Here the trunk and the arms of each grip stay as they were (the one of the buckler
rides over the knees: buckler_arm.py) and the legs are written again after motion capture seen frame by frame (Unreal's
sample) and the sprint of Genshin Impact: a foot comes down just ahead of the hips, stays where it is while the body goes
over it, and folds under him on the way back.

The clips last what those they replace last and have the left foot furthest ahead at the same moment, so the clock of the
game (AnimationPlayer) goes on with the old ones; StrideTree shows these, played at the metres of METRES.

Built into art/animations/hero_moves.glb by tools_src/hero_moves.py.
"""

import numpy as np

from buckler_arm import over_the_knees
from clip_poses import SIDES, Pose, Rig, about, between, carried, slerp, times, unit

RATE = 60.0
SOLE = -0.01
# where the sword of one hand points with that hand ahead (to his right, up, ahead): straight up, as the old clips had
# it, its point went into his mouth at every step
BLADE_AHEAD = (-0.42, 0.5, 0.75)
# of the stride: the foot comes down this long after it is furthest ahead (STRIDE_AFTER of move_shift.gd counts on it)
COMES_DOWN = 0.1


class Gait:
    """phase: where in the clip the left foot is furthest ahead; seconds: of the clip; metres: of a whole stride at the
    speed of the hero; stands: how much of the stride each foot is on the ground; lands: how far ahead of the hips; hips:
    (height, how much they go up and down, ahead); swing: the foot in the air, from the toes leaving to the ground again:
    (share, ahead, up, heel raised)."""

    def __init__(self, phase, seconds, metres, stands, lands, hips, turn, swing):
        self.phase, self.seconds, self.metres, self.stands = phase, seconds, metres, stands
        self.lands, self.hips, self.turn, self.swing = lands, hips, turn, swing
        self.leaves = lands - metres * stands


RUN = Gait(0.89, 14.0 / 15.0, 3.64, 0.27, 0.4, (0.815, 0.026, 0.03), 0.13,
    ((0.16, -0.7, 0.2, 1.55), (0.36, -0.44, 0.4, 1.75), (0.56, 0.02, 0.31, 1.05), (0.74, 0.38, 0.2, 0.3), (0.88, 0.49, 0.09, -0.12)))
SPRINT = Gait(0.913, 2.0 / 3.0, 4.76, 0.22, 0.38, (0.81, 0.03, 0.05), 0.18,
    ((0.14, -0.8, 0.24, 1.6), (0.34, -0.52, 0.5, 1.85), (0.55, 0.04, 0.42, 1.1), (0.74, 0.44, 0.27, 0.35), (0.88, 0.54, 0.11, -0.1)))
# clip that has it: library, gait
STRIDES = {
    "Jog_Fwd_Loop": ("ual1", RUN), "Sprint_Loop": ("ual1", SPRINT),
    "Run_Armed_Loop": ("melee", RUN), "Sprint_Armed_Loop": ("melee", SPRINT),
    "Run_Armed_Free_Loop": ("melee", RUN), "Sprint_Armed_Free_Loop": ("melee", SPRINT),
    "Run_Armed_2H_Loop": ("melee", RUN), "Sprint_Armed_2H_Loop": ("melee", SPRINT),
    "Run_Heavy_2H_Loop": ("melee", RUN), "Sprint_Heavy_2H_Loop": ("melee", SPRINT),
    "Run_Shield_2H_Loop": ("melee", RUN), "Sprint_Shield_2H_Loop": ("melee", SPRINT),
    "Block_Run_Loop": ("melee", RUN), "Block_Run_Shield_2H_Loop": ("melee", RUN),
}

SWORD_IN_ONE_HAND = ("Run_Armed_Loop", "Sprint_Armed_Loop", "Run_Armed_Free_Loop", "Sprint_Armed_Free_Loop")
BUCKLER_ON_THE_ARM = ("Run_Armed_Loop", "Sprint_Armed_Loop")


def smooth(share: float) -> float:
    share = float(np.clip(share, 0.0, 1.0))

    return share * share * (3.0 - 2.0 * share)


def clear_of_the_face(pose: Pose) -> Pose:
    """The sword in the right hand, the more it stands up the more it is laid ahead and out by the wrist."""
    hand = pose.turn("hand_r")
    blade = carried(hand, np.array((0.0, 0.0, 1.0)))
    share = 0.85 * smooth((blade[1] - 0.1) / 0.6)
    wanted = unit(blade + (unit(np.array(BLADE_AHEAD)) - blade) * share)

    return pose.lay("hand_r", times(between(blade, wanted), hand))


def stepped(gait: Gait, at: float) -> tuple:
    """(ahead, up, heel raised) of the root of the toes, at of the stride since that foot came down."""
    pace = -gait.metres

    if at <= gait.stands:
        share = at / gait.stands

        return gait.lands + pace * at, SOLE, -0.12 * (1.0 - smooth(share / 0.25)) + 1.15 * smooth((share - 0.4) / 0.6) ** 1.3

    air = 1.0 - gait.stands
    table = np.array(((0.0, gait.leaves, SOLE, 1.15), *gait.swing, (1.0, gait.lands, SOLE, -0.12)))
    shares, values = table[:, 0], table[:, 1:]
    slopes = np.zeros_like(values)

    for index in range(1, len(table) - 1):
        before, after = shares[index] - shares[index - 1], shares[index + 1] - shares[index]
        one, other = (values[index] - values[index - 1]) / before, (values[index + 1] - values[index]) / after
        slopes[index] = (one * after + other * before) / (before + after)

    # leaving and coming down it goes with the ground
    slopes[0], slopes[-1] = (pace * air, 0.5, 2.0), (pace * air * 0.9, -0.5, 0.0)
    share = (at - gait.stands) / air
    index = int(np.clip(np.searchsorted(shares, share, "right") - 1, 0, len(table) - 2))
    span = shares[index + 1] - shares[index]
    share = (share - shares[index]) / span
    square, cube = share**2, share**3
    ahead, up, heel = (
        (2 * cube - 3 * square + 1) * values[index] + (cube - 2 * square + share) * span * slopes[index]
        + (3 * square - 2 * cube) * values[index + 1] + (cube - square) * span * slopes[index + 1]
    )

    return ahead, max(up, SOLE), heel


def posed(rig: Rig, source: Pose, gait: Gait, stride: float, has_sword: bool = False) -> Pose:
    """source: the old clip at the same moment; stride: 0 = left foot furthest ahead."""
    rest_places, rest = rig.rest_world
    pose = source.copy()
    trunk = source.turn("spine_01")
    height, bob, ahead = gait.hips
    # lowest over the foot that stands, highest with both in the air
    middle = COMES_DOWN + gait.stands * 0.5
    up = height - bob * np.cos(4.0 * np.pi * (stride - middle))
    aside = 0.012 * np.cos(2.0 * np.pi * (stride - middle))
    pose.shift(np.array((aside, up, ahead)) - pose.place("pelvis"))
    # the hip of the leg that goes ahead goes with it, that of the leg in the air sinks a little
    turn = about((0, 1, 0), -gait.turn * np.cos(2.0 * np.pi * stride))
    drop = about((0, 0, 1), 0.05 * np.cos(2.0 * np.pi * (stride - middle)))
    pose.lay("pelvis", times(turn, times(drop, times(about((1, 0, 0), 0.16), rest[rig.at["pelvis"]]))))
    pose.lay("spine_01", trunk)

    for side in SIDES:
        far, high, heel = stepped(gait, (stride - COMES_DOWN - (0.0 if side == "l" else 0.5)) % 1.0)
        way = 1.0 if side == "l" else -1.0
        ball, foot = rig.at[f"ball_{side}"], rig.at[f"foot_{side}"]
        stands = times(about((0, 1, 0), 0.06 * way), about((1, 0, 0), heel))
        ankle = np.array((0.085 * way, high, far)) + carried(stands, rest_places[foot] - rest_places[ball])
        pose.foot(side, ankle, times(stands, rest[foot]))
        flat = 1.0 - smooth((high - 0.02) / 0.1)
        pose.lay(f"ball_{side}", slerp(times(stands, rest[ball]), rest[ball], flat if heel > 0.0 else 0.0))

    return clear_of_the_face(pose) if has_sword else pose


def strides(libraries: dict, rig: Rig) -> dict:
    made = {}

    for name, (library, gait) in STRIDES.items():
        tracks = libraries[library].clip(name)[0]
        frames = round(gait.seconds * RATE)
        has_sword = name in SWORD_IN_ONE_HAND
        poses = [
            posed(rig, rig.pose(tracks, index / RATE * 30.0), gait, index / frames - gait.phase, has_sword)
            for index in range(frames)
        ]
        poses = over_the_knees(poses, True) if name in BUCKLER_ON_THE_ARM else poses
        made[name] = poses + poses[:1]

    return made
