"""The pictures of the long gallery as they hang (build_dungeon_kit_gallery.py): a gilt frame with its moulding, its leaves
at the corners and its crest, the canvas in it (gallery_sheet.py), the brackets of candles at its sides and what these
light: no lamp of the game is spent on them, the light is in the colour of the canvas and in a glow on the wall.

Everything here hangs on +Y and is seen from -Y; measures in metres.
"""

import math

import numpy as np

import gallery_sheet
from build_dungeon_kit_hearth import candle, spun
from dungeon_bones import curve, tube, turned, vec

# the moulding of a frame from its outer edge to the canvas: how far out, how far off the wall, how light its gilt is
GRAND = (
    (0.340, 0.000, 0.35), (0.340, 0.070, 0.62), (0.322, 0.112, 0.98), (0.285, 0.128, 1.00), (0.262, 0.098, 0.48), (0.212, 0.088, 0.55), (0.178, 0.112, 0.86),
    (0.138, 0.152, 1.04), (0.098, 0.150, 0.98), (0.070, 0.104, 0.46), (0.036, 0.088, 0.62), (0.014, 0.080, 1.00), (0.000, 0.052, 0.50), (0.000, 0.010, 0.25),
)
SMALL = (
    (0.170, 0.000, 0.35), (0.170, 0.045, 0.66), (0.155, 0.072, 1.00), (0.132, 0.074, 0.92), (0.116, 0.052, 0.46), (0.082, 0.050, 0.62), (0.056, 0.078, 1.04),
    (0.030, 0.070, 0.92), (0.014, 0.046, 0.50), (0.000, 0.036, 0.80), (0.000, 0.006, 0.25),
)
OFF_THE_WALL = 0.03  # where the canvas is
FLAME = 0.30  # how high over its bracket the candle burns
ARM = 0.235


def lay_on(piece, slot: str, points: np.ndarray, faces, hues: np.ndarray, spots: np.ndarray = None, smooth: bool = False) -> None:
    """A shape in the piece, with a colour for each point and, when its slot has a drawing of its own, where it falls on it."""
    verts = [piece.mesh.verts.new(tuple(float(one) for one in point)) for point in points]
    hues = np.repeat(hues[:, None], 3, 1) if hues.ndim == 1 else hues
    material = piece.slot(slot)

    for side in faces:
        face = piece.mesh.faces.new([verts[index] for index in side])
        face.material_index, face.smooth = material, smooth
        face.normal_update()
        for loop, index in zip(face.loops, side):
            loop[piece.color] = (*(float(one) for one in hues[index]), 1.0)
            if spots is not None:
                loop[piece.uv].uv = tuple(float(one) for one in spots[index])


def grain(points: np.ndarray, seed: float = 0.0) -> np.ndarray:
    """Where each point of something of wood falls on the one strip of the sheet of timber that is wood, its grain level."""
    return np.stack([(points[:, 0] + points[:, 1] * 0.6) / 1.5 + seed, 0.55 + 0.10 * np.sin((points[:, 2] + points[:, 1] * 0.45) * 2.6 + seed * 9.0)], 1)


def grid(rows: int, columns: int) -> list:
    """The faces of a net of points, row by row from below, seen from where its columns go to the right."""
    return [(r * columns + c, r * columns + c + 1, (r + 1) * columns + c + 1, (r + 1) * columns + c) for r in range(rows - 1) for c in range(columns - 1)]


# ---------- the frame ----------


def moulding(wide: float, tall: float, profile: tuple, grown: float) -> tuple:
    """The four sides of a frame, mitred: (points, faces, hues)."""
    corners = ((-1, -1), (1, -1), (1, 1), (-1, 1))
    points = [(x * (wide / 2.0 + out * grown), -high * grown, z * (tall / 2.0 + out * grown)) for out, high, _ in profile for x, z in corners]
    faces = [(r * 4 + i, r * 4 + (i + 1) % 4, r * 4 + 4 + (i + 1) % 4, r * 4 + 4 + i) for r in range(len(profile) - 1) for i in range(4)]

    return np.array(points), faces, np.repeat([light for _, _, light in profile], 4)


def leaves(count: int, spread: float, long: float, wide: float, thick: float) -> tuple:
    """A fan of leaves from one point, the longest upright: (points, faces, hues)."""
    along, across = np.array([0.0, 0.3, 0.58, 0.80, 0.94, 1.0]), np.array([-1.0, -0.55, 0.0, 0.55, 1.0])
    # broad towards its end and round there, as on a shell
    full = np.sqrt(np.clip(1.0 - np.where(along < 0.62, (along - 0.62) / 0.66, (along - 0.62) / 0.385) ** 2, 0.0, 1.0))
    points, faces, hues = [], [], []

    for index in range(count):
        share = index / (count - 1) * 2.0 - 1.0 if count > 1 else 0.0
        turn, reach = math.radians(share * spread / 2.0), long * (1.0 - 0.38 * abs(share) ** 1.4)
        half = wide * full
        rise = thick * (0.45 + 0.55 * np.sin(np.pi * np.minimum(along * 0.8 + 0.25, 1.0)))
        up, over = np.meshgrid(along * reach, across, indexing="ij")
        over = over * half[:, None]
        # its two halves go down from a rib to an edge that lies on the frame
        high = rise[:, None] * (1.0 - np.abs(across) ** 1.5)[None] - 0.004
        faces += [[corner + len(points) * 30 for corner in face] for face in grid(6, 5)]
        points.append(np.stack([up * math.sin(turn) + over * math.cos(turn), -high, up * math.cos(turn) - over * math.sin(turn)], -1).reshape(-1, 3))
        hues.append(np.clip(0.45 + 0.62 * high / thick, 0.0, 1.05).reshape(-1))

    return np.concatenate(points), faces, np.concatenate(hues)


def boss(radius: float, thick: float, sides: int = 10) -> tuple:
    """A round stud: (points, faces, hues)."""
    points, faces, _ = spun([(radius, 0.0), (radius * 0.94, thick * 0.42), (radius * 0.66, thick * 0.82), (radius * 0.28, thick), (0.001, thick * 1.02)], sides)

    return points @ np.array([[1.0, 0.0, 0.0], [0.0, 0.0, 1.0], [0.0, -1.0, 0.0]]), faces, np.full(len(points), 0.98)


def gilded(wide: float, tall: float, profile: tuple, grown: float, is_crowned: bool) -> list:
    """The frame and its carving, its middle at the origin: [(points, faces, hues, smooth)]."""
    parts = [(*moulding(wide, tall, profile, grown), False)]
    reach, top = profile[0][0] * grown, max(high for _, high, _ in profile) * grown

    def put(shape: tuple, roll: float, x: float, z: float, off: float) -> None:
        points, faces, hues = shape
        parts.append((points @ turned(0.0, roll).T + (x, -off, z), faces, hues, True))

    for x, z, roll in ((1, 1, 45.0), (-1, 1, -45.0), (1, -1, 135.0), (-1, -1, -135.0)):
        at = (x * (wide / 2.0 + reach * 0.36), z * (tall / 2.0 + reach * 0.36))
        put(leaves(7, 224.0, reach * 0.94, reach * 0.215, reach * 0.26), roll, *at, top * 0.80)
        put(boss(reach * 0.25, reach * 0.34), 0.0, *at, top * 0.86)

    if is_crowned:
        for z, roll, size in ((1, 0.0, 1.0), (-1, 180.0, 0.68)):
            put(leaves(9, 200.0, reach * 1.36 * size, reach * 0.23 * size, reach * 0.26), roll, 0.0, z * (tall / 2.0 + reach * 0.50), top * 0.78)
            put(boss(reach * 0.30 * size, reach * 0.36), 0.0, 0.0, z * (tall / 2.0 + reach * 0.50), top * 0.86)

        for x, roll in ((1, 90.0), (-1, -90.0)):
            put(leaves(5, 176.0, reach * 0.74, reach * 0.235, reach * 0.22), roll, x * (wide / 2.0 + reach * 0.42), 0.0, top * 0.78)

    return parts


# ---------- the canvas and its light ----------


def lit_by(x: np.ndarray, z: np.ndarray, flames: list, far: float, least: float) -> np.ndarray:
    """How much light falls there from flames that far, over what there is of it everywhere."""
    found = np.full(np.shape(x), least)

    for across, up in flames:
        found = found + (1.0 - least) * np.exp(-((x - across) ** 2 + ((z - up) * 0.8) ** 2) / (far * far))

    return np.clip(found, 0.0, 1.0)


def canvas(name: str, wide: float, tall: float, flames: list, far: float, least: float) -> tuple:
    """The painting: (points, faces, hues, where each point is in the sheet). Its red is how much of the candles it gets."""
    rows, columns = 9, 13
    up, across = (one.reshape(-1) for one in np.meshgrid(np.linspace(0.0, 1.0, rows), np.linspace(0.0, 1.0, columns), indexing="ij"))
    x, z = (across - 0.5) * wide, (up - 0.5) * tall
    light = lit_by(x, z, flames, far, least)

    return np.stack([x, np.full(x.shape, -OFF_THE_WALL), z], 1), grid(rows, columns), np.stack([light, across, up], 1), np.array([gallery_sheet.uv(name, a, b) for a, b in zip(across, up)])


def glow(wide: float, tall: float, flames: list, far: float) -> tuple:
    """The light of the candles on the wall round a picture, none of it at its edge: (points, faces, hues)."""
    rows, columns = 15, 21
    z, x = (one.reshape(-1) for one in np.meshgrid(np.linspace(-0.5, 0.5, rows) * tall, np.linspace(-0.5, 0.5, columns) * wide, indexing="ij"))
    edge = np.clip((1.0 - np.maximum(np.abs(x) / wide, np.abs(z) / tall) * 2.0) * 2.6, 0.0, 1.0)

    return np.stack([x, np.full(x.shape, -0.012), z], 1), grid(rows, columns), lit_by(x, z, flames, far, 0.0) * edge * edge * (3.0 - 2.0 * edge)


def bracket(piece, random, place, arms: tuple = (0.0,), grown: float = 1.0) -> None:
    """Candles on gilt arms from a plate of leaves on the wall. arms: which way each goes, in degrees from straight out."""
    place = vec(*place)

    def gild(shape: tuple, turn: np.ndarray, at: np.ndarray, smooth: bool = True) -> None:
        points, faces, hues = shape
        lay_on(piece, "gilt", points * grown @ turn.T + at * grown + place, faces, hues, None, smooth)

    gild(leaves(5, 168.0, 0.155, 0.046, 0.035), np.eye(3), vec(0.0, -0.005, 0.02))
    gild(leaves(3, 84.0, 0.215, 0.050, 0.035), turned(0.0, 180.0), vec(0.0, -0.005, -0.02))
    gild(boss(0.046, 0.05), np.eye(3), vec(0.0, -0.02, 0.0))

    for way in arms:
        turn = turned(0.0, 0.0, way)
        path = curve([(0, -0.03, 0.0), (0, -0.09, -0.055), (0, -0.17, -0.07), (0, -ARM, -0.025), (0, -ARM, 0.045)], 12)
        points, faces, _ = tube(path, np.linspace(0.013, 0.010, 12), 6, (1, 0, 0))
        gild((points, faces, np.full(len(points), 0.85)), turn, vec(0, 0, 0))
        points, faces, _ = spun([(0.012, 0.020), (0.030, 0.034), (0.062, 0.050), (0.068, 0.062), (0.060, 0.060), (0.028, 0.052), (0.027, 0.085), (0.001, 0.086)], 12)
        gild((points + (0, -ARM, 0), faces, np.clip(0.55 + points[:, 2] * 7.0, 0.0, 1.0)), turn, vec(0, 0, 0))
        candle(piece, random, place + turn @ vec(0.0, -ARM, 0.060) * grown, 0.021 * grown, (0.15 + 0.05 * random.random()) * grown, True)


def hung(piece, name: str, size: tuple, place: tuple, profile: tuple = GRAND, grown: float = 1.0, lean: float = 0.0, flames: tuple = (), far: float = 2.0, least: float = 0.3, halo: tuple = ()) -> None:
    """A picture on the wall, the middle of its canvas at `place`. lean: how far its head comes off the wall, in degrees;
    flames: where the candles that light it are, from its middle (across, up); halo: how wide and tall their light is on
    the wall behind."""
    wide, tall = size
    turn, place = turned(lean), vec(*place)
    # it hangs by its head: its foot stays on the wall
    off = place - (0.0, math.sin(math.radians(lean)) * (tall / 2.0 + profile[0][0] * grown), 0.0)

    for points, faces, hues, smooth in gilded(wide, tall, profile, grown, grown * profile[0][0] > 0.2):
        lay_on(piece, "gilt", points @ turn.T + off, faces, hues, None, smooth)

    points, faces, hues, spots = canvas(name, wide, tall, list(flames), far, least)
    lay_on(piece, "oil", points @ turn.T + off, faces, hues, spots, False)

    if halo:
        points, faces, hues = glow(*halo, list(flames), far * 0.8)
        lay_on(piece, "candle_glow", points + place, faces, hues, None, True)
