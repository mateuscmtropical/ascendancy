"""What the noble halls of the living armours' keep have in common (build_dungeon_kit_oaths.py, _stars.py, _court.py,
_graves.py, _welcome.py): cloth with the arms of the fourteen, painted shields, polished floors inlaid with brass, pointed
arches of gilt wood. The drawings are in one sheet (arms_sheet.py), so none of these costs a texture of its own.

Everything here hangs on +Y and is seen from -Y, a floor is z = 0 and seen from above; measures in metres.
"""

import math

import numpy as np

import arms_sheet
from build_dungeon_kit_hearth import spun
from build_dungeon_kit_sworn import arch_way, moulded
from dungeon_bones import tube, turned, vec
from dungeon_masonry import UV_SIZES, Piece
from gallery_frames import glow, grain, grid, lay_on, leaves

UV_SIZES |= {"vault": 2.0, "marble": 1.3, "pavement": 1.3, "gilt": 1.0, "arms": None, "arms_worn": None, "arms_cloth": None, "candle_glow": 1.0, "night_vault": None, "court_vault": None, "glaze": 1.0, "bronze": 1.0, "mahogany": UV_SIZES["wood"]}

IVORY, SLATE = vec(0.385, 0.365, 0.335), vec(0.088, 0.098, 0.125)
CRIMSON, NIGHT, JET = vec(0.235, 0.036, 0.036), vec(0.030, 0.050, 0.145), vec(0.034, 0.033, 0.038)
SHIELD = ((0.0, 1.0), (0.12, 1.0), (0.28, 0.985), (0.44, 0.93), (0.58, 0.84), (0.72, 0.69), (0.84, 0.50), (0.94, 0.25), (1.0, 0.03))  # (down, half width)


# ---------- cloth ----------


def banner(piece: Piece, name, place: tuple, wide: float, tall: float, turn: np.ndarray = None, tail: float = 0.16, rise: float = 0.0, folds: float = 0.045, light: float = 0.0, seed: float = 0.0, torn=None) -> None:
    """Cloth hanging by its head, whose middle is at `place`, seen from -Y until it is turned. name: a drawing, or several
    one under the other, each with its share of the length; tail: how deep its two points are cut; rise: how much higher
    its right corner is, on a pole that goes up; torn(across): what share of it is left there, for one that somebody
    pulled down."""
    parts = [(name, 1.0)] if isinstance(name, str) else list(name)
    turn, head = (np.eye(3) if turn is None else turn), 0.0
    columns = 13

    for index, (drawing, share) in enumerate(parts):
        rows, last = max(4, round(15 * share)) + (len(parts) == 1), index == len(parts) - 1
        down, across = np.meshgrid(np.linspace(0.0, 1.0, rows), np.linspace(0.0, 1.0, columns), indexing="ij")
        left = np.ones_like(across) if torn is None else torn(across)
        cut = 1.0 - tail * (1.0 - np.abs(across * 2.0 - 1.0))
        end = np.clip((np.minimum(cut, left) - head) / share, 0.0, 1.0)
        own = down * end
        reach = head + own * share
        x = (across - 0.5) * wide * (1.0 - 0.035 * np.sin(np.pi * reach))
        wave = np.sin(across * 17.0 + seed) * 0.65 + np.sin(across * 29.0 + seed * 2.3 + reach * 2.0) * 0.35
        y = -wave * folds * (0.35 + 0.65 * reach)
        points = np.stack([x, y, -reach * tall + (across - 0.5) * rise], -1).reshape(-1, 3)
        shade = 0.92 + 0.16 * np.cos(across * 17.0 + seed)
        hues = np.stack([reach**1.4, shade, np.full_like(across, light)], -1).reshape(-1, 3)
        spots = np.array([arms_sheet.uv(drawing, a, 1.0 - b) for a, b in zip(across.reshape(-1), own.reshape(-1))])
        flat = (end > 0.002).reshape(rows, columns)
        faces = [face[::-1] for face in grid(rows, columns) if any(flat.reshape(-1)[corner] for corner in face)]
        if faces:
            lay_on(piece, "arms_cloth", points @ turn.T + vec(*place), faces, hues, spots, True)
        head += share


def rod(piece: Piece, start, end, thick: float = 0.035, slot: str = "gilt") -> None:
    """A round pole with a knob at its end."""
    start, end = vec(*start), vec(*end)
    path = np.linspace(start, end, 4)
    points, faces, _ = tube(path, np.full(4, thick), 8)
    lay_on(piece, slot, points, faces, np.full(len(points), 0.85), None, True)
    for at in (start, end):
        ball(piece, slot, at, thick * 2.1)


def ball(piece: Piece, slot: str, at, radius: float, hue=1.0, sides: int = 12) -> None:
    turns = np.linspace(-math.pi / 2.0, math.pi / 2.0, max(5, sides // 2 + 1))
    points, faces, _ = spun([(max(radius * math.cos(one), 0.0005), radius * math.sin(one)) for one in turns], sides)
    hues = np.full(len(points), hue) if np.isscalar(hue) else np.tile(hue, (len(points), 1))
    lay_on(piece, slot, points + vec(*at), faces, hues, None, True)


# ---------- painted wood ----------


def panel(piece: Piece, name: str, middle: tuple, wide: float, tall: float, light: float = 0.6, part: tuple = (0.0, 0.0, 1.0, 1.0), turn: np.ndarray = None, lit=None) -> None:
    """A flat drawing of the sheet. part: what of it, left, foot, right, head; lit(x, z): how much light falls there."""
    rows, columns = 5, 5
    up, across = (one.reshape(-1) for one in np.meshgrid(np.linspace(0.0, 1.0, rows), np.linspace(0.0, 1.0, columns), indexing="ij"))
    points = np.stack([(across - 0.5) * wide, np.zeros(len(up)), (up - 0.5) * tall], 1)
    hues = np.tile((light, 0.0, 0.0), (len(points), 1)) if lit is None else np.stack([lit(points[:, 0], points[:, 2]), up * 0, up * 0], 1)
    spots = np.array([arms_sheet.uv(name, part[0] + (part[2] - part[0]) * a, part[1] + (part[3] - part[1]) * b) for a, b in zip(across, up)])
    lay_on(piece, "arms", points @ (np.eye(3) if turn is None else turn).T + vec(*middle), grid(rows, columns), hues, spots)


def roundel(piece: Piece, name: str, middle: tuple, radius: float, light: float = 0.6, turn: np.ndarray = None, rim: float = 0.07) -> None:
    """A round drawing of the sheet in a ring of gilt."""
    sides = 40
    turn = np.eye(3) if turn is None else turn
    angles = math.tau * np.arange(sides) / sides
    ring = np.stack([np.cos(angles), np.zeros(sides), np.sin(angles)], 1)
    points = np.concatenate([[(0.0, 0.0, 0.0)], ring * radius])
    spots = np.array([arms_sheet.uv(name, 0.5 + 0.495 * x / radius, 0.5 + 0.495 * z / radius) for x, _, z in points])
    faces = [(0, 1 + i, 1 + (i + 1) % sides) for i in range(sides)]
    lay_on(piece, "arms", points @ turn.T + vec(*middle), faces, np.tile((light, 0.0, 0.0), (len(points), 1)), spots)
    profile = ((0.0, 0.02), (0.0, -0.3), (0.35, -0.62), (0.75, -0.42), (1.0, -0.1), (1.0, 0.1))
    rows = np.concatenate([ring * (radius + out * rim) + (0.0, off * rim, 0.0) for out, off in profile])
    faces = [(r * sides + i, r * sides + (i + 1) % sides, (r + 1) * sides + (i + 1) % sides, (r + 1) * sides + i) for r in range(len(profile) - 1) for i in range(sides)]
    hues = np.repeat([0.4, 0.8, 1.05, 0.9, 0.6, 0.4], sides)
    lay_on(piece, "gilt", rows @ turn.T + vec(*middle), faces, hues, None, True)


def shield(piece: Piece, name: str, middle: tuple, size: float, turn: np.ndarray = None, light: float = 0.6, scored: bool = False, slot: str = "arms") -> None:
    """A knight's painted shield, bellied, with a rim of gilt; the upper two thirds of his banner are on it. scored: three
    strokes of a blade across it."""
    turn, middle = (np.eye(3) if turn is None else turn), vec(*middle)
    across = np.linspace(-1.0, 1.0, 9)
    points, spots, hues = [], [], []
    for down, half in SHIELD:
        for x in across:
            points.append((x * half * 0.43, -0.10 * (1.0 - 0.75 * (x * half) ** 2), 0.5 - down))
            spots.append(arms_sheet.uv(name, 0.5 + 0.47 * x * half, 0.97 - 0.66 * down))
            hues.append((light, 0.0, 0.0))
    faces = [face[::-1] for face in grid(len(SHIELD), 9)]
    lay_on(piece, slot, np.array(points) * size @ turn.T + middle, faces, np.array(hues), np.array(spots), True)
    edge = [points[i * 9 + 8] for i in range(len(SHIELD))] + [points[i * 9] for i in range(len(SHIELD) - 1, -1, -1)]
    edge = np.array(edge + [edge[0]]) * size + (0.0, 0.005, 0.0)
    rim, faces, _ = tube(edge, np.full(len(edge), 0.022 * size + 0.006), 6, (0, 1, 0))
    lay_on(piece, "gilt", rim @ turn.T + middle, faces, np.full(len(rim), 0.95), None, True)

    if scored:
        for x, lean in ((-0.16, 24.0), (0.0, 30.0), (0.15, 21.0)):
            way = turned(0.0, lean)
            cut = np.array([(0.0, -0.118, 0.34), (0.022, -0.110, 0.0), (0.0, -0.110, -0.36), (-0.022, -0.110, 0.0)]) @ way.T + (x, 0.0, 0.0)
            lay_on(piece, "dark", cut * size @ turn.T + middle, [(0, 3, 2, 1)], np.full(4, 1.0))


def pointed(piece: Piece, middle: tuple, half: float, foot: float, top: float, thick: float = 0.022, slot: str = "gilt", hue: float = 0.95) -> None:
    """A pointed arch on two shafts, its feet at foot and its point at top."""
    path = arch_way(half, top, foot, 7)
    points, faces, _ = tube(path, np.full(len(path), thick), 6, (0, 1, 0))
    lay_on(piece, slot, points + vec(middle[0], middle[1], 0.0), faces, np.full(len(points), hue), None, True)


def pinnacle(piece: Piece, at, tall: float, wide: float = 0.055, slot: str = "gilt") -> None:
    """A little spire with leaves down its edges and a bud on its point."""
    points, faces, _ = spun([(wide, 0.0), (wide * 1.35, 0.02), (wide * 1.35, 0.05), (wide, 0.07), (wide * 0.95, tall * 0.34), (wide * 1.5, tall * 0.37), (wide * 1.1, tall * 0.41), (wide * 0.25, tall * 0.90), (wide * 0.62, tall * 0.93), (wide * 0.55, tall * 0.97), (0.001, tall)], 8)
    lay_on(piece, slot, points + vec(*at), faces, np.clip(0.62 + 0.4 * points[:, 2] / tall, 0.0, 1.0), None, False)


def crest(piece: Piece, at, size: float, count: int = 5, spread: float = 150.0) -> None:
    points, faces, hues = leaves(count, spread, size, size * 0.24, size * 0.22)
    lay_on(piece, "gilt", points + vec(*at), faces, hues, None, True)


def timber(piece: Piece, low: tuple, high: tuple, slot: str = "mahogany", shade: float = 1.0, edge: float = 0.012, seed: float = 0.0) -> None:
    piece.span(slot, low, high, edge, shade)


def shine(piece: Piece, middle: tuple, wide: float, tall: float, flames: tuple, far: float = 1.0, turn: np.ndarray = None) -> None:
    """The light of candles on what is behind them."""
    points, faces, hues = glow(wide, tall, list(flames), far)
    lay_on(piece, "candle_glow", points @ (np.eye(3) if turn is None else turn).T + vec(*middle), faces, hues, None, True)


def wooden(piece: Piece, profile: list, at, sides: int = 12, slot: str = "mahogany", hue: float = 0.95) -> None:
    """Something of wood turned on a lathe."""
    points, faces, _ = spun(profile, sides)
    lay_on(piece, slot, points + vec(*at), faces, np.full(len(points), hue), grain(points, 0.3) if slot == "mahogany" else None, True)


# ---------- floors ----------


def paver(piece: Piece, outline, hue, slot: str = "pavement", top: float = 0.0, deep: float = 0.014, edge: float = 0.014) -> None:
    """One stone of a floor, its edge taken off. outline: its corners in (x, y), as seen from above, to the left."""
    ring = np.array(outline, float)
    area = np.sum(ring[:, 0] * np.roll(ring[:, 1], -1) - np.roll(ring[:, 0], -1) * ring[:, 1])
    ring = ring if area > 0 else ring[::-1]
    middle = ring.mean(0)
    far = np.abs(ring - middle).max()
    inner = middle + (ring - middle) * (1.0 - edge / max(far, edge * 2.0))
    count = len(ring)
    points = np.array([(x, y, top - deep) for x, y in ring] + [(x, y, top) for x, y in inner])
    faces = [tuple(range(count, count * 2))] + [(i, (i + 1) % count, (i + 1) % count + count, i + count) for i in range(count)]
    hue = np.full(3, hue) if np.isscalar(hue) else hue
    lay_on(piece, slot, points, faces, np.concatenate([np.tile(hue * 0.45, (count, 1)), np.tile(hue, (count, 1))]))


def clipped(outline: list, half: float = 2.0) -> list:
    """What of a stone is in a tile 2 * half wide."""
    for axis, side in ((0, 1), (0, -1), (1, 1), (1, -1)):
        kept = []
        for one, two in zip(outline, outline[1:] + outline[:1]):
            a, b = half - side * one[axis], half - side * two[axis]
            if a >= 0.0:
                kept.append(one)
            if (a > 1e-9 and b < -1e-9) or (a < -1e-9 and b > 1e-9):
                share = a / (a - b)
                kept.append(tuple(p + (q - p) * share for p, q in zip(one, two)))
        outline = kept

    return outline


def lozenges(piece: Piece, pale: np.ndarray, dark: np.ndarray, stud: np.ndarray = None) -> None:
    """Paving of squares on their corners, pale and dark in turns; the same whichever way the plan turns it. stud: a small
    square of that where four of them meet."""
    joint = 0.011
    piece.prism("dark", [(-2, -2), (2, -2), (2, 2), (-2, 2)], -0.30, -0.014, "Z", 1.0)
    small = 0.13 if stud is not None else 0.0

    for a in range(-2, 3):
        for b in range(-2, 3):
            if (a + b) % 2:
                if small:
                    outline = clipped([(a + x * small, b + y * small) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
                    paver(piece, outline, stud, edge=0.006)
                continue
            far, near = 1.0 - joint, 1.0 - joint - small
            outline = [(near, small), (small, near), (-small, near), (-near, small), (-near, -small), (-small, -near), (small, -near), (near, -small)] if small else [(far, 0), (0, far), (-far, 0), (0, -far)]
            hue = (pale if a % 2 == 0 else dark) * piece.random.uniform(0.86, 1.10) * (1.0, piece.random.uniform(0.985, 1.01), piece.random.uniform(0.96, 1.03))
            paver(piece, clipped([(a + x * 0.999, b + y * 0.999) for x, y in outline]), hue)

    piece.solid((-2.0, -2.0, -0.45), (2.0, 2.0, 0.0))


def polar(radius: float, degrees: float) -> tuple:
    return radius * math.cos(math.radians(degrees)), radius * math.sin(math.radians(degrees))


def sector(near: float, far: float, start: float, end: float, steps: int = 4) -> list:
    """A piece of a ring between two angles, in degrees."""
    turns = np.linspace(start, end, steps)

    return [polar(far, one) for one in turns] + ([polar(near, one) for one in turns[::-1]] if near > 0.0 else [(0.0, 0.0)])


def medal(piece: Piece, radius: float, hue, slot: str = "gilt", high: float = 0.016, lip: float = 0.10) -> None:
    """The bed of an inlay: a disc a finger higher than the floor, its edge a slope nobody trips on."""
    sides = 72
    points, faces, _ = spun([(radius + lip, -0.02), (radius + lip, 0.001), (radius, high), (radius * 0.5, high), (0.001, high)], sides)
    lay_on(piece, slot, points, faces, np.full(len(points), hue) if np.isscalar(hue) else np.tile(hue, (len(points), 1)))


def block_of(piece: Piece, slot: str, half: tuple, profile: list, place: tuple, hue: float, steps: tuple = (2, 2)) -> None:
    """A moulded block: what stands on the ground of these halls."""
    points, faces, _ = moulded(half, profile, steps)
    lay_on(piece, slot, points + vec(*place), faces, np.clip(hue * (0.72 + 0.35 * (points[:, 2] - points[:, 2].min()) / max(float(np.ptp(points[:, 2])), 0.01)), 0.0, 1.0), grain(points, 0.2) if slot == "mahogany" else None)


def framed_squares(piece: Piece, field: np.ndarray, border: np.ndarray, corner: np.ndarray) -> None:
    """Dark squares of 2 m, each in a fillet of brass and a border, and a small stone where four of them meet."""
    piece.prism("dark", [(-2, -2), (2, -2), (2, 2), (-2, 2)], -0.30, -0.014, "Z", 1.0)
    inner, line, outer, small = 0.745, 0.775, 0.992, 0.165

    for x in (-1.0, 1.0):
        for y in (-1.0, 1.0):
            paver(piece, [(x + a * inner, y + b * inner) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], field * piece.random.uniform(0.8, 1.25))
            for turn in range(4):
                c, s = ((1, 0), (0, 1), (-1, 0), (0, -1))[turn]
                spin = lambda a, b: (x + a * c - b * s, y + a * s + b * c)  # noqa: E731
                paver(piece, [spin(-line, line - 0.030), spin(line - 0.030, line - 0.030), spin(line, line), spin(-line, line)], 0.95, "gilt", 0.001, 0.012, 0.002)
                paver(piece, [spin(-line - 0.012, line + 0.012), spin(line + 0.012, line + 0.012), spin(outer - small, outer), spin(-outer + small, outer)], border * piece.random.uniform(0.85, 1.15), "pavement", 0.0, 0.014, 0.008)

    for a in (-2, 0, 2):
        for b in (-2, 0, 2):
            outline = clipped([(a + x * (small + 0.010), b + y * (small + 0.010)) for x, y in ((0, -1), (1, 0), (0, 1), (-1, 0))])
            if len(outline) > 2:
                paver(piece, outline, corner)

    piece.solid((-2.0, -2.0, -0.45), (2.0, 2.0, 0.0))


def painted_vault(piece: Piece, build, slot: str, ribs: float = 0.62) -> None:
    """A vault of the halls with its web painted and its ribs in gold leaf. build: what shapes the stone one."""
    build(piece)
    piece.slots[piece.slots.index("vault")] = slot
    piece.slots[piece.slots.index("trim")] = "gilt"
    gilt = piece.slots.index("gilt")
    for face in piece.mesh.faces:
        if face.material_index == gilt:
            for loop in face.loops:
                loop[piece.color] = (ribs, ribs, ribs, 1.0)


def niche_half(z: float) -> float:
    """Half of the width of a niche of the walls at that height."""
    wide, spring, point = 2.7, 2.33, 0.75
    radius = wide * point

    return wide / 2.0 if z <= spring else max(math.sqrt(max(radius**2 - (z - spring) ** 2, 0.0)) - (radius - wide / 2.0), 0.0)


def mosaic(piece: Piece, x: float, deep: float, low: float, high: float, hue_at, seed: int, size: float = 0.105) -> None:
    """The back of a niche in small cubes of glass and gold, none of them quite level: they catch a torch one by one.
    hue_at(x, z): (slot, colour) of the one that is there."""
    random = np.random.default_rng(seed)
    points, faces, hues = {}, {}, {}

    for row in range(int((high - low) / size)):
        z = low + (row + 0.5) * size
        half = min(niche_half(z), niche_half(z + size * 0.5)) - 0.05
        for column in range(-int(half / size), int(half / size) + 1):
            a = column * size
            slot, hue = hue_at(a, z)
            tilt = random.normal(0.0, 0.075, 2)
            corner = np.array([(u, -u * tilt[0] - v * tilt[1], v) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]) * size * 0.475
            group = points.setdefault(slot, [])
            first = len(group) * 4
            group.append(corner + (x + a, deep, z))
            faces.setdefault(slot, []).append((first, first + 1, first + 2, first + 3))
            hues.setdefault(slot, []).append(np.tile(np.asarray(hue) * random.uniform(0.72, 1.18), (4, 1)))

    for slot in points:
        lay_on(piece, slot, np.concatenate(points[slot]), faces[slot], np.clip(np.concatenate(hues[slot]), 0.0, 1.0))
