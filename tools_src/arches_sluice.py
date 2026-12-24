"""A sluice of the Long Arches: two stone cheeks over the channel's low walls with a beam and an iron screw across,
the plank gate that shuts the channel, and the wheel that lifts it. Axes: x along the water, z = 0 the channel's floor;
the wheel's own origin is its hub (ArchesSluice.WHEEL_AT). Numbers are Claude's."""

import math

import numpy as np

import haven_works as works
from haven_house import IRON, PALE_TIMBER, TIMBER, UP, srgb
from haven_mesh import Mesh

CHEEK = 1.42  # from the middle of the channel to the middle of a cheek
TALL = 3.2
WHEEL = (-0.95, 1.0, 1.62)
BOARD = [srgb(tone) for tone in ("6B5A45", "7A674F", "5C4C3A", "84735A")]
RUST = srgb("7A4A33")


def frame(mesh: Mesh) -> None:
    for side in (-1.0, 1.0):
        z = -0.3

        for tall, wide in ((0.8, 0.86), (0.75, 0.74), (0.7, 0.7), (0.75, 0.68), (0.45, 0.8)):
            mesh.block("stone", (0.0, side * CHEEK, z + tall * 0.5), (wide, 0.56, tall - 0.02), mesh.tone(mesh.random.choice(works.OLD), 0.1), 0.06)
            z += tall

        mesh.block("iron", (0.0, side * (CHEEK - 0.29), 1.5), (0.2, 0.05, 3.0), RUST, 0.01)
        mesh.solid_box((-0.4, side * CHEEK - 0.3, -0.3), (0.4, side * CHEEK + 0.3, TALL))

    for x in (-0.2, 0.2):
        mesh.beam((x, -CHEEK - 0.42, TALL + 0.1), (x, CHEEK + 0.42, TALL + 0.1), 0.24, 0.26, mesh.tone(TIMBER))

    mesh.block("iron", (0.0, 0.0, TALL + 0.3), (0.72, 0.5, 0.12), IRON, 0.02)
    mesh.lathe("iron", (0.0, 0.0, TALL + 0.36), [(0.0, 0.0), (0.2, 0.0), (0.2, 0.16), (0.11, 0.24), (0.11, 0.34), (0.0, 0.34)], 10, RUST)
    # The wheel's stand on the low wall, and the shaft that turns the screw.
    x, y, z = WHEEL
    mesh.block("stone", (x, y + 0.42, 1.0), (0.42, 0.5, 0.5), mesh.tone(works.OLD[2], 0.08), 0.05)
    mesh.beam((x, y + 0.42, 1.2), (x, y + 0.42, z + 0.3), 0.2, 0.2, mesh.tone(TIMBER), (0, 1, 0))
    mesh.tube("iron", [(x, y + 0.02, z), (x, y + 0.6, z)], 0.06, IRON, 8)
    mesh.tube("iron", [(x, y + 0.56, z), (x * 0.5, y + 0.62, z + 1.0), (0.0, y + 0.5, TALL + 0.32)], 0.035, IRON, 6)
    # The mark of whoever kept the water: one link, in wine, over the gate.
    mesh.block("wood", (-0.36, 0.0, TALL + 0.05), (0.06, 0.9, 0.5), PALE_TIMBER, 0.02)
    mesh.tube("iron", [(-0.41, 0.16 * math.cos(turn) + math.copysign(0.09, math.cos(turn)), TALL + 0.05 + 0.14 * math.sin(turn)) for turn in np.linspace(0.1, math.tau + 0.1, 19)], 0.03, works.WINE, 5)

    for _ in range(9 if mesh.detail else 0):
        side = mesh.random.choice((-1.0, 1.0))
        mesh.leaves((mesh.random.uniform(-0.4, 0.4), side * (CHEEK + 0.2), mesh.random.uniform(0.6, 3.0)), (0.3, 0.2, 0.35), 16, [srgb("5F7A3A"), srgb("7C9148"), srgb("48622F")], 0.13, 0.6)


def gate(mesh: Mesh) -> None:
    for number in range(5):
        y = (number - 2) * 0.43
        mesh.block("wood", (0.0, y, 0.44 + mesh.random.uniform(-0.02, 0.02)), (0.1, 0.42, 0.88), mesh.tone(mesh.random.choice(BOARD)), 0.015)

    for z in (0.18, 0.7):
        for x in (-0.07, 0.07):
            mesh.block("iron", (x, 0.0, z), (0.03, 2.14, 0.1), RUST, 0.008)

    for y in np.linspace(-0.95, 0.95, 6 if mesh.detail else 0):
        for z in (0.18, 0.7):
            mesh.block("iron", (-0.09, y, z), (0.03, 0.05, 0.05), IRON, 0.01)

    mesh.tube("iron", [(0.0, 0.0, 0.8), (0.0, 0.0, TALL + 0.75)], 0.045, IRON, 8)


def wheel(mesh: Mesh) -> None:
    ring = [np.array([0.46 * math.cos(turn), -0.02, 0.46 * math.sin(turn)]) for turn in np.linspace(0.0, math.tau, 25)]
    mesh.tube("iron", ring, 0.04, RUST, 7)
    mesh.block("iron", (0.0, 0.0, 0.0), (0.16, 0.16, 0.16), IRON, 0.03)

    for number in range(5):
        turn = math.tau * number / 5
        out = np.array([math.cos(turn), 0.0, math.sin(turn)])
        mesh.beam(out * 0.05 - UP * 0.0, out * 0.46, 0.05, 0.04, IRON, (0, 1, 0), "iron", 0.008)
        mesh.tube("wood", [out * 0.46 + (0.0, -0.02, 0.0), out * 0.46 + (0.0, -0.2, 0.0)], 0.032, mesh.tone(PALE_TIMBER), 6)


def tank(mesh: Mesh) -> None:
    """Where the line ends: an eight-sided stone tank on the slope below the village, and the lead pipe that leaves it.
    z = 0 is the ground at its middle; the pipe runs along x."""
    inner, thick, rim, low = 2.7, 0.62, 1.3, -1.9
    wide = 2 * (inner + thick) * math.tan(math.pi / 8)

    for side in range(8):
        turn = math.tau * side / 8
        out, along = np.array([math.cos(turn), math.sin(turn), 0.0]), np.array([-math.sin(turn), math.cos(turn), 0.0])
        z = low

        for row, tall in enumerate((0.7, 0.62, 0.62, 0.6, 0.42)):
            parts = 3 if row % 2 else 2

            for part in range(parts):
                size = wide / parts
                spot = out * (inner + thick * 0.5) + along * (size * (part + 0.5) - wide * 0.5) + UP * (z + tall * 0.5)
                mesh.block("stone", spot, (thick, size - 0.03, tall - 0.025), mesh.tone(mesh.random.choice(works.OLD), 0.1), 0.05, (out, along, UP))

            z += tall

        mesh.block("paving", out * (inner + thick * 0.5) + UP * (rim - 0.02 - 0.018 * (side % 2)), (thick + 0.2, wide + 0.12, 0.2), mesh.tone(works.OLD[2], 0.06), 0.05, (out, along, UP))
        corners = [out * reach + along * half + UP * height for reach in (inner, inner + thick + 0.08) for half in (-wide * 0.5, wide * 0.5) for height in (low, rim + 0.08)]
        mesh.solid(corners)

    mesh.lathe("paving", (0.0, 0.0, 0.0), [(inner + 0.2, 0.2), (0.0, 0.2)][::-1], 8, works.OLD[3] * 0.7)
    # The old lead pipe down to the village, collared in iron, with its cock.
    away = inner + thick
    mesh.tube("iron", [(away - 0.3, 0.0, 0.78), (away + 0.5, 0.0, 0.76), (away + 1.1, 0.0, 0.5), (away + 2.6, 0.0, -0.5)], 0.17, srgb("7C8087"), 10)
    mesh.tube("iron", [(away + 0.02, 0.0, 0.78), (away + 0.14, 0.0, 0.78)], 0.25, RUST, 10)
    mesh.tube("iron", [(away + 0.55, 0.0, 0.74), (away + 0.55, 0.0, 1.12)], 0.05, IRON, 6)
    mesh.beam((away + 0.55, -0.24, 1.14), (away + 0.55, 0.24, 1.14), 0.06, 0.06, RUST, key="iron", bevel=0.01)

    for _ in range(12 if mesh.detail else 0):
        turn = mesh.random.uniform(0.0, math.tau)
        mesh.leaves((3.5 * math.cos(turn), 3.5 * math.sin(turn), mesh.random.uniform(-0.2, 0.5)), (0.4, 0.4, 0.4), 20, [srgb("5F7A3A"), srgb("7C9148"), srgb("48622F")], 0.15, 1.0)


PIECES = {"arches_tank": tank, "arches_sluice": frame, "arches_sluice_gate": gate, "arches_sluice_wheel": wheel}
