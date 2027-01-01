#!/usr/bin/env python3
"""Mixes the sounds of the living mage's magic (ArmorSpells, ArcaneBurst, ArcaneSnare) into art/audio.

As those of the starter spells: every layer is a CC0 recording of art/audio/src (sources in CREDITS.md), cut on its own
hit, filtered to its place and glued by a soft saturation (compose_starter_spells). The burst of the hero's fireball
played too low and said fire; this one is light breaking: a knock in the chest, the crack of the spark, the flowering
of the light and the crystal that hangs.

Requires numpy. python3 tools_src/compose_arcane_sounds.py [OUTPUT_DIR]
"""

import sys
from pathlib import Path

import numpy as np

from compose_sounds import OUTPUT_DIR, write_randomizer, write_wav
from compose_starter_spells import VARIANTS, cut, finished, mixed


def arcane_throw(variant: int) -> np.ndarray:
    """The orb leaves the staff: a heavy breath of light, lower than the hero's darts."""
    body = (
        cut("arcane_whoosh", 0.39, 0.12, 1.0, (110.0, 7000.0), 0.86, 0.34),
        cut("magic_whoosh", 0.25, 0.1, 0.9, (110.0, 6500.0), 0.74, 0.34),
        cut("arcane_whoosh", 0.39, 0.12, 1.0, (110.0, 7500.0), 0.94, 0.32),
    )[variant]
    shine = (("spell_light_7", 0.39), ("spell_light_15", 0.32), ("spell_light_4", 0.42))[variant]

    return finished(
        mixed(
            1.2,
            (0.0, 0.0, body),
            (-5.0, 0.05, cut("boom_low_short", 0.10, 0.06, 0.6, (45.0, 320.0), 1.1, 0.2)),
            (-7.0, 0.03, cut(*shine, 0.05, 1.0, (500.0, 8500.0), 0.92, 0.3)),
        ),
        1.5, -13.5,
    )


def arcane_burst(variant: int) -> np.ndarray:
    """The orb breaks: the knock and the crack at once, then the light opens and its dust hangs."""
    light, hit, pace = (("spell_light_1", 0.63, 0.95), ("spell_light_6", 0.82, 1.0), ("spell_light_11", 0.68, 0.86))[variant]
    spark, spark_hit = (("spell_lightning_1", 0.50), ("spell_lightning_3", 0.64), ("spell_lightning_2", 0.50))[variant]

    return finished(
        mixed(
            2.2,
            (0.0, 0.0, cut("boom_low_short", 0.10, 0.03, 1.0, (30.0, 380.0), 0.9 + 0.05 * variant, 0.34)),
            (-3.0, 0.0, cut("wham_shatter", 0.03, 0.02, 0.9, (90.0, 7500.0), 0.9 + 0.06 * variant, 0.2)),
            (-5.0, 0.0, cut(spark, spark_hit, 0.02, 0.9, (220.0, 7500.0), 1.1, 0.16)),
            (-2.0, 0.0, cut(light, hit, 0.04, 2.0, (150.0, 8500.0), pace, 0.42)),
            (-7.0, 0.02, cut("distant_explosion", 0.04, 0.03, 1.6, (60.0, 1500.0), 1.2, 0.4)),
            (-14.0, 0.14, cut("crystal_swell", 1.25, 0.08, 1.9, (1100.0, 9000.0), 0.96 + 0.05 * variant, 0.6)),
        ),
        2.0, -9.5, 0.8,
    )


def arcane_bind() -> np.ndarray:
    """The light shuts round the shins (ArcaneSnare): it catches low, and two rings of it settle."""
    return finished(
        mixed(
            1.3,
            (0.0, 0.0, cut("boom_low_short", 0.10, 0.02, 0.5, (55.0, 450.0), 1.3, 0.14)),
            (-4.0, 0.0, cut("spell_light_7", 0.39, 0.03, 1.1, (260.0, 8000.0), 0.7, 0.34)),
            (-7.0, 0.11, cut("spell_light_4", 0.42, 0.03, 0.9, (420.0, 8500.0), 1.12, 0.26)),
            (-13.0, 0.05, cut("crystal_swell", 1.25, 0.05, 1.1, (1000.0, 8500.0), 0.8, 0.4)),
        ),
        1.6, -14.0,
    )


# name: how it is made, its spread of pitch and of volume (dB) when played
SOUNDS = {
    "arcane_throw": (arcane_throw, 1.08, 1.5),
    "arcane_burst": (arcane_burst, 1.07, 1.5),
}


def main() -> None:
    output_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    output_dir.mkdir(parents=True, exist_ok=True)

    for name, (make, pitch_spread, volume_spread) in SOUNDS.items():
        for variant in range(VARIANTS):
            write_wav(output_dir / f"{name}_{variant + 1}.wav", make(variant))

        write_randomizer(output_dir / f"{name}.tres", name, VARIANTS, pitch_spread, volume_spread)

    write_wav(output_dir / "arcane_bind.wav", arcane_bind())


if __name__ == "__main__":
    main()
