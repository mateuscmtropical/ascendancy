"""Mede a folga vazia em volta da nuvem em cada quadro dos flipbooks (art/vfx/flipbooks).

O quad da explosão é enorme e quase todo vazio: no começo a bola de fogo ocupa menos de um décimo
dele. O shader (flipbook_smoke.gdshader, frame_margins) encolhe o quad até onde há nuvem, e a placa
de vídeo não faz conta em ponto que não aparece.

Uso, depois de refazer um atlas à mão (bake_explosion_flipbooks.py já chama sozinho):
    python tools_src/flipbook_margins.py

Saída: <nome>_margins.png, um ponto por quadro, RGBA = folga da esquerda, de cima, da direita e de
baixo, em partes do lado do quadro, sempre arredondada para menos.
"""

import os

import numpy as np

GRID = 8
# ALPHA_FLOOR do shader: até aqui não há nuvem.
EMPTY_ALPHA = 0.039
# Os mips que o shader lê (COARSEST_MIP): neles a nuvem se espalha para os lados.
MIPS = 4


def used_rect(alpha):
    """(esquerda, cima, direita, baixo) da nuvem, de 0 a 1, contando o espalhar dos mips e do filtro."""
    size = alpha.shape[0]
    rects = []

    for mip in range(MIPS):
        rows, columns = np.where(alpha > EMPTY_ALPHA)

        if len(rows):
            texels = alpha.shape[0]
            rects.append(
                (
                    (columns.min() - 0.5) / texels,
                    (rows.min() - 0.5) / texels,
                    (columns.max() + 1.5) / texels,
                    (rows.max() + 1.5) / texels,
                )
            )

        alpha = alpha.reshape(size >> mip + 1, 2, size >> mip + 1, 2).mean(axis=(1, 3))

    if not rects:
        return 0.5, 0.5, 0.5, 0.5

    rects = np.array(rects)

    return (*rects[:, :2].min(axis=0), *rects[:, 2:].max(axis=0))


def margins_of(atlas_alpha):
    """Imagem de 64x1 pontos RGBA (0 a 1) com as folgas de cada quadro do atlas (linha 0 em cima)."""
    cell = atlas_alpha.shape[0] // GRID
    margins = np.zeros((1, GRID * GRID, 4), dtype=np.float32)

    for index in range(GRID * GRID):
        row, column = divmod(index, GRID)
        frame = atlas_alpha[row * cell : (row + 1) * cell, column * cell : (column + 1) * cell]
        left, top, right, bottom = used_rect(frame)

        margins[0, index] = np.clip([left, top, 1.0 - right, 1.0 - bottom], 0.0, 1.0)

    return np.floor(margins * 255.0) / 255.0


def main():
    from PIL import Image

    folder = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "art", "vfx", "flipbooks")

    for name in ["fireball", "mushroom", "smoke"]:
        atlas = np.asarray(Image.open(os.path.join(folder, name + ".png")).convert("RGBA"))
        margins = margins_of(atlas[..., 3] / 255.0)
        kept = (1.0 - margins[0, :, 0] - margins[0, :, 2]) * (1.0 - margins[0, :, 1] - margins[0, :, 3])

        Image.fromarray(np.rint(margins * 255.0).astype(np.uint8), "RGBA").save(
            os.path.join(folder, name + "_margins.png")
        )
        print("%s: sobra do quad %.0f%% no começo, %.0f%% em média" % (name, kept[0] * 100, kept.mean() * 100))


if __name__ == "__main__":
    main()
