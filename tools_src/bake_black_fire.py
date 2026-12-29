#!/usr/bin/env python3
"""Bakes the fire of Eclipse: a strip of floor that burns, simulated as a fluid.

48 frames of density that close on themselves in time and across, packed as a sheet of 8 by 6
frames of 256 by 160, row 0 of each frame being the floor. Godot imports the sheet as a
Texture2DArray and art/shaders/black_flames.gdshaderinc reads it.

    python3 tools_src/bake_black_fire.py art/vfx/flipbooks/black_fire.png
"""

import sys

import numpy as np
from PIL import Image

SEED = 5
WIDE, HIGH = 384, 256
FRAMES, STEPS = 48, 2
SHEET = (8, 6)
CELL = (256, 160)
# How much the heat rises, how thick the air is, how fast everything climbs, how fast it cools and
# how much the air stirs.
RISE, VISCOSITY, CLIMB, COOLING, STIR = 0.05, 0.10, 3.0, 0.0105, 0.016

X, Y = np.meshgrid(np.arange(WIDE), np.arange(HIGH))
KX = np.fft.rfftfreq(WIDE) * 2 * np.pi
KY = np.fft.fftfreq(HIGH) * 2 * np.pi
LAPLACE = (2 - 2 * np.cos(KX))[None] + (2 - 2 * np.cos(KY))[:, None]
LAPLACE[0, 0] = 1
DAMPED = np.exp(-VISCOSITY * LAPLACE)
SQUARE = np.maximum(np.sin(KX)[None] ** 2 + np.sin(KY)[:, None] ** 2, 1e-3)


def corners(x, y):
    """The four cells around each point: across it goes round, up it does not."""
    left, low = np.floor(x).astype(int), np.floor(y).astype(int)

    return (
        left % WIDE,
        (left % WIDE + 1) % WIDE,
        np.clip(low, 0, HIGH - 1),
        np.clip(np.clip(low, 0, HIGH - 1) + 1, 0, HIGH - 1),
        x - left,
        y - low,
    )


def sample(field, x, y):
    left, right, low, high, across, up = corners(x, y)
    under = field[low, left] * (1 - across) + field[low, right] * across
    over = field[high, left] * (1 - across) + field[high, right] * across

    return under * (1 - up) + over * up


def carried(field, along, up):
    """MacCormack advection, held between the values it came from."""
    back = (X - along, Y - up)
    first = sample(field, *back)
    fixed = first + 0.5 * (field - sample(first, X + along, Y + up))
    left, right, low, high, _, _ = corners(*back)
    around = np.stack([field[low, left], field[low, right], field[high, left], field[high, right]])

    return np.clip(fixed, around.min(0), around.max(0))


def slope(field, axis):
    return (np.roll(field, -1, axis) - np.roll(field, 1, axis)) * 0.5


def without_sources(along, up):
    spread = np.fft.rfft2(slope(along, 1) + slope(up, 0))
    pressure = np.fft.irfft2(-spread / SQUARE, s=(HIGH, WIDE))

    return along - slope(pressure, 1), up - slope(pressure, 0)


def thickened(field):
    return np.fft.irfft2(np.fft.rfft2(field) * DAMPED, s=(HIGH, WIDE))


def simulate():
    """Everything that drives it repeats every FRAMES, so after two rounds the fire does too."""
    rng = np.random.default_rng(SEED)
    heat, along, up = (np.zeros((HIGH, WIDE)) for _ in range(3))
    embers = [
        (k, rng.uniform(0, 6.28), rng.integers(-4, 5), rng.uniform(0.4, 1) / k**0.25)
        for k in range(3, 16)
    ]
    whirls = [
        (
            int(rng.integers(2, 10)),
            rng.uniform(0.015, 0.06),
            rng.uniform(0, 6.28),
            int(rng.integers(1, 4)),
            rng.uniform(0.5, 1),
        )
        for _ in range(16)
    ]
    lid = np.clip((Y - (HIGH - 24)) / 24, 0, 1) ** 2
    ground = np.clip(Y / 40, 0, 1)
    around = 2 * np.pi * X / WIDE
    frames = []

    for frame in range(3 * FRAMES):
        for step in range(STEPS):
            phase = 2 * np.pi * ((frame + step / STEPS) % FRAMES) / FRAMES
            floor = sum(a * np.sin(k * around[0] + p + w * phase) for k, p, w, a in embers)
            floor = 0.60 + 0.40 * np.tanh(floor * 0.9)
            heat = np.maximum(heat, np.exp(-(((Y - 5) / 4.0) ** 2)) * floor[None])
            up += RISE * heat

            for k, tall, start, speed, force in whirls:
                turn = tall * Y - speed * phase * 3
                side = np.cos(k * around + start) * np.cos(turn) * 0.5
                along += STIR * force * ground * side
                up += STIR * force * ground * np.sin(k * around + start) * np.sin(turn) * 0.3

            up *= 0.985 * (1 - lid * 0.3)
            along *= 0.985 * (1 - lid * 0.5)
            up[:2] = 0
            along, up = without_sources(along, up)
            along, up = thickened(along), thickened(up)
            flow = (along, up + CLIMB * np.clip(Y / 10, 0.4, 1))
            along, up, heat = (carried(field, *flow) for field in (along, up, heat))
            beside = np.roll(heat, 1, 1) + np.roll(heat, -1, 1) - 2 * heat
            heat = np.maximum(heat + 0.10 * beside - COOLING, 0) * (1 - lid * 0.3)

        if frame >= 2 * FRAMES:
            frames.append(heat.copy())

    return np.stack(frames).astype("f4")


def pack(frames):
    frames = frames[:, 6:]
    frames = (np.roll(frames, 1, 1) + 2 * frames + np.roll(frames, -1, 1)) / 4
    frames[:, 0] = frames[:, 1] = frames[:, 2]
    round_it = np.concatenate([frames] * 3, 2)
    wide, high = CELL
    sheet = np.zeros((SHEET[1] * high, SHEET[0] * wide), "u1")

    for index, frame in enumerate(round_it):
        small = Image.fromarray(frame).resize((wide * 3, high), Image.LANCZOS)
        row, column = divmod(index, SHEET[0])
        spot = np.s_[row * high : (row + 1) * high, column * wide : (column + 1) * wide]
        sheet[spot] = np.clip(np.asarray(small)[:, wide : 2 * wide] * 255, 0, 255)

    return Image.fromarray(sheet)


if __name__ == "__main__":
    pack(simulate()).save(sys.argv[1], optimize=True)
