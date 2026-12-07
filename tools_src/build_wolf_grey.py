"""Grey wolf of floor 1: `art/creatures/wolf_grey/wolf_grey.glb`. See `creature_pipeline.py`.

The raw model reads as a pale blue lion caught mid-stride on squat legs. Before the skin is rebuilt (`reshape`):
the mane is pressed into the neck and back, the muzzle is pulled longer and narrower, two pointed ears are added,
the lion's tail is dropped and the coat is tinted grey. The four raw legs are folded away into the belly (`tuck`)
and new ones are built standing square (`lathe`): a fore leg with its elbow against the chest, and a hind leg
with a haunch, the stifle forward, the hock high and behind, and the paw on its toes. The tail hangs low behind
the hocks. Each leg has four bones (the hock and the pastern stand on the paw).
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import math  # noqa: E402

import build_wolf  # noqa: E402
import creature_pipeline as pipeline  # noqa: E402
from creature_pipeline import pulse, ramp, smooth, stride_for, wave  # noqa: E402

SIZE = 1.2
FUR_AT = (0.24, 0.12, 0.54)
DARK_FUR_AT = (0.192, 0.127, 0.528)
SIDE = 0.145  # how far from the middle the legs stand

# joints of the left legs, metres: top, elbow or stifle, wrist or hock, where the paw bends, tip of the toes
JOINTS = {
    "front": [(0.125, -0.22, 0.62), (SIDE, -0.155, 0.41), (SIDE, -0.235, 0.17), (SIDE, -0.25, 0.05), (SIDE, -0.375, 0.02)],
    "hind": [(SIDE, 0.30, 0.56), (SIDE, 0.17, 0.35), (SIDE, 0.385, 0.19), (SIDE, 0.36, 0.05), (SIDE, 0.245, 0.02)],
}
TAIL = [(0, 0.40, 0.585), (0, 0.48, 0.52), (0, 0.57, 0.37), (0, 0.61, 0.16)]
# the trunk under the coat, from the chest to the rump: (y, height of its middle, radius). Deep chest, tucked-up loin.
TRUNK = [(-0.41, 0.56, 0.06), (-0.32, 0.525, 0.15), (-0.20, 0.50, 0.175), (0.0, 0.52, 0.16), (0.20, 0.555, 0.135), (0.36, 0.57, 0.11), (0.46, 0.56, 0.05)]
TUCK_ABOVE = 0.06  # the raw legs and belly are folded this far into the trunk

WALK_SPEED, RUN_SPEED = 1.4, 7.5  # CreatureStats.SPEED_BY_SPECIES[WOLF]
WALK_SECONDS = 16 / 30  # quicker steps, shorter stride: at 20 frames the legs splayed far out at 1.4 m/s
RUN_SECONDS = 11 / 30
WALK_DUTY = 0.62
RUN_DUTY = 0.25
# when each paw lands, in cycles. Walk: lateral sequence, a hind paw and then the fore paw of the same side.
WALK_TOUCH = {"hind.L": 0.0, "front.L": 0.25, "hind.R": 0.5, "front.R": 0.75}
# Run: rotary gallop. The hind paws land one after the other, the body flies stretched, the fore paws land (first
# the one on the side of the second hind paw), the body flies gathered.
RUN_TOUCH = {"hind.L": 0.0, "hind.R": 0.10, "front.R": 0.47, "front.L": 0.57}
GATHERED = 0.91  # the cycle at which the back is most arched, in the flight after the fore paws
SHOULDER_SLIDE = 0.055  # the shoulder blade slides on the ribs with the step
LEAN = {"front": (0.9, 0.9), "hind": (0.5, 0.85)}  # how much the pastern or hock lines up with the leg: paw ahead, paw behind
# how much of the hanging toes' turn the pastern or hock takes: the fore wrist folds with the paw, but a hind hock that
# turned with the toes would swing forward of the knee-paw line (the leg bent the wrong way in the gallop's swing)
HANG_TAKEN = {"front": 1.0, "hind": 0.0}
TAIL_LAG = 0.05  # each tail bone moves this much later than the one before it
JAW_SHUT = 14.0  # degrees from the half-open rest to closed
LYING_DROP = 0.5  # more than enough: the pipeline rests the fallen body on the ground
LYING_SAG = 0.12


def sized(*values: float) -> tuple:
    return tuple(value * SIZE for value in values)


def mirrored(part: dict) -> list:
    return [part, {**part, "path": [(-x, y, z) for x, y, z in part["path"]]}]


def between(first: tuple, second: tuple) -> tuple:
    return tuple((one + other) / 2 for one, other in zip(first, second))


def leg_parts(joints: list, upper: list, upper_radii: list, lower_radii: list) -> list:
    """The lathes of one pair of legs: the muscle from the body to the elbow or stifle, the thin leg, the paw."""
    _, bend, low, paw, toe = joints
    thin = [bend, between(bend, low), low, between(low, paw), paw]
    pad = [(paw[0], paw[1] + 0.04, 0.035), (paw[0], paw[1] + 0.015, 0.04), (paw[0], (paw[1] + toe[1]) / 2, 0.04), (toe[0], toe[1] + 0.02, 0.03), toe]
    parts = [
        {"kind": "lathe", "path": upper, "radii": upper_radii, "thin": 0.6, "thin_axis": (1, 0, 0), "segments": 16, "colour_at": FUR_AT},
        {"kind": "lathe", "path": thin, "radii": lower_radii, "thin": 0.85, "thin_axis": (1, 0, 0), "segments": 12, "colour_at": DARK_FUR_AT},
        {"kind": "lathe", "path": pad, "radii": [0.016, 0.032, 0.037, 0.031, 0.012], "thin": 0.7, "thin_axis": (0, 0, 1), "segments": 12, "colour_at": DARK_FUR_AT},
    ]

    return [side for part in parts for side in mirrored(part)]


# ---------------------------------------------------------------- clips

def paw_at(leg: str, along: float, lifted: float = 0.0, hang: float = 0.0) -> dict:
    """A paw `along` metres from where it rests (forward is -Y), `lifted` off the ground with the toes hanging
    `hang` degrees. The pastern or hock lines up with the leg, and the shoulder blade slides with the fore paw: a
    leg at full reach is longer than one standing under the body."""
    name, side = leg.split(".")
    top, _, _, paw, _ = JOINTS[name]
    behind = paw[1] + along - top[1]
    lean = math.degrees(math.atan2(behind, top[2] - paw[2]))
    reach = max(-1.0, min(1.0, behind / 0.3))
    pose = {
        f"ik.{leg}": {"loc": (0.0, along, lifted), "rot": (hang, 0.0, 0.0)},
        f"ik.flex.{leg}": {"rot": (-lean * LEAN[name][behind > 0.0] - hang * (1.0 - HANG_TAKEN[name]), 0.0, 0.0)},
    }

    if name == "front":
        pose[f"shoulder.{side}"] = {"loc": (0.0, SHOULDER_SLIDE * reach, -0.012 * abs(reach))}

    return pose


def stride(leg: str, phase: float, duty: float, travel: float, lift: float, centre: float = 0.0, tuck: float = 55.0, trail: float = 0.0, reach: float = 1.0) -> dict:
    """One leg of a gait played in place. `phase` 0 is the paw landing: it goes back on the ground for `duty` of
    the cycle (`travel` metres), then swings forward `lift` high with the toes hanging (`tuck` degrees), after
    trailing `trail` metres further back. `reach` below 1 brings the paw forward early and holds it out ahead."""
    phase %= 1.0

    if phase < duty:
        return paw_at(leg, centre + travel * (phase / duty - 0.5))

    swing = (phase - duty) / (1.0 - duty)
    along = centre + travel * (0.5 - smooth(swing ** reach)) + trail * math.sin(math.pi * min(1.0, swing / 0.4)) * (1.0 - swing)
    hang = -tuck * math.sin(math.pi * min(1.0, swing * 1.25)) + (8.0 * math.sin(math.pi * (swing - 0.75) / 0.25) if swing > 0.75 else 0.0)

    return paw_at(leg, along, lift * math.sin(math.pi * swing ** 0.8), hang)


def sway(cycle: float, shift: float = 0.0) -> float:
    return math.cos(2.0 * math.pi * (cycle - shift))


def idle(time: float) -> dict:
    """Stands square and watches: breathes, turns its head to one side and holds, glances to the other, shifts its
    weight; the tail hangs and sways."""
    breath = wave(time, 1.5)
    look = ramp(time, 0.3, 0.75) * (1.0 - ramp(time, 1.5, 1.9)) - 0.6 * pulse(time, 2.05, 2.3, 2.75)
    shift = wave(time, 3.0, 0.25)

    return {
        "hips": {"loc": (0.008 * shift, 0.0, -0.004 + 0.004 * breath), "rot": (0.0, 0.0, 1.5 * shift)},
        "chest": {"rot": (1.2 * breath, 3.0 * look, 0.0)},
        "neck": {"rot": (4.0 + 2.0 * abs(look), 16.0 * look, 0.0)},
        "head": {"rot": (3.0 + 1.5 * wave(time, 1.5, 0.2), 24.0 * look, 5.0 * look)},
        "jaw": {"rot": (4.0 - 2.0 * breath, 0.0, 0.0)},
        "tail": {"rot": (-2.0 * breath, 5.0 * wave(time, 3.0, 0.15), 0.0)},
        "tail_tip": {"rot": (-2.0 * breath, 7.0 * wave(time, 3.0, 0.05), 0.0)},
        "tail_end": {"rot": (-2.0 * breath, 9.0 * wave(time, 3.0, -0.05), 0.0)},
    }


def walk(time: float) -> dict:
    """Lateral-sequence walk at the game's own speed: head low and level, back level, tail hanging."""
    cycle = time / WALK_SECONDS
    travel = stride_for(WALK_SPEED, WALK_DUTY, WALK_SECONDS)
    pose = {}

    for leg, touch in WALK_TOUCH.items():
        is_hind = leg.startswith("hind")
        pose.update(stride(leg, cycle - touch, WALK_DUTY, travel, 0.06 if is_hind else 0.08, -0.02 if is_hind else -0.02, 50.0 if is_hind else 70.0))

    pelvis = -3.5 * sway(cycle)  # the hip of the hind leg that reaches forward leads
    shoulders = -3.5 * sway(cycle, 0.25)
    dip = sway(2.0 * cycle, 0.12)  # the body is lowest as a paw lands, twice a cycle at each end

    pose.update({
        "hips": {"loc": (0.008 * sway(cycle, 0.4), 0.0, -0.022 + 0.007 * sway(2.0 * cycle, 0.3)), "rot": (0.6 * dip, pelvis, 2.0 * sway(cycle, 0.81))},
        "spine": {"rot": (0.0, (shoulders - pelvis) / 2, -1.0 * sway(cycle, 0.81))},
        "chest": {"rot": (-1.2 * dip, (shoulders - pelvis) / 2, 2.0 * sway(cycle, 0.06) - 1.0 * sway(cycle, 0.81))},
        "neck": {"rot": (-13.0 + 1.5 * sway(2.0 * cycle, 0.2), -shoulders / 2, -1.0 * sway(cycle, 0.06))},
        "head": {"rot": (-3.0 + 2.0 * sway(2.0 * cycle, 0.3), -shoulders / 2, -1.0 * sway(cycle, 0.06))},
        "tail": {"rot": (2.0, 5.0 * sway(cycle, 0.1), 0.0)},
        "tail_tip": {"rot": (2.0, 7.0 * sway(cycle, 0.2), 0.0)},
        "tail_end": {"rot": (2.0, 9.0 * sway(cycle, 0.3), 0.0)},
    })

    return pose


def run(time: float) -> dict:
    """Rotary gallop at the game's chase speed: the hind paws land and drive, the body flies stretched out, the
    fore paws land and pull, the body flies gathered with the back arched and the hind paws coming under it."""
    cycle = time / RUN_SECONDS
    travel = stride_for(RUN_SPEED, RUN_DUTY, RUN_SECONDS)
    arch = sway(cycle, GATHERED)
    pose = {}

    for leg, touch in RUN_TOUCH.items():
        is_hind = leg.startswith("hind")
        pose.update(stride(leg, cycle - touch, RUN_DUTY, travel, 0.17 if is_hind else 0.12, -0.04 if is_hind else 0.03, 75.0 if is_hind else 60.0, 0.09 if is_hind else 0.04, 1.0 if is_hind else 0.55))

    pose.update({
        "hips": {"loc": (0.0, 0.03 * sway(cycle, 0.2), -0.075 + 0.02 * sway(2.0 * cycle, 0.41)), "rot": (13.0 * arch - 2.0, 0.0, 0.0)},
        "spine": {"rot": (-9.0 * arch, 0.0, 0.0)},
        "chest": {"rot": (-9.0 * arch, 0.0, 0.0)},
        "neck": {"rot": (-6.0 + 3.0 * arch + 2.0 * sway(cycle, 0.6), 0.0, 0.0)},
        "head": {"rot": (2.0 + 2.0 * arch, 0.0, 0.0)},
        "jaw": {"rot": (-4.0, 0.0, 0.0)},
        "tail": {"rot": (-42.0 - 8.0 * sway(cycle, GATHERED + 0.1), 0.0, 0.0)},
        "tail_tip": {"rot": (-14.0 - 8.0 * sway(cycle, GATHERED + 0.25), 0.0, 0.0)},
        "tail_end": {"rot": (-8.0 - 9.0 * sway(cycle, GATHERED + 0.4), 0.0, 0.0)},
    })

    return pose


def attack_tail(time: float, tuck: float, stream: float) -> float:
    """How far one tail bone leans (degrees): tucked in the crouch, thrown out behind by the spring, one swing past
    the rest as it settles. Each bone further down the tail is asked a little later, so the tail whips."""
    coil = ramp(time, 0.0, 0.24) * (1.0 - ramp(time, 0.3, 0.38))
    thrown = ramp(time, 0.3, 0.42) * (1.0 - ramp(time, 0.6, 0.9))
    settle = pulse(time, 0.85, 0.97, 1.1)

    return tuck * coil - stream * thrown + 0.25 * stream * settle


def attack(time: float) -> dict:
    """Lunge bite. Sinks back on its haunches with the head low (0-0.3 s, the game's warning), springs off the
    hind legs with the jaws wide, the bite lands as the warning ends (0.4 s), two shakes of the head with the fore
    paws braced, lets go and steps back by 1.1 s."""
    coil = ramp(time, 0.0, 0.24) * (1.0 - ramp(time, 0.3, 0.38))
    lunge = ramp(time, 0.3, 0.4) * (1.0 - ramp(time, 0.72, 1.04))
    leap = pulse(time, 0.3, 0.36, 0.45)
    gape = pulse(time, 0.24, 0.35, 0.41)
    bite = ramp(time, 0.39, 0.42) * (1.0 - ramp(time, 0.7, 0.86))
    shake = bite * wave(time - 0.42, 0.14) * (1.0 - ramp(time, 0.42, 0.74))
    brace = ramp(time, 0.42, 0.5) * (1.0 - ramp(time, 0.7, 0.86))
    fore_reach = -0.3 * ramp(time, 0.3, 0.42) * (1.0 - ramp(time, 0.76, 1.0))
    hind_follow = -0.16 * ramp(time, 0.4, 0.52) * (1.0 - ramp(time, 0.8, 1.06))
    pose = {}

    pose.update(paw_at("front.L", fore_reach, 0.14 * leap + 0.05 * pulse(time, 0.76, 0.86, 0.98), -40.0 * leap))
    pose.update(paw_at("front.R", fore_reach * 0.9, 0.16 * leap + 0.05 * pulse(time, 0.82, 0.92, 1.04), -45.0 * leap))
    pose.update(paw_at("hind.L", hind_follow, 0.05 * pulse(time, 0.4, 0.46, 0.52) + 0.04 * pulse(time, 0.8, 0.9, 1.0), -25.0 * pulse(time, 0.38, 0.45, 0.52)))
    pose.update(paw_at("hind.R", hind_follow, 0.05 * pulse(time, 0.42, 0.48, 0.54) + 0.04 * pulse(time, 0.86, 0.96, 1.06), -25.0 * pulse(time, 0.4, 0.47, 0.54)))
    pose.update({
        "hips": {"loc": (0.0, 0.11 * coil - 0.36 * lunge + 0.03 * brace, -0.12 * coil + 0.04 * leap - 0.05 * brace), "rot": (8.0 * coil - 7.0 * leap - 3.0 * brace, 0.0, 3.0 * shake)},
        "spine": {"rot": (-6.0 * coil + 4.0 * leap, 3.0 * shake, 0.0)},
        "chest": {"rot": (-8.0 * coil + 8.0 * leap - 4.0 * brace, 6.0 * shake, 0.0)},
        "neck": {"rot": (-10.0 * coil + 14.0 * gape - 8.0 * bite, 14.0 * shake, 0.0)},
        "head": {"rot": (4.0 * coil + 16.0 * gape - 10.0 * bite, 22.0 * shake, 16.0 * shake)},
        "jaw": {"rot": (JAW_SHUT * bite - 30.0 * gape, 0.0, 0.0)},
        "tail": {"rot": (attack_tail(time, 8.0, 40.0), -8.0 * shake, 0.0)},
        "tail_tip": {"rot": (attack_tail(time - TAIL_LAG, 6.0, 16.0), -12.0 * shake, 0.0)},
        "tail_end": {"rot": (attack_tail(time - 2.0 * TAIL_LAG, 5.0, 12.0), -16.0 * shake, 0.0)},
    })

    return pose


def hit_jolt(time: float) -> float:
    return ramp(time, 0.0, 0.06) * (1.0 - ramp(time, 0.12, 0.42))


def hit(time: float) -> dict:
    """Flinches away from the blow: the body gives back and down, the head whips aside with a yelp, one fore paw skips."""
    jolt = hit_jolt(time)
    pose = {}

    pose.update(paw_at("front.L", 0.07 * jolt, 0.06 * pulse(time, 0.03, 0.1, 0.22), -20.0 * pulse(time, 0.03, 0.1, 0.22)))
    pose.update(paw_at("front.R", 0.05 * jolt, 0.03 * pulse(time, 0.1, 0.17, 0.3)))
    pose.update({
        "hips": {"loc": (-0.04 * jolt, 0.07 * jolt, -0.06 * jolt), "rot": (-4.0 * jolt, 0.0, -6.0 * jolt)},
        "chest": {"rot": (6.0 * jolt, -8.0 * jolt, -5.0 * jolt)},
        "neck": {"rot": (12.0 * jolt, -18.0 * jolt, 0.0)},
        "head": {"rot": (10.0 * jolt, -24.0 * jolt, -12.0 * jolt)},
        "jaw": {"rot": (-18.0 * jolt, 0.0, 0.0)},
        "tail": {"rot": (14.0 * jolt, 0.0, 0.0)},
        "tail_tip": {"rot": (10.0 * hit_jolt(time - TAIL_LAG), 0.0, 0.0)},
        "tail_end": {"rot": (8.0 * hit_jolt(time - 2.0 * TAIL_LAG), 0.0, 0.0)},
    })

    return pose


def death(time: float) -> dict:
    """Yelps and rears its head, the fore legs give first, then it rolls on its left side; still from 1.25 s on."""
    yelp = pulse(time, 0.0, 0.12, 0.4)
    kneel = ramp(time, 0.2, 0.5)
    fall = ramp(time, 0.4, 0.82)
    bounce = pulse(time, 0.82, 0.9, 1.05)
    limp = ramp(time, 0.75, 1.25)
    fold = 24.0 * fall - 8.0 * limp
    sag = 1.0 - LYING_SAG * ramp(time, 0.8, 1.3)

    return {
        "ik": 1.0 - ramp(time, 0.3, 0.55),
        "hips": {"loc": (0.1 * fall, 0.06 * yelp, -0.08 * kneel * (1.0 - fall) - LYING_DROP * fall + 0.025 * bounce),
                 "rot": (-10.0 * kneel * (1.0 - fall), 0.0, 86.0 * fall - 4.0 * bounce), "scale": (sag, 1.0, 2.0 - sag)},
        "chest": {"rot": (-8.0 * kneel * (1.0 - limp), 6.0 * limp, 0.0)},
        "neck": {"rot": (20.0 * yelp - 4.0 * limp, 16.0 * limp, 0.0)},
        "head": {"rot": (26.0 * yelp - 6.0 * limp, 14.0 * limp, 0.0)},
        "jaw": {"rot": (-20.0 * yelp - 10.0 * ramp(time, 0.8, 1.3), 0.0, 0.0)},
        "tail": {"rot": (-30.0 * limp, 0.0, 0.0)},
        "tail_tip": {"rot": (-16.0 * ramp(time, 0.8, 1.32), 0.0, 0.0)},
        "tail_end": {"rot": (-12.0 * ramp(time, 0.85, 1.4), 0.0, 0.0)},
        "shoulder.R": {"rot": (fold, 0.0, 0.0)},
        "forearm.R": {"rot": (-1.5 * fold, 0.0, 0.0)},
        "shoulder.L": {"rot": (0.6 * fold, 0.0, 0.0)},
        "forearm.L": {"rot": (-fold, 0.0, 0.0)},
        "thigh.R": {"rot": (-fold, 0.0, 0.0)},
        "shin.R": {"rot": (1.3 * fold, 0.0, 0.0)},
        "thigh.L": {"rot": (-0.6 * fold, 0.0, 0.0)},
        "shin.L": {"rot": (fold, 0.0, 0.0)},
    }


FORE, HIND = JOINTS["front"], JOINTS["hind"]

CONFIG = {
    **build_wolf.CONFIG,
    "species": "wolf_grey",
    "source": "wolf",
    "height": 0.9 * SIZE,
    "review_span": 1.9,
    # the lion's tail goes far under the ground and is cut off with the display base
    "move_islands": [{"box": ((-0.4, 0.2, 0.1), (0.0, 0.6, 0.8)), "by": (0.0, 0.0, -5.0), "least_vertices": 5000}],
    "reshape": [
        {"kind": "tube", "below": 0.1 * SIZE,
         "path": [sized(0, 0.34, 0.36), sized(0, 0.10, 0.45), sized(0, -0.12, 0.48), sized(0, -0.28, 0.49), sized(0, -0.40, 0.47)],
         "across": sized(0.17, 0.16, 0.15, 0.11, 0.09), "up": sized(0.14, 0.16, 0.15, 0.11, 0.09)},
        {"kind": "stretch", "from_y": -0.36 * SIZE, "by": 1.45, "taper": 0.15, "reach": 0.15 * SIZE, "centre": sized(0.0, 0.46)},
        {"kind": "tuck", "floor": [(-0.47, 0.0), (-0.455, 0.5)] + [(along, middle - radius + TUCK_ABOVE) for along, middle, radius in TRUNK] + [(0.52, 0.0)], "narrow": 0.4, "widest": 0.2},
        {"kind": "lathe", "path": [(0.0, along, middle) for along, middle, _ in TRUNK], "radii": [radius for _, _, radius in TRUNK], "thin": 0.72, "thin_axis": (1, 0, 0), "segments": 20, "colour_at": FUR_AT},
        {"kind": "lathe", "path": [sized(0.07, -0.27, 0.56), sized(0.085, -0.26, 0.65), sized(0.095, -0.25, 0.715)], "radii": sized(0.05, 0.036, 0.0), "thin": 0.6, "colour_at": FUR_AT},
        {"kind": "lathe", "path": [sized(-0.07, -0.27, 0.56), sized(-0.085, -0.26, 0.65), sized(-0.095, -0.25, 0.715)], "radii": sized(0.05, 0.036, 0.0), "thin": 0.6, "colour_at": FUR_AT},
        *leg_parts(FORE, [(0.07, -0.23, 0.63), (0.10, -0.215, 0.56), (0.125, -0.18, 0.46), FORE[1], (SIDE, -0.17, 0.36)], [0.03, 0.10, 0.10, 0.07, 0.048], [0.046, 0.036, 0.03, 0.026, 0.027]),
        *leg_parts(HIND, [(0.07, 0.33, 0.63), (0.10, 0.30, 0.55), (0.13, 0.24, 0.45), HIND[1], (SIDE, 0.22, 0.30)], [0.03, 0.135, 0.135, 0.085, 0.052], [0.05, 0.038, 0.03, 0.024, 0.027]),
        {"kind": "lathe", "path": [(0, 0.33, 0.62), TAIL[0], TAIL[1], (0, 0.53, 0.45), TAIL[2], (0, 0.60, 0.26), TAIL[3]],
         "radii": [0.03, 0.042, 0.056, 0.066, 0.064, 0.045, 0.008], "colour_at": FUR_AT},
    ],
    "tint": {"grey": 0.8, "by": (0.82, 0.78, 0.72)},
    "limbs_touch": False,
    "bones": [
        ("root", None, (0, 0, 0), (0, -0.2, 0)),
        ("hips", "root", (0, 0.31, 0.58), (0, 0.144, 0.60)),
        ("spine", "hips", (0, 0.144, 0.60), (0, -0.048, 0.66)),
        ("chest", "spine", (0, -0.048, 0.66), (0, -0.216, 0.67)),
        ("neck", "chest", (0, -0.216, 0.67), (0, -0.324, 0.624)),
        ("head", "neck", (0, -0.324, 0.624), (0, -0.504, 0.552)),
        ("jaw", "head", (0, -0.37, 0.52), (0, -0.475, 0.495)),
        ("tail", "hips", TAIL[0], TAIL[1]),
        ("tail_tip", "tail", TAIL[1], TAIL[2]),
        ("tail_end", "tail_tip", TAIL[2], TAIL[3]),
    ],
    "legs": {
        "front": {"bones": ("shoulder", "forearm", "pastern", "forefoot"), "parent": "chest", "joints": FORE, "skin_below": 0.40, "fence_band": 0.2},
        "hind": {"bones": ("thigh", "shin", "hock", "hindfoot"), "parent": "hips", "joints": HIND, "skin_below": 0.42, "fence_band": 0.2},
    },
    "speeds": {"Walk": WALK_SPEED, "Run": RUN_SPEED},
    "clips": {"Idle": (3.0, idle), "Walk": (WALK_SECONDS, walk), "Run": (RUN_SECONDS, run), "Attack": (1.1, attack), "Hit": (0.45, hit), "Death": (1.5, death)},
}

if __name__ == "__main__":
    pipeline.build(CONFIG)
