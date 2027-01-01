"""A skeleton, bone by bone, for the dungeon kits (build_dungeon_kit_fallen.py).

The thick bones (skull, jaw, pelvis, thigh, shin, upper arm) are distance fields skinned with surface nets, so their
parts grow out of each other; the thin ones (ribs, vertebrae, fingers) are swept tubes. Every shape is (points, faces,
hollow): hollow is how deep in a cavity each point is, and becomes the brown of old bone.

A bone lives in its own frame: its upper joint at the origin, its lower one towards -Z, its front to -Y, and the side
away from the body to +X, which is the left limb of a body that faces -Y; the right one is its mirror.
Measures in metres, of a man of 1.78 m. Shapes are the Claude's.
"""

import math

import numpy as np

THIGH, SHIN, ARM, FOREARM = 0.45, 0.37, 0.31, 0.25
SKULL_SIZE = 1.07
NECK_HOLE = np.array([0.0, 0.016, -0.04]) * SKULL_SIZE  # where the spine enters the skull
JAW_HINGE = np.array([0.0, 0.004, -0.04])
PROBES = ((0.007, 0.5), (0.018, 0.35), (0.035, 0.3))  # how far out a point looks for other bone, and what it weighs
RIB_WIDE = (0.055, 0.085, 0.105, 0.118, 0.127, 0.133, 0.136, 0.136, 0.132, 0.124, 0.105, 0.08)
RIB_DEEP = (0.075, 0.105, 0.13, 0.15, 0.163, 0.172, 0.176, 0.17, 0.155, 0.13, 0.1, 0.07)
RIB_DROP = (0.02, 0.035, 0.05, 0.062, 0.072, 0.08, 0.087, 0.09, 0.088, 0.08, 0.06, 0.04)
RIB_ENDS = (1.0,) * 7 + (0.86, 0.82, 0.76, 0.55, 0.45)  # share of the way to the breastbone
# (count, thickness, height, back spine, its drop, side spines) from the loins up
SPINE = ((5, 0.021, 0.034, 0.03, 0.006, 0.036), (12, 0.0155, 0.0235, 0.036, 0.022, 0.026), (7, 0.012, 0.017, 0.02, 0.008, 0.017))


def vec(*parts) -> np.ndarray:
    return np.array(parts, float)


def unit(way) -> np.ndarray:
    return np.asarray(way, float) / np.linalg.norm(way)


def turned(pitch: float = 0.0, roll: float = 0.0, yaw: float = 0.0) -> np.ndarray:
    """Degrees: pitch nods forward (-Y down), roll leans to +X, yaw turns left (towards +X)."""
    a, b, c = (math.radians(angle) for angle in (pitch, roll, yaw))
    nod = np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]])
    lean = np.array([[math.cos(b), 0, math.sin(b)], [0, 1, 0], [-math.sin(b), 0, math.cos(b)]])
    turn = np.array([[math.cos(c), -math.sin(c), 0], [math.sin(c), math.cos(c), 0], [0, 0, 1]])

    return turn @ lean @ nod


def limb(top, foot, front) -> tuple:
    """Frame of a bone from its upper joint to its lower one, with its front as near `front` as it goes."""
    up = unit(np.asarray(top) - np.asarray(foot))
    back = -unit(np.asarray(front, float) - up * np.dot(front, up))

    return np.stack([np.cross(back, up), back, up], 1), np.asarray(top, float)


def bend(top, foot, upper: float, lower: float, pole) -> tuple:
    """Elbow or knee between two joints, out towards pole; and the foot, brought in if it was out of reach."""
    top, way = np.asarray(top, float), np.asarray(foot, float) - np.asarray(top, float)
    far = min(np.linalg.norm(way), (upper + lower) * 0.995)
    way = unit(way)
    along = (upper**2 - lower**2 + far**2) / (2.0 * far)
    out = unit(np.asarray(pole, float) - way * np.dot(pole, way))

    return top + way * along + out * math.sqrt(max(upper**2 - along**2, 0.0)), top + way * far


def curve(controls, count: int) -> np.ndarray:
    """Catmull-Rom through controls, `count` points evenly spaced by its parameter."""
    points = np.asarray(controls, float)
    points = np.vstack([2 * points[0] - points[1], points, 2 * points[-1] - points[-2]])
    spots = np.linspace(0, len(points) - 3 - 1e-9, count)
    index, t = spots.astype(int), (spots % 1.0)[:, None]
    a, b, c, d = (points[index + step] for step in range(4))

    return 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2 + (3 * b - a - 3 * c + d) * t**3)


# ---------- fields ----------


def ellipsoid(p, middle, radii, turn=None) -> np.ndarray:
    q = p - np.asarray(middle)
    q = q if turn is None else q @ turn
    near = np.linalg.norm(q / np.asarray(radii), axis=-1)

    return near * (near - 1.0) / np.maximum(np.linalg.norm(q / np.square(radii), axis=-1), 1e-9)


def capsule(p, start, end, radius: float, last: float = None) -> np.ndarray:
    start, way = np.asarray(start, float), np.asarray(end, float) - np.asarray(start, float)
    t = np.clip((p - start) @ way / (way @ way), 0.0, 1.0)

    return np.linalg.norm(p - start - t[:, None] * way, axis=-1) - radius - ((radius if last is None else last) - radius) * t


def melt(one, other, soft: float) -> np.ndarray:
    return np.minimum(one, other) - np.square(np.maximum(soft - np.abs(one - other), 0.0)) / (4.0 * soft)


def cut(one, other, soft: float) -> np.ndarray:
    return -melt(-one, other, soft)


def grown(p, parts: list) -> np.ndarray:
    """Parts melted one into the next: (softness, kind, *shape), kind "ball", "rod" or, to take away, "pit" and "slot"."""
    found = None

    for soft, kind, *shape in parts:
        field = (ellipsoid if kind in ("ball", "pit") else capsule)(p, *shape)
        found = field if found is None else (melt if kind in ("ball", "rod") else cut)(found, field, soft)

    return found


def skin(field, low, high, step) -> tuple:
    """Surface nets: a point per cell the surface crosses, at the middle of its crossings; a face per crossed edge."""
    low, step = np.asarray(low, float), np.ones(3) * step
    count = np.ceil((np.asarray(high) - low) / step).astype(int) + 1
    grid = np.stack(np.meshgrid(*[low[i] + step[i] * np.arange(count[i]) for i in range(3)], indexing="ij"), -1)
    value = field(grid.reshape(-1, 3)).reshape(count)
    total, hits, faces = np.zeros((*(count - 1), 3)), np.zeros(count - 1), []

    for edge in range(12):
        axis, aside = edge // 4, (edge % 2, edge // 2 % 2)
        others = [one for one in range(3) if one != axis]
        window = [None] * 3
        window[axis] = slice(0, -1)
        for other, offset in zip(others, aside):
            window[other] = slice(offset, count[other] - 1 + offset)
        start = value[tuple(window)]
        window[axis] = slice(1, None)
        end = value[tuple(window)]
        crossed = (start < 0) != (end < 0)
        total[..., axis] += np.where(crossed, start / np.where(crossed, start - end, 1.0), 0.0)
        for other, offset in zip(others, aside):
            total[..., other] += crossed * offset
        hits += crossed

    cells = np.argwhere(hits > 0)
    index = np.full(hits.shape, -1)
    index[tuple(cells.T)] = np.arange(len(cells))
    points = low + (cells + total[tuple(cells.T)] / hits[tuple(cells.T)][:, None]) * step

    for axis in range(3):
        others = [one for one in range(3) if one != axis]
        inner = [slice(1, -1)] * 3
        inner[axis] = slice(0, -1)
        after = list(inner)
        after[axis] = slice(1, None)
        start, end = value[tuple(inner)] < 0, value[tuple(after)] < 0
        for leaving in (True, False):
            spots = np.argwhere((start != end) & (start == leaving))
            spots[:, others] += 1
            ring = []
            for one, two in ((-1, -1), (0, -1), (0, 0), (-1, 0)):
                near = spots.copy()
                near[:, others[0]] += one
                near[:, others[1]] += two
                ring.append(index[tuple(near.T)])
            faces.append(np.stack(ring if leaving != (axis == 1) else ring[::-1], 1))

    way = np.stack([field(points + offset) - field(points - offset) for offset in np.eye(3) * 0.002], -1)
    way /= np.maximum(np.linalg.norm(way, axis=-1, keepdims=True), 1e-9)
    hollow = sum(share * np.clip(1.0 - field(points + way * far) / far, 0.0, 1.0) for far, share in PROBES)

    return points, np.concatenate(faces).tolist(), np.clip(hollow, 0.0, 1.0)


# ---------- thick bones ----------


def _skull(p) -> np.ndarray:
    q = np.column_stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]])
    head = grown(q, [
        (0.03, "ball", (0, 0.010, 0.034), (0.069, 0.082, 0.066)),
        (0.03, "ball", (0, -0.032, 0.040), (0.057, 0.050, 0.052)),
        (0.03, "ball", (0, 0.050, 0.010), (0.048, 0.042, 0.042)),
        (0.02, "pit", (0.086, -0.034, 0.010), (0.022, 0.042, 0.040)),
        (0.012, "ball", (0.054, 0.022, -0.034), (0.014, 0.018, 0.022)),
    ])
    head = cut(head, p[:, 2] + 0.036 + 0.25 * np.maximum(-p[:, 1] - 0.02, 0.0), 0.02)
    face = grown(q, [
        (0.01, "ball", (0, -0.060, -0.040), (0.033, 0.034, 0.046)),
        (0.01, "ball", (0, -0.066, -0.066), (0.031, 0.028, 0.017)),
        (0.010, "rod", (0.008, -0.084, 0.008), (0.044, -0.073, 0.013), 0.0085, 0.007),
        (0.008, "rod", (0.044, -0.073, 0.013), (0.053, -0.058, -0.006), 0.007, 0.006),
        (0.008, "rod", (0.053, -0.058, -0.004), (0.050, -0.062, -0.030), 0.006, 0.009),
        (0.010, "ball", (0.048, -0.062, -0.033), (0.017, 0.014, 0.013)),
        (0.008, "rod", (0.016, -0.083, -0.027), (0.046, -0.068, -0.031), 0.006, 0.008),
        (0.006, "rod", (0.054, -0.054, -0.030), (0.066, 0.000, -0.024), 0.0068, 0.0055),
        (0.008, "rod", (0, -0.084, 0.004), (0, -0.096, -0.016), 0.0075, 0.005),
        (0.010, "pit", (0.046, -0.044, -0.060), (0.018, 0.026, 0.018)),
    ])
    whole = melt(head, face, 0.016)

    # The eyes, the nose and the roof of the mouth, taken out of the face.
    for soft, middle, radii, turn in (
        (0.005, (0.0305, -0.080, -0.0085), (0.0195, 0.038, 0.0172), turned(0.0, 14.0, 12.0)),
        (0.004, (0.0062, -0.098, -0.037), (0.0080, 0.028, 0.0115), None),
        (0.004, (0.0, -0.098, -0.026), (0.0068, 0.026, 0.0125), None),
        (0.006, (0.0, -0.050, -0.084), (0.021, 0.032, 0.017), None),
    ):
        whole = cut(whole, ellipsoid(q, middle, radii, turn), soft)

    return whole


def _jaw(p) -> np.ndarray:
    return grown(np.column_stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]]), [
        (0.01, "rod", (0, -0.084, -0.116), (0.026, -0.071, -0.112), 0.0115, 0.0105),
        (0.01, "rod", (0.026, -0.071, -0.112), (0.046, -0.026, -0.098), 0.0105, 0.0085),
        (0.01, "ball", (0.0, -0.090, -0.121), (0.017, 0.009, 0.009)),
        (0.01, "ball", (0.049, -0.014, -0.074), (0.0062, 0.018, 0.034)),
        (0.006, "rod", (0.051, -0.004, -0.060), (0.053, JAW_HINGE[1], JAW_HINGE[2]), 0.0055, 0.0075),
        (0.006, "rod", (0.048, -0.028, -0.080), (0.049, -0.029, -0.046), 0.0055, 0.0032),
        (0.006, "rod", (0, -0.082, -0.104), (0.027, -0.068, -0.101), 0.0065),
        (0.006, "rod", (0.027, -0.068, -0.101), (0.043, -0.034, -0.094), 0.0065, 0.005),
    ])


def _pelvis(p) -> np.ndarray:
    q = np.column_stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]])
    out = unit((0.795, 0.555, -0.25))
    long = unit((0.59, -0.80, 0.10))
    blade = np.stack([long, np.cross(out, long), out], 1)
    middle = vec(0.094, 0.008, 0.078)
    wing = cut(ellipsoid(q, middle, (0.080, 0.068, 0.017), blade), np.linalg.norm(q - middle + out * 0.108, axis=-1) - 0.106, 0.006)
    crest = [(0.05, 0.066, 0.092), (0.105, 0.036, 0.136), (0.137, -0.018, 0.116), (0.130, -0.056, 0.083)]
    rim = np.minimum.reduce([capsule(q, one, two, 0.0085) for one, two in zip(crest, crest[1:])])
    ring = grown(q, [
        (0.01, "ball", (0.088, 0.0, 0.004), (0.031, 0.031, 0.034)),
        (0.014, "rod", (0.078, 0.018, -0.01), (0.060, 0.036, -0.074), 0.016, 0.0155),
        (0.012, "rod", (0.076, -0.018, -0.006), (0.012, -0.060, -0.040), 0.012, 0.0105),
        (0.010, "rod", (0.010, -0.060, -0.040), (0.011, -0.050, -0.066), 0.0105),
        (0.010, "rod", (0.012, -0.050, -0.066), (0.056, 0.026, -0.084), 0.008, 0.009),
        (0.012, "ball", (0, 0.056, 0.092), (0.052, 0.019, 0.022)),
        (0.012, "ball", (0, 0.064, 0.062), (0.040, 0.016, 0.030)),
        (0.012, "ball", (0, 0.076, 0.026), (0.025, 0.0125, 0.032)),
        (0.010, "ball", (0, 0.084, -0.010), (0.011, 0.0095, 0.022)),
        (0.006, "pit", (0.110, -0.006, -0.004), (0.024, 0.024, 0.024)),
    ])

    return melt(melt(wing, rim, 0.008), ring, 0.014)


def _thigh(p) -> np.ndarray:
    return grown(p, [
        (0.01, "ball", (0, 0, 0), (0.0235, 0.0235, 0.0235)),
        (0.010, "rod", (0, 0, 0), (0.045, 0, -0.024), 0.0145, 0.0165),
        (0.014, "ball", (0.054, 0.004, -0.020), (0.016, 0.018, 0.024)),
        (0.016, "rod", (0.047, 0, -0.036), (0.022, -0.010, -0.235), 0.0165, 0.0135),
        (0.014, "rod", (0.022, -0.010, -0.235), (0.004, 0, -0.405), 0.0135, 0.0185),
        (0.010, "ball", (0.027, 0.014, -0.068), (0.009, 0.009, 0.013)),
        (0.016, "ball", (0.023, 0.008, -0.430), (0.018, 0.028, 0.023)),
        (0.012, "ball", (-0.021, 0.008, -0.432), (0.018, 0.028, 0.023)),
        (0.010, "slot", (0.001, -0.034, -0.432), (0.001, 0.045, -0.460), 0.008),
    ])


def _shin(p) -> np.ndarray:
    return grown(p, [
        (0.01, "ball", (0, 0.004, -0.014), (0.038, 0.026, 0.014)),
        (0.016, "rod", (0, 0.002, -0.022), (0, 0, -0.080), 0.0245, 0.0160),
        (0.012, "ball", (0, -0.022, -0.048), (0.010, 0.008, 0.016)),
        (0.014, "rod", (0, 0, -0.080), (0, -0.002, -0.200), 0.0160, 0.0132),
        (0.014, "rod", (0, -0.002, -0.200), (-0.004, 0, -0.335), 0.0132, 0.0135),
        (0.014, "ball", (-0.004, 0, -0.354), (0.022, 0.019, 0.015)),
        (0.008, "ball", (-0.023, 0, -0.366), (0.008, 0.012, 0.014)),
    ])


def _upper_arm(p) -> np.ndarray:
    return grown(p, [
        (0.01, "ball", (-0.010, 0.004, 0), (0.0225, 0.0225, 0.0225)),
        (0.012, "ball", (0.015, -0.004, -0.004), (0.014, 0.016, 0.020)),
        (0.014, "rod", (0.004, 0, -0.022), (0, 0, -0.100), 0.0160, 0.0118),
        (0.014, "rod", (0, 0, -0.100), (0, -0.002, -0.225), 0.0118, 0.0108),
        (0.014, "rod", (0, -0.002, -0.225), (0, 0, -0.285), 0.0108, 0.0118),
        (0.022, "ball", (0, 0, -0.284), (0.029, 0.0115, 0.028)),
        (0.008, "rod", (-0.018, -0.004, -0.301), (0.018, -0.004, -0.299), 0.0105),
        (0.008, "ball", (-0.030, 0.002, -0.288), (0.010, 0.008, 0.010)),
    ])


THICK = {
    "skull": (_skull, (-0.085, -0.115, -0.10), (0.085, 0.115, 0.115), 0.0062),
    "jaw": (_jaw, (-0.07, -0.11, -0.14), (0.07, 0.03, -0.025), 0.0072),
    "pelvis": (_pelvis, (-0.165, -0.095, -0.115), (0.165, 0.12, 0.165), 0.0100),
    "thigh": (_thigh, (-0.055, -0.045, -0.48), (0.09, 0.055, 0.04), (0.0088, 0.0088, 0.0180)),
    "shin": (_shin, (-0.055, -0.045, -0.405), (0.055, 0.045, 0.02), (0.0088, 0.0088, 0.0165)),
    "upper_arm": (_upper_arm, (-0.05, -0.03, -0.33), (0.045, 0.035, 0.04), (0.0078, 0.0078, 0.0150)),
}
_kept = {}


def thick(name: str) -> tuple:
    if name not in _kept:
        _kept[name] = skin(*THICK[name])

    return _kept[name]


# ---------- thin bones ----------


def tube(path, radii, sides: int = 6, up=(0, 0, 1)) -> tuple:
    """Swept along path, closed and rounded at both ends; radii: one per point, or (across, along up)."""
    path, radii = np.asarray(path, float), np.asarray(radii, float)
    radii = np.broadcast_to(radii[:, None] if radii.ndim == 1 else radii, (len(path), 2))
    way = np.gradient(path, axis=0)
    way /= np.linalg.norm(way, axis=1, keepdims=True)
    around = math.tau * (np.arange(sides) + 0.5) / sides
    top, rings = np.asarray(up, float), []

    for spot, ahead, (wide, tall) in zip(path, way, radii):
        top = top - ahead * np.dot(top, ahead)
        top = unit(top if np.linalg.norm(top) > 0.05 else np.cross(ahead, (0.3, 0.9, 0.1)))
        rings.append(spot + np.outer(np.cos(around) * wide, np.cross(top, ahead)) + np.outer(np.sin(around) * tall, top))

    last = len(path) * sides
    ends = [path[0] - way[0] * radii[0].min() * 0.55, path[-1] + way[-1] * radii[-1].min() * 0.55]
    faces = [(r * sides + s, r * sides + (s + 1) % sides, (r + 1) * sides + (s + 1) % sides, (r + 1) * sides + s) for r in range(len(path) - 1) for s in range(sides)]
    faces += [((s + 1) % sides, s, last) for s in range(sides)]
    faces += [(last - sides + s, last - sides + (s + 1) % sides, last + 1) for s in range(sides)]

    return np.vstack([*rings, *ends]), faces, np.zeros(last + 2)


def knob(middle, radii, sides: int = 7) -> tuple:
    """A small lump: the bones of the wrist and of the instep."""
    levels = np.array([-0.72, 0.0, 0.72])
    points, faces, hollow = tube(np.outer(levels, (0, 0, 1)), np.sqrt(1 - levels**2), sides)

    return points * radii + middle, faces, hollow


def joined(shapes: list) -> tuple:
    points, faces, hollow = [], [], []

    for more, sides, depth in shapes:
        start = sum(len(one) for one in points)
        points.append(more)
        hollow.append(depth)
        faces += [[start + index for index in side] for side in sides]

    return np.vstack(points), faces, np.concatenate(hollow)


def vertebra(thickness: float, height: float, back: float, drop: float, aside: float) -> tuple:
    tall = height * 0.42
    parts = [
        tube([(0, 0, -tall), (0, 0, -tall * 0.75), (0, 0, 0), (0, 0, tall * 0.75), (0, 0, tall)], np.outer((0.86, 1.0, 0.84, 1.0, 0.86), (thickness, thickness * 0.8)), 8, (0, 1, 0)),
        tube([(0, thickness * 0.6, 0), (0, thickness + back * 0.5, -drop * 0.35), (0, thickness + back, -drop)], [(0.0045, 0.0085), (0.0035, 0.008), (0.0035, 0.006)], 5),
    ]
    parts += [tube([(side * thickness * 0.5, thickness * 0.55, 0), (side * aside, thickness * 0.95, 0.002)], [0.0062, 0.0045], 5) for side in (-1, 1)]

    return joined(parts)


def rib(index: int, broken: float = 1.0) -> tuple:
    """Of the left side, from its vertebra round to the front; broken: share of it that is left."""
    wide, deep, drop = RIB_WIDE[index], RIB_DEEP[index], RIB_DROP[index]
    whole = curve([
        (0.012, 0.006, 0.0), (0.35 * wide + 0.008, 0.036, -0.03 * drop), (0.80 * wide, 0.016, -0.22 * drop), (wide, -0.30 * deep, -0.48 * drop),
        (0.93 * wide, -0.62 * deep, -0.74 * drop), (0.64 * wide, -0.90 * deep, -0.94 * drop), (0.26 * wide, -deep, -drop),
    ], 61)
    path = whole[np.linspace(0, 60 * RIB_ENDS[index] * broken, 12).astype(int)]
    flat = np.column_stack([np.linspace(0.0052, 0.0040, 12), np.linspace(0.0062, 0.0088, 12)])
    flat[0] *= 1.25

    return tube(path, flat, 6)


def collarbone() -> tuple:
    return tube(curve([(0.014, -0.080, -0.012), (0.060, -0.084, 0.002), (0.115, -0.050, 0.012), (0.160, -0.010, 0.006)], 9), np.column_stack([np.linspace(0.0085, 0.0095, 9), np.linspace(0.0085, 0.0055, 9)]), 6)


def shoulder_blade() -> tuple:
    """Plate, ridge and the roof over the joint; the socket is at the end of its outer edge."""
    edge = [vec(0.050, 0.070, 0.004), vec(0.066, 0.086, -0.150), vec(0.148, 0.026, -0.040)]
    plate = [tube([edge[0] * (1 - t) + edge[1] * t, edge[2] * (1 - t * 0.55) + edge[1] * t * 0.55], [(0.021, 0.0032), (0.017, 0.0050)], 6, (0.5, 0.8, 0.0)) for t in (0.1, 0.34, 0.58, 0.8)]
    ridge = tube([(0.058, 0.082, -0.020), (0.110, 0.072, -0.004), (0.156, 0.030, 0.012), (0.168, 0.000, 0.010)], [0.005, 0.0075, 0.0085, 0.0065], 6)

    return joined(plate + [ridge])


def forearm(elbow: tuple, wrist: tuple, side: int) -> tuple:
    """Both bones, already in their place: each runs from the elbow's frame to its own side of the hand's, so they cross
    when the palm turns. side: 1 the left arm, -1 the right one."""
    def at(frame: tuple, x: float, y: float, z: float) -> np.ndarray:
        return frame[0] @ vec(x * side, y, z) + frame[1]

    inner = [at(elbow, -0.008, 0.018, 0.014), at(elbow, -0.008, 0.008, -0.014), at(elbow, -0.008, 0.006, -0.060), None, at(wrist, -0.012, 0.002, 0.012), at(wrist, -0.012, 0.002, 0.001)]
    outer = [at(elbow, 0.014, -0.006, -0.008), at(elbow, 0.014, -0.006, -0.022), at(elbow, 0.013, -0.005, -0.050), None, at(wrist, 0.011, 0.000, 0.018), at(wrist, 0.010, 0.000, 0.001)]

    # Between its ends each bone bows a little, away from the other.
    for bone, out in ((inner, -0.004), (outer, 0.006)):
        bone[3] = bone[2] * 0.45 + bone[4] * 0.55 + elbow[0][:, 0] * out * side

    return joined([
        tube(inner, [0.0105, 0.0115, 0.0078, 0.0064, 0.0062, 0.0078], 7, elbow[0][:, 1]),
        tube(outer, [0.0108, 0.0074, 0.0070, 0.0070, 0.0094, 0.0124], 7, elbow[0][:, 1]),
    ])


def calf_bone() -> tuple:
    return tube([(0.038, 0.014, -0.028), (0.037, 0.014, -0.050), (0.034, 0.012, -0.190), (0.025, 0.004, -0.345), (0.025, 0.004, -0.378)], [0.0105, 0.0068, 0.0062, 0.0075, 0.0100], 6, (0, 1, 0))


def _finger(base, head, aside: float, lengths: tuple, curls: tuple, size: float) -> list:
    """A palm bone and its joints, each turned `curls` degrees more towards the palm (-Y)."""
    found = [tube(curve([base, (np.asarray(base) + head) / 2 + (0, 0.003, 0), head], 4), np.array([1.15, 0.8, 0.8, 1.25]) * size, 6, (0, 1, 0))]
    spot, angle = np.asarray(head, float), 0.0

    for long, curl in zip(lengths, curls):
        angle += math.radians(curl)
        way = vec(aside * math.cos(angle), -math.sin(angle), -math.cos(angle))
        after = spot + unit(way) * long
        found.append(tube([spot + unit(way) * size, (spot + after) / 2, after], np.array([1.05, 0.68, 0.9]) * size, 5, (0, 1, 0)))
        spot, size = after + unit(way) * size * 0.5, size * 0.88

    return found


def hand(curls: tuple = (14, 22, 14), spread: float = 1.0) -> tuple:
    """The left one, hanging from the wrist: fingers to -Z, palm to -Y, thumb to +X."""
    found = [knob((x, y, z), (0.0085, 0.008, 0.008)) for x, y, z in ((0.018, -0.002, -0.010), (0.004, 0, -0.008), (-0.011, 0, -0.010), (0.021, -0.003, -0.024), (0.007, 0, -0.023), (-0.007, 0, -0.023), (-0.019, 0.001, -0.022))]

    for index, (x, long) in enumerate(((0.021, 0.062), (0.006, 0.060), (-0.009, 0.055), (-0.022, 0.049))):
        fan = (1.4 - index) * 0.10 * spread
        found += _finger((x * 0.85, 0, -0.033), vec(x * 1.25 + fan * 0.03, 0, -0.033 - long), fan, (0.042 - 0.003 * abs(index - 1), 0.026, 0.018), curls, 0.0056 - 0.0004 * index)

    return joined(found + _finger((0.024, -0.004, -0.030), vec(0.046, -0.014, -0.066), 0.45, (0.032, 0.025), (curls[0] * 0.5, curls[1] * 0.5), 0.0060))


def foot() -> tuple:
    """The left one, from the ankle: toes to -Y, sole at -0.07."""
    found = [
        knob((0, 0.002, -0.020), (0.022, 0.030, 0.017), 8), knob((0.004, 0.038, -0.044), (0.019, 0.034, 0.024), 8),
        knob((-0.014, -0.034, -0.030), (0.015, 0.017, 0.016)), knob((0.016, -0.032, -0.040), (0.015, 0.020, 0.014)),
        knob((-0.018, -0.056, -0.038), (0.011, 0.014, 0.014)), knob((-0.001, -0.056, -0.038), (0.010, 0.013, 0.012)),
    ]

    for index, x in enumerate((-0.030, -0.010, 0.007, 0.022, 0.036)):
        long = (0.060, 0.070, 0.066, 0.060, 0.056)[index]
        size = 0.0085 if index == 0 else 0.0058
        start, head = vec(x * 0.66, -0.066, -0.040), vec(x, -0.070 - long, -0.060)
        toes = (0.030, 0.022) if index == 0 else (0.024, 0.013, 0.009)
        found.append(tube(curve([start, (start + head) / 2 + (0, 0, 0.005), head], 4), np.array([1.2, 0.8, 0.8, 1.2]) * size, 6))
        for step, toe in enumerate(toes):
            after = head + vec(x * 0.06, -toe, 0.002 - 0.004 * step)
            found.append(tube([head + (0, -size, 0), (head + after) / 2 + (0, 0, 0.002), after], np.array([1.0, 0.7, 0.85]) * size, 5))
            head = after + (0, -size * 0.5, 0)

    return joined(found)


def teeth(middle: tuple, reach: tuple, low: float, high: float, count: int) -> tuple:
    """Round the front of a jaw, from `low` (the tip) to `high` (in the bone)."""
    found = []

    for angle in np.linspace(-74, 74, count):
        turn = math.radians(angle)
        spot = vec(middle[0] + reach[0] * math.sin(turn), middle[1] - reach[1] * math.cos(turn), 0)
        long = 0.86 + 0.14 * math.cos(turn * 2.0)
        size = (0.0036, 0.0026) if abs(angle) < 45 else (0.0042, 0.0038)
        tip = spot + (0, 0, high + (low - high) * long)
        found.append(tube([spot + (0, 0, high), (spot + (0, 0, high) + tip) / 2, tip], np.array([(0.8, 0.8), (1.0, 1.0), (0.92, 0.7)]) * size, 5, (math.sin(turn), -math.cos(turn), 0)))

    return joined(found)
