"""One pose of the hero with a weapon in each hand, told by where things are: the hips, the chest, both hands and both
feet. What tools_src/dual_steps.py and tools_src/twin_flow.py are written with, and what measures them.

Everything is seen from the ground under the middle of his body: (to his left, up, ahead), in metres; turns in radians.
"""

import numpy as np

from clip_poses import SIDES, Pose, Rig, about, back, between, carried, times, unit
from sword_flow import BODY, TRUNK, point_of, stepping

# where the handle is in the fist (WeaponHands.MAIN_GRIP_OFFSET), the thumb of each to its own side
HILT = {"r": np.array((-0.02, 0.08, 0.0)), "l": np.array((0.02, 0.08, 0.0))}
AHEAD = np.array((0.0, 0.0, 1.0))
# how far (rad) a forearm turns about itself to either side of the thumb toward the shoulder, and how much of that the
# forearm shows: the hand has the rest
TWIST, IN_THE_FOREARM = 2.5, 0.6


class Body:
    """hips: (left, up, ahead). square: (turned to his left, thrown forward, leaned to his left) of the hips; chest: the
    same of the chest. right, left: each hand, (where, where its elbow points, where its blade points). feet: {side:
    (left, high, ahead, turned to his left, heel up)}. look: where his eyes go (to his left, up)."""

    def __init__(self, hips, square, chest, right, left, feet, look=(0.0, 0.0)):
        self.hips, self.square, self.chest = hips, square, chest
        self.hands, self.feet, self.look = {"r": right, "l": left}, feet, look


def through(keys: tuple, moment: float) -> np.ndarray:
    """The values of (moment, values) at that moment, passing through each one without stopping at it (a monotone cubic)."""
    moments = np.array([key[0] for key in keys], float)
    table = np.array([np.ravel(key[1]) for key in keys], float)
    slopes = np.diff(table, axis=0) / np.diff(moments)[:, None]
    tangents = np.zeros_like(table)

    for at in range(1, len(keys) - 1):
        one, other = slopes[at - 1], slopes[at]
        same = one * other > 0.0
        tangents[at] = np.where(same, 2.0 * one * other / np.where(same, one + other, 1.0), 0.0)

    at = int(np.clip(np.searchsorted(moments, moment, "right") - 1, 0, len(keys) - 2))
    span = moments[at + 1] - moments[at]
    share = float(np.clip((moment - moments[at]) / span, 0.0, 1.0))
    square, cube = share**2, share**3
    told = (
        (2 * cube - 3 * square + 1) * table[at] + (cube - 2 * square + share) * span * tangents[at]
        + (3 * square - 2 * cube) * table[at + 1] + (cube - square) * span * tangents[at + 1]
    )

    return told.reshape(np.shape(keys[0][1]))


def swept(keys: tuple, moment: float, ways: bool = False) -> np.ndarray:
    """The place at that moment on the way through (moment, place): as through(), but as one thing that flies, which goes
    round its corners and is fastest in the middle of a long sweep. ways: the places are ways to point, each of length 1."""
    moments = np.array([key[0] for key in keys], float)
    table = np.array([key[1] for key in keys], float)

    if ways:
        table /= np.linalg.norm(table, axis=1, keepdims=True)

    at = int(np.clip(np.searchsorted(moments, moment, "right") - 1, 0, len(keys) - 2))
    span = moments[at + 1] - moments[at]
    share = float(np.clip((moment - moments[at]) / span, 0.0, 1.0))
    square, cube = share**2, share**3
    one, other = (flown(moments, table, index, ways) * span for index in (at, at + 1))
    told = (2 * cube - 3 * square + 1) * table[at] + (cube - 2 * square + share) * one + (3 * square - 2 * cube) * table[at + 1] + (cube - square) * other

    return unit(told) if ways else told


def flown(moments: np.ndarray, table: np.ndarray, at: int, ways: bool) -> np.ndarray:
    """How fast and where to it goes as it passes the place at: still at both ends and where it turns back."""
    if at in (0, len(table) - 1):
        return np.zeros(table.shape[1])

    came, goes = table[at] - table[at - 1], table[at + 1] - table[at]
    far = [float(np.linalg.norm(step)) for step in (came, goes)]

    if min(far) < 1e-6:
        return np.zeros(table.shape[1])

    if ways:
        # round the ball, not through it
        far = [2.0 * np.arcsin(min(step / 2.0, 1.0)) for step in far]
        came, goes = (step - table[at] * (step @ table[at]) for step in (came, goes))

    slow, fast = far[0] / (moments[at] - moments[at - 1]), far[1] / (moments[at + 1] - moments[at])
    came, goes = unit(came), unit(goes)
    onward = max((1.0 + came @ goes) / 2.0, 0.0)

    return unit(came + goes) * onward * 2.0 * slow * fast / (slow + fast)


def way_of(side: str) -> float:
    """Which way out is for that side: his left is +."""
    return 1.0 if side == "l" else -1.0


def leaned(turn: float, over: float, side: float) -> np.ndarray:
    """Turned to his left, then bent ahead and to his left the way he now faces."""
    return times(about((0, 1, 0), turn), times(about((0, 0, 1), -side), about((1, 0, 0), over)))


def blade_of(pose: Pose, side: str) -> tuple:
    """Where the handle of that hand is and where its blade points."""
    turn = pose.turn(f"hand_{side}")

    return pose.place(f"hand_{side}") + carried(turn, HILT[side]), carried(turn, AHEAD)


def closed(pose: Pose, grip: Pose) -> Pose:
    """Both fists closed on their handles as in the pose grip."""
    for side in SIDES:
        for name in pose.rig.children(f"hand_{side}")[1:]:
            pose.turns[pose.rig.at[name]] = grip.turns[pose.rig.at[name]]

    pose.touch()

    return pose


def rested(pose: Pose, side: str) -> Pose:
    """The shoulder of that arm where it rests: what it was raised by belongs to the clip the trunk came from."""
    bone = pose.rig.at[f"clavicle_{side}"]
    pose.turns[bone] = pose.rig.turns[bone]
    pose.touch()

    return pose


def standing_on(across: np.ndarray, along: np.ndarray) -> np.ndarray:
    """The turn of a bone that goes along with its hinge across (its y and its x)."""
    along = unit(along)
    across = unit(across - along * (across @ along))
    table = np.column_stack((across, along, np.cross(across, along)))
    w = np.sqrt(max(1.0 + np.trace(table), 0.0)) / 2.0

    if w > 0.1:
        turn = np.array((table[2, 1] - table[1, 2], table[0, 2] - table[2, 0], table[1, 0] - table[0, 1])) / (4.0 * w)

        return unit(np.append(turn, w))

    at = int(np.argmax(np.diag(table)))
    one, two = (at + 1) % 3, (at + 2) % 3
    size = 2.0 * np.sqrt(max(1.0 + table[at, at] - table[one, one] - table[two, two], 1e-9))
    turn = np.zeros(4)
    turn[at], turn[one], turn[two] = size / 4.0, (table[one, at] + table[at, one]) / size, (table[two, at] + table[at, two]) / size
    turn[3] = (table[two, one] - table[one, two]) / size

    return unit(turn)


def held(pose: Pose, side: str, where: tuple, elbow: tuple, blade: tuple) -> Pose:
    """The hand there, its elbow that way and its blade this way, as an arm does it: the elbow is a hinge, the forearm
    turns about itself to bring the thumb toward the blade, as far as one turns, and the wrist bends for what is left."""
    rig = pose.rig
    upper, lower, hand = (rig.at[f"{bone}_{side}"] for bone in ("upperarm", "lowerarm", "hand"))
    shoulder, where = pose.place(f"upperarm_{side}"), np.array(where, float)
    long, short = np.linalg.norm(rig.places[lower]), np.linalg.norm(rig.places[hand])
    way = where - shoulder
    far = float(np.clip(np.linalg.norm(way), abs(long - short) + 1e-3, (long + short) * 0.998))
    way = unit(way)
    near = (long * long + far * far - short * short) / (2.0 * far)
    pole = np.array(elbow, float)
    out = unit(pole - way * (pole @ way))
    bend = shoulder + way * near + out * np.sqrt(max(long * long - near * near, 0.0))
    arm, forearm = unit(bend - shoulder), unit(shoulder + way * far - bend)
    hinge = np.cross(arm, forearm)
    pose.lay(f"upperarm_{side}", standing_on(hinge, arm))
    straight = standing_on(hinge, forearm)
    blade = unit(np.array(blade, float))
    thumb, flat = carried(straight, AHEAD), blade - forearm * (blade @ forearm)
    # a blade in line with the forearm leaves the thumb where it is
    roll = float(np.arctan2(np.cross(thumb, flat) @ forearm, thumb @ flat)) if np.linalg.norm(flat) > 0.05 else 0.0
    roll = float(np.clip(roll, -TWIST, TWIST))
    pose.lay(f"lowerarm_{side}", times(about(forearm, roll * IN_THE_FOREARM), straight))
    turned = times(about(forearm, roll), straight)

    return pose.lay(f"hand_{side}", times(between(carried(turned, AHEAD), blade), turned))


def at_least(value: float, least: float, soft: float = 0.05) -> float:
    """value, and no less than that: it gets there without a corner."""
    return float(least + soft * np.logaddexp(0.0, (value - least) / soft))


def over_the_floor(pose: Pose, length: float, clear: float = 0.05) -> Pose:
    """The same pose with both arms solved by held() and the point of a blade of that length over the ground: near it the
    blade is lifted, softly, and the whole arm turns with it, not the wrist alone."""
    for side in SIDES:
        hilt, way = blade_of(pose, side)
        high = at_least(way[1], min((clear - hilt[1]) / length, 0.0))
        flat = unit(np.array((way[0], 0.0, way[2])))
        blade = flat * np.sqrt(max(1.0 - high * high, 0.0)) + np.array((0.0, high, 0.0))
        held(pose, side, pose.place(f"hand_{side}"), pose.place(f"lowerarm_{side}") - pose.place(f"upperarm_{side}"), blade)

    return pose


def made(rig: Rig, grip: Pose, body: Body) -> Pose:
    """grip: whose fists it has."""
    rest = rig.rest_world[1]
    pose = grip.copy()
    square, chest = np.array(body.square, float), np.array(body.chest, float)
    stepping(pose, np.array(body.hips, float), times(leaned(*square), rest[rig.at["pelvis"]]), body.feet)

    for bone, part in zip(TRUNK, (0.33, 0.66, 1.0)):
        pose.lay(bone, times(leaned(*(square + (chest - square) * part)), rest[rig.at[bone]]))

    look = np.array((body.look[0], -body.look[1], 0.0))

    for bone, part in (("neck_01", 0.5), ("Head", 0.9)):
        pose.lay(bone, times(leaned(*(chest + (look - chest) * part)), rest[rig.at[bone]]))

    for side in SIDES:
        held(rested(pose, side), side, *body.hands[side])

    return pose


def wrist(pose: Pose, side: str) -> float:
    """How far (degrees) the hand is bent from the line of the forearm."""
    turn = pose.turn(f"hand_{side}")
    arm = pose.place(f"hand_{side}") - pose.place(f"lowerarm_{side}")
    along = carried(turn, np.array((0.0, 1.0, 0.0)))

    return float(np.degrees(np.arccos(np.clip(arm @ along / np.linalg.norm(arm), -1.0, 1.0))))


def rolled(pose: Pose, side: str) -> float:
    """How far (degrees) the forearm and the hand are turned about the forearm, from the thumb toward the shoulder."""
    shoulder, bend, hand = (pose.place(f"{bone}_{side}") for bone in ("upperarm", "lowerarm", "hand"))
    forearm = unit(hand - bend)
    straight = standing_on(np.cross(bend - shoulder, forearm), forearm)
    turn = pose.turn(f"hand_{side}")
    lined = times(between(carried(turn, np.array((0.0, 1.0, 0.0))), forearm), turn)
    thumb, now = carried(straight, AHEAD), carried(lined, AHEAD)

    return float(np.degrees(np.arctan2(np.cross(thumb, now) @ forearm, thumb @ now)))


def between_lines(a: np.ndarray, b: np.ndarray, c: np.ndarray, d: np.ndarray) -> float:
    one, two = (start + (end - start) * np.linspace(0.0, 1.0, 24)[:, None] for start, end in ((a, b), (c, d)))

    return float(np.sqrt(((one[:, None] - two[None]) ** 2).sum(-1)).min())


def nearest(pose: Pose, side: str, length: float, behind: float = 0.0) -> dict:
    """How far (m) that blade is from each part of the body but its own arm, from the other blade and, its point, from the
    ground; below 0 it goes through. behind: how long the shaft is behind the hand (m)."""
    hilt, way = blade_of(pose, side)
    other = "l" if side == "r" else "r"
    found = {"floor": float((hilt + way * length)[1])}

    if behind > 0.0:
        butt = hilt - way * behind
        found["butt floor"] = float(butt[1])

        for part, (one, two, thick) in BODY.items():
            if part not in ("arm_l", "upper_l"):
                found[f"butt {part}"] = between_lines(hilt - way * 0.1, butt, point_of(pose, one), point_of(pose, two)) - thick

    for part, (one, two, thick) in BODY.items():
        if part not in ("arm_l", "upper_l"):
            found[part] = between_lines(hilt + way * 0.1, hilt + way * length, point_of(pose, one), point_of(pose, two)) - thick

    for name, (top, bottom) in {"forearm": ("lowerarm", "hand"), "upper arm": ("upperarm", "lowerarm")}.items():
        found[name] = between_lines(hilt + way * 0.1, hilt + way * length, pose.place(f"{top}_{other}"), pose.place(f"{bottom}_{other}")) - 0.045

    base, along = blade_of(pose, other)
    found["blade"] = between_lines(hilt + way * 0.1, hilt + way * length, base + along * 0.1, base + along * length) - 0.02

    return found


def worst(poses: list, length: float, behind: float = 0.0) -> str:
    """What the blades of that length touch in these poses, and how far each wrist bends."""
    clear = {"floor": 0.04, "butt floor": 0.02, "blade": -1.0}
    told = []

    for side in SIDES:
        bent, rolls = [wrist(pose, side) for pose in poses], [rolled(pose, side) for pose in poses]
        told.append(f"{side} wrist {max(bent):3.0f} at {int(np.argmax(bent))}, roll {min(rolls):4.0f} to {max(rolls):4.0f}")
        table = [nearest(pose, side, length, behind) for pose in poses]

        for part in table[0]:
            far = [row[part] for row in table]

            if min(far) < clear.get(part, 0.0):
                told.append(f"{side} {part} {min(far):.2f} at {int(np.argmin(far))}")

    return "  ".join(told)


def faced(pose: Pose) -> float:
    """Where the chest looks (rad, to his left)."""
    way = carried(times(pose.turn("spine_03"), back(pose.rig.rest_world[1][pose.rig.at["spine_03"]])), AHEAD)

    return float(np.arctan2(way[0], way[2]))
