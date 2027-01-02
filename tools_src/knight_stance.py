"""How the forsworn knight stands and walks with the great sword in his hands: low and still on guard, and then tall, slow and heavy,
with the blade trailing behind him; and how he comes down the hall from his throne, a dagger in each hand. Made into clips by knight_greatsword.py.
"""

import numpy as np

from clip_poses import RATE, SIDES, Pose, about, ease, times
from knight_blows import BLADE, GUARD_HIPS, GUARD_LEFT, GUARD_RIGHT, TURN, UNDER, Shape
from sword_flow import Sources, off_the_floor, posed, stepping, watching

# How long a breath and a pair of steps take (s) and how far he walks in a second of the clip (m, CreatureStride).
BREATH, PACES, WALK_SPEED = 3.2, 1.2, 1.3
# The part of a pair of steps each foot is on the ground (test_knight_stride), and where it lands: ahead and to its side (m).
SUPPORT, LANDS, ASIDE = 7.0 / 12.0, 0.45, 0.15
# From the heel to the ball of the foot (m): how high the toes are when it lands on the heel.
SOLE = 0.2
# How near the ground (m) the blade trails.
TRAILS = 0.05
# The way from the throne to the hero, with a dagger in each hand: how long a pair of steps takes (s), how far he walks in a
# second of the clip (m, CreatureStride) and where a foot lands: ahead and to its side (m).
MARCH, MARCH_SPEED, MARCH_LANDS, MARCH_ASIDE = 1.3, 1.4, 0.5, 0.13


def on_guard(sources: Sources, phase: float = 0.0) -> Pose:
    """Low, his left side to the prey, the blade in one hand hanging low out to his right, the head bowed; at that part of a breath."""
    feet = {side: (foot[0::2][:2], foot[3]) for side, foot in zip(SIDES, (GUARD_LEFT, GUARD_RIGHT))}
    # the chest fills first, and then what hangs from it goes up
    full, lifted = ((1.0 - np.cos(TURN * at)) / 2.0 for at in (phase, phase - 0.06))
    sway = np.sin(TURN * phase)
    (left, up, ahead), turn = GUARD_HIPS

    return posed(
        sources, "_Free", (left + 0.012 * sway, up + 0.009 * full, ahead), turn, (-0.3 + 0.012 * sway, 0.24 - 0.05 * full, 0.0),
        (-0.41 - 0.008 * lifted, 0.87 + 0.022 * lifted, 0.08), (-0.5, 0.1, -1.0), (-0.44 + 0.02 * sway, -0.54 + 0.025 * lifted, 0.72), feet,
        (0.42 + 0.008 * lifted, 0.9 + 0.024 * lifted, 0.16),
    )


def foot_of(side: str, phase: float, pace: float = WALK_SPEED * PACES, lands: float = LANDS, aside: float = ASIDE) -> tuple:
    """(to his left, over the ground, ahead; turn to his left, heel) of a foot, from when it lands. On the ground it goes back as fast
    as he goes ahead."""
    swing = float(np.clip((phase - SUPPORT) / (1.0 - SUPPORT), 0.0, 1.0))
    toes = 0.3 * ease(swing, 0.5, 0.82) * (1.0 - ease(swing, 0.86, 1.0))
    heel = 0.6 * ease(phase, 0.6 * SUPPORT, SUPPORT) * (1.0 - ease(swing, 0.05, 0.6))
    arc = np.sin(np.pi * swing) ** 2
    out = 1.0 if side == "l" else -1.0

    return (out * (aside + 0.025 * arc), 0.075 * arc * (1.4 - swing) + SOLE * np.sin(toes), lands + pace * (ease(swing) - phase), out * 0.12, heel - toes)


def on_the_way(sources: Sources, phase: float) -> Pose:
    """At that part of a pair of steps, from when the left foot lands. The hips go over the foot that carries him, the chest turns
    against them and the arms come after it."""
    angle = TURN * phase
    sinks = np.cos(2.0 * (angle - 0.45))
    hips = (0.045 * np.sin(angle), 0.872 - 0.025 * sinks, -0.04)
    turn = times(about((0, 1, 0), -0.12 * np.cos(angle)), times(about((1, 0, 0), 0.05), about((0, 0, 1), 0.05 * np.sin(angle))))
    swings, hangs = np.cos(angle - 0.4), np.cos(angle - 0.7)
    feet = {side: (foot[0::2][:2], foot[3]) for side, foot in zip(SIDES, (GUARD_LEFT, GUARD_RIGHT))}
    pose = posed(
        sources, "_Free", hips, -0.12 * np.cos(angle), (-0.1 + 0.11 * swings, 0.19 + 0.025 * sinks, 0.03 * np.sin(angle - 0.25)),
        (-0.42, 0.8 - 0.012 * sinks, -0.13 + 0.05 * hangs), (-0.6, 0.1, -0.8), (-0.3 + 0.03 * np.sin(angle - 0.9), -0.5, -0.83), feet,
        (0.4, 0.84 + 0.03 * hangs * hangs, 0.03 - 0.19 * hangs),
    )
    pose = stepping(pose, np.array(hips), times(turn, sources.rig.rest_world[1][sources.rig.at["pelvis"]]), {"l": foot_of("l", phase % 1.0), "r": foot_of("r", (phase + 0.5) % 1.0)})

    return watching(pose)


def shaped(sources: Sources, shape: Shape) -> Pose:
    pose = posed(sources, "_Free", *shape[:6], UNDER, shape.free).hand("l", shape.free, shape.out, shape.edge)

    if shape.is_fist:
        for name in pose.rig.children("hand_l")[1:]:
            pose.turns[pose.rig.at[name]] = sources.guards["_Dual"].turns[pose.rig.at[name]]

        pose.touch()

    return pose


def marching(sources: Sources, phase: float) -> Pose:
    """At that part of a pair of steps of the march, from when the left foot lands: tall and in no hurry, the chest open and the head
    bowed at the prey, the arms hanging wide with the points of the daggers down. All of his weight comes down with each step, and
    what hangs from the shoulders comes after it."""
    angle = TURN * phase
    lands = np.cos(2.0 * (angle - 0.55))
    swing, late = np.cos(angle - 0.25), np.cos(angle - 0.75)
    hips, turn = (0.05 * np.sin(angle - 0.1), 0.895 - 0.022 * lands, -0.03), -0.13 * np.cos(angle)
    pose = shaped(sources, Shape(
        hips, turn, (0.1 * swing, 0.03 + 0.02 * lands, 0.035 * np.sin(angle - 0.25)),
        (-0.47, 0.8 - 0.012 * lands, 0.03 - 0.13 * late), (-0.6, 0.0, -0.8), (-0.32, -0.8, 0.5 - 0.12 * late),
        (0.47, 0.8 - 0.012 * lands, 0.03 + 0.13 * late), (0.6, 0.0, -0.8), (0.32, -0.8, 0.5 + 0.12 * late), True,
    ))
    tilt = times(about((0, 1, 0), turn), about((0, 0, 1), 0.045 * np.sin(angle)))
    feet = {side: foot_of(side, (phase + late) % 1.0, MARCH_SPEED * MARCH, MARCH_LANDS, MARCH_ASIDE) for side, late in (("l", 0.0), ("r", 0.5))}

    return watching(stepping(pose, np.array(hips), times(tilt, sources.rig.rest_world[1][sources.rig.at["pelvis"]]), feet))


def stood(sources: Sources) -> dict:
    """The clips, by name, one pose for each key."""
    looped = lambda seconds: np.arange(round(seconds * RATE) + 1) / round(seconds * RATE)

    return {
        "Sword_Idle_Loop": [on_guard(sources, phase) for phase in looped(BREATH)],
        "Sword_Walk_Loop": off_the_floor([on_the_way(sources, phase) for phase in looped(PACES)], BLADE, TRAILS),
        "March_Loop": [marching(sources, phase) for phase in looped(MARCH)],
    }
