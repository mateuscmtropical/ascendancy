"""The sounds of the starter spells (features/magic): all synthesised, no recording.

star_dart_throw  a short bright whisk with a glassy arpeggio of three grains: light, so it can repeat three times a second
star_dart_hit    a glass tick over a soft pop, 0.35 s
gust             a body of wind that opens fast and rolls away, with a low push under it (the shove is felt in the chest)
frost_rise       six cracks in a row, one a spike (FrostSpell.STEP_SECONDS), over a cold shimmer
frost_break      ice shattering: a dry crack and a rain of high splinters
gust_hit         the wind meeting a body: a padded thump and the cloth of it
frost_hit        a tooth of ice going in: a wet crack over a short low knock

The big ones, of the charged casts and of the last of a chain (one file each):

star_storm       a rising run of seven glass grains over a long whisk
star_burst       the comet: a bright chord that opens over a deep soft burst and rains
gust_burst       the wind let go at once: a wide push, a roar that rolls away and the whistle over it
frost_slam       the palm on the ground: a heavy knock, the ice tearing away in a run and a cold ring

And while the spell is held: *_charge, a seamless loop of what gathers in the hand, and *_level, the level reached (the
game plays it higher at each one). Short and with no music in them: that is for the epic spells on (owner, 27/12).

Usage: python tools_src/compose_starter_spells.py [output_dir]   (default art/audio)
"""

import sys
from pathlib import Path

import numpy as np

from compose_sounds import (
    OUTPUT_DIR, RATE, air_push, band, burst, fade_edges, normalized, placed, shaped_noise, snap, sub_drop, tiled_noise, timeline,
    write_randomizer, write_wav,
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


def gust_hit(variant: int) -> np.ndarray:
    generator = np.random.default_rng(SEED + 100 + variant)
    length = round(0.42 * RATE)
    sound = burst(length, 90.0, 380.0, 0.055, generator) * 1.0 + snap(length, 900.0, 3200.0, generator) * 0.35
    sound += placed(swept_whoosh(0.3, (1500.0, 500.0), (5200.0, 1800.0), 0.01, 0.06, generator), length, round(0.012 * RATE)) * 0.5
    sound += sub_drop(0.42, 150.0, 74.0, 0.06) * 0.6

    return normalized(fade_edges(sound, 0.001, 0.08), 0.7)


def frost_hit(variant: int) -> np.ndarray:
    generator = np.random.default_rng(SEED + 120 + variant)
    length = round(0.45 * RATE)
    sound = snap(length, 1600.0, 6800.0, generator) * 0.8 + snap(length, 700.0, 2600.0, generator, round(0.018 * RATE)) * 0.6
    sound += burst(length, 110.0, 340.0, 0.05, generator) * 0.8
    sound += placed(ping(0.4, 2300.0 + 330.0 * variant, 0.07), length, round(0.006 * RATE)) * 0.18

    return normalized(fade_edges(sound, 0.001, 0.08), 0.68)


def star_storm() -> np.ndarray:
    generator = np.random.default_rng(SEED + 140)
    length = round(1.1 * RATE)
    sound = placed(swept_whoosh(0.8, (900.0, 1600.0), (5200.0, 9500.0), 0.06, 0.2, generator), length, 0) * 0.55
    sound += sub_drop(1.1, 190.0, 84.0, 0.1) * 0.55

    for index, hz in enumerate((587.3, 784.0, 880.0, 1174.7, 1568.0, 1760.0, 2349.3)):
        sound += placed(ping(0.7, hz, 0.12 + 0.012 * index), length, round((0.01 + index * 0.028) * RATE)) * 0.2

    return normalized(fade_edges(sound, 0.002, 0.2), 0.74)


def star_burst() -> np.ndarray:
    generator = np.random.default_rng(SEED + 141)
    length = round(1.5 * RATE)
    sound = burst(length, 100.0, 620.0, 0.16, generator) * 0.9 + snap(length, 1500.0, 7000.0, generator) * 0.7
    sound += sub_drop(1.5, 130.0, 52.0, 0.16) * 0.9

    for hz in (587.3, 880.0, 1174.7, 1760.0):
        sound += placed(ping(1.3, hz, 0.3), length, 0) * 0.14

    for _ in range(18):
        delay = round((0.08 + generator.exponential(0.22)) * RATE) % (length - round(0.25 * RATE))
        sound += placed(ping(0.22, generator.choice(STAR_NOTES) * 2.0, 0.035), length, delay) * generator.uniform(0.03, 0.1)

    return normalized(fade_edges(sound, 0.001, 0.3), 0.85)


def gust_burst() -> np.ndarray:
    generator = np.random.default_rng(SEED + 142)
    seconds = 1.7
    length = round(seconds * RATE)
    time = timeline(seconds)
    flutter = 1.0 + 0.35 * np.sin(2.0 * np.pi * 9.0 * time) * np.exp(-time / 0.7)
    sound = swept_whoosh(seconds, (170.0, 80.0), (3000.0, 800.0), 0.04, 0.42, generator) * flutter * 1.1
    sound += air_push(length, 48.0, 190.0, 0.02, 0.26, generator) * 1.2 + sub_drop(seconds, 120.0, 55.0, 0.13) * 0.7
    whistle = np.sin(2.0 * np.pi * np.cumsum(620.0 + 240.0 * np.exp(-time / 0.25) + 14.0 * np.sin(2.0 * np.pi * 6.0 * time)) / RATE)
    sound += whistle * np.minimum(1.0, time / 0.05) * np.exp(-time / 0.3) * 0.07

    return normalized(fade_edges(sound, 0.003, 0.35), 0.86)


def frost_slam() -> np.ndarray:
    generator = np.random.default_rng(SEED + 143)
    length = round(1.8 * RATE)
    sound = burst(length, 80.0, 420.0, 0.09, generator) * 1.1 + sub_drop(1.8, 120.0, 54.0, 0.12) * 0.9

    for index in range(9):
        delay = round((0.02 + index * SPIKE_STEP_SECONDS + generator.uniform(0.0, 0.01)) * RATE)
        sound += snap(length, 700.0 + 160.0 * index, 3600.0 + 450.0 * index, generator, delay) * (0.85 - 0.05 * index)
        sound += burst(length, 130.0, 480.0, 0.05, generator, delay) * 0.45

    for hz in (1480.0, 2217.0, 3322.0):
        sound += placed(ping(1.5, hz, 0.28), length, round(0.03 * RATE)) * 0.08

    sound += shaped_noise(length, band(4800.0, 11000.0, 3.0), generator) * np.exp(-timeline(1.8) / 0.45) * 0.14

    return normalized(fade_edges(sound, 0.001, 0.4), 0.84)


HUM_SECONDS = 4.0


def turning(cycles: int, low: float, phase: float = 0.0) -> np.ndarray:
    """Between low and 1, whole turns in the loop: it goes round with no seam."""
    turn = np.sin(2.0 * np.pi * cycles * timeline(HUM_SECONDS) / HUM_SECONDS + phase)

    return low + (1.0 - low) * (0.5 + 0.5 * turn)


def whole_tone(hz: float) -> np.ndarray:
    """A sine of the closest pitch that fits the loop a whole number of times."""
    return np.sin(2.0 * np.pi * round(hz * HUM_SECONDS) / HUM_SECONDS * timeline(HUM_SECONDS))


def star_charge() -> np.ndarray:
    generator = np.random.default_rng(SEED + 150)
    length = round(HUM_SECONDS * RATE)
    sound = sum(whole_tone(hz) * turning(3 + 2 * index, 0.2, index * 1.3) * 0.2 / (1.0 + index * 0.4) for index, hz in enumerate((293.7, 440.0, 587.3, 880.0, 1174.7)))
    sound += sum(whole_tone(hz * 1.004) * 0.08 for hz in (293.7, 440.0, 587.3))

    return normalized(sound + tiled_noise(length, band(3500.0, 9000.0, 2.0), generator) * turning(14, 0.1) * 0.12, 0.5)


def gust_charge() -> np.ndarray:
    generator = np.random.default_rng(SEED + 151)
    length = round(HUM_SECONDS * RATE)
    sound = tiled_noise(length, band(260.0, 900.0, 2.0), generator) * turning(6, 0.25)
    sound += tiled_noise(length, band(900.0, 2600.0, 2.0), generator) * turning(6, 0.1, 1.8) * 0.6
    sound += tiled_noise(length, band(90.0, 240.0, 2.0), generator) * turning(3, 0.4) * 0.7

    return normalized(sound, 0.6)


def frost_charge() -> np.ndarray:
    generator = np.random.default_rng(SEED + 152)
    length = round(HUM_SECONDS * RATE)
    sound = sum(whole_tone(hz) * turning(2 + index, 0.35, index * 2.1) * level for index, (hz, level) in enumerate(((146.8, 0.4), (220.5, 0.25), (1480.0, 0.05), (2217.0, 0.035))))
    sound += tiled_noise(length, band(5200.0, 11000.0, 3.0), generator) * turning(5, 0.3) * 0.12

    # the ice creaks as it closes round the hand; none of it near the seam
    for _ in range(22):
        delay = round(generator.uniform(0.05, HUM_SECONDS - 0.3) * RATE)
        sound += snap(length, generator.uniform(900.0, 2200.0), generator.uniform(3000.0, 7000.0), generator, delay) * generator.uniform(0.05, 0.2)

    return normalized(sound, 0.52)


def star_level() -> np.ndarray:
    generator = np.random.default_rng(SEED + 160)
    length = round(0.8 * RATE)
    sound = placed(ping(0.8, 880.0, 0.2), length, 0) * 0.5 + placed(ping(0.7, 1318.5, 0.18), length, round(0.045 * RATE)) * 0.4

    return normalized(fade_edges(sound + snap(length, 2500.0, 8000.0, generator) * 0.25, 0.001, 0.2), 0.6)


def gust_level() -> np.ndarray:
    generator = np.random.default_rng(SEED + 161)
    length = round(0.75 * RATE)
    sound = swept_whoosh(0.75, (420.0, 900.0), (2200.0, 5200.0), 0.09, 0.16, generator)
    sound += (placed(ping(0.7, 440.0, 0.13, ((1.0, 1.0), (2.0, 0.3))), length, 0) + placed(ping(0.7, 660.0, 0.12, ((1.0, 1.0),)), length, round(0.04 * RATE))) * 0.4

    return normalized(fade_edges(sound, 0.002, 0.2), 0.62)


def frost_level() -> np.ndarray:
    generator = np.random.default_rng(SEED + 162)
    length = round(0.85 * RATE)
    sound = snap(length, 1300.0, 6000.0, generator) * 0.7 + snap(length, 2200.0, 8000.0, generator, round(0.03 * RATE)) * 0.4
    sound += (placed(ping(0.8, 740.0, 0.22), length, 0) + placed(ping(0.8, 1108.7, 0.2), length, round(0.03 * RATE))) * 0.35

    return normalized(fade_edges(sound, 0.001, 0.2), 0.62)


# name: how it is made, its spread of pitch and of volume (dB) when played
SOUNDS = {
    "star_dart_throw": (star_dart_throw, 1.08, 1.5),
    "star_dart_hit": (star_dart_hit, 1.12, 2.0),
    "gust": (gust, 1.06, 1.0),
    "frost_rise": (frost_rise, 1.05, 1.0),
    "frost_break": (frost_break, 1.12, 2.0),
    "gust_hit": (gust_hit, 1.1, 2.0),
    "frost_hit": (frost_hit, 1.1, 2.0),
}
SINGLES = {
    "star_storm": star_storm,
    "star_burst": star_burst,
    "gust_burst": gust_burst,
    "frost_slam": frost_slam,
    "star_charge": star_charge,
    "gust_charge": gust_charge,
    "frost_charge": frost_charge,
    "star_level": star_level,
    "gust_level": gust_level,
    "frost_level": frost_level,
}


def main() -> None:
    output_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    output_dir.mkdir(parents=True, exist_ok=True)

    for name, (make, pitch_spread, volume_spread) in SOUNDS.items():
        for variant in range(1, VARIANTS + 1):
            write_wav(output_dir / f"{name}_{variant}.wav", make(variant - 1))

        write_randomizer(output_dir / f"{name}.tres", name, VARIANTS, pitch_spread, volume_spread)

    for name, make_one in SINGLES.items():
        write_wav(output_dir / f"{name}.wav", make_one())


if __name__ == "__main__":
    main()
