"""Compose the bandstand bard's tune: a solo lute playing the town theme (original, synthesised, no recordings).

The chords and melody are the ones of compose_town_music.py; here one player does it all on plucked double strings
(Karplus-Strong with a pick position, a slightly detuned twin string and the box resonances of a lute): thumb bass,
rolled chord at the bar, arpeggio under the melody. Mono, because in the game it comes out of the instrument
(features/hub/bandstand_bard.gd). Seamless loop: notes wrap around the end.

Usage: python tools_src/compose_bandstand_lute.py   (needs ffmpeg; writes art/audio/music/bandstand_lute.ogg)
"""

import subprocess
from pathlib import Path

import numpy as np

from compose_town_music import CHORDS, RATE, SECTIONS, frequency, spectral_filter

OUTPUT_PATH = Path(__file__).resolve().parent.parent / "art" / "audio" / "music" / "bandstand_lute.ogg"
BPM = 92
BEAT = 60.0 / BPM
BAR = BEAT * 4
BARS = 32  # the four sections with a melody
LOOP_SAMPLES = round(BARS * BAR * RATE)
PEAK = 0.8
CEILING_DRIVE = 2.0
PLUCK_POSITION = 0.17  # share of the string from the bridge: rounder than a guitar pick
TWIN_CENTS = 3.0
ROLL_SECONDS = 0.022
ARPEGGIO = [0, 1, 2, 1, 3, 1, 2, 1]
# Box resonances (Hz, width, gain): air, top and the nasal one of the pear-shaped body.
BODY = [(118.0, 40.0, 1.1), (235.0, 70.0, 1.3), (480.0, 160.0, 0.9), (1500.0, 700.0, 0.5)]


def string(pitch: float, seconds: float, brightness: float, generator: np.random.Generator) -> np.ndarray:
    """One plucked string (Karplus-Strong): a noise burst going round a delay line, losing its highs on each trip."""
    period = RATE / pitch
    length = int(period)
    burst = generator.uniform(-1.0, 1.0, length)
    burst = brightness * burst + (1.0 - brightness) * np.convolve(burst, np.ones(5) / 5, mode="same")
    burst -= np.roll(burst, max(1, int(length * PLUCK_POSITION)))
    burst -= burst.mean()
    loss = 0.5 ** (1.0 / (pitch * np.clip(150.0 / pitch, 0.35, 1.3)))
    # A high string goes round many more times a second: each trip must take less, or the melody dies at once.
    side = min(0.25, 40.0 / pitch)
    blocks = [burst]

    for _ in range(int(seconds * RATE / length)):
        last = blocks[-1]
        blocks.append(loss * ((1.0 - 2.0 * side) * last + side * (np.roll(last, 1) + np.roll(last, -1))))

    looped = np.concatenate(blocks)
    # The delay line holds a whole number of samples: resampling puts the note in tune.
    times = np.arange(int(len(looped) * period / length) - 1) * (length / period)

    return np.interp(times, np.arange(len(looped)), looped)


def pluck(note: float, seconds: float, velocity: float, generator: np.random.Generator) -> np.ndarray:
    """A lute course: two strings almost in tune, struck one just after the other, damped by the finger at the end."""
    pitch = frequency(note)
    first = string(pitch, seconds, 0.25 + 0.4 * velocity, generator)
    second = string(pitch * 2 ** (TWIN_CENTS / 1200), seconds, 0.2 + 0.35 * velocity, generator)
    gap = round(0.004 * RATE)
    size = min(len(first), len(second) + gap)
    sound = first[:size].copy()
    sound[gap:] += 0.7 * second[: size - gap]
    time = np.arange(size) / RATE

    return sound * velocity * np.minimum(1.0, time / 0.0015) * np.clip((size / RATE - time) / 0.12, 0.0, 1.0)


def body_tone(frequencies: np.ndarray) -> np.ndarray:
    tone = 0.55 + sum(gain * np.exp(-(((frequencies - center) / width) ** 2)) for center, width, gain in BODY)
    highs = 1.0 / (1.0 + (frequencies / 5200.0) ** 4)
    lows = 1.0 / (1.0 + (70.0 / np.maximum(frequencies, 1.0)) ** 4)

    return tone * highs * lows


def compose() -> np.ndarray:
    track = np.zeros(LOOP_SAMPLES)
    generator = np.random.default_rng(7)

    def add(note: float, start: float, seconds: float, velocity: float) -> None:
        sound = pluck(note, seconds, velocity, generator)
        jitter = generator.uniform(0.0, 0.012)
        track[(round((start + jitter) * RATE) + np.arange(len(sound))) % LOOP_SAMPLES] += sound

    def add_bar(chord: str, start: float, is_full: bool) -> None:
        bass, tones = CHORDS[chord]
        notes = tones + [tones[0] + 12]

        add(bass, start, BAR, 0.8)
        add(bass + 12 if bass < 43 else bass, start + 2 * BEAT, 2 * BEAT, 0.5)

        for index, tone in enumerate(tones):
            add(tone, start + (index + 1) * ROLL_SECONDS, BAR * 0.7, 0.38)

        for step in range(1, 8 if is_full else 4):
            place = step * BEAT / 2 if is_full else step * BEAT
            add(notes[ARPEGGIO[step]], start + place, BEAT * 1.4, 0.26 + 0.08 * generator.random())

    for index, section in enumerate([section for section in SECTIONS if section.melody]):
        start = index * 8 * BAR

        for bar, chord in enumerate(section.chords):
            add_bar(chord, start + bar * BAR, section.harp_steps == 8)

        for beat, note, length in section.melody:
            add(note, start + beat * BEAT, length * BEAT + 0.5, 0.95)

    track = spectral_filter(track, body_tone)
    # A soft ceiling on the sharpest plucks, so the tune sits near the loudness of the other music.
    track = np.tanh(track / np.abs(track).max() * CEILING_DRIVE)

    return track / np.abs(track).max() * PEAK


def main() -> None:
    samples = (compose() * 32767).astype("<i2").tobytes()
    command = ["ffmpeg", "-nostdin", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-"]

    subprocess.run([*command, "-c:a", "libvorbis", "-q:a", "4", str(OUTPUT_PATH)], input=samples, check=True)


if __name__ == "__main__":
    main()
