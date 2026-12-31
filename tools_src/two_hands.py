"""Both hands on the hilt of a sword that one hand swings: the left palm goes under the right one, where the two-handed
clips of the game have it (sword_rig.py, HILT_SPACING), and the hilt comes to where both arms reach it, in front of the chest.
The way of the blade and of its edge stays the one of the clip, and the fists do not turn round the hilt: the elbows are the
ones that go where the wrists are least wrung, found for the whole cut at once so that none of them swings about.
"""

import numpy as np

from clip_poses import SIDES, Pose, about, back, between, carried, ease, slerp, times, unit

# where the hilt is in each hand (in its own axes, m) and how far apart the palms are on it, as in sword_rig.py
GRIP = {"r": np.array((-0.02, 0.08, 0.0)), "l": np.array((0.02, 0.08, 0.0))}
SPACING = 0.0875
KNUCKLES, BLADE = np.array((0.0, 1.0, 0.0)), np.array((0.0, 0.0, 1.0))
# how far (rad) round the hilt the left fist is from the right one
FIST = -1.3
# Where each elbow points for the way its arm goes, all in the axes of the chest: the first row, and what each axis of the
# way adds to it. Least squares over the two-handed clips of melee.glb: down and out with the hands in front, ahead with
# them at the other shoulder, out with them over the head.
ELBOW = {
    "l": np.array(((1.14, 0.35, -0.35), (0.83, 0.98, -0.69), (-0.01, 0.33, 0.48), (-0.18, -0.64, 0.36))),
    "r": np.array(((-1.15, 0.35, 0.19), (0.22, 0.04, 0.72), (0.28, -0.04, 0.44), (0.59, -1.21, -0.25))),
}
# How far (rad) from there an elbow may be. What costs one: that, the bend of the wrist, a forearm inside the body and the way
# from one key to the next.
AWAY = np.radians(np.arange(-150.0, 151.0, 6.0))
EASY, BENT, INSIDE, SLOW = 1.2, 0.9, 0.04, 0.16
# The body as the arms see it: from here to there (bone, place in its axes, m), and how far (m) from that line an arm stays.
TRUNK = (("spine_01", (0.0, 0.0, 0.0)), ("neck_01", (0.0, 0.0, 0.0)), 0.16)
HEAD = (("Head", (0.0, 0.03, 0.03)), ("Head", (0.0, 0.17, 0.02)), 0.15)
# The arms are never straighter than this part of their length, nor is a wrist under its shoulder nearer to it than this one:
# with the hand on the chest the elbow has nowhere to go, and the wrist is the one that bends.
STRAIGHT, FOLDED = 0.965, 0.55
# How far (m) ahead of the middle of the chest the left palm stays, by how high over it: past the chest, past the face,
# and free over the head.
AHEAD = ((-0.5, 0.17), (0.1, 0.17), (0.3, 0.1), (0.46, 0.05), (0.6, -0.12))
# a limit gives way over this (m) instead of stopping the hilt at once, and holds this many times more than the hilt pulls
SOFT, HOLD = 0.01, 600.0
# what is left of the length of an arm after that (part of it), and how many times the way of the hilt is made even
REACHED, SETTLED = 0.98, 4
# and how much more than to its own place the hilt is pulled to where it was a key before
LATER = 1.0
# The left shoulder goes ahead and after its arm, by these parts of the length of its collar bone: in the clips it is drawn back
# with the free arm.
SHOULDER, FORWARD = 0.4, 0.2
# keys over which a way is smoothed, and over which the arms leave the pose before and come to the one after
EVEN, JOINED = 4, 20


def turn_of(axes: np.ndarray) -> np.ndarray:
    """The turn whose x, y and z are the columns of axes."""
    x, y, z = axes.T
    w = np.sqrt(max(0.0, 1.0 + x[0] + y[1] + z[2]))
    sides = (1.0 + x[0] - y[1] - z[2], 1.0 - x[0] + y[1] - z[2], 1.0 - x[0] - y[1] + z[2])
    signs = (y[2] - z[1], z[0] - x[2], x[1] - y[0])

    return unit(np.array([*(np.copysign(np.sqrt(max(0.0, side)), sign) for side, sign in zip(sides, signs)), w]))


def even(path: np.ndarray) -> np.ndarray:
    """The path smoothed along its keys, its ends where they are."""
    share = np.exp(-0.5 * (np.arange(-3 * EVEN, 3 * EVEN + 1) / EVEN) ** 2)

    return np.convolve(np.pad(path, 3 * EVEN, mode="reflect", reflect_type="odd"), share / share.sum(), mode="valid")


def chest_of(pose: Pose) -> np.ndarray:
    """How the chest is turned against how it rests: its axes."""
    return times(pose.turn("spine_03"), back(pose.rig.rest_world[1][pose.rig.at["spine_03"]]))


def arm_of(pose: Pose, side: str) -> tuple:
    """The length (m) of the upper arm and of the forearm."""
    rig = pose.rig

    return tuple(np.linalg.norm(rig.places[rig.at[f"{bone}_{side}"]]) for bone in ("lowerarm", "hand"))


def left_hand(pose: Pose) -> tuple:
    """Where the left wrist is, from the right one, and how that hand is turned, with the palm under the other one."""
    right = pose.turn("hand_r")
    blade = carried(right, BLADE)
    turn = times(about(blade, FIST), right)

    return carried(right, GRIP["r"]) - blade * SPACING - carried(turn, GRIP["l"]), turn


def with_shoulder(pose: Pose, share: float) -> Pose:
    """The left shoulder toward the hilt, with the chest, instead of where the clip has it."""
    places, turns = pose.rig.rest_world
    bone, chest = pose.rig.at["clavicle_l"], chest_of(pose)
    rest = unit(carried(chest, places[pose.rig.at["upperarm_l"]] - places[bone]))
    way = unit(pose.place("hand_r") - pose.place("clavicle_l"))
    aim = unit(rest + way * SHOULDER + carried(chest, np.array((0.0, 0.0, FORWARD))))
    there = times(between(rest, aim), times(chest, turns[bone]))

    return pose.lay("clavicle_l", slerp(pose.turn("clavicle_l"), there, share))


def outside(pose: Pose, points: np.ndarray, part: tuple) -> tuple:
    """How far (m) each point is from that part of the body, below 0 inside of it, and the way out."""
    (one, near), (other, far), thick = part
    low, high = pose.place(one) + carried(pose.turn(one), np.array(near)), pose.place(other) + carried(pose.turn(other), np.array(far))
    up = np.clip((points - low) @ (high - low) / ((high - low) @ (high - low)), 0.0, 1.0)
    away = points - low - up[..., None] * (high - low)
    apart = np.linalg.norm(away, axis=-1)

    return apart - thick, away / apart[..., None]


def brought(pose: Pose, before: np.ndarray) -> np.ndarray:
    """How far the hilt has to move for both arms to reach it and for it to be in front of him: the least of it, and near to
    what it moved a key before."""
    chest, hand, move = chest_of(pose), pose.place("hand_r"), before.copy()
    front = carried(chest, np.array((0.0, 0.0, 1.0)))
    ends = {"l": hand + left_hand(pose)[0], "r": hand}
    palm = hand + carried(pose.turn("hand_r"), GRIP["r"]) - carried(pose.turn("hand_r"), BLADE) * SPACING

    for _ in range(60):
        high, ahead = carried(back(chest), palm + move - pose.place("spine_03"))[1:]
        past, ways = [np.interp(high, *zip(*AHEAD)) - ahead], [-front]

        for side, end in ends.items():
            away = end + move - pose.place(f"upperarm_{side}")
            arm, far, under = sum(arm_of(pose, side)), np.linalg.norm(away), ease(-away[1], -0.1, 0.1)
            past += [far - arm * STRAIGHT, arm * FOLDED * under - far]
            ways += [away / far, -away / far]

        clear, out = outside(pose, np.array((palm, *ends.values())) + move, HEAD)
        past, ways = np.array([*past, *-clear]), np.array([*ways, *-out])
        given = np.sqrt(HOLD) * SOFT * np.logaddexp(0.0, past / SOFT)
        slope = np.sqrt(HOLD) * ways / (1.0 + np.exp(-past / SOFT))[:, None]
        step = np.linalg.solve((1.0 + LATER) * np.eye(3) + slope.T @ slope, move + (move - before) * LATER + slope.T @ given)
        # a long step goes past where the limits begin to give way, and back again
        move = move - step * min(1.0, 2.0 * SOFT / max(np.linalg.norm(step), 1e-9))

        if np.linalg.norm(step) < 1e-5:
            break

    return move


def joined(key: int, end: int, is_first: bool, is_last: bool) -> float:
    """How far a pose is from the ones before and after the cut: 1 when it is of the cut alone, as from its first key on when
    nothing comes before it, and to its last one when nothing comes after it."""
    return (1.0 if is_first else ease(key, 0.0, JOINED)) * (1.0 if is_last else 1.0 - ease(key, end - JOINED, end))


def within(pose: Pose, move: np.ndarray) -> np.ndarray:
    """The move of the hilt, no further than both arms reach."""
    hand = pose.place("hand_r")
    ends = {"l": hand + left_hand(pose)[0], "r": hand}

    for _ in range(4):
        for side, end in ends.items():
            away = end + move - pose.place(f"upperarm_{side}")
            move = move - away * max(0.0, 1.0 - sum(arm_of(pose, side)) * REACHED / np.linalg.norm(away))

    return move


def smoothed(poses: list, moves: np.ndarray, shares: list) -> np.ndarray:
    """The moves of the hilt even along the cut, each by its share (joined), and still where both arms reach it."""
    moves = moves * np.array(shares)[:, None]

    for _ in range(SETTLED):
        moves = np.array([within(pose, move) for pose, move in zip(poses, np.array([even(axis) for axis in moves.T]).T)])

    return moves


def circle(pose: Pose, side: str, wrist: np.ndarray) -> tuple:
    """The places an elbow may have with the wrist there: the middle of them, and the two ways across, the first one to where
    it is in the clips of two hands."""
    chest, shoulder = chest_of(pose), pose.place(f"upperarm_{side}")
    upper, lower = arm_of(pose, side)
    way, far = unit(wrist - shoulder), min(np.linalg.norm(wrist - shoulder), (upper + lower) * 0.999)
    usual = carried(chest, np.append(1.0, carried(back(chest), way)) @ ELBOW[side])
    usual = unit(usual - way * (usual @ way))
    along = (upper * upper + far * far - lower * lower) / (2.0 * far)
    wide = np.sqrt(max(upper * upper - along * along, 0.0))

    return shoulder + way * along, usual * wide, np.cross(way, usual) * wide


def costs(pose: Pose, side: str, wrist: np.ndarray, turn: np.ndarray) -> np.ndarray:
    """What each place of AWAY costs an elbow."""
    middle, usual, other = circle(pose, side, wrist)
    elbows = middle + np.cos(AWAY)[:, None] * usual + np.sin(AWAY)[:, None] * other
    forearms = wrist - elbows
    bend = np.arccos(np.clip(forearms @ carried(turn, KNUCKLES) / np.linalg.norm(forearms, axis=1), -1.0, 1.0))
    points = elbows[:, None] + forearms[:, None] * np.linspace(0.2, 1.0, 5)[None, :, None]
    inside = sum(np.maximum(-outside(pose, points, part)[0].min(axis=1), 0.0) ** 2 for part in (TRUNK, HEAD))

    return (AWAY / EASY) ** 2 + (bend / BENT) ** 2 + inside / INSIDE ** 2


def kept(pose: Pose, side: str) -> np.ndarray:
    """What it costs an elbow to be elsewhere than where the pose has it."""
    middle, usual, other = circle(pose, side, pose.place(f"hand_{side}"))
    now = pose.place(f"lowerarm_{side}") - middle

    return ((AWAY - np.arctan2(now @ other, now @ usual)) / 0.05) ** 2


def least(price: np.ndarray) -> np.ndarray:
    """The cheapest way through the rows of price, each step paying for how far it goes; even, and between the places too."""
    steps = ((AWAY[:, None] - AWAY[None]) / SLOW) ** 2
    best, came = price[0], []

    for row in price[1:]:
        ways = best[None] + steps
        came.append(ways.argmin(axis=1))
        best = row + ways.min(axis=1)

    at = [int(best.argmin())]

    for row in reversed(came):
        at.append(int(row[at[-1]]))

    return even(AWAY[at[::-1]])


def hinged(pose: Pose, side: str, elbow: np.ndarray, wrist: np.ndarray) -> dict:
    """How the upper arm and the forearm are turned with the elbow and the wrist there: it bends as a hinge, from the arm at
    rest, whose elbow points behind him."""
    rig, places = pose.rig, pose.rig.rest_world[0]
    shoulder = pose.place(f"upperarm_{side}")
    out, turns = elbow - (shoulder + wrist) * 0.5, {}

    def axes(way: np.ndarray, toward: np.ndarray) -> np.ndarray:
        way = unit(way)
        toward = unit(toward - way * (toward @ way))

        return np.stack((way, toward, np.cross(way, toward)), axis=1)

    for bone, end, way in ((f"upperarm_{side}", f"lowerarm_{side}", elbow - shoulder), (f"lowerarm_{side}", f"hand_{side}", wrist - elbow)):
        rest = axes(places[rig.at[end]] - places[rig.at[bone]], np.array((0.0, 0.0, -1.0)))
        turns[bone] = times(turn_of(axes(way, out) @ rest.T), rig.rest_world[1][rig.at[bone]])

    return turns


def rolled(turn: np.ndarray, other: np.ndarray, way: np.ndarray) -> float:
    """How far (rad) turn is rolled about way against other."""
    apart = times(turn, back(other))

    return float((2.0 * np.arctan2(apart[:3] @ way, apart[3]) + np.pi) % (2.0 * np.pi) - np.pi)


def forearm_roll(pose: Pose, side: str) -> float:
    """How far (rad) the forearm of the pose is rolled against its elbow."""
    elbow, wrist = pose.place(f"lowerarm_{side}"), pose.place(f"hand_{side}")

    return rolled(pose.turn(f"lowerarm_{side}"), hinged(pose, side, elbow, wrist)[f"lowerarm_{side}"], unit(wrist - elbow))


def arms_laid(made: list, side: str, ends: list, angles: np.ndarray, first: Pose | None, last: Pose | None) -> None:
    """The arm of each pose with its wrist and its elbow there. The forearm takes half of the roll of the hand, as a forearm
    does, on the way from how it is in the pose first (if any) to how it is in last (if any)."""
    hand, forearm = f"hand_{side}", f"lowerarm_{side}"
    bones, rolls = [], []

    for pose, end, angle in zip(made, ends, angles):
        wrist, turn = end[side]
        middle, usual, other = circle(pose, side, wrist)
        elbow = middle + usual * np.cos(angle) + other * np.sin(angle)
        turns = hinged(pose, side, elbow, wrist)
        rest, at = pose.rig.rest_world[1], pose.rig.at
        straight = times(turns[forearm], times(back(rest[at[forearm]]), rest[at[hand]]))
        bones.append((turns, unit(wrist - elbow), turn))
        rolls.append(rolled(turn, straight, unit(wrist - elbow)))

    rolls = even(np.unwrap(rolls)) * 0.5
    count = np.arange(len(rolls))
    came = np.array([1.0 - ease(key, 0.0, JOINED) for key in count]) * (forearm_roll(first, side) - rolls[0] if first else 0.0)
    goes = np.array([ease(key, count[-1] - JOINED, count[-1]) for key in count]) * (forearm_roll(last, side) - rolls[-1] if last else 0.0)

    for pose, (turns, way, turn), roll in zip(made, bones, rolls + came + goes):
        pose.lay(f"upperarm_{side}", turns[f"upperarm_{side}"])
        pose.lay(forearm, times(about(way, roll), turns[forearm]))
        pose.lay(hand, turn)


def on_hilt(poses: list, fingers: Pose, first: Pose | None, last: Pose | None) -> list:
    """The poses with the left hand closed on the hilt under the right one, its fingers as in fingers, and the hilt where both
    arms reach it. The arms start as in the pose first and end as in last, that have both hands on it already (none: as the
    cut has them)."""
    made = [pose.copy() for pose in poses]
    shares = [joined(key, len(made) - 1, first is None, last is None) for key in range(len(made))]
    moves = [np.zeros(3)]

    for pose, share in zip(made, shares):
        with_shoulder(pose, share)
        moves.append(brought(pose, moves[-1]))

    return with_arms(made, smoothed(made, np.array(moves[1:]), shares), fingers, first, last)


def again(poses: list, fingers: Pose) -> list:
    """The left hand on the hilt again, where the right one has been turned since: the hilt stays where it is."""
    made = [pose.copy() for pose in poses]

    return with_arms(made, np.array([within(pose, np.zeros(3)) for pose in made]), fingers, poses[0], poses[-1])


def with_arms(made: list, moves: np.ndarray, fingers: Pose, first: Pose | None, last: Pose | None) -> list:
    """These poses with the hilt so moved and both arms to it (on_hilt)."""
    ends = []

    for pose, move in zip(made, moves):
        away, turn = left_hand(pose)
        hand = pose.place("hand_r") + move
        ends.append({"r": (hand, pose.turn("hand_r")), "l": (hand + away, turn)})

    for side in SIDES:
        price = np.array([costs(pose, side, *end[side]) for pose, end in zip(made, ends)])
        price[0] += kept(first, side) if first else 0.0
        price[-1] += kept(last, side) if last else 0.0
        arms_laid(made, side, ends, least(price), first, last)

    for pose in made:
        for name in pose.rig.children("hand_l")[1:]:
            pose.turns[pose.rig.at[name]] = fingers.turns[pose.rig.at[name]]

        pose.touch()

    return made
