"""Where everything of Glasshaven's first street stands: the street that climbs in two bends, the terraces around it, and
the ground of the world under both. Metres from the middle of the south gate: x east, y north, z over the gate's ground.
The bends, heights and sizes are Claude's numbers, the owner chose none (docs/nuvem/andar1.md)."""

import math

import numpy as np

HALF = 2.75  # half of the street
CURB = 0.35
EDGE = HALF + CURB
STREET = [(0, -8, 0), (0, -2, 0), (0, 5, 0), (1.5, 13, 0.8), (8, 21, 2.2), (17, 26, 3.8), (27, 31, 5.6), (34, 38, 7.4), (35, 47, 9.2), (28, 54, 10.8), (17, 57, 12.2), (8, 61, 13.4), (1, 67, 14), (-1.5, 70, 14)]
SQUARE = (-5.0, 76.0, 14.0)
STAIRS = {"x": (-13.0, -10.2), "y": (30.0, 62.0), "z": (1.7, 14.0)}
AQUEDUCT = ((8.0, 82.0), (46.0, -13.0))
CHANNEL = 19.5  # floor of the dry channel


def _spline(points: list, step: float) -> np.ndarray:
    """Centripetal curve through the points, resampled every `step` metres on the ground."""
    points = np.array(points, dtype=float)
    padded = np.concatenate([[2 * points[0] - points[1]], points, [2 * points[-1] - points[-2]]])
    dense = []

    for index in range(1, len(padded) - 2):
        p0, p1, p2, p3 = padded[index - 1:index + 3]
        t0 = 0.0
        t1, t2, t3 = np.cumsum([math.sqrt(np.linalg.norm(b[:2] - a[:2])) for a, b in ((p0, p1), (p1, p2), (p2, p3))])

        for t in np.linspace(t1, t2, 60, endpoint=False):
            a1 = (t1 - t) / (t1 - t0) * p0 + (t - t0) / (t1 - t0) * p1
            a2 = (t2 - t) / (t2 - t1) * p1 + (t - t1) / (t2 - t1) * p2
            a3 = (t3 - t) / (t3 - t2) * p2 + (t - t2) / (t3 - t2) * p3
            b1 = (t2 - t) / (t2 - t0) * a1 + (t - t0) / (t2 - t0) * a2
            b2 = (t3 - t) / (t3 - t1) * a2 + (t - t1) / (t3 - t1) * a3
            dense.append((t2 - t) / (t2 - t1) * b1 + (t - t1) / (t2 - t1) * b2)

    dense = np.array([*dense, points[-1]])
    run = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(dense[:, :2], axis=0), axis=1))])
    spots = np.linspace(0.0, run[-1], round(run[-1] / step) + 1)

    return np.stack([np.interp(spots, run, dense[:, axis]) for axis in range(3)], axis=1)


STEP = 0.25
LINE = _spline(STREET, STEP)
WAY = np.gradient(LINE[:, :2], axis=0)
WAY /= np.linalg.norm(WAY, axis=1, keepdims=True)
LEFT = np.stack([-WAY[:, 1], WAY[:, 0]], axis=1)


def mark(x: float, y: float) -> int:
    """The number of the street sample nearest to a point."""
    return int(np.argmin(np.hypot(LINE[:, 0] - x, LINE[:, 1] - y)))


def beside(index: int, across: float, lift: float = 0.0) -> np.ndarray:
    """A point of the street `across` metres to the left of its middle (negative: right)."""
    return np.array([*(LINE[index, :2] + LEFT[index] * across), LINE[index, 2] + lift])


def edge(side: float, start: tuple, end: tuple, step: int = 6) -> list:
    """Points along one edge of the street, from the sample nearest `start` to the one nearest `end`."""
    first, last = mark(*start), mark(*end)
    numbers = list(range(first, last, step if last > first else -step)) + [last]

    return [tuple(beside(number, side * EDGE)[:2]) for number in numbers]


def terraces() -> dict:
    """name -> (polygon against the clock, height, what it is paved with)."""
    left, right = 1.0, -1.0

    return {
        "yard_west": ([(-22, 1.3), (-EDGE, 1.3), *edge(left, (0, 3), (1.2, 12)), (-9.5, 12), (-22, 12)], 0.0, "flags"),
        "yard_east": ([(EDGE, 1.3), (24, 1.3), (24, 9), (16.8, 9), (8.6, 12.6), (6.6, 14.2), *edge(right, (3.6, 16.5), (0, 3))], 0.0, "flags"),
        "lot_bend": ([(6.6, 14.2), (8.6, 12.6), (16.8, 9), (24, 12.8), (22.8, 25), *edge(right, (20, 27.4), (3.6, 16.5))], 2.6, "flags"),
        "forecourt": ([(-9.5, 12), *edge(left, (1.2, 12), (11.5, 23.4)), (9, 28.5), (9, 35), (-10.2, 35), (-10.2, 30), (-9.5, 30)], 1.7, "flags"),
        "tower": ([*edge(left, (11.5, 23.4), (26.5, 30.7)), (24.5, 41.5), (9, 41.5), (9, 28.5)], 5.0, "flags"),
        "elbow": ([*edge(left, (26.5, 30.7), (31.5, 51.6)), (24.5, 49.5), (24.5, 41.5)], 7.6, "lawn"),
        "garden": ([(9, 41.5), (24.5, 41.5), (24.5, 49.5), *edge(left, (31.5, 51.6), (9.6, 60.2)), (9, 56)], 9.2, "lawn"),
        "row_low": ([(-10.2, 35), (9, 35), (9, 46), (-10.2, 46)], 6.2, "flags"),
        "row_high": ([(-10.2, 46), (9, 46), (9, 56), (-10.2, 56)], 10.4, "flags"),
        "west_low": ([(-25, 12), (-9.5, 12), (-9.5, 30), (-13, 30), (-13, 38), (-25, 38)], 1.7, "flags"),
        "west_high": ([(-25, 38), (-13, 38), (-13, 57), (-25, 57)], 8.6, "lawn"),
        "square": ([(-25, 57), (-13, 57), (-13, 62), (-10.2, 62), (-10.2, 56), (9, 56), *edge(left, (9.6, 60.2), (-1.5, 70)), *edge(right, (-1.5, 70), (13, 58.6)), (18, 66), (18, 97), (-25, 97)], 14.0, "rings"),
        "lookout": ([*edge(right, (35, 46), (34.2, 38.4), 4), *[(37.4 + 5.4 * math.sin(angle), 42.4 - 5.4 * math.cos(angle)) for angle in np.linspace(0.25, math.pi - 0.25, 9)]], 8.0, "flags"),
    }


# Where a wall has no parapet: (x, y, reach).
PASSAGES = [(7.0, 24.0, 2.4), (4.0, 21.0, 3.0), (11.2, 20.6, 4.0), (16.0, 24.0, 2.0), (19.0, 30.4, 2.4), (36.8, 42.4, 5.4), (-11.6, 62.0, 2.2), (-10.2, 40.6, 1.8), (-10.2, 51.0, 1.8), (-13.0, 48.0, 1.6), (22.5, 51.9, 1.5)]


def inside(polygon: list, x, y) -> np.ndarray:
    """Which of the points lie in the polygon."""
    x, y = np.atleast_1d(np.asarray(x, dtype=float)), np.atleast_1d(np.asarray(y, dtype=float))
    found = np.zeros(x.shape, dtype=bool)

    for (ax, ay), (bx, by) in zip(polygon, polygon[1:] + polygon[:1]):
        crosses = (ay > y) != (by > y)
        found ^= crosses & (x < (bx - ax) * (y - ay) / ((by - ay) if by != ay else 1e-9) + ax)

    return found


def street_at(x, y) -> tuple:
    """(metres from the middle of the street, its height there) for arrays of points."""
    x, y = np.atleast_1d(np.asarray(x, dtype=float)), np.atleast_1d(np.asarray(y, dtype=float))
    away = np.hypot(x[:, None] - LINE[None, :, 0], y[:, None] - LINE[None, :, 1])
    nearest = away.argmin(axis=1)

    return away[np.arange(len(x)), nearest], LINE[nearest, 2]


def stairs_at(x, y) -> tuple:
    """(is on the bakers' steps, height there)."""
    on = (x >= STAIRS["x"][0]) & (x <= STAIRS["x"][1]) & (y >= STAIRS["y"][0]) & (y <= STAIRS["y"][1])

    return on, np.interp(y, STAIRS["y"], STAIRS["z"])


def built_height(x, y) -> np.ndarray:
    """Height of what is built at each point; NaN outside the quarter."""
    x, y = np.atleast_1d(np.asarray(x, dtype=float)), np.atleast_1d(np.asarray(y, dtype=float))
    height = np.full(x.shape, np.nan)

    for polygon, level, _paving in terraces().values():
        height[inside(polygon, x, y)] = level

    away, street = street_at(x, y)
    height = np.where((away <= EDGE) & (y > 1.0), street, height)
    on, climb = stairs_at(x, y)

    return np.where(on, climb, height)


# ---------- the world's ground under it ----------

CELL = 2.0
GRID = {"x": (-64.0, 76.0), "y": (-24.0, 136.0)}
SLOPE = 0.5  # how steeply the hill falls away outside the walls
FOOT = 2.2  # metres of wall left bare over the grass


def world_grid() -> np.ndarray:
    """Heights of the world's ground (rows by y, columns by x) over the gate's level: hidden under the quarter, a grass
    hill round it."""
    xs, ys = (np.arange(low, high + 0.1, CELL) for low, high in (GRID["x"], GRID["y"]))
    fine = 1.0
    fx, fy = np.meshgrid(np.arange(GRID["x"][0], GRID["x"][1] + 0.1, fine), np.arange(GRID["y"][0], GRID["y"][1] + 0.1, fine))
    built = built_height(fx.ravel(), fy.ravel()).reshape(fx.shape)
    known = ~np.isnan(built)
    kx, ky, kz = fx[known], fy[known], built[known]
    ground = np.zeros((len(ys), len(xs)))

    for row, y in enumerate(ys):
        for column, x in enumerate(xs):
            away = np.hypot(kx - x, ky - y)
            hill = max(0.0, float((kz - FOOT - SLOPE * np.maximum(away - 1.5, 0.0)).max()))
            near = away < 3.0
            ground[row, column] = min(hill, float(kz[near].min()) - 0.7) if near.any() else hill

    ground[(ys < 3.0)[:, None] & (np.abs(xs) < 30.0)[None, :]] = np.minimum(ground[(ys < 3.0)[:, None] & (np.abs(xs) < 30.0)[None, :]], 0.0)

    for row, y in enumerate(ys):
        if y <= 0.0:
            ground[row] = 0.0

    return ground
