"""The cuts that tell one weapon from another (audit P45), in the channels of tools_src/sword_rig.py.

Every weapon used to share three cuts, so an axe fought like a sword and a dagger closed on a sword's sweep. These clips
give each type its own string: the sword climbs into a rising cut before the overhead one, the dagger stabs fast and
slices, the mace and the axe swing back across after the blow from above, and each family has its own held blow. As in
sword_moves.py, a cut starts on the pose the one before it holds at the frame the next may start. Frames at 30 a second.
STRIKE_FRAMES, CHAIN_FRAMES and the lengths are the fighter's times (features/combat/fighter_moves.gd). Numbers of
Claude, the owner did not choose them.
"""

from heavy_holds import (
    GUARD_HEAVY, HEAVY1_HIT, HEAVY1_HOLD, HEAVY1_HOLD_END, HEAVY1_THROUGH, HEAVY_RECOVER, HEAVY2_COCK, HEAVY2_HIT, HEAVY2_HOLD, HEAVY2_HOLD_END, HEAVY2_THROUGH, HEAVY3_HIT, HEAVY3_HOLD,
    HEAVY3_HOLD_END, HEAVY3_THROUGH, RAISE_TO_SHOULDER, rising_to_shoulder, weighted,
)
from sword_holds import (
    ARMS_BACK_2H, GREAT1_COCK, GREAT1_HIT, GREAT1_HOLD, GREAT1_HOLD_END, GREAT1_RECOVER, GREAT1_THROUGH, GREAT2_COCK, GREAT2_HIT, GREAT2_HOLD, GREAT2_HOLD_END, GREAT2_THROUGH, GREAT3_HIT, GREAT3_HOLD,
    GREAT3_HOLD_END, GREAT3_LAG, GREAT3_THROUGH, GREAT3_TOP, GUARD_2H, THRUST_2H_BACK, THRUST_2H_COCK, THRUST_2H_HIT,
    THRUST_2H_HOLD, THRUST_2H_LONG_HIT, THRUST_2H_LONG_HOLD, THRUST_2H_LONG_RECOVER, THRUST_2H_ROUND, freed, named,
)
from sword_moves import (
    CUT1_COCK, CUT1_HIT, CUT1_HOLD, CUT1_HOLD_END, CUT1_LEAD, CUT1_THROUGH, CUT2_COCK, CUT2_HIT, CUT2_HOLD,
    CUT2_HOLD_END, CUT2_LEAD, CUT2_THROUGH, CUT3_HIT, CUT3_HOLD, CUT3_HOLD_END, CUT3_LAG, CUT3_RISING, CUT3_THROUGH,
    CUT3_TOP, FEET_BACK, FEET_HOME, FRONT_FOOT_HOME, GUARD, PLUNGE_LANDED, PLUNGE_SUNK, RISE_SHARE, STEP_BACK,
    THRUST_BACK, THRUST_COCK, THRUST_HIT, THRUST_HOLD, THRUST_LONG_COCK, THRUST_LONG_HIT, THRUST_LONG_HOLD, pose, rising,
    stepping_in,
)
from sword_rig import FREE, TWO_HANDS, P, T

# Rising cut, low right to high left: the hips sink under the blade left behind by cut 2, then the legs push the whole
# body up through it and the sword ends over the left shoulder.
RISE_COCK = pose(
    CUT2_HOLD_END, pelvis=P(0.07, 0.18, -0.33), hips=T(-42, 14), chest=T(-74, 30, -8), head=T(-14, 6),
    sword=P(0.42, 0.02, -0.28), blade=P(0.70, 0.05, -0.65),
)
RISE_LEAD = {"hips": T(-12, 8), "pelvis": P(0.04, 0.24, -0.28), "blade": P(0.65, 0.70, -0.20)}
RISE_HIT = pose(
    RISE_COCK, pelvis=P(0.0, 0.28, -0.20), hips=T(4, 4), chest=T(14, 8, 4), head=T(4, 2),
    sword=P(0.20, 0.52, 0.02), blade=P(-0.10, 0.92, 0.35), elbow_r=P(0.7, -0.2, -0.7),
    shield=P(-0.16, 0.20, -0.16), face=P(-0.4, 0.9, 0.0), foot_l=P(-0.10, 0.66, 0.0), sole_r=T(-25, 35),
)
RISE_THROUGH = pose(
    RISE_HIT, pelvis=P(-0.03, 0.32, -0.13), hips=T(24, -2), chest=T(52, -4, 6), head=T(18, -4),
    sword=P(0.06, 0.40, 0.30), blade=P(-0.60, 0.10, 0.80), elbow_r=P(0.6, 0.5, -0.4),
    shield=P(-0.24, 0.10, -0.18), face=P(-0.7, 0.7, 0.0), elbow_l=P(-0.8, -0.6, -0.6), sole_r=T(-15, 45),
)
RISE_HOLD = pose(RISE_THROUGH, pelvis=P(-0.03, 0.31, -0.14), sword=P(0.05, 0.36, 0.32), blade=P(-0.60, -0.10, 0.80))
RISE_HOLD_END = rising(RISE_HOLD, GUARD, RISE_SHARE)
# the blade goes round over the head and the trunk winds back under it: straight down from the rising cut it was an arm's
# blow (the shoulders turned 43 degrees, the other cuts 70 and more)
HIGH_TOP = pose(CUT3_TOP, hips=T(-30, -6), chest=T(-44, -26, -4))
# the dagger's slice comes off the hand drawn back by a stab, short and flat
SLICE_COCK = pose(
    THRUST_BACK, chest=T(-60, 8, -4), sword=P(0.40, 0.06, -0.02), blade=P(0.45, 0.50, 0.55), elbow_r=P(1.0, -0.4, -0.2),
)
SLICE_HIT = pose(CUT1_HIT, pelvis=P(0.0, 0.22, -0.24), sword=P(0.14, 0.54, -0.02), blade=P(-0.10, 0.96, 0.15))
# the held thrust gathers over the back leg, the point still on the target
THRUST_DEEP = pose(
    THRUST_LONG_COCK, pelvis=P(0.03, -0.14, -0.30), hips=T(-56, 4), chest=T(-80, 8, -6), sword=P(0.34, -0.20, -0.20),
    foot_l=P(-0.11, 0.36, 0.0),
)
# the held smash arches back under the raised head of the weapon before it drops
SMASH_ARCHED = pose(CUT3_TOP, pelvis=P(0.0, 0.0, -0.13), chest=T(-20, -34), foot_l=P(-0.10, 0.42, 0.14))
# out of a roll the body is still low: the blade sweeps up from the ground's height as the legs open
ROLL_COCK = pose(CUT1_COCK, pelvis=P(0.03, 0.04, -0.42), chest=T(-78, 26, -6), sword=P(0.44, 0.0, -0.20), blade=P(0.55, -0.35, 0.10))
ROLL_LEAD = {"hips": T(-14, 8), "pelvis": P(0.02, 0.10, -0.40), "blade": P(0.80, 0.55, 0.05)}
ROLL_HIT = pose(CUT1_HIT, pelvis=P(0.0, 0.30, -0.36), chest=T(18, 32, 4), sword=P(0.20, 0.50, -0.08), blade=P(-0.02, 0.86, 0.48))

SHIELD_CLIPS = {
    "Slash_Rising": [
        (0, CUT2_HOLD_END), (4, RISE_COCK), (6, RISE_LEAD), (8, RISE_HIT), (10, RISE_THROUGH), (13, RISE_HOLD),
        (18, RISE_HOLD_END), (21, FEET_BACK), (23, FRONT_FOOT_HOME), (25, FEET_HOME), (28, GUARD),
    ],
    "Chop_High": [
        (0, RISE_HOLD_END), (6.5, HIGH_TOP), (8.5, CUT3_LAG), (10, CUT3_HIT), (12, CUT3_THROUGH), (15, CUT3_HOLD),
        *stepping_in(15, 25, CUT3_HOLD_END), (30, FEET_BACK), (33, FEET_HOME), (36, GUARD),
    ],
    "Stab_Quick": [
        (0, THRUST_BACK), (3, pose(THRUST_COCK, foot_l=P(-0.10, 0.60, 0.0))), (6, THRUST_HIT), (8, THRUST_HOLD),
        (13, THRUST_BACK), (18, STEP_BACK), (23, GUARD),
    ],
    "Slice": [
        (0, THRUST_BACK), (4, SLICE_COCK), (5.5, CUT1_LEAD), (7, SLICE_HIT), (9, CUT1_THROUGH), (11, CUT1_HOLD),
        (15, CUT1_HOLD_END), (19, STEP_BACK), (24, GUARD),
    ],
    "Smash_Side": [
        (0, CUT3_HOLD_END), (8, CUT2_COCK), (9.5, CUT2_LEAD), (11, CUT2_HIT), (14, CUT2_THROUGH), (17, CUT2_HOLD),
        (24, CUT2_HOLD_END), (28, FEET_BACK), (31, FRONT_FOOT_HOME), (33, FEET_HOME), (36, GUARD),
    ],
    "Heavy_Thrust": [
        (0, GUARD), (8, THRUST_COCK), (18, THRUST_DEEP), (27, THRUST_DEEP), (30, THRUST_LONG_HIT), (34, THRUST_LONG_HOLD),
        (46, pose(THRUST_LONG_HOLD, pelvis=P(0.0, 0.36, -0.30))), (53, STEP_BACK), (60, GUARD),
    ],
    "Heavy_Smash": [
        (0, GUARD), (8, CUT3_RISING), (18, CUT3_TOP), (26, SMASH_ARCHED), (28.5, CUT3_LAG), (30, CUT3_HIT),
        (32, PLUNGE_LANDED), (35, PLUNGE_SUNK), *stepping_in(35, 46, CUT3_HOLD_END), (52, FEET_BACK), (56, FEET_HOME),
        (60, GUARD),
    ],
    "Roll_Slash": [
        (0, ROLL_COCK), (5, ROLL_COCK), (6.5, ROLL_LEAD), (8, ROLL_HIT), (10, CUT1_THROUGH), (13, CUT1_HOLD),
        (19, CUT1_HOLD_END), (24, STEP_BACK), (30, GUARD),
    ],
}
STRIKE_FRAMES = {"Slash_Rising": 8, "Chop_High": 10, "Slice": 7, "Smash_Side": 11, "Heavy_Smash": 30, "Roll_Slash": 8}
THRUST_FRAMES = {"Stab_Quick": 6, "Heavy_Thrust": 30}
SHIELD_CHAIN_FRAMES = {
    "Slash_Rising": 18, "Chop_High": 25, "Stab_Quick": 13, "Slice": 15, "Smash_Side": 24, "Heavy_Thrust": 46,
    "Heavy_Smash": 46, "Roll_Slash": 19,
}
# The same strings with both hands on the hilt: the body of the one-handed cut, the hands closer in front of the chest.
GREAT_RISE_COCK = pose(
    RISE_COCK, sword=P(0.26, 0.26, -0.26), blade=P(0.80, 0.05, -0.50), elbow_r=P(0.9, -0.4, -0.3), elbow_l=P(-0.4, 0.1, -0.9),
)
GREAT_RISE_HIT = pose(
    RISE_HIT, sword=P(0.03, 0.44, 0.0), blade=P(-0.10, 0.94, 0.30), elbow_r=P(0.7, -0.2, -0.7), elbow_l=P(-0.7, -0.2, -0.7),
)
GREAT_RISE_THROUGH = pose(
    RISE_THROUGH, sword=P(-0.02, 0.32, 0.26), blade=P(-0.55, 0.10, 0.83), elbow_r=P(0.5, 0.5, -0.6), elbow_l=P(-1.0, -0.1, -0.2),
)
GREAT_RISE_HOLD = pose(GREAT_RISE_THROUGH, pelvis=RISE_HOLD["pelvis"], sword=P(-0.02, 0.30, 0.27), blade=P(-0.55, -0.10, 0.83))
GREAT_RISE_HOLD_END = rising(GREAT_RISE_HOLD, GUARD_2H, RISE_SHARE)
GREAT_THRUST_DEEP = pose(THRUST_DEEP, sword=P(0.27, -0.12, -0.20), blade=P(-0.10, 1.0, 0.02), **ARMS_BACK_2H)
SIDE_LEAD_2H = {"hips": T(10, 10), "blade": P(-0.8, -0.15, 0.6)}
HEAVY_RISE_HIT, HEAVY_RISE_HOLD = weighted(GREAT_RISE_HIT), weighted(GREAT_RISE_HOLD)
HEAVY_RISE_HOLD_END = rising_to_shoulder(HEAVY_RISE_HOLD, RISE_SHARE)
# out of the roll: the crouch of the one-handed cut, the hands of the first great cut
GREAT_ROLL_COCK = pose(GREAT1_COCK, pelvis=ROLL_COCK["pelvis"], chest=ROLL_COCK["chest"])
GREAT_ROLL_HIT = pose(GREAT1_HIT, pelvis=ROLL_HIT["pelvis"])
FEET_COME_HOME = [(28, FEET_BACK), (30, FRONT_FOOT_HOME), (32, FEET_HOME)]
TWO_HAND_CLIPS = {
    "Great_Rising": [
        (0, GREAT2_HOLD_END), (6, GREAT_RISE_COCK), (9, RISE_LEAD), (11, GREAT_RISE_HIT), (13, GREAT_RISE_THROUGH),
        (16, GREAT_RISE_HOLD), (22, GREAT_RISE_HOLD_END), (26, FEET_BACK), (28, FRONT_FOOT_HOME), (30, FEET_HOME), (33, GUARD_2H),
    ],
    "Great_Chop_High": [
        (0, GREAT_RISE_HOLD_END), (10, GREAT3_TOP), (12, GREAT3_LAG), (14, GREAT3_HIT), (16, GREAT3_THROUGH), (19, GREAT3_HOLD),
        *stepping_in(19, 29, GREAT3_HOLD_END), (35, FEET_BACK), (38, FEET_HOME), (42, GUARD_2H),
    ],
    "Great_Smash_Side": [
        (0, GREAT3_HOLD_END), (10, GREAT2_COCK), (11.5, SIDE_LEAD_2H), (13, GREAT2_HIT), (16, GREAT2_THROUGH), (18, GREAT2_HOLD),
        (25, GREAT2_HOLD_END), *FEET_COME_HOME, (36, GUARD_2H),
    ],
    "Great_Stab": [
        (0, THRUST_2H_BACK), (4, pose(THRUST_2H_COCK, foot_l=P(-0.10, 0.60, 0.0))), (7.5, THRUST_2H_HIT), (10, THRUST_2H_HOLD),
        (16, THRUST_2H_BACK), (22, {**STEP_BACK, **THRUST_2H_ROUND}), (28, GUARD_2H),
    ],
    "Great_Heavy_Thrust": [
        (0, GUARD_2H), (4, THRUST_2H_ROUND), (10, THRUST_2H_COCK), (19, GREAT_THRUST_DEEP), (28, GREAT_THRUST_DEEP),
        (31, THRUST_2H_LONG_HIT), (35, THRUST_2H_LONG_HOLD), (48, pose(THRUST_2H_LONG_HOLD, pelvis=P(0.0, 0.36, -0.30))),
        (55, THRUST_2H_LONG_RECOVER), (62, GUARD_2H),
    ],
    "Great_Roll_Slash": [
        (0, GREAT_ROLL_COCK), (6, GREAT_ROLL_COCK), (8, CUT1_LEAD), (10, GREAT_ROLL_HIT), (12, GREAT1_THROUGH), (15, GREAT1_HOLD),
        (22, GREAT1_HOLD_END), (27, GREAT1_RECOVER), (34, GUARD_2H),
    ],
    # the club, the axe and the mace carried on the shoulder: the frames of the three cuts above
    "Heavy_Rising_2H": [
        (0, HEAVY2_HOLD_END), (6, GREAT_RISE_COCK), (9, RISE_LEAD), (11, HEAVY_RISE_HIT), (13, weighted(GREAT_RISE_THROUGH)),
        (16, HEAVY_RISE_HOLD), (22, HEAVY_RISE_HOLD_END), (26, FEET_BACK), (28, FRONT_FOOT_HOME), (30, RAISE_TO_SHOULDER),
        (33, GUARD_HEAVY),
    ],
    "Heavy_Chop_High_2H": [
        (0, HEAVY_RISE_HOLD_END), (10, GREAT3_TOP), (12, GREAT3_LAG), (14, HEAVY3_HIT), (16, HEAVY3_THROUGH), (19, HEAVY3_HOLD),
        *stepping_in(19, 29, HEAVY3_HOLD_END), (35, FEET_BACK), (38, FEET_HOME), (42, GUARD_HEAVY),
    ],
    "Heavy_Roll_2H": [
        (0, GREAT_ROLL_COCK), (6, GREAT_ROLL_COCK), (8, CUT1_LEAD), (10, weighted(GREAT_ROLL_HIT)), (12, HEAVY1_THROUGH),
        (15, HEAVY1_HOLD), (22, HEAVY1_HOLD_END), (27, HEAVY_RECOVER), (31, RAISE_TO_SHOULDER), (34, GUARD_HEAVY),
    ],
    "Heavy_Side_2H": [
        (0, HEAVY3_HOLD_END), (10, HEAVY2_COCK), (11.5, SIDE_LEAD_2H), (13, HEAVY2_HIT), (16, HEAVY2_THROUGH), (18, HEAVY2_HOLD),
        (25, HEAVY2_HOLD_END), *FEET_COME_HOME, (33, RAISE_TO_SHOULDER), (36, GUARD_HEAVY),
    ],
}
TWO_HAND_STRIKE_FRAMES = {
    "Great_Rising": 11, "Great_Chop_High": 14, "Great_Smash_Side": 13, "Heavy_Rising_2H": 11, "Heavy_Chop_High_2H": 14,
    "Heavy_Side_2H": 13, "Great_Roll_Slash": 10, "Heavy_Roll_2H": 10,
}
TWO_HAND_THRUST_FRAMES = {"Great_Stab": 7.5, "Great_Heavy_Thrust": 31}
TWO_HAND_CHAIN_FRAMES = {
    "Great_Rising": 22, "Great_Chop_High": 29, "Great_Smash_Side": 25, "Great_Stab": 16, "Great_Heavy_Thrust": 48,
    "Heavy_Rising_2H": 22, "Heavy_Chop_High_2H": 29, "Heavy_Side_2H": 25,
    "Great_Roll_Slash": 22, "Heavy_Roll_2H": 22,
}

FREE_CLIPS = {named(clip, "Free"): freed(keys) for clip, keys in SHIELD_CLIPS.items()}
CLIPS = {**SHIELD_CLIPS, **FREE_CLIPS, **TWO_HAND_CLIPS}
CHAIN_FRAMES = {
    **SHIELD_CHAIN_FRAMES, **{named(clip, "Free"): frame for clip, frame in SHIELD_CHAIN_FRAMES.items()},
    **TWO_HAND_CHAIN_FRAMES,
}
CUTS = {*STRIKE_FRAMES, *(named(clip, "Free") for clip in STRIKE_FRAMES), *TWO_HAND_STRIKE_FRAMES}
HOLDS = {**{name: FREE for name in FREE_CLIPS}, **{name: TWO_HANDS for name in TWO_HAND_CLIPS}}
