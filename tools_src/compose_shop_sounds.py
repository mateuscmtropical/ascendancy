"""Sounds of the village economy: the shop door bell (open/close), the coin clink, buying, selling, picking up what a
creature left and the level-up chime. The coins are CC0 recordings ("80 CC0 RPG SFX" by rubberduck, trimmed into
art/audio/src/rpg_item_*.wav, credited in CREDITS.md): a coin is a real object, so it is recorded, not synthesised.
The bell, the chime and the level-up arpeggio are synthesised with compose_sounds.py's tools (fantasy, not a real
object). Placeholder for the level-up: a proper fanfare from the music AI can replace level_up.wav later.

Usage: python tools_src/compose_shop_sounds.py [output_dir]   (default art/audio)
"""

import sys
from pathlib import Path

import numpy as np

from compose_sounds import (
    OUTPUT_DIR,
    RATE,
    fade_edges,
    interface_tone,
    normalized,
    recording,
    struck_bell,
    timeline,
    write_wav,
)

UI_PEAK = 0.5


def mixed(*layers: tuple) -> np.ndarray:
    """(sound, start seconds, gain) layers summed into one buffer as long as the last one ends."""
    length = max(len(sound) + int(start * RATE) for sound, start, _gain in layers)
    total = np.zeros(length)

    for sound, start, gain in layers:
        offset = int(start * RATE)
        total[offset:offset + len(sound)] += sound * gain

    return total


def clipped(sound: np.ndarray, seconds: float) -> np.ndarray:
    return fade_edges(sound[:int(seconds * RATE)], 0.001, 0.05)


def door_bell(notes: tuple, ring: float) -> np.ndarray:
    """The little bell over a shop door: one bright bronze strike per note, the second a beat later."""
    time = timeline(1.0)
    strikes = [(struck_bell(hz, time, ring), index * 0.09, 1.0 - 0.3 * index) for index, hz in enumerate(notes)]

    return normalized(fade_edges(mixed(*strikes), 0.001, 0.3), UI_PEAK)


def coin() -> np.ndarray:
    return normalized(clipped(recording("rpg_item_coins_01"), 0.4), UI_PEAK)


def shop_buy() -> np.ndarray:
    """Coins counted onto the counter, then a soft rising chime: done."""
    coins = clipped(recording("rpg_item_coins_02"), 0.6)
    chime = interface_tone((784.0, 1175.0), 0.08, 0.2)

    return normalized(mixed((coins, 0.0, 1.0), (chime, 0.12, 0.45)), UI_PEAK)


def shop_sell() -> np.ndarray:
    """Coins dropped into the player's purse, deeper and fuller than buying."""
    coins = clipped(recording("rpg_item_coins_03", pace=0.9), 0.55)
    chime = interface_tone((1047.0, 1319.0), 0.07, 0.25)

    return normalized(mixed((coins, 0.0, 1.0), (chime, 0.1, 0.4)), UI_PEAK)


def loot_pickup() -> np.ndarray:
    """A light pop of the item into the bag and a small bright chime."""
    pop = clipped(recording("rpg_item_misc_03"), 0.3)
    chime = interface_tone((1568.0, 2093.0), 0.05, 0.3)

    return normalized(mixed((pop, 0.0, 0.8), (chime, 0.03, 0.5)), 0.45)


def level_up() -> np.ndarray:
    """Rising bell arpeggio (C major up to the octave) over a held fifth, with a soft shimmer on top."""
    time = timeline(1.8)
    notes = (523.25, 659.25, 783.99, 1046.5)
    arpeggio = [(struck_bell(hz, time, 0.6), index * 0.11, 0.8) for index, hz in enumerate(notes)]
    pad = (np.sin(2.0 * np.pi * 261.63 * time) + 0.6 * np.sin(2.0 * np.pi * 392.0 * time)) * np.exp(-time / 0.9)
    shimmer = np.sin(2.0 * np.pi * 2093.0 * time) * np.sin(np.pi * np.clip(time / 0.9, 0.0, 1.0)) ** 2

    return normalized(fade_edges(mixed(*arpeggio, (pad, 0.0, 0.25), (shimmer, 0.35, 0.12)), 0.002, 0.4), 0.6)


SOUNDS = {
    "shop_open": lambda: door_bell((1318.5, 1568.0), 0.35),
    "shop_close": lambda: door_bell((1568.0, 1318.5), 0.25),
    "coin": coin,
    "shop_buy": shop_buy,
    "shop_sell": shop_sell,
    "loot_pickup": loot_pickup,
    "level_up": level_up,
}


def main() -> None:
    output_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    output_dir.mkdir(parents=True, exist_ok=True)

    for name, make in SOUNDS.items():
        sound = make()
        write_wav(output_dir / f"{name}.wav", sound)
        print(f"SOUND {name}: {len(sound) / RATE:.2f} s")


if __name__ == "__main__":
    main()
