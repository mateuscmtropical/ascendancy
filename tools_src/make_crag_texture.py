"""Tileable painted texture of layered rock (the crag of build_destructibles.py): wavy horizontal beds, each with a
light upper lip, a dark undercut and staggered upright joints. Our own work, no source image.

Usage: python tools_src/make_crag_texture.py   (writes art/town/textures/T_Crag_BaseColor.png)
"""

from pathlib import Path

import numpy as np
from PIL import Image

SIDE = 1024
BEDS = 7
JOINTS_PER_BED = 4
SEED = 5
LIGHT = np.array([233, 220, 198], float)
BODY = np.array([186, 171, 147], float)
SHADOW = np.array([112, 108, 124], float)
WARM = np.array([201, 170, 126], float)
OUTPUT = Path(__file__).resolve().parents[1] / "art" / "town" / "textures" / "T_Crag_BaseColor.png"


def waves(rng: np.random.Generator, across: np.ndarray, up: np.ndarray, count: int, most: int) -> np.ndarray:
    """Tileable smooth noise, about -1..1: whole numbers of waves across the tile."""
    total = np.zeros_like(across)

    for _ in range(count):
        turns = rng.integers(-most, most + 1, 2)
        total += np.sin(2 * np.pi * (turns[0] * across + turns[1] * up) + rng.uniform(0, 2 * np.pi))

    return total / np.sqrt(count)


def smoothstep(low: float, high: float, value: np.ndarray) -> np.ndarray:
    share = np.clip((value - low) / (high - low), 0.0, 1.0)

    return share * share * (3 - 2 * share)


def paint() -> np.ndarray:
    rng = np.random.default_rng(SEED)
    up, across = np.mgrid[0:SIDE, 0:SIDE] / SIDE
    warped = (up + 0.016 * waves(rng, across, up * 0, 4, 3) + 0.006 * waves(rng, across, up, 6, 9)) % 1.0
    edges = np.cumsum(rng.uniform(0.6, 1.5, BEDS))
    edges = np.concatenate([[0.0], edges / edges[-1]])
    bed = np.clip(np.searchsorted(edges, warped, side="right") - 1, 0, BEDS - 1)
    height = edges[bed + 1] - edges[bed]
    depth = (warped - edges[bed]) / height  # 0 at the top of the bed (image rows grow downward), 1 at its foot
    tone = rng.uniform(-0.5, 0.5, BEDS)[bed]
    starts = np.sort(rng.uniform(0, 1, (BEDS, JOINTS_PER_BED)), axis=1)
    lean = rng.uniform(-0.03, 0.03, (BEDS, JOINTS_PER_BED))
    joint = np.full_like(across, 1.0)
    block = np.zeros_like(across)

    for index in range(JOINTS_PER_BED):
        offset = (across - starts[bed, index] - lean[bed, index] * depth - 0.004 * waves(rng, across * 0, up, 4, 14) + 0.5) % 1.0 - 0.5
        joint = np.minimum(joint, np.abs(offset))
        block += (offset > 0) * rng.uniform(-0.35, 0.35, BEDS)[bed]

    mottle = waves(rng, across, up, 14, 10) * 0.5
    grain = waves(rng, across, up, 20, 60) * 0.5
    lip = 1.0 - smoothstep(0.05, 0.22, depth)
    undercut = smoothstep(0.74, 1.0, depth)
    crack = 1.0 - smoothstep(0.0015, 0.007, joint)
    joint_light = (1.0 - smoothstep(0.007, 0.022, joint)) * (1.0 - crack)
    shade = 0.5 + 0.16 * tone + 0.14 * block + 0.12 * mottle + 0.05 * grain
    color = SHADOW + (BODY - SHADOW) * smoothstep(0.0, 0.55, shade)[..., None]
    color += (LIGHT - color) * smoothstep(0.55, 1.0, shade)[..., None]
    color += (WARM - color) * (0.35 * smoothstep(0.1, 0.9, mottle + tone))[..., None]
    color += (LIGHT - color) * (0.6 * lip + 0.25 * joint_light)[..., None].clip(0, 1)
    color += (SHADOW * 0.72 - color) * np.maximum(0.8 * undercut, 0.75 * crack)[..., None]

    return color.clip(0, 255).astype(np.uint8)


if __name__ == "__main__":
    Image.fromarray(paint()).resize((512, 512), Image.LANCZOS).save(OUTPUT)
    print(OUTPUT)
