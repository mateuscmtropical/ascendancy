"""Gera as texturas da água do mundo gerado (tudo procedural, nada baixado).

Uso: python tools_src/build_water_textures.py
Saída em art/textures/water/:
  water_foam.png      R = ruído de espuma grande, G = ruído fino (ambos sem emenda)
  water_caustics.png  R = rede de cáustica (Voronoi, linhas claras), G = segunda camada
"""

from pathlib import Path

import numpy as np
from PIL import Image

SIZE = 256
OUTPUT = Path(__file__).resolve().parent.parent / "art" / "textures" / "water"


def tiled_voronoi(cells: int, seed: int) -> tuple[np.ndarray, np.ndarray]:
    """Distâncias ao ponto mais perto (f1) e ao segundo mais perto (f2), com emenda."""
    generator = np.random.default_rng(seed)
    points = (np.stack(np.meshgrid(np.arange(cells), np.arange(cells), indexing="ij"), -1)
              + generator.random((cells, cells, 2))) / cells
    axis = (np.arange(SIZE) + 0.5) / SIZE
    pixels = np.stack(np.meshgrid(axis, axis, indexing="ij"), -1)
    distances = []

    for shift_x in (-1, 0, 1):
        for shift_y in (-1, 0, 1):
            shifted = points + np.array([shift_x, shift_y])
            flat = shifted.reshape(-1, 2)
            difference = pixels[:, :, None, :] - flat[None, None, :, :]
            distances.append(np.sqrt((difference ** 2).sum(-1)))

    stacked = np.concatenate(distances, axis=-1)
    stacked.sort(axis=-1)

    return stacked[..., 0] * cells, stacked[..., 1] * cells


def tiled_value_noise(cells: int, seed: int) -> np.ndarray:
    """Ruído de valor suave (cosseno) que fecha a emenda."""
    generator = np.random.default_rng(seed)
    grid = generator.random((cells, cells))
    axis = np.arange(SIZE) / SIZE * cells
    index = np.floor(axis).astype(int)
    fraction = axis - index
    fade = (1 - np.cos(fraction * np.pi)) / 2
    first, second = index % cells, (index + 1) % cells
    top = grid[np.ix_(first, first)] * (1 - fade)[None, :] + grid[np.ix_(first, second)] * fade[None, :]
    bottom = grid[np.ix_(second, first)] * (1 - fade)[None, :] + grid[np.ix_(second, second)] * fade[None, :]

    return top * (1 - fade)[:, None] + bottom * fade[:, None]


def normalized(values: np.ndarray) -> np.ndarray:
    low, high = values.min(), values.max()

    return (values - low) / (high - low)


def foam_channel(cells: int, seed: int) -> np.ndarray:
    first, _ = tiled_voronoi(cells, seed)
    soft = tiled_value_noise(cells * 2, seed + 1) * 0.5 + tiled_value_noise(cells * 4, seed + 2) * 0.5

    return normalized(1.0 - np.clip(first, 0.0, 1.0) * 0.6 + soft * 0.9)


def caustic_channel(cells: int, seed: int) -> np.ndarray:
    first, second = tiled_voronoi(cells, seed)
    edge = np.clip((second - first) * 3.2, 0.0, 1.0)

    return (1.0 - edge) ** 2.2


def save(name: str, red: np.ndarray, green: np.ndarray) -> None:
    blue = np.zeros_like(red)
    stacked = np.stack([red, green, blue], -1)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray((np.clip(stacked, 0, 1) * 255).astype(np.uint8)).save(OUTPUT / name)


def main() -> None:
    save("water_foam.png", foam_channel(3, 11), foam_channel(6, 23))
    save("water_caustics.png", caustic_channel(7, 5), caustic_channel(11, 9))
    print("texturas da água em", OUTPUT)


if __name__ == "__main__":
    main()
