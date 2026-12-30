"""The voice of the Gloamwing (Creature.Species.GLOAMWING), written into art/audio/creatures: three warnings (the wings
whirr faster and higher, a thin chirr over them) and three blows (one hard beat of the wings through the air).

All synthesised (no recordings). Usage: python tools_src/compose_moth_voices.py [output_dir]
"""

import sys
from pathlib import Path

import numpy as np

from compose_sounds import OUTPUT_DIR, RATE, decay, fade_edges, filtered, normalized, timeline, write_wav

PEAK = 0.72
SEED = 611
TRES = """[gd_resource type="AudioStreamRandomizer" load_steps=4 format=3]

[ext_resource type="AudioStream" path="res://art/audio/creatures/{0}_1.wav" id="1"]
[ext_resource type="AudioStream" path="res://art/audio/creatures/{0}_2.wav" id="2"]
[ext_resource type="AudioStream" path="res://art/audio/creatures/{0}_3.wav" id="3"]

[resource]
random_pitch = 1.08
random_volume_offset_db = 1.5
streams_count = 3
stream_0/stream = ExtResource("1")
stream_1/stream = ExtResource("2")
stream_2/stream = ExtResource("3")
"""


def windup(generator: np.random.Generator) -> np.ndarray:
    seconds = generator.uniform(0.5, 0.6)
    time = timeline(seconds)
    beat = np.cumsum(np.linspace(24.0, 46.0, len(time)) * generator.uniform(0.94, 1.06)) / RATE
    whirr = filtered(generator.standard_normal(len(time)), 180.0, 1700.0) * np.clip(np.sin(2 * np.pi * beat), 0, None) ** 1.6
    low = generator.uniform(2100.0, 2500.0)
    chirr = np.sin(2 * np.pi * np.cumsum(np.linspace(low, low * 1.35, len(time))) / RATE) * np.clip(np.sin(4 * np.pi * beat), 0, None) ** 3
    swell = np.linspace(0.25, 1.0, len(time))

    return normalized(fade_edges((normalized(whirr, 1.0) + 0.22 * chirr) * swell, 0.01, 0.06), PEAK)


def strike(generator: np.random.Generator) -> np.ndarray:
    seconds = generator.uniform(0.32, 0.4)
    time = timeline(seconds)
    air = filtered(generator.standard_normal(len(time)), 120.0, 1300.0) * np.sin(np.pi * np.clip(time / 0.12, 0, 1)) ** 0.6
    tail = filtered(generator.standard_normal(len(time)), 500.0, 3200.0) * decay(seconds, 0.09)[: len(time)]
    thump = np.sin(2 * np.pi * np.cumsum(np.geomspace(150.0, 62.0, len(time))) / RATE) * decay(seconds, 0.07)[: len(time)]

    return normalized(fade_edges(normalized(air, 1.0) + 0.5 * normalized(tail, 1.0) + 0.7 * thump, 0.004, 0.08), PEAK)


def main() -> None:
    folder = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR / "creatures"
    generator = np.random.default_rng(SEED)

    for phase, make in (("windup", windup), ("strike", strike)):
        name = f"creature_moth_{phase}"

        for index in range(1, 4):
            write_wav(folder / f"{name}_{index}.wav", make(generator))

        (folder / f"{name}.tres").write_text(TRES.format(name))


if __name__ == "__main__":
    main()
