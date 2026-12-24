"""The Spire of Spirewick: a cone of pale stone, 98 m tall, drawn like a candle. A gallery winds four and a half times
round it from the square to the bells, a coloured window over every few steps; the windows light one after the other at
dusk, from the lowest up, and the last is the Wick, the glass flame on the point.

Axes: x to the east, y to the north, z up from the square; the door looks south. Numbers are Claude's, the owner chose none."""

import math

import numpy as np

import haven_house as h
import haven_works as works
from haven_house import UP, Wall, srgb
from haven_mesh import Mesh, noise, unit

LIME = [srgb(tone) for tone in ("F3EBDA", "E9DFC9", "FAF3E6", "DFD3BC", "F0E2CD")]
LILAC = [srgb(tone) for tone in ("B9AEBE", "A89DB2", "C6BBC6")]
SLATE = [srgb(tone) for tone in ("6C6A92", "5C5D86", "7F7BA3", "746F8C", "8A86A8")]
JOINT, WAX, GOLD = srgb("BDB19C"), srgb("F3E3C2"), srgb("C99A3F")
PROFILE = ((0.0, 17.6), (4.0, 15.7), (10.0, 13.7), (20.0, 11.5), (32.0, 9.7), (46.0, 8.25), (58.0, 7.3), (62.0, 7.1))
FLOOR, EAVE, TIP = 62.0, 71.4, 90.0
DOOR, START, TURNS = 270.0, 288.0, 4.5
WALK, SLAB = 2.7, 0.42  # how far the gallery stands out, how thick it is
COURSE = 0.66
WINDOW_STEP, WINDOW_WIDE, WINDOW_TALL = 3.0, 1.3, 2.5
INNER, CEILING = 12.2, 12.0  # radius of the room at its floor, where its vault starts to close
CHAPELS = (315.0, 0.0, 45.0, 135.0, 180.0, 225.0)
CHAPEL_AT, CHAPEL = 26.5, 2.7


def radius(z: float) -> float:
    return float(np.interp(z, [low for low, _wide in PROFILE], [wide for _low, wide in PROFILE])) if z > 0 else PROFILE[0][1]


def inner(z: float) -> float:
    """The room under the tower: a drum that closes like a tent."""
    return INNER - 0.12 * z if z < CEILING else (INNER - 0.12 * CEILING) * math.sqrt(max(0.0, 1.0 - ((z - CEILING) / 5.0) ** 2))


def on(reach: float, degrees: float, z: float) -> np.ndarray:
    angle = math.radians(degrees)

    return np.array([reach * math.cos(angle), reach * math.sin(angle), z])


def frame(degrees: float) -> list:
    """Out, against the clock, and up at that side."""
    out = on(1.0, degrees, 0.0)

    return [out, np.cross(UP, out), UP]


def walk_at(share: float) -> tuple:
    """Degrees and height of the gallery at that part of the climb."""
    return START + 360.0 * TURNS * share, FLOOR * share


def ring_paving(mesh: Mesh, low: float, high: float, parts: int, z: float, colors: list, shift: float = 0.0) -> None:
    """A ring of a round floor: wedges of stone, each colour of the list in turn, on a bed of mortar."""
    for part in range(parts):
        first, last = 360.0 * (part + shift) / parts, 360.0 * (part + 1 + shift) / parts
        gap_in, gap_out = 0.7 / max(low, 0.5), 0.7 / high
        corners = [on(low + 0.012, first + gap_in, z - 0.03), on(high - 0.012, first + gap_out, z - 0.03), on(high - 0.012, last - gap_out, z - 0.03), on(low + 0.012, last - gap_in, z - 0.03)]
        tones = colors[part % len(colors)]
        mesh.stud("paving", corners, UP, 0.03, 0.02, mesh.tone(mesh.random.choice(tones), 0.06))


def is_doorway(degrees: float, z: float, grown: float = 0.0) -> bool:
    away = (degrees - DOOR + 180.0) % 360.0 - 180.0

    return z < 6.4 and abs(math.radians(away)) * radius(z) < 2.3 + grown


# ---------- the body ----------

def body(mesh: Mesh) -> None:
    around = 96 if mesh.detail else 32
    heights = np.linspace(-1.0, FLOOR, 40 if mesh.detail else 18)
    grid = np.array([[on(radius(z), 360.0 * side / around, z) for side in range(around + 1)] for z in heights])

    for row in range(len(heights) - 1):  # in strips, to leave the doorway open
        kept = [side for side in range(around) if not is_doorway(360.0 * (side + 0.5) / around, heights[row])]
        points = grid[row:row + 2].reshape(-1, 3)
        normals = np.array([unit((*point[:2], 2.6)) for point in points])
        triangles = [corner for side in kept for corner in ((side, side + 1, around + 2 + side), (side, around + 2 + side, around + 1 + side))]
        mesh.add("stone", points, normals, triangles, JOINT if mesh.detail else LIME[0] * 0.94)

    if not mesh.detail:
        return

    low, course = -0.6, 0

    while low < FLOOR - 0.1:
        far_up = min(1.0, max(0.0, (low - 9.0) / 12.0))  # bigger stones where nobody stands close to them
        high = min(low + COURSE * (1.0 + 0.5 * far_up) * (1.0 + 0.16 * math.sin(course * 1.9)), FLOOR)
        colors = LILAC if course % 11 in (8, 9) else LIME
        reach = radius((low + high) * 0.5)
        count = max(18, round(math.tau * reach / (1.35 + 0.75 * far_up)))
        shift = (course * 0.37) % 1.0
        cuts = np.cumsum([mesh.random.uniform(0.7, 1.3) for _ in range(count)])
        cuts = np.concatenate([[0.0], cuts / cuts[-1]]) * 360.0 + shift * 360.0 / count
        lean = unit((1.0, 0.0, (radius(low) - radius(high)) / (high - low)))

        for first, last in zip(cuts, cuts[1:]):
            middle = (first + last) * 0.5

            if is_doorway(middle, low, 0.7):
                continue

            gap = 0.022 * 57.3 / reach
            corners = [on(radius(low), first + gap, low + 0.02), on(radius(low), last - gap, low + 0.02), on(radius(high), last - gap, high - 0.02), on(radius(high), first + gap, high - 0.02)]
            out = frame(middle)
            mesh.stud("stone", corners, out[0] * lean[0] + UP * lean[2], mesh.random.uniform(0.035, 0.085), 0.05, mesh.tone(mesh.random.choice(colors), 0.07, 0.025))

        low, course = high, course + 1


def ribs(mesh: Mesh) -> None:
    """Twelve fins that climb the cone and make it read as fluted wax from afar."""
    for index in range(12):
        degrees = 15.0 + 30.0 * index
        heights = np.linspace(-0.6, FLOOR, 34 if mesh.detail else 10)

        for low, high in zip(heights, heights[1:]):
            if is_doorway(degrees, low, 1.4):
                continue

            middle = (low + high) * 0.5
            deep = 0.62 + 0.9 * max(0.0, 1.0 - middle / 9.0) ** 2
            along = unit(on(radius(high), degrees, high) - on(radius(low), degrees, low))
            out, side = frame(degrees)[:2]
            size = (np.linalg.norm(on(radius(high), degrees, high) - on(radius(low), degrees, low)) - 0.03, 0.66, deep)
            mesh.block("stone", on(radius(middle) + deep * 0.25, degrees, middle), size, mesh.tone(LIME[2], 0.05), 0.09, [along, side, unit(np.cross(along, side)) * (1 if np.cross(along, side) @ out > 0 else -1)])


# ---------- the winding gallery ----------

def gallery(mesh: Mesh) -> None:
    parts = 330 if mesh.detail else 96
    strip = []

    for part in range(parts):
        share, after = part / parts, (part + 1) / parts
        (first, low), (last, high) = walk_at(share), walk_at(after)
        middle, z = (first + last) * 0.5, (low + high) * 0.5
        near, far = radius(z) - 0.25, radius(z) + WALK
        out, side = frame(middle)[:2]
        run = math.radians(last - first) * (near + far) * 0.5
        along = unit(side * run + UP * (high - low))
        axes = [out, along, unit(np.cross(out, along))]
        mesh.block("paving", on((near + far) * 0.5, middle, z - SLAB * 0.5), (far - near, math.radians(last - first) * far + 0.02, SLAB), mesh.tone(mesh.random.choice(LIME), 0.07), 0.045, axes)

        if mesh.detail and part % 3 == 0 and z > 2.4:
            for step, (reach, drop) in enumerate(((far - 0.35, 0.62), (far - 1.25, 1.12), (far - 2.0, 1.62))):
                mesh.block("stone", on((near + reach) * 0.5, middle, z - drop), (reach - near, 0.6 - 0.06 * step, 0.5), mesh.tone(LIME[1], 0.07), 0.07, [out, side, UP])

        if z > 1.1:
            wide = math.radians(last - first) * (far - 0.17) + 0.02
            mesh.block("stone", on(far - 0.17, middle, z + 0.98), (0.42, wide, 0.17), mesh.tone(LIME[2], 0.05), 0.05, axes)

            if mesh.detail:  # little posts under the rail, a solid pier every so often with a ball on it
                solid = part % 6 == 0
                mesh.block("stone", on(far - 0.17, middle, z + 0.45), (0.36 if solid else 0.2, 0.52 if solid else 0.2, 0.92), mesh.tone(LIME[0], 0.07), 0.05, axes)

                if solid:
                    mesh.lathe("stone", on(far - 0.17, middle, z + 1.05), [(0.1, 0.0), (0.2, 0.08), (0.22, 0.2), (0.14, 0.33), (0.0, 0.38)], 8, LILAC[0])
            else:
                mesh.block("stone", on(far - 0.17, middle, z + 0.45), (0.2, wide, 0.9), LIME[1], 0.0, axes)

        if part % 2 == 0:
            (one, bottom), (two, top) = walk_at(share), walk_at(min(1.0, (part + 2) / parts))
            strip += [on(radius(bottom) - 0.4, one, bottom), on(radius(bottom) + WALK, one, bottom)]

            if bottom > 0.8:
                mesh.solid([on(radius(height) + WALK - reach, degrees, height + lift) for degrees, height in ((one, bottom), (two, top)) for reach in (0.0, 0.34) for lift in (-0.5, 1.15)])

    strip += [on(radius(FLOOR) - 0.4, walk_at(1.0)[0], FLOOR), on(radius(FLOOR) + WALK, walk_at(1.0)[0], FLOOR)]
    count = len(strip) // 2 - 1
    mesh.ground("Stone", strip, [corner for part in range(count) for corner in ((part * 2, part * 2 + 1, part * 2 + 3), (part * 2, part * 2 + 3, part * 2 + 2))])


def window(mesh: Mesh, degrees: float, z: float, order: float, hue: float) -> None:
    """One arched window laid on the cone. order: when it lights, 0 the first, 1 the last."""
    half, spring = WINDOW_WIDE * 0.5, WINDOW_TALL - WINDOW_WIDE * 0.5
    outline = [(-half, 0.0), (half, 0.0), (half, spring)] + [(half * math.cos(turn), spring + half * 1.25 * math.sin(turn)) for turn in np.linspace(0.0, math.pi, 9 if mesh.detail else 5)[1:-1]] + [(-half, spring)]
    side = frame(degrees)[1]
    points = [on(radius(z + high) + 0.1, degrees, z + high) + side * across for across, high in outline]
    tall = WINDOW_TALL + half * 0.25
    mesh.polygon("spire_glass", points, (order, hue, 0.5), [(across / WINDOW_WIDE + 0.5, 1.0 - high / tall) for across, high in outline])

    if mesh.detail:
        out = frame(degrees)[0]
        rim = [point + out * 0.05 + (point - points[0] - side * half - UP * 1.2) * 0.03 for point in points]
        mesh.tube("stone", rim + [rim[0]], 0.13, LILAC[1], 5)
        mesh.block("stone", on(radius(z) + 0.18, degrees, z - 0.12), (0.5, WINDOW_WIDE + 0.5, 0.2), mesh.tone(LILAC[2], 0.05), 0.05, frame(degrees))


def windows(mesh: Mesh) -> int:
    spots, travelled, last = [], 0.0, None

    for share in np.linspace(0.0, 1.0, 3000):
        degrees, z = walk_at(share)
        travelled += 0.0 if last is None else math.radians(degrees - last) * (radius(z) + 1.0)
        last = degrees

        if travelled >= WINDOW_STEP * (len(spots) + 1) and 1.4 < z < FLOOR - 4.5 and not is_doorway(degrees, z, 3.0):
            on_rib = abs((degrees - 15.0 + 15.0) % 30.0 - 15.0) * math.radians(1) * radius(z) < 1.15

            if not on_rib:
                spots.append((degrees, z))
            else:
                travelled -= 0.6

    for index, (degrees, z) in enumerate(spots):
        window(mesh, degrees, z + 1.05, 0.97 * index / len(spots), (index * 0.31) % 1.0)

    return len(spots)


# ---------- the bells and the Wick ----------

def belfry(mesh: Mesh) -> list:
    reach, sides = 6.5, 8
    end = walk_at(1.0)[0] % 360.0
    openings = {side: [{"at": reach * math.tan(math.pi / sides), "z": 0.0, "w": 3.3, "h": 4.4, "arch": 1.7, "steps": 8, "kind": "arch"}] for side in range(sides)}
    lamps = []

    mesh.lathe("paving", (0, 0, FLOOR - 0.35), [(7.3, 0.0), (7.3, 0.32), (0.0, 0.32)], 32, JOINT, False)
    ring_paving(mesh, 0.35, 2.6, 16, FLOOR, [LILAC, LIME])
    ring_paving(mesh, 2.6, 4.9, 24, FLOOR, [LIME, LIME, LILAC], 0.5)
    ring_paving(mesh, 4.9, 7.3, 36, FLOOR, [LIME, [srgb("D8A85A")], LIME, LILAC])

    for part in range(40):  # the walk outside the arches
        middle = 9.0 * (part + 0.5)
        far = radius(FLOOR) + WALK
        mesh.block("paving", on((7.2 + far) * 0.5, middle, FLOOR - 0.2), (far - 7.2, math.radians(9.0) * far - 0.02, 0.42), mesh.tone(mesh.random.choice(LIME), 0.07), 0.05, frame(middle))
        arriving = (end - middle) % 360.0 < 22.0

        if part % 2 == 0:
            mesh.block("stone", on(8.1, middle, FLOOR - 0.75), (2.4, 0.6, 0.66), mesh.tone(LIME[1], 0.07), 0.08, frame(middle))

        if not arriving:
            mesh.block("stone", on(far - 0.2, middle, FLOOR + 0.5), (0.4, math.radians(9.0) * far - 0.02, 1.0), mesh.tone(LIME[2], 0.06), 0.06, frame(middle))
            mesh.solid([on(reach_at, middle + turn, FLOOR + lift) for reach_at in (far - 0.4, far) for turn in (-4.5, 4.5) for lift in (-0.4, 1.1)])

    for side in range(sides):
        degrees = 360.0 * (side + 0.5) / sides
        out, along, _up = frame(degrees)
        apothem = reach * math.cos(math.pi / sides) + 0.2
        long = 2.0 * apothem * math.tan(math.pi / sides)

        for depth, facing in ((0.0, 1.0), (1.0, -1.0)):
            start = out * (apothem - depth) - along * facing * long * 0.5 * (1.0 if depth == 0.0 else 0.84) + UP * FLOOR
            wide = long * (1.0 if depth == 0.0 else 0.84)
            face = Wall(mesh, start, along * facing, wide, EAVE - FLOOR, [{**openings[side][0], "at": wide * 0.5, "w": 3.3}])
            face.stones(LIME, 0.55, (0.6, 1.2), 0.05, mortar=JOINT)

            if depth == 0.0:
                face.surround(face.openings[0], LILAC, 0.34, 0.12)
                face.reveal(face.openings[0], 1.0, "stone", LIME[1], 0.05)

        corner = 360.0 * side / sides
        mesh.solid([on(near, corner + turn, FLOOR + lift) for near in (5.2, 6.9) for turn in (-8.0, 8.0) for lift in (0.0, EAVE - FLOOR)])
        mesh.lathe("stone", on(7.1, corner, FLOOR), [(0.42, 0.0), (0.42, 0.5), (0.3, 0.6), (0.3, 7.6), (0.46, 7.9), (0.46, 8.4)], 10, LILAC[1])

    works.ring_course(mesh, 0.0, 0.0, 7.2, EAVE - 0.7, 0.7, 0.7, 24, LIME[2])
    mesh.solid([on(9.0, 45.0 * side, EAVE + lift) for side in range(8) for lift in (0.0, 0.8)])
    h.cone_roof(mesh, (0.0, 0.0, EAVE), 8.9, TIP - EAVE + 2.0, SLATE, 24 if mesh.detail else 12, 0.2)

    under = [on(8.7, 15.0 * side, EAVE + 0.12) for side in range(24)][::-1]
    mesh.polygon("plaster", under, srgb("7F93C4"))  # a ceiling painted like the evening

    for index in range(8):  # small gables with a round window over every arch, each with its own cap
        degrees = 45.0 * index + 22.5
        out, side, _up = frame(degrees)
        foot = on(6.3, degrees, EAVE + 2.5)
        mesh.block("stone", foot + UP * 1.55, (2.2, 1.9, 3.1), LIME[0], 0.08, [out, side, UP])
        window_at = foot + out * 1.13 + UP * 2.1
        disc = [window_at + side * 0.55 * math.cos(turn) + UP * 0.55 * math.sin(turn) for turn in np.linspace(0, math.tau, 13)[:-1]]
        mesh.polygon("spire_glass", disc, (0.975, index / 8.0, 0.5), [(0.5 + 0.5 * math.cos(turn), 0.5 - 0.5 * math.sin(turn)) for turn in np.linspace(0, math.tau, 13)[:-1]])
        h.cone_roof(mesh, foot + UP * 3.05 + out * 0.15, 1.5, 3.4, SLATE, 8, 0.15)
        lamps.append(on(5.0, degrees, FLOOR + 5.4))

    return lamps


def wick(mesh: Mesh) -> None:
    """The glass flame on the point, in a cup of gilt leaves."""
    sides = 14 if mesh.detail else 8
    mesh.lathe("stone", (0, 0, TIP - 2.6), [(1.5, 0.0), (1.9, 0.5), (1.9, 0.9), (1.4, 1.1)], sides, LILAC[0])
    profile = [(0.9, 0.0), (1.75, 1.0), (2.0, 2.1), (1.75, 3.4), (1.2, 4.9), (0.6, 6.5), (0.0, 8.0)]
    angles = np.linspace(0.0, math.tau, sides + 1)
    grid = np.array([[(wide * math.cos(turn + 0.05 * high), wide * math.sin(turn + 0.05 * high), TIP - 1.6 + high) for turn in angles] for wide, high in profile])
    normals = np.array([unit((point[0], point[1], 0.4)) for point in grid.reshape(-1, 3)])
    triangles = [corner for row in range(len(profile) - 1) for side in range(sides) for corner in ((row * (sides + 1) + side, row * (sides + 1) + side + 1, (row + 1) * (sides + 1) + side + 1), (row * (sides + 1) + side, (row + 1) * (sides + 1) + side + 1, (row + 1) * (sides + 1) + side))]
    places = np.array([(turn / math.tau * 6.0, 1.0 - high / 8.0) for _wide, high in profile for turn in angles])
    mesh.add("spire_glass", grid.reshape(-1, 3), normals, triangles, (1.0, 0.12, 1.0), places)

    for index in range(7):
        degrees = 360.0 * index / 7.0
        path = [on(wide + 0.1, degrees + 9.0 * high, TIP - 1.6 + high) for wide, high in ((1.0, -0.3), (1.9, 1.0), (2.15, 2.1), (1.95, 3.3), (1.7, 4.2), (2.0, 5.0))]
        mesh.tube("ware", path, 0.11, GOLD, 5)


# ---------- the room of the First Candle ----------

def room(mesh: Mesh) -> dict:
    around = 48 if mesh.detail else 12
    heights = np.concatenate([np.linspace(0.0, CEILING, 9), CEILING + 5.0 * np.sin(np.linspace(0.0, math.pi / 2, 8))[1:]])
    lamps = []

    for row in range(len(heights) - 1):
        low, high = heights[row], heights[row + 1]
        kept = [side for side in range(around) if not is_doorway(360.0 * (side + 0.5) / around, low, -0.4)]
        points = np.array([on(max(inner(z), 0.02), 360.0 * side / around, z) for z in (low, high) for side in range(around + 1)])
        normals = np.array([unit((-point[0], -point[1], -0.3 - max(0.0, point[2] - CEILING))) for point in points])
        triangles = [corner for side in kept for corner in ((side, around + 2 + side, side + 1), (side, around + 1 + side, around + 2 + side))]
        mesh.add("plaster", points, normals, triangles, srgb("EFE3CF") if row > 2 else srgb("C9B9C6"))

    if not mesh.detail:
        return {}

    mesh.lathe("paving", (0, 0, -0.2), [(INNER + 0.2, 0.0), (INNER + 0.2, 0.3), (0.0, 0.3)], 40, JOINT, False)
    ring_paving(mesh, 2.7, 4.6, 32, 0.14, [LILAC, LIME])
    ring_paving(mesh, 4.6, 6.6, 32, 0.14, [LIME, [srgb("D8A85A")]], 0.5)
    ring_paving(mesh, 6.6, 9.2, 48, 0.14, [[srgb("8C6F9C"), srgb("7C628E")], LIME, LIME])
    ring_paving(mesh, 9.2, INNER + 0.15, 64, 0.14, [LIME, LILAC], 0.5)

    for index in range(12):
        degrees = 15.0 + 30.0 * index
        spine = [on(max(inner(z), 0.4) - 0.16, degrees, z) for z in heights[:-1]]

        for start, end in zip(spine, spine[1:]):
            mesh.beam(start, end, 0.55, 0.5, mesh.tone(LILAC[2], 0.04), frame(degrees)[0], "stone", 0.08)

        mesh.lathe("stone", on(inner(0.0) - 0.3, degrees, 0.1), [(0.62, 0.0), (0.62, 0.35), (0.42, 0.6), (0.42, 0.9)], 10, LILAC[0])

        if index not in (8, 9):  # a hanging of the trade that keeps that side, and its candles under it
            aside = degrees + 15.0
            top, out = on(inner(8.0) - 0.12, aside, 8.0), -frame(aside)[0]
            tone = [srgb(color) for color in ("7E2F3C", "D9A441", "5F7FA0", "6C8A4C", "8C6F9C")][index % 5]
            side = frame(aside)[1]
            cloth = np.array([[top + side * (u - 0.5) * 1.7 - UP * 3.9 * v + out * (0.1 + 0.05 * math.sin(u * 9 + v * 5)) for u in np.linspace(0, 1, 7)] for v in np.linspace(0, 1, 9)])
            mesh.sheet("cloth", cloth, np.array([tone if 0 < column < 6 and row < 8 else GOLD for row in range(9) for column in range(7)]), both=True)

    mesh.lathe("stone", (0, 0, 0.0), [(3.0, 0.0), (3.0, 0.3), (2.5, 0.32), (2.5, 0.62), (2.0, 0.64), (2.0, 0.95), (0.0, 0.96)], 28, LILAC[1], False)
    drips = [(1.35 + 0.1 * math.sin(high * 5), high) for high in np.linspace(0.95, 5.2, 14)] + [(1.1, 5.5), (0.5, 5.3), (0.0, 5.25)]
    mesh.lathe("plaster", (0, 0, 0), drips, 20, WAX)

    for _ in range(26):
        turn, tall = mesh.random.uniform(0, 360), mesh.random.uniform(0.6, 2.6)
        mesh.tube("plaster", [on(1.28, turn, 5.35), on(1.45, turn, 5.1), on(1.46, turn + 2, 5.1 - tall)], mesh.random.uniform(0.05, 0.1), WAX * mesh.random.uniform(0.95, 1.05), 5)

    mesh.lathe("ember", (0, 0, 5.3), [(0.0, 0.0), (0.22, 0.25), (0.28, 0.55), (0.18, 1.0), (0.06, 1.5), (0.0, 1.75)], 9, srgb("FFD27A"))
    lamps.append((0.0, 0.0, 7.0))

    for index in range(46):  # the small ones people bring
        turn, step = mesh.random.uniform(0, 360), index % 3
        spot = on((2.75, 2.25, 1.7)[step], turn, (0.32, 0.64, 0.96)[step])
        tall = mesh.random.uniform(0.12, 0.42)
        mesh.lathe("plaster", spot, [(0.05, 0.0), (0.045, tall), (0.0, tall)], 6, WAX)
        mesh.lathe("ember", spot + UP * tall, [(0.0, 0.0), (0.02, 0.03), (0.0, 0.1)], 5, srgb("FFC45E"))

    for ring_at in (7.6, 9.4):  # benches in two rings, open towards the door
        for degrees in range(0, 360, 40):
            if abs((degrees - DOOR + 180) % 360 - 180) < 38:
                continue

            for board in range(3):
                mesh.block("wood", on(ring_at + (board - 1) * 0.17, degrees, 0.6), (3.0, 0.15, 0.06), mesh.tone(h.PALE_TIMBER), 0.015, [frame(degrees)[1], frame(degrees)[0], -UP])

            for end in (-1.2, 1.2):
                mesh.block("stone", on(ring_at, degrees, 0.35) + frame(degrees)[1] * end, (0.42, 0.24, 0.5), LIME[1], 0.03, frame(degrees))

            mesh.solid([on(ring_at, degrees, 0.0) + frame(degrees)[1] * along + frame(degrees)[0] * across + UP * lift for along in (-1.5, 1.5) for across in (-0.25, 0.25) for lift in (0.0, 0.64)])

    for degrees in (30.0, 90.0, 150.0, 210.0, 330.0):
        top = on(6.0, degrees, 12.6)
        mesh.tube("iron", [top, top - UP * 5.4], 0.03, h.IRON, 4)
        lamps.append(h.lantern(mesh, top - UP * 5.4))

    floor = [on(INNER + 0.3, 15.0 * side, 0.14) for side in range(24)]
    mesh.ground("Stone", [(0, 0, 0.14), *floor], [(0, side + 1, (side + 1) % 24 + 1) for side in range(24)])
    mesh.solid([on(1.6 if lift else 2.9, 45.0 * side, 0.1 + lift) for side in range(8) for lift in (0.0, 5.0)])

    return {"lamps": lamps}


def porch(mesh: Mesh) -> list:
    """The door: a steep gable between two pinnacles, and the passage to the room."""
    front, back, half, tall = -(PROFILE[0][1] + 3.6), -14.5, 4.0, 5.9
    rise = 5.2
    gate = {"at": half, "z": 0.0, "w": 3.6, "h": 3.4, "arch": 1.9, "steps": 12, "kind": "arch"}
    rose = {"at": half, "z": 6.9, "w": 1.6, "h": 0.8, "arch": 0.8, "steps": 10, "kind": "rose"}
    face = Wall(mesh, (-half, front, 0.0), (1, 0, 0), half * 2, [(0.0, tall), (half, tall + rise), (half * 2, tall)], [gate, rose], -0.6)
    face.stones(LIME, 0.5, (0.5, 1.1), 0.05, mortar=JOINT)
    face.surround(face.openings[0], LILAC, 0.42, 0.16)
    face.surround(face.openings[1], LILAC, 0.28, 0.12)
    disc = [face.at(half + 0.8 * math.cos(turn), 7.7 + 0.8 * math.sin(turn), -0.12) for turn in np.linspace(0, math.tau, 15)[:-1]]
    mesh.polygon("spire_glass", disc, (0.0, 0.2, 0.5), [(0.5 + 0.5 * math.cos(turn), 0.5 - 0.5 * math.sin(turn)) for turn in np.linspace(0, math.tau, 15)[:-1]])

    for side in (-1, 1):
        wall = Wall(mesh, (half, front, 0.0) if side > 0 else (-half, back, 0.0), (0, 1, 0) if side > 0 else (0, -1, 0), back - front, tall, [], -0.6)
        wall.stones(LIME, 0.5, (0.5, 1.1), 0.05, mortar=JOINT)
        works.drum(mesh, side * (half + 0.25), front + 0.1, 0.85, -0.6, tall + 1.6, 8, LIME, 0.5)
        works.ring_course(mesh, side * (half + 0.25), front + 0.1, 0.87, tall + 1.4, 0.3, 0.2, 8, LILAC[2])
        h.cone_roof(mesh, (side * (half + 0.25), front + 0.1, tall + 1.6), 1.25, 4.2, SLATE, 8, 0.15)
        mesh.solid([(side * across, y, z) for across in (1.85, half + 1.0) for y in (front - 0.6, -11.8) for z in (-0.5, tall)])
        inside = Wall(mesh, (side * 1.8, -11.6, 0.0) if side > 0 else (side * 1.8, front + 0.1, 0.0), (0, -1, 0) if side > 0 else (0, 1, 0), -11.6 - front - 0.1, 3.4, [], -0.3)
        inside.stones(LILAC, 0.5, (0.5, 1.1), 0.03, mortar=JOINT)

    h.gable_roof(mesh, (0.0, (front + back) * 0.5 + 0.2), (0, 1), back - front, half * 2, tall, rise, SLATE, 0.45, 0.4, 0.0)
    turns = np.linspace(0.0, math.pi, 13 if mesh.detail else 5)
    vault = np.array([[(1.8 * math.cos(turn), y, 3.4 + 1.9 * math.sin(turn)) for turn in turns] for y in np.linspace(front + 0.1, -11.6, 7)])
    mesh.sheet("stone", vault, LIME[1], both=True)
    path = [(x, y, 0.13) for y in (front - 1.2, -11.8) for x in (-2.0, 2.0)]
    mesh.ground("Stone", path, [(0, 1, 3), (0, 3, 2)])

    for row in range(9):
        for column in range(3):
            y = front - 0.6 + row * 1.12
            mesh.block("paving", ((column - 1) * 1.2, y, 0.0), (1.17, 1.09, 0.26), mesh.tone(mesh.random.choice(LIME), 0.07), 0.03)

    return [h.lantern(mesh, (0.0, front + 1.6, 4.9)), h.bracket_lamp(mesh, face, 1.0, 3.6), h.bracket_lamp(mesh, face, half * 2 - 1.0, 3.6)] if mesh.detail else []


def chapel(mesh: Mesh) -> dict:
    """One of the six little chapels at the foot: a drum with a pointed cap, open to the square, a lit stand inside."""
    sides = 8
    arch = {"at": CHAPEL * math.tan(math.pi / sides), "z": 0.0, "w": 1.5, "h": 2.0, "arch": 0.85, "steps": 8, "kind": "arch"}
    slit = {"at": CHAPEL * math.tan(math.pi / sides), "z": 1.7, "w": 0.7, "h": 1.0, "arch": 0.35, "steps": 6}
    faces = works.drum(mesh, 0.0, 0.0, CHAPEL, -0.6, 4.6, sides, LIME, 0.44, {side: [arch if side == 0 else slit] for side in range(sides) if side % 2 == 0}, -math.pi / sides)

    for side, face in enumerate(faces):
        for opening in face.openings:
            face.surround(opening, LILAC, 0.26, 0.1)

            if opening["z"] > 1.0:
                points = [face.at(u, z, -0.1) for u, z in face.outline(opening)]
                mesh.polygon("spire_glass", points if np.cross(points[1] - points[0], points[2] - points[0]) @ face.out > 0 else points[::-1], (0.02, side / 8.0, 0.5), [(0.5, 0.5)] * len(points))

    works.ring_course(mesh, 0.0, 0.0, CHAPEL + 0.02, 4.3, 0.4, 0.3, 16, LIME[2])
    h.cone_roof(mesh, (0, 0, 4.6), CHAPEL + 0.75, 6.4, SLATE, 12, 0.18)
    mesh.lathe("paving", (0, 0, 0), [(CHAPEL + 0.9, -0.3), (CHAPEL + 0.9, 0.1), (0.0, 0.12)], 16, LILAC[2], False)

    for side in range(1, sides):
        degrees = 45.0 * side
        out, along, _up = frame(degrees)
        mesh.solid([out * reach + along * aside + UP * lift for reach in (CHAPEL - 0.5, CHAPEL + 0.1) for aside in (-1.15, 1.15) for lift in (0.0, 4.6)])

    mesh.solid([on(CHAPEL + 0.6, 45.0 * side, 4.6) for side in range(8)] + [on(0.3, 90.0 * side, 10.8) for side in range(4)])

    if not mesh.detail:
        return {}

    mesh.lathe("stone", (-0.9, 0, 0.1), [(0.75, 0.0), (0.75, 0.15), (0.4, 0.3), (0.34, 0.85), (0.6, 1.05), (0.6, 1.15), (0.0, 1.16)], 12, LILAC[0])

    for index in range(9):
        spot = np.array([-0.9, 0, 1.26]) + on(0.42 if index else 0.0, 45.0 * index, 0.0)
        tall = 0.55 if index == 0 else mesh.random.uniform(0.12, 0.34)
        mesh.lathe("plaster", spot, [(0.06, 0.0), (0.055, tall), (0.0, tall)], 7, WAX)
        mesh.lathe("ember", spot + UP * tall, [(0.0, 0.0), (0.025, 0.035), (0.0, 0.12)], 5, srgb("FFC45E"))

    return {"lamps": [(-0.5, 0.0, 2.4)]}


def solids(mesh: Mesh) -> None:
    cuts = (CEILING, 16.0, 20.0, 26.0, 32.0, 39.0, 46.0, 54.0, FLOOR)

    for low, high in zip(cuts, cuts[1:]):
        mesh.solid([on(radius(z), 18.0 * side, z) for side in range(20) for z in (low, high)])

    for side in range(24):
        first, last = 15.0 * side, 15.0 * (side + 1)

        if abs(((first + last) * 0.5 - DOOR + 180.0) % 360.0 - 180.0) < 12.0:
            mesh.solid([on(reach, degrees, z) for degrees in (first, last) for z in (5.8, CEILING) for reach in (inner(z), radius(z))])
            continue

        for low, high in ((-0.5, 5.8), (5.8, CEILING)):
            mesh.solid([on(reach, degrees, z) for degrees in (first, last) for z in (low, high) for reach in (inner(z), radius(z))])


def spire(mesh: Mesh) -> dict:
    body(mesh)
    ribs(mesh)
    gallery(mesh)
    count = windows(mesh)
    lamps = belfry(mesh)
    wick(mesh)
    found = room(mesh)
    lamps += [*found.get("lamps", []), *porch(mesh)]
    solids(mesh)

    if mesh.detail:
        print(f"  {count} windows", flush=True)

    return {"lamps": lamps}


PIECES = {"spire": spire, "chapel": chapel}
