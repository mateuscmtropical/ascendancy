#!/usr/bin/env python3
"""Mixes the sounds of the starter spells (Star Darts, Gust, Frost Spikes, Volt Snap) into art/audio.

The first version was made of nothing but noise and bells and the owner found it horrible (27/12), all but the
fireball, whose sounds are real recordings in layers. So these are too: every layer is a CC0 recording of
art/audio/src (sources in CREDITS.md), cut on its own hit so that all the hits fall together, filtered to its place,
levelled by loudness and glued by a soft saturation. A sound is, from front to back, the snap of the contact, the body
in the low middle, the matter of the spell (crystal, air, ice, sparks) and its tail. Nothing here is synthesised.

Requires numpy. python3 tools_src/compose_starter_spells.py [OUTPUT_DIR]
"""

import sys
from pathlib import Path

import numpy as np

from compose_sounds import (
    OUTPUT_DIR,
    RATE,
    fade_edges,
    filtered,
    looped,
    placed,
    recording,
    saturated,
    write_randomizer,
    write_wav,
)

VARIANTS = 3
LOUD_SECONDS = 0.06
SEED = 2712


def gain(decibels: float) -> float:
    return 10.0 ** (decibels / 20.0)


def loudest(sound: np.ndarray) -> float:
    """The loudness of the strongest LOUD_SECONDS of a sound."""
    window = np.ones(int(LOUD_SECONDS * RATE)) / int(LOUD_SECONDS * RATE)

    return float(np.sqrt(np.convolve(sound**2, window, "same").max())) + 1e-9


def cut(name: str, hit: float, before: float, seconds: float, band=(30.0, 16000.0), pace: float = 1.0, fall: float = 0.0) -> np.ndarray:
    """A recording from `before` seconds ahead of its hit (both in its own time), filtered, at one loudness and fading
    away in seconds; fall: a faster death, the time constant (s) counted from the hit."""
    start = max(hit - before, 0.0)
    sound = filtered(recording(name, start, pace)[: int(seconds * RATE)], *band)

    if fall > 0.0:
        time = np.arange(len(sound)) / RATE - (hit - start) / pace
        sound = sound * np.exp(-np.maximum(time, 0.0) / fall)

    return fade_edges(sound / loudest(sound), 0.002, min(0.25, len(sound) / RATE * 0.45))


def mixed(seconds: float, *layers) -> np.ndarray:
    """Layers of (decibels, second it enters, sound)."""
    length = int(seconds * RATE)

    return sum(gain(decibels) * placed(sound, length, int(at * RATE)) for decibels, at, sound in layers)


def finished(mix: np.ndarray, drive: float, loudness: float, release: float = 0.45) -> np.ndarray:
    """The mix glued by a soft saturation, its strongest moment at that loudness (dB) and fading to nothing in release
    seconds. The loudness is what is set, not the peak: variants of one sound have to weigh the same."""
    glued = saturated(mix, drive)
    glued *= gain(loudness) / loudest(glued)

    return fade_edges(np.tanh(glued * 1.05) if np.abs(glued).max() > 0.95 else glued, 0.0008, release)


# ---------------------------------------------------------------------------------------------- Star Darts


def star_dart_throw(variant: int) -> np.ndarray:
    """A flick of the hand and light tearing the air: quick, light, never the same twice."""
    body = (
        cut("magic_whoosh", 0.25, 0.08, 0.85, (160.0, 8500.0), 1.0, 0.3),
        cut("arcane_whoosh", 0.39, 0.09, 0.85, (160.0, 8500.0), 1.2, 0.28),
        cut("magic_whoosh", 0.25, 0.08, 0.9, (140.0, 7000.0), 0.88, 0.3),
    )[variant]
    shine = (("spell_light_15", 0.33), ("spell_light_4", 0.43), ("crystal_swell", 1.25))[variant]

    return finished(
        mixed(
            1.0,
            (0.0, 0.0, body),
            (-6.0, 0.0, cut("whoosh_punch", 0.20, 0.08, 0.45, (150.0, 6000.0), 1.15, 0.14)),
            (-10.0, 0.04, cut(*shine, 0.04, 0.9, (700.0, 9000.0), 1.05, 0.25)),
        ),
        1.4, -14.5,
    )


def star_dart_hit(variant: int) -> np.ndarray:
    """A small flowering of light on a body, with a soft knock under it so that it lands; round, for three come at a
    time."""
    name, hit, pace = (("spell_light_4", 0.43, 1.0), ("spell_light_1", 0.63, 1.12), ("spell_light_11", 0.71, 0.92))[variant]

    return finished(
        mixed(
            1.0,
            (0.0, 0.0, cut(name, hit, 0.03, 0.95, (180.0, 7500.0), pace, 0.24)),
            (-2.0, 0.0, cut(f"punch_heavy_{variant + 1}", 0.03, 0.02, 0.4, (55.0, 2600.0), 1.1, 0.1)),
            (-14.0, 0.02, cut("crystal_swell", 1.25, 0.03, 0.9, (1200.0, 9000.0), 1.0 + 0.06 * variant, 0.25)),
        ),
        1.6, -12.5,
    )


def star_storm() -> np.ndarray:
    """The crown of darts: the whole body behind it, a swell of light and the darts leaving one by one."""
    darts = [(-9.0 - 0.6 * index, 0.06 + 0.045 * index, cut("magic_whoosh", 0.25, 0.05, 0.4, (300.0, 8000.0), 1.0 + 0.06 * index, 0.12)) for index in range(6)]

    return finished(
        mixed(
            2.1,
            (0.0, 0.0, cut("spell_light_1", 0.63, 0.16, 2.0, (120.0, 9000.0), 1.0, 0.6)),
            (-2.0, 0.0, cut("arcane_whoosh", 0.39, 0.16, 1.2, (70.0, 8000.0), 0.95, 0.45)),
            (-3.0, 0.1, cut("boom_low_short", 0.10, 0.06, 0.9, (30.0, 350.0), 0.95, 0.3)),
            (-14.0, 0.3, cut("crystal_swell", 1.25, 0.1, 1.8, (1000.0, 9000.0), 1.0, 0.7)),
            *darts,
        ),
        1.7, -11.5, 0.8,
    )


def star_burst() -> np.ndarray:
    """The comet landing: a blow in the chest, a wide flowering of light, and its dust that hangs and goes out."""
    return finished(
        mixed(
            3.0,
            (0.0, 0.0, cut("spell_light_1", 0.63, 0.04, 2.6, (100.0, 8500.0), 0.92, 0.9)),
            (-1.0, 0.0, cut("spell_light_6", 0.82, 0.04, 2.4, (120.0, 8000.0), 0.95, 0.9)),
            (-4.0, 0.0, cut("wham_shatter", 0.03, 0.02, 1.0, (60.0, 7000.0), 0.85, 0.25)),
            (0.0, 0.0, cut("boom_low_long", 0.12, 0.08, 1.9, (28.0, 400.0), 1.0, 0.6)),
            (-13.0, 0.3, cut("crystal_swell", 1.25, 0.1, 2.6, (900.0, 9000.0), 0.95, 1.2)),
        ),
        2.0, -9.5, 1.1,
    )


def star_charge() -> np.ndarray:
    """Held in the hand: a cloud of crystal that hangs, warm underneath."""
    return loop(
        4.0, -20.0,
        (0.0, cut("crystal_air", 2.5, 0.0, 5.6, (300.0, 4200.0), 0.95)),
        (-4.0, cut("wind_whirl_loop", 0.2, 0.0, 5.6, (70.0, 450.0), 0.8)),
    )


def star_level() -> np.ndarray:
    """A level reached: a breath of crystal that opens, locked by a soft knock in the palm."""
    return finished(
        mixed(
            1.5,
            (-1.0, 0.0, cut("crystal_swell", 1.25, 0.12, 1.4, (700.0, 9000.0), 1.06, 0.6)),
            (-3.0, 0.0, cut("spell_light_7", 0.36, 0.12, 1.3, (200.0, 6000.0), 1.1, 0.4)),
            (-4.0, 0.1, cut("boom_low_short", 0.10, 0.05, 0.6, (50.0, 400.0), 1.15, 0.16)),
        ),
        1.4, -15.0, 0.6,
    )


# ---------------------------------------------------------------------------------------------------- Gust


def gust(variant: int) -> np.ndarray:
    """A slap of air from the open palm: the wall hits at once and the wind runs away behind it."""
    name, hit = (("spell_wind_5", 0.29), ("spell_wind_3", 0.43), ("spell_wind_1", 0.56))[variant]

    return finished(
        mixed(
            1.8,
            (0.0, 0.0, cut(name, hit, 0.05, 1.6, (45.0, 7500.0), 1.05, 0.5)),
            (-4.0, 0.0, cut("air_slash", 0.10, 0.05, 0.55, (250.0, 7000.0), 1.0 + 0.08 * variant, 0.2)),
            (-7.0, 0.1, cut("wind_gust_tail", 0.95 + 0.15 * variant, 0.05, 1.6, (200.0, 7000.0), 1.0, 0.6)),
        ),
        1.5, -11.5, 0.8,
    )


def gust_hit(variant: int) -> np.ndarray:
    """The wall of air bursting on a body: a puff with weight that goes on past it."""
    name, hit = (("spell_wind_5", 0.29), ("spell_wind_1", 0.56), ("spell_wind_3", 0.43))[variant]

    return finished(
        mixed(
            1.25,
            (0.0, 0.0, cut(name, hit, 0.02, 1.2, (90.0, 6500.0), 1.12, 0.3)),
            (-4.0, 0.0, cut(f"punch_heavy_{variant + 1}", 0.03, 0.02, 0.45, (50.0, 3500.0), 0.95, 0.12)),
            (-6.0, 0.0, cut("air_slash", 0.10, 0.03, 0.5, (500.0, 8000.0), 1.1 + 0.08 * variant, 0.15)),
        ),
        1.7, -11.5, 0.5,
    )


def gust_burst() -> np.ndarray:
    """All the air round the hero going out at once: it is sucked in for an instant, breaks, and the gale runs off."""
    return finished(
        mixed(
            3.2,
            (0.0, 0.0, cut("spell_wind_2", 0.94, 0.14, 2.9, (40.0, 8000.0), 1.0, 0.9)),
            (-2.0, 0.04, cut("spell_wind_3", 0.43, 0.1, 1.9, (450.0, 8000.0), 0.95, 0.5)),
            (-2.0, 0.08, cut("boom_low_short", 0.10, 0.06, 0.9, (30.0, 220.0), 0.95, 0.35)),
            (-4.0, 0.12, cut("wind_vortex", 0.96, 0.05, 2.3, (400.0, 8000.0), 0.95, 1.1)),
            (-8.0, 0.5, cut("wind_gust_tail", 0.6, 0.1, 2.6, (200.0, 6000.0), 0.95, 1.2)),
        ),
        1.8, -9.5, 1.2,
    )


def gust_charge() -> np.ndarray:
    """Held: the wind wheeling round the body."""
    return loop(
        4.0, -20.0,
        (0.0, cut("wind_whirl_loop", 0.0, 0.0, 5.6, (100.0, 5000.0), 1.05)),
        (-7.0, cut("wind_gust_tail", 0.6, 0.0, 3.0, (300.0, 5000.0), 0.9)),
    )


def gust_level() -> np.ndarray:
    """A level reached: the wind is sucked in and closes round him with a thump."""
    return finished(
        mixed(
            1.4,
            (0.0, 0.0, cut("air_suck", 0.55, 0.17, 0.7, (90.0, 5500.0), 1.05, 0.2)),
            (-1.0, 0.1, cut("wind_vortex", 0.96, 0.15, 1.2, (250.0, 6500.0), 1.12, 0.35)),
            (-2.0, 0.12, cut("boom_low_short", 0.10, 0.05, 0.6, (45.0, 350.0), 1.05, 0.18)),
            (-6.0, 0.12, cut("whoosh_punch", 0.20, 0.05, 0.4, (150.0, 5000.0), 1.15, 0.12)),
        ),
        1.5, -15.0, 0.6,
    )


# -------------------------------------------------------------------------------------------- Frost Spikes


def frost_rise(variant: int) -> np.ndarray:
    """Teeth of ice breaking out of the ground one after the other: the earth tears at once, then crack over crack."""
    cracks = ("ice_impact_break", 0.06), ("ice_break_4", 0.29), ("ice_piece_drop", 0.23), ("ice_break_1", 0.01), ("ice_break_3", 0.08), ("cold_snap", 0.05)
    line = []

    for index in range(6):
        name, hit = cracks[(index + 2 * variant) % len(cracks)]
        line.append((-4.0 + 0.5 * index, 0.045 * index, cut(name, hit, 0.01, 0.5, (160.0, 8000.0), 0.76 + 0.04 * index, 0.12)))

    return finished(
        mixed(
            1.6,
            (-1.0, 0.0, cut("spell_earth_3", 0.50, 0.05, 0.9, (45.0, 2500.0), 1.05, 0.28)),
            (0.0, 0.08, cut(("spell_ice_2", "spell_ice_4", "spell_ice_5")[variant], (0.54, 0.50, 0.28)[variant], 0.05, 1.4, (70.0, 8500.0), 0.95, 0.4)),
            (-7.0, 0.15, cut("ice_freezing", 1.01, 0.2, 1.2, (300.0, 7000.0), 0.9, 0.35)),
            *line,
        ),
        1.7, -11.5, 0.6,
    )


def frost_hit(variant: int) -> np.ndarray:
    """Ice going through someone: a hard thick crack with weight, and blocks and not glass falling."""
    name, hit = (("spell_ice_5", 0.28), ("spell_ice_2", 0.54), ("spell_ice_1", 0.65))[variant]

    return finished(
        mixed(
            1.2,
            (0.0, 0.0, cut(name, hit, 0.03, 1.15, (80.0, 7500.0), 0.95, 0.3)),
            (-2.0, 0.0, cut(f"punch_heavy_{variant + 1}", 0.03, 0.02, 0.45, (50.0, 3000.0), 0.98, 0.12)),
            (-4.0, 0.0, cut(("ice_impact_break", "ice_block_hit", "ice_break_4")[variant], (0.06, 0.04, 0.29)[variant], 0.01, 0.8, (300.0, 7000.0), 0.84, 0.16)),
        ),
        1.9, -11.0, 0.5,
    )


def frost_break(variant: int) -> np.ndarray:
    """A tooth giving way: thick ice cracks and its pieces settle. Low and dull: glass was what it sounded like."""
    first = (("ice_break_3", 0.08), ("ice_impact_break", 0.06), ("ice_break_4", 0.29))[variant]
    second = (("cold_snap", 0.05), ("cold_snap", 0.05), ("ice_piece_hit", 0.05))[variant]

    return finished(
        mixed(
            1.2,
            ((0.0, -3.0, 0.0)[variant], 0.0, cut(*first, 0.02, 1.1, (140.0, 5500.0), 0.78, (0.3, 0.12, 0.25)[variant])),
            (-4.0, 0.02, cut(*second, 0.02, 1.0, (140.0, 5500.0), 0.8 - 0.06 * (variant == 1), 0.3)),
            (-5.0, 0.0, cut("ice_block_hit", 0.04, 0.02, 0.6, (60.0, 1200.0), 0.75, 0.14)),
        ),
        1.4, -16.5, 0.5,
    )


def frost_slam() -> np.ndarray:
    """The whole body into the ground: the earth gives, a block of ice bursts out and the cold rolls away."""
    return finished(
        mixed(
            3.0,
            (0.0, 0.0, cut("spell_ice_2", 0.54, 0.06, 2.4, (60.0, 9000.0), 0.92, 1.0)),
            (-2.0, 0.03, cut("ice_block_hit", 0.04, 0.03, 0.95, (90.0, 8000.0), 0.88, 0.3)),
            (-1.0, 0.0, cut("spell_earth_1", 0.53, 0.06, 1.9, (40.0, 3000.0), 1.0, 0.55)),
            (-1.0, 0.02, cut("boom_low_short", 0.10, 0.06, 0.95, (30.0, 260.0), 0.95, 0.35)),
            (-8.0, 0.35, cut("ice_freezing", 1.01, 0.3, 1.8, (300.0, 7000.0), 0.85, 0.7)),
        ),
        2.0, -9.5, 1.1,
    )


def frost_charge() -> np.ndarray:
    """Held: polar wind, and now and then the ice in the hand thickens with a creak. The wind is what is heard; the
    creaks are few and far apart, for a regular one sounds like steps on gravel."""
    creaks = np.zeros(int(5.6 * RATE))

    for at, level, name, hit, pace in (
        (0.7, -2.0, "ice_break_4", 0.05, 0.62),
        (2.05, -6.0, "ice_crack_short", 0.07, 0.55),
        (3.35, 0.0, "ice_impact_break", 0.06, 0.58),
    ):
        creaks += gain(level) * placed(cut(name, hit, 0.01, 0.6, (180.0, 3000.0), pace, 0.12), len(creaks), int(at * RATE))

    return loop(
        4.0, -20.0,
        (0.0, cut("wind_storm", 0.5, 0.0, 5.6, (120.0, 900.0), 0.84)),
        (-2.0, cut("wind_plain", 0.5, 0.0, 5.6, (80.0, 550.0), 0.8)),
        (-9.0, woven(cut("ice_freezing", 0.45, 0.0, 2.6, (250.0, 3200.0), 0.62), 5.6)),
        (-7.0, creaks / loudest(creaks)),
        (-15.0, cut("crystal_air", 5.0, 0.0, 5.6, (400.0, 4000.0), 0.8)),
    )


def frost_level() -> np.ndarray:
    """A level reached: the ice in the hand locks with one thick crack."""
    return finished(
        mixed(
            1.3,
            (-4.0, 0.0, cut("spell_ice_4", 0.50, 0.2, 1.2, (120.0, 7000.0), 1.05, 0.35)),
            (-5.0, 0.0, cut("wind_vortex", 0.96, 0.15, 0.9, (300.0, 6000.0), 1.15, 0.25)),
            (-5.0, 0.15, cut("ice_break_1", 0.01, 0.01, 0.6, (150.0, 5500.0), 0.8, 0.12)),
            (-3.0, 0.13, cut("boom_low_short", 0.10, 0.05, 0.6, (50.0, 400.0), 1.12, 0.16)),
            (-8.0, 0.12, cut("crystal_swell", 1.25, 0.1, 1.1, (600.0, 7000.0), 0.84, 0.5)),
        ),
        1.6, -14.5, 0.6,
    )


# ----------------------------------------------------------------------------------------------- Volt Snap


def volt_snap(variant: int) -> np.ndarray:
    """The whip of the arm: the first crack of a real thunder, a different one each time, thin enough to leave the low
    end to the hit that sounds with it."""
    name, hit, pace = (("thunder_whip", 0.16, 1.12), ("thunder_crash_close", 0.41, 1.2), ("thunder_crack_close", 0.57, 1.2))[variant]
    tear = (("spell_lightning_3", 0.66), ("spell_lightning_1", 0.50), ("spell_lightning_4", 1.11))[variant]

    return finished(
        mixed(
            1.0,
            (0.0, 0.0, cut(name, hit, 0.02, 0.95, (260.0, 9000.0), pace, 0.13)),
            (-2.0, 0.0, cut("thunder_whip", 0.16, 0.01, 0.6, (500.0, 9000.0), 1.25 + 0.1 * variant, 0.08)),
            (-5.0, 0.0, cut(*tear, 0.02, 0.9, (240.0, 7000.0), 1.12, 0.22)),
            (-13.0, 0.03, cut("welding_sparks", 0.79 + 0.6 * variant, 0.02, 0.8, (1200.0, 8000.0), 1.05, 0.2)),
        ),
        1.7, -12.5,
    )


def volt_hit(variant: int) -> np.ndarray:
    """The discharge entering a body: a blow with weight and a short thunder; few sparks, late."""
    name, hit = (("spell_lightning_1", 0.50), ("spell_lightning_3", 0.66), ("spell_lightning_2", 0.49))[variant]

    return finished(
        mixed(
            1.6,
            (0.0, 0.0, cut(name, hit, 0.03, 1.5, (45.0, 5000.0), 1.04, 0.42)),
            (-2.0, 0.0, cut(f"punch_heavy_{variant + 1}", 0.03, 0.02, 0.5, (45.0, 2500.0), 1.0, 0.13)),
            (-5.0, 0.0, cut("thunder_whip", 0.16, 0.01, 0.7, (300.0, 6000.0), 1.0, 0.12)),
            (-13.0, 0.05, cut("welding_sparks", 1.5 + 0.5 * variant, 0.02, 0.9, (1200.0, 8000.0), 1.1, 0.25)),
        ),
        1.8, -10.5, 0.7,
    )


def volt_fork() -> np.ndarray:
    """The leap to the next one: the thin end of a thunder crack and a small knock."""
    return finished(
        mixed(
            0.95,
            (0.0, 0.0, cut("thunder_whip", 0.16, 0.01, 0.9, (300.0, 9000.0), 1.32, 0.12)),
            (-4.0, 0.0, cut("spell_lightning_1", 0.50, 0.02, 0.85, (180.0, 6000.0), 1.3, 0.22)),
            (-7.0, 0.0, cut("punch_heavy_3", 0.03, 0.02, 0.35, (70.0, 2500.0), 1.25, 0.08)),
            (-12.0, 0.03, cut("welding_sparks", 1.55, 0.02, 0.8, (1200.0, 8500.0), 1.15, 0.22)),
        ),
        1.6, -13.0,
    )


def volt_strike() -> np.ndarray:
    """A bolt from above on the point of the hit: it splits, the ground takes it and it rolls off."""
    return finished(
        mixed(
            2.9,
            (0.0, 0.0, cut("thunder_whip", 0.16, 0.02, 2.4, (45.0, 9000.0), 1.0, 0.45)),
            (-2.0, 0.0, cut("spell_lightning_2", 0.49, 0.04, 2.4, (55.0, 8000.0), 0.95, 0.7)),
            (-3.0, 0.0, cut("boom_low_long", 0.12, 0.08, 1.9, (28.0, 250.0), 0.95, 0.6)),
            (-5.0, 0.0, cut("spell_earth_4", 0.30, 0.04, 1.2, (60.0, 3500.0), 0.9, 0.35)),
            (-6.0, 0.15, cut("thunder_roll_far", 0.6, 0.1, 2.7, (40.0, 2500.0), 1.0, 1.2)),
            (-15.0, 0.1, cut("welding_sparks", 0.79, 0.05, 1.8, (1200.0, 8000.0), 1.0, 0.7)),
        ),
        2.0, -9.0, 1.1,
    )


def volt_thunder() -> np.ndarray:
    """The thunderbolt of the last level: the sky splits right there and rolls away over the ground."""
    mix = mixed(
        4.2,
        (0.0, 0.0, cut("thunder_crash_close", 0.41, 0.06, 4.1, (35.0, 9500.0), 1.0, 1.4)),
        (0.0, 0.0, cut("thunder_whip", 0.16, 0.02, 3.0, (60.0, 9500.0), 0.92, 0.5)),
        (-2.0, 0.0, cut("spell_lightning_2", 0.49, 0.04, 2.6, (60.0, 9000.0), 0.85, 0.9)),
        (-1.0, 0.02, cut("boom_low_long", 0.12, 0.08, 1.9, (28.0, 220.0), 0.95, 0.7)),
        (-13.0, 0.15, cut("welding_sparks", 0.79, 0.05, 2.0, (1200.0, 8000.0), 1.0, 0.8)),
    )
    # The rain of the recording is under the roll: the highs close as it goes.
    share = np.clip((np.arange(len(mix)) / RATE - 1.4) / 0.8, 0.0, 1.0)

    return finished(mix * (1.0 - share) + filtered(mix, 30.0, 2600.0) * share, 2.6, -8.0, 1.5)


def volt_charge() -> np.ndarray:
    """Held: the low breath of a storm close by, with arcs that spit here and there over it."""
    generator = np.random.default_rng(SEED + 1)
    spits = np.zeros(int(5.6 * RATE))

    # Arcs of the recording cut at random, never on a beat and softened: hard ones sounded like firecrackers.
    for index in range(17):
        piece = cut("electric_arcs", generator.uniform(0.3, 9.0), 0.0, generator.uniform(0.12, 0.4), (250.0, 4200.0), generator.uniform(0.7, 0.95), 0.12)
        spits += gain(generator.uniform(-9.0, 0.0)) * placed(piece, len(spits), int((0.05 + 0.32 * index + generator.uniform(0.0, 0.18)) * RATE))

    return loop(
        4.0, -19.0,
        (0.0, cut("wind_plain", 1.0, 0.0, 5.6, (45.0, 320.0), 0.8)),
        (-3.0, woven(cut("thunder_roll_far", 1.7, 0.0, 4.2, (40.0, 220.0), 0.62), 5.6)),
        (-4.0, cut("electric_arcs", 1.0, 0.0, 5.6, (250.0, 4800.0), 0.9)),
        (-7.0, np.tanh(1.5 * spits / loudest(spits))),
    )


def volt_level() -> np.ndarray:
    """A level reached: it climbs and shuts with a short crack and a thump."""
    return finished(
        mixed(
            1.4,
            (-5.0, 0.0, cut("spell_lightning_4", 1.11, 0.2, 1.2, (120.0, 6000.0), 1.1, 0.25)),
            (-1.0, 0.16, cut("spell_lightning_1", 0.50, 0.02, 1.0, (120.0, 6500.0), 1.15, 0.28)),
            (-4.0, 0.16, cut("thunder_whip", 0.16, 0.01, 0.6, (350.0, 7000.0), 1.2, 0.08)),
            (-3.0, 0.14, cut("boom_low_short", 0.10, 0.05, 0.6, (50.0, 400.0), 1.1, 0.18)),
        ),
        1.6, -14.5, 0.6,
    )


def woven(sound: np.ndarray, seconds: float) -> np.ndarray:
    """A short stretch laid over itself again and again, half a length apart, into one with no seams."""
    whole = np.zeros(int(seconds * RATE))
    half = len(sound) // 2
    swell = sound * np.hanning(len(sound))

    for start in range(-half, len(whole), half):
        first = max(-start, 0)
        piece = swell[first : first + len(whole) - max(start, 0)]
        whole[max(start, 0) : max(start, 0) + len(piece)] += piece

    return whole / loudest(whole)


def loop(seconds: float, loudness: float, *layers) -> np.ndarray:
    """Layers of (decibels, sound) as one seamless loop whose mean is at that loudness (dB)."""
    length = int(seconds * RATE)
    fade = int(0.9 * RATE)
    whole = np.zeros(length + fade)

    for decibels, sound in layers:
        whole += gain(decibels) * placed(np.resize(sound, length + fade), length + fade, 0)

    body = looped(whole, length, fade)

    return np.tanh(body * gain(loudness) / np.sqrt(np.mean(body**2)))


# name: how it is made, its spread of pitch and of volume (dB) when played
SOUNDS = {
    "star_dart_throw": (star_dart_throw, 1.08, 1.5),
    "star_dart_hit": (star_dart_hit, 1.1, 1.5),
    "gust": (gust, 1.06, 1.0),
    "gust_hit": (gust_hit, 1.08, 1.5),
    "frost_rise": (frost_rise, 1.05, 1.0),
    "frost_hit": (frost_hit, 1.08, 1.5),
    "frost_break": (frost_break, 1.1, 2.0),
    "volt_snap": (volt_snap, 1.06, 1.0),
    "volt_hit": (volt_hit, 1.06, 1.0),
}
SINGLES = {
    make.__name__: make
    for make in (
        star_storm, star_burst, star_charge, star_level,
        gust_burst, gust_charge, gust_level,
        frost_slam, frost_charge, frost_level,
        volt_fork, volt_strike, volt_thunder, volt_charge, volt_level,
    )
}


def main() -> None:
    output_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    output_dir.mkdir(parents=True, exist_ok=True)

    for name, (make, pitch_spread, volume_spread) in SOUNDS.items():
        for variant in range(VARIANTS):
            write_wav(output_dir / f"{name}_{variant + 1}.wav", make(variant))

        write_randomizer(output_dir / f"{name}.tres", name, VARIANTS, pitch_spread, volume_spread)

    for name, make_one in SINGLES.items():
        write_wav(output_dir / f"{name}.wav", make_one())


if __name__ == "__main__":
    main()
