"""From where one blow of the great sword stops to where the next one is wound up (`<next>_from_<before>`, BossBody.perform).

His feet change places one after the other under hips that come up to let them by, and the blade is carried round, not through:
of the ways it could go (over a shoulder, low by his side, before him) the one that costs least is taken, for its weight, for
what it would go through and for the ground.
"""

from typing import NamedTuple

import numpy as np

import two_hands
from clip_poses import SIDES, Pose, about, carried, ease, times
from sword_flow import Sources, frames_of, heading, nearest, off_the_floor, smooth, stepping, watching


class Held(NamedTuple):
    """A blow at one of its frames, as it is run out of or into."""

    pose: Pose
    # where his hips are and how they are turned (rad to his left)
    place: np.ndarray
    turn: float
    # by side: (to his left, over the ground, ahead, m; turn, heel, rad)
    feet: dict
    # both hands are on the hilt; how far (m) over the ground its point stays
    is_both: bool
    clear: float


# How high the hips are at least on the way (m), and how much higher than half way between the two poses.
PASSES, RISES = 0.62, 0.05
# When the first foot and the second one are on their way (parts of the link), and how high they go for how far they go (m).
FIRST, SECOND, LIFT, SHUFFLE = (0.0, 0.52), (0.44, 0.94), 0.13, 0.12
# The body goes before the blade does: the parts of the link each of them takes.
BODY, ARMS = (0.0, 0.86), (0.06, 1.0)
# Where the blade may pass half way: the sword hand from its shoulder and the way of the blade, as his chest is turned then
# (to his left, up, ahead).
BY = {
    "low": ((-0.16, -0.4, 0.14), (-0.35, -0.45, 0.8)),
    "behind": ((-0.2, -0.36, -0.2), (-0.35, -0.35, -0.85)),
    "side": ((-0.42, -0.16, 0.08), (-0.97, 0.05, 0.2)),
    "before": ((0.12, -0.2, 0.36), (-0.15, 0.95, 0.25)),
    "across": ((0.32, -0.22, 0.28), (0.8, -0.3, 0.5)),
    "right shoulder": ((-0.14, 0.1, 0.2), (-0.1, 0.55, -0.83)),
    "left shoulder": ((0.3, 0.12, 0.28), (0.5, 0.6, -0.6)),
    "over": ((0.06, 0.4, 0.14), (-0.1, 0.85, -0.5)),
}
ELBOW = (-0.6, -0.5, -0.4)
# How much of the link is gone when the blade is there.
WHEN = (0.4, 0.5, 0.6)
# What a way costs: how far (m) it is inside of him or of the ground, and what it speeds up and slows down (m a frame each frame).
INSIDE, AWAY, HEAVY = 400.0, 0.04, 1.0


def way_of(turn: float) -> float:
    """The same turn, from half a turn to his right to half a turn to his left."""
    return float((turn + np.pi) % (2.0 * np.pi) - np.pi)


def feet_between(start: Held, end: Held, share: float) -> dict:
    """The one that has further to go leaves first."""
    ways = {side: np.subtract(end.feet[side], start.feet[side]) for side in SIDES}
    first = max(SIDES, key=lambda side: np.hypot(ways[side][0], ways[side][2]))
    feet = {}

    for side, way in ways.items():
        way[3] = way_of(way[3])
        when, far = FIRST if side == first else SECOND, np.hypot(way[0], way[2])
        own = ease(share, *when)
        foot = start.feet[side] + way * own
        foot[1] += LIFT * min(1.0, far / 0.5) * np.sin(np.pi * own) if far > SHUFFLE else 0.0
        # the toes hang on the way and the heel lands first
        foot[4] += 0.35 * min(1.0, far / 0.5) * np.sin(np.pi * min(1.0, own * 1.6))
        feet[side] = foot

    return feet


def hips_between(start: Held, end: Held, share: float) -> tuple:
    half = (start.place + end.place) / 2.0
    half[1] = max(half[1] + RISES, PASSES)
    keys = tuple((when, (*place, turn)) for when, place, turn in (
        (0.0, start.place, start.turn), (0.5, half, start.turn + way_of(end.turn - start.turn) * 0.5), (1.0, end.place, start.turn + way_of(end.turn - start.turn)),
    ))
    found = np.array([smooth(tuple((key[0], key[1][axis]) for key in keys))(ease(share, *BODY)) for axis in range(4)])

    return found[:3], found[3]


def through(start: Pose, end: Pose, by: str, when: float) -> "Callable":
    """The trunk and the arms at any part of the link, with the blade going by there."""
    half = start.mixed(end, 0.5)

    if by:
        turn = about((0, 1, 0), heading(half, "spine_03")[0])
        place, blade = (carried(turn, np.array(value, float)) for value in BY[by])
        half.hand("r", half.place("upperarm_r") + place, carried(turn, np.array(ELBOW)), blade)

    row, way = (start, half, end), smooth(((0.0, 0.0), (0.12, 0.12), (when, 1.0), (0.88, 1.88), (1.0, 2.0)))

    def at(share: float) -> Pose:
        place = way(ease(share, *ARMS) * 0.35 + float(np.clip((share - ARMS[0]) / (ARMS[1] - ARMS[0]), 0.0, 1.0)) * 0.65)
        near, far = row[0].mixed(row[1], place), row[1].mixed(row[2], place - 1.0)

        # one runs into the other about the middle, so that the blade does not stop there
        return near.mixed(far, ease(place, 0.45, 1.55))

    return at


def linked(sources: Sources, start: Held, end: Held, length: float, blade: float, by: str, when: float, frames: np.ndarray) -> list:
    """The link at these frames, with the blade going by there."""
    arms, poses = through(start.pose, end.pose, by, when), []

    for t in frames:
        share = t / length

        if share <= 0.0 or share >= 1.0:
            poses.append((end if share >= 1.0 else start).pose.copy())
            continue

        place, turn = hips_between(start, end, share)
        hips = times(about((0, 1, 0), turn), sources.rig.rest_world[1][sources.rig.at["pelvis"]])
        poses.append(watching(stepping(arms(share), place, hips, feet_between(start, end, share)), 0.85 * ease(share, 0.0, 0.2) * ease(1.0 - share, 0.0, 0.2)))

    return poses


def cost(poses: list, blade: float) -> float:
    """What carrying the sword that way costs."""
    tips = np.array([pose.place("hand_r") + carried(pose.turn("hand_r"), np.array((0.0, 0.08, blade))) for pose in poses])
    inside = [max(0.0, AWAY - min(nearest(pose, blade).values())) + max(0.0, AWAY - tip[1]) for pose, tip in zip(poses, tips)]
    pull = np.linalg.norm(np.diff(tips, n=2, axis=0), axis=1)

    return float(INSIDE * np.sum(np.square(inside)) + HEAVY * np.sum(np.square(pull)) + 0.1 * np.linalg.norm(np.diff(tips, axis=0), axis=1).sum())


def standing(pose: Pose) -> Held:
    """A pose of another clip of his, as he stands in it: no hand on the hilt of the great sword."""
    rest, feet = pose.rig.rest_world[0], {}

    for side in SIDES:
        place, (turn, up) = pose.place(f"ball_{side}"), heading(pose, f"foot_{side}")
        feet[side] = np.array((place[0], place[1] - rest[pose.rig.at[f"ball_{side}"]][1], place[2], turn, max(-up, 0.0)))

    return Held(pose, pose.place("pelvis").copy(), heading(pose, "pelvis")[0], feet, False, 0.0)


def link(sources: Sources, start: Held, end: Held, length: float, blade: float, is_heavy: bool) -> tuple:
    """(the way it goes, the poses of the link one for each key). What is not heavy goes straight there."""
    some = np.linspace(0.0, length, 15)
    ways = [(by, when) for by in ("", *BY) for when in WHEN] if is_heavy else [("", 0.5)]
    by, when = min(ways, key=lambda way: cost(linked(sources, start, end, length, blade, *way, some), blade))
    frames = frames_of(length)
    poses = linked(sources, start, end, length, blade, by, when, frames)
    clears = [start.clear + (end.clear - start.clear) * ease(t / length, 0.0, 0.4) for t in frames]
    poses = [off_the_floor([pose], blade, clear)[0] for pose, clear in zip(poses, clears)]

    if start.is_both and end.is_both:
        poses = two_hands.again(poses, sources.guards["_2H"])

    return f"{by or 'straight'} {when}", poses
