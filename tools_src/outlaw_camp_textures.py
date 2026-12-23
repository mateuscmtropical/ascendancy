"""Surface textures of the outlaw camps (art/outlaw_camp/textures), made from Poly Haven scans (CC0, see CREDITS.md):
weathered timber, sailcloth, sacking, worn leather, fleece and rusted forge iron. Each set is a BaseColor near white (the vertices of
the models carry the colour, so one cloth serves every dye), a Normal (OpenGL) and an ORM (occlusion, roughness, metal).

Usage (plain Python with numpy and Pillow; downloads once to the folder given):
  python tools_src/outlaw_camp_textures.py <download folder>
"""

import json
import sys
import urllib.request
from pathlib import Path

import numpy
from PIL import Image, ImageFilter

OUTPUT_DIR = Path(__file__).resolve().parent.parent / "art" / "outlaw_camp" / "textures"
SOURCE = "https://api.polyhaven.com/files/"
SIZE = 1024
# nome -> (acervo do Poly Haven, cor que sobra do original de 0 a 1, contraste do desenho, brilho médio, giro para o veio correr em U)
SETS = {
    "Timber": ("rough_wood", 0.5, 0.95, 0.78, True),
    "Sailcloth": ("rough_linen", 0.0, 1.5, 0.88, False),
    "Sacking": ("hessian_230", 0.25, 0.8, 0.8, False),
    "Leather": ("fabric_leather_02", 0.35, 1.2, 0.82, False),
    "Fleece": ("curly_teddy_natural", 0.0, 1.5, 0.84, False),
}
MAPS = ("Diffuse", "nor_gl", "Rough", "AO")
IRON_RUST = "rusty_metal_02"
STEEL, RUST = (0.62, 0.64, 0.68), (0.5, 0.3, 0.17)


def fetch(asset: str, folder: Path) -> dict:
    """The 1k maps of an asset as arrays in 0..1."""
    maps = {}

    for kind in MAPS:
        path = folder / f"{asset}_{kind}.jpg"

        if not path.exists():
            request = lambda url: urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "game-build-script"})).read()  # noqa: E731
            path.write_bytes(request(json.loads(request(SOURCE + asset))[kind]["1k"]["jpg"]["url"]))

        maps[kind] = numpy.asarray(Image.open(path).convert("RGB").resize((SIZE, SIZE), Image.LANCZOS), dtype=numpy.float32) / 255.0

    return maps


def blurred(field, radius: float):
    """Low frequencies of a tileable picture, wrapped around the borders."""
    wide = numpy.pad(field, ((SIZE // 2, SIZE // 2), (SIZE // 2, SIZE // 2)), mode="wrap")
    image = Image.fromarray((numpy.clip(wide, 0.0, 1.0) * 255.0).astype(numpy.uint8)).filter(ImageFilter.GaussianBlur(radius))

    return numpy.asarray(image, dtype=numpy.float32)[SIZE // 2:-SIZE // 2, SIZE // 2:-SIZE // 2] / 255.0


def turned(maps: dict) -> dict:
    """Quarter turn: a grain that ran up the picture runs along U, and the normals turn with it."""
    spun = {kind: numpy.rot90(field).copy() for kind, field in maps.items()}
    red, green = spun["nor_gl"][..., 0].copy(), spun["nor_gl"][..., 1].copy()
    spun["nor_gl"][..., 0], spun["nor_gl"][..., 1] = 1.0 - green, red

    return spun


def neutral(color, keep: float, contrast: float, level: float):
    """The drawing of the surface without its dye: big stains softened, `keep` of the original hue left."""
    grey = color @ numpy.array((0.3, 0.59, 0.11), dtype=numpy.float32)
    detail = grey / numpy.maximum(blurred(grey, 90.0) * 0.6 + grey.mean() * 0.4, 1e-3)
    value = numpy.clip(1.0 + (detail - 1.0) * contrast, 0.0, None) * level
    hue = color / numpy.maximum(grey[..., None], 1e-3)
    hue = 1.0 + (hue / hue.mean(axis=(0, 1)) - 1.0) * keep

    return numpy.clip(value[..., None] * hue, 0.0, 1.0)


def cells(count: int, seed: int):
    """Distance to the nearest of `count` points on a torus: the dents of a hammer."""
    points = numpy.random.default_rng(seed).random((count, 2))
    axis = (numpy.arange(256) + 0.5) / 256
    nearest = numpy.full((256, 256), 9.0)

    for across, down in points:
        gap_u, gap_v = (numpy.abs(axis - place) for place in (across, down))
        gap_u, gap_v = numpy.minimum(gap_u, 1.0 - gap_u), numpy.minimum(gap_v, 1.0 - gap_v)
        nearest = numpy.minimum(nearest, numpy.hypot(gap_u[None, :], gap_v[:, None]))

    small = Image.fromarray((nearest / nearest.max() * 65535.0).astype(numpy.uint16).astype(numpy.int32)).convert("F")

    return numpy.asarray(small.resize((SIZE, SIZE), Image.BICUBIC), dtype=numpy.float32) / 65535.0


def normal_of(height, strength: float):
    slopes = [(numpy.roll(height, -1, axis) - numpy.roll(height, 1, axis)) * strength for axis in (1, 0)]
    normal = numpy.stack([-slopes[0], slopes[1], numpy.ones_like(height)], axis=-1)

    return normal / numpy.linalg.norm(normal, axis=-1, keepdims=True) * 0.5 + 0.5


def forge_iron(maps: dict) -> tuple:
    """Hammered iron, dark in the dents and rusted in patches (the patches are those of the scan)."""
    color = maps["Diffuse"]
    rust = numpy.clip((color[..., 0] - color[..., 2] - 0.3) * 2.6, 0.0, 1.0)
    dents = cells(260, 11)
    grain = color.mean(axis=-1)
    grain = grain / blurred(grain, 12.0)
    steel = numpy.array(STEEL)[None, None] * (0.78 + 0.3 * dents + (grain - 1.0) * 0.5)[..., None]
    old = numpy.array(RUST)[None, None] * (0.7 + 0.6 * color[..., :1])
    mix = (rust * 0.8)[..., None]
    normal = normal_of(dents * 0.35 - rust * 0.05 + grain * 0.04, 16.0) * 0.6 + maps["nor_gl"] * 0.4
    orm = numpy.stack([0.75 + 0.25 * dents, 0.4 + 0.5 * rust + (1.0 - dents) * 0.08, 1.0 - 0.85 * rust], axis=-1)

    return steel * (1.0 - mix) + old * mix, normal, orm


def save(name: str, kind: str, picture) -> None:
    image = Image.fromarray((numpy.clip(picture, 0.0, 1.0) * 255.0 + 0.5).astype(numpy.uint8))
    image.save(OUTPUT_DIR / f"T_Camp{name}_{kind}.webp", quality=92 if kind == "Normal" else 88, method=6)


if __name__ == "__main__":
    downloads = Path(sys.argv[1])
    downloads.mkdir(parents=True, exist_ok=True)
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    for name, (asset, keep, contrast, level, is_turned) in SETS.items():
        found = fetch(asset, downloads)
        found = turned(found) if is_turned else found
        save(name, "BaseColor", neutral(found["Diffuse"], keep, contrast, level))
        save(name, "Normal", found["nor_gl"])
        save(name, "ORM", numpy.stack([found["AO"][..., 0], found["Rough"][..., 0], numpy.zeros((SIZE, SIZE))], axis=-1))

    for kind, picture in zip(("BaseColor", "Normal", "ORM"), forge_iron(fetch(IRON_RUST, downloads))):
        save("Iron", kind, picture)
