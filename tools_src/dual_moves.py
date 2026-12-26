"""The hero with a weapon in each hand (audit P50, the power stance of Elden Ring), in the channels of sword_rig.py's DUAL
hold: `sword` and `blade` are the right wrist and weapon, `shield` and `face` the left ones. Baked by
build_melee_animations.py next to the other holds.

One guard for every pair, and the game's camera is behind the hero: the elbows stay out and the blades end their way
beside the body, not in front of it, or the back hides the blow (the SEEN lines of a review measure it). The blows of both weapons together are built from the one-handed cuts of sword_moves.py, so
the feet, the hips and the trunk are the ones already approved: where the right arm cuts forehand, the left one does the
backhand of the other side (other_arm), because the trunk turns the same way in both. The mirroring and the hold come
from the forsworn knight (branch chefe/cavaleiro-fases, tools_src/knight_dagger_moves.py). Frames at 30 a second; as in
sword_moves.py a blow starts on the pose the one before it holds at the frame the next may start. Numbers of Claude,
the owner did not choose them.
"""

from mathutils import Vector

import sword_moves
import weapon_moves
from sword_moves import (
    CUT1_COCK, CUT1_HIT, CUT1_HOLD, CUT1_LEAD, CUT1_THROUGH, CUT2_COCK, CUT2_HIT, CUT2_HOLD, CUT2_LEAD, CUT2_THROUGH,
    CUT3_HIT, CUT3_HOLD, CUT3_RISING, CUT3_THROUGH, CUT3_TOP, FEET_BACK, FEET_HOME, FRONT_FOOT_HOME, GUARD, HEAVY_COCK,
    HEAVY_COCK_DEEP, HEAVY_HIT, HEAVY_HOLD, HEAVY_LEAD, HEAVY_THROUGH, PLUNGE_LANDED, PLUNGE_SUNK, RISE_SHARE, RUN_COCK, STEP_BACK,
    THRUST_COCK, THRUST_HIT, THRUST_HOLD, THRUST_LONG_COCK, THRUST_LONG_HIT, THRUST_LONG_HOLD, pose, stepping_in,
)
from sword_rig import DUAL, P, T

OTHER_ARM = {"sword": "shield", "shield": "sword", "blade": "face", "face": "blade", "elbow_r": "elbow_l", "elbow_l": "elbow_r"}
RIGHT_ARM = ("sword", "blade", "elbow_r")
# the feet stay where the blow left them and the arms trail while the body comes up (sword_moves.rising)
KEPT_RISING = ("foot", "sole", *OTHER_ARM)


def other_arm(cut: dict) -> dict:
    """The left arm doing what the right one does in this pose, on its own side."""
    return {OTHER_ARM[channel]: Vector((-value.x, value.y, value.z)) for channel, value in cut.items() if channel in RIGHT_ARM}


def both_arms(right_wrist, right_blade, right_elbow) -> dict:
    """Both arms alike, each on its side."""
    right = {"sword": right_wrist, "blade": right_blade, "elbow_r": right_elbow}

    return {**right, **other_arm(right)}


def rising(held: dict, share: float = RISE_SHARE) -> dict:
    """The body `share` of the way up to the guard, both arms still where the blow left them."""
    return {
        channel: value if channel.startswith(KEPT_RISING) else value.lerp(GUARD_DUAL[channel], share)
        for channel, value in held.items()
    }


# ---------------------------------------------------------------------------------------------------------------
# The guard
# ---------------------------------------------------------------------------------------------------------------
# Side on and low as behind the buckler: the left weapon out ahead and wide of the hip, its point up at the enemy, the
# right one back by the hip as in the one-handed guard, both points up beside the arms. Pointed straight ahead of the chest, which is turned to the right,
# the left blade lay across the belly and the game's camera, behind, never saw it.
GUARD_DUAL = pose(
    GUARD, chest=T(-16, 18), sword=P(0.30, 0.14, -0.36), blade=P(0.02, 0.68, 0.73),
    shield=P(-0.41, 0.27, -0.17), face=P(-0.60, 0.44, 0.67), elbow_l=P(-0.8, -0.6, -0.5),
)
GUARD_DUAL_BREATH = pose(
    GUARD_DUAL, pelvis=P(0.0, -0.03, -0.16), chest=T(-16, 19.5), sword=P(0.30, 0.14, -0.367), shield=P(-0.41, 0.27, -0.177),
)

# ---------------------------------------------------------------------------------------------------------------
# Two swords: both across to the left, both back to the right, both down from overhead crossing
# ---------------------------------------------------------------------------------------------------------------
SWEEP_COCK = pose(CUT1_COCK, **other_arm(CUT2_COCK))
SWEEP_LEAD = {**CUT1_LEAD, "face": P(0.8, -0.2, 0.6)}
# the left blade leads and is past the body when the right one lands: together ahead of the chest the back hid both
SWEEP_AHEAD = {**other_arm(CUT2_HIT), "shield": P(-0.35, 0.43, 0.02), "face": P(-0.10, 0.93, 0.32)}
SWEEP_HIT = pose(CUT1_HIT, **SWEEP_AHEAD)
SWEEP_THROUGH = pose(CUT1_THROUGH, **other_arm(CUT2_THROUGH))
SWEEP_HOLD = pose(CUT1_HOLD, **other_arm(CUT2_HOLD))
SWEEP_HOLD_END = rising(SWEEP_HOLD)

RETURN_COCK = pose(CUT2_COCK, **other_arm(CUT1_COCK))
RETURN_HIT = pose(CUT2_HIT, **other_arm(CUT1_HIT))
RETURN_THROUGH = pose(CUT2_THROUGH, **other_arm(CUT1_THROUGH))
RETURN_HOLD = pose(CUT2_HOLD, **other_arm(CUT1_HOLD))
RETURN_HOLD_END = rising(RETURN_HOLD)
# the left blade comes home low through the front: on its own it took the short way, up across the face
LEFT_HOME = {"shield": P(-0.22, 0.38, -0.24), "face": P(0.30, 0.92, 0.10), "elbow_l": P(-0.6, -0.2, -0.8)}

CROSS_RISING = pose(CUT3_RISING, shield=P(-0.36, 0.14, -0.02), face=P(-0.35, 0.1, 0.9), elbow_l=P(-1.0, -0.4, 0.0))
CROSS_TOP = pose(CUT3_TOP, **both_arms(P(0.25, 0.05, 0.41), P(0.10, -0.72, 0.68), P(0.9, 0.3, 0.3)))
CROSS_LAG = {"blade": P(0.12, -0.5, 0.85), "face": P(-0.12, -0.5, 0.85)}
# the right hand passes over the left one
CROSS_HIT = pose({**CUT3_HIT, **both_arms(P(0.13, 0.46, 0.0), P(-0.25, 0.82, 0.52), P(0.8, -0.2, -0.6))}, shield=P(-0.15, 0.44, -0.08))
CROSS_THROUGH = pose(
    CUT3_THROUGH, sword=P(0.02, 0.46, -0.13), blade=P(-0.62, 0.74, 0.10), elbow_r=P(0.8, 0.0, -0.6),
    shield=P(-0.03, 0.42, -0.24), face=P(0.62, 0.74, 0.02), elbow_l=P(-0.8, 0.0, -0.6),
)
CROSS_HOLD = pose(CROSS_THROUGH, pelvis=CUT3_HOLD["pelvis"], chest=CUT3_HOLD["chest"])
CROSS_HOLD_END = {**rising(CROSS_HOLD, 0.75), "foot_l": P(-0.10, 0.50, 0.0)}

# ---------------------------------------------------------------------------------------------------------------
# Two daggers: scissored shut from outside, flung open, both points driven in
# ---------------------------------------------------------------------------------------------------------------
SCISSOR_COCK = pose(
    GUARD_DUAL, pelvis=P(0.0, -0.08, -0.20), hips=T(-14, 0), chest=T(-10, -6), head=T(0, 4),
    **both_arms(P(0.50, -0.02, 0.14), P(0.15, -0.25, 0.95), P(1.0, -0.4, 0.1)), foot_l=P(-0.11, 0.36, 0.08), sole_l=T(8, -10),
)
SCISSOR_LEAD = {"hips": T(-4, 8), "pelvis": P(0.0, 0.08, -0.22)}
# The trunk stays up and the hands meet at the height of the shoulders, the points up: lower down the back hid both.
SCISSOR_HIT = pose(
    GUARD_DUAL, pelvis=P(0.0, 0.22, -0.27), hips=T(0, 10), chest=T(4, 12), head=T(0, 2),
    **both_arms(P(0.21, 0.42, 0.18), P(-0.25, 0.64, 0.73), P(0.9, 0.0, -0.4)), foot_l=P(-0.10, 0.66, 0.0), sole_r=T(-25, 35),
)
# crossed at the forearms, the right one on top, each dagger up over the other shoulder
SCISSOR_THROUGH = pose(
    SCISSOR_HIT, pelvis=P(0.0, 0.30, -0.29), hips=T(4, 10), chest=T(8, 12), sword=P(-0.06, 0.42, 0.25), blade=P(-0.80, 0.15, 0.58),
    shield=P(0.05, 0.43, 0.15), face=P(0.80, 0.15, 0.58), elbow_r=P(0.9, 0.4, 0.0), elbow_l=P(-0.9, 0.4, -0.1), sole_r=T(-20, 42),
)
SCISSOR_HOLD_END = rising(SCISSOR_THROUGH)

OPEN_COCK = pose(
    SCISSOR_HOLD_END, pelvis=P(0.0, 0.18, -0.28), hips=T(2, 12), chest=T(6, 14), head=T(0, 0),
    sword=P(-0.05, 0.43, 0.23), blade=P(-0.75, 0.25, 0.61), shield=P(0.04, 0.44, 0.13), face=P(0.75, 0.25, 0.61),
    foot_r=P(0.19, -0.16, 0.07), sole_r=T(-25, 10),
)
OPEN_HIT = pose(
    OPEN_COCK, pelvis=P(0.0, 0.26, -0.22), hips=T(-4, 8), chest=T(-4, 12), head=T(0, 4),
    **both_arms(P(0.30, 0.43, 0.12), P(0.05, 0.75, 0.66), P(0.8, -0.3, -0.5)), foot_r=P(0.20, -0.08, 0.0), sole_r=T(-30),
)
OPEN_THROUGH = pose(
    OPEN_HIT, pelvis=P(0.0, 0.28, -0.19), hips=T(-10, 2), chest=T(-10, 0),
    **both_arms(P(0.52, 0.15, -0.06), P(0.48, 0.74, 0.46), P(0.8, -0.6, -0.3)), sole_r=T(-34),
)
OPEN_HOLD_END = rising(OPEN_THROUGH)

# The fists wider than the shoulders and as high, the points up from cock to thrust: driven in from the hips, between the
# elbows, both daggers hid behind the back.
STAB_COCK = pose(
    THRUST_COCK, pelvis=P(0.0, 0.02, -0.30), hips=T(-6, 10), chest=T(-4, 10), head=T(0, 0),
    **both_arms(P(0.42, 0.0, -0.02), P(0.18, 0.66, 0.73), P(0.8, -0.9, -0.4)), foot_l=P(-0.10, 0.50, 0.07), sole_l=T(6, -8),
)
STAB_HIT = pose(
    THRUST_HIT, hips=T(0, 12), chest=T(0, 14), head=T(0, 0),
    **both_arms(P(0.36, 0.41, 0.16), P(0.04, 0.78, 0.62), P(1.0, -0.3, -0.2)),
)
STAB_HOLD = pose(STAB_HIT, pelvis=THRUST_HOLD["pelvis"], chest=T(0, 17))
STAB_HOLD_END = {
    **rising(STAB_HOLD, 0.6), **both_arms(P(0.38, 0.33, 0.05), P(0.04, 0.73, 0.68), P(1.0, -0.4, -0.2)), "foot_l": P(-0.10, 0.52, 0.0),
}
# coming home the arms part before they drop: straight back to the guard the crossed forearms brushed the belly
ARMS_PART = both_arms(P(0.38, 0.30, -0.10), P(0.02, 0.72, 0.69), P(1.0, -0.6, -0.1))

# ---------------------------------------------------------------------------------------------------------------
# Two spears: both driven in from the hips, the right one ahead out of the turning trunk, both in the long lunge
# ---------------------------------------------------------------------------------------------------------------
# The shafts pass outside the hips: the butt goes 80 cm back from the fist, and with the trunk turned a shaft pointed
# ahead of the chest lay across the back of the waist, so the trunk stays square or the points make up for its turn. The
# elbows stay up and out from the thrust to the guard: under the hand, the forearm caught up with the shaft's line and
# the fist turned over (155 degrees in a sample).
SPEARS_BACK = both_arms(P(0.38, -0.06, -0.18), P(0.0, 0.99, 0.12), P(0.8, -1.0, 0.3))
SPEARS_OUT = both_arms(P(0.28, 0.47, 0.05), P(0.0, 0.86, 0.51), P(1.0, -0.4, 0.1))
SPEAR_COCK = pose(THRUST_COCK, hips=T(-14, 6), chest=T(-6, 12), head=T(0, 2), **SPEARS_BACK)
SPEAR_HIT = pose(THRUST_HIT, hips=T(2, 14), chest=T(4, 26), head=T(0, 2), **SPEARS_OUT)
SPEAR_HOLD = pose(SPEAR_HIT, pelvis=THRUST_HOLD["pelvis"], chest=T(4, 29))
SPEAR_HOLD_END = {
    **rising(SPEAR_HOLD, 0.5), **both_arms(P(0.37, 0.24, -0.06), P(0.0, 0.84, 0.54), P(1.0, -0.8, 0.2)), "foot_l": P(-0.10, 0.58, 0.0),
}
JAB_COCK = pose(
    SPEAR_HOLD_END, pelvis=P(0.0, 0.10, -0.25), hips=T(-12, 8), chest=T(-12, 12, -2), head=T(-4, 2), **SPEARS_BACK,
    foot_r=P(0.19, -0.22, 0.05), sole_r=T(-30, 12),
)
JAB_COCK.update(sword=P(0.40, -0.10, -0.16), blade=P(-0.20, 0.97, 0.12), shield=P(-0.38, 0.04, -0.16), face=P(-0.30, 0.94, 0.12))
JAB_HIT = pose(
    SPEAR_HIT, pelvis=P(0.0, 0.28, -0.26), hips=T(4, 12), chest=T(8, 22, 2), head=T(4, 2),
    shield=P(-0.40, 0.26, -0.04), face=P(0.18, 0.86, 0.48),
    elbow_l=P(-1.0, -0.8, 0.2), foot_r=P(0.20, -0.14, 0.0),
)
JAB_HOLD = pose(JAB_HIT, pelvis=P(0.0, 0.30, -0.28), chest=T(8, 24, 2))
JAB_HOLD_END = {
    **rising(JAB_HOLD, 0.35), **both_arms(P(0.37, 0.24, -0.06), P(0.0, 0.86, 0.51), P(1.0, -0.8, 0.2)), "chest": T(6, 14, 1),
}
LUNGE_COCK = pose(THRUST_LONG_COCK, hips=T(-16, 10), chest=T(-8, 16), head=T(0, 0), **SPEARS_BACK, foot_r=P(0.19, -0.20, 0.0))
LUNGE_HIT = pose(
    THRUST_LONG_HIT, hips=T(2, 16), chest=T(4, 28), head=T(0, 6), foot_r=P(0.19, -0.20, 0.0), **SPEARS_OUT,
)
LUNGE_HOLD = pose(LUNGE_HIT, pelvis=THRUST_LONG_HOLD["pelvis"])
LUNGE_HOLD_END = {
    **rising(LUNGE_HOLD, 0.5), **both_arms(P(0.37, 0.24, -0.06), P(0.0, 0.84, 0.54), P(1.0, -0.8, 0.2)), "foot_l": P(-0.10, 0.66, 0.0),
}

# ---------------------------------------------------------------------------------------------------------------
# Two axes, maces or clubs: both straight down from overhead, then swung across and back with the weight behind them
# ---------------------------------------------------------------------------------------------------------------
HEAVY_LEAN, HEAVY_DROP = T(0, 5), P(0.0, 0.0, -0.03)


def heavier(cut: dict) -> dict:
    """The blow with the trunk further over and the hips lower, carried by the heads of the weapons."""
    return pose(cut, chest=cut["chest"] + HEAVY_LEAN, pelvis=cut["pelvis"] + HEAVY_DROP)


SMASH_TOP = pose(CUT3_TOP, **both_arms(P(0.25, 0.04, 0.42), P(0.08, -0.72, 0.69), P(0.9, 0.3, 0.3)))
SMASH_LAG = {"blade": P(0.05, -0.45, 0.89), "face": P(-0.05, -0.45, 0.89)}
# the heads land apart, outside the feet: side by side they fell behind the legs
SMASH_HIT = pose(CUT3_HIT, **both_arms(P(0.29, 0.43, 0.02), P(0.20, 0.78, 0.59), P(0.9, -0.2, -0.5)))
SMASH_THROUGH = pose(CUT3_THROUGH, **both_arms(P(0.35, 0.36, -0.12), P(0.42, 0.75, 0.51), P(0.9, -0.4, -0.3)))
SMASH_HOLD = pose(SMASH_THROUGH, pelvis=CUT3_HOLD["pelvis"], chest=CUT3_HOLD["chest"])
SMASH_HOLD_END = {**rising(SMASH_HOLD, 0.75), "foot_l": P(-0.10, 0.50, 0.0)}
SMASH_SWEEP_HOLD_END = rising(heavier(SWEEP_HOLD))
SMASH_RETURN_HOLD_END = rising(heavier(RETURN_HOLD))

# ---------------------------------------------------------------------------------------------------------------
# Held, running and out of a roll: the body of the one-handed blow, both arms
# ---------------------------------------------------------------------------------------------------------------
SWEEP_ARMS_BACK, SWEEP_ARMS_LEAD = other_arm(CUT2_COCK), {"face": SWEEP_LEAD["face"]}
HELD_CUT_COCK, HELD_CUT_DEEP = pose(HEAVY_COCK, **SWEEP_ARMS_BACK), pose(HEAVY_COCK_DEEP, **SWEEP_ARMS_BACK)
HELD_CUT_HIT = pose(HEAVY_HIT, **SWEEP_AHEAD)
HELD_CUT_THROUGH = pose(HEAVY_THROUGH, **other_arm(CUT2_THROUGH))
HELD_CUT_HOLD = pose(HEAVY_HOLD, **other_arm(CUT2_HOLD))
# the front thigh is still level: both blades come up before the foot goes back
HELD_CUT_HOLD_END = {
    **rising(HELD_CUT_HOLD), "shield": P(-0.42, 0.14, -0.16), "face": P(-0.15, 0.76, 0.63), "sword": P(0.08, 0.38, -0.08),
    "blade": P(-0.80, 0.52, 0.25),
}
# out of a run the camera is right behind: with the blades straight ahead the back hid both at the hit, so they open there
RUN_CUT_HIT = pose(
    HELD_CUT_HIT, sword=P(0.40, 0.44, 0.10), blade=P(0.45, 0.55, 0.70), shield=P(-0.42, 0.40, 0.04), face=P(-0.18, 0.80, 0.57),
)
RUN_CUT_THROUGH = pose(HELD_CUT_THROUGH, sword=P(0.10, 0.44, -0.08), blade=P(-0.80, 0.30, 0.05))
HELD_THRUST_DEEP = pose(
    SPEAR_COCK, pelvis=P(0.02, -0.16, -0.32), hips=T(-18, 10), chest=T(-8, 24), head=T(0, -8),
    **both_arms(P(0.39, -0.12, -0.16), P(0.0, 0.96, 0.28), P(0.8, -1.0, 0.3)), foot_l=P(-0.11, 0.36, 0.0),
)
HELD_SMASH_ARCHED = pose(weapon_moves.SMASH_ARCHED, **both_arms(SMASH_TOP["sword"], SMASH_TOP["blade"], SMASH_TOP["elbow_r"]))
HELD_SMASH_LANDED = pose(PLUNGE_LANDED, **both_arms(P(0.34, 0.38, -0.08), P(0.35, 0.80, 0.49), P(0.9, -0.4, -0.3)))
HELD_SMASH_SUNK = pose(HELD_SMASH_LANDED, pelvis=PLUNGE_SUNK["pelvis"], chest=PLUNGE_SUNK["chest"])
RUN_CUT_COCK = pose(RUN_COCK, **SWEEP_ARMS_BACK)
RUN_THRUST_COCK = pose(LUNGE_COCK, pelvis=P(0.0, 0.06, -0.20), foot_l=P(-0.11, 0.40, 0.10))
# out of a roll the body is still low: the arms of the sweep over a crouch, the legs opening into it
ROLL_CUT_COCK = pose(SWEEP_COCK, pelvis=P(0.03, 0.04, -0.42), chest=T(-84, 20, -6))
ROLL_CUT_LEAD = {**SWEEP_LEAD, "pelvis": P(0.02, 0.12, -0.40)}
ROLL_CUT_HIT = pose(SWEEP_HIT, pelvis=P(0.0, 0.30, -0.36), chest=T(18, 32, 4))

CLIPS = {
    "Dual_Idle_Loop": [(0, GUARD_DUAL), (45, GUARD_DUAL_BREATH), (90, GUARD_DUAL)],
    "Twin_Sweep": [
        (0, GUARD_DUAL), (7, SWEEP_COCK), (8.5, SWEEP_LEAD), (10, SWEEP_HIT), (12, SWEEP_THROUGH), (15, SWEEP_HOLD),
        (21, SWEEP_HOLD_END), (25, STEP_BACK), (31, GUARD_DUAL),
    ],
    "Twin_Return": [
        (0, SWEEP_HOLD_END), (6, RETURN_COCK), (7.5, {**CUT2_LEAD, "face": P(0.1, -0.2, 0.97)}), (9, RETURN_HIT), (12, RETURN_THROUGH),
        (14, RETURN_HOLD), (20, RETURN_HOLD_END), (24, {**FEET_BACK, **LEFT_HOME}), (26, FRONT_FOOT_HOME), (28, FEET_HOME), (31, GUARD_DUAL),
    ],
    "Twin_Cross": [
        (0, RETURN_HOLD_END), (5, CROSS_RISING), (10, CROSS_TOP), (12, CROSS_LAG), (13.5, CROSS_HIT), (15.5, CROSS_THROUGH),
        (19, CROSS_HOLD), *stepping_in(19, 29, CROSS_HOLD_END), (34, FEET_BACK), (37, FEET_HOME), (40, GUARD_DUAL),
    ],
    "Twin_Scissor": [
        (0, GUARD_DUAL), (4, SCISSOR_COCK), (5.5, SCISSOR_LEAD), (7, SCISSOR_HIT), (9, SCISSOR_THROUGH),
        (14, SCISSOR_HOLD_END), (18, {**STEP_BACK, **ARMS_PART}), (24, GUARD_DUAL),
    ],
    "Twin_Open": [
        (0, SCISSOR_HOLD_END), (4, OPEN_COCK), (7, OPEN_HIT), (9, OPEN_THROUGH), (14, OPEN_HOLD_END), (18, FEET_BACK),
        (20, FRONT_FOOT_HOME), (22, FEET_HOME), (25, GUARD_DUAL),
    ],
    "Twin_Stab": [
        (0, OPEN_HOLD_END), (6, STAB_COCK), (9, STAB_HIT), (12, STAB_HOLD), (19, STAB_HOLD_END), (24, {**STEP_BACK, **ARMS_PART}), (30, GUARD_DUAL),
    ],
    "Twin_Thrust": [
        (0, GUARD_DUAL), (6, SPEAR_COCK), (9.5, SPEAR_HIT), (12, SPEAR_HOLD), (18, SPEAR_HOLD_END), (23, STEP_BACK), (29, GUARD_DUAL),
    ],
    "Twin_Jab": [
        (0, SPEAR_HOLD_END), (5, JAB_COCK), (8, JAB_HIT), (10, JAB_HOLD), (16, JAB_HOLD_END), (20, FEET_BACK), (22, FRONT_FOOT_HOME),
        (24, FEET_HOME), (27, GUARD_DUAL),
    ],
    "Twin_Lunge": [
        (0, JAB_HOLD_END), (8, LUNGE_COCK), (12, LUNGE_HIT), (15, LUNGE_HOLD), (23, LUNGE_HOLD_END), (29, STEP_BACK), (36, GUARD_DUAL),
    ],
    "Twin_Smash": [
        (0, GUARD_DUAL), (7, CROSS_RISING), (12, SMASH_TOP), (14, SMASH_LAG), (15.5, SMASH_HIT), (17.5, SMASH_THROUGH), (21, SMASH_HOLD),
        *stepping_in(21, 31, SMASH_HOLD_END), (36, FEET_BACK), (39, FEET_HOME), (43, GUARD_DUAL),
    ],
    "Twin_Smash_Sweep": [
        (0, SMASH_HOLD_END), (9, SWEEP_COCK), (10.5, SWEEP_LEAD), (12, heavier(SWEEP_HIT)), (14.5, heavier(SWEEP_THROUGH)),
        (18, heavier(SWEEP_HOLD)), (25, SMASH_SWEEP_HOLD_END), (30, STEP_BACK), (37, GUARD_DUAL),
    ],
    "Twin_Smash_Return": [
        (0, SMASH_SWEEP_HOLD_END), (8, RETURN_COCK), (9.5, {**CUT2_LEAD, "face": P(0.1, -0.2, 0.97)}), (11.5, heavier(RETURN_HIT)),
        (15, heavier(RETURN_THROUGH)), (18, heavier(RETURN_HOLD)), (25, SMASH_RETURN_HOLD_END), (29, {**FEET_BACK, **LEFT_HOME}),
        (31, FRONT_FOOT_HOME), (33, FEET_HOME), (37, GUARD_DUAL),
    ],
    "Twin_Heavy_Cut": [
        (0, GUARD_DUAL), (8, HELD_CUT_COCK), (25, HELD_CUT_DEEP), (28, {**HEAVY_LEAD, **SWEEP_ARMS_LEAD}), (30, HELD_CUT_HIT),
        (33, HELD_CUT_THROUGH), (37, HELD_CUT_HOLD), (46, HELD_CUT_HOLD_END), (52, STEP_BACK), (60, GUARD_DUAL),
    ],
    "Twin_Heavy_Thrust": [
        (0, GUARD_DUAL), (8, SPEAR_COCK), (18, HELD_THRUST_DEEP), (27, HELD_THRUST_DEEP), (30, LUNGE_HIT), (34, LUNGE_HOLD),
        (46, LUNGE_HOLD_END), (53, STEP_BACK), (60, GUARD_DUAL),
    ],
    "Twin_Heavy_Smash": [
        (0, GUARD_DUAL), (8, CROSS_RISING), (18, SMASH_TOP), (26, HELD_SMASH_ARCHED), (28.5, SMASH_LAG), (30, SMASH_HIT),
        (32, HELD_SMASH_LANDED), (35, HELD_SMASH_SUNK), *stepping_in(35, 46, SMASH_HOLD_END), (52, FEET_BACK), (56, FEET_HOME),
        (60, GUARD_DUAL),
    ],
    "Twin_Run_Cut": [
        (0, RUN_CUT_COCK), (8, pose(RUN_CUT_COCK, pelvis=P(0.02, 0.06, -0.20))), (10.5, {**HEAVY_LEAD, **SWEEP_ARMS_LEAD}),
        (12, RUN_CUT_HIT), (15, RUN_CUT_THROUGH), (19, HELD_CUT_HOLD), (27, HELD_CUT_HOLD_END), (32, STEP_BACK), (38, GUARD_DUAL),
    ],
    # out of a run and out of a roll
    "Twin_Run_Thrust": [
        (0, RUN_THRUST_COCK), (7, pose(RUN_THRUST_COCK, pelvis=P(0.0, 0.08, -0.26))), (11, LUNGE_HIT), (14, LUNGE_HOLD),
        (23, LUNGE_HOLD_END), (29, STEP_BACK), (36, GUARD_DUAL),
    ],
    "Twin_Roll_Cut": [
        (0, ROLL_CUT_COCK), (5, ROLL_CUT_COCK), (6.5, ROLL_CUT_LEAD), (8, ROLL_CUT_HIT), (10, SWEEP_THROUGH), (13, SWEEP_HOLD),
        (19, SWEEP_HOLD_END), (24, STEP_BACK), (30, GUARD_DUAL),
    ],
}
STRIKE_FRAMES = {
    "Twin_Sweep": 10, "Twin_Return": 9, "Twin_Cross": 13.5, "Twin_Scissor": 7, "Twin_Open": 7, "Twin_Smash": 15.5,
    "Twin_Smash_Sweep": 12, "Twin_Smash_Return": 11.5, "Twin_Heavy_Cut": 30, "Twin_Heavy_Smash": 30, "Twin_Run_Cut": 12,
    "Twin_Roll_Cut": 8,
}
THRUST_FRAMES = {"Twin_Stab": 9, "Twin_Thrust": 9.5, "Twin_Jab": 8, "Twin_Lunge": 12, "Twin_Heavy_Thrust": 30, "Twin_Run_Thrust": 11}
CHAIN_FRAMES = {
    "Twin_Sweep": 21, "Twin_Return": 20, "Twin_Cross": 29, "Twin_Scissor": 14, "Twin_Open": 14, "Twin_Stab": 19, "Twin_Thrust": 18,
    "Twin_Jab": 16, "Twin_Lunge": 23, "Twin_Smash": 31, "Twin_Smash_Sweep": 25, "Twin_Smash_Return": 25, "Twin_Heavy_Cut": 46,
    "Twin_Heavy_Thrust": 46, "Twin_Heavy_Smash": 46, "Twin_Run_Cut": 27, "Twin_Run_Thrust": 23, "Twin_Roll_Cut": 19,
}
# Metres past the weapon's own, for FighterMoves.EXTRA_REACH_BY_MOVE when the game plays these: the short blades and
# the points as far as the one-handed thrust, the lunges as far as the one-handed ones (without it a dagger falls short).
EXTRA_REACH = {
    "Twin_Scissor": 0.3, "Twin_Open": 0.3, "Twin_Stab": 0.3, "Twin_Thrust": 0.3, "Twin_Jab": 0.3, "Twin_Lunge": 0.6,
    "Twin_Heavy_Thrust": 0.6, "Twin_Run_Thrust": 0.6, "Twin_Run_Cut": 0.3,
}
CUTS = set(STRIKE_FRAMES)

# ---------------------------------------------------------------------------------------------------------------
# The left weapon alone: every one-handed blow on the other side, in its own frames
# ---------------------------------------------------------------------------------------------------------------
# The legs stay (the left foot leads in both), so the hips turn less than the mirrored trunk or they would cross.
OFF_HIPS_SHARE = 0.5
# the right weapon waits by the ribs, clear of the left arm's way
RIGHT_WAITS = {"sword": P(0.36, 0.06, -0.26), "blade": P(0.12, 0.66, 0.74), "elbow_r": P(0.9, -0.8, -0.2)}
ONE_HANDED = {**sword_moves.CLIPS, **weapon_moves.SHIELD_CLIPS}
ONE_HANDED_CHAIN = {**sword_moves.CHAIN_FRAMES, **weapon_moves.SHIELD_CHAIN_FRAMES}
ONE_HANDED_CUTS = {*sword_moves.STRIKE_FRAMES, *weapon_moves.STRIKE_FRAMES}
OFF_BLOWS = (
    "Slash_Diagonal", "Slash_Horizontal", "Slash_Rising", "Chop", "Chop_High", "Smash", "Smash_Side", "Thrust", "Stab_Quick",
    "Thrust_Long", "Slice", "Heavy_Slash", "Heavy_Thrust", "Heavy_Smash", "Run_Slash", "Roll_Slash",
)
# What those blows get wrong and their buckler clips keep, by frame, for the right arm: the long lunges leave the front
# thigh level and the blade 4 cm into it, the rising cut started with the hand turned 64 degrees off the fist and the
# slice 39 (the limit is 30).
ABOVE_THE_THIGH = (
    {"sword": P(0.10, 0.44, -0.08), "blade": P(-0.80, 0.30, 0.05)}, {"sword": P(0.06, 0.42, -0.12), "blade": P(-0.88, 0.40, 0.05)},
    {"sword": P(0.08, 0.38, -0.08), "blade": P(-0.80, 0.52, 0.25)},
)
BETTER_ARM = {
    "Heavy_Slash": dict(zip((33, 37, 46), ABOVE_THE_THIGH)), "Run_Slash": dict(zip((15, 19, 27), ABOVE_THE_THIGH)),
    "Slash_Rising": {7: {"blade": P(0.70, 0.60, -0.30)}, 10: {"blade": P(0.55, 0.80, 0.10)}}, "Slice": {4: {"blade": P(0.30, 0.60, 0.70)}},
}


def keys_of(clip: str) -> list:
    """The keys of a one-handed blow for a clip with a weapon in each hand."""
    better = BETTER_ARM.get(clip, {})

    return [(frame, {**key, **better[frame]} if frame in better else key) for frame, key in ONE_HANDED[clip]]


def off_key(key: dict) -> dict:
    """One key of a one-handed blow given to the left arm: the trunk turns the other way, the legs stay."""
    if key is GUARD:
        return GUARD_DUAL

    trunk = {channel: Vector((-key[channel].x, key[channel].y, -key[channel].z)) for channel in ("chest", "head") if channel in key}
    legs = {channel: value for channel, value in key.items() if channel.startswith(("foot", "sole"))}
    hips = {"hips": T(-key["hips"].x * OFF_HIPS_SHARE, key["hips"].y)} if "hips" in key else {}
    pelvis = {"pelvis": Vector((-key["pelvis"].x, key["pelvis"].y, key["pelvis"].z))} if "pelvis" in key else {}

    return {**legs, **trunk, **hips, **pelvis, **other_arm(key), **(RIGHT_WAITS if "sword" in key else {})}


OFF_CLIPS = {f"{clip}_Off": [(frame, off_key(key)) for frame, key in keys_of(clip)] for clip in OFF_BLOWS}
# The left dagger has poses of its own, in the frames of the right one: so short a blade, mirrored, never left the
# hero's back. The elbow opens, the stab goes in outside the shoulder and the slice ends out to the left (the left half
# of the paired blows).
OFF_STAB_COCK = pose(
    STAB_COCK, **RIGHT_WAITS, chest=T(8, 10), shield=P(-0.46, 0.04, 0.02), face=P(-0.32, 0.60, 0.73), elbow_l=P(-1.0, -0.6, -0.1),
)
OFF_STAB_HIT = pose(
    STAB_HIT, **RIGHT_WAITS, hips=T(-4, 12), chest=T(-12, 14), shield=P(-0.42, 0.38, 0.14), face=P(-0.22, 0.75, 0.62),
)
# the point rises as the hand comes back: level with the forearm, the forearm turned 80 degrees within half a frame
OFF_STAB_HOLD = pose(OFF_STAB_HIT, pelvis=STAB_HOLD["pelvis"], chest=T(-12, 17), face=P(-0.24, 0.62, 0.75))
OFF_STAB_HOLD_END = {**rising(OFF_STAB_HOLD, 0.6), "shield": P(-0.43, 0.31, 0.06), "face": P(-0.30, 0.40, 0.86), "foot_l": P(-0.10, 0.60, 0.0)}
# over its own shoulder, the point up: from across the chest the back hid the blade until the cut landed
OFF_SLICE_COCK = pose(
    OPEN_COCK, **RIGHT_WAITS, chest=T(-4, 12), shield=P(-0.36, 0.24, 0.30), face=P(0.30, 0.05, 0.95), elbow_l=P(-1.0, -0.2, 0.2),
)
OFF_SLICE_HIT = pose(OPEN_HIT, **RIGHT_WAITS, chest=T(4, 12), shield=P(-0.33, 0.42, 0.12), face=P(-0.12, 0.75, 0.65))
OFF_SLICE_THROUGH = pose(OPEN_THROUGH, **RIGHT_WAITS, hips=T(4, 2), chest=T(12, 0))
OFF_SLICE_HOLD_END = rising(OFF_SLICE_THROUGH)
OFF_CLIPS["Stab_Quick_Off"] = [
    (0, off_key(ONE_HANDED["Stab_Quick"][0][1])), (3, OFF_STAB_COCK), (6, OFF_STAB_HIT), (8, OFF_STAB_HOLD), (13, OFF_STAB_HOLD_END),
    (18, STEP_BACK), (23, GUARD_DUAL),
]
OFF_CLIPS["Slice_Off"] = [
    (0, OFF_STAB_HOLD_END), (4, OFF_SLICE_COCK), (7, OFF_SLICE_HIT), (9, OFF_SLICE_THROUGH), (15, OFF_SLICE_HOLD_END), (18, FEET_BACK),
    (20, FRONT_FOOT_HOME), (22, FEET_HOME), (24, GUARD_DUAL),
]

# ---------------------------------------------------------------------------------------------------------------
# The right weapon alone with the left one drawn: the one-handed blow as it is, the left blade waiting by the ribs
# ---------------------------------------------------------------------------------------------------------------
# behind the buckler's clips the left fist crossed 31 cm to the chest and back, its blade up before the face
LEFT_ARM = ("shield", "face", "elbow_l")
LEFT_WAITS = other_arm(RIGHT_WAITS)


def with_left_waiting(key: dict) -> dict:
    """One key of a one-handed blow with the left weapon out of its way."""
    if key is GUARD:
        return GUARD_DUAL

    return {**{channel: value for channel, value in key.items() if channel not in LEFT_ARM}, **(LEFT_WAITS if "sword" in key else {})}


DUAL_CLIPS = {f"{clip}_Dual": [(frame, with_left_waiting(key)) for frame, key in keys_of(clip)] for clip in OFF_BLOWS}

for ending, clips in {"_Off": OFF_CLIPS, "_Dual": DUAL_CLIPS}.items():
    CLIPS.update(clips)
    CHAIN_FRAMES.update({clip + ending: ONE_HANDED_CHAIN[clip] for clip in OFF_BLOWS})
    CUTS.update(clip + ending for clip in OFF_BLOWS if clip in ONE_HANDED_CUTS)

HOLDS = {name: DUAL for name in CLIPS}
# the pair a review sheet draws; the clips not here have two short swords
REVIEW_WEAPONS = {
    **dict.fromkeys(("Twin_Scissor", "Twin_Open", "Twin_Stab", "Slice_Off", "Stab_Quick_Off", "Slice_Dual", "Stab_Quick_Dual"), "adaga"),
    **dict.fromkeys(("Twin_Thrust", "Twin_Jab", "Twin_Lunge", "Twin_Heavy_Thrust", "Twin_Run_Thrust"), "lanca"),
    **dict.fromkeys(("Thrust_Off", "Thrust_Long_Off", "Heavy_Thrust_Off", "Thrust_Long_Dual", "Heavy_Thrust_Dual"), "lanca"),
    **dict.fromkeys(("Twin_Smash", "Twin_Smash_Sweep", "Twin_Smash_Return", "Twin_Heavy_Smash"), "machado"),
    **dict.fromkeys(("Smash_Off", "Smash_Side_Off", "Heavy_Smash_Off", "Smash_Dual", "Smash_Side_Dual", "Heavy_Smash_Dual"), "machado"),
}
