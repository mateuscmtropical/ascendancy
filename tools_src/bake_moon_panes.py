"""The moon through the stained glass of the sealed keep, as it falls on the floor (HallMoon): the same lozenges as
moon_glass.gdshader, cut by the stone bars of build_dungeon_kit_halls.py and softened by the way down.
usage: python3 tools_src/bake_moon_panes.py   writes art/dungeons/moon_{window,rose}.png"""

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "art" / "dungeons"
PIXELS_PER_METRE = 64
SOFT = 0.045  # metres: how far the edge of a pane blurs on the floor
PANE, LEAD = 0.34, 0.09  # moon_glass.gdshader
PALE, DEEP = np.array([0.56, 0.72, 1.0]), np.array([0.1, 0.24, 0.62])
AMBER, WINE = np.array([1.0, 0.6, 0.22]), np.array([0.62, 0.1, 0.16])
WINDOW = (3.5, 4.95, 9.3, 0.9)  # build_dungeon_kit_halls.py: wide, sill, spring, point
ROSE, PETALS = 3.0, 10


def linear(color: np.ndarray) -> np.ndarray:
    return np.where(color <= 0.04045, color / 12.92, ((color + 0.055) / 1.055) ** 2.4)


def draw_at(a: np.ndarray, b: np.ndarray) -> np.ndarray:
    """random_at of the shader."""
    x, y, z = (np.modf(np.abs(v) * 0.1031)[0] for v in (a, b, a))
    more = x * (y + 33.33) + y * (z + 33.33) + z * (x + 33.33)

    return np.modf((x + y + 2.0 * more) * (z + more))[0]


def step(low: float, high: float, value: np.ndarray) -> np.ndarray:
    share = np.clip((value - low) / (high - low), 0.0, 1.0)

    return share * share * (3.0 - 2.0 * share)


def panes(x: np.ndarray, y: np.ndarray) -> np.ndarray:
    """The light a pane lets through at (x, y), in metres of the window."""
    one, two = (x + y * 0.62) / PANE, (x - y * 0.62) / PANE
    cell = np.floor(one), np.floor(two)
    edge = np.maximum(np.abs(one - cell[0] - 0.5), np.abs(two - cell[1] - 0.5)) * 2.0
    draw, shade = draw_at(*cell), draw_at(cell[1] + 41.0, cell[0] + 41.0)
    glass = linear(PALE) + (linear(DEEP) - linear(PALE)) * (step(0.55, 0.95, draw) * 0.85)[..., None]
    glass = np.where((shade > 0.9)[..., None], linear(WINE) * 1.8, glass)
    glass = np.where((draw > 0.9)[..., None], linear(AMBER), glass)

    return glass * ((0.72 + 0.56 * shade) * (1.0 - step(1.0 - LEAD * 2.0, 1.0 - LEAD, edge)))[..., None]


def bar(away: np.ndarray, wide: float) -> np.ndarray:
    """1 off a stone bar this wide, 0 behind it; away: metres to its middle."""
    return np.clip((away - wide / 2.0) / 0.03, 0.0, 1.0)


def window(x: np.ndarray, y: np.ndarray) -> np.ndarray:
    wide, sill, spring, point = WINDOW
    radius = wide * point
    center = radius - wide / 2.0
    is_low = (np.abs(x) < wide / 2.0) & (y > sill) & (y <= spring)
    is_high = (y > spring) & (np.hypot(np.abs(x) + center, y - spring) < radius)
    open_ = (is_low | is_high).astype(float) * bar(np.abs(y - (sill + spring) / 2.0), 0.18)
    open_ *= np.where(y < spring + 0.55, bar(np.abs(x), 0.14), 1.0)

    return open_ * bar(np.abs(np.hypot(x, y - spring - 1.15) - 0.62), 0.13)


def rose(x: np.ndarray, y: np.ndarray) -> np.ndarray:
    far, turn = np.hypot(x, y), np.arctan2(y, x)
    slice_ = math.tau / PETALS
    near = np.abs(turn - np.round(turn / slice_) * slice_)
    middle = (np.floor(turn / slice_) + 0.5) * slice_
    eye = np.hypot(x - ROSE * 0.8 * np.cos(middle), y - ROSE * 0.8 * np.sin(middle))
    open_ = (far < ROSE).astype(float) * bar(np.abs(far - ROSE * 0.24), 0.16)
    open_ *= np.where((far > ROSE * 0.24) & (far < ROSE * 0.72), bar(far * np.sin(near), 0.14), 1.0)

    return open_ * bar(np.abs(eye - ROSE * 0.17), 0.11)


def bake(name: str, shape, wide: float, tall: float, low: float) -> None:
    """tall x wide metres from low up, the top of the picture the top of the window."""
    size = round(tall * PIXELS_PER_METRE), round(wide * PIXELS_PER_METRE)
    y, x = np.mgrid[0 : size[0], 0 : size[1]]
    x, y = (x + 0.5) / PIXELS_PER_METRE - wide / 2.0, low + tall - (y + 0.5) / PIXELS_PER_METRE
    light = panes(x, y) * shape(x, y)[..., None]
    encoded = np.where(light <= 0.0031308, light * 12.92, 1.055 * np.maximum(light, 1e-9) ** (1 / 2.4) - 0.055)
    picture = Image.fromarray((np.clip(encoded, 0.0, 1.0) * 255.0).astype(np.uint8))
    picture = picture.filter(ImageFilter.GaussianBlur(SOFT * PIXELS_PER_METRE))
    picture.save(OUT / name, optimize=True)
    print(name, picture.size, (OUT / name).stat().st_size)


if __name__ == "__main__":
    bake("moon_window.png", window, 4.0, 8.0, 4.5)
    bake("moon_rose.png", rose, 8.0, 8.0, -4.0)
