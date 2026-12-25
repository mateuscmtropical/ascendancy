"""The hero's other sword combos: art/animations/sword_links.glb (`links` in the game).

A library of its own, so melee.glb is not baked again for it. Same channels and solver as the rest (sword_rig.py). The
sword had one combo of four cuts; these are two more, and UnarmedFighter goes round the three (FighterMoves.CUT_ROUTES):

  the turning one   a backhand falling from the left shoulder, a crouched sweep at the knees, a whole turn of the body
                    into a flat cut (the clip winds and opens the arm; BlowFlourish turns the body) and a deep thrust
  the quick one     two short cuts on one breath, down and back up, then the blade goes round the head into a cut on a
                    passing step of the right foot, and a backhand from above ends it on a long lunge of the left

What was taken from the owner's reference is technique, not moves: the blow itself takes one or two frames after a
clear wind-up, the trunk turns whole, the stance is wide and low and the rhythm changes inside a combo. As in
sword_moves.py a cut starts on the pose the one before it holds. No blow leaves the ground (owner). Frames at 30 a
second; STRIKE_FRAMES, CHAIN_FRAMES and the lengths are the fighter's times (features/combat/move_times.gd,
tests/unit/test_sword_links.gd). Numbers of Claude, the owner did not choose them.

Usage:
  blender -b --factory-startup -P tools_src/sword_links.py [-- --review <folder> [view...] [clip...]]
"""

import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))

import build_melee_animations as melee  # noqa: E402
import greatsword_moves  # noqa: E402
import sword_review  # noqa: E402
import sword_rig  # noqa: E402
from dual_moves import with_left_waiting  # noqa: E402
from sword_holds import freed, named  # noqa: E402
from sword_moves import (  # noqa: E402
    CUT1_COCK, CUT1_HIT, CUT1_HOLD, CUT1_THROUGH, CUT2_HIT, CUT2_THROUGH, FEET_BACK, FEET_HOME, FRONT_FOOT_HOME, GUARD,
    RISE_SHARE, STEP_BACK, THRUST_COCK, THRUST_LONG_COCK, THRUST_LONG_HIT, THRUST_LONG_HOLD, pose, rising, stepping_in,
)
from sword_rig import DUAL, FREE, SHIELD, P, SwordRig, T  # noqa: E402

OUTPUT_PATH = melee.PROJECT_DIR / "art" / "animations" / "sword_links.glb"
# the point may scrape the ground in the low sweep, not go into it
FLOOR_KEYS = ((0, 0.02),)

# ---------------------------------------------------------------------------------------------------------------
# The turning combo
# ---------------------------------------------------------------------------------------------------------------
# Backhand from above the left shoulder to the right hip, the left foot lunging under it.
BACK_COCK = pose(
    GUARD, pelvis=P(-0.05, -0.05, -0.12), hips=T(34, 0), chest=T(84, -4, 6), head=T(14, 2),
    sword=P(-0.03, 0.28, 0.26), blade=P(-0.60, -0.50, 0.65), elbow_r=P(0.4, 0.6, -0.3),
    shield=P(-0.20, 0.14, -0.20), face=P(-0.6, 0.8, 0.0), foot_l=P(-0.11, 0.38, 0.08), sole_l=T(8, -10), sole_r=T(-30, 10),
)
BACK_LEAD = {"hips": T(8, 8), "pelvis": P(-0.01, 0.10, -0.17), "blade": P(-0.75, -0.10, 0.65)}
BACK_HIT = pose(
    CUT2_HIT, pelvis=P(0.02, 0.24, -0.27), foot_l=P(-0.10, 0.66, 0.0), foot_r=P(0.17, -0.30, 0.0), sole_r=T(-30, 32),
)
BACK_THROUGH = pose(
    CUT2_THROUGH, pelvis=P(0.07, 0.33, -0.33), foot_l=P(-0.10, 0.72, 0.0), foot_r=P(0.17, -0.30, 0.0), sole_r=T(-34, 45),
    sword=P(0.43, 0.14, -0.28), blade=P(0.10, 0.85, 0.05),
)
BACK_HOLD = pose(BACK_THROUGH, pelvis=P(0.07, 0.32, -0.35), sword=P(0.43, 0.10, -0.29), blade=P(0.20, 0.85, 0.0))
BACK_HOLD_END = rising(BACK_HOLD, GUARD, RISE_SHARE)

# Sweep at the knees, right to left: the body goes down over both legs and the blade runs flat above the ground.
LOW_COCK = pose(
    BACK_HOLD_END, pelvis=P(0.08, 0.22, -0.44), hips=T(-50, 16), chest=T(-88, 30, -8), head=T(-16, 2),
    sword=P(0.46, -0.04, 0.02), blade=P(0.25, -0.40, 0.85), elbow_r=P(1.0, -0.4, 0.1),
    shield=P(-0.04, 0.27, -0.12), face=P(0.0, 1.0, 0.0), foot_r=P(0.24, -0.14, 0.05), sole_r=T(-45, 15),
)
LOW_LEAD = {"hips": T(-12, 18), "pelvis": P(0.04, 0.32, -0.49), "blade": P(0.55, 0.20, 0.35)}
LOW_HIT = pose(
    CUT1_HIT, pelvis=P(0.0, 0.36, -0.50), hips=T(8, 18), chest=T(22, 42, 4), head=T(6, -2),
    sword=P(0.20, 0.46, -0.14), blade=P(-0.05, 0.97, 0.10), foot_l=P(-0.12, 0.76, 0.0), foot_r=P(0.25, -0.08, 0.0), sole_r=T(-35, 35),
)
LOW_THROUGH = pose(
    CUT1_THROUGH, pelvis=P(-0.05, 0.42, -0.51), hips=T(32, 18), chest=T(68, 40, 6), head=T(24, 0),
    sword=P(0.05, 0.38, -0.26), blade=P(-0.92, 0.10, 0.0), foot_l=P(-0.12, 0.78, 0.0), foot_r=P(0.25, -0.08, 0.0), sole_r=T(-20, 50),
)
LOW_HOLD = pose(LOW_THROUGH, pelvis=P(-0.05, 0.40, -0.50), sword=P(0.03, 0.38, -0.22), blade=P(-0.85, 0.42, 0.25))
LOW_HOLD_END = rising(LOW_HOLD, GUARD, RISE_SHARE)
# on the way back to the guard the blade comes round over the knee, not through it
BLADE_OVER_KNEE = {"sword": P(0.16, 0.36, -0.20), "blade": P(-0.50, 0.75, 0.50)}

# The turn: the feet come under the body, the buckler closes on the chest and the sword arm trails wide on the right
# while the body goes round to the left; it opens into a flat cut at the chest.
TURN_READY = pose(
    LOW_HOLD_END, pelvis=P(0.0, 0.30, -0.20), hips=T(-10, 8), chest=T(-44, 12, -6), head=T(16, 2),
    sword=P(0.44, 0.02, 0.06), blade=P(0.45, -0.20, 0.85), elbow_r=P(0.8, -0.5, -0.3),
    shield=P(-0.12, 0.24, -0.10), face=P(-0.2, 1.0, 0.0), foot_l=P(-0.11, 0.44, 0.0), sole_l=T(8, 12), foot_r=P(0.18, 0.02, 0.03),
    sole_r=T(-30, 25),
)
TURN_CARRY = pose(TURN_READY, pelvis=P(0.0, 0.32, -0.17), chest=T(-56, 8, -6), sword=P(0.46, -0.04, 0.02), blade=P(0.45, -0.85, 0.25))
TURN_LEAD = {"hips": T(-2, 8), "pelvis": P(0.0, 0.34, -0.20), "blade": P(0.85, -0.35, 0.22)}
TURN_HIT = pose(
    CUT1_HIT, pelvis=P(0.0, 0.40, -0.27), hips=T(8, 12), chest=T(18, 16, 4), sword=P(0.21, 0.47, -0.02), blade=P(-0.05, 0.98, 0.08),
    foot_l=P(-0.11, 0.84, 0.0), foot_r=P(0.19, -0.10, 0.0), sole_r=T(-25, 38),
)
TURN_THROUGH = pose(
    CUT1_THROUGH, pelvis=P(-0.05, 0.48, -0.30), hips=T(32, 12), chest=T(74, 22, 6), sword=P(0.02, 0.40, -0.06), blade=P(-0.95, 0.05, 0.15),
    foot_l=P(-0.11, 0.88, 0.0), foot_r=P(0.19, -0.10, 0.0), sole_r=T(-10, 52),
)
TURN_HOLD = pose(TURN_THROUGH, pelvis=P(-0.05, 0.46, -0.32), sword=P(0.01, 0.38, -0.07), blade=P(-0.92, 0.30, 0.10))
TURN_HOLD_END = rising(TURN_HOLD, GUARD, RISE_SHARE)

# The thrust that ends it: the arm folds back past the ribs while the hips sink on the back leg, then all of it goes.
# (the foot of the last lunge stays: the thrust's own first key takes it home, and chained he kicked the air)
DRIVE_DRAW = pose(THRUST_COCK, pelvis=P(0.02, 0.16, -0.22), foot_l=P(-0.11, 0.74, 0.0), foot_r=P(0.18, -0.14, 0.0))
DRIVE_COCK = pose(THRUST_LONG_COCK, pelvis=P(0.04, 0.10, -0.28), foot_l=P(-0.11, 0.62, 0.05), foot_r=P(0.18, -0.18, 0.0))
DRIVE_HIT = pose(THRUST_LONG_HIT, pelvis=THRUST_LONG_HIT["pelvis"] + P(0.0, 0.06, -0.04), foot_l=THRUST_LONG_HIT["foot_l"] + P(0.0, 0.04, 0.0))
DRIVE_HOLD = pose(THRUST_LONG_HOLD, pelvis=THRUST_LONG_HOLD["pelvis"] + P(0.0, 0.06, -0.04), foot_l=THRUST_LONG_HOLD["foot_l"] + P(0.0, 0.04, 0.0))
DRIVE_HOLD_END = {**rising(DRIVE_HOLD, GUARD, 0.6), "foot_l": P(-0.10, 0.52, 0.0)}

# ---------------------------------------------------------------------------------------------------------------
# The quick combo
# ---------------------------------------------------------------------------------------------------------------
# Two short cuts from the wrist and the shoulders, the feet close: down to the left and straight back up.
SNAP_COCK = pose(
    CUT1_COCK, pelvis=P(0.03, 0.0, -0.14), hips=T(-40, 2), chest=T(-66, 4, -6), sword=P(0.42, -0.02, 0.20), blade=P(0.05, -0.40, 0.90),
    foot_l=P(-0.11, 0.36, 0.06),
)
SNAP_LEAD = {"hips": T(-12, 8), "pelvis": P(0.01, 0.10, -0.17)}
SNAP_HIT = pose(CUT1_HIT, pelvis=P(0.0, 0.18, -0.22), chest=T(12, 20, 4), foot_l=P(-0.10, 0.54, 0.0), sole_r=T(-28, 25))
SNAP_THROUGH = pose(
    CUT1_THROUGH, pelvis=P(-0.03, 0.24, -0.26), hips=T(20, 12), chest=T(50, 26, 6), foot_l=P(-0.10, 0.56, 0.0), sole_r=T(-20, 35),
    sword=P(0.05, 0.38, -0.20), blade=P(-0.85, 0.10, -0.15),
)
SNAP_END = rising(SNAP_THROUGH, GUARD, 0.25)
FLICK_COCK = pose(
    SNAP_THROUGH, pelvis=P(-0.04, 0.22, -0.27), hips=T(26, 12), chest=T(62, 24, 6), sword=P(0.0, 0.34, -0.18), blade=P(-0.80, -0.15, -0.10),
    elbow_r=P(0.4, 0.3, -0.7),
)
FLICK_LEAD = {"hips": T(6, 8), "blade": P(-0.85, 0.30, 0.0)}
FLICK_HIT = pose(
    CUT2_HIT, pelvis=P(0.02, 0.24, -0.20), hips=T(-4, 8), chest=T(-4, 12, -3), sword=P(0.23, 0.48, 0.04), blade=P(-0.15, 0.92, 0.35),
    foot_l=P(-0.10, 0.58, 0.0), foot_r=P(0.18, -0.20, 0.0), sole_r=T(-32, 22),
)
FLICK_THROUGH = pose(
    FLICK_HIT, pelvis=P(0.05, 0.24, -0.15), hips=T(-30, 4), chest=T(-58, 4, -8), head=T(-14, 4),
    sword=P(0.46, 0.18, 0.12), blade=P(0.45, 0.40, 0.80), elbow_r=P(0.9, -0.5, -0.1), shield=P(-0.06, 0.28, -0.12), face=P(0.0, 1.0, 0.0),
)
FLICK_END = rising(FLICK_THROUGH, GUARD, 0.2)

# Round the head: the point drops behind the shoulders, the right foot passes in front of the left and the trunk goes
# round with it into a flat cut at the neck.
ROUND_TOP = pose(
    FLICK_END, pelvis=P(0.04, 0.24, -0.09), hips=T(-44, -4), chest=T(-74, -10, -6), head=T(-8, 0),
    sword=P(0.30, 0.0, 0.40), blade=P(0.35, -0.85, 0.35), elbow_r=P(0.9, 0.2, 0.4), foot_l=P(-0.12, 0.50, 0.0), foot_r=P(0.18, -0.14, 0.0), sole_r=T(-34, 20),
)
ROUND_LAG = {"hips": T(-4, 6), "pelvis": P(0.02, 0.38, -0.16), "blade": P(0.80, -0.45, 0.35), "sword": P(0.44, 0.10, 0.18)}
ROUND_HIT = pose(
    CUT1_HIT, pelvis=P(0.0, 0.50, -0.27), hips=T(16, 10), chest=T(26, 12, 4), sword=P(0.20, 0.48, 0.10), blade=P(-0.05, 0.97, 0.15),
    foot_l=P(-0.13, 0.42, 0.0), sole_l=T(20, 24), foot_r=P(0.13, 0.92, 0.0), sole_r=T(-12, 0),
)
ROUND_THROUGH = pose(
    CUT1_THROUGH, pelvis=P(-0.03, 0.57, -0.31), hips=T(42, 10), chest=T(84, 18, 6), head=T(26, 6), sword=P(0.0, 0.40, 0.0), blade=P(-0.93, 0.10, 0.25),
    foot_l=P(-0.13, 0.42, 0.0), sole_l=T(30, 32), foot_r=P(0.13, 0.94, 0.0), sole_r=T(-6, 0),
)
ROUND_HOLD = pose(ROUND_THROUGH, pelvis=P(-0.03, 0.55, -0.32), sword=P(-0.01, 0.38, 0.0), blade=P(-0.90, -0.15, 0.40))
ROUND_HOLD_END = rising(ROUND_HOLD, GUARD, 0.3)

# The backhand that ends it: the weight goes back over the left leg with the sword behind the left shoulder, then the
# right foot goes out long and the whole body falls behind the blade. The left foot stays: one step a blow.
FALL_TOP = pose(
    ROUND_HOLD_END, pelvis=P(-0.04, 0.44, -0.12), hips=T(34, -8), chest=T(74, -20, 8), head=T(12, 0),
    sword=P(-0.01, 0.18, 0.40), blade=P(-0.35, -0.80, 0.45), elbow_r=P(0.5, 0.7, 0.2),
    shield=P(-0.24, 0.12, -0.16), face=P(-0.7, 0.7, 0.0), foot_l=P(-0.13, 0.38, 0.0), sole_l=T(30, 10), foot_r=P(0.14, 0.84, 0.08), sole_r=T(0, -10),
)
FALL_LAG = {"hips": T(8, 6), "pelvis": P(-0.01, 0.56, -0.20), "blade": P(-0.65, -0.35, 0.70)}
FALL_HIT = pose(
    CUT2_HIT, pelvis=P(0.02, 0.70, -0.31), hips=T(-6, 14), chest=T(-10, 30, -4), sword=P(0.24, 0.47, 0.0), blade=P(-0.10, 0.92, 0.35),
    foot_l=P(-0.13, 0.36, 0.0), sole_l=T(24, 40), foot_r=P(0.14, 1.16, 0.0), sole_r=T(-10, 0),
)
FALL_THROUGH = pose(
    CUT2_THROUGH, pelvis=P(0.05, 0.77, -0.38), hips=T(-38, 18), chest=T(-70, 38, -8), head=T(-18, 4), sword=P(0.43, 0.18, -0.26), blade=P(0.15, 0.88, 0.15),
    foot_l=P(-0.13, 0.36, 0.0), sole_l=T(14, 50), foot_r=P(0.14, 1.18, 0.0), sole_r=T(-14, 0),
)
FALL_HOLD = pose(FALL_THROUGH, pelvis=P(0.05, 0.76, -0.40), sword=P(0.43, 0.14, -0.27), blade=P(0.25, 0.86, 0.12))
FALL_HOLD_END = {**rising(FALL_HOLD, GUARD, 0.5), "foot_l": P(-0.12, 0.40, 0.0), "foot_r": P(0.15, 0.74, 0.0)}

SHIELD_CLIPS = {
    "Backhand_Fall": [
        (0, GUARD), (5, BACK_COCK), (6.5, BACK_LEAD), (8, BACK_HIT), (10, BACK_THROUGH), (13, BACK_HOLD), (18, BACK_HOLD_END),
        (22, STEP_BACK), (27, GUARD),
    ],
    "Low_Sweep": [
        (0, BACK_HOLD_END), (6, LOW_COCK), (7.5, LOW_LEAD), (9, LOW_HIT), (11, LOW_THROUGH), (14, LOW_HOLD), (20, LOW_HOLD_END),
        (24, {**FEET_BACK, **BLADE_OVER_KNEE}), (26, FRONT_FOOT_HOME), (28, FEET_HOME), (31, GUARD),
    ],
    "Turning_Cut": [
        (0, LOW_HOLD_END), (4, TURN_READY), (9.5, TURN_CARRY), (11.5, TURN_LEAD), (13, TURN_HIT), (15, TURN_THROUGH), (18, TURN_HOLD),
        (24, TURN_HOLD_END), (28, {**FEET_BACK, **BLADE_OVER_KNEE}), (30, FRONT_FOOT_HOME), (32, FEET_HOME), (34, GUARD),
    ],
    "Driving_Thrust": [
        (0, TURN_HOLD_END), (4.5, DRIVE_DRAW), (8, DRIVE_COCK), (11, DRIVE_HIT), (14, DRIVE_HOLD), *stepping_in(14, 25, DRIVE_HOLD_END),
        (30, FEET_BACK), (33, FEET_HOME), (36, GUARD),
    ],
    "Snap_Down": [(0, GUARD), (4, SNAP_COCK), (5, SNAP_LEAD), (6.5, SNAP_HIT), (8.5, SNAP_THROUGH), (12, SNAP_END), (17, STEP_BACK), (22, GUARD)],
    "Snap_Up": [(0, SNAP_END), (3.5, FLICK_COCK), (4.5, FLICK_LEAD), (6, FLICK_HIT), (8, FLICK_THROUGH), (12, FLICK_END), (17, STEP_BACK), (22, GUARD)],
    "Round_Cut": [
        (0, FLICK_END), (5.5, ROUND_TOP), (8, ROUND_LAG), (10, ROUND_HIT), (12, ROUND_THROUGH), (15, ROUND_HOLD), (21, ROUND_HOLD_END),
        (25, {"foot_l": GUARD["foot_l"], "foot_r": P(0.17, 0.30, 0.05)}), (29, FEET_HOME), (32, GUARD),
    ],
    "Falling_Backhand": [
        (0, ROUND_HOLD_END), (7, FALL_TOP), (9.5, FALL_LAG), (11, FALL_HIT), (13, FALL_THROUGH), (16, FALL_HOLD), (21, {"foot_r": P(0.15, 0.96, 0.06)}), (26, FALL_HOLD_END),
        (31, {"foot_l": GUARD["foot_l"], "foot_r": P(0.17, 0.30, 0.05)}), (34, FEET_HOME), (37, GUARD),
    ],
}
STRIKE_FRAMES = {
    "Backhand_Fall": 8, "Low_Sweep": 9, "Turning_Cut": 13, "Snap_Down": 6.5, "Snap_Up": 6, "Round_Cut": 10, "Falling_Backhand": 11,
}
THRUST_FRAMES = {"Driving_Thrust": 11}
SHIELD_CHAIN_FRAMES = {
    "Backhand_Fall": 18, "Low_Sweep": 20, "Turning_Cut": 24, "Driving_Thrust": 25, "Snap_Down": 12, "Snap_Up": 12, "Round_Cut": 21,
    "Falling_Backhand": 26,
}
FREE_CLIPS = {named(clip, "Free"): freed(keys) for clip, keys in SHIELD_CLIPS.items()}
DUAL_CLIPS = {named(clip, "Dual"): [(frame, with_left_waiting(key)) for frame, key in keys] for clip, keys in SHIELD_CLIPS.items()}
# the great sword of the back in one hand: its point went under the ground in the blows that end low (BackPoses)
LONG_ENDING = "_Long"
LONG = ("Backhand_Fall", "Low_Sweep", "Falling_Backhand")
LONG_CLIPS = {f"{name}{LONG_ENDING}": clips[name] for clips in (SHIELD_CLIPS, FREE_CLIPS) for name in clips if name.removesuffix("_Free") in LONG}
CLIPS = {**SHIELD_CLIPS, **FREE_CLIPS, **DUAL_CLIPS, **LONG_CLIPS}
HOLDS = {**dict.fromkeys(FREE_CLIPS, FREE), **dict.fromkeys(DUAL_CLIPS, DUAL), **{name: FREE for name in LONG_CLIPS if "_Free" in name}}


def shield_name(clip: str) -> str:
    return clip.removesuffix(LONG_ENDING).removesuffix("_Free").removesuffix("_Dual")


def bake_all(rig: SwordRig, names: list) -> None:
    for name in names:
        clip = shield_name(name)
        is_long = name in LONG_CLIPS
        rig.floor_keys = FLOOR_KEYS if clip == "Low_Sweep" or is_long else ()
        rig.blade_length = greatsword_moves.BLADE_LENGTH if is_long else sword_rig.BLADE_REACH
        sword_rig.bake(rig, name, CLIPS[name], cut=clip in STRIKE_FRAMES, pinned=(SHIELD_CHAIN_FRAMES[clip],), hold=HOLDS.get(name, SHIELD))

    rig.floor_keys = ()


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    body, closed, open_hand = greatsword_moves.open_character()
    asked = [name for name in arguments[2:] if name in CLIPS] or list(CLIPS)
    bake_all(SwordRig(body, closed, open_hand), asked)

    if "--review" in arguments:
        views = [name for name in arguments[2:] if name in sword_review.VIEWS] or list(sword_review.VIEWS)
        frames = {name: list(range(0, int(CLIPS[name][-1][0]) + 1, 2)) for name in asked}
        melee.reset_pose(body)
        melee.HOLDS.update(HOLDS)
        sword_review.render(body, frames, arguments[1], hides=lambda clip, _frame, weapon: weapon not in melee.drawn_in(clip), views=views)
        sys.exit(0)

    greatsword_moves.OUTPUT_PATH = OUTPUT_PATH
    greatsword_moves.export(body, asked)
