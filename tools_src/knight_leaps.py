"""The four blows of the daggers in which the forsworn knight leaves the ground, for knight_fangs.py. Studied frame by frame
on Alecto, Elden Ring (the way of moving only): the leap with the knees drawn and the blades high, the turn lying in the air
close to the floor, and the spring back on the same impulse; he is never still between two of them. The bodies are the ones
of Quaternius (CC0), through knight_rush.py; ours are the times, the arms, the somersault and the lying turn.

The height of each leap and the metres it goes are not here: they are the hop and the steps of features/floor/knight_moves.gd.
"""

import numpy as np

import knight_rush as rush
from clip_poses import Pose, about, ease, times
from knight_rush import LEGS, Sources, mapped, short_of, squared

HEAVY = "Sword_Heavy_Combo"


def there(t: float, start: float, full: float, leaves: float, gone: float) -> float:
    """Comes in from start to full and goes out from leaves to gone."""
    return ease(t, start, full) * (1.0 - ease(t, leaves, gone))


def armed(pose: Pose, spots: dict, share: float, sides: str = "lr") -> Pose:
    """The arms of these sides at spots[side] = (hand from its shoulder, elbow, blade), written for the left one; the right in the mirror."""
    for side in sides:
        way = 1.0 if side == "l" else -1.0
        place, pole, blade = (np.array(value, float) * (way, 1.0, 1.0) for value in spots.get(side, spots["l"]))
        arm = pose.rig.children(f"clavicle_{side}")
        pose = pose.mixed(pose.copy().hand(side, pose.place(f"upperarm_{side}") + place, pole, blade), share, arm)

    return pose


def drawn(pose: Pose, share: float, spots: dict) -> Pose:
    """The feet at spots[side] = (ankle from its hip, how much the toes hang)."""
    if share <= 0.0:
        return pose

    held = pose.copy()

    for side, (ankle, tip) in spots.items():
        rest = pose.rig.rest_world[1][pose.rig.at[f"foot_{side}"]]
        held.foot(side, pose.place(f"thigh_{side}") + np.array(ankle), times(about((1, 0, 0), tip), rest))

    return pose.mixed(held, share, LEGS)


def stood(pose: Pose, share: float) -> Pose:
    """Both soles flat on the floor right under where they are."""
    if share <= 0.0:
        return pose

    held = pose.copy()
    places, turns = pose.rig.rest_world
    spots = {}

    for side in "lr":
        spot = pose.place(f"foot_{side}")
        spots[side] = np.array((spot[0], places[pose.rig.at[f"foot_{side}"]][1], spot[2]))

    # a leg is as long as it is: the hips come down until both reach
    held.shift((0.0, -max(short_of(pose.place(f"thigh_{side}"), spots[side], pose.rig) for side in "lr"), 0.0))

    for side in "lr":
        held.foot(side, spots[side], turns[pose.rig.at[f"foot_{side}"]])
        held.lay(f"ball_{side}", turns[pose.rig.at[f"ball_{side}"]])

    return pose.mixed(held, share, [*LEGS, "pelvis"])


# hand from the shoulder, elbow, blade
HIGH = {"l": ((-0.05, 0.47, -0.02), (0.9, 0.1, 0.25), (0.12, 0.35, -0.9))}
WIDE = {"l": ((0.5, -0.04, 0.02), (0.2, -0.3, -0.9), (0.95, -0.05, -0.2))}
CROSSED = {"l": ((-0.3, -0.24, 0.42), (0.9, 0.0, 0.05), (-0.6, -0.4, 0.65))}
FLUNG = {"l": ((0.36, -0.14, -0.31), (0.6, 0.35, -0.3), (0.55, 0.1, -0.8))}
WOUND_BACK = {"l": ((0.3, -0.02, -0.3), (0.7, 0.3, -0.5), (0.25, 0.1, -0.95))}
THRUST = {"l": ((-0.1, -0.06, 0.55), (0.7, -0.5, 0.0), (-0.13, -0.06, 1.0)), "r": ((-0.12, 0.06, 0.52), (0.7, -0.4, 0.0), (-0.1, -0.1, 1.0))}
# after the spring back: one blade still on the prey, the other cocked over the shoulder
WATCHFUL = {"l": ((0.08, -0.16, 0.46), (0.7, -0.6, 0.0), (-0.1, 0.12, 1.0)), "r": ((0.28, 0.16, -0.24), (0.7, 0.3, -0.4), (0.1, 0.35, 0.9))}

BALL = {"l": ((0.03, -0.4, 0.2), 0.7), "r": ((-0.03, -0.38, 0.12), 0.9)}
SPLIT = {"l": ((0.12, -0.72, -0.12), 1.0), "r": ((-0.13, -0.62, 0.28), 0.5)}
TUCKED = {"l": ((0.05, -0.5, 0.26), 0.3), "r": ((-0.06, -0.52, 0.02), 0.8)}


def falling_scissors(sources: Sources, t: float) -> Pose:
    """Down, up with both blades over his head, right over himself, and the two of them shut on the prey like scissors."""
    way = mapped(t, (0, 24.0), (9, 26.6), (15, 29.5), (24, 36.5), (28, 39.3), (30, 41.0), (36, 47.0), (56, 59.0), (72, 78.0))
    pose = sources.guard.mixed(rush.composed(sources, way), ease(t, 0.0, 7.0))
    pose = armed(pose, WIDE, there(t, 23.0, 27.0, 27.6, 30.0) * 0.8)

    return drawn(pose, there(t, 16.0, 19.0, 25.0, 29.0), BALL)


def whirling_fangs(sources: Sources, t: float) -> Pose:
    """Coiled with his back half turned, then thrown at the prey lying in the air, the blades at the end of both arms;
    KnightModel turns the whole of him round."""
    heavy = sources.at("ual2", HEAVY, mapped(t, (0, 40.0), (9, 44.5), (17, 48.5), (21, 51.0)))
    pose = sources.guard.mixed(heavy, there(t, 0.0, 7.0, 19.0, 23.0))
    pose.sink((0.0, -0.17 * there(t, 6.0, 15.0, 18.0, 22.0), 0.0))
    flight = there(t, 18.5, 23.0, 35.0, 39.0)
    pose = squared(pose, flight, 0.0, 0.8)
    pose = armed(pose, WIDE, there(t, 18.0, 23.0, 38.0, 46.0))
    pose = drawn(pose, flight, SPLIT)
    # thrown over like this he is as high as his hips: they come down until the blades go by at the neck of the prey
    pose.sink((0.0, -0.18 * flight, 0.0))
    low = there(t, 37.0, 40.5, 48.0, 60.0)
    pose.sink((0.0, -0.24 * low, 0.0))
    pose = squared(pose, low * 0.8, 0.5, 0.75)

    return armed(pose, FLUNG, there(t, 39.0, 45.0, 50.0, 62.0))


def parting_cut(sources: Sources, t: float) -> Pose:
    """Both blades down across the prey, and off him on the same impulse, knees drawn; he lands low, sliding, one point
    still at the prey's throat."""
    heavy = sources.at("ual2", HEAVY, mapped(t, (0, 70.0), (11, 73.0), (17.5, 75.6), (19.3, 76.8), (21, 78.8), (23, 80.5), (26, 82.0)))
    pose = sources.guard.mixed(heavy, there(t, 0.0, 9.0, 23.0, 28.0))
    pose = squared(pose, there(t, 2.0, 9.0, 22.0, 26.0) * 0.7, mapped(t, (9, -0.25), (17, -0.3), (21, 0.55)), 0.75)
    pose = armed(pose, HIGH, there(t, 2.0, 10.0, 16.8, 19.6))
    pose = armed(pose, CROSSED, there(t, 16.8, 20.6, 21.6, 24.0))
    pose = armed(pose, WIDE, there(t, 21.6, 24.5, 28.0, 32.0))
    pose = drawn(pose, there(t, 23.6, 26.5, 29.5, 32.6), TUCKED)
    low = there(t, 30.5, 34.0, 38.0, 47.0)
    pose.sink((0.0, -0.3 * low, 0.0))
    pose = squared(pose, low * 0.85, 0.55, 0.85)

    return armed(pose, WATCHFUL, there(t, 28.5, 33.0, 38.0, 47.0))


def viper_lunge(sources: Sources, t: float) -> Pose:
    """Coiled over the left hip, shot flat over the floor, and both points driven through the prey, one hand after the other."""
    way = mapped(t, (0, 0.0), (12, 5.0), (17.4, 5.4), (21, 13.0), (24, 17.0), (57, 17.6))
    pose = sources.guard.mixed(rush.composed(sources, way), there(t, 0.0, 6.0, 36.0, 50.0))
    pose = stood(pose, there(t, 3.0, 8.0, 17.4, 19.5))
    driven = there(t, 20.5, 24.0, 35.0, 46.0)
    pose.sink((0.0, -0.1 * driven, 0.1 * driven))
    pose = squared(pose, driven, 0.5, 0.85)
    # the right one stays wound over the left hip, as in the rush: flung back too, it would go all the way round
    pose = armed(pose, WOUND_BACK, there(t, 13.0, 18.0, 21.0, 24.0), "l")

    return armed(pose, THRUST, driven)


def pitch(name: str, t: float) -> float:
    """How far the whole body is thrown over, forward, about the hips (it goes on after the feet are nailed)."""
    if name == "falling_scissors":
        return 2.0 * np.pi * ease(t, 15.5, 28.5)

    if name == "whirling_fangs":
        return 1.38 * there(t, 19.0, 23.5, 34.0, 38.5)

    if name == "parting_cut":
        return -0.42 * there(t, 23.0, 26.5, 28.5, 33.0)

    return 0.0


# name: frames it lasts, frames its cuts land on, the frames he is off the ground, its pose at a frame
LEAPS = {
    "falling_scissors": (72.0, (30.0,), (15.0, 29.0), falling_scissors),
    "whirling_fangs": (67.5, (25.5, 34.5), (19.5, 38.5), whirling_fangs),
    "parting_cut": (48.0, (21.0,), (23.4, 33.0), parting_cut),
    "viper_lunge": (57.0, (24.0,), (16.5, 23.0), viper_lunge),
}
