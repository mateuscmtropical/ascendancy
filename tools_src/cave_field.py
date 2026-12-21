"""The field math of the dungeons dug into a hill (numpy only): noise, the air of tools_src/cave_shells.py and polygons.

Used by build_cave_shells.py (in Blender) and by plain Python tools that draw the plans.
"""

import json
import math
from pathlib import Path

import numpy as np

FLOOR_CLEAR = 1.3  # no relief on the first metres of every wall, so the floors stay walkable
STYLE = {  # noise size and strength, layer spacing and depth, layer axis
    "sandstone": (0.2, 0.5, 1.2, 0.4, (0.0, 1.0, 0.0)),
    "schist": (0.28, 0.45, 0.48, 0.28, (0.55, 0.72, 0.42)),
}
BULGE = (0.06, 0.9)  # the big swell of the walls: size, metres
COVER = 3.2  # rock over every roof
SLOPE = 0.75  # the cover falls this many metres per metre away from a roof
REACH = 28  # metres the cover spreads
DATA = Path(__file__).resolve().parent / "data"


# ---------- noise ----------

def lattice(ix, iy, iz, seed):
    return np.mod(np.sin(ix * 127.1 + iy * 311.7 + iz * 74.7 + seed * 13.1) * 43758.5453, 1.0)


def value_noise(x, y, z, seed):
    x, y, z = np.broadcast_arrays(x, y, z)
    cells = [np.floor(axis) for axis in (x, y, z)]
    parts = [axis - cell for axis, cell in zip((x, y, z), cells)]
    ease = [part * part * (3.0 - 2.0 * part) for part in parts]
    total = 0.0
    for corner in range(8):
        bits = [(corner >> axis) & 1 for axis in range(3)]
        weight = 1.0
        for axis in range(3):
            weight = weight * (ease[axis] if bits[axis] else 1.0 - ease[axis])
        total = total + weight * lattice(cells[0] + bits[0], cells[1] + bits[1], cells[2] + bits[2], seed)
    return total * 2.0 - 1.0


def fbm(x, y, z, size, seed, octaves=3):
    total, weight = 0.0, 0.5
    for octave in range(octaves):
        scale = size * (2.03 ** octave)
        total = total + weight * value_noise(x * scale + octave * 17.3, y * scale, z * scale, seed + octave)
        weight *= 0.5
    return total


# ---------- air ----------

def section(across, up, half, height, spring, power=2.4):
    """Distance-like field of one cross section with a flat floor (negative inside)."""
    walls = spring * height
    a = across / half
    b = np.maximum(up - walls, 0.0) / np.maximum(height - walls, 0.1)
    field = ((a ** power + b ** power) ** (1.0 / power) - 1.0) * np.minimum(half, height - walls)
    return smooth_max(field, -up, 0.6)


def smooth_max(a, b, k):
    """Max with a rounded crease: the mesher draws no saw teeth where floor and wall meet."""
    h = np.maximum(k - np.abs(a - b), 0.0)
    return np.maximum(a, b) + h * h / (4.0 * k)


def tube(x, y, z, points):
    """A gallery through the points; every point of the air takes the floor of its nearest stretch, so two
    stretches of different slope meet without the rounded end of one leaving a step on the other."""
    best = np.full(x.shape, 1e9)
    level, half, height = np.zeros(x.shape), np.ones(x.shape), np.ones(x.shape)
    for p, q in zip(points, points[1:]):
        dx, dz = q[0] - p[0], q[1] - p[1]
        t = np.clip(((x - p[0]) * dx + (z - p[1]) * dz) / max(dx * dx + dz * dz, 1e-6), 0.0, 1.0)
        across = np.hypot(x - p[0] - dx * t, z - p[1] - dz * t)
        nearer = across < best
        level = np.where(nearer, p[2] + (q[2] - p[2]) * t, level)
        half = np.where(nearer, p[3] + (q[3] - p[3]) * t, half)
        height = np.where(nearer, p[4] + (q[4] - p[4]) * t, height)
        best = np.minimum(best, across)
    return section(best, y - level, half, height, 0.45), level


def room(x, y, z, spec, squash):
    cx, cz, level, radius, height = spec
    return section(np.hypot((x - cx) / squash, z - cz), y - level, radius, height, 0.28, 2.0), np.full(x.shape, float(level))


def box(x, y, z, spec):
    x0, z0, level, x1, z1, top = spec
    q = [np.abs(v - (a + b) / 2.0) - (b - a) / 2.0 for v, a, b in ((x, x0, x1), (y, level, top), (z, z0, z1))]
    outside = np.sqrt(sum(np.maximum(v, 0.0) ** 2 for v in q))
    return outside + np.minimum(np.maximum(np.maximum(q[0], q[1]), q[2]), 0.0), np.full(x.shape, float(level))


def shaft(x, y, z, spec):
    cx, cz, level, radius = spec
    return np.maximum(np.hypot(x - cx, z - cz) - radius, level - y), np.full(x.shape, float(level))


PIECES = {
    "tube": lambda x, y, z, piece: tube(x, y, z, piece[1]),
    "room": lambda x, y, z, piece: room(x, y, z, piece[1], piece[2]),
    "box": lambda x, y, z, piece: box(x, y, z, piece[1]),
    "shaft": lambda x, y, z, piece: shaft(x, y, z, piece[1]),
}


def air(shell, x, y, z):
    """Air field (negative inside) and the floor height of the piece each point belongs to."""
    best, floor = np.full(x.shape, 1e9), np.zeros(x.shape)
    for piece in shell["air"]:
        field, level = PIECES[piece[0]](x, y, z, piece)
        floor = np.where(field < best, level, floor)
        best = np.minimum(best, field)
    return best, floor


def polygon_distance(points, x, z):
    """Signed distance to a polygon in (x, z), negative inside (far away when there is none)."""
    if not points:
        return np.full(x.shape, 1e9)
    best, inside = np.full(x.shape, 1e9), np.zeros(x.shape, bool)
    for (ax, az), (bx, bz) in zip(points, points[1:] + points[:1]):
        dx, dz = bx - ax, bz - az
        t = np.clip(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0.0, 1.0)
        best = np.minimum(best, np.hypot(x - ax - dx * t, z - az - dz * t))
        crosses = ((az > z) != (bz > z)) & (x < ax + (z - az) * dx / (dz if dz else 1e-9))
        inside ^= crosses
    return np.where(inside, -best, best)


def shifted(grid, dz, dx):
    """The grid moved by whole cells, the uncovered border at -50."""
    moved = np.full(grid.shape, -50.0)
    rows, columns = grid.shape
    moved[max(dz, 0):rows + min(dz, 0), max(dx, 0):columns + min(dx, 0)] = grid[max(-dz, 0):rows + min(-dz, 0), max(-dx, 0):columns + min(-dx, 0)]
    return moved


class Hill:
    """The hill top on a 1 m grid over the whole ground of the place, sampled anywhere."""

    def __init__(self, shell, ground):
        self.x0, self.z0, self.step = ground.x0, ground.z0, 1.0
        xs = np.arange(ground.x0, ground.x0 + ground.step * (ground.natural.shape[1] - 1) + 0.01, 1.0)
        zs = np.arange(ground.z0, ground.z0 + ground.step * (ground.natural.shape[0] - 1) + 0.01, 1.0)
        gx, gz = np.meshgrid(xs, zs)
        self.top = hill_top(shell, ground, gx, gz)
        self.sample = lambda x, z: Ground.sample(self, self.top, x, z)


def hollow(shell, x, y, z):
    """The air with the walls swollen and pitted (never the first metres over the floor)."""
    size, strength, _, _, _ = STYLE[shell["style"]]
    space, floor = air(shell, x, y, z)
    wall = np.maximum(np.clip((y - floor) / FLOOR_CLEAR - 0.3, 0.0, 1.0), np.clip(space / 2.0 - 0.5, 0.0, 1.0))
    return space + (strength * fbm(x, y, z, size, 1.0) + BULGE[1] * fbm(x, y, z, BULGE[0], 9.0, 2)) * wall


# ---------- the hill ----------

class Ground:
    def __init__(self, shell):
        data = json.loads((DATA / shell["ground"]).read_text())
        self.x0, self.z0, self.step = data["x0"], data["z0"], data["step"]
        shape = (data["nz"], data["nx"])
        self.natural = np.array(data["natural"]).reshape(shape)
        self.world = np.array(data["world"]).reshape(shape)
        self.color = np.array(data["color"]).reshape(shape + (3,))

    def sample(self, grid, x, z):
        u = np.clip((x - self.x0) / self.step, 0, grid.shape[1] - 1.001)
        v = np.clip((z - self.z0) / self.step, 0, grid.shape[0] - 1.001)
        i, k = u.astype(int), v.astype(int)
        fu, fv = u - i, v - k
        if grid.ndim == 3:
            fu, fv = fu[..., None], fv[..., None]
        top = grid[k, i] * (1 - fu) + grid[k, i + 1] * fu
        low = grid[k + 1, i] * (1 - fu) + grid[k + 1, i + 1] * fu
        return top * (1 - fv) + low * fv


def hill_top(shell, ground, x, z):
    """Height of the hill on a 2D grid: the natural ground over the cut, raised over every roof."""
    cover = np.full(x.shape, -50.0)
    for index, piece in enumerate(shell["air"]):
        rim = shell["open_rim"].get(index)
        if piece[0] == "shaft" or (piece[-1] is True and rim is None):
            continue
        column = np.linspace(0.0, 45.0, 91)
        roof = np.full(x.shape, -50.0)
        for height in column:
            field, _ = PIECES[piece[0]](x, np.full(x.shape, height), z, piece)
            roof = np.where(field < 0.0, height, roof)
        roof = np.where(roof > -50.0, (rim if rim is not None else roof + COVER), -50.0)
        cover = np.maximum(cover, roof)

    spread = cover.copy()
    cells = int(REACH / (x[0, 1] - x[0, 0]))
    for dz in range(-cells, cells + 1):
        for dx in range(-cells, cells + 1):
            fall = math.hypot(dx, dz) * (x[0, 1] - x[0, 0]) * SLOPE
            if fall <= REACH * SLOPE:
                spread = np.maximum(spread, shifted(cover, dz, dx) - fall)
    spread += 0.9 * fbm(x, 0.0, z, 0.08, 3.0, 3) * (spread > 0.0)
    natural, world = ground.sample(ground.natural, x, z), ground.sample(ground.world, x, z)
    cut = np.clip((natural - world) / 0.6, 0.0, 1.0)
    top = np.maximum(natural - 0.35 + 0.7 * cut, spread)
    return np.where(polygon_distance(shell["yard"], x, z) < 0.0, -3.0, top)
