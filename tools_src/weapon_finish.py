"""The gesture after the last blow of the weapons that are not swords, baked by sword_finish.py into the same library.

The sword is flicked clean; the others have a way back that says what they weigh:

  spear    pulled back along its own line, stood up beside the body and its butt knocked on the ground
  dagger   gathered to the far shoulder and flicked off low with the wrist, short, the feet drawn in under a crouch
  club     carried on by its head, heaved up with the whole body and dropped on the shoulder, the knees giving under it

Each clip starts on the pose its blow holds (features/player/combo_finish.gd says when) and ends in the guard of its hold.
The club, the axe and the mace in two hands end in the shoulder carry of heavy_holds.py. Nothing here strikes. Frames at
30 a second. Numbers of Claude, the owner did not choose them.
"""

from dual_moves import GUARD_DUAL, LUNGE_HOLD, RETURN_HOLD, STAB_HOLD, both_arms, heavier, with_left_waiting
from heavy_holds import GUARD_HEAVY, HEAVY2_HOLD, HEAVY3_HOLD
from sword_holds import GUARD_2H, THRUST_2H_LONG_HOLD, freed, named
from sword_moves import CUT2_HOLD, FEET_HOME, FRONT_FOOT_HOME, GUARD, THRUST_LONG_HOLD, pose
from sword_rig import DUAL, FREE, TWO_HANDS, P, T

HELD_SINK, HELD_END = 5, 10
STAND = {"foot_l": P(-0.11, 0.36, 0.0), "foot_r": P(0.17, -0.30, 0.0), "sole_l": T(8), "sole_r": T(-36, 6)}


def held_end(held: dict) -> list:
    """The end of the blow for a third of a second, sinking a little and coming back, as the sword's."""
    sunk = pose(held, pelvis=held["pelvis"] + P(0.0, 0.01, -0.02), chest=held["chest"] + T(0, 2))

    return [(0, held), (HELD_SINK, sunk), (HELD_END, held)]


def stepped_in(held: dict, frame: float) -> list:
    """The front foot of a lunge on its way back under the hips, off the ground; nothing if it is not out."""
    front = held["foot_l"]

    if front.y > STAND["foot_l"].y - 0.1:
        return []

    return [(frame, {"foot_l": P(-front.x, -front.y * 0.5 + 0.18, 0.08)})]


# ---------------------------------------------------------------------------------------------------------------
# Spear
# ---------------------------------------------------------------------------------------------------------------
# the hand at the right hip, the point still at the enemy; then the shaft upright, and down on its butt (0.80 m under the grip)
PULL = pose(GUARD, pelvis=P(0.02, 0.04, -0.17), hips=T(-34, 6), chest=T(-46, 12, -2), head=T(-6, 2), **STAND)
SPEAR_PULL = {"sword": P(0.32, -0.02, -0.18), "blade": P(-0.06, 0.96, 0.26), "elbow_r": P(0.5, -1.0, 0.2)}
UPRIGHT = pose(PULL, pelvis=P(0.01, 0.0, -0.07), hips=T(-22, 2), chest=T(-24, 2), head=T(4, -2))
SPEAR_UP = {"sword": P(0.33, 0.24, -0.22), "blade": P(0.02, 0.04, 1.0), "elbow_r": P(0.7, -0.5, -0.5)}
KNOCK = pose(UPRIGHT, pelvis=P(0.01, -0.01, -0.10), chest=T(-22, 7), head=T(2, 3))
SPEAR_DOWN = {"sword": P(0.33, 0.25, -0.37), "blade": P(0.02, -0.08, 1.0), "elbow_r": P(0.7, -0.6, -0.4)}
SPEAR_REST = pose(KNOCK, pelvis=P(0.01, -0.01, -0.085), chest=T(-22, 5), head=T(2, 0))

# with both hands on it the point swings straight up: pulled back to the hip the left forearm went through the belly
PULL_2H = {
    "hips": T(-10, 6), "chest": T(-8, 16, 2), "sword": P(0.08, 0.44, -0.04), "blade": P(-0.02, 0.66, 0.75), "elbow_r": P(0.7, -0.2, -0.7),
    "elbow_l": P(-0.7, -0.2, -0.7),
}
UP_2H = {"sword": P(0.06, 0.34, -0.14), "blade": P(0.05, 0.05, 1.0), "elbow_r": P(0.8, -0.3, -0.6), "elbow_l": P(-0.6, -0.1, -0.8)}
# the left hand reaches no lower on the shaft: the knees take the butt down to the ground
DOWN_2H = {**UP_2H, "pelvis": P(0.01, -0.01, -0.25), "chest": T(-14, 14), "sword": P(0.05, 0.32, -0.30), "blade": P(0.05, -0.18, 1.0)}
PULL_DUAL = both_arms(P(0.38, -0.04, -0.20), P(0.0, 0.97, 0.22), P(0.8, -1.0, 0.3))
UP_DUAL = both_arms(P(0.38, 0.22, -0.20), P(0.06, 0.05, 1.0), P(0.9, -0.5, -0.4))
DOWN_DUAL = both_arms(P(0.38, 0.23, -0.36), P(0.06, -0.08, 1.0), P(0.9, -0.6, -0.3))


def spear(held: dict, pull: dict, up: dict, down: dict, guard: dict) -> list:
    return [
        *held_end(held), *stepped_in(held, 13), (15, {**PULL, **pull}), (20, {**UPRIGHT, **up}), (23, {**KNOCK, **down}),
        (29, {**SPEAR_REST, **down}), (34, FEET_HOME), (38, guard),
    ]


# ---------------------------------------------------------------------------------------------------------------
# Dagger
# ---------------------------------------------------------------------------------------------------------------
# low, the blade across the chest by the left shoulder; the wrist throws it down and out; the crouch keeps the feet close
CROUCH = pose(GUARD, pelvis=P(-0.02, 0.10, -0.27), hips=T(10, 12), chest=T(34, 24, 3), head=T(4, 8), **STAND)
DAGGER_IN = {"sword": P(-0.02, 0.32, -0.02), "blade": P(-0.74, 0.30, 0.60), "elbow_r": P(0.5, 0.2, -0.8)}
SNAP = pose(CROUCH, pelvis=P(0.02, 0.04, -0.25), hips=T(-18, 10), chest=T(-30, 20, -2), head=T(-6, 4))
DAGGER_OUT = {"sword": P(0.42, 0.24, -0.24), "blade": P(0.42, 0.80, -0.42), "elbow_r": P(0.8, -0.6, -0.2)}
SNAPPED = pose(SNAP, pelvis=P(0.02, 0.02, -0.235), chest=T(-27, 18, -2))
DAGGERS_IN = both_arms(P(0.14, 0.42, 0.02), P(-0.30, 0.68, 0.66), P(0.9, 0.0, -0.5))
DAGGERS_OUT = both_arms(P(0.46, 0.22, -0.20), P(0.12, 0.94, -0.30), P(0.8, -0.6, -0.3))
SQUARE = {"hips": T(-12, 10), "chest": T(-6, 22), "head": T(0, 4)}


def dagger(held: dict, gathered: dict, snapped: dict, guard: dict, **square) -> list:
    return [
        *held_end(held), *stepped_in(held, 12.5), (15, pose(CROUCH, **gathered, **square)), (18, pose(SNAP, **snapped, **square)),
        (23, pose(SNAPPED, **snapped, **square)), (27, FEET_HOME), (31, guard),
    ]


# ---------------------------------------------------------------------------------------------------------------
# Club, mace and axe
# ---------------------------------------------------------------------------------------------------------------
# the head goes on past the end of the blow, low on the right, and the legs lift it; it lands on the shoulder
DRAG = pose(CUT2_HOLD, pelvis=P(0.10, 0.16, -0.31), hips=T(-46, 14), chest=T(-78, 26, -8), head=T(-14, 8), **STAND)
CLUB_LOW = {"sword": P(0.44, 0.00, -0.30), "blade": P(0.35, 0.55, -0.42), "elbow_r": P(0.9, -0.6, -0.1)}
HEAVE = pose(DRAG, pelvis=P(0.03, 0.02, -0.06), hips=T(-28, 0), chest=T(-34, -6, -2), head=T(-2, -2))
CLUB_HIGH = {"sword": P(0.30, 0.22, 0.08), "blade": P(0.22, 0.06, 0.97), "elbow_r": P(0.8, 0.1, -0.6)}
LANDED = pose(HEAVE, pelvis=P(0.02, -0.02, -0.20), hips=T(-22, 6), chest=T(-18, 14, -4), head=T(2, 6))
CLUB_ON_SHOULDER = {"sword": P(0.24, 0.22, 0.0), "blade": P(0.12, -0.82, 0.55), "elbow_r": P(0.5, 0.2, -1.0)}
BORNE = pose(LANDED, pelvis=P(0.02, -0.02, -0.14), chest=T(-18, 9, -3), head=T(2, 2))
# off the shoulder the club stands up in front of it first: straight to the guard its head went through the hero's
CLUB_OFF = {"sword": P(0.28, 0.26, -0.18), "blade": P(0.12, 0.25, 0.96), "elbow_r": P(0.7, -0.3, -0.7)}
LOW_2H = {"sword": P(0.12, 0.47, -0.20), "blade": P(-0.08, 0.88, 0.16), "elbow_r": P(0.9, -0.4, -0.3), "elbow_l": P(-0.4, 0.1, -0.9)}
# on the way up the head goes out in front, at the length of the arm
CLUB_OUT = {"sword": P(0.38, 0.28, -0.12), "blade": P(0.28, 0.85, 0.36), "elbow_r": P(0.9, -0.3, -0.5)}
CLUBS_OUT = both_arms(P(0.38, 0.30, -0.12), P(0.22, 0.88, 0.36), P(0.9, -0.3, -0.5))
OUT_2H = {"sword": P(0.14, 0.46, -0.10), "blade": P(0.12, 0.70, 0.70), "elbow_r": P(0.8, -0.1, -0.6), "elbow_l": P(-0.5, 0.1, -0.9)}
HIGH_2H = {"sword": P(0.16, 0.36, 0.0), "blade": P(0.30, 0.06, 0.95), "elbow_r": P(0.6, 0.1, -0.8), "elbow_l": P(-0.5, 0.1, -0.9)}
SHOULDER_2H = {channel: GUARD_HEAVY[channel] for channel in ("sword", "blade", "elbow_r", "elbow_l")}
CLUBS_LOW = both_arms(P(0.42, 0.16, -0.26), P(0.25, 0.85, -0.25), P(0.9, -0.6, -0.2))
CLUBS_HIGH = both_arms(P(0.32, 0.24, 0.08), P(0.25, 0.06, 0.96), P(0.8, 0.1, -0.6))
CLUBS_ON_SHOULDERS = both_arms(P(0.27, 0.22, 0.0), P(0.15, -0.80, 0.58), P(0.6, 0.2, -1.0))
CLUBS_OFF = both_arms(P(0.32, 0.26, -0.16), P(0.12, 0.25, 0.96), P(0.8, -0.3, -0.6))
SQUARE_LOW = {"hips": T(-14, 12), "chest": T(-8, 30), "head": T(0, 6)}
SQUARE_UP = {"hips": T(-14, 2), "chest": T(-8, -4), "head": T(0, -2)}


def club(held: dict, arms: tuple, guard: dict, square: tuple = ({}, {})) -> list:
    """arms: low, out in front, high, on the shoulder and, for who does not stay there, off it."""
    low, out, high, on_shoulder, *off = arms
    leaving = [(34, {**FRONT_FOOT_HOME, **off[0]})] if off else []

    return [
        *held_end(held), *stepped_in(held, 12), (13, pose(DRAG, **low, **square[0])), (17, out), (20, pose(HEAVE, **high, **square[1])),
        (24, pose(LANDED, **on_shoulder)), (28, pose(BORNE, **on_shoulder)), (31, pose(BORNE, **on_shoulder)), *leaving,
        (36 if off else 34, FEET_HOME), (40 if off else 38, guard),
    ]


# in the blow the wrists come from over the head and stop with the head of the club a hand higher
CHOP_HELD = pose(HEAVY3_HOLD, blade=HEAVY3_HOLD["blade"] + P(0.0, 0.0, 0.14))

ONE_HAND = {
    "Finish_Spear": spear(THRUST_LONG_HOLD, SPEAR_PULL, SPEAR_UP, SPEAR_DOWN, GUARD),
    "Finish_Dagger": dagger(CUT2_HOLD, DAGGER_IN, DAGGER_OUT, GUARD),
    "Finish_Club": club(CUT2_HOLD, (CLUB_LOW, CLUB_OUT, CLUB_HIGH, CLUB_ON_SHOULDER, CLUB_OFF), GUARD),
}
FREE_CLIPS = {named(clip, "Free"): freed(keys) for clip, keys in ONE_HAND.items()}
DUAL_CLIPS = {named(clip, "Dual"): [(frame, with_left_waiting(key)) for frame, key in keys] for clip, keys in ONE_HAND.items()}
TWIN_CLIPS = {
    "Finish_Twin_Spears": spear(LUNGE_HOLD, PULL_DUAL, UP_DUAL, DOWN_DUAL, GUARD_DUAL),
    "Finish_Twin_Daggers": dagger(STAB_HOLD, DAGGERS_IN, DAGGERS_OUT, GUARD_DUAL, **SQUARE),
    "Finish_Twin_Clubs": club(
        heavier(RETURN_HOLD), (CLUBS_LOW, CLUBS_OUT, CLUBS_HIGH, CLUBS_ON_SHOULDERS, CLUBS_OFF), GUARD_DUAL, (SQUARE_LOW, SQUARE_UP),
    ),
}
TWO_HAND_CLIPS = {
    "Finish_Great_Thrust": spear(THRUST_2H_LONG_HOLD, PULL_2H, UP_2H, DOWN_2H, GUARD_2H),
    "Finish_Heavy_Side": club(HEAVY2_HOLD, (LOW_2H, OUT_2H, HIGH_2H, SHOULDER_2H), GUARD_HEAVY),
    "Finish_Heavy_Chop": club(CHOP_HELD, (LOW_2H, OUT_2H, HIGH_2H, SHOULDER_2H), GUARD_HEAVY),
}
CLIPS = {**ONE_HAND, **FREE_CLIPS, **DUAL_CLIPS, **TWIN_CLIPS, **TWO_HAND_CLIPS}
HOLDS = {
    **dict.fromkeys(FREE_CLIPS, FREE), **dict.fromkeys((*DUAL_CLIPS, *TWIN_CLIPS), DUAL), **dict.fromkeys(TWO_HAND_CLIPS, TWO_HANDS),
}


def by_weapon(spear_value, dagger_value, club_value) -> dict:
    """The clips with the value of the weapon each is for."""
    values = {"Spear": spear_value, "Thrust": spear_value, "Dagger": dagger_value}

    return {clip: next((value for word, value in values.items() if word in clip), club_value) for clip in CLIPS}


# from the grip to the tip (m): what stays off the ground
LENGTHS = by_weapon(1.28, 0.34, 0.61)
# what the working sheets draw in the hand (sword_review.HELD); the axe stands for the club, which is as long
DRAWN = by_weapon(("lanca",), ("adaga",), ("machado",))

for twin_clip in (*DUAL_CLIPS, *TWIN_CLIPS):
    DRAWN[twin_clip] = (DRAWN[twin_clip][0], f"{DRAWN[twin_clip][0]}:off")

for shield_clip in ONE_HAND:
    DRAWN[shield_clip] += ("broquel",)
