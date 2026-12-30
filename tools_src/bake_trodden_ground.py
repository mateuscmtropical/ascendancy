"""Trodden earth of a camp or a halt beside the road (features/road/trodden_ground.gd): packed dirt with a ragged edge,
pebbles, footprints and flattened straw. Writes art/road/T_trodden_*.png. Run: python tools_src/bake_trodden_ground.py"""

import math
from pathlib import Path

import numpy as np
from PIL import Image

SIDE = 1024
OUT = Path(__file__).resolve().parent.parent / "art" / "road"
SHADOW, LIGHT = np.array([0.42, 0.29, 0.17]), np.array([0.66, 0.49, 0.31])
STRAW = np.array([[0.72, 0.66, 0.32], [0.52, 0.55, 0.22], [0.8, 0.72, 0.45]])
STONE = np.array([[0.55, 0.52, 0.48], [0.68, 0.63, 0.56], [0.45, 0.41, 0.38]])
random = np.random.default_rng(11)


def noise(cells: int) -> np.ndarray:
    """Smooth value noise in 0..1, `cells` lumps a side."""
    coarse = random.random((cells + 3, cells + 3))
    at = np.linspace(0, cells, SIDE, endpoint=False)
    whole, part = at.astype(int), at % 1.0
    part = part * part * (3 - 2 * part)
    rows = coarse[whole] * (1 - part)[:, None] + coarse[whole + 1] * part[:, None]

    return rows[:, whole] * (1 - part)[None] + rows[:, whole + 1] * part[None]


def smooth(low: float, high: float, value: np.ndarray) -> np.ndarray:
    share = np.clip((value - low) / (high - low), 0, 1)

    return share * share * (3 - 2 * share)


axis = (np.arange(SIDE) + 0.5) / SIDE * 2 - 1
east, south = np.meshgrid(axis, axis)
far = np.hypot(east, south)
lumps = noise(6) * 0.5 + noise(14) * 0.3 + noise(37) * 0.2
grain = noise(90) * 0.5 + noise(220) * 0.5
height = lumps * 0.5 + grain * 0.12
color = SHADOW + (LIGHT - SHADOW) * np.clip(lumps * 1.1 + (grain - 0.5) * 0.5, 0, 1)[..., None]
worn = 1 - smooth(0.62, 0.9, far + (lumps - 0.5) * 0.5 + (grain - 0.5) * 0.14)


def oval(at, long: float, wide: float, turn: float):
    """Patch of pixels around `at` (in -1..1) and how deep inside the oval each is (0 at the rim, 1 in the middle)."""
    reach = max(long, wide) * 1.05
    low = np.clip(((np.array(at) - reach + 1) / 2 * SIDE).astype(int), 0, SIDE - 1)
    high = np.clip(((np.array(at) + reach + 1) / 2 * SIDE).astype(int) + 1, 1, SIDE)
    area = (slice(low[1], high[1]), slice(low[0], high[0]))
    x, y = east[area] - at[0], south[area] - at[1]
    along, across = x * math.cos(turn) + y * math.sin(turn), -x * math.sin(turn) + y * math.cos(turn)

    return area, np.clip(1 - (along / long) ** 2 - (across / wide) ** 2, 0, 1)


for _ in range(70):  # boots
    turn, away = random.uniform(0, math.tau), random.uniform(0.12, 0.72)
    middle, facing = np.array([math.cos(turn), math.sin(turn)]) * away, random.uniform(0, math.tau)

    for ahead, long, wide in ((0.018, 0.026, 0.016), (-0.022, 0.014, 0.013)):
        area, deep = oval(middle + np.array([math.cos(facing), math.sin(facing)]) * ahead, long, wide, facing)
        height[area] -= 0.1 * smooth(0, 0.4, deep)
        color[area] *= 1 - 0.16 * smooth(0, 0.5, deep)[..., None]

for _ in range(420):  # pebbles
    turn, away, size = random.uniform(0, math.tau), math.sqrt(random.uniform(0, 0.8)), random.uniform(0.003, 0.011)
    area, deep = oval(np.array([math.cos(turn), math.sin(turn)]) * away, size, size * random.uniform(0.6, 1), turn * 3)
    share = smooth(0, 0.3, deep)[..., None]
    height[area] += 0.16 * np.sqrt(deep)
    color[area] += (STONE[random.integers(3)] * (0.75 + 0.35 * deep[..., None]) - color[area]) * share

for _ in range(1500):  # straw and flattened grass, thicker towards the edge
    turn, away = random.uniform(0, math.tau), random.uniform(0.05, 1) ** 0.6 * 0.93
    middle = np.array([math.cos(turn), math.sin(turn)]) * away
    area, deep = oval(middle, random.uniform(0.018, 0.05), 0.0022, turn + random.normal(0, 0.7))
    share = smooth(0, 0.3, deep)[..., None]
    color[area] += (STRAW[random.integers(3)] * random.uniform(0.7, 1.05) - color[area]) * share
    height[area] += 0.05 * deep
    worn[area] = np.maximum(worn[area], share[..., 0] * float(away < 0.9))

worn *= 1 - smooth(0.93, 0.99, far)
down, right = np.gradient(height * SIDE / 34)
normal = np.dstack([-right, down, np.ones_like(height)])
normal /= np.linalg.norm(normal, axis=2, keepdims=True)
Image.fromarray((np.dstack([np.clip(color, 0, 1), worn]) * 255).astype(np.uint8)).save(OUT / "T_trodden_BaseColor.png", optimize=True)
Image.fromarray(((normal * 0.5 + 0.5) * 255).astype(np.uint8)).save(OUT / "T_trodden_Normal.png", optimize=True)
