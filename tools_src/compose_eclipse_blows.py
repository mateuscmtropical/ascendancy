"""Sounds of the blows of the sword of black fire (features/magic/eclipse_spell.gd): the air each of the four taps moves,
the point torn over the ground before the third, the bite of the steel and the ground that breaks under the fourth. All
weight: the air is low and swells for a fifth of a second before the blade is there, the fire roars inside it, and what
is struck answers under 120 Hz. Writes the wavs into art/audio/eclipse.

Every layer is a CC0 recording already in art/audio/src (credited in CREDITS.md) or noise made here.
Usage: python tools_src/compose_eclipse_blows.py [output_dir]   (default art/audio/eclipse)
"""

import sys
from pathlib import Path

import numpy as np

from compose_sounds import OUTPUT_DIR as AUDIO_DIR
from compose_sounds import RATE, fade_edges, filtered, normalized, outdoor_reverb, placed, recording, saturated, write_wav

OUTPUT_DIR = AUDIO_DIR / "eclipse"
# name: (peak, drive, seconds, layers); a layer: (recording, start s, seconds taken (0: to the end), pace, gain, delay s,
# lowest and highest Hz)
SOUNDS = {
    # down across him
    "cut_cleave": (0.8, 1.5, 0.75, [("gust", 1, 0.46, 1.0, 1.0, 0.0, 70, 900), ("gust", 2, 0.34, 1.0, 0.4, 0.07, 500, 3200), ("flamethrower_blast", 0, 0.6, 0.8, 0.45, 0.06, 60, 1800), ("boom_low_short", 0.06, 0, 1.1, 0.3, 0.14, 35, 220)]),
    # all round him, long
    "cut_reap": (0.8, 1.5, 0.85, [("gust", 3, 0.56, 1.0, 1.0, 0.0, 60, 760), ("gust", 4, 0.44, 1.0, 0.4, 0.08, 420, 2600), ("fire_whoosh_deep", 0, 0.7, 0.9, 0.5, 0.04, 50, 1600), ("boom_low_short", 0.06, 0, 0.95, 0.28, 0.17, 30, 200)]),
    # up, and it rises
    "cut_rise": (0.78, 1.5, 0.75, [("gust", 5, 0.44, 1.0, 1.0, 0.02, 90, 1100), ("gust", 6, 0.36, 1.0, 0.5, 0.09, 700, 4200), ("fireball_whoosh", 0.1, 0.6, 1.15, 0.45, 0.06, 80, 2200), ("boom_low_short", 0.06, 0, 1.2, 0.4, 0.15, 40, 240)]),
    # down with all of him behind it
    "cut_crush": (0.85, 1.7, 0.7, [("gust", 7, 0.5, 1.0, 1.0, 0.0, 50, 700), ("gust", 8, 0.3, 1.0, 0.35, 0.12, 400, 2400), ("flamethrower_roar", 0.2, 0.55, 0.7, 0.55, 0.02, 45, 1300)]),
    # the ground torn open by the point
    "tear": (0.5, 1.6, 0.5, [("rock_falling", 0.2, 0.34, 1.25, 0.8, 0.0, 180, 4200), ("rock_breaking", 0.1, 0.25, 0.75, 0.6, 0.06, 90, 2600), ("welding_sparks", 0.1, 0.32, 0.6, 0.35, 0.02, 700, 6000)]),
    # what it bites: the body first, the bone in it, the fire that takes it
    "bite": (0.85, 1.9, 0.8, [("punch_heavy_1", 0, 0, 0.72, 1.0, 0.0, 40, 1300), ("cannon_blast", 0, 0.4, 1.2, 0.8, 0.0, 32, 900), ("rock_breaking", 0, 0.12, 0.7, 0.5, 0.0, 160, 3600), ("tree_creak", 0.1, 0.2, 1.3, 0.2, 0.012, 200, 2600), ("fire_burst_flash", 0, 0.6, 0.8, 0.4, 0.03, 70, 2600)]),
    # the ground breaks, falls back and goes on burning
    "ground": (0.92, 2.1, 2.2, [("boom_low_long", 0.22, 1.7, 0.9, 0.8, 0.0, 26, 240), ("punch_heavy_1", 0, 0, 0.6, 1.0, 0.0, 35, 900), ("cannon_blast", 0, 0, 0.8, 0.9, 0.0, 30, 1300), ("distant_explosion", 0, 1.4, 1.1, 0.6, 0.0, 30, 900), ("wham_shatter", 0, 0.5, 0.6, 0.35, 0.0, 150, 5000), ("rock_breaking", 0, 0, 0.7, 0.5, 0.02, 80, 5000), ("rock_falling", 0.1, 1.1, 0.8, 0.4, 0.3, 90, 4500), ("flamethrower_roar", 0.3, 1.5, 0.75, 0.3, 0.12, 50, 1500)]),
}


def gust(take: int, seconds: float) -> np.ndarray:
    """Air pushed aside by something big and quick: noise that swells to its fastest a little before the middle and goes
    as fast as it came, never quite even."""
    generator = np.random.default_rng(9100 + take)
    way = np.linspace(0.0, 1.0, int(seconds * RATE))
    swell = np.exp(-0.5 * ((way - 0.46) / np.where(way < 0.46, 0.17, 0.2)) ** 2) * np.minimum(1.0, (1.0 - way) / 0.12)
    uneven = np.interp(way, np.linspace(0.0, 1.0, 9), generator.uniform(0.72, 1.0, 9))

    return generator.normal(size=len(way)) * swell * uneven


def layered(source: str, start: float, seconds: float, pace: float, low: float, high: float) -> np.ndarray:
    if source == "gust":
        return fade_edges(filtered(gust(int(start), seconds), low, high), 0.004, 0.02)

    taken = recording(source, start, pace)
    taken = taken[: int(seconds / pace * RATE)] if seconds > 0 else taken
    first = int(np.argmax(np.abs(taken) > np.abs(taken).max() * 0.25))

    return fade_edges(filtered(taken[max(first - int(0.01 * RATE), 0) :], low, high), 0.002, 0.06)


def sound(name: str) -> np.ndarray:
    peak, drive, seconds, layers = SOUNDS[name]
    length = int(seconds * RATE)
    mix = np.zeros(length)

    for source, start, taken, pace, gain, delay, low, high in layers:
        layer = layered(source, start, taken, pace, low, high)
        mix += placed(layer / (np.abs(layer).max() + 1e-9), length, int(delay * RATE)) * gain

    generator = np.random.default_rng(9000 + list(SOUNDS).index(name))
    wet = outdoor_reverb(saturated(mix, drive), 0.5, 4000.0, 0.1, generator)[: length + int(0.2 * RATE)]

    return normalized(fade_edges(wet, 0.001, 0.16), peak)


def main() -> None:
    folder = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    folder.mkdir(parents=True, exist_ok=True)

    for name in SOUNDS:
        made = sound(name)
        write_wav(folder / f"{name}.wav", made)
        power = np.abs(np.fft.rfft(made)) ** 2
        hertz = np.fft.rfftfreq(len(made), 1.0 / RATE)
        loud = np.convolve(made**2, np.ones(480) / 480.0, "same")
        shares = [power[(hertz >= low) & (hertz < high)].sum() / power.sum() for low, high in ((0, 120), (120, 700), (700, 3000), (3000, 24000))]
        print(f"{name}: {len(made) / RATE:.2f} s, loudest at {np.argmax(loud) / RATE:.2f} s, " + " ".join(f"{share:.0%}" for share in shares))


if __name__ == "__main__":
    main()
