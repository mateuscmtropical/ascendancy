"""Bakes the skin of the cliffs seen from a few steps away (art/wilds/T_CliffSkin.png).

A tile of rock 8 m wide is carved as a height field: broken faces in three sizes, beds where the wall
steps back, fissures that run down and die out. What the light needs is read from that relief.
r = tone (0.5 is the colour of the cliff), g = where moss holds, b and a = lean of the surface
(right, up; 0.5 is flat). The cliff shader (art/shaders/wilds_ground_color.gdshaderinc) reads it.
Run: python tools_src/bake_cliff_skin.py <output file> [--preview] (numpy and Pillow only).
"""

import sys

import numpy as np
from PIL import Image

SIZE = 1024 if "--small" in sys.argv else 2048
METRES = 8.0
RNG = np.random.default_rng(29)
AXIS = (np.arange(SIZE) + 0.5) / SIZE * METRES
# x to the right, y upward; the image's first row is the top.
X, Y = np.meshgrid(AXIS, METRES - AXIS)


def blur(field, sigma):
    """Wrapping gaussian, in pixels."""
    turns = np.fft.fftfreq(SIZE)
    weight = np.exp(-2.0 * (np.pi * turns * sigma) ** 2)
    return np.fft.ifft2(np.fft.fft2(field) * weight[:, None] * weight[None, :]).real


def noise(sigma_x, sigma_y):
    """Smooth wrapping noise from 0 to 1."""
    turns = np.fft.fftfreq(SIZE)
    down = np.exp(-2.0 * (np.pi * turns * sigma_y) ** 2)
    across = np.exp(-2.0 * (np.pi * turns * sigma_x) ** 2)
    field = np.fft.ifft2(np.fft.fft2(RNG.normal(size=(SIZE, SIZE))) * down[:, None] * across[None, :]).real
    field = (field - field.mean()) / field.std()
    return np.clip(0.5 + field * 0.2, 0.0, 1.0)


def near_cells(columns, rows, jitter):
    """For each pixel, the 25 closest cells of a wrapping grid with a shift per row: number of the
    cell and metres from its dot."""
    width, height = METRES / columns, METRES / rows
    row_shift = RNG.random(rows) * width
    dots_x = (np.arange(columns)[None, :] + 0.5) * width + row_shift[:, None]
    dots_x = dots_x + (RNG.random((rows, columns)) - 0.5) * width * jitter
    dots_y = (np.arange(rows)[:, None] + 0.5) * height + (RNG.random((rows, columns)) - 0.5) * height * jitter
    row = np.floor(Y / height).astype(int)
    for step_y in range(-2, 3):
        r = (row + step_y) % rows
        column = np.floor((X - row_shift[r]) / width).astype(int)
        for step_x in range(-2, 3):
            c = (column + step_x) % columns
            away_x = X - dots_x[r, c]
            away_y = Y - dots_y[r, c]
            away_x -= METRES * np.round(away_x / METRES)
            away_y -= METRES * np.round(away_y / METRES)
            yield r * columns + c, away_x, away_y


def broken_faces(columns, rows, lean, fall, bulge, are_scars):
    """Broken stone: every cell is a leaning plane, a little curved, and the highest one shows, so
    chunks meet in valleys and no face has an outline. are_scars: the lowest one shows instead, a
    hollow with ridges around it, as where a flake came off. Gives the relief and the face."""
    count = columns * rows
    lean_x, lean_y = RNG.uniform(-lean, lean, count), RNG.uniform(-lean, lean * 0.5, count)
    base = RNG.uniform(0.0, bulge, count)
    highest = np.full((SIZE, SIZE), -99.0)
    face = np.zeros((SIZE, SIZE), int)
    for number, away_x, away_y in near_cells(columns, rows, 0.95):
        plane = base[number] + lean_x[number] * away_x + lean_y[number] * away_y
        plane -= fall * (away_x**2 * (columns / METRES) ** 2 + away_y**2 * (rows / METRES) ** 2)
        above = plane > highest
        highest = np.where(above, plane, highest)
        face = np.where(above, number, face)
    return (-highest if are_scars else highest), face


def draw(number, low=0.0, high=1.0):
    """One number per cell, the same all over it."""
    return RNG.uniform(low, high, number.max() + 1)[number]


def ramp(low, high, value):
    share = np.clip((value - low) / (high - low), 0.0, 1.0)
    return share * share * (3.0 - 2.0 * share)


def carve():
    chips, chip = broken_faces(30, 22, 0.3, 0.075, 0.03, True)
    medium, piece = broken_faces(12, 8, 0.3, 0.2, 0.12, True)
    large, face = broken_faces(5, 3, 0.3, 0.5, 0.45, False)
    bite = draw(chip)
    # Some faces are clean, others broken small.
    rough = ramp(0.35, 0.65, draw(face) * 0.6 + noise(150.0, 150.0) * 0.4)
    height = large + medium * (0.45 + 0.55 * rough) + chips * (0.12 + 0.5 * rough)

    # Beds: the wall steps back at a few heights, along a broken line, in stretches.
    levels = (np.arange(6) + RNG.uniform(0.15, 0.85, 6)) / 6.0 * METRES
    wander = (draw(face) - 0.5) * 0.7 + (draw(piece) - 0.5) * 0.24 + (bite - 0.5) * 0.09
    for level in levels:
        above = Y + wander - level
        above -= METRES * np.round(above / METRES)
        shown = ramp(0.42, 0.56, noise(170.0, 60.0))
        height -= shown * 0.16 * ramp(-0.05, 0.02, above) * (1.0 - np.clip(above / 0.9, 0.0, 1.0))
        height -= shown * 0.09 * np.exp(-((above - 0.02) / 0.025) ** 2)

    # Fissures: they run down the wall in short straight bits, open and close, and die out.
    for start in (np.arange(4) + RNG.uniform(0.1, 0.9, 4)) / 4.0 * METRES:
        path = start + (draw(face) - 0.5) * 0.9 + (draw(piece) - 0.5) * 0.3 + (bite - 0.5) * 0.09
        away = X - path
        away -= METRES * np.round(away / METRES)
        length = ramp(0.5, 0.6, noise(200.0, 190.0))
        height -= length * 0.2 * np.exp(-((away / (0.012 + 0.03 * length)) ** 2))
        height -= length * 0.05 * np.where(away > 0.0, np.exp(-away / 0.35), 0.0)

    height += (noise(6.0, 9.0) - 0.5) * 0.014 + (noise(1.8, 2.4) - 0.5) * 0.004
    return height, face, piece, chip


def main():
    height, face, piece, chip = carve()
    pixel = METRES / SIZE
    # A little rounding: broken stone, not cut metal.
    height = blur(height, 1.1)
    lean_x = -(np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2.0 * pixel)
    lean_y = -(np.roll(height, 1, 0) - np.roll(height, -1, 0)) / (2.0 * pixel)
    long = np.sqrt(lean_x**2 + lean_y**2 + 1.0)
    lean_x, lean_y = lean_x / long, lean_y / long

    hollow = sum(np.clip((blur(height, s) - height) / d, 0.0, 1.0) for s, d in ((4, 0.03), (14, 0.08), (44, 0.2))) / 3.0
    edge = np.clip((height - blur(height, 5)) / 0.016, 0.0, 1.0) * ramp(0.42, 0.62, noise(26.0, 20.0))
    tone = 0.5 + (draw(face) - 0.5) * 0.16 + (draw(piece) - 0.5) * 0.12 + (draw(chip) - 0.5) * 0.06
    tone += lean_y * 0.17 + (noise(5.0, 46.0) - 0.5) * 0.16 + (noise(3.0, 3.0) - 0.5) * 0.08
    tone += edge * 0.17 - hollow * 0.62
    moss = np.clip(blur(np.clip(lean_y, 0.0, 1.0), 3) * 1.5 + hollow * 0.8, 0.0, 1.0)
    moss *= ramp(0.44, 0.6, noise(70.0, 60.0) * 0.7 + noise(9.0, 9.0) * 0.3)

    skin = np.stack([tone, moss, lean_x * 0.5 + 0.5, lean_y * 0.5 + 0.5], axis=-1)
    skin = (np.clip(skin, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8)
    Image.fromarray(skin, "RGBA").save(sys.argv[1], optimize=True)

    if "--preview" in sys.argv:
        sun = np.clip(lean_x * -0.45 + lean_y * 0.6 + np.sqrt(np.clip(1 - lean_x**2 - lean_y**2, 0, 1)) * 0.65, 0, 1)
        color = (tone[..., None] * np.array([1.25, 1.17, 1.07])) * (0.35 + 0.85 * sun[..., None])
        color = color * (1 - moss[..., None] * 0.7) + np.array([0.3, 0.4, 0.15]) * moss[..., None] * 0.7
        color = np.clip(color, 0, 1) ** 0.85
        Image.fromarray((color * 255).astype(np.uint8)).resize((1024, 1024), Image.LANCZOS).save(
            sys.argv[1].replace(".png", "_preview.jpg"), quality=88
        )


main()
