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

from build_combat_animations import LIMBS, SIDES, SPINE, Rig, bend_point, settle_offset, stops, turn

FRAMES_PER_SECOND = 30
# samples per key frame of the authored clips (the file is exported at FRAMES_PER_SECOND * SUBSTEPS)
SUBSTEPS = 2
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
CUT_FOLD_DEGREES = 30.0
ELBOW_SWING_DEGREES = 50
ELBOW_HOME_DEGREES = 6.0
# the most the elbow turns from one sample to the next
ELBOW_STEP_DEGREES = 8
# In a cut the blade turns round the forearm (the forearm's own twist) no faster than this a sample: a blade that
# sweeps across the forearm's line goes round the wrist's limit instead of jumping to its other side.
FOREARM_TWIST_DEGREES = 45.0
# Channels that are directions, not places (the blade, the buckler's face): they turn on the sphere between keys,
# never through a short vector, which flips the sword in the hand within a frame.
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
HILT_SPACING = 0.0875
# a two-handed clip whose left hand is left further than this from the hilt is a failed bake
MAX_OFF_GAP = 0.02
# How a clip holds the weapons: sword and buckler; sword alone, the left arm free; both hands on the hilt.
SHIELD, FREE, TWO_HANDS = "shield", "free", "two_hands"
# The buckler alone (the right hand a fist: solved as SHIELD, drawn without the sword) and the buckler in both hands
# (the right hand on its rim, RIM_REACH to the right of the left fist that holds it by the middle).
SHIELD_ONLY, SHIELD_TWO_HANDS = "shield_only", "shield_two_hands"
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
    and over the top."""
    routed = [keys[0]]

    for (t1, p1), (t2, p2) in zip(keys, keys[1:]):
        if p1.angle(p2, 0.0) > math.radians(WIDE_TURN_DEGREES):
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


def elbow_swing(shoulder: Vector, elbow: Vector, wrist: Vector, aim: Vector, fold_degrees: float, last: float | None) -> float:
    """The turn (degrees) of the elbow round the shoulder-wrist line that leaves the blade within the wrist's bend
    (fold_degrees toward the elbow, WRIST_BEND_DEGREES away from it), as far as ELBOW_SWING_DEGREES: the one
    closest to the last sample's turn on its way home (ELBOW_HOME_DEGREES a sample), so the elbow never jumps.
    Without it a blade that sweeps across the forearm's line jumps from one side of the wrist's limit to the
    other and the hand flips half a turn within a frame."""
    axis = (wrist - shoulder).normalized()
    centre = shoulder + axis * (elbow - shoulder).dot(axis)
    spoke = elbow - centre
    length = (wrist - elbow).length
    # blade along the forearm with the elbow turned by t: steady - cosine * cos(t) - sine * sin(t)
    steady = aim.dot(wrist - centre) / length
    cosine, sine = aim.dot(spoke) / length, aim.dot(axis.cross(spoke)) / length
    floor, ceiling = -math.sin(math.radians(fold_degrees)), math.sin(math.radians(WRIST_BEND_DEGREES))
    # the first sample of a clip takes the smallest turn there is: the pose a chained cut starts from is the
    # same whatever came before
    step = ELBOW_STEP_DEGREES if last is not None else 2 * ELBOW_SWING_DEGREES
    last = last or 0.0
    wanted = math.copysign(max(abs(last) - ELBOW_HOME_DEGREES, 0.0), last)

    def cost(turn: int) -> tuple:
        along = steady - cosine * math.cos(math.radians(turn)) - sine * math.sin(math.radians(turn))

        return (max(floor - along, along - ceiling, 0.0), abs(turn - wanted))

    lowest = max(round(last) - step, -ELBOW_SWING_DEGREES)
    highest = min(round(last) + step, ELBOW_SWING_DEGREES)

    return float(min(range(lowest, highest + 1), key=cost))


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
        self.relaxed = {name: quaternion.to_matrix().to_4x4() for name, quaternion in (relaxed_fingers or {}).items()}
        self.hold = SHIELD
        # how far the left hand was left from the hilt at worst, in the clip being baked (TWO_HANDS)
        self.off_gap = 0.0
        self.chest_point = self.guard["spine_03"].inverted() @ ((shoulders[0] + shoulders[1]) / 2.0)
        self.heel = {side: self.joint[f"foot_{side}"] - self.joint[f"ball_{side}"] for side in SIDES}
        # how far the worst leg target was out of reach, per clip being baked
        self.overreach = 0.0
        # per solved frame of the clip being baked: (blade along the forearm, the sword hand's turn)
        self.wrist_log = []
        # how far the blade may fold toward the elbow in the clip being baked (bake sets CUT_FOLD_DEGREES in a cut)
        self.fold_degrees = WRIST_BEND_DEGREES
        # the elbow's turn at the last solved sample (elbow_swing)
        self.swing = None
        self.last_aim = None

    def solve(self, pose: dict, core: dict | None = None, swinging: tuple = ()) -> dict:
        world = self.core_from(core, swinging) if core else self.solve_core(pose)
        chest_turn = world["spine_03"].to_3x3().normalized() @ self.guard_turn["spine_03"].transposed()
        chest = placed(world["spine_03"] @ self.chest_point, chest_turn)

        for name in self.bones:
            if name in world:
                continue

            world[name] = world[self.parent[name]] @ self.rest_local[name] @ self.fingers_of(name)

            if name.startswith("upperarm"):
                self.solve_arm(name[-1], pose, world, chest)

            if name.startswith("thigh"):
                self.solve_leg(name[-1], pose, world)

        if self.hold == TWO_HANDS:
            blade = world["hand_r"].to_3x3().col[2].normalized()
            self.solve_second_hand("l", world["hand_r"] @ MAIN_GRIP - blade * HILT_SPACING, blade, pose, world, chest)

        if self.hold == SHIELD_TWO_HANDS:
            # the face of the buckler is where the keys aim it (the left hand may have been held short by the wrist)
            face = (chest.to_3x3() @ pose["face"]).normalized()
            across = face.cross(UP).normalized()
            self.solve_second_hand("r", world["hand_l"] @ OFF_GRIP + across * RIM_REACH, across.cross(face), pose, world, chest)

        return world

    def fingers_of(self, name: str) -> Matrix:
        grip = self.relaxed if self.hold == FREE and name.endswith("_l") else self.grip

        return grip.get(name, Matrix.Identity(4))

    def solve_second_hand(self, side: str, point: Vector, blade: Vector, pose: dict, world: dict, chest: Matrix) -> None:
        """The arm that follows the other one, after it is solved: its palm on `point`, the hand turned as a sword
        hand along `blade` (thumb toward it, the forearm square to it as far as it can). TWO_HANDS: the left palm on
        the hilt HILT_SPACING below the sword hand. SHIELD_TWO_HANDS: the right palm on the rim of the buckler."""
        upper, lower, hand = LIMBS[f"hand_{side}"]
        grip = OFF_GRIP if side == "l" else MAIN_GRIP
        shoulder = world[upper].translation.copy()
        pole = chest.to_3x3() @ pose[f"elbow_{side}"]
        forearm = (point - shoulder).normalized()

        # the wrist sits off the point by the palm, and the palm turns with the forearm: a few rounds settle both
        for _ in range(6):
            hand_turn = sword_hand(blade, forearm)
            target = point - hand_turn @ grip
            elbow, wrist = bend_point(shoulder, target, *self.lengths[f"hand_{side}"], pole)
            forearm = (wrist - elbow).normalized()

        hinge = (elbow - (shoulder + wrist) / 2.0).cross(wrist - shoulder)
        self.off_gap = max(self.off_gap, (wrist + hand_turn @ grip - point).length)
        world[upper] = placed(shoulder, frame_from(hinge, elbow - shoulder))
        world[lower] = placed(elbow, frame_from(hinge, forearm))
        world[hand] = placed(wrist, hand_turn)

        # the fingers were carried by the hand of the first pass
        for name in self.bones:
            if name.endswith(f"_{side}") and any(word in name.lower() for word in FINGER_WORDS):
                world[name] = world[self.parent[name]] @ self.rest_local[name] @ self.fingers_of(name)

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
        elbow, wrist = bend_point(shoulder, chest @ pose[wrist_channel], *self.lengths[f"hand_{side}"], pole)
        aim = (chest.to_3x3() @ pose[aim_channel]).normalized()

        if side == "r" and self.fold_degrees < WRIST_BEND_DEGREES:
            self.swing = elbow_swing(shoulder, elbow, wrist, aim, self.fold_degrees, self.swing)
            swing = Matrix.Rotation(math.radians(self.swing), 3, wrist - shoulder)
            elbow = shoulder + swing @ (elbow - shoulder)

        hinge = (elbow - (shoulder + wrist) / 2.0).cross(wrist - shoulder)
        forearm = (wrist - elbow).normalized()
        aim = within_wrist(aim, forearm, self.fold_degrees if side == "r" else WRIST_BEND_DEGREES)

        if side == "r" and self.fold_degrees < WRIST_BEND_DEGREES:
            aim = twist_limited(aim, forearm, self.last_aim)
            self.last_aim = aim.copy()

        world[upper] = placed(shoulder, frame_from(hinge, elbow - shoulder))
        world[lower] = placed(elbow, frame_from(hinge, forearm))
        world[hand] = placed(wrist, HAND_TURN[side](aim, forearm))

        if side == "r":
            self.wrist_log.append((aim.dot(forearm), world[hand].to_3x3()))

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


def lead_at(channel: str, frame: float, last: float, pinned: tuple = ()) -> float:
    """How many frames the channel runs ahead at this frame: all of LEAD_FRAMES mid-clip, none at either end nor on
    a pinned frame (the frame the next cut starts from)."""
    ramp = min(frame / LEAD_RAMP_FRAMES, (last - frame) / LEAD_RAMP_FRAMES, 1.0, *(abs(frame - pin) / LEAD_RAMP_FRAMES for pin in pinned))

    return LEAD_FRAMES.get(channel, 0.0) * max(ramp, 0.0)


def follow_through(stops_found: list, frame: float, share: float) -> Vector:
    """The swing past each stop (build_combat_animations.settle_offset), in frames."""
    return settle_offset(stops_found, frame, share, SETTLE_PERIOD_FRAMES, SETTLE_DECAY_FRAMES)


def authored_at(channel: str, keys: list, frame: float, last: float, stops_found: list, pinned: tuple = ()) -> Vector:
    """A channel of an authored clip at a frame: led or trailing, swung round the shoulder, with its follow-through."""
    at = min(max(frame + lead_at(channel, frame, last, pinned), 0.0), last)
    value = arced(keys, at, ARC_PIVOTS[channel]) if channel in ARC_PIVOTS else channel_at(channel, keys, at)

    return value + follow_through(stops_found, at, SETTLE_SHARE.get(channel, 0.0))


def bake(rig: SwordRig, name: str, keys: list, core_frames: list | None = None, swinging: tuple = (), cut: bool = False, pinned: tuple = (), hold: str = SHIELD) -> None:
    """One action of the clip, a key per frame on every bone. With core_frames the clip lasts as long as they do
    and loops with them (first frame = last); the arms of the `swinging` sides swing as in them. A `cut` turns its
    blade through the front (over_the_front). An authored clip (no core_frames) is keyed SUBSTEPS times a frame
    with the overlap, arcs and follow-through of authored_at."""
    action = bpy.data.actions.new(name)
    channels = channel_keys(keys, cut)

    action.use_fake_user = True
    rig.armature.animation_data.action = action
    rig.overreach = 0.0
    rig.off_gap = 0.0
    rig.hold = hold
    rig.wrist_log = []
    rig.fold_degrees = CUT_FOLD_DEGREES if cut else WRIST_BEND_DEGREES
    rig.swing = None
    rig.last_aim = None

    if core_frames:
        bake_carried(rig, channels, core_frames, swinging)
        last = len(core_frames) - 1
    else:
        last = keys[-1][0]
        bake_authored(rig, channels, last, pinned)

    rig.armature.animation_data.action = None
    print(f"CLIP {name}: {last / FRAMES_PER_SECOND:.2f} s, leg overreach {rig.overreach:.3f} m")
    print_wrist(name, rig.wrist_log)

    if hold in (TWO_HANDS, SHIELD_TWO_HANDS):
        print(f"GRIP {name}: second hand off its grip by up to {rig.off_gap * 100.0:.1f} cm" + (" FAILED" if rig.off_gap > MAX_OFF_GAP else ""))


def print_wrist(name: str, log: list) -> None:
    """How far the blade folds toward the elbow (-1 = along the forearm, back) and away from it, and the biggest
    turn of the sword hand between two samples: a flip of the blade in the fist shows as a turn near 180."""
    if not log:
        return

    folds = [fold for fold, _ in log]
    turns = [math.degrees((a.inverted() @ b).to_quaternion().angle) for (_, a), (_, b) in zip(log, log[1:])] or [0.0]

    print(f"WRIST {name}: blade along forearm {min(folds):+.2f} (sample {folds.index(min(folds))}) .. {max(folds):+.2f}, "
          f"hand turn per sample up to {max(turns):.0f} deg (sample {turns.index(max(turns))})")


def bake_carried(rig: SwordRig, channels: dict, core_frames: list, swinging: tuple) -> None:
    for frame, core in enumerate(core_frames):
        pose = {channel: channel_at(channel, own_keys, frame) for channel, own_keys in channels.items()}

        rig.apply(rig.solve(pose, core, swinging), frame)


def bake_authored(rig: SwordRig, channels: dict, last: float, pinned: tuple = ()) -> None:
    found = {channel: stops(own_keys) if channel in SETTLE_SHARE else [] for channel, own_keys in channels.items()}

    for step in range(round(last * SUBSTEPS) + 1):
        frame = step / SUBSTEPS
        pose = {channel: authored_at(channel, own_keys, frame, last, found[channel], pinned) for channel, own_keys in channels.items()}

        rig.apply(rig.solve(pose), frame)
