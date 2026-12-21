"""Sounds of the forsworn knight (features/floor/knight_voice.gd): plate steps, the cut of the daggers and of the great
sword, each weapon drawn, a blow turned away by the steel, the slam, his effort, the roar of the last phase, the lost
breath and the fall. Writes the wavs and an AudioStreamRandomizer .tres per set into art/audio/knight.

Every layer is a CC0 recording already in art/audio/src (credited in CREDITS.md); nothing is synthesised but the room
tail. The daggers and the sword use the same swish at far apart paces: thin and quick, or low and long.

Usage: python tools_src/compose_knight_sounds.py [output_dir]   (default art/audio/knight)
"""

import sys
from pathlib import Path

import numpy as np

from compose_sounds import OUTPUT_DIR as AUDIO_DIR
from compose_sounds import RATE, fade_edges, filtered, normalized, outdoor_reverb, placed, recording, saturated, write_wav

OUTPUT_DIR = AUDIO_DIR / "knight"
# pace of each variant of a set over the paces of its layers
JITTER = (1.0, 0.94, 1.07, 0.9)
# set: (seconds, peak, drive, variants, layers); a layer: (recording, pace, gain, delay s, lowest and highest Hz)
SETS = {
    # the plates knock and the mail rattles under the boot
    "step": (0.42, 0.55, 1.2, 4, [
        ("rpg_item_stone_02", 0.62, 1.0, 0.0, 40, 3000), ("rpg_chain_02", 1.15, 0.5, 0.015, 500, 9000), ("rpg_metal_02", 0.7, 0.22, 0.02, 200, 5000),
    ]),
    "effort": (0.6, 0.6, 1.3, 3, [("bandit_grunt_haeldb_2", 0.82, 1.0, 0.0, 70, 6000), ("rpg_chain_01", 1.0, 0.25, 0.05, 600, 9000)]),
    "cut_daggers": (0.32, 0.6, 1.1, 4, [("swish_5", 1.05, 1.0, 0.0, 700, 14000), ("rpg_metal_03", 1.7, 0.16, 0.03, 2500, 14000)]),
    "cut_sword": (0.75, 0.75, 1.5, 3, [
        ("swish_1", 0.36, 1.0, 0.0, 60, 5000), ("swish_5", 0.5, 0.6, 0.05, 200, 7000), ("rpg_metal_03", 0.62, 0.22, 0.12, 500, 8000),
    ]),
    "draw_daggers": (0.5, 0.6, 1.2, 2, [("rpg_metal_03", 1.35, 0.8, 0.0, 1500, 14000), ("rpg_metal_03", 1.55, 0.7, 0.07, 1500, 14000), ("swish_5", 0.9, 0.5, 0.0, 800, 12000)]),
    "draw_sword": (1.1, 0.72, 1.3, 2, [
        ("rpg_chain_03", 0.8, 0.45, 0.0, 400, 8000), ("rpg_metal_02", 0.72, 0.9, 0.1, 300, 9000), ("rpg_metal_03", 0.55, 0.6, 0.22, 600, 10000), ("swish_1", 0.4, 0.5, 0.2, 100, 6000),
    ]),
    "ward": (0.6, 0.75, 1.6, 3, [("rpg_metal_03", 0.95, 1.0, 0.0, 500, 14000), ("rpg_metal_02", 0.85, 0.8, 0.0, 200, 9000), ("rpg_item_stone_02", 0.8, 0.4, 0.0, 60, 2500)]),
    "slam": (1.1, 0.8, 1.7, 2, [("cannon_blast", 0.9, 0.9, 0.0, 30, 900), ("rock_breaking", 0.85, 0.8, 0.01, 80, 7000), ("rpg_metal_02", 0.6, 0.35, 0.0, 200, 6000)]),
    # a man's shout slowed down until it is not a man's any more, a beast's throat and the thunder under it
    "roar": (2.3, 0.85, 2.2, 1, [
        ("bandit_yell_haeldb_1", 0.5, 1.0, 0.0, 60, 6000), ("bandit_yell_haeldb_2", 0.42, 0.8, 0.12, 50, 5000), ("rpg_creature_roar_02", 0.62, 0.9, 0.05, 50, 6000),
        ("rpg_creature_roar_03", 0.7, 0.6, 0.35, 60, 6000), ("cannon_blast", 0.8, 0.6, 0.0, 30, 500),
    ]),
    "winded": (1.5, 0.5, 1.2, 2, [("bandit_grunt_haeldb_1", 0.62, 0.9, 0.0, 80, 5000), ("creature80_nose", 0.55, 0.7, 0.5, 100, 5000), ("rpg_chain_02", 0.8, 0.25, 0.1, 500, 8000), ("creature80_nose", 0.5, 0.5, 1.0, 100, 4500)]),
    # knees, mail, plates and at last the sword on the stone
    "fall": (2.4, 0.8, 1.5, 1, [
        ("bandit_yell_haeldb_2", 0.55, 0.6, 0.0, 60, 5000), ("rpg_item_stone_02", 0.5, 0.9, 0.75, 40, 2500), ("rpg_chain_03", 0.8, 0.6, 0.78, 300, 8000), ("rock_falling", 0.8, 0.5, 0.8, 60, 5000),
        ("rpg_metal_02", 0.6, 0.8, 1.05, 200, 7000), ("rpg_metal_03", 0.7, 0.6, 1.45, 400, 9000), ("rpg_metal_03", 0.8, 0.3, 1.7, 400, 9000),
    ]),
}


def attacked(sound: np.ndarray) -> np.ndarray:
    """The recording from where it is first a quarter as loud as its peak (a breath before): a cue must not come late."""
    first = int(np.argmax(np.abs(sound) > np.abs(sound).max() * 0.25))

    return sound[max(first - int(0.02 * RATE), 0):]


def sound(name: str, variant: int) -> np.ndarray:
    seconds, peak, drive, _, layers = SETS[name]
    length = int(seconds * RATE)
    mix = np.zeros(length)

    for source, pace, gain, delay, low, high in layers:
        layer = fade_edges(filtered(attacked(recording(source, 0.0, pace * JITTER[variant - 1])), low, high), 0.002, 0.04)
        mix += placed(layer / (np.abs(layer).max() + 1e-9), length, int(delay * RATE)) * gain

    generator = np.random.default_rng(7000 + variant)
    wet = outdoor_reverb(saturated(mix, drive), 0.45, 4500.0, 0.08, generator)[: length + int(0.15 * RATE)]

    return normalized(fade_edges(wet, 0.001, 0.12), peak)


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

    for name, (*_, variants, _) in SETS.items():
        names = [f"knight_{name}_{variant}" for variant in range(1, variants + 1)]

        for variant, file_name in enumerate(names, 1):
            made = sound(name, variant)
            write_wav(output_dir / f"{file_name}.wav", made)
            print(f"SOUND {file_name}: {len(made) / RATE:.2f} s, rms {np.sqrt(np.mean(made**2)):.3f}")

        write_randomizer(output_dir / f"knight_{name}.tres", names)


if __name__ == "__main__":
    main()
