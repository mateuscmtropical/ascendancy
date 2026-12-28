#!/usr/bin/env python3
"""Mixes the sounds of the Spirit Bow into art/audio: a real longbow (its string and its release) under the light of the
spell, from the same CC0 recordings of art/audio/src and in the same way as compose_starter_spells.py (sources in
CREDITS.md). Nothing here is synthesised.

Requires numpy. python3 tools_src/compose_spirit_bow.py [OUTPUT_DIR]
"""

import sys
from pathlib import Path

from compose_sounds import OUTPUT_DIR, write_randomizer, write_wav
from compose_starter_spells import cut, finished, loop, mixed

VARIANTS = 3
STRING = ("bow_release_saturdaysoundguy", 0.119)


def string(before: float, seconds: float, band: tuple, pace: float, fall: float):
    """The release of a real longbow: the slap of the string and its thrum."""
    return cut(*STRING, before, seconds, band, pace, fall)


def bow_loose(variant: int):
    """The string slaps, the bow thrums in the hand and the arrow of light tears away."""
    pace = (1.0, 1.07, 0.94)[variant]

    return finished(
        mixed(
            1.0,
            (0.0, 0.0, string(0.012, 0.4, (90.0, 9000.0), pace, 0.12)),
            (-3.0, 0.0, string(0.012, 0.6, (50.0, 900.0), pace * 0.55, 0.2)),
            (-3.0, 0.01, cut("magic_whoosh", 0.25, 0.04, 0.8, (300.0, 9000.0), 1.25 * pace, 0.2)),
            (-9.0, 0.02, cut("spell_light_4", 0.43, 0.03, 0.9, (900.0, 9500.0), 1.1 * pace, 0.24)),
        ),
        1.6, -12.5,
    )


def bow_great_loose():
    """The great arrow and the ones beside it: the whole bow lets go, a blow in the chest and light that runs off."""
    beside = [(-7.0 - index, 0.02 + 0.03 * index, string(0.01, 0.35, (200.0, 9000.0), 1.05 + 0.07 * index, 0.1)) for index in range(4)]

    return finished(
        mixed(
            2.0,
            (0.0, 0.0, string(0.012, 0.6, (60.0, 8000.0), 0.72, 0.2)),
            (-1.0, 0.0, cut("boom_low_short", 0.10, 0.04, 0.9, (32.0, 380.0), 1.0, 0.3)),
            (-2.0, 0.0, cut("arcane_whoosh", 0.39, 0.05, 1.4, (120.0, 9000.0), 1.1, 0.4)),
            (-4.0, 0.0, cut("spell_light_1", 0.63, 0.05, 1.9, (250.0, 9000.0), 1.08, 0.55)),
            (-13.0, 0.1, cut("crystal_swell", 1.25, 0.05, 1.7, (1200.0, 9500.0), 1.1, 0.6)),
            *beside,
        ),
        1.8, -10.5, 0.8,
    )


def bow_hit(variant: int):
    """An arrow going into a body: a dry thud and a spark of light, never the same twice."""
    name, hit, pace = (("spell_light_11", 0.71, 1.15), ("spell_light_4", 0.43, 1.12), ("spell_light_7", 0.40, 1.2))[variant]

    return finished(
        mixed(
            0.9,
            (0.0, 0.0, cut(f"punch_heavy_{variant + 1}", 0.03, 0.015, 0.4, (70.0, 4500.0), 1.2, 0.09)),
            (-4.0, 0.0, cut("air_slash", 0.10, 0.015, 0.3, (700.0, 9000.0), 1.3 + 0.08 * variant, 0.07)),
            (-3.0, 0.0, cut(name, hit, 0.02, 0.85, (300.0, 8500.0), pace, 0.2)),
        ),
        1.7, -12.0,
    )


def bow_burst():
    """The great arrow through a body: the blow, the light breaking and its dust."""
    return finished(
        mixed(
            1.9,
            (0.0, 0.0, cut("punch_heavy_2", 0.03, 0.02, 0.6, (45.0, 4000.0), 0.85, 0.16)),
            (0.0, 0.0, cut("boom_low_short", 0.10, 0.06, 0.9, (30.0, 350.0), 0.95, 0.35)),
            (-1.0, 0.0, cut("spell_light_1", 0.63, 0.03, 1.8, (180.0, 9000.0), 1.0, 0.5)),
            (-5.0, 0.0, cut("wham_shatter", 0.03, 0.02, 0.8, (200.0, 8000.0), 1.0, 0.18)),
        ),
        1.9, -10.0, 0.8,
    )


def bow_call():
    """Light runs into his fists for 0.42 s, the bow opens out of them with a blow, and the new string is tried with a finger."""
    return finished(
        mixed(
            2.3,
            (-4.0, 0.0, cut("arcane_whoosh", 0.39, 0.38, 1.0, (120.0, 6000.0), 0.9, 0.3)),
            (-6.0, 0.1, cut("crystal_swell", 1.25, 0.32, 1.9, (500.0, 8500.0), 0.95, 0.6)),
            (0.0, 0.34, cut("spell_light_1", 0.63, 0.08, 1.8, (200.0, 9000.0), 1.04, 0.55)),
            (-3.0, 0.38, cut("boom_low_short", 0.10, 0.04, 0.9, (34.0, 380.0), 1.05, 0.28)),
            (-9.0, 0.41, cut("air_slash", 0.10, 0.015, 0.3, (700.0, 9000.0), 1.1, 0.09)),
            (-4.0, 0.62, string(0.01, 0.6, (80.0, 5000.0), 0.8, 0.16)),
        ),
        1.6, -12.0, 0.7,
    )


def bow_away():
    """It comes undone: the light cracks from the ends to the hand and runs off through the fingers."""
    return finished(
        mixed(
            1.7,
            (-6.0, 0.0, cut("wham_shatter", 0.03, 0.02, 0.8, (900.0, 9000.0), 1.35, 0.16)),
            (0.0, 0.0, cut("magic_whoosh", 0.25, 0.12, 1.0, (200.0, 7000.0), 0.8, 0.35)),
            (-4.0, 0.05, cut("spell_light_15", 0.33, 0.1, 1.3, (500.0, 8500.0), 0.85, 0.45)),
            (-9.0, 0.1, cut("crystal_swell", 1.25, 0.05, 1.4, (1200.0, 9500.0), 1.15, 0.5)),
        ),
        1.4, -15.0, 0.6,
    )


def bow_draw():
    """The string held: wood under strain far below a cloud of light."""
    return loop(
        4.0, -20.0,
        (0.0, cut("crystal_air", 2.0, 0.0, 5.6, (400.0, 5500.0), 1.1)),
        (-3.0, cut("wind_whirl_loop", 0.4, 0.0, 5.6, (60.0, 380.0), 0.7)),
        (-9.0, cut("tree_creak", 0.9, 0.0, 3.2, (150.0, 1800.0), 0.6)),
    )


def bow_level():
    """A level reached: a seal opens before the arrow, a bright turn of light with a knock in the wood."""
    return finished(
        mixed(
            1.4,
            (0.0, 0.0, cut("spell_light_7", 0.40, 0.08, 1.2, (220.0, 4200.0), 0.95, 0.35)),
            (-8.0, 0.0, cut("crystal_swell", 1.25, 0.1, 1.3, (700.0, 6000.0), 0.9, 0.5)),
            (0.0, 0.02, string(0.01, 0.4, (60.0, 1500.0), 0.6, 0.14)),
            (-5.0, 0.02, cut("boom_low_short", 0.10, 0.05, 0.6, (60.0, 400.0), 1.2, 0.14)),
        ),
        1.4, -15.0, 0.6,
    )


def bow_rain():
    """The seal opens in the sky: a chord of light that swells and hangs, thunder far under it, and the arrows whistle."""
    whistles = [(-9.0, 0.3 + 0.11 * index, cut("magic_whoosh", 0.25, 0.1, 0.5, (700.0, 9000.0), 1.35 + 0.06 * (index % 3), 0.14)) for index in range(12)]

    return finished(
        mixed(
            3.2,
            (0.0, 0.0, cut("spell_light_6", 0.82, 0.25, 2.9, (120.0, 8500.0), 0.95, 1.0)),
            (-2.0, 0.0, cut("boom_low_long", 0.12, 0.08, 2.0, (28.0, 300.0), 0.9, 0.7)),
            (-7.0, 0.1, cut("crystal_swell", 1.25, 0.2, 2.8, (900.0, 9500.0), 0.92, 1.2)),
            (-6.0, 0.25, cut("wind_gust_tail", 0.6, 0.1, 2.4, (300.0, 7000.0), 1.1, 0.9)),
            *whistles,
        ),
        1.7, -11.5, 1.2,
    )


# name: how it is made, its spread of pitch and of volume (dB) when played
SOUNDS = {"bow_loose": (bow_loose, 1.06, 1.0), "bow_hit": (bow_hit, 1.1, 1.5)}
SINGLES = (bow_great_loose, bow_burst, bow_call, bow_away, bow_draw, bow_level, bow_rain)


def main() -> None:
    output_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    output_dir.mkdir(parents=True, exist_ok=True)

    for name, (make, pitch_spread, volume_spread) in SOUNDS.items():
        for variant in range(VARIANTS):
            write_wav(output_dir / f"{name}_{variant + 1}.wav", make(variant))

        write_randomizer(output_dir / f"{name}.tres", name, VARIANTS, pitch_spread, volume_spread)

    for make_one in SINGLES:
        write_wav(output_dir / f"{make_one.__name__}.wav", make_one())


if __name__ == "__main__":
    main()
