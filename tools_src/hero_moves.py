"""What the hero does between one step and another: brakes, turns back on a planted foot, pushes off, jumps and lands.
Posed whole after motion capture seen frame by frame (Unreal's motion matching sample; the way of moving only). The feet
are written on the ground of the world and the body goes over them at the speed the game gives it (GroundGait, the numbers
of motion_tuning), so a foot that stands really stands, and one that skids skids on purpose. The arms are those of the
rest (Quaternius, CC0) and of the run (hero_gait.py) of each grip.

Every move has two clips, the left foot in front (_L) and its mirror (_R), in each grip. The moments the game asks for
are the constants of features/player/move_shift.gd. The walk, the run and the sprint themselves are in hero_gait.py.

Usage: python tools_src/hero_moves.py [out.glb]   (default art/animations/hero_moves.glb)
"""

import sys
from copy import copy
from pathlib import Path

import numpy as np

import clip_poses
from buckler_arm import over_the_knees
from clip_poses import SIDES, Pose, Rig, about, carried, slerp, times, write
from clip_sheet import ROOT, Glb
from great_steps import laid_over, over_the_sword
from hero_gait import steps
from twin_pose import blade_of, held, over_the_floor, through as along_keys

CLIPS = ROOT / "art/animations"
RATE = 60.0
# features/player/motion_tuning.gd (start_seconds, stop_seconds) and PlayerController.SPEED_BY_STANCE
START_SECONDS, STOP_SECONDS = 0.16, 0.14
RUN, SPRINT = 5.2, 8.2
# the pivot asks for the speed of the way back from this second on
PUSHES = 0.22
# metres from the middle of the body to the head in the run and in the sprint, the trunk leaning as it does (RunLean)
HEAD_AHEAD = {RUN: 0.3, SPRINT: 0.45}
# the sole of a foot that stands, at the root of the toes
SOLE = -0.01
# how far (rad) the sword of one hand is turned out in a move
BLADE_OUT = 0.35
# with a weapon in each hand the arms hang and the body drops over them: blades and spears this long (m) stay off the
# ground, and what a longer one has left PointGuard lifts
TWIN_REACH = {"_Dual": 1.0, "_Dual_Spears": 1.28}
# the sword that the right hand lets trail behind him in the run does it in a move too, until he rests
TRAILING = ("_Great",)
# and it goes up to his shoulder round the outside, never across him: from the shoulder, where the hand is half way, where
# the elbow points and where the blade does (he faces +Z, his right is -X). It is heavy: it takes that long to get there
LIFT_SECONDS = 0.36
LIFTED = ((-0.26, -0.22, 0.12), (-0.5, 0.0, -0.8), (-0.72, 0.38, -0.55))
IN_THE_AIR = ("Jump", "Bound", "Fall")
# suffix: library, rest, run, how much each arm (left, right) may leave the grip
GRIPS = {
    "": ("ual1", "Idle_Loop", "Jog_Fwd_Loop", (1.0, 1.0)),
    "_Armed": ("melee", "Idle_Armed_Loop", "Run_Armed_Loop", (0.35, 0.45)),
    "_Armed_Free": ("melee", "Idle_Armed_Free_Loop", "Run_Armed_Free_Loop", (1.0, 0.45)),
    "_Armed_2H": ("melee", "Idle_Armed_2H_Loop", "Run_Armed_2H_Loop", (0.0, 0.0)),
    "_Shield_2H": ("melee", "Idle_Shield_2H_Loop", "Run_Shield_2H_Loop", (0.0, 0.0)),
    # they already hang open in the run
    "_Dual": ("twin", "Rest_Loop", "Run_Dual_Loop", (0.4, 0.4)),
    "_Dual_Spears": ("twin", "Rest_Spears_Loop", "Run_Dual_Spears_Loop", (0.5, 0.5)),
    # the sword lies on his right shoulder at rest and trails in the run
    "_Great": ("great_steps", "Rest_Loop", "Run_Loop", (1.0, 0.0)),
}
# the frame of the run (30 a second) with the left arm furthest ahead, and the one with the right
ARM_AHEAD = {"l": 13.0, "r": 27.0}


class Key:
    """A moment of a move, the left foot in front. hips: side, up, ahead of the middle of the body. over, tilt: chest and
    hips thrown forward; turn, square: chest and hips turned to his left; roll: chest to his left; look: head turned to the
    left. left, right: the root of the toes on the ground of the world (side, up, ahead), heel raised over it, foot turned
    out to his left. swing: each arm from back (-1) to ahead (1); open: how far it leaves the body; rest: how much of
    this is already the rest."""

    def __init__(self, at, hips, left, right, over=0.0, tilt=0.0, turn=0.0, square=0.0, roll=0.0, look=0.0,
                 swing=(0.0, 0.0), open=(0.0, 0.0), rest=0.0):
        self.at = at
        left, right = (tuple(foot) + (0.0,) * (5 - len(foot)) for foot in (left, right))
        self.values = np.array([*hips, over, tilt, turn, square, roll, look, *left, *right, *swing, *open, rest], float)


def mirrored(values: np.ndarray) -> np.ndarray:
    side, up, ahead, over, tilt, turn, square, roll, look = values[:9]
    left, right, swing, wide, rest = values[9:14], values[14:19], values[19:21], values[21:23], values[23]
    flip = np.array((-1.0, 1.0, 1.0, 1.0, -1.0))

    return np.hstack([-side, up, ahead, over, tilt, -turn, -square, -roll, -look, right * flip, left * flip, swing[::-1], wide[::-1], rest])


def through(keys: tuple, t: float) -> np.ndarray:
    """The numbers of keys at t, passing through each one without stopping at it (a monotone cubic)."""
    seconds = np.array([key.at for key in keys])
    table = np.array([key.values for key in keys])
    slopes = np.diff(table, axis=0) / np.diff(seconds)[:, None]
    tangents = np.zeros_like(table)
    tangents[0], tangents[-1] = slopes[0], slopes[-1] * 0.0

    for at in range(1, len(keys) - 1):
        one, other = slopes[at - 1], slopes[at]
        same = one * other > 0.0
        tangents[at] = np.where(same, 2.0 * one * other / np.where(same, one + other, 1.0), 0.0)

    at = int(np.clip(np.searchsorted(seconds, t, "right") - 1, 0, len(keys) - 2))
    span = seconds[at + 1] - seconds[at]
    share = float(np.clip((t - seconds[at]) / span, 0.0, 1.0))
    square, cube = share**2, share**3

    return (
        (2 * cube - 3 * square + 1) * table[at] + (cube - 2 * square + share) * span * tangents[at]
        + (3 * square - 2 * cube) * table[at + 1] + (cube - square) * span * tangents[at + 1]
    )


def travelled(start: float, asked: tuple, seconds: float, brakes: float = STOP_SECONDS) -> np.ndarray:
    """Metres gone at each key of the clip from the speed start, as GroundGait.smooth_velocity goes to what is asked:
    [(from this second, speed)]."""
    speed, pull, gone, metres = start, 0.0, 0.0, [0.0]
    step = 1.0 / 60.0

    for index in range(round(seconds / step)):
        target = [what for since, what in asked if since <= index * step + 1e-6][-1]
        stiffness = 2.0 / (brakes if abs(target) < abs(speed) else START_SECONDS)
        far = stiffness * step
        damping = 1.0 / (1.0 + far + 0.48 * far**2 + 0.235 * far**3)
        offset = speed - target
        drawn = (pull + stiffness * offset) * step
        pull = (pull - stiffness * drawn) * damping
        speed = target + (offset + drawn) * damping
        gone += speed * step
        metres.append(gone)

    return np.array(metres)


def smooth(share: float) -> float:
    share = float(np.clip(share, 0.0, 1.0))

    return share * share * (3.0 - 2.0 * share)


# The body goes on for `metres` after the keys go up; the front foot comes down heel first where it is going to stay (the
# run), or skids (the sprint), the chest is thrown over the knee and only then he rises.
STOP = (
    Key(0.0, (0.0, 0.84, -0.04), (0.09, 0.13, 0.4, -0.25), (-0.1, 0.2, -0.45, 0.9), over=0.24, tilt=0.1, turn=-0.1, swing=(-0.5, 0.5)),
    Key(0.07, (0.0, 0.79, -0.2), (0.12, SOLE, 0.84, -0.14), (-0.11, 0.16, 0.0, 0.8), over=0.14, tilt=0.0, turn=-0.2, square=-0.12,
        swing=(-0.7, 0.8), open=(0.3, 0.1)),
    Key(0.16, (0.0, 0.68, -0.2), (0.13, SOLE, 0.94, 0.0, 0.05), (-0.16, 0.05, 0.34, 0.7, -0.3), over=0.38, tilt=0.16, turn=-0.25,
        square=-0.2, swing=(-0.1, 0.3), open=(0.5, 0.35)),
    Key(0.25, (0.0, 0.66, -0.12), (0.14, SOLE, 0.94, 0.0, 0.1), (-0.2, SOLE, 0.44, 0.45, -0.4), over=0.42, tilt=0.18, turn=-0.18,
        square=-0.16, swing=(0.3, 0.05), open=(0.4, 0.4)),
    Key(0.36, (0.0, 0.8, -0.06), (0.16, SOLE, 0.95, 0.0, 0.15), (-0.22, SOLE, 0.48, 0.2, -0.45), over=0.2, tilt=0.08, turn=-0.06,
        square=-0.05, swing=(0.1, 0.0), open=(0.15, 0.2), rest=0.35),
    Key(0.52, (0.0, 0.88, -0.06), (0.2, SOLE, 0.95, 0.0, 0.2), (-0.24, SOLE, 0.5, 0.0, -0.5), rest=1.0),
)
# The right foot is the one that comes: it takes the first of the brake and the left one goes past it, so he stands as he
# rests, without shuffling.
STOP_RIGHT = (
    Key(0.0, (0.0, 0.84, -0.04), (0.1, 0.24, -0.4, 0.9), (-0.09, 0.12, 0.36, -0.2), over=0.24, tilt=0.1, turn=0.1, swing=(0.5, -0.5)),
    Key(0.05, (0.0, 0.79, -0.12), (0.1, 0.26, 0.04, 1.0), (-0.11, SOLE, 0.52, -0.1), over=0.14, tilt=0.02, turn=0.12, square=0.08,
        swing=(0.5, -0.5), open=(0.2, 0.3)),
    Key(0.12, (0.0, 0.74, -0.16), (0.12, 0.14, 0.66, 0.1), (-0.14, SOLE, 0.52, 0.25, -0.2), over=0.12, tilt=0.02, turn=-0.02,
        swing=(0.0, 0.0), open=(0.4, 0.45)),
    Key(0.19, (0.0, 0.69, -0.17), (0.13, SOLE, 0.92, -0.06, 0.08), (-0.18, SOLE, 0.5, 0.6, -0.3), over=0.32, tilt=0.12, turn=-0.18,
        square=-0.12, swing=(-0.1, 0.3), open=(0.5, 0.45)),
    Key(0.29, (0.0, 0.67, -0.1), (0.15, SOLE, 0.93, 0.0, 0.12), (-0.2, SOLE, 0.48, 0.5, -0.4), over=0.42, tilt=0.18, turn=-0.15,
        square=-0.12, swing=(0.25, 0.05), open=(0.35, 0.4)),
    Key(0.4, (0.0, 0.79, -0.06), (0.18, SOLE, 0.94, 0.0, 0.16), (-0.22, SOLE, 0.48, 0.2, -0.45), over=0.2, tilt=0.08, turn=-0.05,
        square=-0.04, swing=(0.1, 0.0), open=(0.12, 0.18), rest=0.35),
    Key(0.56, (0.0, 0.88, -0.06), (0.2, SOLE, 0.95, 0.0, 0.2), (-0.24, SOLE, 0.5, 0.0, -0.5), rest=1.0),
)
SKID = (
    Key(0.0, (0.0, 0.84, -0.04), (0.09, 0.13, 0.42, -0.25), (-0.1, 0.24, -0.5, 1.0), over=0.34, tilt=0.15, turn=-0.1, swing=(-0.6, 0.6)),
    Key(0.07, (0.0, 0.72, -0.28), (0.13, SOLE, 1.04, -0.22, 0.1), (-0.13, 0.12, 0.1, 0.8, -0.2), over=0.0, tilt=-0.1, turn=-0.4,
        square=-0.3, look=0.3, swing=(-0.4, 0.5), open=(0.5, 0.4)),
    Key(0.15, (-0.02, 0.6, -0.28), (0.16, SOLE, 1.3, -0.05, 0.15), (-0.2, 0.02, 0.62, 0.7, -0.5), over=0.18, tilt=0.02, turn=-0.7,
        square=-0.5, look=0.6, swing=(0.2, -0.3), open=(0.75, 0.8)),
    Key(0.26, (-0.02, 0.54, -0.18), (0.18, SOLE, 1.42, 0.0, 0.15), (-0.24, SOLE, 0.78, 0.6, -0.6), over=0.5, tilt=0.2, turn=-0.66,
        square=-0.45, look=0.6, swing=(0.7, -0.6), open=(0.5, 0.8)),
    Key(0.37, (0.0, 0.66, -0.1), (0.19, SOLE, 1.44, 0.0, 0.18), (-0.25, SOLE, 0.84, 0.4, -0.6), over=0.42, tilt=0.18, turn=-0.35,
        square=-0.25, look=0.3, swing=(0.5, -0.3), open=(0.3, 0.45), rest=0.1),
    Key(0.52, (0.0, 0.82, -0.07), (0.2, SOLE, 1.44, 0.0, 0.2), (-0.25, SOLE, 0.92, 0.15, -0.5), over=0.16, tilt=0.06, turn=-0.08,
        square=-0.05, look=0.05, swing=(0.15, 0.0), open=(0.1, 0.15), rest=0.6),
    Key(0.66, (0.0, 0.88, -0.07), (0.2, SOLE, 1.44, 0.0, 0.2), (-0.25, SOLE, 0.96, 0.0, -0.5), rest=1.0),
)


def pivot(last: float, far: float, deep: float) -> tuple:
    """Back the way he came, over his right shoulder: the front foot is nailed far ahead, the hips fall behind it, he
    turns low over both feet and leaves by the same foot. last: where on the ground the body stops; far: that foot over
    it; deep: the height of the hips at the bottom."""
    foot = last + far

    return (
        Key(0.0, (0.0, 0.84, -0.04), (0.09, 0.13, 0.42, -0.25), (-0.1, 0.24, -0.5, 1.0), over=0.3, tilt=0.12, turn=-0.1, swing=(-0.6, 0.6)),
        Key(0.08, (0.0, 0.74, -0.22), (0.09, SOLE, foot - 0.16, -0.18, -0.1), (-0.14, 0.14, last - 0.8, 0.9, -0.3), over=0.12,
            turn=-0.25, square=-0.15, look=-0.2, swing=(-0.3, 0.5), open=(0.4, 0.5)),
        Key(0.17, (0.0, deep + 0.05, -0.2), (0.07, SOLE, foot - 0.03, 0.0, -0.45), (-0.24, 0.03, last - 0.34, 0.5, -1.0), over=0.42,
            tilt=0.12, turn=-0.4, square=-0.3, look=-0.5, swing=(0.6, -0.3), open=(0.6, 0.8)),
        Key(0.26, (0.0, deep, -0.02), (0.06, SOLE, foot, 0.15, -1.1), (-0.2, SOLE, last - 0.4, 0.25, -1.9), over=0.62, tilt=0.22,
            turn=-0.45, square=-0.2, look=-0.6, roll=-0.1, swing=(0.8, -0.6), open=(0.6, 0.7)),
        Key(0.34, (0.0, deep + 0.06, 0.12), (0.05, SOLE, foot, 0.6, -2.2), (-0.06, 0.05, last - 0.55, 0.1, -2.7), over=0.78, tilt=0.34,
            turn=-0.1, square=0.0, look=-0.2, roll=-0.12, swing=(0.4, -0.2), open=(0.35, 0.4)),
        Key(0.41, (0.0, deep + 0.16, 0.16), (0.0, 0.06, foot - 0.06, 1.25, -2.9), (0.08, SOLE, last - 0.68, 0.0, -3.1), over=0.7,
            tilt=0.3, turn=0.15, square=0.05, swing=(-0.6, 0.7), open=(0.1, 0.1)),
        Key(0.48, (0.0, 0.8, 0.06), (-0.09, 0.3, last - 0.3, 1.3, -np.pi), (0.09, SOLE, last - 0.7, 0.15, -np.pi), over=0.55, tilt=0.22,
            swing=(-0.3, 0.3)),
    )


def turned(t: float) -> float:
    """How far (rad) the body has turned in the pivot; TURN_FROM and TURN_TO of the game."""
    return -np.pi * smooth((t - 0.15) / 0.25)


def cut(speed: float, quick: float) -> tuple:
    """Square to his right at a run: the left foot is thrown out and nailed ahead, the whole body lies over into the turn
    and that leg throws him the other way. quick: how long it takes against the run's."""
    far, off = speed / RUN, -1.0 * speed / RUN

    return (
        Key(0.0, (0.0, 0.84, -0.03), (0.12, 0.13, 0.4, -0.2), (-0.1, 0.22, -0.45, 1.0), over=0.3, tilt=0.12, roll=-0.05, swing=(-0.5, 0.5)),
        Key(0.07 * quick, (-0.06, 0.76, -0.04), (0.27, SOLE, 0.3 + 0.42 * far, -0.08, -0.25), (-0.12, 0.26, 0.1 * far, 1.0, -0.4), over=0.36,
            tilt=0.14, turn=-0.3, square=-0.15, roll=-0.3, look=-0.4, swing=(-0.5, 0.4), open=(0.5, 0.3)),
        Key(0.14 * quick, (-0.12, 0.69, 0.0), (0.28, SOLE, 0.32 + 0.42 * far, 0.15, -0.6), (-0.2, 0.26, 0.62 * far, 0.8, -1.2), over=0.44,
            tilt=0.18, turn=-0.3, square=-0.12, roll=-0.46, look=-0.3, swing=(0.4, -0.3), open=(0.75, 0.3)),
        Key(0.21 * quick, (-0.08, 0.76, 0.05), (0.28, SOLE, 0.32 + 0.42 * far, 0.8, -1.0), (-0.5 * far, 0.26, 0.86 * far, 0.3, -1.45), over=0.44,
            tilt=0.18, turn=-0.1, roll=-0.34, swing=(0.8, -0.8), open=(0.4, 0.15)),
        Key(0.28 * quick, (-0.03, 0.84, 0.03), (0.2, 0.14, 0.34 + 0.42 * far, 1.35, -1.35), (off * 1.06, 0.03, 0.88 * far, -0.12, -1.53), over=0.34,
            tilt=0.14, roll=-0.14, swing=(0.5, -0.5), open=(0.1, 0.05)),
    )


def swerved(t: float) -> float:
    """The body turns to where he is asked as PlayerController does (turn_rate)."""
    return -np.pi / 2.0 * (1.0 - 0.8 ** (t * 60.0))


# From the rest (the left foot is the one ahead): the weight falls forward, the left foot pushes, the right knee drives.
def start(over: float, pace: float, step: float) -> tuple:
    return (
        Key(0.0, (0.0, 0.88, -0.09), (0.2, SOLE, 0.23, 0.0, 0.2), (-0.25, SOLE, -0.23, 0.0, -0.5), rest=1.0),
        Key(0.08 * pace, (0.0, 0.78, 0.04), (0.18, SOLE, 0.23, 0.12, 0.15), (-0.2, 0.05, -0.2, 0.8, -0.3), over=over * 0.75, tilt=over * 0.35,
            turn=-0.12, swing=(0.5, -0.6), rest=0.15),
        Key(0.16 * pace, (0.0, 0.76, 0.12), (0.14, SOLE, 0.23, 0.5, 0.05), (-0.12, 0.24, 0.12, 1.0), over=over, tilt=over * 0.45, turn=-0.2,
            square=0.1, swing=(1.0, -1.0), open=(0.1, 0.15)),
        Key(0.24 * pace, (0.0, 0.83, 0.1), (0.11, 0.02, 0.23, 1.1), (-0.09, 0.3, step - 0.36, 0.4), over=over * 0.92, tilt=over * 0.42,
            turn=-0.1, square=0.08, swing=(0.7, -0.7)),
        Key(0.3 * pace, (0.0, 0.84, 0.04), (0.1, 0.16, 0.26, 1.4), (-0.09, 0.03, step, -0.15), over=over * 0.7, tilt=over * 0.3,
            swing=(0.5, -0.5)),
    )


# In the air the body is where the game has it (0.32 s up, 0.28 s down) and the feet are written from it. Standing: he
# stretches off his toes, gathers the knees at the top and reaches for the ground.
JUMP = (
    Key(0.0, (0.0, 0.86, -0.03), (0.16, SOLE, 0.16, 0.5, 0.15), (-0.18, SOLE, -0.16, 0.6, -0.3), over=0.3, tilt=0.12, swing=(-0.7, -0.7)),
    Key(0.05, (0.0, 0.96, 0.0), (0.13, -0.09, 0.06, 1.15), (-0.14, -0.09, -0.14, 1.2), over=0.02, swing=(0.4, 0.4), open=(0.3, 0.3)),
    Key(0.14, (0.0, 0.96, 0.02), (0.12, 0.0, 0.02, 1.2), (-0.13, -0.05, -0.24, 1.35), over=-0.08, tilt=-0.04, swing=(0.9, 0.7), open=(0.7, 0.8)),
    Key(0.3, (0.0, 0.93, 0.0), (0.13, 0.46, 0.2, 0.55, 0.1), (-0.15, 0.26, -0.22, 1.1, -0.1), over=0.3, tilt=0.12, turn=0.08,
        swing=(0.5, 0.3), open=(0.7, 0.75)),
    Key(0.44, (0.0, 0.93, 0.0), (0.15, 0.2, 0.22, 0.3, 0.1), (-0.17, 0.12, -0.18, 0.8, -0.2), over=0.24, tilt=0.08, turn=0.04,
        swing=(0.2, 0.0), open=(0.85, 0.9)),
    Key(0.6, (0.0, 0.92, -0.02), (0.17, 0.02, 0.2, 0.25, 0.15), (-0.2, 0.0, -0.17, 0.5, -0.3), over=0.16, tilt=0.05,
        swing=(-0.1, -0.2), open=(0.75, 0.8)),
)
# On the run: a hurdler's stride, the front leg thrown out and the other folded behind, down on the front foot running.
BOUND = (
    Key(0.0, (0.0, 0.93, 0.02), (0.1, 0.34, 0.22, 0.7), (-0.09, -0.05, -0.46, 1.2), over=0.2, tilt=0.1, turn=0.12, swing=(-0.7, 0.8)),
    Key(0.09, (0.0, 0.96, 0.03), (0.1, 0.54, 0.42, 0.35), (-0.09, 0.0, -0.64, 1.45), over=0.16, tilt=0.06, turn=0.22, square=-0.1,
        swing=(-1.0, 1.0), open=(0.4, 0.2)),
    Key(0.26, (0.0, 0.94, 0.0), (0.1, 0.52, 0.72, 0.05), (-0.13, 0.34, -0.5, 1.7), over=0.36, tilt=0.1, turn=0.3, square=-0.14,
        swing=(-0.9, 1.0), open=(0.85, 0.5)),
    Key(0.42, (0.0, 0.93, 0.0), (0.1, 0.26, 0.64, -0.05), (-0.13, 0.4, -0.42, 1.6), over=0.36, tilt=0.12, turn=0.12, square=-0.06,
        swing=(-0.6, 0.7), open=(0.9, 0.7)),
    Key(0.6, (0.0, 0.9, -0.03), (0.09, 0.02, 0.46, -0.12), (-0.1, 0.34, -0.36, 1.3), over=0.24, tilt=0.1, turn=-0.05,
        swing=(-0.4, 0.5), open=(0.3, 0.3)),
)
FALL = (
    Key(0.0, JUMP[-1].values[:3], (0.17, 0.02, 0.2, 0.25, 0.15), (-0.2, 0.0, -0.17, 0.5, -0.3), over=0.16, tilt=0.05, swing=(-0.1, -0.2), open=(0.75, 0.8)),
    Key(0.35, (0.0, 0.92, -0.02), (0.16, 0.12, 0.1, 0.5, 0.15), (-0.18, 0.06, -0.06, 0.4, -0.3), over=0.22, tilt=0.07, turn=0.1, swing=(0.2, -0.4), open=(0.95, 0.9)),
    Key(0.7, JUMP[-1].values[:3], (0.17, 0.02, 0.2, 0.25, 0.15), (-0.2, 0.0, -0.17, 0.5, -0.3), over=0.16, tilt=0.05, swing=(-0.1, -0.2), open=(0.75, 0.8)),
)
LAND = (
    Key(0.0, (0.0, 0.88, -0.04), (0.17, SOLE, 0.2, 0.1, 0.15), (-0.2, SOLE, -0.17, 0.45, -0.3), over=0.18, tilt=0.06, swing=(-0.1, -0.2), open=(0.75, 0.8)),
    Key(0.07, (0.0, 0.68, -0.06), (0.18, SOLE, 0.2, 0.0, 0.18), (-0.22, SOLE, -0.18, 0.5, -0.4), over=0.42, tilt=0.18, swing=(0.0, 0.0), open=(0.7, 0.75)),
    Key(0.14, (0.0, 0.6, -0.06), (0.18, SOLE, 0.2, 0.0, 0.18), (-0.22, SOLE, -0.18, 0.6, -0.4), over=0.56, tilt=0.24, turn=0.06, swing=(0.3, -0.2), open=(0.4, 0.5)),
    Key(0.24, (0.0, 0.68, -0.07), (0.18, SOLE, 0.21, 0.0, 0.18), (-0.23, SOLE, -0.2, 0.4, -0.45), over=0.42, tilt=0.18, turn=0.03, swing=(0.2, -0.1), open=(0.2, 0.25), rest=0.1),
    Key(0.38, (0.0, 0.83, -0.09), (0.2, SOLE, 0.22, 0.0, 0.2), (-0.24, SOLE, -0.22, 0.12, -0.5), over=0.14, tilt=0.05, open=(0.05, 0.08), rest=0.6),
    Key(0.5, (0.0, 0.88, -0.09), (0.2, SOLE, 0.23, 0.0, 0.2), (-0.25, SOLE, -0.23, 0.0, -0.5), rest=1.0),
)


def risen(t: float) -> float:
    """The height of a jump (rise_gravity, fall_gravity and JUMP_VELOCITY), for the previews."""
    top = 7.0 / 22.0

    return 7.0 * t - 11.0 * t * t if t < top else max(49.0 / 44.0 - 14.0 * (t - top) ** 2, 0.0)


def other_side(keys: tuple) -> tuple:
    made = []

    for key in keys:
        made.append(copy(key))
        made[-1].values = mirrored(key.values)

    return tuple(made)


# After the skid on the right foot he recomposes himself in two short steps: he rests with the left one ahead.
SKID_RIGHT = other_side(SKID[:5]) + (
    Key(0.46, (0.0, 0.76, -0.08), (0.23, SOLE, 0.88, 0.2, 0.55), (-0.23, 0.06, 1.14, 0.35, -0.35), over=0.26, tilt=0.1, turn=0.1,
        square=0.06, look=-0.08, swing=(0.0, 0.2), open=(0.25, 0.2), rest=0.2),
    Key(0.55, (0.0, 0.83, -0.06), (0.22, 0.02, 0.94, 0.35, 0.4), (-0.25, SOLE, 0.86, 0.1, -0.5), over=0.14, tilt=0.05, turn=-0.02,
        open=(0.1, 0.1), rest=0.4),
    Key(0.63, (0.0, 0.86, -0.07), (0.21, 0.06, 1.18, 0.1, 0.25), (-0.25, SOLE, 0.85, 0.04, -0.5), over=0.08, tilt=0.03, rest=0.6),
    Key(0.74, (0.0, 0.88, -0.08), (0.2, SOLE, 1.31, 0.0, 0.2), (-0.25, SOLE, 0.85, 0.0, -0.5), rest=1.0),
)


class Move:
    def __init__(self, keys: tuple, start: float = 0.0, asked: tuple = ((0.0, 0.0),), yaw=lambda t: 0.0, rise=lambda t: 0.0, right: tuple = ()):
        """right: the keys with the right foot in front, when they are not the mirror of the others."""
        self.keys, self.yaw, self.rise, self.right = keys, yaw, rise, right
        self.start = start
        self.is_brake = not any(speed for _, speed in asked) and start > 0.0
        self.seconds = max(moment[-1].at for moment in (keys, right) if moment)
        self.metres = travelled(start, asked, self.seconds)
        self.aside = np.zeros_like(self.metres)


class Cut(Move):
    def __init__(self, speed: float, quick: float) -> None:
        super().__init__(cut(speed, quick), speed, ((0.0, 0.0),), swerved)
        self.metres = travelled(speed, ((0.0, 0.0),), self.seconds, START_SECONDS)
        self.aside = -travelled(0.0, ((0.0, speed),), self.seconds)
        self.is_brake = False


MOVES = {
    "Stop": Move(STOP, RUN, right=STOP_RIGHT),
    "Skid": Move(SKID, SPRINT, right=SKID_RIGHT),
    "Pivot": Move(pivot(0.61, 0.42, 0.62), RUN, ((0.0, 0.0), (PUSHES, -RUN)), turned),
    "Pivot_Sprint": Move(pivot(1.0, 0.46, 0.54), SPRINT, ((0.0, 0.0), (PUSHES, -SPRINT)), turned),
    "Cut": Cut(RUN, 1.0),
    "Cut_Sprint": Cut(SPRINT, 0.84),
    "Start": Move(start(0.46, 1.0, 1.3), asked=((0.0, RUN),)),
    "Start_Sprint": Move(start(0.66, 0.84, 1.42), asked=((0.0, SPRINT),)),
    "Jump": Move(JUMP, rise=risen),
    "Bound": Move(BOUND, rise=risen),
    "Fall": Move(FALL),
    "Land": Move(LAND),
}

# they start from the rest, or end in it, and that one has the left foot ahead
ONE_SIDED = ("Start", "Start_Sprint", "Jump", "Fall", "Land")


class Grip:
    """The arms of a way of holding: at rest, and each one ahead and back in the run."""

    def __init__(self, libraries: dict, rig: Rig, name: str, runs: dict) -> None:
        """runs: the steps made here (hero_gait.py); two weapons and a great sword have theirs in their own library."""
        library, rest, run, self.free = GRIPS[name]
        self.has_sword, self.has_buckler = name in ("_Armed", "_Armed_Free"), name == "_Armed"
        self.reach, self.trails = TWIN_REACH.get(name, 0.0), name in TRAILING
        self.rest = rig.pose(libraries[library].clip(rest)[0], 0.0)

        if run in runs:
            self.ahead = {side: runs[run][round(ARM_AHEAD[side] / 30.0 * RATE)] for side in SIDES}
        else:
            self.ahead = {side: rig.pose(libraries[library].clip(run)[0], ARM_AHEAD[side]) for side in SIDES}


def armed(pose: Pose, grip: Grip, swing: dict, wide: dict) -> None:
    for at, side in enumerate(SIDES):
        way = 1.0 if side == "l" else -1.0
        other = "r" if side == "l" else "l"
        source = grip.ahead[side if swing[side] > 0.0 else other]
        share = min(abs(swing[side]), 1.0) * (1.0 if grip.free[at] else 0.0)

        if grip.trails and side == "r":
            source, share = grip.ahead[side], 1.0

        for name in pose.rig.children(f"clavicle_{side}"):
            index = pose.rig.at[name]
            pose.turns[index] = slerp(grip.rest.turns[index], source.turns[index], share)

        pose.touch()
        chest = times(pose.turn("spine_03"), clip_poses.back(pose.rig.rest_world[1][pose.rig.at["spine_03"]]))

        # further than the run throws them, and out to the side, seen from the chest
        for axis, angle in ((1.0, 0.0, 0.0), -0.45 * swing[side]), ((0.0, 0.0, 1.0), way * wide[side]):
            if angle and grip.free[at]:
                pose.bend(f"upperarm_{side}", carried(chest, np.array(axis)), angle * grip.free[at])


def posed(rig: Rig, grip: Grip, values: np.ndarray, gone: float, yaw: float, off: float = 0.0) -> Pose:
    side, up, ahead, over, tilt, turn, square, roll, look = values[:9]
    feet = {"l": values[9:14], "r": values[14:19]}
    rest_places, rest = rig.rest_world
    pose = grip.rest.copy()
    pose.shift(np.array((side, up, ahead)) - pose.place("pelvis"))
    pose.lay("pelvis", times(about((0, 1, 0), square), times(about((1, 0, 0), tilt), rest[rig.at["pelvis"]])))

    for bone, part in (("spine_01", 0.45), ("spine_02", 0.75), ("spine_03", 1.0), ("neck_01", 0.62), ("Head", 0.25)):
        is_head = bone in ("neck_01", "Head")
        facing = (turn * 0.6 + look * (0.5 if bone == "neck_01" else 1.0) * 0.8) if is_head else square + (turn - square) * part
        lean = times(about((1, 0, 0), over * part + tilt * (1.0 - part) * 0.4), about((0, 0, 1), -roll * part))
        pose.lay(bone, times(times(about((0, 1, 0), facing), lean), rest[rig.at[bone]]))

    away = about((0, 1, 0), -yaw)

    for name, (aside, high, far, heel, out) in feet.items():
        ball, foot = rig.at[f"ball_{name}"], rig.at[f"foot_{name}"]
        stands = times(about((0, 1, 0), out - yaw), about((1, 0, 0), heel))
        spot = carried(away, np.array((aside - off, high, far - gone)))
        ankle = spot + carried(stands, rest_places[foot] - rest_places[ball])
        pose.foot(name, ankle, times(stands, rest[foot]))
        # on the floor the toes stay flat under a heel that rises; in the air they hang with the foot
        flat = 1.0 - smooth((high - 0.02) / 0.1)
        level = times(about((0, 1, 0), out - yaw), rest[ball])
        pose.lay(f"ball_{name}", slerp(times(stands, rest[ball]), level, flat if heel > 0.0 else 0.0))

    armed(pose, grip, dict(zip(SIDES, values[19:21])), dict(zip(SIDES, values[21:23])))

    # the sword of the rest lies along the thigh, that here is lifted
    if grip.has_sword:
        pose.bend("hand_r", (0.0, 1.0, 0.0), -BLADE_OUT)

    return pose.mixed(grip.rest, smooth(values[23]))


def lifted(rig: Rig, grip: Grip, keys: tuple, pose: Pose, t: float) -> Pose:
    """The sword arm where LIFTED has it at that second of a move that ends at rest."""
    if keys[-1].values[23] < 1.0:
        return pose

    values = through(keys, t)
    values[23] = 0.0
    arms = ((0.0, arm_of(posed(rig, grip, values, 0.0, 0.0))), (0.5, LIFTED), (1.0, arm_of(grip.rest)))
    share = smooth((t - keys[-1].at) / LIFT_SECONDS + 1.0)
    where, elbow, blade = along_keys(arms, share)

    return laid_over(held(pose, "r", pose.place("upperarm_r") + where, elbow, blade), smooth(2.0 * share - 1.0))


def arm_of(pose: Pose) -> tuple:
    """The sword arm of that pose as LIFTED tells it."""
    shoulder, elbow, hand = (pose.place(f"{bone}_r") for bone in ("upperarm", "lowerarm", "hand"))

    return hand - shoulder, elbow - shoulder, blade_of(pose, "r")[1]


def built(rig: Rig, grip: Grip, move: Move, is_mirrored: bool) -> list:
    poses = []

    keys = move.right if is_mirrored and move.right else move.keys

    for index in range(round(keys[-1].at * RATE) + 1):
        values = through(keys, index / RATE)
        yaw = move.yaw(index / RATE)
        values, yaw = (mirrored(values), -yaw) if is_mirrored and not move.right else (values, yaw)
        off = move.aside[index] * (-1.0 if is_mirrored else 1.0)
        poses.append(posed(rig, grip, values, move.metres[index], yaw, off))

    poses = settled(rig, grip, move, keys, poses) if move.is_brake else poses

    if grip.reach > 0.0 and not any(move is MOVES[name] for name in IN_THE_AIR):
        return [over_the_floor(pose, grip.reach) for pose in poses]

    if grip.trails:
        return [over_the_sword(lifted(rig, grip, keys, pose, index / RATE)) for index, pose in enumerate(poses)]

    if not grip.has_buckler:
        return poses

    return over_the_knees(poses, False, [1.0 - smooth(through(keys, index / RATE)[23]) for index in range(len(poses))])


def settled(rig: Rig, grip: Grip, move: Move, keys: tuple, poses: list) -> list:
    """The head of a brake never swings back (the owner): it goes on from where the run has it, over his feet, to where it
    rests, as the body stops. The chest and the hips share what is missing."""
    metres = move.metres[: len(poses)] / move.metres[len(poses) - 1]
    rests = poses[-1].place("Head")[2] + move.metres[len(poses) - 1]
    wanted = HEAD_AHEAD[move.start] + (rests - HEAD_AHEAD[move.start]) * metres
    made = []

    for index, pose in enumerate(poses):
        values = through(keys, index / RATE)

        # already nearly at rest, there is nothing to share
        for _ in range(4 if values[23] < 0.85 else 0):
            missing = float(np.clip(wanted[index] - move.metres[index] - pose.place("Head")[2], -0.3, 0.3))
            # about 0.6 m from the hips to the head
            values[3] += missing * 0.7 / 0.6
            values[2] += missing * 0.3
            pose = posed(rig, grip, values, move.metres[index], 0.0)

        made.append(pose)

    return made


def main() -> None:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else CLIPS / "hero_moves.glb"
    libraries = {name: Glb(CLIPS / f"{name}.glb") for name in ("ual1", "melee", "twin", "great_steps")}
    # the same skeleton, in a file with nothing but it: ual1 brings a mesh along
    rig = Rig(Glb(CLIPS / "boss_knight.glb"))
    runs = steps(libraries, rig)
    clips = {}

    for suffix in GRIPS:
        grip = Grip(libraries, rig, suffix, runs)

        for name, move in MOVES.items():
            for foot in ("L",) if name in ONE_SIDED else ("L", "R"):
                side = "" if name in ONE_SIDED else f"_{foot}"
                name_of = f"{name}{side}{suffix}{'_Loop' if name == 'Fall' else ''}"
                clips[name_of] = built(rig, grip, move, foot == "R")

    clips |= runs
    write(out, rig, clips, RATE)
    print(out, len(clips), "clips", f"{out.stat().st_size / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
