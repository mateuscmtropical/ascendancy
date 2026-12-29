"""The sounds of a beaten boss (features/floor/boss_triumph.gd), written into art/audio/boss/.

- boss_fallen.wav: the blow that ends the fight. A drop of the ground under it, air sucked in, and at LIFT_AT, when the
  light goes up, a great bell and voices that turn from the dark chord of the fight to an open one and climb with the beam.
- boss_prize.wav: the prize shows itself. The clang of a treasure, five bells running up, brass in two steps (the "ta-da"
  that has meant a victory since the first consoles) and a glitter that takes its time to go.
- boss_prize_taken.wav: each thing as it reaches the hero, a short breath and two bright notes; the game plays each one a
  little higher than the last.

All in D, so the three can sound over each other. Synthesised, over CC0 recordings already in art/audio/src
(distant_explosion, cannon_blast, long_thunder, magic_whoosh, spell_light_15).
Usage: python tools_src/compose_boss_triumph.py [output_dir]   (default art/audio/boss)
"""

import sys
from pathlib import Path

import numpy as np

from compose_sounds import OUTPUT_DIR, RATE, air_push, decay, fade_edges, filtered, normalized, outdoor_reverb, placed, recording, saturated, shaped_noise, band, sub_drop, timeline, write_wav

SEED = 2812
LIFT_AT = 0.75  # BossTriumph.BEAM_AFTER
D2, A2, D3, F3, FS3, A3, D4, FS4, A4, D5, E5, FS5, A5, D6, FS6, A6, D7 = (73.42, 110.0, 146.83, 174.61, 185.0, 220.0, 293.66, 369.99, 440.0, 587.33, 659.26, 739.99, 880.0, 1174.66, 1479.98, 1760.0, 2349.32)
# an "ah": where a throat rings (Hz, how wide, how loud)
VOWEL = ((700.0, 130.0, 1.0), (1150.0, 170.0, 0.55), (2650.0, 260.0, 0.22), (3300.0, 320.0, 0.12))


def at(seconds: float) -> int:
    return int(seconds * RATE)


def ramp(seconds: float, points: tuple) -> np.ndarray:
    """An envelope through (second, value) points, with soft corners."""
    share = np.interp(timeline(seconds), [point[0] for point in points], [point[1] for point in points])
    width = at(0.03)

    return np.convolve(share, np.hanning(width) / np.hanning(width).sum(), "same")


def voices(hz: float, seconds: float, generator: np.random.Generator, singers: int = 7) -> np.ndarray:
    """A few people on one note: each a little off, with a vibrato of their own, through the shape of an open mouth."""
    time = timeline(seconds)
    sound = np.zeros(len(time))

    for _singer in range(singers):
        off = 2.0 ** (generator.normal(0.0, 7.0) / 1200.0)
        vibrato = 0.006 * np.sin(2.0 * np.pi * generator.uniform(4.6, 5.8) * time + generator.uniform(0.0, 6.28)) * np.minimum(1.0, time / 0.8)
        phase = 2.0 * np.pi * np.cumsum(hz * off * (1.0 + vibrato)) / RATE + generator.uniform(0.0, 6.28)

        for partial in range(1, int(4200.0 / hz) + 1):
            pitch = hz * partial
            mouth = sum(gain * np.exp(-0.5 * ((pitch - centre) / wide) ** 2) for centre, wide, gain in VOWEL) + 0.35 * np.exp(-pitch / 420.0)
            sound += mouth / partial**0.55 * np.sin(phase * partial + generator.uniform(0.0, 6.28))

    breath = shaped_noise(len(time), band(900.0, 5200.0, 1.5), generator)

    return normalized(sound, 1.0) + 0.05 * normalized(breath, 1.0)


def bell(hz: float, seconds: float, ring: float, bright: float = 1.0) -> np.ndarray:
    """A struck tubular bell: a hammer tick and partials that die faster the higher they are."""
    time = timeline(seconds)
    sound = np.zeros(len(time))

    for ratio, gain, share in ((0.5, 0.18, 1.3), (1.0, 1.0, 1.0), (2.0, 0.5 * bright, 0.62), (2.99, 0.3 * bright, 0.4), (4.17, 0.2 * bright, 0.26), (5.43, 0.12 * bright, 0.16)):
        if hz * ratio < 16000.0:
            sound += gain * np.sin(2.0 * np.pi * hz * ratio * time) * np.exp(-time / (ring * share))

    return sound * np.minimum(1.0, time / 0.0015)


def brass(hz: float, seconds: float, generator: np.random.Generator, players: int = 3) -> np.ndarray:
    """Horns: saw partials that open as the player leans on the note."""
    time = timeline(seconds)
    lean = np.minimum(1.0, time / 0.07) * np.exp(-np.maximum(time - 0.25, 0.0) / (seconds * 0.45))
    sound = np.zeros(len(time))

    for _player in range(players):
        phase = 2.0 * np.pi * np.cumsum(hz * 2.0 ** (generator.normal(0.0, 4.0) / 1200.0) * (1.0 - 0.02 * np.exp(-time / 0.03))) / RATE

        for partial in range(1, int(min(22, 7000.0 / hz)) + 1):
            sound += np.sin(phase * partial + generator.uniform(0.0, 0.6)) / partial * lean ** (0.6 + partial * 0.22)

    return normalized(sound, 1.0) * lean


def glitter(seconds: float, notes: tuple, count: int, generator: np.random.Generator) -> np.ndarray:
    """Small high bells at random over the tail, thinning out."""
    length = at(seconds)
    sound = np.zeros(length)

    for _grain in range(count):
        start = seconds * generator.random() ** 1.7 * 0.8
        note = notes[generator.integers(len(notes))] * generator.choice([1.0, 2.0])
        sound += placed(bell(note, 0.9, 0.16, 0.6), length, at(start)) * generator.uniform(0.25, 1.0) * (1.0 - start / seconds)

    return normalized(sound, 1.0)


def boss_fallen(generator: np.random.Generator) -> np.ndarray:
    seconds = 6.6
    length = at(seconds)
    lift = at(LIFT_AT)
    time = timeline(seconds)
    ground = 1.0 * placed(sub_drop(3.0, 92.0, 33.0, 0.75), length, 0)
    ground += 0.75 * placed(filtered(recording("cannon_blast", 0.0, 0.7), 28.0, 1400.0), length, 0)
    ground += 0.6 * placed(filtered(recording("distant_explosion", 0.0, 0.8), 28.0, 700.0), length, at(0.02))
    ground += 0.28 * placed(filtered(recording("long_thunder", 1.0, 0.8), 30.0, 420.0), length, at(0.1)) * ramp(seconds, ((0.0, 0.0), (0.3, 1.0), (2.0, 0.5), (4.0, 0.0), (seconds, 0.0)))
    # the light draws its breath, then goes
    inhale = placed(recording("magic_whoosh", 0.0, 0.85)[::-1], length, 0)
    inhale = 0.22 * filtered(inhale, 300.0, 6000.0)
    rush = 0.5 * air_push(length, 260.0, 5200.0, 0.12, 0.9, generator, lift)
    boom = 0.8 * placed(sub_drop(2.4, 70.0, 41.0, 0.6), length, lift)
    toll = 0.55 * placed(bell(D3, 5.5, 2.4), length, lift) + 0.3 * placed(bell(D4, 4.5, 1.5), length, lift)
    # the dark chord of the fight, then the open one
    dark = sum(voices(note, seconds, generator) for note in (D3, F3, A3)) * ramp(seconds, ((0.0, 0.0), (0.25, 0.5), (LIFT_AT, 0.75), (LIFT_AT + 0.25, 0.0), (seconds, 0.0)))
    light = sum(gain * voices(note, seconds, generator) for note, gain in ((D3, 0.9), (A3, 0.9), (D4, 1.0), (FS4, 1.0), (A4, 0.7)))
    light *= ramp(seconds, ((0.0, 0.0), (LIFT_AT - 0.02, 0.0), (LIFT_AT + 0.3, 0.75), (2.3, 1.0), (3.4, 0.7), (6.2, 0.0), (seconds, 0.0)))
    crown = voices(D5, seconds, generator) * ramp(seconds, ((0.0, 0.0), (1.2, 0.0), (2.4, 0.6), (3.3, 0.4), (5.6, 0.0), (seconds, 0.0)))
    climb = np.sin(2.0 * np.pi * np.cumsum(np.interp(time, (LIFT_AT, 2.4), (D5, D7))) / RATE) * ramp(seconds, ((0.0, 0.0), (LIFT_AT, 0.0), (1.5, 0.05), (2.3, 0.07), (2.8, 0.0), (seconds, 0.0)))
    dry = saturated(ground + inhale + rush + boom, 1.7) + 0.7 * toll + 0.13 * dark + 0.34 * light + 0.26 * crown + climb
    wet = outdoor_reverb(dry, 2.8, 3800.0, 0.32, generator)[:length]

    return normalized(fade_edges(wet, 0.001, 1.2), 0.92)


def boss_prize(generator: np.random.Generator) -> np.ndarray:
    seconds = 4.8
    length = at(seconds)
    step = 0.072
    sound = np.zeros(length)

    # the treasure's clang
    sound += 0.55 * placed(bell(D4, 3.0, 0.9, 1.6), length, 0) + 0.35 * placed(sub_drop(1.2, 110.0, 55.0, 0.28), length, 0)
    sound += 0.3 * placed(filtered(recording("spell_light_15", 0.0, 1.0), 900.0, 12000.0), length, 0)

    for index, note in enumerate((D5, FS5, A5, D6, FS6)):
        sound += (0.42 + 0.05 * index) * placed(bell(note, 2.6, 0.55 + 0.12 * index), length, at(0.05 + step * index))

    # short, then long and higher: the two steps of a fanfare
    first = sum(brass(note, 0.34, generator) for note in (D3, A3, D4, FS4))
    last = sum(gain * brass(note, 2.9, generator) for note, gain in ((D3, 1.0), (A3, 0.9), (D4, 1.0), (FS4, 1.0), (A4, 0.95), (D5, 0.6)))
    arrive = 0.05 + step * 5
    sound += 0.085 * placed(first, length, at(arrive - 0.26)) + 0.13 * placed(last, length, at(arrive))
    sound += 0.5 * placed(sub_drop(1.4, 86.0, 49.0, 0.4), length, at(arrive))
    sound += 0.5 * placed(bell(D6, 3.2, 1.0), length, at(arrive)) + 0.3 * placed(bell(A6, 3.0, 0.8), length, at(arrive + 0.03))
    choir = sum(voices(note, 3.6, generator, 5) for note in (D4, FS4, A4, D5)) * ramp(3.6, ((0.0, 0.0), (0.25, 1.0), (1.2, 0.8), (3.3, 0.0), (3.6, 0.0)))
    sound += 0.17 * placed(choir, length, at(arrive))
    sound += 0.36 * placed(glitter(3.6, (D6, E5 * 2.0, FS6, A6, D7), 46, generator), length, at(arrive + 0.05))
    wet = outdoor_reverb(sound, 2.2, 7000.0, 0.26, generator)[:length]

    return normalized(fade_edges(wet, 0.001, 0.9), 0.9)


def boss_prize_taken(generator: np.random.Generator) -> np.ndarray:
    length = at(1.1)
    sound = 0.3 * air_push(length, 900.0, 7000.0, 0.09, 0.08, generator)
    sound += 0.7 * placed(bell(A5, 0.9, 0.22), length, at(0.08)) + 0.8 * placed(bell(D6, 0.95, 0.3), length, at(0.145))
    sound += 0.25 * placed(bell(A6, 0.8, 0.2), length, at(0.15))
    wet = outdoor_reverb(sound, 0.9, 8000.0, 0.2, generator)[:length]

    return normalized(fade_edges(wet, 0.001, 0.25), 0.7)


if __name__ == "__main__":
    folder = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR / "boss"
    folder.mkdir(parents=True, exist_ok=True)

    for name, make in (("boss_fallen", boss_fallen), ("boss_prize", boss_prize), ("boss_prize_taken", boss_prize_taken)):
        write_wav(folder / f"{name}.wav", make(np.random.default_rng(SEED)))
