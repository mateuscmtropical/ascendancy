"""Key poses of the two holds of the buckler without a sword in the fist, baked into melee.glb with the rest.

SHIELD_ONLY: the buckler on the left arm and the right hand a fist (Elden Ring with the right hand empty). Standing
at peace, walking, running and blocking it uses the sword-and-buckler clips, whose right arm already hangs or
swings as an empty one would; its own clips are the fight idle with the fist up, four punches of the right hand
(the timings of the unarmed jab, cross, hook and uppercut) and the buckler coming off the back and going back.

SHIELD_TWO_HANDS: both hands on the buckler (sword_rig puts the right palm on its rim). From the reference
"Elden Ring Attack Animations [Small Shield Attacks]", two-handed part: at rest the shield hangs in front of the
hips, in the guard it is pushed out at arm's length in front of the chest, and the light attack winds it back
beside the right shoulder and swats it forward through a lunge, then back across from the left.
"""

from sword_moves import (
    ARMS_DOWN, BLOCK, CLIPS as SHIELD_CLIPS, GUARD, GUARD_BREATH, REST, STEP_BACK, pose,
)
from sword_rig import SHIELD_ONLY, SHIELD_TWO_HANDS, P, T

# ---------------------------------------------------------------------------------------------------------------
# SHIELD_ONLY
# ---------------------------------------------------------------------------------------------------------------
RIGHT_ARM = ("sword", "blade", "elbow_r")
# the fist up by the chin behind the buckler, knuckles up
FIST_UP = {"sword": P(0.20, 0.22, -0.16), "blade": P(-0.2, 0.2, 0.95), "elbow_r": P(0.6, -0.6, -0.6)}
FIST_GUARD = pose(GUARD, **FIST_UP)
FIST_GUARD_BREATH = pose(GUARD_BREATH, **FIST_UP)
# a punch lands with the knuckles level: the line through the fist points to the left
LEVEL = P(-1.0, 0.0, 0.15)

JAB_COCK = pose(FIST_GUARD, chest=T(-30, 16), sword=P(0.24, 0.10, -0.16))
JAB_HIT = pose(FIST_GUARD, pelvis=P(0.0, 0.08, -0.17), chest=T(-2, 20), sword=P(0.06, 0.62, -0.04), blade=LEVEL)
JAB_HOLD = pose(JAB_HIT, sword=P(0.08, 0.56, -0.06))

CROSS_COCK = pose(FIST_GUARD, hips=T(-36, 4), chest=T(-44, 14), sword=P(0.26, 0.04, -0.14))
CROSS_HIT = pose(
    FIST_GUARD, pelvis=P(0.0, 0.14, -0.20), hips=T(-6, 8), chest=T(22, 24), head=T(4, 6),
    sword=P(-0.02, 0.66, -0.02), blade=LEVEL, elbow_r=P(0.8, -0.2, -0.5), sole_r=T(-25, 35),
)
CROSS_HOLD = pose(CROSS_HIT, chest=T(26, 26), sword=P(0.0, 0.60, -0.04))

HOOK_COCK = pose(FIST_GUARD, chest=T(-44, 14), sword=P(0.38, 0.10, -0.10), elbow_r=P(1.0, -0.3, 0.0))
HOOK_HIT = pose(
    FIST_GUARD, pelvis=P(0.0, 0.06, -0.19), hips=T(-8, 8), chest=T(26, 22), sword=P(-0.05, 0.36, -0.06),
    blade=P(-0.3, 0.3, 0.9), elbow_r=P(1.0, 0.0, 0.1), sole_r=T(-25, 30),
)
HOOK_THROUGH = pose(HOOK_HIT, chest=T(34, 22), sword=P(-0.10, 0.36, -0.06))

UPPER_COCK = pose(
    FIST_GUARD, pelvis=P(0.0, -0.03, -0.25), chest=T(-34, 24), sword=P(0.24, 0.12, -0.42), blade=P(-1.0, 0.2, 0.0),
)
UPPER_HIT = pose(
    FIST_GUARD, pelvis=P(0.0, 0.08, -0.10), hips=T(-10, 4), chest=T(10, 8), head=T(2, -4),
    sword=P(0.08, 0.40, 0.10), blade=P(-1.0, 0.0, 0.2), elbow_r=P(0.4, -0.2, -1.0),
)
UPPER_HOLD = pose(UPPER_HIT, sword=P(0.08, 0.38, 0.14))


def empty_handed(keys: list, kept: tuple) -> list:
    """The keys of the sword-and-buckler draw or sheathe with the right arm left hanging; the keys at the indices
    `kept` stay as they are (the armed rest the clip starts from or ends in)."""
    hanging = {channel: ARMS_DOWN[channel] for channel in RIGHT_ARM}

    return [(frame, key if index in kept else {**key, **hanging}) for index, (frame, key) in enumerate(keys)]


SHIELD_ONLY_CLIPS = {
    "Sword_Idle_Shield_Only_Loop": [(0, FIST_GUARD), (45, FIST_GUARD_BREATH), (90, FIST_GUARD)],
    "Punch_Shield_1": [(0, FIST_GUARD), (3, JAB_COCK), (6, JAB_HIT), (9, JAB_HOLD), (16, FIST_GUARD), (26, FIST_GUARD)],
    "Punch_Shield_2": [
        (0, FIST_GUARD), (4, CROSS_COCK), (9, CROSS_HIT), (13, CROSS_HOLD), (22, FIST_GUARD), (30, FIST_GUARD),
    ],
    "Punch_Shield_3": [(0, FIST_GUARD), (3, HOOK_COCK), (6, HOOK_HIT), (9, HOOK_THROUGH), (15, FIST_GUARD), (19, FIST_GUARD)],
    "Punch_Shield_4": [(0, FIST_GUARD), (4, UPPER_COCK), (7, UPPER_HIT), (10, UPPER_HOLD), (17, FIST_GUARD), (21, FIST_GUARD)],
    "Draw_Shield_Only": empty_handed(SHIELD_CLIPS["Draw"], (len(SHIELD_CLIPS["Draw"]) - 1,)),
    "Sheathe_Shield_Only": empty_handed(SHIELD_CLIPS["Sheathe"], (0,)),
}

# ---------------------------------------------------------------------------------------------------------------
# SHIELD_TWO_HANDS
# ---------------------------------------------------------------------------------------------------------------
ELBOWS_OUT = {"elbow_l": P(-0.8, -0.3, -0.6), "elbow_r": P(0.8, -0.3, -0.6)}
PUSHED = pose(GUARD, hips=T(-14, 6), chest=T(-6, 14), shield=P(-0.08, 0.34, -0.24), face=P(0.0, 1.0, 0.1), **ELBOWS_OUT)
PUSHED_BREATH = pose(PUSHED, pelvis=P(0.0, -0.03, -0.16), chest=T(-6, 15.5), shield=P(-0.08, 0.34, -0.25))
# further out and to the left than before: the left forearm sat 2.6 cm inside the trunk (ARMS)
HUNG = pose(PUSHED, shield=P(-0.08, 0.42, -0.30), face=P(0.0, 1.0, 0.2))
HUNG_BREATH = pose(HUNG, shield=P(-0.08, 0.42, -0.308))
HELD = pose(PUSHED, shield=P(-0.05, 0.37, -0.26))
HELD_BOB = pose(HELD, shield=P(-0.05, 0.37, -0.275))
# running and in the air the trunk leans and folds: the buckler rides higher, in front of the stomach
TUCKED = pose(PUSHED, shield=P(-0.06, 0.38, -0.14))
TUCKED_BOB = pose(TUCKED, shield=P(-0.06, 0.38, -0.155))
# the trunk leans into a run and the buckler would lie flat as a tray with it: its face tips up by the lean
JOGGED = pose(TUCKED, face=P(0.0, 1.0, 0.7))
JOGGED_BOB = pose(TUCKED_BOB, face=P(0.0, 1.0, 0.7))
SPRINTED = pose(TUCKED, face=P(0.0, 1.0, 1.0))
SPRINTED_BOB = pose(TUCKED_BOB, face=P(0.0, 1.0, 1.0))
WALL = pose(BLOCK, hips=T(-20, 8), chest=T(-12, 24), shield=P(-0.08, 0.40, 0.04), face=P(0.0, 1.0, 0.1), **ELBOWS_OUT)
WALL_SETTLED = pose(WALL, pelvis=P(0.0, -0.03, -0.23), shield=P(-0.08, 0.39, 0.03))

# a blow held on the buckler in both hands: driven back to the face, the trunk thrown back, the knees give
WALL_HIT = pose(WALL, pelvis=P(0.0, -0.14, -0.27), hips=T(-20, 2), chest=T(-16, -1), shield=P(-0.08, 0.28, 0.12), face=P(0.0, 0.9, 0.45))

# Bash 1: wound up over the right shoulder, swatted forward at the height of the face through a short lunge.
BASH1_COCK = pose(
    PUSHED, pelvis=P(0.02, -0.08, -0.14), hips=T(-30, 2), chest=T(-48, 6), shield=P(0.12, 0.19, 0.16),
    face=P(0.5, 0.85, 0.3), foot_l=P(-0.11, 0.34, 0.08),
)
BASH1_HIT = pose(
    PUSHED, pelvis=P(0.0, 0.20, -0.25), hips=T(0, 12), chest=T(8, 26), head=T(2, 6), shield=P(0.0, 0.46, 0.06),
    face=P(0.0, 1.0, 0.0), foot_l=P(-0.10, 0.62, 0.0), sole_r=T(-25, 35),
)
BASH1_HOLD = pose(BASH1_HIT, pelvis=P(0.0, 0.22, -0.28), chest=T(14, 30), shield=P(-0.04, 0.44, 0.02), face=P(-0.15, 1.0, 0.0))
# Bash 2, from where the first one ends: back across from the left.
BASH2_COCK = pose(
    BASH1_HOLD, pelvis=P(-0.02, 0.10, -0.20), hips=T(10, 8), chest=T(40, 14), shield=P(-0.30, 0.16, 0.12),
    face=P(-0.8, 0.6, 0.1),
)
BASH2_HIT = pose(
    BASH1_HIT, pelvis=P(0.0, 0.26, -0.26), hips=T(-10, 10), chest=T(-24, 24), shield=P(0.04, 0.46, 0.06),
    face=P(0.1, 1.0, 0.0), foot_l=P(-0.10, 0.66, 0.0),
)
BASH2_HOLD = pose(BASH2_HIT, chest=T(-30, 28), shield=P(0.08, 0.44, 0.02))
# The heavy bash (the button held): the back foot steps back and the buckler goes up over the right shoulder, the
# body sinks while it waits, then the long lunge of the heavy cut and the buckler slammed forward and down.
SLAM_COCK = pose(
    PUSHED, pelvis=P(0.05, -0.18, -0.22), hips=T(-40, -2), chest=T(-60, -6), head=T(-10, 0), shield=P(0.10, 0.20, 0.22),
    face=P(0.4, 0.7, 0.6), foot_r=P(0.19, -0.44, 0.0), foot_l=P(-0.11, 0.26, 0.0),
)
SLAM_COCK_DEEP = pose(SLAM_COCK, pelvis=P(0.06, -0.22, -0.28), chest=T(-66, -10), shield=P(0.12, 0.18, 0.24))
SLAM_LEAD = {"hips": T(-10, 8), "pelvis": P(0.02, 0.08, -0.24), "foot_l": P(-0.11, 0.50, 0.10)}
SLAM_HIT = pose(
    PUSHED, pelvis=P(0.0, 0.34, -0.33), hips=T(4, 14), chest=T(10, 34), head=T(2, 6), shield=P(0.0, 0.46, -0.04),
    face=P(0.0, 1.0, -0.2), foot_l=P(-0.10, 0.88, 0.0), sole_r=T(-25, 35),
)
SLAM_THROUGH = pose(
    SLAM_HIT, pelvis=P(0.0, 0.44, -0.38), chest=T(16, 40), shield=P(-0.02, 0.46, -0.08), face=P(0.0, 0.9, 0.4),
    foot_l=P(-0.10, 0.94, 0.0),
)
SLAM_HOLD = pose(SLAM_THROUGH, pelvis=P(0.0, 0.42, -0.41))
SLAM_HOLD_END = pose(SLAM_HOLD, pelvis=P(0.0, 0.40, -0.38), chest=T(14, 36))

SHIELD_2H_CLIPS = {
    "Sword_Idle_Shield_2H_Loop": [(0, PUSHED), (45, PUSHED_BREATH), (90, PUSHED)],
    "Block_Shield_2H_Loop": [(0, WALL), (13, WALL_SETTLED), (26, WALL)],
    "Shield_Hit_2H": [(0, PUSHED), (2, WALL), (4, WALL_HIT), (9, WALL_SETTLED), (18, PUSHED)],
    "Bash_Shield_1": [(0, PUSHED), (3, BASH1_COCK), (6, BASH1_HIT), (9, BASH1_HOLD), (13, BASH1_HOLD), (19, STEP_BACK), (26, PUSHED)],
    "Bash_Shield_2": [(0, BASH1_HOLD), (4, BASH2_COCK), (9, BASH2_HIT), (13, BASH2_HOLD), (22, STEP_BACK), (30, PUSHED)],
    "Bash_Shield_Heavy": [
        (0, PUSHED), (8, SLAM_COCK), (25, SLAM_COCK_DEEP), (28, SLAM_LEAD), (30, SLAM_HIT), (33, SLAM_THROUGH),
        (37, SLAM_HOLD), (46, SLAM_HOLD_END), (52, STEP_BACK), (60, PUSHED),
    ],
}
STEP = [(0.0, HELD), (0.25, HELD_BOB), (0.5, HELD), (0.75, HELD_BOB), (1.0, HELD)]
STRIDE = [(0.0, JOGGED), (0.25, JOGGED_BOB), (0.5, JOGGED), (0.75, JOGGED_BOB), (1.0, JOGGED)]
DASH = [(0.0, SPRINTED), (0.25, SPRINTED_BOB), (0.5, SPRINTED), (0.75, SPRINTED_BOB), (1.0, SPRINTED)]
STILL = [(0.0, TUCKED), (1.0, TUCKED)]
RAISED = [(0.0, WALL), (0.5, WALL_SETTLED), (1.0, WALL)]
SHIELD_2H_CARRIED = {
    "Idle_Shield_2H_Loop": ("ual1.glb", "Idle_Loop", [(0.0, HUNG), (0.5, HUNG_BREATH), (1.0, HUNG)], None),
    "Walk_Shield_2H_Loop": ("ual1.glb", "Walk_Loop", STEP, None),
    "Run_Shield_2H_Loop": ("ual1.glb", "Jog_Fwd_Loop", STRIDE, None),
    "Sprint_Shield_2H_Loop": ("ual1.glb", "Sprint_Loop", DASH, None),
    "Jump_Air_Shield_2H_Loop": ("combat.glb", "Jump_Air_Loop", STILL, None),
    "Jump_Land_Shield_2H": ("ual1.glb", "Jump_Land", STILL, None),
    # shield up on the move, paced as the sword-and-buckler ones (sword_moves.CARRIED_CLIPS)
    "Block_Walk_Shield_2H_Loop": ("ual1.glb", "Walk_Loop", RAISED, 1.03),
    "Block_Run_Shield_2H_Loop": ("ual1.glb", "Jog_Fwd_Loop", RAISED, None),
}

CLIPS = {**SHIELD_ONLY_CLIPS, **SHIELD_2H_CLIPS}
CARRIED_CLIPS = SHIELD_2H_CARRIED
# the buckler held up on the move stays where the standing wall has it (sword_moves.STEADY_SHIELD)
STEADY_SHIELD = {"Block_Walk_Shield_2H_Loop": WALL, "Block_Run_Shield_2H_Loop": WALL}
HOLDS = {
    **{name: SHIELD_ONLY for name in SHIELD_ONLY_CLIPS},
    **{name: SHIELD_TWO_HANDS for name in (*SHIELD_2H_CLIPS, *SHIELD_2H_CARRIED)},
}
# frame the next blow may start (the chain seconds of UnarmedFighter's jab, cross, hook, uppercut and heavy cut)
CHAIN_FRAMES = {
    "Punch_Shield_1": 11, "Punch_Shield_2": 14, "Punch_Shield_3": 10, "Punch_Shield_4": 11,
    "Bash_Shield_1": 11, "Bash_Shield_2": 14, "Bash_Shield_Heavy": 46,
}
