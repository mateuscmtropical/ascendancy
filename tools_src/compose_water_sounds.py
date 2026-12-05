"""Sintetiza os sons da água do jogo (nada baixado): respingos, mergulho, chiado e estrondo
abafado. Uso: python tools_src/compose_water_sounds.py  ->  art/audio/water/*.wav (mono, 22,05 kHz)
"""

import wave
from pathlib import Path

import numpy as np

RATE = 22050
OUTPUT = Path(__file__).resolve().parent.parent / "art" / "audio" / "water"


def lowpass(signal: np.ndarray, cutoff: float) -> np.ndarray:
    """Filtro de um polo; cutoff pode variar no tempo (array)."""
    alpha = 1.0 - np.exp(-2.0 * np.pi * np.asarray(cutoff) / RATE)
    alpha = np.broadcast_to(alpha, signal.shape)
    out = np.zeros_like(signal)
    state = 0.0

    for index, value in enumerate(signal):
        state += alpha[index] * (value - state)
        out[index] = state

    return out


def highpass(signal: np.ndarray, cutoff: float) -> np.ndarray:
    return signal - lowpass(signal, cutoff)


def bubbles(seconds: float, count: int, seed: int, low: float, high: float) -> np.ndarray:
    """Bolhas: senos curtos que sobem de tom (o 'plic' da água)."""
    generator = np.random.default_rng(seed)
    out = np.zeros(int(seconds * RATE))

    for _ in range(count):
        start = int(generator.random() * (len(out) - RATE // 8))
        length = int(generator.uniform(0.02, 0.06) * RATE)
        time = np.arange(length) / RATE
        pitch = generator.uniform(low, high)
        phase = 2 * np.pi * (pitch * time + pitch * 4.0 * time ** 2)
        out[start:start + length] += np.sin(phase) * np.exp(-time * 70.0) * generator.uniform(0.2, 0.6)

    return out


def splash(seconds: float, seed: int, brightness: float, thump: float) -> np.ndarray:
    generator = np.random.default_rng(seed)
    count = int(seconds * RATE)
    time = np.arange(count) / RATE
    noise = generator.standard_normal(count)
    sweep = brightness * np.exp(-time * 5.0) + 600.0
    body = lowpass(noise, sweep) * np.exp(-time * 6.5) * (1 - np.exp(-time * 400.0))
    drops = bubbles(seconds, int(8 + seconds * 30), seed + 1, 500, 1800) * np.exp(-time * 3.0)
    low = np.sin(2 * np.pi * (70.0 - 30.0 * time) * time) * np.exp(-time * 9.0) * thump

    return body * 0.9 + drops * 0.5 + low


def sizzle(seconds: float, seed: int) -> np.ndarray:
    generator = np.random.default_rng(seed)
    count = int(seconds * RATE)
    time = np.arange(count) / RATE
    noise = highpass(generator.standard_normal(count), 3500.0)
    crackle = (generator.random(count) > 0.9985).astype(float)
    crackle = lowpass(crackle * 6.0, 6000.0)

    return (noise * 0.35 + crackle) * np.exp(-time * 1.4) * (1 - np.exp(-time * 30.0))


def muffled_boom(seconds: float, seed: int) -> np.ndarray:
    generator = np.random.default_rng(seed)
    count = int(seconds * RATE)
    time = np.arange(count) / RATE
    rumble = lowpass(generator.standard_normal(count), 140.0) * 6.0
    thump = np.sin(2 * np.pi * (48.0 - 16.0 * np.minimum(time, 1.0)) * time)
    gush = lowpass(generator.standard_normal(count), 900.0 * np.exp(-time * 2.5) + 120.0)

    return (rumble * 0.7 + thump * 0.9 + gush * 0.5) * np.exp(-time * 1.7) * (1 - np.exp(-time * 60.0))


def save(name: str, signal: np.ndarray, loudness: float) -> None:
    OUTPUT.mkdir(parents=True, exist_ok=True)
    peak = np.max(np.abs(signal)) or 1.0
    data = np.clip(signal / peak * loudness, -1.0, 1.0)

    with wave.open(str(OUTPUT / name), "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(RATE)
        handle.writeframes((data * 32767).astype(np.int16).tobytes())


def main() -> None:
    for index in range(1, 5):
        save(f"splash_{index}.wav", splash(0.7, 100 + index, 5000.0 + 800.0 * index, 0.25), 0.8)

    for index in range(1, 4):
        save(f"plunge_{index}.wav", splash(1.8, 200 + index, 3200.0, 1.0), 0.9)

    save("sizzle.wav", sizzle(2.4, 7), 0.7)
    save("muffled_boom.wav", muffled_boom(3.0, 9), 0.9)
    print("sons da água em", OUTPUT)


if __name__ == "__main__":
    main()
