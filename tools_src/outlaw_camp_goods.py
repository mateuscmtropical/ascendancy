"""Small things of the outlaw camps shared by the bigger models: wheels, sacks, crates, barrels, skulls, bedrolls."""

import contextlib
import math

from mathutils import Matrix, Vector, noise

from build_town_houses import srgb
from outlaw_camp_kit import DARK_BAND, Model

GREY_WOOD, BROWN_WOOD, DARK_WOOD, PALE_WOOD = (srgb(value) for value in ("D2DCE8", "CFC8BE", "A39C94", "FFF2DC"))
IRON, BONE, LEATHER, RAWHIDE = (srgb(value) for value in ("5A5450", "EFE6CF", "9A5F38", "D9B88A"))
CLOTHS = tuple(srgb(value) for value in ("B8322B", "D9C39A", "6E7F5B", "C98A3A", "47607A"))
SACKING = srgb("CDB083")


@contextlib.contextmanager
def at(m: Model, x: float, y: float, z: float = 0.0, turn: float = 0.0, tilt: Matrix = None):
    """Pieces made inside are placed here: tilted first when asked, turned `turn` degrees around Z, then moved."""
    before = m.frame
    m.frame = before @ Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ (tilt or Matrix.Identity(4))
    yield
    m.frame = before


def tilted(degrees: float, axis: str) -> Matrix:
    return Matrix.Rotation(math.radians(degrees), 4, axis)


def ring(center: tuple, radius: float, count: int, axis: str = "X") -> list:
    """Points of a closed circle around `axis`, the first repeated at the end."""
    place = {"X": lambda a, b: (0.0, a, b), "Y": lambda a, b: (a, 0.0, b), "Z": lambda a, b: (a, b, 0.0)}[axis]

    return [Vector(center) + Vector(place(radius * math.cos(math.tau * step / count), radius * math.sin(math.tau * step / count))) for step in range(count + 1)]


def cloth_tint(colors: tuple, sun: float = 0.16):
    """Patched cloth or hide: big blotches of the given colours."""
    def tint(point: Vector, _normal: Vector) -> tuple:
        patch = colors[int(abs(noise.cell(point * 0.85 + Vector((3.1, 7.7, 1.3))) * 97.0)) % len(colors)]
        shade = 1.0 + sun * noise.noise(point * 1.7)

        return tuple(channel * shade for channel in patch)

    return tint


def wheel(m: Model, radius: float = 0.62, broken: int = 0) -> None:
    """Spoked cart wheel around the X axis at the origin; `broken`: spokes and rim pieces missing."""
    rim = ring((0.0, 0.0, 0.0), radius, 18)
    rim = rim[:len(rim) - broken]
    m.tube("wood", rim, [0.055] * len(rim), 6, GREY_WOOD)
    m.tube("iron", [point * 1.075 for point in rim], [0.022] * len(rim), 4, IRON)
    m.lathe("wood", (0.0, 0.0, 0.0), [(0.07, -0.16), (0.11, -0.1), (0.12, 0.1), (0.07, 0.16)], 10, BROWN_WOOD, tilted(90.0, "Y"))

    for index in range(10 - broken):
        angle = math.tau * index / 10.0
        m.plank((0.0, 0.08 * math.cos(angle), 0.08 * math.sin(angle)), (0.0, radius * math.cos(angle), radius * math.sin(angle)), 0.06, 0.05, m.tone(GREY_WOOD), (1.0, 0.0, 0.0))


def sack(m: Model, x: float, y: float, z: float = 0.0, size: float = 0.34, lying: bool = False) -> None:
    tint = m.tone(SACKING, 0.16)

    with at(m, x, y, z + (size * 0.62 if lying else 0.0), m.random.uniform(0.0, 360.0), tilted(84.0, "Y") if lying else None):
        m.blob("hide", (0.0, 0.0, size * 0.8), (size * 0.82, size * 0.72, size), tint, 0.1, 2)
        m.lathe("hide", (0.0, 0.0, size * 1.6), [(size * 0.28, -0.04), (size * 0.16, 0.06), (size * 0.34, 0.2)], 8, tint)
        m.rope(ring((0.0, 0.0, size * 1.66), size * 0.2, 7, "Z"), 0.018)


def crate(m: Model, x: float, y: float, z: float = 0.0, size: tuple = (0.85, 0.65, 0.6), turn: float = 0.0, open_top: bool = False) -> None:
    width, depth, height = size
    tint = m.tone(PALE_WOOD, 0.14)

    with at(m, x, y, z, turn):
        m.box("wood", (0.0, 0.0, height * 0.5), (width * 0.94, depth * 0.94, height * (0.8 if open_top else 0.97)), tuple(channel * 0.6 for channel in tint))

        for side in (-1.0, 1.0):
            for level in (0.14, 0.5, 0.86):
                m.plank((-width / 2, side * depth / 2, height * level), (width / 2, side * depth / 2, height * level), height * 0.31, 0.04, m.tone(tint, 0.08), (0.0, 1.0, 0.0))
                m.plank((side * width / 2, -depth / 2, height * level), (side * width / 2, depth / 2, height * level), height * 0.31, 0.04, m.tone(tint, 0.08), (1.0, 0.0, 0.0))

            m.plank((side * width * 0.42, -depth / 2 - 0.035, 0.0), (side * width * 0.42, -depth / 2 - 0.035, height), 0.09, 0.035, GREY_WOOD, (0.0, 1.0, 0.0))

        for lane in () if open_top else (-0.33, 0.0, 0.33):
            m.plank((-width / 2, lane * depth, height), (width / 2, lane * depth, height), depth * 0.32, 0.04, m.tone(tint, 0.08))


def barrel(m: Model, x: float, y: float, z: float = 0.0, size: float = 0.36, lying: bool = False, turn: float = 0.0) -> None:
    height = size * 2.5
    belly = [(size * 0.8, 0.0), (size * 0.93, height * 0.2), (size, height * 0.5), (size * 0.93, height * 0.8), (size * 0.8, height), (size * 0.72, height), (size * 0.7, height - 0.05)]

    with at(m, x, y, z + (size if lying else 0.0), turn, tilted(90.0, "X") if lying else None):
        m.lathe("wood", (0.0, 0.0, 0.0), belly, 14, m.tone(BROWN_WOOD, 0.1))

        for share, wide in ((0.08, 0.86), (0.3, 0.98), (0.7, 0.98), (0.92, 0.86)):
            m.lathe("iron", (0.0, 0.0, height * share), [(size * wide, -0.03), (size * wide + 0.022, -0.03), (size * wide + 0.022, 0.03), (size * wide, 0.03)], 14, IRON)


def pannier(m: Model, x: float, y: float, z: float = 0.0, turn: float = 0.0) -> None:
    """Rawhide pack box of the mule trains, with a rounded lid and two straps."""
    tint = m.tone(RAWHIDE, 0.15)

    with at(m, x, y, z, turn):
        m.box("hide", (0.0, 0.0, 0.26), (0.78, 0.42, 0.5), tint, 0.0, 0.07)
        m.box("hide", (0.0, 0.0, 0.5), (0.84, 0.48, 0.16), tuple(channel * 0.72 for channel in tint), 0.0, 0.06)

        for side in (-0.22, 0.22):
            m.plank((side, -0.25, 0.04), (side, -0.25, 0.56), 0.06, 0.03, LEATHER, (0.0, 1.0, 0.0), DARK_BAND)


def chest(m: Model, x: float, y: float, z: float = 0.0, turn: float = 0.0) -> None:
    """Broken-open strongbox full of coins."""
    with at(m, x, y, z, turn):
        m.box("wood", (0.0, 0.0, 0.22), (0.9, 0.55, 0.44), BROWN_WOOD, 0.0, 0.02)
        m.blob("iron", (0.0, 0.0, 0.42), (0.38, 0.2, 0.1), srgb("F2B632"), 0.2, 2)

        for side in (-0.34, 0.34):
            m.plank((side, -0.29, 0.0), (side, -0.29, 0.45), 0.07, 0.025, IRON, (0.0, 1.0, 0.0), key="iron")

        with at(m, 0.0, 0.28, 0.44, 0.0, tilted(-108.0, "X")):
            m.box("wood", (0.0, -0.27, 0.07), (0.92, 0.55, 0.14), BROWN_WOOD, 0.0, 0.05)


def bedroll(m: Model, x: float, y: float, turn: float, color: tuple) -> None:
    with at(m, x, y, 0.0, turn):
        m.sheet("hide", lambda u, v: (u * 0.8 - 0.4, v * 1.9 - 0.95, 0.08 + 0.2 * math.sin(u * 9.0 + v * 4.0) * u * (1.0 - u)), 6, 8, color, 0.1)
        m.lathe("hide", (-0.38, 0.86, 0.17), [(0.1, 0.0), (0.15, 0.1), (0.15, 0.66), (0.1, 0.76)], 10, m.tone(SACKING), tilted(90.0, "Y"))


def skull(m: Model, x: float, y: float, z: float, size: float = 1.0) -> None:
    """Ox skull that looks toward -Y."""
    outline = ((0.14, 0.0, 0.16), (0.16, -0.1, 0.06), (0.12, 0.05, -0.02), (0.06, -0.12, -0.3), (0.05, -0.02, -0.32))

    with at(m, x, y, z, 0.0, Matrix.Scale(size, 4)):
        m.hull("iron", [(side * wide, depth, height) for side in (-1.0, 1.0) for wide, depth, height in outline], BONE)

        for side in (-1.0, 1.0):
            m.tube("iron", [(side * 0.12, -0.02, 0.1), (side * 0.36, -0.06, 0.12), (side * 0.52, -0.1, 0.26), (side * 0.54, -0.12, 0.46)], [0.055, 0.045, 0.03, 0.008], 7, BONE)
            m.blob("iron", (side * 0.095, -0.1, 0.02), (0.035, 0.03, 0.045), srgb("2A211C"), 0.0, 1)


def ragged_banner(m: Model, top_left: tuple, width: float, drop: float, color: tuple) -> None:
    """Torn cloth hanging from a bar: strips of uneven length, blown a little toward -Y."""
    left = Vector(top_left)
    tears = [m.random.uniform(0.62, 1.0) for _ in range(9)]

    def shape(u: float, v: float) -> Vector:
        return left + Vector((u * width, -0.16 * math.sin(v * 2.6 + u * 3.0) * v, -v * tears[int(u * 8.0)] * drop))

    m.sheet("hide", shape, 8, 7, color)
