"""The sword clips of the two holds without a buckler, in the channels of tools_src/sword_rig.py: the sword alone in
one hand (FREE, clips *_Free) and both hands on the hilt (TWO_HANDS, clips *_2H). Baked by
build_melee_animations.py next to the sword-and-buckler clips of tools_src/sword_moves.py, which stay as they are.

FREE: the same moves as with the buckler (same frames, so the fighter's times hold), the left arm empty. Walking,
running and standing at rest it swings as in the library clip; in the authored clips (guard, cuts, plunge, flinch)
it hangs by the hip and counters the sword hand (free_arm), never parked at the chest as if a buckler were there.

TWO_HANDS (the owner asked for it "as in Dark Souls or Elden Ring": both hands hold and strike): the rig puts the
left hand on the hilt below the sword hand in every frame, so these poses only say where the sword hand goes, and
keep it where both arms reach (in front of the body, between the shoulders). One carry pose serves the idle, the
walk, the run, the sprint and the jump; the combo is three cuts of its own, heavier and slower than the one-handed
ones (UnarmedFighter.Move.GREAT_*; tests/unit/test_two_hand_clips.gd holds the times together).
"""

from sword_moves import (
    CARRIED_CLIPS as SHIELD_CARRIED, CHAIN_FRAMES as SHIELD_CHAIN_FRAMES, CLIPS as SHIELD_CLIPS,
    CUT1_COCK, CUT1_HIT, CUT1_HOLD, CUT1_HOLD_END, CUT1_LEAD, CUT1_THROUGH,
    CUT2_COCK, CUT2_HIT, CUT2_HOLD, CUT2_HOLD_END, CUT2_THROUGH,
    CUT3_HIT, CUT3_HOLD, CUT3_HOLD_END, CUT3_RISING, CUT3_THROUGH, CUT3_TOP,
    CUTS as SHIELD_CUTS, FEET_BACK, FEET_HOME, FRONT_FOOT_HOME, GUARD, HIT, HIT_SETTLED,
    PLUNGE_HELD, PLUNGE_REACH, PLUNGE_TUCK, PLUNGE_TUCK_END, PLUNGE_UP, REST, REST_BREATH,
    STEP_BACK, HEAVY_HIT, HEAVY_HOLD, HEAVY_HOLD_END, HEAVY_LEAD, HEAVY_THROUGH,
    THRUST_BACK, THRUST_COCK, THRUST_HIT, THRUST_HOLD, THRUST_LONG_COCK, THRUST_LONG_HIT, THRUST_LONG_HOLD, FOOT_STEPPED_IN, LAST_CUT_RISE_SHARE, PLUNGE_LANDED, PLUNGE_SUNK, RISE_SHARE,
    pose, rising, stepping_in,
)
import shield_holds
from sword_rig import FREE, P, T, TWO_HANDS

# ---------------------------------------------------------------------------------------------------------------
# FREE: sword alone
# ---------------------------------------------------------------------------------------------------------------
# The empty hand hangs here (chest space) with the sword hand in the guard, the back of the hand out.
FREE_HAND_HOME = (-0.27, 0.04, -0.48)
FREE_HAND_FACE = P(-1.0, 0.3, 0.0)
FREE_ELBOW = P(-0.5, -1.0, -0.1)
# How much of the sword hand's travel from the guard the empty hand answers: back when the sword goes forward,
# out when it crosses, up a little when it is raised (the arm that balances a cut). Opened up from (0.25, 0.45, 0.22):
# the arm went back but not wide enough to read as the counterweight of Elden Ring's one-handed cuts (comparison
# A19). Numbers of Claude, the owner did not choose them.
FREE_COUNTER = (0.45, 0.8, 0.3)


def free_arm(sword) -> dict:
    """The empty left arm for a sword hand at `sword`: the channels the buckler arm had."""
    right, forward, up = -sword.x, -sword.y, sword.z
    home_right, home_forward, home_up = FREE_HAND_HOME
    counter_right, counter_forward, counter_up = FREE_COUNTER
    guard = GUARD["sword"]

    return {
        "shield": P(
            home_right - counter_right * abs(right + guard.x),
            home_forward - counter_forward * (forward + guard.y),
            home_up + counter_up * max(up - guard.z, 0.0),
        ),
        "face": FREE_HAND_FACE,
        "elbow_l": FREE_ELBOW,
    }


def freed(keys: list) -> list:
    """The keys of a sword-and-buckler clip with the buckler arm emptied: every key that moves the sword hand
    moves the empty one against it, and what a key said of the buckler is dropped."""
    emptied = []

    for frame, key in keys:
        kept = {channel: value for channel, value in key.items() if channel not in ("shield", "face", "elbow_l")}
        emptied.append((frame, {**kept, **(free_arm(key["sword"]) if "sword" in key else {})}))

    return emptied


def named(clip: str, suffix: str) -> str:
    """Clip_Suffix, or Clip_Suffix_Loop for a looping clip (Godot loops what ends in _Loop)."""
    return f"{clip[:-5]}_{suffix}_Loop" if clip.endswith("_Loop") else f"{clip}_{suffix}"


FREE_AUTHORED = (
    "Sword_Idle_Loop", "Slash_Diagonal", "Slash_Horizontal", "Chop", "Jump_Chop", "Hit", "Draw", "Sheathe", "Heavy_Slash",
    "Run_Slash", "Smash", "Thrust", "Thrust_Long",
)
FREE_CLIPS = {named(clip, "Free"): freed(SHIELD_CLIPS[clip]) for clip in FREE_AUTHORED}
# at rest the sword arm keeps its pose and the left one breathes with the library idle; in the steps both arms
# swing as in the library clip, the sword in the fist (the keys are not used by an arm that swings)
FREE_CARRIED = {
    named(clip, "Free"): SHIELD_CARRIED[clip]
    for clip in ("Idle_Armed_Loop", "Walk_Armed_Loop", "Run_Armed_Loop", "Sprint_Armed_Loop", "Roll_Armed")
}
FREE_SWINGING = {
    "Idle_Armed_Free_Loop": ("l",), "Walk_Armed_Free_Loop": ("l", "r"), "Run_Armed_Free_Loop": ("l", "r"),
    "Sprint_Armed_Free_Loop": ("l", "r"), "Roll_Armed_Free": ("l",),
}

# ---------------------------------------------------------------------------------------------------------------
# TWO_HANDS: both hands on the hilt
# ---------------------------------------------------------------------------------------------------------------
ELBOWS_DOWN = {"elbow_r": P(0.9, -0.3, -0.5), "elbow_l": P(-0.9, -0.2, -0.6)}
# Middle guard: the hilt in front of the belly, the point up and forward at the height of the eyes, the trunk
# less turned than behind the buckler (both shoulders work).
GUARD_2H = pose(
    GUARD, hips=T(-20, 6), chest=T(-10, 14), sword=P(0.00, 0.36, -0.24), blade=P(-0.15, 0.55, 0.82), **ELBOWS_DOWN,
)
GUARD_2H_BREATH = pose(GUARD_2H, pelvis=P(0.0, -0.03, -0.16), chest=T(-10, 15.5), sword=P(0.00, 0.36, -0.25))
# Carried: the hilt by the right hip, the blade slanting up across the chest to the left shoulder. One pose for
# standing, walking, running, sprinting, jumping and rolling: the hands never leave the hilt between them.
# 6 cm further out than before: walking, the right forearm brushed 1.4 cm into the belly (ARMS)
CARRY_2H = pose(GUARD_2H, sword=P(-0.05, 0.47, -0.16), blade=P(-0.42, 0.30, 0.86))
CARRY_2H_BOB = pose(CARRY_2H, sword=P(-0.05, 0.47, -0.175))
# Standing at rest: the same carry, a little lower. With the point down it read as a sword dangling from one
# hand: seen from the front the hilt and both hands hid behind the hip.
REST_2H = pose(GUARD_2H, sword=P(-0.03, 0.41, -0.16), blade=P(-0.38, 0.35, 0.86))
REST_2H_BREATH = pose(REST_2H, sword=P(-0.03, 0.41, -0.168))
# Running: the hilt by the right ribs and the blade up over the right shoulder, so the trunk leaning into the
# run does not lay it flat at the waist.
RUN_2H = pose(GUARD_2H, sword=P(0.06, 0.36, -0.13), blade=P(0.30, -0.25, 0.92))
RUN_2H_BOB = pose(RUN_2H, sword=P(0.06, 0.36, -0.145))

# Great cut 1, from the right shoulder down to the left: the hilt goes up beside the right ear with the trunk
# wound back, both arms drive it down through the front and the blade ends low on the left. The cuts end with
# the arms long (the hilt 42 cm and more ahead of the chest): 10 cm nearer, both forearms lay across the belly.
GREAT1_COCK = pose(
    CUT1_COCK, sword=P(0.24, 0.12, 0.26), blade=P(0.0, -0.80, 0.60), elbow_r=P(1.0, -0.3, 0.2),
    elbow_l=P(-0.3, 0.6, -0.7),
)
GREAT1_HIT = pose(
    CUT1_HIT, sword=P(0.02, 0.42, 0.0), blade=P(-0.25, 0.85, 0.46), elbow_r=P(0.7, -0.2, -0.7),
    elbow_l=P(-0.7, -0.2, -0.7),
)
GREAT1_THROUGH = pose(
    CUT1_THROUGH, sword=P(0.00, 0.42, -0.22), blade=P(-0.70, 0.60, -0.30), elbow_r=P(0.5, 0.0, -0.9),
    elbow_l=P(-0.9, -0.3, -0.3),
)
GREAT1_HOLD = pose(CUT1_HOLD, sword=P(0.00, 0.40, -0.22), blade=P(-0.85, 0.40, -0.35), elbow_r=P(0.5, 0.0, -0.9), elbow_l=P(-0.9, -0.3, -0.3))
# the hands held a little out in front of the turning trunk: kept where the cut left them, the right forearm went
# 1.2 cm into the belly as the trunk rose (ARMS)
GREAT1_HOLD_END = {**rising(GREAT1_HOLD, GUARD_2H, RISE_SHARE), "sword": P(-0.02, 0.46, -0.18)}
# Great cut 2, from the left shoulder across to the right, the back foot shuffling up.
GREAT2_COCK = pose(
    CUT2_COCK, sword=P(-0.04, 0.34, 0.18), blade=P(-0.55, -0.40, 0.73), elbow_r=P(0.4, 0.6, -0.6),
    elbow_l=P(-1.0, -0.2, 0.0),
)
GREAT2_HIT = pose(
    CUT2_HIT, sword=P(0.04, 0.42, -0.02), blade=P(-0.15, 0.94, 0.30), elbow_r=P(0.7, -0.2, -0.7),
    elbow_l=P(-0.7, -0.2, -0.7),
)
GREAT2_THROUGH = pose(
    CUT2_THROUGH, sword=P(0.10, 0.48, -0.20), blade=P(-0.30, 0.80, 0.40), elbow_r=P(0.9, -0.4, -0.3),
    elbow_l=P(-0.4, 0.1, -0.9),
)
GREAT2_HOLD = pose(CUT2_HOLD, sword=P(0.10, 0.48, -0.20), blade=P(-0.22, 0.82, 0.36), elbow_r=P(0.9, -0.4, -0.3), elbow_l=P(-0.4, 0.1, -0.9))
GREAT2_HOLD_END = rising(GREAT2_HOLD, GUARD_2H, RISE_SHARE)
# Great cut 3, overhead: the hilt climbs over the head with both elbows high, the hips drop over a long step and
# the blade comes down to the ground in front.
GREAT3_RISING = pose(
    CUT3_RISING, sword=P(0.16, 0.12, 0.10), blade=P(0.50, -0.10, 0.86), elbow_r=P(1.0, -0.3, 0.0),
    elbow_l=P(-0.8, 0.2, -0.5),
)
GREAT3_TOP = pose(
    CUT3_TOP, sword=P(0.04, 0.06, 0.42), blade=P(0.0, -0.62, 0.78), elbow_r=P(0.9, 0.3, 0.3),
    elbow_l=P(-0.9, 0.3, 0.3),
)
GREAT3_LAG = {"blade": P(0.0, -0.35, 0.94)}
GREAT3_HIT = pose(
    CUT3_HIT, sword=P(0.02, 0.42, 0.04), blade=P(-0.05, 0.90, 0.42), elbow_r=P(0.7, -0.2, -0.7),
    elbow_l=P(-1.0, -0.2, -0.4),
)
GREAT3_THROUGH = pose(CUT3_THROUGH, sword=P(0.04, 0.44, -0.04), blade=P(0.0, 0.84, 0.54), elbow_r=P(0.8, -0.2, -0.6), elbow_l=P(-0.8, -0.2, -0.6))
GREAT3_HOLD = pose(CUT3_HOLD, sword=P(0.04, 0.44, -0.04), blade=P(0.0, 0.85, 0.52), elbow_r=P(0.8, -0.2, -0.6), elbow_l=P(-0.8, -0.2, -0.6))
GREAT3_HOLD_END = {**rising(GREAT3_HOLD, GUARD_2H, LAST_CUT_RISE_SHARE), **FOOT_STEPPED_IN}
# The heavy great cut: the overhead one held at the top, the trunk arched back and the blade hanging down the back,
# then a longer step and the blade all the way to the ground.
GREAT_HEAVY_TOP = pose(GREAT3_TOP, pelvis=P(0.0, 0.02, -0.10), chest=T(-18, -26), blade=P(0.0, -0.85, 0.50))
GREAT_HEAVY_HIT = pose(GREAT3_HIT, pelvis=P(0.0, 0.36, -0.34), foot_l=P(-0.08, 0.90, 0.0), blade=P(-0.05, 0.97, 0.20))
GREAT_HEAVY_THROUGH = pose(GREAT3_THROUGH, pelvis=P(0.0, 0.50, -0.47), foot_l=P(-0.08, 0.94, 0.0), blade=P(0.0, 0.98, 0.05))
GREAT_HEAVY_HOLD = pose(GREAT3_HOLD, pelvis=P(0.0, 0.50, -0.50), foot_l=P(-0.08, 0.94, 0.0), blade=P(0.0, 0.98, 0.02))
# the same for the heavy cut; the blade lifted a little more, or the fist turned over (ARMS, 146 degrees)
GREAT_HEAVY_HOLD_END = {**rising(GREAT_HEAVY_HOLD, GUARD_2H, LAST_CUT_RISE_SHARE), **FOOT_STEPPED_IN, "sword": P(0.04, 0.50, -0.08), "blade": P(0.0, 0.9, 0.4)}
# The thrusts with both hands on the shaft: the same body as the one-handed ones, the hands lower and closer in.
ARMS_BACK_2H = {"elbow_r": P(0.8, -0.8, 0.2), "elbow_l": P(-0.5, -0.3, -0.8)}
ARMS_OUT_2H = {"elbow_r": P(0.7, -0.2, -0.7), "elbow_l": P(-0.7, -0.2, -0.7)}
THRUST_2H_COCK = pose(THRUST_COCK, sword=P(0.26, -0.10, -0.20), blade=P(-0.10, 1.0, 0.02), **ARMS_BACK_2H)
# between the guard and the right hip the hands go round the side of the waist, not through it
THRUST_2H_ROUND = {"sword": P(0.27, 0.15, -0.23)}
# the trunk stays square at the hit: turned as in the one-handed thrust, the left hand could not follow the hilt
THRUST_2H_HIT = pose(THRUST_HIT, chest=T(2, 24, 2), sword=P(0.04, 0.56, -0.06), blade=P(-0.03, 0.98, 0.18), **ARMS_OUT_2H)
THRUST_2H_HOLD = pose(THRUST_HOLD, chest=T(2, 24, 2), sword=P(0.04, 0.58, -0.07), blade=P(-0.03, 0.98, 0.18), **ARMS_OUT_2H)
THRUST_2H_BACK = pose(THRUST_BACK, sword=P(0.24, -0.02, -0.20), blade=P(-0.10, 1.0, 0.02), **ARMS_BACK_2H)
THRUST_2H_LONG_COCK = pose(THRUST_LONG_COCK, sword=P(0.27, -0.10, -0.20), blade=P(-0.10, 1.0, 0.02), **ARMS_BACK_2H)
THRUST_2H_LONG_HIT = pose(THRUST_LONG_HIT, chest=T(-4, 34, 2), sword=P(0.03, 0.52, 0.04), blade=P(-0.03, 0.89, 0.45), **ARMS_OUT_2H)
THRUST_2H_LONG_HOLD = pose(THRUST_LONG_HOLD, chest=T(-4, 34, 2), sword=P(0.03, 0.54, 0.04), blade=P(-0.03, 0.89, 0.45), **ARMS_OUT_2H)
GREAT_RUN_HIT = pose(GREAT1_HIT, pelvis=HEAVY_HIT["pelvis"], foot_l=HEAVY_HIT["foot_l"])
GREAT_RUN_THROUGH = pose(GREAT1_THROUGH, pelvis=HEAVY_THROUGH["pelvis"], foot_l=HEAVY_THROUGH["foot_l"])
GREAT_RUN_HOLD = pose(GREAT1_HOLD, pelvis=HEAVY_HOLD["pelvis"], foot_l=HEAVY_HOLD["foot_l"])
GREAT_RUN_HOLD_END = {**rising(GREAT_RUN_HOLD, GUARD_2H, RISE_SHARE), "sword": GREAT1_HOLD_END["sword"]}
PLUNGE_UP_2H = pose(PLUNGE_UP, sword=GREAT3_TOP["sword"], blade=GREAT3_TOP["blade"], elbow_r=GREAT3_TOP["elbow_r"], elbow_l=GREAT3_TOP["elbow_l"])
PLUNGE_TUCK_2H = pose(PLUNGE_TUCK, sword=GREAT3_TOP["sword"], blade=GREAT3_TOP["blade"], elbow_r=GREAT3_TOP["elbow_r"], elbow_l=GREAT3_TOP["elbow_l"])
# the landing of sword_moves.PLUNGE_LANDED with both hands on the hilt
PLUNGE_LANDED_2H = pose(GREAT3_THROUGH, **{part: PLUNGE_LANDED[part] for part in ("pelvis", "hips", "chest", "head")})
PLUNGE_SUNK_2H = pose(PLUNGE_LANDED_2H, pelvis=PLUNGE_SUNK["pelvis"], chest=PLUNGE_SUNK["chest"])
HIT_2H = pose(HIT, sword=P(0.14, 0.20, -0.16), blade=P(0.30, 0.30, 0.90), elbow_r=P(1.0, -0.4, -0.2), elbow_l=P(-1.0, -0.2, -0.4))
HIT_2H_SETTLED = pose(HIT_SETTLED, sword=P(0.08, 0.28, -0.26), blade=P(0.0, 0.50, 0.86), **ELBOWS_DOWN)
# On the way back to the guard the trunk turns back under the hands: with them left in the hold, the right forearm
# went through the belly half way (ARMS). At the step back the hands are already out in front.
GREAT1_RECOVER = {**STEP_BACK, "sword": P(0.02, 0.44, -0.16)}
GREAT_RUN_RECOVER = GREAT1_RECOVER
GREAT_HEAVY_RECOVER = {**FEET_BACK, "sword": P(0.04, 0.44, -0.04)}
THRUST_2H_LONG_RECOVER = GREAT1_RECOVER
# The feet come home as in the one-handed cuts; the last key is the two-handed guard.
TWO_HAND_CLIPS = {
    "Sword_Idle_2H_Loop": [(0, GUARD_2H), (45, GUARD_2H_BREATH), (90, GUARD_2H)],
    "Great_Diagonal": [
        (0, GUARD_2H), (9, GREAT1_COCK), (10.5, CUT1_LEAD), (12, GREAT1_HIT), (14, GREAT1_THROUGH), (17, GREAT1_HOLD),
        (23, GREAT1_HOLD_END), (28, GREAT1_RECOVER), (34, GUARD_2H),
    ],
    "Great_Horizontal": [
        (0, GREAT1_HOLD_END), (7, GREAT2_COCK), (8.5, {"hips": T(10, 10), "blade": P(-0.8, -0.15, 0.6)}), (10, GREAT2_HIT),
        (13, GREAT2_THROUGH), (15, GREAT2_HOLD), (21, GREAT2_HOLD_END), (24, FEET_BACK), (26, FRONT_FOOT_HOME),
        (28, FEET_HOME), (30, GUARD_2H),
    ],
    "Great_Chop": [
        (0, GREAT2_HOLD_END), (7, GREAT3_RISING), (12, GREAT3_TOP), (14, GREAT3_LAG), (16, GREAT3_HIT), (18, GREAT3_THROUGH),
        (21, GREAT3_HOLD), *stepping_in(21, 31, GREAT3_HOLD_END), (37, FEET_BACK), (40, FEET_HOME), (44, GUARD_2H),
    ],
    # the same frames as the one-handed plunge: the fighter waits in the air on the same hold
    "Jump_Chop_2H": [
        (0, PLUNGE_TUCK_2H), (PLUNGE_TUCK_END, PLUNGE_TUCK_2H), (PLUNGE_REACH, PLUNGE_UP_2H), (PLUNGE_HELD, PLUNGE_UP_2H),
        (22, GREAT3_HIT), (24, PLUNGE_LANDED_2H), (26, PLUNGE_SUNK_2H), *stepping_in(26, 33, GREAT3_HOLD_END), (36, FEET_BACK), (38, FEET_HOME), (40, GUARD_2H),
    ],
    "Great_Heavy": [
        (0, GUARD_2H), (9, GREAT3_RISING), (16, GREAT3_TOP), (27, GREAT_HEAVY_TOP), (29, GREAT3_LAG), (31, GREAT_HEAVY_HIT),
        (34, GREAT_HEAVY_THROUGH), (38, GREAT_HEAVY_HOLD), *stepping_in(38, 48, GREAT_HEAVY_HOLD_END), (54, GREAT_HEAVY_RECOVER), (57, FEET_HOME),
        (62, GUARD_2H),
    ],
    # the overhead great cut from the guard (mace and axe)
    "Great_Smash": [
        (0, GUARD_2H), (8, GREAT3_RISING), (13, GREAT3_TOP), (15, GREAT3_LAG), (17, GREAT3_HIT), (19, GREAT3_THROUGH),
        (22, GREAT3_HOLD), *stepping_in(22, 32, GREAT3_HOLD_END), (38, FEET_BACK), (41, FEET_HOME), (45, GUARD_2H),
    ],
    "Great_Thrust": [
        (0, GUARD_2H), (3.5, THRUST_2H_ROUND), (7, THRUST_2H_COCK), (10.5, THRUST_2H_HIT), (14, THRUST_2H_HOLD),
        (20, THRUST_2H_BACK), (26, {**STEP_BACK, **THRUST_2H_ROUND}), (32, GUARD_2H),
    ],
    "Great_Thrust_Long": [
        (0, THRUST_2H_BACK), (8, THRUST_2H_LONG_COCK), (12, THRUST_2H_LONG_HIT), (16, THRUST_2H_LONG_HOLD),
        (24, pose(THRUST_2H_LONG_HOLD, pelvis=P(0.0, 0.40, -0.36))), (30, THRUST_2H_LONG_RECOVER), (38, GUARD_2H),
    ],
    "Great_Run_Slash": [
        (0, GREAT1_COCK), (8, pose(GREAT1_COCK, pelvis=P(0.04, -0.06, -0.16))), (10.5, HEAVY_LEAD), (12, GREAT_RUN_HIT),
        (14, GREAT_RUN_THROUGH), (18, GREAT_RUN_HOLD), (26, GREAT_RUN_HOLD_END), (31, GREAT_RUN_RECOVER), (38, GUARD_2H),
    ],
    "Hit_2H": [
        (0, GUARD_2H), (2, {"foot_r": P(0.17, -0.38, 0.05)}), (3, HIT_2H), (7, HIT_2H_SETTLED),
        (13, {"foot_r": P(0.17, -0.36, 0.04)}), (18, GUARD_2H),
    ],
}
STEP_2H = [(0.0, CARRY_2H), (0.25, CARRY_2H_BOB), (0.5, CARRY_2H), (0.75, CARRY_2H_BOB), (1.0, CARRY_2H)]
STRIDE_2H = [(0.0, RUN_2H), (0.25, RUN_2H_BOB), (0.5, RUN_2H), (0.75, RUN_2H_BOB), (1.0, RUN_2H)]
TUCKED_2H = pose(CARRY_2H, sword=P(-0.05, 0.44, -0.10))
HELD_2H = [(0.0, TUCKED_2H), (1.0, TUCKED_2H)]
# Rolling: the blade lies along the axis the body turns over, as with one hand (see ROLL_TUCK), out to the left so
# the second hand still reaches the hilt.
# The hilt held up by the chest, over the knees that come up to it in the curled roll (TUCK_DEGREES).
ROLL_2H = pose(CARRY_2H, sword=P(0.0, 0.36, 0.12), blade=P(-0.92, 0.15, 0.35))
TWO_HAND_CARRIED = {
    "Idle_Armed_2H_Loop": ("ual1.glb", "Idle_Loop", [(0.0, REST_2H), (0.5, REST_2H_BREATH), (1.0, REST_2H)], None),
    "Walk_Armed_2H_Loop": ("ual1.glb", "Walk_Loop", STEP_2H, None),
    "Run_Armed_2H_Loop": ("ual1.glb", "Jog_Fwd_Loop", STRIDE_2H, None),
    "Sprint_Armed_2H_Loop": ("ual1.glb", "Sprint_Loop", STRIDE_2H, None),
    "Roll_Armed_2H": ("ual1.glb", "Roll", [(0.0, TUCKED_2H), (0.06, ROLL_2H), (0.8, ROLL_2H), (1.0, TUCKED_2H)], None),
    # in the air and landing the hands stay on the hilt (the unarmed clips threw the arms wide, sword and all)
    "Jump_Air_2H_Loop": ("combat.glb", "Jump_Air_Loop", HELD_2H, None),
    "Jump_Land_2H": ("ual1.glb", "Jump_Land", HELD_2H, None),
}

# what build_melee_animations.py bakes on top of the sword-and-buckler set
CLIPS = {**FREE_CLIPS, **TWO_HAND_CLIPS, **shield_holds.CLIPS}
CARRIED_CLIPS = {**FREE_CARRIED, **TWO_HAND_CARRIED, **shield_holds.CARRIED_CLIPS}
SWINGING_ARMS = FREE_SWINGING
HOLDS = {
    **{name: FREE for name in (*FREE_CLIPS, *FREE_CARRIED)},
    **{name: TWO_HANDS for name in (*TWO_HAND_CLIPS, *TWO_HAND_CARRIED)},
    **shield_holds.HOLDS,
}
# frame the blade crosses the target and frame the next cut may start (UnarmedFighter's times, at 30 a second)
STRIKE_FRAMES = {
    "Great_Diagonal": 12, "Great_Horizontal": 10, "Great_Chop": 16, "Great_Heavy": 31, "Great_Smash": 17, "Great_Run_Slash": 12,
}
THRUST_FRAMES = {"Great_Thrust": 10.5, "Great_Thrust_Long": 12}
GREAT_CHAIN_FRAMES = {
    "Great_Diagonal": 23, "Great_Horizontal": 21, "Great_Chop": 31, "Great_Heavy": 48, "Great_Smash": 32, "Great_Run_Slash": 26,
    "Great_Thrust": 20, "Great_Thrust_Long": 24,
}
CHAIN_FRAMES = {
    **{named(clip, "Free"): frame for clip, frame in SHIELD_CHAIN_FRAMES.items()}, **GREAT_CHAIN_FRAMES,
    **shield_holds.CHAIN_FRAMES,
}
CUTS = {*(named(clip, "Free") for clip in SHIELD_CUTS if clip in FREE_AUTHORED), *STRIKE_FRAMES, "Jump_Chop_2H"}
