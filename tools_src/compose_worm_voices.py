"""The voice of the Delvemaw (Creature.Species.DELVEMAW), written into art/audio/creatures: three warnings (earth grinding,
a throaty rattle rising out of it) and three blows (a heavy thud, the snap of the horn petals, dirt raining down).

All synthesised (no recordings). Usage: python tools_src/compose_worm_voices.py [output_dir]
"""

import sys
from pathlib import Path

import numpy as np

from compose_jelly_voices import sweep
from compose_moth_voices import PEAK, TRES
from compose_sounds import OUTPUT_DIR, RATE, decay, fade_edges, filtered, normalized, timeline, write_wav

SEED = 877


def windup(generator: np.random.Generator) -> np.ndarray:
    seconds = generator.uniform(0.6, 0.72)
    time = timeline(seconds)
    grind = filtered(generator.standard_normal(len(time)), 60.0, 420.0) * (0.6 + 0.4 * np.sin(2 * np.pi * np.cumsum(np.linspace(13.0, 21.0, len(time))) / RATE))
    pulse = np.clip(np.sin(2 * np.pi * np.cumsum(np.geomspace(34.0, 72.0, len(time))) / RATE), 0, None) ** 4
    throat = filtered(generator.standard_normal(len(time)), 350.0, 1500.0) * pulse + 0.5 * sweep(88.0, 150.0, len(time)) * pulse
    swell = np.linspace(0.2, 1.0, len(time)) ** 1.2

    return normalized(fade_edges(0.8 * normalized(grind, 1.0) + normalized(throat, 1.0) * swell, 0.02, 0.08), PEAK)


def strike(generator: np.random.Generator) -> np.ndarray:
    seconds = generator.uniform(0.55, 0.65)
    time = timeline(seconds)
    thud = sweep(120.0, 38.0, len(time)) * decay(seconds, 0.12)[: len(time)]
    body = filtered(generator.standard_normal(len(time)), 80.0, 600.0) * decay(seconds, 0.07)[: len(time)]
    sound = 1.1 * thud + 0.8 * normalized(body, 1.0)

    for _ in range(4):  # the petals shut one after the other
        start = int(RATE * generator.uniform(0.0, 0.05))
        long = int(RATE * 0.02)
        sound[start : start + long] += filtered(generator.standard_normal(long), 900.0, 4200.0) * np.hanning(long) * 0.9

    rain = filtered(generator.standard_normal(len(time)), 700.0, 3600.0) * (generator.random(len(time)) > 0.985) * np.exp(-time * 6.0)

    return normalized(fade_edges(sound + 0.5 * normalized(filtered(rain, 400.0, 4000.0), 1.0), 0.003, 0.12), PEAK)


def main() -> None:
    folder = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR / "creatures"
    generator = np.random.default_rng(SEED)

    for phase, make in (("windup", windup), ("strike", strike)):
        name = f"creature_worm_{phase}"

        for index in range(1, 4):
            write_wav(folder / f"{name}_{index}.wav", make(generator))

        (folder / f"{name}.tres").write_text(TRES.format(name))


if __name__ == "__main__":
    main()
