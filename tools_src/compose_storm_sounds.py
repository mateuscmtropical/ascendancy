"""Storm and shock wave sounds: heavy rain loop, storm wind loop, thunder near and far, trees falling and the gust of a
blast's shock wave passing by. Writes the files and an AudioStreamRandomizer .tres per set into art/audio/storm.

Rain, thunder and trees are CC0 recordings from art/audio/src (credited in CREDITS.md); only the storm wind, the hail and
the gust are shaped noise.

Usage: python tools_src/compose_storm_sounds.py [output_dir]   (default art/audio/storm; needs numpy and ffmpeg)
"""

import subprocess
import sys
from pathlib import Path

import numpy as np

from compose_sounds import (
    RATE,
    OUTPUT_DIR as AUDIO_DIR,
    band,
    decay,
    fade_edges,
    filtered,
    looped,
    normalized,
    placed,
    recording,
    saturated,
    shaped_noise,
    timeline,
    write_wav,
)

OUTPUT_DIR = AUDIO_DIR / "storm"
RAIN_SECONDS = 20.0
WIND_SECONDS = 17.0
LOOP_FADE_SECONDS = 1.5
HAIL_SECONDS = 11.0
# Hail stones per second on soft ground and leaves, on stone and wood, and right next to the listener.
HAIL_LAYERS = [(420.0, 700.0, 2600.0, 0.006, 0.5), (150.0, 2200.0, 8000.0, 0.0025, 0.45), (14.0, 900.0, 5200.0, 0.012, 1.0)]
LOOP_PEAK = 0.7
HIT_PEAK = 0.89
# (pace of the crack, pace of the roll, where the roll starts in its recording) per variant.
NEAR_THUNDER = [(0.85, 1.0, 0.8), (0.7, 0.85, 4.0), (1.0, 0.92, 9.0)]
# (pace of the roll, where it starts, highest frequency that arrives).
FAR_THUNDER = [(0.8, 0.6, 320.0), (0.7, 6.0, 260.0), (0.9, 11.0, 400.0)]
# (pace of the fall, pace of the creak, where the creak starts) per variant.
TREE_FALLS = [(0.8, 0.7, 0.2), (0.68, 0.82, 1.2), (0.9, 0.6, 2.0)]
# The recording opens with the last axe blow: the tree starts to give way here (s).
FALL_FROM = 0.72


def wide_rain() -> np.ndarray:
    """Two moments of the same downpour, one per ear, as a loop: no drop is heard in the middle of the head."""
    length, fade = round(RAIN_SECONDS * RATE), round(LOOP_FADE_SECONDS * RATE)
    channels = [looped(recording("heavy_rain", start), length, fade) for start in (0.0, 20.0)]

    return np.stack(channels, axis=1)


def storm_wind_side(side: int) -> np.ndarray:
    """One ear of the wind: gusts that swell and whistle, periodic over the loop, each band on its own slow rise."""
    length = round(WIND_SECONDS * RATE)
    time = np.arange(length) / length
    generator = np.random.default_rng(70 + side)
    gust = 0.55 + 0.3 * np.sin(2.0 * np.pi * (3.0 * time + 0.13 * side)) + 0.15 * np.sin(2.0 * np.pi * (7.0 * time + 0.4))
    howl = np.clip(np.sin(2.0 * np.pi * (2.0 * time + 0.3 + 0.1 * side)), 0.0, 1.0) ** 2
    low = shaped_noise(length, band(60.0, 260.0, 2.0), generator)
    body = shaped_noise(length, band(220.0, 900.0, 2.0), generator)
    whistle = shaped_noise(length, band(700.0, 820.0, 9.0), generator)

    return 0.7 * low * gust + 0.6 * body * gust**2 + 0.35 * whistle * howl


def hail_side(side: int) -> np.ndarray:
    """One ear of the hail: thousands of small knocks at random moments and strengths, periodic over the loop."""
    length = round(HAIL_SECONDS * RATE)
    generator = np.random.default_rng(940 + side)
    total = 0.12 * shaped_noise(length, band(1800.0, 7000.0, 2.0), generator)

    for per_second, low, high, ring, level in HAIL_LAYERS:
        hits = np.zeros(length)
        moments = generator.integers(0, length, round(per_second * HAIL_SECONDS))
        np.add.at(hits, moments, generator.lognormal(0.0, 0.8, len(moments)) * generator.choice([-1.0, 1.0], len(moments)))
        knock = shaped_noise(length, band(low, high, 4.0), generator) * np.exp(-np.arange(length) / RATE / ring)
        layer = np.fft.irfft(np.fft.rfft(hits) * np.fft.rfft(knock), length)
        total += level * layer / (np.abs(layer).max() + 1e-9)

    return saturated(total, 1.4)


def thunder_near(variant: int) -> np.ndarray:
    """The sky tears right above: the recorded crack, then the long recorded roll under it."""
    crack_pace, roll_pace, roll_start = NEAR_THUNDER[variant]
    length = round(8.0 * RATE)
    crack = placed(recording("thunder_crack", 0.2, crack_pace), length, 0)
    bright = placed(filtered(recording("thunder_crack", 0.2, crack_pace * 1.9), 900.0, 9000.0), length, 0)
    roll = placed(recording("long_thunder", roll_start, roll_pace), length, round(0.15 * RATE)) * decay(8.0, 3.2)

    return saturated(1.0 * crack + 0.8 * bright + 0.9 * roll, 2.0)


def thunder_far(variant: int) -> np.ndarray:
    """Kilometres away only the low roll arrives, slow to come and slow to go."""
    pace, start, highest = FAR_THUNDER[variant]
    length = round(9.0 * RATE)
    roll = placed(filtered(recording("long_thunder", start, pace), 22.0, highest), length, 0)
    swell = np.clip(timeline(9.0) / 0.9, 0.0, 1.0) ** 1.5

    return roll * swell * decay(9.0, 4.0)


def tree_fall(variant: int) -> np.ndarray:
    """The trunk groans as it goes, the crown rushes down and the whole weight hits the ground."""
    fall_pace, creak_pace, creak_start = TREE_FALLS[variant]
    length = round(3.2 * RATE)
    creak = placed(recording("tree_creak", creak_start, creak_pace), length, 0) * decay(3.2, 1.0)
    fall = placed(recording("tree_fall", FALL_FROM, fall_pace), length, round(0.35 * RATE))
    weight = placed(filtered(recording("tree_fall", 1.4, 0.4), 30.0, 220.0), length, round(1.3 * RATE))

    return saturated(0.55 * creak + 1.0 * fall + 0.8 * weight, 1.4)


def shock_pass() -> np.ndarray:
    """The shock wave reaches the ears: a hard push of air in the chest, then the gust it drags roaring past."""
    seconds = 3.2
    length = round(seconds * RATE)
    generator = np.random.default_rng(120)
    time = timeline(seconds)
    push = placed(filtered(recording("distant_explosion"), 25.0, 260.0), length, 0) * decay(seconds, 0.7)
    roar = shaped_noise(length, band(90.0, 1400.0, 2.0), generator) * np.clip(time / 0.06, 0.0, 1.0) * np.exp(-time / 0.8)
    leaves = shaped_noise(length, band(2500.0, 8000.0, 2.0), generator) * np.clip(time / 0.3, 0.0, 1.0) * np.exp(-time)

    return saturated(1.1 * push + 0.8 * roar + 0.25 * leaves, 1.8)


def write_loop(path: Path, sound: np.ndarray) -> None:
    """Stereo loop as Ogg Vorbis (as a WAV it would weigh 3.5 MB); the .import turns the loop on."""
    samples = (np.clip(sound / np.abs(sound).max() * LOOP_PEAK, -1.0, 1.0) * 32767.0).astype("<i2")
    source = ["-f", "s16le", "-ar", str(RATE), "-ac", "2", "-i", "-"]

    subprocess.run(["ffmpeg", "-y", "-v", "error", *source, "-q:a", "5", str(path)], input=samples.tobytes(), check=True)


def write_set(directory: Path, name: str, sounds: list) -> None:
    """The variants as WAV and the resource that plays one of them at random."""
    resources = [
        f'[ext_resource type="AudioStream" path="res://art/audio/storm/{name}_{index}.wav" id="{index}"]'
        for index in range(1, len(sounds) + 1)
    ]
    streams = [f'stream_{index}/stream = ExtResource("{index + 1}")' for index in range(len(sounds))]
    jitter = ["random_pitch = 1.08", "random_volume_offset_db = 2.0", f"streams_count = {len(sounds)}"]
    lines = ['[gd_resource type="AudioStreamRandomizer" format=3]', "", *resources, "", "[resource]", *jitter, *streams]

    for index, sound in enumerate(sounds, 1):
        write_wav(directory / f"{name}_{index}.wav", fade_edges(normalized(sound, HIT_PEAK), 0.001, 0.3))

    (directory / f"{name}.tres").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def main() -> None:
    directory = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    directory.mkdir(parents=True, exist_ok=True)

    write_loop(directory / "rain_loop.ogg", wide_rain())
    write_loop(directory / "storm_wind_loop.ogg", np.stack([storm_wind_side(0), storm_wind_side(1)], axis=1))
    write_loop(directory / "hail_loop.ogg", np.stack([hail_side(0), hail_side(1)], axis=1))
    write_set(directory, "thunder_near", [thunder_near(variant) for variant in range(len(NEAR_THUNDER))])
    write_set(directory, "thunder_far", [thunder_far(variant) for variant in range(len(FAR_THUNDER))])
    write_set(directory, "tree_fall", [tree_fall(variant) for variant in range(len(TREE_FALLS))])
    write_wav(directory / "shock_pass.wav", fade_edges(normalized(shock_pass(), HIT_PEAK), 0.002, 0.4))


if __name__ == "__main__":
    main()
