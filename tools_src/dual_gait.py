"""How a man goes with a weapon in each hand: the whole body of a walk, a run and a sprint, told by how far each part
turns along the stride. Measured from the front, from the side and from behind on a man with a blade in each hand (Cal
Kestis, Star Wars Jedi: Survivor) and on the knight of Elden Ring in its power stance; the way of moving only.

What makes it a man's, seen from the front: the feet come down a hand apart and not one before the other, the knees soft;
the weight goes over the foot that stands and the shoulders go there with it, more than the hips do; the chest hardly
turns against the hips; the arms hang open, away from the ribs, and swing from the shoulder. The blade goes with the
forearm, a little under its square, so the wrist never looks broken: it does not hang still in the air while the arm moves.

The runs the game had turn the chest 60 degrees to either side at every step; with two swords that is a flail. So the
trunk of these is made again too, over the legs of tools_src/hero_strides.py.

Angles are in degrees here. Used by tools_src/dual_steps.py.
"""

import numpy as np

from clip_poses import SIDES, Pose, Rig, about, carried, times, unit
from hero_strides import COMES_DOWN
from sword_flow import TRUNK, stepping
from twin_pose import closed, held, leaned, rested, through, way_of

# from the shoulder to the elbow and from it to the wrist, and from the heel to the root of the toes (m)
UPPER, LOWER, HEEL = 0.251, 0.24, 0.19


def wave(stride: float, late: float = 0.0) -> float:
    """1 at that moment of the stride, -1 half a stride from it."""
    return float(np.cos(2.0 * np.pi * (stride - late)))


class Arm:
    """One arm along the stride. Each part is (how it hangs, how far it goes to either side of that, how much of the stride
    late): swing, of the whole arm about the line of the shoulders, ahead; ahead and out, of the upper arm from hanging
    straight; inward, of the elbow, which at 0 bends straight ahead; bend, of the elbow; thumb, of the forearm about
    itself, toward the middle of the body; under, of the blade below the square of the forearm, which is what the wrist
    bends. aim: where the blade points instead (to its own side, up, ahead), for a shaft, which goes level whatever the
    arm does."""

    PARTS = ("swing", "ahead", "out", "inward", "bend", "thumb", "under")

    def __init__(self, aim: tuple = None, **told):
        self.aim, self.told = aim, {part: told.get(part, (0.0, 0.0, 0.0)) for part in self.PARTS}

    def at(self, stride: float) -> list:
        """stride: 0 = the arm furthest back."""
        return [np.radians(rest - far * wave(stride, late)) for rest, far, late in self.told.values()]


def hung(pose: Pose, side: str, arm: Arm, stride: float, heading: float) -> Pose:
    """That arm from its shoulder at that moment of its stride, heading (rad, to his left) being where the chest looks."""
    swing, a, o, inward, bend, thumb, under = arm.at(stride)
    upper = np.array((np.sin(o) * np.cos(a), -np.cos(o) * np.cos(a), np.sin(a)))
    front = np.array((-np.sin(a) * np.sin(o), np.sin(a) * np.cos(o), np.cos(a)))
    front = np.cos(inward) * front + np.sin(inward) * np.cross(upper, front)
    fore, square = np.cos(bend) * upper + np.sin(bend) * front, np.cos(bend) * front - np.sin(bend) * upper
    square = np.cos(thumb) * square + np.sin(thumb) * np.cross(fore, square)
    blade = np.cos(under) * square + np.sin(under) * fore
    mirrored, turned, swung = np.array((way_of(side), 1.0, 1.0)), about((0, 1, 0), heading), about((1, 0, 0), -swing)
    hand, elbow, blade = (carried(turned, carried(swung, told) * mirrored) for told in (upper * UPPER + fore * LOWER, upper, blade))
    blade = blade if arm.aim is None else unit(np.array(arm.aim, float)) * mirrored

    return held(pose, side, pose.place(f"upperarm_{side}") + hand, elbow, blade)


class Carriage:
    """How the trunk and the arms go over the legs. lean, square, tilt: of the chest for good: thrown ahead, turned to his
    left, leaned to his left. turn: to either side along the stride, against the hips; side: over the foot that stands;
    nod: how much more it leans at each foot that comes down. arms: {side: Arm}. shrug: how far a shoulder goes with its
    arm. The head gives back all of it but a little."""

    def __init__(self, lean, square, tilt, turn, side, nod, arms, shrug):
        self.chest, self.turn, self.side, self.nod = np.radians((square, lean, tilt)), np.radians(turn), np.radians(side), np.radians(nod)
        self.arms, self.shrug = arms, np.radians(shrug)

    def borne(self, pose: Pose, hips: tuple, stride: float, middle: float) -> Pose:
        """The trunk, the head and the arms over hips already in place, which are turned so (as leaned() has it). middle:
        the moment of the stride at which the left foot has all the weight."""
        rest, at = pose.rig.rest_world[1], pose.rig.at
        hips = np.array(hips, float)
        chest = self.chest + (self.turn * wave(stride), self.nod * wave(2.0 * stride, 2.0 * middle - 0.5), self.side * wave(stride, middle))

        for bone, part in zip(TRUNK, (0.33, 0.66, 1.0)):
            pose.lay(bone, times(leaned(*(hips + (chest - hips) * part)), rest[at[bone]]))

        for bone, kept in (("neck_01", 0.5), ("Head", 0.06)):
            pose.lay(bone, times(leaned(*(chest * kept)), rest[at[bone]]))

        for side in SIDES:
            swing = stride + (0.0 if side == "l" else 0.5)
            rested(pose, side)
            pose.bend(f"clavicle_{side}", (0, 1, 0), way_of(side) * self.shrug * wave(swing))
            hung(pose, side, self.arms[side], swing, chest[0])

        return pose


class Walk:
    """The legs of a walk. metres: of a stride; stands: how much of it each foot is on the ground; lands: how far ahead of
    the hips the root of the toes comes down; hips: (height, how much they go up and down, how far over the foot that
    stands); square, turn, lean, drop: of the hips: turned to his left for good, to either side with the leg that goes
    ahead, thrown ahead, down on the side of the leg in the air; feet: (how far each from the middle, toes out)."""

    def __init__(self, metres, stands, lands, hips, square, turn, lean, drop, feet):
        self.metres, self.stands, self.lands, self.hips = metres, stands, lands, hips
        self.square, self.turn, self.lean, self.drop = np.radians((square, turn, lean, drop))
        self.wide, self.out = feet[0], np.radians(feet[1])
        self.middle = 0.5 * stands - 0.02
        # the heel up along the stride, from the moment it comes down: it strikes, the foot goes flat, stays, rolls over the
        # toes and folds; and how high the root of the toes goes in the air
        end = stands
        self.heel = tuple((at, (np.radians(turned),)) for at, turned in (
            (end - 1.0, 54.0), (end - 0.92, 70.0), (end - 0.81, 34.0), (-0.12, -6.0), (0.0, -18.0), (0.07, 0.0), (0.34, 0.0),
            (0.48, 20.0), (end, 54.0), (end + 0.08, 70.0), (end + 0.19, 34.0), (0.88, -6.0), (1.0, -18.0), (1.07, 0.0),
        ))
        self.high = tuple((at, (up,)) for at, up in ((end, 0.0), (end + 0.08, 0.05), (end + 0.17, 0.065), (0.9, 0.055), (1.0, HEEL * np.sin(np.radians(18.0)))))

    def foot(self, at: float) -> tuple:
        """(up, ahead, heel up) of the root of the toes, at of the stride since its heel came down."""
        heel = float(through(self.heel, at)[0])

        if at <= self.stands:
            # over the heel, then flat, then over the toes
            up = HEEL * np.sin(max(-heel, 0.0))

            return up, self.lands - self.metres * at - HEEL * (1.0 - np.cos(min(heel, 0.0))), heel

        air = 1.0 - self.stands
        share = (at - self.stands) / air
        left, pace = self.lands - self.metres * self.stands, -self.metres * air
        square, cube = share * share, share**3
        ahead = (2 * cube - 3 * square + 1) * left + (cube - 2 * square + share) * pace + (3 * square - 2 * cube) * self.lands + (cube - square) * pace

        return float(through(self.high, at)[0]), ahead - HEEL * (1.0 - np.cos(np.radians(18.0))) * share, heel

    def posed(self, rig: Rig, grip: Pose, stride: float, way: Carriage) -> Pose:
        """stride: 0 = the left heel comes down. grip: whose fists it has."""
        height, bob, sway = self.hips
        hips = (sway * wave(stride, self.middle), height - bob * wave(2.0 * stride, 0.1), -0.03)
        square = (self.square - self.turn * wave(stride), self.lean, -self.drop * wave(stride, self.middle - 0.04))
        feet = {}

        for side in SIDES:
            up, ahead, heel = self.foot((stride - (0.0 if side == "l" else 0.5)) % 1.0)
            feet[side] = (self.wide * way_of(side), up, ahead, self.out * way_of(side), heel)

        pose = grip.copy()
        stepping(pose, np.array(hips), times(leaned(*square), rig.rest_world[1][rig.at["pelvis"]]), feet)

        return way.borne(pose, square, stride, self.middle)


def running(legs: Pose, grip: Pose, gait, stride: float, way: Carriage) -> Pose:
    """The legs of a run (hero_strides.posed, at that moment of its stride) under the trunk and the arms of way."""
    middle = COMES_DOWN + gait.stands * 0.5
    hips = (-gait.turn * wave(stride), 0.16, -0.05 * wave(stride, middle))

    return way.borne(closed(legs, grip), hips, stride, middle)
