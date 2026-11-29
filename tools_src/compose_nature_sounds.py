"""Synthesise the open world's living sounds: the wind bed, flowing water and lake shore loops, single birdsong
calls, the owl's night calls and the orchestral stinger that lands with the biggest explosion.

Everything is synthesised (numpy, original): the CC0 recording sites were out of reach when this was made, and
synthesis keeps it reproducible. Loops are built with the periodic FFT noise of compose_sounds.py, so they wrap
without a seam; events (bubbles, wavelets) are placed modulo the loop length. The stinger reuses the orchestra of
compose_epic_music.py (brass, choir, taiko, timpani, crash) at its 48 kHz rate.

Usage: python tools_src/compose_nature_sounds.py [output_dir]   (default art/audio)
"""

import sys
import wave
from pathlib import Path

import numpy as np

import compose_epic_music as orchestra
from compose_sounds import (
    RATE,
    add_wrapped,
    band,
    chirp_call,
    decay,
    fade_edges,
    filtered,
    normalized,
    outdoor_reverb,
    shaped_noise,
    slow_swell,
    sweep,
    timeline,
    trill_call,
    whistle_call,
)

OUTPUT_DIR = Path(__file__).resolve().parent.parent / "art" / "audio"
BIRD_VARIANTS = 8
OWL_VARIANTS = 3
STINGER_RATE = orchestra.RATE


# ---------- loops ----------

def wind_loop() -> np.ndarray:
    """Open-field wind: a low rumble that breathes, a rushing mid band that swells with each gust, and a hollow
    whistle that only sings at the top of the strong gusts."""
    generator = np.random.default_rng(31)
    length = int(40.0 * RATE)
    gusts = slow_swell(length, (3, 7, 11, 19), 0.75, generator)
    rumble = shaped_noise(length, band(40.0, 220.0, 2.0), generator) * slow_swell(length, (2, 5), 0.4, generator)
    rush = shaped_noise(length, band(250.0, 1400.0, 2.0), generator) * gusts ** 2
    hiss = shaped_noise(length, band(2500.0, 7000.0, 2.5), generator) * gusts ** 3
    whistle_low = shaped_noise(length, band(620.0, 700.0, 8.0), generator) * gusts ** 5
    whistle_high = shaped_noise(length, band(980.0, 1080.0, 8.0), generator) * slow_swell(length, (5, 13), 0.9, generator) ** 6
    wind = 0.5 * rumble + 0.35 * rush + 0.08 * hiss + 0.12 * whistle_low + 0.07 * whistle_high

    return normalized(wind, 0.8)


def water_bubble(generator: np.random.Generator) -> np.ndarray:
    """One bubble popping at the surface: a short sine gliding up (the resonance of the shrinking cavity)."""
    seconds = generator.uniform(0.015, 0.05)
    start_hz = generator.uniform(300.0, 1300.0)

    return sweep(start_hz, start_hz * generator.uniform(1.5, 2.4), seconds) * decay(seconds, seconds / 3.5)


def stream_loop() -> np.ndarray:
    """A brook over stones: a bright hiss that breathes, a low gurgle and a dense babble of bubbles."""
    generator = np.random.default_rng(37)
    length = int(16.0 * RATE)
    hiss = shaped_noise(length, band(500.0, 3500.0, 2.0), generator) * slow_swell(length, (3, 8, 17), 0.35, generator)
    gurgle = shaped_noise(length, band(90.0, 420.0, 2.0), generator) * slow_swell(length, (5, 11, 23), 0.55, generator)
    water = 0.32 * hiss + 0.4 * gurgle

    for _ in range(2600):
        add_wrapped(water, water_bubble(generator) * generator.uniform(0.04, 0.2), int(generator.uniform(0.0, length)))

    return normalized(water, 0.8)


def wavelet(generator: np.random.Generator) -> np.ndarray:
    """A small wave reaching the shore: a soft low swell of noise ending in a short bright wash."""
    seconds = generator.uniform(0.9, 1.6)
    time = timeline(seconds)
    count = len(time)
    swell = np.sin(np.pi * np.minimum(1.0, time / seconds)) ** 2
    body = shaped_noise(count, band(120.0, 700.0, 2.0), generator) * swell
    wash = shaped_noise(count, band(900.0, 4000.0, 2.0), generator) * swell ** 6

    return 0.7 * body + 0.3 * wash


def lake_loop() -> np.ndarray:
    """A calm lake shore: wavelets lapping every couple of seconds over a faint wide hush and a few drops."""
    generator = np.random.default_rng(41)
    length = int(24.0 * RATE)
    hush = shaped_noise(length, band(150.0, 1200.0, 2.0), generator) * slow_swell(length, (2, 6), 0.5, generator)
    water = 0.12 * hush
    start = 0.0

    while start < length:
        add_wrapped(water, wavelet(generator) * generator.uniform(0.35, 0.8), int(start))
        start += generator.uniform(1.4, 2.8) * RATE

    for _ in range(140):
        add_wrapped(water, water_bubble(generator) * generator.uniform(0.03, 0.1), int(generator.uniform(0.0, length)))

    return normalized(water, 0.8)


# ---------- calls ----------

def warble_call(generator: np.random.Generator) -> np.ndarray:
    """A short melodic warble: five to eight notes stepping around a tune, each with a fast vibrato."""
    notes = []
    center = generator.uniform(2200.0, 3200.0)

    for _ in range(int(generator.integers(5, 9))):
        note_seconds = generator.uniform(0.07, 0.14)
        time = timeline(note_seconds)
        pitch = center * 2.0 ** (generator.integers(-4, 5) / 12.0)
        vibrato = 1.0 + 0.03 * np.sin(2.0 * np.pi * generator.uniform(40.0, 70.0) * time)
        tone = np.sin(2.0 * np.pi * np.cumsum(pitch * vibrato) / RATE)
        notes.append(tone * np.hanning(len(time)))
        notes.append(np.zeros(int(generator.uniform(0.01, 0.05) * RATE)))

    return np.concatenate(notes)


def coo_call(generator: np.random.Generator) -> np.ndarray:
    """A low soft cooing of three notes, the middle one longest."""
    pitch = generator.uniform(480.0, 600.0)
    parts = []

    for note_seconds, bend in ((0.25, 1.06), (0.55, 0.9), (0.3, 0.95)):
        tone = sweep(pitch, pitch * bend, note_seconds)
        breath = shaped_noise(len(tone), band(pitch, pitch * 3.0, 3.0), generator)
        parts.append((tone + 0.15 * breath) * np.hanning(len(tone)))
        parts.append(np.zeros(int(0.08 * RATE)))

    return np.concatenate(parts) * 0.8


def two_note_call(generator: np.random.Generator) -> np.ndarray:
    """A clear high-low call repeated two or three times."""
    high = generator.uniform(1400.0, 1900.0)
    phrase = []

    for _ in range(int(generator.integers(2, 4))):
        first = sweep(high, high * 0.99, 0.16) * np.hanning(round(0.16 * RATE))
        second = sweep(high * 0.8, high * 0.78, 0.22) * np.hanning(round(0.22 * RATE))
        phrase.extend([first, np.zeros(int(0.04 * RATE)), second, np.zeros(int(0.35 * RATE))])

    return np.concatenate(phrase)


BIRD_CALLS = (chirp_call, whistle_call, trill_call, warble_call, coo_call, two_note_call, warble_call, chirp_call)


def bird_call(variant: int) -> np.ndarray:
    """One birdsong phrase with a little open-air tail, as heard from a tree a dozen metres away."""
    generator = np.random.default_rng(900 + variant)
    call = fade_edges(BIRD_CALLS[variant - 1](generator), 0.005, 0.02)
    tail = outdoor_reverb(call, 0.9, 6000.0, 0.25, generator)

    return normalized(filtered(tail, 300.0, 9000.0), 0.7)


OWL_PATTERNS = {
    1: ((0.0, 0.5, 1.0), (0.9, 1.3, 0.96)),
    2: ((0.0, 0.32, 1.0), (0.55, 0.28, 0.98), (1.0, 0.28, 0.95), (1.45, 1.1, 0.9)),
    3: ((0.0, 1.4, 0.94),),
}


def owl_hoot(seconds: float, bend: float, generator: np.random.Generator) -> np.ndarray:
    """One hoot: a hollow low tone that rises a hair and falls by bend, breathy, with a soft swell in and out."""
    pitch = generator.uniform(370.0, 410.0)
    time = timeline(seconds)
    rise = np.minimum(1.0, time / 0.08)
    glide = pitch * (1.0 + 0.04 * rise) * bend ** (time / seconds)
    tone = np.sin(2.0 * np.pi * np.cumsum(glide) / RATE)
    hollow = 0.25 * np.sin(2.0 * np.pi * np.cumsum(glide * 2.0) / RATE)
    breath = shaped_noise(len(time), band(pitch * 0.9, pitch * 1.6, 4.0), generator)
    envelope = np.sin(np.pi * time / seconds) ** 0.6

    return (tone + hollow + 0.07 * breath) * envelope


def owl_call(variant: int) -> np.ndarray:
    """The owl's call: a pattern of hoots with a long night-forest tail."""
    generator = np.random.default_rng(950 + variant)
    pattern = OWL_PATTERNS[variant]
    length = int((pattern[-1][0] + pattern[-1][1]) * RATE) + 1
    call = np.zeros(length)

    for start, seconds, bend in pattern:
        hoot = owl_hoot(seconds, bend, generator)
        begin = int(start * RATE)
        call[begin:begin + len(hoot)] += hoot[:length - begin]

    return normalized(filtered(outdoor_reverb(call, 2.2, 2500.0, 0.4, generator), 150.0, 3000.0), 0.7)


# ---------- stinger ----------

STINGER_SECONDS = 7.0
STINGER_BRASS = (38, 50, 57, 62, 66, 69)
STINGER_CHOIR = (62, 66, 69, 74)
STINGER_HORN_CALL = ((0.9, 69, 0.45), (1.35, 74, 0.45), (1.8, 78, 2.6))
STINGER_TAIKO_HITS = ((0.0, 1.0), (0.0, 0.9), (0.05, 0.8), (0.55, 0.6), (0.9, 0.7))


def stinger() -> np.ndarray:
    """The heroic hit when the biggest explosion lands: a wall of taikos and timpani, a D major brass and choir
    chord swelling out of it, a horn call climbing over the top, a crash and a long hall tail."""
    length = int(STINGER_SECONDS * STINGER_RATE)
    mix = np.zeros(length)

    def add(start: float, sound: np.ndarray, gain: float) -> None:
        begin = int(start * STINGER_RATE)
        count = min(len(sound), length - begin)
        mix[begin:begin + count] += sound[:count] * gain

    for index, (start, gain) in enumerate(STINGER_TAIKO_HITS):
        add(start, orchestra.taiko(1200 + index, 1.2), gain)

    add(0.0, orchestra.boom(4.0), 1.0)
    add(0.0, orchestra.tympani(38, 1300, 2.5), 1.2)
    add(0.0, orchestra.crash(1301, 6.0), 0.6)

    for note in STINGER_BRASS:
        add(0.05, orchestra.brass_note(note, 5.5, attack=0.12, brightness=1.0), 1.0)
        add(0.05, orchestra.bass_note(note - 12, 5.0, attack=0.05), 0.3 if note < 50 else 0.0)

    for note in STINGER_CHOIR:
        add(0.25, orchestra.choir_note(note, 5.2, attack=0.6), 1.3)

    for start, note, seconds in STINGER_HORN_CALL:
        add(start, orchestra.brass_note(note, seconds, attack=0.06, brightness=1.0), 1.1)

    for roll_index in range(28):
        add(3.0 + roll_index * 0.06, orchestra.tympani(38, 1400 + roll_index, 0.8), 0.25 * (1.0 - roll_index / 28.0))

    tail = orchestra.reverb(mix, 1500, 0.55, 0.85)
    fade = np.minimum(1.0, (length - np.arange(length)) / (1.5 * STINGER_RATE))

    return normalized(np.tanh(1.4 * tail / (np.abs(tail).max() + 1e-9)) * fade, 0.85)


def write_wav(path: Path, sound: np.ndarray, rate: int = RATE) -> None:
    samples = (np.clip(sound, -1.0, 1.0) * 32767.0).astype("<i2")

    with wave.open(str(path), "wb") as wav_file:
        wav_file.setnchannels(1)
        wav_file.setsampwidth(2)
        wav_file.setframerate(rate)
        wav_file.writeframes(samples.tobytes())


SOUNDS = {
    "ambience/wind_loop": (wind_loop, RATE),
    "ambience/stream_loop": (stream_loop, RATE),
    "ambience/lake_loop": (lake_loop, RATE),
    **{f"calls/bird_call_{variant}": ((lambda variant=variant: bird_call(variant)), RATE) for variant in range(1, BIRD_VARIANTS + 1)},
    **{f"calls/owl_call_{variant}": ((lambda variant=variant: owl_call(variant)), RATE) for variant in range(1, OWL_VARIANTS + 1)},
    "explosion_stinger": (stinger, STINGER_RATE),
}


def main() -> None:
    output_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR

    for name, (make, rate) in SOUNDS.items():
        path = output_dir / f"{name}.wav"
        sound = make()
        path.parent.mkdir(parents=True, exist_ok=True)
        write_wav(path, sound, rate)
        print(f"SOUND {name}: {len(sound) / rate:.2f} s")


if __name__ == "__main__":
    main()
