"""How the wood of Holdfast is drawn: boughs and roots that bend, bark in furrows with moss on what looks at the sky, and
the ground of the mound the roots run over (world/holdfast_ground.gd, whose numbers these repeat).

Axes: x east, y north, z up from the top of the mound; the origin is the foot of the tree. Numbers are Claude's, the
owner chose none."""

import math

import numpy as np

from haven_mesh import Mesh, noise, smooth_step, srgb, unit

TOP, TERRACE = 44.0, 37.5
TOP_RADIUS, TERRACE_FROM, TERRACE_TO, FOOT = 27.0, 41.0, 70.0, 128.0
BARK = [srgb(tone) for tone in ("8A7864", "6E5E4E", "A08E76")]
FURROW = srgb("3A322B")
MOSS = [srgb(tone) for tone in ("7C9A44", "5E8040", "94AC4E")]


def ground(x, y):
    """Height of the mound, from its top."""
    away = np.hypot(x, y)
    slope = (TERRACE - TOP) * smooth_step(TOP_RADIUS, TERRACE_FROM, away)

    return slope + (12.0 - TERRACE) * smooth_step(TERRACE_TO, FOOT, away)


def smooth(nodes: list, step: float) -> np.ndarray:
    """Points `step` apart on the soft line through nodes; every column (place, radius) bends alike."""
    nodes = np.asarray(nodes, dtype=float)
    nodes = np.concatenate([[2 * nodes[0] - nodes[1]], nodes, [2 * nodes[-1] - nodes[-2]]])
    made = []

    for number in range(1, len(nodes) - 2):
        before, start, end, after = nodes[number - 1 : number + 3]
        count = max(2, round(float(np.linalg.norm((end - start)[:3])) / step))

        for share in np.arange(count) / count:
            made.append(0.5 * (2 * start + (end - before) * share + (2 * before - 5 * start + 4 * end - after) * share**2 + (3 * start - before - 3 * end + after) * share**3))

    return np.array([*made, nodes[-2]])


def frames(path: np.ndarray) -> tuple:
    """A side and an over for every point, carried along without twisting."""
    ahead = np.gradient(path, axis=0)
    ahead /= np.linalg.norm(ahead, axis=1, keepdims=True)
    side = unit(np.cross(ahead[0], (0.0, 0.0, 1.0) if abs(ahead[0][2]) < 0.9 else (0.0, 1.0, 0.0)))
    sides = []

    for way in ahead:
        side = unit(side - way * (side @ way))
        sides.append(side)

    sides = np.array(sides)

    return sides, np.cross(ahead, sides)


def bark(mesh: Mesh, grid: np.ndarray, hearts: np.ndarray, moss: float = 0.7, tone: float = 1.0, key: str = "bark") -> None:
    """A round sheet (last column on the first) painted as bark; hearts: the middle of each row."""
    rows, columns = grid.shape[:2]
    wrapped = np.concatenate([grid[:, -2:-1], grid, grid[:, 1:2]], axis=1)
    across, down = np.gradient(wrapped, axis=1)[:, 1:-1], np.gradient(grid, axis=0)
    normals = np.cross(across, down).reshape(-1, 3)
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-9)
    points = grid.reshape(-1, 3)
    out = points - np.repeat(hearts, columns, axis=0)
    first = (np.arange(rows - 1)[:, None] * columns + np.arange(columns - 1)).ravel()
    triangles = np.concatenate([np.stack([first, first + 1, first + columns + 1], 1), np.stack([first, first + columns + 1, first + columns], 1)])

    if np.sum(normals * out) < 0.0:
        normals, triangles = -normals, triangles[:, ::-1]

    reach = np.linalg.norm(out, axis=1)
    mean = np.repeat(reach.reshape(rows, columns).mean(axis=1), columns)
    deep = np.clip((mean - reach) / np.maximum(mean * 0.1, 0.05), -1.0, 1.0)
    broad, fine = noise(points, 0.12, 41), noise(points, 0.8, 42)
    color = BARK[0] + (BARK[1] - BARK[0]) * smooth_step(0.35, 0.75, broad)[:, None]
    color = color + (BARK[2] - color) * (0.5 * smooth_step(0.55, 0.85, fine))[:, None]
    color = color + (FURROW - color) * (0.6 * smooth_step(0.0, 0.9, deep))[:, None]
    green = smooth_step(0.05, 0.75, normals[:, 2] + 0.7 * (noise(points, 0.22, 43) - 0.5) + 0.35 * (fine - 0.5)) * moss
    hue = MOSS[1] + (MOSS[0] - MOSS[1]) * smooth_step(0.3, 0.7, fine)[:, None] + (MOSS[2] - MOSS[0]) * (0.6 * smooth_step(0.6, 0.8, broad))[:, None]
    mesh.add(key, points, normals, triangles, np.clip((color + (hue - color) * green[:, None]) * tone, 0.0, 1.0))


def bough(mesh: Mesh, nodes: list, sides: int = 16, step: float = 1.1, moss: float = 0.7, seed: int = 0, flat: float = 0.0, ropes: float = 0.13) -> np.ndarray:
    """A bough or a root through (x, y, z, radius) nodes: strands twist round it, and it ends in a point. flat: how much
    of its upper side is worn level. Returns the line it follows, with its radius."""
    line = smooth(nodes, step if mesh.detail else step * 3.2)
    sides = sides if mesh.detail else max(sides // 2, 6)
    path, radius = line[:, :3], np.maximum(line[:, 3], 0.03)
    side, over = frames(path)
    run = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    turns = np.linspace(0.0, math.tau, sides + 1)
    strands = 3 + seed % 3
    wave = np.sin(strands * turns[None, :] + run[:, None] * 0.16 / max(radius.max() * 0.25, 0.3) + seed)
    wave = np.sign(wave) * np.abs(wave) ** 0.7
    small = np.sin((strands * 2 + 1) * turns[None, :] - run[:, None] * 0.11 + seed * 1.7)
    reach = radius[:, None] * (1.0 + ropes * wave + ropes * 0.35 * small)
    grid = path[:, None] + (side[:, None] * np.cos(turns)[None, :, None] + over[:, None] * np.sin(turns)[None, :, None]) * reach[..., None]
    lumps = (noise(grid.reshape(-1, 3), 0.5 / max(radius.max() * 0.35, 0.4), 50 + seed) - 0.5).reshape(grid.shape[:2])
    lumps[:, -1] = lumps[:, 0]
    grid += (grid - path[:, None]) * (0.28 * lumps[..., None])

    if flat:
        level = path[:, None, 2] + radius[:, None] * flat
        grid[..., 2] = np.where(grid[..., 2] > level, level + (grid[..., 2] - level) * 0.12, grid[..., 2])

    bark(mesh, grid, path, moss)

    return line


def body(mesh: Mesh, line: np.ndarray, every: int = 4, lift: float = 0.0) -> None:
    """Collision round a bough: one hull for each few steps."""
    side, over = frames(line[:, :3])

    for first in range(0, len(line) - 1, every):
        last = min(first + every, len(line) - 1)
        ring = [line[row, :3] + (side[row] * math.cos(turn) + over[row] * math.sin(turn)) * line[row, 3] * 0.97 for row in (first, last) for turn in np.linspace(0.0, math.tau, 9)[:-1]]
        mesh.solid([spot + np.array([0.0, 0.0, lift]) for spot in ring])
