"""The bark of the great tree of Holdfast: art/holdfast/T_holdfast_bark_BaseColor.png, from the grooves of the forest's own
bark (art/nature/Bark_NormalTree.png) made near white, so that the hue comes from the vertex colours. Its relief is the
forest's, art/nature/Bark_NormalTree_Normal.png.

    python tools_src/bake_holdfast_bark.py"""

from pathlib import Path

import numpy as np
from PIL import Image

ART = Path(__file__).resolve().parents[1] / "art"
SIDE = 1024


def main() -> None:
    picture = Image.open(ART / "nature" / "Bark_NormalTree.png").convert("RGB").resize((SIDE, SIDE), Image.LANCZOS)
    pixels = np.asarray(picture, dtype=float) / 255.0
    light = pixels @ (0.5, 0.35, 0.15)
    light = np.clip(light / np.percentile(light, 90), 0.0, 1.0) ** 1.35
    warm = np.stack([light, light * (0.955 + 0.045 * light), light * (0.89 + 0.11 * light)], -1)
    Image.fromarray((np.clip(warm * 0.96, 0.0, 1.0) * 255.0).round().astype(np.uint8)).save(ART / "holdfast" / "T_holdfast_bark_BaseColor.png", optimize=True)


if __name__ == "__main__":
    main()
