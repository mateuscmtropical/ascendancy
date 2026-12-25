"""What stands beside the roads of floor 1 (features/road/waysides.gd): a link of the chain gone into the ground, the ribs
of a beast that walked like the Old Barrow, a broken watchtower with its stair, standing stones, a charcoal burner's
mound, a shepherd's hut on wheels, a roofed bench, a painter's easel, a small graveyard, a giant nobody finished carving,
a hollow tree somebody lives in, a cairn with pennants, an orchard ladder. Front looks along -y (the game's +z), z = 0 is
the ground. Each returns its lamps and smoke. Numbers are Claude's."""

import math

import numpy as np

import secret_stones as stones
from haven_house import UP, srgb
from haven_mesh import Mesh, noise, unit
from road_goods import lantern, sack

ROCK = [srgb(tone) for tone in ("9B9C90", "8C8E84", "A8A79A", "7F8279")]
WALL = [srgb(tone) for tone in ("A79F8C", "98917F", "B3AB97", "8A8474")]
BONE = srgb("DCD0B2")
BONE_DARK = srgb("A8977A")
MOSS = srgb("5E7040")
TIMBER, PALE, BARK, CHAR = srgb("7A5638"), srgb("A97B4E"), srgb("5E4632"), srgb("2A2420")
CUT = srgb("D2A871")
IRON, RUST = srgb("5D5A5A"), srgb("8C4A30")
THATCH, OLD_THATCH = srgb("C8A65C"), srgb("8F7E50")
SOIL, TURF = srgb("5B4631"), srgb("66753B")
PAINT = srgb("4F7A6B")
CREAM, WINE, OCHRE, BLUE = srgb("E9DDC0"), srgb("8B3140"), srgb("D9A441"), srgb("4C6E9A")
WAX, FLAME, RUNE = srgb("EADFC4"), srgb("FFC46B"), srgb("7FE0D4")
LEAVES = [srgb("5F7A3A"), srgb("7C9148"), srgb("48622F")]


def circle(count: int, start: float = 0.0, turn: float = math.tau) -> np.ndarray:
    return np.linspace(start, start + turn, count)


def limb(mesh: Mesh, key: str, spots: list, tone, sides: int = 12, moss: float = 0.0) -> None:
    """A closed round part through (point, radius) spots, lumpy, with moss on what looks at the sky."""
    sides = sides if mesh.detail else max(sides // 2, 5)
    points = [np.asarray(spot[0], dtype=float) for spot in spots]
    rows = []

    for index, (_, radius) in enumerate(spots):
        along = unit(points[min(index + 1, len(points) - 1)] - points[max(index - 1, 0)])
        side = unit(np.cross(along, (0.0, 1.0, 0.0) if abs(along[1]) < 0.8 else (1.0, 0.0, 0.0)))
        other = np.cross(along, side)
        rows.append([points[index] + (side * math.cos(turn) + other * math.sin(turn)) * radius for turn in circle(sides + 1)])

    grid = np.array([[points[0]] * (sides + 1), *rows, [points[-1]] * (sides + 1)])
    wave = 0.5 + 0.5 * np.sin(grid[..., 0] * 3.1 + grid[..., 2] * 2.3) * np.sin(grid[..., 1] * 2.7 - grid[..., 2] * 1.9)
    heart = np.array([points[0], *points, points[-1]])[:, None, :]
    up = np.clip((grid - heart)[..., 2] / max(max(spot[1] for spot in spots), 1e-6) + 0.35, 0.0, 1.0)
    share = np.clip(moss * wave * up * 1.6, 0.0, 0.85)[..., None]
    color = np.asarray(tone) * (0.9 + 0.16 * wave[..., None]) * (1.0 - share) + MOSS * share
    mesh.sheet(key, grid, color.reshape(-1, 3), uv_scale=2.0)


def boulder(mesh: Mesh, center, size, tone, moss: float = 0.35, seed: int = 0) -> None:
    """A rounded stone, no two alike."""
    center, size = np.asarray(center, dtype=float), np.asarray(size, dtype=float) * 0.5
    rings, sides = (9, 15) if mesh.detail else (6, 9)
    rows = []

    for step in np.linspace(0.0, math.pi, rings):
        rows.append([(math.sin(step) * math.cos(turn), math.sin(step) * math.sin(turn), -math.cos(step)) for turn in circle(sides)])

    ball = np.array(rows)
    flat = np.sign(ball) * np.abs(ball) ** 0.8
    bump = 1.0 + 0.09 * np.sin(ball[..., 0] * 4.0 + seed) * np.sin(ball[..., 1] * 3.6 - seed * 1.7) + 0.05 * np.sin(ball[..., 2] * 7.0 + seed * 2.1)
    grid = center + flat * bump[..., None] * size
    share = np.clip((ball[..., 2] - 0.15) * moss * 1.6, 0.0, 0.8)[..., None]
    mesh.sheet("stone", grid, (np.asarray(tone) * (1.0 - share) + MOSS * share).reshape(-1, 3))


def weeds(mesh: Mesh, spots: list, count: int = 14, tall: float = 0.32) -> None:
    for x, y in spots if mesh.detail else []:
        mesh.leaves((x, y, tall * 0.4), (0.4, 0.4, tall), count, LEAVES, 0.13, 1.0)


def candle(mesh: Mesh, x: float, y: float, z: float, tall: float) -> None:
    mesh.lathe("ware", (x, y, z), [(0.001, 0.0), (0.05, 0.0), (0.042, 0.02), (0.035, tall), (0.001, tall + 0.008)], 8, WAX)
    mesh.lathe("ember", (x, y, z + tall), [(0.001, 0.0), (0.014, 0.025), (0.009, 0.055), (0.001, 0.085)], 6, FLAME)


# ---------- the link, the ribs, the stones ----------


def link(mesh: Mesh) -> dict:
    """One link of the chain, three men high, driven into the earth when it fell; people leave candles and ribbons."""
    lean = math.radians(14.0)
    wide, tall, thick = 2.35, 4.7, 0.52
    path = []

    for turn in circle(41 if mesh.detail else 19):
        c, s = math.cos(turn), math.sin(turn)
        x = math.copysign(abs(c) ** 0.72, c) * wide
        z = math.copysign(abs(s) ** 0.86, s) * tall
        path.append((x * math.cos(lean) + z * math.sin(lean) * 0.55, z * 0.16, z * math.cos(lean) - x * math.sin(lean) * 0.3 + 2.1))

    path = np.array(path)
    sides = 14 if mesh.detail else 7
    ahead = np.gradient(path, axis=0)
    ahead[0] = ahead[-1] = path[1] - path[-2]
    rows = []

    for spot, along in zip(path, ahead):
        along = unit(along)
        side = unit(np.cross(along, (0.0, 1.0, 0.0)))
        other = np.cross(along, side)
        rows.append([spot + (side * math.cos(turn) + other * math.sin(turn)) * thick * (1.0 + 0.1 * math.cos(turn * 4.0)) for turn in circle(sides + 1)])

    grid = np.array(rows)
    rust = np.clip(0.5 + 0.6 * np.sin(grid[..., 0] * 2.3 + grid[..., 2] * 1.1) * np.sin(grid[..., 2] * 2.9 - grid[..., 1] * 2.0), 0.0, 1.0)[..., None]
    mesh.sheet("link", grid, (IRON * (1.0 - rust * 0.75) + RUST * rust * 0.75).reshape(-1, 3), flip=True, both=True)

    # The earth it threw up, and the stones people set round it.
    for step in range(13):
        turn = math.tau * step / 13.0
        away = 3.0 + 0.5 * math.sin(step * 2.3)
        boulder(mesh, (away * math.cos(turn) * 1.15, away * math.sin(turn) * 0.62, 0.05), (0.8 + 0.3 * math.sin(step * 1.7), 0.7, 0.55 + 0.2 * math.cos(step * 2.9)), mesh.tone(ROCK[step % 4], 0.08), 0.4, step)

    mesh.block("stone", (0.0, -2.05, 0.22), (1.5, 0.62, 0.5), mesh.tone(ROCK[2], 0.05), 0.06)

    for index in range(7 if mesh.detail else 3):
        candle(mesh, -0.6 + 0.2 * index, -2.05 + 0.12 * math.sin(index * 2.0), 0.47, 0.09 + 0.05 * (index * 7 % 3))

    if mesh.detail:
        for index in range(15):  # ribbons tied round the iron, one for each name
            spot = path[int((index * 0.045 + 0.02) * 40) % 40]
            colour = (WINE, OCHRE, CREAM, BLUE)[index % 4]
            foot = spot + np.array([0.12 * math.sin(index), -thick - 0.05, -0.75 - 0.25 * math.cos(index * 1.9)])
            head = spot + np.array([0.0, -thick - 0.02, 0.0])
            mesh.sheet("fabric", np.array([[head + (0.05, 0, 0), head - (0.05, 0, 0)], [(head + foot) * 0.5 + (0.09, -0.06, 0), (head + foot) * 0.5 + (-0.02, -0.06, 0)], [foot + (0.04, 0, 0), foot - (0.05, 0, 0)]]), colour, both=True)

    for side in (-1.0, 1.0):
        x = side * wide
        mesh.solid_box((x - 0.55 + 0.25, -0.55, -0.3), (x + 0.55 + 0.25, 0.55, 3.2))

    mesh.solid_box((-0.75, -2.35, 0.0), (0.75, -1.75, 0.47))
    weeds(mesh, [(-3.0, -1.4), (3.2, -1.0), (2.6, 1.5), (-2.4, 1.6), (0.4, 1.9)])

    return {"lamps": [(0.0, -2.2, 1.0)]}


def ribs(mesh: Mesh) -> dict:
    """The ribs and the skull of a great walking beast, sunk to the belly. One can walk through under the spine."""
    ridge = lambda x: 4.7 - 0.052 * x * x  # noqa: E731
    spine = [((x, 0.25 * math.sin(x * 0.4), ridge(x)), 0.36 * min(1.0, 0.25 + (8.9 - abs(x)) * 0.35)) for x in np.linspace(-8.6, 8.8, 27 if mesh.detail else 9)]
    limb(mesh, "plaster", spine, BONE, 9, 0.5)

    for index in range(15 if mesh.detail else 0):
        x = -7.7 + index * 1.13
        mesh.block("plaster", (x, 0.25 * math.sin(x * 0.4), ridge(x) + 0.34), (0.42, 0.24, 0.72), mesh.tone(BONE, 0.08), 0.1, [(0.93, 0.0, 0.36), (0.0, 1.0, 0.0), (-0.36, 0.0, 0.93)])

    for index in range(8):
        x = -6.6 + index * 1.86
        reach = 3.3 - 0.028 * x * x

        for side in (-1.0, 1.0):
            broken = (index, side) in ((2, -1.0), (6, 1.0))
            spots = []

            for share in np.linspace(0.0, 0.52 if broken else 1.0, 9 if mesh.detail else 6):
                bend = share * math.radians(118.0)
                y = side * reach * math.sin(bend) ** 0.9 if share > 0.0 else 0.0
                spots.append(((x + 0.35 * share + 0.1 * math.sin(index * 2.0), y, ridge(x) - (ridge(x) + 0.5) * share ** 1.55), 0.27 - 0.13 * share))

            limb(mesh, "plaster", spots, mesh.tone(BONE if index % 3 else BONE_DARK * 1.15, 0.05), 9, 0.4)
            foot = spots[-1][0]

            if not broken:
                mesh.solid_box((foot[0] - 0.3, foot[1] - 0.32, -0.3), (foot[0] + 0.3, foot[1] + 0.32, 2.4))

    # The skull, jaw in the grass, looking at the road.
    mesh.place(-10.6, 0.6, 0.0, 58.0)
    limb(mesh, "plaster", [((1.5, 0.0, 1.95), 0.35), ((1.1, 0.0, 1.85), 0.86), ((0.3, 0.0, 1.62), 1.2), ((-0.7, 0.0, 1.2), 1.05), ((-1.9, 0.0, 0.75), 0.74), ((-2.8, 0.0, 0.5), 0.56), ((-3.1, 0.0, 0.42), 0.3)], BONE, 16, 0.35)

    limb(mesh, "plaster", [((1.75, 0.0, 2.5), 0.1), ((0.9, 0.0, 2.72), 0.26), ((-0.1, 0.0, 2.5), 0.24), ((-1.1, 0.0, 1.95), 0.16), ((-2.0, 0.0, 1.4), 0.05)], BONE_DARK * 1.2, 9, 0.4)

    for side in (-1.0, 1.0):
        limb(mesh, "plaster", [((-2.75, side * 0.2, 0.98), 0.1), ((-3.0, side * 0.24, 0.84), 0.13), ((-3.2, side * 0.22, 0.62), 0.09)], CHAR, 8)
        limb(mesh, "plaster", [((-0.35, side * 0.78, 1.62), 0.3), ((-0.42, side * 1.02, 1.6), 0.34), ((-0.5, side * 1.1, 1.58), 0.24)], CHAR, 10)
        limb(mesh, "plaster", [((-2.0, side * 0.62, 0.55), 0.22), ((-2.7, side * 1.05, 0.5), 0.19), ((-3.5, side * 1.2, 0.95), 0.13), ((-3.9, side * 1.05, 1.6), 0.04)], BONE * 1.06, 9)
        limb(mesh, "plaster", [((0.7, side * 0.9, 2.1), 0.3), ((1.2, side * 1.5, 2.5), 0.2), ((1.9, side * 1.75, 2.5), 0.06)], BONE_DARK, 8, 0.3)

        for tooth in range(6 if mesh.detail else 0):
            mesh.block("plaster", (-1.4 - tooth * 0.25, side * (0.6 - tooth * 0.045), 0.18), (0.15, 0.13, 0.36), BONE * 1.05, 0.04)

    mesh.solid_box((-3.1, -1.0, -0.3), (1.6, 1.0, 2.3))
    mesh.place(0.0, 0.0, 0.0)

    if mesh.detail:  # ivy climbs three of them
        for x, y in ((-4.6, 3.0), (0.9, -3.2), (4.7, 2.8)):
            for step in range(7):
                mesh.leaves((x + 0.1 * math.sin(step), y * (1.0 - 0.012 * step * step), 0.2 + step * 0.42), (0.42, 0.36, 0.45), 20, LEAVES, 0.14, 0.5)

    weeds(mesh, [(-6.0, 2.6), (-2.8, -3.2), (2.8, 3.2), (6.6, -2.4), (-12.4, -2.6), (0.0, 0.3)], 18, 0.42)

    return {}


def ring(mesh: Mesh) -> dict:
    """Seven standing stones and one lintel; the signs cut in them glow a little."""
    for index in range(7):
        turn = math.radians(270.0 + 51.4 * (index + 0.5))
        x, y = 5.2 * math.cos(turn), 5.2 * math.sin(turn)
        tall = (3.6, 2.9, 3.5, 4.2, 4.2, 3.1, 2.4)[index]
        mesh.place(x, y, 0.0, math.degrees(turn) + 90.0)
        lean = 0.0 if index in (3, 4) else (0.13, -0.08, 0.05, 0.0, 0.0, -0.17, 0.1)[index]
        axes = [(math.cos(lean), 0.0, -math.sin(lean)), (0.0, 1.0, 0.0), (math.sin(lean), 0.0, math.cos(lean))]
        mesh.block("stone", (0.0, 0.0, tall * 0.5 - 0.3), (1.25 - 0.08 * (index % 3), 0.62, tall + 0.6), mesh.tone(ROCK[index % 4], 0.05), 0.2, axes)

        if mesh.detail:
            for sign in range(3):
                z = tall * 0.45 + sign * 0.42
                kind = (index + sign) % 3
                points = [(0.13 * math.cos(a), 0.0, z + 0.13 * math.sin(a)) for a in circle(9)] if kind == 0 else [(-0.13, 0.0, z - 0.12), (0.0, 0.0, z + 0.13), (0.13, 0.0, z - 0.12)] if kind == 1 else [(0.0, 0.0, z - 0.15), (0.0, 0.0, z + 0.15)]
                mesh.tube("color_glass", [np.array(point) + (lean * point[2], 0.31, 0.0) for point in points], 0.022, RUNE, 5)

        mesh.solid_box((-0.62, -0.34, -0.3), (0.62, 0.34, tall))
        weeds(mesh, [(0.8, 0.2), (-0.75, -0.2)], 12)

    mesh.place(0.0, 0.0, 0.0)
    ends = [np.array([5.2 * math.cos(math.radians(270.0 + 51.4 * (index + 0.5))), 5.2 * math.sin(math.radians(270.0 + 51.4 * (index + 0.5))), 4.38]) for index in (3, 4)]
    way = unit(ends[1] - ends[0])
    mesh.beam(ends[0] - way * 0.75, ends[1] + way * 0.75, 0.75, 0.62, mesh.tone(ROCK[2], 0.04), key="stone", bevel=0.17)
    boulder(mesh, (0.0, 0.0, 0.16), (2.1, 1.7, 0.75), ROCK[1], 0.25, 4)
    mesh.solid_box((-0.95, -0.75, -0.2), (0.95, 0.75, 0.5))

    return {"lamps": [(0.0, 0.0, 1.6)]}


def cairn(mesh: Mesh) -> dict:
    """Flat stones piled by everybody who passed, a pole through them and pennants to four pegs."""
    height, wide = 0.0, 1.5

    for index in range(12):
        thick = 0.3 - 0.011 * index
        boulder(mesh, (0.08 * math.sin(index * 2.4), 0.08 * math.cos(index * 1.7), height + thick * 0.45), (wide * 1.12, wide, thick * 1.45), mesh.tone(ROCK[index % 4], 0.08), 0.3 if index % 3 == 0 else 0.1, index)
        height += thick
        wide *= 0.9

    mesh.tube("wood", [(0.0, 0.0, 0.5), (0.03, 0.0, 3.0), (0.08, 0.02, 6.4)], 0.06, TIMBER, 8)
    mesh.lathe("iron", (0.08, 0.02, 6.4), [(0.001, 0.0), (0.1, 0.03), (0.12, 0.1), (0.04, 0.2), (0.001, 0.32)], 9, OCHRE)

    for index in range(4):
        turn = math.radians(35.0 + 90.0 * index)
        foot = np.array([4.3 * math.cos(turn), 4.3 * math.sin(turn), 0.12])
        head = np.array([0.07, 0.02, 6.15 - 0.12 * index])
        rope = np.array([head + (foot - head) * share - UP * 0.6 * math.sin(math.pi * share) for share in np.linspace(0.0, 1.0, 12)])
        mesh.tube("fabric", rope, 0.014, CREAM * 0.8, 4)
        mesh.beam(foot - UP * 0.3, foot + UP * 0.28, 0.08, 0.08, TIMBER)
        ahead = unit(foot - head)

        for flag in range(9):
            top = np.array([np.interp(0.08 + flag * 0.1, np.linspace(0.0, 1.0, 12), rope[:, axis]) for axis in range(3)])
            colour = (WINE, CREAM, OCHRE, BLUE, PAINT)[(flag + index) % 5]
            sway = np.array([-ahead[1], ahead[0], 0.0]) * 0.1 * math.sin(flag * 1.9 + index)
            low = top - UP * 0.42 + sway
            mesh.sheet("fabric", np.array([[top - ahead * 0.17, top + ahead * 0.17], [(top + low) * 0.5 - ahead * 0.1 + sway * 0.6, (top + low) * 0.5 + ahead * 0.1 + sway * 0.6], [low - ahead * 0.012, low + ahead * 0.012]]), colour, both=True)

    mesh.solid_box((-0.7, -0.7, 0.0), (0.7, 0.7, 2.4))
    weeds(mesh, [(1.0, 0.4), (-0.9, 0.6), (0.2, -1.0)], 14)

    return {}


# ---------- the tower ----------


def tower(mesh: Mesh) -> dict:
    """A round watchtower with its top bitten off. The stair inside is whole: one turn of it to half a wooden floor."""
    outer, inner, deck = 3.3, 2.6, 6.3
    course, stones_round = 0.42, 22 if mesh.detail else 11
    door = (math.radians(251.0), math.radians(289.0))
    broken = lambda turn: 8.6 + 1.1 * math.sin(turn * 1.0 + 2.4) + 0.45 * math.sin(turn * 3.0) + 0.2 * math.sin(turn * 7.0)  # noqa: E731
    row = 0

    while row * course < 10.3:
        low = -0.4 if row == 0 else row * course

        for number in range(stones_round):
            start = math.tau * (number + 0.5 * (row % 2)) / stones_round
            turn = start + math.pi / stones_round
            wrapped = turn % math.tau

            if low > broken(wrapped) or (door[0] < wrapped < door[1] and low < 2.45):
                continue

            if 8.0 < low and number % 5 == row % 3:
                continue

            window = 3.6 < low < 4.9 and abs(wrapped - math.radians(100.0)) < 0.17

            if window:
                continue

            wide = math.tau * outer / stones_round
            middle = (outer + inner) * 0.5
            axes = [(-math.sin(turn), math.cos(turn), 0.0), (math.cos(turn), math.sin(turn), 0.0), (0.0, 0.0, 1.0)]
            axes[0] = tuple(-np.array(axes[0]))
            tone = mesh.tone(WALL[(number * 7 + row * 3) % 4], 0.1)
            tone = tone * 0.72 + MOSS * 0.28 if low < 0.9 or (low > broken(wrapped) - 0.5) else tone
            mesh.block("stone", (middle * math.cos(turn), middle * math.sin(turn), low + (course * (row + 1) - low) * 0.5), (wide * 1.02, outer - inner + mesh.random.uniform(-0.03, 0.05), course * (row + 1) - low - 0.015), tone, 0.05, axes)

        row += 1

    # The door: two jambs and a lintel, the leaf long gone.
    for side in (-1.0, 1.0):
        mesh.block("stone", (side * 0.98, -2.98, 1.15), (0.36, 0.95, 2.7), mesh.tone(WALL[2], 0.05), 0.06)

    mesh.block("stone", (0.0, -2.98, 2.62), (2.5, 0.98, 0.42), mesh.tone(WALL[0], 0.05), 0.07)

    # One turn of steps, from the right of the door, against the wall.
    count = 29
    begin, sweep = math.radians(300.0), math.radians(328.0)

    for step in range(count):
        turn = begin + sweep * (step + 0.5) / count
        high = deck * (step + 1) / count
        inside, half = 1.35, sweep / count * 0.54
        corners = [(radius * math.cos(turn + off), radius * math.sin(turn + off)) for radius, off in ((inside, -half), (inner + 0.05, -half), (inner + 0.05, half), (inside, half))]
        middle = np.mean(corners, axis=0)
        axes = [(math.cos(turn), math.sin(turn), 0.0), (-math.sin(turn), math.cos(turn), 0.0), (0.0, 0.0, 1.0)]
        mesh.block("stone", (middle[0], middle[1], high - 0.13), (inner + 0.05 - inside, 0.5, 0.26), mesh.tone(WALL[step % 4] * 0.94, 0.06), 0.03, axes)
        mesh.solid([(x, y, z) for x, y in corners for z in (high - 0.3, high)])

    # The floor that is left: over the first half of the stair.
    first, last = begin + sweep - math.tau - 0.06, begin + math.radians(196.0)

    for board in range(26 if mesh.detail else 9):
        size = 2.0 * inner / (26 if mesh.detail else 9)
        y = -inner + (board + 0.5) * size
        half = math.sqrt(max(inner * inner - y * y, 0.0))
        spans = [x for x in np.linspace(-half, half, 60) if (math.atan2(y, x) - first) % math.tau < (last - first) % math.tau]

        if len(spans) < 4:
            continue

        # Each board runs without a gap: keep the longest piece.
        pieces, piece = [], [spans[0]]

        for x in spans[1:]:
            if x - piece[-1] < half / 20.0:
                piece.append(x)
            else:
                pieces.append(piece)
                piece = [x]

        for piece in [*pieces, piece]:
            if piece[-1] - piece[0] > 0.35:
                mesh.block("wood", ((piece[0] + piece[-1]) * 0.5, y, deck - 0.04), (piece[-1] - piece[0], size * 0.94, 0.08), mesh.tone(PALE * 0.8, 0.12), 0.008)

    parts = 9

    for part in range(parts):
        a, b = (first + (last - first) % math.tau * share / parts for share in (part, part + 1))
        mesh.solid([(x, y, z) for x, y in ((0.0, 0.0), (inner * math.cos(a), inner * math.sin(a)), (inner * math.cos(b), inner * math.sin(b))) for z in (deck - 0.25, deck)])

    for turn in (first + 0.7, first + 1.7, first + 2.7):
        mesh.beam((0.2 * math.cos(turn), 0.2 * math.sin(turn), deck - 0.2), (inner * math.cos(turn), inner * math.sin(turn), deck - 0.2), 0.18, 0.2, TIMBER)

    mesh.tube("wood", [(0.0, 0.0, -0.2), (0.0, 0.0, deck - 0.1)], 0.16, TIMBER * 0.85, 9)
    mesh.solid_box((-0.16, -0.16, 0.0), (0.16, 0.16, deck - 0.3))

    for part in range(16):
        a, b = math.tau * part / 16.0, math.tau * (part + 1) / 16.0

        if door[0] - 0.05 < (a + b) * 0.5 < door[1] + 0.05:
            low = 2.45
        else:
            low = -0.4

        top = broken((a + b) * 0.5)
        mesh.solid([(radius * math.cos(turn), radius * math.sin(turn), z) for radius in (inner, outer) for turn in (a, b) for z in (low, top)])

    # What fell of it lies at its foot.
    for index in range(16 if mesh.detail else 7):
        turn = math.radians(20.0 + index * 11.0)
        away = 4.0 + 1.6 * abs(math.sin(index * 2.1))
        tilt = np.linalg.qr(np.array([[math.cos(index), math.sin(index), 0.3], [-math.sin(index), math.cos(index), 0.2], [0.1, -0.3, 1.0]]))[0]
        tilt[2] *= np.sign(np.linalg.det(tilt))
        mesh.block("stone", (away * math.cos(turn), away * math.sin(turn), 0.14), (0.8, 0.6, 0.42), mesh.tone(WALL[index % 4], 0.08) * 0.8 + MOSS * 0.2, 0.06, tilt)

    if mesh.detail:
        for turn, tall in ((2.9, 6.0), (3.4, 4.4), (0.5, 5.2), (5.6, 3.6)):
            for step in range(int(tall / 0.42)):
                mesh.leaves((outer * 1.02 * math.cos(turn + 0.09 * math.sin(step)), outer * 1.02 * math.sin(turn + 0.09 * math.sin(step)), 0.2 + step * 0.42), (0.6, 0.6, 0.5), 20, LEAVES, 0.15, 0.4)

    weeds(mesh, [(3.7, -1.0), (-3.6, -1.4), (3.0, 2.6), (-3.2, 2.4), (1.6, -3.7)], 16)

    return {}


# ---------- people's works ----------


def charcoal(mesh: Mesh) -> dict:
    """The mound of turf that smokes for a week, the split logs it eats, and a hut of poles."""
    rings, sides = (13, 33) if mesh.detail else (7, 13)
    rows = []

    for share in np.linspace(0.0, 1.0, rings):
        radius = 2.7 * math.cos(share * math.pi * 0.5) ** 0.72
        high = 2.25 * math.sin(share * math.pi * 0.5)
        rows.append([(radius * math.cos(turn) * (1.0 + 0.035 * math.sin(turn * 5.0 + share * 6.0)), radius * math.sin(turn) * (1.0 + 0.035 * math.cos(turn * 7.0)), high * (1.0 + 0.03 * math.sin(turn * 4.0)) - 0.05) for turn in circle(sides)])

    grid = np.array(rows)
    turf = np.clip(noise(grid.reshape(-1, 3), 0.7, 3) * 1.3 - 0.25, 0.0, 1.0).reshape(-1, 1)
    burnt = np.clip((grid.reshape(-1, 3)[:, 2:3] - 1.5) * 1.1, 0.0, 0.8)
    color = SOIL * (1.0 - turf * 0.75) + TURF * 0.7 * turf * 0.75
    mesh.sheet("plaster", grid, color * (1.0 - burnt) + CHAR * burnt)
    smoke = [(0.0, 0.0, 2.25), (1.5, -0.7, 1.35), (-1.3, 1.0, 1.4)]

    for x, y, z in smoke:
        mesh.lathe("plaster", (x, y, z - 0.12), [(0.24, 0.0), (0.2, 0.13), (0.12, 0.14), (0.1, 0.0)], 9, CHAR)

    for index in range(16):  # the log collar that holds the turf
        turn = math.tau * index / 16.0
        after = turn + math.tau / 16.0
        mesh.tube("wood", [(2.8 * math.cos(turn), 2.8 * math.sin(turn), 0.14), (2.8 * math.cos(after), 2.8 * math.sin(after), 0.14)], 0.11, mesh.tone(BARK, 0.15), 7)

    for stack, (x, y, turn) in enumerate(((5.0, -0.5, 5.0), (4.8, 1.3, -7.0))):
        mesh.place(x, y, 0.0, turn)

        for layer in range(4 if mesh.detail else 1):
            for log in range(8 - layer % 2):
                along = -1.35 + 0.37 * log + 0.18 * (layer % 2)
                size = 0.17 if mesh.detail else 0.6
                spot = np.array([along, 0.0, 0.17 + layer * 0.31])
                mesh.tube("wood", [spot + (0, -0.55, 0), spot + (0, 0.55, 0)], size, mesh.tone(BARK, 0.16), 8)

                for end in (-1.0, 1.0) if mesh.detail else ():
                    mesh.polygon("wood", [spot + (end * math.cos(a) * 0.165, end * 0.553, math.sin(a) * 0.165) for a in circle(9)[:-1]], mesh.tone(CUT, 0.08))

        mesh.solid_box((-1.6, -0.6, 0.0), (1.6, 0.6, 1.25))

    mesh.place(-5.0, 0.7, 0.0, 28.0)

    for index in range(17 if mesh.detail else 9):
        turn = math.radians(290.0 + 320.0 * index / (16.0 if mesh.detail else 8.0))
        foot = np.array([1.55 * math.cos(turn), 1.55 * math.sin(turn), -0.05])
        mesh.tube("wood", [foot, foot * 0.12 + UP * 2.75, foot * -0.12 + UP * 3.1], 0.075, mesh.tone(BARK, 0.14), 6)

    cone = np.array([[(radius * math.cos(math.radians(292.0 + 316.0 * share)), radius * math.sin(math.radians(292.0 + 316.0 * share)), z) for share in np.linspace(0.0, 1.0, 19)] for radius, z in ((1.62, -0.05), (1.25, 0.75), (0.8, 1.65), (0.35, 2.5))])
    mesh.sheet("plaster", cone, TURF * 0.62 + SOIL * 0.3, both=True)
    mesh.solid_box((-1.35, -0.6, 0.0), (1.35, 1.45, 2.2))
    mesh.place(0.0, 0.0, 0.0)
    mesh.solid([(2.75 * math.cos(turn), 2.75 * math.sin(turn), z * 0.3) for turn in circle(13)[:-1] for z in (-1, 2)] + [(1.6 * math.cos(turn), 1.6 * math.sin(turn), 1.85) for turn in circle(9)[:-1]])
    sack(mesh, (2.7, -3.1, 0.36), (0.6, 0.5, 0.72), CHAR * 2.2)
    sack(mesh, (3.3, -2.9, 0.33), (0.6, 0.55, 0.66), CHAR * 1.9)
    mesh.tube("wood", [(2.2, -3.5, 0.0), (1.55, -2.6, 1.55)], 0.022, PALE, 6)
    mesh.block("iron", (2.27, -3.6, 0.12), (0.3, 0.05, 0.34), IRON, 0.02)

    return {"smoke": smoke}


def wheel(mesh: Mesh, center, radius: float, tone) -> None:
    """A spoked wheel in the x-z plane."""
    center = np.asarray(center, dtype=float)
    rim = [center + (radius * math.cos(a), 0.0, radius * math.sin(a)) for a in circle(19 if mesh.detail else 11)]
    mesh.tube("wood", rim, 0.055, tone, 6)
    mesh.tube("iron", [center + ((radius + 0.05) * math.cos(a), 0.0, (radius + 0.05) * math.sin(a)) for a in circle(19 if mesh.detail else 11)], 0.022, IRON, 5)

    for spoke in range(8 if mesh.detail else 4):
        a = math.tau * spoke / (8 if mesh.detail else 4)
        mesh.beam(center, center + (radius * math.cos(a), 0.0, radius * math.sin(a)), 0.045, 0.045, tone, (0.0, 1.0, 0.0))

    mesh.tube("wood", [center - (0, 0.12, 0), center + (0, 0.12, 0)], 0.1, tone * 0.8, 8)


def hut(mesh: Mesh) -> dict:
    """A shepherd's hut: a green box on four wheels with a round tin roof, a stove pipe and three steps to its door."""
    long, wide, floor, eaves = 3.7, 2.05, 0.85, 2.75

    for x in (-1.25, 1.25):
        mesh.beam((x, -1.15, 0.45), (x, 1.15, 0.45), 0.12, 0.12, TIMBER)

        for side in (-1.0, 1.0):
            wheel(mesh, (x, side * 1.14, 0.45), 0.43, TIMBER * 1.1)

    mesh.block("wood", (0.0, 0.0, floor - 0.08), (long, wide, 0.16), TIMBER, 0.02)
    boards = 15 if mesh.detail else 5

    for board in range(boards):
        x = -long * 0.5 + long * (board + 0.5) / boards

        for side in (-1.0, 1.0):
            if side < 0 and abs(x - 1.0) < 0.42:
                continue

            low, high = floor, eaves
            shapes = [(low, high)]

            if side < 0 and abs(x + 0.75) < 0.4:
                shapes = [(low, 1.45), (2.2, high)]

            for bottom, top in shapes:
                mesh.block("wood", (x, side * wide * 0.5, (bottom + top) * 0.5), (top - bottom, long / boards * 0.97, 0.05), mesh.tone(PAINT, 0.08), 0.008, [(0, 0, 1), (1, 0, 0), (0, 1, 0)])

    ends = 8 if mesh.detail else 3

    for side in (-1.0, 1.0):
        for board in range(ends):
            y = -wide * 0.5 + wide * (board + 0.5) / ends
            top = eaves + 0.42 * math.cos(y / wide * math.pi)
            mesh.block("wood", (side * long * 0.5, y, (floor + top) * 0.5), (top - floor, wide / ends * 0.97, 0.05), mesh.tone(PAINT * 0.95, 0.08), 0.008, [(0, 0, 1), (0, 1, 0), (-1, 0, 0)])

    roof = np.array([[(x, 1.2 * math.sin(turn), eaves - 0.12 + 0.62 * math.cos(turn)) for turn in np.linspace(-1.5, 1.5, 13)] for x in np.linspace(-long * 0.5 - 0.22, long * 0.5 + 0.22, 27 if mesh.detail else 2)])

    if mesh.detail:
        roof[1::2, :, 2] += 0.03

    mesh.sheet("iron", roof, srgb("8E8A80"), both=True)
    mesh.block("wood", (1.0, -wide * 0.5 - 0.0, 1.78), (1.8, 0.78, 0.05), mesh.tone(WINE, 0.04), 0.01, [(0, 0, 1), (1, 0, 0), (0, 1, 0)])
    mesh.block("iron", (1.28, -wide * 0.5 - 0.05, 1.75), (0.05, 0.05, 0.12), IRON, 0.01)
    mesh.block("lantern", (-0.75, -wide * 0.5 + 0.03, 1.83), (0.76, 0.02, 0.72), FLAME, 0.004)

    for x, z, w, h in ((-0.75, 1.83, 0.04, 0.74), (-0.75, 1.83, 0.78, 0.04), (-0.75, 1.44, 0.92, 0.07), (-0.75, 2.22, 0.92, 0.07), (-1.17, 1.83, 0.07, 0.8), (-0.33, 1.83, 0.07, 0.8)):
        mesh.block("wood", (x, -wide * 0.5 - 0.03, z), (w, 0.06, h), CREAM, 0.008)

    for step in range(3):
        mesh.block("wood", (1.0, -wide * 0.5 - 0.72 + step * 0.24, 0.2 + step * 0.24), (0.85, 0.26, 0.05), mesh.tone(PALE), 0.01)
        mesh.solid_box((0.58, -wide * 0.5 - 0.85 + step * 0.24, 0.0), (1.42, -wide * 0.5 - 0.58 + step * 0.24, 0.225 + step * 0.24))

    for side in (-1.0, 1.0):
        mesh.beam((1.0 + side * 0.41, -wide * 0.5 - 0.86, 0.0), (1.0 + side * 0.41, -wide * 0.5 - 0.02, 0.82), 0.05, 0.16, TIMBER)

    mesh.tube("iron", [(-1.3, 0.45, 2.9), (-1.3, 0.45, 3.85)], 0.075, IRON, 9)
    mesh.lathe("iron", (-1.3, 0.45, 3.9), [(0.16, 0.0), (0.02, 0.12)], 9, IRON)
    lantern(mesh, (1.72, -wide * 0.5 - 0.14, 2.6))
    mesh.beam((1.72, -wide * 0.5, 2.62), (1.72, -wide * 0.5 - 0.22, 2.62), 0.03, 0.03, IRON, key="iron")
    mesh.solid_box((-long * 0.5, -wide * 0.5, 0.0), (long * 0.5, wide * 0.5, 3.2))
    weeds(mesh, [(-1.6, -1.3), (1.9, 1.2), (-0.2, 1.25), (-1.8, 1.2)], 14)

    return {"lamps": [(1.72, -wide * 0.5 - 0.3, 2.35)], "smoke": [(-1.3, 0.45, 4.05)]}


def hurdle(mesh: Mesh) -> dict:
    """One woven panel of a sheepfold, 2 m."""
    for x in (-0.95, -0.32, 0.32, 0.95):
        mesh.tube("wood", [(x, 0.0, -0.25), (x + 0.02, 0.0, 1.08)], 0.035, mesh.tone(BARK), 6)

    for row in range(9 if mesh.detail else 3):
        z = 0.12 + row * (0.105 if mesh.detail else 0.35)
        mesh.tube("wood", [(x, 0.045 * math.cos(x * math.pi / 0.635 + row * math.pi), z) for x in np.linspace(-1.02, 1.02, 13)], 0.045 if mesh.detail else 0.12, mesh.tone(PALE * 0.85, 0.12), 5)

    mesh.solid_box((-1.0, -0.06, 0.0), (1.0, 0.06, 1.1))

    return {}


def shelter(mesh: Mesh) -> dict:
    """A roofed bench for whoever walks: four posts, thatch, a boarded back, a lantern, and a post with three arms."""
    for x in (-1.75, 1.75):
        for y in (-0.95, 0.95):
            mesh.beam((x, y, -0.2), (x, y, 2.35), 0.16, 0.16, mesh.tone(TIMBER))
            mesh.beam((x, y, 1.75), (x * 0.68, y, 2.3), 0.09, 0.1, TIMBER, (0, 1, 0))
            mesh.solid_box((x - 0.1, y - 0.1, 0.0), (x + 0.1, y + 0.1, 2.35))

    for y in (-0.95, 0.95):
        mesh.beam((-2.1, y, 2.4), (2.1, y, 2.4), 0.14, 0.16, TIMBER)

    for x in (-1.75, 0.0, 1.75):
        mesh.beam((x, -0.95, 2.4), (x, 0.95, 2.4), 0.12, 0.13, TIMBER)
        mesh.beam((x, 0.0, 2.4), (x, 0.0, 3.35), 0.1, 0.1, TIMBER, (1, 0, 0))

    for side in (-1.0, 1.0):
        layers = 6 if mesh.detail else 2

        for layer in range(layers):
            low, high = layer / layers, (layer + 1.35) / layers
            y0, z0 = side * 1.55 * (1.0 - low), 2.22 + 1.22 * low
            y1, z1 = side * 1.55 * (1.0 - min(high, 1.0)), 2.22 + 1.22 * min(high, 1.0)
            xs = np.linspace(-2.45, 2.45, 33 if mesh.detail else 3)
            lift = 0.05 * layer * 0.2 + 0.09
            fringe = [(x, y0 + side * 0.03 * math.sin(x * 23.0), z0 + 0.03 * math.sin(x * 17.0 + layer)) for x in xs]
            under = [(x, y0, z0 + lift) for x in xs]
            top = [(x, y1, z1 + lift) for x in xs]
            mesh.sheet("straw", np.array([fringe, under, top]), mesh.tone(THATCH if layer % 2 else OLD_THATCH * 1.15, 0.06), both=True)

    mesh.tube("straw", [(x, 0.0, 3.52 + 0.02 * math.sin(x * 9.0)) for x in np.linspace(-2.5, 2.5, 15)], 0.13, OLD_THATCH, 8)

    for board in range(5 if mesh.detail else 2):
        size = 1.5 / (5 if mesh.detail else 2)
        mesh.block("wood", (0.0, 0.98, 0.5 + size * board), (3.6, 0.05, size * 0.94), mesh.tone(PALE * 0.85), 0.01)

    mesh.solid_box((-1.8, 0.92, 0.0), (1.8, 1.04, 2.0))
    mesh.block("wood", (0.0, 0.62, 0.46), (3.2, 0.46, 0.07), mesh.tone(PALE), 0.015)

    for x in (-1.3, 0.0, 1.3):
        mesh.block("wood", (x, 0.62, 0.21), (0.1, 0.4, 0.44), TIMBER, 0.012)

    mesh.solid_box((-1.6, 0.4, 0.0), (1.6, 0.86, 0.5))
    mesh.block("paving", (0.0, 0.0, -0.06), (3.9, 2.5, 0.16), ROCK[1], 0.05)
    lantern(mesh, (0.0, -0.95, 2.3))

    # The post with the arms.
    mesh.beam((3.1, -0.9, -0.3), (3.1, -0.9, 2.95), 0.15, 0.15, TIMBER, (1, 0, 0))
    mesh.solid_box((3.0, -1.0, 0.0), (3.2, -0.8, 2.9))

    for arm, (z, turn, long) in enumerate(((2.65, 0.15, 1.25), (2.33, 3.3, 1.1), (2.02, 0.9, 1.0))):
        way = np.array([math.cos(turn), math.sin(turn), 0.0])
        start = np.array([3.1, -0.9, z]) - way * 0.2
        mesh.block("wood", start + way * long * 0.5, (long, 0.05, 0.23), mesh.tone(PALE), 0.012, [way, np.array([-way[1], way[0], 0.0]), UP])
        tip = start + way * long
        across = np.array([-way[1], way[0], 0.0]) * 0.025
        mesh.polygon("wood", [tip - UP * 0.115 - across, tip + way * 0.17 - across, tip + UP * 0.115 - across], PALE)
        mesh.polygon("wood", [tip + UP * 0.115 + across, tip + way * 0.17 + across, tip - UP * 0.115 + across], PALE)

        if mesh.detail:
            for mark in range(6 + arm):
                for face in (-1.0, 1.0):
                    mesh.block("wood", start + way * (0.32 + mark * 0.095) + across * face * 1.2, (0.055, 0.01, 0.07 + 0.03 * (mark * 5 % 3)), CHAR, 0.002, [way, np.array([-way[1], way[0], 0.0]), UP])

    weeds(mesh, [(-2.1, 1.1), (2.0, 1.2), (3.2, -0.7), (-2.0, -1.1)], 14)

    return {"lamps": [(0.0, -1.1, 2.0)]}


def picture(across: float, up: float) -> np.ndarray:
    """The canvas: sky, the chain going up, two ridges, a red road through green."""
    color = srgb("8FC1DE") * (1.0 - up * 0.25) + srgb("FBE3B4") * max(0.0, 0.62 - up) * 0.9
    far = 0.52 + 0.09 * math.sin(across * 7.0 + 0.8) + 0.04 * math.sin(across * 17.0)
    near = 0.36 + 0.05 * math.sin(across * 5.0 + 2.6)

    if abs(across - 0.68 - 0.012 * math.sin(up * 60.0)) < 0.022 and up > far:
        color = srgb("5A5A66")

    if up < far:
        color = srgb("7C8FA8")

    if up < near:
        color = srgb("6F9A3E") * (0.8 + up)

        if abs(across - 0.5 - (near - up) * 0.4 * math.sin(up * 11.0)) < 0.02 + (near - up) * 0.22:
            color = srgb("B0814F")

    return np.clip(color, 0.0, 1.0)


def easel(mesh: Mesh) -> dict:
    """Three legs, a canvas half done (it looks at whoever paints, along +y), a stool and a box of colours."""
    for foot, head in (((-0.5, 0.32, 0.0), (-0.09, 0.02, 1.95)), ((0.5, 0.32, 0.0), (0.09, 0.02, 1.95)), ((0.0, -0.75, 0.0), (0.0, -0.03, 1.9))):
        mesh.beam(foot, head, 0.05, 0.035, mesh.tone(PALE))

    mesh.block("wood", (0.0, 0.29, 0.83), (1.05, 0.1, 0.04), PALE, 0.01)
    lean = unit(np.array([0.0, -0.2, 1.0]))
    out = np.array([0.0, lean[2], -lean[1]])
    corner = np.array([0.55, 0.27, 0.87])
    count = (45, 33) if mesh.detail else (9, 7)
    grid, colours = [], []

    for up in np.linspace(0.0, 1.0, count[1]):
        grid.append([corner + (-1.1 * across, 0.0, 0.0) + lean * 0.8 * up + out * 0.022 for across in np.linspace(0.0, 1.0, count[0])])
        colours.extend(picture(across, up) if across < 0.8 or up > 0.45 else CREAM for across in np.linspace(0.0, 1.0, count[0]))

    mesh.sheet("fabric", np.array(grid), np.array(colours))
    middle = corner + (-0.55, 0.0, 0.0) + lean * 0.4
    mesh.block("wood", middle, (1.12, 0.035, 0.82), CREAM * 0.9, 0.006, [(1, 0, 0), tuple(np.cross(lean, (1, 0, 0))), tuple(lean)])
    mesh.lathe("wood", (0.95, 0.75, 0.46), [(0.001, 0.0), (0.2, 0.0), (0.21, 0.03), (0.2, 0.05), (0.001, 0.05)], 13, PALE)

    for leg in range(3):
        a = math.tau * leg / 3.0
        mesh.beam((0.95 + 0.13 * math.cos(a), 0.75 + 0.13 * math.sin(a), 0.47), (0.95 + 0.24 * math.cos(a), 0.75 + 0.24 * math.sin(a), 0.0), 0.035, 0.035, PALE)

    mesh.block("wood", (0.95, 0.75, 0.55), (0.34, 0.24, 0.07), TIMBER, 0.01)

    for pot, colour in enumerate((WINE, OCHRE, BLUE, PAINT, CREAM)):
        mesh.lathe("ware", (0.83 + 0.06 * pot, 0.72 + 0.05 * (pot % 2), 0.585), [(0.001, 0.0), (0.024, 0.0), (0.026, 0.035), (0.001, 0.03)], 7, colour)

    mesh.solid_box((-0.55, -0.5, 0.0), (0.55, 0.35, 1.9))

    return {}


def headstone(mesh: Mesh, x: float, y: float, kind: int, lean: float) -> None:
    mesh.place(x, y, 0.0, 6.0 * math.sin(x * 3.0 + y))
    axes = [(math.cos(lean), 0.0, -math.sin(lean)), (0.0, 1.0, 0.0), (math.sin(lean), 0.0, math.cos(lean))]
    tone = mesh.tone(ROCK[kind % 4], 0.06)
    tall = (0.95, 1.2, 0.75)[kind % 3]
    mesh.block("stone", (0.0, 0.0, tall * 0.5 - 0.12), (0.62, 0.16, tall + 0.24), tone, 0.05, axes)

    if kind % 3 == 1:
        mesh.block("stone", (0.02 * lean, 0.0, tall * 0.82), (0.95, 0.17, 0.2), tone * 1.03, 0.04, axes)
    else:
        limb(mesh, "stone", [((lean * tall - 0.0, -0.08, tall - 0.02), 0.29), ((lean * tall, 0.08, tall - 0.02), 0.29)], tone, 14, 0.4)

    if mesh.detail:
        for line in range(3):
            mesh.block("stone", (0.0, -0.085, tall * (0.72 - line * 0.13)), (0.38 - 0.08 * line, 0.012, 0.035), tone * 0.55, 0.003, axes)

    mesh.solid_box((-0.35, -0.12, 0.0), (0.35, 0.12, tall))
    weeds(mesh, [(0.4, -0.1), (-0.42, 0.05)], 9, 0.26)


def graves(mesh: Mesh) -> dict:
    """Nine of them inside a low wall, the newest with flowers and a light."""
    for start, end in (((-4.2, 2.7), (4.2, 2.7)), ((-4.2, -2.4), (-4.2, 2.7)), ((4.2, 2.7), (4.2, -2.4)), ((-4.2, -2.4), (-0.9, -2.4)), ((0.9, -2.4), (4.2, -2.4))):
        start, end = np.array([*start, 0.0]), np.array([*end, 0.0])
        way, length = unit(end - start), float(np.linalg.norm(end - start))
        out = np.array([-way[1], way[0], 0.0])

        for course in range(3 if mesh.detail else 1):
            count = int(length / (0.46 if mesh.detail else 1.5))

            for number in range(count):
                size = length / count
                tall = 0.23 if mesh.detail else 0.7
                spot = start + way * size * (number + 0.5 + 0.3 * (course % 2)) + UP * (tall * (course + 0.45)) + out * mesh.random.uniform(-0.03, 0.03)
                sunk = 0.12 if (number * 5 + course) % 11 == 0 and course == 2 else 0.0
                mesh.block("stone", spot - UP * sunk, (size * 0.97, 0.42, tall * 1.02), mesh.tone(ROCK[(number + course) % 4], 0.1) * 0.85 + MOSS * 0.15 * (course == 2), 0.05, [way, out, UP])

        low, high = np.minimum(start, end) - (0.21, 0.21, 0.2), np.maximum(start, end) + (0.21, 0.21, 0.7)
        mesh.solid_box(tuple(low), tuple(high))

    for x in (-1.0, 1.0):
        mesh.block("stone", (x, -2.4, 0.6), (0.42, 0.46, 1.4), mesh.tone(ROCK[2], 0.04), 0.06)
        mesh.lathe("stone", (x, -2.4, 1.28), [(0.27, 0.0), (0.27, 0.07), (0.0, 0.34)], 4, ROCK[0], smooth=False)

    spots = [(-3.1, 1.7, 0, 0.1), (-1.6, 1.8, 1, -0.05), (0.0, 1.75, 0, 0.02), (1.6, 1.7, 2, 0.17), (3.1, 1.8, 1, 0.0), (-3.0, -0.5, 2, -0.14), (-1.5, -0.4, 0, 0.06), (1.6, -0.4, 1, 0.0), (3.0, -0.5, 2, 0.1)]

    for x, y, kind, lean in spots:
        headstone(mesh, x, y, kind, lean)

    mesh.place(1.6, -1.35, 0.0)  # the new one
    boulder(mesh, (0.0, 0.0, 0.02), (0.85, 1.6, 0.42), SOIL * 1.2, 0.0, 2)

    for index in range(9 if mesh.detail else 0):
        mesh.leaves((0.3 * math.sin(index * 2.0), -0.35 + 0.1 * index, 0.26), (0.2, 0.2, 0.12), 9, [WINE * 1.3, CREAM, OCHRE], 0.07, 0.6)

    mesh.place(0.0, 0.0, 0.0)
    lantern(mesh, (2.25, -0.75, 0.42))

    return {"lamps": [(2.25, -0.95, 0.5)]}


def giant(mesh: Mesh) -> dict:
    """A stone knight six men high that nobody finished: helm, shoulders and hands are out, the rest is still the rock."""
    size = 5.6
    figure = stones.Figure(mesh, (0.0, 0.2, -4.75), np.eye(3), size)
    stones.trunk(figure, stones.STONE[2])
    stones.helm(figure, (0.0, 0.0, 1.53), stones.STONE[0])
    stones.sword(figure, stones.STONE[1], True)

    # The rock he was cut from: behind him to the ears, and his whole left side, in the masons' steps.
    shelf = lambda x, y, wide, deep, tall, tone: mesh.block("stone", (x, y, tall * 0.5 - 0.3), (wide, deep, tall + 0.6), mesh.tone(tone, 0.06), 0.16, [(1.0, 0.03 * math.sin(x * 3.0), 0.0), (-0.03 * math.sin(x * 3.0), 1.0, 0.0), (0.0, 0.0, 1.0)])  # noqa: E731

    for index, (x, y, wide, deep, tall) in enumerate(((-1.7, 2.1, 1.8, 1.9, 4.4), (0.0, 2.2, 1.7, 2.0, 5.3), (1.7, 2.1, 1.8, 2.0, 4.9), (2.7, 0.6, 1.5, 2.0, 4.0), (3.4, 1.9, 1.5, 2.2, 3.1), (2.9, -0.9, 1.3, 1.3, 2.3), (-3.1, 2.0, 1.2, 1.7, 2.6), (4.6, 1.1, 1.2, 2.1, 1.6), (-4.1, 1.7, 1.1, 1.5, 1.2), (3.9, -0.7, 1.0, 1.4, 1.1))):
        shelf(x, y, wide, deep, tall, ROCK[index % 4])
        mesh.solid_box((x - wide * 0.5, y - deep * 0.5, -0.3), (x + wide * 0.5, y + deep * 0.5, tall))

    for x in np.linspace(-1.6, 2.2, 5):  # the ground course, only squared
        shelf(x, -0.95 + 0.1 * math.sin(x * 4.0), 0.92, 0.9, 0.75 + 0.12 * math.sin(x * 5.0), ROCK[1])

    # The scaffold at his right, two floors of it, with a ladder.
    for x in (-3.5, -1.75):
        for y in (-1.95, -0.85):
            mesh.tube("wood", [(x, y, -0.2), (x, y, 4.5)], 0.06, mesh.tone(PALE * 0.8), 7)

    for z in (1.75, 3.35):
        for y in (-1.95, -0.85):
            mesh.tube("wood", [(-3.8, y, z), (-1.45, y, z)], 0.05, mesh.tone(PALE * 0.8), 6)

        for board in range(5):
            mesh.block("wood", (-2.6, -1.86 + 0.23 * board, z + 0.07), (2.3, 0.21, 0.05), mesh.tone(PALE), 0.01)

        mesh.solid_box((-3.75, -2.0, z - 0.03), (-1.45, -0.8, z + 0.1))

    mesh.beam((-3.5, -1.95, 0.1), (-1.75, -1.95, 1.7), 0.06, 0.05, PALE * 0.8)

    for side in (-0.2, 0.2):
        mesh.tube("wood", [(-3.0 + side, -2.95, 0.0), (-3.0 + side, -2.05, 2.5)], 0.035, PALE, 6)

    for rung in range(8):
        share = (rung + 0.6) / 8.6
        mesh.tube("wood", [(-3.2, -2.95 + 0.9 * share, 2.5 * share), (-2.8, -2.95 + 0.9 * share, 2.5 * share)], 0.024, PALE, 5)

    for index in range(34 if mesh.detail else 0):
        x, y = -4.0 + 8.0 * (index * 0.618 % 1.0), -1.7 - 2.0 * (index * 0.377 % 1.0)
        turn = index * 1.9
        mesh.block("stone", (x, y, 0.05), (0.26, 0.17, 0.14), mesh.tone(ROCK[2] * 1.1, 0.1), 0.04, [(math.cos(turn), math.sin(turn), 0.0), (-math.sin(turn), math.cos(turn), 0.0), (0.0, 0.0, 1.0)])

    boulder(mesh, (4.6, -1.9, 0.35), (1.5, 1.1, 1.0), ROCK[2], 0.2, 3)
    mesh.solid_box((-1.7, -1.5, -0.3), (1.9, 1.3, 4.6))
    weeds(mesh, [(-4.6, 1.2), (5.0, 0.6), (4.4, 2.2), (-2.4, 2.9), (1.0, 3.3)], 18, 0.4)

    return {}


def tree(mesh: Mesh) -> dict:
    """A dead oak as wide as a room, with a door in it, a window, a stove pipe, and one branch still green."""
    sides = 37 if mesh.detail else 15
    heights = np.linspace(-0.3, 8.2, 23 if mesh.detail else 9)
    rows, tones = [], []

    for z in heights:
        share = max(z, 0.0) / 8.2
        row = []

        for turn in circle(sides):
            root = math.exp(-max(z, 0.0) * 1.3) * (0.75 + 0.6 * math.sin(turn * 5.0 + 0.7) ** 2)
            ridge = 0.075 * math.sin(turn * 13.0 + z * 0.6) + 0.05 * math.sin(turn * 7.0 - z * 1.1)
            radius = 1.95 * (1.0 - 0.42 * share) + root + ridge
            ragged = 0.55 * math.sin(turn * 3.0 + 1.0) + 0.3 * math.sin(turn * 8.0) if z > 7.9 else 0.0
            row.append((radius * math.cos(turn) + 0.5 * share * share, radius * math.sin(turn), z + ragged))
            green = np.clip(0.55 * math.sin(turn - 0.6) * (1.0 - share) + 0.12, 0.0, 0.6)
            tones.append((BARK * (1.0 + 2.4 * ridge)) * (1.0 - green) + MOSS * green)

        rows.append(row)

    mesh.sheet("plaster", np.array(rows), np.array(tones) * 1.15)
    inside = np.array([[(x * share + 0.5 * (1.0 - share), y * share, z - drop) for x, y, z in rows[-1]] for share, drop in ((1.0, 0.0), (0.72, 0.15), (0.55, 1.6), (0.01, 1.7))])
    mesh.sheet("plaster", inside, CHAR, both=True)
    crown = [((1.3, 0.6, 6.6), (3.6, 1.6, 9.0), (5.0, 1.8, 10.6), 0.5), ((-0.9, 0.5, 6.2), (-3.2, 1.4, 7.6), (-4.6, 1.2, 9.3), 0.42), ((0.6, -1.0, 7.0), (0.9, -2.6, 8.9), (1.8, -3.6, 9.8), 0.34), ((0.2, 1.1, 7.2), (-0.6, 2.4, 9.6), (-0.3, 2.8, 11.2), 0.36)]

    for start, middle, end, radius in crown:
        limb(mesh, "plaster", [(start, radius * 1.15), (tuple((np.array(start) + middle) * 0.5 + (0, 0, 0.2)), radius), (middle, radius * 0.72), (end, radius * 0.2)], BARK, 10, 0.25)
        twig = np.array(middle)

        for number in range(3):
            aside = np.array([math.cos(number * 2.2 + radius * 9.0), math.sin(number * 2.2 + radius * 9.0), 0.75])
            limb(mesh, "plaster", [(tuple(twig), radius * 0.4), (tuple(twig + aside * 0.9), radius * 0.24), (tuple(twig + aside * 1.7 + (0.2, 0, 0.2)), radius * 0.07)], BARK * 0.95, 7)

    for index in range(12 if mesh.detail else 8):  # the branch that lives
        spot = np.array([3.4, 1.6, 9.2]) + (1.5 * math.sin(index * 2.4), 1.3 * math.cos(index * 1.9), 0.3 + 0.12 * index)
        mesh.leaves(tuple(spot), (1.9, 1.9, 1.3), 190 if mesh.detail else 60, LEAVES, 0.36 if mesh.detail else 0.6, 0.2)

    # The door in an arch of planks, with a stone step; it is shut.
    front = -2.42

    for board in range(5):
        x = -0.4 + 0.2 * board
        tall = 1.78 + 0.28 * math.cos((x / 0.5) * 1.3)
        mesh.block("wood", (x, front, tall * 0.5 + 0.1), (tall, 0.19, 0.08), mesh.tone(WINE, 0.06), 0.012, [(0, 0, 1), (1, 0, 0), (0, 1, 0)])

    arch = [(-0.56, front - 0.02, 0.0), (-0.58, front - 0.02, 1.5)] + [(0.58 * math.cos(a), front - 0.02, 1.6 + 0.62 * math.sin(a)) for a in np.linspace(math.pi, 0.0, 9)] + [(0.58, front - 0.02, 1.5), (0.56, front - 0.02, 0.0)]
    mesh.tube("wood", arch, 0.1, PALE * 0.8, 8)
    mesh.block("wood", (0.0, front + 0.45, 1.15), (1.15, 0.9, 2.3), BARK * 0.7, 0.05)
    mesh.tube("iron", [(0.24, front - 0.06, 1.05), (0.24, front - 0.12, 1.0), (0.24, front - 0.06, 0.94)], 0.014, IRON, 5)
    boulder(mesh, (0.0, front - 0.5, 0.02), (1.3, 0.8, 0.26), ROCK[2], 0.2, 7)
    window = np.array([-1.0, -1.42, 2.75])
    look = unit(np.array([-0.58, -0.82, 0.0]))
    aside = np.array([-look[1], look[0], 0.0])
    mesh.polygon("lantern", [window + look * 0.1 + aside * 0.26 * math.cos(a) + UP * 0.26 * math.sin(a) for a in circle(13)[:-1]], FLAME)
    mesh.tube("wood", [window + look * 0.1 + aside * 0.29 * math.cos(a) + UP * 0.29 * math.sin(a) for a in circle(13)], 0.055, PALE * 0.8, 6)
    mesh.beam(window + look * 0.14 - UP * 0.26, window + look * 0.14 + UP * 0.26, 0.03, 0.03, PALE * 0.8, tuple(look))
    mesh.beam(window + look * 0.14 - aside * 0.26, window + look * 0.14 + aside * 0.26, 0.03, 0.03, PALE * 0.8)
    mesh.tube("iron", [(1.35, -0.5, 4.6), (2.15, -0.8, 4.75), (2.2, -0.82, 5.8)], 0.09, IRON, 8)
    mesh.lathe("iron", (2.2, -0.82, 5.84), [(0.18, 0.0), (0.02, 0.13)], 9, IRON)
    mesh.beam((0.75, -2.1, 2.35), (0.95, -2.85, 2.45), 0.05, 0.05, TIMBER)
    lantern(mesh, (0.94, -2.8, 2.4), 1.1)
    mesh.solid([(2.05 * math.cos(turn), 2.05 * math.sin(turn) * 1.0, z) for turn in circle(11)[:-1] for z in (-0.3, 6.0)])
    mesh.solid_box((-0.7, front - 0.05, 0.0), (0.7, front + 1.0, 2.3))

    for index in range(9 if mesh.detail else 0):  # shelves of fungus
        turn = 0.4 + index * 0.23
        mesh.lathe("ware", (2.35 * math.cos(turn), 2.3 * math.sin(turn), 0.9 + 0.31 * index), [(0.001, -0.05), (0.2, 0.0), (0.18, 0.04), (0.001, 0.07)], 9, OCHRE * 0.9)

    weeds(mesh, [(2.6, -1.6), (-2.6, -1.4), (2.4, 2.0), (-2.2, 2.2), (0.9, -2.9)], 16, 0.4)

    return {"lamps": [(0.94, -3.0, 2.1)], "smoke": [(2.2, -0.82, 6.0)]}


def ladder(mesh: Mesh) -> dict:
    """An orchard ladder on its prop, a basket hung from a rung."""
    for side in (-1.0, 1.0):
        mesh.tube("wood", [(side * 0.42, -0.75, 0.0), (side * 0.12, 0.0, 3.1)], 0.035, PALE, 7)

    mesh.tube("wood", [(0.0, 0.0, 3.05), (0.0, 1.0, 0.0)], 0.035, PALE, 7)

    for rung in range(9):
        share = (rung + 0.7) / 9.6
        half = 0.42 - 0.3 * share
        mesh.tube("wood", [(-half, -0.75 * (1.0 - share), 3.1 * share), (half, -0.75 * (1.0 - share), 3.1 * share)], 0.024, mesh.tone(PALE), 6)

    mesh.lathe("straw", (0.02, -0.42, 1.12), [(0.12, 0.0), (0.19, 0.12), (0.21, 0.27)], 13, THATCH)
    mesh.lathe("straw", (0.02, -0.42, 1.12), [(0.001, 0.2), (0.19, 0.2)], 13, OLD_THATCH)

    for apple in range(7 if mesh.detail else 0):
        mesh.lathe("ware", (0.02 + 0.1 * math.cos(apple * 2.1), -0.42 + 0.1 * math.sin(apple * 2.1), 1.3), [(0.001, 0.0), (0.05, 0.035), (0.045, 0.075), (0.001, 0.085)], 8, WINE * 1.35)

    mesh.tube("iron", [(-0.17, -0.42, 1.38), (0.02, -0.4, 1.62), (0.21, -0.42, 1.38)], 0.01, IRON, 5)
    mesh.solid_box((-0.4, -0.7, 0.0), (0.4, 0.8, 1.6))

    return {}


PIECES = {
    "link": link, "ribs": ribs, "ring": ring, "cairn": cairn, "tower": tower, "charcoal": charcoal, "hut": hut, "hurdle": hurdle,
    "shelter": shelter, "easel": easel, "graves": graves, "giant": giant, "tree": tree, "ladder": ladder,
}
