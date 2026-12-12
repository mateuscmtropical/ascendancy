"""Sounds of the lock-on and of a creature vanishing, written into art/audio:

- creature_vanish_1..3 (+ creature_vanish.tres randomizer): a soft airy whoosh rising with a shimmer of high bell
  partials, like the dust of a defeated monster in Genshin, about 1.3 s to match CreatureVanish's fade and sparks.
- lock_on / lock_switch / lock_off: short UI-style ticks, a bright two-note chime up for the lock, one quick tick for a
  switch and the chime down for letting go.

All synthesised (no recordings). Usage: python tools_src/compose_lock_sounds.py [output_dir]   (default art/audio)
"""

import sys
from pathlib import Path

import numpy as np

from compose_sounds import (
    OUTPUT_DIR,
    RATE,
    band,
    decay,
    fade_edges,
    normalized,
    shaped_noise,
    sweep,
    timeline,
    write_randomizer,
    write_wav,
)

VANISH_VARIANTS = 3
VANISH_SECONDS = 1.4
VANISH_PEAK = 0.6
LOCK_PEAK = 0.45
SEED = 940


def bell_tone(seconds: float, hz: float, time_constant: float) -> np.ndarray:
    """Sine with a few inharmonic partials and an exponential tail."""
    time = timeline(seconds)
    partials = (1.0, 2.76, 5.4)
    tone = sum(np.sin(2.0 * np.pi * hz * ratio * time) / (index + 1) ** 1.5 for index, ratio in enumerate(partials))

    return tone * decay(seconds, time_constant)


def vanish(variant: int) -> np.ndarray:
    generator = np.random.default_rng(SEED + variant)
    length = round(VANISH_SECONDS * RATE)
    time = timeline(VANISH_SECONDS)
    swell = np.sin(np.pi * np.clip(time / VANISH_SECONDS, 0.0, 1.0)) ** 1.5
    air = shaped_noise(length, band(1800.0, 7000.0), generator) * swell * 0.5
    rise = sweep(380.0, 900.0 + 80.0 * variant, VANISH_SECONDS)
    sound = air + rise * swell * 0.15

    for _ in range(7):
        start = round(generator.uniform(0.08, 0.8) * RATE)
        sparkle = bell_tone(0.5, generator.uniform(1800.0, 3600.0), 0.12) * 0.22
        end = min(length, start + len(sparkle))
        sound[start:end] += sparkle[: end - start]

    return normalized(fade_edges(sound, 0.02, 0.2), VANISH_PEAK)


def chime(notes: tuple, gap: float) -> np.ndarray:
    seconds = gap * len(notes) + 0.35
    sound = np.zeros(round(seconds * RATE))

    for index, hz in enumerate(notes):
        tone = bell_tone(0.35, hz, 0.07)
        start = round(index * gap * RATE)
        sound[start : start + len(tone)] += tone

    return normalized(fade_edges(sound, 0.002, 0.05), LOCK_PEAK)


SOUNDS = {
    **{f"creature_vanish_{variant}": (lambda variant=variant: vanish(variant)) for variant in range(1, VANISH_VARIANTS + 1)},
    "lock_on": lambda: chime((1320.0, 1760.0), 0.06),
    "lock_switch": lambda: chime((1568.0,), 0.0),
    "lock_off": lambda: chime((1760.0, 1175.0), 0.06),
}


def main() -> None:
    output_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR

    for name, make in SOUNDS.items():
        sound = make()
        write_wav(output_dir / f"{name}.wav", sound)
        print(f"SOUND {name}: {len(sound) / RATE:.2f} s")

    write_randomizer(output_dir / "creature_vanish.tres", "creature_vanish", VANISH_VARIANTS, 1.06, 1.5)


if __name__ == "__main__":
    main()
