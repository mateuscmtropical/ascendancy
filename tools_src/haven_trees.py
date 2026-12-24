"""The trees of Glasshaven's yards and markets: a linden that shades the benches and an apple tree, each with the sparse
one seen from afar. Leaves are single folded cards in clumps over a dark heart, so the crown has depth and moves in the
wind (haven_prop.gdshader).

The origin is on the ground under the trunk, z up."""

import math

import numpy as np

import haven_soft_kit as soft
from haven_mesh import Mesh, srgb
from haven_prop_kit import BARK

LINDEN = [srgb(tone) for tone in ("5E9440", "7FB04C", "4B7F3A", "93BC58", "6BA045")]
APPLE_LEAF = [srgb(tone) for tone in ("6F9A4A", "88AC58", "5A853F", "9DB866")]
HEART = srgb("436B30")
APPLES = [srgb(tone) for tone in ("C23B2B", "D65A35", "D9A23C")]


def _clump(mesh: Mesh, at, size, count: int, colors: list, leaf: float) -> None:
    """A ball of leaves round a dark heart that closes the crown."""
    rings = [(math.cos(tilt) * size[0] * 0.74, math.sin(tilt) * size[2] * 0.74) for tilt in np.linspace(-1.45, 1.45, 6)]
    mesh.lathe("leaf", at, rings, 9 if mesh.detail else 6, mesh.tone(HEART, 0.08))
    mesh.leaves(at, size, count, colors, leaf, 0.0)


def _limb(mesh: Mesh, start, end, thick: float, bend: float) -> None:
    """A branch in two lengths, the outer one thinner."""
    start, end = np.asarray(start, dtype=float), np.asarray(end, dtype=float)
    path = [start + (end - start) * share + np.array([0.0, 0.0, bend * math.sin(math.pi * share)]) for share in np.linspace(0, 1, 7 if mesh.detail else 3)]
    half = len(path) // 2
    mesh.tube("wood", path[: half + 1], thick, mesh.tone(BARK, 0.08), 7 if mesh.detail else 4)
    mesh.tube("wood", path[half:], thick * 0.62, mesh.tone(BARK, 0.08), 6 if mesh.detail else 4)


def yard_tree(mesh: Mesh) -> None:
    """A linden of eight metres: a trunk that spreads into its roots, seven limbs, a crown in heaps."""
    sides = 11 if mesh.detail else 6
    mesh.lathe("wood", (0, 0, 0), [(0.56, -0.12), (0.4, 0.1), (0.3, 0.45), (0.26, 1.3), (0.25, 2.2), (0.3, 2.75)], sides, BARK)

    if mesh.detail:
        for number in range(6):
            way = math.tau * number / 6 + mesh.random.uniform(-0.25, 0.25)
            reach = mesh.random.uniform(0.6, 0.85)
            mesh.tube("wood", [(math.cos(way) * share * reach, math.sin(way) * share * reach, 0.3 * (1 - share) ** 2 - 0.05) for share in (0.3, 0.55, 0.8, 1.0)], 0.075, mesh.tone(BARK, 0.08), 6)

    heaps = [(0.0, 0.0, 6.6, 1.75, 1.35), (0.3, -0.2, 5.0, 2.0, 1.3)]

    for number in range(7):
        way = math.tau * number / 7 + mesh.random.uniform(-0.2, 0.2)
        reach, high = mesh.random.uniform(1.75, 2.35), 4.0 + 1.35 * (number % 2) + mesh.random.uniform(-0.25, 0.25)
        at = (math.cos(way) * reach, math.sin(way) * reach, high)
        _limb(mesh, (0, 0, 2.45), at, 0.13, 0.25)
        heaps.append((*at, mesh.random.uniform(1.25, 1.55), mesh.random.uniform(0.9, 1.15)))

    for x, y, z, wide, tall in heaps:
        _clump(mesh, (x, y, z), (wide, wide, tall), int(185 * wide * wide), LINDEN, 0.36)


def yard_apple(mesh: Mesh) -> None:
    """An old apple tree, leaning, its fruit ripe and some of it in the grass."""
    trunk = [(0.0, 0.0, -0.1), (0.05, 0.02, 0.5), (0.16, 0.0, 1.0), (0.2, -0.05, 1.55)]
    mesh.lathe("wood", (0, 0, 0), [(0.27, -0.1), (0.19, 0.1), (0.15, 0.4)], 8, BARK)
    mesh.tube("wood", trunk, 0.135, BARK, 8 if mesh.detail else 5)
    heaps = [(0.25, 0.0, 3.35, 1.05, 0.8)]

    for number in range(5):
        way = math.tau * number / 5 + mesh.random.uniform(-0.25, 0.25)
        at = (0.2 + math.cos(way) * 1.2, math.sin(way) * 1.2, mesh.random.uniform(2.3, 2.95))
        _limb(mesh, trunk[-1], at, 0.075, 0.15)
        heaps.append((*at, mesh.random.uniform(0.75, 0.95), mesh.random.uniform(0.6, 0.75)))

    for x, y, z, wide, tall in heaps:
        _clump(mesh, (x, y, z), (wide, wide, tall), int(290 * wide * wide), APPLE_LEAF, 0.23)

        for _ in range(6 if mesh.detail else 0):
            way, tilt = mesh.random.uniform(0, math.tau), mesh.random.uniform(-0.9, 0.35)
            spot = np.array([x + math.cos(way) * math.cos(tilt) * wide, y + math.sin(way) * math.cos(tilt) * wide, z + math.sin(tilt) * tall])
            _apple(mesh, spot)

    for _ in range(9 if mesh.detail else 0):
        way, reach = mesh.random.uniform(0, math.tau), mesh.random.uniform(0.5, 1.7)
        _apple(mesh, np.array([math.cos(way) * reach, math.sin(way) * reach, 0.045]))

    if mesh.detail:
        soft.blades(mesh, (0.1, 0.1, 0.0), 26, 0.3, 0.02, APPLE_LEAF, 0.5)


def _apple(mesh: Mesh, at) -> None:
    mesh.lathe("ware", at, [(0.0, -0.05), (0.045, -0.03), (0.055, 0.005), (0.035, 0.042), (0.0, 0.035)], 7, mesh.tone(mesh.random.choice(APPLES), 0.1))


def _afar(draw: callable) -> callable:
    def sparse(mesh: Mesh) -> None:
        mesh.detail = False
        draw(mesh)

    return sparse


TREES = {
    "yard_tree": yard_tree,
    "yard_apple": yard_apple,
    "yard_tree_far": _afar(yard_tree),
    "yard_apple_far": _afar(yard_apple),
}
