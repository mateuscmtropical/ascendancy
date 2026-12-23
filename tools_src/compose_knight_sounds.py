"""Sounds of the forsworn knight (features/floor/knight_voice.gd): plate steps, the cut of the daggers and of the great
sword, each weapon drawn, a blow turned away by the steel, the slam, his effort, the war cry of the last phase, the lost
breath and the fall. Writes the wavs and an AudioStreamRandomizer .tres per set into art/audio/knight.

Every layer is a CC0 recording already in art/audio/src (credited in CREDITS.md). Two variants of a set never start from
the same stretch of the same recording: played at another pace, one recording is still heard as one sound (owner, 21/12).
His voice is a grown man's inside a helmet, at his own pace (VOICE_PACES), never a creature. No recording here holds a
man out of breath, so a breath is noise through the mouth of the shouting man: provisional.

Usage: python tools_src/compose_knight_sounds.py [output_dir]   (default art/audio/knight)
"""

import sys
from pathlib import Path

import numpy as np

from compose_sounds import OUTPUT_DIR as AUDIO_DIR
from compose_sounds import RATE, fade_edges, filtered, normalized, outdoor_reverb, placed, recording, saturated, write_wav

OUTPUT_DIR = AUDIO_DIR / "knight"
# a man's voice slower than this is an ogre's, faster a boy's
VOICE_PACES = (0.92, 1.05)
VOICES = ("bandit_", "breath_")
# the shut vowel the breath borrows its mouth from: (recording, start s, seconds)
MOUTHS = {"breath_out": ("bandit_yell_haeldb_1", 0.2, 0.3), "breath_in": ("bandit_yell_haeldb_2", 0.35, 0.3)}
# the steel box round the head: its notes (Hz), how long each rings (s) and how loud against the voice
# none of them where he shouts (330 to 480 Hz): a note there hums along with the voice and it stops being a man's
HELMET = ((720.0, 0.020, 0.10), (1180.0, 0.016, 0.10), (1830.0, 0.012, 0.07), (2700.0, 0.008, 0.05))
HELMET_ANSWER = 0.24
# what the steel lets through (Hz): the chest and the breath too
HELMET_BAND = (95, 4300)
# seconds of open air round each set: a long tail made of his shout a beast's in a cave
REVERB = 0.45
VOICE_REVERB = {"effort": 0.2, "roar": 0.26, "winded": 0.14, "fall": 0.28}
# set: (peak, drive, variants); a variant: (seconds, layers)
# a layer: (recording, start s, seconds taken (0: to the end), pace (negative: backwards), gain, delay s, lowest and highest Hz)
SETS = {
    # heel, toe, heel, toe, dragged heel: the heel has the weight under it, the toe only knocks and rattles
    "step": (0.55, 1.2, [
        (0.46, [("rpg_item_stone_02", 0, 0, 0.62, 1.0, 0.0, 40, 3000), ("cannon_blast", 0, 0.14, 1.5, 0.6, 0.0, 35, 260), ("rpg_chain_02", 0, 0, 1.1, 0.45, 0.03, 500, 9000)]),
        (0.28, [("rock_falling", 0.18, 0.12, 1.0, 0.8, 0.0, 150, 6000), ("rpg_item_misc_03", 0, 0, 0.8, 0.7, 0.025, 400, 9000)]),
        (0.52, [("rock_breaking", 0, 0.12, 0.55, 1.0, 0.0, 50, 2200), ("rpg_metal_02", 0.32, 0.2, 0.75, 0.5, 0.06, 250, 6000), ("rpg_chain_01", 0.05, 0.3, 0.9, 0.35, 0.09, 600, 9000)]),
        (0.32, [("rpg_metal_03", 0.08, 0.16, 0.7, 0.7, 0.0, 300, 5000), ("rpg_item_coins_01", 0, 0.2, 0.65, 0.5, 0.05, 500, 7000)]),
        (0.6, [("rpg_chain_03", 0.18, 0.4, 0.95, 0.6, 0.0, 400, 8000), ("cannon_blast", 0.2, 0.15, 1.6, 0.8, 0.12, 35, 300), ("rpg_item_stone_02", 0, 0, 0.45, 0.8, 0.12, 60, 2500)]),
    ]),
    "effort": (0.6, 1.05, [
        (0.5, [("breath_out", 8, 0.16, 1.0, 0.5, 0.0, 500, 6000), ("bandit_grunt_haeldb_2", 0.33, 0, 0.97, 1.0, 0.05, 80, 6000), ("bandit_grunt_haeldb_2", 0.33, 0, 0.97, 0.45, 0.05, 1200, 2800), ("rpg_chain_01", 0, 0, 1.0, 0.22, 0.06, 600, 9000)]),
        (0.42, [("bandit_yell_haeldb_1", 0.36, 0.34, 0.93, 1.0, 0.0, 80, 6000), ("rpg_item_misc_03", 0, 0, 0.7, 0.2, 0.0, 400, 8000)]),
        (0.3, [("bandit_yell_haeldb_2", 0.27, 0.2, 0.95, 1.0, 0.02, 80, 6000), ("bandit_yell_haeldb_2", 0.27, 0.2, 0.95, 0.5, 0.02, 1200, 2800), ("rpg_metal_02", 0.32, 0.2, 0.9, 0.2, 0.0, 300, 7000)]),
        (0.36, [("bandit_yell_haeldb_1", 0.05, 0.18, 0.92, 1.0, 0.0, 80, 6000), ("rpg_chain_02", 0, 0, 0.9, 0.25, 0.1, 500, 9000)]),
        (0.55, [("breath_out", 0, 0.3, 1.0, 0.9, 0.0, 200, 6000), ("bandit_yell_haeldb_2", 0.5, 0.2, 0.92, 0.7, 0.12, 80, 5000), ("rpg_chain_03", 0, 0.3, 1.0, 0.2, 0.1, 500, 8000)]),
    ]),
    # a dry flick, a low wide pull, one blade after the other, a long rip, one that leaves the steel ringing
    "cut_daggers": (0.6, 1.1, [
        (0.16, [("swish_5", 0, 0, 1.7, 1.0, 0.0, 1800, 15000)]),
        (0.42, [("swish_1", 0, 0, 0.42, 1.0, 0.0, 90, 1500), ("rpg_chain_02", 0, 0, 0.9, 0.12, 0.16, 500, 5000)]),
        (0.36, [("swish_5", 0, 0, 1.1, 0.8, 0.0, 400, 7000), ("swish_1", 0, 0, -1.3, 1.0, 0.17, 900, 14000), ("rpg_item_misc_03", 0, 0, 1.5, 0.3, 0.19, 2500, 14000)]),
        (0.55, [("fireball_whoosh", 0.45, 1.1, 2.0, 1.0, 0.0, 300, 4500), ("rpg_metal_02", 0.12, 0.2, 1.0, 0.25, 0.3, 700, 6000)]),
        (0.5, [("bow_release_saturdaysoundguy", 0.08, 0.1, 1.0, 0.7, 0.0, 300, 9000), ("rpg_metal_03", 0.08, 0, 0.9, 0.6, 0.05, 3000, 14000), ("rpg_item_coins_04", 0.04, 0.4, 1.4, 0.4, 0.09, 3500, 15000)]),
    ]),
    # a level sweep, the long way back, one that rises, one dragged from behind, a short chop
    "cut_sword": (0.75, 1.5, [
        (0.7, [("swish_1", 0, 0, 0.36, 1.0, 0.0, 60, 5000), ("swish_5", 0, 0, 0.5, 0.6, 0.05, 200, 7000), ("rpg_metal_03", 0.08, 0, 0.62, 0.2, 0.12, 500, 8000)]),
        (0.95, [("fireball_whoosh", 0.3, 1.1, 1.45, 1.0, 0.0, 70, 4200), ("rpg_chain_02", 0, 0, 0.8, 0.18, 0.3, 500, 7000)]),
        (0.6, [("swish_5", 0, 0, -0.3, 1.0, 0.0, 90, 6500), ("rpg_metal_02", 0.12, 0.2, 0.9, 0.18, 0.3, 700, 9000)]),
        (0.85, [("fireball_whoosh", 0.6, 0.9, -1.7, 0.8, 0.0, 60, 2600), ("swish_1", 0, 0, 0.6, 1.0, 0.36, 150, 8000)]),
        (0.45, [("swish_1", 0, 0, 0.62, 1.0, 0.0, 120, 8000), ("cannon_blast", 0, 0.2, 1.3, 0.5, 0.1, 35, 350)]),
    ]),
    # one blade after the other, both dragged out long, shaken out of the belt, both at once and ringing
    "draw_daggers": (0.6, 1.2, [
        (0.5, [("rpg_metal_03", 0.08, 0.14, 1.5, 0.8, 0.0, 1800, 14000), ("rpg_metal_02", 0.1, 0.14, 1.7, 0.9, 0.24, 2200, 15000)]),
        (0.85, [("rpg_metal_02", 0, 0.42, -0.55, 1.0, 0.0, 250, 4500), ("rpg_item_stone_02", 0, 0, 0.8, 0.5, 0.62, 100, 3000)]),
        (0.6, [("rpg_chain_01", 0, 0, 0.75, 0.6, 0.0, 400, 5000), ("rock_breaking", 0, 0.05, 1.2, 0.5, 0.0, 80, 1500), ("rpg_item_misc_03", 0, 0, 0.8, 1.0, 0.36, 300, 8000)]),
        (0.38, [("swish_5", 0, 0, 0.8, 0.9, 0.0, 300, 9000), ("rpg_item_coins_02", 0, 0.1, 1.3, 0.8, 0.03, 2500, 15000)]),
    ]),
    "draw_sword": (0.72, 1.3, [
        (1.1, [("rpg_chain_03", 0, 0, 0.8, 0.45, 0.0, 400, 8000), ("rpg_metal_02", 0, 0, 0.72, 0.9, 0.1, 300, 9000), ("swish_1", 0, 0, 0.4, 0.5, 0.3, 100, 6000)]),
        (0.85, [("rpg_metal_03", 0, 0, -0.45, 0.9, 0.0, 500, 10000), ("rpg_metal_03", 0.08, 0, 0.6, 0.8, 0.45, 500, 11000)]),
        (1.25, [("rpg_item_coins_02", 0.2, 0.35, 0.5, 0.6, 0.0, 400, 8000), ("rpg_chain_01", 0, 0, 0.6, 0.6, 0.25, 500, 9000), ("rpg_metal_02", 0.3, 0.25, 0.5, 0.9, 0.55, 250, 9000)]),
    ]),
    # dry, scraped, dry and deep, scraped long, a glancing knock
    "ward": (0.75, 1.6, [
        (0.35, [("rpg_metal_03", 0.08, 0.15, 0.95, 1.0, 0.0, 500, 14000), ("rpg_item_stone_02", 0, 0, 0.8, 0.5, 0.0, 60, 2500)]),
        (0.7, [("rpg_metal_02", 0, 0.3, -0.6, 1.0, 0.0, 500, 11000), ("rpg_chain_03", 0, 0, 0.9, 0.5, 0.1, 600, 10000)]),
        (0.45, [("rpg_metal_02", 0.12, 0.2, 0.5, 1.0, 0.0, 150, 6000), ("rock_breaking", 0, 0.12, 0.7, 0.7, 0.0, 60, 3000)]),
        (0.8, [("rpg_chain_01", 0, 0, 0.55, 0.7, 0.0, 900, 11000), ("rpg_item_coins_02", 0, 0.5, 0.6, 0.8, 0.04, 400, 9000)]),
        (0.4, [("rpg_item_misc_03", 0, 0, 0.55, 1.0, 0.0, 250, 9000), ("rpg_metal_03", 0.08, 0.2, 1.4, 0.4, 0.07, 1500, 14000)]),
    ]),
    "slam": (0.8, 1.7, [
        (1.1, [("cannon_blast", 0, 0, 0.9, 0.9, 0.0, 30, 900), ("rock_breaking", 0, 0, 0.85, 0.8, 0.01, 80, 7000), ("rpg_metal_02", 0, 0, 0.6, 0.35, 0.0, 200, 6000)]),
        (0.9, [("distant_explosion", 0, 0.9, 1.3, 0.8, 0.0, 30, 700), ("rock_falling", 0.15, 0, 0.7, 0.9, 0.0, 80, 6000), ("rpg_metal_03", 0.08, 0, 0.6, 0.5, 0.02, 300, 8000)]),
        (1.35, [("cannon_blast", 0.18, 0.9, 1.1, 0.9, 0.0, 30, 800), ("tree_fall", 0.04, 0.3, 0.8, 0.5, 0.0, 60, 2500), ("rock_breaking", 0.2, 0.3, 0.6, 0.6, 0.12, 100, 6000), ("rpg_chain_03", 0, 0, 0.7, 0.3, 0.2, 400, 7000)]),
    ]),
    # a knight's war cry: the shout, and the plates and the sword struck with it
    "roar": (0.85, 1.15, [
        (1.5, [("bandit_yell_haeldb_1", 0, 0, 0.92, 1.0, 0.0, 80, 7000), ("bandit_yell_haeldb_2", 0.4, 0.4, 0.92, 0.75, 0.5, 80, 7000), ("rpg_metal_02", 0, 0, 0.6, 0.18, 0.12, 200, 7000), ("cannon_blast", 0, 0.7, 0.9, 0.1, 0.0, 30, 300)]),
        (1.5, [("rpg_metal_03", 0.08, 0, 0.5, 0.24, 0.0, 200, 8000), ("bandit_yell_haeldb_2", 0.25, 0, 0.93, 1.0, 0.16, 80, 7000), ("rpg_chain_03", 0, 0, 0.8, 0.3, 0.5, 400, 8000)]),
        (1.9, [("breath_in", 0, 0.3, 1.0, 0.35, 0.0, 300, 6000), ("bandit_yell_haeldb_2", 0.27, 0.22, 0.97, 0.8, 0.34, 80, 7000), ("bandit_yell_haeldb_1", 0.05, 0, 0.95, 1.0, 0.68, 80, 7000), ("rock_breaking", 0, 0.3, 0.6, 0.22, 0.72, 60, 4000)]),
    ]),
    "winded": (0.5, 1.0, [
        (1.7, [("breath_out", 0, 0.42, 1.0, 1.0, 0.0, 200, 6000), ("breath_in", 0, 0.34, 1.0, 0.6, 0.5, 300, 6500), ("breath_out", 1, 0.5, 1.0, 0.9, 0.92, 200, 6000), ("rpg_chain_02", 0, 0, 0.8, 0.2, 0.1, 500, 8000)]),
        (1.45, [("bandit_grunt_haeldb_2", 0.38, 0, 0.95, 0.35, 0.0, 80, 5000), ("breath_in", 1, 0.3, 1.0, 0.7, 0.38, 300, 6500), ("breath_out", 2, 0.6, 1.0, 1.0, 0.74, 200, 6000), ("rpg_item_misc_03", 0, 0, 0.6, 0.2, 0.7, 300, 7000)]),
        (1.8, [("breath_in", 2, 0.45, 1.0, 0.7, 0.0, 300, 6500), ("breath_out", 3, 0.28, 1.0, 1.0, 0.5, 200, 6000), ("breath_in", 3, 0.24, 1.0, 0.6, 0.86, 300, 6500), ("breath_out", 4, 0.5, 1.0, 0.9, 1.16, 200, 6000), ("rpg_chain_01", 0, 0, 0.7, 0.18, 0.5, 500, 8000)]),
    ]),
    # the man is heard first and over the steel: the last breath, then the plates: knees first, all at once, or the sword before him
    "fall": (0.8, 1.1, [
        (2.4, [("bandit_grunt_haeldb_2", 0.33, 0, 0.92, 1.0, 0.0, 80, 5000), ("breath_out", 5, 0.7, 1.0, 0.6, 0.3, 200, 5500), ("rpg_item_stone_02", 0, 0, 0.5, 0.9, 0.75, 40, 2500), ("rpg_chain_03", 0, 0, 0.8, 0.4, 0.78, 300, 8000), ("rpg_metal_02", 0, 0, 0.6, 0.45, 1.05, 200, 7000), ("rpg_metal_03", 0, 0, 0.7, 0.28, 1.55, 400, 8000)]),
        (1.9, [("bandit_yell_haeldb_1", 0.4, 0.4, 0.92, 1.0, 0.0, 80, 5000), ("breath_out", 6, 0.5, 1.0, 0.6, 0.35, 200, 5500), ("cannon_blast", 0, 0.5, 1.1, 0.45, 0.6, 30, 500), ("rock_falling", 0.15, 0, 0.7, 0.7, 0.6, 60, 5000), ("rpg_metal_02", 0.12, 0, 0.5, 0.5, 0.62, 150, 7000), ("rpg_chain_01", 0, 0, 0.6, 0.6, 0.8, 400, 8000)]),
        (2.7, [("bandit_yell_haeldb_2", 0.27, 0.25, 0.92, 0.9, 0.0, 80, 5000), ("rpg_metal_03", 0.08, 0, 0.55, 0.35, 0.22, 400, 8000), ("breath_out", 7, 0.9, 1.0, 0.8, 0.45, 200, 5500), ("rock_breaking", 0, 0.3, 0.55, 0.9, 1.45, 50, 4000), ("rpg_chain_02", 0, 0, 0.6, 0.6, 1.5, 300, 8000), ("rpg_item_coins_02", 0.2, 0.3, 0.5, 0.35, 1.8, 300, 7000)]),
    ]),
}


def attacked(sound: np.ndarray) -> np.ndarray:
    """The recording from where it is first a quarter as loud as its peak (a breath before): a cue must not come late."""
    first = int(np.argmax(np.abs(sound) > np.abs(sound).max() * 0.25))

    return sound[max(first - int(0.02 * RATE), 0):]


def breathed(kind: str, take: int, seconds: float) -> np.ndarray:
    """A breath as long as seconds: noise through the mouth of a man shouting (the smoothed spectrum of his vowel).
    Going out it bursts and dies away, coming in it swells and stops."""
    name, start, length = MOUTHS[kind]
    vowel = recording(name, start)[: int(length * RATE)]
    count = int(seconds * RATE)
    heard = np.abs(np.fft.rfft(vowel * np.hanning(len(vowel)), count))
    # wider than the step between his harmonics (about 400 Hz), or the breath sings their note
    width = max(3, int(1300.0 * seconds))
    mouth = np.convolve(heard, np.hanning(width), "same")
    noise = np.fft.irfft(np.fft.rfft(np.random.default_rng(7100 + take).normal(size=count)) * mouth, count)
    way = np.linspace(0.0, 1.0, count)
    swell = {"breath_out": np.minimum(1.0, way / 0.12) * (1.0 - way) ** 1.3, "breath_in": way**1.2 * np.minimum(1.0, (1.0 - way) / 0.1)}

    return noise * swell[kind]


def helmeted(voice: np.ndarray) -> np.ndarray:
    """The voice from inside the helmet: muffled, and the steel round it answering for a moment."""
    moment = np.arange(int(0.12 * RATE)) / RATE
    ring = sum(gain * np.sin(2.0 * np.pi * note * moment) * np.exp(-moment / seconds) for note, seconds, gain in HELMET)
    size = len(voice) + len(ring)
    answer = np.fft.irfft(np.fft.rfft(voice, size) * np.fft.rfft(ring, size), size)
    muffled = np.concatenate([filtered(voice, *HELMET_BAND), np.zeros(len(ring))])

    return muffled + HELMET_ANSWER * answer / (np.abs(answer).max() + 1e-9) * np.abs(muffled).max()


def layered(source: str, start: float, seconds: float, pace: float, low: float, high: float) -> np.ndarray:
    is_voice = source.startswith(VOICES)

    assert "creature" not in source and (not is_voice or VOICE_PACES[0] <= pace <= VOICE_PACES[1]), f"not a man's voice: {source} at {pace}"

    if source in MOUTHS:
        return helmeted(fade_edges(filtered(breathed(source, int(start), seconds), low, high), 0.01, 0.04))

    taken = recording(source, start, abs(pace))
    taken = taken[: int(seconds / abs(pace) * RATE)] if seconds > 0 else taken
    # a stretch cut out of a shout must open and close like a mouth, not like a switch
    taken = fade_edges(filtered(attacked(taken[::-1] if pace < 0 else taken), low, high), 0.012 if is_voice else 0.002, 0.09 if is_voice else 0.04)

    return helmeted(taken) if is_voice else taken


def sound(name: str, variant: int) -> np.ndarray:
    peak, drive, variants = SETS[name]
    seconds, layers = variants[variant - 1]
    length = int(seconds * RATE)
    mix = np.zeros(length)

    for source, start, taken, pace, gain, delay, low, high in layers:
        layer = layered(source, start, taken, pace, low, high)
        mix += placed(layer / (np.abs(layer).max() + 1e-9), length, int(delay * RATE)) * gain

    generator = np.random.default_rng(7000 + variant)
    wet = outdoor_reverb(saturated(mix, drive), VOICE_REVERB.get(name, REVERB), 4500.0, 0.08, generator)[: length + int(0.15 * RATE)]

    return normalized(fade_edges(wet, 0.001, 0.12), peak)


def heard_as(made: np.ndarray, frames: int = 100, bands: int = 30) -> np.ndarray:
    """The first second as the ear takes it: loudness (dB, 60 under the peak at most) per band and hundredth of a second."""
    edges = np.geomspace(80.0, 14000.0, bands + 1)
    padded = np.concatenate([made, np.zeros(RATE + 1024)])
    frequencies = np.fft.rfftfreq(1024, 1.0 / RATE)
    power = np.abs(np.fft.rfft(np.stack([padded[at * RATE // 100 :][:1024] for at in range(frames)]) * np.hanning(1024))) ** 2
    share = np.stack([(frequencies >= low - 22) & (frequencies < high + 22) for low, high in zip(edges, edges[1:])], 1)
    loud = 10.0 * np.log10(power @ share + 1e-12)

    return np.maximum(loud - loud.max(), -60.0)


def likeness(sounds: list) -> tuple:
    """How alike the variants of a set are, pair by pair (1: the same sound): the mean and the most."""
    heard = [heard_as(made).ravel() for made in sounds]
    pairs = np.corrcoef(heard)[np.triu_indices(len(heard), 1)]

    return float(pairs.mean()), float(pairs.max())


def write_randomizer(path: Path, names: list) -> None:
    """The set as one Godot stream: a variant at random, with a little jitter of pitch and volume."""
    resources = [f'[ext_resource type="AudioStream" path="res://art/audio/knight/{name}.wav" id="{index}"]' for index, name in enumerate(names, 1)]
    streams = [f'stream_{index - 1}/stream = ExtResource("{index}")' for index in range(1, len(names) + 1)]
    header = [f'[gd_resource type="AudioStreamRandomizer" load_steps={len(names) + 1} format=3]', ""]
    body = ["", "[resource]", "random_pitch = 1.05", "random_volume_offset_db = 1.0", f"streams_count = {len(names)}"]

    path.write_text("\n".join(header + resources + body + streams) + "\n", encoding="utf-8", newline="\n")


def main() -> None:
    output_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    output_dir.mkdir(parents=True, exist_ok=True)

    for name, (_, _, variants) in SETS.items():
        names = [f"knight_{name}_{variant}" for variant in range(1, len(variants) + 1)]
        sounds = [sound(name, variant) for variant in range(1, len(variants) + 1)]

        for file_name, made in zip(names, sounds):
            write_wav(output_dir / f"{file_name}.wav", made)
            print(f"SOUND {file_name}: {len(made) / RATE:.2f} s, rms {np.sqrt(np.mean(made**2)):.3f}")

        print("LIKENESS {}: mean {:.2f}, most {:.2f}".format(name, *likeness(sounds)))
        write_randomizer(output_dir / f"knight_{name}.tres", names)


if __name__ == "__main__":
    main()
