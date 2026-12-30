"""The voice of the Murkcap (Creature.Species.MURKCAP), written into art/audio/creatures: three warnings (wood creaking as
it leans, a hollow gulp that swells) and three blows (a rubbery thump and a breath of spores let go).

All synthesised (no recordings). Usage: python tools_src/compose_cap_voices.py [output_dir]
"""

import sys
from pathlib import Path

import numpy as np

from compose_jelly_voices import sweep
from compose_moth_voices import PEAK, TRES
from compose_sounds import OUTPUT_DIR, RATE, decay, fade_edges, filtered, normalized, timeline, write_wav

SEED = 1021


def windup(generator: np.random.Generator) -> np.ndarray:
    seconds = generator.uniform(0.55, 0.68)
    time = timeline(seconds)
    ticks = np.clip(np.sin(2 * np.pi * np.cumsum(np.linspace(24.0, 58.0, len(time)) * (1 + 0.15 * np.sin(time * 31.0))) / RATE), 0, None) ** 9
    creak = filtered(ticks * generator.standard_normal(len(time)), 380.0, 2300.0)
    low = generator.uniform(105.0, 125.0)
    gulp = sweep(low, low * 2.1, len(time)) + 0.45 * sweep(low * 2.02, low * 4.1, len(time))
    swell = np.linspace(0.1, 1.0, len(time)) ** 1.6

    return normalized(fade_edges(0.8 * normalized(creak, 1.0) + normalized(gulp, 1.0) * swell, 0.02, 0.06), PEAK)


def strike(generator: np.random.Generator) -> np.ndarray:
    seconds = generator.uniform(0.5, 0.6)
    time = timeline(seconds)
    thump = sweep(210.0, 66.0, len(time)) * decay(seconds, 0.09)[: len(time)]
    slap = filtered(generator.standard_normal(len(time)), 250.0, 1700.0) * decay(seconds, 0.03)[: len(time)]
    breath = filtered(generator.standard_normal(len(time)), 900.0, 4600.0) * np.sin(np.pi * np.clip(time / seconds, 0, 1)) ** 0.7 * np.exp(-time * 3.5)

    return normalized(fade_edges(thump + 0.7 * normalized(slap, 1.0) + 0.45 * normalized(breath, 1.0), 0.003, 0.12), PEAK)


def main() -> None:
    folder = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR / "creatures"
    generator = np.random.default_rng(SEED)

    for phase, make in (("windup", windup), ("strike", strike)):
        name = f"creature_cap_{phase}"

        for index in range(1, 4):
            write_wav(folder / f"{name}_{index}.wav", make(generator))

        (folder / f"{name}.tres").write_text(TRES.format(name))


if __name__ == "__main__":
    main()
