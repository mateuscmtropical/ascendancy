"""The sounds of the starter spells (features/magic): all synthesised, no recording.

star_dart_throw  a short bright whisk with a glassy arpeggio of three grains: light, so it can repeat three times a second
star_dart_hit    a glass tick over a soft pop, 0.35 s
gust             a body of wind that opens fast and rolls away, with a low push under it (the shove is felt in the chest)
frost_rise       six cracks in a row, one a spike (FrostSpell.STEP_SECONDS), over a cold shimmer
frost_break      ice shattering: a dry crack and a rain of high splinters

Usage: python tools_src/compose_starter_spells.py [output_dir]   (default art/audio)
"""

import sys
from pathlib import Path

import numpy as np

from compose_sounds import (
    OUTPUT_DIR, RATE, air_push, band, burst, fade_edges, normalized, placed, shaped_noise, snap, timeline, write_randomizer,
    write_wav,
)

VARIANTS = 3
SEED = 9100
# a pentatonic in the air: the darts never clash with the music
STAR_NOTES = (1174.7, 1318.5, 1568.0, 1760.0, 2093.0)
SPIKE_STEP_SECONDS = 0.045
SPIKES = 6


def ping(seconds: float, hz: float, decay_constant: float, partials: tuple = ((1.0, 1.0), (2.76, 0.4), (5.4, 0.18))) -> np.ndarray:
    """A small glass bell: inharmonic partials, the high ones dying first."""
    time = timeline(seconds)
    sound = sum(level * np.sin(2.0 * np.pi * hz * ratio * time) * np.exp(-time * ratio ** 0.6 / decay_constant) for ratio, level in partials)

    return sound * np.minimum(1.0, time / 0.002)


def swept_whoosh(seconds: float, low: tuple, high: tuple, rise: float, decay_constant: float, generator: np.random.Generator) -> np.ndarray:
    """Noise whose band slides from the first to the second (Hz) of each pair: air that comes and goes past."""
    length = round(seconds * RATE)
    time = timeline(seconds)
    share = np.clip(time / seconds, 0.0, 1.0)
    first, last = (shaped_noise(length, band(low[side], high[side], 2.0), generator) for side in (0, 1))
    envelope = np.minimum(1.0, time / rise) * np.exp(-np.maximum(time - rise, 0.0) / decay_constant)

    return (first * (1.0 - share) + last * share) * envelope


def star_dart_throw(variant: int) -> np.ndarray:
    generator = np.random.default_rng(SEED + variant)
    length = round(0.55 * RATE)
    sound = placed(swept_whoosh(0.35, (1800.0, 700.0), (9000.0, 3500.0), 0.02, 0.07, generator), length, 0) * 0.5
    notes = generator.permutation(STAR_NOTES)[:3]

    for index, hz in enumerate(notes):
        sound += placed(ping(0.4, hz, 0.075), length, round((0.004 + index * 0.028) * RATE)) * 0.22

    sound += placed(np.sin(2.0 * np.pi * np.cumsum(np.linspace(520.0, 180.0, round(0.09 * RATE))) / RATE), length, 0) * np.exp(-timeline(0.55) / 0.03) * 0.3

    return normalized(fade_edges(sound, 0.002, 0.08), 0.6)


def star_dart_hit(variant: int) -> np.ndarray:
    generator = np.random.default_rng(SEED + 20 + variant)
    length = round(0.4 * RATE)
    sound = snap(length, 1500.0, 5200.0, generator) * 0.6
    sound += placed(ping(0.36, STAR_NOTES[variant] * 1.5, 0.05), length, 0) * 0.35
    sound += np.sin(2.0 * np.pi * np.cumsum(np.linspace(240.0, 90.0, length)) / RATE) * np.exp(-timeline(0.4) / 0.045) * 0.7

    return normalized(fade_edges(sound, 0.001, 0.06), 0.62)


def gust(variant: int) -> np.ndarray:
    generator = np.random.default_rng(SEED + 40 + variant)
    seconds = 1.1
    length = round(seconds * RATE)
    time = timeline(seconds)
    flutter = 1.0 + 0.28 * np.sin(2.0 * np.pi * (11.0 + variant) * time + generator.uniform(0.0, 6.0)) * np.exp(-time / 0.5)
    sound = swept_whoosh(seconds, (260.0, 120.0), (3800.0, 1100.0), 0.05, 0.24, generator) * flutter
    sound += air_push(length, 45.0, 170.0, 0.03, 0.16, generator) * 0.9
    sound += air_push(length, 2500.0, 8000.0, 0.04, 0.07, generator) * 0.3

    return normalized(fade_edges(sound, 0.004, 0.2), 0.78)


def frost_rise(variant: int) -> np.ndarray:
    generator = np.random.default_rng(SEED + 60 + variant)
    length = round(1.2 * RATE)
    sound = np.zeros(length)

    for index in range(SPIKES):
        delay = round((0.005 + index * SPIKE_STEP_SECONDS + generator.uniform(0.0, 0.008)) * RATE)
        weight = 1.0 - 0.08 * index
        sound += snap(length, 900.0 + 180.0 * index, 4200.0 + 500.0 * index, generator, delay) * 0.75 * weight
        sound += burst(length, 120.0, 420.0, 0.05, generator, delay) * 0.55 * weight
        sound += placed(ping(0.5, 1900.0 + 260.0 * index + generator.uniform(-60.0, 60.0), 0.09), length, delay) * 0.12

    shimmer = shaped_noise(length, band(5200.0, 11000.0, 3.0), generator) * np.exp(-timeline(1.2) / 0.32)

    return normalized(fade_edges(sound + shimmer * 0.16, 0.002, 0.2), 0.72)


def frost_break(variant: int) -> np.ndarray:
    generator = np.random.default_rng(SEED + 80 + variant)
    length = round(0.7 * RATE)
    sound = snap(length, 1200.0, 6000.0, generator) * 0.8 + burst(length, 200.0, 700.0, 0.03, generator) * 0.4

    for _ in range(14):
        delay = round(generator.exponential(0.09) * RATE) % (length // 2)
        sound += placed(ping(0.2, generator.uniform(2400.0, 6200.0), generator.uniform(0.012, 0.04)), length, delay) * generator.uniform(0.05, 0.2)

    return normalized(fade_edges(sound, 0.001, 0.12), 0.6)


# name: how it is made, its spread of pitch and of volume (dB) when played
SOUNDS = {
    "star_dart_throw": (star_dart_throw, 1.08, 1.5),
    "star_dart_hit": (star_dart_hit, 1.12, 2.0),
    "gust": (gust, 1.06, 1.0),
    "frost_rise": (frost_rise, 1.05, 1.0),
    "frost_break": (frost_break, 1.12, 2.0),
}


def main() -> None:
    output_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    output_dir.mkdir(parents=True, exist_ok=True)

    for name, (make, pitch_spread, volume_spread) in SOUNDS.items():
        for variant in range(1, VARIANTS + 1):
            write_wav(output_dir / f"{name}_{variant}.wav", make(variant - 1))

        write_randomizer(output_dir / f"{name}.tres", name, VARIANTS, pitch_spread, volume_spread)


if __name__ == "__main__":
    main()
