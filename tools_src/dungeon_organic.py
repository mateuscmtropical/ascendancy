"""Grown shapes for the pieces of the boss places: roots, ribs, ice. A tube follows a line with a round, gnarled skin."""

import math

from mathutils import Vector

from dungeon_masonry import Piece


def curve(points: list, steps: int) -> list:
    """The line through points, rounded (Catmull-Rom), steps pieces for each span; points may carry a radius as a 4th value."""
    points = [Vector(point) for point in points]
    line = [points[0] * 2 - points[1]] + points + [points[-1] * 2 - points[-2]]
    found = []

    for index in range(1, len(line) - 2):
        before, start, end, after = line[index - 1 : index + 3]

        for step in range(steps):
            t = step / steps
            found.append(0.5 * (2 * start + (end - before) * t + (2 * before - 5 * start + 4 * end - after) * t * t + (3 * start - before - 3 * end + after) * t**3))

    return found + [points[-1]]


def tube(piece: Piece, slot: str, points: list, sides: int = 9, steps: int = 4, gnarl: float = 0.16, shade: float = None, twist: float = 0.6, smooth: bool = True) -> list:
    """points: [(x, y, z, radius), ...]. Ridges run along the skin and wind round it. Returns the rounded line."""
    line = curve(points, steps)
    spots = [Vector(point[:3]) for point in line]
    phase = [piece.random.uniform(0, math.tau) for _ in range(3)]
    side = None
    skin = []

    for index, spot in enumerate(spots):
        ahead = (spots[min(index + 1, len(spots) - 1)] - spots[max(index - 1, 0)]).normalized()
        side = (side if side is not None else ahead.orthogonal()).copy()
        side = (side - ahead * side.dot(ahead)).normalized()
        up = ahead.cross(side)
        radius = max(line[index][3], 0.004)

        for step in range(sides):
            angle = math.tau * step / sides
            wind = angle + twist * index * 0.35
            swell = 1 + gnarl * (math.sin(3 * wind + phase[0]) * 0.6 + math.sin(2 * angle + index * 0.9 + phase[1]) * 0.5 + math.sin(index * 1.7 + phase[2]) * 0.35)
            skin.append(spot + (side * math.cos(angle) + up * math.sin(angle)) * radius * swell)

    faces = [(ring * sides + s, ring * sides + (s + 1) % sides, (ring + 1) * sides + (s + 1) % sides, (ring + 1) * sides + s) for ring in range(len(spots) - 1) for s in range(sides)]
    faces += [tuple(range(sides))[::-1], tuple(range((len(spots) - 1) * sides, len(spots) * sides))]
    piece.add(slot, skin, faces, shade, None, smooth)

    return line


def root(piece: Piece, points: list, thick: float, thin: float, sides: int = 9, shoots: int = 0, slot: str = "root", solid: bool = False) -> None:
    """A root that wanders along points from thick to thin, with small shoots leaving it."""
    count = len(points) - 1
    line = []

    for index, point in enumerate(points):
        stray = 0.0 if index in (0, count) else thick * 0.5
        line.append((*[value + piece.random.uniform(-stray, stray) for value in point], thick + (thin - thick) * (index / count) ** 0.8))

    drawn = tube(piece, slot, line, sides, 4)

    if solid:
        for start, end in zip(drawn[::4], drawn[4::4]):
            reach = [max(start[3], 0.12) * 0.8, max(end[3], 0.12) * 0.8]
            piece.hull([Vector(spot[:3]) + Vector((x, y, z)) * wide for spot, wide in zip((start, end), reach) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)])

    for _ in range(shoots):
        start = piece.random.choice(drawn[2:-2])
        way = Vector((piece.random.uniform(-1, 1), piece.random.uniform(-1, 1), piece.random.uniform(-1.3, 0.1))).normalized()
        long = piece.random.uniform(0.5, 1.3) * (0.6 + start[3] * 2)
        middle = Vector(start[:3]) + way * long * 0.5 + Vector((piece.random.uniform(-0.2, 0.2), piece.random.uniform(-0.2, 0.2), 0))
        end = Vector(start[:3]) + way * long + Vector((0, 0, -0.3 * long))
        wide = min(start[3] * 0.45, 0.13)
        tube(piece, slot, [(*start[:3], wide), (*middle, wide * 0.7), (*end, 0.012)], 5, 3)


def spike(piece: Piece, base: tuple, tip: tuple, wide: float, slot: str = "ice", sides: int = 6, shade: float = None) -> None:
    """A crystal of ice: flat faces, thickest a little above its base."""
    base, tip = Vector(base), Vector(tip)
    spots = [(0.0, 0.85), (0.16, 1.0), (0.55, 0.62), (0.86, 0.26), (1.0, 0.03)]
    tube(piece, slot, [(*base.lerp(tip, share), wide * size) for share, size in spots], sides, 1, 0.12, shade, 0.0, False)
