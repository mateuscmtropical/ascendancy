"""The dragon's area circle painted on the ground (DragonEffect): the SEAL mask
(art/vfx/circles/seal.png, build_magic_circles.py) as a gold picture a Decal can take. The colour is
already multiplied by the alpha, because the decal adds its light without looking at the alpha.

Usage: python tools_src/build_ground_circle.py"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

CIRCLES = Path(__file__).resolve().parent.parent / "art" / "vfx" / "circles"
SIDE = 1024
GOLD = (1.0, 0.66, 0.16)
HALO_BLUR = 14
HALO_STRENGTH = 1.1
THICKEN = 5


def main() -> None:
    mask = Image.open(CIRCLES / "seal.png").convert("RGB")
    line = Image.fromarray(np.asarray(mask).max(axis=2)).filter(ImageFilter.MaxFilter(THICKEN))
    line = line.resize((SIDE, SIDE), Image.LANCZOS)
    halo = line.filter(ImageFilter.GaussianBlur(HALO_BLUR))
    alpha = np.maximum(np.asarray(line) / 255.0, np.asarray(halo) / 255.0 * HALO_STRENGTH).clip(0, 1)
    picture = np.dstack([alpha * channel for channel in GOLD] + [alpha])
    Image.fromarray((picture * 255).round().astype(np.uint8), "RGBA").save(
        CIRCLES / "seal_ground.png", optimize=True
    )


if __name__ == "__main__":
    main()
