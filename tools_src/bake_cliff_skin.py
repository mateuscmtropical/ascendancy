"""Bakes the skin of the cliffs seen from a few steps away (art/wilds/T_CliffSkin.png).

A tile of rock 8 m wide is carved as a height field: beds of stone cut by joints into blocks, each
block with its own lean, smaller breaks inside, edges chipped by angular flakes, some joints open
into cracks and others closed. What the light needs is read from that relief.
r = tone (0.5 is the colour of the cliff), g = where moss holds, b and a = lean of the surface
(right, up; 0.5 is flat). The cliff shader (art/shaders/wilds_ground_color.gdshaderinc) reads it.
Run: python tools_src/bake_cliff_skin.py <output file> [--preview] (numpy and Pillow only).
"""

import sys

import numpy as np
from PIL import Image

SIZE = 2048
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


def blocks(columns, rows, jitter_x, jitter_y, flatness, shift_x=0.0, shift_y=0.0):
    """Wrapping cells: number of the cell, metres to its nearest joint, the neighbour across it and
    the way from the middle of the cell. flatness > 1 makes lying cells."""
    width, height = METRES / columns, METRES / rows
    row_shift = RNG.random(rows) * width
    dots_x = (np.arange(columns)[None, :] + 0.5) * width + row_shift[:, None]
    dots_x = dots_x + (RNG.random((rows, columns)) - 0.5) * width * jitter_x
    dots_y = (np.arange(rows)[:, None] + 0.5) * height + (RNG.random((rows, columns)) - 0.5) * height * jitter_y
    at_x, at_y = X + shift_x, Y + shift_y
    row = np.floor(at_y / height).astype(int)
    near = []
    for step_y in range(-2, 3):
        there_row = row + step_y
        r = there_row % rows
        column = np.floor((at_x - row_shift[r]) / width).astype(int)
        for step_x in range(-2, 3):
            c = (column + step_x) % columns
            away_x = dots_x[r, c] - at_x
            away_x = away_x - METRES * np.round(away_x / METRES)
            away_y = (dots_y[r, c] - at_y)
            away_y = (away_y - METRES * np.round(away_y / METRES)) * flatness
            near.append((r * columns + c, away_x, away_y))
    number = np.stack([n[0] for n in near])
    away_x = np.stack([n[1] for n in near])
    away_y = np.stack([n[2] for n in near])
    span = away_x**2 + away_y**2
    first = span.argmin(0)[None]
    mine = np.take_along_axis(number, first, 0)[0]
    mine_x = np.take_along_axis(away_x, first, 0)[0]
    mine_y = np.take_along_axis(away_y, first, 0)[0]
    joint_x, joint_y = away_x - mine_x, away_y - mine_y
    length = np.sqrt(joint_x**2 + joint_y**2)
    to_joint = ((away_x + mine_x) * 0.5 * joint_x + (away_y + mine_y) * 0.5 * joint_y) / np.maximum(length, 1e-6)
    to_joint = np.where(number == mine, 99.0, to_joint)
    closest = to_joint.argmin(0)[None]
    other = np.take_along_axis(number, closest, 0)[0]
    return mine, np.take_along_axis(to_joint, closest, 0)[0], other, -mine_x, -mine_y / flatness


def draw(number, low=0.0, high=1.0):
    """One number per cell, the same all over it."""
    return RNG.uniform(low, high, number.max() + 1)[number]


def pair(mine, other, salt):
    """One number per joint, the same on both sides of it."""
    low, high = np.minimum(mine, other), np.maximum(mine, other)
    return np.modf(np.abs(np.sin(low * 12.9898 + high * 78.233 + salt)) * 43758.5453)[0]


def ramp(low, high, value):
    share = np.clip((value - low) / (high - low), 0.0, 1.0)
    return share * share * (3.0 - 2.0 * share)


def carve():
    flake, flake_edge, _, flake_x, flake_y = blocks(38, 46, 0.9, 0.9, 1.1)
    crumb = blocks(110, 130, 0.9, 0.9, 1.0)[0]
    bite = draw(flake) * 0.72 + draw(crumb) * 0.28

    big, big_edge, big_other, big_x, big_y = blocks(5, 7, 0.95, 0.7, 1.35)
    big_edge = big_edge + (bite - 0.5) * 0.12
    height = draw(big, 0.0, 0.3) + draw(big, -0.24, 0.24) * big_x + draw(big, -0.32, 0.1) * big_y
    open_joint = pair(big, big_other, 3.0)
    height -= 0.12 * (1.0 - np.clip(big_edge / 0.13, 0.0, 1.0))
    height -= 0.22 * (1.0 - ramp(0.0, 0.03, big_edge - 0.03 * open_joint)) * (open_joint > 0.42)

    small, small_edge, small_other, small_x, small_y = blocks(13, 15, 0.95, 0.8, 1.2)
    small_edge = small_edge + (bite - 0.5) * 0.07
    in_pieces = draw(big) > 0.3
    height += in_pieces * (
        draw(small, 0.0, 0.09) + draw(small, -0.2, 0.2) * small_x + draw(small, -0.24, 0.12) * small_y
    )
    joint = pair(small, small_other, 9.0)
    height -= in_pieces * (joint > 0.35) * 0.035 * (1.0 - np.clip(small_edge / 0.05, 0.0, 1.0))
    height -= in_pieces * (joint > 0.72) * 0.07 * (1.0 - ramp(0.0, 0.014, small_edge))

    # Beds: thin steps that cross a block and stop at its joint.
    thick = draw(big, 0.2, 0.46)
    bed = (Y % METRES + big_x * draw(big, -0.16, 0.16) + (bite - 0.5) * 0.035) / thick + draw(big, 0.0, 9.0)
    climb = np.modf(bed)[0]
    has_beds = draw(big) > 0.38
    bed_out = np.modf(np.abs(np.sin(np.floor(bed) * 3.7 + big * 5.1)) * 991.7)[0]
    height += has_beds * (0.035 * bed_out + 0.03 * climb - 0.05 * (1.0 - ramp(0.0, 0.1, climb)))

    height += draw(flake, -0.1, 0.1) * flake_x + draw(flake, -0.12, 0.08) * flake_y
    height += (noise(5.0, 7.0) - 0.5) * 0.012 + (noise(1.6, 2.2) - 0.5) * 0.004
    return height, big, small, flake, bite


def main():
    height, big, small, flake, bite = carve()
    pixel = METRES / SIZE
    # A little rounding: broken stone, not cut metal.
    height = blur(height, 1.1)
    lean_x = -(np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2.0 * pixel)
    lean_y = -(np.roll(height, 1, 0) - np.roll(height, -1, 0)) / (2.0 * pixel)
    long = np.sqrt(lean_x**2 + lean_y**2 + 1.0)
    lean_x, lean_y = lean_x / long, lean_y / long

    hollow = sum(np.clip((blur(height, s) - height) / d, 0.0, 1.0) for s, d in ((4, 0.03), (14, 0.08), (44, 0.2))) / 3.0
    edge = np.clip((height - blur(height, 5)) / 0.016, 0.0, 1.0) * ramp(0.42, 0.62, noise(26.0, 20.0))
    tone = 0.5 + (draw(big) - 0.5) * 0.2 + (draw(small) - 0.5) * 0.13 + (draw(flake) - 0.5) * 0.07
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
