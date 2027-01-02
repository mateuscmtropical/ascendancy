"""The arm of the buckler where the legs come up in front of it: running, braking, landing. The knee would go through the
buckler, so the arm rides over each knee that comes, up and out to his left, as far as that knee asks and no more.

Used by tools_src/hero_strides.py and tools_src/hero_moves.py.
"""

import numpy as np

from clip_poses import SIDES, Pose, carried, unit

# the buckler in the left hand (art/weapons, held by WeaponMounts): its middle, two ways along its face, its radius
MIDDLE = np.array((-0.065, 0.076, -0.016))
FACE = (np.array((-0.015, -0.18, 0.984)), np.array((0.004, 0.984, 0.18)))
RADIUS = 0.18
# ApparelSway.BODY_CAPSULES of the legs: from, to, radius
LEGS = (("thigh", "calf", 0.1), ("calf", "foot", 0.075))
# air left between them (m): the trunk leans more in the game than in the clip (RunLean)
GAP = 0.02
# a hand never goes further than this for it (m), and is looked for at every STEP
FURTHEST = 0.3
STEP = 0.005
# the arm is this many frames (60 a second) on its way up before the knee is there, and as many on its way down
WAY = 6


def disc() -> np.ndarray:
    rings = [(0.0, 1), (RADIUS / 3.0, 8), (RADIUS / 1.5, 18), (RADIUS, 28)]

    return np.array([
        MIDDLE + far * (np.cos(turn) * FACE[0] + np.sin(turn) * FACE[1])
        for far, count in rings for turn in np.arange(count) * 2.0 * np.pi / count
    ])


POINTS = disc()


def depth(pose: Pose) -> float:
    """How far (m) the buckler is inside the legs; negative: the air between them."""
    points = pose.place("hand_l") + carried(pose.turn("hand_l"), POINTS.T).T
    deepest = -np.inf

    for side in SIDES:
        for top, bottom, radius in LEGS:
            start = pose.place(f"{top}_{side}")
            way = pose.place(f"{bottom}_{side}") - start
            along = np.clip((points - start) @ way / (way @ way), 0.0, 1.0)
            deepest = max(deepest, radius - np.linalg.norm(points - start - along[:, None] * way, axis=1).min())

    return deepest


def lifted(pose: Pose, far: float) -> Pose:
    """The hand of the buckler far (m) up and out to his left, the elbow where it was going; the fist goes with the
    forearm."""
    made = pose.copy()
    across = carried(pose.turn("pelvis"), carried(_level(pose), np.array((1.0, 0.0, 0.0))))
    way = unit(unit(across * (1.0, 0.0, 1.0)) + (0.0, 1.0, 0.0))
    shoulder, elbow, hand = (pose.place(f"{bone}_l") for bone in ("upperarm", "lowerarm", "hand"))

    return made.reach(("upperarm_l", "lowerarm_l", "hand_l"), hand + way * far, elbow - (shoulder + hand) / 2.0)


def _level(pose: Pose) -> np.ndarray:
    """What takes the ways of the body into the axes of the bone of the hips at rest."""
    return pose.rig.rest_world[1][pose.rig.at["pelvis"]] * (-1.0, -1.0, -1.0, 1.0)


def asked(pose: Pose) -> float:
    far = 0.0

    while far < FURTHEST and depth(lifted(pose, far)) > -GAP:
        far += STEP

    return far


def over_the_knees(poses: list, is_loop: bool, shares: list | None = None) -> list:
    """shares: how much of it each pose takes (none at the rest, whose arm is the one of the standing clip)."""
    far = np.array([asked(pose) for pose in poses])
    window = np.hanning(2 * WAY + 3)[1:-1]
    window /= window.sum()

    def around(values: np.ndarray) -> np.ndarray:
        widened = np.concatenate((values[-WAY:], values, values[:WAY])) if is_loop else np.pad(values, WAY, mode="edge")

        return np.lib.stride_tricks.sliding_window_view(widened, 2 * WAY + 1)

    # never less than what the knee asks, and never in a hurry
    far = around(around(far).max(axis=1)) @ window

    return [lifted(pose, amount * share) for pose, amount, share in zip(poses, far, shares or [1.0] * len(poses))]
