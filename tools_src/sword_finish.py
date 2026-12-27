"""What the hero does after the last blow of a sword combo: art/animations/sword_finish.glb (`finish` in the game).

A library of its own, like sword_links.py, so melee.glb is not baked again for it. Each clip starts on the pose the last
blow holds and the game (features/player/combo_finish.gd) goes into it at that frame, when nothing else is asked:

  the held end    the body stays low in the end of the blow for a third of a second, sinking a little
  the flick       it comes up, the blade gathered low to the left, and one short turn of the trunk flicks it clean out to
                  the right; both blades fly apart when there are two
  the way home    the blade stays out for a moment and then body, feet and sword settle in the guard

The spear, the dagger and the club have gestures of their own (weapon_finish.py), baked into the same file.

The rhythm (a held end and a gesture of its own for the way back) is what the owner asked for; the poses are ours, made
of the arms of the first two cuts of sword_moves.py on a body that stands up. Nothing here strikes: the fighter's times
are the ones of the blow, and any button takes the body out of it. Frames at 30 a second. Numbers of Claude, the owner did
not choose them.

Usage:
  blender -b --factory-startup -P tools_src/sword_finish.py [-- --review <folder> [view...] [clip...]]
"""

import sys
from pathlib import Path

import bpy  # noqa: F401  (first, or mathutils is not there)

sys.path.insert(0, str(Path(__file__).resolve().parent))

import build_melee_animations as melee  # noqa: E402
import greatsword_moves  # noqa: E402
import sword_review  # noqa: E402
import sword_rig  # noqa: E402
import weapon_finish  # noqa: E402
from dual_moves import CROSS_HOLD, GUARD_DUAL, both_arms, with_left_waiting  # noqa: E402
from sword_holds import GREAT3_HOLD, GUARD_2H, freed, named  # noqa: E402
from sword_links import DRIVE_HOLD, FALL_HOLD  # noqa: E402
from sword_moves import CUT1_HOLD, CUT2_HIT, CUT2_HOLD, CUT3_HOLD, FEET_HOME, GUARD, pose  # noqa: E402
from sword_rig import DUAL, FREE, SHIELD, TWO_HANDS, P, SwordRig, T  # noqa: E402

OUTPUT_PATH = melee.PROJECT_DIR / "art" / "animations" / "sword_finish.glb"
# the point stays off the ground, with the great sword of the back too (it is baked as long as that one)
FLOOR_KEYS = ((0, 0.02),)
FEET = ("foot_l", "foot_r", "sole_l", "sole_r")

# held: frames 0 to HELD_END; the blade flies from GATHER_END to FLICK_END and stays out until OUT_END
HELD_SINK, HELD_END, GATHER_END, FLICK_PASS, FLICK_END, OUT_END, HOME = 5, 10, 17, 19, 21, 27, 36

# the body half up, turned to the left over the front leg, the blade across it and low
GATHER = pose(
    CUT1_HOLD, pelvis=P(-0.02, 0.08, -0.20), hips=T(8, 10), chest=T(38, 22, 3), head=T(6, 6), sword=P(0.05, 0.37, -0.20),
    blade=P(-0.90, 0.36, -0.12), foot_l=P(-0.11, 0.36, 0.0), foot_r=P(0.17, -0.30, 0.0), sole_l=T(8), sole_r=T(-34, 14),
)
PASS = pose(
    GATHER, pelvis=P(0.0, 0.05, -0.19), hips=T(-12, 9), chest=T(-10, 20), head=T(-2, 6), sword=P(0.26, 0.42, -0.15),
    blade=P(-0.25, 0.93, -0.12), elbow_r=CUT2_HIT["elbow_r"], shield=CUT2_HIT["shield"], face=CUT2_HIT["face"],
    elbow_l=CUT2_HIT["elbow_l"], sole_r=T(-38, 6),
)
FLICK = pose(
    PASS, pelvis=P(0.03, 0.02, -0.17), hips=T(-34, 8), chest=T(-50, 18, -3), head=T(-8, 4), sword=P(0.45, 0.20, -0.24),
    blade=P(0.30, 0.88, -0.28), elbow_r=CUT2_HOLD["elbow_r"], shield=CUT2_HOLD["shield"], face=CUT2_HOLD["face"], sole_r=T(-40),
)
OUT = pose(FLICK, pelvis=P(0.03, 0.01, -0.165), chest=T(-46, 17, -2), blade=P(0.24, 0.92, -0.20))

# both hands on the hilt: the arms of the two-handed cuts, or the left one does not reach
GATHER_2H = pose(GATHER, sword=P(0.0, 0.42, -0.21), blade=P(-0.80, 0.55, -0.22), elbow_r=P(0.5, 0.0, -0.9), elbow_l=P(-0.9, -0.3, -0.3))
PASS_2H = pose(PASS, sword=P(0.05, 0.45, -0.14), blade=P(-0.20, 0.95, 0.08), elbow_r=P(0.7, -0.2, -0.7), elbow_l=P(-0.7, -0.2, -0.7))
ARMS_RIGHT_2H = {"elbow_r": P(0.9, -0.4, -0.3), "elbow_l": P(-0.4, 0.1, -0.9)}
FLICK_2H = pose(FLICK, sword=P(0.10, 0.48, -0.20), blade=P(-0.05, 0.95, 0.05), **ARMS_RIGHT_2H)
OUT_2H = pose(OUT, sword=P(0.10, 0.47, -0.20), blade=P(-0.08, 0.93, 0.12), **ARMS_RIGHT_2H)

# two blades: crossed low in front, then thrown apart
GATHER_DUAL = pose(
    GATHER, hips=T(-14, 10), chest=T(0, 26), head=T(0, 4), sword=P(0.04, 0.44, -0.16), blade=P(-0.62, 0.74, -0.02),
    elbow_r=P(0.8, 0.0, -0.6), shield=P(-0.05, 0.40, -0.26), face=P(0.62, 0.74, -0.08), elbow_l=P(-0.8, 0.0, -0.6),
)
PASS_DUAL = pose(GATHER_DUAL, chest=T(-6, 18), **both_arms(P(0.30, 0.42, -0.16), P(0.10, 0.95, -0.15), P(0.8, -0.3, -0.5)))
FLICK_DUAL = pose(
    FLICK, hips=T(-24, 7), chest=T(-14, 10), head=T(0, 2), **both_arms(P(0.47, 0.18, -0.24), P(0.50, 0.80, -0.25), P(0.8, -0.6, -0.3)),
)
OUT_DUAL = pose(FLICK_DUAL, chest=T(-14, 12), **both_arms(P(0.46, 0.18, -0.25), P(0.42, 0.87, -0.15), P(0.8, -0.6, -0.3)))


def feet_of(held: dict) -> list:
    """The way of the feet from the held lunge to under the body, in place by the time the blade flies: only a foot
    that is out steps, and it steps off the ground."""
    front = held["foot_l"]
    keys = []

    # forward is -y (sword_rig.P)
    if front.y < GATHER["foot_l"].y - 0.1:
        keys.append(((HELD_END + GATHER_END) * 0.5, {"foot_l": P(-front.x, -front.y * 0.5 + 0.18, 0.08)}))

    return keys


def finish_of(held: dict, gather: dict, through: dict, flick: dict, out: dict, guard: dict) -> list:
    """The keys of one clip from the pose its blow holds."""
    sunk = pose(held, pelvis=held["pelvis"] + P(0.0, 0.01, -0.02), chest=held["chest"] + T(0, 2))

    return [
        (0, held), (HELD_SINK, sunk), (HELD_END, held), *feet_of(held), (GATHER_END, gather), (FLICK_PASS, through),
        (FLICK_END, flick), (OUT_END, out), (HOME - 4, FEET_HOME), (HOME, guard),
    ]


def after_the_passing_step(keys: list) -> list:
    """The backhand from above ends on the right foot, far ahead: that foot walks back in two steps instead, one while
    the blade is gathered and one under the way to the guard."""
    right = FALL_HOLD["foot_r"]
    stepped = P(0.17, 0.62, 0.0)
    changed = []

    for frame, key in keys:
        if GATHER_END <= frame <= OUT_END:
            key = {**key, "pelvis": key["pelvis"] + P(0.0, 0.34, -0.02), "foot_r": stepped, "foot_l": FALL_HOLD["foot_l"]}
        elif frame == HOME - 4:
            key = {"foot_l": GUARD["foot_l"], "foot_r": P(0.18, 0.10, 0.07)}

        changed.append((frame, key))

    return sorted([*changed, ((HELD_END + GATHER_END) * 0.5, {"foot_r": P(right.x, 0.95, 0.07)})], key=lambda key: key[0])


ONE_HAND = (GATHER, PASS, FLICK, OUT, GUARD)
SHIELD_CLIPS = {
    "Finish_Chop": finish_of(CUT3_HOLD, *ONE_HAND),
    "Finish_Thrust": finish_of(DRIVE_HOLD, *ONE_HAND),
    "Finish_Backhand": after_the_passing_step(finish_of(FALL_HOLD, *ONE_HAND)),
}
FREE_CLIPS = {named(clip, "Free"): freed(keys) for clip, keys in SHIELD_CLIPS.items()}
DUAL_CLIPS = {named(clip, "Dual"): [(frame, with_left_waiting(key)) for frame, key in keys] for clip, keys in SHIELD_CLIPS.items()}
CLIPS = {
    **SHIELD_CLIPS, **FREE_CLIPS, **DUAL_CLIPS,
    "Finish_Great_Chop": finish_of(GREAT3_HOLD, GATHER_2H, PASS_2H, FLICK_2H, OUT_2H, GUARD_2H),
    "Finish_Twin_Cross": finish_of(CROSS_HOLD, GATHER_DUAL, PASS_DUAL, FLICK_DUAL, OUT_DUAL, GUARD_DUAL),
    **weapon_finish.CLIPS,
}
HOLDS = {
    **weapon_finish.HOLDS, **dict.fromkeys(FREE_CLIPS, FREE), **dict.fromkeys(DUAL_CLIPS, DUAL), "Finish_Great_Chop": TWO_HANDS, "Finish_Twin_Cross": DUAL,
}


def bake_all(rig: SwordRig, names: list) -> None:
    rig.floor_keys = FLOOR_KEYS

    for name in names:
        rig.blade_length = weapon_finish.LENGTHS.get(name, greatsword_moves.BLADE_LENGTH)
        sword_rig.bake(rig, name, CLIPS[name], hold=HOLDS.get(name, SHIELD))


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
        sword_review.render(body, frames, arguments[1], hides=lambda clip, _frame, weapon: weapon not in (weapon_finish.DRAWN.get(clip) or melee.drawn_in(clip)), views=views)
        sys.exit(0)

    greatsword_moves.OUTPUT_PATH = OUTPUT_PATH
    greatsword_moves.export(body, asked)
