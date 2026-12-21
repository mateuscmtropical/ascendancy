"""The forsworn knight with a dagger in each hand (the first phase of his fight), in the channels of sword_rig.py's
DUAL hold: `sword` and `blade` are the right wrist and dagger, `shield` and `face` the left ones. Baked by
boss_knight_moves.py into art/animations/boss_knight.glb.

Where the great sword is heavy, these are quick: he stands low, one hand cuts while the other is already cocked, so
one cut's follow-through is the next one's wind-up. The strike of each blow falls on the frame of
features/floor/knight_moves.gd (seconds x 30). Numbers of the Claude, the owner did not choose them.
"""

from mathutils import Vector

from heavy_holds import GUARD_HEAVY
from sword_holds import FEET_BACK, FEET_HOME, PLUNGE_TUCK_2H, PLUNGE_UP_2H, pose
from sword_moves import GUARD
from sword_rig import P, T

WEAPON = "adaga"
LEGS = ("foot_l", "foot_r", "sole_l", "sole_r", "pelvis")
OTHER_ARM = {"sword": "shield", "shield": "sword", "blade": "face", "face": "blade", "elbow_r": "elbow_l", "elbow_l": "elbow_r"}
TURNS = ("hips", "chest", "head")


def other_side(cut: dict) -> dict:
    """The same pose with the arms and the trunk's turn mirrored; the legs stay."""
    mirrored = {OTHER_ARM[channel]: Vector((-value.x, value.y, value.z)) for channel, value in cut.items() if channel in OTHER_ARM}
    turned = {channel: Vector((-value.x, value.y, -value.z)) for channel, value in cut.items() if channel in TURNS}
    legs = {channel: value for channel, value in cut.items() if channel in LEGS}

    return {**mirrored, **turned, **legs}


def both_arms(right_wrist, right_blade, right_elbow=P(0.9, -0.5, -0.5)) -> dict:
    """Both arms alike, each on its side."""
    right = {"sword": right_wrist, "blade": right_blade, "elbow_r": right_elbow}

    return {**right, **{OTHER_ARM[channel]: Vector((-value.x, value.y, value.z)) for channel, value in right.items()}}


# ---------------------------------------------------------------------------------------------------------------
# Poses
# ---------------------------------------------------------------------------------------------------------------
# Low and side on, the left dagger out ahead and the right one held back by the ribs.
GUARD_D = pose(
    GUARD, pelvis=P(0.0, -0.02, -0.22), hips=T(-26, 10), chest=T(-18, 22), head=T(0, 2),
    sword=P(0.30, 0.16, -0.26), blade=P(-0.20, 0.80, 0.55), elbow_r=P(0.9, -0.5, -0.5),
    shield=P(-0.14, 0.38, -0.14), face=P(0.30, 0.62, 0.72), elbow_l=P(-0.9, -0.3, -0.6),
)
GUARD_D_BREATH = pose(GUARD_D, pelvis=P(0.0, -0.02, -0.235), chest=T(-18, 24), sword=P(0.30, 0.16, -0.27), shield=P(-0.14, 0.38, -0.15))
# carried on the move: the hands low by the ribs, the points ahead
CARRY_D = pose(GUARD_D, sword=P(0.31, 0.14, -0.28), blade=P(-0.15, 0.90, 0.40), shield=P(-0.31, 0.20, -0.26), face=P(0.15, 0.90, 0.40))

# a cut of the right hand, from over the shoulder down across; the left hand goes up behind as it lands
CUT_COCK = pose(
    GUARD_D, pelvis=P(0.03, -0.08, -0.22), hips=T(-44, 6), chest=T(-68, 8, -4), head=T(-6, 2),
    sword=P(0.40, -0.06, 0.14), blade=P(0.10, -0.35, 0.93), elbow_r=P(1.0, -0.4, 0.1),
    shield=P(-0.12, 0.34, -0.10), face=P(0.50, 0.60, 0.60),
)
CUT_HIT = pose(
    GUARD_D, pelvis=P(0.0, 0.14, -0.27), hips=T(-2, 14), chest=T(14, 26, 4), head=T(4, 4),
    sword=P(0.12, 0.46, -0.02), blade=P(-0.15, 0.95, 0.25), elbow_r=P(0.7, -0.2, -0.7),
    shield=P(-0.36, 0.04, -0.04), face=P(-0.10, 0.20, 0.97), elbow_l=P(-1.0, -0.4, -0.2),
    foot_l=P(-0.10, 0.54, 0.0), sole_r=T(-25, 30),
)
CUT_THROUGH = pose(
    CUT_HIT, pelvis=P(-0.02, 0.20, -0.30), hips=T(14, 16), chest=T(44, 30, 6), head=T(10, 4),
    sword=P(0.02, 0.45, -0.20), blade=P(-0.80, 0.55, -0.25), elbow_r=P(0.8, 0.0, -0.6),
    shield=P(-0.40, -0.04, 0.12), face=P(-0.10, -0.30, 0.95), elbow_l=P(-1.0, -0.4, 0.1),
)
BACK_HIT, BACK_THROUGH = other_side(CUT_HIT), other_side(CUT_THROUGH)
CUT_REST = pose(CUT_THROUGH, chest=T(34, 28, 4), shield=P(-0.32, 0.14, -0.16), face=P(0.10, 0.70, 0.70))
BACK_REST = other_side(CUT_REST)

# both points driven ahead out of a crouch
STAB_COCK = pose(
    GUARD_D, pelvis=P(0.0, -0.14, -0.38), hips=T(-14, 22), chest=T(-10, 32), head=T(0, -12),
    **both_arms(P(0.30, -0.04, -0.24), P(-0.05, 0.95, 0.30), P(0.7, -0.9, 0.1)), sole_r=T(-30, 40),
)
STAB_HIT = pose(
    GUARD_D, pelvis=P(0.0, 0.34, -0.36), hips=T(0, 18), chest=T(0, 34), head=T(0, -6),
    **both_arms(P(0.12, 0.44, 0.14), P(-0.05, 0.85, 0.50), P(0.8, -0.2, -0.6)), foot_l=P(-0.10, 0.88, 0.0), sole_r=T(-25, 42),
)
STAB_HOLD = pose(STAB_HIT, pelvis=P(0.0, 0.38, -0.39), chest=T(0, 37))

# the arms wound across the chest, then flung out level: the turn itself is the model's
WHIRL_COCK = pose(
    GUARD_D, pelvis=P(0.02, -0.04, -0.32), hips=T(-40, 12), chest=T(-74, 18), head=T(-4, 2),
    sword=P(0.05, 0.44, -0.04), blade=P(-0.80, 0.55, 0.20), elbow_r=P(0.8, 0.2, -0.5),
    shield=P(-0.03, 0.42, -0.18), face=P(0.80, 0.55, 0.20), elbow_l=P(-0.8, 0.1, -0.6),
)
WHIRL_OUT = pose(
    GUARD_D, pelvis=P(0.0, 0.0, -0.28), hips=T(0, 10), chest=T(0, 12), head=T(6, 2),
    **both_arms(P(0.54, 0.24, -0.08), P(0.70, 0.70, 0.05), P(0.5, -0.8, -0.3)), foot_l=P(-0.14, 0.26, 0.0), foot_r=P(0.18, -0.24, 0.0),
)

# both daggers up and out, then brought down across each other
CROSS_COCK = pose(
    GUARD_D, pelvis=P(0.0, 0.04, -0.16), hips=T(-10, 2), chest=T(-6, -10), head=T(0, 8),
    **both_arms(P(0.36, 0.0, 0.22), P(0.20, -0.45, 0.87), P(1.0, -0.2, 0.3)),
)
CROSS_HIT = pose(
    GUARD_D, pelvis=P(0.0, 0.26, -0.32), hips=T(-2, 16), chest=T(-2, 32), head=T(0, 2),
    sword=P(0.08, 0.45, 0.04), blade=P(-0.35, 0.90, 0.25), elbow_r=P(0.8, -0.2, -0.6),
    shield=P(-0.08, 0.43, -0.04), face=P(0.35, 0.90, 0.25), elbow_l=P(-0.8, -0.2, -0.6), foot_l=P(-0.10, 0.72, 0.0), sole_r=T(-25, 36),
)
CROSS_THROUGH = pose(
    CROSS_HIT, pelvis=P(0.0, 0.32, -0.40), chest=T(-2, 42), sword=P(0.01, 0.46, -0.10), blade=P(-0.75, 0.60, -0.10),
    shield=P(-0.01, 0.44, -0.19), face=P(0.75, 0.60, -0.10),
)

# swept along the ground
RAKE_COCK = pose(
    CUT_COCK, pelvis=P(0.04, -0.06, -0.42), hips=T(-40, 18), chest=T(-64, 34), head=T(-4, -14),
    sword=P(0.44, 0.04, -0.12), blade=P(0.70, 0.40, 0.10), sole_r=T(-34, 40),
)
RAKE_HIT = pose(CUT_HIT, pelvis=P(0.0, 0.16, -0.46), hips=T(-2, 22), chest=T(12, 46), head=T(4, -16), sword=P(0.14, 0.45, -0.12), blade=P(-0.15, 0.98, 0.0))
RAKE_THROUGH = pose(CUT_THROUGH, pelvis=P(-0.02, 0.20, -0.46), chest=T(48, 42), head=T(10, -14), blade=P(-0.85, 0.50, 0.0))

# cut upward and gone: the leap back starts from the front foot
PART_COCK = pose(
    CUT_COCK, pelvis=P(0.0, 0.0, -0.36), hips=T(-26, 18), chest=T(-46, 32), head=T(0, -10),
    sword=P(0.26, 0.16, -0.40), blade=P(0.20, 0.90, -0.30), elbow_r=P(0.8, -0.7, -0.2),
)
PART_HIT = pose(CUT_HIT, pelvis=P(0.0, 0.14, -0.18), chest=T(12, 6), head=T(2, 4), sword=P(0.14, 0.46, 0.04), blade=P(0.0, 0.85, 0.52))
PART_AIR = pose(
    GUARD_D, pelvis=P(0.0, -0.04, -0.14), hips=T(-20, 16), chest=T(-14, 30), foot_l=P(-0.11, 0.34, 0.16), sole_l=T(8, 20),
    foot_r=P(0.17, -0.16, 0.12), sole_r=T(-35, 40),
)
PART_LAND = pose(GUARD_D, pelvis=P(0.0, -0.06, -0.38), chest=T(-18, 32))

# the leap that comes down in the cross
LEAP_CROUCH = pose(GUARD_D, pelvis=P(0.0, -0.08, -0.42), hips=T(-16, 26), chest=T(-14, 38), head=T(0, -16), sole_r=T(-30, 45))
LEAP_UP = pose(PLUNGE_UP_2H, **{channel: CROSS_COCK[channel] for channel in OTHER_ARM})
LEAP_TUCK = pose(PLUNGE_TUCK_2H, **{channel: CROSS_COCK[channel] for channel in OTHER_ARM})

# on one knee, the daggers crossed over the front thigh
KNEEL_D = pose(
    GUARD_D, pelvis=P(0.0, -0.10, -0.46), hips=T(-8, 10), chest=T(-4, 26), head=T(0, 30),
    sword=P(0.10, 0.38, -0.22), blade=P(-0.60, 0.75, -0.20), shield=P(-0.12, 0.36, -0.16), face=P(0.60, 0.75, -0.20),
    foot_l=P(-0.11, 0.36, 0.0), sole_l=T(6), foot_r=P(0.15, -0.40, 0.0), sole_r=T(-12, 62),
)
KNEEL_D_BREATH = pose(KNEEL_D, chest=T(-4, 28), head=T(0, 32), pelvis=P(0.0, -0.10, -0.465))
KNEEL_D_LOOK = pose(KNEEL_D, chest=T(-4, 14), head=T(0, -8))
PUSH_UP_D = pose(KNEEL_D, pelvis=P(0.0, 0.12, -0.26), hips=T(-10, 22), chest=T(-8, 30), head=T(0, -4), sole_r=T(-20, 45))
# struck out of his posture: the arms thrown wide, then down on the knee
REEL_D = pose(
    GUARD_D, pelvis=P(0.05, -0.26, -0.14), hips=T(-34, -14), chest=T(-46, -26, -10), head=T(-10, -22, -6),
    **both_arms(P(0.46, 0.14, -0.10), P(0.60, 0.40, 0.70), P(0.8, -0.6, -0.3)), foot_r=P(0.20, -0.52, 0.0), sole_r=T(-40, 10),
)
SLUMP_D = pose(KNEEL_D, pelvis=P(0.03, -0.16, -0.48), chest=T(-18, 36, -6), head=T(-8, 34), **both_arms(P(0.28, 0.24, -0.38), P(-0.10, 0.90, -0.30)))
SLUMP_D_BREATH = pose(SLUMP_D, chest=T(-16, 28, -5), head=T(-6, 20))

# out of breath after a chain of the last phase: the arms hanging, the back heaving
WINDED_D = pose(
    GUARD_D, pelvis=P(0.0, 0.02, -0.34), hips=T(-16, 14), chest=T(-12, 42), head=T(0, 24),
    **both_arms(P(0.28, 0.26, -0.40), P(-0.10, 0.90, -0.05)), foot_l=P(-0.12, 0.40, 0.0), sole_r=T(-35, 20),
)
WINDED_D_BREATH = pose(WINDED_D, pelvis=P(0.0, 0.01, -0.31), chest=T(-12, 31), head=T(0, 12))

# ---------------------------------------------------------------------------------------------------------------
# The change of weapon at 70%: the daggers crossed before the face, put away at the hips, the great sword off the back
# ---------------------------------------------------------------------------------------------------------------
DRAW_CLIP = "Draw_Sword"
# frames the daggers leave the hands and the sword enters them (KnightModel.DRAW_SECONDS)
DAGGERS_AWAY, SWORD_OUT = 27, 42
OATH = pose(
    GUARD_D, pelvis=P(0.0, 0.0, -0.06), hips=T(-8, 0), chest=T(-6, 4), head=T(0, 14),
    sword=P(0.08, 0.34, 0.04), blade=P(-0.45, 0.10, 0.88), elbow_r=P(0.8, -0.2, -0.7),
    shield=P(-0.08, 0.30, 0.0), face=P(0.45, 0.10, 0.88), elbow_l=P(-0.8, -0.2, -0.7), foot_l=P(-0.10, 0.14, 0.0), foot_r=P(0.12, -0.14, 0.0),
)
PUT_AWAY = pose(OATH, pelvis=P(0.0, 0.0, -0.10), chest=T(-6, 12), head=T(0, 6), **both_arms(P(0.30, 0.06, -0.44), P(0.10, -0.30, -0.95), P(0.8, -0.7, 0.0)))
REACH_BACK = pose(
    PUT_AWAY, hips=T(-14, 0), chest=T(-24, -2, 4), head=T(0, 2), sword=P(0.22, 0.02, 0.24), blade=P(-0.45, -0.25, -0.85), elbow_r=P(0.8, 0.5, 0.6),
    shield=P(-0.26, 0.22, -0.30), face=P(0.20, 0.90, 0.10), elbow_l=P(-0.9, -0.5, -0.4),
)
# both hands on the hilt again: where the left one sits when the sword is at the shoulder
HEAVY_LEFT = {"shield": P(0.17, 0.29, -0.05), "face": GUARD_HEAVY["blade"]}
DRAWN_HIGH = pose(REACH_BACK, hips=T(-10, 0), chest=T(-10, -8), sword=P(0.14, 0.12, 0.40), blade=P(0.10, -0.15, 0.98), elbow_r=P(0.9, 0.2, 0.4))

CLIPS = {
    "Dagger_Waiting_Loop": [(0, KNEEL_D), (55, KNEEL_D_BREATH), (110, KNEEL_D)],
    "Dagger_Rise": [(0, KNEEL_D), (14, KNEEL_D_LOOK), (24, KNEEL_D_LOOK), (38, PUSH_UP_D), (50, OATH), (58, OATH), (72, GUARD_D)],
    "Dagger_Idle_Loop": [(0, GUARD_D), (36, GUARD_D_BREATH), (72, GUARD_D)],
    "Dagger_Broken": [
        (0, GUARD_D), (4, REEL_D), (9, REEL_D), (17, SLUMP_D), (30, SLUMP_D_BREATH), (42, SLUMP_D), (54, KNEEL_D_LOOK), (62, PUSH_UP_D), (72, GUARD_D),
    ],
    "Dagger_Winded": [
        (0, GUARD_D), (8, WINDED_D), (17, WINDED_D_BREATH), (27, WINDED_D), (36, WINDED_D_BREATH), (44, WINDED_D), (57, GUARD_D),
    ],
    # 0.75 and 1.05 s
    "twin_fangs": [
        (0, GUARD_D), (11, CUT_COCK), (19.5, pose(CUT_COCK, chest=T(-74, 8, -4))), (22.5, CUT_HIT), (25, CUT_THROUGH), (28.5, CUT_THROUGH),
        (31.5, BACK_HIT), (34, BACK_THROUGH), (39, BACK_THROUGH), (47, BACK_REST), (52, FEET_BACK), (55, FEET_HOME), (60, GUARD_D),
    ],
    # 0.8 s
    "viper_lunge": [
        (0, GUARD_D), (10, STAB_COCK), (20, pose(STAB_COCK, pelvis=P(0.0, -0.18, -0.42))), (24, STAB_HIT), (28, STAB_HOLD), (38, STAB_HOLD),
        (46, FEET_BACK), (49, FEET_HOME), (54, GUARD_D),
    ],
    # 0.85 and 1.15 s; the model turns right round between 0.7 and 1.25 s (KnightModel.SPIN_SECONDS)
    "whirling_fangs": [
        (0, GUARD_D), (11, WHIRL_COCK), (20, pose(WHIRL_COCK, chest=T(-80, 20))), (24, WHIRL_OUT), (36, WHIRL_OUT), (42, CROSS_THROUGH), (52, CROSS_THROUGH),
        (57, FEET_BACK), (60, FEET_HOME), (66, GUARD_D),
    ],
    # 0.8, 1.0, 1.2 and, held back, 1.6 s
    "fang_flurry": [
        (0, GUARD_D), (11, CUT_COCK), (21, pose(CUT_COCK, chest=T(-74, 8, -4))), (24, CUT_HIT), (26.5, CUT_THROUGH), (30, BACK_HIT), (32.5, BACK_THROUGH),
        (36, CUT_HIT), (38, CUT_THROUGH), (43, CROSS_COCK), (45.5, CROSS_COCK), (48, CROSS_HIT), (51, CROSS_THROUGH), (64, CROSS_THROUGH),
        (74, FEET_BACK), (77, FEET_HOME), (84, GUARD_D),
    ],
    # 0.7 s
    "low_rake": [
        (0, GUARD_D), (10, RAKE_COCK), (18, pose(RAKE_COCK, chest=T(-70, 36))), (21, RAKE_HIT), (24, RAKE_THROUGH), (31, RAKE_THROUGH),
        (38, FEET_BACK), (41, FEET_HOME), (48, GUARD_D),
    ],
    # 0.7 s, then he is off the ground from 0.75 to 1.1 s
    "parting_cut": [
        (0, GUARD_D), (10, PART_COCK), (18, pose(PART_COCK, chest=T(-50, 34))), (21, PART_HIT), (24, PART_HIT), (28, PART_AIR), (33, PART_LAND), (38, PART_LAND), (48, GUARD_D),
    ],
    # 1.0 s, in the air from 0.5 s
    "falling_scissors": [
        (0, GUARD_D), (8, LEAP_CROUCH), (14, pose(LEAP_CROUCH, pelvis=P(0.0, -0.10, -0.46))), (18, LEAP_UP), (24, LEAP_TUCK), (27, LEAP_UP),
        (30, CROSS_HIT), (33, CROSS_THROUGH), (50, CROSS_THROUGH), (60, FEET_BACK), (64, FEET_HOME), (72, GUARD_D),
    ],
    DRAW_CLIP: [
        (0, GUARD_D), (9, OATH), (17, OATH), (25, PUT_AWAY), (29, PUT_AWAY), (40, REACH_BACK), (43, REACH_BACK), (51, DRAWN_HIGH), (55, DRAWN_HIGH),
        (66, pose(GUARD_HEAVY, **HEAVY_LEFT)),
    ],
}
CUTS = {"twin_fangs", "fang_flurry", "low_rake", "falling_scissors"}
# clip: (step of the library, the arms on top of it)
CARRIED = {"Dagger_Walk_Loop": ("Walk_Loop", CARRY_D), "Dagger_Run_Loop": ("Jog_Fwd_Loop", CARRY_D)}
