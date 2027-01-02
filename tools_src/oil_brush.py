"""An oil painter in numpy: lays strokes over a picture as a hand would, the wide ones first and the fine ones only where
the wide ones missed the drawing, then lights the thick of the paint and lets it age under varnish.

painted(picture, seed) is all the others need (tools_src/paint_gallery.py hangs the results in the gallery of the keep).
Pictures are (tall, wide, 3) arrays in 0..1, and go in at twice the size they will be seen at.
"""

import numpy as np
from PIL import Image

# for each coat, in pixels of a picture 1536 wide: how long and how wide the brush is, how far apart the strokes start, and
# how far from the picture the paint has to be for another one to be laid (0: everywhere)
COATS = ((92.0, 22.0, 13.0, 0.0), (54.0, 12.0, 7.5, 0.035), (30.0, 6.5, 4.6, 0.045), (17.0, 3.6, 3.2, 0.06))
WIDE = 1536.0
TURNS, HANDS = 48, 4
# where nothing is drawn (a sky, a wall) the hand goes level: this much of an edge turns it
LEVEL = 0.00035
TILT = 0.16
VARNISH = np.array((1.0, 0.935, 0.79), np.float32)


def box(field: np.ndarray, reach: int) -> np.ndarray:
    """The mean over a square of side 2 * reach + 1."""
    for axis in (0, 1):
        size = field.shape[axis]
        wide = np.pad(field, [(reach + 1, reach) if index == axis else (0, 0) for index in range(field.ndim)], mode="edge")
        total = np.cumsum(wide, axis=axis, dtype=np.float64)
        ends = np.arange(size)
        field = ((np.take(total, ends + 2 * reach + 1, axis=axis) - np.take(total, ends, axis=axis)) / (2 * reach + 1)).astype(np.float32)

    return field


def soft(field: np.ndarray, reach: float, times: int = 3) -> np.ndarray:
    for _ in range(times):
        field = box(field, max(int(round(reach)), 1))

    return field


def light_of(picture: np.ndarray) -> np.ndarray:
    return picture @ np.array((0.3, 0.59, 0.11), np.float32)


def noise(shape: tuple, size: float, random: np.random.Generator) -> np.ndarray:
    """Soft noise in 0..1, its spots about that many pixels wide."""
    small = random.random((int(shape[0] / size) + 3, int(shape[1] / size) + 3)).astype(np.float32)

    return np.asarray(Image.fromarray(small, "F").resize((shape[1], shape[0]), Image.BICUBIC), np.float32).clip(0.0, 1.0)


def ways_of(picture: np.ndarray, reach: float) -> np.ndarray:
    """The angle of the brush at each place: along the edges there are, level where there is none."""
    down, across = np.gradient(soft(light_of(picture), 1, 2))
    xx, yy, xy = (soft(one, reach) for one in (across * across, down * down, across * down))

    return 0.5 * np.arctan2(2.0 * xy, xx - yy - LEVEL) + np.pi / 2.0


def brushes(long: float, wide: float, random: np.random.Generator) -> list:
    """The print of a brush at each angle: how much it covers and how thick its paint lies, in streaks along the stroke."""
    half = int(np.ceil(np.hypot(long, wide) / 2.0)) + 1
    y, x = np.mgrid[-half : half + 1, -half : half + 1].astype(np.float32)
    prints = []

    for _ in range(HANDS):
        bristles = np.convolve(random.uniform(0.25, 1.0, 64), (0.25, 0.5, 0.25), "same").astype(np.float32)
        ends = random.uniform(0.72, 1.0, 64).astype(np.float32)
        own = []

        for turn in range(TURNS):
            angle = np.pi * turn / TURNS
            along, over = x * np.cos(angle) + y * np.sin(angle), -x * np.sin(angle) + y * np.cos(angle)
            lane = np.clip((over / wide + 0.5) * 63.0, 0.0, 63.0)
            hair = np.interp(lane, np.arange(64), bristles).astype(np.float32)
            reach = np.interp(lane, np.arange(64), ends).astype(np.float32)
            # each hair leaves the canvas where it will; it presses where it lands and runs thin where it goes
            cover = np.clip((reach * long * 0.5 - np.abs(along)) / (wide * 0.35) + 0.5, 0.0, 1.0) * np.clip((0.5 - np.abs(over / wide)) * wide * 0.9, 0.0, 1.0)
            ridge = np.exp(-(((np.abs(over) / wide - 0.4) / 0.12) ** 2)) * 0.5
            thick = (hair * 0.75 + ridge) * np.clip(0.95 - 0.35 * along / long, 0.3, 1.2)
            own.append(((cover * (0.55 + 0.45 * hair)).astype(np.float32), (thick * cover).astype(np.float32)))

        prints.append(own)

    return prints


def coated(canvas: np.ndarray, height: np.ndarray, picture: np.ndarray, coat: tuple, scale: float, random: np.random.Generator, where: np.ndarray = None) -> None:
    """One coat over what there is, its strokes in no order; where: how likely a stroke is to start at each place."""
    long, wide, step, missing = (coat[0] * scale, coat[1] * scale, coat[2] * scale, coat[3])
    tall, across = picture.shape[:2]
    aim, ways = soft(picture, max(wide * 0.3, 1.0), 2), ways_of(picture, wide * 0.8)
    prints = brushes(long, wide, random)
    half = prints[0][0][0].shape[0] // 2
    rows, columns = np.meshgrid(np.arange(0.0, tall, step), np.arange(0.0, across, step), indexing="ij")
    spots = np.stack((rows.ravel(), columns.ravel()), 1) + random.uniform(-0.6, 0.6, (rows.size, 2)) * step
    spots = spots[(spots[:, 0] >= 0) & (spots[:, 0] < tall) & (spots[:, 1] >= 0) & (spots[:, 1] < across)].astype(int)
    random.shuffle(spots)

    if where is not None:
        spots = spots[where[spots[:, 0], spots[:, 1]] > random.random(len(spots))]

    if missing > 0.0:
        far = soft(np.abs(canvas - aim).sum(2) / 3.0, max(wide * 0.3, 1.0), 1)
        spots = spots[far[spots[:, 0], spots[:, 1]] > missing]

    turns = np.round((ways[spots[:, 0], spots[:, 1]] + random.normal(0.0, TILT, len(spots))) / np.pi * TURNS).astype(int) % TURNS
    hands = random.integers(0, HANDS, len(spots))
    # the paint is never mixed twice the same
    paints = aim[spots[:, 0], spots[:, 1]] * (1.0 + random.normal(0.0, 0.045, (len(spots), 1))) + random.normal(0.0, 0.012, (len(spots), 3))

    for (row, column), turn, hand, paint in zip(spots, turns, hands, paints.astype(np.float32)):
        cover, thick = prints[hand][turn]
        top, left, bottom, right = row - half, column - half, row + half + 1, column + half + 1
        own = np.s_[max(-top, 0) : cover.shape[0] - max(bottom - tall, 0), max(-left, 0) : cover.shape[1] - max(right - across, 0)]
        there = np.s_[max(top, 0) : bottom, max(left, 0) : right]
        cover = cover[own]
        canvas[there] += (paint - canvas[there]) * cover[..., None]
        height[there] += (thick[own] - height[there]) * cover


def cracks(shape: tuple, size: float, random: np.random.Generator) -> np.ndarray:
    """A net of fine cracks: where two cells of a random mosaic meet."""
    tall, wide = shape
    rows, columns = int(tall / size) + 3, int(wide / size) + 3
    spots = np.stack(np.meshgrid(np.arange(rows), np.arange(columns), indexing="ij"), -1).astype(np.float32)
    spots = (spots - 1 + random.uniform(0.05, 0.95, spots.shape).astype(np.float32)) * size
    y, x = np.mgrid[0:tall, 0:wide].astype(np.float32)
    row, column = (y / size).astype(int) + 1, (x / size).astype(int) + 1
    near = np.full((2, tall, wide), 1e9, np.float32)

    for down, over in np.ndindex(3, 3):
        spot = spots[np.clip(row + down - 1, 0, rows - 1), np.clip(column + over - 1, 0, columns - 1)]
        far = np.hypot(spot[..., 0] - y, spot[..., 1] - x)
        near = np.stack((np.minimum(near[0], far), np.where(far < near[0], near[0], np.minimum(near[1], far))))

    return np.clip(1.0 - (near[1] - near[0]) / 1.2, 0.0, 1.0)


def painted(picture: np.ndarray, seed: int, age: float = 1.0) -> np.ndarray:
    random = np.random.default_rng(seed)
    shape, scale = picture.shape[:2], picture.shape[1] / WIDE
    # over a brown ground, which shows between the strokes
    canvas = np.ones_like(picture) * np.array((0.34, 0.24, 0.15), np.float32)
    height = np.zeros(shape, np.float32)

    for coat in COATS:
        coated(canvas, height, picture, coat, max(scale, 0.55), random)

    # lit from above, a little from the left, as everything that hangs there
    down, across = np.gradient(soft(height, 1, 1))
    shine = np.clip((-across * 0.55 - down) * 0.62, -0.2, 0.24)
    canvas = canvas * (1.0 + shine[..., None]) + np.clip(shine, 0.0, 1.0)[..., None] * 0.1
    gray = light_of(canvas)[..., None]
    canvas = np.clip(gray + (canvas - gray) * 0.9, 0.0, 1.0) ** 1.12
    # the varnish has gone yellow, more in the corners, and is cracked here and there
    y, x = np.mgrid[0 : shape[0], 0 : shape[1]].astype(np.float32)
    away = np.hypot(x / shape[1] - 0.5, y / shape[0] - 0.5)
    canvas = canvas * (1.0 - age * (1.0 - VARNISH))
    canvas = canvas * (1.0 - 0.75 * np.clip(away - 0.36, 0.0, 1.0))[..., None]
    net = cracks(shape, 34.0 * max(scale, 0.55), random) * np.clip(noise(shape, 130.0, random) * 1.6 - 0.75, 0.0, 1.0)

    return np.clip(canvas * (1.0 - 0.2 * age * net[..., None]), 0.0, 1.0)


def begun(picture: np.ndarray, seed: int) -> np.ndarray:
    """A picture left on its second day: the ground, the drawing in charcoal, and paint only round the middle of it."""
    random = np.random.default_rng(seed)
    shape, scale = picture.shape[:2], max(picture.shape[1] / WIDE, 0.55)
    y, x = np.mgrid[0 : shape[0], 0 : shape[1]].astype(np.float32)
    canvas = np.ones_like(picture) * np.array((0.56, 0.45, 0.31), np.float32) * (0.9 + 0.2 * noise(shape, 60.0, random))[..., None]
    down, across = np.gradient(soft(light_of(picture), 2, 2))
    line = np.clip(np.hypot(down, across) * 26.0 - 0.10, 0.0, 1.0) * (0.45 + 0.55 * noise(shape, 9.0, random))
    canvas *= (1.0 - 0.72 * line)[..., None]
    away = np.hypot((x / shape[1] - 0.5) / 0.30, (y / shape[0] - 0.36) / 0.30)
    done = np.clip(1.5 - away + 0.7 * (noise(shape, 90.0, random) - 0.5), 0.0, 1.0)
    height = np.zeros(shape, np.float32)

    for coat, much in ((COATS[1], 0.85), (COATS[2], 0.7)):
        coated(canvas, height, picture, coat, scale, random, done * much)

    down, across = np.gradient(soft(height, 1, 1))

    return np.clip(canvas * (1.0 + np.clip((-across * 0.55 - down) * 0.5, -0.2, 0.2)[..., None]), 0.0, 1.0) ** 1.08


def cropped(path: str, part: tuple, size: tuple) -> np.ndarray:
    """What fits size best inside that part (left, top, right, bottom, in shares) of a picture."""
    picture = Image.open(path).convert("RGB")
    wide, tall = picture.size
    left, top, right, bottom = part[0] * wide, part[1] * tall, part[2] * wide, part[3] * tall
    half_w, half_h = (right - left) / 2.0, (bottom - top) / 2.0
    half_w, half_h = min(half_w, half_h * size[0] / size[1]), min(half_h, half_w * size[1] / size[0])
    middle = ((left + right) / 2.0, (top + bottom) / 2.0)
    cut = picture.crop(tuple(int(round(one)) for one in (middle[0] - half_w, middle[1] - half_h, middle[0] + half_w, middle[1] + half_h)))

    return np.asarray(cut.resize(size, Image.LANCZOS), np.float32) / 255.0
