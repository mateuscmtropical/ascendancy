"""Polished marble for the gallery of the keep (build_dungeon_kit_gallery.py): art/dungeons/marble.png, 512 px that close on
themselves. Clouds of gray, a few dark veins that wander and branch, and hair-thin pale ones across them; the colour of
each stone comes from its vertices.

Usage: python tools_src/paint_marble.py [out.png]
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image

SIZE = 512
OUT = Path(__file__).resolve().parents[1] / "art/dungeons/marble.png"


def clouds(random: np.random.Generator, steep: float, widest: float) -> np.ndarray:
    """Noise that repeats: white noise with its small spots held back; widest, the largest of them, in parts of the side."""
    down, across = np.meshgrid(np.fft.fftfreq(SIZE) * SIZE, np.fft.fftfreq(SIZE) * SIZE, indexing="ij")
    often = np.hypot(down, across)
    weight = np.where(often < widest, 0.0, 1.0 / np.maximum(often, 1.0) ** steep)
    made = np.fft.ifft2(np.fft.fft2(random.normal(0.0, 1.0, (SIZE, SIZE))) * weight).real

    return made / made.std()


def bent(field: np.ndarray, down: np.ndarray, across: np.ndarray) -> np.ndarray:
    """The field as seen through water: read a little aside of each place."""
    y, x = np.mgrid[0:SIZE, 0:SIZE]
    row, column = (y + down) % SIZE, (x + across) % SIZE
    top, left = np.floor(row).astype(int), np.floor(column).astype(int)
    low, right = row - top, column - left
    rows, columns = (top % SIZE, (top + 1) % SIZE), (left % SIZE, (left + 1) % SIZE)

    return (field[rows[0], columns[0]] * (1 - right) + field[rows[0], columns[1]] * right) * (1 - low) + (field[rows[1], columns[0]] * (1 - right) + field[rows[1], columns[1]] * right) * low


def veins(random: np.random.Generator, steep: float, widest: float, thin: float, sway: float) -> np.ndarray:
    """Where a field goes through nothing it leaves a line: as thin as the field is steep there."""
    lines = bent(clouds(random, steep, widest), clouds(random, 2.0, 2.0) * sway, clouds(random, 2.0, 2.0) * sway)

    return np.exp(-np.abs(lines) / thin) * np.clip(0.55 + 0.45 * clouds(random, 2.2, 1.0), 0.0, 1.0)


def main() -> None:
    random = np.random.default_rng(23)
    stone = 0.86 + 0.045 * clouds(random, 1.9, 1.0) + 0.012 * clouds(random, 0.7, 20.0)
    dark, pale = veins(random, 2.3, 2.0, 0.055, 16.0), veins(random, 2.0, 4.0, 0.030, 9.0)
    stone = stone * (1.0 - 0.46 * dark) + 0.10 * pale
    # the veins are a little green, the stone a little warm
    hue = np.stack([1.0 - 0.05 * dark, 0.99 - 0.01 * dark, 0.965 - 0.02 * dark], -1)
    picture = np.clip(stone[..., None] * hue, 0.0, 1.0)
    Image.fromarray((picture * 255.0).astype(np.uint8)).save(Path(sys.argv[1]) if len(sys.argv) > 1 else OUT, optimize=True)


if __name__ == "__main__":
    main()
