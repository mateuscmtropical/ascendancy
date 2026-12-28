"""The whole body of who shoots the spirit bow: art/animations/bow.glb (`bow` in the game, features/magic/bow_spell.gd).

Trunk, hips and feet are what counts here: while he aims, the game puts both arms on the bow itself, whatever the clip
says (features/magic/bow_pose.gd), and turns the whole body over in the spins and the somersault (BowPose.turn, flip).
The arms written here show when nothing is aimed: the call, the end of a shot, the way out of a turn.

  Bow_Call     both fists drawn to the ribs, the body wound up over them while the light gathers; then it opens, the
               left arm driving the bow out ahead and the right one tearing the string away from it
  Bow_Away     the bow lowered across the body and let go of
  Bow_Low      the first arrow of a chain: sunk over the front leg in a long lunge, side on
  Bow_Turn     the second: out of a full turn onto the front foot, the back leg thrown up behind
  Bow_Leap     the third: shot from the top of a jump, the legs scissored, and caught in a crouch
  Bow_Draw     a held string: wide and low, the weight on the back leg, breathing (looped by the game)
  Bow_Deep     the same from the third level on: down on the back knee, the front leg stretched ahead (looped)
  Bow_Loose    the held arrow gone: the string throws the shoulder back
  Bow_Over     the five of the third level: they throw him over backwards, and he lands in a crouch, a hand down
  Bow_Sky      the last level: he leaps up, hangs with the string drawn, shoots and drops to one knee

Poses are ours, drawn for this. Frames at 30 a second. Numbers of Claude, the owner did not choose them.

Usage:
  blender -b --factory-startup -P tools_src/bow_moves.py [-- --review <folder> [view...] [clip...]]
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
from sword_rig import SHIELD, P, SwordRig, T  # noqa: E402

OUTPUT_PATH = melee.PROJECT_DIR / "art" / "animations" / "bow.glb"
VIEWS = ("behind", "side")

# side on, the left shoulder to the target, the string at the cheek
AIM = pose(
    GUARD, hips=T(-58, 2), chest=T(-78, 2, 2), head=T(-6, 0), pelvis=P(0.0, -0.05, -0.15),
    shield=P(-0.62, 0.10, 0.02), face=P(-0.3, 1.0, 0.1), elbow_l=P(-0.3, -0.4, -0.8),
    sword=P(0.10, 0.17, 0.05), blade=P(-0.2, 0.3, 1.0), elbow_r=P(1.0, -0.3, 0.2),
    foot_l=P(-0.04, 0.36, 0.0), sole_l=T(-8), foot_r=P(0.10, -0.38, 0.0), sole_r=T(-72),
)
# the string has gone: the right arm flies open behind, the chest with it
OPEN = dict(sword=P(0.62, -0.06, 0.08), elbow_r=P(0.6, -0.7, -0.4))
HOME = pose(
    GUARD, hips=T(-34, 4), chest=T(-34, 10), pelvis=P(0.0, -0.03, -0.12), shield=P(-0.42, 0.14, -0.36), elbow_l=P(-0.9, -0.6, -0.3),
    sword=P(0.26, 0.10, -0.42), foot_l=P(-0.08, 0.24, 0.0), foot_r=P(0.14, -0.26, 0.0), sole_r=T(-46),
)

WOUND = pose(
    GUARD, hips=T(16, 14), chest=T(34, 36, 4), head=T(8, -10), pelvis=P(-0.02, -0.06, -0.30), shield=P(-0.07, 0.24, -0.26),
    face=P(-0.8, 0.6, 0.0), elbow_l=P(-1.0, -0.2, -0.3), sword=P(0.07, 0.25, -0.22), blade=P(0.0, 0.5, 0.9), elbow_r=P(1.0, -0.2, -0.3),
    foot_l=P(-0.10, 0.20, 0.0), foot_r=P(0.16, -0.26, 0.0),
)
WOUND_TIGHT = pose(WOUND, chest=T(42, 42, 5), hips=T(20, 17), pelvis=P(-0.02, -0.08, -0.36), head=T(4, -16))
THROWN = pose(
    AIM, pelvis=P(0.0, 0.12, -0.20), chest=T(-84, -8, 4), hips=T(-60, -2), head=T(-4, 8), shield=P(-0.66, 0.08, 0.16),
    foot_l=P(-0.05, 0.52, 0.0), sole_l=T(-6), sole_r=T(-68, 16), **OPEN,
)
CALL = [
    (0, HOME), (6, WOUND), (15, WOUND_TIGHT), (19, THROWN), (22, pose(THROWN, chest=T(-92, -12, 5), pelvis=P(0.0, 0.14, -0.23))),
    (29, pose(THROWN, chest=T(-86, -6, 4))), (40, HOME),
]
AWAY = [
    (0, HOME), (5, pose(HOME, chest=T(6, 14), hips=T(-20, 5), shield=P(-0.18, 0.40, -0.18), sword=P(0.16, 0.36, -0.22))),
    (10, pose(HOME, chest=T(-44, 2), head=T(6, 4), shield=P(-0.56, 0.16, -0.12), sword=P(0.52, 0.08, -0.22))), (20, HOME),
]

LUNGE = pose(
    AIM, pelvis=P(0.0, 0.20, -0.42), hips=T(-64, 6), chest=T(-82, 6, 6), foot_l=P(-0.02, 0.70, 0.0), sole_l=T(-4),
    foot_r=P(0.12, -0.50, 0.0), sole_r=T(-70, 14),
)
LOW = [
    (0, pose(AIM, pelvis=P(0.0, -0.10, -0.20))), (5, LUNGE), (8, pose(LUNGE, chest=T(-94, -6, 8), pelvis=P(0.0, 0.17, -0.46), **OPEN)),
    (14, pose(LUNGE, chest=T(-88, 0, 6), pelvis=P(0.0, 0.18, -0.44), **OPEN)), (25, HOME),
]
# on the ball of the front foot, the trunk leaning into the shot and the other leg thrown up behind
KICK = pose(
    AIM, pelvis=P(0.0, 0.22, -0.03), hips=T(-48, 24), chest=T(-76, 16, 10), head=T(-4, -4), foot_l=P(-0.02, 0.24, 0.0),
    sole_l=T(-6, 16), foot_r=P(0.06, -0.62, 0.62), sole_r=T(-40, 62),
)
TURN = [
    (0, pose(AIM, pelvis=P(0.0, 0.0, -0.24), chest=T(-30, 16), shield=P(-0.24, 0.36, -0.10), sword=P(0.18, 0.34, -0.12))),
    (5, pose(KICK, pelvis=P(0.0, 0.10, -0.12), foot_r=P(0.10, -0.24, 0.22), sole_r=T(-50, 40), shield=P(-0.40, 0.30, 0.0), sword=P(0.22, 0.30, 0.0))),
    (9, KICK), (12, pose(KICK, chest=T(-90, 6, 12), foot_r=P(0.08, -0.70, 0.74), **OPEN)),
    (17, pose(KICK, chest=T(-84, 8, 10), pelvis=P(0.0, 0.16, -0.10), foot_r=P(0.10, -0.60, 0.36), sole_r=T(-50, 44), **OPEN)), (28, HOME),
]
CROUCH = pose(AIM, pelvis=P(0.0, -0.06, -0.44), hips=T(-40, 24), chest=T(-44, 34), head=T(0, -16), shield=P(-0.36, 0.30, -0.20), sword=P(0.20, 0.34, -0.28))
AIR = pose(
    AIM, pelvis=P(0.0, 0.10, 0.62), hips=T(-54, 6), chest=T(-80, 4, 8), foot_l=P(-0.03, 0.56, 0.98), sole_l=T(-6, -14),
    foot_r=P(0.08, -0.62, 0.60), sole_r=T(-52, 58),
)
LANDED = pose(
    CROUCH, pelvis=P(0.0, 0.06, -0.50), chest=T(-66, 22, 6), hips=T(-50, 18), foot_l=P(-0.04, 0.46, 0.0), foot_r=P(0.14, -0.40, 0.0), sole_r=T(-64, 24),
    shield=P(-0.52, 0.18, -0.16), sword=P(0.50, 0.02, -0.06),
)
LEAP = [
    (0, CROUCH), (4, pose(AIR, pelvis=P(0.0, 0.02, 0.30), foot_l=P(-0.05, 0.26, 0.34), foot_r=P(0.10, -0.38, 0.12), sole_r=T(-56, 50))),
    (9, AIR), (12, pose(AIR, pelvis=P(0.0, 0.08, 0.60), chest=T(-92, -8, 10), foot_r=P(0.08, -0.70, 0.70), **OPEN)),
    (19, LANDED), (31, HOME),
]

DRAWN = pose(
    AIM, pelvis=P(0.0, -0.14, -0.27), hips=T(-62, -2), chest=T(-84, -4, -2), foot_l=P(-0.03, 0.48, 0.0), foot_r=P(0.12, -0.46, 0.0), sole_r=T(-76),
)
DRAW = [(0, DRAWN), (14, pose(DRAWN, pelvis=P(0.0, -0.155, -0.295), chest=T(-86, -5, -2))), (28, DRAWN)]
KNEEL = pose(
    AIM, pelvis=P(0.0, -0.22, -0.52), hips=T(-60, 0), chest=T(-84, -6, -4), head=T(-4, 2), foot_l=P(-0.02, 0.62, 0.0), sole_l=T(-6, -4),
    foot_r=P(0.10, -0.46, 0.0), sole_r=T(-62, 46),
)
DEEP = [(0, KNEEL), (12, pose(KNEEL, pelvis=P(0.0, -0.235, -0.54), chest=T(-86, -8, -4))), (24, KNEEL)]
LOOSE = [
    (0, DRAWN), (2.5, pose(DRAWN, chest=T(-104, -16, 2), hips=T(-70, -4), pelvis=P(0.0, -0.24, -0.30), head=T(-10, 6), foot_r=P(0.13, -0.60, 0.0), **OPEN)),
    (9, pose(DRAWN, chest=T(-98, -10, 2), pelvis=P(0.0, -0.22, -0.30), foot_r=P(0.13, -0.60, 0.0), **OPEN)), (22, HOME),
]
# the somersault: the game turns him over backwards round the hips between the third frame and the landing
TUCK = pose(
    AIM, pelvis=P(0.0, -0.40, 0.78), hips=T(-30, 26), chest=T(-46, 44), head=T(0, 10), foot_l=P(-0.06, 0.06, 1.02), sole_l=T(0, 20),
    foot_r=P(0.08, -0.16, 0.98), sole_r=T(-20, 30), shield=P(-0.56, 0.12, 0.10), sword=P(0.52, 0.10, 0.0),
)
CAUGHT = pose(
    LANDED, pelvis=P(0.0, -0.44, -0.58), hips=T(-44, 30), chest=T(-50, 44, 4), head=T(-6, -30), foot_l=P(-0.10, 0.02, 0.0), foot_r=P(0.20, -0.86, 0.0),
    sole_r=T(-50, 40), shield=P(-0.54, 0.14, 0.04), sword=P(0.20, 0.36, -0.50), elbow_r=P(1.0, -0.2, 0.2),
)
OVER = [
    (0, KNEEL), (2, pose(KNEEL, chest=T(-100, -22, 0), pelvis=P(0.0, -0.30, -0.40), **OPEN)),
    (6, pose(TUCK, pelvis=P(0.0, -0.34, 0.50), foot_l=P(-0.04, 0.30, 0.56), foot_r=P(0.10, -0.20, 0.44))), (11, TUCK),
    (18, CAUGHT), (24, pose(CAUGHT, pelvis=P(0.0, -0.42, -0.54))), (38, HOME),
]
HANG = pose(
    AIR, pelvis=P(0.0, 0.04, 1.30), hips=T(-58, 10), chest=T(-82, 12, 8), foot_l=P(-0.02, 0.34, 1.62), sole_l=T(-6, 10),
    foot_r=P(0.08, -0.50, 1.26), sole_r=T(-50, 60),
)
KNELT = pose(
    CAUGHT, pelvis=P(0.0, 0.0, -0.60), foot_l=P(-0.06, 0.40, 0.0), foot_r=P(0.12, -0.44, 0.0), sole_r=T(-50, 48), chest=T(-46, 36, 4), hips=T(-40, 20),
)
SKY = [
    (0, KNEEL), (3, pose(KNEEL, pelvis=P(0.0, -0.10, -0.58), chest=T(-70, 14))),
    (8, pose(HANG, pelvis=P(0.0, 0.0, 0.86), foot_l=P(-0.04, 0.16, 0.74), foot_r=P(0.10, -0.30, 0.60))), (13, HANG),
    (16, pose(HANG, pelvis=P(0.0, -0.06, 1.34), chest=T(-98, -4, 10), foot_r=P(0.08, -0.58, 1.40), **OPEN)),
    (21, pose(HANG, pelvis=P(0.0, -0.04, 1.10), chest=T(-90, 0, 8), foot_l=P(-0.03, 0.30, 1.20), foot_r=P(0.10, -0.40, 0.90), **OPEN)),
    (28, KNELT), (34, pose(KNELT, pelvis=P(0.0, 0.0, -0.56))), (50, HOME),
]
CLIPS = {
    "Bow_Call": CALL, "Bow_Away": AWAY, "Bow_Low": LOW, "Bow_Turn": TURN, "Bow_Leap": LEAP, "Bow_Draw": DRAW, "Bow_Deep": DEEP,
    "Bow_Loose": LOOSE, "Bow_Over": OVER, "Bow_Sky": SKY,
}


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    body, closed, open_hand = greatsword_moves.open_character()
    asked = [name for name in arguments[2:] if name in CLIPS] or list(CLIPS)
    rig = SwordRig(body, closed, open_hand)

    for name in asked:
        sword_rig.bake(rig, name, CLIPS[name], hold=SHIELD)

    if "--review" in arguments:
        views = [name for name in arguments[2:] if name in sword_review.VIEWS] or list(VIEWS)
        frames = {name: [frame for frame, _pose in CLIPS[name]] for name in asked}
        melee.reset_pose(body)
        sword_review.render(body, frames, arguments[1], hides=lambda _clip, _frame, _weapon: True, views=views)
        sys.exit(0)

    greatsword_moves.OUTPUT_PATH = OUTPUT_PATH
    greatsword_moves.export(body, asked)
