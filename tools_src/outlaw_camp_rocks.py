"""Wind-carved sandstone of the outlaw camps: layered pillars that stand shoulder to shoulder, a goblet, a domed slab.

A rock is one or more columns: rings of vertices whose radius follows a profile, pushed in and out by layers of stone
(each with a groove at its bed), by vertical flutes that deepen toward the crown and by noise."""

import math

from mathutils import Vector, noise

from build_town_houses import srgb
from outlaw_camp_kit import Model, hex_mix

RED, RUST, SAND, LICHEN, SOOT = (srgb(value) for value in ("C4673F", "8E452C", "DDA679", "9C9886", "4F4640"))

PILLAR = ((0.0, 1.32), (0.05, 1.18), (0.16, 1.03), (0.45, 0.95), (0.7, 0.98), (0.88, 1.0), (0.97, 0.86), (1.0, 0.62))
BLUFF = ((0.0, 1.45), (0.06, 1.25), (0.2, 1.0), (0.4, 0.84), (0.6, 0.86), (0.78, 1.0), (0.9, 1.06), (0.97, 0.94), (1.0, 0.7))
BOOT = ((0.0, 2.1), (0.06, 1.85), (0.2, 1.3), (0.42, 0.86), (0.62, 0.72), (0.82, 0.76), (0.95, 0.7), (1.0, 0.46))
GOBLET = ((0.0, 1.5), (0.05, 1.28), (0.14, 0.78), (0.25, 0.5), (0.34, 0.47), (0.5, 0.68), (0.68, 0.9), (0.84, 1.0), (0.97, 1.04), (1.0, 0.9))
DOME = ((0.0, 1.06), (0.2, 1.05), (0.45, 0.98), (0.68, 0.84), (0.86, 0.58), (1.0, 0.24))


def profile_at(profile: tuple, share: float) -> float:
    for (low, first), (high, second) in zip(profile, profile[1:]):
        if share <= high:
            blend = (share - low) / (high - low)

            return first + (second - first) * blend * blend * (3.0 - 2.0 * blend)

    return profile[-1][1]


def stone_tint(height: float):
    """Red below, streaks of sand and rust down the face, grey lichen on the crown and on every ledge."""
    def tint(point: Vector, normal: Vector) -> tuple:
        streak = noise.noise(Vector((point.x * 0.9, point.y * 0.9, point.z * 0.12)))
        patch = noise.noise(point * 0.45 + Vector((7.0, 0.0, 3.0)))
        color = hex_mix(RED, SAND, 0.18 + streak * 0.75)
        color = hex_mix(color, RUST, 0.25 - streak * 0.7 + patch * 0.3)
        crown = (point.z / height - 0.74) * 2.2 + patch * 0.7
        ledge = (normal.z - 0.45) * 1.3 + patch * 0.5
        color = hex_mix(color, LICHEN, min(0.78, max(crown, ledge)))

        return hex_mix(color, SOOT, 0.3 * max(0.0, patch - 0.2))

    return tint


def column(m: Model, center: tuple, size: tuple, profile: tuple, turn: float = 0.0, layers: int = 12, sides: int = 26, flutes: float = 0.05, lean: tuple = (0.0, 0.0), tint=None) -> None:
    """One mass of rock of size (half width, half depth, height) with its convex colliders."""
    half_x, half_y, height = size
    seed = Vector([m.random.uniform(0.0, 90.0) for _ in range(3)])
    cuts = [0.0]

    while cuts[-1] < 1.0:
        cuts.append(cuts[-1] + m.random.uniform(0.6, 1.5) / layers)

    cuts = [cut / cuts[-1] for cut in cuts]
    rings = []

    for low, high in zip(cuts, cuts[1:]):
        out = m.random.uniform(-0.03, 0.03) * (0.4 + low)
        rings += [(low, out - 0.012 - 0.036 * low), (low + (high - low) * 0.22, out), (low + (high - low) * 0.8, out + 0.006)]

    rings.append((1.0, 0.0))
    phase, count = m.random.uniform(0.0, math.tau), m.random.randint(4, 6)

    def place(share: float, layer: float, step: int) -> Vector:
        angle = math.tau * step / sides
        across = Vector((math.cos(angle), math.sin(angle), 0.0))
        squareness = 1.0 / max(abs(across.x), abs(across.y)) ** 0.35
        bulge = 1.0 + 0.2 * noise.noise(across * 1.1 + seed + Vector((0.0, 0.0, share * 1.3))) + 0.07 * noise.noise(across * 3.4 + seed + Vector((0.0, 0.0, share * 5.0)))
        cleft = -flutes * (0.35 + share) * max(0.0, math.cos(angle * count + phase + noise.noise(seed + Vector((share * 2.0, 0.0, 0.0))))) ** 6 * 2.2
        worn = 1.0 + layer * (0.45 + 1.3 * abs(noise.noise(across * 1.7 + seed + Vector((0.0, 0.0, share * 9.0)))) * 2.0)
        radius = profile_at(profile, share) * worn * squareness * bulge + cleft
        crown = 0.06 * height * noise.noise(across * 2.6 + seed) * max(0.0, share - 0.82) / 0.18
        spot = Vector((across.x * half_x * radius, across.y * half_y * radius, 0.0))
        turned = Vector((spot.x * math.cos(turn) - spot.y * math.sin(turn), spot.x * math.sin(turn) + spot.y * math.cos(turn), share * height + crown))

        return Vector(center) + turned + Vector((lean[0], lean[1], 0.0)) * share * share

    points = [place(share, layer, step) for share, layer in rings for step in range(sides)]
    faces = [[ring * sides + step, ring * sides + (step + 1) % sides, (ring + 1) * sides + (step + 1) % sides, (ring + 1) * sides + step] for ring in range(len(rings) - 1) for step in range(sides)]
    top = points[-sides:]
    middle = sum(top, Vector()) / sides + Vector((0.0, 0.0, 0.03 * height))
    inner = len(points)
    points += [middle.lerp(point, 0.55) + Vector((0.0, 0.0, 0.015 * height)) for point in top] + [middle]
    edge = inner - sides
    faces += [[edge + step, edge + (step + 1) % sides, inner + (step + 1) % sides, inner + step] for step in range(sides)]
    faces += [[inner + step, inner + (step + 1) % sides, inner + sides] for step in range(sides)]
    m.add("rock", points, faces, tint or stone_tint(center[2] + height), smooth=62.0)
    stops = (0.0, 0.14, 0.34, 0.66, 1.0) if profile is not DOME else (0.0, 1.0)

    for low, high in zip(stops, stops[1:]):
        m.collider([place(share, 0.0, step) for share in (low, high if profile is not DOME else 0.6, high) for step in range(0, sides, 3)], "Rock")


def rubble(m: Model, spots: tuple) -> None:
    """Fallen blocks at the foot: (x, y, half size)."""
    for x, y, size in spots:
        m.blob("rock", (x, y, size * 0.3), (size * 1.2, size, size * 0.75), stone_tint(6.0), 0.16, 2, m.random.uniform(0, 360))


def wall_long(m: Model) -> None:
    """Rampart of five pillars, about 17 x 7 x 12 m."""
    column(m, (-6.2, 0.6, -0.4), (2.8, 2.4, 7.6), PILLAR, 0.3, 9, 26, 0.12)
    column(m, (-2.6, 0.1, -0.4), (3.3, 2.9, 11.6), PILLAR, 0.15, 13, 34, 0.14, (0.5, 0.2))
    column(m, (1.3, 0.9, -0.4), (2.9, 2.4, 9.4), PILLAR, 0.2, 10, 28, 0.12)
    column(m, (4.6, 0.0, -0.4), (3.0, 2.7, 10.7), BLUFF, 0.4, 12, 32, 0.14, (-0.4, 0.0))
    column(m, (7.4, 0.8, -0.4), (1.8, 1.8, 5.2), BOOT, 0.1, 6)
    column(m, (-0.6, -3.0, -0.5), (2.3, 1.5, 2.5), DOME, 0.2, 4, 20)
    rubble(m, ((3.0, -3.6, 0.7), (4.4, -3.2, 0.45), (-5.2, -3.2, 0.6), (-8.6, -1.6, 0.5)))


def wall_short(m: Model) -> None:
    """Two pillars and a flared tower beside them, about 11 x 6 x 10 m."""
    column(m, (-2.4, 0.3, -0.4), (3.0, 2.4, 7.2), BLUFF, 0.2, 8, 30, 0.14)
    column(m, (0.9, 0.4, -0.4), (2.6, 2.5, 9.9), PILLAR, 0.1, 11, 30, 0.12, (0.4, 0.1))
    column(m, (4.0, -0.2, -0.4), (1.6, 1.6, 6.0), BOOT, 0.4, 8)
    rubble(m, ((-1.2, -3.1, 0.6), (2.3, -3.0, 0.8), (-5.6, -1.2, 0.5)))


def goblet(m: Model) -> None:
    """The stone cup: flared foot, thin neck, wide fluted head, 12.5 m."""
    column(m, (0.0, 0.0, -0.3), (3.0, 2.5, 12.8), GOBLET, 0.2, 17, 34, 0.09, (0.5, 0.0))
    rubble(m, ((-4.6, -1.4, 0.6), (4.4, 1.0, 0.75), (3.6, -2.9, 0.4)))


def tower(m: Model) -> None:
    """Lone pillar on a wide skirt with a smaller one at its back, 9 m."""
    column(m, (0.0, 0.0, -0.4), (2.0, 1.8, 9.4), BOOT, 0.3, 12, 28, 0.06, (0.4, 0.2))
    column(m, (2.9, 1.3, -0.4), (1.7, 1.5, 5.2), PILLAR, 0.8, 7)
    rubble(m, ((-3.4, -2.2, 0.5), (1.6, -3.6, 0.65)))


def slab(m: Model) -> None:
    """Low whaleback of bare stone with two boulders."""
    column(m, (0.0, 0.0, -0.5), (3.6, 2.4, 2.3), DOME, 0.2, 5, 26, 0.02)
    column(m, (2.9, -1.1, -0.4), (1.5, 1.2, 1.5), DOME, 0.7, 3, 18, 0.02)
    rubble(m, ((-3.6, -1.6, 0.55), (-2.8, -2.5, 0.35)))


MODELS = {"rock_wall_long": wall_long, "rock_wall_short": wall_short, "rock_goblet": goblet, "rock_tower": tower, "rock_slab": slab}
