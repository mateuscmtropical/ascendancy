"""The Long Arches: the pieces of the aqueduct that crosses the fields from Glasshaven, repeated by the game along its line
(world/long_arches.gd). Each is drawn along x from the middle of a pier, the floor of the channel at z = 0; BAY is the
distance between piers. Numbers are Claude's, the owner chose none."""

import contextlib
import math

import numpy as np

import haven_house as h
import haven_plan as plan
import haven_works as works
from haven_house import STONE, Wall
from haven_mesh import Mesh

BAY = 11.0
STACK = 6.0  # height of one piece of a tall pier


@contextlib.contextmanager
def level_line(mesh: Mesh):
    """Draw the aqueduct's parts along x instead of along the city's line."""
    kept = works.HEAD, works.WAY, works.SIDE
    works.HEAD, works.WAY, works.SIDE = np.zeros(3), np.array([1.0, 0.0, 0.0]), np.array([0.0, -1.0, 0.0])
    mesh.place(0.0, 0.0, -plan.CHANNEL)

    try:
        yield
    finally:
        works.HEAD, works.WAY, works.SIDE = kept


def bay(mesh: Mesh, vines: int) -> None:
    with level_line(mesh):
        works._arch(mesh, works.PIER, BAY - works.PIER, works.SPRING, works.DECK, 3.4)
        works.channel(mesh, 0.0, BAY, tufts=22, vines=vines)


def low_arch(mesh: Mesh) -> None:
    with level_line(mesh):
        works._arch(mesh, works.PIER, BAY - works.PIER, works.LOW_SPRING, works.LOW_DECK, 2.8)


def head(mesh: Mesh) -> None:
    """Upper pier, from the low deck to the spring of the arches."""
    with level_line(mesh):
        works._pier(mesh, 0.0, works.LOW_DECK, works.SPRING, 0.88)


def stack(mesh: Mesh) -> None:
    """One length of the lower pier; its top is z = 0 and the next goes under it."""
    with level_line(mesh):
        mesh.place(0.0, 0.0, -works.LOW_DECK)
        works._pier(mesh, 0.0, works.LOW_DECK - STACK, works.LOW_DECK)


def broken(mesh: Mesh) -> None:
    """The torn end: half an arch that hangs from the pier at x = 0 toward +x."""
    with level_line(mesh):
        works._broken_end(mesh, works.PIER, 6.4)
        works.channel(mesh, 0.0, 6.4, tufts=14, vines=1)


def mouth(mesh: Mesh) -> None:
    """Where the water came out of the hill: a stone face with a barred tunnel, wing walls, a worn step. The channel comes
    in along -x and ends at x = 0."""
    arch = {"at": 3.6, "z": 0.0, "w": 2.0, "h": 1.7, "arch": 1.0}
    face = Wall(mesh, (0.6, 3.6, 0.0), (0, -1, 0), 7.2, [(0.0, 3.4), (3.6, 5.0), (7.2, 3.4)], [arch], -6.0)
    face.stones(works.OLD, 0.42, (0.5, 1.1), 0.06)
    face.head(face.openings[0], [STONE[2], STONE[0]], 0.45, 0.14)
    face.reveal(face.openings[0], 1.6, "stone", works.OLD[3] * 0.6)
    mesh.polygon("iron", [face.at(u, z, -1.5) for u, z in face.outline(face.openings[0])][::-1], np.zeros(3) + 0.004)

    for u in np.linspace(2.85, 4.35, 5):
        mesh.beam(face.at(u, 0.0, -0.4), face.at(u, 2.6, -0.4), 0.07, 0.07, works.IRON, face.out, "iron", 0.012)

    for side in (-1.0, 1.0):
        away = 3.6 * side
        wing = Wall(mesh, (0.6, away, 0.0), (1, 0, 0), 4.8, [(0.0, 3.4), (4.8, 1.0)], bottom=-6.0)
        wing.stones(works.OLD, 0.42, (0.5, 1.1), 0.05)
        mesh.block("stone", (0.45, side * 2.1, 0.9), (0.9, 0.9, 2.2), mesh.tone(works.OLD[2]), 0.1)

    for step in range(6 if mesh.detail else 1):
        first, second = (np.array([0.5, 3.6 - 7.2 * part / 6, 3.45 + 1.6 * (1 - abs(part / 3 - 1))]) for part in (step, step + 1))
        mesh.beam(first, second, 0.75, 0.24, mesh.tone(works.OLD[2], 0.07), key="stone", bevel=0.06)

    mesh.block("paving", (-0.85, 0.0, -0.3), (3.1, 3.1, 0.6), works.OLD[3], 0.04)

    for side in (-1.0, 1.0):
        for step in range(4):
            mesh.block("paving", (-1.35, side * (1.7 + 0.36 * step), -0.62 - 0.3 * step), (1.9, 0.4, 0.7), mesh.tone(works.OLD[2], 0.08), 0.04)
    link = [np.array([0.35, 0.62 * math.cos(angle), 3.9 + 0.4 * math.sin(angle)]) for angle in np.linspace(0, math.tau, 15)]
    mesh.tube("iron", link, 0.09, works.srgb("6B5B4E"), 6)
    h.vine(mesh, face, 1.2, -1.0, 3.6, 1.8, 320)
    h.vine(mesh, face, 6.2, -1.0, 3.2, 1.5, 260)


PIECES = {
    "arches_bay": lambda mesh: bay(mesh, 1),
    "arches_bay_overgrown": lambda mesh: bay(mesh, 5),
    "arches_low": low_arch,
    "arches_head": head,
    "arches_stack": stack,
    "arches_broken": broken,
    "arches_mouth": mouth,
}
