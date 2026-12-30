"""The broken link of the great chain on the hill of Westfold, 64 m over the yard: two arms of rusted iron with the top
torn open, a crack through the right arm where the mill's baskets pass, and the stair the millers hung on its flank.

Axes: x to the right seen from the front, y to the back, z up from the yard. The link leans LEAN to the right; what is
built on it stays level. Numbers are Claude's, the owner chose none."""

import math

import numpy as np

import haven_house as h
import haven_homes as homes
from haven_house import GREENS, IRON, PALE_TIMBER, TIMBER, UP, srgb
from haven_mesh import DIRT, Mesh, noise, smooth_step, unit

INNER, OUTER = 14.0, 23.0
MIDDLE, HALF = (INNER + OUTER) * 0.5, (OUTER - INNER) * 0.5
HIGH = 41.0  # centre of the upper bend
FOOT = -3.0
LEAN = math.radians(4.0)
BREAK = (112.0, 139.0)  # degrees of the bend that are gone
CORNER = 1.9  # rounding of the bar
CRACK = (26.9, 30.5)  # heights along the arm
CRACK_HALF = 1.45
FLIGHTS = 7
RISE = 5.0
OLD_IRON = [srgb(tone) for tone in ("6B6764", "595655", "79726D")]
RUST = [srgb(tone) for tone in ("A8623A", "8C4A30", "C07A45")]
STRAPS = ((-1.0, 12.5), (-1.0, 25.0), (-1.0, 36.0), (1.0, 13.5), (1.0, 23.0))  # arm, height along it
MOSS = srgb("7F9A45")


def leaned(point) -> np.ndarray:
    point = np.asarray(point, dtype=float)
    x, z = point[..., 0], point[..., 2]

    return np.stack([x * math.cos(LEAN) + z * math.sin(LEAN), point[..., 1], z * math.cos(LEAN) - x * math.sin(LEAN)], -1)


BEND = leaned((0.0, 0.0, HIGH))


def flank(z: float, radius: float = OUTER) -> float:
    """x of the right side of the ring at the level z of the world."""
    if z <= BEND[2]:
        along = (z + radius * math.sin(LEAN)) / math.cos(LEAN)

        return float(leaned((radius, 0.0, along))[0])

    return float(BEND[0] + math.sqrt(max(radius ** 2 - (z - BEND[2]) ** 2, 0.0)))


def spine(way: float, detail: bool) -> list:
    """(centre of the bar, outward direction) from the ground up the right arm (way 1) or the left (-1) to the tear."""
    step = 0.8 if detail else 3.6
    marks = {FOOT, HIGH, *CRACK} if way > 0 else {FOOT, HIGH}
    levels = sorted(marks)
    heights = [levels[0]]

    for low, high in zip(levels, levels[1:]):
        count = max(1, round((high - low) / step))
        heights += [low + (high - low) * number / count for number in range(1, count + 1)]

    spots = [(np.array([way * MIDDLE, 0.0, z]), np.array([way, 0.0, 0.0])) for z in heights]
    last = BREAK[0] if way > 0 else 180.0 - BREAK[1]
    count = round(math.radians(last) * MIDDLE / step)

    for number in range(1, count + 1):
        angle = math.radians(last * number / count)
        out = np.array([way * math.cos(angle), 0.0, math.sin(angle)])
        spots.append((out * MIDDLE + UP * HIGH, out))

    return spots


def section(detail: bool) -> list:
    """(out, y) round the bar: a square with rounded corners, with a line on each side of the crack."""
    flat = [-CRACK_HALF, 0.0, CRACK_HALF] if detail else []
    side = HALF - CORNER
    face = [-side, *flat, side] if detail else [-side, side]
    bends = np.linspace(0.0, math.pi / 2, 4 if detail else 3)
    points = [(HALF, y) for y in face]
    points += [(side + CORNER * math.cos(a), side + CORNER * math.sin(a)) for a in bends[1:-1]]
    points += [(out, HALF) for out in np.linspace(side, -side, 7 if detail else 2)]
    points += [(-side - CORNER * math.sin(a), side + CORNER * math.cos(a)) for a in bends[1:-1]]
    points += [(-HALF, y) for y in reversed(face)]
    points += [(-side - CORNER * math.cos(a), -side - CORNER * math.sin(a)) for a in bends[1:-1]]
    points += [(out, -HALF) for out in np.linspace(-side, side, 7 if detail else 2)]
    points += [(side + CORNER * math.sin(a), -side - CORNER * math.cos(a)) for a in bends[1:-1]]

    return points + points[:1]


def arm(mesh: Mesh, way: float) -> np.ndarray:
    """One arm: hammered iron, eaten more toward the tear. Returns the ring of points at the torn end."""
    spots, ring = spine(way, mesh.detail), section(mesh.detail)
    grid = np.array([[center + out * a + np.array([0.0, b * way, 0.0]) for a, b in ring] for center, out in spots])
    rows, columns = grid.shape[:2]
    flat = grid.reshape(-1, 3)
    middle = np.repeat(np.array([center for center, _out in spots]), columns, axis=0)
    away = flat - middle
    away /= np.linalg.norm(away, axis=1, keepdims=True)
    dents = 0.55 * (noise(flat, 0.16, 21) - 0.5) + 0.34 * (noise(flat, 0.45, 22) - 0.5) + 0.12 * (noise(flat, 1.1, 23) - 0.5)
    share = np.repeat(np.arange(rows) / (rows - 1.0), columns)
    eaten = smooth_step(0.9, 1.0, share) * 1.5 * noise(flat, 0.5, 24)
    flat = flat + away * (dents - eaten)[:, None] * (1.0 if mesh.detail else 0.6)
    along = np.repeat(np.array([np.cross(out, (0.0, way, 0.0)) for _center, out in spots]), columns, axis=0)
    flat = flat - along * (smooth_step(0.93, 1.0, share) * 2.6 * noise(flat, 0.6, 25))[:, None]
    flat = np.where((np.abs(np.tile([y for _a, y in ring], rows)) < CRACK_HALF + 0.01)[:, None] & _in_crack(way, spots, columns)[:, None], grid.reshape(-1, 3), flat)
    grid = leaned(flat).reshape(rows, columns, 3)
    _skin(mesh, grid, way, spots, ring)

    return grid[-1]


def _in_crack(way: float, spots: list, columns: int) -> np.ndarray:
    levels = np.array([center[2] for center, _out in spots])

    return np.repeat((way > 0) & (levels >= CRACK[0] - 0.01) & (levels <= CRACK[1] + 0.01), columns)


def _skin(mesh: Mesh, grid: np.ndarray, way: float, spots: list, ring: list) -> None:
    rows, columns = grid.shape[:2]
    points = grid.reshape(-1, 3)
    normals = np.cross(np.gradient(grid, axis=1), np.gradient(grid, axis=0)).reshape(-1, 3)
    normals[::columns] = normals[columns - 1::columns] = normals[::columns] + normals[columns - 1::columns]
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-9)
    middle = leaned(np.repeat(np.array([center for center, _out in spots]), columns, axis=0))
    flip = np.sign(np.sum(normals * (points - middle), axis=1).mean())
    normals *= flip
    triangles = []

    for row in range(rows - 1):
        in_crack = mesh.detail and way > 0 and CRACK[0] - 0.01 <= spots[row][0][2] and spots[row + 1][0][2] <= CRACK[1] + 0.01 and spots[row + 1][1][2] == 0.0

        for column in range(columns - 1):
            is_open = in_crack and max(abs(ring[column][1]), abs(ring[column + 1][1])) <= CRACK_HALF + 0.01 and abs(ring[column][0]) == HALF
            first = row * columns + column

            if not is_open:
                triangles += [[first, first + columns + 1, first + 1], [first, first + columns, first + columns + 1]]

    triangles = np.array(triangles)
    sample = triangles[len(triangles) // 2]
    turned = np.cross(points[sample[1]] - points[sample[0]], points[sample[2]] - points[sample[0]]) @ normals[sample[0]]
    mesh.add("link", points, normals, triangles if turned > 0 else triangles[:, ::-1], weathered(points, normals))


def weathered(points: np.ndarray, normals: np.ndarray) -> np.ndarray:
    """Old iron: rust in runs down the sides, bare metal between, moss where rain rests."""
    base = np.array(OLD_IRON)[(noise(points, 0.2, 31) * 2.99).astype(int)]
    rust = np.array(RUST)[(noise(points, 0.7, 32) * 2.99).astype(int)]
    runs = noise(points * np.array([1.0, 1.0, 0.09]), 0.9, 33) * 0.6 + noise(points, 0.13, 34) * 0.4
    colors = base + (rust - base) * smooth_step(0.4, 0.62, runs)[:, None]
    wet = smooth_step(0.35, 0.8, normals[:, 2]) * smooth_step(0.3, 0.6, noise(points, 0.35, 35))
    low = smooth_step(5.0, 0.0, points[:, 2]) * smooth_step(0.35, 0.65, noise(points, 0.5, 36))
    colors = colors + (MOSS - colors) * np.clip(wet * 0.85 + low * 0.7, 0.0, 0.9)[:, None]

    return colors * (0.85 + 0.3 * noise(points, 1.3, 37))[:, None]


def tear(mesh: Mesh, ring: np.ndarray) -> None:
    """The torn end: splinters of bright iron standing out of a dark heart."""
    middle = ring.mean(axis=0)
    out = unit(np.cross(ring[0] - middle, ring[len(ring) // 4] - middle))
    grid = np.array([middle + (ring - middle) * share for share in (1.0, 0.62, 0.3, 0.04)])
    flat = grid.reshape(-1, 3)
    away = unit(middle - BEND) if abs(out @ UP) > 2 else out
    side = np.array([-BEND[0], 0.0, 0.0])
    away = away if away @ side > 0 or middle[0] > BEND[0] else -away
    deep = np.repeat([0.0, 0.5, 0.9, 1.1], len(ring)) * (noise(flat, 0.8, 41) - 0.3) * 2.0
    grid = (flat + away * deep[:, None]).reshape(grid.shape)
    mesh.sheet("link", grid, srgb("8C5A44"), both=True)


def crack(mesh: Mesh) -> None:
    """The passage through the right arm: rough walls, a glow of rust, planks on the floor."""
    low, high = CRACK
    corners = [(-CRACK_HALF, low), (CRACK_HALF, low), (CRACK_HALF, high), (-CRACK_HALF, high)]

    for (y0, z0), (y1, z1) in zip(corners, corners[1:] + corners[:1]):
        steps = np.linspace(INNER, OUTER, 13)
        grid = np.array([[leaned((x, y0 + (y1 - y0) * share, z0 + (z1 - z0) * share)) for share in np.linspace(0, 1, 6)] for x in steps])
        rough = (noise(grid.reshape(-1, 3), 0.9, 51) - 0.5).reshape(grid.shape[:2]) * 0.5
        rough[[0, -1]] = rough[:, [0, -1]] = 0.0
        out = unit(np.cross((1.0, 0.0, 0.0), (0.0, y1 - y0, z1 - z0)))
        grid = grid + out * rough[..., None] * (0.25 if z0 == z1 == low else 1.0)
        mesh.sheet("link", grid, srgb("8A5238"), both=True)

    start, end = leaned((INNER, 0.0, low)), leaned((OUTER, 0.0, low))
    way = unit(end - start)

    level = float(start[2])
    mesh.block("wood", (start[0] - 0.25, 0.0, level + 0.02), (0.9, 2.7, 0.08), mesh.tone(PALE_TIMBER), 0.015)
    mesh.solid_box((start[0] - 0.68, -1.35, level - 0.3), (start[0] + 0.4, 1.35, level + 0.06))

    for number in range(18):
        middle = start + (end - start) * (number + 0.5) / 18 + UP * 0.05
        mesh.block("wood", middle, (2.1 + mesh.random.uniform(-0.3, 0.2), 0.44, 0.07), mesh.tone(PALE_TIMBER, 0.15), 0.012, [(0, 1, 0), way, np.cross((0, 1, 0), way)])


def solids(mesh: Mesh) -> None:
    """Convex pieces: the arms by height, the bend by slices, the crack left open."""
    trim = HALF - 0.12

    def box(way: float, low: float, high: float, side: tuple) -> None:
        mesh.solid([leaned((way * (MIDDLE + a * trim), y, z)) for a in (-1, 1) for y in side for z in (low, high)])

    box(-1.0, FOOT, HIGH, (-trim, trim))
    box(1.0, FOOT, CRACK[0], (-trim, trim))
    box(1.0, CRACK[1], HIGH, (-trim, trim))
    box(1.0, *CRACK, (-trim, -CRACK_HALF))
    box(1.0, *CRACK, (CRACK_HALF, trim))

    for start, end in ((0.0, BREAK[0]), (BREAK[1], 180.0)):
        count = round((end - start) / 8.0)
        edges = np.radians(np.linspace(start, end, count + 1))

        for first, second in zip(edges, edges[1:]):
            points = [(math.cos(a) * (MIDDLE + r), y, HIGH + math.sin(a) * (MIDDLE + r)) for a in (first, second) for r, wide in ((-trim, trim), (trim, trim - 1.5), (trim - 1.4, trim)) for y in (-wide, wide)]
            mesh.solid(leaned(np.array(points)))


def strap(mesh: Mesh, way: float, level: float) -> None:
    """A band of new iron the smith of Westfold riveted round the arm so the crack would not run."""
    ring = section(mesh.detail)
    around = lambda grown, rise: [leaned((way * (MIDDLE + a * (1.0 + grown / HALF)), b * way * (1.0 + grown / HALF), level + rise)) for a, b in ring]  # noqa: E731
    mesh.sheet("link", np.array([around(-0.2, -0.04), around(0.42, 0.0), around(0.46, 0.08), around(0.46, 1.02), around(0.42, 1.1), around(-0.2, 1.14)]), srgb("4D4844"), both=True)

    if not mesh.detail:
        return

    edge = np.array(around(0.46, 0.0))
    lengths = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(edge, axis=0), axis=1))])

    for at in np.arange(0.5, lengths[-1], 1.05):
        spot = np.array([np.interp(at, lengths, edge[:, axis]) for axis in range(3)])
        middle = leaned((way * MIDDLE, 0.0, level))
        out = unit((spot - middle) * np.array([1.0, 1.0, 0.0]))

        for rise in (0.26, 0.84):
            mesh.block("link", spot + UP * rise, (0.2, 0.2, 0.2), mesh.tone(srgb("5C5A62"), 0.1), 0.06, [np.cross(UP, out), out, UP])


def link(mesh: Mesh) -> dict:
    tear(mesh, arm(mesh, 1.0))
    tear(mesh, arm(mesh, -1.0))

    for way, level in STRAPS:
        strap(mesh, way, level)

    if mesh.detail:
        crack(mesh)
        _growth(mesh)

    solids(mesh)

    return {"lamps": []}


def _growth(mesh: Mesh) -> None:
    """Ivy up the feet, grass and hanging vines on the bend."""
    for way in (-1.0, 1.0):
        for _ in range(420):
            z = 12.0 * mesh.random.random() ** 1.8
            face = mesh.random.choice([(-1.0, 0), (1.0, 0), (0, -1.0), (0, 1.0)])
            y = face[1] * HALF if face[1] else mesh.random.uniform(-HALF, HALF)
            x = way * MIDDLE + (face[0] * HALF if face[0] else mesh.random.uniform(-HALF, HALF))
            mesh.leaves(leaned((x, y, z)), (0.46, 0.46, 0.5), 9, GREENS, 0.4, -0.4)

    for angle in np.linspace(20.0, 108.0, 46):
        turn = math.radians(angle + mesh.random.uniform(-1.0, 1.0))
        y = mesh.random.uniform(-HALF, HALF)
        spot = leaned((math.cos(turn) * OUTER, y, HIGH + math.sin(turn) * OUTER))
        mesh.leaves(spot, (0.5, 0.5, 0.2), 12, GREENS, 0.34, 0.8)

        if angle > 50.0 and mesh.random.random() < 0.6:
            top = leaned((math.cos(turn) * (INNER + 0.3), math.copysign(HALF - 0.3, y), HIGH + math.sin(turn) * (INNER + 0.3)))

            for drop in np.arange(0.0, mesh.random.uniform(2.0, 6.5), 0.32):
                mesh.leaves(top - UP * drop, (0.16, 0.16, 0.2), 4, GREENS, 0.26, -0.8)


# ---------- the millers' way up ----------

def stair(mesh: Mesh) -> dict:
    """From the crack's outer mouth, seven flights in two lanes up the flank, then boards and a rope over the bend."""
    mouth = leaned((OUTER, 0.0, CRACK[0]))
    lamps = []
    lanes = (0.95, 2.45)
    reach = 3.5
    level = float(mouth[2])
    # out of the crack and round the first flight, not under it
    round_it = lanes[0] + 1.5
    path = [leaned((INNER - 0.1, 0.0, CRACK[0])), mouth + np.array([round_it, 0.0, 0.0]), mouth + np.array([round_it, -reach - 0.8, 0.0])]
    _deck(mesh, (mouth[0] - 0.2, mouth[0] + 3.3), (-reach - 1.7, reach + 0.2), level, {"east", "north"})

    for number in range(FLIGHTS):
        lane = lanes[number % 2]
        low, high = level + RISE * number, level + RISE * (number + 1)
        side = -1.0 if number % 2 == 0 else 1.0
        start = np.array([flank(low) + lane, side * reach, low])
        end = np.array([flank(high) + lane, -side * reach, high])
        way = unit((end[0] - start[0], end[1] - start[1], 0.0))
        path += [start - way * 0.8, start, end, end + way * 0.8]
        homes._flight(mesh, start, end, way, np.array([1.0, 0.0, 0.0]), 1.3)
        x = flank(high)
        north = -side > 0
        rows = (reach, reach + 1.7) if north else (-reach - 1.7, -reach)
        rails = {"east", "north" if north else "south"}
        _deck(mesh, (x - 0.5, x + 3.3), rows, high, rails)

        if number % 2 == 0:
            lamps.append(h.lantern(mesh, np.array([x + 3.1, (rows[0] + rows[1]) * 0.5, high + 1.9])))
            mesh.beam((x + 3.2, (rows[0] + rows[1]) * 0.5, high), (x + 3.2, (rows[0] + rows[1]) * 0.5, high + 2.0), 0.12, 0.12, TIMBER)

    lamps.append(_summit(mesh, level + RISE * FLIGHTS))
    crown = bend_spot(90.0, 0.0, 0.22)
    bends = np.arange(math.degrees(math.asin((level + RISE * FLIGHTS - BEND[2]) / OUTER)) + 1.0, 86.0, 4.0)
    path += [bend_spot(angle, 2.6, 0.1) for angle in bends]
    onto = crown + np.array([1.4, 0.55, 0.0])
    toe = bend_spot(bends[-1], 2.6, 0.0)
    # its toe is sunk in the iron, which falls away to both sides: a corner standing proud stopped the foot
    _ramp(mesh, toe - unit(onto - toe) * 0.9 - UP * 0.15, onto)
    path += [onto, crown + np.array([1.0, -0.4, 0.0]), crown + np.array([0.0, -2.6, 0.0]), crown + np.array([0.0, -9.0, 0.1])]

    return {"lamps": lamps, "way": path}


def _deck(mesh: Mesh, xs: tuple, ys: tuple, z: float, rails: set) -> None:
    """Planks on beams driven into the iron, railed on the open sides."""
    wide, deep = xs[1] - xs[0], ys[1] - ys[0]
    count = max(2, round(deep / 0.28)) if mesh.detail else 1
    middle = np.array([(xs[0] + xs[1]) * 0.5, (ys[0] + ys[1]) * 0.5, z])

    for number in range(count):
        mesh.block("wood", (middle[0], ys[0] + deep * (number + 0.5) / count, z - 0.035), (wide, deep / count - 0.012, 0.07), mesh.tone(PALE_TIMBER, 0.13), 0.012)

    for y in (ys[0] + 0.2, ys[1] - 0.2):
        mesh.beam((xs[0] - 1.2, y, z - 0.2), (xs[1], y, z - 0.2), 0.2, 0.24, mesh.tone(TIMBER))
        mesh.beam((xs[0] - 0.6, y, z - 2.6), (xs[1] - 0.5, y, z - 0.3), 0.18, 0.2, mesh.tone(TIMBER))

    ring = [(xs[0], ys[0], z), (xs[1], ys[0], z), (xs[1], ys[1], z), (xs[0], ys[1], z)]
    mesh.ground("WoodFloor", np.array(ring), [[0, 1, 2], [0, 2, 3]])
    sides = {"south": (ring[0], ring[1]), "east": (ring[1], ring[2]), "north": (ring[2], ring[3]), "west": (ring[3], ring[0])}

    for side in sorted(rails):
        rail(mesh, *sides[side])


def rail(mesh: Mesh, start, end, tall: float = 1.05) -> None:
    start, end = np.asarray(start, dtype=float), np.asarray(end, dtype=float)
    way = unit(end - start)
    across = np.cross(way, UP)
    count = max(1, round(np.linalg.norm(end - start) / 1.3))

    for number in range(count + 1):
        foot = start + (end - start) * number / count
        mesh.beam(foot - UP * 0.1, foot + UP * tall, 0.09, 0.09, mesh.tone(TIMBER), way, bevel=0.015)

    for lift, size in ((tall, 0.1), (tall * 0.55, 0.06)):
        mesh.beam(start + UP * lift, end + UP * lift, size, size, mesh.tone(PALE_TIMBER), bevel=0.015)

    mesh.solid([spot + across * thick + UP * lift for spot in (start, end) for thick in (-0.05, 0.05) for lift in (0.0, tall)])


def bend_spot(angle: float, y: float = 0.0, lift: float = 0.0) -> np.ndarray:
    """A point on the outside of the bend, angle in degrees from the right."""
    turn = math.radians(angle)

    return leaned((math.cos(turn) * (OUTER + lift), y, HIGH + math.sin(turn) * (OUTER + lift)))


def _ramp(mesh: Mesh, low, high, wide: float = 1.3) -> None:
    """Boards with cleats from the iron up to the lookout, whose floor stands higher than a foot steps."""
    way = unit(high - low)
    across = unit(np.cross(UP, way))
    top = np.cross(way, across)
    length = float(np.linalg.norm(high - low))
    side = across * wide * 0.5
    mesh.ground("WoodFloor", np.array([low - side, low + side, high + side, high - side]), [[0, 1, 2], [0, 2, 3]])

    for board in range(4):
        middle = (low + high) * 0.5 + across * wide * ((board + 0.5) / 4 - 0.5) - top * 0.04
        mesh.block("wood", middle, (length, wide / 4 - 0.014, 0.08), mesh.tone(PALE_TIMBER, 0.13), 0.012, [way, across, top])

    for share in np.linspace(0.12, 0.9, 6):
        mesh.block("wood", low + (high - low) * share + top * 0.015, (0.06, wide * 0.94, 0.03), mesh.tone(TIMBER), 0.008, [way, across, top])


def _summit(mesh: Mesh, level: float) -> np.ndarray:
    """Cleats up the last of the slope, a rope line, the lookout on the crown and the long plank over the yard."""
    first = math.degrees(math.asin((level - BEND[2]) / OUTER)) - math.degrees(LEAN) * 0.0

    for angle in np.arange(first, 86.0, 1.35):
        spot, ahead = bend_spot(angle, 2.6, 0.02), bend_spot(angle + 1.0, 2.6, 0.02)
        way = unit(ahead - spot)
        mesh.block("wood", spot, (1.9, 0.16, 0.14), mesh.tone(PALE_TIMBER, 0.15), 0.02, [(0, 1, 0), way, np.cross((0, 1, 0), way)])

    posts = [bend_spot(angle, 3.75, -0.1) for angle in np.linspace(first, 88.0, 6)]

    for post in posts:
        mesh.beam(post, post + UP * 1.1, 0.11, 0.11, mesh.tone(TIMBER), bevel=0.02)

    for start, end in zip(posts, posts[1:]):
        mesh.tube("cloth", [start + (end - start) * share + UP * (1.0 - 0.22 * math.sin(math.pi * share)) for share in np.linspace(0, 1, 7)], 0.03, srgb("B79A62"), 5)

    crown = bend_spot(90.0)
    floor = float(crown[2]) + 0.22
    x = float(crown[0])
    _deck(mesh, (x - 2.2, x + 2.2), (-3.6, 0.6), floor, {"west"})
    mesh.solid_box((x - 2.2, -3.6, floor - 1.0), (x + 2.2, 0.6, floor - 0.02))
    # the plank the millers' children jump from, into the rick below
    mesh.beam((x, -3.4, floor + 0.02), (x, -9.4, floor + 0.12), 0.62, 0.12, mesh.tone(PALE_TIMBER), bevel=0.03)
    mesh.beam((x, -3.9, floor - 1.9), (x, -7.4, floor - 0.02), 0.16, 0.18, mesh.tone(TIMBER))
    mesh.ground("WoodFloor", np.array([(x - 0.32, -3.5, floor + 0.08), (x + 0.32, -3.5, floor + 0.08), (x + 0.32, -9.4, floor + 0.18), (x - 0.32, -9.4, floor + 0.18)]), [[0, 1, 2], [0, 2, 3]])

    for start, end in (((x - 2.2, -3.6, floor), (x - 0.45, -3.6, floor)), ((x + 0.45, -3.6, floor), (x + 2.2, -3.6, floor))):
        rail(mesh, start, end)

    pole = np.array([x - 1.9, 0.3, floor])
    mesh.beam(pole, pole + UP * 7.5, 0.14, 0.14, mesh.tone(TIMBER), bevel=0.03)

    for number, tone in enumerate(("C8402F", "E9B43C")):
        top = pole + UP * (7.3 - number * 1.5)
        grid = np.array([[top + np.array([-(0.1 + 4.2 * u) * (1.0 if v else 1.0), 0.35 * math.sin(u * 6.0 + number), -1.25 * v * (1.0 - 0.72 * u) - 0.5 * u]) for u in np.linspace(0, 1, 12)] for v in np.linspace(0, 1, 4)])
        mesh.sheet("cloth", grid, srgb(tone), both=True)

    mesh.beam((x + 1.8, -3.3, floor), (x + 1.8, -3.3, floor + 1.25), 0.1, 0.1, IRON * 1.6, key="iron")
    mesh.tube("iron", [(x + 1.8, -3.0, floor + 1.3), (x + 1.8, -3.9, floor + 1.38)], 0.09, srgb("B08A3C"), 8)

    return h.lantern(mesh, pole + np.array([0.0, -0.5, 2.6]))


# ---------- the piece that fell ----------

def shard(mesh: Mesh) -> dict:
    """What the break left in the wheat: the missing slice of the bend on its side, sunk at one end, gnawed all over."""
    half_turn = math.radians(BREAK[1] - BREAK[0]) * 1.05  # with what the fall tore off with it
    ring = section(mesh.detail)
    tilt = math.radians(8.0)
    rows, middles = [], []

    for angle in np.linspace(-half_turn, half_turn, 27 if mesh.detail else 6):
        out, row = np.array([math.sin(angle), math.cos(angle), 0.0]), []
        middle = out * MIDDLE - np.array([0.0, MIDDLE, 0.0])

        for a, b in ring:
            point = middle + out * a + UP * b
            row.append((point[0] * math.cos(tilt) + point[2] * math.sin(tilt), point[1], point[2] * math.cos(tilt) - point[0] * math.sin(tilt) + 1.0))

        rows.append(row)
        middles.append(np.mean(row, axis=0))

    grid = np.array(rows)
    flat = grid.reshape(-1, 3)
    away = flat - np.repeat(np.array(middles), len(ring), axis=0)
    away /= np.maximum(np.linalg.norm(away, axis=1, keepdims=True), 1e-9)
    bites = np.maximum(0.0, noise(flat, 0.7, 61) - 0.52) * 3.4 + 0.5 * (noise(flat, 0.3, 62) - 0.5)
    grid = (flat - away * bites[:, None]).reshape(grid.shape)
    normals = np.cross(np.gradient(grid, axis=1), np.gradient(grid, axis=0))
    normals /= np.maximum(np.linalg.norm(normals, axis=2, keepdims=True), 1e-9)
    normals *= np.sign(np.sum(normals.reshape(-1, 3) * away, axis=1).mean())
    mesh.sheet("link", grid, weathered(grid.reshape(-1, 3), normals.reshape(-1, 3)), both=True)

    for end, way in ((0, -1.0), (-1, 1.0)):
        middle = grid[end].mean(axis=0)
        face = np.array([middle + (grid[end] - middle) * share for share in (1.0, 0.7, 0.4, 0.05)])
        deep = np.repeat([0.0, 0.5, 0.8, 0.9], len(ring)) * (noise(face.reshape(-1, 3), 0.9, 63) - 0.35) * 2.2
        face = (face.reshape(-1, 3) + np.array([way, 0.0, 0.0]) * deep[:, None]).reshape(face.shape)
        mesh.sheet("link", face, srgb("8C5A44"), both=True)

    for first, second in zip(rows[::2], rows[2::2]):
        mesh.solid(np.array([*first, *second]) * np.array([1.0, 0.98, 0.98]))

    for _ in range(90 if mesh.detail else 0):  # iron dust and crumbs at its foot, ivy on its back
        angle = mesh.random.uniform(0, math.tau)
        spot = np.array([math.cos(angle) * mesh.random.uniform(8.5, 12.0), math.sin(angle) * mesh.random.uniform(5.5, 8.5) - 1.6, -0.12])
        size = mesh.random.uniform(0.1, 0.42)
        mesh.block("link", spot, (size * 1.4, size, size * 0.8), mesh.tone(RUST[mesh.random.randrange(3)], 0.2), size * 0.2, [(math.cos(angle), math.sin(angle), 0.2), (-math.sin(angle), math.cos(angle), 0.0), UP])

    for _ in range(110):
        row, column = mesh.random.randrange(len(grid)), mesh.random.randrange(len(ring))

        if normals[row, column, 2] > 0.4:
            mesh.leaves(grid[row, column], (0.4, 0.4, 0.14), 8, GREENS, 0.26, 0.5)

    return {}
