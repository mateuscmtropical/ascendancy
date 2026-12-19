"""Painted skin of the spell dragon's body (`build_dragon.py`): carp scales, belly plates and crest, as colour,
height and normal arrays. One image covers half the girth (the other half is mirrored) and one trunk length, and
repeats along the body. Image u: 0 on the spine, BODY_SHARE on the belly line, the rest is the crest's strip.
"""

import numpy as np

SIZE = 2048
BODY_SHARE = 0.8
BELLY_START = 0.7  # share of the half girth where the scales end and the plates begin
SCALE_COLUMNS = 6.0  # scales across the flank
SCALE_ROWS = 12  # along one trunk: whole, so the image repeats
PLATE_ROWS = 10
SCALE_LENGTH = 2.1  # in rows: how far a scale reaches over the next ones
SCALE_DEPTH = 0.1  # metres
PLATE_DEPTH = 0.13

# sRGB: the colours picked from the dragon the owner chose (audit item P26, option A).
GOLD = np.array([0.91, 0.71, 0.26])
LIGHT_GOLD = np.array([1.0, 0.88, 0.5])
SHADOW = np.array([0.5, 0.24, 0.08])
CREAM = np.array([0.96, 0.87, 0.66])
CREAM_SHADOW = np.array([0.72, 0.45, 0.2])
CREST = np.array([0.86, 0.45, 0.14])


def smoothstep(low: float, high: float, value: np.ndarray) -> np.ndarray:
    share = np.clip((value - low) / (high - low), 0.0, 1.0)

    return share * share * (3.0 - 2.0 * share)


def mix(one: np.ndarray, other: np.ndarray, share: np.ndarray) -> np.ndarray:
    return one + (other - one) * share[..., None]


def scale_layer(across: np.ndarray, along: np.ndarray, offset: int) -> tuple:
    """The scale `offset` rows ahead of every point: whether it covers the point, and where in it the point is."""
    row = np.floor(along) - offset
    stagger = np.mod(row, 2.0) * 0.5
    column = np.floor(across + stagger)
    side = (across + stagger - column - 0.5) * 2.0
    down = (along - row) / SCALE_LENGTH
    reach = 1.0 - 0.52 * np.abs(side) ** 2.4
    tint = np.mod(np.sin(row % SCALE_ROWS * 12.9898 + column * 78.233) * 43758.5453, 1.0)

    return down <= reach, side, down / reach, tint


def scales(around: np.ndarray, along: np.ndarray) -> tuple:
    """Height (0-1) and colour of the overlapping scales; the one nearer the head lies on top."""
    height = np.zeros_like(around)
    colour = np.zeros(around.shape + (3,))

    for offset in (0, 1, 2):
        covered, side, down, tint = scale_layer(around / BELLY_START * SCALE_COLUMNS, along * SCALE_ROWS, offset)
        dome = 1.0 - 0.35 * side * side
        rib = 0.06 * np.cos(side * np.pi * 5.0) * smoothstep(0.35, 0.8, down)
        tall = (0.25 + 0.75 * down) * dome + rib
        rim = smoothstep(0.82, 0.93, down) * (1.0 - smoothstep(0.96, 1.0, down) * 0.5)
        paint = mix(SHADOW * np.ones_like(colour), GOLD * np.ones_like(colour), smoothstep(0.3, 0.72, down))
        paint = mix(paint, LIGHT_GOLD * np.ones_like(colour), rim * 0.85)
        paint *= (0.92 + 0.14 * tint)[..., None]
        height = np.where(covered, tall, height)
        colour = np.where(covered[..., None], paint, colour)

    return height, colour


def plates(around: np.ndarray, along: np.ndarray) -> tuple:
    """The wide belly plates, each tucked under the one before it."""
    share = (around - BELLY_START) / (1.0 - BELLY_START)
    down = np.mod(along * PLATE_ROWS + 0.22 * share * share, 1.0)
    height = 0.35 + 0.65 * down * (0.8 + 0.2 * smoothstep(0.0, 0.25, share))
    paint = mix(CREAM_SHADOW * np.ones(around.shape + (3,)), CREAM * np.ones(around.shape + (3,)), smoothstep(0.02, 0.3, down))
    paint = mix(paint, CREAM_SHADOW * np.ones(around.shape + (3,)), (1.0 - smoothstep(0.0, 0.12, share)) * 0.6)

    return height, paint


def crest(across: np.ndarray, up: np.ndarray) -> tuple:
    """Flame strands of the crest: dark at the root, light gold at the tip."""
    strands = 0.5 + 0.5 * np.cos(across * np.pi * 6.0 + np.sin(up * 4.0) * 0.8)
    paint = mix(CREST * np.ones(across.shape + (3,)), LIGHT_GOLD * np.ones(across.shape + (3,)), smoothstep(0.15, 0.95, up))

    return strands * 0.5, paint * (0.78 + 0.22 * strands)[..., None]


def normals_of(height: np.ndarray, metres_per_column: float, metres_per_row: float) -> np.ndarray:
    """Tangent-space normal map (OpenGL, green up) of a height in metres; rows wrap."""
    slope_u = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) / (2.0 * metres_per_column)
    slope_v = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) / (2.0 * metres_per_row)
    slope_u[:, [0, -1]] = 0.0
    normal = np.dstack((-slope_u, -slope_v, np.ones_like(height)))

    return normal / np.linalg.norm(normal, axis=2, keepdims=True) * 0.5 + 0.5


def paint_body(half_girth: float, trunk_metres: float) -> tuple:
    """Colour and normal images (rows from v = 0 up, as Blender stores them)."""
    columns, rows = np.meshgrid((np.arange(SIZE) + 0.5) / SIZE, (np.arange(SIZE) + 0.5) / SIZE)
    around = columns / BODY_SHARE
    scale_height, scale_paint = scales(around, rows)
    plate_height, plate_paint = plates(around, rows)
    crest_height, crest_paint = crest((columns - BODY_SHARE) / (1.0 - BODY_SHARE), rows)
    belly = around > BELLY_START
    fringe = around > 1.0
    height = np.where(belly, plate_height * PLATE_DEPTH, scale_height * SCALE_DEPTH)
    height = np.where(fringe, crest_height * 0.12, height)
    colour = np.where(belly[..., None], plate_paint, scale_paint)
    colour = np.where(fringe[..., None], crest_paint, colour)

    return np.clip(colour, 0.0, 1.0), normals_of(height, half_girth / BODY_SHARE / SIZE, trunk_metres / SIZE)
