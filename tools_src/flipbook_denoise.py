"""Tira o grão do render (poucas amostras do Cycles) de um atlas de flipbook da explosão.

Cada quadro passa por uma mediana 3x3 (some o pixel solto) e um borrão gaussiano curto, com a cor
pesada pela opacidade para a borda da nuvem não puxar o preto de fora. Nada atravessa a divisa
entre quadros vizinhos. Só numpy: `tools_src/bake_explosion_flipbooks.py` chama `denoise_atlas`
dentro do Blender ao montar o atlas.

Uso solto, para refiltrar atlas já assados (precisa de Pillow):
    python tools_src/flipbook_denoise.py art/vfx/flipbooks/dust.png [outros.png ...]
"""

import sys

import numpy as np

GRID = 8
BLUR_SIGMA = 1.1
BLUR_RADIUS = 3
NEIGHBOUR_OFFSETS = [(row, column) for row in (0, 1, 2) for column in (0, 1, 2)]


def median_3x3(channel):
    padded = np.pad(channel, 1, mode="edge")
    height, width = channel.shape
    neighbours = [padded[row : row + height, column : column + width] for row, column in NEIGHBOUR_OFFSETS]

    return np.median(np.stack(neighbours), axis=0)


def blur(channel):
    offsets = np.arange(-BLUR_RADIUS, BLUR_RADIUS + 1)
    kernel = np.exp(-(offsets**2) / (2.0 * BLUR_SIGMA**2))
    kernel /= kernel.sum()
    padded = np.pad(channel, BLUR_RADIUS, mode="edge")
    rows = np.apply_along_axis(np.convolve, 0, padded, kernel, mode="valid")

    return np.apply_along_axis(np.convolve, 1, rows, kernel, mode="valid")


def denoise_frame(frame):
    """frame: (lado, lado, 4) de 0 a 1, opacidade reta no canal 3."""
    alpha = blur(median_3x3(frame[..., 3]))
    cleaned = np.empty_like(frame)

    for channel in range(3):
        weighted = blur(median_3x3(frame[..., channel]) * frame[..., 3])
        cleaned[..., channel] = weighted / np.maximum(blur(frame[..., 3]), 1e-4)

    cleaned[..., 3] = alpha

    return np.clip(cleaned, 0.0, 1.0)


def denoise_atlas(atlas):
    """atlas: (GRID * lado, GRID * lado, 4) de 0 a 1. Devolve outro, quadro a quadro."""
    cell = atlas.shape[0] // GRID
    cleaned = np.empty_like(atlas)

    for index in range(GRID * GRID):
        row, column = divmod(index, GRID)
        window = (slice(row * cell, (row + 1) * cell), slice(column * cell, (column + 1) * cell))

        cleaned[window] = denoise_frame(atlas[window])

    return cleaned


def main():
    from PIL import Image

    Image.MAX_IMAGE_PIXELS = None

    for path in sys.argv[1:]:
        atlas = np.asarray(Image.open(path).convert("RGBA")).astype(np.float32) / 255.0
        cleaned = denoise_atlas(atlas)

        Image.fromarray(np.round(cleaned * 255.0).astype(np.uint8), "RGBA").save(path, optimize=True)
        print("sem grão:", path)


if __name__ == "__main__":
    main()
