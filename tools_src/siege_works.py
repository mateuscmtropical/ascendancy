"""What the people of Glasshaven drag across the south gate on the night the goblins come: rows of sharpened stakes and
an iron fire basket. Metres; x runs along the barrier, the points look along -y (the game's +z, out of the town); z = 0 is
the ground. Numbers are Claude's."""

import math

import numpy as np

from haven_house import srgb
from haven_mesh import Mesh

BARK = srgb("6B4B32")
CUT = srgb("C79A62")
ROPE = srgb("B59B6A")
IRON = srgb("4A4B50")
EMBER = srgb("FF9A3C")
LONG = 2.5
AXLE = 0.66


def _stake(mesh: Mesh, foot, tip, radius: float, seed: int) -> None:
    """A round pole with bark, cut to a pale point at the end that looks out."""
    foot, tip = np.asarray(foot, dtype=float), np.asarray(tip, dtype=float)
    way = (tip - foot) / np.linalg.norm(tip - foot)
    neck = tip - way * 0.34
    side = np.cross(way, [1.0, 0.0, 0.0])
    side /= np.linalg.norm(side)
    other = np.cross(way, side)
    sides = 9 if mesh.detail else 5
    turns = np.linspace(0.0, math.tau, sides + 1)
    ring = lambda at, size: [at + (side * math.cos(turn) + other * math.sin(turn)) * size * (1.0 + 0.07 * math.sin(turn * 3.0 + seed)) for turn in turns]
    bark = np.array([[foot] * (sides + 1), ring(foot, radius), ring(foot + (neck - foot) * 0.5, radius * 0.97), ring(neck, radius * 0.94)])
    point = np.array([ring(neck, radius * 0.95), ring(neck + way * 0.17, radius * 0.55), [tip] * (sides + 1)])
    mesh.sheet("wood", bark, mesh.tone(BARK, 0.18), uv_scale=1.6)
    mesh.sheet("wood", point, mesh.tone(CUT, 0.1), uv_scale=1.6)


def stakes(mesh: Mesh) -> None:
    """A log with stakes through it, crossed, as a cheval de frise."""
    count = 7
    log = [np.array([x, 0.0, AXLE + 0.02 * math.sin(x * 3.0)]) for x in np.linspace(-LONG * 0.5, LONG * 0.5, 7)]
    mesh.tube("wood", log, 0.105, mesh.tone(BARK * 0.9, 0.12), 10 if mesh.detail else 6)

    for end in (-1.0, 1.0):
        mesh.lathe("wood", (end * LONG * 0.5 - end * 0.01, 0.0, AXLE - 0.104), [(0.0, 0.0), (0.09, 0.02), (0.1, 0.1), (0.09, 0.19), (0.0, 0.21)], 8, mesh.tone(CUT, 0.08))

    for index in range(count):
        x = (index / (count - 1) - 0.5) * (LONG - 0.34)
        lean = 0.07 * math.sin(index * 2.3)
        out = 0.78 + 0.07 * math.sin(index * 4.1)
        _stake(mesh, (x - lean, 0.62, 0.0), (x + lean, -out, 1.36 + 0.1 * math.cos(index * 3.7)), 0.055, index)

        if index % 2 == 0:
            _stake(mesh, (x + 0.12, -0.6, 0.0), (x + 0.1 - lean, 0.42, 1.18), 0.05, index + 9)

        if mesh.detail:
            for turn in range(3):
                mesh.tube("fabric", [np.array([x - 0.05 + 0.035 * turn, 0.125 * math.cos(a), AXLE + 0.125 * math.sin(a)]) for a in np.linspace(0.0, math.tau, 9)], 0.016, mesh.tone(ROPE, 0.1), 5)

    mesh.solid_box((-LONG * 0.5, -0.55, 0.0), (LONG * 0.5, 0.5, 1.25))


def brazier(mesh: Mesh) -> None:
    """An iron basket on three legs, full of glowing wood."""
    for leg in range(3):
        turn = math.tau * leg / 3.0 + 0.4
        way = np.array([math.cos(turn), math.sin(turn), 0.0])
        mesh.tube("iron", [way * 0.4, way * 0.24 + [0, 0, 0.45], way * 0.2 + [0, 0, 0.8]], 0.024, IRON, 6)

    for height, reach in ((0.78, 0.2), (0.95, 0.27), (1.14, 0.33)):
        mesh.tube("iron", [np.array([reach * math.cos(a), reach * math.sin(a), height]) for a in np.linspace(0.0, math.tau, 19 if mesh.detail else 9)], 0.02, IRON, 6)

    for rib in range(9 if mesh.detail else 5):
        turn = math.tau * rib / (9 if mesh.detail else 5)
        way = np.array([math.cos(turn), math.sin(turn), 0.0])
        mesh.tube("iron", [way * 0.05 + [0, 0, 0.75], way * 0.2 + [0, 0, 0.78], way * 0.27 + [0, 0, 0.95], way * 0.35 + [0, 0, 1.2]], 0.014, IRON, 5)

    mesh.lathe("ember", (0.0, 0.0, 0.8), [(0.0, 0.0), (0.18, 0.02), (0.25, 0.16), (0.2, 0.24), (0.0, 0.29)], 12, EMBER)

    for log in range(4):
        turn = log * 1.7
        way = np.array([math.cos(turn), math.sin(turn), 0.0])
        mesh.tube("wood", [way * -0.2 + [0, 0, 0.98], way * 0.24 + [0, 0, 1.2 + 0.03 * log]], 0.045, BARK * 0.55, 7)

    mesh.solid_box((-0.32, -0.32, 0.0), (0.32, 0.32, 1.2))


PIECES = {"siege_stakes": stakes, "siege_brazier": brazier}
