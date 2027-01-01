"""The pictures a lord of the keep paid for, in oils (tools_src/oil_brush.py), on the one sheet all of them are hung from
(tools_src/gallery_sheet.py). What he had painted is the world of this game: stills of our own trailer, and the four
armors of the keep as they stood when somebody was still in them. The last one he asked for was never finished.

Usage: python tools_src/paint_gallery.py STILLS [out.jpg] [--only name,name] (default art/dungeons/paintings.jpg)
STILLS has the frames of the trailer by the second (t_9.5.jpg) and a photo of each armor (p_mage.jpg, p_aldric.jpg).
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image

from gallery_sheet import GAP, PICTURES, SIZE
from oil_brush import begun, cropped, painted

OUT = Path(__file__).resolve().parents[1] / "art/dungeons/paintings.jpg"
WHOLE = (0.0, 0.0, 1.0, 1.0)
# what each one is painted from: the still, and the part of it
SCENES = {
    "lake": ("t_1.5", WHOLE), "wheat": ("t_9.5", WHOLE), "turtle": ("t_39.2", WHOLE), "autumn": ("t_37.2", WHOLE), "city": ("t_28.5", WHOLE), "tree": ("t_13", WHOLE),
    "roc": ("t_31.3", (0.30, 0.04, 0.80, 1.0)), "duel": ("t_51", (0.27, 0.10, 0.72, 0.95)), "storm": ("t_61", (0.20, 0.02, 0.72, 0.98)),
    "aqueduct": ("t_17", (0.0, 0.05, 0.44, 1.0)), "tower": ("t_77.5", (0.30, 0.0, 0.72, 1.0)),
    "warrior": ("p_warrior", (0.42, 0.10, 0.65, 0.68)), "assassin": ("p_assassin", (0.44, 0.22, 0.66, 0.76)), "archer": ("p_archer", (0.39, 0.15, 0.62, 0.70)), "mage": ("p_mage", (0.38, 0.13, 0.63, 0.70)),
    "village": ("t_5", (0.02, 0.18, 1.0, 0.88)), "orchard": ("t_24.5", (0.0, 0.20, 1.0, 0.90)),
    "river": ("t_20.5", WHOLE), "bay": ("t_20.5", (0.36, 0.28, 0.74, 0.95)), "mill": ("t_9.5", (0.36, 0.18, 0.68, 0.86)), "nest": ("t_31.3", (0.28, 0.0, 0.62, 0.62)),
    "unfinished": ("p_aldric", WHOLE),
    "farewell": ("t_53", (0.02, 0.10, 0.50, 0.95)), "minaret": ("t_24.5", (0.44, 0.10, 0.80, 0.74)), "arches": ("t_17", (0.0, 0.18, 0.40, 0.90)),
}
# who sits for a portrait comes out of the dark of the studio: how far across and up it the light falls, and its colour
STUDIO = np.array((0.13, 0.085, 0.05), np.float32)
LIT = (0.36, 0.44)


def sat(picture: np.ndarray) -> np.ndarray:
    tall, wide = picture.shape[:2]
    y, x = np.mgrid[0:tall, 0:wide].astype(np.float32)
    fall = np.exp(-(((x / wide - 0.5) / LIT[0]) ** 2) ** 1.4 - (((y / tall - 0.42) / LIT[1]) ** 2) ** 1.4)[..., None]

    return picture * (0.18 + 0.95 * fall) + STUDIO * (1.0 - fall)


def main() -> None:
    asked = [word for word in sys.argv[1:] if not word.startswith("--")]
    only = next((word[7:].split(",") for word in sys.argv[1:] if word.startswith("--only=")), list(PICTURES))
    stills, out = Path(asked[0]), Path(asked[1]) if len(asked) > 1 else OUT
    sheet = Image.open(out).convert("RGB") if out.exists() and len(only) < len(PICTURES) else Image.new("RGB", (SIZE, SIZE), (30, 20, 12))

    for index, name in enumerate(PICTURES):
        if name not in only:
            continue

        left, top, wide, tall = PICTURES[name]
        still, part = SCENES[name]
        picture = cropped(stills / f"{still}.jpg", part, (wide * 2, tall * 2))
        canvas = begun(picture, index + 11) if name == "unfinished" else painted(sat(picture) if still.startswith("p_") else picture, index + 11)
        done = Image.fromarray((canvas * 255.0).astype(np.uint8)).resize((wide, tall), Image.LANCZOS)
        # its edge goes on into the gap: from afar the sheet is read coarser than its pixels
        sheet.paste(done.resize((wide + GAP, tall + GAP), Image.NEAREST), (left - GAP // 2, top - GAP // 2))
        sheet.paste(done, (left, top))
        print("PAINTED", name, flush=True)

    sheet.save(out, quality=93, subsampling=0)


if __name__ == "__main__":
    main()
