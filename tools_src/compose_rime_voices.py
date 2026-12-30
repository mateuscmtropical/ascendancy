"""The voice of the Hoarskull (Creature.Species.HOARSKULL), written into art/audio/creatures: three warnings (a hollow
howl through bone, ice creaking under it) and three blows (a pane of ice breaking over a cold gust).

All synthesised (no recordings). Usage: python tools_src/compose_rime_voices.py [output_dir]
"""

import sys
from pathlib import Path

import numpy as np

from compose_jelly_voices import sweep
from compose_moth_voices import PEAK, TRES
from compose_sounds import OUTPUT_DIR, RATE, decay, fade_edges, filtered, normalized, timeline, write_wav

SEED = 941


def windup(generator: np.random.Generator) -> np.ndarray:
    seconds = generator.uniform(0.65, 0.78)
    time = timeline(seconds)
    low = generator.uniform(210.0, 245.0)
    bend = low * (1.0 + 0.42 * np.sin(np.pi * time / seconds) ** 1.5) * (1.0 + 0.012 * np.sin(2 * np.pi * 6.5 * time))
    turns = np.cumsum(bend) / RATE
    howl = sum(np.sin(2 * np.pi * turns * part) * share for part, share in ((1, 1.0), (2, 0.45), (3, 0.2), (5, 0.07)))
    breath = filtered(generator.standard_normal(len(time)), 500.0, 1900.0) * 0.5
    creak = np.zeros(len(time))

    for _ in range(9):
        long = int(RATE * generator.uniform(0.012, 0.03))
        start = generator.integers(0, len(time) - long)
        creak[start : start + long] += filtered(generator.standard_normal(long), 1500.0, 6000.0) * np.hanning(long)

    swell = np.sin(np.pi * np.clip(time / seconds, 0, 1)) ** 0.8

    return normalized(fade_edges((normalized(howl, 1.0) + breath) * swell + 0.6 * normalized(creak, 1.0), 0.03, 0.08), PEAK)


def strike(generator: np.random.Generator) -> np.ndarray:
    seconds = generator.uniform(0.6, 0.7)
    time = timeline(seconds)
    gust = filtered(generator.standard_normal(len(time)), 250.0, 1400.0) * np.sin(np.pi * np.clip(time / 0.16, 0, 1)) ** 0.7
    crack = filtered(generator.standard_normal(len(time)), 1200.0, 8000.0) * decay(seconds, 0.03)[: len(time)]
    sound = 0.6 * normalized(gust, 1.0) + normalized(crack, 1.0) + 0.5 * sweep(180.0, 70.0, len(time)) * decay(seconds, 0.06)[: len(time)]

    for _ in range(16):  # splinters ringing as they fall
        start = int(RATE * generator.uniform(0.02, seconds - 0.16))
        long = int(RATE * generator.uniform(0.05, 0.14))
        high = generator.uniform(1900.0, 5200.0)
        ring = np.sin(2 * np.pi * high * np.arange(long) / RATE) * np.exp(-np.arange(long) / RATE * 38.0)
        sound[start : start + long] += ring * generator.uniform(0.08, 0.24) * (1 - start / len(time))

    return normalized(fade_edges(sound, 0.002, 0.1), PEAK)


def main() -> None:
    folder = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR / "creatures"
    generator = np.random.default_rng(SEED)

    for phase, make in (("windup", windup), ("strike", strike)):
        name = f"creature_rime_{phase}"

        for index in range(1, 4):
            write_wav(folder / f"{name}_{index}.wav", make(generator))

        (folder / f"{name}.tres").write_text(TRES.format(name))


if __name__ == "__main__":
    main()
