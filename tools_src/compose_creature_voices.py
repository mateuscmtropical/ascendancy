"""Fight voices of the first-floor creatures: the windup (the warning before the blow: boar charge grunt, wolf snarl,
slime burble, goblin and bandit shouts) and the strike (the blow landing: gore, bite, squelch, effort) of each
species, three variants each, plus the goblin archer's bowstring. Writes the wavs and an AudioStreamRandomizer .tres
per set into art/audio/creatures (names creature_<voice>_<phase>_<n>).

Every voice is cut from real recordings in art/audio/src (credited in CREDITS.md): the CC0 "80 CC0 creature SFX" pack
(rubberduck, files creature80_*), the pig grunt (CC BY 3.0) under the boar and the CC0 RPG pack's metal clang under
the bandit's blade. Synthesised voices sounded like synths in earlier tries, so only the body under the voices (the
thump of a hoof or paw, teeth snapping, the bowstring) is synthesised. Pace < 1 plays a recording slower and deeper:
the brute slime and the boar sit low, the goblins high.

Usage: python tools_src/compose_creature_voices.py [output_dir]   (default art/audio/creatures)
"""

import sys
import wave
from pathlib import Path

import numpy as np

from compose_creature_sounds import OUTPUT_DIR, cut, write_randomizer
from compose_sounds import (
    RATE,
    RECORDINGS_DIR,
    band,
    fade_edges,
    normalized,
    outdoor_reverb,
    placed,
    saturated,
    shaped_noise,
    sub_drop,
    write_wav,
)

VARIANTS = 3
PEAK_BY_PHASE = {"windup": 0.6, "strike": 0.7}
LENGTH_BY_PHASE = {"windup": 0.5, "strike": 0.42}
PACE_BY_VARIANT = (1.0, 0.93, 1.08)
# Layers of each voice: (recording, pace, gain, delay s). Gains are relative; the mix is normalised afterwards.
LAYERS = {
    ("boar", "windup"): [("creature80_grunt_02", 0.95, 1.0, 0.0), ("pig_grunt_erdie", 0.7, 0.8, 0.0), ("creature80_nose", 0.9, 0.5, 0.12)],
    ("boar", "strike"): [("creature80_hurt_04", 0.75, 1.0, 0.0), ("creature80_grunt_04", 0.65, 0.6, 0.02)],
    ("slime", "windup"): [("creature80_burble_01", 1.3, 1.0, 0.0), ("creature80_spit_03", 1.0, 0.5, 0.15)],
    ("slime", "strike"): [("creature80_spit_01", 1.0, 1.0, 0.0), ("creature80_burble_02", 1.6, 0.6, 0.03)],
    ("brute", "windup"): [("creature80_burble_01", 0.8, 1.0, 0.0), ("creature80_spit_03", 0.7, 0.6, 0.15)],
    ("brute", "strike"): [("creature80_spit_02", 0.75, 1.0, 0.0), ("creature80_burble_02", 0.9, 0.6, 0.03)],
    ("wolf", "windup"): [("creature80_barking_01", 0.8, 1.0, 0.0), ("creature80_grunt_03", 0.9, 0.7, 0.0), ("creature80_howl", 1.5, 0.25, 0.0)],
    ("wolf", "strike"): [("creature80_barking_02", 0.9, 1.0, 0.0), ("creature80_grunt_05", 0.8, 0.5, 0.0)],
    ("goblin", "windup"): [("creature80_hurt_01", 1.15, 1.0, 0.0), ("creature80_scream_02", 1.35, 0.6, 0.0)],
    ("goblin", "strike"): [("creature80_hurt_02", 1.2, 1.0, 0.0)],
    ("bandit", "windup"): [("creature80_grunt_05", 0.85, 1.0, 0.0), ("creature80_troll_03", 1.0, 0.5, 0.05)],
    ("bandit", "strike"): [("creature80_grunt_04", 0.9, 1.0, 0.0), ("rpg_metal_03", 1.0, 0.45, 0.04)],
}
# The body under the voice: (kind, gain). Dispatched through BODY_BY_KIND.
BODY = {
    ("boar", "strike"): ("thud", 0.7),
    ("brute", "strike"): ("thud", 0.8),
    ("wolf", "strike"): ("snap", 0.6),
    ("slime", "strike"): ("squash", 0.5),
    ("bandit", "strike"): ("thud", 0.3),
}


def duration(name: str) -> float:
    with wave.open(str(RECORDINGS_DIR / f"{name}.wav")) as wav_file:
        return wav_file.getnframes() / wav_file.getframerate()


def piece(name: str, pace: float) -> np.ndarray:
    """The whole recording with soft edges, hum and hiss filtered out, at the given pace."""
    return cut(name, 0.0, duration(name), pace)


def thud(length: int, generator: np.random.Generator) -> np.ndarray:
    drop = sub_drop(length / RATE, 120.0, 55.0, 0.05)

    return fade_edges(drop, 0.002, 0.05)


def snap(length: int, generator: np.random.Generator) -> np.ndarray:
    """Teeth closing: a short bright click with a dull body."""
    time = np.arange(length) / RATE
    click = shaped_noise(length, band(1800.0, 7000.0, 2.0), generator) * np.exp(-time / 0.012)

    return click


def squash(length: int, generator: np.random.Generator) -> np.ndarray:
    """A wet squeeze: low noise swelling and dying in a few hundredths of a second."""
    time = np.arange(length) / RATE
    wet = shaped_noise(length, band(150.0, 900.0, 2.0), generator) * np.exp(-time / 0.05)

    return wet


BODY_BY_KIND = {"thud": thud, "snap": snap, "squash": squash}


def voice(name: str, phase: str, variant: int) -> np.ndarray:
    """One variant of a species' windup or strike: the layered recordings, the body under them, trimmed."""
    generator = np.random.default_rng(4000 + 10 * len(name) + variant + (0 if phase == "windup" else 500))
    jitter = PACE_BY_VARIANT[variant - 1]
    length = int(LENGTH_BY_PHASE[phase] * RATE)
    mix = np.zeros(length)

    for recording_name, pace, gain, delay in LAYERS[(name, phase)]:
        layer = piece(recording_name, pace * jitter)
        mix += placed(layer, length, int(delay * RATE))[:length] * gain / (np.abs(layer).max() + 1e-9)

    if (name, phase) in BODY:
        kind, gain = BODY[(name, phase)]
        mix += BODY_BY_KIND[kind](length, generator) * gain

    mix = fade_edges(saturated(mix, 1.4), 0.004, 0.08)

    tail = outdoor_reverb(mix, 0.35, 4000.0, 0.06, generator)[: length + int(0.1 * RATE)]

    return normalized(fade_edges(tail, 0.001, 0.1), PEAK_BY_PHASE[phase])


def bowstring(variant: int) -> np.ndarray:
    """The goblin archer's release: a sharp pluck of the string and the whoosh of the arrow leaving."""
    generator = np.random.default_rng(4900 + variant)
    length = int(0.35 * RATE)
    time = np.arange(length) / RATE
    pitch = 180.0 * PACE_BY_VARIANT[variant - 1]
    pluck = np.sin(2 * np.pi * pitch * time) * np.exp(-time / 0.06) + 0.4 * np.sin(2 * np.pi * 2.01 * pitch * time) * np.exp(-time / 0.03)
    air = shaped_noise(length, band(1500.0, 6000.0, 2.0), generator) * np.exp(-time / 0.07) * np.minimum(1.0, time / 0.01)

    return normalized(fade_edges(pluck + 0.5 * air, 0.001, 0.08), 0.55)


NAMES = sorted({name for name, _ in LAYERS})
SOUNDS = {
    **{f"creature_{name}_{phase}_{n}": (lambda name=name, phase=phase, n=n: voice(name, phase, n))
       for name, phase in LAYERS for n in range(1, VARIANTS + 1)},
    **{f"creature_bowstring_{n}": (lambda n=n: bowstring(n)) for n in range(1, VARIANTS + 1)},
}
# Randomizer sets: (wav names, pitch spread, volume spread in dB)
SETS = {
    **{f"creature_{name}_{phase}": ([f"creature_{name}_{phase}_{n}" for n in range(1, VARIANTS + 1)], 1.06, 1.5) for name, phase in LAYERS},
    "creature_bowstring": ([f"creature_bowstring_{n}" for n in range(1, VARIANTS + 1)], 1.05, 1.0),
}


def main() -> None:
    output_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    output_dir.mkdir(parents=True, exist_ok=True)

    for name, make in SOUNDS.items():
        sound = make()
        write_wav(output_dir / f"{name}.wav", sound)
        print(f"SOUND {name}: {len(sound) / RATE:.2f} s")

    for name, settings in SETS.items():
        write_randomizer(output_dir / f"{name}.tres", *settings)


if __name__ == "__main__":
    main()
