"""Key poses and clips of the sword and buckler, in the channels of tools_src/sword_rig.py.

Written from the owner's move sheet (four phases: guard, lead-in, strike, follow-through): low guard with the
knees bent and the buckler at the chest; every cut winds the trunk up against the cut, steps or drops the hips
into the strike, turns the whole trunk through it and rises from a follow-through far from the guard (how far the hips
sink and the trunk folds was set side by side with reference footage of action games, pose by pose); the cuts change
side (right to left, left to right, overhead) and each one starts on the pose the last one holds at the frame
the next cut may start (UnarmedFighter.CHAIN_SECONDS_BY_MOVE), so the combo never passes through the guard.
Frames at 30 a second. STRIKE_FRAMES, CHAIN_FRAMES and the clip lengths are the fighter's times
(features/combat/unarmed_fighter.gd; tests/unit/test_sword_moves.gd holds them together).
"""

from sword_rig import P, T

# how far back to the guard a cut already is when the next one may start
RISE_SHARE = 0.4
LAST_CUT_RISE_SHARE = 0.75
KEPT_RISING = ("foot", "sole", "sword", "blade", "elbow_r")

GUARD = {
    "pelvis": P(0.0, -0.03, -0.15), "hips": T(-28, 6), "chest": T(-20, 18), "head": T(0, 4),
    "shield": P(-0.10, 0.27, -0.14), "face": P(-0.3, 1.0, 0.1), "elbow_l": P(-0.7, -0.1, -1.0),
    "sword": P(0.24, 0.12, -0.44), "blade": P(-0.25, 0.78, 0.62), "elbow_r": P(0.6, -0.8, -0.3),
    "foot_l": P(-0.11, 0.28, 0.0), "sole_l": T(8), "foot_r": P(0.17, -0.30, 0.0), "sole_r": T(-40),
}


def pose(base: dict, **changes) -> dict:
    return {**base, **changes}


def rising(held: dict, guard: dict, share: float) -> dict:
    """The follow-through with the body `share` of the way back up to the guard, the feet still where the cut left
    them and the sword arm still trailing. It is the pose at the frame the next cut may start: held low until then,
    the body stood frozen in the lunge for up to a third of a second after every cut (comparison items A01 to A03);
    now it rises all the way from the strike. The sword arm keeps its pose in the chest: halfway to the guard the
    solver found two ways to hold the blade, one at the end of a cut and another at the start of the next."""
    kept = {channel: value for channel, value in held.items() if channel.startswith(KEPT_RISING)}

    return {**{channel: value.lerp(guard[channel], share) for channel, value in held.items()}, **kept}


def stepping_in(held_frame: float, end_frame: float, hold_end: dict) -> list:
    """The keys of the way up from the long lunge that ends a combo: the front foot lifts and steps back in under the
    rising hips, down again by the frame the next cut may start. With that foot left out in the lunge the hips could
    not come up, and the body stayed crouched for half a second after the last cut (comparison A02). Numbers of Claude,
    the owner did not choose them."""
    middle = (held_frame + end_frame) * 0.5
    foot = hold_end["foot_l"]

    return [(middle, {"foot_l": P(foot.x, foot.y + 0.2, 0.07)}), (end_frame, hold_end)]


# Cut 1, right to left: the body rises and winds back, the left foot lunges, the hips sink low and the sword
# ends low on the left with the trunk bent over the front knee.
CUT1_COCK = pose(
    GUARD, pelvis=P(0.04, -0.12, -0.12), hips=T(-52, 0), chest=T(-90, -2, -6), head=T(-14, 2),
    sword=P(0.46, -0.12, 0.16), blade=P(-0.08, -0.33, 0.94), elbow_r=P(1.0, -0.4, 0.1),
    shield=P(-0.02, 0.27, -0.12), face=P(0.0, 1.0, 0.0),
    foot_l=P(-0.11, 0.34, 0.09), sole_l=T(8, -12), sole_r=T(-45),
)
# the hips are already square while chest and arm still trail: the cut starts from the ground
CUT1_LEAD = {"hips": T(-14, 8), "pelvis": P(0.02, 0.06, -0.16)}
CUT1_HIT = pose(
    GUARD, pelvis=P(0.0, 0.22, -0.25), hips=T(4, 12), chest=T(20, 26, 4), head=T(4, 6),
    sword=P(0.20, 0.48, 0.02), blade=P(0.0, 0.85, 0.50), elbow_r=P(0.7, -0.2, -0.7),
    shield=P(-0.14, 0.20, -0.16), face=P(-0.5, 0.9, 0.0),
    foot_l=P(-0.10, 0.66, 0.0), sole_l=T(6), sole_r=T(-25, 35),
)
CUT1_THROUGH = pose(
    CUT1_HIT, pelvis=P(-0.04, 0.34, -0.30), hips=T(26, 14), chest=T(60, 32, 6), head=T(22, 8),
    foot_l=P(-0.10, 0.74, 0.0),
    sword=P(0.08, 0.36, -0.24), blade=P(-0.85, -0.15, -0.3), elbow_r=P(0.3, 0.2, -1.0),
    shield=P(-0.22, 0.10, -0.16), face=P(-0.7, 0.7, 0.0), elbow_l=P(-0.8, -0.6, -0.6),
    sole_r=T(-15, 50),
)
CUT1_HOLD = pose(
    CUT1_THROUGH, pelvis=P(-0.04, 0.30, -0.33), hips=T(28, 16), chest=T(64, 34, 6), head=T(24, 10),
    foot_l=P(-0.10, 0.72, 0.0),
    sword=P(0.06, 0.38, -0.22), blade=P(-0.9, 0.35, -0.2),
)
CUT1_HOLD_END = rising(CUT1_HOLD, GUARD, RISE_SHARE)

# Cut 2, left to right, backhand: the hand folds to the left shoulder as the body half rises, the back foot
# shuffles up, the hips turn back and sink again, sword ends low behind on the right.
CUT2_COCK = pose(
    CUT1_HOLD_END, pelvis=P(-0.05, 0.26, -0.24), hips=T(38, 10), chest=T(88, 28, 6), head=T(16, 6),
    sword=P(-0.02, 0.30, 0.16), blade=P(-0.55, -0.45, 0.7), elbow_r=P(0.4, 0.5, -0.4),
    shield=P(-0.20, 0.14, -0.20), face=P(-0.6, 0.8, 0.0),
    foot_r=P(0.19, -0.16, 0.07), sole_r=T(-25, 10),
)
# the blade trails the turning trunk (it whips through in the last frame)
CUT2_LEAD = {"hips": T(10, 10), "blade": P(-0.8, -0.2, 0.6)}
CUT2_HIT = pose(
    CUT2_COCK, pelvis=P(0.03, 0.26, -0.26), hips=T(-2, 12), chest=T(-12, 26, -3), head=T(-3, 6),
    sword=P(0.26, 0.46, 0.0), blade=P(-0.2, 0.95, 0.25), elbow_r=P(0.6, -0.3, -0.7),
    shield=P(-0.12, 0.22, -0.14), face=P(-0.2, 1.0, 0.0), elbow_l=P(-0.7, -0.1, -1.0),
    foot_r=P(0.20, -0.08, 0.0), sole_r=T(-30), sole_l=T(4),
)
CUT2_THROUGH = pose(
    CUT2_HIT, pelvis=P(0.08, 0.26, -0.30), hips=T(-36, 14), chest=T(-66, 30, -6), head=T(-18, 8),
    sword=P(0.42, 0.12, -0.26), blade=P(-0.3, 0.8, 0.4), elbow_r=P(0.8, -0.6, -0.3),
    shield=P(-0.04, 0.28, -0.12), face=P(0.1, 1.0, 0.0), sole_r=T(-38), sole_l=T(0),
)
CUT2_HOLD = pose(
    CUT2_THROUGH, pelvis=P(0.08, 0.27, -0.32), hips=T(-38, 16), chest=T(-70, 32, -6), head=T(-20, 10),
    sword=P(0.42, 0.10, -0.27), blade=P(-0.2, 0.82, 0.35),
)
CUT2_HOLD_END = rising(CUT2_HOLD, GUARD, RISE_SHARE)

# Cut 3, overhead: the body sinks and winds with the sword trailing, rises tall with both elbows high, then
# the hips drop hard over a long front step and the blade ends near the ground.
CUT3_RISING = pose(
    CUT2_HOLD_END, pelvis=P(0.06, 0.16, -0.30), hips=T(-40, 10), chest=T(-70, 24, -4), head=T(-10, 6),
    sword=P(0.44, 0.04, -0.14), blade=P(0.5, -0.1, 0.85), elbow_r=P(1.0, -0.5, 0.0),
    shield=P(-0.10, 0.27, -0.04), face=P(-0.1, 1.0, 0.1),
    foot_l=P(-0.10, 0.58, 0.05), sole_l=T(6, -8),
)
CUT3_TOP = pose(
    CUT3_RISING, pelvis=P(0.0, 0.06, -0.17), hips=T(-12, -8), chest=T(-18, -28), head=T(0, -4),
    sword=P(0.20, 0.06, 0.44), blade=P(0.05, -0.75, 0.65), elbow_r=P(0.9, 0.3, 0.3),
    shield=P(-0.14, 0.24, 0.10), face=P(-0.1, 1.0, 0.3), elbow_l=P(-0.9, 0.0, -0.2),
    foot_l=P(-0.10, 0.46, 0.12), sole_l=T(6, -12), sole_r=T(-30, 30),
)
# the hips already drop while the blade still hangs behind the head
CUT3_LAG = {"blade": P(0.03, -0.5, 0.87)}
CUT3_HIT = pose(
    CUT3_TOP, pelvis=P(0.0, 0.30, -0.26), hips=T(-4, 12), chest=T(-4, 28), head=T(0, 8),
    sword=P(0.16, 0.47, 0.0), blade=P(-0.1, 0.8, 0.6), elbow_r=P(0.6, -0.2, -0.8),
    shield=P(-0.14, 0.18, -0.12), face=P(-0.3, 0.9, 0.2), elbow_l=P(-0.7, -0.1, -1.0),
    foot_l=P(-0.08, 0.80, 0.0), sole_l=T(4), sole_r=T(-25, 40),
)
CUT3_THROUGH = pose(
    CUT3_HIT, pelvis=P(0.0, 0.46, -0.32), hips=T(0, 16), chest=T(4, 36), head=T(0, 10),
    foot_l=P(-0.08, 0.86, 0.0),
    sword=P(0.22, 0.42, -0.16), blade=P(0.1, 0.85, 0.5), shield=P(-0.16, 0.14, -0.14), sole_r=T(-20, 55),
)
CUT3_HOLD = pose(CUT3_THROUGH, pelvis=P(0.0, 0.46, -0.34), chest=T(5, 38), blade=P(0.1, 0.86, 0.46))
# where the front foot stands after the last cut's step back in (stepping_in)
FOOT_STEPPED_IN = {"foot_l": P(-0.10, 0.50, 0.0)}
CUT3_HOLD_END = {**rising(CUT3_HOLD, GUARD, LAST_CUT_RISE_SHARE), **FOOT_STEPPED_IN}
# The plunge (UnarmedFighter.PLUNGE_*): in the air the body is curled on PLUNGE_TUCK, sword high and both knees
# drawn up under it (Elden Ring's jump attack closes the body in the air; with the legs hanging half open it read
# badly, comparison A18); over the last of the fall the game runs the clip on to PLUNGE_UP, front leg reaching for
# the ground and back leg trailing, so the feet are down when the body lands there (UnarmedFighter.PLUNGE_HOLD_SECONDS);
# landing is cut 3 from its strike on. How high the feet come up is the Claude's number, the owner did not choose it.
PLUNGE_UP = pose(
    CUT3_TOP, pelvis=P(0.0, 0.30, -0.14), hips=T(-10, -6), chest=T(-18, -16), head=T(0, 6),
    foot_l=P(-0.08, 0.72, 0.0), sole_l=T(4, 10), foot_r=P(0.20, -0.08, 0.22), sole_r=T(-25, 50),
)
PLUNGE_TUCK = pose(
    PLUNGE_UP, foot_l=P(-0.08, 0.50, 0.30), sole_l=T(4, 20), foot_r=P(0.18, 0.08, 0.36), sole_r=T(-25, 55),
)
# landing the body takes the whole fall: the hips sink lower than in the cut on foot and the trunk goes down over the
# front knee with the blade (Elden Ring's lands in a deep crouch), then it comes up as after the overhead cut
PLUNGE_LANDED = pose(
    CUT3_THROUGH, pelvis=P(0.0, 0.42, -0.46), hips=T(0, 20), chest=T(4, 46), head=T(0, 4),
    sword=P(0.22, 0.44, -0.12), blade=P(0.1, 0.92, 0.36),
)
PLUNGE_SUNK = pose(PLUNGE_LANDED, pelvis=P(0.0, 0.42, -0.49), chest=T(5, 48))
# the frames of the plunge clip: curled in the air until PLUNGE_TUCK_END, reaching for the ground from PLUNGE_REACH
# (0.62 s, UnarmedFighter.PLUNGE_HOLD_SECONDS) to the held sword's last frame
PLUNGE_TUCK_END = 12
PLUNGE_REACH = 18.5
PLUNGE_HELD = 19

# Shield up: crouched behind the buckler, over chest and chin, elbow tucked, left shoulder forward, sword
# drawn back low.
BLOCK = pose(
    GUARD, pelvis=P(0.0, -0.03, -0.22), hips=T(-34, 8), chest=T(-38, 24), head=T(-4, 8),
    shield=P(-0.22, 0.27, 0.08), face=P(-0.55, 0.8, 0.1), elbow_l=P(-0.5, -0.2, -1.0),
    sword=P(0.28, -0.06, -0.42), blade=P(0.05, 0.9, -0.2), elbow_r=P(0.5, -1.0, 0.1),
)
BLOCK_SETTLED = pose(BLOCK, pelvis=P(0.0, -0.03, -0.23), chest=T(-38, 25), shield=P(-0.22, 0.26, 0.08))
GUARD_BREATH = pose(GUARD, pelvis=P(0.0, -0.03, -0.16), chest=T(-20, 19.5), shield=P(-0.10, 0.268, -0.146))
# Struck: the trunk is thrown back and round, the buckler pulled in, the back foot catches the weight.
HIT = pose(
    GUARD, pelvis=P(0.03, -0.18, -0.12), hips=T(-38, -10), chest=T(-52, -26, -10), head=T(-16, -18, -6),
    shield=P(-0.30, 0.14, -0.04), face=P(-0.6, 0.8, 0.2), sword=P(0.46, -0.04, -0.22), blade=P(0.6, 0.5, 0.6),
    elbow_r=P(1.0, -0.4, 0.0), elbow_l=P(-1.0, -0.2, -0.4), foot_r=P(0.18, -0.46, 0.0), sole_r=T(-40),
)
# the weight comes back over the front foot, the head still trailing the trunk
HIT_SETTLED = pose(HIT, pelvis=P(0.02, -0.14, -0.20), hips=T(-34, 0), chest=T(-42, -4, -4), head=T(-8, 2, -2),
                   shield=P(-0.14, 0.22, -0.10), sword=P(0.34, 0.02, -0.34))
# A blow caught on the buckler: it is driven back to the shoulder and tips up, the trunk is thrown back behind it and
# the knees give. (Pulled in by 8 cm only, the arm did not read as struck: comparison A09; in Elden Ring the shield
# jumps and the shoulders go with it.) Numbers of Claude, the owner did not choose them.
SHIELD_HIT = pose(
    BLOCK, pelvis=P(0.0, -0.14, -0.27), hips=T(-36, 2), chest=T(-52, -1, -8), head=T(-8, 2),
    shield=P(-0.26, 0.17, 0.16), face=P(-0.5, 0.75, 0.5), elbow_l=P(-0.8, -0.2, -0.8),
)
# Arms of the armed walk and run, over the library's legs and trunk: buckler by the chest, the sword hand held
# at the belly with the elbow bent and the blade up and forward, ready (the owner: a hanging arm "makes no sense,
# walking it looks as if he cannot move the arm").
CARRY = pose(
    GUARD, shield=P(-0.21, 0.25, -0.08), face=P(-0.4, 1.0, 0.0),
    sword=P(0.24, 0.30, -0.22), blade=P(0.1, 0.7, 0.7), elbow_r=P(0.5, -0.5, -0.7),
)
# Rolling: the blade is held out to the right, along the axis the body turns over. Any other way it points
# at the ground at some time of the turn (carried as when running, it stuck in the earth on the dive).
ROLL_TUCK = pose(CARRY, sword=P(0.30, 0.20, -0.10), blade=P(0.92, 0.15, 0.35))
# Fallen dead on the back: the hands come to rest by the waist, the blade flat on the ground out to the right (the
# library clip left both arms spread wide, a star on the ground).
LAID = pose(ROLL_TUCK, shield=P(-0.30, 0.06, -0.32), sword=P(0.30, 0.10, -0.20), blade=P(0.95, 0.0, 0.3))
CARRY_BOB = pose(CARRY, shield=P(-0.21, 0.25, -0.095), sword=P(0.24, 0.30, -0.235))
# Arms at rest, standing, as Elden Ring's sword-and-shield idle (studied in espada/referencias/elden_ring_ataques_5fps.jpg):
# the sword arm hangs by the right hip, the blade forward and only a little down, so the wrist stays nearly
# straight (slanted well down, the fist sat 57 degrees off the forearm: the owner's "look at the wrist"); the
# buckler arm is bent with the buckler ahead of the left hip, facing forward and out (hung at the side of the
# thigh the arm read as pulled back).
REST = pose(
    GUARD, shield=P(-0.25, 0.24, -0.30), face=P(-0.45, 0.9, 0.0), elbow_l=P(-0.7, -0.6, -0.5),
    sword=P(0.27, 0.10, -0.47), blade=P(-0.05, 0.95, -0.15), elbow_r=P(0.5, -0.9, -0.2),
)
REST_BREATH = pose(REST, shield=P(-0.25, 0.24, -0.305), sword=P(0.27, 0.10, -0.475))

STEP_BACK = {"foot_l": P(-0.11, 0.44, 0.06)}
FEET_BACK = {"foot_l": P(-0.11, 0.40, 0.06), "foot_r": P(0.19, -0.14, 0.0)}
# the front foot lands before the back one leaves the ground
FRONT_FOOT_HOME = {"foot_l": GUARD["foot_l"], "foot_r": P(0.19, -0.14, 0.0)}
FEET_HOME = {"foot_l": GUARD["foot_l"], "foot_r": P(0.18, -0.22, 0.06)}
# clip: (frame, pose) keys. The last key of a cut is the guard again.
CLIPS = {
    "Sword_Idle_Loop": [(0, GUARD), (45, GUARD_BREATH), (90, GUARD)],
    "Slash_Diagonal": [
        (0, GUARD), (6, CUT1_COCK), (7, CUT1_LEAD), (8, CUT1_HIT), (10, CUT1_THROUGH), (13, CUT1_HOLD), (18, CUT1_HOLD_END),
        (22, STEP_BACK), (27, GUARD),
    ],
    "Slash_Horizontal": [
        (0, CUT1_HOLD_END), (5, CUT2_COCK), (6, CUT2_LEAD), (7, CUT2_HIT), (10, CUT2_THROUGH), (12, CUT2_HOLD), (17, CUT2_HOLD_END),
        (20, FEET_BACK), (22, FRONT_FOOT_HOME), (24, FEET_HOME), (26, GUARD),
    ],
    "Chop": [
        (0, CUT2_HOLD_END), (5, CUT3_RISING), (9, CUT3_TOP), (10.5, CUT3_LAG), (12, CUT3_HIT), (14, CUT3_THROUGH), (17, CUT3_HOLD),
        *stepping_in(17, 27, CUT3_HOLD_END), (32, FEET_BACK), (35, FEET_HOME), (38, GUARD),
    ],
    "Jump_Chop": [
        (0, PLUNGE_TUCK), (PLUNGE_TUCK_END, PLUNGE_TUCK), (PLUNGE_REACH, PLUNGE_UP), (PLUNGE_HELD, PLUNGE_UP), (22, CUT3_HIT),
        (24, PLUNGE_LANDED), (26, PLUNGE_SUNK), *stepping_in(26, 33, CUT3_HOLD_END),
        (36, FEET_BACK), (38, FEET_HOME), (40, GUARD),
    ],
    "Blocking_Loop": [(0, BLOCK), (13, BLOCK_SETTLED), (26, BLOCK)],
    "Hit": [(0, GUARD), (2, {"foot_r": P(0.17, -0.38, 0.05)}), (3, HIT), (7, HIT_SETTLED), (13, {"foot_r": P(0.17, -0.36, 0.04)}), (18, GUARD)],
    "Shield_Hit": [(0, GUARD), (2, BLOCK), (4, SHIELD_HIT), (9, BLOCK_SETTLED), (18, GUARD)],
}
# Drawing and sheathing (key 1), against Elden Ring's put-away and take-out of the off-hand shield (the trunk hunches
# and turns into the reach, the hand goes behind the waist with the elbow out and the shield swings round the flank;
# about 0.3 s to the grab) and a cross draw from the left hip: the right hand crosses the belly to the hilt, pulls the
# sword out along its own line, as from a scabbard, and only then brings the point round to the front. The weapons change place at
# the grab frame (WeaponHands.SWITCH_SECONDS_BY_ANIMATION): there the hand holds the blade as the sheath does, down
# and back along the left hip, and the buckler hand is on the stowed buckler's grip behind the back, facing it
# backwards. The bake's GRAB lines measure it (sword_rig.print_grab); the keys of GRAB_HILT are the wrist places they
# gave: before, the sword jumped 10.5 cm and turned 71 degrees round its blade at the grab and the buckler 11 cm (in
# the game 10.6 cm and 66 degrees, and 14 cm); now 0.3 cm and 6 degrees, and 1.4 cm.
# The hilt hangs at the waist, ahead of the left hip (WeaponMounts.SHEATH_GRIP_OFFSET, moved there with the owner's
# leave on 2026-12-12): at the side of the hip it was 62 cm from the right shoulder and the arm is 49, so the
# forearm went 20 cm through the belly on the way to it (the owner, from the side: "o braço some").
# (The owner found the old one strange: the buckler fist stopped beside the head with the elbow out sideways, the
# trunk stood stiff and the blade spun from the hip to the front in three frames.)
SHEATH_BLADE = P(-0.84, -0.19, -0.50)
# The draw and the sheathe play over the standing body (UpperBodyOverlay: from spine_01 up) and the sword hangs from
# its pelvis: keyed on the guard's sunk and turned hips, the hand met the hilt in the bake and missed it by 8 cm in the
# game. These are the library idle's hips at the grab, measured in the game: 4.5 cm back, 7.9 cm down, turned 13
# degrees to the right and leaning 6 back.
IDLE_HIPS = {"pelvis": P(0.0, -0.045, -0.079), "hips": T(-13, -6)}
REACH_HILT = pose(
    GUARD, **IDLE_HIPS, chest=T(10, 26, 4), head=T(6, 22), sword=P(0.16, 0.30, -0.32), blade=SHEATH_BLADE, elbow_r=P(0.9, 0.2, -0.4),
    shield=P(-0.27, -0.13, -0.42), face=P(-0.85, -0.5, 0.2), elbow_l=P(-0.8, -0.5, 0.1),
)
GRAB_HILT = pose(
    REACH_HILT, chest=T(20, 30, 8), head=T(10, 30), sword=P(-0.093, 0.257, -0.190),
    shield=P(-0.070, -0.054, -0.228), face=P(-0.22, -0.96, -0.19), elbow_l=P(-0.9, -0.5, -0.2),
)
# the hand has run PULL_OUT back up the blade's line from the hilt (the chest has not turned yet, so the line is the
# same): the sword is out of the sheath and still lies along it
PULL_OUT = 0.30
PULLED_OUT = pose(
    GRAB_HILT, head=T(4, 18), sword=GRAB_HILT["sword"] - SHEATH_BLADE.normalized() * PULL_OUT, elbow_r=P(0.9, -0.3, -0.3),
    shield=P(-0.34, -0.02, -0.34), face=P(-0.9, -0.4, 0.1), elbow_l=P(-0.4, -0.5, -0.8),
)
# The buckler hangs lower on the back now, between the shoulder blades (blind review of 2026-12-13: it floated above
# the shoulder with sky between it and the neck), so the hand reaches it behind the back with the elbow back and
# down instead of over the shoulder with the elbow at the ear, and brings it round the left flank.
# the blade comes round out to the right and rises, point up and forward, before it drops into the guard (tipped
# straight down first, the fist had to turn half a turn round the forearm: the owner saw the hand spin). Kept level
# across the belly it stayed hidden behind the trunk from behind, the game's own camera: the sword seemed to appear in
# the hand (blind review of 2026-12-13).
TIP_ACROSS = pose(
    PULLED_OUT, chest=T(-10, 20), head=T(0, 6), sword=P(0.30, 0.26, 0.0), blade=P(-0.6, 0.5, 0.6),
    shield=P(-0.36, 0.14, -0.24), face=P(-0.85, 0.5, 0.05), elbow_l=P(-0.7, -0.5, -0.5),
)
TIP_FORWARD = pose(
    REST, **IDLE_HIPS, chest=T(-22, 17), sword=P(0.22, 0.32, -0.26), blade=P(-0.2, 0.9, 0.35), elbow_r=P(0.7, -0.6, -0.3),
    shield=P(-0.28, 0.26, -0.26), face=P(-0.6, 0.8, 0.0),
)
# empty hands hanging by the hips, where the unarmed idle takes over
ARMS_DOWN = pose(GUARD, sword=P(0.20, 0.02, -0.58), elbow_r=P(0.6, -0.8, 0.0), shield=P(-0.20, 0.02, -0.58), elbow_l=P(-0.6, -0.8, 0.0))
# Both start and end where the body is standing (arms hanging unarmed, the armed rest with the sword out), so no
# pose is cut into. The grab frames stay (WeaponPoses.DRAW_GRAB_SECONDS, SHEATHE_GRAB_SECONDS).
DRAW_GRAB_FRAME, SHEATHE_GRAB_FRAME = 9, 14
# where the library idle hangs the hands, measured in the game against these keys (wrists 9 to 14 cm further out and
# forward, the left elbow out too; the left hand keyed further, as the solved arm fell short): ending further in and
# back, the blend into the idle swept the left forearm 4 cm through the scabbard (tests/shots/measure_scabbard.tscn)
HANDS_DOWN = pose(
    ARMS_DOWN, **IDLE_HIPS, sword=ARMS_DOWN["sword"] + P(0.14, 0.09, 0.01), shield=ARMS_DOWN["shield"] + P(-0.15, 0.14, -0.01),
    elbow_l=P(-0.8, -0.6, 0.0),
)
ARMED_REST = pose(REST, **IDLE_HIPS)
# Anticipation and settle (blind review of 2026-12-13: the gestures started and ended abruptly, against Elden Ring's
# gather, throw and settle), in the same frames: before the reach the shoulders gather the other way and the eyes
# go to the hilt; after it the sword sinks a little past the rest and comes back up to it.
DRAW_GATHER = pose(HANDS_DOWN, chest=T(-6, 6), head=T(4, 14))
DRAW_SETTLE = pose(ARMED_REST, chest=T(-4, 6), sword=ARMED_REST["sword"] + P(0.0, 0.03, -0.04))
CLIPS["Draw"] = [
    (0, HANDS_DOWN), (2, DRAW_GATHER), (5, REACH_HILT), (9, GRAB_HILT), (13, PULLED_OUT), (16, TIP_ACROSS), (20, TIP_FORWARD),
    (25, DRAW_SETTLE), (30, ARMED_REST),
]
# the hands leave the sheathed hilt and the stowed buckler on their way down to the sides; the sword hand first rises
# off the hilt (going straight from the hilt down to the right, the forearm dropped 4 cm through the scabbard's mouth,
# measured in tests/shots/measure_scabbard.tscn). Número do Claude, o dono não escolheu.
LIFT_OFF = {"sword": P(0.02, 0.30, -0.13)}
LET_GO = pose(REACH_HILT, sword=P(0.18, 0.32, -0.36))
# the buckler hand sets off for the back earlier than the sword hand and takes longer on the way
# by the left flank, the elbow back and out (keyed as the draw's, the fist turned 105 degrees on the way to the back)
BUCKLER_SET_OFF = {"face": PULLED_OUT["face"], "elbow_l": P(-0.7, -0.6, -0.4), "shield": P(-0.36, -0.08, -0.26)}
PULLED_BACK = {channel: value for channel, value in PULLED_OUT.items() if channel not in BUCKLER_SET_OFF}
# the sword lifts a little before it sweeps across, and the empty hands swing a little past the sides before they hang
SHEATHE_GATHER = pose(ARMED_REST, sword=ARMED_REST["sword"] + P(0.0, 0.02, 0.05), head=T(2, 10))
HANDS_SWING = pose(HANDS_DOWN, sword=HANDS_DOWN["sword"] + P(0.0, -0.05, 0.01), shield=HANDS_DOWN["shield"] + P(0.0, -0.05, 0.01))
CLIPS["Sheathe"] = [
    (0, ARMED_REST), (2, SHEATHE_GATHER), (6, TIP_ACROSS), (8, BUCKLER_SET_OFF), (10, PULLED_BACK), (14, GRAB_HILT),
    (16, LIFT_OFF), (20, LET_GO), (24, HANDS_SWING), (28, HANDS_DOWN),
]


def one_armed(keys: list, still: tuple) -> list:
    """`keys` with the arm of the `still` channels kept at the armed rest: the other arm does the gesture alone."""
    rest = {channel: REST[channel] for channel in still}

    return [(frame, {**key, **rest}) for frame, key in keys]


# Changing the grip with both weapons out (E + click): only the weapon that changes place moves, the other arm stays
# at the rest. Putting away stops when the hand lets go (the new stance takes the arms from there); the grab frames
# are the draw's and the sheathe's.
SWORD_ARM = ("sword", "blade", "elbow_r")
SHIELD_ARM = ("shield", "face", "elbow_l")
CLIPS["Shield_Out"] = one_armed(CLIPS["Draw"], SWORD_ARM)
CLIPS["Shield_Away"] = one_armed(CLIPS["Sheathe"][:-1], SWORD_ARM)
CLIPS["Sword_Out"] = one_armed(CLIPS["Draw"], SHIELD_ARM)
CLIPS["Sword_Away"] = one_armed(CLIPS["Sheathe"][:-1], SHIELD_ARM)

# the bandit's cut: cut 1 from the guard with a long lead-in, striking as his warning ends (WINDUP_BY_SPECIES)
CLIPS["Slash_Windup"] = [
    (0, GUARD), (8, CUT1_COCK), (11, pose(CUT1_COCK, chest=T(-94, -4, -6), sword=P(0.46, -0.14, 0.20))),
    (13.5, CUT1_HIT), (16, CUT1_THROUGH), (19, CUT1_HOLD), (26, CUT1_HOLD_END), (30, STEP_BACK), (36, GUARD),
]
# The heavy cut (the button held, UnarmedFighter.HEAVY_HOLD_SECONDS): the back foot steps back and the whole body
# sinks and winds up behind the buckler with the sword cocked over the right shoulder, the elbow bent and the blade
# tipped back; it sinks further and the blade tips lower while it waits, then the front foot lunges long and the
# body goes down through it. (The arm used to reach straight back with the blade in its line, level with the
# shoulder: held, it read as pointing at something behind.)
HEAVY_COCK = pose(
    CUT1_COCK, pelvis=P(0.06, -0.20, -0.24), hips=T(-60, -4), chest=T(-100, -8, -8), head=T(-20, 0),
    sword=P(0.44, -0.12, 0.14), blade=P(-0.21, -0.62, 0.76), elbow_r=P(1.0, -0.5, 0.0),
    foot_r=P(0.19, -0.46, 0.0), foot_l=P(-0.11, 0.26, 0.0), sole_l=T(8),
)
HEAVY_COCK_DEEP = pose(
    HEAVY_COCK, pelvis=P(0.07, -0.24, -0.30), chest=T(-108, -12, -8), sword=P(0.44, -0.14, 0.12), blade=P(-0.19, -0.87, 0.45),
)
HEAVY_LEAD = {"hips": T(-14, 8), "pelvis": P(0.02, 0.08, -0.24), "foot_l": P(-0.11, 0.50, 0.10)}
HEAVY_HIT = pose(CUT1_HIT, pelvis=P(0.0, 0.34, -0.33), sword=P(0.20, 0.58, 0.02), foot_l=P(-0.10, 0.88, 0.0))
HEAVY_THROUGH = pose(CUT1_THROUGH, pelvis=P(-0.04, 0.46, -0.47), foot_l=P(-0.10, 0.94, 0.0))
HEAVY_HOLD = pose(CUT1_HOLD, pelvis=P(-0.04, 0.44, -0.52), foot_l=P(-0.10, 0.94, 0.0))
HEAVY_HOLD_END = rising(HEAVY_HOLD, GUARD, RISE_SHARE)
CLIPS["Heavy_Slash"] = [
    (0, GUARD), (8, HEAVY_COCK), (25, HEAVY_COCK_DEEP), (28, HEAVY_LEAD), (30, HEAVY_HIT), (33, HEAVY_THROUGH),
    (37, HEAVY_HOLD), (46, HEAVY_HOLD_END), (52, STEP_BACK), (60, GUARD),
]
# The running cut (sprinting, UnarmedFighter.RUNNING_CUT_SPEED): it starts already wound up, leaning into the run,
# and goes down through the long lunge of the heavy cut.
RUN_COCK = pose(CUT1_COCK, pelvis=P(0.02, 0.04, -0.16), chest=T(-80, 12, -6), foot_l=P(-0.11, 0.40, 0.10))
CLIPS["Run_Slash"] = [
    (0, RUN_COCK), (8, pose(RUN_COCK, pelvis=P(0.02, 0.06, -0.20))), (10.5, HEAVY_LEAD), (12, HEAVY_HIT), (15, HEAVY_THROUGH),
    (19, HEAVY_HOLD), (27, HEAVY_HOLD_END), (32, STEP_BACK), (38, GUARD),
]
# The overhead cut from the guard, for the mace and the axe (FighterMoves.Moveset.SMASH): cut 3 with its own way up.
CLIPS["Smash"] = [
    (0, GUARD), (6, CUT3_RISING), (10, CUT3_TOP), (11.5, CUT3_LAG), (13, CUT3_HIT), (15, CUT3_THROUGH), (18, CUT3_HOLD),
    *stepping_in(18, 28, CUT3_HOLD_END), (33, FEET_BACK), (36, FEET_HOME), (39, GUARD),
]
# The thrusts of the spear and the dagger (Moveset.THRUST), in a straight line: the hand draws back to the right hip
# with the point at the target and the trunk wound, then the front foot lunges and the arm goes out straight. The
# long one starts from the hand drawn back on the lunge of the short one and lunges further.
THRUST_COCK = pose(
    GUARD, pelvis=P(0.02, -0.12, -0.20), hips=T(-50, 2), chest=T(-70, 6, -4), head=T(-10, 2),
    sword=P(0.32, -0.16, -0.22), blade=P(-0.08, 1.0, 0.04), elbow_r=P(0.5, -1.0, 0.3),
    shield=P(-0.06, 0.30, -0.10), face=P(-0.2, 1.0, 0.0), foot_l=P(-0.11, 0.32, 0.06),
)
THRUST_HIT = pose(
    GUARD, pelvis=P(0.0, 0.24, -0.26), hips=T(6, 12), chest=T(30, 24, 2), head=T(6, 4),
    sword=P(0.10, 0.70, -0.02), blade=P(-0.04, 0.98, 0.18), elbow_r=P(0.5, -0.3, -0.8),
    shield=P(-0.20, 0.10, -0.18), face=P(-0.6, 0.8, 0.0), foot_l=P(-0.10, 0.68, 0.0), sole_l=T(6), sole_r=T(-25, 35),
)
THRUST_HOLD = pose(THRUST_HIT, pelvis=P(0.0, 0.26, -0.29), sword=P(0.10, 0.72, -0.03))
THRUST_BACK = pose(
    THRUST_HIT, pelvis=P(0.0, 0.12, -0.24), hips=T(-36, 6), chest=T(-52, 10, -2), head=T(-6, 2),
    sword=P(0.30, -0.06, -0.22), blade=P(-0.08, 1.0, 0.04), elbow_r=P(0.5, -1.0, 0.3), shield=P(-0.08, 0.28, -0.12),
    face=P(-0.2, 1.0, 0.0), foot_l=P(-0.10, 0.62, 0.0),
)
THRUST_LONG_COCK = pose(THRUST_BACK, pelvis=P(0.02, 0.06, -0.27), chest=T(-66, 8, -4), sword=P(0.33, -0.14, -0.22))
# The trunk leans 36 degrees into the long one: the blade is raised as much in chest space, or it pointed at the
# ground (28 degrees down) with the hand by the belly.
THRUST_LONG_HIT = pose(
    THRUST_HIT, pelvis=P(0.0, 0.40, -0.36), chest=T(40, 36, 2), head=T(8, 10), sword=P(0.08, 0.77, 0.15), blade=P(-0.04, 0.88, 0.47),
    foot_l=P(-0.10, 0.92, 0.0),
)
THRUST_LONG_HOLD = pose(THRUST_LONG_HIT, pelvis=P(0.0, 0.42, -0.39), sword=P(0.08, 0.79, 0.15))
CLIPS["Thrust"] = [(0, GUARD), (5, THRUST_COCK), (8, THRUST_HIT), (11, THRUST_HOLD), (16, THRUST_BACK), (21, STEP_BACK), (26, GUARD)]
CLIPS["Thrust_Long"] = [
    (0, THRUST_BACK), (6, THRUST_LONG_COCK), (10, THRUST_LONG_HIT), (13, THRUST_LONG_HOLD),
    (20, pose(THRUST_LONG_HOLD, pelvis=P(0.0, 0.40, -0.36))), (25, STEP_BACK), (32, GUARD),
]
# frame the blade crosses the target and frame the next cut may start
STRIKE_FRAMES = {
    "Slash_Diagonal": 8, "Slash_Horizontal": 7, "Chop": 12, "Slash_Windup": 13.5, "Heavy_Slash": 30, "Run_Slash": 12, "Smash": 13,
}
THRUST_FRAMES = {"Thrust": 8, "Thrust_Long": 10}
CHAIN_FRAMES = {
    "Slash_Diagonal": 18, "Slash_Horizontal": 17, "Chop": 27, "Heavy_Slash": 46, "Run_Slash": 27, "Smash": 28, "Thrust": 16,
    "Thrust_Long": 20,
}
STEP = [(0.0, CARRY), (0.25, CARRY_BOB), (0.5, CARRY), (0.75, CARRY_BOB), (1.0, CARRY)]
SHIELD_STEP = [(0.0, BLOCK), (0.5, BLOCK_SETTLED), (1.0, BLOCK)]
# Walking and running armed, the sword arm swings as in the plain walk and run, the sword in the fist (the owner:
# "a espada tinha que acompanhar a animação do braço dele correndo normalmente"; Elden Ring and Dark Souls 3 run
# the same way, the blade trailing low behind). The buckler stays by the chest.
# Cuts: their blade turns through the front and over the top (sword_rig.over_the_front).
CUTS = {*STRIKE_FRAMES, "Jump_Chop"}
SWINGING_ARMS = {"Walk_Armed_Loop": ("r",), "Run_Armed_Loop": ("r",), "Sprint_Armed_Loop": ("r",)}
# our clip: (library file in art/animations, its action, arm keys over a cycle of 1.0, speed of the planted foot
# in m/s the cycle is retimed to, or None to keep the library's). The shield walk is paced by the game as the
# walk and the run it stands in for (PlayerController.ANIMATION_SPEED_BY_STANCE: 1.03 and 6.20 m/s).
CARRIED_CLIPS = {
    "Idle_Armed_Loop": ("ual1.glb", "Idle_Loop", [(0.0, REST), (0.5, REST_BREATH), (1.0, REST)], None),
    "Walk_Armed_Loop": ("ual1.glb", "Walk_Loop", STEP, None),
    # W runs on the library jog, the same family as the sprint (the owner: the old run splayed the arms and rocked
    # the trunk side to side next to the sprint he approved)
    "Run_Armed_Loop": ("ual1.glb", "Jog_Fwd_Loop", STEP, None),
    "Sprint_Armed_Loop": ("ual1.glb", "Sprint_Loop", STEP, None),
    # The dodge (Alt) is a forward roll over the shoulder, as in Dark Souls 3 and Elden Ring (studied frame by frame:
    # push off leaning forward, dive onto the shoulder head down, over the back, up through a crouch, ~0.65 s,
    # ~2.5 m); the library roll carries the trunk and legs, the sword and the buckler stay tucked to the body.
    # the blade goes out to the side early: the roll is curled into a ball (build_melee_animations.TUCK_DEGREES) and
    # carried forward the blade met the knees coming up to the chest
    "Roll_Armed": ("ual1.glb", "Roll", [(0.0, CARRY), (0.06, ROLL_TUCK), (0.8, ROLL_TUCK), (1.0, CARRY)], None),
    # the player's death: the library fall, the arms kept to the body and laid by the waist
    "Fall_Armed": ("ual1.glb", "Death01", [(0.0, CARRY), (0.45, CARRY), (0.8, LAID), (1.0, LAID)], None),
    # shield up, the legs walk and run as always (the crouched step read as sneaking: the owner asked why)
    "Block_Walk_Loop": ("ual1.glb", "Walk_Loop", SHIELD_STEP, 1.03),
    "Block_Run_Loop": ("ual1.glb", "Jog_Fwd_Loop", SHIELD_STEP, None),
}
# carried clips whose shield arm is read in the chest turn of a standing pose (sword_rig.bake's `steady`): the
# buckler stays in front of the chest as in the standing block while the legs walk or run (the run's trunk swings
# less, build_melee_animations.STEADY_TRUNK_SHARE)
STEADY_SHIELD = {"Block_Walk_Loop": BLOCK, "Block_Run_Loop": BLOCK}
