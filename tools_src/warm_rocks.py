"""Repaints the boulders and pebbles in the colors of the cliffs: warm light stone, sunny moss.

Run once, on the texture as it came with the pack:
    git show ace152f3:art/nature/Rocks_Diffuse.png > original.png
    python3 tools_src/warm_rocks.py original.png art/nature/Rocks_Diffuse.png
"""

import sys

import numpy as np
from PIL import Image

STONE_TINT = np.array([1.07, 1.0, 0.91])
MOSS_TINT = np.array([1.15, 1.12, 0.75])


def main():
    source, target = sys.argv[1:3]
    picture = np.asarray(Image.open(source).convert("RGB"), np.float32) / 255
    light = picture @ np.array([0.3, 0.59, 0.11])
    moss = np.clip((picture[..., 1] - picture[..., 2] - 0.07) / 0.12, 0, 1)[..., None]
    # The painted lines and planes stay; only the level goes up, from dark slate to dry stone.
    stone = np.clip(0.2 + 1.12 * light, 0, 0.86)[..., None] * STONE_TINT
    green = picture * 1.12 * MOSS_TINT
    painted = np.clip(stone * (1 - moss) + green * moss, 0, 1)
    Image.fromarray((painted * 255).round().astype(np.uint8)).save(target, optimize=True)


if __name__ == "__main__":
    main()
