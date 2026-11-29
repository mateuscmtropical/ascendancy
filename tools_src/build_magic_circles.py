"""Magic circle textures for the spell effects (original glyphs, nothing traced from any show or game).

Writes three white-on-black masks, 2048 x 2048, into art/vfx/ (the shader colours them and turns each layer at its
own speed, so the circle never reads as one flat sticker):
  magic_circle_runes.png  outer band: a bold ring and a band of big invented runes
  magic_circle_star.png   middle: one bold seven-pointed star with a small ring on each point
  magic_circle_seal.png   inner seal: two crossed squares, short rays and a bright core
Beautiful over busy: few lines, thick ones; the shader and the particles bring the rest.

The runes come from a small invented alphabet: each glyph is two to four strokes (bars, hooks, arcs, dots) drawn in a
cell that wraps around the ring, so they bend with it like real lettering on a seal. Drawn 2x and scaled down for
clean edges. Same seed, same pictures.

Usage: python tools_src/build_magic_circles.py
"""

import math
import random
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT_DIR = Path(__file__).resolve().parent.parent / "art" / "vfx"
FINAL_SIZE = 2048
SUPERSAMPLE = 2
SIZE = FINAL_SIZE * SUPERSAMPLE
CENTER = SIZE / 2.0
GLYPH_COUNT = 28
CURVE_STEPS = 10


def polar(radius: float, angle: float) -> tuple:
    return (CENTER + radius * math.cos(angle), CENTER + radius * math.sin(angle))


def ring(draw, radius: float, width: float) -> None:
    draw.ellipse([CENTER - radius, CENTER - radius, CENTER + radius, CENTER + radius], outline=255, width=max(1, int(width)))


def arc(draw, radius: float, start: float, end: float, width: float) -> None:
    box = [CENTER - radius, CENTER - radius, CENTER + radius, CENTER + radius]
    draw.arc(box, math.degrees(start), math.degrees(end), fill=255, width=max(1, int(width)))


def dot(draw, point: tuple, radius: float) -> None:
    draw.ellipse([point[0] - radius, point[1] - radius, point[0] + radius, point[1] + radius], fill=255)


def small_circle(draw, point: tuple, radius: float, width: float) -> None:
    draw.ellipse([point[0] - radius, point[1] - radius, point[0] + radius, point[1] + radius], outline=255, width=max(1, int(width)))


# ---------- invented alphabet ----------

def make_alphabet(rng: random.Random) -> list:
    """Each glyph: list of strokes in a unit cell (u across 0..1 along the ring, v 0..1 outward)."""
    def bar():
        u = rng.choice([0.2, 0.5, 0.8])
        return ("line", [(u, 0.1), (u, 0.9)])

    def beam():
        v = rng.choice([0.15, 0.5, 0.85])
        return ("line", [(0.15, v), (0.85, v)])

    def slash():
        flip = rng.random() < 0.5
        return ("line", [(0.15, 0.1 if flip else 0.9), (0.85, 0.9 if flip else 0.1)])

    def hook():
        u = rng.choice([0.25, 0.75])
        return ("line", [(u, 0.9), (u, 0.25), (u + (0.25 if u < 0.5 else -0.25), 0.1)])

    def bowl():
        v = rng.choice([0.3, 0.7])
        return ("bowl", [(0.5, v)])

    def point():
        return ("dot", [(rng.choice([0.3, 0.5, 0.7]), rng.choice([0.1, 0.9]))])

    makers = [bar, beam, slash, hook, bowl, point]
    alphabet = []

    for _ in range(GLYPH_COUNT):
        strokes = [bar()] + [rng.choice(makers)() for _ in range(rng.randint(1, 3))]
        alphabet.append(strokes)

    return alphabet


def draw_glyph(draw, glyph: list, inner: float, outer: float, start: float, span: float, width: float) -> None:
    """Glyph in the ring band from inner to outer radius, from angle start over span (bends with the ring)."""
    def place(u: float, v: float) -> tuple:
        return polar(inner + (outer - inner) * v, start + span * u)

    for kind, points in glyph:
        if kind == "line":
            path = []

            for (u0, v0), (u1, v1) in zip(points, points[1:]):
                path += [place(u0 + (u1 - u0) * t / CURVE_STEPS, v0 + (v1 - v0) * t / CURVE_STEPS) for t in range(CURVE_STEPS + 1)]

            draw.line(path, fill=255, width=int(width), joint="curve")
        elif kind == "bowl":
            u, v = points[0]
            path = [place(u + 0.3 * math.cos(a), v + 0.28 * math.sin(a)) for a in [math.pi * step / CURVE_STEPS for step in range(CURVE_STEPS + 1)]]
            draw.line(path, fill=255, width=int(width), joint="curve")
        else:
            dot(draw, place(*points[0]), width * 1.1)


# ---------- layers ----------

def runes_layer(rng: random.Random, alphabet: list) -> Image.Image:
    """Outer band: a bold ring, a thin one, a band of big runes and the inner ring. Few lines, thick ones."""
    image = Image.new("L", (SIZE, SIZE), 0)
    draw = ImageDraw.Draw(image)
    edge = SIZE * 0.47
    count = 36

    ring(draw, edge, SIZE * 0.009)
    ring(draw, edge * 0.965, SIZE * 0.0025)
    ring(draw, edge * 0.84, SIZE * 0.006)

    for index in range(count):
        span = math.tau / count
        draw_glyph(draw, rng.choice(alphabet), edge * 0.86, edge * 0.945, span * index + span * 0.2, span * 0.6, SIZE * 0.0045)

    for index in range(8):
        dot(draw, polar(edge * 0.8, math.tau * index / 8), SIZE * 0.0055)

    return image


def polygram(draw, radius: float, points: int, step: int, turn: float, width: float) -> list:
    corners = [polar(radius, turn + math.tau * index / points) for index in range(points)]

    for index in range(points):
        draw.line([corners[index], corners[(index + step) % points]], fill=255, width=int(width))

    return corners


def star_layer(rng: random.Random, alphabet: list) -> Image.Image:
    """Middle: one bold seven-pointed star in its ring, a small ring on each point."""
    image = Image.new("L", (SIZE, SIZE), 0)
    draw = ImageDraw.Draw(image)
    radius = SIZE * 0.35

    ring(draw, radius, SIZE * 0.0055)
    corners = polygram(draw, radius, 7, 2, -math.pi / 2.0, SIZE * 0.0055)

    for corner in corners:
        small_circle(draw, corner, SIZE * 0.024, SIZE * 0.0045)
        dot(draw, corner, SIZE * 0.007)

    ring(draw, radius * 0.52, SIZE * 0.0035)

    return image


def seal_layer(rng: random.Random, alphabet: list) -> Image.Image:
    """Inner seal: a ring, two crossed squares, short rays and a bright core."""
    image = Image.new("L", (SIZE, SIZE), 0)
    draw = ImageDraw.Draw(image)
    radius = SIZE * 0.15

    ring(draw, radius, SIZE * 0.006)
    polygram(draw, radius * 0.92, 4, 1, 0.0, SIZE * 0.005)
    polygram(draw, radius * 0.92, 4, 1, math.pi / 4.0, SIZE * 0.005)

    for index in range(12):
        angle = math.tau * index / 12
        draw.line([polar(radius * 1.08, angle), polar(radius * 1.22, angle)], fill=255, width=int(SIZE * 0.004))

    ring(draw, radius * 0.3, SIZE * 0.005)
    dot(draw, (CENTER, CENTER), radius * 0.14)

    return image


def finish(image: Image.Image) -> Image.Image:
    """Down to the final size; a faint halo under the lines so the shader's glow has something to grow from."""
    small = image.resize((FINAL_SIZE, FINAL_SIZE), Image.LANCZOS)
    halo = small.filter(ImageFilter.GaussianBlur(6)).point(lambda value: int(value * 0.35))

    return ImageChops.lighter(small, halo)


def main() -> None:
    rng = random.Random(1307)
    alphabet = make_alphabet(rng)
    layers = {"runes": runes_layer, "star": star_layer, "seal": seal_layer}

    OUT_DIR.mkdir(parents=True, exist_ok=True)

    for name, builder in layers.items():
        path = OUT_DIR / f"magic_circle_{name}.png"
        finish(builder(rng, alphabet)).save(path, optimize=True)
        print("wrote", path)


if __name__ == "__main__":
    main()
