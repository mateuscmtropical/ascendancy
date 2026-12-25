"""The great sword of the forsworn knight (the second and third phases of his fight), in the channels of
sword_rig.py. Baked by boss_knight_moves.py into art/animations/boss_knight.glb.

Not the bandit's blows made faster: a great sword carried on the shoulder, and the weight of the body in every blow
(the owner, 2026-12-21: few variations, strange fluidity). Each one goes in the same order: the weight goes back
and winds up (COCK), the front foot lands and the hips open while the blade still trails behind (DRIVE), the blade
crosses (HIT), and the body is dragged on after it and sinks (SINK) before it can lift the blade again. The daggers
do the opposite (knight_dagger_moves.py).

The strike of each blow falls on the frame of features/floor/knight_moves.gd (seconds x 30);
tests/unit/test_boss_knight.gd holds the lengths together. Numbers of the Claude, the owner did not choose them.
"""

from mathutils import Vector

from heavy_holds import (
    CHARGED_HIT, CHARGED_HOLD, CHARGED_HOLD_END, CHARGED_THROUGH, GUARD_HEAVY, HEAVY1_COCK, HEAVY1_HIT, HEAVY1_HOLD,
    HEAVY1_THROUGH, HEAVY2_COCK, HEAVY2_HIT, HEAVY2_HOLD, HEAVY2_HOLD_END, HEAVY2_THROUGH, HEAVY_RECOVER,
    RAISE_TO_SHOULDER,
)
from knight_dagger_moves import CROSS_COCK, CROSS_HIT, CROSS_THROUGH, FEET_BACK_D, FEET_HOME_D, GUARD_D, PUT_AWAY, REACH_BACK, both_arms
from sword_holds import (
    ELBOWS_DOWN, FEET_BACK, FEET_HOME, GREAT3_LAG, GREAT3_RISING, GREAT3_TOP, GREAT_HEAVY_RECOVER,
    GREAT_HEAVY_TOP, GUARD_2H, PLUNGE_TUCK_2H, PLUNGE_UP_2H, THRUST_2H_LONG_COCK, THRUST_2H_LONG_HIT,
    THRUST_2H_LONG_HOLD, pose,
)
from sword_rig import DUAL, HILT_SPACING, TWO_HANDS, P, T

# ---------------------------------------------------------------------------------------------------------------
# Poses out of the blows
# ---------------------------------------------------------------------------------------------------------------
# On one knee, the blade laid out ahead with its point on the ground, the head bowed.
KNEEL = pose(
    GUARD_2H, pelvis=P(0.0, -0.10, -0.46), hips=T(-8, 10), chest=T(-4, 26), head=T(0, 30),
    sword=P(0.04, 0.44, -0.20), blade=P(0.02, 0.86, -0.12),
    foot_l=P(-0.11, 0.36, 0.0), sole_l=T(6), foot_r=P(0.15, -0.40, 0.0), sole_r=T(-12, 62), **ELBOWS_DOWN,
)
KNEEL_BREATH = pose(KNEEL, chest=T(-4, 28), head=T(0, 32), pelvis=P(0.0, -0.10, -0.465))
KNEEL_LOOK = pose(KNEEL, chest=T(-4, 14), head=T(0, -8))
# getting up: the weight goes over the front foot, the blade still low
PUSH_UP = pose(KNEEL, pelvis=P(0.0, 0.12, -0.26), hips=T(-10, 22), chest=T(-8, 30), head=T(0, -4), sole_r=T(-20, 45))
# the blade swung round low to the right before it climbs to the shoulder
SWEEP_LOW = pose(
    GUARD_2H, hips=T(-30, 8), chest=T(-48, 12), head=T(14, 0), sword=P(0.22, 0.34, -0.20), blade=P(0.55, 0.60, 0.20),
    **ELBOWS_DOWN,
)
# the held overhead: still climbing while it waits, the head fixed on the prey
TOWER = pose(GREAT_HEAVY_TOP, pelvis=P(0.0, -0.04, -0.06), chest=T(-20, -30), head=T(0, 14))
# dug into the ground after it, pulling at the hilt
STUCK = pose(CHARGED_HOLD, pelvis=P(0.0, 0.40, -0.44), chest=T(4, 30), head=T(0, -6))
TUG = pose(STUCK, pelvis=P(0.0, 0.32, -0.40), chest=T(0, 20))
# gathered before the leap
CROUCH = pose(
    GUARD_HEAVY, pelvis=P(0.0, -0.10, -0.40), hips=T(-20, 24), chest=T(-18, 34), head=T(0, -14), sole_r=T(-30, 45),
)
# the oath: the blade upright before the face, the head bowed to it, then both arms as high as they go
SALUTE = pose(
    GUARD_2H, pelvis=P(0.0, 0.0, -0.05), hips=T(-6, 0), chest=T(-4, 4), head=T(0, 22),
    sword=P(0.02, 0.36, 0.00), blade=P(0.0, 0.06, 1.0), foot_l=P(-0.06, 0.10, 0.0), foot_r=P(0.08, -0.08, 0.0), sole_r=T(-20), **ELBOWS_DOWN,
)
SALUTE_HIGH = pose(GREAT3_TOP, pelvis=P(0.0, 0.0, -0.02), chest=T(-6, -22), head=T(0, -22), blade=P(0.0, -0.10, 1.0))
# struck out of his posture: thrown back, then down on the knee, leaning on the hilt
REEL = pose(
    GUARD_2H, pelvis=P(0.05, -0.26, -0.14), hips=T(-34, -14), chest=T(-50, -26, -10), head=T(-10, -22, -6),
    sword=P(0.18, 0.28, -0.20), blade=P(0.45, 0.50, 0.72), foot_r=P(0.20, -0.52, 0.0), sole_r=T(-40, 10), **ELBOWS_DOWN,
)
SLUMP = pose(KNEEL, pelvis=P(0.03, -0.16, -0.48), chest=T(-18, 36, -6), head=T(-8, 34))
SLUMP_BREATH = pose(SLUMP, chest=T(-16, 28, -5), head=T(-6, 20))
# dead on both knees, folded over the hilt
BOTH_KNEES = pose(
    KNEEL, pelvis=P(0.0, -0.16, -0.50), hips=T(0, 4), chest=T(0, 22), head=T(0, 26),
    foot_l=P(-0.10, -0.34, 0.0), sole_l=T(6, 70), foot_r=P(0.10, -0.36, 0.0), sole_r=T(-6, 70),
)
FOLDED = pose(BOTH_KNEES, hips=T(0, 22), chest=T(4, 56, 4), head=T(0, 46), sword=P(0.05, 0.36, -0.28))

# out of breath after a chain of the last phase: hung over the blade, the point on the ground, the back heaving
WINDED = pose(
    GUARD_2H, pelvis=P(0.0, 0.04, -0.34), hips=T(-14, 14), chest=T(-10, 44), head=T(0, 24),
    sword=P(0.05, 0.42, -0.22), blade=P(0.02, 0.95, 0.05), foot_l=P(-0.12, 0.42, 0.0), sole_r=T(-35, 20), **ELBOWS_DOWN,
)
WINDED_BREATH = pose(WINDED, pelvis=P(0.0, 0.03, -0.31), chest=T(-10, 33), head=T(0, 12))

# ---------------------------------------------------------------------------------------------------------------
# The blows: back, drive, hit, sink
# ---------------------------------------------------------------------------------------------------------------
# A: from the right shoulder down across to the left
COCK_A = pose(
    HEAVY1_COCK, pelvis=P(0.06, -0.15, -0.21), hips=T(-62, 2), chest=T(-108, -4, -9), head=T(-6, 4), foot_l=P(-0.12, 0.36, 0.0),
)
COCK_A_DEEP = pose(COCK_A, pelvis=P(0.07, -0.18, -0.25), chest=T(-115, -4, -9))
DRIVE_A = pose(
    COCK_A, pelvis=P(0.02, 0.18, -0.27), hips=T(-14, 14), chest=T(-88, 10, -8), head=T(0, 6), foot_l=P(-0.10, 0.70, 0.0),
    sole_l=T(6), sole_r=T(-28, 28),
)
HIT_A = pose(HEAVY1_HIT, pelvis=P(-0.01, 0.32, -0.33), hips=T(8, 16), chest=T(20, 34, 5), foot_l=P(-0.10, 0.74, 0.0))
THROUGH_A = pose(HEAVY1_THROUGH, pelvis=P(-0.05, 0.42, -0.40), hips=T(30, 18), chest=T(66, 42, 8), foot_l=P(-0.10, 0.78, 0.0))
SINK_A = pose(HEAVY1_HOLD, pelvis=P(-0.06, 0.43, -0.46), hips=T(34, 20), chest=T(74, 47, 9), foot_l=P(-0.10, 0.78, 0.0))
# B: back from the left shoulder across to the right, the back foot coming up under him
COCK_B = pose(
    HEAVY2_COCK, pelvis=P(-0.08, 0.12, -0.25), hips=T(46, 8), chest=T(102, 20, 9), head=T(12, 4), foot_l=P(-0.10, 0.70, 0.0),
    foot_r=P(0.19, -0.20, 0.08),
)
DRIVE_B = pose(COCK_B, pelvis=P(0.01, 0.32, -0.30), hips=T(8, 14), chest=T(82, 24, 8), foot_r=P(0.22, 0.02, 0.0), sole_r=T(-28))
LAG_B = {"blade": P(-0.8, -0.15, 0.6)}
HIT_B = pose(HEAVY2_HIT, pelvis=P(0.06, 0.38, -0.33), chest=T(-12, 36, -4), foot_l=P(-0.10, 0.70, 0.0), foot_r=P(0.22, 0.02, 0.0))
THROUGH_B = pose(HEAVY2_THROUGH, pelvis=P(0.10, 0.38, -0.38), chest=T(-62, 40, -7), foot_l=P(-0.10, 0.70, 0.0), foot_r=P(0.22, 0.02, 0.0))
SINK_B = pose(HEAVY2_HOLD, pelvis=P(0.11, 0.38, -0.44), hips=T(-42, 20), chest=T(-72, 44, -8), foot_l=P(-0.10, 0.70, 0.0), foot_r=P(0.22, 0.02, 0.0))
# overhead: the hips fall first, the blade still hanging down his back
DRIVE_C = pose(TOWER, pelvis=P(0.0, 0.28, -0.20), hips=T(-6, 6), chest=T(-14, -22), foot_l=P(-0.08, 0.88, 0.0), sole_l=T(4), sole_r=T(-25, 38))
SINK_C = pose(CHARGED_HOLD, pelvis=P(0.0, 0.50, -0.48), chest=T(5, 36))
# the spin: wound low to the right, then the blade flung level with the arms long; the turn itself is the model's
SPIN_COCK = pose(
    HEAVY1_COCK, pelvis=P(0.06, -0.10, -0.34), hips=T(-46, 12), chest=T(-92, 18, -4), head=T(-4, 2),
    sword=P(0.30, 0.22, -0.14), blade=P(0.90, -0.40, 0.05), elbow_r=P(1.0, -0.4, -0.3),
)
SPIN_OUT = pose(
    HEAVY1_HIT, pelvis=P(0.0, 0.02, -0.30), hips=T(-6, 10), chest=T(6, 14), head=T(10, 2),
    sword=P(0.10, 0.48, -0.12), blade=P(0.25, 0.95, -0.02), foot_l=P(-0.18, 0.32, 0.0), foot_r=P(0.22, -0.28, 0.0), sole_r=T(-30, 20),
)
SPIN_SINK = pose(SPIN_OUT, pelvis=P(-0.03, 0.10, -0.40), hips=T(24, 18), chest=T(48, 32, 4), sword=P(0.02, 0.45, -0.18), blade=P(-0.70, 0.65, -0.10))
# the thrust drawn back by the trunk and the hips: turned this far, the hilt held before the belt is already behind the
# body, and the left forearm stays out of the belly (pulled to the hip as the hero's, it went 18 cm in)
THRUST_COCK = pose(
    THRUST_2H_LONG_COCK, pelvis=P(0.02, -0.04, -0.27), chest=T(-74, 8, -4), sword=P(0.15, 0.41, -0.26), blade=P(-0.09, 1.0, 0.13),
    elbow_r=P(0.8, -0.5, -0.3), elbow_l=P(-0.67, -0.13, -0.63),
)
THRUST_DEEP = pose(THRUST_COCK, pelvis=P(0.03, -0.12, -0.32))
THRUST_ROUND = {"sword": P(0.15, 0.44, -0.28)}
# level with the chest: the hero's own (sword_holds.py) points higher
THRUST_LEVEL = pose(THRUST_2H_LONG_HIT, sword=P(0.03, 0.52, -0.08), blade=P(-0.03, 1.0, 0.02))
THRUST_HELD = pose(THRUST_2H_LONG_HOLD, sword=P(0.03, 0.54, -0.09), blade=P(-0.03, 1.0, 0.02))
# reaped at the shins, from the left
REAP_COCK = pose(COCK_B, pelvis=P(-0.06, 0.06, -0.40), hips=T(40, 18), chest=T(92, 36, 6), head=T(10, -10), sword=P(-0.04, 0.36, 0.02), blade=P(-0.80, -0.20, 0.45))
REAP_DRIVE = pose(REAP_COCK, pelvis=P(0.0, 0.26, -0.44), hips=T(8, 22), chest=T(74, 40, 5), foot_r=P(0.22, 0.02, 0.0), sole_r=T(-28))
REAP_HIT = pose(HIT_B, pelvis=P(0.04, 0.34, -0.50), hips=T(-4, 24), chest=T(-8, 52, -2), head=T(0, -14), sword=P(0.05, 0.44, -0.08), blade=P(-0.15, 0.98, 0.08))
REAP_SINK = pose(SINK_B, pelvis=P(0.09, 0.34, -0.52), hips=T(-40, 24), chest=T(-66, 50, -6), head=T(-18, -8))
# dragged up from the ground on the right, the whole body standing up under it
DRAG = pose(
    COCK_A, pelvis=P(0.06, -0.08, -0.37), hips=T(-48, 20), chest=T(-80, 32, -4), head=T(-2, -10),
    sword=P(0.32, 0.18, -0.26), blade=P(0.92, -0.20, -0.20), elbow_r=P(1.0, -0.4, -0.2), foot_l=P(-0.12, 0.42, 0.0),
)
DRAG_DEEP = pose(DRAG, pelvis=P(0.07, -0.11, -0.41), chest=T(-88, 34, -4))
DRAG_DRIVE = pose(DRAG, pelvis=P(0.02, 0.16, -0.38), hips=T(-10, 18), chest=T(-60, 28, -4), foot_l=P(-0.10, 0.66, 0.0), sole_r=T(-28, 25))
UP_HIT = pose(
    HEAVY1_HIT, pelvis=P(0.0, 0.28, -0.20), hips=T(8, 4), chest=T(14, 6, -4), head=T(4, 0), sword=P(0.05, 0.46, 0.0), blade=P(0.05, 0.92, 0.38),
    foot_l=P(-0.10, 0.70, 0.0), sole_r=T(-24, 34),
)
UP_THROUGH = pose(UP_HIT, pelvis=P(-0.03, 0.30, -0.09), hips=T(22, -4), chest=T(34, -16, -6), sword=P(-0.02, 0.32, 0.26), blade=P(-0.30, 0.25, 0.92), elbow_l=P(-0.9, 0.3, -0.2))
UP_HOLD = pose(UP_THROUGH, pelvis=P(-0.03, 0.28, -0.11), hips=T(26, -4), chest=T(42, -18, -6), sword=P(-0.03, 0.28, 0.28), blade=P(-0.42, 0.0, 0.90))

# ---------------------------------------------------------------------------------------------------------------
# The two weapons within one blow (the last phase): both arms are keyed (DUAL hold), so with the great sword in the
# hands the left wrist is put on its hilt
# ---------------------------------------------------------------------------------------------------------------
RIGHT_SHOULDER = P(0.17, 0.0, 0.0)
PALM_APART = 0.04


def on_hilt(held: dict) -> dict:
    """`held` with the left hand on the hilt below the right one (what the TWO_HANDS hold solves by itself)."""
    blade = held["blade"].normalized()
    reach = (held["sword"] - RIGHT_SHOULDER).normalized()
    across = (reach - blade * reach.dot(blade)).normalized().cross(blade)

    return {**held, "shield": held["sword"] - blade * HILT_SPACING - across * PALM_APART, "face": Vector(blade)}


# the sword thrown over the shoulder onto his back, the left hand already at its dagger
STOW = pose(REACH_BACK, pelvis=P(0.0, -0.06, -0.20), chest=T(-20, 6, 4), shield=PUT_AWAY["shield"], face=PUT_AWAY["face"], elbow_l=PUT_AWAY["elbow_l"])
AT_HIPS = pose(PUT_AWAY, pelvis=P(0.0, -0.06, -0.34), hips=T(-10, 14), chest=T(-8, 28), head=T(0, -6), foot_l=P(-0.10, 0.30, 0.0), sole_r=T(-30, 25))
# ripped out of the sheaths straight into the cut
RIP_HIT = pose(
    CROSS_HIT, pelvis=P(0.0, 0.26, -0.28), chest=T(0, 22), **both_arms(P(0.12, 0.46, -0.06), P(-0.10, 0.92, 0.34), P(0.8, -0.3, -0.6)),
)
RIP_OUT = pose(RIP_HIT, pelvis=P(0.0, 0.28, -0.22), chest=T(0, 4), **both_arms(P(0.40, 0.22, 0.14), P(0.35, 0.25, 0.90), P(0.9, -0.4, -0.2)))
# the daggers dropped into the sheaths, the hand over the shoulder, and up with the blade
REACH_LOW = pose(REACH_BACK, pelvis=P(0.0, -0.10, -0.38), hips=T(-18, 20), chest=T(-22, 26, 4), head=T(0, -14), foot_l=P(-0.11, 0.34, 0.0), sole_r=T(-30, 42))
LEAP_TOP, LEAP_TUCK = on_hilt(PLUNGE_UP_2H), on_hilt(PLUNGE_TUCK_2H)

# ---------------------------------------------------------------------------------------------------------------
# The clips, named after the moves of knight_moves.gd
# ---------------------------------------------------------------------------------------------------------------
CUT_A = [(14, COCK_A), (20, COCK_A_DEEP), (24, DRIVE_A), (27, HIT_A), (30.5, THROUGH_A), (35, SINK_A)]
OVERHEAD_AFTER = [(0, CHARGED_HIT), (3, CHARGED_THROUGH), (9, SINK_C), (18, STUCK)]
BACK_TO_SHOULDER = [(0, CHARGED_HOLD_END), (6, GREAT_HEAVY_RECOVER), (10, RAISE_TO_SHOULDER), (12, FEET_HOME), (15, GUARD_HEAVY)]


def at(frame: float, keys: list) -> list:
    """The keys moved to start at `frame`."""
    return [(frame + time, key) for time, key in keys]


CLIPS = {
    "Waiting_Loop": [(0, KNEEL), (55, KNEEL_BREATH), (110, KNEEL)],
    "Rise": [
        (0, KNEEL), (14, KNEEL_LOOK), (24, KNEEL_LOOK), (38, PUSH_UP), (50, SWEEP_LOW), (62, RAISE_TO_SHOULDER), (72, GUARD_HEAVY),
    ],
    # 0.9 and 1.65 s
    "cross_cuts": [
        (0, GUARD_HEAVY), *CUT_A, (42, COCK_B), (46, DRIVE_B), (48, LAG_B), (49.5, HIT_B), (53, THROUGH_B), (58.5, SINK_B),
        (66, HEAVY2_HOLD_END), (73, FEET_BACK), (78, RAISE_TO_SHOULDER), (80, FEET_HOME), (85, GUARD_HEAVY),
    ],
    # 1.35 s
    "held_overhead": [
        (0, GUARD_HEAVY), (10, GREAT3_RISING), (18, GREAT3_TOP), (34, TOWER), (37.5, DRIVE_C), (39, GREAT3_LAG), *at(40.5, OVERHEAD_AFTER),
        (65, TUG), (69, STUCK), *at(76, BACK_TO_SHOULDER),
    ],
    # 0.95 s
    "lunging_thrust": [
        (0, GUARD_HEAVY), (8, SWEEP_LOW), (13, THRUST_ROUND), (19, THRUST_COCK), (24, THRUST_DEEP),
        (26.5, {"pelvis": P(0.01, 0.24, -0.34), "hips": T(-14, 16)}), (28.5, THRUST_LEVEL), (33, THRUST_HELD),
        (45, THRUST_HELD), (51, HEAVY_RECOVER), (56, RAISE_TO_SHOULDER), (61, GUARD_HEAVY),
    ],
    # 0.9 s; the model turns right round between 0.7 and 1.1 s (KnightModel.SPIN_SECONDS)
    "wide_spin": [
        (0, GUARD_HEAVY), (14, SPIN_COCK), (20, pose(SPIN_COCK, chest=T(-99, 18, -4))), (24, SPIN_OUT), (32, SPIN_OUT), (36, SPIN_SINK),
        (47, SPIN_SINK), (53, HEAVY_RECOVER), (58, RAISE_TO_SHOULDER), (63, GUARD_HEAVY),
    ],
    # 0.85 s
    "low_reap": [
        (0, GUARD_HEAVY), (14, REAP_COCK), (19, pose(REAP_COCK, chest=T(98, 37, 6))), (22.5, REAP_DRIVE), (24, LAG_B), (25.5, REAP_HIT),
        (34.5, REAP_SINK), (43, REAP_SINK), (50, HEAVY2_HOLD_END), (55, FEET_BACK), (60, RAISE_TO_SHOULDER), (62, FEET_HOME), (66, GUARD_HEAVY),
    ],
    # 0.85 s
    "rising_cleave": [
        (0, GUARD_HEAVY), (14, DRAG), (19, DRAG_DEEP), (22.5, DRAG_DRIVE), (25.5, UP_HIT), (29, UP_THROUGH), (34.5, UP_HOLD), (42, UP_HOLD),
        (50, FEET_BACK), (54, RAISE_TO_SHOULDER), (57, FEET_HOME), (62, GUARD_HEAVY),
    ],
    # 0.9, 1.55 and 2.6 s: the last one late
    "broken_vow": [
        (0, GUARD_HEAVY), *CUT_A, (40, COCK_B), (43, DRIVE_B), (45, LAG_B), (46.5, HIT_B), (50, THROUGH_B), (54, SINK_B), (61, GREAT3_RISING),
        (67, GREAT3_TOP), (73, TOWER), (75.5, DRIVE_C), (76.5, GREAT3_LAG), *at(78, OVERHEAD_AFTER), *at(102, BACK_TO_SHOULDER),
    ],
    # 1.15 s, in the air from 0.6 s
    "falling_judgement": [
        (0, GUARD_HEAVY), (10, CROUCH), (16, pose(CROUCH, pelvis=P(0.0, -0.13, -0.46))), (20, PLUNGE_UP_2H), (26, PLUNGE_TUCK_2H),
        (31, PLUNGE_UP_2H), *at(34.5, OVERHEAD_AFTER), *at(60, BACK_TO_SHOULDER),
    ],
    # the burst at 1.5 s
    "Vow": [
        (0, GUARD_HEAVY), (8, REEL), (18, SALUTE), (30, SALUTE), (39, SALUTE_HIGH), (43, SALUTE_HIGH), (45, CHARGED_HIT),
        (48, CHARGED_THROUGH), (60, STUCK), (67, CHARGED_HOLD_END), (71, GREAT_HEAVY_RECOVER), (74, RAISE_TO_SHOULDER), (76, FEET_HOME), (78, GUARD_HEAVY),
    ],
    "Winded": [
        (0, GUARD_HEAVY), (8, WINDED), (17, WINDED_BREATH), (27, WINDED), (36, WINDED_BREATH), (44, WINDED), (51, RAISE_TO_SHOULDER), (57, GUARD_HEAVY),
    ],
    "Broken": [
        (0, GUARD_HEAVY), (4, REEL), (9, REEL), (17, SLUMP), (30, SLUMP_BREATH), (42, SLUMP), (52, KNEEL_LOOK), (60, PUSH_UP),
        (66, SWEEP_LOW), (72, GUARD_HEAVY),
    ],
    "Death": [
        (0, GUARD_HEAVY), (5, REEL), (14, REEL), (28, KNEEL_LOOK), (42, BOTH_KNEES), (54, BOTH_KNEES), (72, FOLDED), (84, FOLDED),
    ],
}
CUTS = {"cross_cuts", "held_overhead", "low_reap", "rising_cleave", "broken_vow", "falling_judgement"}
# the clips that go from both hands on the hilt to a weapon in each, or back: (frame, hold)
HOLDS = {"drawn_fangs": ((0, TWO_HANDS), (2, DUAL)), "drawn_judgement": ((0, DUAL), (19, TWO_HANDS))}
# frames each weapon leaves the hands and the other enters them (KnightModel.SWAPS)
SWAPS = {"drawn_fangs": (8, 15), "drawn_judgement": (8, 15)}
SWAP_CLIPS = {
    # 0.85 and 1.2 s: the sword onto the back, the daggers ripped out of the sheaths
    "drawn_fangs": [
        (0, on_hilt(GUARD_HEAVY)), (7, STOW), (9, STOW), (14, AT_HIPS), (17, AT_HIPS), (21, pose(AT_HIPS, pelvis=P(0.0, -0.10, -0.40))),
        (25.5, RIP_HIT), (28.5, RIP_OUT), (32, CROSS_COCK), (36, CROSS_HIT), (39, CROSS_THROUGH), (52, CROSS_THROUGH),
        (60, FEET_BACK_D), (63, FEET_HOME_D), (69, GUARD_D),
    ],
    # 1.2 s, in the air from 0.65 s: the daggers dropped at the hips, the sword off the back and down
    "drawn_judgement": [
        (0, GUARD_D), (7, PUT_AWAY), (9, PUT_AWAY), (14, REACH_LOW), (17, pose(REACH_LOW, pelvis=P(0.0, -0.12, -0.44))), (22, LEAP_TOP),
        (27, LEAP_TUCK), (32, LEAP_TOP), (36, on_hilt(CHARGED_HIT)), (39, on_hilt(CHARGED_THROUGH)), (45, on_hilt(SINK_C)), (54, on_hilt(STUCK)),
        (62, on_hilt(CHARGED_HOLD_END)), (69, {**on_hilt(HEAVY_RECOVER), **FEET_BACK}), (73, on_hilt(RAISE_TO_SHOULDER)), (75, FEET_HOME), (78, on_hilt(GUARD_HEAVY)),
    ],
}
# ---------------------------------------------------------------------------------------------------------------
# The floor (sword_rig.above_floor): the art made the sword 1.415 m long after the poses were keyed with 1.17, and its
# point went up to 48 cm under the ground. A blow may scrape it; where he drives the blade in, or leans on it, the
# point goes a few centimetres down. Numbers of the Claude.
# ---------------------------------------------------------------------------------------------------------------
BLADE_LENGTH = 1.415
SCRAPING = ((0, -0.01),)
PLANTED = ((0, -0.06),)
# a link out of a blow that ends with the point in the ground pulls it out at once
PULLED_OUT = ((0, -0.01), (1, 0.08), (4, 0.05), (7, -0.01))
PLANTED_CLIPS = {"Waiting_Loop", "Rise", "Vow", "Winded", "Broken", "Death", "held_overhead", "falling_judgement", "drawn_judgement"}
# its first two cuts sweep, the last one is driven into the ground
FLOOR_KEYS = {"broken_vow": ((74, -0.01), (79, -0.06))}


def floor_keys(clip: str) -> tuple:
    return FLOOR_KEYS.get(clip, PLANTED if clip in PLANTED_CLIPS else SCRAPING)
