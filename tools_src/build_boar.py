"""Boar of floor 1: `art/creatures/boar/boar.glb` from the raw Tripo model. See `creature_pipeline.py`.

Clips are played in place (the game moves the body). Walk and Run are keyed for the game's own speeds
(`CreatureStats.SPEED_BY_SPECIES`: 1.0 and 6.5 m/s), so the hooves do not slide: the legs are short, so the charge is
a fast, low scurry (3 strides a second) with each hoof down for a fifth of the cycle. Attack: 0.45 s of wind-up (sinks back, tusks down and held, as the Fang Boar of Dark Souls does), the gore
lands at 0.57 s with the rump lifting and the head ripping up and to its left, then 0.6 s to settle.
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import creature_pipeline as pipeline  # noqa: E402
from creature_pipeline import pulse, ramp, step, stride_for, wave  # noqa: E402

WALK_SPEED = 1.0
RUN_SPEED = 6.5
WALK_SECONDS = 0.7
RUN_SECONDS = 1.0 / 3.0  # ten frames: each hoof is down for two of them
WALK_DUTY = 0.6
RUN_DUTY = 0.2
RUN_CROUCH = -0.085  # the body sinks on each pair of hooves so the short legs reach the whole step
RUN_BOUND = 0.03  # and is thrown up between the pairs, when no hoof is down
LYING_DROP = 0.45  # more than enough: the pipeline rests the fallen body on the ground
LYING_SAG = 0.14  # the dead weight settles: the barrel flattens against the ground and spreads a little
WALK_PHASES = {"hind.L": 0.0, "front.L": 0.25, "hind.R": 0.5, "front.R": 0.75}
RUN_PHASES = {"hind.L": 0.0, "hind.R": 0.1, "front.L": 0.5, "front.R": 0.6}


def sag_scale(sag: float) -> tuple:
    return (sag, 1.0, 2.0 - sag)


def idle(time: float) -> dict:
    breath = wave(time, 3.0)
    snort = pulse(time, 1.9, 2.05, 2.5)
    flick = pulse(time, 0.6, 0.68, 0.85) + pulse(time, 2.2, 2.28, 2.45)

    return {
        "hips": {"loc": (0.0, 0.0, 0.006 * breath)},
        "chest": {"rot": (1.2 * breath, 0.0, 0.0)},
        "neck": {"rot": (-4.0 - 6.0 * snort, 4.0 * wave(time, 6.0), 0.0)},
        "head": {"rot": (-3.0 + 2.0 * wave(time, 3.0, 0.2) - 8.0 * snort, 5.0 * wave(time, 6.0, 0.1), 2.0 * wave(time, 6.0))},
        "ear.L": {"rot": (0.0, 18.0 * flick, 0.0)},
        "ear.R": {"rot": (0.0, -14.0 * pulse(time, 1.2, 1.28, 1.45), 0.0)},
        "tail": {"rot": (0.0, 22.0 * wave(time, 1.0), 0.0)},
    }


def walk(time: float) -> dict:
    cycle = time / WALK_SECONDS
    pose = {f"ik.{leg}": step(cycle + phase, WALK_DUTY, stride_for(WALK_SPEED, WALK_DUTY, WALK_SECONDS), 0.09) for leg, phase in WALK_PHASES.items()}

    pose.update({
        "hips": {"loc": (0.008 * wave(time, WALK_SECONDS), 0.0, -0.012 + 0.01 * wave(time, WALK_SECONDS / 2)), "rot": (0.0, 2.5 * wave(time, WALK_SECONDS), 2.0 * wave(time, WALK_SECONDS, 0.25))},
        "chest": {"rot": (0.0, -4.0 * wave(time, WALK_SECONDS), -2.5 * wave(time, WALK_SECONDS, 0.25))},
        "neck": {"rot": (-5.0 + 2.0 * wave(time, WALK_SECONDS / 2, 0.1), 0.0, 0.0)},
        "head": {"rot": (-4.0 + 3.0 * wave(time, WALK_SECONDS / 2, 0.3), 1.5 * wave(time, WALK_SECONDS), 0.0)},
        "tail": {"rot": (0.0, 18.0 * wave(time, WALK_SECONDS, 0.4), 0.0)},
    })

    return pose


def run(time: float) -> dict:
    cycle = time / RUN_SECONDS
    pose = {f"ik.{leg}": step(cycle + phase, RUN_DUTY, stride_for(RUN_SPEED, RUN_DUTY, RUN_SECONDS), 0.11, 30.0, pipeline.UNDER_TOP[leg]) for leg, phase in RUN_PHASES.items()}
    rock = wave(time, RUN_SECONDS, 0.15)

    pose.update({
        "hips": {"loc": (0.0, 0.0, RUN_CROUCH + RUN_BOUND * (1.0 + wave(time, RUN_SECONDS / 2, 0.45))), "rot": (3.0 * rock, 0.0, 0.0)},
        "spine": {"rot": (-3.0 * rock, 0.0, 0.0)},
        "chest": {"rot": (-6.0 * rock, 0.0, 0.0)},
        "neck": {"rot": (-8.0 + 4.0 * rock, 0.0, 0.0)},
        "head": {"rot": (-6.0 + 5.0 * wave(time, RUN_SECONDS, 0.35), 0.0, 0.0)},
        "ear.L": {"rot": (-10.0, 0.0, 0.0)},
        "ear.R": {"rot": (-10.0, 0.0, 0.0)},
        "tail": {"rot": (25.0 + 15.0 * wave(time, RUN_SECONDS, 0.6), 0.0, 0.0)},
    })

    return pose


def attack(time: float) -> dict:
    """Charge-gore: sinks back with the tusks down (0-0.45 s), drives forward and rips upward (0.45-0.57 s)."""
    coil = ramp(time, 0.0, 0.3) * (1.0 - ramp(time, 0.45, 0.55))
    drive = ramp(time, 0.45, 0.57) * (1.0 - ramp(time, 0.75, 1.15))
    rip = ramp(time, 0.5, 0.6) * (1.0 - ramp(time, 0.72, 1.0))
    scrape = pulse(time, 0.08, 0.2, 0.34)
    front_step = {"loc": (0.0, -0.16 * drive, 0.07 * pulse(time, 0.45, 0.5, 0.57) + 0.05 * pulse(time, 0.8, 0.95, 1.1))}

    return {
        "hips": {"loc": (0.0, 0.13 * coil - 0.24 * drive, -0.07 * coil - 0.02 * drive), "rot": (5.0 * coil - 9.0 * drive, 0.0, 0.0)},
        "chest": {"rot": (-9.0 * coil + 6.0 * rip, 0.0, 0.0)},
        "neck": {"rot": (-22.0 * coil - 6.0 * drive + 30.0 * rip, 8.0 * rip, 0.0)},
        "head": {"rot": (-30.0 * coil - 8.0 * drive + 50.0 * rip, 14.0 * rip, 9.0 * rip)},
        "ear.L": {"rot": (-18.0 * (coil + drive), 0.0, 0.0)},
        "ear.R": {"rot": (-18.0 * (coil + drive), 0.0, 0.0)},
        "tail": {"rot": (30.0 * coil + 45.0 * drive, 0.0, 0.0)},
        "ik.front.L": front_step,
        "ik.front.R": {"loc": (0.0, front_step["loc"][1] + 0.1 * scrape, front_step["loc"][2] + 0.05 * pulse(time, 0.06, 0.14, 0.3)), "rot": (-25.0 * scrape, 0.0, 0.0)},
    }


def hit(time: float) -> dict:
    jolt = ramp(time, 0.0, 0.07) * (1.0 - ramp(time, 0.12, 0.45))

    return {
        "hips": {"loc": (0.0, 0.07 * jolt, -0.05 * jolt), "rot": (5.0 * jolt, 0.0, -6.0 * jolt)},
        "chest": {"rot": (4.0 * jolt, -5.0 * jolt, -4.0 * jolt)},
        "neck": {"rot": (10.0 * jolt, -12.0 * jolt, 0.0)},
        "head": {"rot": (14.0 * jolt, -16.0 * jolt, -10.0 * jolt)},
        "ear.L": {"rot": (-20.0 * jolt, 0.0, 0.0)},
        "ear.R": {"rot": (-20.0 * jolt, 0.0, 0.0)},
        "tail": {"rot": (40.0 * jolt, 0.0, 0.0)},
    }


def death(time: float) -> dict:
    """Staggers, the legs give way and it drops on its right side; still from 1.3 s on."""
    stagger = pulse(time, 0.0, 0.15, 0.4)
    buckle = ramp(time, 0.25, 0.6)
    fall = ramp(time, 0.4, 0.85)
    bounce = pulse(time, 0.85, 0.95, 1.1)
    limp = ramp(time, 0.8, 1.3)
    kick = pulse(time, 0.95, 1.05, 1.25)
    fold = 28.0 * fall - 10.0 * limp - 14.0 * kick
    sag = 1.0 - LYING_SAG * ramp(time, 0.8, 1.4)

    return {
        "ik": 1.0 - ramp(time, 0.35, 0.6),
        "hips": {"loc": (-0.1 * fall, 0.05 * stagger, -0.1 * buckle * (1.0 - fall) - LYING_DROP * fall + 0.03 * bounce), "rot": (4.0 * stagger, 0.0, -88.0 * fall + 4.0 * bounce), "scale": sag_scale(sag)},
        "chest": {"rot": (0.0, -6.0 * limp, 0.0)},
        "neck": {"rot": (14.0 * stagger - 6.0 * limp, -14.0 * limp, 0.0)},
        "head": {"rot": (20.0 * stagger - 10.0 * limp, -12.0 * limp, 0.0)},
        "tail": {"rot": (-20.0 * limp, 0.0, 0.0)},
        "shoulder.L": {"rot": (fold, 0.0, 0.0)},
        "forearm.L": {"rot": (-1.6 * fold, 0.0, 0.0)},
        "shoulder.R": {"rot": (0.6 * fold, 0.0, 0.0)},
        "forearm.R": {"rot": (-fold, 0.0, 0.0)},
        "thigh.L": {"rot": (-fold, 0.0, 0.0)},
        "shin.L": {"rot": (1.4 * fold, 0.0, 0.0)},
        "thigh.R": {"rot": (-0.6 * fold, 0.0, 0.0)},
        "shin.R": {"rot": (fold, 0.0, 0.0)},
    }


def death_thrown(time: float) -> dict:
    """The blow lifts the forequarters: it rears squealing, the hind legs give and it sits back, then rolls over
    its left side almost onto its back and settles on the side; the legs paddle twice. Still from 1.55 s on."""
    rear = pulse(time, 0.0, 0.16, 0.52)
    sit = ramp(time, 0.1, 0.4)
    roll = ramp(time, 0.32, 0.8)
    over = pulse(time, 0.66, 0.86, 1.12)
    bounce = pulse(time, 0.8, 0.9, 1.05)
    limp = ramp(time, 0.9, 1.55)
    paddle = pulse(time, 0.92, 1.04, 1.2) + 0.6 * pulse(time, 1.18, 1.28, 1.46)
    fold = 30.0 * roll - 10.0 * limp
    sag = 1.0 - LYING_SAG * ramp(time, 0.85, 1.5)

    return {
        "ik": 1.0 - ramp(time, 0.08, 0.28),
        "hips": {"loc": (0.12 * roll, 0.14 * rear + 0.16 * sit, -0.17 * sit * (1.0 - roll) - LYING_DROP * roll + 0.04 * bounce),
                 "rot": (30.0 * rear + 10.0 * sit * (1.0 - roll), 12.0 * roll, 90.0 * roll + 24.0 * over - 5.0 * bounce), "scale": sag_scale(sag)},
        "chest": {"rot": (12.0 * rear, 8.0 * limp, 8.0 * over)},
        "neck": {"rot": (26.0 * rear - 10.0 * limp, 16.0 * limp, 0.0)},
        "head": {"rot": (32.0 * rear - 14.0 * limp, 14.0 * limp, 10.0 * over)},
        "ear.L": {"rot": (-24.0 * rear, 0.0, 0.0)},
        "ear.R": {"rot": (-24.0 * rear, 0.0, 0.0)},
        "tail": {"rot": (50.0 * rear - 20.0 * limp, 0.0, 0.0)},
        "shoulder.L": {"rot": (38.0 * rear + 0.6 * fold + 14.0 * paddle, 0.0, 0.0)},
        "forearm.L": {"rot": (-50.0 * rear - fold - 20.0 * paddle, 0.0, 0.0)},
        "shoulder.R": {"rot": (30.0 * rear + fold - 18.0 * paddle, 0.0, 0.0)},
        "forearm.R": {"rot": (-40.0 * rear - 1.5 * fold + 26.0 * paddle, 0.0, 0.0)},
        "thigh.L": {"rot": (30.0 * sit * (1.0 - roll) - 0.6 * fold - 12.0 * paddle, 0.0, 0.0)},
        "shin.L": {"rot": (-44.0 * sit * (1.0 - roll) + fold + 18.0 * paddle, 0.0, 0.0)},
        "thigh.R": {"rot": (30.0 * sit * (1.0 - roll) - fold + 16.0 * paddle, 0.0, 0.0)},
        "shin.R": {"rot": (-44.0 * sit * (1.0 - roll) + 1.4 * fold - 22.0 * paddle, 0.0, 0.0)},
    }


def death_plough(time: float) -> dict:
    """The forelegs give at once: chest and chin plough into the ground and it skids forward with the rump still
    up; the hind legs push once more, then the rump tips over to its left and the body slumps on its side with a
    heavy bounce and a last kick. Still from 1.6 s on."""
    drop = ramp(time, 0.0, 0.2)
    skid = ramp(time, 0.04, 0.5)
    push = pulse(time, 0.28, 0.4, 0.58)
    tip = ramp(time, 0.5, 0.95)
    bounce = pulse(time, 0.93, 1.02, 1.18)
    limp = ramp(time, 0.9, 1.6)
    kick = pulse(time, 1.12, 1.22, 1.42)
    fold = 26.0 * tip - 9.0 * limp - 12.0 * kick
    sag = 1.0 - LYING_SAG * ramp(time, 0.9, 1.55)
    nose_down = drop * (1.0 - tip)

    return {
        "ik": 1.0 - ramp(time, 0.46, 0.66),
        "hips": {"loc": (0.1 * tip, -0.16 * skid, 0.05 * push * (1.0 - tip) - LYING_DROP * tip + 0.035 * bounce),
                 "rot": (-17.0 * nose_down - 8.0 * push, 0.0, 88.0 * tip - 4.0 * bounce), "scale": sag_scale(sag)},
        "chest": {"rot": (-8.0 * nose_down, 0.0, 10.0 * tip * (1.0 - limp))},
        "neck": {"rot": (22.0 * nose_down - 8.0 * limp, 12.0 * limp, 0.0)},
        "head": {"rot": (26.0 * nose_down - 10.0 * limp, 14.0 * limp, -12.0 * skid * (1.0 - tip))},
        "ear.L": {"rot": (-18.0 * drop * (1.0 - limp), 0.0, 0.0)},
        "ear.R": {"rot": (-18.0 * drop * (1.0 - limp), 0.0, 0.0)},
        "tail": {"rot": (46.0 * push - 20.0 * limp, 30.0 * wave(time, 0.22) * (1.0 - limp), 0.0)},
        "ik.front.L": {"loc": (0.09 * drop, -0.16 * drop + 0.1 * skid, 0.0)},
        "ik.front.R": {"loc": (-0.09 * drop, -0.1 * drop + 0.16 * skid, 0.0)},
        "ik.hind.L": {"loc": (0.0, 0.1 * skid + 0.08 * push, 0.0)},
        "ik.hind.R": {"loc": (0.0, 0.14 * skid, 0.0)},
        "shoulder.R": {"rot": (fold, 0.0, 0.0)},
        "forearm.R": {"rot": (-1.6 * fold, 0.0, 0.0)},
        "shoulder.L": {"rot": (0.6 * fold, 0.0, 0.0)},
        "forearm.L": {"rot": (-fold, 0.0, 0.0)},
        "thigh.R": {"rot": (-fold, 0.0, 0.0)},
        "shin.R": {"rot": (1.4 * fold, 0.0, 0.0)},
        "thigh.L": {"rot": (-0.6 * fold, 0.0, 0.0)},
        "shin.L": {"rot": (fold, 0.0, 0.0)},
    }


CONFIG = {
    "species": "boar",
    "align_spine": True,
    "cut_z": 0.108,
    "height_mark_z": 0.836,
    "height": 0.95,
    "review_span": 1.6,
    "speeds": {"Walk": WALK_SPEED, "Run": RUN_SPEED},
    "bones": [
        ("root", None, (0, 0, 0), (0, -0.2, 0)),
        ("hips", "root", (0.02, 0.40, 0.56), (0.02, 0.14, 0.60)),
        ("spine", "hips", (0.02, 0.14, 0.60), (0.02, -0.12, 0.60)),
        ("chest", "spine", (0.02, -0.12, 0.60), (0.02, -0.36, 0.56)),
        ("neck", "chest", (0.02, -0.36, 0.56), (0.02, -0.50, 0.50)),
        ("head", "neck", (0.02, -0.50, 0.50), (0.02, -0.72, 0.36)),
        ("ear.L", "head", (0.13, -0.50, 0.60), (0.19, -0.52, 0.70)),
        ("tail", "hips", (0.02, 0.56, 0.50), (0.02, 0.62, 0.24)),
    ],
    "legs": {
        "front": {"bones": ("shoulder", "forearm", "forefoot"), "parent": "chest", "top": (0.17, -0.30, 0.48), "ankle_height": 0.11, "bend": 0.04, "skin_below": 0.32},
        "hind": {"bones": ("thigh", "shin", "hindfoot"), "parent": "hips", "top": (0.16, 0.36, 0.48), "ankle_height": 0.12, "bend": -0.05, "skin_below": 0.34},
    },
    "clips": {"Idle": (3.0, idle), "Walk": (WALK_SECONDS, walk), "Run": (RUN_SECONDS, run), "Attack": (1.2, attack), "Hit": (0.45, hit),
              "Death": (1.6, death), "Death_B": (1.7, death_thrown), "Death_C": (1.75, death_plough)},
}

if __name__ == "__main__":
    pipeline.build(CONFIG)
