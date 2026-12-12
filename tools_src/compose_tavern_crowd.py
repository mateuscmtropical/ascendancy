"""Tavern crowd for the night: a loopable murmur of voices and a burst of laughter, cut from two CC0 recordings in
art/audio/src (credited in CREDITS.md): a pub crowd (domasmo, 40 s from 1 s in) and "Small Crowd Laughing"
(snakebarney, 0.8-3.5 s). Writes art/audio/ambience/tavern_murmur.ogg (the pub, softened and looped with a cross-fade
so there is no seam) and tavern_laugh.ogg (the laugh, trimmed and normalised). The earlier stadium-like crowd and solo
giggle scored 2 and 4 in an ear review; these two were picked by ear (8 and 8).

The murmur has no words a player could pick out: the placeholder for the per-archetype lines the voice catalog
(tools_src/voices/voice_catalog.json, on branch combate/economia) will bring; TavernVoices plays whatever lines it
is given per archetype and falls back to this murmur.

Usage: python tools_src/compose_tavern_crowd.py   (needs ffmpeg on the PATH)
"""

import subprocess
from pathlib import Path

import numpy as np

from compose_sounds import RATE, filtered, normalized, write_wav

SOURCE_DIR = Path(__file__).resolve().parent.parent / "art" / "audio" / "src"
OUTPUT_DIR = Path(__file__).resolve().parent.parent / "art" / "audio" / "ambience"
CROSSFADE_SECONDS = 1.5
MURMUR_BAND = (80.0, 5500.0)
LAUGH_BAND = (100.0, 5500.0)
PEAK = 0.7


def decoded(path: Path) -> np.ndarray:
    """The recording as mono floats at RATE (ffmpeg does the decoding and resampling)."""
    command = ["ffmpeg", "-v", "error", "-i", str(path), "-f", "f32le", "-ac", "1", "-ar", str(RATE), "-"]
    raw = subprocess.run(command, capture_output=True, check=True).stdout

    return np.frombuffer(raw, dtype="<f4").astype(np.float64)


def looped(sound: np.ndarray, seconds: float) -> np.ndarray:
    """The tail fades out over the head fading in, so the end flows into the start when it repeats."""
    count = int(seconds * RATE)
    fade_in = np.linspace(0.0, 1.0, count)
    body = sound[:-count].copy()

    body[:count] = body[:count] * fade_in + sound[-count:] * (1.0 - fade_in)

    return body


def trimmed(sound: np.ndarray, threshold: float = 0.02) -> np.ndarray:
    """Without the silence at both ends."""
    loud = np.flatnonzero(np.abs(sound) > threshold * np.abs(sound).max())

    return sound[loud[0] : loud[-1] + 1]


def write_ogg(path: Path, sound: np.ndarray) -> None:
    wav_path = path.with_suffix(".tmp.wav")

    write_wav(wav_path, sound)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(wav_path), "-c:a", "libvorbis", "-q:a", "4", str(path)], check=True)
    wav_path.unlink()


def main() -> None:
    speaking = decoded(SOURCE_DIR / "pub_murmur_domasmo.ogg")
    giggling = trimmed(filtered(decoded(SOURCE_DIR / "small_crowd_laugh_snakebarney.ogg"), *LAUGH_BAND))
    murmur = looped(filtered(speaking, *MURMUR_BAND), CROSSFADE_SECONDS)
    fade = np.linspace(1.0, 0.0, int(0.25 * RATE))

    giggling[-len(fade) :] *= fade
    write_ogg(OUTPUT_DIR / "tavern_murmur.ogg", normalized(murmur, PEAK))
    write_ogg(OUTPUT_DIR / "tavern_laugh.ogg", normalized(giggling, PEAK))


if __name__ == "__main__":
    main()
