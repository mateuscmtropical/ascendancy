"""Slime of floor 1: `art/creatures/slime/slime.glb` from the raw Tripo model. See `creature_pipeline.py`.

The raw slime is a small jelly humanoid in T-pose with no display base. Every clip lowers the arms and keeps the
jelly alive: the trunk squashes and stretches at constant volume (`jelly`), the top arrives after the bottom,
and every stop overshoots and wobbles out.

Walk is a quick waddle keyed for the game's wander speed (`CreatureStats.SPEED_BY_SPECIES`: 1.5 m/s), so the
stubby feet do not slide. Run is the hop the game gives the hunting slime (`Creature.SLIME_HOPS_PER_SECOND`
2.5, so one hop every 0.4 s; the game lifts the body, the clip squashes on the landing and stretches in the
air). Attack: 0.45 s squash (the game's warning time), hop, body slam at 0.62 s, wobble out by 1.3 s. Attack_Heavy:
both fists over the head for the long warning, down at 1 s. Death melts into a puddle.
"""

import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import creature_pipeline as pipeline  # noqa: E402
from creature_pipeline import pulse, ramp, step, stride_for, wave  # noqa: E402

WALK_SPEED = 1.5
WALK_SECONDS = 14.0 / 30.0
WALK_DUTY = 0.45
WALK_CROUCH = -0.05  # low enough for the stubby legs to reach the whole step
HOP_SECONDS = 0.4
ARMS_DOWN = 52.0
HIPS_HEIGHT = 0.34
PUDDLE_HEIGHT = 0.13
PUDDLE_SPREAD = 1.45


def jelly(height: float) -> tuple:
    """Scale of an upright bone squashed to `height` of itself, widening so the volume stays."""
    width = 1.0 / math.sqrt(height)

    return (width, height, width)


def wobble(time: float, start: float, period: float, fade: float) -> float:
    """A spring let go at `start`: swings with `period` and dies out in about `fade` seconds."""
    if time < start:
        return 0.0

    return math.exp(-3.0 * (time - start) / fade) * math.sin(2.0 * math.pi * (time - start) / period)


def arms(left_drop: float, right_drop: float, swing: float = 0.0, left_bend: float = 12.0, right_bend: float = 12.0) -> dict:
    """Both arms lowered from the T-pose by `*_drop` degrees past `ARMS_DOWN`, swung forward by `swing`."""
    return {
        "arm.L": {"rot": (0.0, swing, ARMS_DOWN + left_drop)},
        "forearm.L": {"rot": (0.0, 0.0, left_bend)},
        "arm.R": {"rot": (0.0, -swing, -ARMS_DOWN - right_drop)},
        "forearm.R": {"rot": (0.0, 0.0, -right_bend)},
    }


def idle(time: float) -> dict:
    breath = wave(time, 1.2)
    late = wave(time, 1.2, -0.12)
    sway = wave(time, 2.4)

    return {
        "hips": {"loc": (0.012 * sway, 0.0, -0.012 - 0.012 * breath), "rot": (0.0, 0.0, 1.5 * sway)},
        "spine": {"scale": jelly(1.0 + 0.035 * breath), "rot": (0.0, 0.0, -2.0 * sway)},
        "chest": {"scale": jelly(1.0 + 0.03 * late)},
        "head": {"rot": (3.0 * late, 4.0 * wave(time, 2.4, 0.1), 3.0 * wave(time, 2.4, -0.1)), "scale": jelly(1.0 - 0.03 * late)},
        **arms(5.0 * late, 5.0 * wave(time, 1.2, -0.2), 0.0, 12.0 + 6.0 * late, 12.0 + 6.0 * wave(time, 1.2, -0.3)),
    }


def walk(time: float) -> dict:
    """Waddle: the whole blob rocks over the standing foot and the top follows late."""
    cycle = time / WALK_SECONDS
    rock = wave(time, WALK_SECONDS, 0.125)
    late = wave(time, WALK_SECONDS, 0.0)
    bounce = wave(time, WALK_SECONDS / 2, 0.1)

    return {
        "ik.leg.L": step(cycle, WALK_DUTY, stride_for(WALK_SPEED, WALK_DUTY, WALK_SECONDS), 0.07, 12.0, pipeline.UNDER_TOP["leg.L"]),
        "ik.leg.R": step(cycle + 0.5, WALK_DUTY, stride_for(WALK_SPEED, WALK_DUTY, WALK_SECONDS), 0.07, 12.0, pipeline.UNDER_TOP["leg.R"]),
        "hips": {"loc": (-0.035 * rock, 0.0, WALK_CROUCH + 0.018 * bounce), "rot": (-3.0, 0.0, -6.0 * rock)},
        "spine": {"rot": (0.0, 0.0, -5.0 * late), "scale": jelly(1.0 - 0.05 * bounce)},
        "chest": {"rot": (0.0, 5.0 * late, -4.0 * late)},
        "head": {"rot": (2.0 * bounce, 0.0, 6.0 * wave(time, WALK_SECONDS, -0.1))},
        **arms(-8.0 * late + 6.0 * bounce, 8.0 * late + 6.0 * bounce, 14.0 * late),
    }


def run(time: float) -> dict:
    """One hop of the hunting slime: lands flat at 0 s, springs, stretches in the air at 0.2 s, gathers."""
    air = 0.5 - 0.5 * math.cos(2.0 * math.pi * time / HOP_SECONDS)
    late = 0.5 - 0.5 * math.cos(2.0 * math.pi * (time / HOP_SECONDS - 0.12))
    tuck = {"loc": (0.0, 0.04 * air, 0.1 * air), "rot": (-25.0 * air, 0.0, 0.0)}

    return {
        "ik.leg.L": tuck,
        "ik.leg.R": tuck,
        "hips": {"loc": (0.0, -0.02 * air, -0.1 + 0.14 * air), "rot": (-8.0 + 4.0 * air, 0.0, 0.0)},
        "spine": {"scale": jelly(0.78 + 0.4 * air)},
        "chest": {"rot": (-6.0 + 10.0 * late, 0.0, 0.0), "scale": jelly(0.9 + 0.2 * late)},
        "head": {"rot": (8.0 - 14.0 * late, 0.0, 0.0), "scale": jelly(0.92 + 0.14 * late)},
        **arms(-30.0 + 50.0 * late, -30.0 + 50.0 * late, 10.0, 30.0 - 20.0 * late, 30.0 - 20.0 * late),
    }


def attack(time: float) -> dict:
    """Hop and body slam: squashes down with one fist cocked over the head (0-0.45 s), springs up and forward, slams
    flat with the fist at 0.62 s, wobbles out."""
    coil = ramp(time, 0.0, 0.32) * (1.0 - ramp(time, 0.43, 0.5))
    rise = pulse(time, 0.43, 0.53, 0.62)
    slam = ramp(time, 0.58, 0.63) * (1.0 - ramp(time, 0.75, 1.1))
    ring = wobble(time, 0.63, 0.22, 0.5)
    reach = ramp(time, 0.43, 0.6) * (1.0 - ramp(time, 0.8, 1.2))
    cock = ramp(time, 0.05, 0.36) * (1.0 - ramp(time, 0.55, 0.63))
    height = 1.0 - 0.32 * coil + 0.3 * rise - 0.4 * slam + 0.1 * ring
    feet = {"loc": (0.0, -0.16 * reach, 0.16 * rise), "rot": (-20.0 * rise, 0.0, 0.0)}

    return {
        "ik.leg.L": feet,
        "ik.leg.R": feet,
        "hips": {"loc": (0.0, 0.04 * coil - 0.2 * reach, -0.13 * coil + 0.2 * rise - 0.15 * slam), "rot": (6.0 * coil - 14.0 * rise - 22.0 * slam, 0.0, 0.0)},
        "spine": {"scale": jelly(height), "rot": (8.0 * coil - 10.0 * slam, 0.0, 0.0)},
        "chest": {"rot": (6.0 * coil - 12.0 * slam + 6.0 * ring, 0.0, 0.0)},
        "head": {"rot": (-10.0 * coil + 14.0 * rise - 8.0 * slam - 10.0 * ring, 0.0, 0.0), "scale": jelly(1.0 - 0.12 * slam + 0.08 * ring)},
        # the right fist swings up through the front, is cocked over the head through the warning and comes down
        # in front with the slam; the left arm guards across the chest. Nothing opens to the side: an arm raised
        # or lowered through the side passes the T of the rest pose on its way.
        "arm.L": {"rot": (0.0, -35.0 * coil - 60.0 * slam, ARMS_DOWN + 18.0 * coil - 20.0 * rise - 30.0 * slam + 14.0 * ring)},
        "forearm.L": {"rot": (0.0, 0.0, 12.0 + 50.0 * coil + 30.0 * slam)},
        "arm.R": {"rot": (190.0 * cock + 55.0 * slam, 0.0, -ARMS_DOWN - 18.0 * cock - 14.0 * ring)},
        "forearm.R": {"rot": (70.0 * cock + 15.0 * slam, 0.0, -12.0)},
    }


def attack_heavy(time: float) -> dict:
    """The heavy blow: grows tall while both fists rise through the front and join over the head, leans back and holds there
    quivering (the long warning), then throws the whole body down on both fists at 1 s
    (CreatureBody.HEAVY_CLIP_HIT_SECONDS) and spreads flat, ringing, until 2 s."""
    coil = ramp(time, 0.0, 0.5) * (1.0 - ramp(time, 0.84, 0.92))
    quiver = coil * wave(time, 0.09) * ramp(time, 0.45, 0.6)
    rise = pulse(time, 0.82, 0.92, 1.0)
    slam = ramp(time, 0.95, 1.0) * (1.0 - ramp(time, 1.3, 1.8))
    ring = wobble(time, 1.0, 0.26, 0.7)
    cock = ramp(time, 0.08, 0.5) * (1.0 - ramp(time, 0.92, 1.0))
    reach = ramp(time, 0.84, 0.98) * (1.0 - ramp(time, 1.4, 1.9))
    height = 1.0 + 0.08 * coil + 0.24 * rise - 0.5 * slam + 0.12 * ring + 0.02 * quiver
    feet = {"loc": (0.0, -0.2 * reach, 0.2 * rise), "rot": (-20.0 * rise, 0.0, 0.0)}
    pitch, close = 150.0 * cock + 62.0 * slam, 24.0 * cock + 10.0 * slam

    return {
        "ik.leg.L": feet,
        "ik.leg.R": feet,
        "hips": {"loc": (0.008 * quiver, 0.06 * coil - 0.26 * reach, -0.03 * coil + 0.2 * rise - 0.17 * slam), "rot": (8.0 * coil - 16.0 * rise - 26.0 * slam, 0.0, 0.0)},
        "spine": {"scale": jelly(height), "rot": (8.0 * coil - 14.0 * slam, 0.0, 2.0 * quiver)},
        "chest": {"rot": (10.0 * coil - 16.0 * slam + 8.0 * ring, 0.0, 0.0)},
        "head": {"rot": (-16.0 * coil + 12.0 * rise - 6.0 * slam - 12.0 * ring, 0.0, 0.0), "scale": jelly(1.0 - 0.14 * slam + 0.1 * ring)},
        "arm.L": {"rot": (pitch, 0.0, ARMS_DOWN + close + 14.0 * ring)},
        "forearm.L": {"rot": (35.0 * cock + 10.0 * slam, 0.0, 12.0 + 20.0 * cock)},
        "arm.R": {"rot": (pitch, 0.0, -ARMS_DOWN - close - 14.0 * ring)},
        "forearm.R": {"rot": (35.0 * cock + 10.0 * slam, 0.0, -12.0 - 20.0 * cock)},
    }


def hit(time: float) -> dict:
    """The blow dents the jelly backwards and it rings back and forth twice."""
    dent = ramp(time, 0.0, 0.06) * (1.0 - ramp(time, 0.08, 0.2))
    ring = wobble(time, 0.1, 0.18, 0.3) * (1.0 - ramp(time, 0.38, 0.5))

    return {
        "hips": {"loc": (0.0, 0.06 * dent - 0.02 * ring, -0.04 * dent), "rot": (10.0 * dent - 5.0 * ring, 0.0, 0.0)},
        "spine": {"rot": (14.0 * dent - 8.0 * ring, 0.0, 0.0), "scale": jelly(1.0 - 0.16 * dent + 0.08 * ring)},
        "chest": {"rot": (10.0 * dent - 8.0 * ring, 0.0, 0.0)},
        "head": {"rot": (16.0 * dent - 14.0 * wobble(time, 0.13, 0.18, 0.3), 0.0, 0.0)},
        **arms(-35.0 * dent + 12.0 * ring, -35.0 * dent + 12.0 * ring, -20.0 * dent),
    }


def death(time: float) -> dict:
    """Shudders, loses its shape from the top down and melts into a puddle; still from 1.25 s on."""
    shudder = pulse(time, 0.0, 0.1, 0.45) * wave(time, 0.12)
    droop = ramp(time, 0.15, 0.7)
    melt = ramp(time, 0.3, 1.2)
    flat = 1.0 - (1.0 - PUDDLE_HEIGHT) * melt
    spread = 1.0 + (PUDDLE_SPREAD - 1.0) * melt

    return {
        "ik": 1.0 - ramp(time, 0.25, 0.5),
        "hips": {"loc": (0.02 * shudder, 0.0, -HIPS_HEIGHT * (1.0 - flat)), "rot": (0.0, 0.0, 3.0 * shudder), "scale": (spread, flat, spread)},
        "spine": {"rot": (-12.0 * droop * (1.0 - melt), 0.0, 4.0 * shudder), "scale": jelly(1.0 - 0.2 * droop * (1.0 - melt))},
        "head": {"rot": (-30.0 * droop, 0.0, 8.0 * droop), "scale": jelly(1.0 - 0.3 * droop)},
        **arms(34.0 * droop, 34.0 * droop, 0.0, 12.0 - 10.0 * droop, 12.0 - 10.0 * droop),
    }


def death_burst(time: float) -> dict:
    """The blow squashes it flat, it springs back taller than it was, quivering, cannot hold and bursts: it slaps
    down into a wide puddle that rings twice and draws in a little. Still from 1.4 s on."""
    squash = pulse(time, 0.0, 0.08, 0.24)
    swell = pulse(time, 0.14, 0.36, 0.56)
    quiver = swell * wave(time, 0.07)
    burst = ramp(time, 0.5, 0.62)
    ring = wobble(time, 0.62, 0.22, 0.5)
    height = (1.0 - 0.4 * squash + 0.3 * swell + 0.03 * quiver) * (1.0 - (1.0 - PUDDLE_HEIGHT) * burst) + 0.05 * ring
    spread = min(1.0 / math.sqrt(height), PUDDLE_SPREAD + 0.35 - 0.35 * ramp(time, 0.7, 1.4)) + 0.08 * ring

    return {
        "ik": 1.0 - ramp(time, 0.04, 0.16),
        "hips": {"loc": (0.02 * quiver, 0.06 * squash, -HIPS_HEIGHT * (1.0 - height)), "rot": (8.0 * squash, 0.0, 4.0 * quiver), "scale": (spread, height, spread)},
        "spine": {"rot": (10.0 * squash * (1.0 - burst), 0.0, 5.0 * quiver), "scale": jelly(1.0 + 0.15 * swell * (1.0 - burst))},
        "head": {"rot": (16.0 * squash - 10.0 * swell * (1.0 - burst), 0.0, 8.0 * quiver), "scale": jelly(1.0 + 0.2 * swell * (1.0 - burst) - 0.3 * burst)},
        **arms(-30.0 * swell + 34.0 * burst, -30.0 * swell + 34.0 * burst, 0.0, 12.0 - 10.0 * burst, 12.0 - 10.0 * burst),
    }


def death_thrown(time: float) -> dict:
    """Knocked over backwards: the top is thrown back and stretches after it, the whole body tips over and slaps
    down behind where it stood, then the heap levels out, ringing, and melts. Still from 1.5 s on."""
    tip = ramp(time, 0.0, 0.4)
    flail = pulse(time, 0.0, 0.2, 0.5)
    slap = pulse(time, 0.38, 0.46, 0.7)
    melt = ramp(time, 0.4, 1.05)
    ring = wobble(time, 0.44, 0.24, 0.6)
    height = (1.0 - 0.3 * slap) * (1.0 - (1.0 - PUDDLE_HEIGHT) * melt) + 0.04 * ring * (1.0 - melt)
    spread = 1.0 + (PUDDLE_SPREAD - 1.0) * melt + 0.12 * slap
    lean = tip * (1.0 - ramp(time, 0.72, 1.15))

    return {
        "ik": 1.0 - ramp(time, 0.04, 0.2),
        "hips": {"loc": (0.0, 0.3 * tip, -HIPS_HEIGHT * (1.0 - height)), "rot": (72.0 * lean, 0.0, 3.0 * ring), "scale": (spread, height, spread)},
        "spine": {"rot": (16.0 * flail - 10.0 * ring * (1.0 - melt), 0.0, 0.0), "scale": jelly(1.0 + 0.2 * flail - 0.15 * slap)},
        "head": {"rot": (26.0 * flail - 16.0 * ring * (1.0 - melt), 0.0, 6.0 * ring), "scale": jelly(1.0 + 0.25 * flail - 0.3 * melt)},
        **arms(-40.0 * flail + 34.0 * melt, -40.0 * flail + 34.0 * melt, -30.0 * flail, 12.0 - 10.0 * melt, 12.0 - 10.0 * melt),
    }


CONFIG = {
    "species": "slime",
    "cut_z": 0.002,  # no display base: only the very soles are trimmed flat
    "height_mark_z": 0.898,
    "height": 0.9,
    "review_span": 1.6,
    "speeds": {"Walk": WALK_SPEED},
    "voxel_size": 0.011,
    "smooth_iterations": 3,
    # the jelly body lets weights leak from arm to leg: the arms share no skin with the legs
    "part_chains": {"arm.L": ("arm.L", "forearm.L"), "arm.R": ("arm.R", "forearm.R")},
    "bones": [
        ("root", None, (0, 0, 0), (0, -0.2, 0)),
        ("hips", "root", (0, 0, HIPS_HEIGHT), (0, 0, 0.46)),
        ("spine", "hips", (0, 0, 0.46), (0, 0, 0.58)),
        ("chest", "spine", (0, 0, 0.58), (0, 0, 0.70)),
        ("head", "chest", (0, 0, 0.70), (0, 0, 0.88)),
        ("arm.L", "chest", (0.17, 0, 0.66), (0.32, 0, 0.66)),
        ("forearm.L", "arm.L", (0.32, 0, 0.66), (0.47, 0, 0.66)),
    ],
    "legs": {
        "leg": {"bones": ("thigh", "shin", "foot"), "parent": "hips", "top": (0.11, 0.0, 0.33), "ankle_height": 0.07, "bend": -0.03},
    },
    "clips": {"Idle": (2.4, idle), "Walk": (WALK_SECONDS, walk), "Run": (HOP_SECONDS, run), "Attack": (1.3, attack), "Attack_Heavy": (2.0, attack_heavy), "Hit": (0.5, hit), 
              "Death": (1.4, death), "Death_B": (1.5, death_burst), "Death_C": (1.6, death_thrown)},
}

if __name__ == "__main__":
    pipeline.build(CONFIG)
