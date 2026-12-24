"""Stones of the floor's small secrets: the knights of the Oathbreaker's road (whole, headless, thrown down), the
barrow door on the Old Barrow's shell with its slab, and the standing stone with a line of the rhyme. Every knight looks
along -y (the game's +z); z = 0 is the ground. Numbers are Claude's."""

import math

import numpy as np

import haven_works as works
from haven_house import UP, srgb
from haven_mesh import Mesh

STONE = [srgb(tone) for tone in ("A3A498", "94968C", "AEAEA0", "868980")]
MOSS = srgb("5E7040")
LEAVES = [srgb("5F7A3A"), srgb("7C9148"), srgb("48622F")]
GROWN = 1.28
PLINTH = 1.05 * GROWN
SIZE = 1.95 * GROWN  # a knight of two and a half men's height


class Figure:
    """Draws rounded parts through a frame, so that the same knight can stand or lie."""

    def __init__(self, mesh: Mesh, origin, axes=np.eye(3), size: float = SIZE) -> None:
        self.mesh, self.origin, self.axes, self.size = mesh, np.asarray(origin, dtype=float), np.asarray(axes, dtype=float), size

    def at(self, point) -> np.ndarray:
        return self.origin + self.axes.T @ (np.asarray(point, dtype=float) * self.size)

    def paint(self, points: np.ndarray, tone) -> np.ndarray:
        """Moss where the stone looks at the sky and down the folds."""
        wave = np.sin(points[..., 0] * 5.1 + points[..., 2] * 3.7) * np.sin(points[..., 1] * 6.3 - points[..., 2] * 2.9)
        share = np.clip(0.18 + 0.38 * wave, 0.0, 0.6)[..., None]

        return np.asarray(tone) * (1.0 - share) + MOSS * share

    def limb(self, spots: list, tone, sides: int = 14) -> None:
        """A closed round part through (point, half width, half depth) sections, squared to the way it runs."""
        sides = sides if self.mesh.detail else 7
        points = [np.asarray(spot[0], dtype=float) for spot in spots]
        rows = []

        for index, (_, wide, deep) in enumerate(spots):
            along = points[min(index + 1, len(points) - 1)] - points[max(index - 1, 0)]
            along /= np.linalg.norm(along)
            right = np.array([1.0, 0.0, 0.0]) - along * along[0]
            right = right / np.linalg.norm(right) if np.linalg.norm(right) > 0.15 else np.array([0.0, 1.0, 0.0])
            front = np.cross(along, right)
            rows.append([self.at(points[index] + right * wide * math.cos(turn) + front * deep * math.sin(turn)) for turn in np.linspace(0.0, math.tau, sides + 1)])

        rows = [[self.at(points[0])] * (sides + 1), *rows, [self.at(points[-1])] * (sides + 1)]
        grid = np.array(rows)
        self.mesh.sheet("stone", grid, self.paint(grid, tone).reshape(-1, 3), uv_scale=2.0)

    def block(self, center, size, tone, bevel: float = 0.02, tilt: float = 0.0) -> None:
        turn = np.array([[1, 0, 0], [0, math.cos(tilt), math.sin(tilt)], [0, -math.sin(tilt), math.cos(tilt)]]) @ self.axes
        self.mesh.block("stone", self.at(center), np.asarray(size) * self.size, tone, bevel * self.size, turn)


def legs(figure: Figure, tone, shod: bool = True) -> None:
    for side in (-1.0, 1.0):
        x = side * 0.17

        if shod:
            figure.block((x, -0.07, 0.04), (0.15, 0.34, 0.09), tone, 0.03)

        figure.limb([((x, 0.0, 0.05), 0.075, 0.09), ((x, 0.01, 0.25), 0.09, 0.105), ((x, 0.0, 0.44), 0.075, 0.09), ((x, -0.03, 0.5), 0.095, 0.115), ((x, 0.0, 0.56), 0.085, 0.1), ((x * 0.85, 0.0, 0.85), 0.115, 0.13)], tone)

    # The skirt of the surcoat, open over the knees.
    folds = 24 if figure.mesh.detail else 9
    rows = []

    for z, wide, deep in ((0.98, 0.2, 0.15), (0.86, 0.25, 0.19), (0.66, 0.29, 0.23), (0.47, 0.33, 0.27)):
        row = []

        for step in range(folds + 1):
            turn = math.tau * step / folds
            wave = 1.0 + 0.09 * math.sin(turn * 8.0) * (0.98 - z) * 2.0
            row.append(figure.at((wide * wave * math.cos(turn), deep * wave * math.sin(turn), z + 0.03 * math.sin(turn * 5.0) * (0.98 - z))))

        rows.append(row)

    grid = np.array(rows)
    figure.mesh.sheet("stone", grid, figure.paint(grid, np.asarray(tone) * 0.94).reshape(-1, 3), both=True, uv_scale=2.0)


def trunk(figure: Figure, tone) -> None:
    figure.limb([((0, 0, 0.93), 0.185, 0.14), ((0, 0, 1.02), 0.165, 0.125), ((0, -0.01, 1.18), 0.2, 0.145), ((0, -0.015, 1.33), 0.235, 0.16), ((0, 0, 1.43), 0.215, 0.14), ((0, 0, 1.49), 0.12, 0.105), ((0, 0, 1.55), 0.1, 0.1)], tone, 18)
    figure.limb([((0, 0, 1.47), 0.15, 0.13), ((0, 0, 1.5), 0.155, 0.135), ((0, 0, 1.53), 0.13, 0.12)], np.asarray(tone) * 1.06, 14)
    figure.block((0, 0, 0.955), (0.4, 0.31, 0.055), np.asarray(tone) * 0.85, 0.015)
    # The link of the oath on the breast.
    figure.mesh.tube("stone", [figure.at((0.055 * math.cos(turn), -0.17, 1.27 + 0.085 * math.sin(turn))) for turn in np.linspace(0.0, math.tau, 13)], 0.014 * figure.size, np.asarray(tone) * 0.7, 5)

    for side in (-1.0, 1.0):
        x = side * 0.27
        figure.limb([((x * 0.8, 0, 1.52), 0.05, 0.08), ((x, 0, 1.49), 0.11, 0.125), ((x * 1.1, 0, 1.41), 0.115, 0.13), ((x * 1.13, 0, 1.33), 0.1, 0.12)], np.asarray(tone) * 1.05)
        figure.limb([((x * 1.06, 0.0, 1.4), 0.065, 0.07), ((x * 1.16, -0.04, 1.15), 0.06, 0.065), ((x * 1.05, -0.12, 1.08), 0.065, 0.07), ((side * 0.1, -0.29, 1.09), 0.045, 0.05)], tone)
        figure.limb([((side * 0.075, -0.27, 1.06), 0.05, 0.05), ((side * 0.045, -0.31, 1.1), 0.06, 0.06), ((side * 0.02, -0.31, 1.13), 0.04, 0.045)], np.asarray(tone) * 0.95, 9)

    # The cape, down the back to the heels.
    rows = []

    for z, wide, back in ((1.5, 0.2, 0.09), (1.3, 0.29, 0.17), (0.95, 0.31, 0.22), (0.5, 0.36, 0.27), (0.1, 0.42, 0.33)):
        rows.append([figure.at((wide * share, back + 0.035 * math.sin(share * 9.0) * (1.6 - z) - 0.1 * share * share, z)) for share in np.linspace(-1.0, 1.0, 13)])

    grid = np.array(rows)
    figure.mesh.sheet("stone", grid, figure.paint(grid, np.asarray(tone) * 0.9).reshape(-1, 3), both=True, uv_scale=2.0)


def helm(figure: Figure, center, tone) -> None:
    x, y, z = center
    figure.limb([((x, y, z), 0.105, 0.115), ((x, y, z + 0.06), 0.125, 0.14), ((x, y, z + 0.2), 0.125, 0.14), ((x, y, z + 0.29), 0.095, 0.11), ((x, y, z + 0.33), 0.04, 0.05)], tone, 16)
    figure.block((x, y - 0.128, z + 0.17), (0.2, 0.05, 0.024), np.asarray(tone) * 0.25, 0.004)
    figure.block((x, y - 0.142, z + 0.1), (0.022, 0.03, 0.2), np.asarray(tone) * 1.05, 0.006)
    figure.block((x, y + 0.01, z + 0.345), (0.03, 0.26, 0.11), np.asarray(tone) * 0.95, 0.012)


def sword(figure: Figure, tone, broken: bool = False) -> None:
    low = 0.62 if broken else 0.02
    figure.block((0, -0.31, (low + 1.0) * 0.5), (0.085, 0.028, 1.0 - low), np.asarray(tone) * 0.9, 0.01)
    figure.block((0, -0.31, 1.02), (0.36, 0.05, 0.05), np.asarray(tone) * 0.82, 0.014)
    figure.limb([((0, -0.31, 1.03), 0.022, 0.022), ((0, -0.31, 1.22), 0.022, 0.022)], np.asarray(tone) * 0.8, 8)
    figure.limb([((0, -0.31, 1.21), 0.03, 0.02), ((0, -0.31, 1.25), 0.045, 0.03), ((0, -0.31, 1.29), 0.03, 0.02)], np.asarray(tone) * 0.82, 9)


def plinth(mesh: Mesh, broken: bool = False) -> None:
    g = GROWN

    for step, (wide, tall, z) in enumerate(((2.3 * g, 0.42 * g, -0.12), (1.9 * g, 0.5 * g, 0.42 * g - 0.12), (1.62 * g, 0.25 * g, PLINTH - 0.25 * g))):
        parts = 3 if step < 2 else 2

        for column in range(parts):
            for row in range(parts):
                size = wide / parts
                lift = mesh.random.uniform(-0.02, 0.015) if not broken else mesh.random.uniform(-0.07, 0.03)
                mesh.block("stone", ((column + 0.5) * size - wide * 0.5, (row + 0.5) * size - wide * 0.5, z + tall * 0.5 + lift), (size - 0.02, size - 0.02, tall), mesh.tone(mesh.random.choice(works.OLD), 0.1), 0.05)

    front = -0.97 * g
    mesh.block("stone", (0.0, front, 0.56 * g), (0.95 * g, 0.08, 0.3 * g), np.asarray(STONE[3]) * 0.8, 0.02)

    if mesh.detail:  # a name was cut here, and somebody took a chisel to it
        for row in range(2):
            for number in range(7):
                mesh.block("stone", ((number - 3) * 0.115 * g, front - 0.042, (0.62 - row * 0.12) * g), (0.075 * g, 0.014, mesh.random.uniform(0.02, 0.06) * g), np.asarray(STONE[3]) * 0.45, 0.003)

        for _ in range(3):
            x = mesh.random.uniform(-0.35, 0.35)
            mesh.beam((x - 0.14, front - 0.05, 0.46 * g), (x + 0.12, front - 0.05, 0.68 * g), 0.016, 0.012, STONE[2] * 1.1, (0, -1, 0), "stone", 0.002)

    mesh.solid_box((-0.98 * g, -1.0 * g, -0.3), (0.98 * g, 1.0 * g, PLINTH - 0.05))
    weeds(mesh, 1.25 * g, 12)


def weeds(mesh: Mesh, away: float, count: int) -> None:
    for _ in range(count if mesh.detail else 0):
        turn = mesh.random.uniform(0.0, math.tau)
        mesh.leaves((away * math.cos(turn), away * math.sin(turn), mesh.random.uniform(0.0, 0.25)), (0.3, 0.3, 0.32), 14, LEAVES, 0.13, 1.0)


def whole(mesh: Mesh) -> None:
    figure = Figure(mesh, (0.0, 0.05, PLINTH))
    plinth(mesh)
    legs(figure, STONE[0])
    trunk(figure, STONE[0])
    helm(figure, (0.0, 0.0, 1.53), STONE[2])
    sword(figure, STONE[1])
    mesh.solid_box((-0.78, -0.85, PLINTH - 0.1), (0.78, 0.78, 5.9))


def headless(mesh: Mesh) -> None:
    figure = Figure(mesh, (0.0, 0.05, PLINTH))
    plinth(mesh)
    legs(figure, STONE[1])
    trunk(figure, STONE[1])
    sword(figure, STONE[3], True)
    mesh.solid_box((-0.78, -0.85, PLINTH - 0.1), (0.78, 0.78, 5.1))
    # The head by the plinth's foot, on its cheek, looking at who passes.
    turned = np.array([[0.25, 0.35, 0.9], [0.8, -0.6, 0.0], [0.54, 0.72, -0.43]])
    axes = np.linalg.qr(turned.T)[0].T
    axes[2] *= np.sign(np.linalg.det(axes))
    helm(Figure(mesh, (1.95, -1.2, 0.3), axes), (0.0, 0.0, -0.16), STONE[2])


def fallen(mesh: Mesh) -> None:
    plinth(mesh, True)

    for side in (-1.0, 1.0):  # only the feet stayed
        mesh.block("stone", (side * 0.42, -0.1, PLINTH + 0.15), (0.38, 0.8, 0.4), mesh.tone(STONE[0]), 0.06)

    # He lies along the ditch, face down, half in the earth.
    along = np.array([-0.992, -0.06, 0.03]) / np.linalg.norm((-0.992, -0.06, 0.03))
    aside = np.cross((0.0, 0.24, 0.97), along)
    aside /= np.linalg.norm(aside)
    figure = Figure(mesh, (-1.85, -0.35, 0.4), np.array([aside, np.cross(along, aside), along]))
    legs(figure, STONE[1], False)
    trunk(figure, STONE[1])
    helm(figure, (0.0, 0.0, 1.53), STONE[2])
    mesh.solid_box((-5.9, -1.2, -0.2), (-1.8, 0.45, 1.05))
    weeds(mesh, 2.8, 14)


def door(mesh: Mesh) -> None:
    """A dolmen's mouth looking along +y: two uprights, a capstone, the dark behind them."""
    for side in (-1.0, 1.0):
        mesh.block("stone", (side * 0.92, -0.35, 0.35), (0.5, 0.75, 3.6), mesh.tone(STONE[0], 0.08), 0.12)
        mesh.block("stone", (side * 1.45, -0.6, -0.1), (0.6, 0.9, 2.8), mesh.tone(STONE[3], 0.08), 0.14)
        mesh.block("stone", (side * 0.72, -1.15, 0.3), (0.3, 1.1, 3.2), mesh.tone(STONE[1], 0.08), 0.06)

    mesh.block("stone", (0.05, -0.5, 2.32), (3.0, 1.5, 0.5), mesh.tone(STONE[2], 0.06), 0.16)
    mesh.block("stone", (0.0, -1.75, 0.8), (1.7, 0.25, 2.2), np.asarray(STONE[3]) * 0.6, 0.05)
    mesh.block("paving", (0.0, -0.9, -0.12), (1.6, 1.8, 0.24), mesh.tone(STONE[3]), 0.04)

    for _ in range(16 if mesh.detail else 0):
        mesh.leaves((mesh.random.uniform(-1.7, 1.7), mesh.random.uniform(-1.2, 0.1), mesh.random.choice((0.2, 2.6))), (0.4, 0.4, 0.3), 18, LEAVES, 0.14, 0.7)

    mesh.solid_box((-1.7, -1.9, -0.3), (-0.62, 0.1, 2.5))
    mesh.solid_box((0.62, -1.9, -0.3), (1.7, 0.1, 2.5))


def slab(mesh: Mesh) -> None:
    """The slab that shuts it, with a spiral cut in it."""
    mesh.block("stone", (0.0, 0.0, 1.0), (1.3, 0.22, 2.1), mesh.tone(STONE[2], 0.05), 0.1)
    spiral = [np.array([(0.05 + 0.06 * turn) * math.cos(turn), 0.115, 1.15 + (0.05 + 0.06 * turn) * math.sin(turn)]) for turn in np.linspace(0.0, 7.4, 34)]
    mesh.tube("stone", spiral, 0.022, np.asarray(STONE[3]) * 0.55, 5)
    mesh.solid_box((-0.65, -0.12, 0.0), (0.65, 0.12, 2.05))


def rhyme(mesh: Mesh) -> None:
    """A waist-high standing stone with a spiral and two worn lines."""
    mesh.block("stone", (0.0, 0.0, 0.45), (0.62, 0.3, 1.3), mesh.tone(STONE[0], 0.06), 0.11)
    spiral = [np.array([(0.02 + 0.02 * turn) * math.cos(turn), -0.158, 0.82 + (0.02 + 0.02 * turn) * math.sin(turn)]) for turn in np.linspace(0.0, 7.0, 26)]
    mesh.tube("stone", spiral, 0.011, np.asarray(STONE[3]) * 0.45, 5)

    for row in range(3 if mesh.detail else 0):
        for number in range(6):
            mesh.block("stone", ((number - 2.5) * 0.075, -0.155, 0.55 - row * 0.1), (0.05, 0.016, 0.045), np.asarray(STONE[3]) * 0.5, 0.003)

    mesh.solid_box((-0.3, -0.16, -0.2), (0.3, 0.16, 1.1))
    weeds(mesh, 0.4, 7)


PIECES = {"oath_knight": whole, "oath_knight_headless": headless, "oath_knight_fallen": fallen, "barrow_door": door, "barrow_slab": slab, "rhyme_stone": rhyme}
