"""The hero with a weapon in each hand (audit P50, the power stance of Elden Ring), in the channels of sword_rig.py's DUAL
hold: `sword` and `blade` are the right wrist and weapon, `shield` and `face` the left ones. Baked by
build_melee_animations.py next to the other holds.

One guard for every pair. The blows of both weapons together are built from the one-handed cuts of sword_moves.py, so
the feet, the hips and the trunk are the ones already approved: where the right arm cuts forehand, the left one does the
backhand of the other side (other_arm), because the trunk turns the same way in both. The mirroring and the hold come
from the forsworn knight (branch chefe/cavaleiro-fases, tools_src/knight_dagger_moves.py). Frames at 30 a second; as in
sword_moves.py a blow starts on the pose the one before it holds at the frame the next may start. Numbers of Claude,
the owner did not choose them.
"""

from mathutils import Vector

from sword_moves import (
    CUT1_COCK, CUT1_HIT, CUT1_HOLD, CUT1_LEAD, CUT1_THROUGH, CUT2_COCK, CUT2_HIT, CUT2_HOLD, CUT2_LEAD, CUT2_THROUGH,
    CUT3_HIT, CUT3_HOLD, CUT3_RISING, CUT3_THROUGH, CUT3_TOP, FEET_BACK, FEET_HOME, FRONT_FOOT_HOME, GUARD, RISE_SHARE,
    STEP_BACK, THRUST_COCK, THRUST_HIT, THRUST_HOLD, pose, stepping_in,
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
# right one back by the hip as in the one-handed guard. Pointed straight ahead of the chest, which is turned to the right,
# the left blade lay across the belly and the game's camera, behind, never saw it.
GUARD_DUAL = pose(
    GUARD, chest=T(-16, 18), sword=P(0.30, 0.14, -0.36), blade=P(-0.12, 0.80, 0.58),
    shield=P(-0.38, 0.30, -0.20), face=P(-0.42, 0.72, 0.55), elbow_l=P(-0.8, -0.6, -0.5),
)
GUARD_DUAL_BREATH = pose(
    GUARD_DUAL, pelvis=P(0.0, -0.03, -0.16), chest=T(-16, 19.5), sword=P(0.30, 0.14, -0.367), shield=P(-0.38, 0.30, -0.207),
)

# ---------------------------------------------------------------------------------------------------------------
# Two swords: both across to the left, both back to the right, both down from overhead crossing
# ---------------------------------------------------------------------------------------------------------------
SWEEP_COCK = pose(CUT1_COCK, **other_arm(CUT2_COCK))
SWEEP_LEAD = {**CUT1_LEAD, "face": P(0.8, -0.2, 0.6)}
SWEEP_HIT = pose(CUT1_HIT, **other_arm(CUT2_HIT))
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
CROSS_TOP = pose(CUT3_TOP, **both_arms(P(0.32, 0.04, 0.34), P(0.25, -0.62, 0.74), P(1.0, 0.1, 0.3)))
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
    **both_arms(P(0.50, 0.05, 0.10), P(0.50, 0.05, 0.86), P(1.0, -0.4, 0.0)), foot_l=P(-0.11, 0.36, 0.08), sole_l=T(8, -10),
)
SCISSOR_LEAD = {"hips": T(-4, 8), "pelvis": P(0.0, 0.08, -0.22)}
SCISSOR_HIT = pose(
    GUARD_DUAL, pelvis=P(0.0, 0.22, -0.27), hips=T(0, 14), chest=T(4, 24), head=T(0, 4),
    **both_arms(P(0.17, 0.47, 0.03), P(-0.10, 0.90, 0.42), P(0.8, -0.2, -0.6)), foot_l=P(-0.10, 0.66, 0.0), sole_r=T(-25, 35),
)
# crossed at the forearms, the right one on top
SCISSOR_THROUGH = pose(
    SCISSOR_HIT, pelvis=P(0.0, 0.30, -0.31), hips=T(4, 16), chest=T(8, 32), sword=P(-0.05, 0.45, -0.05), blade=P(-0.78, 0.60, 0.10),
    shield=P(0.03, 0.42, -0.17), face=P(0.78, 0.60, 0.05), elbow_r=P(0.9, 0.1, -0.5), elbow_l=P(-0.9, 0.1, -0.5), sole_r=T(-20, 42),
)
SCISSOR_HOLD_END = rising(SCISSOR_THROUGH)

OPEN_COCK = pose(
    SCISSOR_HOLD_END, pelvis=P(0.0, 0.18, -0.30), hips=T(2, 18), chest=T(6, 34), head=T(0, -4),
    sword=P(-0.05, 0.46, 0.04), blade=P(-0.70, 0.40, 0.60), elbow_r=P(0.7, 0.3, -0.5),
    shield=P(0.03, 0.44, -0.09), face=P(0.70, 0.40, 0.60), elbow_l=P(-0.7, 0.3, -0.5),
    foot_r=P(0.19, -0.16, 0.07), sole_r=T(-25, 10),
)
OPEN_HIT = pose(
    OPEN_COCK, pelvis=P(0.0, 0.26, -0.22), hips=T(-4, 8), chest=T(-4, 12), head=T(0, 4),
    **both_arms(P(0.26, 0.47, 0.0), P(-0.10, 0.95, 0.28), P(0.6, -0.3, -0.7)), foot_r=P(0.20, -0.08, 0.0), sole_r=T(-30),
)
OPEN_THROUGH = pose(
    OPEN_HIT, pelvis=P(0.0, 0.28, -0.19), hips=T(-10, 2), chest=T(-10, 0),
    **both_arms(P(0.50, 0.16, -0.12), P(0.40, 0.82, 0.40), P(0.8, -0.6, -0.3)), sole_r=T(-34),
)
OPEN_HOLD_END = rising(OPEN_THROUGH)

STAB_COCK = pose(
    THRUST_COCK, pelvis=P(0.0, 0.02, -0.30), hips=T(-10, 14), chest=T(-8, 22), head=T(0, -6),
    **both_arms(P(0.32, -0.02, -0.20), P(-0.06, 0.95, 0.25), P(0.7, -0.9, 0.1)), foot_l=P(-0.10, 0.50, 0.07), sole_l=T(6, -8),
)
STAB_HIT = pose(
    THRUST_HIT, hips=T(0, 16), chest=T(0, 30), head=T(0, -4),
    **both_arms(P(0.13, 0.50, 0.06), P(-0.08, 0.90, 0.42), P(0.8, -0.2, -0.6)),
)
STAB_HOLD = pose(STAB_HIT, pelvis=THRUST_HOLD["pelvis"], chest=T(0, 33))
# the hands come back along the line of the stab, the points still on the target
STAB_HOLD_END = {
    **rising(STAB_HOLD, 0.6), **both_arms(P(0.20, 0.38, -0.08), P(-0.12, 0.84, 0.52), P(0.8, -0.3, -0.6)), "foot_l": P(-0.10, 0.52, 0.0),
}

# coming home the arms part before they drop: straight back to the guard the crossed forearms brushed the belly
ARMS_PART = both_arms(P(0.24, 0.38, -0.18), P(-0.10, 0.84, 0.52), P(0.7, -0.4, -0.6))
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
}
STRIKE_FRAMES = {"Twin_Sweep": 10, "Twin_Return": 9, "Twin_Cross": 13.5, "Twin_Scissor": 7, "Twin_Open": 7}
THRUST_FRAMES = {"Twin_Stab": 9}
CHAIN_FRAMES = {"Twin_Sweep": 21, "Twin_Return": 20, "Twin_Cross": 29, "Twin_Scissor": 14, "Twin_Open": 14, "Twin_Stab": 19}
CUTS = set(STRIKE_FRAMES)
HOLDS = {name: DUAL for name in CLIPS}
# the clips a review sheet draws with a dagger in each hand; the others have two short swords
DAGGER_CLIPS = ("Twin_Scissor", "Twin_Open", "Twin_Stab")
