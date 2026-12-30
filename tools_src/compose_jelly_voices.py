"""The voice of the Brinebell (Creature.Species.BRINEBELL), written into art/audio/creatures: three warnings (a glass bell
rubbed under water, rising, with bubbles climbing through it) and three blows (a wet slap with a short crackle of sparks).

All synthesised (no recordings). Usage: python tools_src/compose_jelly_voices.py [output_dir]
"""

import sys
from pathlib import Path

import numpy as np

from compose_moth_voices import PEAK, TRES
from compose_sounds import OUTPUT_DIR, RATE, decay, fade_edges, filtered, normalized, timeline, write_wav

SEED = 733


def sweep(start: float, end: float, count: int) -> np.ndarray:
    return np.sin(2 * np.pi * np.cumsum(np.geomspace(start, end, count)) / RATE)


def bubbles(generator: np.random.Generator, seconds: float, count: int) -> np.ndarray:
    sound = np.zeros(len(timeline(seconds)))

    for _ in range(count):
        long = int(RATE * generator.uniform(0.03, 0.07))
        start = generator.integers(0, len(sound) - long)
        low = generator.uniform(320.0, 760.0)
        sound[start : start + long] += sweep(low, low * 1.7, long) * np.hanning(long) * generator.uniform(0.4, 1.0)

    return sound


def windup(generator: np.random.Generator) -> np.ndarray:
    seconds = generator.uniform(0.6, 0.7)
    time = timeline(seconds)
    low = generator.uniform(290.0, 330.0)
    bell = sum(sweep(low * part, low * part * 1.22, len(time)) * share for part, share in ((1.0, 1.0), (2.76, 0.4), (5.4, 0.16)))
    shiver = 0.7 + 0.3 * np.sin(2 * np.pi * np.cumsum(np.linspace(7.0, 19.0, len(time))) / RATE)
    swell = np.linspace(0.1, 1.0, len(time)) ** 1.4

    return normalized(fade_edges(normalized(bell * shiver * swell, 1.0) + 0.5 * bubbles(generator, seconds, 11), 0.02, 0.07), PEAK)


def strike(generator: np.random.Generator) -> np.ndarray:
    seconds = generator.uniform(0.42, 0.5)
    time = timeline(seconds)
    noise = generator.standard_normal(len(time))
    slap = filtered(noise, 200.0, 1500.0) * decay(seconds, 0.05)[: len(time)]
    thump = sweep(170.0, 55.0, len(time)) * decay(seconds, 0.08)[: len(time)]
    gate = (filtered(generator.standard_normal(len(time)), 20.0, 160.0) > 0.0).astype(float)
    crackle = filtered(generator.standard_normal(len(time)), 2200.0, 7500.0) * gate * decay(seconds, 0.12)[: len(time)]

    return normalized(fade_edges(normalized(slap, 1.0) + 0.7 * thump + 0.38 * normalized(crackle, 1.0), 0.003, 0.1), PEAK)


def main() -> None:
    folder = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR / "creatures"
    generator = np.random.default_rng(SEED)

    for phase, make in (("windup", windup), ("strike", strike)):
        name = f"creature_jelly_{phase}"

        for index in range(1, 4):
            write_wav(folder / f"{name}_{index}.wav", make(generator))

        (folder / f"{name}.tres").write_text(TRES.format(name))


if __name__ == "__main__":
    main()
