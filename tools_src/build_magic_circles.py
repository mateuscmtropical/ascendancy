"""Magic circle textures for the spell effects (original glyphs, nothing traced from any show or game).

Writes one 2048 x 2048 mask per circle into art/vfx/circles/, its three layers packed in the channels (the shader
colours them and turns each layer at its own speed, so the circle never reads as one flat sticker):
  red    outer band: a bold ring and a band of big invented runes, spelled differently on every circle
  green  middle figure
  blue   inner seal
"plain" is the generic circle (a seven-pointed star), used by the hands of whoever casts. The others are one force
of nature each (features/destruction/magic_circles.gd says what each one does), drawn from its real diagram: the benzene
ring, the shells of oxygen, the caustic of light reflected in a ring, the wave fronts of something faster than
sound... Beautiful over busy: few lines, thick ones; the shader and the particles bring the rest.

The runes come from a small invented alphabet: each glyph is two to four strokes (bars, hooks, arcs, dots) drawn in a
cell that wraps around the ring, so they bend with it like real lettering on a seal. Drawn 2x and scaled down for
clean edges. Same seed, same pictures.

Usage: python tools_src/build_magic_circles.py [name ...]   (default all; needs Pillow)
"""

import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT_DIR = Path(__file__).resolve().parent.parent / "art" / "vfx" / "circles"
FINAL_SIZE = 2048
SUPERSAMPLE = 2
SIZE = FINAL_SIZE * SUPERSAMPLE
CENTER = SIZE / 2.0
GLYPH_COUNT = 28
CURVE_STEPS = 10
# Radius of the middle figure and of the inner seal, and the pen for each.
FIGURE = SIZE * 0.35
SEAL = SIZE * 0.15
BOLD = SIZE * 0.0055
FINE = SIZE * 0.0035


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

def runes_band(draw, rng: random.Random, alphabet: list) -> None:
    """Outer band: a bold ring, a thin one, a band of big runes and the inner ring. Few lines, thick ones."""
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


def polygram(draw, radius: float, points: int, step: int, turn: float, width: float) -> list:
    corners = [polar(radius, turn + math.tau * index / points) for index in range(points)]

    for index in range(points):
        draw.line([corners[index], corners[(index + step) % points]], fill=255, width=int(width))

    return corners


def path(draw, points: list, width: float, is_closed: bool = False) -> None:
    draw.line(points + points[:2] if is_closed else points, fill=255, width=max(1, int(width)), joint="curve")


def curve(draw, at, width: float, steps: int = 90) -> None:
    """Line through at(0)..at(1), each a (radius, angle) pair."""
    path(draw, [polar(*at(step / steps)) for step in range(steps + 1)], width)


def around(center: tuple, radius: float, angle: float) -> tuple:
    return (center[0] + radius * math.cos(angle), center[1] + radius * math.sin(angle))


def polygon_at(draw, center: tuple, radius: float, points: int, turn: float, width: float) -> list:
    corners = [around(center, radius, turn + math.tau * index / points) for index in range(points)]
    path(draw, corners, width, True)

    return corners


def arrow_in(draw, radius: float, angle: float, size: float, width: float) -> None:
    """Arrow head at radius pointing at the center (negative size points out)."""
    path(draw, [polar(radius + size, angle - 0.6 * abs(size) / radius), polar(radius, angle), polar(radius + size, angle + 0.6 * abs(size) / radius)], width)


def tongue(draw, inner: float, outer: float, angle: float, half: float, width: float) -> None:
    """Flame: two sides meeting in a tip that leans over."""
    for side in (-1.0, 1.0):
        curve(draw, lambda t: (inner + (outer - inner) * t, angle + half * (side * (1.0 - t) * (1.0 + 0.6 * math.sin(math.pi * t)) + 1.1 * t * t)), width, 40)


# ---------- plain ----------

def plain_figure(draw, rng: random.Random) -> None:
    """One bold seven-pointed star in its ring, a small ring on each point."""
    ring(draw, FIGURE, BOLD)

    for corner in polygram(draw, FIGURE, 7, 2, -math.pi / 2.0, BOLD):
        small_circle(draw, corner, SIZE * 0.024, SIZE * 0.0045)
        dot(draw, corner, SIZE * 0.007)

    ring(draw, FIGURE * 0.52, FINE)


def plain_seal(draw, rng: random.Random) -> None:
    """A ring, two crossed squares, short rays and a bright core."""
    ring(draw, SEAL, SIZE * 0.006)
    polygram(draw, SEAL * 0.92, 4, 1, 0.0, SIZE * 0.005)
    polygram(draw, SEAL * 0.92, 4, 1, math.pi / 4.0, SIZE * 0.005)

    for index in range(12):
        angle = math.tau * index / 12
        path(draw, [polar(SEAL * 1.08, angle), polar(SEAL * 1.22, angle)], SIZE * 0.004)

    ring(draw, SEAL * 0.3, SIZE * 0.005)
    dot(draw, (CENTER, CENTER), SEAL * 0.14)


# ---------- the twelve forces of the explosion ----------

def fire_figure(draw, rng: random.Random) -> None:
    """The alchemists' triangle of fire inside a crown of flames."""
    ring(draw, FIGURE * 0.74, BOLD)
    polygram(draw, FIGURE * 0.74, 3, 1, -math.pi / 2.0, BOLD * 1.3)

    for index in range(12):
        tongue(draw, FIGURE * 0.78, FIGURE * (1.04 if index % 2 == 0 else 0.94), math.tau * index / 12, 0.2, BOLD)


def fire_seal(draw, rng: random.Random) -> None:
    """A flame in three petals."""
    ring(draw, SEAL, BOLD)

    for index in range(3):
        tongue(draw, SEAL * 0.16, SEAL * 0.92, -math.pi / 2.0 + math.tau * index / 3, 0.75, BOLD)

    dot(draw, (CENTER, CENTER), SEAL * 0.12)


def fuel_figure(draw, rng: random.Random) -> None:
    """A carbon sheet: six hexagons around the middle one, an atom on every corner of the outside."""
    ring(draw, FIGURE, BOLD)
    cell = FIGURE * 0.36

    for index in range(6):
        center = polar(cell * math.sqrt(3.0), math.tau * index / 6 + math.pi / 6.0)

        for corner in polygon_at(draw, center, cell, 6, 0.0, BOLD):
            if math.dist(corner, (CENTER, CENTER)) > cell * 1.5:
                dot(draw, corner, SIZE * 0.009)


def fuel_seal(draw, rng: random.Random) -> None:
    """The benzene ring: hexagon, the cloud of shared electrons inside, hydrogens outside."""
    ring(draw, SEAL * 0.36, FINE)

    for corner, angle in zip(polygon_at(draw, (CENTER, CENTER), SEAL * 0.62, 6, 0.0, BOLD), range(6)):
        tip = polar(SEAL * 0.98, math.tau * angle / 6)
        path(draw, [corner, tip], FINE)
        dot(draw, tip, SIZE * 0.0075)


def air_figure(draw, rng: random.Random) -> None:
    """The oxygen atom: two shells, two electrons inside and six outside, in pairs, on the wind's long arcs."""
    ring(draw, FIGURE, BOLD)
    ring(draw, FIGURE * 0.6, FINE)

    for index in range(3):
        for shift in (-0.17, 0.17):
            spot = polar(FIGURE, math.tau * index / 3 - math.pi / 2.0 + shift)
            small_circle(draw, spot, SIZE * 0.02, SIZE * 0.0045)
            dot(draw, spot, SIZE * 0.009)

        for lane in range(3):
            radius = FIGURE * (0.68 + 0.09 * lane)
            start = math.tau * index / 3 + lane * 0.22
            arc(draw, radius, start, start + 1.35 - lane * 0.2, BOLD * (1.0 - 0.2 * lane))

    for side in (0.0, math.pi):
        dot(draw, polar(FIGURE * 0.6, side), SIZE * 0.011)


def air_seal(draw, rng: random.Random) -> None:
    """The alchemists' triangle of air, crossed by its bar."""
    ring(draw, SEAL, BOLD)
    polygram(draw, SEAL * 0.9, 3, 1, -math.pi / 2.0, BOLD)
    path(draw, [(CENTER - SEAL * 0.62, CENTER - SEAL * 0.12), (CENTER + SEAL * 0.62, CENTER - SEAL * 0.12)], BOLD)


def vortex_figure(draw, rng: random.Random) -> None:
    """Seven arms of a logarithmic spiral, each with the little eddy it sheds."""
    ring(draw, FIGURE, BOLD)

    for index in range(7):
        turn = math.tau * index / 7
        curve(draw, lambda t: (FIGURE * 0.46 * (1.0 / 0.46) ** t, turn + 1.9 * t), BOLD)
        eddy = polar(FIGURE * 0.82, turn + 1.02)
        path(draw, [around(eddy, SIZE * 0.026 * (1.0 - step / 34), turn + step * 0.32) for step in range(31)], FINE)


def vortex_seal(draw, rng: random.Random) -> None:
    """Three spirals wound into one."""
    ring(draw, SEAL, BOLD)

    for index in range(3):
        curve(draw, lambda t: (SEAL * 0.95 * t, math.tau * index / 3 + 4.4 * t), BOLD)


def heat_figure(draw, rng: random.Random) -> None:
    """Heat waves leaving the middle, long and short."""
    ring(draw, FIGURE * 0.5, BOLD)

    for index in range(24):
        angle = math.tau * index / 24
        reach = FIGURE * (1.02 if index % 2 == 0 else 0.8)
        curve(draw, lambda t: (FIGURE * 0.56 + (reach - FIGURE * 0.56) * t, angle + 0.055 * math.sin(math.tau * 1.5 * t)), BOLD if index % 2 == 0 else FINE, 40)

        if index % 2 == 1:
            dot(draw, polar(FIGURE * 0.88, angle), SIZE * 0.006)


def heat_seal(draw, rng: random.Random) -> None:
    """A bulb of a thermometer seen from above: rings that crowd towards the hot core."""
    for share, width in ((1.0, BOLD), (0.74, FINE), (0.54, FINE), (0.39, BOLD)):
        ring(draw, SEAL * share, width)

    dot(draw, (CENTER, CENTER), SEAL * 0.24)


def pressure_figure(draw, rng: random.Random) -> None:
    """Squares turning as they shrink, everything squeezed inwards by eight arrows."""
    ring(draw, FIGURE, BOLD)
    radius, turn = FIGURE, math.pi / 8.0

    for _ in range(9):
        polygon_at(draw, (CENTER, CENTER), radius, 8, turn, BOLD * max(radius / FIGURE, 0.6))
        radius *= 0.905
        turn += 0.13

    for index in range(8):
        arrow_in(draw, FIGURE * 1.03, math.tau * index / 8, SIZE * 0.022, BOLD)


def pressure_seal(draw, rng: random.Random) -> None:
    """Gas packed tight: the closest way to fit circles, seven in a ring."""
    ring(draw, SEAL, BOLD)

    for spot in [(CENTER, CENTER)] + [polar(SEAL * 0.6, math.tau * index / 6) for index in range(6)]:
        small_circle(draw, spot, SEAL * 0.29, FINE)
        dot(draw, spot, SEAL * 0.1)


def seal_figure(draw, rng: random.Random) -> None:
    """The vessel that holds it all in: two octagons, chained all around and locked on eight sides."""
    for shift in (0.0, math.pi / 8.0):
        polygon_at(draw, (CENTER, CENTER), FIGURE * 0.92, 8, shift, BOLD * 1.2)

    for index in range(32):
        angle = math.tau * index / 32
        small_circle(draw, polar(FIGURE * 0.66, angle), SIZE * 0.0265, FINE if index % 2 else BOLD)

    for index in range(8):
        lock = polar(FIGURE * 0.99, math.tau * index / 8)
        small_circle(draw, lock, SIZE * 0.022, BOLD)
        dot(draw, lock, SIZE * 0.009)


def seal_seal(draw, rng: random.Random) -> None:
    """A keyhole behind a barred square."""
    ring(draw, SEAL, BOLD)
    polygram(draw, SEAL * 0.96, 4, 1, math.pi / 4.0, BOLD)
    dot(draw, (CENTER, CENTER - SEAL * 0.16), SEAL * 0.2)
    draw.polygon([(CENTER, CENTER - SEAL * 0.2), (CENTER - SEAL * 0.2, CENTER + SEAL * 0.42), (CENTER + SEAL * 0.2, CENTER + SEAL * 0.42)], fill=255)


def shock_figure(draw, rng: random.Random) -> None:
    """Something faster than its own sound, three times around: the wave fronts pile up into a cone (Mach 2)."""
    ring(draw, FIGURE, BOLD)

    for index in range(3):
        heading = math.tau * index / 3 - math.pi / 2.0
        nose = polar(FIGURE * 0.98, heading)

        for step in range(1, 5):
            radius = FIGURE * 0.095 * step
            small_circle(draw, around(nose, -2.0 * radius, heading), radius, FINE if step % 2 else BOLD)

        for side in (-1.0, 1.0):
            path(draw, [nose, around(nose, -FIGURE * 0.82, heading + side * math.pi / 6.0)], BOLD * 1.3)


def shock_seal(draw, rng: random.Random) -> None:
    """The diamonds a detonation leaves engraved on the wall of a tube."""
    ring(draw, SEAL, BOLD)

    for index in range(6):
        for side in (-1.0, 1.0):
            curve(draw, lambda t: (SEAL * (0.2 + 0.8 * t), math.tau * index / 6 + side * 0.52 * t * 2.0), BOLD, 30)

    dot(draw, (CENTER, CENTER), SEAL * 0.13)


def echo_figure(draw, rng: random.Random) -> None:
    """Rays reflected inside a ring: their envelope is the bright curve at the bottom of a cup (the cardioid)."""
    ring(draw, FIGURE, BOLD)
    count = 60

    for index in range(1, count):
        path(draw, [polar(FIGURE, math.tau * index / count), polar(FIGURE, math.tau * 2 * index / count)], SIZE * 0.0022)

    for index in range(6):
        dot(draw, polar(FIGURE, math.tau * index / 6), SIZE * 0.0095)


def echo_seal(draw, rng: random.Random) -> None:
    """One ray that never leaves: the eleven-pointed star it draws as it bounces."""
    ring(draw, SEAL, BOLD)
    polygram(draw, SEAL, 11, 4, -math.pi / 2.0, FINE)


def lightning_figure(draw, rng: random.Random) -> None:
    """Six forked bolts between the rings of an accelerator."""
    ring(draw, FIGURE, BOLD)
    ring(draw, FIGURE * 0.5, BOLD)

    for index in range(6):
        angle = math.tau * index / 6
        bolt = [polar(FIGURE * (0.5 + 0.5 * step / 6), angle + (0.0 if step in (0, 6) else rng.uniform(0.07, 0.13) * (1 if step % 2 else -1))) for step in range(7)]
        path(draw, bolt, BOLD * 1.3)
        path(draw, [bolt[3], polar(FIGURE * 0.86, angle + 0.22), polar(FIGURE * 0.94, angle + 0.18)], FINE)
        path(draw, [bolt[2], polar(FIGURE * 0.74, angle - 0.26), polar(FIGURE * 0.84, angle - 0.22)], FINE)
        arc(draw, FIGURE * 0.94, angle + 0.36, angle + 0.69, FINE)


def lightning_seal(draw, rng: random.Random) -> None:
    """The field lines from one charge to the other."""
    ring(draw, SEAL, BOLD)
    poles = [(CENTER - SEAL * 0.5, CENTER), (CENTER + SEAL * 0.5, CENTER)]

    for bend in (-0.72, -0.36, 0.0, 0.36, 0.72):
        path(draw, [(poles[0][0] + SEAL * t / 20, CENTER + SEAL * bend * math.sin(math.pi * t / 20)) for t in range(21)], FINE)

    for pole in poles:
        dot(draw, pole, SEAL * 0.14)


def gravity_figure(draw, rng: random.Random) -> None:
    """Space falling into a well: the rings crowd together and the straight lines bend as they go in."""
    for share, width in ((1.0, BOLD), (0.79, FINE), (0.65, FINE), (0.56, FINE), (0.5, BOLD)):
        ring(draw, FIGURE * share, width)

    for index in range(16):
        turn = math.tau * index / 16
        curve(draw, lambda t: (FIGURE * (1.0 - 0.5 * t), turn + 0.85 * t ** 2.4), FINE if index % 2 else BOLD, 40)


def gravity_seal(draw, rng: random.Random) -> None:
    """The hole: nothing inside, the ring of light that orbits it and the matter falling across."""
    ring(draw, SEAL * 0.66, SIZE * 0.015)
    ring(draw, SEAL * 0.84, FINE)

    for side in (0.0, math.pi):
        curve(draw, lambda t: (SEAL * (0.84 + 0.36 * t), side - 0.5 + 0.5 * t), BOLD, 24)


def sun_figure(draw, rng: random.Random) -> None:
    """The sun: straight and wavy rays in turns, around the four nuclei that become one."""
    ring(draw, FIGURE * 0.62, BOLD)

    for index in range(16):
        angle = math.tau * index / 16

        if index % 2 == 0:
            path(draw, [polar(FIGURE * 0.66, angle - 0.13), polar(FIGURE * 1.06, angle), polar(FIGURE * 0.66, angle + 0.13)], BOLD)
        else:
            tongue(draw, FIGURE * 0.66, FIGURE * 0.94, angle, 0.1, BOLD)

    for index in range(4):
        nucleus = polar(FIGURE * 0.53, math.tau * index / 4 + math.pi / 4.0)
        small_circle(draw, nucleus, SIZE * 0.0175, FINE)
        dot(draw, nucleus, SIZE * 0.007)


def sun_seal(draw, rng: random.Random) -> None:
    """The old sign of the sun, its point grown into the four joined nuclei."""
    ring(draw, SEAL * 0.94, BOLD * 1.5)

    for index in range(4):
        angle = math.tau * index / 4 + math.pi / 4.0
        dot(draw, polar(SEAL * 0.26, angle), SEAL * 0.2)
        path(draw, [polar(SEAL * 0.56, angle), polar(SEAL * 0.8, angle)], BOLD)


def finish(image: Image.Image) -> Image.Image:
    """Down to the final size; a faint halo under the lines so the shader's glow has something to grow from."""
    small = image.resize((FINAL_SIZE, FINAL_SIZE), Image.LANCZOS)
    halo = small.filter(ImageFilter.GaussianBlur(6)).point(lambda value: int(value * 0.35))

    return ImageChops.lighter(small, halo)


# Name of the circle: (middle figure, inner seal).
CIRCLES = {
    "plain": (plain_figure, plain_seal),
    "fire": (fire_figure, fire_seal),
    "fuel": (fuel_figure, fuel_seal),
    "air": (air_figure, air_seal),
    "vortex": (vortex_figure, vortex_seal),
    "heat": (heat_figure, heat_seal),
    "pressure": (pressure_figure, pressure_seal),
    "seal": (seal_figure, seal_seal),
    "shock": (shock_figure, shock_seal),
    "echo": (echo_figure, echo_seal),
    "lightning": (lightning_figure, lightning_seal),
    "gravity": (gravity_figure, gravity_seal),
    "sun": (sun_figure, sun_seal),
}


def layer(paint) -> Image.Image:
    image = Image.new("L", (SIZE, SIZE), 0)
    paint(ImageDraw.Draw(image))

    return finish(image)


def main() -> None:
    alphabet = make_alphabet(random.Random(1307))
    names = sys.argv[1:] or list(CIRCLES)

    OUT_DIR.mkdir(parents=True, exist_ok=True)

    for name in names:
        figure, seal = CIRCLES[name]
        rng = random.Random(f"1307 {name}")
        channels = [
            layer(lambda draw: runes_band(draw, rng, alphabet)),
            layer(lambda draw: figure(draw, rng)),
            layer(lambda draw: seal(draw, rng)),
        ]
        Image.merge("RGB", channels).save(OUT_DIR / f"{name}.png", optimize=True)
        print("wrote", OUT_DIR / f"{name}.png")


if __name__ == "__main__":
    main()
