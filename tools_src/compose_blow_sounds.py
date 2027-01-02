"""Sounds of a blow that meets something (features/combat/blow_sounds.gd): the blade in flesh, in the jelly of a slime
and on steel, the heavy blow, the fist, the killing blow, the air cut by a light and by a heavy blade, the shield that
holds, the one that gives way, the perfect guard, the roll out of the last instant and the glint of a heavy blow about to
come. Writes the wavs and an AudioStreamRandomizer .tres per set into art/audio/blows.

A contact is four things at the same instant: the snick of the edge (a click of high noise), the matter it goes into (a
CC0 recording already in art/audio/src, credited in CREDITS.md), the weight behind it (a low sine that drops) and, on
steel, the ring of the bar (its inharmonic notes). The first 5 ms carry the snick: a contact that swells reads as late.

Usage: python tools_src/compose_blow_sounds.py [output_dir]   (default art/audio/blows)
"""

import sys
from pathlib import Path

import numpy as np

from compose_knight_sounds import attacked
from compose_sounds import OUTPUT_DIR as AUDIO_DIR
from compose_sounds import RATE, burst, decay, fade_edges, filtered, normalized, outdoor_reverb, placed, recording, saturated, sweep, timeline, write_wav

OUTPUT_DIR = AUDIO_DIR / "blows"
# the notes of a free steel bar over its lowest one
BAR_NOTES = (1.0, 2.756, 5.404, 8.933)
# set: (peak, drive, reverb share, variants); a variant: (seconds, layers); a layer: (kind, gain, delay s, *arguments)
#   rec: recording, start s, seconds taken, pace, lowest and highest Hz
#   weight: Hz it falls to, seconds it lasts        snick: lowest and highest Hz, seconds it lasts
#   ring: lowest note Hz, seconds it lasts          air: seconds, instant it is fastest s, how long the rush lasts s, lowest and highest Hz
SETS = {
    "cut_flesh": (0.72, 1.6, 0.05, [
        (0.30, [("snick", 1.17, 0.0, 2500, 9000, 0.018), ("rec", 0.9, 0.004, "creature80_spit_03", 0, 0.16, 0.80, 300, 6500), ("weight", 0.40, 0.0, 78, 0.050), ("rec", 0.35, 0.0, "rpg_item_misc_03", 0, 0.08, 1.2, 2500, 12000)]),
        (0.30, [("snick", 1.30, 0.0, 3000, 10000, 0.014), ("rec", 0.8, 0.006, "creature80_spit_01", 0.04, 0.17, 0.72, 400, 6000), ("weight", 0.40, 0.0, 86, 0.045), ("rec", 0.4, 0.0, "rock_breaking", 0, 0.05, 1.5, 700, 7000)]),
        (0.32, [("snick", 1.04, 0.0, 2200, 8000, 0.022), ("rec", 0.8, 0.003, "creature80_spit_03", 0, 0.18, 0.62, 250, 5500), ("weight", 0.42, 0.0, 72, 0.055), ("rec", 0.3, 0.0, "rpg_metal_02", 0.3, 0.06, 1.3, 2500, 12000)]),
        (0.28, [("snick", 1.30, 0.0, 2800, 9500, 0.016), ("rec", 0.7, 0.005, "creature80_spit_02", 0.18, 0.14, 0.9, 500, 6500), ("weight", 0.38, 0.0, 92, 0.042), ("rec", 0.35, 0.0, "rock_falling", 0.2, 0.05, 1.3, 600, 6000)]),
        (0.31, [("snick", 1.17, 0.0, 2600, 9000, 0.020), ("rec", 0.85, 0.004, "creature80_spit_01", 0.04, 0.2, 0.6, 300, 5000), ("weight", 0.40, 0.0, 82, 0.050), ("rec", 0.3, 0.0, "rpg_item_coins_03", 0, 0.04, 0.8, 1500, 9000)]),
    ]),
    "cut_heavy": (0.86, 2.0, 0.08, [
        (0.52, [("snick", 1.17, 0.0, 1800, 8000, 0.029), ("rec", 0.9, 0.005, "creature80_spit_01", 0.04, 0.3, 0.45, 180, 5000), ("weight", 0.60, 0.0, 52, 0.110), ("rec", 0.7, 0.0, "rock_breaking", 0, 0.12, 0.8, 150, 6000), ("rec", 0.20, 0.0, "cannon_blast", 0, 0.25, 1.4, 35, 500)]),
        (0.55, [("snick", 1.30, 0.0, 2000, 9000, 0.025), ("rec", 0.8, 0.004, "creature80_spit_03", 0, 0.3, 0.42, 150, 4500), ("weight", 0.60, 0.0, 47, 0.120), ("rec", 0.7, 0.004, "tree_fall", 0.04, 0.16, 1.1, 100, 6000), ("rec", 0.18, 0.0, "cannon_blast", 0.18, 0.25, 1.5, 35, 500)]),
        (0.5, [("snick", 1.17, 0.0, 1600, 7500, 0.032), ("rec", 0.8, 0.006, "creature80_spit_02", 0.16, 0.26, 0.55, 220, 5500), ("weight", 0.60, 0.0, 56, 0.100), ("rec", 0.75, 0.0, "rock_falling", 0.2, 0.14, 0.75, 120, 6000), ("rec", 0.20, 0.0, "cannon_blast", 0, 0.22, 1.7, 40, 600)]),
        (0.54, [("snick", 1.30, 0.0, 2200, 8500, 0.023), ("rec", 0.85, 0.005, "creature80_spit_01", 0.04, 0.32, 0.38, 160, 4200), ("weight", 0.60, 0.0, 50, 0.115), ("rec", 0.65, 0.0, "rock_breaking", 0.2, 0.14, 0.62, 120, 5500), ("rec", 0.4, 0.002, "rpg_metal_02", 0.3, 0.12, 0.7, 900, 9000)]),
    ]),
    # wet, no edge: the slap of the jelly and the bubble that closes behind the blade
    "cut_jelly": (0.7, 1.4, 0.05, [
        (0.36, [("rec", 1.0, 0.0, "creature80_spit_03", 0, 0.2, 0.55, 150, 5000), ("rec", 0.6, 0.05, "creature80_burble_01", 0.13, 0.25, 0.8, 200, 3500), ("weight", 0.48, 0.0, 95, 0.050), ("snick", 0.35, 0.0, 1500, 6000, 0.012)]),
        (0.34, [("rec", 1.0, 0.0, "creature80_spit_01", 0.04, 0.2, 0.52, 200, 4500), ("rec", 0.6, 0.04, "creature80_burble_02", 0.06, 0.25, 0.75, 200, 3500), ("weight", 0.48, 0.0, 110, 0.045), ("snick", 0.35, 0.0, 1800, 7000, 0.010)]),
        (0.38, [("rec", 1.0, 0.0, "creature80_spit_02", 0.17, 0.22, 0.5, 180, 4800), ("rec", 0.55, 0.06, "creature80_burble_01", 0.18, 0.25, 0.65, 180, 3000), ("weight", 0.51, 0.0, 88, 0.055), ("snick", 0.3, 0.0, 1400, 6000, 0.014)]),
        (0.33, [("rec", 1.0, 0.0, "creature80_spit_03", 0, 0.16, 0.7, 200, 5500), ("rec", 0.6, 0.04, "creature80_burble_02", 0.1, 0.2, 0.95, 250, 4000), ("weight", 0.48, 0.0, 102, 0.048), ("snick", 0.3, 0.0, 1700, 7000, 0.011)]),
    ]),
    "cut_steel": (0.74, 1.5, 0.08, [
        (0.5, [("snick", 1.0, 0.0, 3000, 12000, 0.006), ("rec", 0.9, 0.0, "rpg_metal_03", 0.12, 0.2, 0.9, 700, 13000), ("ring", 0.45, 0.0, 1180, 0.09), ("weight", 0.30, 0.0, 120, 0.040)]),
        (0.45, [("snick", 1.0, 0.0, 2500, 11000, 0.007), ("rec", 0.9, 0.0, "rpg_metal_02", 0.3, 0.2, 0.75, 500, 11000), ("ring", 0.4, 0.0, 980, 0.07), ("weight", 0.33, 0.0, 105, 0.045)]),
        (0.52, [("snick", 1.0, 0.0, 3500, 13000, 0.006), ("rec", 0.8, 0.0, "rpg_item_coins_02", 0, 0.12, 0.6, 500, 10000), ("rec", 0.5, 0.01, "rpg_chain_03", 0.02, 0.25, 0.8, 1000, 12000), ("ring", 0.45, 0.0, 1370, 0.08), ("weight", 0.30, 0.0, 130, 0.038)]),
        (0.46, [("snick", 1.0, 0.0, 2800, 12000, 0.007), ("rec", 0.9, 0.0, "rpg_item_misc_03", 0, 0.2, 0.55, 400, 11000), ("ring", 0.4, 0.0, 1090, 0.10), ("weight", 0.30, 0.0, 112, 0.042)]),
    ]),
    # a fist, a foot, the head of a mace: no edge, all weight
    "blunt_flesh": (0.7, 1.8, 0.04, [
        (0.24, [("weight", 0.90, 0.0, 88, 0.050), ("rec", 0.60, 0.0, "cannon_blast", 0, 0.12, 2.4, 60, 900), ("snick", 0.88, 0.0, 700, 4000, 0.010), ("rec", 0.3, 0.002, "creature80_spit_03", 0, 0.08, 0.7, 300, 3000)]),
        (0.22, [("weight", 0.90, 0.0, 98, 0.045), ("rec", 0.5, 0.0, "rock_falling", 0.2, 0.05, 0.7, 120, 1800), ("snick", 0.96, 0.0, 800, 4500, 0.008)]),
        (0.25, [("weight", 0.90, 0.0, 80, 0.055), ("rec", 0.55, 0.0, "tree_fall", 0.04, 0.08, 1.2, 80, 1500), ("snick", 0.80, 0.0, 600, 3500, 0.012)]),
        (0.23, [("weight", 0.90, 0.0, 92, 0.048), ("rec", 0.55, 0.0, "rock_breaking", 0, 0.05, 0.6, 120, 2000), ("snick", 0.88, 0.0, 750, 4200, 0.009)]),
    ]),
    # the last blow: the heavy cut with the bottom falling out from under it
    "kill": (0.9, 2.0, 0.14, [
        (0.95, [("snick", 1.17, 0.0, 1800, 9000, 0.029), ("rec", 0.8, 0.004, "creature80_spit_01", 0.04, 0.3, 0.42, 160, 5000), ("weight", 0.65, 0.0, 41, 0.220), ("rec", 0.7, 0.0, "rock_breaking", 0, 0.2, 0.7, 100, 6000), ("rec", 0.28, 0.0, "cannon_blast", 0, 0.7, 1.1, 30, 500), ("ring", 0.18, 0.0, 740, 0.22)]),
        (1.0, [("snick", 1.17, 0.0, 1600, 8500, 0.032), ("rec", 0.8, 0.005, "creature80_spit_03", 0, 0.3, 0.38, 140, 4500), ("weight", 0.65, 0.0, 38, 0.240), ("rec", 0.7, 0.0, "tree_fall", 0.04, 0.25, 0.9, 80, 6000), ("rec", 0.26, 0.0, "cannon_blast", 0.1, 0.7, 1.2, 30, 500), ("ring", 0.18, 0.0, 820, 0.20)]),
        (0.9, [("snick", 1.17, 0.0, 2000, 9000, 0.027), ("rec", 0.8, 0.004, "creature80_spit_02", 0.16, 0.3, 0.48, 180, 5000), ("weight", 0.65, 0.0, 44, 0.200), ("rec", 0.7, 0.0, "rock_falling", 0.2, 0.2, 0.62, 90, 6000), ("rec", 0.28, 0.0, "cannon_blast", 0, 0.6, 1.3, 32, 550), ("ring", 0.16, 0.0, 690, 0.24)]),
    ]),
    # the air a blade cuts: thinner and brighter than the leg of a kick; fastest SWING_LEAD_SECONDS into the sound
    "swing_light": (0.5, 1.0, 0.03, [
        (0.26, [("air", 1.0, 0.0, 0.26, 0.09, 0.026, 900, 5200), ("air", 0.55, 0.0, 0.26, 0.095, 0.018, 4200, 12000)]),
        (0.25, [("air", 1.0, 0.0, 0.25, 0.09, 0.022, 1100, 6000), ("air", 0.6, 0.0, 0.25, 0.092, 0.015, 5000, 13000)]),
        (0.28, [("air", 1.0, 0.0, 0.28, 0.09, 0.030, 800, 4600), ("air", 0.5, 0.0, 0.28, 0.098, 0.020, 3800, 11000)]),
        (0.26, [("air", 1.0, 0.0, 0.26, 0.09, 0.025, 1000, 5600), ("air", 0.55, 0.0, 0.26, 0.09, 0.017, 4600, 12500)]),
    ]),
    "swing_heavy": (0.66, 1.2, 0.05, [
        (0.42, [("air", 1.0, 0.0, 0.42, 0.10, 0.052, 260, 2400), ("air", 0.5, 0.0, 0.42, 0.105, 0.030, 2200, 8500), ("rec", 0.35, 0.02, "swish_1", 0, 0, 0.42, 60, 2000)]),
        (0.45, [("air", 1.0, 0.0, 0.45, 0.10, 0.060, 220, 2100), ("air", 0.45, 0.0, 0.45, 0.108, 0.034, 1900, 7800), ("rec", 0.35, 0.02, "swish_5", 0, 0, 0.38, 60, 2000)]),
        (0.40, [("air", 1.0, 0.0, 0.40, 0.10, 0.048, 300, 2700), ("air", 0.5, 0.0, 0.40, 0.102, 0.028, 2400, 9000), ("rec", 0.3, 0.02, "swish_1", 0, 0, 0.5, 60, 2200)]),
    ]),
    # the blow stopped on the shield: wood and iron, short, a little of the arm in it
    "guard": (0.72, 1.7, 0.06, [
        (0.34, [("weight", 0.50, 0.0, 105, 0.060), ("rec", 0.9, 0.0, "tree_fall", 0.04, 0.12, 1.3, 120, 3500), ("rec", 0.55, 0.0, "rpg_metal_02", 0.3, 0.15, 0.65, 600, 7000), ("snick", 0.5, 0.0, 1200, 6000, 0.008)]),
        (0.36, [("weight", 0.50, 0.0, 94, 0.065), ("rec", 0.8, 0.0, "rock_breaking", 0, 0.08, 0.6, 120, 3000), ("rec", 0.5, 0.004, "rpg_metal_03", 0.12, 0.15, 0.7, 600, 7500), ("snick", 0.5, 0.0, 1000, 5500, 0.010)]),
        (0.33, [("weight", 0.50, 0.0, 116, 0.055), ("rec", 0.85, 0.0, "rock_falling", 0.2, 0.08, 0.65, 130, 3200), ("rec", 0.55, 0.0, "rpg_item_misc_03", 0, 0.16, 0.6, 700, 8000), ("snick", 0.5, 0.0, 1300, 6500, 0.008)]),
    ]),
    # the shield that has held too much is thrown wide (features/mobs/armor_ward.gd): a big plate struck, the cold fire on it
    # in pieces, and the harness shaken after it
    "guard_broken": (0.9, 1.8, 0.16, [
        (1.25, [("snick", 1.0, 0.0, 1800, 11000, 0.014), ("ring", 0.65, 0.0, 392, 0.34), ("ring", 0.3, 0.004, 587, 0.26), ("weight", 0.55, 0.0, 44, 0.170), ("rec", 0.8, 0.0, "tree_fall", 0.04, 0.2, 0.9, 90, 5000), ("rec", 1.1, 0.008, "ice_impact_break", 0, 0.7, 1.15, 1200, 14000), ("rec", 0.6, 0.0, "rpg_metal_03", 0.12, 0.25, 0.6, 400, 9000), ("rec", 0.35, 0.2, "rpg_chain_03", 0.02, 0.5, 0.75, 600, 9000)]),
        (1.3, [("snick", 1.0, 0.0, 1600, 10000, 0.016), ("ring", 0.65, 0.0, 349, 0.36), ("ring", 0.3, 0.004, 523, 0.28), ("weight", 0.55, 0.0, 41, 0.180), ("rec", 0.8, 0.0, "rock_breaking", 0, 0.16, 0.7, 90, 5000), ("rec", 1.0, 0.008, "ice_break_1", 0, 0.7, 1.1, 1200, 14000), ("rec", 0.6, 0.0, "rpg_metal_02", 0.3, 0.25, 0.55, 400, 9000), ("rec", 0.35, 0.22, "rpg_chain_01", 0.02, 0.5, 0.8, 600, 9000)]),
    ]),
    # the blow turned away at the right instant: steel that sings
    "perfect_guard": (0.85, 1.4, 0.16, [
        (1.05, [("snick", 1.0, 0.0, 3500, 14000, 0.006), ("ring", 0.8, 0.0, 1560, 0.30), ("ring", 0.4, 0.004, 2093, 0.22), ("rec", 0.7, 0.0, "rpg_metal_03", 0.12, 0.25, 1.0, 1200, 14000), ("weight", 0.45, 0.0, 62, 0.110)]),
        (1.1, [("snick", 1.0, 0.0, 3200, 14000, 0.006), ("ring", 0.8, 0.0, 1480, 0.32), ("ring", 0.4, 0.004, 1975, 0.24), ("rec", 0.7, 0.0, "rpg_metal_02", 0.3, 0.25, 0.95, 1000, 13000), ("weight", 0.45, 0.0, 58, 0.120)]),
        (1.0, [("snick", 1.0, 0.0, 3800, 14000, 0.005), ("ring", 0.8, 0.0, 1660, 0.28), ("ring", 0.4, 0.004, 2217, 0.20), ("rec", 0.7, 0.0, "rpg_item_misc_03", 0, 0.2, 0.9, 1200, 14000), ("weight", 0.45, 0.0, 66, 0.105)]),
    ]),
    # out of the way at the last instant: the air rushes past and the world drops an octave
    "perfect_dodge": (0.7, 1.2, 0.18, [
        (0.95, [("air", 1.0, 0.0, 0.6, 0.12, 0.07, 500, 5000), ("ring", 0.28, 0.06, 523, 0.30), ("ring", 0.2, 0.09, 784, 0.26), ("weight", 0.41, 0.05, 45, 0.240)]),
        (1.0, [("air", 1.0, 0.0, 0.6, 0.13, 0.08, 420, 4500), ("ring", 0.28, 0.06, 494, 0.32), ("ring", 0.2, 0.09, 740, 0.28), ("weight", 0.41, 0.05, 42, 0.260)]),
    ]),
    # the edge catching the light before a heavy blow: high, thin, over the growl of whoever raises it
    "glint": (0.42, 1.0, 0.12, [
        (0.55, [("snick", 0.4, 0.0, 5000, 14000, 0.012), ("ring", 0.9, 0.0, 2637, 0.16), ("rec", 0.35, 0.0, "rpg_item_coins_04", 0.05, 0.2, 1.4, 3000, 14000)]),
        (0.6, [("snick", 0.4, 0.0, 5000, 14000, 0.012), ("ring", 0.9, 0.0, 2489, 0.18), ("rec", 0.35, 0.0, "rpg_metal_03", 0.12, 0.2, 1.5, 3000, 14000)]),
    ]),
}


def recorded(generator: np.random.Generator, source: str, start: float, seconds: float, pace: float, low: float, high: float) -> np.ndarray:
    taken = attacked(recording(source, start, pace))
    taken = taken[: int(seconds * RATE)] if seconds > 0 else taken

    return fade_edges(filtered(taken, low, high), 0.001, 0.03)


def weight(generator: np.random.Generator, hz: float, seconds: float) -> np.ndarray:
    length = seconds * 6.0

    return fade_edges(sweep(hz * 2.6, hz, length) * decay(length, seconds), 0.0008, 0.02)


def snick(generator: np.random.Generator, low: float, high: float, seconds: float) -> np.ndarray:
    return burst(int(seconds * 7.0 * RATE), low, high, seconds, generator)


def ring(generator: np.random.Generator, hz: float, seconds: float) -> np.ndarray:
    """A struck bar: the higher the note, the sooner it dies; each a hair off, or it is an organ."""
    time = timeline(seconds * 6.0)
    notes = [hz * note * generator.uniform(0.994, 1.006) for note in BAR_NOTES]
    parts = [np.sin(2.0 * np.pi * note * time) * np.exp(-time / (seconds / (1.0 + 0.7 * index))) / (1.0 + 0.8 * index) for index, note in enumerate(notes) if note < 16000.0]

    return fade_edges(sum(parts), 0.0006, 0.03)


def air(generator: np.random.Generator, seconds: float, fastest: float, rush: float, low: float, high: float) -> np.ndarray:
    time = timeline(seconds)
    swell = np.exp(-0.5 * ((time - fastest) / np.where(time < fastest, rush, rush * 1.7)) ** 2)

    return fade_edges(filtered(generator.standard_normal(len(time)), low, high) * swell, 0.004, 0.04)


MAKERS = {"rec": recorded, "weight": weight, "snick": snick, "ring": ring, "air": air}


def sound(name: str, variant: int) -> np.ndarray:
    peak, drive, wet_share, variants = SETS[name]
    seconds, layers = variants[variant - 1]
    length = int(seconds * RATE)
    generator = np.random.default_rng(sum(map(ord, name)) * 10 + variant)
    mix = np.zeros(length)

    for kind, gain, delay, *arguments in layers:
        layer = MAKERS[kind](generator, *arguments)
        mix += placed(layer / (np.abs(layer).max() + 1e-9), length, int(delay * RATE)) * gain

    wet = outdoor_reverb(saturated(mix, drive), 0.5, 5000.0, wet_share, generator)[: length + int(0.12 * RATE)]

    return normalized(fade_edges(wet, 0.0004, 0.12), peak)


def write_randomizer(path: Path, names: list) -> None:
    """The set as one Godot stream: a variant at random (never twice the same), with a little jitter."""
    resources = [f'[ext_resource type="AudioStream" path="res://art/audio/blows/{name}.wav" id="{index}"]' for index, name in enumerate(names, 1)]
    streams = [f'stream_{index - 1}/stream = ExtResource("{index}")' for index in range(1, len(names) + 1)]
    header = [f'[gd_resource type="AudioStreamRandomizer" load_steps={len(names) + 1} format=3]', ""]
    body = ["", "[resource]", "random_pitch = 1.06", "random_volume_offset_db = 1.0", f"streams_count = {len(names)}"]

    path.write_text("\n".join(header + resources + body + streams) + "\n", encoding="utf-8", newline="\n")


def described(made: np.ndarray) -> str:
    """What the ear gets first: when it is loudest and where its energy sits (share per band)."""
    loud = np.sqrt(np.convolve(made**2, np.ones(220) / 220, "same"))
    power = np.abs(np.fft.rfft(made)) ** 2
    pitch = np.fft.rfftfreq(len(made), 1.0 / RATE)
    shares = [power[(pitch >= low) & (pitch < high)].sum() / power.sum() for low, high in ((0, 150), (150, 600), (600, 2500), (2500, 20000))]

    return f"{len(made) / RATE:.2f} s, loudest at {loud.argmax() / RATE * 1000:.0f} ms, low {shares[0]:.2f} body {shares[1]:.2f} middle {shares[2]:.2f} edge {shares[3]:.2f}"


def main() -> None:
    output_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    output_dir.mkdir(parents=True, exist_ok=True)

    for name, (_, _, _, variants) in SETS.items():
        names = [f"{name}_{variant}" for variant in range(1, len(variants) + 1)]

        for variant, file_name in enumerate(names, 1):
            made = sound(name, variant)
            write_wav(output_dir / f"{file_name}.wav", made)
            print(f"SOUND {file_name}: {described(made)}")

        write_randomizer(output_dir / f"{name}.tres", names)


if __name__ == "__main__":
    main()
