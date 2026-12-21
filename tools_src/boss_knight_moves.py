"""The clips of the forsworn knight (features/floor/knight_model.tscn): art/animations/boss_knight.glb.

His own blows, not the bandit's made faster: a great sword carried on the shoulder, long wind-ups held at the top
and a body that the blade drags along. Same channels and solver as the hero's two-handed clips (sword_rig.py), from
the key poses of sword_holds.py and heavy_holds.py; what is new is the timing and the poses of the kneeling wait,
the salute of the second phase, the spin, the broken posture and the death on his knees.

The first phase fights with two daggers: those clips are in knight_dagger_moves.py, baked here with the rest.

The strike of each blow falls on the frame of features/floor/boss_catalog.gd (seconds x 30);
tests/unit/test_boss_knight.gd holds the lengths together. Numbers of the Claude, the owner did not choose them.

Usage:
  blender -b --factory-startup -P tools_src/boss_knight_moves.py [-- --review <folder> [clip...]]
"""

import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

import build_melee_animations as melee  # noqa: E402
import knight_dagger_moves as daggers  # noqa: E402
import sword_review  # noqa: E402
import sword_rig  # noqa: E402
from heavy_holds import (  # noqa: E402
    CHARGED_HIT, CHARGED_HOLD, CHARGED_HOLD_END, CHARGED_THROUGH, GUARD_HEAVY, HEAVY1_COCK, HEAVY1_HIT, HEAVY1_HOLD,
    HEAVY1_HOLD_END, HEAVY1_THROUGH, HEAVY2_COCK, HEAVY2_HIT, HEAVY2_HOLD, HEAVY2_HOLD_END, HEAVY2_THROUGH,
    HEAVY_RECOVER, RAISE_TO_SHOULDER,
)
from sword_holds import (  # noqa: E402
    ARMS_BACK_2H, CUT1_LEAD, ELBOWS_DOWN, FEET_BACK, FEET_HOME, GREAT3_LAG, GREAT3_RISING, GREAT3_TOP,
    GREAT_HEAVY_RECOVER, GREAT_HEAVY_TOP, GUARD_2H, PLUNGE_TUCK_2H, PLUNGE_UP_2H, THRUST_2H_LONG_COCK,
    THRUST_2H_LONG_HIT, THRUST_2H_LONG_HOLD, THRUST_2H_ROUND, pose,
)
from sword_rig import DUAL, P, T, TWO_HANDS  # noqa: E402

OUTPUT_PATH = melee.PROJECT_DIR / "art" / "animations" / "boss_knight.glb"
WEAPON = "espada_renegada"

# ---------------------------------------------------------------------------------------------------------------
# Poses of his own
# ---------------------------------------------------------------------------------------------------------------
# On one knee, the blade laid out ahead with its point on the ground, the head bowed.
KNEEL = pose(
    GUARD_2H, pelvis=P(0.0, -0.10, -0.46), hips=T(-8, 10), chest=T(-4, 26), head=T(0, 30),
    sword=P(0.04, 0.44, -0.20), blade=P(0.02, 0.86, -0.12),
    foot_l=P(-0.11, 0.36, 0.0), sole_l=T(6), foot_r=P(0.15, -0.40, 0.0), sole_r=T(-12, 62), **ELBOWS_DOWN,
)
KNEEL_BREATH = pose(KNEEL, chest=T(-4, 28), head=T(0, 32), pelvis=P(0.0, -0.10, -0.465))
KNEEL_LOOK = pose(KNEEL, chest=T(-4, 14), head=T(0, -8))
# getting up: the weight goes over the front foot, the blade still low
PUSH_UP = pose(KNEEL, pelvis=P(0.0, 0.12, -0.26), hips=T(-10, 22), chest=T(-8, 30), head=T(0, -4), sole_r=T(-20, 45))
# the blade swung round low to the right before it climbs to the shoulder
SWEEP_LOW = pose(
    GUARD_2H, hips=T(-30, 8), chest=T(-48, 12), head=T(14, 0), sword=P(0.22, 0.34, -0.20), blade=P(0.55, 0.60, 0.20),
    **ELBOWS_DOWN,
)
# the wind-up of the cross cuts goes further than the hero's: the back is shown to whoever stands in front
DEEP_COCK = pose(HEAVY1_COCK, pelvis=P(0.06, -0.18, -0.18), hips=T(-62, 2), chest=T(-112, -4, -8), head=T(-6, 4))
DEEP_COCK2 = pose(HEAVY2_COCK, hips=T(44, 10), chest=T(100, 24, 8), head=T(10, 4))
# the held overhead: still climbing while it waits, the head fixed on the prey
TOWER = pose(GREAT_HEAVY_TOP, pelvis=P(0.0, -0.04, -0.06), chest=T(-20, -30), head=T(0, 14))
# dug into the ground after it, pulling at the hilt
STUCK = pose(CHARGED_HOLD, pelvis=P(0.0, 0.40, -0.44), chest=T(4, 30), head=T(0, -6))
TUG = pose(STUCK, pelvis=P(0.0, 0.32, -0.40), chest=T(0, 20))
# the spin: wound low to the right, then the blade flung level with the arms long; the turn itself is the model's
SPIN_COCK = pose(
    HEAVY1_COCK, pelvis=P(0.05, -0.08, -0.30), hips=T(-44, 10), chest=T(-92, 16, -4), head=T(-4, 2),
    sword=P(0.28, 0.20, -0.14), blade=P(0.55, -0.70, 0.05), elbow_r=P(1.0, -0.4, -0.3),
)
SPIN_OUT = pose(
    HEAVY1_HIT, pelvis=P(0.0, 0.02, -0.28), hips=T(-6, 10), chest=T(6, 14), head=T(10, 2),
    sword=P(0.10, 0.48, -0.12), blade=P(0.25, 0.95, -0.02), foot_l=P(-0.16, 0.30, 0.0), foot_r=P(0.20, -0.26, 0.0), sole_r=T(-30, 20),
)
SPIN_END = pose(SPIN_OUT, hips=T(20, 14), chest=T(40, 20), sword=P(0.02, 0.44, -0.18), blade=P(-0.70, 0.65, -0.10))
# gathered before the leap
CROUCH = pose(
    GUARD_HEAVY, pelvis=P(0.0, -0.10, -0.40), hips=T(-20, 24), chest=T(-18, 34), head=T(0, -14), sole_r=T(-30, 45),
)
# the oath: the blade upright before the face, the head bowed to it, then both arms as high as they go
SALUTE = pose(
    GUARD_2H, pelvis=P(0.0, 0.0, -0.05), hips=T(-6, 0), chest=T(-4, 4), head=T(0, 22),
    sword=P(0.02, 0.36, 0.00), blade=P(0.0, 0.06, 1.0), foot_l=P(-0.06, 0.10, 0.0), foot_r=P(0.08, -0.08, 0.0), sole_r=T(-20), **ELBOWS_DOWN,
)
SALUTE_HIGH = pose(GREAT3_TOP, pelvis=P(0.0, 0.0, -0.02), chest=T(-6, -22), head=T(0, -22), blade=P(0.0, -0.10, 1.0))
# struck out of his posture: thrown back, then down on the knee, leaning on the hilt
REEL = pose(
    GUARD_2H, pelvis=P(0.05, -0.26, -0.14), hips=T(-34, -14), chest=T(-50, -26, -10), head=T(-10, -22, -6),
    sword=P(0.18, 0.28, -0.20), blade=P(0.45, 0.50, 0.72), foot_r=P(0.20, -0.52, 0.0), sole_r=T(-40, 10), **ELBOWS_DOWN,
)
SLUMP = pose(KNEEL, pelvis=P(0.03, -0.16, -0.48), chest=T(-18, 36, -6), head=T(-8, 34))
SLUMP_BREATH = pose(SLUMP, chest=T(-16, 28, -5), head=T(-6, 20))
# dead on both knees, folded over the hilt
BOTH_KNEES = pose(
    KNEEL, pelvis=P(0.0, -0.16, -0.50), hips=T(0, 4), chest=T(0, 22), head=T(0, 26),
    foot_l=P(-0.10, -0.34, 0.0), sole_l=T(6, 70), foot_r=P(0.10, -0.36, 0.0), sole_r=T(-6, 70),
)
FOLDED = pose(BOTH_KNEES, hips=T(0, 22), chest=T(4, 56, 4), head=T(0, 46), sword=P(0.05, 0.36, -0.28))

# ---------------------------------------------------------------------------------------------------------------
# The clips, named after the moves of boss_catalog.gd
# ---------------------------------------------------------------------------------------------------------------
CUT1 = [(22.5, HEAVY1_HIT), (25.5, HEAVY1_THROUGH), (29.0, HEAVY1_HOLD)]
CLIPS = {
    "Waiting_Loop": [(0, KNEEL), (55, KNEEL_BREATH), (110, KNEEL)],
    "Rise": [
        (0, KNEEL), (14, KNEEL_LOOK), (24, KNEEL_LOOK), (38, PUSH_UP), (50, SWEEP_LOW), (62, RAISE_TO_SHOULDER), (72, GUARD_HEAVY),
    ],
    # 0.75 s and 1.45 s
    "cross_cuts": [
        (0, GUARD_HEAVY), (13, DEEP_COCK), (19.5, pose(DEEP_COCK, chest=T(-118, -4, -8))), (21, CUT1_LEAD), *CUT1,
        (38, DEEP_COCK2), (41, {"hips": T(20, 10)}), (42, {"blade": P(-0.8, -0.15, 0.6)}), (43.5, HEAVY2_HIT), (47, HEAVY2_THROUGH),
        (51, HEAVY2_HOLD), (60, HEAVY2_HOLD_END), (66, FEET_BACK), (71, RAISE_TO_SHOULDER), (73, FEET_HOME), (77, GUARD_HEAVY),
    ],
    # 1.25 s
    "held_overhead": [
        (0, GUARD_HEAVY), (9, GREAT3_RISING), (16, GREAT3_TOP), (34, TOWER), (36, GREAT3_LAG), (37.5, CHARGED_HIT),
        (40, CHARGED_THROUGH), (44, CHARGED_HOLD), (52, STUCK), (60, TUG), (64, STUCK), (71, CHARGED_HOLD_END),
        (77, GREAT_HEAVY_RECOVER), (81, RAISE_TO_SHOULDER), (83, FEET_HOME), (86, GUARD_HEAVY),
    ],
    # 0.85 s
    "lunging_thrust": [
        (0, GUARD_HEAVY), (7, SWEEP_LOW), (12, THRUST_2H_ROUND), (18, THRUST_2H_LONG_COCK),
        (23, pose(THRUST_2H_LONG_COCK, sword=P(0.28, -0.14, -0.20), **ARMS_BACK_2H)), (25.5, THRUST_2H_LONG_HIT),
        (30, THRUST_2H_LONG_HOLD), (42, THRUST_2H_LONG_HOLD), (48, HEAVY_RECOVER), (53, RAISE_TO_SHOULDER), (58, GUARD_HEAVY),
    ],
    # 0.8 s; the model turns right round between 0.6 and 1.0 s (KnightModel.spin)
    "wide_spin": [
        (0, GUARD_HEAVY), (12, SPIN_COCK), (18, pose(SPIN_COCK, chest=T(-98, 16, -4))), (21, SPIN_OUT), (30, SPIN_OUT), (35, SPIN_END),
        (44, SPIN_END), (50, HEAVY_RECOVER), (55, RAISE_TO_SHOULDER), (60, GUARD_HEAVY),
    ],
    # 0.75, 1.35 and 2.3 s: the last one late
    "broken_vow": [
        (0, GUARD_HEAVY), (13, DEEP_COCK), (19.5, pose(DEEP_COCK, chest=T(-118, -4, -8))), (21, CUT1_LEAD), *CUT1,
        (35, DEEP_COCK2), (38, {"hips": T(20, 10)}), (39, {"blade": P(-0.8, -0.15, 0.6)}), (40.5, HEAVY2_HIT), (44, HEAVY2_THROUGH),
        (47, HEAVY2_HOLD), (53, GREAT3_RISING), (58, GREAT3_TOP), (66, TOWER), (67.5, GREAT3_LAG), (69, CHARGED_HIT),
        (72, CHARGED_THROUGH), (76, CHARGED_HOLD), (84, STUCK), (91, CHARGED_HOLD_END), (97, GREAT_HEAVY_RECOVER),
        (101, RAISE_TO_SHOULDER), (103, FEET_HOME), (106, GUARD_HEAVY),
    ],
    # 1.1 s, in the air from 0.55 s
    "falling_judgement": [
        (0, GUARD_HEAVY), (9, CROUCH), (15, pose(CROUCH, pelvis=P(0.0, -0.12, -0.44))), (19, PLUNGE_UP_2H), (25, PLUNGE_TUCK_2H),
        (30, PLUNGE_UP_2H), (33, CHARGED_HIT), (36, CHARGED_THROUGH), (40, CHARGED_HOLD), (50, STUCK), (57, CHARGED_HOLD_END),
        (63, GREAT_HEAVY_RECOVER), (67, RAISE_TO_SHOULDER), (69, FEET_HOME), (72, GUARD_HEAVY),
    ],
    # the burst at 1.5 s
    "Vow": [
        (0, GUARD_HEAVY), (8, REEL), (18, SALUTE), (30, SALUTE), (39, SALUTE_HIGH), (43, SALUTE_HIGH), (45, CHARGED_HIT),
        (48, CHARGED_THROUGH), (60, STUCK), (67, CHARGED_HOLD_END), (71, GREAT_HEAVY_RECOVER), (74, RAISE_TO_SHOULDER), (76, FEET_HOME), (78, GUARD_HEAVY),
    ],
    "Broken": [
        (0, GUARD_HEAVY), (4, REEL), (9, REEL), (17, SLUMP), (30, SLUMP_BREATH), (42, SLUMP), (52, KNEEL_LOOK), (60, PUSH_UP),
        (66, SWEEP_LOW), (72, GUARD_HEAVY),
    ],
    "Death": [
        (0, GUARD_HEAVY), (5, REEL), (14, REEL), (28, KNEEL_LOOK), (42, BOTH_KNEES), (54, BOTH_KNEES), (72, FOLDED), (84, FOLDED),
    ],
}
CUTS = {"cross_cuts", "held_overhead", "broken_vow", "falling_judgement"}


def bake(character, library, fingers: dict) -> None:
    rig = sword_rig.SwordRig(character, fingers)

    for name, keys in daggers.CLIPS.items():
        sword_rig.bake(rig, name, keys, cut=name in daggers.CUTS, hold=DUAL)

    for name, (step, arms) in daggers.CARRIED.items():
        frames = melee.library_frames(character, {melee.GRIP_SOURCE.name: library}, melee.GRIP_SOURCE.name, step)
        reshape = melee.RESHAPE_BY_ACTION.get(step)
        frames = [reshape(character, frame) for frame in frames] if reshape else frames
        sword_rig.bake(rig, name, [(0, arms), (len(frames) - 1, arms)], frames, hold=DUAL)

    for name, keys in CLIPS.items():
        sword_rig.bake(rig, name, keys, cut=name in CUTS, hold=TWO_HANDS)


def hold_his_weapons() -> None:
    """The working sheets with his weapons in the hands, not the hero's."""
    _, basis, offset = sword_review.HELD["espada_curta"]
    mirrored = Matrix(((0.0, 0.0, -1.0), (-1.0, 0.0, 0.0), (0.0, 1.0, 0.0)))
    sword_review.HELD.clear()
    sword_review.HELD[WEAPON] = ("hand_r", basis, offset)
    sword_review.HELD[daggers.WEAPON] = ("hand_r", basis, offset)
    sword_review.HELD[daggers.WEAPON + ":off"] = ("hand_l", mirrored, Vector((-offset.x, offset.y, offset.z)))


def is_put_away(clip: str, frame: float, weapon: str) -> bool:
    """Whether the weapon is out of the hands then: each clip has its own, and the change of weapon has both."""
    if clip == daggers.DRAW_CLIP:
        return frame < daggers.SWORD_OUT if weapon == WEAPON else frame > daggers.DAGGERS_AWAY

    return (weapon == WEAPON) == (clip in daggers.CLIPS or clip in daggers.CARRIED)


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = melee.FRAMES_PER_SECOND
    character = melee.import_armature(melee.RIG_SOURCE)
    library = melee.import_armature(melee.GRIP_SOURCE)
    library.animation_data_create()
    finger_grip = melee.grip_fingers(character, library)
    melee.reset_pose(character)
    character.animation_data_create()
    character.animation_data.action = None
    bake(character, library, finger_grip)
    melee.reset_pose(character)

    if "--review" in arguments:
        at = arguments.index("--review")
        names = arguments[at + 2 :] or list(CLIPS)
        body = melee.import_armature(melee.PROJECT_DIR / "art" / "bosses" / "forsworn_knight.glb")
        body.animation_data_create()
        lasts = {name: int(bpy.data.actions[name].frame_range[1]) for name in names}
        hold_his_weapons()
        frames = {name: [round(last * tile / 11) for tile in range(12)] for name, last in lasts.items()}
        sword_review.render(body, frames, arguments[at + 1], hides=is_put_away)
        sys.exit(0)

    for action in list(bpy.data.actions):
        if action.name not in (*CLIPS, *daggers.CLIPS, *daggers.CARRIED):
            bpy.data.actions.remove(action)

    melee.OUTPUT_PATH = OUTPUT_PATH
    melee.export_clips(character)
    print("WROTE", OUTPUT_PATH)
