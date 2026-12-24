"""The Linkmite (Creature.Species.LINKMITE), the woodlouse that eats the chain: its plates one by one, so the game can
curl it (LinkmiteModel). Every piece has its origin on the hinge line, front toward -y. Numbers are Claude's."""

import math

import numpy as np

from haven_house import UP, srgb
from haven_mesh import Mesh, noise, smooth_step

SHELL = [srgb(tone) for tone in ("5B5F6E", "666B7A", "4F5361")]
RUST = srgb("B5622F")
BELLY = srgb("D9B79A")
LEG = srgb("C08A62")
HALF, HIGH, LONG = 0.42, 0.5, 0.27


def plate(mesh: Mesh) -> dict:
    """One ring of armour: an arched plate that overlaps the next, pale under, three pairs of legs shared by the rings."""
    turns = np.linspace(-1.25, 1.25, 13)
    grid = np.array([[(HALF * grown * math.sin(turn) * 1.02, along, 0.1 + HIGH * grown * (math.cos(turn) * 0.95 - 0.08)) for turn in turns] for along, grown in ((-LONG * 0.62, 0.93), (-LONG * 0.5, 1.02), (-LONG * 0.1, 1.05), (LONG * 0.35, 0.98), (LONG * 0.75, 0.88))])
    flat = grid.reshape(-1, 3)
    knobs = 0.02 * np.maximum(0.0, np.sin(flat[:, 0] * 21.0)) * np.maximum(0.0, np.cos((flat[:, 1] + 0.05) * 16.0))
    flat = flat + np.stack([flat[:, 0] * 0.0, flat[:, 1] * 0.0, knobs], 1)
    share = smooth_step(0.35, 0.75, noise(flat, 7.0, 3)) * 0.65
    share[:len(turns)] = 1.0
    tones = np.array(SHELL)[(noise(flat, 5.0, 8) * 2.99).astype(int)]
    colors = tones + (RUST - tones) * share[:, None]
    mesh.sheet("iron", flat.reshape(grid.shape), colors, flip=True, both=True)
    under = np.array([[(x, y, 0.07 + 0.05 * abs(x) / HALF) for x in np.linspace(-HALF * 0.8, HALF * 0.8, 5)] for y in (-LONG * 0.5, LONG * 0.55)])
    mesh.sheet("cloth", under, BELLY, both=True)

    for side in (-1, 1):
        for y in (-0.06, 0.08):
            knee = np.array([side * HALF * 0.86, y * 1.3, 0.13])
            mesh.tube("cloth", [(side * HALF * 0.35, y, 0.09), knee, (side * HALF * 0.98, y * 1.6, -0.04)], 0.018, LEG, 5)

    return {}


def head(mesh: Mesh) -> dict:
    """A shovel of iron with two amber eyes, feelers and the jaws that cut chain."""
    grid = np.array([[(0.34 * wide * math.sin(turn), -0.27 * out, 0.08 + 0.42 * tall * max(0.0, math.cos(turn) * 0.95)) for turn in np.linspace(-1.35, 1.35, 11)] for out, wide, tall in ((-0.45, 1.12, 0.98), (0.0, 1.05, 0.95), (0.45, 0.88, 0.72), (0.8, 0.62, 0.42), (1.0, 0.36, 0.14))])
    flat = grid.reshape(-1, 3)
    share = smooth_step(0.4, 0.8, noise(flat, 8.0, 4))
    colors = SHELL[0] + (RUST - SHELL[0]) * share[:, None]
    mesh.sheet("iron", grid, colors, flip=True, both=True)

    for side in (-1, 1):
        mesh.lathe("ember", (side * 0.2, -0.13, 0.33), [(0.0, -0.05), (0.045, -0.02), (0.05, 0.015), (0.0, 0.055)], 8, srgb("FFB040"))
        mesh.tube("cloth", [(side * 0.1, -0.24, 0.2), (side * 0.22, -0.42, 0.36), (side * 0.34, -0.6, 0.3)], 0.013, LEG, 5)
        mesh.tube("iron", [(side * 0.12, -0.2, 0.07), (side * 0.16, -0.34, 0.06), (side * 0.03, -0.4, 0.06)], 0.026, RUST, 5)

    return {}


def tail(mesh: Mesh) -> dict:
    grid = np.array([[(0.33 * wide * math.sin(turn), 0.24 * out, 0.08 + 0.4 * tall * max(0.0, math.cos(turn) * 0.95)) for turn in np.linspace(-1.3, 1.3, 9)] for out, wide, tall in ((-0.45, 1.05, 0.95), (0.1, 0.95, 0.8), (0.6, 0.62, 0.48), (0.95, 0.3, 0.15))])
    mesh.sheet("iron", grid, SHELL[2] * 0.6 + RUST * 0.4, both=True)

    for side in (-1, 1):
        mesh.tube("cloth", [(side * 0.08, 0.2, 0.1), (side * 0.16, 0.36, 0.08)], 0.02, LEG, 5)

    return {}
