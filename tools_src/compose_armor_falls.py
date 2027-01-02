"""The crash of a living armour going down (LivingArmorModel.fall_sound): an empty shell of steel on flagstones, heard the
moment its body meets the floor. The weight is low and short, since there is nobody inside; the plates knock after it, one
of them comes down twice, the mail settles, and what it held rings on the stone.

Every layer is a CC0 recording already in art/audio/src (credited in CREDITS.md), laid as tools_src/compose_knight_sounds.py
lays those of the knight; there is no voice in any of them. Writes armor_fall_1.wav to armor_fall_4.wav and the
AudioStreamRandomizer armor_fall.tres into art/audio/creatures.

Usage: python tools_src/compose_armor_falls.py [output_dir]   (default art/audio/creatures)
"""

import sys
from pathlib import Path

import numpy as np

import compose_knight_sounds as knight
from compose_sounds import OUTPUT_DIR, RATE, write_wav

NAME = "armor_fall"
# what a row means is told over the sets of the knight
FALL = (0.8, 1.5, [
    # flat on the breastplate: the weight, all the plates, and the sword after them
    (1.25, [("punch_heavy_1", 0, 0, 0.75, 0.9, 0.0, 40, 600), ("rpg_metal_02", 0, 0, 0.72, 0.9, 0.0, 220, 9000), ("rpg_chain_03", 0.05, 0.4, 0.8, 0.35, 0.05, 500, 9000), ("rpg_metal_03", 0.08, 0.3, 0.85, 0.45, 0.17, 350, 9000), ("steel", 31, 0.6, 0.9, 0.2, 0.19, 500, 11000), ("rpg_item_misc_03", 0, 0, 0.7, 0.16, 0.44, 400, 6000)]),
    # on the back, the helmet last
    (1.1, [("cannon_blast", 0, 0.2, 1.3, 0.7, 0.0, 45, 520), ("rpg_metal_03", 0.08, 0, 0.6, 0.9, 0.0, 200, 8000), ("rock_breaking", 0, 0.1, 0.7, 0.3, 0.0, 150, 4000), ("rpg_chain_01", 0, 0.4, 0.75, 0.35, 0.1, 500, 9000), ("rpg_metal_02", 0.1, 0.2, 1.0, 0.5, 0.24, 400, 10000), ("steel", 32, 0.45, 1.25, 0.13, 0.3, 700, 12000)]),
    # on its side: a shoulder, then the rest of it, and the blade along the stones
    (1.35, [("punch_heavy_3", 0, 0, 0.85, 0.6, 0.0, 45, 600), ("rpg_metal_02", 0.12, 0.3, 0.6, 0.7, 0.0, 200, 8000), ("punch_heavy_2", 0, 0, 0.8, 0.8, 0.13, 50, 900), ("rpg_metal_03", 0.02, 0.3, 0.7, 0.8, 0.13, 250, 9000), ("rpg_chain_02", 0, 0.3, 0.7, 0.35, 0.2, 500, 9000), ("steel", 33, 0.7, 0.7, 0.2, 0.22, 350, 9000), ("rpg_item_stone_02", 0, 0.3, 0.8, 0.2, 0.42, 200, 5000)]),
    # in a heap: many small plates, hardly any weight
    (1.0, [("punch_heavy_2", 0, 0, 1.0, 0.7, 0.0, 60, 800), ("rpg_metal_03", 0.08, 0.2, 0.95, 0.8, 0.0, 300, 10000), ("rpg_item_misc_03", 0, 0, 0.8, 0.5, 0.06, 400, 9000), ("rpg_metal_02", 0.3, 0.3, 0.85, 0.7, 0.1, 300, 10000), ("rpg_chain_03", 0, 0.3, 1.0, 0.45, 0.2, 600, 10000), ("steel", 34, 0.4, 1.4, 0.12, 0.27, 800, 12000)]),
])


def main() -> None:
    output_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR / "creatures"
    knight.SETS[NAME] = FALL
    names = [f"{NAME}_{variant}" for variant in range(1, len(FALL[2]) + 1)]
    sounds = [knight.sound(NAME, variant) for variant in range(1, len(names) + 1)]

    for file_name, made in zip(names, sounds):
        write_wav(output_dir / f"{file_name}.wav", made)
        print(f"SOUND {file_name}: {len(made) / RATE:.2f} s, rms {np.sqrt(np.mean(made**2)):.3f}")

    print("LIKENESS {}: mean {:.2f}, most {:.2f}".format(NAME, *knight.likeness(sounds)))
    knight.write_randomizer(output_dir / f"{NAME}.tres", names, "creatures")


if __name__ == "__main__":
    main()
