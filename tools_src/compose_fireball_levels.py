"""The sounds of the fireball's levels (FireballLevels): all synthesised, no recording.

fireball_level_<1..5>   the level reached: a flare of fire, a struck chord that gains a voice and a note a level, and from
                        the third on a push of sub under it; the fifth opens like a gate
fireball_power          the power held in the hands, a seamless loop: a low open fifth that breathes, with fire in it;
                        the game raises it from nothing at level I to full at the last
fireball_over_throw     over the throw of levels IV and V: the weight going away, a falling chord in the wind
fireball_over_burst     over the burst of levels IV and V: a second, deeper blast that opens late, and the hot glass of
                        the blue fire raining after it

Usage: python tools_src/compose_fireball_levels.py [output_dir]   (default art/audio)
"""

import sys
from pathlib import Path

import numpy as np

from compose_sounds import (
    OUTPUT_DIR, RATE, air_push, band, burst, fade_edges, normalized, placed, saturated, shaped_noise, snap, sub_drop,
    timeline, write_wav,
)

SEED = 9400
# D minor climbing: each level adds the next note on top of the ones before
LEVEL_NOTES = (146.83, 220.0, 293.66, 440.0, 587.33)
LEVEL_PEAKS = (0.42, 0.5, 0.6, 0.72, 0.84)
LOOP_SECONDS = 6.0
LOOP_NOTES = ((36.71, 0.9), (73.42, 1.0), (110.0, 0.7), (146.83, 0.4), (220.0, 0.16))
RAIN_NOTES = (1760.0, 2349.3, 2637.0, 3520.0, 4698.6)


def struck(seconds: float, hz: float, decay_constant: float, attack: float) -> np.ndarray:
    """A note between a bell and a horn: whole harmonics that swell, with a faint inharmonic ring on top."""
    time = timeline(seconds)
    sound = np.zeros(len(time))

    for harmonic in range(1, 8):
        for detune in (0.997, 1.0, 1.003):
            level = harmonic ** -1.35 / 3.0
            sound += level * np.sin(2.0 * np.pi * hz * harmonic * detune * time + harmonic) * np.exp(-time * harmonic ** 0.5 / decay_constant)

    ring = np.sin(2.0 * np.pi * hz * 5.43 * time) * np.exp(-time / 0.18) * 0.14

    return (sound + ring) * np.minimum(1.0, time / attack)


def room(sound: np.ndarray, seconds: float, mix: float, generator: np.random.Generator) -> np.ndarray:
    """A short dark tail so that the note stands in the air and not in the ear."""
    tail = round(seconds * RATE)
    response = shaped_noise(tail, band(150.0, 3200.0, 1.5), generator) * np.exp(-timeline(seconds)[:tail] / (seconds / 5.0))
    response /= np.sqrt((response ** 2).sum())
    size = len(sound) + tail
    wet = np.fft.irfft(np.fft.rfft(sound, size) * np.fft.rfft(response, size), size)

    return np.pad(sound, (0, tail)) + wet * mix


def level_cue(level: int) -> np.ndarray:
    generator = np.random.default_rng(SEED + level)
    seconds = 0.7 + 0.14 * level
    length = round(seconds * RATE)
    sound = air_push(length, 260.0 + 60.0 * level, 2600.0 + 900.0 * level, 0.03, 0.05 + 0.025 * level, generator) * 0.45

    for index in range(level):
        delay = round(0.012 * index * RATE)
        weight = 1.0 if index == level - 1 else 0.5
        sound += placed(struck(seconds, LEVEL_NOTES[index], 0.18 + 0.05 * level, 0.006), length, delay) * weight * 0.5

    if level >= 3:
        sound += sub_drop(seconds, 78.0, 38.0 - 2.0 * level, 0.1 + 0.05 * (level - 2)) * (0.35 + 0.15 * (level - 2))

    if level >= 4:
        sound += burst(length, 5200.0, 12000.0, 0.09 * (level - 2), generator, round(0.02 * RATE)) * 0.16

    if level == 5:
        sound += placed(struck(seconds, LEVEL_NOTES[4] * 1.5, 0.3, 0.05), length, round(0.05 * RATE)) * 0.3

    return normalized(fade_edges(room(saturated(sound, 1.2), 0.5, 0.5, generator), 0.002, 0.25), LEVEL_PEAKS[level - 1])


def power_loop() -> np.ndarray:
    """Every tone and every breath fits whole cycles in the loop, so its end runs into its start."""
    generator = np.random.default_rng(SEED + 50)
    length = round(LOOP_SECONDS * RATE)
    time = timeline(LOOP_SECONDS)
    sound = np.zeros(length)

    for hz, weight in LOOP_NOTES:
        for detune in (-1, 0, 2):
            for harmonic in range(1, 7):
                cycles = round(hz * harmonic * LOOP_SECONDS) + detune * harmonic
                breath = 0.72 + 0.28 * np.sin(2.0 * np.pi * (2 + detune) * time / LOOP_SECONDS + harmonic)
                sound += weight / harmonic ** 1.5 / 3.0 * np.sin(2.0 * np.pi * cycles * time / LOOP_SECONDS + harmonic * detune) * breath

    fire = shaped_noise(length, band(180.0, 900.0, 2.0), generator) * (0.6 + 0.4 * np.sin(2.0 * np.pi * 21 * time / LOOP_SECONDS) ** 2)
    sound = sound / np.abs(sound).max() + fire * 0.3

    return normalized(np.tanh(1.3 * sound), 0.7)


def over_throw() -> np.ndarray:
    generator = np.random.default_rng(SEED + 60)
    length = round(1.6 * RATE)
    time = timeline(1.6)
    sound = air_push(length, 60.0, 420.0, 0.04, 0.3, generator) + sub_drop(1.6, 95.0, 30.0, 0.28) * 0.9

    for hz in LEVEL_NOTES[1:4]:
        glide = hz * (1.0 - 0.32 * np.minimum(time / 1.1, 1.0))
        sound += np.sin(2.0 * np.pi * np.cumsum(glide) / RATE) * np.exp(-time / 0.32) * 0.2

    return normalized(fade_edges(room(saturated(sound, 1.5), 0.7, 0.4, generator), 0.003, 0.3), 0.8)


def over_burst() -> np.ndarray:
    generator = np.random.default_rng(SEED + 70)
    seconds = 4.0
    length = round(seconds * RATE)
    late = round(0.07 * RATE)
    sound = snap(length, 700.0, 3400.0, generator) * 0.5 + burst(length, 90.0, 700.0, 0.16, generator) * 0.6
    sound += placed(sub_drop(seconds, 74.0, 25.0, 0.75), length, late) * 1.2
    sound += placed(air_push(length - late, 38.0, 230.0, 0.12, 0.8, generator), length, late) * 0.8
    sound = saturated(sound, 1.8)

    for _ in range(46):
        delay = round((0.12 + generator.exponential(0.6)) * RATE)

        if delay < length - RATE // 2:
            hz = generator.choice(RAIN_NOTES) * generator.uniform(0.985, 1.015)
            grain = np.sin(2.0 * np.pi * hz * timeline(0.4)) * np.exp(-timeline(0.4) / generator.uniform(0.02, 0.09))
            sound += placed(grain, length, delay) * generator.uniform(0.015, 0.06)

    return normalized(fade_edges(room(sound, 1.4, 0.35, generator), 0.002, 0.8), 0.86)


def main() -> None:
    output_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    output_dir.mkdir(parents=True, exist_ok=True)

    for level in range(1, len(LEVEL_NOTES) + 1):
        write_wav(output_dir / f"fireball_level_{level}.wav", level_cue(level))

    write_wav(output_dir / "fireball_power.wav", power_loop())
    write_wav(output_dir / "fireball_over_throw.wav", over_throw())
    write_wav(output_dir / "fireball_over_burst.wav", over_burst())


if __name__ == "__main__":
    main()
