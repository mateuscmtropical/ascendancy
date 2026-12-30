"""A barrel rolling down a stone ramp (features/floor/rolling_barrel.gd), written into art/audio/barrel_roll.wav: a
seamless loop. The hollow rumble of the staves over the ground, swelling once a turn, and the hoops knocking on the stones.

All synthesised (no recordings). Usage: python tools_src/compose_barrel_roll.py [output_dir]   (default art/audio)
"""

import sys
from pathlib import Path

import numpy as np

from compose_sounds import OUTPUT_DIR, RATE, filtered, looped, normalized, timeline, wood_knock, write_wav

TURNS = 4
TURN_SECONDS = 0.4
FADE_SECONDS = 0.15
# where in a turn a hoop finds a stone, and how loud
KNOCKS = ((0.0, 1.0), (0.31, 0.45), (0.55, 0.7), (0.82, 0.35))
PEAK = 0.7
SEED = 2612


def barrel_roll() -> np.ndarray:
    generator = np.random.default_rng(SEED)
    length = round(TURNS * TURN_SECONDS * RATE)
    fade = round(FADE_SECONDS * RATE)
    time = timeline((length + fade) / RATE)[: length + fade]
    noise = generator.standard_normal(length + fade)
    swell = 0.62 + 0.38 * np.cos(2.0 * np.pi * time / TURN_SECONDS)
    # the cask is a drum: the rumble rings in its hollow
    rumble = normalized(filtered(noise, 45.0, 210.0), 1.0) * swell + 0.12 * normalized(filtered(noise, 700.0, 2600.0), 1.0) * swell**2
    knocks = np.zeros(length)

    for turn in range(TURNS):
        for share, loudness in KNOCKS:
            start = round((turn + share + generator.uniform(-0.03, 0.03)) * TURN_SECONDS * RATE) % length
            # the tail of the last ones goes on at the start of the loop
            knock = wood_knock(round(0.3 * RATE), generator) * loudness * generator.uniform(0.7, 1.0)
            np.add.at(knocks, (start + np.arange(len(knock))) % length, knock)

    return normalized(0.8 * looped(rumble, length, fade) + 0.5 * normalized(knocks, 1.0), PEAK)


if __name__ == "__main__":
    folder = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    write_wav(folder / "barrel_roll.wav", barrel_roll())
