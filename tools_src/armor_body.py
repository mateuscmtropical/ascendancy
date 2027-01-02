"""The body of a living armour as tools_src/armor_moves.py bends it: the skeleton of the hero (art/creatures/living_armor/),
the clips of hand animators laid on its longer legs, and the few things every one of its blows is made of: a fist closed
round a weapon, a foot that stands, a trunk that turns, a way that goes through its keys without a jerk.

The character faces +Z, +X is its left, +Y is up. Rotations are (x, y, z, w), angles in radians, places in metres.
"""

import numpy as np

from clip_poses import SIDES, Pose, Rig, about, back, carried, slerp, times, unit
from clip_sheet import ROOT, Glb

CLIPS = ROOT / "art/animations"
FPS = 30.0
TRUNK = (("spine_01", 0.3), ("spine_02", 0.35), ("spine_03", 0.35))
AHEAD, UP, LEFT = np.array((0.0, 0.0, 1.0)), np.array((0.0, 1.0, 0.0)), np.array((1.0, 0.0, 0.0))
NOTHING = np.array((0.0, 0.0, 0.0, 1.0))
# the middle of the fist in the axes of each hand (features/player/weapon_hands.gd)
PALM = {"r": np.array((-0.02, 0.08, 0.0)), "l": np.array((0.02, 0.08, 0.0))}
LEGS = [f"{bone}_{side}" for bone in ("thigh", "calf", "foot", "ball") for side in SIDES]


def each(one: np.ndarray, other: np.ndarray) -> np.ndarray:
    """Rows of turns, one after the other."""
    return times(one.T, other.T).T


def carried_each(turns: np.ndarray, places: np.ndarray) -> np.ndarray:
    pure = 2.0 * np.cross(turns[:, :3], places)

    return places + turns[:, 3:] * pure + np.cross(turns[:, :3], pure)


class Body(Rig):
    """The rig with its bones sorted by how deep they hang, so that a whole depth is found at once."""

    def __init__(self, source: Glb) -> None:
        super().__init__(source)
        depths = [self.depth(index) for index in self.order]
        self.levels = [np.array([index for index, deep in zip(self.order, depths) if deep == level]) for level in range(max(depths) + 1)]
        self.above = np.array(self.parent)
        self.hanging = {}
        self.rest = Bent(self, self.turns.copy(), self.places[self.at["pelvis"]].copy())
        self.rest_world = self.rest.world()

    def pose(self, tracks: dict, frame: float) -> "Bent":
        made = super().pose(tracks, frame)

        return Bent(self, made.turns, made.hips)


class Bent(Pose):
    """A pose that finds again only what moved."""

    def copy(self) -> "Bent":
        made = Bent(self.rig, self.turns.copy(), self.hips.copy())
        made._known = self._known

        return made

    def world(self) -> tuple:
        if self._known is None:
            rig = self.rig
            places, turns = rig.places.copy(), self.turns.copy()
            places[rig.at["pelvis"]] = self.hips

            for level in rig.levels[1:]:
                self._hang(places, turns, level)

            self._known = (places, turns)

        return self._known

    def _hang(self, places: np.ndarray, turns: np.ndarray, level: np.ndarray) -> None:
        above = self.rig.above[level]
        places[level] = places[above] + carried_each(turns[above], places[level])
        turns[level] = each(turns[above], turns[level])

    def mixed(self, other: "Pose", share: float, bones: list | None = None) -> "Bent":
        made = super().mixed(other, share, bones)
        made.touch()

        return made

    def lay(self, name: str, turn: np.ndarray) -> "Bent":
        rig, index = self.rig, self.rig.at[name]
        places, turns = self.world()
        self.turns[index] = unit(times(back(turns[rig.parent[index]]), turn))

        if name not in rig.hanging:
            below = {rig.at[bone] for bone in rig.children(name)}
            rig.hanging[name] = [np.array(kept) for level in rig.levels if (kept := [bone for bone in level if bone in below])]

        places, turns = places.copy(), turns.copy()

        for level in rig.hanging[name]:
            places[level] = self.hips if rig.at["pelvis"] in level else rig.places[level]
            turns[level] = self.turns[level]
            self._hang(places, turns, level)

        self._known = (places, turns)

        return self


class Sources:
    """The poses of the clips on this body: every bone turned as theirs is, the hips and the feet as far as its longer
    legs take them. The clips of the hero's own libraries are already for it."""

    THEIRS = ("ual1", "ual2")

    def __init__(self) -> None:
        self.rig = Body(Glb(CLIPS / "melee.glb"))
        self.libraries = {"melee": self.rig}
        self.tracks, self.lengths, self.known = {}, {}, {}

    def at(self, path: str, frame: float) -> Bent:
        """path: library/clip; frame: thirtieths of a second in it."""
        key = (path, round(frame, 3))

        if key not in self.known:
            library, clip = path.split("/")

            if library not in self.libraries:
                self.libraries[library] = Body(Glb(CLIPS / f"{library}.glb"))

            if path not in self.tracks:
                self.tracks[path], seconds = self.libraries[library].source.clip(clip)
                self.lengths[path] = seconds * FPS

            # a loop goes round
            frame = frame % self.lengths[path] if clip.endswith("_Loop") else frame
            pose = self.libraries[library].pose(self.tracks[path], frame)
            self.known[key] = self.fitted(pose) if library in self.THEIRS else Bent(self.rig, self.own(pose), pose.hips)

        return self.known[key].copy()

    def own(self, pose: Bent) -> np.ndarray:
        """The turns of a pose of another file of the hero's, bone by bone."""
        turns = self.rig.turns.copy()

        for name, index in self.rig.at.items():
            if name in pose.rig.at:
                turns[index] = pose.turns[pose.rig.at[name]]

        return turns

    def fitted(self, source: Bent) -> Bent:
        rig, theirs = self.rig, source.rig
        places, turns = source.world()
        rest, other = rig.rest_world, theirs.rest_world
        made = Bent(rig, rig.turns.copy(), rig.places[rig.at["pelvis"]].copy())
        world = {}

        for index in rig.order:
            name, above = rig.names[index], rig.parent[index]

            if name in theirs.at:
                two = theirs.at[name]
                world[index] = times(times(turns[two], back(other[1][two])), rest[1][index])
            else:
                world[index] = rig.turns[index] if above < 0 else times(world[above], rig.turns[index])

            made.turns[index] = world[index] if above < 0 else times(back(world[above]), world[index])

        made.touch()
        size = leg_of(rig) / leg_of(theirs)

        def placed(name: str) -> np.ndarray:
            one, two = rig.at[name], theirs.at[name]

            return np.array((places[two][0] * size, rest[0][one][1] + (places[two][1] - other[0][two][1]) * size, places[two][2] * size))

        made.shift(tuple(placed("pelvis") - made.place("pelvis")))

        for side in SIDES:
            foot = made.turn(f"foot_{side}")
            made.foot(side, placed(f"ball_{side}") - carried(foot, rig.places[rig.at[f"ball_{side}"]]), foot)

        return made


def leg_of(rig: Rig) -> float:
    return sum(float(np.linalg.norm(rig.places[rig.at[bone]])) for bone in ("calf_l", "foot_l"))


def flipped(pose: Pose) -> Bent:
    """The whole body in the mirror: what the right hand did, the left does."""
    rig, flip = pose.rig, np.array((1.0, -1.0, -1.0, 1.0))
    source, rest = pose.world()[1], rig.rest_world[1]
    made, turns = pose.copy(), np.zeros((len(rig.names), 4))

    for index in rig.order:
        name = rig.names[index]
        other = name[:-1] + {"l": "r", "r": "l"}[name[-1]] if name[-2:] in ("_l", "_r") else name
        two, above = rig.at[other], rig.parent[index]
        turns[index] = times(times(source[two], back(rest[two])) * flip, rest[index])
        made.turns[index] = turns[index] if above < 0 else times(back(turns[above]), turns[index])

    made.touch()

    return made.shift(tuple(pose.place("pelvis") * (-1.0, 1.0, 1.0) - made.place("pelvis")))


def smooth(points: tuple) -> "Callable":
    """The way through the points without going past any of them (monotone cubic): no jerk where two meet."""
    x, y = (np.array(axis, float) for axis in zip(*points))

    if len(x) == 1:
        return lambda t: float(y[0])

    step, slope = np.diff(x), np.zeros(len(x))
    rise = np.diff(y) / step
    slope[0], slope[-1] = rise[0], rise[-1]

    for at in range(1, len(x) - 1):
        if rise[at - 1] * rise[at] > 0.0:
            one, two = 2 * step[at] + step[at - 1], step[at] + 2 * step[at - 1]
            slope[at] = (one + two) / (one / rise[at - 1] + two / rise[at])

    def value(t: float) -> float:
        at = int(np.clip(np.searchsorted(x, t, "right") - 1, 0, len(x) - 2))
        s = float(np.clip((t - x[at]) / step[at], 0.0, 1.0))
        c = 1.0 - s

        return (1 + 2 * s) * c * c * y[at] + s * c * c * step[at] * slope[at] + s * s * (3 - 2 * s) * y[at + 1] - s * s * c * step[at] * slope[at + 1]

    return value


def keyed(keys: tuple) -> "Callable":
    """The values at any frame of a table of (frame, value or values)."""
    rows = [(key[0], np.atleast_1d(np.array(key[1], float))) for key in keys]
    ways = [smooth(tuple((frame, values[axis]) for frame, values in rows)) for axis in range(len(rows[0][1]))]

    return lambda t: np.array([way(t) for way in ways])


def turn_of(up: tuple, ahead: tuple) -> np.ndarray:
    """The turn that has its z along up and its y as near ahead as it goes: how a fist holds what leaves it along its z."""
    z = unit(np.array(up, float))
    y = np.array(ahead, float)
    y = unit(y - z * (y @ z))
    x = np.cross(y, z)
    axes = np.array((x, y, z)).T
    trace = axes.trace()

    if trace > 0.0:
        s = 2.0 * np.sqrt(trace + 1.0)
        found = (axes[2, 1] - axes[1, 2]) / s, (axes[0, 2] - axes[2, 0]) / s, (axes[1, 0] - axes[0, 1]) / s, s / 4.0
    else:
        i = int(np.argmax(axes.diagonal()))
        j, k = (i + 1) % 3, (i + 2) % 3
        s = 2.0 * np.sqrt(1.0 + axes[i, i] - axes[j, j] - axes[k, k])
        found = np.zeros(4)
        found[i], found[j], found[k], found[3] = s / 4.0, (axes[j, i] + axes[i, j]) / s, (axes[k, i] + axes[i, k]) / s, (axes[k, j] - axes[j, k]) / s

    return unit(np.array(found))


def heading(pose: Pose, bone: str) -> tuple:
    """Where the front of the bone looks, against how it rests: (to its left, up)."""
    ahead = carried(times(pose.turn(bone), back(pose.rig.rest_world[1][pose.rig.at[bone]])), AHEAD)

    return float(np.arctan2(ahead[0], ahead[2])), float(np.arcsin(np.clip(ahead[1], -1.0, 1.0)))


def chest_of(pose: Pose) -> np.ndarray:
    """How the chest is turned against how it rests."""
    return times(pose.turn("spine_03"), back(pose.rig.rest_world[1][pose.rig.at["spine_03"]]))


def twist_about(turn: np.ndarray, axis: np.ndarray) -> float:
    """How far this turn goes round that axis."""
    return 2.0 * np.arctan2(float(turn[:3] @ axis), float(turn[3]))


def held(pose: Pose, side: str, place: np.ndarray, elbow: np.ndarray, turn: np.ndarray) -> Pose:
    """The middle of the fist at place, the elbow toward that way and the hand so turned; the forearm gives half the roll."""
    pose.reach((f"upperarm_{side}", f"lowerarm_{side}", f"hand_{side}"), place - carried(turn, PALM[side]), np.array(elbow, float))
    axis = unit(pose.place(f"hand_{side}") - pose.place(f"lowerarm_{side}"))
    off = times(turn, back(pose.turn(f"hand_{side}")))
    roll = twist_about(off, axis)
    roll = (roll + np.pi) % (2.0 * np.pi) - np.pi
    pose.bend(f"lowerarm_{side}", tuple(axis), roll * 0.5)

    return pose.lay(f"hand_{side}", turn)


def turned(pose: Pose, yaw: float = 0.0, lean: float = 0.0, side: float = 0.0) -> Pose:
    """The chest turned to its left, leaned ahead and to its left, a part at each joint; arms and head go with it."""
    facing = heading(pose, "spine_03")[0]
    ahead, across = (np.sin(facing), 0.0, np.cos(facing)), (np.cos(facing), 0.0, -np.sin(facing))

    for bone, part in TRUNK:
        if yaw:
            pose.bend(bone, (0, 1, 0), yaw * part)

        if lean:
            pose.bend(bone, across, lean * part)

        if side:
            pose.bend(bone, ahead, -side * part)

    return pose


def faced(pose: Pose, yaw: float, lean: float, side: float = 0.0, share: float = 1.0, lying: float = 0.0, hips_lean: float = 0.0) -> Pose:
    """The trunk laid by hand: the chest looks so far to its left and leans so far ahead, whatever the clip had. Standing, it
    rises from the hips and leans as it goes up; lying, it goes on from them."""
    rest = pose.rig.rest_world[1]
    low = lean * 0.25 * (1.0 - lying) + hips_lean * lying
    hips = heading(pose, "pelvis")[0]
    part = 0.0

    for bone, more in TRUNK:
        part += more
        way = hips + (yaw - hips) * part
        turn = times(about((0, 1, 0), way), times(about((1, 0, 0), low + (lean - low) * part), times(about((0, 0, 1), -side * part), rest[pose.rig.at[bone]])))
        pose.lay(bone, slerp(pose.turn(bone), turn, share))

    return pose


def watching(pose: Pose, share: float = 0.85, most: float = 1.15, prey: float = 0.0) -> Pose:
    """The eyes on the prey, as far as a neck turns: the clips look at the ground with the trunk. prey: how far to its left
    it is (radians), past half a turn when it is looked at over the other shoulder."""
    rest = pose.rig.rest_world[1]
    chest, up = heading(pose, "spine_03")[0], heading(pose, "Head")[1]
    look = times(about((0, 1, 0), chest + np.clip(prey - chest, -most, most)), about((1, 0, 0), -np.clip(up, -0.25, 0.1)))

    for bone, part in (("neck_01", 0.5), ("Head", 1.0)):
        pose.lay(bone, slerp(pose.turn(bone), times(look, rest[pose.rig.at[bone]]), share * part))

    return pose


def fist(sources: Sources, pose: Pose, sides: tuple = SIDES, hold: str = "melee/Dual_Idle_Loop") -> Pose:
    """The fingers closed on what they hold: the clips came with other hands."""
    guard = sources.at(hold, 0.0)

    for side in sides:
        for name in pose.rig.children(f"hand_{side}")[1:]:
            pose.turns[pose.rig.at[name]] = guard.turns[pose.rig.at[name]]

    pose.touch()

    return pose


def stood(pose: Pose, feet: dict, ride: float = 1.0) -> Pose:
    """The balls of the feet at their places: feet says, by side, (to its left, up, ahead, the turn to its left, how far
    the heel is up). A heel comes up when the leg is short, and the hips go down (by ride of it) when that is not enough."""
    rig, rest = pose.rig, pose.rig.rest_world
    longest, legs, drop = leg_of(rig) * 0.985, {}, 0.0

    for side, (left, high, ahead, yaw, heel) in feet.items():
        ball = np.array((left, rest[0][rig.at[f"ball_{side}"]][1] + high, ahead))
        thigh = pose.place(f"thigh_{side}")

        def sole(up: float) -> tuple:
            turn = times(about((0, 1, 0), yaw), times(about((1, 0, 0), up), rest[1][rig.at[f"foot_{side}"]]))

            return turn, ball - carried(turn, rig.places[rig.at[f"ball_{side}"]])

        while heel < 1.0 and np.linalg.norm(thigh - sole(heel)[1]) > longest:
            heel += 0.05

        turn, ankle = sole(heel)
        away = thigh - ankle
        drop = max(drop, away[1] - np.sqrt(max(longest * longest - away[0] ** 2 - away[2] ** 2, 0.0)))
        hang = 0.6 * heel * float(np.clip(high / 0.08, 0.0, 1.0))
        legs[side] = (ankle, turn, yaw, times(about((0, 1, 0), yaw), times(about((1, 0, 0), hang), rest[1][rig.at[f"ball_{side}"]])))

    pose.shift((0.0, -drop * ride, 0.0))

    for side, (ankle, turn, yaw, toes) in legs.items():
        for bone in ("thigh", "calf"):
            pose.turns[rig.at[f"{bone}_{side}"]] = rig.turns[rig.at[f"{bone}_{side}"]]

        pose.touch()
        hips = heading(pose, "pelvis")[0]
        # the knee goes between where the hips look and where the foot does
        way = hips + ((yaw - hips + np.pi) % (2.0 * np.pi) - np.pi) * 0.6
        pose.reach((f"thigh_{side}", f"calf_{side}", f"foot_{side}"), ankle, np.array((np.sin(way), 0.0, np.cos(way))))
        pose.lay(f"foot_{side}", turn)
        pose.lay(f"ball_{side}", toes)

    return pose
