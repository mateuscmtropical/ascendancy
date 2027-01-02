"""One more string of blows of the forsworn knight, after the fighter with the great sword in the film the owner sent
(2027-01-02: "acho que pode adicionar aquele combo do vídeo como mais um combo do Aldric"), from its 5.9 to its 14 s: the
blade wheeled round him in one hand and let fall from the shoulder, a sweep on one knee, one from over the head and one ripped
up; the blade on the shoulder, and off it into a turn; a leap with his body lying in the air and the blade going over it, up
again from the floor and the same the other way; the blade whirled over his head and all round him, on the shoulder once more
while it kindles, and both hands down with it. Only the way of moving is taken from there.

Made with what makes his other blows (tools_src/knight_greatsword.py), in three clips that run into each other
(features/floor/knight_waltz_moves.gd): waltz_reel, waltz_leap and waltz_fall.

Usage: python tools_src/knight_waltz.py [out.glb] [clip,clip,...]   (default art/animations/knight_waltz.glb, all)
Prints what the clips measure, as knight_greatsword.py.
"""

import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np

import knight_greatsword as great
from clip_poses import RATE, Pose, write
from knight_blows import BLADE, BLOWS, CLEAR, GUARD_HIPS, GUARD_LEFT, GUARD_RIGHT, OWN, SLAM, SLAM_CHEST, SLAM_CLEAR, SLAM_HIPS, TURN, Blow, Shape, at
from knight_storm import FALLS_HILT, RESTS, round_him
from sword_flow import CLIPS, FPS, HEAVY, Sources, edged, measured, smooth

# how much bigger than these clips he is: the metres of knight_waltz_moves.gd are the ones of the hall
SIZE = 1.35
# how high (m) a foot goes in a step
LIFT = 0.1

# The blade on his shoulder, as he stands with it there (tools_src/great_steps.py has it on the hero's), and lower, about to go.
SHOULDERED = Shape((-0.02, 0.8, -0.04), -0.55, (-0.75, 0.02, -0.05), (-0.17, 1.41, 0.19), (-0.5, -0.8, 0.2), (-0.25, -0.12, -0.96), (0.42, 0.9, 0.12))
WOUND = Shape((-0.04, 0.64, -0.08), -0.8, (-1.05, 0.12, -0.05), (-0.2, 1.235, 0.08), (-0.5, -0.8, 0.0), (-0.26, -0.1, -0.96), (0.3, 0.9, 0.34))
# The blade out at the end of his right arm, a little after the chest that takes it round; before him, low, as it cuts; and round at his left.
TRAILS = Shape((0.0, 0.5, 0.0), -0.45, (-0.7, 0.35, 0.05), (-0.62, 0.84, 0.04), (-0.4, 0.5, -0.8), (-0.95, -0.14, -0.2), (0.54, 1.0, 0.24))
MOWS = Shape((0.0, 0.43, 0.06), 0.1, (0.15, 0.46, 0.0), (-0.24, 0.66, 0.66), (-0.7, 0.0, 0.1), (0.02, -0.2, 0.98), (0.6, 0.88, 0.05))
ROUND = Shape((0.05, 0.43, 0.08), 0.8, (1.3, 0.44, 0.0), (0.42, 0.66, 0.3), (-0.4, 0.0, 0.7), (0.96, -0.18, -0.16), (0.34, 0.94, -0.46))
# Over his head in one hand; and ripped up from the right, before him and as high as it goes.
RAISED = Shape((0.02, 0.84, 0.02), 0.3, (0.4, -0.08, 0.0), (0.06, 1.74, 0.28), (-0.8, 0.2, 0.3), (0.3, 0.92, -0.1), (0.52, 1.12, 0.1))
TIPPED = Shape((0.0, 0.86, 0.0), -0.1, (-0.25, -0.16, 0.0), (-0.16, 1.78, 0.16), (-0.9, 0.2, 0.0), (-0.16, 0.82, -0.54), (0.5, 1.2, 0.24))
DRAGS = Shape((-0.06, 0.47, -0.1), -0.9, (-1.2, 0.36, 0.0), (-0.54, 0.64, -0.06), (-0.6, 0.3, -0.7), (-0.42, -0.34, -0.84), (0.34, 0.9, 0.4))
RIPS = Shape((0.0, 0.68, 0.1), 0.1, (0.05, 0.12, 0.0), (-0.1, 0.98, 0.7), (-0.7, 0.0, 0.0), (0.06, -0.04, 1.0), (0.52, 1.0, 0.0))
SOARS = Shape((0.02, 0.9, 0.08), 0.45, (0.65, -0.2, 0.0), (0.12, 1.66, 0.42), (-0.8, 0.0, 0.3), (0.36, 0.9, 0.24), (0.5, 1.1, -0.24))
# In the air: the right arm out and the blade in line with it, a little toward his head, the other one against it.
FLUNG = Shape((0.0, 0.9, 0.0), 0.0, (-0.1, 0.0, 0.0), (-0.64, 1.36, 0.1), (-0.3, -0.3, -0.9), (-0.8, 0.56, 0.2), (0.62, 1.3, -0.12))

SHAPES = {
    "reel": (
        # the wheel: up, over before him, down by his right and back under his arm, and the hand goes up with it to the shoulder
        Shape((0.0, 0.84, -0.03), -0.3, (-0.4, -0.04, 0.0), (-0.48, 1.44, 0.06), (-0.7, -0.3, -0.4), (-0.3, 0.86, -0.42), (0.5, 1.0, 0.16)),
        Shape((0.0, 0.84, 0.0), -0.1, (0.05, 0.06, 0.0), (-0.24, 1.56, 0.44), (-0.8, -0.2, 0.1), (0.42, 0.42, 0.8), (0.54, 1.08, -0.04)),
        Shape((0.0, 0.76, 0.02), 0.0, (0.1, 0.24, 0.05), (-0.34, 1.2, 0.54), (-0.8, -0.2, -0.1), (0.0, -0.56, 0.83), (0.54, 1.02, -0.1)),
        Shape((-0.02, 0.74, -0.02), -0.3, (-0.4, 0.16, 0.06), (-0.56, 1.08, 0.12), (-0.7, 0.0, -0.6), (-0.4, -0.66, -0.64), (0.5, 1.0, 0.2)),
        Shape((-0.04, 0.84, -0.08), -0.62, (-0.9, -0.06, 0.0), (-0.34, 1.52, 0.1), (-0.8, 0.0, -0.2), (-0.34, -0.2, -0.92), (0.36, 1.1, 0.36)),
        # let fall from there across him, and he folds over it with his back to the prey
        Shape((0.0, 0.66, 0.08), 0.0, (0.1, 0.26, 0.0), (-0.16, 1.44, 0.56), (-0.8, 0.0, 0.1), (-0.02, 0.6, 0.8), (0.54, 1.06, 0.0)),
        Shape((0.02, 0.5, 0.12), 0.45, (0.65, 0.5, 0.0), (0.06, 0.86, 0.72), (-0.7, -0.2, 0.1), (0.24, -0.22, 0.95), (0.5, 0.96, -0.26)),
        Shape((0.05, 0.44, 0.1), 1.0, (1.5, 0.6, 0.0), (0.42, 0.62, 0.3), (-0.4, 0.0, 0.7), (0.9, -0.28, -0.3), (0.26, 0.94, -0.48)),
        # down on a knee he goes round under it, and it comes after him along the floor
        Shape((0.02, 0.43, 0.02), 0.3, (0.3, 0.52, 0.0), (0.0, 0.6, 0.58), (-0.6, 0.0, 0.4), (0.62, -0.2, 0.76), (0.56, 0.86, -0.1)),
        TRAILS, MOWS, ROUND, RAISED, TIPPED,
        # down from there and out at his right
        Shape((0.0, 0.56, 0.08), 0.0, (0.05, 0.36, 0.0), (-0.2, 1.0, 0.7), (-0.8, -0.1, 0.0), (-0.12, 0.06, 0.99), (0.56, 1.0, 0.0)),
        DRAGS, RIPS, SOARS,
        Shape((0.0, 0.88, 0.0), -0.1, (-0.2, -0.1, 0.0), (-0.16, 1.72, 0.22), (-0.8, 0.0, 0.1), (-0.2, 0.66, -0.72), (0.5, 1.12, 0.06)),
        SHOULDERED,
    ),
    "leap": (
        SHOULDERED, WOUND, TRAILS, MOWS, ROUND, RAISED,
        Shape((-0.02, 0.62, -0.06), -0.4, (-0.6, 0.1, 0.0), (-0.5, 1.4, 0.0), (-0.8, 0.2, -0.4), (-0.74, 0.3, -0.6), (0.44, 1.06, 0.34)),
        FLUNG,
        # down over the front foot, a hand to the floor
        Shape((-0.02, 0.43, 0.04), -0.35, (-0.6, 0.66, 0.0), (-0.5, 0.64, 0.4), (-0.7, 0.3, -0.2), (-0.76, -0.3, 0.5), (0.34, 0.3, 0.42)),
        DRAGS, RIPS, SOARS, FLUNG, TRAILS, MOWS, ROUND,
    ),
    "fall": (
        ROUND,
        # level over his head, all the way round
        Shape((0.02, 0.74, 0.02), 0.3, (0.5, 0.0, 0.0), (0.1, 1.68, 0.26), (-0.8, 0.1, 0.4), (0.72, 0.34, -0.6), (0.5, 1.06, -0.1)),
        Shape((0.0, 0.8, 0.0), -0.1, (-0.2, -0.06, 0.0), (-0.2, 1.72, 0.1), (-0.9, 0.1, 0.0), (-0.46, 0.34, -0.82), (0.52, 1.1, 0.1)),
        TRAILS, MOWS, ROUND, RAISED, TIPPED, WOUND,
        Shape((-0.04, 0.5, -0.1), -0.7, (-0.95, 0.24, -0.05), (-0.2, 1.07, 0.1), (-0.5, -0.8, 0.0), (-0.26, -0.06, -0.96), (0.34, 0.74, 0.34)),
        # off the ground with the blade upright over his head, both hands on it, and back over it
        Shape((0.0, 0.92, 0.0), -0.3, (-0.45, -0.1, 0.0), (-0.3, 1.6, 0.16), (-0.9, 0.1, -0.1), (-0.14, 0.7, -0.7), (0.24, 1.5, 0.26)),
        Shape((0.0, 0.93, -0.04), -0.2, (-0.25, -0.2, 0.0), (-0.1, 1.84, 0.08), (-0.8, 0.1, 0.3), (0.0, 0.99, -0.12), (0.06, 1.78, 0.06)),
        Shape((0.0, 0.93, -0.06), -0.25, (-0.3, -0.24, 0.0), (0.06, 1.74, 0.06), (-0.8, 0.1, 0.3), (0.0, 0.52, -0.85), (0.1, 1.7, 0.06)),
        # and out of the floor at once, flung up at his side as he stands to his full height
        Shape((0.02, 0.62, 0.1), 0.05, (-0.1, 0.3, 0.0), (-0.34, 0.86, 0.5), (-0.8, 0.1, -0.1), (-0.42, -0.34, 0.84), (0.5, 0.96, 0.1)),
        Shape((-0.02, 0.87, 0.0), -0.3, (-0.5, -0.1, 0.0), (-0.62, 1.32, 0.16), (-0.7, -0.1, -0.5), (-0.66, 0.74, 0.1), (0.5, 1.02, 0.2)),
    ),
}

# When each cut lands, in frames.
LET_FALL, KNELT, SWEPT, RIPPED = 20, 34, 46, 57
SPUN, OVER, AGAIN, UNDER = 18, 41, 54, 69
WHIRLED, SLAMMED = 15, 58
# How far (m of the hall) he goes, and between which frames: the steps of knight_waltz_moves.gd.
GOES = {
    "waltz_reel": ((14, LET_FALL, 2.6), (28, KNELT, 1.0), (42, SWEPT, 0.8), (53, RIPPED, 0.8)),
    "waltz_leap": ((12, SPUN, 2.0), (31, OVER, 2.4), (51, AGAIN, 0.6), (58, UNDER, 2.0)),
    "waltz_fall": ((10, WHIRLED, 1.0), (42, SLAMMED, 6.0)),
}
# In the air: a leg stretched behind him and the other one bent under.
STREAMS, BENDS = (0.15, 0.34, -0.66, 0.1, 1.3), (-0.13, 0.36, 0.04, -0.1, 0.9)


def gone(clip: str, frame: float) -> float:
    """How far he has gone by then, in the metres of the clip."""
    return sum(np.clip((frame - start) / (end - start), 0.0, 1.0) * metres for start, end, metres in GOES[clip]) / SIZE


def feet(clip: str, spin: tuple, *plan: tuple) -> tuple:
    """The keys of a foot. plan: (lands, leaves, foot), where it stands between those frames, or (frame, foot), where it is in the air; the
    foot as he has it there, whichever way he has turned. Where it stands it stays on the floor while he goes on."""
    turned, keys = smooth(spin), []

    for index, step in enumerate(plan):
        if len(step) == 2:
            keys.append((float(step[0]), round_him(step[1], float(turned(step[0])))))

            continue

        lands, leaves, foot = step
        stands = np.array(round_him(foot, float(turned(lands))))

        for frame in np.unique([lands, *np.arange(np.ceil(lands) + 1.0, leaves - 0.5, 1.0), leaves]):
            keys.append((float(frame), tuple(stands - (0.0, 0.0, gone(clip, frame) - gone(clip, lands), 0.0, 0.0))))

        after = plan[index + 1] if index + 1 < len(plan) else ()

        if len(after) == 3 and after[0] > leaves:
            there = np.array(round_him(after[2], float(turned(after[0]))))
            middle = (np.array(keys[-1][1]) + there) / 2.0
            keys.append(((leaves + after[0]) / 2.0, tuple(middle + (0.0, LIFT, 0.0, 0.0, 0.3))))

    return tuple(keys)


def hips_of(name: str, *keys: tuple) -> tuple:
    """The keys of the hips: (frame, which shape) has them as that shape does."""
    return tuple((key[0], SHAPES[name][key[1]].hips, SHAPES[name][key[1]].turn) if len(key) == 2 else key for key in keys)


def waltz(clip: str, length: float, strikes: tuple, stops: float, parts: tuple, hips: tuple, left: tuple, right: tuple, spin: tuple, **more) -> Blow:
    return Blow(length, strikes, stops, 0, 0, parts, hips, feet(clip, spin, *left), feet(clip, spin, *right), spin=tuple((frame, (turn,)) for frame, turn in spin), **more)


REEL = ((0, 0), (4, 0), (7.5, 1), (10, 2), (12.3, 3), (15.6, 4), (18, 5), (LET_FALL, 6), (23.5, 7), (28, 8), (31, 9), (KNELT, 10), (37, 11), (40.5, 12), (43, 13), (SWEPT, 14), (49.5, 15), (53, 15.15), (RIPPED, 16), (60, 17), (64.5, 18), (69, 19), (72, 19))
LEAP = ((0, 0), (5, 1), (8, 1.1), (14, 2), (SPUN, 3), (21, 4), (25.5, 5), (29.5, 6), (33, 7), (42, 7), (46, 8), (49.5, 9), (51, 9.1), (AGAIN, 10), (57.5, 11), (61, 12), (65, 12), (67, 13), (UNDER, 14), (72.5, 15), (78, 15.02))
FALL = ((0, 0), (4, 1), (7.5, 2), (11.5, 3), (WHIRLED, 4), (18, 5), (21.5, 6), (24, 7), (27.5, 8), (36, 8.3), (40, 9), (43.5, 10), (46, 11), (48.5, 12))

ROUNDS = {
    "waltz_reel": ((0, 0.0), (22, 0.0), (25, 1.1), (28, 2.7), (31, 4.7), (KNELT, 5.95), (36.5, TURN), (72, TURN)),
    "waltz_leap": ((0, 0.0), (7, 0.0), (10, 1.3), (14, 4.4), (SPUN, 6.05), (20.5, TURN), (31, TURN), (34, TURN - 1.3), (38, TURN - 3.7), (OVER, TURN - 5.2), (44.5, 0.0), (57, 0.0), (60, 1.3), (64, 4.0), (67, 5.5), (UNDER, 6.1), (71, TURN), (78, TURN)),
    "waltz_fall": ((0, 0.0), (6, 0.0), (9, 1.7), (12, 4.3), (WHIRLED, 6.0), (17, TURN), (88, TURN)),
}
WALTZ = {
    "waltz_reel": waltz(
        "waltz_reel", 72, (LET_FALL, KNELT, SWEPT, RIPPED), 69, (("reel", REEL),),
        hips_of("reel", (0, *GUARD_HIPS), (4, 0), (7.5, 1), (10, 2), (12.3, 3), (15.6, 4), (18, 5), (LET_FALL, 6), (23.5, 7), (28, 8), (31, 9), (KNELT, 10), (37, 11), (40.5, 12), (43, 13), (SWEPT, 14), (49.5, 15), (53, 15), (RIPPED, 16), (60, 17), (64.5, 18), (69, 19), (72, 19)),
        ((0, 15.5, GUARD_LEFT), (19.5, 25, (0.26, 0, 0.1, 0.9, 0.4)), (28.5, 37, (0.22, 0, 0.34, 0.5, 0.0)), (40, 43.5, (0.2, 0, 0.1, 0.4, 0.1)), (46.5, 58, (0.25, 0, -0.16, 0.6, 0.3)), (62.5, 72, (0.24, 0, 0.3, 0.1, 0.0))),
        ((0, 4, GUARD_RIGHT), (7, 13, (-0.24, 0, -0.3, -0.7, 0.1)), (18.5, 26, (-0.2, 0, 0.56, -0.1, 0.0)), (30, 38, (-0.2, 0, -0.38, -0.4, 1.0)), (41.5, 50, (-0.24, 0, 0.0, -0.5, 0.1)), (55, 66, (-0.2, 0, 0.44, -0.1, 0.0)), (69, 72, (-0.24, 0, -0.34, -1.0, 0.0))),
        ROUNDS["waltz_reel"], comes=("sword", 5.0), goes=(),
        looks=((0, (1,)), (22, (1,)), (24.5, (0,)), (30, (0,)), (KNELT, (1,)), (72, (1,))),
    ),
    "waltz_leap": waltz(
        "waltz_leap", 80, (SPUN, OVER, AGAIN, UNDER), 77, (("leap", LEAP),),
        hips_of("leap", (0, 0), (5, 1), (8, 1), (14, 2), (SPUN, 3), (21, 4), (25.5, 5), (29.5, 6), (33, (0.0, 0.88, 0.0), 0.0), (42, (0.0, 0.84, 0.0), 0.0), (46, 8), (49.5, 9), (51, 9), (AGAIN, 10), (57.5, 11), (61, (0.0, 0.9, 0.0), 0.0), (65, (0.0, 0.8, 0.0), 0.0), (67, 13), (UNDER, 14), (72.5, 15), (78, 15)),
        ((0, 8, (0.24, 0, 0.3, 0.1, 0.0)), (12, 15, (0.24, 0, 0.0, 0.5, 0.3)), (19, 27, (0.27, 0, -0.1, 0.8, 0.4)), (29, 31, (0.22, 0, 0.3, 0.2, 0.2)), (34.5, STREAMS), (38, STREAMS), (41.5, (0.18, 0.3, -0.2, 0.2, 0.9)), (45, 55, (0.24, 0, -0.1, 0.5, 0.5)), (60, STREAMS), (64.5, STREAMS), (67, (0.2, 0.1, -0.1, 0.4, 0.6)), (68.5, 78, (0.27, 0, -0.2, 0.7, 0.5))),
        ((0, 6, (-0.24, 0, -0.34, -1.0, 0.0)), (9.5, 12, (-0.2, 0, 0.1, -0.2, 0.3)), (17, 26, (-0.22, 0, 0.5, -0.2, 0.0)), (28, 32, (-0.22, 0, -0.1, -0.6, 0.2)), (35, BENDS), (39, BENDS), (41.5, (-0.17, 0.2, 0.24, -0.1, 0.3)), (44, 56.5, (-0.22, 0, 0.46, -0.2, 0.0)), (60.5, BENDS), (64.5, BENDS), (66.5, (-0.18, 0.1, 0.3, -0.1, 0.3)), (68, 78, (-0.22, 0, 0.5, -0.2, 0.0))),
        ROUNDS["waltz_leap"], comes=(), goes=(),
        looks=((0, (1,)), (8, (1,)), (10.5, (0,)), (14, (0,)), (SPUN, (1,)), (30, (1,)), (33, (0,)), (43, (0,)), (46, (1,)), (57, (1,)), (60, (0,)), (66, (0,)), (UNDER, (1,)), (78, (1,))),
        flip=((0, (0,)), (31, (0,)), (35.5, (1.2,)), (38.5, (1.25,)), (44.5, (0,)), (57.5, (0,)), (61.5, (1.2,)), (63.5, (1.2,)), (67.5, (0,)), (78, (0,))),
    ),
    "waltz_fall": waltz(
        "waltz_fall", 88, (WHIRLED, SLAMMED), 66, (("fall", FALL), (HEAVY, (*at(SLAMMED, SLAM), (65, 85))), ("fall", ((68.5, 13), (74, 14), (80, 14)))),
        hips_of("fall", (0, 0), (4, 1), (7.5, 2), (11.5, 3), (WHIRLED, 4), (18, 5), (21.5, 6), (24, 7), (27.5, 8), (36, 8), (40, 9), (43.5, 10), (46, 11), (51, 12), *at(SLAMMED, SLAM_HIPS)[1:], (SLAMMED + 2.5, (0.03, 0.33, 0.2), 0.47), (64.5, (0.03, 0.36, 0.19), 0.45), (68.5, 13), (74, 14), (88, *GUARD_HIPS)),
        ((0, 4, (0.27, 0, -0.2, 0.7, 0.5)), (7, 12, (0.22, 0, 0.1, 0.3, 0.3)), (16, 24, (0.27, 0, -0.1, 0.8, 0.4)), (27, 41.5, (0.26, 0, 0.38, 0.1, 0.0)), (45, (0.16, 0.4, 0.26, 0.1, 0.5)), (51, (0.16, 0.44, 0.2, 0.1, 0.8)), (54.5, (0.2, 0.24, -0.4, 0.5, 1.0)), (57.7, 65.5, (0.26, 0, -0.56, 0.65, 0.9)), (70.5, 88, GUARD_LEFT)),
        ((0, 6, (-0.22, 0, 0.5, -0.2, 0.0)), (9, 11, (-0.2, 0, 0.1, -0.2, 0.3)), (14, 22, (-0.22, 0, 0.44, -0.2, 0.0)), (26, 42, (-0.26, 0, -0.4, -1.0, 0.0)), (45.5, (-0.15, 0.2, -0.24, -0.1, 1.2)), (51, (-0.14, 0.3, -0.16, 0.0, 1.0)), (54.5, (-0.19, 0.24, 0.44, -0.1, 0.1)), (57.4, 72, (-0.21, 0, 0.6, -0.15, 0)), (77, 88, GUARD_RIGHT)),
        ROUNDS["waltz_fall"],
        chest=((0, (0, 0, 0)), (50, (0, 0, 0)), *at(SLAMMED, SLAM_CHEST), (64, (0, 0.25, 0)), (68.5, (0, 0, 0)), (88, (0, 0, 0))),
        hilt=((0, (0,) * 6), (50, (0,) * 6), *at(SLAMMED, FALLS_HILT), (64, RESTS), (68.5, (0,) * 6), (88, (0,) * 6)),
        both=((0, (0,)), (42, (0,)), (46, (1,)), (65, (1,)), (69, (0,)), (88, (0,))), square=(1.25, 0.55),
        clear=((0, (CLEAR,)), *at(SLAMMED, SLAM_CLEAR), (64, (-0.05,)), (69, (0.03,)), (88, (CLEAR,))),
        looks=((0, (1,)), (6, (1,)), (8.5, (0,)), (12, (0,)), (WHIRLED, (1,)), (88, (1,))),
        comes=(), goes=("sword", 14.0),
    ),
}
OWN |= SHAPES
BLOWS |= WALTZ


def made(name: str) -> tuple:
    """One of them, with an edge of the blade ahead in each cut of one hand as it is seen: in the air he has been turned since."""
    poses = great.made(great.with_own(Sources()), WALTZ[name])

    for strike in WALTZ[name].strikes:
        if strike != SLAMMED:
            edged(poses, strike, great.OFF)

    return name, great.kept(poses)


def main() -> None:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else CLIPS / "knight_waltz.glb"
    names = sys.argv[2].split(",") if len(sys.argv) > 2 else list(WALTZ)
    sources = Sources()

    with Pool(2) as pool:
        clips = {name: [Pose(sources.rig, *pose) for pose in poses] for name, poses in pool.map(made, names, 1)}

    for name, poses in clips.items():
        for index, strike in enumerate(WALTZ[name].strikes):
            measured(f"{name} {index + 1}", poses, strike, WALTZ[name].stops, BLADE)

    write(out, sources.rig, {name: poses[::2] for name, poses in clips.items()}, RATE / 2.0)
    print(f"{out} {out.stat().st_size / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
