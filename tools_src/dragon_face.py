"""The menacing face of the spell dragon (owner, 19/12: "a cara muito amistosa, não é uma cara foda ameaçadora").

The Tripo head is round and cheerful. This module turns it into a beast, in raw head units (snout at -Y, up +Z):
a long narrow muzzle, brows pressed over slit eyes, hollow cheeks, horns and mane swept back, crocodile plates on
the skin, long fangs, and rows of teeth and spikes. References: Shenron and the Dragon Fist dragon (slanted brow
over a small red eye, long jaw full of teeth), the Placidusax of Elden Ring (plated skin, spikes along the jaw).
"""

import numpy as np

import dragon_skin as skin

smoothstep, mix = skin.smoothstep, skin.mix

EYE_CENTRE = np.array([0.0916, -0.222, 0.727])
EYE_RADIUS = 0.034
PUPIL_CENTRE = (0.086, 0.722)
PLATE_SIZE = 0.021
PLATE_HEIGHT = 0.0034

# sRGB, like dragon_skin.
SKIN = np.array([0.82, 0.58, 0.16])
SKIN_DARK = np.array([0.30, 0.11, 0.04])
SOCKET = np.array([0.16, 0.03, 0.02])
EYE_HOT = np.array([1.0, 0.86, 0.25])
EYE_RIM = np.array([0.86, 0.10, 0.02])
PUPIL = np.array([0.02, 0.0, 0.0])
MANE_ROOT = np.array([0.36, 0.05, 0.03])
MANE_MIDDLE = np.array([0.78, 0.22, 0.06])
MANE_TIP = np.array([1.0, 0.74, 0.28])
HORN_ROOT = np.array([0.24, 0.13, 0.08])
HORN_TIP = np.array([0.93, 0.84, 0.64])

TOOTH_RADIUS = 0.0095  # thinner spikes are teeth (ivory), thicker ones are horn (gold)
# Spikes: (base, tip, radius), one side; the other is mirrored. JAW ones turn with the lower jaw.
SKULL_SPIKES = (
    # teeth of the upper jaw, behind the fang
    ((0.086, -0.345, 0.612), (0.090, -0.350, 0.572), 0.0085),
    ((0.087, -0.322, 0.616), (0.091, -0.326, 0.570), 0.0090),
    ((0.088, -0.298, 0.622), (0.092, -0.301, 0.578), 0.0085),
    ((0.089, -0.275, 0.630), (0.093, -0.277, 0.592), 0.0080),
    ((0.090, -0.253, 0.637), (0.093, -0.254, 0.606), 0.0070),
    # between the fangs
    ((0.047, -0.395, 0.622), (0.047, -0.402, 0.575), 0.0085),
    ((0.016, -0.400, 0.628), (0.016, -0.408, 0.590), 0.0080),
    # brow: three horns growing outwards and back
    ((0.050, -0.262, 0.768), (0.062, -0.232, 0.832), 0.0110),
    ((0.085, -0.246, 0.778), (0.112, -0.190, 0.850), 0.0130),
    ((0.122, -0.212, 0.768), (0.172, -0.128, 0.822), 0.0130),
    # cheekbone and jaw corner
    ((0.145, -0.150, 0.660), (0.222, -0.060, 0.672), 0.0140),
    ((0.150, -0.120, 0.600), (0.238, -0.020, 0.588), 0.0150),
    ((0.135, -0.120, 0.540), (0.205, -0.020, 0.500), 0.0130),
)
RIDGE_SPIKES = (
    # on the middle line of the muzzle, not mirrored
    ((0.0, -0.405, 0.715), (0.0, -0.372, 0.772), 0.0120),
    ((0.0, -0.345, 0.700), (0.0, -0.312, 0.742), 0.0100),
    ((0.0, -0.300, 0.705), (0.0, -0.270, 0.742), 0.0096),
)
JAW_SPIKES = (
    ((0.083, -0.330, 0.497), (0.088, -0.342, 0.540), 0.0085),
    ((0.085, -0.305, 0.520), (0.090, -0.318, 0.562), 0.0085),
    ((0.087, -0.280, 0.540), (0.092, -0.292, 0.580), 0.0080),
    ((0.088, -0.255, 0.556), (0.092, -0.266, 0.590), 0.0070),
    ((0.030, -0.370, 0.500), (0.030, -0.383, 0.540), 0.0075),
    # under the chin
    ((0.060, -0.300, 0.470), (0.085, -0.270, 0.415), 0.0120),
    ((0.075, -0.245, 0.490), (0.110, -0.200, 0.440), 0.0120),
)

MUZZLE_FROM = -0.25
MUZZLE_STRETCH = 0.62


def bump(value: np.ndarray, middle: float, reach: float) -> np.ndarray:
    """1 at `middle`, smoothly 0 from `reach` away."""
    return 1.0 - smoothstep(0.0, 1.0, np.abs(value - middle) / reach)


def sharper_fangs(positions: np.ndarray) -> np.ndarray:
    """Raw head, jaw still open: the four fangs grow a little and narrow to a hooked point."""
    made = positions.copy()
    x, y, z = np.abs(made[:, 0]), made[:, 1], made[:, 2]
    upper = (x > 0.048) & (x < 0.098) & (y > -0.405) & (y < -0.352) & (z < 0.598) & (z > 0.53)
    lower = (x > 0.040) & (x < 0.072) & (y > -0.375) & (y < -0.335) & (z > 0.500) & (z < 0.545)

    for fang, axis, gum, length, growth in ((upper, (0.073, -0.378), 0.598, 0.055, 1.12), (lower, (0.056, -0.355), 0.500, 0.034, 1.15)):
        share = np.clip(np.abs(z[fang] - gum) / length, 0.0, 1.0)
        slim = 1.0 - 0.75 * share**1.4
        made[fang, 0] = np.sign(made[fang, 0]) * (axis[0] + (x[fang] - axis[0]) * slim)
        made[fang, 1] = axis[1] + (y[fang] - axis[1]) * slim + 0.014 * share * share
        made[fang, 2] = gum + (z[fang] - gum) * growth

    return made


def warp(positions: np.ndarray) -> np.ndarray:
    """Head with the jaw closed, skull and jaw together, so both keep meeting."""
    made = positions.copy()
    x, y, z = made[:, 0].copy(), made[:, 1].copy(), made[:, 2].copy()
    wide = np.abs(x)

    # Brows: the ridge drops over the eye and leans forward, the inner end lowest (the angry slant).
    ridge = bump(y, -0.245, 0.085) * smoothstep(0.728, 0.762, z) * (1.0 - smoothstep(0.80, 0.87, z)) * smoothstep(0.015, 0.05, wide)
    slant = 1.0 - 0.75 * smoothstep(0.05, 0.14, wide)
    made[:, 2] -= ridge * 0.036 * slant
    made[:, 1] -= ridge * 0.020
    made[:, 2] += ridge * 0.022 * smoothstep(0.10, 0.15, wide)

    # Forehead flat and low, instead of a round dome.
    dome = smoothstep(0.77, 0.83, z) * (1.0 - smoothstep(0.085, 0.11, wide)) * bump(y, -0.20, 0.09)
    made[:, 2] -= dome * 0.022

    # The ball of the nose becomes a flat wedge.
    nose = smoothstep(-0.345, -0.385, y) * smoothstep(0.655, 0.675, z)
    made[:, 2] -= nose * (z - 0.665) * 0.42
    made[:, 0] *= 1.0 - 0.12 * nose

    # Hollow cheeks under sharp cheekbones.
    hollow = bump(y, -0.135, 0.11) * bump(z, 0.615, 0.07) * smoothstep(0.10, 0.14, wide)
    bone = bump(y, -0.165, 0.09) * bump(z, 0.69, 0.035) * smoothstep(0.10, 0.14, wide)
    made[:, 0] -= np.sign(x) * (hollow * 0.032 - bone * 0.014)

    # Horns and mane lie back and grow.
    horn = smoothstep(0.82, 0.86, z) * smoothstep(0.09, 0.11, wide)
    made[:, 1] += horn * (z - 0.82) * 1.05
    made[:, 2] += horn * (z - 0.82) * 0.10
    crown = smoothstep(0.82, 0.86, z) * (1.0 - smoothstep(0.09, 0.11, wide))
    made[:, 1] += crown * (z - 0.82) * 0.9
    from_axis = np.hypot(wide, z - 0.62)
    mane = smoothstep(-0.06, 0.04, y) * smoothstep(0.15, 0.30, from_axis) * (1.0 - horn) * (1.0 - crown)
    made[:, 1] += mane * 0.075
    made[:, 0] *= 1.0 + 0.10 * mane

    # Long, narrow muzzle: both jaws stretch alike ahead of the eyes.
    ahead = np.maximum(MUZZLE_FROM - made[:, 1], 0.0)
    made[:, 1] -= MUZZLE_STRETCH * ahead * ahead / (ahead + 0.04)
    made[:, 0] *= 1.0 - 0.20 * smoothstep(0.0, 0.16, ahead)

    return made


# ---------------------------------------------------------------- skin

def plate_centres(positions: np.ndarray, allowed: np.ndarray) -> np.ndarray:
    """Points spread over the skin at least a plate apart, denser round the eyes and the lips."""
    chance = np.random.default_rng(19)
    spots = positions[chance.permutation(np.flatnonzero(allowed))[:16000]]
    near_eye = np.linalg.norm(np.column_stack((np.abs(spots[:, 0]), spots[:, 1:])) - EYE_CENTRE, axis=1)
    sizes = PLATE_SIZE * (0.5 + 0.5 * smoothstep(0.03, 0.12, near_eye))
    kept = np.empty((0, 3))

    for spot, size in zip(spots, sizes):
        if not len(kept) or np.min(np.sum((kept - spot) ** 2, axis=1)) > size * size:
            kept = np.vstack((kept, spot))

    return kept


def plates(positions: np.ndarray, allowed: np.ndarray) -> tuple:
    """Height (0-1) of the overlapping plates and how deep in a crease every vertex is (0-1)."""
    centres = plate_centres(positions, allowed)
    height, crease = np.zeros(len(positions)), np.zeros(len(positions))

    for chunk in np.array_split(np.flatnonzero(allowed), max(1, int(allowed.sum()) // 4000)):
        spots = positions[chunk]
        away = np.linalg.norm(spots[:, None] - centres[None], axis=2)
        nearest = np.argpartition(away, 1, axis=1)[:, :2]
        pair = np.take_along_axis(away, nearest, axis=1)
        order = np.argsort(pair, axis=1)
        pair, nearest = np.take_along_axis(pair, order, axis=1), np.take_along_axis(nearest, order, axis=1)
        gap = (pair[:, 1] - pair[:, 0]) / (pair[:, 1] + pair[:, 0] + 1e-9)
        back = (spots[:, 1] - centres[nearest[:, 0], 1]) / PLATE_SIZE
        crease[chunk] = 1.0 - smoothstep(0.03, 0.26, gap)
        height[chunk] = smoothstep(0.0, 0.35, gap) * np.clip(0.75 + 0.45 * back, 0.3, 1.2)

    return height, crease


def wrinkles(x: np.ndarray, y: np.ndarray, z: np.ndarray) -> np.ndarray:
    """Snarl folds across the top and the sides of the muzzle."""
    where = bump(y, -0.305, 0.06) * smoothstep(0.645, 0.67, z)

    return where * (0.5 + 0.5 * np.cos((y + 0.35 * x) * 2.0 * np.pi / 0.019)) ** 2


def skin_paint(x: np.ndarray, y: np.ndarray, z: np.ndarray, crease: np.ndarray, fold: np.ndarray) -> np.ndarray:
    ones = np.ones((len(x), 3))
    top = smoothstep(0.62, 0.76, z)
    colour = mix(skin.LIGHT_GOLD * ones, SKIN * ones, 0.55 + 0.45 * top)
    colour = mix(colour, SKIN_DARK * ones, crease * 0.85)

    return mix(colour, SKIN_DARK * ones, (1.0 - fold) * bump(y, -0.305, 0.06) * smoothstep(0.65, 0.67, z) * 0.55)


def eye_masks(x: np.ndarray, y: np.ndarray, z: np.ndarray) -> tuple:
    """Dark socket that runs back like war paint, the eyeball, and its slit."""
    away = np.linalg.norm(np.column_stack((x, y, z)) - EYE_CENTRE, axis=1)
    streak = np.hypot((y - EYE_CENTRE[1] - 0.03) / 0.085, (z - EYE_CENTRE[2] - 0.004 - 0.25 * (y - EYE_CENTRE[1])) / 0.034)
    socket = np.maximum(
        (1.0 - smoothstep(0.75, 1.15, streak)) * smoothstep(0.06, 0.075, x) * 0.9,
        1.0 - smoothstep(EYE_RADIUS + 0.006, EYE_RADIUS + 0.02, away),
    )
    slit = smoothstep(1.15, 0.85, np.hypot((x - PUPIL_CENTRE[0]) / 0.0042, (z - PUPIL_CENTRE[1]) / 0.024))

    return socket, smoothstep(EYE_RADIUS + 0.001, EYE_RADIUS - 0.002, away), slit


def paint_eyes(colour: np.ndarray, x: np.ndarray, y: np.ndarray, z: np.ndarray) -> np.ndarray:
    """A burning eye with a slit, in its dark socket."""
    ones = np.ones_like(colour)
    socket, eye, slit = eye_masks(x, y, z)
    fire = mix(EYE_HOT * ones, EYE_RIM * ones, smoothstep(0.004, 0.022, np.hypot(x - PUPIL_CENTRE[0], z - PUPIL_CENTRE[1])))
    colour = mix(colour, SOCKET * ones, socket)

    return mix(colour, mix(fire, PUPIL * ones, slit), eye)


def mane_paint(from_axis: np.ndarray, y: np.ndarray) -> np.ndarray:
    ones = np.ones((len(y), 3))
    colour = mix(MANE_ROOT * ones, MANE_MIDDLE * ones, smoothstep(0.14, 0.22, from_axis))

    return mix(colour, MANE_TIP * ones, smoothstep(0.23, 0.31, from_axis))


def horn_paint(z: np.ndarray) -> np.ndarray:
    ones = np.ones((len(z), 3))

    return mix(HORN_ROOT * ones, HORN_TIP * ones, smoothstep(0.84, 0.95, z)) * (0.9 + 0.1 * np.cos(z * 2.0 * np.pi / 0.012))[:, None]
