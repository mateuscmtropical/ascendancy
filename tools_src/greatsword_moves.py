"""The hero's clips of a great sword carried on the back (WeaponMounts.BACK_WEAPONS): art/animations/greatsword.glb.

A library of its own (`great` in the game), so melee.glb is not baked again for it. Same channels and solver as the
rest (sword_rig.py). Two kinds:

  drawing and sheathing  over the right shoulder, as the colossal swords of Elden Ring: the elbow goes up, the hand
                         takes the hilt behind the shoulder, lifts the blade off the back and brings it over the head
                         to the front; putting it away is the way back. The sword hangs further from the body over a
                         cape and over the buckler (WeaponMounts.back_room), so each clip is baked once per room
                         (ROOMS_CM, the number at the end of its name) with the hand exactly on the hilt there.
  blows off the floor    the hero's own cuts whose point went under the ground with this blade (above_floor)

Usage:
  blender -b --factory-startup -P tools_src/greatsword_moves.py
"""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

import build_melee_animations as melee  # noqa: E402
import sword_moves as moves  # noqa: E402
import sword_rig  # noqa: E402
from sword_holds import freed, named, pose  # noqa: E402
from sword_rig import FREE, SHIELD, P, SwordRig, T  # noqa: E402

OUTPUT_PATH = melee.PROJECT_DIR / "art" / "animations" / "greatsword.glb"
BLADE_LENGTH = 1.415
# the point may scrape the ground in a cut, not go into it
FLOOR_KEYS = ((0, -0.01),)
FLOORED_BY_HAND = ("Slash_Rising", "Heavy_Slash", "Run_Slash", "Jump_Chop")
FLOORED = (
    "Great_Diagonal", "Great_Heavy", "Great_Run_Slash", "Great_Roll_Slash", *FLOORED_BY_HAND,
    *(named(clip, "Free") for clip in FLOORED_BY_HAND),
)

# ---------------------------------------------------------------------------------------------------------------
# Where the sword hangs (features/player/weapon_mounts.gd, in the armature's axes as sword_rig.STOWED)
# ---------------------------------------------------------------------------------------------------------------
BACK_GRIP, BACK_BLADE, BACK_FLAT = Vector((-0.27, 0.15, 0.40)), Vector((0.62, 0.03, -0.78)), Vector((0.0, -1.0, 0.0))
BUCKLER_GRIP = Vector((0.0, 0.122, 0.0))
BACKWARD = Vector((0.0, 1.0, 0.0))
# how far the cape keeps what hangs on the back from the body, and the sword from the buckler under it (cm)
CAPE_CM, BUCKLER_CM = 6, 9
ROOMS_CM = (0, CAPE_CM, BUCKLER_CM, CAPE_CM + BUCKLER_CM)

# ---------------------------------------------------------------------------------------------------------------
# Poses. Numbers of the Claude, the owner did not choose them
# ---------------------------------------------------------------------------------------------------------------
IDLE = moves.IDLE_HIPS
# the hand comes up in front of the shoulder with the elbow leading, the thumb already turning back
ELBOW_UP = pose(
    moves.REACH_HILT, chest=T(4, 16, 4), head=T(8, 16), sword=P(0.26, 0.22, 0.06), blade=P(-0.25, -0.95, 0.10), elbow_r=P(0.8, 0.6, 0.1),
)
# the elbow by the ear, the hand behind the shoulder: the wrist, the aim and the turn of the fist are found by on_hilt.
# The trunk hunches and turns as in the belt draw: squarer, the left hand stopped 7 cm short of the buckler on the back
GRAB = pose(
    moves.GRAB_HILT, head=T(14, 26, 2), sword=P(0.23, -0.02, 0.16), blade=P(-0.62, -0.03, -0.78),
    elbow_r=P(0.15, 0.9, 0.45),
)
# straight up off the back, the blade still hanging behind
LIFTED = pose(
    GRAB, chest=T(-4, 12, 6), head=T(6, 12), sword=P(0.22, 0.04, 0.34), blade=P(-0.35, -0.55, -0.75), elbow_r=P(0.7, 0.7, 0.3),
    shield=moves.PULLED_OUT["shield"], face=moves.PULLED_OUT["face"], elbow_l=moves.PULLED_OUT["elbow_l"],
)
# over the head: the point swings out behind and up
OVERHEAD = pose(
    LIFTED, chest=T(-22, -4, 4), head=T(4, 0), sword=P(0.24, 0.12, 0.40), blade=P(0.20, -0.85, 0.35), elbow_r=P(0.9, 0.4, 0.3),
    shield=moves.TIP_ACROSS["shield"], face=moves.TIP_ACROSS["face"], elbow_l=moves.TIP_ACROSS["elbow_l"],
)
UPRIGHT = pose(OVERHEAD, chest=T(-20, 4, 2), head=T(0, 4), sword=P(0.26, 0.30, 0.20), blade=P(0.12, 0.05, 0.99), elbow_r=P(0.9, 0.0, -0.3))
# the weight of the blade comes down in front and pulls the shoulders with it
FALLING = pose(
    moves.TIP_FORWARD, chest=T(-14, 18), head=T(0, 8), sword=P(0.25, 0.36, -0.20), blade=P(-0.05, 0.85, 0.50), elbow_r=P(0.8, -0.5, -0.4),
)
SETTLE = pose(moves.ARMED_REST, chest=T(-6, 12), sword=moves.ARMED_REST["sword"] + P(0.0, 0.05, -0.02))
# the free hand opens over the shoulder and comes down in front
LET_GO = pose(ELBOW_UP, sword=P(0.25, 0.10, 0.24), elbow_r=P(0.8, 0.8, 0.3), chest=T(-10, 4, 4))
COMING_DOWN = pose(moves.LET_GO, chest=T(-4, 6), sword=P(0.30, 0.28, -0.22), blade=P(-0.2, -0.3, 0.9), elbow_r=P(0.8, -0.2, -0.4))

# putting away, the buckler hand has its own way to the back (sword_moves.BUCKLER_SET_OFF)
LIFTED_BACK = {channel: value for channel, value in LIFTED.items() if channel not in moves.BUCKLER_SET_OFF}

DRAW_GRAB, SHEATHE_GRAB = 11, 20
DRAW = [
    (0, moves.HANDS_DOWN), (3, moves.DRAW_GATHER), (7, ELBOW_UP), (DRAW_GRAB, GRAB), (15, LIFTED), (19, OVERHEAD), (23, UPRIGHT),
    (28, FALLING), (33, SETTLE), (38, moves.ARMED_REST),
]
SHEATHE = [
    (0, moves.ARMED_REST), (3, moves.SHEATHE_GATHER), (8, UPRIGHT), (12, OVERHEAD), (13, moves.BUCKLER_SET_OFF),
    (16, LIFTED_BACK), (SHEATHE_GRAB, GRAB), (23, LET_GO),
    (28, COMING_DOWN), (33, moves.HANDS_SWING), (37, moves.HANDS_DOWN),
]
BOTH, SWORD_ONLY = ("sword", "buckler"), ("sword",)
# clip: (its keys, how it holds the weapons, (grab frame, what changes place, whether it comes to the hand), rooms)
GESTURES = {
    "Draw": (DRAW, SHIELD, (DRAW_GRAB, BOTH, True), ROOMS_CM),
    "Sheathe": (SHEATHE, SHIELD, (SHEATHE_GRAB, BOTH, False), ROOMS_CM),
    "Draw_Free": (freed(DRAW), FREE, (DRAW_GRAB, SWORD_ONLY, True), ROOMS_CM),
    "Sheathe_Free": (freed(SHEATHE), FREE, (SHEATHE_GRAB, SWORD_ONLY, False), ROOMS_CM),
    # changing the grip with the buckler in the hands: the back has at most the cape
    "Sword_Out": (moves.one_armed(DRAW, moves.SHIELD_ARM), SHIELD, (DRAW_GRAB, SWORD_ONLY, True), (0, CAPE_CM)),
    "Sword_Away": (moves.one_armed(SHEATHE[:-1], moves.SHIELD_ARM), SHIELD, (SHEATHE_GRAB, SWORD_ONLY, False), (0, CAPE_CM)),
}
# the hand takes the hilt with the wrist bent toward the flat of the blade, no further than this (degrees); the rest
# of the quarter turn between the fist and the blade lying on the back it makes as it lifts (CarriedWeapons slides it)
WRIST_ROLL = 50.0
# the bend comes and goes over these frames on each side of the grab
ROLL_FRAMES = 4
CLOSING_ROUNDS = 12
CHANNELS = {"sword": ("sword", "blade"), "buckler": ("shield", "face")}


class GreatRig(SwordRig):
    """The hero's rig with the fist turned round the hilt at the grab."""

    roll, roll_frame = 0.0, None

    def solve(self, pose: dict, core: dict | None = None, swinging: tuple = ()) -> dict:
        if self.roll_frame is not None:
            away = abs(self.sample / sword_rig.SUBSTEPS - self.roll_frame) / ROLL_FRAMES
            self.edge_roll["r"] = math.radians(self.roll) * sword_rig.smooth_share(1.0 - away)

        return super().solve(pose, core, swinging)


def has_cape(room_cm: int) -> bool:
    return room_cm in (CAPE_CM, CAPE_CM + BUCKLER_CM)


def hang(room_cm: int) -> None:
    """The weapons on the back with that much room behind it."""
    cape = CAPE_CM if has_cape(room_cm) else 0
    sword_rig.STOWED["sword"] = ("spine_02", BACK_GRIP + BACKWARD * room_cm / 100.0, BACK_BLADE, BACK_FLAT)
    sword_rig.STOWED["buckler"] = ("spine_02", BUCKLER_GRIP + BACKWARD * cape / 100.0, Vector((0.0, 0.0, 1.0)), BACKWARD)


def on_hilt(rig: GreatRig, reaching: dict, hold: str, grab: tuple, is_over_cape: bool) -> dict:
    """The pose with each hand of the grab on the grip of what it takes, where it hangs. Without a cape the buckler is
    where the belt draw's keys already reach it (1 cm): it lies on the clothes, and closing the last of it asks for a
    wrist in the trunk."""
    rig.hold, rig.fold_degrees, rig.roll, rig.roll_frame = hold, sword_rig.WRIST_BEND_DEGREES, 0.0, grab[0]
    found = dict(reaching)

    for _ in range(CLOSING_ROUNDS):
        rig.restart()
        rig.sample = round(grab[0] * sword_rig.SUBSTEPS)
        world = rig.solve(found)
        errors = {weapon: sword_rig.grab_error(rig, world, weapon) for weapon in grab[1]}

        for weapon, error in ((weapon, error) for weapon, error in errors.items() if weapon == "sword" or is_over_cape):
            wrist, aim = CHANNELS[weapon]
            found[wrist] = found[wrist] + error["shift"]
            found[aim] = error["aim"]

        rig.roll = min(max(rig.roll + errors["sword"]["flat"], -WRIST_ROLL), WRIST_ROLL)

    return found


def bake_gesture(rig: GreatRig, name: str, room_cm: int) -> str:
    keys, hold, grab, _ = GESTURES[name]
    hang(room_cm)
    reaching = {channel: value for _, key in keys[: [frame for frame, _ in keys].index(grab[0]) + 1] for channel, value in key.items()}
    taken = on_hilt(rig, reaching, hold, grab, has_cape(room_cm))
    clip = f"{name}_{room_cm}"
    sword_rig.bake(rig, clip, [(frame, taken if frame == grab[0] else key) for frame, key in keys], hold=hold, grab=grab)
    print(f"ROLL {clip}: the fist bent {rig.roll:.0f} deg round the hilt")

    return clip


def bake_floored(rig: GreatRig, name: str) -> str:
    rig.roll_frame, rig.floor_keys = None, FLOOR_KEYS
    pinned = (melee.CHAIN_FRAMES[name],) if name in melee.CHAIN_FRAMES else ()
    sword_rig.bake(rig, name, melee.AUTHORED[name], cut=name in melee.CUT_CLIPS, pinned=pinned, hold=melee.HOLDS.get(name, SHIELD))
    rig.floor_keys = ()

    return name


def bake_all(character, fingers: dict, relaxed: dict) -> list:
    rig = GreatRig(character, fingers, relaxed)
    rig.blade_length = BLADE_LENGTH
    names = [bake_gesture(rig, name, room) for name, gesture in GESTURES.items() for room in gesture[3]]

    return names + [bake_floored(rig, name) for name in FLOORED]


def open_character() -> tuple:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = melee.FRAMES_PER_SECOND
    character = melee.import_armature(melee.RIG_SOURCE)
    library = melee.import_armature(melee.GRIP_SOURCE)
    library.animation_data_create()
    fingers = melee.grip_fingers(character, library)
    relaxed = melee.grip_fingers(character, library, melee.RELAXED_ACTION_BY_SIDE)
    melee.reset_pose(character)
    character.animation_data_create()
    character.animation_data.action = None

    return character, fingers, relaxed


def export(character, names: list) -> None:
    melee.reset_pose(character)

    for action in list(bpy.data.actions):
        if action.name not in names:
            bpy.data.actions.remove(action)

    melee.OUTPUT_PATH = OUTPUT_PATH
    melee.export_clips(character)
    print("WROTE", OUTPUT_PATH)


if __name__ == "__main__":
    body, closed, open_hand = open_character()
    export(body, bake_all(body, closed, open_hand))
