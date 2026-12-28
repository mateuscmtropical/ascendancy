"""Opens the goblin's mouth in `art/creatures/goblin/goblin.glb`, in place: a jaw bone, lips that part, teeth, a tongue.

The model came with the lips painted on a closed face, so the goblin king roared with his mouth shut (A5). The face is
cut along the painted line, what is under it follows the new `jaw` bone (blending into the cheeks and the throat), and
the hollow behind it is closed. The shield's grey left on the jaw and the throat takes the skin beside it.
At rest nothing moves: the clips without the jaw look the same. Run once, after part_goblin_chin.py.

    python3 tools_src/part_goblin_mouth.py
"""

import numpy as np
from part_goblin_chin import GOBLIN, array_of, chunk_of, colors_of, is_skin, read, write

# The face looks 5 degrees to its left: the numbers below are in its own axes, from the middle of the skull.
SKULL = np.array([0.06, 0.0, 0.25])
YAW = np.deg2rad(5.0)
TURN = np.array([[np.cos(YAW), 0, -np.sin(YAW)], [0, 1, 0], [np.sin(YAW), 0, np.cos(YAW)]])
HINGE = np.array([0.0, 0.945, 0.03])
CORNER = 0.061  # where the lips end
CHEEK = 0.045  # below the corner, how far the cheek takes to follow the jaw
NAMES = ("POSITION", "NORMAL", "TEXCOORD_0", "JOINTS_0", "WEIGHTS_0")
GUM, TONGUE, IVORY = np.array([74, 22, 16]), np.array([120, 48, 40]), np.array([216, 194, 146])


def to_face(points: np.ndarray) -> np.ndarray:
    return (points - SKULL) @ TURN.T


def to_model(points: np.ndarray) -> np.ndarray:
    return np.asarray(points) @ TURN + SKULL


def line(x: np.ndarray) -> np.ndarray:
    return 0.9165 + 5.2 * x * x


def lip_depth(x: np.ndarray) -> np.ndarray:
    return 0.142 - 9.0 * x * x


def smooth(low: float, high: float, value: np.ndarray) -> np.ndarray:
    share = np.clip((value - low) / (high - low), 0.0, 1.0)

    return share * share * (3.0 - 2.0 * share)


def jaw_share(face: np.ndarray) -> np.ndarray:
    """How much of the skull's hold on this point the jaw takes."""
    under = line(np.clip(face[:, 0], -CORNER, CORNER)) - face[:, 1]
    parted = np.sqrt(np.clip(1.0 - (face[:, 0] / CORNER) ** 2, 0.0, 1.0))
    follow = np.maximum(parted, smooth(0.0, CHEEK, under)) * (under > -1e-6)

    return follow * smooth(0.0, 0.07, face[:, 2])


def take(mesh: dict, one: int, other: int, share: float) -> dict:
    """A vertex between two others of the mesh."""
    new = {name: mesh[name][one] * (1.0 - share) + mesh[name][other] * share for name in NAMES[:3]}
    bones: dict = {}

    for vertex, part in ((one, 1.0 - share), (other, share)):
        for bone, weight in zip(mesh["JOINTS_0"][vertex], mesh["WEIGHTS_0"][vertex]):
            bones[int(bone)] = bones.get(int(bone), 0.0) + float(weight) * part

    held = sorted(bones.items(), key=lambda pair: -pair[1])[:4]
    held += [(0, 0.0)] * (4 - len(held))
    total = sum(weight for _, weight in held)
    new["JOINTS_0"] = [bone for bone, _ in held]
    new["WEIGHTS_0"] = [weight / total for _, weight in held]

    return new


class Shaper:
    """Grows the mesh a vertex at a time."""

    def __init__(self, mesh: dict) -> None:
        self.mesh = mesh
        self.rows = {name: [mesh[name]] for name in NAMES}
        self.count = len(mesh["POSITION"])

    def add(self, vertex: dict) -> int:
        for name in NAMES:
            self.rows[name].append(np.asarray(vertex[name], self.mesh[name].dtype)[None])

        self.count += 1

        return self.count - 1

    def settle(self) -> None:
        for name in NAMES:
            self.mesh[name] = np.vstack(self.rows[name])


def part_lips(mesh: dict, head: int) -> tuple:
    """Cuts the face along the line. Gives the triangles and the vertices that belong to the lower side."""
    face, triangles = to_face(mesh["POSITION"]), mesh["indices"].reshape(-1, 3).astype(int)
    height = face[:, 1] - line(face[:, 0])
    middle = face[triangles].mean(1)
    hold = np.where(mesh["JOINTS_0"] == head, mesh["WEIGHTS_0"], 0.0).sum(1)
    near = (hold[triangles] > 0.5).all(1) & (np.abs(face[triangles][:, :, 0]).min(1) < CORNER + 0.004)
    near &= (middle[:, 2] > 0.085) & (middle[:, 2] < np.where(np.abs(middle[:, 0]) > 0.045, 0.14, lip_depth(middle[:, 0]) + 0.014))
    crossed = near & (height[triangles].min(1) < -1e-5) & (height[triangles].max(1) > 1e-5)
    shaper, fresh, lower, cut = Shaper(mesh), [], [], {}

    def crossing(one: int, other: int, below: bool) -> int:
        first, second = sorted((one, other))

        if (first, second, below) not in cut:
            share = 0.5
            low, high = (0.0, 1.0) if height[first] < 0.0 else (1.0, 0.0)

            for _ in range(24):  # the line curves
                share = (low + high) * 0.5
                spot = face[first] * (1.0 - share) + face[second] * share
                low, high = (share, high) if spot[1] < line(spot[0]) else (low, share)

            cut[(first, second, below)] = shaper.add(take(mesh, first, second, share))

            if below:
                lower.append(cut[(first, second, below)])

        return cut[(first, second, below)]

    for triangle in triangles[crossed]:
        for below in (False, True):
            ring = []

            for one, other in zip(triangle, np.roll(triangle, -1)):
                if (height[one] < 0.0) == below:
                    ring.append(one)
                if (height[one] < 0.0) != (height[other] < 0.0):
                    ring.append(crossing(one, other, below))

            fresh += [[ring[0], ring[step], ring[step + 1]] for step in range(1, len(ring) - 1)]

    shaper.settle()
    print("lips", int(crossed.sum()), "cut into", len(fresh))

    return np.vstack([triangles[~crossed], np.array(fresh, int)]), np.array(lower, int)


def follow_jaw(mesh: dict, lower: np.ndarray, head: int, jaw: int) -> None:
    face = to_face(mesh["POSITION"])
    share = jaw_share(face)
    above = face[:, 1] >= line(face[:, 0]) - 1e-5
    above[lower] = False
    share[above] = 0.0
    share[face[:, 1] < 0.8] = 0.0
    hold = np.where(mesh["JOINTS_0"] == head, mesh["WEIGHTS_0"], 0.0).sum(1)
    rows = np.flatnonzero((share > 1e-3) & (hold > 0.0))

    for row in rows:
        bones, weights = mesh["JOINTS_0"][row], mesh["WEIGHTS_0"][row]
        weights[bones == head] = 0.0
        slots = np.argsort(-weights)
        kept, free = slots[:2], slots[2:]  # two slots: the jaw's and what is left to the skull
        others = weights[kept].sum()
        weights[kept] *= max(0.0, 1.0 - hold[row]) / others if others > 0.0 else 0.0
        left = 1.0 - weights[kept].sum()
        bones[free], weights[free] = [jaw, head], [left * share[row], left * (1.0 - share[row])]

    print("jaw holds", len(rows))


def clean_skin(mesh: dict, triangles: np.ndarray, colors, held_by: list) -> np.ndarray:
    """The nearest skin, of this side or mirrored, over the shield's grey and black on the jaw and the throat."""
    face, spots = to_face(mesh["POSITION"]), mesh["TEXCOORD_0"]
    corners = face[triangles]
    normal = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    normal /= np.linalg.norm(normal, axis=1, keepdims=True) + 1e-12
    held = np.where(np.isin(mesh["JOINTS_0"], held_by), mesh["WEIGHTS_0"], 0.0).sum(1) > 0.5
    ours = held[triangles].all(1) & (corners[:, :, 2].mean(1) > 0.0)
    middle = corners.mean(1)
    under = middle[:, 1] < line(np.clip(middle[:, 0], -CORNER, CORNER)) - 0.012
    ours &= under & (middle[:, 1] > 0.76) & (np.abs(middle[:, 0]) < 0.115)
    dirty = np.zeros(len(triangles), bool)

    for blend in [np.array([one, other, 10 - one - other]) / 10 for one in range(11) for other in range(11 - one)]:
        dirty |= ~is_skin(colors(np.einsum("i,tij->tj", blend, spots[triangles])))

    clean = np.flatnonzero(ours & ~dirty)
    rows = np.flatnonzero(ours & dirty)
    shaper = Shaper(mesh)

    for row in rows:
        nearest = []

        for flip in (np.array([-1, 1, 1]), np.ones(3)):
            far = np.linalg.norm(middle[clean] - middle[row] * flip, axis=1) - 0.01 * (normal[clean] @ (normal[row] * flip))
            nearest.append((far.min(), clean[far.argmin()], flip))

        _, like, flip = min(nearest, key=lambda pair: pair[0])
        a, b, c = corners[like]
        frame = np.linalg.lstsq(np.stack([b - a, c - a], 1), ((corners[row] * flip) - a).T, rcond=None)[0].T
        frame = np.clip(frame, 0.0, 1.0)
        frame /= np.maximum(frame.sum(1, keepdims=True), 1.0)
        base = spots[triangles[like]]
        painted = base[0] + frame @ np.stack([base[1] - base[0], base[2] - base[0]])
        triangles[row] = [
            shaper.add({**{name: mesh[name][vertex] for name in NAMES}, "TEXCOORD_0": paint})
            for vertex, paint in zip(triangles[row], painted)
        ]

    shaper.settle()
    print("skin cleaned", len(rows))

    return triangles


def texel(picture_of, wanted: np.ndarray) -> np.ndarray:
    """The place in the texture whose surroundings are nearest to this colour."""
    side = (np.arange(256) + 0.5) / 256
    grid = np.stack(np.meshgrid(side, side), -1).reshape(-1, 2)
    off = sum(np.abs(picture_of(grid + move) - wanted).sum(1) for move in ((0, 0), (0.003, 0), (0, 0.003), (-0.003, 0), (0, -0.003)))

    return grid[off.argmin()]


def fill_mouth(mesh: dict, picture_of, head: int, jaw: int) -> list:
    """The hollow, the teeth and the tongue."""
    shaper, triangles = Shaper(mesh), []
    paint = {name: texel(picture_of, tone) for name, tone in (("gum", GUM), ("tongue", TONGUE), ("ivory", IVORY))}
    print({name: picture_of(spot[None])[0].tolist() for name, spot in paint.items()})

    def put(place: list, normal: list, tone: str, on_jaw: float) -> int:
        way = np.asarray(normal, float) @ TURN

        return shaper.add(
            {
                "POSITION": to_model(place), "NORMAL": way / np.linalg.norm(way), "TEXCOORD_0": paint[tone],
                "JOINTS_0": [jaw, head, 0, 0], "WEIGHTS_0": [on_jaw, 1.0 - on_jaw, 0.0, 0.0],
            }
        )  # fmt: skip

    # from the lip to the throat, where roof and floor meet; the material draws both sides
    columns = np.linspace(-CORNER, CORNER, 13)

    for side in (1.0, -1.0):
        rows = []

        for back, inward, rise, loose in ((0.0, 1.0, 0.0, 1.0), (0.012, 0.93, 0.005, 1.0), (0.05, 0.75, 0.011, 0.8), (0.085, 0.45, 0.0, 0.0)):
            ring = []

            for x in columns:
                open_here = np.sqrt(max(0.0, 1.0 - (x / CORNER) ** 2))
                place = [x * inward, line(x) + side * rise * open_here, lip_depth(x) - 0.004 - back * (0.35 + 0.65 * open_here)]
                ring.append(put(place, [-x * 6.0, -side, 0.6], "gum", loose * open_here if side < 0.0 else 0.0))

            rows.append(ring)

        for near, far in zip(rows, rows[1:]):
            for step in range(len(columns) - 1):
                quad = [near[step], near[step + 1], far[step + 1], far[step]]
                triangles.extend([[quad[0], quad[1], quad[2]], [quad[0], quad[2], quad[3]]])

    def cone(foot: np.ndarray, tip: np.ndarray, radius: float, on_jaw: float) -> None:
        around = [np.array([np.cos(turn), 0.0, np.sin(turn)]) for turn in np.arange(6) * np.pi / 3.0]
        ring = [put(foot + out * radius, out, "ivory", on_jaw) for out in around]
        belly = [put(foot * 0.45 + tip * 0.55 + out * radius * 0.72, out, "ivory", on_jaw) for out in around]
        point = put(tip, tip - foot, "ivory", on_jaw)

        for step in range(6):
            after = (step + 1) % 6
            triangles.extend([[ring[step], belly[step], belly[after]], [ring[step], belly[after], ring[after]], [belly[step], point, belly[after]]])

    # crooked and uneven: long above at the sides, two tusks below
    for x, long, wide in ((-0.043, 0.012, 0.0042), (-0.031, 0.021, 0.0056), (-0.018, 0.011, 0.0044), (-0.006, 0.013, 0.005), (0.007, 0.010, 0.0048), (0.019, 0.013, 0.0046), (0.032, 0.019, 0.0056), (0.044, 0.011, 0.004)):  # fmt: skip
        foot = np.array([x * 0.95, line(x) + 0.004, lip_depth(x) - 0.013])
        cone(foot, foot + [0.0012 * np.sign(x), -long, -0.001], wide, 0.0)

    for x, long, wide in ((-0.037, 0.017, 0.0056), (-0.023, 0.010, 0.0046), (-0.011, 0.008, 0.0046), (0.001, 0.009, 0.0048), (0.013, 0.007, 0.0044), (0.025, 0.011, 0.0046), (0.038, 0.018, 0.0056)):  # fmt: skip
        foot = np.array([x * 0.93, line(x) - 0.004, lip_depth(x) - 0.019])
        cone(foot, foot + [0.001 * np.sign(x), long, 0.001], wide, np.sqrt(1.0 - (x / CORNER) ** 2))

    rings = []

    for deep, wide, high in ((0.024, 0.004, 0.0012), (0.032, 0.016, 0.0035), (0.052, 0.021, 0.005), (0.078, 0.018, 0.005)):
        ring = []

        for turn in np.arange(10) * np.pi / 5.0:
            place = [np.cos(turn) * wide, line(0.0) - 0.006 + np.sin(turn) * high, lip_depth(0.0) - deep]
            ring.append(put(place, [np.cos(turn), np.sin(turn) * 3.0, 0.2], "tongue", 1.0 - 0.75 * (deep > 0.07)))

        rings.append(ring)

    for near, far in zip(rings, rings[1:]):
        for step in range(10):
            after = (step + 1) % 10
            triangles.extend([[near[step], near[after], far[after]], [near[step], far[after], far[step]]])

    shaper.settle()

    return triangles


def add_bone(document: dict, binary: bytes, head: int) -> tuple:
    """A `jaw` under the head, upright at the hinge. Gives the joint and the bytes of the skin's matrices."""
    skin = document["skins"][0]
    accessor = document["accessors"][skin["inverseBindMatrices"]]
    inverse = array_of_matrices(document, binary, skin["inverseBindMatrices"])
    bind = np.eye(4)
    bind[:3, 3] = to_model(HINGE)
    local = inverse[head] @ bind
    document["nodes"].append({"name": "jaw", "translation": local[:3, 3].tolist(), "rotation": quaternion(local[:3, :3])})
    document["nodes"][skin["joints"][head]].setdefault("children", []).append(len(document["nodes"]) - 1)
    skin["joints"].append(len(document["nodes"]) - 1)
    accessor["count"] += 1
    packed = np.vstack([inverse, np.linalg.inv(bind)[None]]).transpose(0, 2, 1).astype("<f4").tobytes()

    return len(skin["joints"]) - 1, accessor["bufferView"], packed


def array_of_matrices(document: dict, binary: bytes, index: int) -> np.ndarray:
    accessor = document["accessors"][index]
    data = chunk_of(document, binary, accessor["bufferView"])

    return np.frombuffer(data, "<f4", accessor["count"] * 16, accessor.get("byteOffset", 0)).reshape(-1, 4, 4).transpose(0, 2, 1)


def quaternion(turn: np.ndarray) -> list:
    turn = turn / np.linalg.norm(turn, axis=0)
    w = np.sqrt(max(0.0, 1.0 + np.trace(turn))) / 2.0

    return [float(turn[2, 1] - turn[1, 2]) / (4 * w), float(turn[0, 2] - turn[2, 0]) / (4 * w), float(turn[1, 0] - turn[0, 1]) / (4 * w), float(w)]  # fmt: skip


def main() -> None:
    document, binary = read(GOBLIN)
    joints = [document["nodes"][node]["name"] for node in document["skins"][0]["joints"]]

    if "jaw" in joints:
        print("already parted")
        return

    primitive = document["meshes"][0]["primitives"][0]
    slots = {**primitive["attributes"], "indices": primitive["indices"]}
    mesh = {name: array_of(document, binary, index) for name, index in slots.items()}
    head = joints.index("head")

    def picture_of(spots: np.ndarray) -> np.ndarray:
        return colors_of(document, binary, spots)

    jaw, view, matrices = add_bone(document, binary, head)
    triangles, lower = part_lips(mesh, head)
    triangles = clean_skin(mesh, triangles, picture_of, [head, joints.index("neck")])
    follow_jaw(mesh, lower, head, jaw)
    triangles = np.vstack([triangles, fill_mouth(mesh, picture_of, head, jaw)])
    mesh["indices"] = triangles.reshape(-1, 1).astype(mesh["indices"].dtype)
    assert len(mesh["POSITION"]) < 65536
    write(document, binary, slots, mesh, {view: matrices})


if __name__ == "__main__":
    main()
