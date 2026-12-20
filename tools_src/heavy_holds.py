"""The heavy two-handed clips of the club, the axe and the mace (WeaponStyles.Style.HEAVY, clips *_Heavy_2H), in the
channels of tools_src/sword_rig.py. Baked by build_melee_animations.py next to the clips of sword_holds.py.

The swords keep the middle guard in front of the chest (sword_holds.TWO_HAND_CLIPS); a heavy head is carried on the
right shoulder instead, the haft slanting up and back over it, and every blow starts from there: the reference
(audit item A22, a great club and a great axe) holds the weapon on the shoulder and lets its weight pull the body
forward into the blow. The left hand still takes the haft HILT_SPACING below the right one (the three weapons have
their second grip there, build_starter_weapons.py and build_more_weapons.py), so the rig closes both hands on the
haft in every frame (TWO_HANDS hold).

Every blow has the frames of the two-handed sword clip it stands for (the strike, the chain frame and the length
are UnarmedFighter's times; changing them is balance, a question for the owner): only the poses change.
"""

from sword_holds import (
    CUT1_LEAD, FEET_BACK, FEET_HOME, FOOT_STEPPED_IN, FRONT_FOOT_HOME, GREAT1_COCK, GREAT1_HIT, GREAT1_HOLD,
    GREAT1_RECOVER, GREAT1_THROUGH, GREAT2_COCK, GREAT2_HIT, GREAT2_HOLD, GREAT2_THROUGH, GREAT3_HIT, GREAT3_HOLD,
    GREAT3_LAG, GREAT3_RISING, GREAT3_THROUGH, GREAT3_TOP, GREAT_CHAIN_FRAMES, GREAT_HEAVY_HIT, GREAT_HEAVY_HOLD,
    GREAT_HEAVY_RECOVER, GREAT_HEAVY_THROUGH, GREAT_HEAVY_TOP, GREAT_RUN_HIT, GREAT_RUN_HOLD,
    GREAT_RUN_THROUGH, GUARD_2H, HEAVY_LEAD, LAST_CUT_RISE_SHARE, PLUNGE_UP_2H, RISE_SHARE, STRIKE_FRAMES, pose,
    rising, stepping_in,
)
from sword_rig import P, T, TWO_HANDS

# ---------------------------------------------------------------------------------------------------------------
# Carry on the shoulder (numbers of the Claude, the owner did not choose them)
# ---------------------------------------------------------------------------------------------------------------
# The right fist in front of the right shoulder at its height, the forearm standing up from an elbow that hangs
# down and forward; the haft lies back over the shoulder about 30 degrees above level (it passes within a hand of the
# shoulder joint), so the head rides behind the shoulder, clear of the head, and the wrist does not fold. The left
# fist 8.75 cm down the haft, in front of the right breast. The trunk stands squarer than in the sword guard (the
# weight is on the shoulder, not held out).
HEAVY_ARMS = {
    "sword": P(0.18, 0.22, 0.0), "blade": P(0.10, -0.85, 0.50), "elbow_r": P(0.4, 0.3, -1.0),
    "elbow_l": P(-0.4, 0.3, -1.0),
}
GUARD_HEAVY = pose(GUARD_2H, hips=T(-16, 4), chest=T(-8, 8), **HEAVY_ARMS)
GUARD_HEAVY_BREATH = pose(GUARD_HEAVY, pelvis=P(0.0, -0.03, -0.165), chest=T(-8, 9.5), sword=P(0.18, 0.22, -0.01))
# Standing, walking and running the trunk and the legs are the library clip's: only the arms count.
CARRY_HEAVY = GUARD_HEAVY
CARRY_HEAVY_BOB = pose(CARRY_HEAVY, sword=P(0.18, 0.22, -0.015))
REST_HEAVY = pose(CARRY_HEAVY, sword=P(0.18, 0.22, -0.02))
REST_HEAVY_BREATH = pose(REST_HEAVY, sword=P(0.18, 0.22, -0.028))
# Running and landing, the library clip pitches the chest forward by 50 to 70 degrees (measured on the baked
# Run_Heavy_2H: the hand in the chest the same as in the guard, the blade 0.69 forward in the world): the haft lies
# almost along the back in the chest, so in the world it still leans back over the shoulder.
RUN_HEAVY = pose(CARRY_HEAVY, blade=P(0.20, -0.94, 0.20))
# the landing crouch pitches it further still
LAND_HEAVY = pose(CARRY_HEAVY, blade=P(0.26, -0.96, -0.02))
RUN_HEAVY_BOB = pose(RUN_HEAVY, sword=P(0.18, 0.22, -0.015))

# ---------------------------------------------------------------------------------------------------------------
# The blows: the weight pulls the body after the head
# ---------------------------------------------------------------------------------------------------------------
# On the strike and through it the chest leans further over the front foot and the hips drop and go forward
# (numbers of the Claude): the sword cut stops the body upright, the heavy head drags it on.
WEIGHT_LEAN = T(0, 6)
WEIGHT_DROP = P(0.0, 0.05, -0.04)
# the hands a little higher, or the leaning trunk catches the left forearm on the thigh (GRIP 5.6 cm)
WEIGHT_REACH = P(0.0, 0.0, 0.04)


def weighted(base: dict) -> dict:
    """`base` with the trunk carried forward by the weapon's head."""
    return pose(
        base, chest=base["chest"] + WEIGHT_LEAN, pelvis=base["pelvis"] + WEIGHT_DROP, sword=base["sword"] + WEIGHT_REACH,
    )


def rising_to_shoulder(held: dict, share: float, **kept) -> dict:
    """The follow-through rising toward the shoulder carry (sword_moves.rising), with what the cut keeps."""
    return {**rising(held, GUARD_HEAVY, share), **kept}


# From the shoulder the head goes further back before the first blow: the trunk winds 12 degrees more.
HEAVY1_COCK = pose(GREAT1_COCK, chest=GREAT1_COCK["chest"] + T(12, -4))
HEAVY1_HIT, HEAVY1_THROUGH, HEAVY1_HOLD = weighted(GREAT1_HIT), weighted(GREAT1_THROUGH), weighted(GREAT1_HOLD)
HEAVY1_HOLD_END = rising_to_shoulder(HEAVY1_HOLD, RISE_SHARE, sword=P(-0.02, 0.50, -0.14))
HEAVY2_HIT, HEAVY2_THROUGH, HEAVY2_HOLD = weighted(GREAT2_HIT), weighted(GREAT2_THROUGH), weighted(GREAT2_HOLD)
HEAVY2_HOLD_END = rising_to_shoulder(HEAVY2_HOLD, RISE_SHARE)
HEAVY3_HIT, HEAVY3_THROUGH, HEAVY3_HOLD = weighted(GREAT3_HIT), weighted(GREAT3_THROUGH), weighted(GREAT3_HOLD)
HEAVY3_HOLD_END = rising_to_shoulder(HEAVY3_HOLD, LAST_CUT_RISE_SHARE, **FOOT_STEPPED_IN)
CHARGED_HIT, CHARGED_THROUGH = weighted(GREAT_HEAVY_HIT), weighted(GREAT_HEAVY_THROUGH)
CHARGED_HOLD = weighted(GREAT_HEAVY_HOLD)
CHARGED_HOLD_END = rising_to_shoulder(
    CHARGED_HOLD, LAST_CUT_RISE_SHARE, **FOOT_STEPPED_IN, sword=P(0.04, 0.50, -0.08), blade=P(0.0, 0.9, 0.4),
)
RUN_HIT, RUN_THROUGH, RUN_HOLD = weighted(GREAT_RUN_HIT), weighted(GREAT_RUN_THROUGH), weighted(GREAT_RUN_HOLD)
RUN_HOLD_END = rising_to_shoulder(RUN_HOLD, RISE_SHARE, sword=HEAVY1_HOLD_END["sword"])

# On the way back to the shoulder the weapon stands up on the right first: going straight from a low finish to the
# shoulder carry the head swept through the head and the left hand lost the haft (GRIP 7 cm).
# Stepping back, the head stands up in front first: left lying to the left from the cut while the hands turned
# toward the shoulder, the left hand fell 4.5 to 6 cm off the haft (frames 25 to 29; further out was worse, it is
# the left arm's reach).
HEAVY_RECOVER = {**GREAT1_RECOVER, "blade": P(-0.15, 0.55, 0.82)}
# the cock over the left shoulder 4 cm nearer, for the same reason (3.4 cm at frame 7, 5.2 cm 4 cm further out)
HEAVY2_COCK = pose(GREAT2_COCK, sword=P(-0.04, 0.30, 0.18))
RAISE_TO_SHOULDER = {"sword": P(0.16, 0.36, -0.06), "blade": P(0.35, 0.05, 0.94)}

# The frames are those of the sword clip in the comment (sword_holds.TWO_HAND_CLIPS).
HEAVY_CLIPS = {
    # Sword_Idle_2H_Loop
    "Guard_Heavy_2H_Loop": [(0, GUARD_HEAVY), (45, GUARD_HEAVY_BREATH), (90, GUARD_HEAVY)],
    # Great_Diagonal
    "Heavy_Diagonal_2H": [
        (0, GUARD_HEAVY), (9, HEAVY1_COCK), (10.5, CUT1_LEAD), (12, HEAVY1_HIT), (14, HEAVY1_THROUGH), (17, HEAVY1_HOLD),
        (23, HEAVY1_HOLD_END), (28, HEAVY_RECOVER), (31, RAISE_TO_SHOULDER), (34, GUARD_HEAVY),
    ],
    # Great_Horizontal
    "Heavy_Sweep_2H": [
        (0, HEAVY1_HOLD_END), (7, HEAVY2_COCK), (8.5, {"hips": T(10, 10), "blade": P(-0.8, -0.15, 0.6)}),
        (10, HEAVY2_HIT), (13, HEAVY2_THROUGH), (15, HEAVY2_HOLD), (21, HEAVY2_HOLD_END), (24, FEET_BACK),
        (26, FRONT_FOOT_HOME), (27, RAISE_TO_SHOULDER), (28, FEET_HOME), (30, GUARD_HEAVY),
    ],
    # Great_Chop
    "Heavy_Overhead_2H": [
        (0, HEAVY2_HOLD_END), (7, GREAT3_RISING), (12, GREAT3_TOP), (14, GREAT3_LAG), (16, HEAVY3_HIT),
        (18, HEAVY3_THROUGH), (21, HEAVY3_HOLD), *stepping_in(21, 31, HEAVY3_HOLD_END), (37, FEET_BACK), (40, FEET_HOME),
        (44, GUARD_HEAVY),
    ],
    # Great_Smash: from the shoulder the head goes straight up over it and down in front
    "Heavy_Smash_2H": [
        (0, GUARD_HEAVY), (8, GREAT3_RISING), (13, GREAT3_TOP), (15, GREAT3_LAG), (17, HEAVY3_HIT),
        (19, HEAVY3_THROUGH), (22, HEAVY3_HOLD), *stepping_in(22, 32, HEAVY3_HOLD_END), (38, FEET_BACK), (41, FEET_HOME),
        (45, GUARD_HEAVY),
    ],
    # Great_Heavy
    "Heavy_Charged_2H": [
        (0, GUARD_HEAVY), (9, GREAT3_RISING), (16, GREAT3_TOP), (27, GREAT_HEAVY_TOP), (29, GREAT3_LAG),
        (31, CHARGED_HIT), (34, CHARGED_THROUGH), (38, CHARGED_HOLD), *stepping_in(38, 48, CHARGED_HOLD_END),
        (54, GREAT_HEAVY_RECOVER), (57, FEET_HOME), (62, GUARD_HEAVY),
    ],
    # Great_Run_Slash
    "Heavy_Run_2H": [
        (0, HEAVY1_COCK), (8, pose(HEAVY1_COCK, pelvis=P(0.04, -0.06, -0.16))), (10.5, HEAVY_LEAD), (12, RUN_HIT),
        (14, RUN_THROUGH), (18, RUN_HOLD), (26, RUN_HOLD_END), (31, HEAVY_RECOVER), (35, RAISE_TO_SHOULDER), (38, GUARD_HEAVY),
    ],
    # Jump_Chop_2H: the same frames as the one-handed plunge, the fighter waits in the air on the same hold
    "Jump_Chop_Heavy_2H": [
        (0, PLUNGE_UP_2H), (19, PLUNGE_UP_2H), (22, HEAVY3_HIT), (24, HEAVY3_THROUGH), (27, HEAVY3_HOLD),
        *stepping_in(27, 33, HEAVY3_HOLD_END), (36, FEET_BACK), (38, FEET_HOME), (40, GUARD_HEAVY),
    ],
}
# the sword clip each heavy blow takes its frames from (tests/unit/test_heavy_two_hand.gd holds them together)
SWORD_CLIP_BY_HEAVY = {
    "Heavy_Diagonal_2H": "Great_Diagonal", "Heavy_Sweep_2H": "Great_Horizontal", "Heavy_Overhead_2H": "Great_Chop",
    "Heavy_Smash_2H": "Great_Smash", "Heavy_Charged_2H": "Great_Heavy", "Heavy_Run_2H": "Great_Run_Slash",
}
STEP_HEAVY = [(0.0, CARRY_HEAVY), (0.25, CARRY_HEAVY_BOB), (0.5, CARRY_HEAVY), (0.75, CARRY_HEAVY_BOB), (1.0, CARRY_HEAVY)]
STRIDE_HEAVY = [(0.0, RUN_HEAVY), (0.25, RUN_HEAVY_BOB), (0.5, RUN_HEAVY), (0.75, RUN_HEAVY_BOB), (1.0, RUN_HEAVY)]
HELD_HEAVY = [(0.0, CARRY_HEAVY), (1.0, CARRY_HEAVY)]
LANDED_HEAVY = [(0.0, LAND_HEAVY), (1.0, LAND_HEAVY)]
HEAVY_CARRIED = {
    "Idle_Heavy_2H_Loop": ("ual1.glb", "Idle_Loop", [(0.0, REST_HEAVY), (0.5, REST_HEAVY_BREATH), (1.0, REST_HEAVY)], None),
    "Walk_Heavy_2H_Loop": ("ual1.glb", "Walk_Loop", STEP_HEAVY, None),
    "Run_Heavy_2H_Loop": ("ual1.glb", "Jog_Fwd_Loop", STRIDE_HEAVY, None),
    "Sprint_Heavy_2H_Loop": ("ual1.glb", "Sprint_Loop", STRIDE_HEAVY, None),
    "Jump_Air_Heavy_2H_Loop": ("combat.glb", "Jump_Air_Loop", HELD_HEAVY, None),
    "Jump_Land_Heavy_2H": ("ual1.glb", "Jump_Land", LANDED_HEAVY, None),
}

# what build_melee_animations.py bakes on top of sword_moves and sword_holds
CLIPS = HEAVY_CLIPS
CARRIED_CLIPS = HEAVY_CARRIED
HOLDS = {name: TWO_HANDS for name in (*HEAVY_CLIPS, *HEAVY_CARRIED)}
CHAIN_FRAMES = {heavy: GREAT_CHAIN_FRAMES[sword] for heavy, sword in SWORD_CLIP_BY_HEAVY.items()}
CUTS = {*(heavy for heavy, sword in SWORD_CLIP_BY_HEAVY.items() if sword in STRIKE_FRAMES), "Jump_Chop_Heavy_2H"}
