"""Wolf of floor 1: `art/creatures/wolf/wolf.glb` from the raw Tripo model. See `creature_pipeline.py`.

The raw wolf is a hunched, heavy-maned beast: short body, high shoulders, hind legs gathered under it. The tail
floats loose behind the rump in the raw file and is pushed into the body before the skin is rebuilt.
The left hind paw rests against the fore paw: the pipeline parts the skin of the limbs (`part_legs`, `cut_bridges`).
Hip and shoulder joints sit inside the body, above the belly line, so the short legs reach a gallop step.

Clips are played in place (the game moves the body). Walk and Run are keyed for the game's own speeds
(`CreatureStats.SPEED_BY_SPECIES`: 1.4 and 7.5 m/s), so the paws do not slide; the Run is a rotary gallop with the
spine folding and opening, three strides a second, each paw down for a fifth of the cycle. Attack: 0.4 s crouch with the head low (the
game's warning time), the lunge lands the bite at 0.52 s, one shake of the head, hops back by 1.1 s.
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import creature_pipeline as pipeline  # noqa: E402
from creature_pipeline import pulse, ramp, step, stride_for, wave  # noqa: E402

WALK_SPEED = 1.4
RUN_SPEED = 7.5
WALK_SECONDS = 0.4
RUN_SECONDS = 1.0 / 3.0  # ten frames: each paw is down for two of them
WALK_DUTY = 0.6
RUN_DUTY = 0.2
RUN_CROUCH = -0.08  # the body sinks on each pair of paws
RUN_BOUND = 0.03  # and is thrown up between the pairs, when no paw is down
RUN_SURGE = 0.045  # the body gives with each pair of paws on the ground: the short hind legs reach the whole step
LYING_DROP = 0.4  # more than enough: the pipeline rests the fallen body on the ground
LYING_SAG = 0.12
WALK_PHASES = {"hind.L": 0.0, "front.L": 0.25, "hind.R": 0.5, "front.R": 0.75}
# a leg with phase p is down while the cycle is in [-p, duty - p]: hind pair 0..0.3, fore pair 0.5..0.8
TAIL_LAG = 0.05  # each tail bone moves this much later than the one before it: the tail whips, it is no stick
RUN_PHASES = {"hind.L": 0.0, "hind.R": 0.9, "front.R": 0.5, "front.L": 0.4}


def idle(time: float) -> dict:
    breath = wave(time, 1.5)
    scan = wave(time, 3.0)
    snarl = pulse(time, 1.7, 1.85, 2.3)
    shift = wave(time, 3.0, 0.25)

    return {
        "hips": {"loc": (0.008 * shift, 0.0, 0.004 * breath), "rot": (0.0, 0.0, 1.5 * shift)},
        "chest": {"rot": (1.5 * breath, 2.0 * scan, 0.0)},
        "neck": {"rot": (-3.0 + 5.0 * snarl, 7.0 * scan, 0.0)},
        "head": {"rot": (-2.0 + 7.0 * snarl + 1.5 * wave(time, 1.5, 0.2), 9.0 * wave(time, 3.0, -0.08), 3.0 * scan)},
        "tail": {"rot": (-3.0 * breath, 9.0 * wave(time, 3.0, 0.15), 0.0)},
        "tail_tip": {"rot": (-4.0 * breath, 12.0 * wave(time, 3.0, 0.02) + 6.0 * snarl * wave(time, 0.2), 0.0)},
        "tail_end": {"rot": (-3.0 * breath, 14.0 * wave(time, 3.0, -0.1) + 8.0 * snarl * wave(time, 0.2, -0.3), 0.0)},
    }


def walk(time: float) -> dict:
    cycle = time / WALK_SECONDS
    pose = {f"ik.{leg}": step(cycle + phase, WALK_DUTY, stride_for(WALK_SPEED, WALK_DUTY, WALK_SECONDS), 0.07) for leg, phase in WALK_PHASES.items()}
    sway = wave(time, WALK_SECONDS)

    pose.update({
        "hips": {"loc": (0.01 * sway, 0.0, -0.015 + 0.008 * wave(time, WALK_SECONDS / 2)), "rot": (0.0, 3.0 * sway, 2.5 * wave(time, WALK_SECONDS, 0.25))},
        "spine": {"rot": (0.0, -2.0 * sway, 0.0)},
        "chest": {"rot": (0.0, -4.0 * sway, -3.0 * wave(time, WALK_SECONDS, 0.25))},
        "neck": {"rot": (-6.0 + 1.5 * wave(time, WALK_SECONDS / 2, 0.1), 2.0 * sway, 0.0)},
        "head": {"rot": (-4.0 + 2.0 * wave(time, WALK_SECONDS / 2, 0.3), 2.0 * sway, 0.0)},
        "tail": {"rot": (-8.0, 10.0 * wave(time, WALK_SECONDS, 0.35), 0.0)},
        "tail_tip": {"rot": (-6.0, 12.0 * wave(time, WALK_SECONDS, 0.2), 0.0)},
        "tail_end": {"rot": (-6.0, 14.0 * wave(time, WALK_SECONDS, 0.05), 0.0)},
    })

    return pose


def run(time: float) -> dict:
    """Rotary gallop: the hind pair lands and drives, the back opens, the fore pair lands, the back folds."""
    cycle = time / RUN_SECONDS
    pose = {f"ik.{leg}": step(cycle + phase, RUN_DUTY, stride_for(RUN_SPEED, RUN_DUTY, RUN_SECONDS), 0.13, 35.0, pipeline.UNDER_TOP[leg]) for leg, phase in RUN_PHASES.items()}
    fold = wave(time, RUN_SECONDS, 0.3)

    # the tail is a thin shell over the rump: it streams pressed low against it, a wide swing would show the gap behind
    pose.update({
        "hips": {"loc": (0.0, RUN_SURGE * wave(time, RUN_SECONDS / 2, -0.3), RUN_CROUCH + RUN_BOUND * (1.0 + wave(time, RUN_SECONDS / 2, 0.45))), "rot": (9.0 * fold, 0.0, 0.0)},
        "spine": {"rot": (-6.0 * fold, 0.0, 0.0)},
        "chest": {"rot": (-10.0 * fold, 0.0, 0.0)},
        "neck": {"rot": (-10.0 + 5.0 * fold, 0.0, 0.0)},
        "head": {"rot": (-4.0 + 6.0 * wave(time, RUN_SECONDS, 0.45), 0.0, 0.0)},
        "tail": {"rot": (-38.0 + 5.0 * wave(time, RUN_SECONDS, 0.7), 0.0, 0.0)},
        "tail_tip": {"rot": (-24.0 + 7.0 * wave(time, RUN_SECONDS, 0.7 - TAIL_LAG / RUN_SECONDS), 0.0, 0.0)},
        "tail_end": {"rot": (-22.0 + 9.0 * wave(time, RUN_SECONDS, 0.7 - 2.0 * TAIL_LAG / RUN_SECONDS), 0.0, 0.0)},
    })

    return pose


def attack_tail(time: float, tuck: float, stream: float) -> float:
    """How far one tail bone leans back (degrees): tucked in the crouch, thrown back by the spring, then it settles
    with one swing past the rest. Each bone further down the tail is asked a little later, so the tail whips."""
    coil = ramp(time, 0.0, 0.28) * (1.0 - ramp(time, 0.4, 0.48))
    thrown = ramp(time, 0.4, 0.52) * (1.0 - ramp(time, 0.62, 0.9))
    settle = pulse(time, 0.85, 0.97, 1.1)

    return -tuck * coil + stream * thrown - 0.25 * stream * settle


def attack(time: float) -> dict:
    """Lunge bite: crouches back with the head low (0-0.4 s), springs (0.4-0.52 s), bites and shakes, hops back."""
    coil = ramp(time, 0.0, 0.28) * (1.0 - ramp(time, 0.4, 0.48))
    lunge = ramp(time, 0.4, 0.52) * (1.0 - ramp(time, 0.68, 1.05))
    gape = pulse(time, 0.38, 0.46, 0.53)
    bite = ramp(time, 0.5, 0.54) * (1.0 - ramp(time, 0.66, 0.85))
    shake = bite * wave(time - 0.52, 0.14)
    leap = pulse(time, 0.4, 0.46, 0.54)
    back_hop = pulse(time, 0.7, 0.85, 1.0)
    fore = {"loc": (0.0, -0.24 * lunge, 0.12 * leap + 0.05 * back_hop), "rot": (-30.0 * leap, 0.0, 0.0)}
    hind = {"loc": (0.0, -0.1 * lunge, 0.04 * leap + 0.04 * pulse(time, 0.75, 0.9, 1.05))}

    return {
        "hips": {"loc": (0.0, 0.12 * coil - 0.3 * lunge, -0.09 * coil + 0.05 * leap - 0.03 * bite), "rot": (-8.0 * coil + 12.0 * leap - 5.0 * bite, 0.0, 4.0 * shake)},
        "spine": {"rot": (6.0 * coil - 5.0 * leap, 0.0, 0.0)},
        "chest": {"rot": (-10.0 * coil + 8.0 * leap, 5.0 * shake, 0.0)},
        "neck": {"rot": (-14.0 * coil + 16.0 * gape - 10.0 * bite, 12.0 * shake, 0.0)},
        "head": {"rot": (-10.0 * coil + 30.0 * gape - 16.0 * bite, 20.0 * shake, 14.0 * shake)},
        "tail": {"rot": (attack_tail(time, 22.0, 16.0), -8.0 * shake, 0.0)},
        "tail_tip": {"rot": (attack_tail(time - TAIL_LAG, 14.0, 12.0), -12.0 * shake, 0.0)},
        "tail_end": {"rot": (attack_tail(time - 2.0 * TAIL_LAG, 12.0, 14.0), -16.0 * shake, 0.0)},
        "ik.front.L": fore,
        "ik.front.R": fore,
        "ik.hind.L": hind,
        "ik.hind.R": hind,
    }


def hit_jolt(time: float) -> float:
    return ramp(time, 0.0, 0.06) * (1.0 - ramp(time, 0.12, 0.42))


def hit(time: float) -> dict:
    jolt = hit_jolt(time)
    skip = pulse(time, 0.03, 0.1, 0.22)

    return {
        "hips": {"loc": (-0.05 * jolt, 0.08 * jolt, -0.05 * jolt), "rot": (-6.0 * jolt, 0.0, -7.0 * jolt)},
        "chest": {"rot": (8.0 * jolt, -8.0 * jolt, -5.0 * jolt)},
        "neck": {"rot": (16.0 * jolt, -16.0 * jolt, 0.0)},
        "head": {"rot": (18.0 * jolt, -22.0 * jolt, -12.0 * jolt)},
        "tail": {"rot": (-30.0 * jolt, 0.0, 0.0)},
        "tail_tip": {"rot": (-18.0 * hit_jolt(time - TAIL_LAG), 0.0, 0.0)},
        "tail_end": {"rot": (-16.0 * hit_jolt(time - 2.0 * TAIL_LAG), 0.0, 0.0)},
        "ik.front.L": {"loc": (0.0, 0.06 * jolt, 0.06 * skip)},
        "ik.front.R": {"loc": (0.0, 0.05 * jolt, 0.03 * pulse(time, 0.1, 0.17, 0.3))},
    }


def death(time: float) -> dict:
    """Yelps and rears its head, the forelegs give first, then it rolls on its left side; still from 1.25 s on."""
    yelp = pulse(time, 0.0, 0.12, 0.4)
    kneel = ramp(time, 0.2, 0.5)
    fall = ramp(time, 0.4, 0.82)
    bounce = pulse(time, 0.82, 0.9, 1.05)
    limp = ramp(time, 0.75, 1.25)
    fold = 24.0 * fall - 8.0 * limp
    sag = 1.0 - LYING_SAG * ramp(time, 0.8, 1.3)

    return {
        "ik": 1.0 - ramp(time, 0.3, 0.55),
        "hips": {"loc": (0.1 * fall, 0.06 * yelp, -0.06 * kneel * (1.0 - fall) - LYING_DROP * fall + 0.025 * bounce),
                 "rot": (-10.0 * kneel * (1.0 - fall), 0.0, 86.0 * fall - 4.0 * bounce), "scale": (sag, 1.0, 2.0 - sag)},
        "chest": {"rot": (-8.0 * kneel * (1.0 - limp), 6.0 * limp, 0.0)},
        "neck": {"rot": (20.0 * yelp - 4.0 * limp, 16.0 * limp, 0.0)},
        "head": {"rot": (26.0 * yelp - 6.0 * limp, 14.0 * limp, 0.0)},
        "tail": {"rot": (-55.0 * limp, 0.0, 0.0)},
        "tail_tip": {"rot": (-28.0 * ramp(time, 0.8, 1.32), 0.0, 0.0)},
        "tail_end": {"rot": (-24.0 * ramp(time, 0.85, 1.4), 0.0, 0.0)},
        "shoulder.R": {"rot": (fold, 0.0, 0.0)},
        "forearm.R": {"rot": (-1.5 * fold, 0.0, 0.0)},
        "shoulder.L": {"rot": (0.6 * fold, 0.0, 0.0)},
        "forearm.L": {"rot": (-fold, 0.0, 0.0)},
        "thigh.R": {"rot": (-fold, 0.0, 0.0)},
        "shin.R": {"rot": (1.3 * fold, 0.0, 0.0)},
        "thigh.L": {"rot": (-0.6 * fold, 0.0, 0.0)},
        "shin.L": {"rot": (fold, 0.0, 0.0)},
    }


def death_tumble(time: float) -> dict:
    """Thrown by the blow, as the wolves of Elden Ring are: the forequarters are knocked up and round to its right,
    it lands on its left side, the momentum carries it over its back and it flops onto the right side; the legs
    trail the roll and the tail whips after it. Still from 1.5 s on."""
    lift = pulse(time, 0.0, 0.14, 0.42)
    fall = ramp(time, 0.16, 0.5)
    over = ramp(time, 0.46, 0.98)
    bounce = pulse(time, 0.5, 0.58, 0.72) + 0.6 * pulse(time, 0.98, 1.06, 1.22)
    limp = ramp(time, 0.95, 1.5)
    trail = pulse(time, 0.4, 0.72, 1.15)
    fold = 26.0 * fall - 9.0 * limp
    sag = 1.0 - LYING_SAG * ramp(time, 1.0, 1.5)

    return {
        "ik": 1.0 - ramp(time, 0.04, 0.2),
        "hips": {"loc": (0.1 * fall + 0.3 * over, 0.16 * lift + 0.2 * fall, 0.12 * lift - LYING_DROP * fall + 0.035 * bounce),
                 "rot": (26.0 * lift, -34.0 * fall, 86.0 * fall + 182.0 * over - 5.0 * bounce), "scale": (sag, 1.0, 2.0 - sag)},
        "spine": {"rot": (0.0, -14.0 * trail, 12.0 * trail)},
        "chest": {"rot": (10.0 * lift, -12.0 * trail + 6.0 * limp, 14.0 * trail)},
        "neck": {"rot": (24.0 * lift - 6.0 * limp, -18.0 * trail - 14.0 * limp, 0.0)},
        "head": {"rot": (30.0 * lift - 8.0 * limp, -16.0 * trail - 12.0 * limp, 0.0)},
        "tail": {"rot": (40.0 * lift - 50.0 * limp, 36.0 * trail, 0.0)},
        "tail_tip": {"rot": (-26.0 * ramp(time, 1.0, 1.52), 30.0 * pulse(time, 0.46, 0.8, 1.2), 0.0)},
        "tail_end": {"rot": (-22.0 * ramp(time, 1.05, 1.56), 26.0 * pulse(time, 0.52, 0.88, 1.26), 0.0)},
        "shoulder.L": {"rot": (34.0 * lift + fold + 22.0 * trail, 0.0, 0.0)},
        "forearm.L": {"rot": (-44.0 * lift - 1.5 * fold, 0.0, 0.0)},
        "shoulder.R": {"rot": (28.0 * lift + 0.6 * fold - 18.0 * trail, 0.0, 0.0)},
        "forearm.R": {"rot": (-36.0 * lift - fold, 0.0, 0.0)},
        "thigh.L": {"rot": (-fold - 20.0 * trail, 0.0, 0.0)},
        "shin.L": {"rot": (1.3 * fold + 16.0 * trail, 0.0, 0.0)},
        "thigh.R": {"rot": (-0.6 * fold + 16.0 * trail, 0.0, 0.0)},
        "shin.R": {"rot": (fold, 0.0, 0.0)},
    }


def death_crumple(time: float) -> dict:
    """Hit in the hind quarters: the rump drops and it sits, snaps round at the wound with a yelp, the forelegs
    slide out from under it, chest and chin go down and it rolls onto its right side. Still from 1.6 s on."""
    sit = ramp(time, 0.0, 0.22)
    snap = pulse(time, 0.1, 0.28, 0.62)
    slide = ramp(time, 0.42, 0.8)
    fall = ramp(time, 0.66, 1.05)
    bounce = pulse(time, 1.03, 1.1, 1.26)
    limp = ramp(time, 1.0, 1.6)
    kick = pulse(time, 1.2, 1.3, 1.5)
    fold = 24.0 * fall - 8.0 * limp - 12.0 * kick
    sag = 1.0 - LYING_SAG * ramp(time, 1.05, 1.6)
    seated = sit * (1.0 - fall)

    return {
        "ik": 1.0 - ramp(time, 0.6, 0.8),
        "hips": {"loc": (-0.1 * fall, 0.05 * sit, -0.2 * seated - 0.1 * slide * (1.0 - fall) - LYING_DROP * fall + 0.03 * bounce),
                 "rot": (22.0 * seated * (1.0 - slide), 8.0 * snap, -86.0 * fall + 4.0 * bounce), "scale": (sag, 1.0, 2.0 - sag)},
        "spine": {"rot": (-8.0 * seated, 16.0 * snap, 0.0)},
        "chest": {"rot": (-10.0 * seated - 8.0 * slide * (1.0 - fall), 20.0 * snap - 6.0 * limp, 0.0)},
        "neck": {"rot": (14.0 * snap - 14.0 * slide * (1.0 - limp) - 4.0 * limp, 34.0 * snap - 14.0 * limp, 0.0)},
        "head": {"rot": (18.0 * snap - 8.0 * limp, 36.0 * snap - 12.0 * limp, 14.0 * snap)},
        "tail": {"rot": (-40.0 * sit - 20.0 * limp, 0.0, 0.0)},
        "tail_tip": {"rot": (-24.0 * ramp(time, 0.9, 1.5), 0.0, 0.0)},
        "tail_end": {"rot": (-20.0 * ramp(time, 0.95, 1.6), 0.0, 0.0)},
        "ik.front.L": {"loc": (0.06 * slide, -0.24 * slide, 0.0)},
        "ik.front.R": {"loc": (-0.06 * slide, -0.18 * slide, 0.0)},
        "ik.hind.L": {"loc": (0.04 * sit, -0.1 * sit, 0.0)},
        "ik.hind.R": {"loc": (-0.04 * sit, -0.12 * sit, 0.0)},
        "shoulder.L": {"rot": (fold, 0.0, 0.0)},
        "forearm.L": {"rot": (-1.5 * fold, 0.0, 0.0)},
        "shoulder.R": {"rot": (0.6 * fold, 0.0, 0.0)},
        "forearm.R": {"rot": (-fold, 0.0, 0.0)},
        "thigh.L": {"rot": (-fold, 0.0, 0.0)},
        "shin.L": {"rot": (1.3 * fold, 0.0, 0.0)},
        "thigh.R": {"rot": (-0.6 * fold, 0.0, 0.0)},
        "shin.R": {"rot": (fold, 0.0, 0.0)},
    }


CONFIG = {
    "species": "wolf",
    "cut_z": 0.08,
    "height_mark_z": 0.85,
    "height": 0.9,  # the thin mane spikes that set the raw height do not survive the remesh: ends 0.85 m
    "review_span": 1.6,
    "speeds": {"Walk": WALK_SPEED, "Run": RUN_SPEED},
    "voxel_size": 0.011,
    "smooth_iterations": 3,
    # the tail floats behind and to the right of the rump: pushed in until it sinks into the body
    "move_islands": [{"box": ((-0.4, 0.2, 0.1), (0.0, 0.6, 0.8)), "by": (0.17, -0.12, 0.0), "least_vertices": 5000}],
    # the tail hangs against the hind legs: its skin is kept apart from theirs
    "part_chains": {"tail": ("tail", "tail_tip", "tail_end")},
    "bones": [
        ("root", None, (0, 0, 0), (0, -0.2, 0)),
        ("hips", "root", (0, 0.28, 0.40), (0, 0.12, 0.50)),
        ("spine", "hips", (0, 0.12, 0.50), (0, -0.04, 0.58)),
        ("chest", "spine", (0, -0.04, 0.58), (0, -0.18, 0.58)),
        ("neck", "chest", (0, -0.18, 0.58), (0, -0.27, 0.52)),
        ("head", "neck", (0, -0.27, 0.52), (0, -0.42, 0.46)),
        ("tail", "hips", (0, 0.28, 0.17), (0, 0.42, 0.30)),
        ("tail_tip", "tail", (0, 0.42, 0.30), (0, 0.43, 0.50)),
        ("tail_end", "tail_tip", (0, 0.43, 0.50), (0, 0.46, 0.71)),
    ],
    "legs": {
        "front": {"bones": ("shoulder", "forearm", "forefoot"), "parent": "chest", "top": (0.14, -0.2, 0.54), "ankle_height": 0.1, "bend": 0.04, "skin_below": 0.26, "fence_band": 0.22},
        "hind": {"bones": ("thigh", "shin", "hindfoot"), "parent": "hips", "top": (0.15, 0.2, 0.46), "ankle_height": 0.12, "bend": -0.05, "skin_below": 0.26, "fence_band": 0.22},
    },
    "clips": {"Idle": (3.0, idle), "Walk": (WALK_SECONDS, walk), "Run": (RUN_SECONDS, run), "Attack": (1.1, attack), "Hit": (0.45, hit),
              "Death": (1.5, death), "Death_B": (1.65, death_tumble), "Death_C": (1.75, death_crumple)},
}

if __name__ == "__main__":
    pipeline.build(CONFIG)
