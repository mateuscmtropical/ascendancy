"""Parts the goblin's chin from his shield in `art/creatures/goblin/goblin.glb`, in place.

The raw model has the shield's rim welded under the chin, and `rigid` in build_goblin.py took a disc a little wider
than the shield: the lower jaw followed the left forearm, and in every blow that moved the shield the face stretched
with it (the owner saw it on the goblin king, 2026-12-25). Here the jaw goes back to the head, the triangles between
the two are cut and both holes are closed. The clips, the skeleton and the textures stay as they are. The last pass clears residual arm weights on the cheeks and ears.
Run again after exporting the goblin.

    python3 tools_src/part_goblin_chin.py
"""

import io
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image

GOBLIN = Path(__file__).resolve().parent.parent / "art/creatures/goblin/goblin.glb"
SHIELD_CENTER, SHIELD_WAY = np.array([0.2, 0.64, 0.39]), np.array([0.411, 0.0, 0.911])
SHIELD_RADIUS = 0.252  # measured on the model: build_goblin.py takes 0.29
SHIELD_THICKNESS = 0.075
CHIN_HEIGHT = 0.8  # the forearm and the grip are far below
SEAM_HEIGHT = 0.76
TYPES = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
SIZES = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def read(path: Path) -> tuple:
    data = path.read_bytes()
    size = struct.unpack_from("<I", data, 12)[0]

    return json.loads(data[20 : 20 + size]), data[28 + size :]


def chunk_of(document: dict, binary: bytes, view: int) -> bytes:
    start = document["bufferViews"][view].get("byteOffset", 0)

    return binary[start : start + document["bufferViews"][view]["byteLength"]]


def array_of(document: dict, binary: bytes, index: int) -> np.ndarray:
    accessor = document["accessors"][index]
    offset, width = accessor.get("byteOffset", 0), SIZES[accessor["type"]]
    data = chunk_of(document, binary, accessor["bufferView"])

    return np.frombuffer(data, TYPES[accessor["componentType"]], accessor["count"] * width, offset).reshape(-1, width).copy()


def colors_of(document: dict, binary: bytes, spots: np.ndarray) -> np.ndarray:
    image = next(image for image in document["images"] if image["name"].endswith("_BC"))
    picture = np.array(Image.open(io.BytesIO(chunk_of(document, binary, image["bufferView"]))).convert("RGB")).astype(float)
    place = np.clip(spots % 1.0, 0.0, 0.9999)

    return picture[(place[:, 1] * picture.shape[0]).astype(int), (place[:, 0] * picture.shape[1]).astype(int)]


def is_skin(colors: np.ndarray) -> np.ndarray:
    return (colors[:, 1] > colors[:, 2] * 1.45) & (colors[:, 1] > colors[:, 0] * 0.78)


def holes_in(triangles: np.ndarray, welded: np.ndarray, near: np.ndarray) -> list:
    """The loops of open edges, as vertices, among the `near` ones."""
    open_edges = {}

    for triangle in triangles:
        for one, other in zip(triangle, np.roll(triangle, -1)):
            if open_edges.pop((welded[other], welded[one]), None) is None:
                open_edges[(welded[one], welded[other])] = (one, other)

    onward = {}

    for one, other in open_edges.values():
        if near[one] and near[other]:
            onward.setdefault(welded[one], []).append((one, welded[other]))

    loops = []

    while onward:
        at = next(iter(onward))
        loop = []

        while at in onward:
            vertex, ahead = onward[at].pop()

            if not onward[at]:
                del onward[at]

            loop.append(vertex)
            at = ahead

        if len(loop) >= 3:
            loops.append(loop)

    return loops


def bind_face(mesh: dict, head: int, forearm: int) -> bool:
    """Keep the cheeks and ears on the skull, blending into the nape behind the jaw.

    Plane in the rest mesh (metres). The shield overlaps the chin in projection,
    so leave its rigid vertices alone. Keep the existing joint slots and UV seams.
    """
    points, bones, weights = mesh["POSITION"], mesh["JOINTS_0"], mesh["WEIGHTS_0"]
    depth = points[:, 1] + 0.6 * points[:, 2]
    blend = np.clip((depth - 0.99) / 0.075, 0.0, 1.0)
    target = blend * blend * (3.0 - 2.0 * blend)
    current = np.where(bones == head, weights, 0.0).sum(axis=1)
    shield = np.any((bones == forearm) & (weights > 0.5), axis=1)
    selected = (points[:, 1] > CHIN_HEIGHT) & ~shield & (target > current + 1e-6)
    rows = np.flatnonzero(selected)
    if not len(rows):
        return False

    # The collar may have no head influence yet. Replace only its weakest slot.
    slots = np.where((bones == head).any(1), (bones == head).argmax(1), weights.argmin(1))
    columns = slots[rows]
    bones[rows, columns] = head
    weights[rows, columns] = 0.0
    weights[rows] *= ((1.0 - target[rows]) / weights[rows].sum(1))[:, None]
    weights[rows, columns] = target[rows]
    print("bound face", len(rows))
    return True


def main() -> None:
    document, binary = read(GOBLIN)
    primitive = document["meshes"][0]["primitives"][0]
    slots = {**primitive["attributes"], "indices": primitive["indices"]}
    mesh = {name: array_of(document, binary, index) for name, index in slots.items()}
    joints = [document["nodes"][node]["name"] for node in document["skins"][0]["joints"]]
    head, forearm = joints.index("head"), joints.index("forearm.L")
    points, triangles = mesh["POSITION"], mesh["indices"].reshape(-1, 3).astype(int)
    way = SHIELD_WAY / np.linalg.norm(SHIELD_WAY)
    along = (points - SHIELD_CENTER) @ way
    radius = np.linalg.norm(points - SHIELD_CENTER - np.outer(along, way), axis=1)
    main_bone = mesh["JOINTS_0"][np.arange(len(points)), mesh["WEIGHTS_0"].argmax(1)]
    chin = (main_bone == forearm) & (points[:, 1] > CHIN_HEIGHT) & (radius > SHIELD_RADIUS)

    if not chin.any():
        if bind_face(mesh, head, forearm):
            write(document, binary, slots, mesh)
        return

    mesh["JOINTS_0"][chin], mesh["WEIGHTS_0"][chin] = [head, 0, 0, 0], [1.0, 0.0, 0.0, 0.0]
    main_bone[chin] = head
    face = (points[:, 1] > SEAM_HEIGHT) & (main_bone != forearm)
    pulled = (mesh["JOINTS_0"] == forearm) & face[:, None]
    mesh["WEIGHTS_0"][pulled] = 0.0
    mesh["WEIGHTS_0"] /= mesh["WEIGHTS_0"].sum(1, keepdims=True)

    # between the two, and what is left of the shield's grey under the chin
    held = main_bone == forearm
    seam = points[triangles][:, :, 1].min(1) > SEAM_HEIGHT
    mixed = held[triangles].any(1) & ~held[triangles].all(1)
    colors = colors_of(document, binary, mesh["TEXCOORD_0"][triangles].mean(1))
    middle = points[triangles].mean(1)
    grey = ~held[triangles].any(1) & ~is_skin(colors) & (np.abs((middle - SHIELD_CENTER) @ way) < SHIELD_THICKNESS)
    grey &= (middle[:, 1] < 0.9) & np.isin(main_bone[triangles], [head, joints.index("neck")]).all(1)
    kept = triangles[~(seam & (mixed | grey))]
    print("chin", int(chin.sum()), "cut", len(triangles) - len(kept))

    welded = np.unique(np.round(points * 20000).astype(int), axis=0, return_inverse=True)[1].ravel()
    near = (points[:, 1] > SEAM_HEIGHT) & (np.abs(along) < 0.16) & (radius < 0.33)
    patches = []

    for loop in holes_in(kept, welded, near):
        own = np.bincount(main_bone[loop]).argmax()
        middle_point = points[loop].mean(0)
        middle_vertex = len(mesh["POSITION"])
        tone = is_skin(colors_of(document, binary, mesh["TEXCOORD_0"][loop]))
        skinned = [vertex for vertex, good in zip(loop, tone) if good or own == forearm] or loop
        like = skinned[0]
        new = {
            "POSITION": middle_point, "NORMAL": np.array([0.0, -1.0, 0.0]), "TEXCOORD_0": mesh["TEXCOORD_0"][like],
            "JOINTS_0": [own, 0, 0, 0], "WEIGHTS_0": [1.0, 0.0, 0.0, 0.0],
        }  # fmt: skip

        for name, value in new.items():
            mesh[name] = np.vstack([mesh[name], np.asarray(value, mesh[name].dtype)[None]])

        # the rim of the patch is its own, in one colour: the loop's vertices keep the texture of their own side
        first = middle_vertex + 1

        for vertex in loop:
            for name in ("POSITION", "NORMAL", "JOINTS_0", "WEIGHTS_0"):
                mesh[name] = np.vstack([mesh[name], mesh[name][vertex][None]])

            mesh["TEXCOORD_0"] = np.vstack([mesh["TEXCOORD_0"], mesh["TEXCOORD_0"][like][None]])

        for step in range(len(loop)):
            patches.append([first + (step + 1) % len(loop), first + step, middle_vertex])

        print("closed", joints[own], len(loop), middle_point.round(3))

    mesh["indices"] = np.vstack([kept, patches]).reshape(-1, 1).astype(mesh["indices"].dtype)
    bind_face(mesh, head, forearm)
    write(document, binary, slots, mesh)


def write(document: dict, binary: bytes, slots: dict, mesh: dict, views: dict | None = None) -> None:
    fresh = dict(views or {})
    fresh |= {document["accessors"][index]["bufferView"]: mesh[name].tobytes() for name, index in slots.items()}
    packed = b""

    for name, index in slots.items():
        accessor = document["accessors"][index]
        accessor["count"] = len(mesh[name])

        if "min" in accessor:
            accessor["min"], accessor["max"] = mesh[name].min(0).tolist(), mesh[name].max(0).tolist()

    for number, view in enumerate(document["bufferViews"]):
        data = fresh.get(number, chunk_of(document, binary, number))
        view["byteOffset"], view["byteLength"] = len(packed), len(data)
        packed += data + b"\0" * (-len(data) % 4)

    document["buffers"][0]["byteLength"] = len(packed)
    text = json.dumps(document, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    total = 28 + len(text) + len(packed)
    GOBLIN.write_bytes(
        struct.pack("<4sIIII", b"glTF", 2, total, len(text), 0x4E4F534A) + text + struct.pack("<II", len(packed), 0x004E4942) + packed
    )


if __name__ == "__main__":
    main()
