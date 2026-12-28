"""The symbols of the starter spells in the wheel: art/ui/spells/star_darts.png, gust.png, frost_spikes.png
and spirit_bow.png.

Drawn here, line by line, in the manner of the four symbols that came before (fine warm lines on nothing, inside a ring
with a diamond at each of its eight points), so the seven read as one set. 256 px, drawn eight times larger and reduced.

Usage: python tools_src/draw_starter_icons.py [output_dir]   (needs numpy and Pillow)
"""

import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

OUTPUT_DIR = Path(__file__).resolve().parent.parent / "art" / "ui" / "spells"
SIDE, SCALE = 256, 8
CENTRE = SIDE / 2.0
LINE_COLOR = (255, 226, 190)
# the symbols are seen at 116 px in the wheel: every line a little heavier than it would be at full size
WEIGHT = 1.35
FULL, THIN = 255, 150


class Plate:
    def __init__(self) -> None:
        self.image = Image.new("L", (SIDE * SCALE, SIDE * SCALE), 0)
        self.draw = ImageDraw.Draw(self.image)

    def line(self, points: list, width: float = 1.4, light: int = FULL) -> None:
        scaled = [(x * SCALE, y * SCALE) for x, y in points]
        self.draw.line(scaled, fill=light, width=round(width * WEIGHT * SCALE), joint="curve")

        for x, y in (scaled[0], scaled[-1]):
            half = width * WEIGHT * SCALE / 2.0
            self.draw.ellipse((x - half, y - half, x + half, y + half), fill=light)

    def shape(self, points: list, fill: int = 0, width: float = 1.4, light: int = FULL) -> None:
        """A closed outline over what was there: the inside is painted fill (0 = empty)."""
        self.draw.polygon([(x * SCALE, y * SCALE) for x, y in points], fill=fill)
        self.line([*points, points[0]], width, light)

    def ring(self, radius: float, width: float = 1.4, light: int = FULL) -> None:
        self.line([polar(radius, step * 2.0) for step in range(181)], width, light)

    def saved(self, path: Path) -> None:
        alpha = self.image.resize((SIDE, SIDE), Image.LANCZOS)
        picture = Image.new("RGBA", (SIDE, SIDE), (*LINE_COLOR, 0))
        picture.putalpha(alpha)
        picture.save(path)


def polar(radius: float, degrees: float, centre: tuple = (CENTRE, CENTRE)) -> tuple:
    """Degrees clockwise from the top."""
    angle = math.radians(degrees)

    return centre[0] + radius * math.sin(angle), centre[1] - radius * math.cos(angle)


def diamond(centre: tuple, long: float, wide: float, degrees: float) -> list:
    return [polar(long, degrees, centre), polar(wide, degrees + 90.0, centre), polar(long, degrees + 180.0, centre), polar(wide, degrees + 270.0, centre)]


def frame(plate: Plate) -> None:
    """The ring they all share: two circles, ticks between them and a diamond at each of eight points."""
    plate.ring(116.0, 1.3)
    plate.ring(106.0, 1.0, THIN + 40)

    for step in range(72):
        plate.line([polar(108.5, step * 5.0), polar(113.5, step * 5.0)], 0.8, THIN)

    for step in range(8):
        long = 9.5 if step % 2 == 0 else 6.0
        plate.shape(diamond(polar(111.0, step * 45.0), long, 4.0, step * 45.0), FULL if step % 2 == 0 else 0, 1.1)


def bezier(points: list, steps: int = 40) -> list:
    share = np.linspace(0.0, 1.0, steps)[:, None]
    a, b, c, d = (np.array(point, dtype=float) for point in points)
    curve = (1 - share) ** 3 * a + 3 * (1 - share) ** 2 * share * b + 3 * (1 - share) * share ** 2 * c + share ** 3 * d

    return [tuple(point) for point in curve]


def star(centre: tuple, long: float, short: float, degrees: float) -> list:
    points = []

    for step in range(8):
        reach = long if step % 4 == 0 else (long * 0.62 if step % 2 == 0 else short)
        points.append(polar(reach, degrees + step * 45.0, centre))

    return points


def star_darts(plate: Plate) -> None:
    """Three stars leaving one point and closing on another, each with its trail."""
    root = (66.0, 186.0)
    ways = (
        ([root, (52.0, 118.0), (92.0, 70.0), (142.0, 62.0)], 34.0, 70.0),
        ([root, (100.0, 150.0), (130.0, 124.0), (160.0, 96.0)], 46.0, 45.0),
        ([root, (138.0, 204.0), (186.0, 164.0), (190.0, 126.0)], 34.0, 20.0),
    )

    for way, size, heading in ways:
        for offset, light in ((-5.0, THIN), (0.0, FULL), (5.0, THIN)):
            shifted = [root, *[(x + offset, y + offset * 0.8) for x, y in way[1:]]]
            plate.line(bezier(shifted), 1.5 if offset == 0.0 else 0.9, light)

        plate.shape(star(way[-1], size, size * 0.24, heading), 0, 1.6)
        plate.shape(star(way[-1], size * 0.5, size * 0.12, heading), FULL, 0.8)

    for degrees in range(0, 360, 30):
        plate.line([polar(7.0, degrees, root), polar(15.0 if degrees % 60 == 0 else 11.0, degrees, root)], 1.1)

    plate.shape(diamond(root, 5.0, 5.0, 0.0), FULL, 0.8)

    for spot in ((104.0, 104.0), (150.0, 150.0), (86.0, 144.0), (120.0, 176.0), (176.0, 72.0)):
        plate.shape(diamond(spot, 4.0, 1.8, 0.0), FULL, 0.6, THIN + 60)


def spiral(centre: tuple, start: float, end: float, turns: float, facing: float, side: float) -> list:
    return [polar(start + (end - start) * share, facing + side * turns * 360.0 * share, centre) for share in np.linspace(0.0, 1.0, 70)]


def gust(plate: Plate) -> None:
    """Bands of wind that curl at the end, blown from the lower left."""
    bands = (
        ([(38.0, 112.0), (84.0, 86.0), (128.0, 106.0), (158.0, 92.0)], (152.0, 72.0), 21.0, 1.0),
        ([(32.0, 140.0), (88.0, 116.0), (142.0, 142.0), (196.0, 124.0)], (190.0, 103.0), 22.0, 1.0),
        ([(48.0, 168.0), (92.0, 146.0), (128.0, 166.0), (158.0, 160.0)], (154.0, 183.0), 23.0, -1.0),
    )

    for way, eye, reach, side in bands:
        end = way[-1]
        facing = math.degrees(math.atan2(end[0] - eye[0], eye[1] - end[1]))
        distance = math.hypot(end[0] - eye[0], end[1] - eye[1])
        curl = spiral(eye, distance, 3.0, 1.35, facing, -side)

        for offset, light, width in ((-6.0, THIN, 0.9), (0.0, FULL, 2.0), (5.5, THIN + 30, 1.0)):
            shifted = [(x, y + offset * (1.0 - index * 0.28)) for index, (x, y) in enumerate(way)]
            plate.line(bezier(shifted), width, light)

        plate.line(curl, 2.0)
        plate.line(spiral(eye, distance * 0.72, 4.0, 1.0, facing + 30.0, -side), 0.9, THIN)

    for spot, degrees in (((70.0, 76.0), 60.0), ((212.0, 158.0), 75.0), ((104.0, 196.0), 80.0), ((196.0, 184.0), 65.0), ((104.0, 62.0), 55.0)):
        leaf = diamond(spot, 8.0, 2.8, degrees)
        plate.shape(leaf, 0, 1.1)
        plate.line([leaf[0], leaf[2]], 0.7, THIN)


def crystal(plate: Plate, foot: tuple, height: float, width: float, degrees: float) -> None:
    """A pointed prism seen from the side: outline, the two edges of its front face and a few cuts of the burin."""
    tip = polar(height, degrees, foot)
    left, right = polar(width, degrees - 90.0, foot), polar(width, degrees + 90.0, foot)
    left_top, right_top = polar(height * 0.72, degrees, left), polar(height * 0.66, degrees, right)
    inner_foot, inner_top = polar(width * 0.25, degrees + 90.0, foot), polar(height * 0.6, degrees, polar(width * 0.25, degrees + 90.0, foot))

    plate.shape([left, left_top, tip, right_top, right], 0, 1.7)
    plate.line([inner_foot, inner_top, tip], 1.1)
    plate.line([left_top, inner_top, right_top], 1.0)

    for step in range(5):
        start = polar(height * (0.08 + 0.1 * step), degrees, polar(width * 0.42, degrees + 90.0, foot))
        plate.line([start, polar(width * 0.42, degrees + 60.0, start)], 0.7, THIN)


def frost_spikes(plate: Plate) -> None:
    """A cluster of ice breaking out of cracked ground, under a snow star."""
    for foot, height, width, degrees in (
        ((74.0, 180.0), 62.0, 9.0, -32.0), ((184.0, 180.0), 58.0, 9.0, 34.0), ((96.0, 184.0), 92.0, 12.0, -14.0),
        ((160.0, 184.0), 84.0, 12.0, 17.0), ((128.0, 188.0), 124.0, 15.0, 0.0),
    ):
        crystal(plate, foot, height, width, degrees)

    ground = [(40.0, 184.0), (62.0, 190.0), (84.0, 184.0), (108.0, 194.0), (130.0, 187.0), (152.0, 195.0), (174.0, 185.0), (196.0, 191.0), (216.0, 184.0)]
    plate.line(ground, 1.7)

    for x, y, long, degrees in ((84.0, 188.0, 15.0, 200.0), (108.0, 196.0, 20.0, 172.0), (152.0, 196.0, 19.0, 190.0), (174.0, 188.0, 13.0, 158.0)):
        plate.line([(x, y), polar(long, degrees, (x, y))], 1.0, THIN + 40)

    for centre, size in (((70.0, 84.0), 14.0), ((188.0, 86.0), 14.0)):
        for step in range(6):
            tip = polar(size, step * 60.0, centre)
            plate.line([centre, tip], 1.2)

            for side in (-1.0, 1.0):
                plate.line([polar(size * 0.58, step * 60.0, centre), polar(size * 0.86, step * 60.0 + side * 20.0, centre)], 0.9)


def spirit_bow(plate: Plate) -> None:
    """A drawn bow with feathers on its limbs, its arrow through a small seal, a star at the point."""
    turn = 45.0
    hand = polar(34.0, turn)

    def spot(along: float, aside: float) -> tuple:
        """Along the arrow from the middle of the plate, and to its side."""
        return polar(aside, turn + 90.0, polar(along, turn))

    for side in (-1.0, 1.0):
        limb = bezier([spot(36.0, 5.0 * side), spot(40.0, 46.0 * side), spot(6.0, 62.0 * side), spot(-12.0, 80.0 * side)])
        curl = bezier([spot(-12.0, 80.0 * side), spot(-17.0, 86.0 * side), spot(-12.0, 92.0 * side), spot(-4.0, 90.0 * side)], 12)
        inner = bezier([spot(28.0, 5.0 * side), spot(30.0, 42.0 * side), spot(0.0, 58.0 * side), spot(-12.0, 80.0 * side)])
        plate.shape([*limb, *reversed(inner)], 0, 1.6)
        plate.line(curl, 1.8)
        plate.line([spot(-12.0, 80.0 * side), spot(-58.0, 0.0)], 1.0)

        for share, long in ((10, 20.0), (17, 24.0), (24, 18.0)):
            root = limb[share]
            plate.shape([root, polar(long, turn + 28.0 * side, root), limb[share + 4]], 0, 1.0)

    plate.line([spot(-58.0, 0.0), spot(66.0, 0.0)], 2.0)
    plate.shape(star(spot(74.0, 0.0), 24.0, 5.0, turn), 0, 1.5)
    plate.shape(star(spot(74.0, 0.0), 11.0, 3.0, turn), FULL, 0.8)

    for back in (0.0, 9.0, 18.0):
        for side in (-1.0, 1.0):
            plate.line([spot(-52.0 + back, 0.0), spot(-64.0 + back, 9.0 * side)], 1.2)

    for radius, light in ((13.0, FULL), (8.0, THIN)):
        plate.line([polar(radius, step * 6.0, hand) for step in range(61)], 1.1, light)

    for along, aside in ((20.0, 78.0), (20.0, -78.0), (-44.0, 40.0), (-44.0, -40.0)):
        plate.shape(diamond(spot(along, aside), 4.5, 1.9, turn), FULL, 0.6, THIN + 60)


SYMBOLS = {"star_darts": star_darts, "gust": gust, "frost_spikes": frost_spikes, "spirit_bow": spirit_bow}


def main() -> None:
    output_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR

    for name, draw in SYMBOLS.items():
        plate = Plate()
        frame(plate)
        draw(plate)
        plate.saved(output_dir / f"{name}.png")


if __name__ == "__main__":
    main()
