"""Goblin of floor 1: `art/creatures/goblin/goblin.glb` from the raw Tripo model. See `creature_pipeline.py`.

The raw goblin stands crouched behind a round shield strapped to its left forearm, a curved blade in the right
hand pointing forward beside the shield. Shield and blade are one piece with the body in the raw file; in the
game mesh their vertices follow one bone only (`rigid`), so they never bend.

Clips are played in place (the game moves the body). Walk and Run are keyed for the game's own speeds
(`CreatureStats.SPEED_BY_SPECIES`: 1.3 and 5.0 m/s), so the feet do not slide. Attack: 0.5 s wind-up (shield pulled in, blade drawn back, trunk coiled to its right; the game's
warning is 0.55 s), the slash crosses from right to left and lands at 0.6 s, holds two frames, back in guard by
1.2 s. Shoot is an overhand throw: back at 0.45 s, release at 0.56 s.
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import creature_pipeline as pipeline  # noqa: E402
from creature_pipeline import pulse, ramp, step, stride_for, wave  # noqa: E402

WALK_SPEED = 1.3
RUN_SPEED = 5.0
WALK_SECONDS = 0.6
RUN_SECONDS = 0.4
WALK_DUTY = 0.6
RUN_DUTY = 0.25  # each foot down for three frames, both in the air between: a scrappy sprint on short legs
LYING_DROP = 0.5  # more than enough: the pipeline rests the fallen body on the ground


def dart(time: float, moments: tuple) -> float:
    """A head that snaps to a new angle and holds it: `moments` = (second, value) pairs, 0.08 s per snap."""
    value = 0.0

    for second, target in moments:
        value += (target - value) * ramp(time, second, second + 0.08)

    return value


def idle(time: float) -> dict:
    breath = wave(time, 1.5)
    shift = wave(time, 3.0)
    look = dart(time, ((0.4, 22.0), (1.1, -16.0), (1.9, 8.0), (2.6, 0.0)))
    twitch = pulse(time, 1.1, 1.16, 1.4)

    return {
        "hips": {"loc": (0.015 * shift, 0.0, -0.015 + 0.01 * breath), "rot": (0.0, 0.0, 2.0 * shift)},
        "spine": {"rot": (1.5 * breath, 0.3 * look, -2.0 * shift)},
        "chest": {"rot": (1.5 * breath, 0.0, 0.0)},
        "neck": {"rot": (0.0, 0.4 * look, 0.0)},
        "head": {"rot": (-2.0 * breath + 5.0 * twitch, 0.6 * look, 0.2 * look)},
        "arm.L": {"rot": (2.0 * wave(time, 1.5, -0.15), 0.0, 0.0)},
        "arm.R": {"rot": (4.0 * wave(time, 1.5, -0.2) + 10.0 * twitch, 0.0, 0.0)},
        "forearm.R": {"rot": (6.0 * wave(time, 1.5, -0.3) + 14.0 * twitch, 0.0, 0.0)},
    }


def walk(time: float) -> dict:
    cycle = time / WALK_SECONDS
    sway = wave(time, WALK_SECONDS, 0.125)
    bounce = wave(time, WALK_SECONDS / 2, 0.1)

    return {
        "ik.leg.L": step(cycle, WALK_DUTY, stride_for(WALK_SPEED, WALK_DUTY, WALK_SECONDS), 0.1),
        "ik.leg.R": step(cycle + 0.5, WALK_DUTY, stride_for(WALK_SPEED, WALK_DUTY, WALK_SECONDS), 0.1),
        "hips": {"loc": (-0.02 * sway, 0.0, -0.035 + 0.02 * bounce), "rot": (-4.0, 6.0 * wave(time, WALK_SECONDS), -3.0 * sway)},
        "spine": {"rot": (-2.0, -5.0 * wave(time, WALK_SECONDS), 2.0 * sway)},
        "chest": {"rot": (0.0, -5.0 * wave(time, WALK_SECONDS), 0.0)},
        "head": {"rot": (4.0 + 2.0 * bounce, 4.0 * wave(time, WALK_SECONDS), 0.0)},
        "arm.L": {"rot": (3.0 * wave(time, WALK_SECONDS / 2, -0.1), 0.0, 0.0)},
        "arm.R": {"rot": (-14.0 * wave(time, WALK_SECONDS, -0.05), 0.0, 0.0)},
        "forearm.R": {"rot": (8.0 - 10.0 * wave(time, WALK_SECONDS, -0.15), 0.0, 0.0)},
    }


def run(time: float) -> dict:
    cycle = time / RUN_SECONDS
    bounce = wave(time, RUN_SECONDS / 2, 0.15)
    twist = wave(time, RUN_SECONDS)

    return {
        "ik.leg.L": step(cycle, RUN_DUTY, stride_for(RUN_SPEED, RUN_DUTY, RUN_SECONDS), 0.2, 35.0, pipeline.UNDER_TOP["leg.L"]),
        "ik.leg.R": step(cycle + 0.5, RUN_DUTY, stride_for(RUN_SPEED, RUN_DUTY, RUN_SECONDS), 0.2, 35.0, pipeline.UNDER_TOP["leg.R"]),
        "hips": {"loc": (0.0, -0.05, -0.05 + 0.035 * bounce), "rot": (-14.0, 9.0 * twist, 0.0)},
        "spine": {"rot": (-4.0, -8.0 * twist, 0.0)},
        "chest": {"rot": (-2.0, -8.0 * twist, 0.0)},
        "neck": {"rot": (8.0, 0.0, 0.0)},
        "head": {"rot": (10.0 + 3.0 * bounce, 5.0 * twist, 0.0)},
        "arm.L": {"rot": (-6.0 + 5.0 * wave(time, RUN_SECONDS / 2, -0.1), 0.0, 0.0)},
        "arm.R": {"rot": (-30.0 - 22.0 * wave(time, RUN_SECONDS, -0.05), -10.0, 0.0)},
        "forearm.R": {"rot": (20.0 - 16.0 * wave(time, RUN_SECONDS, -0.15), 0.0, 0.0)},
    }


def attack(time: float) -> dict:
    """Slash from behind the shield: coils to its right with the blade drawn back, whips across to the left."""
    coil = ramp(time, 0.0, 0.36) * (1.0 - ramp(time, 0.5, 0.58))
    cut = ramp(time, 0.5, 0.6) * (1.0 - ramp(time, 0.68, 1.1))
    late = ramp(time, 0.53, 0.64) * (1.0 - ramp(time, 0.74, 1.15))
    lunge = ramp(time, 0.48, 0.6) * (1.0 - ramp(time, 0.75, 1.15))
    shake = pulse(time, 0.3, 0.4, 0.5) * wave(time, 0.09)

    return {
        "ik.leg.R": {"loc": (0.0, -0.22 * lunge, 0.07 * pulse(time, 0.47, 0.52, 0.6) + 0.05 * pulse(time, 0.85, 0.97, 1.1))},
        "hips": {"loc": (0.0, 0.06 * coil - 0.16 * lunge, -0.07 * coil - 0.04 * lunge), "rot": (4.0 * coil - 8.0 * lunge, -12.0 * coil + 10.0 * cut, 0.0)},
        "spine": {"rot": (3.0 * coil - 6.0 * late, -12.0 * coil + 10.0 * late, 0.0)},
        "chest": {"rot": (0.0, -12.0 * coil + 12.0 * late + 1.5 * shake, 0.0)},
        "neck": {"rot": (0.0, 14.0 * coil - 8.0 * late, 0.0)},
        "head": {"rot": (-4.0 * coil + 6.0 * late, 14.0 * coil - 10.0 * late, 0.0)},
        "arm.L": {"rot": (-10.0 * coil - 8.0 * cut, 12.0 * coil + 34.0 * cut, 0.0)},  # the shield opens to let the blade through
        "arm.R": {"rot": (-50.0 * coil + 62.0 * cut + 2.0 * shake, -34.0 * coil + 44.0 * cut, -24.0 * coil + 10.0 * cut)},
        "forearm.R": {"rot": (30.0 * coil + 16.0 * late, -10.0 * coil + 26.0 * late, 0.0)},
        "hand.R": {"rot": (20.0 * coil - 14.0 * late, -16.0 * coil + 30.0 * late, 0.0)},
    }


def shoot(time: float) -> dict:
    """Overhand throw: rocks back with the arm cocked behind the head, steps and whips it over; release 0.56 s."""
    cock = ramp(time, 0.0, 0.38) * (1.0 - ramp(time, 0.45, 0.53))
    throw = ramp(time, 0.45, 0.56) * (1.0 - ramp(time, 0.7, 1.05))
    follow = ramp(time, 0.54, 0.68) * (1.0 - ramp(time, 0.78, 1.1))

    return {
        "ik.leg.L": {"loc": (0.0, -0.18 * ramp(time, 0.38, 0.5) * (1.0 - ramp(time, 0.8, 1.1)), 0.06 * pulse(time, 0.36, 0.43, 0.5) + 0.05 * pulse(time, 0.82, 0.95, 1.08))},
        "hips": {"loc": (0.0, 0.07 * cock - 0.13 * throw, -0.03 * cock - 0.05 * throw), "rot": (8.0 * cock - 8.0 * throw, -14.0 * cock + 8.0 * throw, 0.0)},
        "spine": {"rot": (8.0 * cock - 9.0 * follow, -10.0 * cock + 8.0 * follow, 0.0)},
        "chest": {"rot": (8.0 * cock - 9.0 * follow, -10.0 * cock + 8.0 * follow, 0.0)},
        "head": {"rot": (-10.0 * cock + 12.0 * follow, 18.0 * cock - 10.0 * follow, 0.0)},
        "arm.L": {"rot": (8.0 * cock - 18.0 * throw, 10.0 * cock, 14.0 * throw)},
        "arm.R": {"rot": (150.0 * cock + 45.0 * throw - 20.0 * follow, -20.0 * cock + 30.0 * follow, -30.0 * cock)},
        "forearm.R": {"rot": (60.0 * cock - 20.0 * throw, 0.0, 0.0)},
        "hand.R": {"rot": (30.0 * cock - 10.0 * follow, 0.0, 0.0)},
    }


def hit(time: float) -> dict:
    jolt = ramp(time, 0.0, 0.06) * (1.0 - ramp(time, 0.12, 0.42))

    return {
        "ik.leg.R": {"loc": (0.0, 0.1 * jolt, 0.05 * pulse(time, 0.02, 0.08, 0.18))},
        "hips": {"loc": (0.0, 0.09 * jolt, -0.07 * jolt), "rot": (10.0 * jolt, -6.0 * jolt, 0.0)},
        "spine": {"rot": (8.0 * jolt, -6.0 * jolt, 0.0)},
        "chest": {"rot": (6.0 * jolt, 0.0, 0.0)},
        "neck": {"rot": (12.0 * jolt, 0.0, 0.0)},
        "head": {"rot": (20.0 * jolt, -14.0 * jolt, 8.0 * jolt)},
        "arm.L": {"rot": (-10.0 * jolt, 16.0 * jolt, 0.0)},
        "arm.R": {"rot": (-24.0 * jolt, -20.0 * jolt, -16.0 * jolt)},
    }


def death(time: float) -> dict:
    """Knocked off its feet onto its back: the shield comes down on its chest, the blade arm flops out."""
    reel = pulse(time, 0.0, 0.14, 0.45)
    fall = ramp(time, 0.25, 0.75)
    bounce = pulse(time, 0.75, 0.84, 1.0)
    limp = ramp(time, 0.7, 1.2)

    return {
        "ik": 1.0 - ramp(time, 0.2, 0.4),
        "hips": {"loc": (0.0, 0.1 * reel + 0.12 * fall, -LYING_DROP * fall + 0.04 * bounce), "rot": (12.0 * reel + 84.0 * fall - 5.0 * bounce, 0.0, 0.0)},
        "spine": {"rot": (8.0 * reel + 6.0 * limp, 0.0, 0.0)},
        "chest": {"rot": (8.0 * limp, 0.0, 0.0)},
        "neck": {"rot": (16.0 * reel + 10.0 * limp, 0.0, 0.0)},
        "head": {"rot": (20.0 * reel + 8.0 * limp, 18.0 * limp, 0.0)},
        "arm.L": {"rot": (-30.0 * fall - 14.0 * limp, 10.0 * limp, 0.0)},
        "forearm.L": {"rot": (-18.0 * limp, 0.0, 0.0)},
        "arm.R": {"rot": (30.0 * reel - 10.0 * limp, -70.0 * fall, -30.0 * limp)},
        "forearm.R": {"rot": (0.0, -30.0 * limp, 0.0)},
        "thigh.L": {"rot": (-20.0 * fall + 30.0 * limp, 0.0, 6.0 * limp)},
        "shin.L": {"rot": (-36.0 * limp, 0.0, 0.0)},
        "thigh.R": {"rot": (-34.0 * fall + 30.0 * limp, 0.0, -10.0 * limp)},
        "shin.R": {"rot": (-20.0 * limp, 0.0, 0.0)},
    }


def death_spun(time: float) -> dict:
    """The blow spins it half round on one foot, arms flung wide; it staggers a step, the knees go and it drops on
    its right side with the shield on top. Still from 1.5 s on."""
    spin = ramp(time, 0.0, 0.42)
    fling = pulse(time, 0.0, 0.2, 0.6)
    buckle = ramp(time, 0.36, 0.62)
    fall = ramp(time, 0.5, 0.95)
    bounce = pulse(time, 0.95, 1.03, 1.2)
    limp = ramp(time, 0.9, 1.5)

    return {
        "ik": 1.0 - ramp(time, 0.42, 0.6),
        "ik.leg.L": {"loc": (0.0, 0.0, 0.14 * pulse(time, 0.02, 0.2, 0.4))},
        "hips": {"loc": (-0.14 * fall, 0.12 * spin, -0.16 * buckle * (1.0 - fall) - LYING_DROP * fall + 0.04 * bounce),
                 "rot": (10.0 * fling, 150.0 * spin, -14.0 * fling - 84.0 * fall + 5.0 * bounce)},
        "spine": {"rot": (6.0 * fling - 8.0 * buckle * (1.0 - limp), 14.0 * fling, 4.0 * limp)},
        "chest": {"rot": (0.0, 16.0 * fling, 4.0 * limp)},
        "neck": {"rot": (10.0 * fling, -20.0 * fling, 6.0 * limp)},
        "head": {"rot": (16.0 * fling - 8.0 * limp, -26.0 * fling, 8.0 * limp)},
        "arm.L": {"rot": (0.0, 40.0 * fling, 40.0 * fling)},
        "forearm.L": {"rot": (-14.0 * limp, 0.0, 0.0)},
        "arm.R": {"rot": (20.0 * fling, -30.0 * fling, -50.0 * fling * (1.0 - fall) + 115.0 * fall)},  # overhead: the body does not rest on it
        "forearm.R": {"rot": (0.0, 0.0, 0.0)},
        "thigh.L": {"rot": (28.0 * buckle, 0.0, 0.0)},
        "shin.L": {"rot": (-50.0 * buckle, 0.0, 0.0)},
        "thigh.R": {"rot": (16.0 * buckle, 0.0, 0.0)},
        "shin.R": {"rot": (-34.0 * buckle - 6.0 * limp, 0.0, 0.0)},
    }


def death_kneel(time: float) -> dict:
    """Doubles over the wound, drops to its knees, sways there with the head hanging, then pitches forward on its
    face; the shield arm is flung out to the side and the blade drops from the other. Still from 1.75 s on."""
    clutch = ramp(time, 0.0, 0.14)
    kneel = ramp(time, 0.14, 0.5)
    sway = pulse(time, 0.45, 0.7, 0.95)
    fall = ramp(time, 0.9, 1.3)
    bounce = pulse(time, 1.28, 1.36, 1.52)
    limp = ramp(time, 1.25, 1.75)
    up = 1.0 - fall

    return {
        "ik": 1.0 - ramp(time, 0.85, 1.0),
        "hips": {"loc": (0.0, 0.06 * clutch - 0.1 * kneel - 0.2 * fall, -0.3 * kneel * up - LYING_DROP * fall + 0.035 * bounce),
                 "rot": (-10.0 * clutch * up + 6.0 * sway - 84.0 * fall + 4.0 * bounce, 0.0, 5.0 * sway)},
        "spine": {"rot": (-18.0 * clutch * up, 0.0, 6.0 * sway)},
        "chest": {"rot": (-14.0 * clutch * up, 0.0, 0.0)},
        "neck": {"rot": (-12.0 * kneel * up + 12.0 * limp, 0.0, 0.0)},
        "head": {"rot": (16.0 * clutch * (1.0 - kneel) - 26.0 * kneel * up + 14.0 * limp, 30.0 * limp, 8.0 * sway)},
        "arm.L": {"rot": (0.0, 70.0 * fall, 20.0 * kneel + 40.0 * fall)},
        "forearm.L": {"rot": (-20.0 * clutch * up, 0.0, 0.0)},
        "arm.R": {"rot": (-20.0 * clutch * up, 30.0 * clutch * up - 50.0 * fall, -20.0 * limp)},
        "forearm.R": {"rot": (0.0, 40.0 * clutch * up - 20.0 * limp, 0.0)},
        "thigh.L": {"rot": (60.0 * kneel * fall - 50.0 * limp, 0.0, 6.0 * limp)},
        "shin.L": {"rot": (-100.0 * kneel * fall + 80.0 * limp, 0.0, 0.0)},
        "thigh.R": {"rot": (60.0 * kneel * fall - 44.0 * limp, 0.0, -8.0 * limp)},
        "shin.R": {"rot": (-100.0 * kneel * fall + 70.0 * limp, 0.0, 0.0)},
    }


CONFIG = {
    "species": "goblin",
    "cut_z": 0.088,
    "height_mark_z": 1.0,
    "height": 1.2,
    "review_span": 2.0,
    "speeds": {"Walk": WALK_SPEED, "Run": RUN_SPEED},
    "mirror": False,
    # the shield arm hangs in front of the thigh: the arms share no skin with the legs
    "part_chains": {"arm.L": ("arm.L", "forearm.L"), "arm.R": ("arm.R", "forearm.R", "hand.R")},
    "bones": [
        ("root", None, (0, 0, 0), (0, -0.2, 0)),
        ("hips", "root", (0, 0.09, 0.50), (0, 0.04, 0.62)),
        ("spine", "hips", (0, 0.04, 0.62), (0, -0.03, 0.74)),
        ("chest", "spine", (0, -0.03, 0.74), (0, -0.12, 0.86)),
        ("neck", "chest", (0, -0.12, 0.86), (0, -0.20, 0.92)),
        ("head", "neck", (0, -0.20, 0.92), (0, -0.28, 1.08)),
        ("arm.L", "chest", (0.15, -0.08, 0.84), (0.27, -0.16, 0.70)),
        ("forearm.L", "arm.L", (0.27, -0.16, 0.70), (0.21, -0.33, 0.64)),
        ("arm.R", "chest", (-0.17, -0.08, 0.87), (-0.31, -0.08, 0.70)),
        ("forearm.R", "arm.R", (-0.31, -0.08, 0.70), (-0.46, -0.07, 0.54)),
        ("hand.R", "forearm.R", (-0.46, -0.07, 0.54), (-0.50, -0.14, 0.52)),
    ],
    "legs": {
        "leg": {"bones": ("thigh", "shin", "foot"), "parent": "hips", "top": (0.12, 0.09, 0.50), "ankle_height": 0.09, "bend": -0.07},
    },
    "rigid": [
        {"bone": "forearm.L", "from": (0.2, -0.39, 0.64), "to": (0.61, -1.3, 0.64), "radius": 0.29, "flat": 0.07},
        {"bone": "hand.R", "from": (-0.5, -0.1, 0.53), "to": (-0.24, -0.7, 0.75), "radius": 0.075},
    ],
    "clips": {"Idle": (3.0, idle), "Walk": (WALK_SECONDS, walk), "Run": (RUN_SECONDS, run), "Attack": (1.2, attack), "Shoot": (1.1, shoot),
              "Hit": (0.45, hit), "Death": (1.4, death), "Death_B": (1.6, death_spun), "Death_C": (1.9, death_kneel)},
}

if __name__ == "__main__":
    pipeline.build(CONFIG)
