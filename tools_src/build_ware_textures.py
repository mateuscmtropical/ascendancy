"""Relief and roughness for what Glasshaven's shops sell: woven cloth and the smooth, slightly pitted skin of bread, fruit
and leather. Colour comes from the vertices, so one pair of maps serves every ware. Seamless, 256 px.

    python tools_src/build_ware_textures.py"""

from pathlib import Path

import numpy as np
from PIL import Image

OUTPUT_DIR = Path(__file__).resolve().parent.parent / "art" / "materials" / "wares"
SIZE = 256
THREADS = 32


def smooth_noise(cells: int, seed: int) -> np.ndarray:
    """Value noise that repeats at the borders, 0 to 1."""
    grid = np.random.default_rng(seed).random((cells, cells))
    spots = np.arange(SIZE) * cells / SIZE
    low = spots.astype(int)
    share = spots - low
    share = share * share * (3.0 - 2.0 * share)
    high = (low + 1) % cells
    rows = grid[low] * (1.0 - share[:, None]) + grid[high] * share[:, None]

    return rows[:, low] * (1.0 - share) + rows[:, high] * share


def weave() -> tuple:
    """Plain weave: each thread rises over one and dives under the next; some are thicker than others."""
    spots = (np.arange(SIZE) + 0.5) / SIZE * THREADS
    down, across = np.meshgrid(spots, spots, indexing="ij")
    warp = np.sin(np.pi * (across % 1.0)) * (0.55 + 0.45 * np.sin(np.pi * (down + np.floor(across))))
    weft = np.sin(np.pi * (down % 1.0)) * (0.55 - 0.45 * np.sin(np.pi * (across + np.floor(down))))
    thick = 0.75 + 0.5 * np.random.default_rng(4).random((2, THREADS))
    height = np.maximum(warp * thick[0][np.floor(across).astype(int)], weft * thick[1][np.floor(down).astype(int)])

    return height * 0.8 + 0.2 * smooth_noise(16, 5), 0.98 - 0.16 * height, 2.2


def skin() -> tuple:
    """Soft lumps with small pits: crust, peel, leather."""
    lumps = 0.5 * smooth_noise(12, 1) + 0.3 * smooth_noise(32, 2) + 0.2 * smooth_noise(64, 3)
    pits = np.clip((smooth_noise(48, 7) - 0.72) * 3.5, 0.0, 1.0)

    return lumps - 0.5 * pits, 0.48 + 0.34 * smooth_noise(16, 8) + 0.18 * pits, 3.5


def save(name: str, height: np.ndarray, roughness: np.ndarray, depth: float) -> None:
    right = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * depth * 0.5
    up = (np.roll(height, 1, 0) - np.roll(height, -1, 0)) * depth * 0.5
    normal = np.stack([-right, -up, np.ones_like(height)], -1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    Image.fromarray(np.uint8(normal * 127.5 + 127.5)).save(OUTPUT_DIR / f"T_{name}_Normal.png", optimize=True)
    Image.fromarray(np.uint8(np.clip(roughness, 0, 1) * 255)).save(OUTPUT_DIR / f"T_{name}_Roughness.png", optimize=True)


if __name__ == "__main__":
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    save("Weave", *weave())
    save("Skin", *skin())
