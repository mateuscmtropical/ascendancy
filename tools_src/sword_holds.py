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
    CUTS as SHIELD_CUTS, FEET_BACK, FEET_HOME, FRONT_FOOT_HOME, GUARD, HIT, HIT_SETTLED, PLUNGE_UP, REST, REST_BREATH,
    STEP_BACK, pose,
)
from sword_rig import FREE, P, T, TWO_HANDS

# ---------------------------------------------------------------------------------------------------------------
# FREE: sword alone
# ---------------------------------------------------------------------------------------------------------------
# The empty hand hangs here (chest space) with the sword hand in the guard, the back of the hand out.
FREE_HAND_HOME = (-0.27, 0.04, -0.48)
FREE_HAND_FACE = P(-1.0, 0.3, 0.0)
FREE_ELBOW = P(-0.5, -1.0, -0.1)
# How much of the sword hand's travel from the guard the empty hand answers: back when the sword goes forward,
# out when it crosses, up a little when it is raised (the arm that balances a cut).
FREE_COUNTER = (0.25, 0.45, 0.22)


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


FREE_AUTHORED = ("Sword_Idle_Loop", "Slash_Diagonal", "Slash_Horizontal", "Chop", "Jump_Chop", "Hit", "Draw", "Sheathe")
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
ELBOWS_DOWN = {"elbow_r": P(0.7, -0.5, -0.6), "elbow_l": P(-0.7, -0.4, -0.7)}
# Middle guard: the hilt in front of the belly, the point up and forward at the height of the eyes, the trunk
# less turned than behind the buckler (both shoulders work).
GUARD_2H = pose(
    GUARD, hips=T(-20, 6), chest=T(-10, 14), sword=P(0.06, 0.30, -0.30), blade=P(-0.15, 0.55, 0.82), **ELBOWS_DOWN,
)
GUARD_2H_BREATH = pose(GUARD_2H, pelvis=P(0.0, -0.03, -0.16), chest=T(-10, 15.5), sword=P(0.06, 0.30, -0.31))
# Carried: the hilt by the right hip, the blade slanting up across the chest to the left shoulder. One pose for
# standing, walking, running, sprinting, jumping and rolling: the hands never leave the hilt between them.
CARRY_2H = pose(GUARD_2H, sword=P(0.05, 0.27, -0.30), blade=P(-0.42, 0.30, 0.86))
CARRY_2H_BOB = pose(CARRY_2H, sword=P(0.05, 0.27, -0.315))
# Standing at rest: the hands lower, the point forward and down to the left, off the ground.
REST_2H = pose(GUARD_2H, sword=P(0.10, 0.22, -0.42), blade=P(-0.35, 0.86, -0.36))
REST_2H_BREATH = pose(REST_2H, sword=P(0.10, 0.22, -0.428))

# Great cut 1, from the right shoulder down to the left: the hilt goes up beside the right ear with the trunk
# wound back, both arms drive it down through the front and the blade ends low on the left.
GREAT1_COCK = pose(
    CUT1_COCK, sword=P(0.20, 0.04, 0.26), blade=P(0.30, -0.50, 0.81), elbow_r=P(1.0, -0.3, 0.2),
    elbow_l=P(-0.3, 0.6, -0.7),
)
GREAT1_HIT = pose(
    CUT1_HIT, sword=P(0.02, 0.42, 0.0), blade=P(-0.25, 0.85, 0.46), elbow_r=P(0.7, -0.2, -0.7),
    elbow_l=P(-0.7, -0.2, -0.7),
)
GREAT1_THROUGH = pose(
    CUT1_THROUGH, sword=P(-0.10, 0.34, -0.22), blade=P(-0.30, 0.90, 0.30), elbow_r=P(0.5, 0.0, -0.9),
    elbow_l=P(-0.9, -0.3, -0.3),
)
GREAT1_HOLD = pose(CUT1_HOLD, sword=P(-0.12, 0.33, -0.23), blade=P(-0.34, 0.90, 0.26), elbow_r=P(0.5, 0.0, -0.9), elbow_l=P(-0.9, -0.3, -0.3))
GREAT1_HOLD_END = pose(GREAT1_HOLD, pelvis=CUT1_HOLD_END["pelvis"], hips=CUT1_HOLD_END["hips"], chest=CUT1_HOLD_END["chest"])
# Great cut 2, from the left shoulder across to the right, the back foot shuffling up.
GREAT2_COCK = pose(
    CUT2_COCK, sword=P(-0.14, 0.18, 0.12), blade=P(-0.55, -0.40, 0.73), elbow_r=P(0.4, 0.6, -0.6),
    elbow_l=P(-1.0, -0.2, 0.0),
)
GREAT2_HIT = pose(
    CUT2_HIT, sword=P(0.04, 0.42, -0.02), blade=P(-0.15, 0.94, 0.30), elbow_r=P(0.7, -0.2, -0.7),
    elbow_l=P(-0.7, -0.2, -0.7),
)
GREAT2_THROUGH = pose(
    CUT2_THROUGH, sword=P(0.12, 0.32, -0.20), blade=P(-0.30, 0.80, 0.40), elbow_r=P(0.9, -0.4, -0.3),
    elbow_l=P(-0.4, 0.1, -0.9),
)
GREAT2_HOLD = pose(CUT2_HOLD, sword=P(0.12, 0.31, -0.21), blade=P(-0.22, 0.82, 0.36), elbow_r=P(0.9, -0.4, -0.3), elbow_l=P(-0.4, 0.1, -0.9))
GREAT2_HOLD_END = pose(GREAT2_HOLD, pelvis=CUT2_HOLD_END["pelvis"], hips=CUT2_HOLD_END["hips"], chest=CUT2_HOLD_END["chest"])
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
    elbow_l=P(-0.7, -0.2, -0.7),
)
GREAT3_THROUGH = pose(CUT3_THROUGH, sword=P(0.04, 0.36, -0.08), blade=P(0.0, 0.92, 0.34), elbow_r=P(0.8, -0.2, -0.6), elbow_l=P(-0.8, -0.2, -0.6))
GREAT3_HOLD = pose(CUT3_HOLD, sword=P(0.04, 0.36, -0.08), blade=P(0.0, 0.93, 0.30), elbow_r=P(0.8, -0.2, -0.6), elbow_l=P(-0.8, -0.2, -0.6))
GREAT3_HOLD_END = pose(GREAT3_HOLD, pelvis=CUT3_HOLD_END["pelvis"], hips=CUT3_HOLD_END["hips"], chest=CUT3_HOLD_END["chest"])
PLUNGE_UP_2H = pose(PLUNGE_UP, sword=GREAT3_TOP["sword"], blade=GREAT3_TOP["blade"], elbow_r=GREAT3_TOP["elbow_r"], elbow_l=GREAT3_TOP["elbow_l"])
HIT_2H = pose(HIT, sword=P(0.14, 0.20, -0.16), blade=P(0.30, 0.30, 0.90), elbow_r=P(1.0, -0.4, -0.2), elbow_l=P(-1.0, -0.2, -0.4))
HIT_2H_SETTLED = pose(HIT_SETTLED, sword=P(0.08, 0.28, -0.26), blade=P(0.0, 0.50, 0.86), **ELBOWS_DOWN)
# The feet come home as in the one-handed cuts; the last key is the two-handed guard.
TWO_HAND_CLIPS = {
    "Sword_Idle_2H_Loop": [(0, GUARD_2H), (45, GUARD_2H_BREATH), (90, GUARD_2H)],
    "Great_Diagonal": [
        (0, GUARD_2H), (9, GREAT1_COCK), (10.5, CUT1_LEAD), (12, GREAT1_HIT), (14, GREAT1_THROUGH), (17, GREAT1_HOLD),
        (23, GREAT1_HOLD_END), (28, STEP_BACK), (34, GUARD_2H),
    ],
    "Great_Horizontal": [
        (0, GREAT1_HOLD_END), (7, GREAT2_COCK), (8.5, {"hips": T(10, 10), "blade": P(-0.8, -0.15, 0.6)}), (10, GREAT2_HIT),
        (13, GREAT2_THROUGH), (15, GREAT2_HOLD), (21, GREAT2_HOLD_END), (24, FEET_BACK), (26, FRONT_FOOT_HOME),
        (28, FEET_HOME), (30, GUARD_2H),
    ],
    "Great_Chop": [
        (0, GREAT2_HOLD_END), (7, GREAT3_RISING), (12, GREAT3_TOP), (14, GREAT3_LAG), (16, GREAT3_HIT), (18, GREAT3_THROUGH),
        (21, GREAT3_HOLD), (31, GREAT3_HOLD_END), (37, FEET_BACK), (40, FEET_HOME), (44, GUARD_2H),
    ],
    # the same frames as the one-handed plunge: the fighter waits in the air on the same hold
    "Jump_Chop_2H": [
        (0, PLUNGE_UP_2H), (19, PLUNGE_UP_2H), (22, GREAT3_HIT), (24, GREAT3_THROUGH), (27, GREAT3_HOLD),
        (33, GREAT3_HOLD_END), (36, FEET_BACK), (38, FEET_HOME), (40, GUARD_2H),
    ],
    "Hit_2H": [
        (0, GUARD_2H), (2, {"foot_r": P(0.17, -0.38, 0.05)}), (3, HIT_2H), (7, HIT_2H_SETTLED),
        (13, {"foot_r": P(0.17, -0.36, 0.04)}), (18, GUARD_2H),
    ],
}
STEP_2H = [(0.0, CARRY_2H), (0.25, CARRY_2H_BOB), (0.5, CARRY_2H), (0.75, CARRY_2H_BOB), (1.0, CARRY_2H)]
HELD_2H = [(0.0, CARRY_2H), (1.0, CARRY_2H)]
TWO_HAND_CARRIED = {
    "Idle_Armed_2H_Loop": ("ual1.glb", "Idle_Loop", [(0.0, REST_2H), (0.5, REST_2H_BREATH), (1.0, REST_2H)], None),
    "Walk_Armed_2H_Loop": ("ual1.glb", "Walk_Loop", STEP_2H, None),
    "Run_Armed_2H_Loop": ("ual1.glb", "Jog_Fwd_Loop", STEP_2H, None),
    "Sprint_Armed_2H_Loop": ("ual1.glb", "Sprint_Loop", STEP_2H, None),
    "Roll_Armed_2H": ("ual1.glb", "Roll", HELD_2H, None),
    # in the air and landing the hands stay on the hilt (the unarmed clips threw the arms wide, sword and all)
    "Jump_Air_2H_Loop": ("combat.glb", "Jump_Air_Loop", HELD_2H, None),
    "Jump_Land_2H": ("ual1.glb", "Jump_Land", HELD_2H, None),
}

# what build_melee_animations.py bakes on top of the sword-and-buckler set
CLIPS = {**FREE_CLIPS, **TWO_HAND_CLIPS}
CARRIED_CLIPS = {**FREE_CARRIED, **TWO_HAND_CARRIED}
SWINGING_ARMS = FREE_SWINGING
HOLDS = {**{name: FREE for name in (*FREE_CLIPS, *FREE_CARRIED)}, **{name: TWO_HANDS for name in (*TWO_HAND_CLIPS, *TWO_HAND_CARRIED)}}
# frame the blade crosses the target and frame the next cut may start (UnarmedFighter's times, at 30 a second)
STRIKE_FRAMES = {"Great_Diagonal": 12, "Great_Horizontal": 10, "Great_Chop": 16}
GREAT_CHAIN_FRAMES = {"Great_Diagonal": 23, "Great_Horizontal": 21, "Great_Chop": 31}
CHAIN_FRAMES = {**{named(clip, "Free"): frame for clip, frame in SHIELD_CHAIN_FRAMES.items()}, **GREAT_CHAIN_FRAMES}
CUTS = {*(named(clip, "Free") for clip in SHIELD_CUTS if clip in FREE_AUTHORED), *STRIKE_FRAMES, "Jump_Chop_2H"}
