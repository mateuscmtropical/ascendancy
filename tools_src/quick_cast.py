"""The gestures of the starter spells: art/animations/quick_cast.glb (`quick` in the game, features/magic/quick_cast.gd).

A library of its own, like sword_finish.py, so melee.glb is not baked again for it. The LEFT hand casts, always: the
sword stays in the right one, still and close, ready for the next cut. A gesture has no windup of its own to wait for:
its first frame is already the coiled hand (the game blends into it in a twentieth of a second), the hand strikes at the
frame the spell leaves it (QuickSpellNumbers.strike_seconds), overshoots, is held for a moment with the fingers where the
magic went, and goes home to the guard; any blow, roll or cast may cut that way home short. The trunk leads and the hand
trails, so the flick comes from the hips and not from the elbow.

  Dart_Out, Dart_In     a backhand flick from the right shoulder out, and the one that brings it back in
  Gust_Push, Gust_Sweep the palm driven from the ribs straight ahead, and a wide backhand from the right hip
  Frost_Down, Frost_Up  the hand brought down from over the head to the knee, and scooped up from behind the hip

Each one in two: with the buckler in the fist and _Free, with the hand empty and open. Poses are ours. Frames at 30 a
second. Numbers of Claude, the owner did not choose them.

Usage:
  blender -b --factory-startup -P tools_src/quick_cast.py [-- --review <folder> [view...] [clip...]]
"""

import sys
from pathlib import Path

import bpy  # noqa: F401  (first, or mathutils is not there)

sys.path.insert(0, str(Path(__file__).resolve().parent))

import build_melee_animations as melee  # noqa: E402
import greatsword_moves  # noqa: E402
import sword_review  # noqa: E402
import sword_rig  # noqa: E402
from sword_moves import GUARD, pose  # noqa: E402
from sword_rig import FREE, SHIELD, P, SwordRig, T  # noqa: E402

OUTPUT_PATH = melee.PROJECT_DIR / "art" / "animations" / "quick_cast.glb"
DART_STRIKE, DART_HOME = 3, 18
GUST_STRIKE, GUST_HOME = 4.5, 24
FROST_STRIKE, FROST_HOME = 6, 27

# the sword waits low by the right hip, its point ahead: out of the way of the hand that casts
READY = pose(GUARD, sword=P(0.27, 0.06, -0.42), blade=P(-0.12, 0.86, 0.48), chest=T(-16, 14), pelvis=P(0.0, -0.02, -0.13))

DART_OUT = (
    pose(READY, chest=T(-46, 16, -3), hips=T(-34, 7), head=T(4, 4), shield=P(0.13, 0.27, -0.02), elbow_l=P(-0.8, 0.3, -0.5)),
    pose(READY, chest=T(4, 15, 2), hips=T(-20, 8), pelvis=P(0.0, 0.05, -0.14), shield=P(-0.20, 0.52, 0.03), elbow_l=P(-0.9, 0.0, -0.4)),
    pose(READY, chest=T(16, 13, 3), hips=T(-17, 8), pelvis=P(0.0, 0.05, -0.14), shield=P(-0.36, 0.42, 0.04), elbow_l=P(-0.9, -0.2, -0.3)),
)
DART_IN = (
    pose(READY, chest=T(24, 12, 3), hips=T(-16, 7), head=T(-4, 4), shield=P(-0.44, 0.06, -0.12), elbow_l=P(-0.7, -0.8, -0.2)),
    pose(READY, chest=T(-14, 17, -2), hips=T(-24, 8), pelvis=P(0.0, 0.05, -0.15), shield=P(-0.05, 0.54, 0.02), elbow_l=P(-0.9, 0.0, -0.5)),
    pose(READY, chest=T(-30, 18, -3), hips=T(-28, 8), pelvis=P(0.0, 0.05, -0.15), shield=P(0.10, 0.44, -0.03), elbow_l=P(-0.8, 0.2, -0.6)),
)
GUST_PUSH = (
    pose(READY, chest=T(-6, 4, 2), hips=T(-34, 2), pelvis=P(0.02, -0.10, -0.14), shield=P(-0.22, 0.06, -0.20), elbow_l=P(-0.5, -1.0, -0.3)),
    pose(READY, chest=T(-22, 20, -2), hips=T(-18, 12), pelvis=P(0.0, 0.13, -0.20), head=T(4, -4), shield=P(-0.09, 0.57, 0.02), elbow_l=P(-0.8, 0.0, -0.6)),
    pose(READY, chest=T(-26, 22, -2), hips=T(-17, 13), pelvis=P(0.0, 0.15, -0.21), head=T(4, -5), shield=P(-0.08, 0.58, 0.03), elbow_l=P(-0.8, 0.0, -0.6)),
)
GUST_SWEEP = (
    pose(READY, chest=T(-60, 20, -4), hips=T(-40, 8), pelvis=P(0.03, -0.04, -0.18), head=T(12, 2), shield=P(0.16, 0.26, -0.26), elbow_l=P(-0.7, 0.5, -0.5)),
    pose(READY, chest=T(8, 14, 3), hips=T(-16, 9), pelvis=P(0.0, 0.09, -0.16), shield=P(-0.26, 0.50, 0.00), elbow_l=P(-0.9, 0.0, -0.4)),
    pose(READY, chest=T(34, 8, 5), hips=T(-8, 8), pelvis=P(-0.02, 0.09, -0.15), head=T(-8, 2), shield=P(-0.50, 0.24, 0.10), elbow_l=P(-0.9, -0.4, -0.2)),
)
FROST_DOWN = (
    pose(READY, chest=T(-12, -10, 0), hips=T(-24, -2), pelvis=P(0.0, -0.05, -0.06), head=T(0, -8), shield=P(-0.20, 0.16, 0.44), elbow_l=P(-0.9, 0.3, 0.0)),
    pose(READY, chest=T(-14, 40, 2), hips=T(-20, 18), pelvis=P(0.0, 0.12, -0.32), head=T(0, -16), shield=P(-0.10, 0.44, -0.38), elbow_l=P(-0.9, -0.1, -0.2)),
    pose(READY, chest=T(-15, 44, 2), hips=T(-20, 20), pelvis=P(0.0, 0.13, -0.35), head=T(0, -18), shield=P(-0.12, 0.42, -0.42), elbow_l=P(-0.9, -0.1, -0.2)),
)
FROST_UP = (
    pose(READY, chest=T(18, 34, 4), hips=T(-20, 16), pelvis=P(-0.02, 0.02, -0.31), head=T(-6, -12), shield=P(-0.36, -0.06, -0.44), elbow_l=P(-0.6, -0.9, 0.1)),
    pose(READY, chest=T(-14, 8, -1), hips=T(-22, 6), pelvis=P(0.0, 0.08, -0.14), head=T(0, 0), shield=P(-0.14, 0.52, 0.02), elbow_l=P(-0.8, 0.0, -0.7)),
    pose(READY, chest=T(-20, -8, -2), hips=T(-24, 0), pelvis=P(0.0, 0.05, -0.08), head=T(2, -4), shield=P(-0.12, 0.40, 0.32), elbow_l=P(-0.8, 0.1, -0.8)),
)
# Where the back of the hand looks at the coil, the strike and the held end: the plate of the buckler goes out in front;
# the empty hand shows its palm to what it casts at (its back the other way).
PLATE = {
    "Dart_Out": (P(0.6, 0.8, 0.0), P(-0.3, 1.0, 0.1), P(-0.7, 0.7, 0.1)),
    "Dart_In": (P(-1.0, 0.2, 0.0), P(-0.1, 1.0, 0.1), P(0.4, 0.9, 0.0)),
    "Gust_Push": (P(-0.2, 1.0, 0.1), P(0.0, 1.0, 0.1), P(0.0, 1.0, 0.1)),
    "Gust_Sweep": (P(0.5, 0.8, -0.2), P(-0.4, 1.0, 0.0), P(-1.0, 0.4, 0.1)),
    "Frost_Down": (P(0.0, 0.7, 0.8), P(0.0, 0.7, -0.7), P(0.0, 0.6, -0.8)),
    "Frost_Up": (P(-0.4, 0.4, -0.8), P(0.0, 1.0, 0.2), P(0.0, 0.7, 0.8)),
}
BACK_OF_HAND = {
    "Dart_Out": (P(-0.1, 0.5, 0.9), P(-0.1, 0.0, 1.0), P(-0.2, 0.0, 1.0)),
    "Dart_In": (P(-0.6, -0.2, 0.7), P(-0.1, 0.0, 1.0), P(-0.1, 0.2, 1.0)),
    "Gust_Push": (P(-0.5, -0.2, 0.8), P(-0.1, -0.7, 0.7), P(-0.1, -0.75, 0.65)),
    "Gust_Sweep": (P(0.2, 0.8, 0.5), P(-0.5, 0.4, 0.8), P(-0.7, 0.1, 0.7)),
    "Frost_Down": (P(-0.2, -0.9, 0.4), P(0.0, -0.3, 1.0), P(0.0, -0.4, 1.0)),
    "Frost_Up": (P(-0.3, -0.3, -0.9), P(0.0, 0.2, -1.0), P(0.0, 0.8, -0.6)),
}
# clip: its poses, the frame of the strike, how long after it the overshoot is reached, until when it is held, the end
SHAPES = {
    "Dart_Out": (DART_OUT, DART_STRIKE, 2, 9, DART_HOME),
    "Dart_In": (DART_IN, DART_STRIKE, 2, 9, DART_HOME),
    "Gust_Push": (GUST_PUSH, GUST_STRIKE, 2, 13, GUST_HOME),
    "Gust_Sweep": (GUST_SWEEP, GUST_STRIKE, 2.5, 12, GUST_HOME),
    "Frost_Down": (FROST_DOWN, FROST_STRIKE, 2, 15, FROST_HOME),
    "Frost_Up": (FROST_UP, FROST_STRIKE, 3, 14, FROST_HOME),
}


def keys_of(clip: str, backs: dict, home: dict) -> list:
    """Coil, a lead where the trunk already turned and the hand still trails, strike, overshoot, hold, home."""
    (coil, struck, past), strike, after, held, end = SHAPES[clip]
    coil, struck, past = (pose(key, face=back) for key, back in zip((coil, struck, past), backs[clip]))
    lead = {"hips": coil["hips"].lerp(struck["hips"], 0.75), "chest": coil["chest"].lerp(struck["chest"], 0.55)}

    return [(0, coil), (strike * 0.5, lead), (strike, struck), (strike + after, past), (held, past), (end, home)]


HOME = GUARD
# the empty hand goes home in front of the ribs, its back out: nothing to hold there
HOME_FREE = pose(GUARD, shield=P(-0.16, 0.26, -0.24), face=P(-0.8, 0.1, 0.5), elbow_l=P(-0.7, -0.3, -0.9))
SHIELD_CLIPS = {clip: keys_of(clip, PLATE, HOME) for clip in SHAPES}
FREE_CLIPS = {f"{clip}_Free": keys_of(clip, BACK_OF_HAND, HOME_FREE) for clip in SHAPES}
CLIPS = {**SHIELD_CLIPS, **FREE_CLIPS}
HOLDS = {**dict.fromkeys(SHIELD_CLIPS, SHIELD), **dict.fromkeys(FREE_CLIPS, FREE)}


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    body, closed, open_hand = greatsword_moves.open_character()
    asked = [name for name in arguments[2:] if name in CLIPS] or list(CLIPS)
    rig = SwordRig(body, closed, open_hand)

    for name in asked:
        sword_rig.bake(rig, name, CLIPS[name], hold=HOLDS[name])

    if "--review" in arguments:
        views = [name for name in arguments[2:] if name in sword_review.VIEWS] or list(sword_review.VIEWS)
        frames = {name: [0, 1.5, 3, 4.5, 6, 9, 13, 18, 24] for name in asked}
        melee.reset_pose(body)
        drawn = {name: ("espada_curta",) if name in FREE_CLIPS else ("espada_curta", "broquel") for name in asked}
        sword_review.render(body, frames, arguments[1], hides=lambda clip, _frame, weapon: weapon not in drawn[clip], views=views)
        sys.exit(0)

    greatsword_moves.OUTPUT_PATH = OUTPUT_PATH
    greatsword_moves.export(body, asked)
