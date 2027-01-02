"""An arm along a whole blow. Told where the hand goes and where its blade points, in every pose, there is still a circle of
places for the elbow and a turn of the fist about the hilt to choose: here they are chosen for the whole way at once, so
that an edge goes ahead of the blade while it cuts, the wrist bends as little as it can, the forearm is not wrung and
nothing jumps. Where no arm would do it, the blade gives way a little, less the nearer it is to landing.

Rows are poses; turns are (x, y, z, w). See tools_src/clip_poses.py for the axes.
"""

import numpy as np

from clip_poses import Pose, about, times
from twin_pose import IN_THE_FOREARM, blade_of, standing_on

# the elbow is looked for this far (rad) to either side of where it was told
SWIVELS = np.radians(np.arange(-120.0, 120.1, 6.0))
# the point of the blade whose way counts (m from the hilt), how near (rad) the edge follows it, and what part of the
# fastest the blade has to go for it to be a cut
EDGE_AT, LATE, CUTTING = 0.45, 0.12, (0.25, 0.5)
# how far (rad) a blade gets in line with the forearm, and how far the wrist bends before it costs
IN_LINE, EASY = 1.16, 1.0
# how far (rad) the forearm of the right arm turns about itself to either side, from the thumb toward the shoulder (the clips
# of hand animators go from -93 to 129 degrees), and from where it costs
TWISTS, AT_EASE = np.linspace(-1.7, 2.2, 21), (-1.2, 1.7)
# what it costs: the elbow off its place and for a move of one rad in a 60th of a second, the blade off its way (and as much
# again as it lands), its edge off the cut, and the forearm for a turn of one rad in a 60th of a second, and for more than QUICK
OFF, HURRY, GIVEN, LANDING, EDGED, TURNED, WRUNG, QUICK = 0.12, 14.0, 3.0, 12.0, 8.0, 1.0, 10.0, 0.3



def units(rows: np.ndarray) -> np.ndarray:
    return rows / (np.linalg.norm(rows, axis=-1, keepdims=True) + 1e-12)


def across(rows: np.ndarray, line: np.ndarray) -> np.ndarray:
    """What of the rows is not along the line, made unit."""
    return units(rows - line * (rows * line).sum(-1, keepdims=True))


def spun(rows: np.ndarray, line: np.ndarray, angle: np.ndarray) -> np.ndarray:
    """Rows turned about the line."""
    flat = (rows * line).sum(-1, keepdims=True) * line

    return flat + (rows - flat) * np.cos(angle)[..., None] + np.cross(line, rows) * np.sin(angle)[..., None]


def out_of_line(blades: np.ndarray, arms: np.ndarray) -> np.ndarray:
    """The blades, no nearer than a wrist goes to the line of the arm: they stop softly."""
    bent = np.arcsin(np.clip((blades * arms).sum(-1), -1.0, 1.0))
    kept = np.sign(bent) * (IN_LINE - 0.06 * np.logaddexp(0.0, (IN_LINE - np.abs(bent)) / 0.06))

    return across(blades, arms) * np.cos(kept)[..., None] + arms * np.sin(kept)[..., None]


def wrapped(turns: np.ndarray) -> np.ndarray:
    return turns - 2.0 * np.pi * np.round(turns / (2.0 * np.pi))


class Path:
    """shoulders, hands, blades: where the shoulder and the hand are and where the blade points, in every pose. elbows: the
    way each elbow was told to point. lengths: of the upper arm and of the forearm (m). edges: how much of a cut each pose
    may be, 0 for a thrust. lands: how near each is to the strike, 1 at it. single: only the edge by the knuckles cuts (an
    axe)."""

    def __init__(self, shoulders, hands, elbows, blades, lengths, rate, side="r", edges=None, lands=None, single=False):
        self.shoulders, self.rate, self.single, self.lengths = shoulders, rate, single, lengths
        self.twists, self.ease = (TWISTS, AT_EASE) if side == "r" else (-TWISTS[::-1], (-AT_EASE[1], -AT_EASE[0]))
        upper, lower = lengths
        ways = hands - shoulders
        far = np.clip(np.linalg.norm(ways, axis=1), abs(upper - lower) + 1e-3, (upper + lower) * 0.998)
        self.ways = units(ways)
        self.hands = shoulders + self.ways * far[:, None]
        self.near = (upper * upper + far * far - lower * lower) / (2.0 * far)
        self.out = np.sqrt(np.maximum(upper * upper - self.near**2, 0.0))
        self.told = across(elbows, self.ways)
        self.blades = units(blades)
        self.edges = np.ones(len(hands)) if edges is None else edges
        self.given = GIVEN + LANDING * (0.0 if lands is None else lands)

    def elbows(self, swivel: np.ndarray) -> np.ndarray:
        return self.shoulders + self.ways * self.near[:, None] + spun(self.told, self.ways, swivel) * self.out[:, None]

    def cuts(self) -> tuple:
        """Which way the edge has to go in every pose, and how much of a cut it is there."""
        points = self.hands + self.blades * EDGE_AT
        speeds = np.gradient(points, axis=0) * self.rate
        speeds -= self.blades * (speeds * self.blades).sum(1, keepdims=True)
        fast = np.linalg.norm(speeds, axis=1)
        share = np.clip((fast / fast.max() - CUTTING[0]) / (CUTTING[1] - CUTTING[0]), 0.0, 1.0)

        return units(speeds), share * share * (3.0 - 2.0 * share) * self.edges

    def fist(self, swivel: np.ndarray, edges: np.ndarray, share: np.ndarray) -> tuple:
        """(upper arms, forearms, knuckles, how far the wrist bends, how far the forearm turns about itself)"""
        elbow = self.elbows(swivel)
        arm, forearm = units(elbow - self.shoulders), units(self.hands - elbow)
        easy = across(forearm, self.blades)
        away = np.arctan2((np.cross(easy, edges) * self.blades).sum(1), (easy * edges).sum(1))

        if not self.single:
            away -= np.pi * np.round(away / np.pi)

        knuckles = spun(easy, self.blades, np.sign(away) * np.maximum(np.abs(away) - LATE, 0.0) * share)
        bend = np.arccos(np.clip((forearm * knuckles).sum(1), -1.0, 1.0))
        # the blade with the wrist made straight again, against the thumb toward the shoulder
        straight = spun(self.blades, units(np.cross(knuckles, forearm)), bend)
        thumb = np.cross(units(np.cross(arm, forearm)), forearm)

        return arm, forearm, knuckles, bend, np.arctan2((np.cross(thumb, straight) * forearm).sum(1), (thumb * straight).sum(1))

    def solved(self) -> tuple:
        """(upper arms, forearms, knuckles, blades, turns of the forearm): the cheapest elbow and the cheapest turn in every
        pose that do not hurry from one to the next."""
        edges, share = self.cuts()
        still = np.zeros(len(self.hands))

        for _ in range(2):
            _, forearm, *_ = self.fist(still, edges, share)
            self.blades = out_of_line(self.blades, forearm)
            still, twist = self.cheapest(np.stack([self.costs(swivel, edges, share) for swivel in SWIVELS], 1))

        arm, forearm, knuckles, _, asked = self.fist(still, edges, share)
        # near the turn that was found the fist is as it was told; further than that the whole hand turns about the forearm
        step = 0.8 * (TWISTS[1] - TWISTS[0])
        kept = np.clip(twist + step * np.tanh(wrapped(asked - twist) / step), self.twists[0], self.twists[-1])

        return arm, forearm, spun(knuckles, forearm, kept - asked), spun(self.blades, forearm, kept - asked), kept

    def costs(self, swivel: float, edges: np.ndarray, share: np.ndarray) -> np.ndarray:
        """What that elbow costs in each pose with each turn of the forearm."""
        _, forearm, _, bend, asked = self.fist(np.full(len(self.hands), swivel), edges, share)
        flat = np.linalg.norm(np.cross(self.blades, forearm), axis=1)
        more = self.twists[None] - asked[:, None]
        given = 2.0 * np.arcsin(np.clip(np.abs(np.sin(more / 2.0)) * flat[:, None], 0.0, 1.0))
        # in line with the forearm a blade does not give way, but rolls: half a turn brings its other edge
        rolled = (2.0 * np.sin(more / 2.0) if self.single else np.sin(more)) * np.abs((self.blades * forearm).sum(1))[:, None]
        past = np.maximum(self.twists - self.ease[1], 0.0) + np.maximum(self.ease[0] - self.twists, 0.0)
        elbow = 0.5 * bend**2 + 8.0 * np.maximum(bend - EASY, 0.0) ** 2 + OFF * swivel**2

        return elbow[:, None] + self.given[:, None] * given**2 + EDGED * share[:, None] * rolled**2 + 2.0 * past**2

    def cheapest(self, costs: np.ndarray) -> tuple:
        """costs: by pose, elbow and turn of the forearm."""
        pace = self.rate / 60.0
        moved = HURRY * pace * (SWIVELS[:, None] - SWIVELS[None]) ** 2
        turned = np.abs(self.twists[:, None] - self.twists[None]) * pace
        turned = (TURNED * turned**2 + WRUNG * np.maximum(turned - QUICK, 0.0) ** 2) / pace
        total, came = costs[0], []

        for row in costs[1:]:
            ways = total[:, :, None] + turned[None]
            from_turn, best = ways.argmin(1), ways.min(1)
            ways = best[:, None, :] + moved[:, :, None]
            came.append((ways.argmin(0), from_turn))
            total = ways.min(0) + row

        elbow, twist = np.unravel_index(int(total.argmin()), total.shape)
        found = [(elbow, twist)]

        for from_elbow, from_turn in reversed(came):
            elbow = from_elbow[elbow, twist]
            twist = from_turn[elbow, twist]
            found.append((elbow, twist))

        elbows, twists = np.array(found[::-1]).T

        return self.smooth(SWIVELS[elbows]), self.smooth(self.twists[twists])

    def smooth(self, found: np.ndarray) -> np.ndarray:
        """Between the places it was looked for in, and without a corner."""
        wide = max(round(self.rate / 20.0), 1)
        bell = np.hanning(2 * wide + 1)[1:-1]
        padded = np.concatenate((np.full(wide - 1, found[0]), found, np.full(wide - 1, found[-1])))

        return np.convolve(padded, bell / bell.sum(), "valid")


def along(poses: list, side: str, hands: np.ndarray, elbows: np.ndarray, blades: np.ndarray, rate: float, **more) -> list:
    """The poses with that arm along the way told. more: edges, lands and single of Path."""
    rig = poses[0].rig
    lengths = tuple(float(np.linalg.norm(rig.places[rig.at[f"{bone}_{side}"]])) for bone in ("lowerarm", "hand"))
    path = Path(np.array([pose.place(f"upperarm_{side}") for pose in poses]), hands, elbows, blades, lengths, rate, side, **more)
    arm, forearm, knuckles, blades, twist = path.solved()

    for at, pose in enumerate(poses):
        laid(pose, side, (arm[at], forearm[at], knuckles[at], blades[at]), float(twist[at]))

    return poses


def laid(pose: Pose, side: str, ways: tuple, twist: float) -> Pose:
    arm, forearm, knuckles, blade = ways
    hinge = np.cross(arm, forearm)
    pose.lay(f"upperarm_{side}", standing_on(hinge, arm))
    pose.lay(f"lowerarm_{side}", times(about(forearm, twist * IN_THE_FOREARM), standing_on(hinge, forearm)))

    return pose.lay(f"hand_{side}", standing_on(np.cross(knuckles, blade), knuckles))


def softened(rows: np.ndarray, spread: float) -> np.ndarray:
    """The rows with no jolt shorter than so many poses; the first and the last stay where they are."""
    reach = min(round(3.0 * spread), len(rows) - 1)
    weights = np.exp(-0.5 * (np.arange(-reach, reach + 1) / spread) ** 2)
    before, after = 2.0 * rows[0] - rows[reach:0:-1], 2.0 * rows[-1] - rows[-2:-reach - 2:-1]
    longer = np.concatenate((before, rows, after))

    return np.stack([np.convolve(column, weights / weights.sum(), "valid") for column in longer.T], axis=1)


def steadied(poses: list, side: str, blades: np.ndarray, spread: float) -> None:
    """What the arm took the blade off the way it was told, with no jolt: an arm that turns its elbow in the middle of a swing
    stopped the blade for a frame. The wrist gives the difference. spread: of softened()."""
    got = np.array([blade_of(pose, side)[1] for pose in poses])

    for pose, was, way in zip(poses, got, units(blades + softened(got - blades, spread))):
        axis = np.cross(was, way)
        size = float(np.linalg.norm(axis))

        if size > 1e-6:
            pose.bend(f"hand_{side}", axis / size, float(np.arctan2(size, was @ way)))
