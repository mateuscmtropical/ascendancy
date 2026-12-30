"""Compose the howls that answer Spirewick's evening bell: art/audio/creatures/wolf_howl_far_<n>.wav, three voices of
one pack heard over a valley. Nothing recorded: a gliding tone with the overtones of a throat, breath, and the echo of
the hills. python3 tools_src/compose_wolf_howls.py"""

import wave
from pathlib import Path

import numpy as np

RATE = 44100
OUTPUT = Path(__file__).resolve().parent.parent / "art" / "audio" / "creatures"
# seconds, and the pitch in hertz at shares of them
HOWLS = (
    (4.6, ((0.0, 250), (0.12, 330), (0.24, 468), (0.62, 455), (0.85, 392), (1.0, 300))),
    (3.8, ((0.0, 300), (0.1, 420), (0.3, 560), (0.55, 540), (0.7, 600), (1.0, 410))),
    (5.2, ((0.0, 210), (0.18, 300), (0.35, 372), (0.7, 366), (0.9, 330), (1.0, 240))),
)
OVERTONES = (1.0, 0.42, 0.2, 0.07, 0.03)
ECHOES = ((0.21, 0.32), (0.47, 0.24), (0.83, 0.17), (1.31, 0.1), (1.9, 0.06))


def howl(number: int, seconds: float, pitches: tuple) -> np.ndarray:
    random = np.random.default_rng(40 + number)
    count = int(seconds * RATE)
    share = np.linspace(0.0, 1.0, count)
    time = share * seconds
    pitch = np.interp(share, [at for at, _hertz in pitches], [hertz for _at, hertz in pitches])
    smooth = np.ones(RATE // 6) / (RATE // 6)
    pitch = np.convolve(np.pad(pitch, len(smooth) // 2, mode="edge"), smooth, mode="same")[len(smooth) // 2:][:count]
    drift = np.interp(time, np.arange(0, seconds + 1, 0.11), random.normal(0.0, 0.006, int((seconds + 1) / 0.11) + 1))
    pitch *= 1.0 + drift + 0.011 * np.sin(2 * np.pi * 5.1 * time) * np.clip(share * 3.0 - 0.6, 0.0, 1.0)
    phase = 2 * np.pi * np.cumsum(pitch) / RATE
    voice = sum(size * np.sin(phase * (step + 1) + step) * (1.0 + 0.2 * np.sin(2 * np.pi * (1.3 + step) * time)) for step, size in enumerate(OVERTONES))
    breath = np.convolve(random.normal(0.0, 1.0, count), np.hanning(60) / 30.0, mode="same")
    swell = np.clip(share / 0.1, 0, 1) ** 1.6 * np.clip((1.0 - share) / 0.3, 0, 1) ** 1.3
    dry = (voice + 0.05 * breath) * swell
    whole = np.zeros(count + int(2.6 * RATE))
    whole[:count] = dry * 0.75

    for late, size in ECHOES:
        start = int(late * RATE)
        dull = np.convolve(dry, np.hanning(40) / 20.0, mode="same")
        whole[start:start + count] += dull * size

    # Far away the high part is gone.
    whole = np.convolve(whole, np.hanning(26) / 13.0, mode="same")

    return whole / np.abs(whole).max() * 0.82


def main() -> None:
    for number, (seconds, pitches) in enumerate(HOWLS, 1):
        samples = (howl(number, seconds, pitches) * 32767).astype("<i2")

        with wave.open(str(OUTPUT / f"wolf_howl_far_{number}.wav"), "wb") as file:
            file.setnchannels(1)
            file.setsampwidth(2)
            file.setframerate(RATE)
            file.writeframes(samples.tobytes())

        print(f"wolf_howl_far_{number}: {len(samples) / RATE:.1f} s")


if __name__ == "__main__":
    main()
