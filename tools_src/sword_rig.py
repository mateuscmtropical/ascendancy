"""Pose solver of the sword-and-buckler clips (tools_src/sword_moves.py, baked by build_melee_animations.py).

A pose is written in body terms, every channel a Vector:
  pelvis            offset of the hips from the rest pose (P(right, forward, up), metres)
  hips, chest, head turn in the world (T(yaw to the left, lean forward, lean to the left), degrees)
  sword, shield     wrist of the sword hand and of the buckler hand, in chest space (P(...) from the middle of the
                    shoulder line, turning with the chest): the buckler stays at the chest whatever the trunk does
                    and the trunk's turn carries the blade around
  blade, face       where the blade points and where the buckler's face looks, in chest space
  elbow_r, elbow_l  where each elbow points, in chest space
  foot_l, foot_r    offset of the ball of each foot from the rest pose, in the world
  sole_l, sole_r    T(toes to the left, heel lifted about the ball, 0)
Arms and legs are solved with two-bone IK; the hand is turned so the weapon points where the pose says
(WeaponHands.MAIN_GRIP_BASIS: the blade is the hand bone's +Z, the buckler's face its -X), the wrist bending no
further than WRIST_BEND_DEGREES. Channels are interpolated with a cubic that never overshoots a key (a held pose
stays held). A clip may take the trunk and the legs from the frames of a library clip (`core`) and solve only
the arms on top: the armed walk and run.

DUAL is a blade in each hand: `shield` is the left wrist, `face` where the left blade points, and the left arm cuts by
the same rules as the right one (how far the blade folds, the forearm's twist, the edge that leads).

A clip is baked in one of three holds (`hold` of bake): SHIELD as above; FREE, sword alone, where the left hand is
empty (relaxed fingers; its arm comes from the keys of sword_moves.freed or from the library clip); TWO_HANDS,
where the `shield` and `face` channels are not used: the left hand takes the hilt HILT_SPACING below the sword
hand, wherever the solved sword hand put it, so both hands stay on the hilt through a whole swing (the bake prints
how far the left hand was left from the hilt, `GRIP`).

On top of the keys, the authored clips follow the animation principles (docs/review/disney_referencias.md), and
every key still lands on its frame (the strike, the chain frame, the guard at the end):
  overlap       the hips and the chest start a move a little before the arm (LEAD_FRAMES) and the head trails it,
                so the body unwinds from the ground up to the sword tip instead of turning as one block
  arcs          the wrists swing round their shoulder between keys (ARC_PIVOTS), not along a straight chord
  follow-through a channel that arrives fast and then slows carries on past the key and springs back
                (follow_through: a damped swing that is zero on every key)
  spacing       every clip is sampled SUBSTEPS times per frame (60 keys a second), so a two-frame cut is drawn
                through its arc instead of jumping from chord to chord
"""

import math

import bpy
from mathutils import Matrix, Quaternion, Vector

from body_clearance import HEAD_AND_THIGHS, Trunk
from build_combat_animations import LIMBS, SIDES, SPINE, Rig, bend_point, settle_offset, stops, turn

FRAMES_PER_SECOND = 30
# samples per key frame of the authored clips (the file is exported at FRAMES_PER_SECOND * SUBSTEPS)
SUBSTEPS = 2
SETTLE_SAMPLES = 16
# share of the library idle's finger curl the empty hand keeps (1 is the idle's own, 0 a flat hand): at 0.5 it still read
# as a fist from the game camera (comparison A19). Number of Claude, the owner did not choose it.
RELAXED_CURL = 0.2
# Frames (at 30 a second) each channel runs ahead of the keys (negative: behind). The weapon hands keep 0, so the
# blade crosses the target on the strike frame.
LEAD_FRAMES = {"pelvis": 1.0, "hips": 1.0, "chest": 0.5, "head": -1.0, "elbow_r": -0.5, "elbow_l": -0.5}
# the lead grows in over these frames from the clip's first frame and fades out before its last: both stay exact
LEAD_RAMP_FRAMES = 3.0
# Share of the arrival speed a channel carries past a key where it slows down (follow-through).
SETTLE_SHARE = {
    "sword": 0.35, "blade": 0.45, "shield": 0.25, "face": 0.3, "head": 0.4, "chest": 0.25,
    "elbow_r": 0.3, "elbow_l": 0.3, "pelvis": 0.2, "hips": 0.2,
}
SETTLE_PERIOD_FRAMES = 6.0
SETTLE_DECAY_FRAMES = 2.5
# where each wrist swings round, in chest space (about the shoulder)
ARC_PIVOTS = {"sword": Vector((-0.17, 0.0, 0.0)), "shield": Vector((0.17, 0.0, 0.0))}
# share of the way from the hips' turn to the chest's that each spine bone takes
SPINE_SHARES = (0.3, 0.65, 1.0)
WRIST_BEND_DEGREES = 60.0
# In a cut the blade never folds back toward the elbow further than this past the square of the forearm (a fist
# cannot: the cuts keyed that way showed the sword upside down in the hand, as a dagger held point down). The elbow
# swings round the shoulder-wrist line, up to ELBOW_SWING_DEGREES, to give the blade the direction the key asks;
# what is left the wrist limit takes.
CUT_FOLD_DEGREES = 18.0
ELBOW_SWING_DEGREES = 90
ELBOW_HOME_DEGREES = 6.0
# the most the elbow turns from one sample to the next
ELBOW_STEP_DEGREES = 8
# In a cut the blade turns round the forearm (the forearm's own twist) no faster than this a sample: a blade that
# sweeps across the forearm's line goes round the wrist's limit instead of jumping to its other side.
FOREARM_TWIST_DEGREES = 45.0
# Channels that are directions, not places (the blade, the buckler's face): they turn on the sphere between keys,
# never through a short vector, which flips the sword in the hand within a frame.
# A cut leads with its edge: while the blade is at its fastest across itself the sword hand turns round the hilt
# (no further than EDGE_TURN_DEGREES) until the edge of the weapon (the hand's +Y: the knuckles, the head of the
# axe) points where the blade is going. The blade's travel is read EDGE_SAMPLE up the blade, on the samples at
# least EDGE_FAST_SHARE as fast as the fastest one (edge_rolls); the hand eases into the turn over EDGE_EASE_IN
# samples before them. The forearm takes EDGE_FOREARM_SHARE of what that turns the hand
# round the forearm's own line (the rig has no twist bones: all of it at the wrist would wring the glove).
EDGE_SAMPLE = 0.45
EDGE_FAST_SHARE = 0.5
EDGE_TURN_DEGREES = 120.0
EDGE_SMOOTH = 1
EDGE_EASE_IN = 10
EDGE_FOREARM_SHARE = 0.5
# Two blades: the one that goes slower than this share of the other is only held, its edge leads nowhere.
EDGE_STRIKING_SHARE = 0.5
# Going round the hilt moves the wrist, and with it the forearm's line: that may not fold the blade back toward the
# elbow further than this past the square of the forearm, or than the cut already had it.
EDGE_FOLD_DEGREES = 18.0
# No hand inside the trunk (body_clearance): the ball round the wrist and round what else that arm brings along (the
# pommel, or the other hand on the hilt or on the rim) that must clear the skin (m). The wrist's target is moved out
# before the arm is solved, in a fixed number of steps, so the same keys always give the same smooth path.
HAND_CLEAR, POMMEL_CLEAR = 0.06, 0.03
# The arm that follows the other onto the hilt (or the rim) brings its shoulder forward round the collarbone, as a
# reaching arm does, no further than PROTRACT_DEGREES: the least turn that keeps the forearm out of the trunk, found
# afresh each sample (the depth grows smoothly with the pose, so does the turn; a limit per sample lagged behind a
# fast cut). With the shoulder fixed the straight left arm ran through the chest in the two-handed cuts (elbow 4.8
# to 6.8 cm in).
PROTRACT_DEGREES = 30
# the forearm's own thickness, for the report of how deep it lies in the trunk (print_arms)
FOREARM_CLEAR = 0.04
# where along the forearm that is measured, from the elbow (0) to the wrist (1)
FOREARM_SHARES = (0.0, 0.25, 0.5, 0.75)
# the blade is checked against the trunk at these shares of its length, as a rod this thick
BLADE_SHARES = (0.2, 0.4, 0.6, 0.8, 1.0)
BLADE_CLEAR = 0.01
# a fist turns about this far round the forearm either way from thumb-toward-the-upper-arm; past it the wrist
# reads as wrung (the owner, 2026-12-12: "parece que a mão dele torce")
FIST_TURN_DEGREES = 90.0
# what the elbow swings for (elbow_swing): a forearm turns about 80 degrees either way (the usual clinical range of
# pronation and supination), which also leaves the report's limit some room
SWING_FIST_DEGREES = 80.0
# share of the fist's turn round the forearm that the forearm bone takes (the rig has no twist bones: all of it at
# the wrist wrings the glove)
FOREARM_SHARE = 0.5
# the cross of the elbow's way out and the shoulder-wrist line (m2) under which the arm counts as straight
STRAIGHT_ARM = 0.02
# a pose whose hand the solver had to turn back further than this (fist_within) asks for a blade the arm cannot
# hold there: its keys are to be changed, not left to the solver
KEPT_TURN_DEGREES = 30.0
# the blade from the grip to the tip, for the path of the tip in the report
BLADE_REACH = 0.85
# a change of height of the tip smaller than this is not a turn of its path
TIP_TURN = 0.12
CLEAR_ROUNDS = 2
SWORD_IN_HAND = ("shield", "free", "two_hands", "dual")
# the arm that takes its place from the other one (solve_second_hand), per hold
SECOND_HAND = {"two_hands": "l", "shield_two_hands": "r"}
DIRECTION_CHANNELS = ("blade", "face")
# In a cut, keys whose blades are further apart than this turn through the front and over the top (as every cut of
# the Elden Ring reference does), never behind the body: a key is put halfway along that way.
WIDE_TURN_DEGREES = 100.0
# Where "through the front and over the top" points, in chest space (P: right, forward, up).
OVER_THE_FRONT = Vector((0.0, 1.0, 1.0)).normalized()
# side: (wrist channel, aim channel)
ARM_CHANNELS = {"r": ("sword", "blade"), "l": ("shield", "face")}
# the knee points where the toes do, mostly, and a little out
KNEE_FOLLOWS_SOLE = 0.6
KNEE_OUT = 0.2
# a foot lifted more than this is in the air: its toes follow it instead of lying flat
TOE_LIFT = 0.04
# Where the hilt sits in each hand, in the hand bone's frame (WeaponHands.MAIN_GRIP_OFFSET / OFF_GRIP_OFFSET), and
# how far down the hilt from the sword hand the other hand holds it (the grip_off marker of the swords: 0.085 and
# 0.09 m; WeaponHands.TWO_HAND_SPACING).
MAIN_GRIP = Vector((-0.02, 0.08, 0.0))
OFF_GRIP = Vector((0.02, 0.08, 0.0))
GRIP_OF = {"r": MAIN_GRIP, "l": OFF_GRIP}
# Where the game stows each weapon (features/player/weapon_mounts.gd), in the armature's axes (Godot's (x, y, z) is
# (x, -z, y) here): the bone it rides, its grip from that bone's rest head, its long axis (the blade, the buckler's
# top) and its flat (the flat of the blade, the buckler's face). A draw or a sheathe moves the weapon between there
# and the hand at the grab frame: the farther the hand holds it from there, the more it jumps (print_grab).
STOWED = {
    "sword": ("pelvis", Vector((0.17, -0.18, 0.12)), Vector((0.29, 0.86, -0.42)), Vector((1.0, 0.0, 0.0))),
    "buckler": ("spine_02", Vector((0.0, 0.122, 0.0)), Vector((0.0, 0.0, 1.0)), Vector((0.0, 1.0, 0.0))),
}
# the same in the hand, in the hand bone's frame (WeaponHands.MAIN_GRIP_BASIS, OFF_GRIP_BASIS)
HELD = {
    "sword": ("hand_r", MAIN_GRIP, Vector((0.0, 0.0, 1.0)), Vector((1.0, 0.0, 0.0))),
    "buckler": ("hand_l", OFF_GRIP, Vector((0.0, 0.0, 1.0)), Vector((-1.0, 0.0, 0.0))),
}
HILT_SPACING = 0.0875
# a two-handed clip whose left hand is left further than this from the hilt is a failed bake
MAX_OFF_GAP = 0.02
# The blade above the floor (above_floor): a rig given `floor_keys` tips the blade up until its point, `blade_length`
# from the grip, is no lower than they say. Off by default: the clips of the short swords are as they were.
FLOOR_ROUNDS = 6
GRIP_ROUNDS = 5
FLOOR_SLACK = 0.002
STEEPEST_LIFT = 0.95
# How a clip holds the weapons: sword and buckler; sword alone, the left arm free; both hands on the hilt.
SHIELD, FREE, TWO_HANDS = "shield", "free", "two_hands"
# The buckler alone (the right hand a fist: solved as SHIELD, drawn without the sword) and the buckler in both hands
# (the right hand on its rim, RIM_REACH to the right of the left fist that holds it by the middle).
SHIELD_ONLY, SHIELD_TWO_HANDS = "shield_only", "shield_two_hands"
# A blade in each hand (the knight's daggers): the `shield` wrist holds the second one and `face` is where it points.
DUAL = "dual"
RIM_REACH = 0.17
UP = Vector((0.0, 0.0, 1.0))
FINGER_WORDS = ("thumb", "index", "middle", "ring", "pinky")
ARM_WORDS = ("clavicle", "upperarm", "lowerarm", "hand", *FINGER_WORDS)
# the bones of an arm that swings as in the library clip, only its fingers closed on the grip
SWINGING_ARM = {side: (f"clavicle_{side}", f"upperarm_{side}", f"lowerarm_{side}", f"hand_{side}") for side in ("l", "r")}


def P(right: float, forward: float, up: float) -> Vector:
    """A point or direction in body terms (the armature faces -Y with its left on +X)."""
    return Vector((-right, -forward, up))


def T(yaw: float, pitch: float = 0.0, roll: float = 0.0) -> Vector:
    return Vector((yaw, pitch, roll))


def eased(keys: list, frame: float) -> Vector:
    """Cubic through (frame, Vector) keys that never overshoots: flat where a component holds or turns back."""
    if frame <= keys[0][0]:
        return keys[0][1].copy()

    if frame >= keys[-1][0]:
        return keys[-1][1].copy()

    index = next(i for i in range(len(keys) - 1) if keys[i][0] <= frame < keys[i + 1][0])
    (t1, p1), (t2, p2) = keys[index], keys[index + 1]
    span = t2 - t1
    s = (frame - t1) / span
    s2, s3 = s * s, s * s * s
    m1, m2 = slope(keys, index), slope(keys, index + 1)

    return p1 * (2 * s3 - 3 * s2 + 1) + m1 * (span * (s3 - 2 * s2 + s)) + p2 * (-2 * s3 + 3 * s2) + m2 * (span * (s3 - s2))


def turned(keys: list, frame: float) -> Vector:
    """A direction channel: along the great circle between keys, at a pace that never overshoots (as eased does),
    its length going from one key's to the next's."""
    if frame <= keys[0][0]:
        return keys[0][1].copy()

    if frame >= keys[-1][0]:
        return keys[-1][1].copy()

    index = next(i for i in range(len(keys) - 1) if keys[i][0] <= frame < keys[i + 1][0])
    (t1, p1), (t2, p2) = keys[index], keys[index + 1]
    angle = p1.angle(p2, 0.0)

    if angle < 1e-4:
        return p1.lerp(p2, (frame - t1) / (t2 - t1))

    s = (frame - t1) / (t2 - t1)
    m1, m2 = (turn_rate(keys, i) * (t2 - t1) / angle for i in (index, index + 1))
    share = (-2 * s**3 + 3 * s**2) + m1 * (s**3 - 2 * s**2 + s) + m2 * (s**3 - s**2)
    toward = (Quaternion() if share <= 0.0 else Quaternion().slerp(p1.rotation_difference(p2), min(share, 1.0)))

    return (toward @ p1.normalized()) * (p1.length + (p2.length - p1.length) * share)


def turn_rate(keys: list, index: int) -> float:
    """Degrees-free turn rate at a key: the harmonic mean of the turns on both sides, none at the ends."""
    if index == 0 or index == len(keys) - 1:
        return 0.0

    (t0, p0), (t1, p1), (t2, p2) = keys[index - 1 : index + 2]
    before, after = p0.angle(p1, 0.0) / (t1 - t0), p1.angle(p2, 0.0) / (t2 - t1)

    return 2.0 * before * after / (before + after) if before * after > 0.0 else 0.0


def over_the_front(keys: list) -> list:
    """The keys of a cut's direction channel with a key halfway along every wide turn, on the way through the front
    and over the top. A turn whose own way already goes down through the front is left alone (from the strike to the
    follow-through: sent over the top, the tip of the blade rose 46 cm in the middle of the cut)."""
    routed = [keys[0]]

    for (t1, p1), (t2, p2) in zip(keys, keys[1:]):
        direct = p1.normalized() + p2.normalized()
        falls_in_front = direct.y < 0.0 and direct.normalized().z < p1.normalized().z

        if p1.angle(p2, 0.0) > math.radians(WIDE_TURN_DEGREES) and not falls_in_front:
            halfway = (p1.normalized() + p2.normalized() + 2.0 * OVER_THE_FRONT).normalized()
            routed.append(((t1 + t2) / 2.0, halfway * (p1.length + p2.length) / 2.0))

        routed.append((t2, p2))

    return routed


def slope(keys: list, index: int) -> Vector:
    if index == 0 or index == len(keys) - 1:
        return Vector((0.0, 0.0, 0.0))

    (t0, p0), (t1, p1), (t2, p2) = keys[index - 1 : index + 2]
    before, after = (p1 - p0) / (t1 - t0), (p2 - p1) / (t2 - t1)

    return Vector([2.0 * a * b / (a + b) if a * b > 0.0 else 0.0 for a, b in zip(before, after)])


def frame_from(x_axis: Vector, y_axis: Vector) -> Matrix:
    """Bone turn with Y along y_axis and X as close to x_axis as it can be."""
    along = y_axis.normalized()
    side = (x_axis - along * x_axis.dot(along)).normalized()

    return Matrix((side, along, side.cross(along))).transposed()


def placed(point: Vector, turn_matrix: Matrix) -> Matrix:
    return Matrix.Translation(point) @ turn_matrix.to_4x4()


def within_wrist(aim: Vector, forearm: Vector, fold_degrees: float = WRIST_BEND_DEGREES) -> Vector:
    """The aim no closer to the forearm's line than the wrist bends: WRIST_BEND_DEGREES away from the elbow,
    fold_degrees back toward it."""
    along = aim.dot(forearm)
    limit = min(max(along, -math.sin(math.radians(fold_degrees))), math.sin(math.radians(WRIST_BEND_DEGREES)))

    if along == limit:
        return aim

    across = (aim - forearm * along).normalized()

    return across * math.sqrt(1.0 - limit * limit) + forearm * limit


def fist_turn(grip: Vector, shoulder: Vector, elbow: Vector, forearm: Vector) -> float:
    """Degrees the fist is turned round the forearm from its middle (the thumb side toward the upper arm, as a
    bent arm holds a cup). 0 when it cannot be told: the arm straight, or the grip along the forearm."""
    upper = shoulder - elbow
    flex = upper - forearm * upper.dot(forearm)
    across = grip - forearm * grip.dot(forearm)

    if flex.length < 0.03 or across.length < 0.3:
        return 0.0

    return math.degrees(flex.angle(across))


def twist_limited(aim: Vector, forearm: Vector, last_aim: Vector | None) -> Vector:
    """The aim as far along the forearm as it is, turned round the forearm from the last sample's aim no further
    than FOREARM_TWIST_DEGREES."""
    along = aim.dot(forearm)
    across = aim - forearm * along
    before = last_aim - forearm * last_aim.dot(forearm) if last_aim else across

    if across.length < 1e-6 or before.length < 1e-6:
        return aim

    turn = before.rotation_difference(across)
    most = math.radians(FOREARM_TWIST_DEGREES)

    if turn.angle <= most:
        return aim

    # half a turn has no shorter way round: any axis across would leave the forearm's plane, so turn round it
    axis = forearm if abs(turn.axis.dot(forearm)) < 0.5 else turn.axis
    limited = Quaternion(axis, most) @ before.normalized()

    return limited * across.length + forearm * along


def elbow_swing(shoulder: Vector, elbow: Vector, wrist: Vector, strain, last: float | None, due: tuple = ()) -> float:
    """The turn (degrees) of the elbow round the shoulder-wrist line, as far as ELBOW_SWING_DEGREES, that leaves the
    arm with the least `strain` (of the elbow's place: the blade past the wrist's bend, the fist wrung round the
    forearm, the forearm in the trunk): the one closest to the last sample's turn on its way home
    (ELBOW_HOME_DEGREES a sample), so the elbow never jumps. Without it a blade that sweeps across the forearm's
    line jumps from one side of the wrist's limit to the other and the hand flips half a turn within a frame.
    `due` are the turns it must be at some samples ahead, as (samples left, turn): it stays within reach of them."""
    axis = (wrist - shoulder).normalized()
    centre = shoulder + axis * (elbow - shoulder).dot(axis)
    spoke = elbow - centre
    # the first sample of a clip takes the smallest turn there is: the pose a chained cut starts from is the
    # same whatever came before
    step = ELBOW_STEP_DEGREES if last is not None else 2 * ELBOW_SWING_DEGREES
    last = last or 0.0
    wanted = math.copysign(max(abs(last) - ELBOW_HOME_DEGREES, 0.0), last)

    def cost(turn: int) -> tuple:
        return (round(strain(centre + Matrix.Rotation(math.radians(turn), 3, axis) @ spoke), 3), abs(turn - wanted))

    lowest = max(round(last) - step, -ELBOW_SWING_DEGREES, *(round(turn) - left * ELBOW_STEP_DEGREES for left, turn in due))
    highest = min(round(last) + step, ELBOW_SWING_DEGREES, *(round(turn) + left * ELBOW_STEP_DEGREES for left, turn in due))

    # two frames it is due at, closer than it can turn: as near as it gets
    if lowest > highest:
        return float(min(max(highest, round(last) - step), round(last) + step))

    return float(min(range(lowest, highest + 1), key=cost))


def thumb_turn(hand_turn: Matrix, lower_turn: Matrix) -> float:
    """The turn (radians) of the hand's thumb side round the forearm from the side the elbow folds to, in the
    forearm bone's frame (its Z is that side: frame_from of the hinge and the forearm)."""
    thumb = lower_turn.transposed() @ hand_turn.col[2]

    return math.atan2(thumb.x, thumb.z)


def fist_within(hand_turn: Matrix, hinge: Vector, forearm: Vector) -> tuple:
    """The hand turned round the forearm until its thumb side is no further than SWING_FIST_DEGREES from the side
    the elbow folds to, and the degrees it had to be turned. No elbow gives a fist held close to the shoulder a
    blade that points away from it: the hand would be on the forearm back to front."""
    most = math.radians(SWING_FIST_DEGREES)

    # a straight arm folds to no side: there is nothing to tell the turn from
    if hinge.length < STRAIGHT_ARM:
        return hand_turn, 0.0

    turn = thumb_turn(hand_turn, frame_from(hinge, forearm))
    over = turn - min(max(turn, -most), most)

    return Matrix.Rotation(-over, 3, forearm) @ hand_turn, math.degrees(over)


def floor_at(keys: tuple, frame: float) -> float:
    """The lowest the blade's point may be at that frame: straight from one (frame, height) key to the next."""
    if frame <= keys[0][0]:
        return keys[0][1]

    later = next((index for index, key in enumerate(keys) if key[0] > frame), None)

    if later is None:
        return keys[-1][1]

    (start, low), (end, high) = keys[later - 1], keys[later]

    return low + (high - low) * (frame - start) / (end - start)


def lifted(aim: Vector, rise: float) -> Vector:
    """The direction with its height raised by `rise`, on the same heading."""
    aim = aim.normalized()
    up = min(aim.z + rise, max(aim.z, STEEPEST_LIFT))
    level = Vector((aim.x, aim.y, 0.0))

    return level.normalized() * math.sqrt(1.0 - up * up) + UP * up


def sword_hand(blade: Vector, forearm: Vector) -> Matrix:
    side = (forearm - blade * forearm.dot(blade)).normalized()

    return Matrix((side.cross(blade), side, blade)).transposed()


def shield_hand(face: Vector, forearm: Vector) -> Matrix:
    side = (forearm - face * forearm.dot(face)).normalized()

    return Matrix((-face, side, (-face).cross(side))).transposed()


HAND_TURN = {"r": sword_hand, "l": shield_hand}


class SwordRig(Rig):
    """The character in its rest pose with a closed grip, solved from the channels above."""

    def __init__(self, armature, finger_grip: dict, relaxed_fingers: dict | None = None) -> None:
        super().__init__(armature)
        shoulders = [self.joint[f"upperarm_{side}"] for side in SIDES]
        self.grip = {name: quaternion.to_matrix().to_4x4() for name, quaternion in finger_grip.items()}
        # the fingers of the empty left hand (FREE)
        # opened part of the way to the flat hand of the rest pose: at the library's own curl it read as a fist
        self.relaxed = {
            name: Quaternion().slerp(quaternion, RELAXED_CURL).to_matrix().to_4x4()
            for name, quaternion in (relaxed_fingers or {}).items()
        }
        self.hold = SHIELD
        # how far the left hand was left from the hilt at worst, in the clip being baked (TWO_HANDS)
        self.off_gap = 0.0
        self.chest_point = self.guard["spine_03"].inverted() @ ((shoulders[0] + shoulders[1]) / 2.0)
        self.heel = {side: self.joint[f"foot_{side}"] - self.joint[f"ball_{side}"] for side in SIDES}
        # how far the worst leg target was out of reach, per clip being baked
        self.overreach = 0.0
        # per hand with a blade, per solved frame of the clip being baked: (blade along the forearm, the hand's turn)
        self.wrist_log = {side: [] for side in SIDES}
        # how far the blade may fold toward the elbow in the clip being baked (bake sets CUT_FOLD_DEGREES in a cut)
        self.fold_degrees = WRIST_BEND_DEGREES
        # each elbow's turn at the last solved sample (elbow_swing)
        self.swing = {side: None for side in (*SIDES, "second")}
        # where the thumb side of each hand lies round the forearm in the rest pose, when the skin is not twisted
        self.rest_thumb = {side: thumb_turn(self.rest_local[f"hand_{side}"].to_3x3(), Matrix.Identity(3)) for side in SIDES}
        self.last_aim = {side: None for side in SIDES}
        # the turn of each blade's hand round the blade at the sample being solved (edge_rolls), radians
        self.edge_roll = {side: 0.0 for side in SIDES}
        self.trunk = Trunk(armature)
        # measured only: how deep the blade goes into the head or a thigh at each sample (0 without the sword out)
        self.head_and_thighs = Trunk(armature, HEAD_AND_THIGHS)
        self.blade_body_log = []
        # per arm at the sample being solved: how far its wrist was moved out of the trunk, what was left inside
        self.push = {side: (Vector(), 0.0) for side in SIDES}
        # `push` of every solved sample of the clip being baked
        self.push_log = []
        # the sample whose solved bones are kept (the grab frame of a draw or a sheathe) and those bones
        self.capture_sample = None
        self.captured = None
        # the chest's turn (from its guard turn) the shield arm's keys are read in, in place of the chest of each
        # frame, in the clip being baked (bake's `steady`), or None
        self.steady_turn = None
        # ((frame, lowest height of the blade's point), ...) of the clip being baked, or empty, and the blade's length
        self.floor_keys = ()
        self.blade_length = BLADE_REACH

    def restart(self) -> None:
        """Forgets what the samples solved so far left behind: the next one is the first of a clip."""
        self.overreach = 0.0
        self.off_gap = 0.0
        self.wrist_log = {side: [] for side in SIDES}
        self.push_log = []
        self.arm_log = []
        self.blade_body_log = []
        self.swing = {side: None for side in (*SIDES, "second")}
        self.last_aim = {side: None for side in SIDES}
        self.sample = 0
        self.swing_due = {}
        self.captured = None

    def solve(self, pose: dict, core: dict | None = None, swinging: tuple = ()) -> dict:
        self.push = {side: (Vector(), 0.0) for side in SIDES}
        self.arms = {}
        world = self.above_floor(pose, core, swinging) if self.floor_keys and self.hold != DUAL else self.solve_once(pose, core, swinging)
        self.push_log.append(self.push)
        self.arm_log.append(self.arms)
        self.blade_body_log.append(self.blade_in_head_and_thighs(world))

        if self.sample == self.capture_sample:
            self.captured = world

        self.sample += 1

        return world

    def above_floor(self, pose: dict, core: dict | None, swinging: tuple) -> dict:
        """The pose with the blade tipped up about the grip just as far as keeps its point off the floor: a sweep that
        would go under it slides along it. Where the wrist is at its limit and tips no further, the grip rises."""
        limit = floor_at(self.floor_keys, self.sample / SUBSTEPS)
        kept = dict(self.swing), dict(self.last_aim), {side: len(log) for side, log in self.wrist_log.items()}, self.off_gap
        world = self.solve_once(pose, core, swinging)

        for tries in range(FLOOR_ROUNDS + GRIP_ROUNDS):
            hand = world["hand_r"]
            under = limit - (hand @ MAIN_GRIP + hand.to_3x3().col[2].normalized() * self.blade_length).z

            if under <= FLOOR_SLACK:
                break

            chest_turn = world["spine_03"].to_3x3().normalized() @ self.guard_turn["spine_03"].transposed()

            if tries < FLOOR_ROUNDS:
                pose = {**pose, "blade": chest_turn.transposed() @ lifted(chest_turn @ pose["blade"], under / self.blade_length)}
            else:
                pose = {**pose, "sword": pose["sword"] + chest_turn.transposed() @ (UP * under)}

            self.swing, self.last_aim, self.off_gap = dict(kept[0]), dict(kept[1]), kept[3]

            for side, length in kept[2].items():
                del self.wrist_log[side][length:]

            world = self.solve_once(pose, core, swinging)

        return world

    def blade_in_head_and_thighs(self, world: dict) -> float:
        deepest = 0.0

        for side in self.blade_sides():
            hand = world[f"hand_{side}"]
            grip = hand @ GRIP_OF[side]
            tip = grip + hand.to_3x3().col[2].normalized() * BLADE_REACH
            deepest = max(deepest, *(self.head_and_thighs.push_out(world, grip.lerp(tip, share), BLADE_CLEAR).length for share in BLADE_SHARES))

        return deepest

    def blade_sides(self) -> tuple:
        """The hands that hold a blade."""
        return SIDES if self.hold == DUAL else ("r",)

    def brought_along(self, side: str, aim: Vector) -> list:
        """What must clear the trunk with this arm, as (offset from the wrist, ball): the hand, and the pommel or the
        other hand where the keys put them."""
        points = [(Vector(), HAND_CLEAR)]

        if side in self.blade_sides() and self.hold in SWORD_IN_HAND:
            points.append((-aim * HILT_SPACING, HAND_CLEAR if self.hold == TWO_HANDS else POMMEL_CLEAR))

        if side == "l" and self.hold == SHIELD_TWO_HANDS:
            points.append((aim.cross(UP).normalized() * RIM_REACH, HAND_CLEAR))

        return points

    def out_of_trunk(self, side: str, target: Vector, aim: Vector, world: dict) -> Vector:
        """How far to move the wrist's target for the trunk to be clear of what the arm brings along."""
        if SECOND_HAND.get(self.hold) == side:
            return Vector()

        points = self.brought_along(side, aim)
        push = Vector()

        for _ in range(CLEAR_ROUNDS + 1):
            need = max((self.trunk.push_out(world, target + push + offset, ball) for offset, ball in points), key=lambda move: move.length)
            self.push[side] = (push.copy(), need.length)
            push += need

        return self.push[side][0]

    def solve_once(self, pose: dict, core: dict | None = None, swinging: tuple = ()) -> dict:
        world = self.core_from(core, swinging) if core else self.solve_core(pose)
        chest_turn = world["spine_03"].to_3x3().normalized() @ self.guard_turn["spine_03"].transposed()
        chest = placed(world["spine_03"] @ self.chest_point, chest_turn)
        shield_chest = placed(chest.translation, self.steady_turn) if self.steady_turn else chest
        chest_of = {"l": shield_chest, "r": chest}

        for name in self.bones:
            if name in world:
                continue

            world[name] = world[self.parent[name]] @ self.rest_local[name] @ self.fingers_of(name)

            if name.startswith("upperarm"):
                self.solve_arm(name[-1], pose, world, chest_of[name[-1]])

            if name.startswith("thigh"):
                self.solve_leg(name[-1], pose, world)

        if self.hold == TWO_HANDS:
            blade = world["hand_r"].to_3x3().col[2].normalized()
            self.solve_second_hand("l", world["hand_r"] @ MAIN_GRIP - blade * HILT_SPACING, blade, pose, world, chest)

        if self.hold == SHIELD_TWO_HANDS:
            # the face of the buckler is where the keys aim it (the left hand may have been held short by the wrist)
            face = (shield_chest.to_3x3() @ pose["face"]).normalized()
            across = face.cross(UP).normalized()
            self.solve_second_hand("r", world["hand_l"] @ OFF_GRIP + across * RIM_REACH, across.cross(face), pose, world, shield_chest)

        return world

    def hand_turn(self, side: str):
        """How that hand holds its weapon along its aim channel."""
        return sword_hand if self.hold == DUAL else HAND_TURN[side]

    def fingers_of(self, name: str) -> Matrix:
        grip = self.relaxed if self.hold == FREE and name.endswith("_l") else self.grip

        return grip.get(name, Matrix.Identity(4))

    def solve_second_hand(self, side: str, point: Vector, blade: Vector, pose: dict, world: dict, chest: Matrix) -> None:
        """The arm that follows the other one, after it is solved: its palm on `point`, the hand turned as a sword
        hand along `blade` (thumb toward it, the forearm square to it as far as it can). TWO_HANDS: the left palm on
        the hilt HILT_SPACING below the sword hand. SHIELD_TWO_HANDS: the right palm on the rim of the buckler."""
        upper, lower, hand = LIMBS[f"hand_{side}"]
        grip = OFF_GRIP if side == "l" else MAIN_GRIP
        clavicle = f"clavicle_{side}"
        head = world[clavicle].translation.copy()
        pole = chest.to_3x3() @ pose[f"elbow_{side}"]
        forward = chest.to_3x3() @ P(0.0, 1.0, 0.0)
        axis = (world[upper].translation - head).cross(forward).normalized()

        def reach(degrees: int) -> tuple:
            turn = Matrix.Rotation(math.radians(degrees), 4, axis)
            shoulder = head + turn.to_3x3() @ (world[upper].translation - head)
            forearm = (point - shoulder).normalized()

            # the wrist sits off the point by the palm, and the palm turns with the forearm: a few rounds settle both
            for _ in range(6):
                hand_turn = sword_hand(blade, forearm)
                target = point - hand_turn @ grip
                elbow, wrist = bend_point(shoulder, target, *self.lengths[f"hand_{side}"], pole)
                forearm = (wrist - elbow).normalized()

            sunk = max(self.trunk.push_out(world, elbow.lerp(wrist, share), FOREARM_CLEAR).length for share in FOREARM_SHARES)

            return round(sunk, 3), degrees, turn, shoulder, elbow, wrist, forearm, hand_turn

        _, _, turn, shoulder, elbow, wrist, forearm, hand_turn = min(map(reach, range(PROTRACT_DEGREES + 1)))
        world[clavicle] = Matrix.Translation(head) @ turn @ Matrix.Translation(-head) @ world[clavicle]

        elbow, wrist, hand_turn = self.second_arm(side, point, blade, shoulder, elbow, wrist, hand_turn, world)
        forearm = (wrist - elbow).normalized()
        hinge = (elbow - (shoulder + wrist) / 2.0).cross(wrist - shoulder)
        self.off_gap = max(self.off_gap, (wrist + hand_turn @ grip - point).length)
        world[upper] = placed(shoulder, frame_from(hinge, elbow - shoulder))
        world[lower] = placed(elbow, frame_from(self.second_lower_hinge(side, hand_turn, hinge, forearm), forearm))
        world[hand] = placed(wrist, hand_turn)

        # the report's fist and forearm of this arm are the ones drawn, not those of its first pass (that one followed
        # the buckler keys and is thrown away: Jump_Chop_2H showed a left forearm 1.4 cm in the trunk that was never seen)
        if side in self.arms:
            inside = max(self.trunk.push_out(world, elbow.lerp(wrist, share), FOREARM_CLEAR).length for share in FOREARM_SHARES)
            self.arms[side] = (self.second_fist(hand_turn, shoulder, elbow, wrist), inside, *self.arms[side][2:])

        # the fingers were carried by the hand of the first pass
        for name in self.bones:
            if name.endswith(f"_{side}") and any(word in name.lower() for word in FINGER_WORDS):
                world[name] = world[self.parent[name]] @ self.rest_local[name] @ self.fingers_of(name)

    def second_arm(self, side: str, point: Vector, blade: Vector, shoulder: Vector, elbow: Vector, wrist: Vector, hand_turn: Matrix, world: dict) -> tuple:
        """The second arm as it is drawn: a rig may solve it further (knight_rig.py)."""
        return elbow, wrist, hand_turn

    def second_lower_hinge(self, side: str, hand_turn: Matrix, hinge: Vector, forearm: Vector) -> Vector:
        return hinge

    def second_fist(self, hand_turn: Matrix, shoulder: Vector, elbow: Vector, wrist: Vector) -> float:
        return fist_turn(hand_turn.col[2], shoulder, elbow, (wrist - elbow).normalized())

    def core_from(self, core: dict, swinging: tuple = ()) -> dict:
        """Trunk and legs of a library frame, and the arms of the `swinging` sides; the rest is left to solve."""
        kept = {name for side in swinging for name in SWINGING_ARM[side]}

        return {
            name: matrix.copy() for name, matrix in core.items()
            if name in kept or not any(word in name.lower() for word in ARM_WORDS)
        }

    def solve_core(self, pose: dict) -> dict:
        hips, chest, head = (turn(*pose[channel]).to_quaternion() for channel in ("hips", "chest", "head"))
        turns = {"pelvis": hips, "Head": head, "neck_01": chest.slerp(head, 0.5)}
        turns.update({name: hips.slerp(chest, share) for name, share in zip(SPINE, SPINE_SHARES)})
        world = {"root": self.rest_local["root"].copy()}
        world["pelvis"] = placed(self.joint["pelvis"] + pose["pelvis"], turns["pelvis"].to_matrix() @ self.guard_turn["pelvis"])

        for name in (*SPINE, "neck_01", "Head"):
            carried = world[self.parent[name]] @ self.rest_local[name]
            world[name] = placed(carried.translation, turns[name].to_matrix() @ self.guard_turn[name])

        return world

    def solve_arm(self, side: str, pose: dict, world: dict, chest: Matrix) -> None:
        upper, lower, hand = LIMBS[f"hand_{side}"]
        wrist_channel, aim_channel = ARM_CHANNELS[side]
        shoulder = world[upper].translation.copy()
        pole = chest.to_3x3() @ pose[f"elbow_{side}"]
        aim = (chest.to_3x3() @ pose[aim_channel]).normalized()
        target = chest @ pose[wrist_channel]
        target = target + self.out_of_trunk(side, target, aim, world)
        elbow, wrist = bend_point(shoulder, target, *self.lengths[f"hand_{side}"], pole)
        has_blade = side in self.blade_sides()
        fold_degrees = self.fold_degrees if has_blade else WRIST_BEND_DEGREES
        floor, ceiling = -math.sin(math.radians(fold_degrees)), math.sin(math.radians(WRIST_BEND_DEGREES))

        def strain(elbow_now: Vector) -> float:
            forearm_now = (wrist - elbow_now).normalized()
            along = aim.dot(forearm_now)
            grip = self.hand_turn(side)(within_wrist(aim, forearm_now, fold_degrees), forearm_now).col[2]
            wrung = max(fist_turn(grip, shoulder, elbow_now, forearm_now) - SWING_FIST_DEGREES, 0.0) / 90.0
            sunk = max(self.trunk.push_out(world, elbow_now.lerp(wrist, share), FOREARM_CLEAR).length for share in FOREARM_SHARES)

            return max(floor - along, along - ceiling, 0.0) + wrung + sunk * 10.0

        due = tuple((at - self.sample, turns[side]) for at, turns in self.swing_due.items() if at >= self.sample)
        self.swing[side] = elbow_swing(shoulder, elbow, wrist, strain, self.swing[side], due if self.swing[side] is not None else ())
        swing = Matrix.Rotation(math.radians(self.swing[side]), 3, wrist - shoulder)
        elbow = shoulder + swing @ (elbow - shoulder)
        hinge = (elbow - (shoulder + wrist) / 2.0).cross(wrist - shoulder)
        forearm = (wrist - elbow).normalized()
        aim = within_wrist(aim, forearm, fold_degrees)

        if has_blade and self.fold_degrees < WRIST_BEND_DEGREES:
            aim = twist_limited(aim, forearm, self.last_aim[side])

        hand_turn, kept = self.hand_turn(side)(aim, forearm), 0.0

        # the buckler faces where the key says: it is strapped to the arm, and where it is stowed it must lie as the
        # back carries it
        if side == "r" or self.hold not in (SHIELD, SHIELD_ONLY):
            hand_turn, kept = fist_within(hand_turn, hinge, forearm)

        lower_hinge = hinge

        if has_blade:
            aim = hand_turn.col[2].copy()
            self.last_aim[side] = aim.copy()

        if has_blade and self.edge_roll[side]:
            # the hilt stays where it is and the wrist goes round it: the blade keeps its line and its reach
            hilt = wrist + hand_turn @ GRIP_OF[side]
            folded = max(-aim.dot(forearm), math.sin(math.radians(EDGE_FOLD_DEGREES)))
            hand_turn = Matrix.Rotation(self.edge_roll[side], 3, aim) @ hand_turn
            elbow, wrist = bend_point(shoulder, hilt - hand_turn @ GRIP_OF[side], *self.lengths[f"hand_{side}"], pole)
            swing = Matrix.Rotation(math.radians(self.swing[side]), 3, wrist - shoulder)
            elbow = shoulder + swing @ (elbow - shoulder)
            hinge = (elbow - (shoulder + wrist) / 2.0).cross(wrist - shoulder)
            forearm = (wrist - elbow).normalized()
            held = within_wrist(aim, forearm, math.degrees(math.asin(min(folded, 1.0))))
            hand_turn = aim.rotation_difference(held).to_matrix() @ hand_turn
            aim = held
            turned_by = (hand_turn @ self.hand_turn(side)(aim, forearm).transposed()).to_quaternion()
            twist = 2.0 * math.atan2(Vector(turned_by[1:]).dot(forearm), turned_by.w)
            twist = (twist + math.pi) % (2.0 * math.pi) - math.pi
            lower_hinge = Matrix.Rotation(twist * EDGE_FOREARM_SHARE, 3, forearm) @ hinge

        if has_blade and self.edge_roll[side]:
            # going round the hilt moved the forearm under the hand
            hand_turn, kept_again = fist_within(hand_turn, hinge, forearm)
            kept += kept_again

        # the forearm goes part of the way round with the fist
        twist = thumb_turn(hand_turn, frame_from(hinge, forearm)) - self.rest_thumb[side]
        lower_hinge = Matrix.Rotation(twist * FOREARM_SHARE, 3, forearm) @ lower_hinge
        world[upper] = placed(shoulder, frame_from(hinge, elbow - shoulder))
        world[lower] = placed(elbow, frame_from(lower_hinge, forearm))
        world[hand] = placed(wrist, hand_turn)
        inside = max(self.trunk.push_out(world, elbow.lerp(wrist, share), FOREARM_CLEAR).length for share in FOREARM_SHARES)
        grip = wrist + hand_turn @ GRIP_OF[side]
        tip = grip + hand_turn.col[2] * BLADE_REACH
        blade_in = max(self.trunk.push_out(world, grip.lerp(tip, share), BLADE_CLEAR).length for share in BLADE_SHARES)
        self.arms[side] = (fist_turn(hand_turn.col[2], shoulder, elbow, forearm), inside, tip, abs(kept), self.swing[side], blade_in)

        if has_blade:
            self.wrist_log[side].append((aim.dot(forearm), world[hand].to_3x3()))

    def solve_leg(self, side: str, pose: dict, world: dict) -> None:
        thigh, calf, foot = LIMBS[f"foot_{side}"]
        ball = f"ball_{side}"
        yaw, pitch, _ = pose[f"sole_{side}"]
        step = pose[f"foot_{side}"]
        sole = turn(yaw, 0.0, 0.0)
        lifted_sole = sole @ Matrix.Rotation(math.radians(pitch), 3, "X")
        hip = world[thigh].translation.copy()
        ankle = self.joint[ball] + step + lifted_sole @ self.heel[side]
        knee_yaw = yaw * KNEE_FOLLOWS_SOLE + pose["hips"].x * (1.0 - KNEE_FOLLOWS_SOLE)
        pole = turn(knee_yaw, 0.0, 0.0) @ Vector((KNEE_OUT if side == "l" else -KNEE_OUT, -1.0, 0.0))
        knee, reached = bend_point(hip, ankle, *self.lengths[f"foot_{side}"], pole)
        hinge = (knee - (hip + reached) / 2.0).cross(reached - hip)
        toe_turn = lifted_sole if step.z > TOE_LIFT else sole

        self.overreach = max(self.overreach, (reached - ankle).length)
        world[thigh] = placed(hip, frame_from(hinge, knee - hip))
        world[calf] = placed(knee, frame_from(hinge, reached - knee))
        world[foot] = placed(reached, lifted_sole @ self.guard_turn[foot])
        world[ball] = placed((world[foot] @ self.rest_local[ball]).translation, toe_turn @ self.guard_turn[ball])


def channel_keys(keys: list, cut: bool = False) -> dict:
    """Per channel, its (frame, value) keys; the first pose of a clip names every channel. In a cut the direction
    channels turn through the front (over_the_front)."""
    channels = {channel: [] for channel in keys[0][1]}

    for frame, pose in keys:
        for channel, value in pose.items():
            channels[channel].append((frame, value))

    routed = {channel: over_the_front(channels[channel]) for channel in DIRECTION_CHANNELS if cut and channel in channels}

    return {**channels, **routed}


def channel_at(channel: str, keys: list, frame: float) -> Vector:
    return turned(keys, frame) if channel in DIRECTION_CHANNELS else eased(keys, frame)


def arced(keys: list, frame: float, pivot: Vector) -> Vector:
    """A wrist channel that swings round `pivot` between keys (the arm turns at the shoulder)."""
    return pivot + turned([(time, value - pivot) for time, value in keys], frame)


def ramp_at(frame: float, last: float, pinned: tuple = ()) -> float:
    """1 mid-clip, 0 at either end and on a pinned frame (the frame the next cut starts from)."""
    ramp = min(frame / LEAD_RAMP_FRAMES, (last - frame) / LEAD_RAMP_FRAMES, 1.0, *(abs(frame - pin) / LEAD_RAMP_FRAMES for pin in pinned))

    return max(ramp, 0.0)


def lead_at(channel: str, frame: float, last: float, pinned: tuple = ()) -> float:
    """How many frames the channel runs ahead at this frame: all of LEAD_FRAMES mid-clip, none at either end nor on
    a pinned frame."""
    return LEAD_FRAMES.get(channel, 0.0) * ramp_at(frame, last, pinned)


def blade_way(hands: list, index: int, grip: Vector = MAIN_GRIP) -> Vector:
    """At a sample of the sword hand: how far the blade goes across itself in a sample (m, read EDGE_SAMPLE up it)."""
    around = sorted({max(index - 1, 0), min(index + 1, len(hands) - 1)})
    points = [hands[at] @ grip + hands[at].to_3x3().col[2].normalized() * EDGE_SAMPLE for at in around]
    blade = hands[index].to_3x3().col[2].normalized()
    travel = (points[-1] - points[0]) / max(around[-1] - around[0], 1)

    return travel - blade * travel.dot(blade)


def turn_to(hand: Matrix, way: Vector) -> float:
    """The turn round the blade (radians) that takes the weapon's edge in this sword hand to `way`."""
    blade, edge = hand.to_3x3().col[2].normalized(), hand.to_3x3().col[1]
    across = way - blade * way.dot(blade)

    return math.atan2(blade.dot(edge.cross(across)), edge.dot(across))


def smooth_share(share: float) -> float:
    """0 to 1 with no speed at either end."""
    share = min(max(share, 0.0), 1.0)

    return share * share * (3.0 - 2.0 * share)


def continuous(turns: list, anchor: int) -> list:
    """The same turns with no jump of more than half a turn from one sample to the next, counted out from `anchor`."""
    turns = list(turns)

    for index in (*range(anchor + 1, len(turns)), *range(anchor - 1, -1, -1)):
        last = turns[index - 1 if index > anchor else index + 1]
        turns[index] = last + (turns[index] - last + math.pi) % (2.0 * math.pi) - math.pi

    return turns


def fast_stretch(speeds: list) -> tuple:
    """First and last sample of the stretch round the fastest one that is at least EDGE_FAST_SHARE as fast: the cut."""
    first = last = speeds.index(max(speeds))

    while first > 0 and speeds[first - 1] >= max(speeds) * EDGE_FAST_SHARE:
        first -= 1

    while last < len(speeds) - 1 and speeds[last + 1] >= max(speeds) * EDGE_FAST_SHARE:
        last += 1

    return first, last


def edge_rolls(hands: list, frames: list, last: float, pinned: tuple = (), grip: Vector = MAIN_GRIP) -> list:
    """Per sample of a cut, the turn (radians) of the sword hand round the blade that makes the edge lead. `hands`
    are the sword hand's matrices of the same samples solved without it. On the fast samples the edge points where
    the blade goes; before them it is already set for the way the cut starts, and after them it stays in the plane
    the cut ended in while the body holds the blow, letting go as the clip runs to the frame the next move starts
    from. Zero on the first, last and pinned frames, where one clip hands the pose over to the next."""
    ways = [blade_way(hands, index, grip) for index in range(len(hands))]
    first, last_fast = fast_stretch([way.length for way in ways])
    most = math.radians(EDGE_TURN_DEGREES)
    over = min((pin for pin in (*pinned, last) if pin > frames[last_fast]), default=last)

    def wanted_at(index: int) -> float:
        at = min(max(index, first), last_fast)
        near = range(max(at - EDGE_SMOOTH, first), min(at + EDGE_SMOOTH, last_fast) + 1)

        return turn_to(hands[index], sum((ways[other] for other in near), Vector()))

    def share_at(index: int) -> float:
        held = (frames[index] - frames[last_fast]) / max(over - frames[last_fast], 1e-6)

        return 1.0 - (first - index) / EDGE_EASE_IN if index < first else 1.0 - max(held, 0.0) ** 2

    wanted = continuous([wanted_at(index) for index in range(len(hands))], first)

    return [
        min(max(turn, -most), most) * smooth_share(share_at(index)) * ramp_at(frames[index], last, pinned)
        for index, turn in enumerate(wanted)
    ]


def rolls_by_hand(hands: dict, frames: list, last: float, pinned: tuple = ()) -> dict:
    """edge_rolls for each hand with a blade ({side: its matrix in every sample}); none for a hand whose blade is only
    held while the other one cuts (EDGE_STRIKING_SHARE)."""
    fastest = {side: max(blade_way(own, index, GRIP_OF[side]).length for index in range(len(own))) for side, own in hands.items()}
    striking = {side for side, speed in fastest.items() if speed >= EDGE_STRIKING_SHARE * max(fastest.values())}

    return {side: edge_rolls(own, frames, last, pinned, GRIP_OF[side]) for side, own in hands.items() if side in striking}


def follow_through(stops_found: list, frame: float, share: float) -> Vector:
    """The swing past each stop (build_combat_animations.settle_offset), in frames."""
    return settle_offset(stops_found, frame, share, SETTLE_PERIOD_FRAMES, SETTLE_DECAY_FRAMES)


def authored_at(channel: str, keys: list, frame: float, last: float, stops_found: list, pinned: tuple = ()) -> Vector:
    """A channel of an authored clip at a frame: led or trailing, swung round the shoulder, with its follow-through."""
    at = min(max(frame + lead_at(channel, frame, last, pinned), 0.0), last)
    value = arced(keys, at, ARC_PIVOTS[channel]) if channel in ARC_PIVOTS else channel_at(channel, keys, at)

    return value + follow_through(stops_found, at, SETTLE_SHARE.get(channel, 0.0))


def bake(rig: SwordRig, name: str, keys: list, core_frames: list | None = None, swinging: tuple = (), cut: bool = False, pinned: tuple = (), hold: str = SHIELD, grab: tuple | None = None, steady: dict | None = None, leads_with_edge: bool = True) -> None:
    """One action of the clip, a key per frame on every bone. With core_frames the clip lasts as long as they do
    and loops with them (first frame = last); the arms of the `swinging` sides swing as in them. A `cut` turns its
    blade through the front (over_the_front). An authored clip (no core_frames) is keyed SUBSTEPS times a frame
    with the overlap, arcs and follow-through of authored_at. A draw or a sheathe gives its `grab` as (frame, the
    weapons that change place there, whether they come to the hand): that frame is pinned as a chain frame is (no
    lead: the hands are where the keys put them) and the report says how far the hands hold them from where they
    are stowed. With a `steady` pose the shield arm's keys are read in that pose's chest turn, not in the chest of
    each frame: the buckler held up on the move stays in front as it is standing (steady_chest_turn). Without
    `leads_with_edge` a cut's hand is not turned into the edge: a clip that only leads into a cut."""
    action = bpy.data.actions.new(name)
    channels = channel_keys(keys, cut)

    action.use_fake_user = True
    rig.armature.animation_data.action = action
    rig.hold = hold
    rig.fold_degrees = CUT_FOLD_DEGREES if cut else WRIST_BEND_DEGREES
    rig.capture_sample = round(grab[0] * SUBSTEPS) if grab else None
    rig.steady_turn = steady_chest_turn(rig, steady) if steady else None
    rig.restart()

    if core_frames:
        bake_carried(rig, channels, core_frames, swinging)
        last = len(core_frames) - 1
    else:
        last = keys[-1][0]
        edge = bake_authored(rig, channels, last, (*pinned, grab[0]) if grab else pinned, cut, cut and leads_with_edge)

    rig.armature.animation_data.action = None
    rig.steady_turn = None
    print(f"CLIP {name}: {last / FRAMES_PER_SECOND:.2f} s, leg overreach {rig.overreach:.3f} m")

    for side in rig.blade_sides():
        print_wrist(name + (f" ({side})" if hold == DUAL else ""), rig.wrist_log[side])

    for side, (hands, rolls) in edge.items() if cut and leads_with_edge else ():
        print_edge(name + (f" ({side})" if hold == DUAL else ""), hands, rolls, GRIP_OF[side])

    print_body(name, rig.push_log)
    print_arms(name, rig.arm_log)

    if grab and rig.captured:
        print_grab(name, rig, rig.captured, grab)

    # only where the sword is in the hand: a draw or a sheathe leaves out the samples where it hangs at the hip
    blade_log = {
        index: max(sample[side][5] for side in rig.blade_sides() if side in sample)
        for index, sample in enumerate(rig.arm_log) if "r" in sample and sword_in_hand(index, grab)
    }

    if hold in SWORD_IN_HAND and blade_log:
        deepest = max(blade_log, key=blade_log.get)
        print(f"BLADE {name}: in the trunk up to {blade_log[deepest] * 100.0:.1f} cm (sample {deepest})")
        body_log = {index: rig.blade_body_log[index] for index in blade_log if index < len(rig.blade_body_log)}
        deepest = max(body_log, key=body_log.get)
        print(f"BLADE {name}: in the head or a thigh up to {body_log[deepest] * 100.0:.1f} cm (sample {deepest})")

    if hold in (TWO_HANDS, SHIELD_TWO_HANDS):
        print(f"GRIP {name}: second hand off its grip by up to {rig.off_gap * 100.0:.1f} cm" + (" FAILED" if rig.off_gap > MAX_OFF_GAP else ""))


def sword_in_hand(sample: int, grab: tuple | None) -> bool:
    """Whether the sword is in the hand at this sample: always, but in a draw before the grab and a sheathe after it."""
    if not grab or "sword" not in grab[1]:
        return True

    grab_sample = round(grab[0] * SUBSTEPS)

    return sample >= grab_sample if grab[2] else sample <= grab_sample


def grab_error(rig: SwordRig, world: dict, weapon: str) -> dict:
    """How the hand of a solved pose holds a weapon against how it is stowed (STOWED): the gap between the two grips,
    the angles between the long axes and between the flats (this one signed, round the held long axis), in degrees,
    and what would close the gap in the chest space the keys are written in: the `shift` of the wrist, the `wrist` (a key there needs no push out
    of the trunk, which jumps) and where to `aim` the weapon (the blade, the buckler's face)."""
    stowed_bone, stowed_grip, stowed_long, stowed_flat = STOWED[weapon]
    held_bone, held_grip, held_long, held_flat = HELD[weapon]
    carried = world[stowed_bone] @ rig.guard[stowed_bone].inverted()
    hand = world[held_bone]
    shift = carried @ (rig.joint[stowed_bone] + stowed_grip) - hand @ held_grip
    stowed_axes = [(carried.to_3x3().normalized() @ axis).normalized() for axis in (stowed_long, stowed_flat)]
    held_axes = [(hand.to_3x3().normalized() @ axis).normalized() for axis in (held_long, held_flat)]
    flats = [flat - long * flat.dot(long) for long, flat in (stowed_axes, held_axes)]
    to_chest = (world["spine_03"].to_3x3().normalized() @ rig.guard_turn["spine_03"].transposed()).transposed()

    return {
        "gap": shift.length,
        "shift": to_chest @ shift,
        "long": math.degrees(stowed_axes[0].angle(held_axes[0], 0.0)),
        "flat": math.degrees(math.atan2(held_axes[0].dot(flats[1].cross(flats[0])), flats[1].dot(flats[0]))),
        "wrist": to_chest @ (hand.translation + shift - world["spine_03"] @ rig.chest_point),
        "aim": to_chest @ stowed_axes[0 if weapon == "sword" else 1],
    }


def print_grab(name: str, rig: SwordRig, world: dict, grab: tuple) -> None:
    """At the grab frame, per weapon that changes place: how far the hand holds its grip from where it is stowed and
    how far its long axis and its flat are turned from the stowed ones (the jump the weapon makes there)."""
    for weapon in grab[1]:
        error = grab_error(rig, world, weapon)
        wrist, aim = error["wrist"], error["aim"]
        # the buckler's planks look the same turned half round
        long_off = min(error["long"], 180.0 - error["long"]) if weapon == "buckler" else error["long"]
        print(f"GRAB {name} {weapon}: grip {error['gap'] * 100.0:.1f} cm from the stowed one, long axis off by "
              f"{long_off:.0f} deg, flat by {abs(error['flat']):.0f} deg; "
              f"closed by the wrist at P({-wrist.x:.3f}, {-wrist.y:.3f}, {wrist.z:.3f}) aimed P({-aim.x:.2f}, {-aim.y:.2f}, {aim.z:.2f})")


def print_body(name: str, log: list) -> None:
    """How far the wrists were moved out of the trunk, the biggest change of that between two samples (a jump of
    centimetres shows as a pop) and what was still inside after the last step."""
    moves = [[sample[side][0] for side in SIDES] for sample in log]
    pushes = [max(move.length for move in sample) for sample in moves]
    steps = [max((now - before).length for now, before in zip(sample, earlier)) for sample, earlier in zip(moves[1:], moves)]
    most = max(range(len(pushes)), key=pushes.__getitem__)
    left = max(sample[side][1] for sample in log for side in SIDES)

    if pushes[most] > 0.0:
        print(f"BODY {name}: wrists moved out of the trunk by up to {pushes[most] * 100.0:.1f} cm (sample {most}), {max(steps, default=0.0) * 100.0:.1f} cm between samples, {left * 100.0:.1f} cm left inside")


def worst(log: list, side: str, item: int) -> tuple:
    values = [sample[side][item] for sample in log]
    most = max(range(len(values)), key=values.__getitem__)

    return values[most], most


def tip_turns(heights: list) -> list:
    """Samples where the tip stops rising and starts to fall, or the other way, by more than TIP_TURN each way."""
    turns, far, way = [], 0, 0

    for sample, height in enumerate(heights):
        moved = height - heights[far]

        if (way or abs(moved) >= TIP_TURN) and way * moved >= 0.0:
            way, far = (way or (1 if moved > 0.0 else -1)), sample
        elif abs(moved) >= TIP_TURN:
            turns.append(far)
            way, far = -way, sample

    return turns


def print_arms(name: str, log: list) -> None:
    """What the owner saw on 2026-12-12 and no other line of the report showed: a fist wrung round the forearm, a
    forearm lying in the trunk, and the tip of the blade going up and down again within one move."""
    log = [sample for sample in log if len(sample) == len(SIDES)]

    if not log:
        return

    turned = {side: worst(log, side, 0) for side in SIDES}
    sunk = {side: worst(log, side, 1) for side in SIDES}
    heights = [sample["r"][2].z for sample in log]
    turns = tip_turns(heights)
    kept = {side: worst(log, side, 3) for side in SIDES}
    swung = {side: max((sample[side][4] for sample in log), key=abs) for side in SIDES}
    failed = (
        max(turn for turn, _ in turned.values()) > FIST_TURN_DEGREES or max(depth for depth, _ in sunk.values()) > 0.01
        or max(turn for turn, _ in kept.values()) > KEPT_TURN_DEGREES
    )

    print(f"ARMS {name}: fist turned r {turned['r'][0]:.0f} deg (sample {turned['r'][1]}) l {turned['l'][0]:.0f} deg (sample {turned['l'][1]}), "
          f"forearm in the trunk r {sunk['r'][0] * 100.0:.1f} cm (sample {sunk['r'][1]}) l {sunk['l'][0] * 100.0:.1f} cm (sample {sunk['l'][1]}), "
          f"hand turned back for the fist r {kept['r'][0]:.0f} deg (sample {kept['r'][1]}) l {kept['l'][0]:.0f} deg (sample {kept['l'][1]}), "
          f"elbow swung r {swung['r']:.0f} l {swung['l']:.0f} deg, "
          f"tip turns at {[(turn, round(heights[turn], 2)) for turn in turns]}" + (" FAILED" if failed else ""))


def print_wrist(name: str, log: list) -> None:
    """How far the blade folds toward the elbow (-1 = along the forearm, back) and away from it, and the biggest
    turn of the sword hand between two samples: a flip of the blade in the fist shows as a turn near 180."""
    if not log:
        return

    folds = [fold for fold, _ in log]
    turns = [math.degrees((a.inverted() @ b).to_quaternion().angle) for (_, a), (_, b) in zip(log, log[1:])] or [0.0]

    print(f"WRIST {name}: blade along forearm {min(folds):+.2f} (sample {folds.index(min(folds))}) .. {max(folds):+.2f}, "
          f"hand turn per sample up to {max(turns):.0f} deg (sample {turns.index(max(turns))})")


def steady_chest_turn(rig: SwordRig, pose: dict) -> Matrix:
    """The chest's turn from its guard turn in an authored pose. Carried over the library walk and run, the shield
    arm read its keys in the chest of each frame: that chest faces ahead and swings with the stride, so the buckler of
    the standing block (keyed in a chest turned with the left shoulder forward) came out by the left side and swept
    across the body in the run (comparison item A21). Read in this turn, the run's trunk must swing less
    (build_melee_animations.steadied) or the forearm goes into it."""
    return rig.solve_core(pose)["spine_03"].to_3x3().normalized() @ rig.guard_turn["spine_03"].transposed()


def bake_carried(rig: SwordRig, channels: dict, core_frames: list, swinging: tuple) -> None:
    for frame, core in enumerate(core_frames):
        pose = {channel: channel_at(channel, own_keys, frame) for channel, own_keys in channels.items()}

        rig.apply(rig.solve(pose, core, swinging), frame)


def bake_authored(rig: SwordRig, channels: dict, last: float, pinned: tuple = (), cut: bool = False, turns_edge: bool = False) -> dict:
    """A cut is solved twice: once to see where its blade goes, then with the edge turned that way (edge_rolls).
    Returns, per hand that cuts, its matrix in every sample and how far it was turned."""
    found = {channel: stops(own_keys) if channel in SETTLE_SHARE else [] for channel, own_keys in channels.items()}
    frames = [step / SUBSTEPS for step in range(round(last * SUBSTEPS) + 1)]
    poses = [
        {channel: authored_at(channel, own_keys, frame, last, found[channel], pinned) for channel, own_keys in channels.items()}
        for frame in frames
    ]
    worlds = [rig.solve(pose) for pose in poses] if turns_edge else []
    rolls = rolls_by_hand({side: [world[f"hand_{side}"] for world in worlds] for side in rig.blade_sides()}, frames, last, pinned) if turns_edge else {}

    # the elbows reach a pinned frame turned as a clip that starts from that pose has them (its first sample)
    due = {round(pin * SUBSTEPS): fresh_swing(rig, poses[round(pin * SUBSTEPS)], round(pin * SUBSTEPS)) for pin in pinned}
    due.setdefault(len(poses) - 1, settled_swing(rig, poses[-1], len(poses) - 1))
    rig.restart()
    rig.swing_due = due

    hands = {side: [] for side in rolls}

    for index, (frame, pose) in enumerate(zip(frames, poses)):
        rig.edge_roll = {side: rolls[side][index] if side in rolls else 0.0 for side in SIDES}
        world = rig.solve(pose)
        rig.apply(world, frame)

        for side in rolls:
            hands[side].append(world[f"hand_{side}"])

    rig.edge_roll = {side: 0.0 for side in SIDES}

    return {side: (hands[side], rolls[side]) for side in rolls}


def fresh_swing(rig: SwordRig, pose: dict, sample: int) -> dict:
    """The elbows' turns in the pose of that sample solved as the first one of a clip."""
    rig.restart()
    rig.sample = sample
    rig.edge_roll = {side: 0.0 for side in SIDES}
    rig.solve(pose)

    return dict(rig.swing)


def settled_swing(rig: SwordRig, pose: dict, sample: int) -> dict:
    """The elbows' turns once the pose has been held still (a looping stance after the clip has them so)."""
    rig.restart()
    rig.sample = sample
    rig.edge_roll = {side: 0.0 for side in SIDES}

    for _ in range(SETTLE_SAMPLES):
        rig.solve(pose)

    return dict(rig.swing)


def print_edge(name: str, hands: list, rolls: list, grip: Vector = MAIN_GRIP) -> None:
    """How far the edge is left from where the blade goes on the fast samples of a baked cut (0 = the edge leads,
    90 = it lands with the flat), and how much the hand turned for it."""
    ways = [blade_way(hands, index, grip) for index in range(len(hands))]
    fastest = max(way.length for way in ways)
    first, last = fast_stretch([way.length for way in ways])
    off = [abs(math.degrees(turn_to(hand, way))) for hand, way in zip(hands[first : last + 1], ways[first : last + 1])]
    steps = [abs(after - before) for before, after in zip(rolls, rolls[1:])]

    print(f"EDGE {name}: off the cut by {sum(off) / len(off):.0f} deg on average, {max(off):.0f} at worst, over {len(off)} samples; "
          f"the hand turns up to {math.degrees(max(map(abs, rolls))):.0f} deg, {math.degrees(max(steps)):.0f} a sample at most")
