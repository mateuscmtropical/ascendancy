"""The dead of the dungeon kits (build_dungeon_kit_fallen.py): what gathers the bones of dungeon_bones.py into one piece
and shades them, a whole body laid bone by bone in a pose, and the iron and cloth that time left on it.

Nothing here has a texture of its own: the light of old bone is in the vertex colour. Each point looks around for other
bone, for the floor and for the wall, and the more it finds the browner it is, so the ribs and the eyes read from afar.
Shapes are the Claude's.
"""

import math

import numpy as np

from dungeon_bones import ARM, FOREARM, JAW_HINGE, NECK_HOLE, SHIN, SKULL_SIZE, SPINE, THIGH, bend, calf_bone, collarbone, curve, foot, forearm, hand, joined, limb, rib, shoulder_blade, teeth, thick, tube, turned, unit, vec, vertebra

PALE, DEEP, GRIME = vec(0.70, 0.59, 0.43), vec(0.15, 0.095, 0.05), vec(0.24, 0.19, 0.135)
CELL = 0.022  # of the grid in which the points look around
LOOKS = (0.03, 0.06, 0.1)
HIP = vec(0.088, 0.0, 0.0)
SACRUM_TOP = vec(0.0, 0.052, 0.112)
SOCKET = vec(0.160, 0.010, -0.045)  # of the shoulder, seen from the highest rib


def noise(points: np.ndarray, size: float) -> np.ndarray:
    """Soft blotches of `size` metres, 0 to 1."""
    q = points / size

    return 0.5 + 0.17 * (np.sin(q[:, 0] * 2.1 + 1.3 * np.sin(q[:, 1] * 1.7)) + np.sin(q[:, 1] * 2.6 + 1.1 * np.sin(q[:, 2] * 2.2)) + np.sin(q[:, 2] * 2.4 + 1.2 * np.sin(q[:, 0] * 1.9)))


def _split(faces: list) -> tuple:
    return tuple(np.array([face for face in faces if len(face) == count], int).reshape(-1, count) for count in (3, 4))


def ways_of(points: np.ndarray, faces: list) -> tuple:
    """Normal of each point, and the middle and area of each face."""
    total, middles, areas = np.zeros_like(points), [], []

    for sides in _split(faces):
        corners = points[sides]
        way = np.cross(corners[:, 2] - corners[:, 0], corners[:, -1] - corners[:, 1] if sides.shape[1] == 4 else corners[:, 2] - corners[:, 1]) / 2.0
        middles.append(corners.mean(1))
        areas.append(np.linalg.norm(way, axis=1))
        for corner in range(sides.shape[1]):
            np.add.at(total, sides[:, corner], way)

    return total / np.maximum(np.linalg.norm(total, axis=1, keepdims=True), 1e-12), np.concatenate(middles), np.concatenate(areas)


class Remains:
    """Shapes of one piece, by slot; wall: what stands behind them, as a distance along +Y."""

    def __init__(self, seed: int, wall: float = None):
        self.random = np.random.default_rng(seed)
        self.wall = wall
        self.parts = []

    def put(self, slot: str, shape: tuple, frame: tuple = None, mirror: bool = False, size: float = 1.0, tint: float = None, sharp: bool = False) -> None:
        points, faces, hollow = shape
        points = np.asarray(points) * size

        if mirror:
            points, faces = points * (-1, 1, 1), [side[::-1] for side in faces]

        if frame is not None:
            points = points @ np.asarray(frame[0]).T + frame[1]

        self.parts.append((slot, points, faces, np.asarray(hollow), self.random.uniform(0.9, 1.06) if tint is None else tint, sharp))

    def give(self, piece) -> None:
        """Shade it all together and hand it to a Piece (dungeon_masonry.py)."""
        known = [ways_of(points, faces) for _, points, faces, _, _, _ in self.parts]
        crowd = self._crowd(np.concatenate([one[1] for one in known]), np.concatenate([one[2] for one in known]))

        for (slot, points, faces, hollow, tint, sharp), (ways, _, _) in zip(self.parts, known):
            closed = crowd(points, ways)
            hues = self._bone(points, closed, hollow) if slot == "bone" else np.repeat(((1.0 - 0.7 * closed) * (0.72 + 0.4 * noise(points, 0.05)))[:, None], 3, 1)
            write(piece, slot, points, faces, np.clip(hues * tint, 0.0, 1.0), not sharp)

    def _bone(self, points: np.ndarray, closed: np.ndarray, hollow: np.ndarray) -> np.ndarray:
        depth = np.clip(1.25 * closed**1.2 + 0.9 * hollow, 0.0, 1.0)[:, None]
        dirt = np.clip(1.0 - points[:, 2] / 0.05, 0.0, 1.0)[:, None] * 0.45
        hues = PALE * (1.0 - depth) + DEEP * depth

        return (hues * (1.0 - dirt) + GRIME * dirt) * (0.84 + 0.3 * noise(points, 0.045))[:, None]

    def _crowd(self, middles: np.ndarray, areas: np.ndarray):
        low = middles.min(0) - 0.15
        count = np.ceil((middles.max(0) + 0.15 - low) / CELL).astype(int)
        full = np.zeros(count)
        np.add.at(full, tuple(((middles - low) / CELL).astype(int).T), areas)
        full = np.clip(full / CELL**2 / 1.3, 0.0, 1.0)
        for axis in range(3):
            full = (np.roll(full, 1, axis) + 2.0 * full + np.roll(full, -1, axis)) / 4.0

        def found(spots: np.ndarray) -> np.ndarray:
            index = np.clip(((spots - low) / CELL).astype(int), 0, count - 1)
            behind = (spots[:, 2] < 0.003) | (spots[:, 1] > (self.wall if self.wall is not None else 1e9))

            return np.where(behind, 1.0, full[tuple(index.T)])

        def closed(points: np.ndarray, ways: np.ndarray) -> np.ndarray:
            one = np.cross(ways, (0.31, 0.22, 0.92))
            one /= np.maximum(np.linalg.norm(one, axis=1, keepdims=True), 1e-9)
            two, seen = np.cross(ways, one), 0.0
            for aside in (0.0 * one, one, -one, two, -two):
                ray, open_ = ways * (0.6 if aside.any() else 1.0) + aside * 0.8, 1.0
                for far in LOOKS:
                    open_ = open_ * (1.0 - 0.85 * found(points + ray * far))
                seen = seen + open_ / 5.0
            return 1.0 - seen

        return closed


def write(piece, slot: str, points: np.ndarray, faces: list, hues: np.ndarray, smooth: bool) -> None:
    """Like Piece.add, with a colour per point. Of these slots only the wood has a drawing, and takes a strip of it."""
    verts = [piece.mesh.verts.new(tuple(float(one) for one in point)) for point in points]
    material = piece.slot(slot)

    for side in faces:
        face = piece.mesh.faces.new([verts[index] for index in side])
        face.material_index, face.smooth = material, smooth
        face.normal_update()
        for loop, index in zip(face.loops, side):
            loop[piece.color] = (*(float(one) for one in hues[index]), 1.0)
            loop[piece.uv].uv = (float(points[index].sum() * 0.7), 0.5 + 0.1 * (index % 2))


# ---------- a whole body ----------


def facing(front, up) -> np.ndarray:
    """Turn of a part whose -Y looks to `front` and whose +Z is as near `up` as it goes."""
    back = -unit(front)
    top = unit(np.asarray(up, float) - back * np.dot(up, back))

    return np.stack([np.cross(back, top), back, top], 1)


def _along(controls: list, lengths: np.ndarray) -> tuple:
    """Places at those distances along a curve, which goes straight on past its end, and the way it goes at each."""
    fine = curve(controls, 200)
    fine = np.vstack([fine, fine[-1] + unit(fine[-1] - fine[-2]) * 0.3])
    gone = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(fine, axis=0), axis=1))])
    spots = np.stack([np.interp(lengths, gone, fine[:, axis]) for axis in range(3)], 1)
    after = np.stack([np.interp(lengths + 0.01, gone, fine[:, axis]) for axis in range(3)], 1)
    before = np.stack([np.interp(lengths - 0.01, gone, fine[:, axis]) for axis in range(3)], 1)

    return spots, [unit(way) for way in after - before]


def lay(remains: Remains, pose: dict) -> dict:
    """A body in a pose: pelvis (turn, place), spine (places its curve goes through after the pelvis), chest (where its
    front looks), head (turn), jaw (degrees open, None without it), arms and legs by side (1 left, -1 right), ribs
    broken by (side, index). Returns the frames its armour hangs from."""
    turn, place = pose["pelvis"]
    remains.put("bone", thick("pelvis"), (turn, place))
    sizes = [more for count, *more in SPINE for _ in range(count)]
    heights = np.array([one[1] for one in sizes])
    spots, ways = _along([turn @ SACRUM_TOP + place, *pose["spine"]], np.cumsum(heights) - heights / 2.0)
    fronts = [unit(-turn[:, 1] * (1 - share) + np.asarray(pose["chest"]) * share) for share in np.clip(np.linspace(0.0, 1.6, 24), 0.0, 1.0)]
    frames = [(facing(front, way), spot) for front, way, spot in zip(fronts, ways, spots)]

    for size, frame in zip(sizes, frames):
        remains.put("bone", vertebra(*size), frame)

    chest = facing(fronts[11], ways[11])

    for index in range(12):
        own, spot = frames[16 - index]
        mixed = facing(own[:, 1] * -0.35 - chest[:, 1] * 0.65, own[:, 2] * 0.35 + chest[:, 2] * 0.65)
        for side in (1, -1):
            remains.put("bone", rib(index, pose.get("ribs", {}).get((side, index), 1.0)), (mixed, spot), side < 0)

    girdle = (facing(-chest[:, 1] * 0.6 - frames[14][0][:, 1] * 0.4, chest[:, 2] * 0.6 + frames[14][0][:, 2] * 0.4), spots[16])
    found = {"chest": (chest, spots[11]), "girdle": girdle, "pelvis": (turn, place)}

    for side in (1, -1):
        found[side] = _arm(remains, girdle, side, pose["arms"][side]) | _leg(remains, (turn, place), side, pose["legs"][side])

    size = SKULL_SIZE
    head = (pose["head"], spots[23] + ways[23] * 0.008 - pose["head"] @ NECK_HOLE)
    remains.put("bone", thick("skull"), head, size=size, tint=1.04)
    remains.put("bone", teeth((0, -0.060), (0.027, 0.027), -0.094, -0.072, 14), head, size=size, tint=0.95)

    if pose["jaw"] is not None:
        drop = turned(pose["jaw"])
        jaw = (pose["head"] @ drop, head[1] + pose["head"] @ (JAW_HINGE - drop @ JAW_HINGE) * size)
        remains.put("bone", thick("jaw"), jaw, size=size)
        remains.put("bone", teeth((0, -0.056), (0.026, 0.026), -0.088, -0.106, 14), jaw, size=size, tint=0.95)

    return found | {"head": head}


def _arm(remains: Remains, girdle: tuple, side: int, arm: dict) -> dict:
    """arm: wrist, pole (where the elbow points), palm (where it looks), fingers (where they point), curls."""
    shoulder = girdle[0] @ (SOCKET * (side, 1, 1)) + girdle[1]
    elbow, wrist = bend(shoulder, arm["wrist"], ARM, FOREARM, arm["pole"])
    upper = limb(shoulder, elbow, -np.asarray(arm["pole"], float))
    bent = limb(elbow, wrist, upper[0][:, 2] * 0.5 - np.asarray(arm["pole"], float))
    held = (facing(arm["palm"], -np.asarray(arm["fingers"], float)), wrist)

    for shape in (collarbone(), shoulder_blade()):
        remains.put("bone", shape, girdle, side < 0)

    remains.put("bone", thick("upper_arm"), upper, side < 0)
    remains.put("bone", forearm(bent, held, side))
    remains.put("bone", hand(arm.get("curls", (14, 22, 14))), held, side < 0)

    return {"shoulder": shoulder, "upper_arm": upper, "forearm": bent, "hand": held}


def _leg(remains: Remains, pelvis: tuple, side: int, leg: dict) -> dict:
    """leg: ankle, pole (where the knee points), toes (where they point), sole (where the instep looks)."""
    hip = pelvis[0] @ (HIP * (side, 1, 1)) + pelvis[1]
    knee, ankle = bend(hip, leg["ankle"], THIGH, SHIN, leg["pole"])
    thigh, shin = limb(hip, knee, leg["pole"]), limb(knee, ankle, leg["pole"])
    tread = (facing(leg["toes"], leg["sole"]), ankle)

    for shape, frame in ((thick("thigh"), thigh), (thick("shin"), shin), (calf_bone(), shin), (foot(), tread)):
        remains.put("bone", shape, frame, side < 0)

    return {"thigh": thigh, "shin": shin, "foot": tread}


# ---------- iron and cloth ----------


def plate(spots: np.ndarray, keep: np.ndarray = None, thickness: float = 0.003, closed: bool = False) -> tuple:
    """A sheet of rows by columns of points, seen from cross(down the rows, along the columns), with a back and a rim
    unless thickness is 0. keep: the cells that are there; closed: its last column meets the first."""
    rows, columns = spots.shape[0] - 1, spots.shape[1] - 1
    keep = np.ones((rows, columns), bool) if keep is None else keep
    way = np.cross(np.gradient(spots, axis=0), np.gradient(spots, axis=1))
    way /= np.maximum(np.linalg.norm(way, axis=-1, keepdims=True), 1e-9)
    points = np.concatenate([spots.reshape(-1, 3), (spots - way * thickness).reshape(-1, 3)])
    wide, back, faces = columns + 1, spots.shape[0] * (columns + 1), []

    def is_kept(row: int, column: int) -> bool:
        column = column % columns if closed else column
        return 0 <= row < rows and 0 <= column < columns and keep[row, column]

    for row, column in np.argwhere(keep):
        ring = [row * wide + column, (row + 1) * wide + column, (row + 1) * wide + column + 1, row * wide + column + 1]
        faces.append(ring)
        if thickness == 0.0:
            continue
        faces.append([index + back for index in ring[::-1]])
        for step, beside in enumerate(((0, -1), (1, 0), (0, 1), (-1, 0))):
            if not is_kept(row + beside[0], column + beside[1]):
                one, two = ring[step], ring[(step + 1) % 4]
                faces.append([two, one, one + back, two + back])

    return points, [[int(index) for index in side] for side in faces], np.zeros(len(points))


def around(rows: list, angles, dents=None) -> np.ndarray:
    """Points round an upright axis: rows of (height, half width, half depth), angles in degrees from the front (-Y)."""
    turn = np.radians(np.asarray(angles, float))

    return np.array([[(wide * math.sin(a), -deep * math.cos(a), high) for a in turn] for high, wide, deep in rows])


def helm() -> tuple:
    """A barbute: one bowl of iron down to the neck, open in a T for the eyes and the breath, with a low comb."""
    angles = [-180, -160, -140, -120, -100, -82, -66, -52, -38, -24, -10, 0, 10, 24, 38, 52, 66, 82, 100, 120, 140, 160, 180]
    rows = [
        (0.152, 0.0006, 0.0006), (0.149, 0.038, 0.050), (0.135, 0.066, 0.086), (0.110, 0.087, 0.111), (0.080, 0.098, 0.125), (0.048, 0.1025, 0.131), (0.018, 0.1030, 0.132),
        (-0.015, 0.1010, 0.129), (-0.055, 0.0970, 0.124), (-0.095, 0.0950, 0.121), (-0.128, 0.0990, 0.127), (-0.146, 0.1080, 0.139),
    ]
    spots = around(rows, angles)
    keep = np.ones((len(rows) - 1, len(angles) - 1), bool)
    keep[5, 7:15] = False
    keep[5:, 10:12] = False

    for column in (0, 11, 22):
        spots[:7, column] += unit((0, -math.cos(math.radians(angles[column])), 0.35)) * np.array([0.012, 0.013, 0.013, 0.012, 0.010, 0.006, 0.003])[:, None]

    return plate(spots, keep, 0.0045, True)


def shoulder_plate() -> tuple:
    """Three lames over the left shoulder, each from under the last; +X is out along the arm."""
    found = []

    for start, end, grow in ((-28, 38, 1.0), (30, 74, 0.97), (66, 112, 0.95)):
        out = np.radians(np.linspace(start, end, 5))
        side = np.radians(np.linspace(-78, 78, 11))
        flare = grow * np.array([1.0, 1.0, 1.0, 1.02, 1.07])
        found.append(plate(np.array([[(0.085 * f * math.cos(a) * math.sin(b), 0.092 * f * math.sin(a), 0.080 * f * math.cos(a) * math.cos(b)) for a in side] for b, f in zip(out, flare)]), None, 0.0035))

    return joined(found)


def greave() -> tuple:
    """Shin guard and the cup of the knee, in the frame of the left shin."""
    shell = around([(-0.060, 0.051, 0.054), (-0.075, 0.049, 0.051), (-0.130, 0.055, 0.056), (-0.190, 0.052, 0.053), (-0.260, 0.043, 0.045), (-0.320, 0.040, 0.043), (-0.345, 0.046, 0.052)], np.linspace(-112, 112, 13))
    shell[:, 6, 1] -= 0.006
    lift = np.radians(np.linspace(62, -58, 7))
    cup = np.array([[(0.060 * math.cos(e) * math.sin(a), -0.064 * math.cos(e) * math.cos(a) - 0.004, 0.058 * math.sin(e) - 0.006) for a in np.radians(np.linspace(-98, 98, 11))] for e in lift])
    cup[:, 5, 1] -= 0.007

    return joined([plate(shell, None, 0.0035), plate(cup, None, 0.0035)])


def rag(spots: np.ndarray, random, frayed: float = 0.5) -> tuple:
    """Cloth over those points, its sides and its last row torn to points; frayed: how far in the tears go, in cells.
    The two faces are the slot's affair (DungeonSurfaces)."""
    rows, columns = spots.shape[:2]
    spots = spots + random.normal(0.0, 0.003, spots.shape)

    for axis, last, inward in ((0, rows - 1, -1), (1, 0, 1), (1, columns - 1, -1)):
        edge, far = [slice(None)] * 2, [slice(None)] * 2
        edge[axis], far[axis] = last, last + inward * 3
        torn = random.uniform(0.0, 0.33, (columns if axis == 0 else rows, 1)) * frayed
        torn[::2] *= 0.25
        spots[tuple(edge)] += (spots[tuple(far)] - spots[tuple(edge)]) * torn

    return plate(spots, None, 0.0)


def sword(long: float = 0.86, wide: float = 0.030, seed: int = 3) -> list:
    """Blade along +Z from the guard at the origin, chipped; grip and pommel below. [(slot, shape, sharp)]."""
    random = np.random.default_rng(seed)
    shares = np.array([0.0, 0.08, 0.2, 0.32, 0.44, 0.56, 0.68, 0.8, 0.91, 1.0])
    half = wide * np.array([1.0, 1.0, 0.97, 0.94, 0.91, 0.88, 0.84, 0.79, 0.62, 0.04]) * np.append(random.uniform(0.9, 1.0, 9), 1.0)
    points = np.vstack([[(w, 0, s * long), (0, 0.0048, s * long), (-w, 0, s * long), (0, -0.0048, s * long)] for w, s in zip(half, shares)])
    faces = [(r * 4 + s, r * 4 + (s + 1) % 4, (r + 1) * 4 + (s + 1) % 4, (r + 1) * 4 + s) for r in range(9) for s in range(4)]
    guard = tube(curve([(-0.115, 0, 0.014), (-0.05, 0, 0.0), (0.05, 0, 0.0), (0.115, 0, 0.014)], 9), np.array([1.3, 0.9, 0.8, 0.9, 1.1, 0.9, 0.8, 0.9, 1.3])[:, None] * (0.0085, 0.0095), 6, (0, 1, 0))
    grip = tube([(0, 0, -0.012), (0, 0, -0.05), (0, 0, -0.10), (0, 0, -0.150)], [0.0125, 0.0145, 0.0135, 0.0120], 8, (0, 1, 0))
    knob = tube([(0, 0, -0.152), (0, 0, -0.162), (0, 0, -0.178), (0, 0, -0.188)], [0.014, 0.022, 0.022, 0.013], 10, (0, 1, 0))

    return [("iron", (points, faces, np.zeros(len(points))), True), ("rust", guard, False), ("wood", grip, False), ("rust", knob, False)]


def bolt(long: float = 0.34) -> list:
    """A crossbow bolt standing in something: its head is in it, at the origin, and it sticks out along +Z."""
    shaft = tube([(0, 0, -0.04), (0, 0, long * 0.5), (0, 0, long)], [0.0052, 0.0055, 0.0055], 6, (0, 1, 0))
    vanes = []

    for turn in (0.0, math.tau / 3, math.tau * 2 / 3):
        out = vec(math.cos(turn), math.sin(turn), 0)
        vanes.append(plate(np.array([[vec(0, 0, high) + out * reach for reach in (0.004, 0.004 + deep)] for high, deep in ((long * 0.68, 0.002), (long * 0.76, 0.016), (long * 0.97, 0.018))]), None, 0.0012))

    return [("wood", shaft, False), ("canvas", joined(vanes), False)]
