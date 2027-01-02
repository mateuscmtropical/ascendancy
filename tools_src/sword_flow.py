"""The three combos of the one-handed sword (features/combat/fighter_moves.gd, CUT_ROUTES) and its blows outside them (on
the run, out of a dodge and held), made out of the sword clips of hand animators (Quaternius, CC0: art/animations/ual1.glb
and ual2.glb), as the forsworn knight's daggers are. They have what the reference asks for and poses set by hand lack: the
hips go first and the chest after them, he sinks into a wide lunge, the free arm is flung out against the blade, and the end
of each cut is held.

What is ours: when each cut comes (features/combat/move_times.gd says it: the fight does not change), each one starting
where the one before is held, the body of the hero (longer legs than theirs), his eyes on the enemy, the feet of two cuts,
the low sweep, the thrust, the run into the running cut, the buckler at the chest and the second weapon at the ribs.

Usage: python tools_src/sword_flow.py [out.glb]   (default art/animations/sword_flow.glb)
Prints what the clips measure (points under the ground, blade through the body, how far each cut turns).
"""

import sys
from pathlib import Path

import numpy as np

import two_hands
from clip_poses import RATE, SIDES, Pose, Rig, about, back, between, carried, ease, slerp, times, unit, write
from clip_sheet import ROOT, Glb

CLIPS = ROOT / "art/animations"
FPS = 30.0
REGULAR, HEAVY, DASH, SINGLE = "Sword_Regular_Combo", "Sword_Heavy_Combo", "Sword_Dash", "Sword_Attack"
LIBRARY = {REGULAR: "ual2", HEAVY: "ual2", DASH: "ual2", SINGLE: "ual1"}
TRUNK = ("spine_01", "spine_02", "spine_03")
# the hold with both hands on the hilt has cuts of its own, so the names of its clips do not say it
BOTH = "_2H"
# (the guard with a second weapon is of tools_src/dual_steps.py)
GUARDS = {"": "melee/Sword_Idle_Loop", "_Free": "melee/Sword_Idle_Free_Loop", "_Dual": "twin/Guard_Loop", BOTH: "melee/Sword_Idle_2H_Loop"}
# metres from the grip to the point (the short sword, and the longest one that hangs on the back, features/player/back_poses.gd)
# and how far (m) at least the point stays over the ground: he leans to a side in the game (StrikeShape)
LENGTHS = {"": (0.7, 0.08), "_Long": (1.415, 0.2)}
# the same for the longest sword that hangs on the belt: it goes by the clips of the short one
ON_THE_BELT = (0.97, 0.03)
# keys in a second of the file: the engine reads it at the same 60
FILE_RATE = 60.0
# the game holds every body this much (m) higher, for the clips of the pack (CharacterModel.SOLE_LIFT): here he comes down by it
SOLE_LIFT = 0.05

# Each cut, in frames (30 a second): when it lands, when the next may start and how long it is (MoveTimes); how long it
# takes to leave the pose of the cut before; and which frame of which clip is seen at each of its own.
CUTS = {
    "Slash_Diagonal": (8.1, 18, 27, 3.5, SINGLE, ((0, 6), (3, 8.7), (5.4, 10.2), (6.6, 11.4), (8.1, 12.9), (9.6, 14.3), (11.2, 15.5), (13.5, 17), (18, 20), (27, 23))),
    "Slash_Horizontal": (6.9, 17, 26, 3.5, REGULAR, ((0, 17), (3, 18.6), (4.7, 19.8), (5.6, 20.7), (6.9, 21.7), (8.3, 22.8), (9.8, 24), (12.5, 26), (17, 29), (26, 31))),
    "Slash_Rising": (12, 22, 32, 4.5, REGULAR, ((0, 2.4), (4, 3.8), (8, 5.2), (10.4, 6.2), (12, 7.55), (13.2, 8.7), (14.6, 9.6), (17, 10.2), (22, 11), (32, 12))),
    "Chop_High": (10, 25, 36, 4.5, HEAVY, ((0, 74.6), (4, 75.3), (6.6, 76.1), (8.5, 77.3), (10, 78.72), (11, 79.6), (12.5, 80.6), (15, 82), (25, 90), (36, 94))),
    "Backhand_Fall": (8, 18, 27, 5.5, DASH, ((0, 3.2), (2.2, 4.2), (4.0, 5.6), (6.1, 8.2), (8, 9.8), (9.5, 11), (11.2, 12.3), (13.5, 13.5), (18, 16), (27, 18))),
    "Low_Sweep": (9, 20, 31, 4, HEAVY, ((0, 9.6), (4, 10.4), (5.7, 11.2), (6.7, 12.3), (7.8, 13.6), (9, 14.7), (10.2, 15.6), (12, 16.4), (15, 17), (20, 18), (31, 19))),
    "Turning_Cut": (13, 24, 34, 3.5, REGULAR, ((0, 35.6), (3, 38.0), (6, 40.6), (9, 43.6), (11, 45), (12.2, 46.1), (13, 46.95), (14.1, 47.9), (15.5, 49), (18.5, 51), (24, 55), (34, 58))),
    "Snap_Down": (6.5, 12, 22, 3.5, SINGLE, ((0, 8), (2.6, 9.4), (4.2, 10.9), (5.4, 12), (6.5, 12.9), (7.6, 14), (9, 14.9), (12, 16), (22, 18))),
    "Snap_Up": (6, 12, 22, 2.5, HEAVY, ((0, 30), (2.5, 31.4), (4.4, 32.9), (6, 34.15), (7.2, 35.2), (8.6, 36.1), (12, 37.2), (22, 38))),
    "Round_Cut": (10, 21, 32, 4, HEAVY, ((0, 9), (4.4, 10.3), (6.5, 11.2), (7.6, 12.3), (8.8, 13.6), (10, 14.7), (11.2, 15.6), (13, 16.4), (16, 17), (21, 18), (32, 19))),
    "Falling_Backhand": (11, 26, 37, 4, HEAVY, ((0, 47), (4, 49.4), (7, 51.3), (9.2, 52.6), (11, 53.85), (12, 54.7), (13.2, 55.05), (15, 55.25), (18, 55.4), (26, 55.6), (37, 55.7))),
    # outside the combos: he runs into the first, rises out of a crouch in the second and holds the third at his left hip
    "Run_Slash": (12, 27, 38, 0, REGULAR, ((0, 44.6), (6.5, 44.9), (9, 45.4), (10.8, 46.1), (12, 46.95), (13.2, 47.9), (14.8, 49), (18, 51), (27, 55), (38, 58))),
    "Roll_Slash": (8, 19, 30, 0, REGULAR, ((0, 3.8), (3.4, 5), (6.2, 6.2), (8, 7.55), (9.3, 8.7), (10.8, 9.6), (13, 10.2), (19, 11), (30, 12))),
    "Heavy_Slash": (30, 46, 60, 5, DASH, ((0, 1.6), (6, 3.2), (12, 4.4), (22, 5.4), (25.5, 6.2), (28, 8), (30, 9.8), (31.6, 11), (33.4, 12.3), (36, 13.5), (46, 18), (60, 22))),
    # with both hands on the hilt: the combo, and what is outside it
    "Great_Diagonal": (12, 23, 34, 5, REGULAR, ((0, 43.2), (5, 44.4), (8.6, 45.3), (10.7, 46.1), (12, 46.95), (13.3, 47.9), (15, 49), (18, 51), (23, 54), (34, 57))),
    "Great_Horizontal": (10, 21, 30, 4.5, REGULAR, ((0, 20.3), (5.5, 20.45), (8, 20.75), (10, 21.7), (11.6, 22.8), (13.4, 24), (16.5, 26), (21, 28.5), (30, 31))),
    "Great_Rising": (16, 27, 38, 5.5, REGULAR, ((0, 2.2), (6, 3.6), (11, 5.2), (14, 6.2), (16, 7.55), (17.4, 8.7), (19, 9.6), (22, 10.2), (27, 11), (38, 12))),
    "Great_Chop_High": (14, 29, 42, 5.5, HEAVY, ((0, 73), (5, 74.6), (9, 76), (12, 77.3), (14, 78.72), (15.2, 79.6), (17, 80.6), (20, 82), (29, 88), (42, 94))),
    "Great_Heavy": (31, 48, 62, 6, HEAVY, ((0, 72), (8, 73.4), (16, 74.4), (25, 75.2), (28.6, 76.8), (31, 78.72), (32.4, 79.6), (34.5, 80.6), (38, 82), (48, 88), (62, 94))),
    "Great_Run_Slash": (12, 26, 38, 0, HEAVY, ((0, 9.6), (6.5, 10.6), (8.6, 11.4), (9.7, 12.3), (10.8, 13.6), (12, 14.7), (13.2, 15.6), (15, 16.4), (18, 17), (26, 18), (38, 19))),
    "Great_Roll_Slash": (10, 22, 34, 0, REGULAR, ((0, 3.8), (4.4, 5), (7.8, 6.2), (10, 7.55), (11.4, 8.7), (13, 9.6), (15.5, 10.2), (22, 11), (34, 12))),
}
# Where he stands: the ball of each foot (to his left, ahead) and how it turns (rad, to his left).
RIGHT_AHEAD = {"l": ((0.25, -0.6), 0.75), "r": ((-0.17, 0.44), 0.12)}
LEFT_AHEAD = {"l": ((0.04, 0.5), 0.1), "r": ((-0.3, -0.6), -0.8)}
FALLEN = {"l": ((0.02, 0.58), 0.0), "r": ((-0.42, -0.38), -0.85)}
LUNGED = {"l": ((0.24, -0.76), 0.8), "r": ((-0.15, 0.6), 0.1)}
# the back foot comes up under him with the rising cut, or the leg would be short when he rises over it for the chop
RISEN = {"l": ((0.25, -0.46), 0.75), "r": RIGHT_AHEAD["r"]}
# with both hands he stands wider
WIDE = {"l": ((0.26, -0.64), 0.8), "r": ((-0.18, 0.5), 0.1)}
# drawing back for a held cut, and as the dodge leaves him: he slides out of it on both feet
DRAWN = {"l": ((0.24, -0.4), 0.7), "r": RIGHT_AHEAD["r"]}
SLID = {"l": ((0.1, 0.46), 0.15), "r": ((-0.22, -0.5), -0.75)}
# How each cut ends standing, and the foot that leaves the ground for it: (from this frame, to that one, how high, m). In
# the game each foot keeps its ground (features/player/footwork.gd), so nothing slides here either: a foot that is not
# told to step stays where the cut before left it, and they go one at a time, or it would be a hop. The first foot out of
# the guard goes high: the game is still mixing the two poses, and there the leg passes under him nearly straight.
STEPS = {
    "Slash_Diagonal": (RIGHT_AHEAD, {"l": (0.2, 5.0, 0.2), "r": (4.0, 8.0, 0.1)}),
    "Slash_Diagonal_On": (RIGHT_AHEAD, {"l": (0.4, 5.0, 0.1), "r": (4.0, 8.0, 0.1)}),
    "Slash_Horizontal": (RIGHT_AHEAD, {}),
    "Slash_Rising": (RISEN, {"l": (12.6, 16.0, 0.06)}),
    "Chop_High": (RISEN, {"r": (0.8, 9.8, 0.42)}),
    "Backhand_Fall": (RIGHT_AHEAD, {"l": (0.1, 3.8, 0.2), "r": (3.2, 7.4, 0.1)}),
    "Backhand_Fall_On": (RIGHT_AHEAD, {"l": (0.4, 3.8, 0.07)}),
    "Low_Sweep": (RIGHT_AHEAD, {}),
    "Turning_Cut": (LEFT_AHEAD, {}),
    "Driving_Thrust": (RIGHT_AHEAD, {"l": (3.2, 7.4, 0.07), "r": (6.8, 10.8, 0.1)}),
    "Snap_Down": (RIGHT_AHEAD, {"l": (0.1, 3.4, 0.24), "r": (3.0, 6.4, 0.09)}),
    "Snap_Down_On": (RIGHT_AHEAD, {}),
    "Snap_Up": (RIGHT_AHEAD, {"r": (1.2, 4.2, 0.06), "l": (4.0, 7.4, 0.06)}),
    "Round_Cut": (RIGHT_AHEAD, {"r": (3.5, 9.4, 0.2)}),
    "Falling_Backhand": (FALLEN, {"r": (2.2, 6.4, 0.07), "l": (5.8, 10.7, 0.12)}),
    "Roll_Slash": (SLID, {}),
    "Great_Diagonal": (WIDE, {"l": (0.3, 6.4, 0.15), "r": (5.8, 11.7, 0.16)}),
    "Great_Diagonal_On": (WIDE, {"l": (0.6, 5.0, 0.06), "r": (5.4, 11.7, 0.2)}),
    "Great_Roll_Slash": (SLID, {}),
}
# The run into the running cut, one stride and a half. The body goes PACE metres in a frame until the blade lands
# (UnarmedFighter.runner), so a foot on the ground goes back by as much.
PACE, LANDED = 0.278, (4, 5, 6, 7, 8, 8.6)
# Cuts whose feet go more than once: of each, at these frames, how far to his left, over the ground and ahead (m), its turn to
# his left and how far the heel is up (rad; more when the leg is short).
FEET = {
    "Run_Slash": {
        "l": (
            (0, (0.1, 0.2, 0.12, 0, 0.5)), (2.2, (0.09, 0.14, 0.6, 0, 0)),
            *((g, (0.08, 0, 0.62 - PACE * (g - LANDED[0]), 0, 0.34 * max(0, g - 6.4))) for g in LANDED),
            (10, (0.14, 0.05, -0.86, 0.35, 1)), (12, (0.24, 0, -0.76, 0.8, 0.85)), (27, (0.24, 0, -0.76, 0.8, 0.6)),
        ),
        "r": (
            (0, (-0.1, 0, -0.4, 0, 0.6)), (1.6, (-0.1, 0.02, -0.82, 0, 1)), (3.4, (-0.1, 0.2, -0.9, 0, 1.45)), (6, (-0.1, 0.34, -0.42, 0, 1.25)),
            (8.4, (-0.11, 0.24, 0.2, 0, 0.5)), (10.4, (-0.14, 0.12, 0.58, 0.05, -0.1)), (12, (-0.15, 0, 0.62, 0.1, 0)), (13, (-0.15, 0, 0.6, 0.1, 0)),
        ),
    },
    # one foot goes back, the front one after the hips; this one goes out with the blade and the other is dragged after it
    "Heavy_Slash": {
        "l": (
            (0, (0.24, 0, -0.4, 0.7, 0)), (1, (0.24, 0, -0.4, 0.7, 0)), (3.6, (0.25, 0.07, -0.52, 0.75, 0.2)), (6, (0.25, 0, -0.6, 0.75, 0)), (29.6, (0.25, 0, -0.6, 0.75, 0.3)), (31.8, (0.24, 0.025, -0.54, 0.6, 0.6)), (34, (0.22, 0, -0.48, 0.45, 0.5)), (46, (0.22, 0, -0.48, 0.45, 0.5)),
        ),
        "r": (
            (0, (-0.17, 0, 0.44, 0.12, 0)), (6.5, (-0.17, 0, 0.44, 0.12, 0)), (9, (-0.17, 0.05, 0.31, 0.1, 0.1)), (11.5, (-0.17, 0, 0.18, 0.08, 0)),
            (24.5, (-0.17, 0, 0.18, 0.08, 0.1)), (27.2, (-0.17, 0.13, 0.42, 0.0, 0.1)), (29.7, (-0.16, 0, 0.6, -0.1, 0)), (46, (-0.16, 0, 0.6, -0.1, 0)),
        ),
    },
    # the front foot is drawn in with the blade and stamps out with it, and the back one comes in after it
    "Great_Horizontal": {
        "l": ((0, (0.26, 0, -0.64, 0.8, 0)), (4, (0.26, 0, -0.64, 0.8, 0)), (8, (0.26, 0, -0.64, 0.7, 0.3)), (10.2, (0.26, 0.05, -0.58, 0.7, 0.4)), (12.4, (0.26, 0, -0.5, 0.7, 0.3)), (21, (0.26, 0, -0.5, 0.7, 0.3))),
        "r": (
            (0, (-0.18, 0, 0.5, 0.1, 0)), (1, (-0.18, 0, 0.5, 0.1, 0)), (3.4, (-0.19, 0.06, 0.34, 0.05, 0.1)), (5.6, (-0.2, 0, 0.22, 0.0, 0)),
            (6, (-0.2, 0, 0.22, 0.0, 0.1)), (7.7, (-0.22, 0.12, 0.4, -0.1, 0.1)), (9.4, (-0.24, 0, 0.56, -0.2, 0)), (21, (-0.24, 0, 0.56, -0.2, 0)),
        ),
    },
    # the back foot comes up under him while he sinks, and he rises off it
    "Great_Rising": {
        "l": ((0, (0.26, 0, -0.5, 0.7, 0.3)), (1.5, (0.26, 0, -0.5, 0.7, 0.3)), (4.6, (0.26, 0.07, -0.46, 0.75, 0.3)), (7.4, (0.26, 0, -0.4, 0.8, 0)), (14, (0.26, 0, -0.4, 0.8, 0.2)), (18, (0.26, 0, -0.4, 0.7, 0.6)), (27, (0.26, 0, -0.4, 0.7, 0.6))),
        "r": ((0, (-0.24, 0, 0.56, -0.2, 0)), (9.5, (-0.24, 0, 0.56, -0.2, 0)), (12.6, (-0.21, 0.09, 0.6, -0.05, 0.1)), (15.6, (-0.18, 0, 0.64, 0.05, 0)), (27, (-0.18, 0, 0.64, 0.05, 0))),
    },
    # the back foot gathers, then the other knee comes up as high as the hips under the raised sword, and that foot stamps with
    # the blade
    "Great_Chop_High": {
        "l": ((0, (0.26, 0, -0.4, 0.7, 0.6)), (0.3, (0.26, 0, -0.4, 0.7, 0.6)), (2, (0.26, 0.06, -0.4, 0.75, 0.3)), (3.8, (0.26, 0, -0.4, 0.75, 0.1)), (10, (0.26, 0, -0.4, 0.75, 0.2)), (14, (0.26, 0, -0.42, 0.7, 0.8)), (17, (0.25, 0, -0.44, 0.65, 0.7)), (29, (0.25, 0, -0.44, 0.65, 0.6))),
        "r": (
            (0, (-0.18, 0, 0.64, 0.05, 0)), (3.4, (-0.18, 0, 0.64, 0.05, 0.1)), (5.8, (-0.17, 0.2, 0.36, 0.05, 0.5)), (8.6, (-0.17, 0.42, 0.24, 0.05, 0.6)), (11, (-0.19, 0.38, 0.44, -0.05, 0.1)),
            (13.7, (-0.21, 0, 0.66, -0.15, 0)), (29, (-0.21, 0, 0.66, -0.15, 0)),
        ),
    },
    "Great_Heavy": {
        "l": ((0, (0.24, 0, -0.4, 0.7, 0)), (1, (0.24, 0, -0.4, 0.7, 0)), (4, (0.25, 0.08, -0.54, 0.75, 0.2)), (7, (0.26, 0, -0.66, 0.8, 0)), (27, (0.26, 0, -0.66, 0.8, 0.1)), (31, (0.26, 0, -0.66, 0.7, 0.8)), (34, (0.25, 0, -0.62, 0.65, 0.8)), (48, (0.25, 0, -0.62, 0.65, 0.7))),
        "r": (
            (0, (-0.17, 0, 0.44, 0.12, 0)), (7, (-0.17, 0, 0.44, 0.12, 0)), (10, (-0.18, 0.06, 0.28, 0.1, 0.1)), (13, (-0.19, 0, 0.14, 0.05, 0)), (23.5, (-0.19, 0, 0.14, 0.05, 0.2)),
            (26.5, (-0.17, 0.34, 0.22, 0.05, 0.5)), (28.8, (-0.19, 0.3, 0.46, -0.05, 0.1)), (30.8, (-0.21, 0, 0.66, -0.15, 0)), (48, (-0.21, 0, 0.66, -0.15, 0)),
        ),
    },
}
FEET["Great_Run_Slash"] = FEET["Run_Slash"]
# Cuts whose hips are ours too, under the trunk of the clip: at these frames, where they are (to his left, up, ahead) and
# their turn.
HIPS = {
    "Low_Sweep": ((0, (-0.05, 0.53, -0.08), -0.55), (5.5, (-0.06, 0.5, -0.12), -0.7), (9, (0.03, 0.44, 0.08), 0.75), (11.5, (0.05, 0.47, 0.11), 1.2), (20, (0.04, 0.5, 0.08), 1.3), (31, (0.04, 0.52, 0.06), 1.3)),
    "Snap_Down": ((0, (0.02, 0.66, 0.06), 0.3), (3, (0.0, 0.76, -0.1), -0.4), (6.5, (0.02, 0.59, 0.1), 0.7), (9, (0.03, 0.54, 0.13), 0.95), (12, (0.03, 0.56, 0.11), 1.0), (22, (0.03, 0.6, 0.1), 1.0)),
    "Snap_Down_On": ((0, (0.02, 0.62, 0.08), 0.5), (3, (0.0, 0.7, -0.1), -0.4), (6.5, (0.02, 0.59, 0.1), 0.7), (9, (0.03, 0.54, 0.13), 0.95), (12, (0.03, 0.56, 0.11), 1.0), (22, (0.03, 0.6, 0.1), 1.0)),
    "Snap_Up": ((0, (0.03, 0.55, 0.1), 0.95), (2.4, (0.02, 0.53, 0.08), 0.7), (6, (0.0, 0.67, 0.02), -0.45), (8, (-0.01, 0.73, -0.02), -0.7), (12, (-0.01, 0.71, -0.03), -0.75), (22, (-0.01, 0.7, -0.03), -0.75)),
    "Round_Cut": ((0, (-0.01, 0.69, -0.04), -0.75), (3.5, (-0.05, 0.58, -0.12), -0.85), (6, (-0.06, 0.52, -0.15), -0.8), (8, (-0.02, 0.5, -0.06), -0.2), (10, (0.04, 0.53, 0.09), 0.8), (12, (0.05, 0.58, 0.12), 1.15), (21, (0.05, 0.61, 0.08), 1.25), (32, (0.05, 0.62, 0.06), 1.25)),
    "Run_Slash": ((0, (0.0, 0.86, 0.0), -0.25), (4.5, (0.0, 0.74, 0.0), -0.5), (8, (-0.02, 0.66, 0.0), -0.45), (10, (0.0, 0.6, 0.04), 0.0), (12, (0.04, 0.5, 0.1), 0.6), (14.5, (0.05, 0.44, 0.13), 0.95), (20, (0.05, 0.43, 0.13), 1.0), (27, (0.05, 0.47, 0.11), 0.95), (38, (0.05, 0.6, 0.08), 0.6)),
    "Roll_Slash": ((0, (-0.02, 0.5, -0.04), -0.5), (4.5, (-0.03, 0.47, -0.05), -0.65), (8, (0.0, 0.62, 0.04), 0.1), (10.5, (0.02, 0.74, 0.07), 0.36), (13, (0.02, 0.76, 0.06), 0.42), (19, (0.02, 0.73, 0.06), 0.4), (30, (0.02, 0.72, 0.05), 0.36)),
    "Heavy_Slash": ((0, (0.0, 0.7, 0.0), 0.2), (8, (0.05, 0.58, -0.16), 0.75), (22, (0.06, 0.5, -0.22), 0.9), (25.5, (0.05, 0.5, -0.19), 0.85), (30, (0.0, 0.54, 0.04), -0.35), (33, (-0.02, 0.48, 0.12), -0.7), (38, (-0.02, 0.5, 0.12), -0.74), (46, (-0.02, 0.53, 0.1), -0.72), (60, (-0.02, 0.6, 0.06), -0.5)),
    # the weight goes to the back leg with the blade and is thrown on the front one with the cut
    "Great_Diagonal": ((0, (0.0, 0.74, -0.04), -0.4), (6, (-0.04, 0.68, -0.18), -0.85), (9, (-0.03, 0.66, -0.12), -0.6), (12, (0.03, 0.56, 0.08), 0.45), (15, (0.05, 0.49, 0.14), 0.95), (23, (0.05, 0.5, 0.12), 1.0), (34, (0.05, 0.6, 0.06), 0.7)),
    # out of the chop he stays low while the blade goes back over his shoulder
    "Great_Diagonal_On": ((0, (0.03, 0.44, 0.17), 0.45), (6, (-0.04, 0.58, -0.16), -0.85), (9, (-0.03, 0.61, -0.1), -0.6), (12, (0.03, 0.55, 0.08), 0.45), (15, (0.05, 0.49, 0.14), 0.95), (23, (0.05, 0.5, 0.12), 1.0), (34, (0.05, 0.6, 0.06), 0.7)),
    "Great_Horizontal": ((0, (0.05, 0.5, 0.12), 1.0), (5.5, (0.07, 0.52, -0.16), 1.2), (8, (0.03, 0.52, -0.06), 0.8), (10, (-0.01, 0.52, 0.06), 0.1), (13.4, (-0.04, 0.5, 0.12), -0.55), (21, (-0.04, 0.52, 0.1), -0.65), (30, (-0.03, 0.62, 0.05), -0.5)),
    "Great_Rising": ((0, (-0.04, 0.52, 0.1), -0.65), (8, (-0.06, 0.46, -0.06), -0.85), (12.5, (-0.05, 0.45, -0.02), -0.7), (16, (0.01, 0.58, 0.1), 0.2), (19.5, (0.04, 0.72, 0.16), 0.6), (27, (0.04, 0.72, 0.15), 0.62), (38, (0.03, 0.72, 0.08), 0.4)),
    "Great_Chop_High": ((0, (0.04, 0.72, 0.15), 0.62), (6, (0.0, 0.74, -0.1), -0.2), (10, (-0.02, 0.76, -0.12), -0.45), (14, (0.02, 0.54, 0.12), 0.3), (17, (0.03, 0.43, 0.18), 0.45), (29, (0.03, 0.46, 0.16), 0.45), (42, (0.02, 0.6, 0.08), 0.2)),
    "Great_Heavy": ((0, (0.0, 0.72, 0.0), -0.2), (10, (-0.04, 0.6, -0.22), -0.8), (23, (-0.05, 0.54, -0.28), -0.95), (27, (-0.04, 0.6, -0.2), -0.8), (31, (0.02, 0.52, 0.12), 0.3), (34, (0.03, 0.4, 0.19), 0.5), (48, (0.03, 0.44, 0.16), 0.5), (62, (0.02, 0.6, 0.08), 0.2)),
}
HIPS["Great_Run_Slash"] = HIPS["Run_Slash"]
# the same rise, in the time a longer blade takes
HIPS["Great_Roll_Slash"] = tuple((key[0] * 1.2, *key[1:]) for key in HIPS["Roll_Slash"])
# How far (m) the hips of the clip are moved at these frames: theirs go to a side, and the body of the game is moved by the game.
SHIFTS = {
    # out of the guard he sinks with the step, not before it
    "Backhand_Fall": ((0, (0.0, 0.2, 0.0)), (3, (0.0, 0.2, 0.0)), (5, (0.0, 0.16, 0.0)), (6.5, (0.0, 0.08, 0.0)), (8, (0.0, 0.01, 0.0)), (9, (0.0, 0.0, 0.0)), (27, (0.0, 0.0, 0.0))),
    "Backhand_Fall_On": ((0, (0.0, 0.0, 0.0)), (27, (0.0, 0.0, 0.0))),
    "Slash_Diagonal_On": ((0, (0.0, -0.2, 0.0)), (3.5, (0.0, -0.18, 0.0)), (6, (0.0, -0.1, 0.0)), (8.1, (0.0, -0.03, 0.0)), (10, (0.0, 0.0, 0.0)), (27, (0.0, 0.0, 0.0))),
    "Chop_High": ((0, (0.0, 0.0, 0.0)), (5, (0.1, -0.08, -0.2)), (7, (0.15, -0.08, -0.17)), (8, (0.19, -0.1, -0.18)), (9, (0.22, -0.1, -0.07)), (10, (0.24, -0.09, 0.07)), (25, (0.24, -0.06, 0.06)), (36, (0.24, -0.06, 0.06))),
    "Slash_Rising": ((0, (0.0, 0.0, 0.0)), (6, (0.0, -0.07, -0.13)), (12, (0.0, 0.03, -0.04)), (17, (0.0, 0.06, 0.0)), (32, (0.0, 0.07, 0.0))),
    "Turning_Cut": ((0, (0.0, 0.0, 0.0)), (3, (0.0, -0.25, 0.0)), (4, (0.0, -0.21, 0.0)), (6, (0.0, -0.07, 0.0)), (8, (0.0, 0.0, 0.0)), (11, (0.0, 0.0, -0.16)), (13, (0.0, 0.0, -0.08)), (18.5, (0.0, 0.0, 0.03)), (34, (0.0, 0.0, 0.03))),
    "Falling_Backhand": ((0, (-0.04, 0.0, 0.0)), (5.5, (0.24, 0.0, -0.1)), (11, (0.18, 0.02, -0.1)), (15, (0.0, 0.0, -0.12)), (37, (0.0, 0.0, -0.12))),
}
# With both hands on the hilt the chest turns to his right and to his left and leans ahead no further than about this (rad):
# with a blade swung with one theirs goes round past the enemy and down flat, and here the hips are the ones that go low. A cut
# straight down ends with the chest nearly square to the enemy.
OPEN = (1.25, 1.25)
SQUARE, UPRIGHT, SIDEWAYS = {"Great_Chop_High": (1.25, 0.55), "Great_Heavy": (1.25, 0.55)}, 0.7, 0.65
# Cuts wound up further than their clip: at these frames, how far (rad) more the chest is turned to his left.
COILS = {"Great_Horizontal": ((0, (0.6,)), (5.5, (0.6,)), (8, (0.35,)), (10, (0.0,)), (30, (0.0,)))}
# Cuts whose hilt is held elsewhere: at these frames, how far (m) it is moved to his left, up and ahead, and how far (rad)
# the blade is raised, turned to his left and rolled about itself. With both hands on it the blade does not follow its edge
# all the way to his right; upward it ends over his head with the arms open; straight down both hands go up in front of his
# forehead, where they reach, with the blade back over his head, come down before his face and end near the ground. The first
# cut is wound up over his right shoulder, clear of it.
HILTS = {
    "Great_Diagonal": ((0, (0, 0, 0, 0, 0, 0)), (4, (-0.05, 0.12, 0, 0.4, 0, 0)), (6, (-0.12, 0.16, 0, 0.55, 0, 0)), (8, (-0.14, 0.12, 0.02, 0.5, 0, 0)), (9.5, (-0.08, 0.03, 0.04, 0.3, 0, 0)), (10.7, (0, 0, 0.02, 0.1, 0, 0)), (12, (0, 0, 0, 0, 0, 0)), (34, (0, 0, 0, 0, 0, 0))),
    "Great_Diagonal_On": ((0, (0, 0, 0, 0, 0, 0)), (5, (-0.05, 0.12, 0, 0.3, 0, 0)), (6.5, (-0.1, 0.16, 0, 0.5, 0, 0)), (8, (-0.12, 0.12, 0.02, 0.45, 0, 0)), (9.5, (-0.08, 0.03, 0.04, 0.3, 0, 0)), (10.7, (0, 0, 0.02, 0.1, 0, 0)), (12, (0, 0, 0, 0, 0, 0)), (34, (0, 0, 0, 0, 0, 0))),
    "Great_Horizontal": ((0, (0, 0, 0, 0, 0, 0)), (4, (0, 0, 0, 0.6, 0, 0.2)), (7, (0, -0.1, 0, 0.6, 0, 0.3)), (8.6, (0, -0.16, 0, 0.4, 0, 0.2)), (10.2, (0, -0.2, 0, 0, 0, 0)), (11.2, (0, -0.26, 0, 0.1, 0.07, 0.6)), (12.4, (0, -0.25, 0, 0.25, 0.15, 1.4)), (14.5, (-0.04, -0.2, 0, 0.35, 0.2, 1.6)), (30, (-0.04, -0.16, 0, 0.35, 0.2, 1.6))),
    "Great_Rising": ((0, (0, 0, 0, 0, 0, 0)), (5, (0, 0, 0, 0, 0, 0)), (9, (0, 0, 0, 0.15, 0, 0.5)), (12, (0, 0, 0, 0.2, 0, 0.9)), (14.5, (0, 0, 0, 0.1, 0, 0.9)), (16, (0, 0, 0, 0, 0, 0.8)), (17, (-0.02, 0.03, 0.05, 0, 0, 1)), (18, (-0.04, 0.07, 0.1, 0, 0, 0.8)), (20, (-0.08, 0.14, 0.18, 0, 0, 0.2)), (22, (-0.08, 0.14, 0.18, 0, 0, 0)), (27, (-0.08, 0.14, 0.18, 0, 0, 0)), (38, (0, 0, 0, 0, 0, 0))),
    "Great_Roll_Slash": ((0, (0, 0, 0, 0, 0, 0)), (10, (0, 0, 0, 0, 0, 0)), (11, (0, 0, 0, 0, 0, 1)), (12, (-0.03, 0.05, 0.07, 0, 0, 0.8)), (14, (-0.08, 0.14, 0.18, 0, 0, 0)), (22, (-0.08, 0.14, 0.18, 0, 0, 0)), (34, (0, 0, 0, 0, 0, 0))),
    "Great_Chop_High": ((0, (0, 0, 0, 0, 0, 0)), (2, (-0.03, -0.05, 0.1, 0.1, 0, 0)), (5, (-0.05, -0.1, 0.47, 0.75, 0, 0)), (7, (-0.05, -0.13, 0.4, 0.75, 0, 0)), (9, (0.05, -0.2, 0.32, 0.75, 0, 0)), (10, (0.24, -0.25, 0.08, 0.7, 0, 0)), (11, (0.25, -0.27, -0.1, 0.65, 0, 0)), (12, (0.21, -0.21, -0.13, 0.55, 0, 0)), (12.5, (0.16, -0.18, -0.08, 0.45, 0, 0)), (13, (0.1, -0.09, -0.03, 0.25, 0, 0)), (14, (0, 0, 0, 0, 0, 0)), (17.5, (0.05, -0.05, 0.04, -0.32, 0, 0)), (29, (0.05, -0.05, 0.04, -0.32, 0, 0)), (42, (0, 0, 0, 0, 0, 0))),
    "Great_Heavy": ((0, (0, 0, 0, 0, 0, 0)), (3, (0.15, -0.1, 0.6, 0.5, 0, 0)), (5, (0.05, -0.05, 0.6, 0.7, 0, 0)), (9, (-0.05, -0.1, 0.5, 0.75, 0, 0)), (25, (-0.05, -0.13, 0.4, 0.75, 0, 0)), (26.8, (0.05, -0.2, 0.32, 0.75, 0, 0)), (27.8, (0.24, -0.25, 0.08, 0.7, 0, 0)), (28.7, (0.25, -0.27, -0.1, 0.65, 0, 0)), (29.2, (0.21, -0.21, -0.13, 0.55, 0, 0)), (29.7, (0.16, -0.18, -0.08, 0.45, 0, 0)), (30.1, (0.1, -0.09, -0.03, 0.25, 0, 0)), (31, (0, 0, 0, 0, 0, 0)), (35, (0.05, -0.05, 0.04, -0.36, 0, 0)), (48, (0.05, -0.05, 0.04, -0.36, 0, 0)), (62, (0, 0, 0, 0, 0, 0))),
}
# The edge goes ahead in a cut (asked for by the owner; tests/unit/test_blade_edge.gd): while the blade goes at least FAST as
# fast as at the strike, read this far up it (m), the knuckles look where it goes, or behind it when that is nearer (a sword
# has two edges). The hand is rolled about the hilt in the frames before, stays behind by up to LATE (rad) as the blade comes
# and as it goes round at the end of the cut, where no wrist would follow it, and is let go in the frames after.
EDGE_AT, FAST, ROLLED, LATE, LET_GO = 0.45, 0.5, 5.0, 0.25, 2.0
# the hips turn no further than this from where he looks (rad, to his right and to his left); the trunk does the rest
HIP_TURN = (0.8, 1.35)
# Cuts whose plane is moved: from this frame to that one, leaned by this angle (rad; above 0, high on his left) and up (m).
PLANES = {"Backhand_Fall": (0.0, 3.0, 0.42, 0.0), "Low_Sweep": (4.0, 9.0, 0.0, -0.24), "Falling_Backhand": (3.0, 8.0, 0.4, 0.0)}
# Cuts drawn back over his left shoulder or coming up by his left side: the arm there gets out of their way, turned about the
# shoulder. By hold: about which way, how far (rad), and between which frames it goes and comes home.
ASIDE = {
    "Slash_Horizontal": {"": (((0, 1, 0), 0.6, (0.8, 3.3), (4.7, 7.0)),), "_Free": (((1, 0, 0), -0.5, (0.8, 3.3), (4.7, 7.0)),)},
    "Backhand_Fall": {"": (((1, 0, 0), -0.3, (1.6, 4.0), (5.6, 7.6)),)},
    "Heavy_Slash": {"": (((1, 0, 0), -0.3, (3.0, 10.0), (26.0, 29.5)),)},
    "Snap_Up": {
        "": (((0, 0, 1), -0.3, (0.4, 2.6), (3.6, 6.0)), ((0, 1, 0), 0.3, (0.4, 2.6), (3.6, 6.0))),
        "_Free": (((1, 0, 0), 0.95, (0.0, 2.8), (3.8, 6.6)), ((0, 1, 0), 0.9, (0.0, 2.2), (2.8, 5.4))),
    },
}
# With a weapon in the left hand too that arm waits as in the other blows of one weapon (tools_src/twin_wait.py), and in these
# goes further out of the way: how much it gives (GIVES_WAY there), and where it goes aside (waiting() there says how).
SECOND = {
    "Slash_Horizontal": ((0.55, 0.3), (((0.0, 3.0), (5.0, 7.5), (-0.08, -0.02, -0.04), 0.9),)),
    "Slash_Rising": ((0.85, 0.2), (((8.0, 12.0), (14.0, 18.0), (0.0, 0.05, -0.12), 0.0),)),
    "Backhand_Fall": ((0.9, 0.25), (((0.0, 2.5), (5.0, 8.0), (0.06, -0.05, 0.08), 0.0),)),
    "Turning_Cut": ((0.9, 0.23), (((2.0, 4.5), (7.0, 10.0), (0.05, 0.0, 0.0), 0.0),)),
    "Snap_Up": ((0.67, 0.03), (((0.0, 1.6), (3.6, 6.0), (0.19, 0.2, 0.12), 0.0),)),
    "Heavy_Slash": ((0.6, 0.16), (((1.0, 3.0), (28.0, 31.0), (-0.05, 0.02, -0.03), 0.4),)),
}
ROUTES = (
    ("Slash_Diagonal", "Slash_Horizontal", "Slash_Rising", "Chop_High"),
    ("Backhand_Fall", "Low_Sweep", "Turning_Cut", "Driving_Thrust"),
    ("Snap_Down", "Snap_Up", "Round_Cut", "Falling_Backhand"),
)
# The blows outside them. No cut comes before: they start as in the guard, on these feet.
ALONE = {"Run_Slash": RIGHT_AHEAD, "Roll_Slash": SLID, "Heavy_Slash": DRAWN}
GREAT_ROUTES = (("Great_Diagonal", "Great_Horizontal", "Great_Rising", "Great_Chop_High"),)
GREAT_ALONE = {"Great_Run_Slash": RIGHT_AHEAD, "Great_Roll_Slash": SLID, "Great_Heavy": DRAWN}
# The first cut of each combo starts in the guard. This is at the end of the name of the one that goes on from the held end
# of the combo before it (features/player/sword_flow.gd): the same cut in all that the tables do not say of it.
ON = "_On"

for table in (CUTS, STEPS, HIPS, SHIFTS, PLANES, ASIDE, SECOND):
    for name in (route[0] for route in ROUTES + GREAT_ROUTES):
        if name in table:
            table.setdefault(name + ON, table[name])


def smooth(points: tuple) -> "Callable":
    """The way through the points without going past any of them (monotone cubic): no jerk where two meet."""
    x, y = (np.array(axis, float) for axis in zip(*points))
    step = np.diff(x)
    rise = np.diff(y) / step
    slope = np.zeros(len(x))
    slope[0], slope[-1] = rise[0], rise[-1]

    for at in range(1, len(x) - 1):
        if rise[at - 1] * rise[at] > 0.0:
            one, two = 2 * step[at] + step[at - 1], step[at] + 2 * step[at - 1]
            slope[at] = (one + two) / (one / rise[at - 1] + two / rise[at])

    def value(t: float) -> float:
        at = int(np.clip(np.searchsorted(x, t, "right") - 1, 0, len(x) - 2))
        s = float(np.clip((t - x[at]) / step[at], 0.0, 1.0))
        c = 1.0 - s

        return (1 + 2 * s) * c * c * y[at] + s * c * c * step[at] * slope[at] + s * s * (3 - 2 * s) * y[at + 1] - s * s * c * step[at] * slope[at + 1]

    return value


class Sources:
    """The poses of their clips on the body of the hero."""

    def __init__(self) -> None:
        self.rig = Rig(Glb(CLIPS / "melee.glb"))
        self.theirs = {name: Rig(Glb(CLIPS / f"{name}.glb")) for name in ("ual1", "ual2")}
        self.tracks = {clip: self.theirs[library].source.clip(clip)[0] for clip, library in LIBRARY.items()}
        guards = {"melee": self.rig.source, "twin": Glb(CLIPS / "twin.glb")}
        self.guards = {hold: grounded(self.rig.pose(guards[clip.split("/")[0]].clip(clip.split("/")[1])[0], 0.0)) for hold, clip in GUARDS.items()}
        # (the one with a second weapon goes home to the guard that tools_src/twin_solo.py gave it)
        flicks = {hold: Glb(CLIPS / ("twin_solo.glb" if hold == "_Dual" else "sword_finish.glb")) for hold in GUARDS}
        self.flick = {hold: library.clip("Finish_Great_Chop" if hold == BOTH else f"Finish_Chop{hold}")[0] for hold, library in flicks.items()}
        rest, other = self.rig.rest_world[0], self.theirs["ual2"].rest_world[0]
        self.size = (rest[self.rig.at["thigh_l"]][1] - rest[self.rig.at["foot_l"]][1]) / (other[self.theirs["ual2"].at["thigh_l"]][1] - other[self.theirs["ual2"].at["foot_l"]][1])
        self.known = {}

    def at(self, clip: str, frame: float) -> Pose:
        """Every bone turned as theirs is in the world; the hips and the feet as far as his longer legs take them."""
        key = (clip, round(frame, 3))

        if key not in self.known:
            self.known[key] = self.fitted(self.theirs[LIBRARY[clip]], self.tracks[clip], frame)

        return self.known[key].copy()

    def fitted(self, body: Rig, tracks: dict, frame: float) -> Pose:
        rig, source = self.rig, body.pose(tracks, frame)
        places, turns = source.world()
        made, world = Pose(rig, rig.turns.copy(), rig.places[rig.at["pelvis"]].copy()), {}

        for index in rig.order:
            name, above = rig.names[index], rig.parent[index]

            if name in body.at:
                told = times(turns[body.at[name]], back(body.rest_world[1][body.at[name]]))
                world[index] = times(told, rig.rest_world[1][index])
            else:
                world[index] = rig.turns[index] if above < 0 else times(world[above], rig.turns[index])

            made.turns[index] = world[index] if above < 0 else times(back(world[above]), world[index])

        made.touch()

        def placed(name: str) -> np.ndarray:
            own, rest, other = places[body.at[name]], rig.rest_world[0][rig.at[name]], body.rest_world[0][body.at[name]]

            return np.array((own[0] * self.size, rest[1] + (own[1] - other[1]) * self.size, own[2] * self.size))

        made.shift(tuple(placed("pelvis") - made.place("pelvis")))

        for side in SIDES:
            ball, foot = placed(f"ball_{side}"), made.turn(f"foot_{side}")
            made.foot(side, ball - carried(foot, rig.places[rig.at[f"ball_{side}"]]), foot)

        return self.grip(made)

    def grip(self, pose: Pose) -> Pose:
        """The fingers of the sword hand closed on the handle, as in his guard."""
        for name in self.rig.children("hand_r")[1:]:
            pose.turns[self.rig.at[name]] = self.guards[""].turns[self.rig.at[name]]

        pose.touch()

        return pose


def heading(pose: Pose, bone: str) -> tuple:
    """Where the front of the bone looks: (to his left, up), in radians, against how it rests."""
    ahead = carried(times(pose.turn(bone), back(pose.rig.rest_world[1][pose.rig.at[bone]])), np.array((0.0, 0.0, 1.0)))

    return float(np.arctan2(ahead[0], ahead[2])), float(np.arcsin(np.clip(ahead[1], -1.0, 1.0)))


def turned(pose: Pose, angle: float) -> Pose:
    """The chest turned by angle to his left, each joint of the trunk with its part; arms and head go with it."""
    for bone, part in zip(TRUNK, (0.3, 0.35, 0.35)):
        pose.bend(bone, (0, 1, 0), angle * part)

    return pose


def held_chest(pose: Pose, free: float = 1.6, limit: float = 2.2) -> Pose:
    """The chest never turns its back to the enemy: past free (rad) it goes less and less far, to limit at most."""
    yaw = heading(pose, "spine_03")[0]
    hips = heading(pose, "pelvis")[0]
    # a chest that went round behind him counts from the side its hips turned to
    yaw += 2 * np.pi * np.round((hips - yaw) / (2 * np.pi))

    if abs(yaw) <= free:
        return pose

    kept = free + (limit - free) * np.tanh((abs(yaw) - free) / (limit - free))

    return turned(pose, np.sign(yaw) * kept - yaw)


def for_two_hands(pose: Pose, square: tuple) -> Pose:
    """The chest as both arms let it: it turns (to his right and to his left, square) and leans less far than with a sword
    in one hand. Turned to his right the sword comes with it; turned to his left the sword is where it was, and the chest
    is the one that is behind it."""
    yaw, hips = heading(pose, "spine_03")[0], heading(pose, "pelvis")[0]
    yaw += 2 * np.pi * np.round((hips - yaw) / (2 * np.pi))
    shoulder, elbow, hand = (pose.place(bone) for bone in ("upperarm_r", "lowerarm_r", "hand_r"))
    blade = carried(pose.turn("hand_r"), np.array((0.0, 0.0, 1.0)))
    most = square[int(yaw > 0.0)]
    less = most * np.tanh(yaw / most) - yaw
    turned(pose, less)

    if yaw > 0.0:
        pose.hand("r", hand, carried(about((0, 1, 0), less * 0.5), elbow - (shoulder + hand) * 0.5), blade)

    yaw, up = heading(pose, "spine_03")

    for bone, part in zip(TRUNK, (0.3, 0.35, 0.35)):
        # up is against the turn about his own side
        pose.bend(bone, (np.cos(yaw), 0, -np.sin(yaw)), (up + UPRIGHT * np.tanh(max(-up, 0.0) / UPRIGHT) - max(up, 0.0)) * part)

    # and it bends to a side less far, under the sword where it is
    shoulder, elbow, hand, turn = pose.place("upperarm_r"), pose.place("lowerarm_r"), pose.place("hand_r"), pose.turn("hand_r").copy()
    side = float(np.arcsin(np.clip(carried(two_hands.chest_of(pose), np.array((1.0, 0.0, 0.0)))[1], -1.0, 1.0)))
    ahead = (np.sin(yaw), 0.0, np.cos(yaw))

    for bone, part in zip(TRUNK, (0.3, 0.35, 0.35)):
        pose.bend(bone, ahead, (SIDEWAYS * np.tanh(side / SIDEWAYS) - side) * part)

    pose.reach(("upperarm_r", "lowerarm_r", "hand_r"), hand, elbow - (shoulder + hand) * 0.5)

    return pose.lay("hand_r", turn)


def watching(pose: Pose, share: float = 0.85) -> Pose:
    """His eyes on the enemy, as far as a neck turns: their clips look at the ground with the trunk."""
    rest = pose.rig.rest_world[1]
    chest, up = heading(pose, "spine_03")[0], heading(pose, "Head")[1]
    wanted = chest + np.clip(np.clip(chest * 0.3, -0.6, 0.6) - chest, -1.25, 1.25)
    level = np.clip(up, -0.22, 0.1)
    # up is against the turn about his own side
    look = times(about((0, 1, 0), wanted), about((1, 0, 0), -level))
    head = times(look, rest[pose.rig.at["Head"]])
    neck = times(look, rest[pose.rig.at["neck_01"]])
    pose.lay("neck_01", slerp(pose.turn("neck_01"), neck, share * 0.5))

    return pose.lay("Head", slerp(pose.turn("Head"), head, share))


def tilted(pose: Pose, angle: float, lift: float) -> Pose:
    """The plane of the cut leaned and lifted: the hand and the blade turned about the way he faces, from the chest."""
    turn, middle = about((0, 0, 1), angle), np.array((0.0, 1.15, 0.15))
    places = pose.world()[0]
    hand, elbow = (places[pose.rig.at[bone]] for bone in ("hand_r", "lowerarm_r"))
    blade = carried(pose.turn("hand_r"), np.array((0.0, 0.0, 1.0)))
    to = middle + carried(turn, hand - middle) + np.array((0.0, lift, 0.0))
    shoulder = places[pose.rig.at["upperarm_r"]]

    return pose.hand("r", to, elbow - (shoulder + hand) * 0.5 + np.array((0.0, -0.02, 0.0)), carried(turn, blade))


def rehilted(pose: Pose, change: np.ndarray) -> Pose:
    """The hilt moved and the blade raised, turned and rolled (HILTS)."""
    shoulder, elbow, hand = (pose.place(bone) for bone in ("upperarm_r", "lowerarm_r", "hand_r"))
    turn, (rise, swing, roll) = pose.turn("hand_r"), change[3:]
    blade = carried(turn, np.array((0.0, 0.0, 1.0)))
    turn = times(about(np.cross(blade, (0.0, 1.0, 0.0)), rise), times(about(blade, roll), turn))
    pose.reach(("upperarm_r", "lowerarm_r", "hand_r"), hand + change[:3], elbow - (shoulder + hand) * 0.5)

    return pose.lay("hand_r", times(about((0, 1, 0), swing), turn))


def between_keys(keys: tuple, g: float) -> np.ndarray:
    """The values at g of a table of (frame, values)."""
    return np.array([smooth(tuple((key[0], value) for key, value in zip(keys, axis)))(g) for axis in zip(*(key[1] for key in keys))])


def grounded(pose: Pose) -> Pose:
    """No hop in a combo: the lower foot is on the ground."""
    rest = pose.rig.rest_world[0]
    over = min(pose.place(f"ball_{side}")[1] - rest[pose.rig.at[f"ball_{side}"]][1] for side in SIDES)

    return pose.shift((0.0, -over, 0.0))


def bent(pose: Pose, side: str, ankle: np.ndarray, foot: np.ndarray, yaw: float) -> Pose:
    """The leg with its ankle there, the foot so turned and the knee toward yaw. It starts from how a leg rests, so there
    is no twist left of the pose it had."""
    rig = pose.rig

    for bone in ("thigh", "calf"):
        pose.turns[rig.at[f"{bone}_{side}"]] = rig.turns[rig.at[f"{bone}_{side}"]]

    pose.touch()
    pose.reach((f"thigh_{side}", f"calf_{side}", f"foot_{side}"), ankle, np.array((np.sin(yaw), 0.0, np.cos(yaw))))

    return pose.lay(f"foot_{side}", foot)


def heel_for(lacking: "Callable") -> float:
    """How far (rad) the heel comes up: no more than it takes for nothing to be lacking of the leg, or as far as it helps."""
    heels = np.linspace(0.0, 1.0, 21)
    left = np.array([lacking(heel) for heel in heels])
    reached = np.flatnonzero(left <= 0.0)

    if len(reached) == 0:
        return float(heels[left.argmin()])

    at = reached[0]

    return 0.0 if at == 0 else float(np.interp(0.0, (left[at], left[at - 1]), (heels[at], heels[at - 1])))


def sole(rig: Rig, side: str, place: np.ndarray, yaw: float, heel: float) -> tuple:
    """The turn of a foot on the root of its toes, with them there and the heel so far up, and where its ankle is then."""
    turn = times(about((0, 1, 0), yaw), times(about((1, 0, 0), heel), rig.rest_world[1][rig.at[f"foot_{side}"]]))

    return turn, place - carried(turn, rig.places[rig.at[f"ball_{side}"]])


def leg_of(rig: Rig, side: str) -> float:
    """The leg nearly straight, from the hip to the ankle (m)."""
    return 0.985 * sum(np.linalg.norm(rig.places[rig.at[f"{bone}_{side}"]]) for bone in ("calf", "foot"))


def on_feet(pose: Pose, hips: np.ndarray, turn: np.ndarray, feet: dict, left_hold: float = 1.0) -> Pose:
    """The hips there and so turned, and the balls of the feet at their places: feet says, by side, the place and the turn
    to his left. A heel comes up when the leg is short, and the hips go down when that is not enough; for the left foot
    only by left_hold of it, when it is leaving the ground."""
    rig = pose.rig
    rest = rig.rest_world
    pose.lay("pelvis", turn)
    pose.shift(tuple(hips - pose.place("pelvis")))
    legs = {}

    for side, (place, yaw) in feet.items():
        longest, thigh = leg_of(rig, side), pose.place(f"thigh_{side}")
        flat, ankle = sole(rig, side, place, yaw, heel_for(lambda heel: np.linalg.norm(thigh - sole(rig, side, place, yaw, heel)[1]) - longest))
        away = thigh - ankle
        legs[side] = (ankle, flat, yaw, away[1] - np.sqrt(max(longest * longest - away[0] ** 2 - away[2] ** 2, 0.0)))

    pose.shift((0.0, -max(0.0, legs["r"][3], legs["l"][3] * left_hold), 0.0))

    for side, (ankle, flat, yaw, _) in legs.items():
        bent(pose, side, ankle, flat, yaw)
        pose.lay(f"ball_{side}", times(about((0, 1, 0), yaw), rest[1][rig.at[f"ball_{side}"]]))

    return pose


def feet_at(rig: Rig, start: dict, end: dict, moves: dict, g: float) -> dict:
    """Where the feet are at frame g on the way from the stance start to the stance end (on_feet)."""
    feet = {}

    for side, (goal, yaw) in end.items():
        (from_place, from_yaw), high = start[side], 0.0
        first, last, lift = moves.get(side, (0.0, 4.0, 0.0))
        # it is up before it goes and there before it is down, or it would skim the ground
        share = ease(g, first + 0.1 * (last - first), last - 0.15 * (last - first))
        high = lift * np.sin(np.pi * np.clip((g - first) / (last - first), 0.0, 1.0)) ** 1.2
        left, ahead = np.array(from_place) + (np.array(goal) - from_place) * share
        ground = rig.rest_world[0][rig.at[f"ball_{side}"]][1]
        feet[side] = (np.array((left, ground + high, ahead)), from_yaw + (yaw - from_yaw) * share)

    return feet


def hips_at(rig: Rig, name: str, g: float) -> tuple:
    """Where the hips of this cut are at its frame g and how they are turned (HIPS)."""
    place, turn = np.split(between_keys(tuple((key[0], (*key[1], key[2])) for key in HIPS[name]), g), [3])

    return place, times(about((0, 1, 0), turn[0]), rig.rest_world[1][rig.at["pelvis"]])


def facing(pose: Pose, chest: np.ndarray) -> Pose:
    """The trunk over other hips, with the chest turned to chest."""
    for bone, part in zip(TRUNK, (0.35, 0.55, 1.0)):
        apart = times(chest, back(pose.turn("spine_03")))
        pose.lay(bone, times(slerp(np.array((0.0, 0.0, 0.0, 1.0)), apart, part), pose.turn(bone)))

    return pose


def standing(pose: Pose, name: str, g: float, start: dict) -> Pose:
    """The hips and the feet of this cut under the trunk of the clip, whose chest goes on looking where it did."""
    rig = pose.rig
    chest = pose.turn("spine_03").copy()
    end, moves = STEPS[name]

    if name in HIPS:
        hips, turned_to = hips_at(rig, name, g)
    else:
        yaw = heading(pose, "pelvis")[0]
        limit = HIP_TURN[1] if yaw > 0.0 else HIP_TURN[0]
        kept = np.sign(yaw) * limit * np.tanh(abs(yaw) / limit)
        turned_to = times(about((0, 1, 0), kept - yaw), pose.turn("pelvis"))
        hips = pose.place("pelvis") + (between_keys(SHIFTS[name], g) if name in SHIFTS else 0.0)

    on_feet(pose, hips, turned_to, feet_at(rig, start, end, moves, g))

    return facing(pose, chest)


def put_foot(pose: Pose, side: str, ball: np.ndarray, turn: np.ndarray) -> Pose:
    """The foot so turned with the root of its toes there: that is what stands on the ground when the heel is up."""
    return pose.foot(side, ball - carried(turn, pose.rig.places[pose.rig.at[f"ball_{side}"]]), turn)


def joined(start: Pose, end: Pose, share: float) -> Pose:
    """From one pose to the other. The feet are where the cut has them: it steps from where he stood."""
    if share <= 0.0 or share >= 1.0:
        return (end if share >= 1.0 else start).copy()

    pose = start.mixed(end, share)

    for side in SIDES:
        foot = f"foot_{side}"
        put_foot(pose, side, end.place(f"ball_{side}"), slerp(start.turn(foot), end.turn(foot), share))

    return pose


def stepped(start: Pose, end: Pose, share: float, lift: float = 0.1) -> Pose:
    """From one pose to the other; the feet that change place are lifted there one after the other, not dragged."""
    if share <= 0.0 or share >= 1.0:
        return (end if share >= 1.0 else start).copy()

    pose = start.mixed(end, share)
    ways = {side: end.place(f"ball_{side}") - start.place(f"ball_{side}") for side in SIDES}
    # the one that has further to go leaves first
    first = max(SIDES, key=lambda side: np.linalg.norm(ways[side]))

    for side, way in ways.items():
        own = ease(share, 0.0, 0.6) if side == first else ease(share, 0.4, 1.0)
        high = min(lift, np.linalg.norm(way[[0, 2]]) * 0.35) * np.sin(np.pi * own)
        put_foot(pose, side, start.place(f"ball_{side}") + way * own + np.array((0.0, high, 0.0)), slerp(start.turn(f"foot_{side}"), end.turn(f"foot_{side}"), own))

    return pose


def raised(pose: Pose, share: float, high: float = 0.3) -> Pose:
    """The sword hand goes over his leg, and not through it, on the way from one pose to another: the arm up by so much (rad)."""
    return pose.bend("upperarm_r", (1, 0, 0), -high * np.sin(np.pi * share))


def with_left_arm(sources: Sources, pose: Pose, hold: str, name: str, g: float) -> Pose:
    """The buckler stays at the chest and only gives a little to the swing; an empty hand is flung out against the blade, as
    in the clip."""
    if hold == "":
        for bone in pose.rig.children("clavicle_l"):
            index = pose.rig.at[bone]
            pose.turns[index] = slerp(pose.turns[index], sources.guards[hold].turns[index], 0.86 if "hand" not in bone and "_0" not in bone else 1.0)

        pose.touch()

    for axis, angle, out, home in ASIDE.get(name, {}).get(hold, ()):
        pose.bend("upperarm_l", axis, angle * (ease(g, *out) - ease(g, *home)))

    return pose


# the pivot of the turning cut: under the hips the right foot turns with them, between these frames
PIVOT, PIVOTS = (-0.1, -0.1), (3.4, 9.6)


def turning(pose: Pose, g: float, start: dict) -> Pose:
    """The body goes round on its right foot, put under it, with the left knee up; the left foot lands ahead and the right
    one goes back into the lunge. Three steps, one at a time: the clip has him hop."""
    grounded(pose)
    rig, end = pose.rig, STEPS["Turning_Cut"][0]
    pose.shift(tuple(between_keys(SHIFTS["Turning_Cut"], g)))
    yaw, swung = heading(pose, "pelvis")[0], pose.place("ball_l")
    yaw += 2.0 * np.pi if g > 2.0 and yaw < 1.2 else 0.0
    pivot = (np.array(PIVOT), yaw - 0.35)
    landed = {"l": (end["l"][0], end["l"][1] + 2.0 * np.pi), "r": (end["r"][0], end["r"][1] + 2.0 * np.pi)}

    if g < PIVOTS[1]:
        feet = feet_at(rig, start, {"l": start["l"], "r": pivot}, {"r": (0.4, PIVOTS[0], 0.05)}, g)
    else:
        feet = feet_at(rig, {"l": landed["l"], "r": pivot}, landed, {"r": (PIVOTS[1], 12.9, 0.06)}, g)

    on_feet(pose, pose.place("pelvis"), pose.turn("pelvis"), feet, 1.0 - ease(g, 1.0, 3.2) if g < PIVOTS[1] else 1.0)
    away, down = ease(g, 1.2, 4.6), ease(g, 7.2, PIVOTS[1])

    if away > 0.0 and g < PIVOTS[1]:
        # the free foot goes where the one of the clip goes, the toes hanging, and comes down ahead
        (stood, knee), (goal, facing) = feet["l"], landed["l"]
        goal = np.array((goal[0], stood[1], goal[1]))
        knee += (yaw + 0.3 - knee) * away
        knee += (facing - knee) * down
        place = stood + (swung - stood) * away
        place += (goal - place) * down
        hang = 0.7 * away * (1.0 - down)
        foot = times(about((0, 1, 0), knee), times(about((1, 0, 0), hang), rig.rest_world[1][rig.at["foot_l"]]))
        bent(pose, "l", place - carried(foot, rig.places[rig.at["ball_l"]]), foot, knee)
        pose.lay("ball_l", times(about((0, 1, 0), knee), times(about((1, 0, 0), hang * 0.8), rig.rest_world[1][rig.at["ball_l"]])))

    return pose


def walked(pose: Pose, name: str, g: float) -> Pose:
    """The hips of this cut and the ways of its feet (FEET) under the trunk of the clip."""
    return stepping(pose, *hips_at(pose.rig, name, g), {side: between_keys(FEET[name][side], g) for side in SIDES})


def stepping(pose: Pose, hips: np.ndarray, turn: np.ndarray, feet: dict) -> Pose:
    """The hips there and so turned and each foot where it is told (as in FEET), under the trunk of the clip, whose chest
    goes on looking where it did."""
    rig, rest = pose.rig, pose.rig.rest_world
    chest = pose.turn("spine_03").copy()
    pose.lay("pelvis", turn)
    pose.shift(tuple(hips - pose.place("pelvis")))

    for side, (left, high, ahead, yaw, heel) in feet.items():
        place = np.array((left, rest[0][rig.at[f"ball_{side}"]][1] + high, ahead))
        longest, thigh = leg_of(rig, side), pose.place(f"thigh_{side}")
        needed = heel_for(lambda up: np.linalg.norm(thigh - sole(rig, side, place, yaw, up)[1]) - longest)
        foot, ankle = sole(rig, side, place, yaw, max(heel, needed) if needed > 0.0 else heel)
        bent(pose, side, ankle, foot, yaw)
        # in the air the toes hang from the foot; on the ground they lie on it
        hang = 0.6 * heel * ease(high, 0.02, 0.1)
        pose.lay(f"ball_{side}", times(about((0, 1, 0), yaw), times(about((1, 0, 0), hang), rest[1][rig.at[f"ball_{side}"]])))

    return facing(pose, chest)


def held_back(sources: Sources, name: str, g: float) -> Pose:
    """He runs in with the sword straight behind him at the height of the shoulder and the other hand ahead; with both
    hands on it, at the hip."""
    far = ease(g, 0.0, 5.5)

    if name == "Great_Run_Slash":
        hand = (-0.24 - 0.1 * far, 0.98 - 0.04 * far, 0.12 - 0.2 * far)

        return posed(sources, "_Free", (0.0, 0.8, 0.0), -0.45, (-0.7 - 0.4 * far, 0.35, 0.0), hand, (-0.7, -0.2, -0.5), (-0.35, 0.1, -1.0), LUNGED, (0.1, 1.2, 0.95))

    hand = (-0.45 - 0.17 * far, 1.12 + 0.06 * far, -0.22 - 0.22 * far)

    return posed(sources, "_Free", (0.0, 0.8, 0.0), -0.45, (-0.6 - 0.55 * far, 0.3, 0.0), hand, (-0.6, -0.3, -0.5), (-0.3, 0.12, -1.0), LUNGED, (0.1, 1.2, 0.95))


def cut_at(sources: Sources, name: str, g: float, start: dict) -> Pose:
    """The cut by itself at its frame g, before it is joined to the ones around it; start is how he stood before it."""
    clip, way = CUTS[name][4], WAYS[name]
    pose = sources.at(clip, way(g))

    if name == "Turning_Cut":
        # going round, the head leads the chest as theirs does; only before and after it his eyes are on the enemy
        return watching(turning(pose, g, start), 0.85 * (1.0 - ease(g, 0.0, 2.5) + ease(g, 9.0, 12.0)))

    if name in COILS:
        turned(pose, between_keys(COILS[name], g)[0])

    if name.startswith("Great"):
        for_two_hands(pose, SQUARE.get(name, OPEN))
    else:
        held_chest(pose)

    if name in HILTS:
        rehilted(pose, between_keys(HILTS[name], g))

    if name in ("Run_Slash", "Great_Run_Slash") and g < 10.0:
        pose = held_back(sources, name, g).mixed(pose, ease(g, 6.0, 10.0))

    if name in FEET:
        walked(pose, name, g)
    else:
        standing(pose, name, g, start)

    if name in PLANES:
        start, end, angle, up = PLANES[name]
        share = ease(g, start, end)
        tilted(pose, angle * share, up * share)

    return watching(pose)


def edge_rolls(poses: list, strike: float, let: float) -> np.ndarray:
    """How far (rad) the sword hand of each pose has to be rolled about the blade for an edge to go ahead in the cut; at the
    ends of it, let be this far off."""
    hands = [(pose.place("hand_r"), pose.turn("hand_r")) for pose in poses]
    blades = np.array([carried(turn, np.array((0.0, 0.0, 1.0))) for _, turn in hands])
    knuckles = np.array([carried(turn, np.array((0.0, 1.0, 0.0))) for _, turn in hands])
    ways = np.gradient(np.array([place for place, _ in hands]) + knuckles * 0.08 + blades * EDGE_AT, axis=0)
    ways -= blades * (ways * blades).sum(axis=1)[:, None]
    speeds, at = np.linalg.norm(ways, axis=1), round(strike * RATE / FPS)
    first = last = at - 8 + int(speeds[at - 8:at + 9].argmax())
    slow = speeds[first] * FAST

    while first > 1 and speeds[first - 1] >= slow:
        first -= 1

    while last < len(poses) - 1 and speeds[last + 1] >= slow:
        last += 1

    rolls = np.arctan2((np.cross(knuckles, ways) * blades).sum(axis=1), (knuckles * ways).sum(axis=1))[first:last + 1]
    rolls = np.unwrap(rolls)
    # the edge behind the knuckles, when that is the one that is nearer
    rolls -= np.pi * np.round(rolls.mean() / np.pi)
    late = let * np.array([1.0 - ease(key, first, max(at, first + 1)) + ease(key, at, max(last, at + 1)) for key in range(first, last + 1)])
    rolls -= np.clip(rolls, -late, late)
    keys, per = np.arange(len(poses)), RATE / FPS
    share = np.array([ease(key, max(first - ROLLED * per, 0.0), first) * (1.0 - ease(key, last, last + LET_GO * per)) for key in keys])

    return np.interp(keys, np.arange(first, last + 1), rolls) * share


def rolled(pose: Pose, roll: float) -> Pose:
    """The blade stays where it is and the hand goes round the hilt; the forearm turns with it by half."""
    if abs(roll) < 1e-4:
        return pose

    shoulder, elbow, hand, turn = pose.place("upperarm_r"), pose.place("lowerarm_r"), pose.place("hand_r"), pose.turn("hand_r")
    grip = np.array((0.0, 0.08, 0.0))
    goal = times(about(carried(turn, np.array((0.0, 0.0, 1.0))), roll), turn)
    pose.reach(("upperarm_r", "lowerarm_r", "hand_r"), hand + carried(turn, grip) - carried(goal, grip), elbow - (shoulder + hand) * 0.5)
    way = unit(pose.place("hand_r") - pose.place("lowerarm_r"))
    pose.bend("lowerarm_r", way, two_hands.rolled(goal, pose.turn("hand_r"), way) * 0.5)

    return pose.lay("hand_r", goal)


def edged(poses: list, strike: float, let: float = LATE) -> list:
    """The poses with an edge of the blade ahead of it in the cut."""
    return [rolled(pose, roll) for pose, roll in zip(poses, edge_rolls(poses, strike, let))]


WAYS = {name: smooth(cut[5]) for name, cut in CUTS.items()}


def frames_of(length: float) -> np.ndarray:
    return np.arange(round(length * RATE / FPS) + 1) * FPS / RATE


def made_cut(sources: Sources, name: str, start: Pose, hold: str) -> list:
    strike, chain, length, blend = CUTS[name][:4]
    stood = {side: ((start.place(f"ball_{side}")[[0, 2]]), heading(start, f"foot_{side}")[0]) for side in SIDES}
    poses = []

    for g in frames_of(length):
        pose = with_left_arm(sources, cut_at(sources, name, g, stood), hold, name, g)

        if g < blend:
            pose = joined(start, pose, ease(g, 0.0, blend))

        if g > chain:
            home = ease(g, chain, length)
            pose = stepped(pose, sources.guards[hold], home)

            high = OVER_THE_LEG.get(name + hold, OVER_THE_LEG.get(name))

            if high:
                raised(pose, home, high)

        poses.append(pose)

    edged(poses, strike)

    if hold != BOTH:
        return poses

    return two_hands.on_hilt(poses, sources.guards[hold], start if blend > 0.0 else None, sources.guards[hold])


# how far (rad) the sword arm rises on the way home over his legs, by the cut it comes from (of one hold only, when it is told)
OVER_THE_LEG = {"Turning_Cut": 0.3, "Run_Slash_Dual": 0.6}
# the thrust has no clip of theirs: drawn back to the right hip and driven through with the right foot (when, hips (his
# left, up, ahead) and their turn, turn and lean of the chest, sword hand, elbow, blade, stance, other hand)
THRUST = (11, 25, 36, 3.5)


def posed(sources: Sources, hold: str, hips: tuple, hips_turn: float, chest: tuple, hand: tuple, elbow: tuple, blade: tuple, stance: dict, free: tuple) -> Pose:
    rig = sources.rig
    rest = rig.rest_world[1]
    turn = times(about((0, 1, 0), hips_turn), times(about((1, 0, 0), chest[1] * 0.35), rest[rig.at["pelvis"]]))
    pose = on_feet(sources.guards[hold].copy(), np.array(hips), turn, feet_at(rig, stance, stance, {}, 0.0))

    for bone, part in zip(TRUNK, (0.33, 0.66, 1.0)):
        turn = hips_turn + (chest[0] - hips_turn) * part
        pose.lay(bone, times(about((0, 1, 0), turn), times(about((1, 0, 0), chest[1] * (0.35 + 0.65 * part)), times(about((0, 0, 1), chest[2] * part), rest[rig.at[bone]]))))

    pose.hand("r", hand, elbow, blade)

    if hold == "_Free":
        pose.hand("l", free, (0.6, -0.3, -0.4), (0.5, 0.2, 0.6))

    return sources.grip(pose)


def thrust(sources: Sources, start: Pose, hold: str) -> list:
    _, chain, length, _ = THRUST
    drawn = posed(sources, hold, (-0.06, 0.7, -0.2), -0.35, (-0.6, 0.1, 0.0), (-0.42, 1.02, -0.36), (-0.4, 0.1, -1.0), (0.18, 0.06, 1.0), LEFT_AHEAD, (0.3, 1.2, 0.35))
    drive = posed(sources, hold, (0.02, 0.58, 0.12), 0.75, (1.3, 0.22, 0.0), (-0.04, 1.2, 0.98), (-0.3, -1.0, 0.0), (0.03, 0.02, 1.0), RIGHT_AHEAD, (0.35, 1.2, -0.55))
    after = posed(sources, hold, (0.02, 0.61, 0.1), 0.7, (1.2, 0.16, 0.0), (-0.05, 1.2, 0.94), (-0.3, -1.0, 0.0), (0.03, 0.03, 1.0), RIGHT_AHEAD, (0.4, 1.12, -0.5))
    keys = ((0.0, start, 1.0), (5.0, drawn, 0.0), (11.0, drive, 1.9), (13.0, drive, 1.0), (chain, after, 0.0), (length, sources.guards[hold], 0.0))
    moves = STEPS["Driving_Thrust"][1]
    poses = []

    for g in frames_of(length):
        at = max(index for index, key in enumerate(keys[:-1]) if key[0] <= g + 1e-6)
        (one, before, _), (two, then, power) = keys[at], keys[at + 1]
        share = (g - one) / (two - one)
        pose = stepped(before, then, ease(share) if power == 0.0 else share ** power)

        if at == 0:
            raised(pose, share)

        if keys[0][0] < g < keys[2][0]:
            on_feet(pose, pose.place("pelvis"), pose.turn("pelvis"), feet_at(sources.rig, LEFT_AHEAD, RIGHT_AHEAD, moves, g))

        poses.append(watching(pose))

    return poses


# the last cut of each combo and the way back after it (features/player/combo_finish.gd): from this frame of the cut its
# held end goes on for HELD frames, then he gathers the blade, flicks it clean and settles in the guard, as the finish of
# every sword does (tools_src/sword_finish.py; from its frame GATHERED on it is that clip)
FINISHES = {
    "Chop_High": ("Finish_Chop", 15.0), "Driving_Thrust": ("Finish_Thrust", 15.0), "Falling_Backhand": ("Finish_Backhand", 17.0), "Great_Chop_High": ("Finish_Great", 19.0),
}
HELD, GATHERED, SETTLED = 10.0, 17.0, 36.0


def finish(sources: Sources, name: str, blow: list, hold: str) -> list:
    held_at = FINISHES[name][1]
    theirs = sources.flick[hold]
    poses = []

    for g in frames_of(SETTLED):
        if g < HELD:
            poses.append(blow[round((held_at + g) * RATE / FPS)].copy())
        elif g < GATHERED:
            poses.append(stepped(blow[round((held_at + HELD) * RATE / FPS)], sources.rig.pose(theirs, GATHERED), ease(g, HELD, GATHERED)))
        else:
            poses.append(sources.rig.pose(theirs, g))

    return second_waits(sources, "", poses, poses[0].copy()) if hold == "_Dual" else poses


def second_waits(sources: Sources, name: str, poses: list, start: Pose) -> list:
    """The cut with a second weapon waiting in the left hand."""
    # not at the top: it takes from this module, and each would wait for the other
    import twin_wait

    gives, aside = SECOND.get(name, (twin_wait.GIVES_WAY, ()))

    return twin_wait.waiting(poses, "l", twin_wait.Stance(sources.guards["_Dual"]), RATE, gives, aside, start)


def off_the_floor(poses: list, length: float, clear: float) -> list:
    """The point goes no nearer than clear to the floor: the wrist lifts the blade as much as it takes."""
    made = [pose.copy() for pose in poses]

    for pose in made:
        place, turn = pose.place("hand_r"), pose.turn("hand_r")
        grip, way = place + carried(turn, np.array((0.0, 0.08, 0.0))), carried(turn, np.array((0.0, 0.0, 1.0)))
        least = (clear - grip[1]) / length

        if way[1] < least < 1.0:
            level = unit(way * (1.0, 0.0, 1.0)) * np.sqrt(1.0 - least * least)
            pose.lay("hand_r", times(between(way, level + np.array((0.0, least, 0.0))), turn))

    return made


def built(sources: Sources, hold: str) -> dict:
    """{name: poses} of the cuts in that hold; the end of a name says the hold and then the length of the blade."""
    clips, ends, guard = {}, [], sources.guards[hold]
    end = "" if hold == BOTH else hold
    routes, alone = (GREAT_ROUTES, GREAT_ALONE) if hold == BOTH else (ROUTES, ALONE)

    def made(name: str, start: Pose) -> list:
        poses = thrust(sources, start, hold) if name == "Driving_Thrust" else made_cut(sources, name, start, hold)
        clips[name + end] = second_waits(sources, name, poses, None if name in alone else start) if hold == "_Dual" else poses

        return clips[name + end]

    for route in routes:
        held = guard

        for name in route:
            poses = made(name, held)
            held = poses[round((THRUST if name == "Driving_Thrust" else CUTS[name])[1] * RATE / FPS)]

            if name in FINISHES:
                clips[FINISHES[name][0] + end] = finish(sources, name, poses, hold)

        ends.append(held)

    # the combos follow one another
    for route, held in zip(routes, ends[-1:] + ends[:-1]):
        made(route[0] + ON, held)

    for name, feet in alone.items():
        made(name, on_feet(guard.copy(), guard.place("pelvis"), guard.turn("pelvis"), feet_at(sources.rig, feet, feet, {}, 0.0)))

    lengths = {name + long: off_the_floor(poses, *blade) for long, blade in LENGTHS.items() for name, poses in clips.items()}
    lengths.update({name: off_the_floor(lengths[name], *ON_THE_BELT) for name in clips})

    # the wrist that lifts the point takes the hilt out of the other hand
    return {name: two_hands.again(poses, guard) for name, poses in lengths.items()} if hold == BOTH else lengths


# the blade must not go through these (from bone, to bone, how thick, m)
BODY = {
    "head": (("Head", (0.0, 0.03, 0.03)), ("Head", (0.0, 0.17, 0.02)), 0.1), "trunk": (("spine_01", None), ("neck_01", None), 0.14),
    "thigh_l": (("thigh_l", None), ("calf_l", None), 0.075), "thigh_r": (("thigh_r", None), ("calf_r", None), 0.075),
    "calf_l": (("calf_l", None), ("foot_l", None), 0.055), "calf_r": (("calf_r", None), ("foot_r", None), 0.055),
    "arm_l": (("lowerarm_l", None), ("hand_l", None), 0.045), "upper_l": (("upperarm_l", (0.0, 0.1, 0.0)), ("lowerarm_l", None), 0.045),
}


def point_of(pose: Pose, end: tuple) -> np.ndarray:
    bone, offset = end

    return pose.place(bone) if offset is None else pose.place(bone) + carried(pose.turn(bone), np.array(offset))


def nearest(pose: Pose, length: float) -> dict:
    """How far (m) the blade is from each part of the body; below 0 it goes through it."""
    turn, hand = pose.turn("hand_r"), pose.place("hand_r")
    share = np.linspace(0.12, 1.0, 30)[:, None]
    blade = hand + carried(turn, np.array((0.0, 0.08, 0.0))) + carried(turn, np.array((0.0, 0.0, 1.0))) * length * share
    found = {}

    for part, (one, two, thick) in BODY.items():
        a, b = point_of(pose, one), point_of(pose, two)
        bone = a + (b - a) * np.linspace(0.0, 1.0, 20)[:, None]
        found[part] = np.sqrt(((blade[:, None] - bone[None]) ** 2).sum(-1)).min() - thick

    return found


def measured(name: str, poses: list, strike: float, chain: float, length: float) -> None:
    tips, turns, hips, feet, touched = [], [], [], [], {}

    for index, pose in enumerate(poses):
        turn = pose.turn("hand_r")
        tips.append(pose.place("hand_r") + carried(turn, np.array((0.0, 0.08, length))))
        side = pose.place("upperarm_l") - pose.place("upperarm_r")
        turns.append(np.degrees(np.arctan2(side[0], side[2])))
        hips.append(pose.place("pelvis")[1])
        feet.append(min(pose.place(f"ball_{side}")[1] for side in SIDES))

        if index % 4 == 0:
            for part, far in nearest(pose, length).items():
                if far < 0.0 and far < touched.get(part, (0.0, 0))[0]:
                    touched[part] = (far, index * FPS / RATE)

    tips, at = np.array(tips), round(strike * RATE / FPS)
    pace = np.linalg.norm(np.diff(tips, axis=0), axis=1)[:at]
    slow = np.flatnonzero(pace < 0.3 * pace.max())
    lead = (at - (slow[-1] if len(slow) else 0)) / RATE
    turn = np.unwrap(np.radians(turns))[: round(chain * RATE / FPS)]
    blade = carried(poses[at].turn("hand_r"), np.array((0.0, 0.0, 1.0)))
    speed = np.linalg.norm(np.diff(tips, axis=0), axis=1) * RATE
    print(f"{name:24s} shoulders {np.degrees(np.ptp(turn)):4.0f}  hips {min(hips):.2f}  point: lowest {tips[:, 1].min():5.2f}, at the strike {tips[at].round(2)} way {blade.round(2)}, fastest {speed.max():3.0f} m/s at {speed.argmax() * FPS / RATE:g}, cuts from {lead:.3f} s before"
        f"  lower foot {max(feet) - 0.0152:.2f}" + "".join(f"  THROUGH {part} {far:.2f} at {when:g}" for part, (far, when) in touched.items()))


def main() -> None:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else CLIPS / "sword_flow.glb"
    sources = Sources()
    clips = {name: poses for hold in GUARDS for name, poses in built(sources, hold).items()}

    for name, poses in clips.items():
        plain = name.removesuffix("_Long").removesuffix("_Free").removesuffix("_Dual")
        strike, chain = THRUST[:2] if plain == "Driving_Thrust" else CUTS.get(plain, (GATHERED + 3.0, SETTLED))[:2]
        measured(name, poses, strike, chain, LENGTHS["_Long" if name.endswith("_Long") else ""][0])

    every = round(RATE / FILE_RATE)
    write(out, sources.rig, {name: [pose.shift((0.0, -SOLE_LIFT, 0.0)) for pose in poses[::every]] for name, poses in clips.items()}, FILE_RATE)
    print(f"{out} {out.stat().st_size / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
