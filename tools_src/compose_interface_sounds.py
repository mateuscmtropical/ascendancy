"""Inventory sounds: the bag opening and closing, hovering and choosing a card, equipping and unequipping, switching
tabs. Writes ui_inventory_open, ui_inventory_close, ui_card_hover, ui_card_select, ui_equip, ui_unequip and
ui_tab into art/audio (mono wavs, quiet: they repeat a lot).

The references are the menus the owner plays: Genshin Impact's bag (a soft cloth rustle with a tiny chime on
opening, a dry tick on hover, a rounder click on choosing, a metal clink when a weapon goes on) and Skyrim's
inventory (leather and cloth foley, metal on equip). The cloth is a real CC0 swish and the metal a real CC0 clang
(both already in art/audio/src, credited in CREDITS.md); the chime, ticks and wooden knock are synthesised like the
rest of the menu sounds in compose_sounds.py.

Usage: python tools_src/compose_interface_sounds.py [output_dir]   (default art/audio)
"""

import sys
from pathlib import Path

import numpy as np

from compose_sounds import (
    OUTPUT_DIR,
    RATE,
    band,
    fade_edges,
    filtered,
    interface_tone,
    normalized,
    placed,
    recording,
    shaped_noise,
    sub_drop,
    timeline,
    write_wav,
)


def cloth(name: str, pace: float, low: float, high: float) -> np.ndarray:
    """A CC0 swish (0.13 s) stretched by pace (< 1 slower and longer), band-limited like cloth or leather moving."""
    sound = recording(name, 0.0, pace)

    return fade_edges(filtered(sound, low, high), 0.01, len(sound) / RATE * 0.5)


def metal(name: str, seconds: float, pace: float) -> np.ndarray:
    """The attack of a CC0 metal clang, short, for a buckle or a hilt clinking."""
    sound = recording(name, 0.0, pace)[: int(seconds * RATE)]

    return fade_edges(filtered(sound, 500.0, 9000.0), 0.001, seconds * 0.6)


def tick(hz: float, seconds: float, time_constant: float, generator: np.random.Generator) -> np.ndarray:
    """A small wooden tick: a short sine and a puff of high noise."""
    time = timeline(seconds)
    body = np.sin(2.0 * np.pi * hz * time) * np.exp(-time / time_constant)
    puff = shaped_noise(len(time), band(2000.0, 7000.0, 2.0), generator) * np.exp(-time / (time_constant * 0.4))

    return body + 0.4 * puff


def mixed(parts: list, seconds: float, peak: float) -> np.ndarray:
    """Layers (sound, delay s) laid on one timeline of seconds, normalised to peak."""
    length = int(seconds * RATE)
    total = np.zeros(length)

    for sound, delay in parts:
        total += placed(sound, length, int(delay * RATE))[:length]

    return normalized(fade_edges(total, 0.002, 0.05), peak)


def inventory_open() -> np.ndarray:
    generator = np.random.default_rng(5001)
    chime = interface_tone((784.0, 1175.0), 0.06, 0.1) * 0.35

    return mixed([(cloth("swish_1", 0.5, 250.0, 6000.0), 0.0), (sub_drop(0.15, 130.0, 70.0, 0.05) * 0.5, 0.05), (chime, 0.08)], 0.45, 0.5)


def inventory_close() -> np.ndarray:
    chime = interface_tone((988.0, 659.0), 0.05, 0.1) * 0.3

    return mixed([(chime, 0.0), (cloth("swish_5", 0.55, 200.0, 5000.0), 0.03), (sub_drop(0.12, 100.0, 60.0, 0.04) * 0.5, 0.2)], 0.4, 0.45)


def card_hover() -> np.ndarray:
    return normalized(fade_edges(tick(2600.0, 0.04, 0.006, np.random.default_rng(5003)), 0.0005, 0.01), 0.22)


def card_select() -> np.ndarray:
    generator = np.random.default_rng(5004)
    knock = tick(1250.0, 0.09, 0.02, generator)
    knock[:3528] += sub_drop(0.08, 220.0, 110.0, 0.025) * 0.6

    return normalized(fade_edges(knock, 0.0005, 0.03), 0.4)


def equip() -> np.ndarray:
    chime = interface_tone((988.0, 1319.0), 0.05, 0.12) * 0.3

    return mixed([(cloth("swish_5", 0.8, 300.0, 5000.0), 0.0), (metal("rpg_metal_03", 0.28, 1.25), 0.07), (chime, 0.12)], 0.45, 0.5)


def unequip() -> np.ndarray:
    chime = interface_tone((784.0, 587.0), 0.05, 0.1) * 0.25

    return mixed([(metal("rpg_metal_02", 0.22, 1.5), 0.0), (cloth("swish_1", 0.7, 250.0, 4500.0), 0.05), (chime, 0.1)], 0.4, 0.45)


def tab_switch() -> np.ndarray:
    generator = np.random.default_rng(5007)

    return mixed([(cloth("swish_5", 1.0, 400.0, 6000.0), 0.0), (tick(1700.0, 0.06, 0.012, generator) * 0.6, 0.03)], 0.2, 0.3)


SOUNDS = {
    "ui_inventory_open": inventory_open,
    "ui_inventory_close": inventory_close,
    "ui_card_hover": card_hover,
    "ui_card_select": card_select,
    "ui_equip": equip,
    "ui_unequip": unequip,
    "ui_tab": tab_switch,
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
