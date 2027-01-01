"""The sound of the hero's dash, made here from noise: the kick, the air that opens and the air that closes behind him.

Usage: python tools_src/dash_sound.py   (writes art/audio/hero_dash.wav)
"""

import wave

import numpy as np

from clip_sheet import ROOT

RATE = 44100
SECONDS = 0.62


def band(noise: np.ndarray, center: np.ndarray, sharp: float) -> np.ndarray:
    """The noise around a pitch that moves (Hz), two poles, sample by sample."""
    low = high = middle = 0.0
    made = np.zeros_like(noise)

    for at, value in enumerate(noise):
        pace = 2.0 * np.sin(np.pi * center[at] / RATE)
        low += pace * middle
        high = value - low - sharp * middle
        middle += pace * high
        made[at] = middle

    return made


def main() -> None:
    dice = np.random.default_rng(30)
    t = np.arange(round(RATE * SECONDS)) / RATE
    noise = dice.normal(0.0, 1.0, len(t))
    # the pitch climbs with him and falls as he goes away
    climb = 420.0 + 2600.0 * np.exp(-(((t - 0.13) / 0.075) ** 2)) + 500.0 * np.exp(-t / 0.3)
    air = band(noise, climb, 0.55) * np.clip(t / 0.07, 0.0, 1.0) ** 2 * np.exp(-np.maximum(t - 0.12, 0.0) / 0.11)
    hiss = band(dice.normal(0.0, 1.0, len(t)), 5200.0 - 5000.0 * t, 0.9) * np.exp(-(((t - 0.1) / 0.05) ** 2))
    kick = np.sin(2.0 * np.pi * (58.0 * t + 1.6 * (1.0 - np.exp(-t / 0.02)))) * np.clip(t / 0.004, 0.0, 1.0) * np.exp(-np.maximum(t - 0.03, 0.0) / 0.05)
    mixed = air / np.abs(air).max() + 0.3 * hiss / np.abs(hiss).max() + 0.5 * kick
    mixed *= np.clip((SECONDS - t) / 0.08, 0.0, 1.0)
    samples = (np.tanh(mixed / np.abs(mixed).max() * 1.2) / np.tanh(1.2) * 0.8 * 32767).astype("<i2")

    with wave.open(str(ROOT / "art/audio/hero_dash.wav"), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(samples.tobytes())


if __name__ == "__main__":
    main()
