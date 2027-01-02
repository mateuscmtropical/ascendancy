"""The arm that waits while the other hand's weapon strikes alone (tools_src/twin_solo.py; the swords', tools_src/sword_flow.py):
it hangs from its shoulder as in the stance of two weapons (tools_src/dual_steps.py), a little late and turning only in part
with the chest, with the point of its blade off the ground however deep he goes, and gives way to the blade that strikes. A
blade that the stance has across him waits open, out of the way of his legs, and comes across again as he goes home.
"""

import numpy as np

from clip_poses import SIDES, Pose, about, carried, ease, slerp, unit
from sword_flow import heading
from twin_pose import at_least, blade_of, faced, held, rested, way_of

# how much of what the chest turns the waiting arm turns, out to its own side and in across him, how late it is (s), and how
# long before the end it has caught up (s)
OUTWARD, INWARD, LATE, CAUGHT_UP = 0.7, 0.35, 0.06, 0.25
# when the blade that strikes comes down on the side of the other one (as far along it as ALONG, from here to there, m), this
# one gives way to it: its blade is lifted so much and its hand goes so far back (m)
ALONG, OVER_THERE, GIVES_WAY = 0.6, (0.05, 0.45), (0.85, 0.2)
# the longest of the waiting weapons (m) and how far over the ground its point stays, or as far as in the stance if that is
# nearer: he leans in the game (StrikeShape)
LONGEST, CLEAR = 1.42, 0.08
# a clip that goes on from another, or from the stance, leaves the way the arm was there within this long (s)
LEAVES = 0.13
# an arm whose blade is further across him than ACROSS waits open: its hand from its shoulder, where its elbow and its blade
# point, out to its own side, up and ahead; and it is as in the stance again within CLOSES (s) at the end
ACROSS, OPEN, CLOSES = -0.4, ((0.183, -0.35, 0.145), (0.7, -0.7, -0.1), (0.25, -0.22, 0.94)), 0.3


class Stance:
    """The guard he comes from and goes to, with each hand told from its shoulder: as it is there, and as it waits."""

    def __init__(self, pose: Pose):
        self.pose, self.chest, self.hips, self.clear = pose, faced(pose), heading(pose, "pelvis")[0], {}
        self.arms, self.waits = {}, {}

        for side in SIDES:
            shoulder, elbow, hand = (pose.place(f"{bone}_{side}") for bone in ("upperarm", "lowerarm", "hand"))
            blade = blade_of(pose, side)[1]
            self.arms[side] = self.waits[side] = (hand - shoulder, unit(elbow - shoulder), blade)

            if blade[0] * way_of(side) < ACROSS:
                self.waits[side] = tuple(np.array(part) * (way_of(side), 1.0, 1.0) for part in OPEN)

            self.clear[side] = min(CLEAR, hand[1] + blade[1] * LONGEST)


def gone_round(poses: list, chest: np.ndarray, stance: Stance) -> np.ndarray:
    """How far the hips have taken him round (rad), in a cut that goes all the way; nothing in the others."""
    if abs(chest[-1]) < np.pi:
        return np.zeros(len(poses))

    hips = np.unwrap([heading(pose, "pelvis")[0] for pose in poses]) - stance.hips

    return hips + 2.0 * np.pi * round((chest[0] - hips[0]) / (2.0 * np.pi))


def followed(turns: np.ndarray, rate: float) -> np.ndarray:
    """What an arm turns that comes after the chest."""
    share, late, last = 1.0 - np.exp(-1.0 / (rate * LATE)), [turns[0]], len(turns) - 1

    for turn in turns[1:]:
        late.append(late[-1] + (turn - late[-1]) * share)

    here = np.array([ease(at, last - CAUGHT_UP * rate, last) for at in range(len(turns))])

    return np.array(late) + (turns - np.array(late)) * here


def in_its_way(poses: list, side: str, round_by: np.ndarray, rate: float) -> np.ndarray:
    """How much the blade that strikes is over on the side of the arm that waits, from a little before it gets there."""
    other, over = "l" if side == "r" else "r", []

    for pose, turn in zip(poses, round_by):
        hilt, way = blade_of(pose, other)
        over.append(ease(carried(about((0, 1, 0), -turn), hilt + way * ALONG - pose.place("pelvis"))[0] * way_of(side), *OVER_THERE))

    bell = np.hanning(round(rate / 6.0) | 1)

    return np.convolve(np.pad(over, len(bell) // 2, mode="edge"), bell / bell.sum(), "valid")


def waiting(poses: list, side: str, stance: Stance, rate: float, gives: tuple = GIVES_WAY, aside: tuple = (), before: Pose = None) -> list:
    """These poses with that arm as it waits. rate: how many of them a second. gives: as GIVES_WAY. aside: where it goes
    further out of the way, each (from this frame to that one (of 30 a second), and home from this one to that, its hand so
    far (out, up, ahead; m), its elbow turned so far to his left (rad)). before: the pose they go on from, if it is known."""
    chest = np.unwrap([faced(pose) for pose in poses]) - stance.chest
    round_by = gone_round(poses, chest, stance)
    own = chest - round_by
    turns = followed(round_by + np.where(own * way_of(side) > 0.0, OUTWARD, INWARD) * own, rate)
    rig, last = stance.pose.rig, len(poses) - 1
    fingers, arm = ([rig.at[bone] for bone in rig.children(f"{bone}_{side}")] for bone in ("hand", "clavicle"))

    for at, (pose, turn, over) in enumerate(zip(poses, turns, in_its_way(poses, side, round_by, rate))):
        turned, move, bend = about((0, 1, 0), turn), np.array((0.0, 0.0, -gives[1] * over)), 0.0
        home = ease(at, last - CLOSES * rate, last)
        spot, elbow, blade = (one + (other - one) * home for one, other in zip(stance.waits[side], stance.arms[side]))

        for out, back, way, angle in aside:
            share = ease(at * 30.0 / rate, *out) - ease(at * 30.0 / rate, *back)
            move, bend = move + np.array(way) * (way_of(side), 1.0, 1.0) * share, bend + angle * share

        hand = rested(pose, side).place(f"upperarm_{side}") + carried(turned, spot + move)
        way = carried(turned, unit(blade)) + (0.0, gives[0] * over, 0.0)
        high = at_least(way[1], min((stance.clear[side] - hand[1]) / LONGEST, 0.0))
        flat = unit(way * (1.0, 0.0, 1.0)) * np.sqrt(max(1.0 - high * high, 0.0))
        held(pose, side, hand, carried(about((0, 1, 0), turn + bend), elbow), flat + np.array((0.0, high, 0.0)))
        pose.turns[fingers[1:]] = stance.pose.turns[fingers[1:]]

        if before is not None and at < LEAVES * rate:
            for bone in arm:
                pose.turns[bone] = slerp(before.turns[bone], pose.turns[bone], ease(at, 0.0, LEAVES * rate))

        pose.touch()

    return poses
