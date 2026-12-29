"""Contact sheets of any clip on any body of the shared skeleton, straight from the .glb files: numpy alone, no Blender,
no engine and no GPU, a few hundredths of a second a frame. What an attack is judged by before it goes into the game.

Usage:
  python tools_src/clip_sheet.py <library.glb> <out.jpg> <clip> [--body art/bosses/forsworn_knight.glb]
      [--holds adaga|espada_renegada] [--view side|quarter|game|front] [--every 2] [--from 0] [--to 999] [--columns 6]
      [--silhouette] [--trail]
Frames are counted at 30 a second. The character faces +Z, as in the game.
"""

import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
FPS = 30.0
SIZE = (480, 300)
# where the eye is, what it looks at and how much it sees up and down (degrees)
VIEWS = {
    "side": ((-5.2, 1.2, 0.7), (0.0, 0.95, 0.7), 28.0),
    "quarter": ((-3.6, 1.7, 4.2), (0.0, 0.95, 0.5), 28.0),
    "game": ((0.7, 2.2, 5.2), (0.0, 0.9, 0.3), 28.0),
    "front": ((0.0, 1.3, 5.2), (0.0, 0.95, 0.3), 28.0),
}
KINDS = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTHS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
# the axes of a held weapon in the hand (WeaponHands: grip basis as columns, offset), for each hand
GRIPS = {
    "hand_r": (np.array([[0.0, 0.0, 1.0], [1.0, 0.0, 0.0], [0.0, 1.0, 0.0]]), np.array([-0.02, 0.08, 0.0])),
    "hand_l": (np.array([[0.0, 0.0, -1.0], [-1.0, 0.0, 0.0], [0.0, 1.0, 0.0]]), np.array([0.02, 0.08, 0.0])),
}
SPACING = 0.012


class Glb:
    def __init__(self, path: Path) -> None:
        raw = path.read_bytes()
        size = struct.unpack("<I", raw[12:16])[0]
        self.json = json.loads(raw[20 : 20 + size])
        self.bin = raw[28 + size :]
        self.nodes = self.json["nodes"]
        self.by_name = {node.get("name", str(index)): index for index, node in enumerate(self.nodes)}
        self.parent = {child: index for index, node in enumerate(self.nodes) for child in node.get("children", [])}
        self.rest = [self.local(node) for node in self.nodes]

    def read(self, index: int) -> np.ndarray:
        accessor = self.json["accessors"][index]
        view = self.json["bufferViews"][accessor["bufferView"]]
        kind, width = np.dtype(KINDS[accessor["componentType"]]), WIDTHS[accessor["type"]]
        start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        step = view.get("byteStride", kind.itemsize * width)
        raw = np.frombuffer(self.bin, np.uint8, step * (accessor["count"] - 1) + kind.itemsize * width, start)
        rows = np.lib.stride_tricks.as_strided(raw, (accessor["count"], kind.itemsize * width), (step, 1))
        found = np.ascontiguousarray(rows).view(kind).reshape(accessor["count"], width)

        return found / np.iinfo(kind).max if accessor.get("normalized") else found

    @staticmethod
    def local(node: dict) -> list:
        return [np.array(node.get("translation", (0, 0, 0)), float), np.array(node.get("rotation", (0, 0, 0, 1)), float), np.array(node.get("scale", (1, 1, 1)), float)]

    def clip(self, name: str) -> tuple:
        """The tracks of the clip, {(node name, channel): (seconds, values)}, and how long it lasts."""
        found = next(item for item in self.json["animations"] if item["name"].split("_Armature")[0] == name)
        tracks = {}

        for channel in found["channels"]:
            sampler = found["samplers"][channel["sampler"]]
            node = self.nodes[channel["target"]["node"]]["name"]
            tracks[(node, channel["target"]["path"])] = (self.read(sampler["input"])[:, 0], self.read(sampler["output"]).astype(float))

        return tracks, max(times[-1] for times, _ in tracks.values())


def sampled(track: tuple, seconds: float, turns: bool) -> np.ndarray:
    times, values = track
    at = int(np.clip(np.searchsorted(times, seconds, "right") - 1, 0, len(times) - 1))
    after = min(at + 1, len(times) - 1)
    share = 0.0 if after == at else float(np.clip((seconds - times[at]) / (times[after] - times[at]), 0.0, 1.0))
    then = -values[after] if turns and values[at] @ values[after] < 0.0 else values[after]
    mixed = values[at] * (1.0 - share) + then * share

    return mixed / np.linalg.norm(mixed) if turns else mixed


def matrix(place: np.ndarray, turn: np.ndarray, scale: np.ndarray) -> np.ndarray:
    x, y, z, w = turn
    made = np.eye(4)
    made[:3, :3] = np.array([
        [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
        [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
        [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)],
    ]) * scale
    made[:3, 3] = place

    return made


def posed(body: Glb, tracks: dict, seconds: float) -> list:
    """The world matrix of every node of the body with the clip at that second."""
    world = [None] * len(body.nodes)

    def solve(index: int) -> np.ndarray:
        if world[index] is None:
            name = body.nodes[index].get("name", "")
            place, turn, scale = body.rest[index]
            place = sampled(tracks[(name, "translation")], seconds, False) if (name, "translation") in tracks else place
            turn = sampled(tracks[(name, "rotation")], seconds, True) if (name, "rotation") in tracks else turn
            above = body.parent.get(index)
            world[index] = (solve(above) if above is not None else np.eye(4)) @ matrix(place, turn, scale)

        return world[index]

    return [solve(index) for index in range(len(body.nodes))]


def spread(corners: np.ndarray, weights: list) -> tuple:
    """Points all over the triangles, no more than SPACING apart: (corner numbers of each, share of each corner)."""
    first, second, third = corners[:, 0], corners[:, 1], corners[:, 2]
    longest = np.maximum(np.linalg.norm(second - first, axis=1), np.linalg.norm(third - first, axis=1))
    steps = np.clip(np.ceil(longest / SPACING).astype(int), 1, 12)
    owners, shares = [], []

    for count in np.unique(steps):
        whose = np.nonzero(steps == count)[0]
        grid = [((i + 1 / 3) / count, (j + 1 / 3) / count) for i in range(count) for j in range(count - i)]

        for one, other in grid:
            owners.append(whose)
            shares.append(np.tile((1 - one - other, one, other), (len(whose), 1)))

    return np.concatenate(owners), np.concatenate(shares)


def cloud(source: Glb) -> list:
    """The body as points: per mesh, (place at rest, normal, bones, weights, skin, colour, node)."""
    parts = []

    for index, node in enumerate(source.nodes):
        if "mesh" not in node:
            continue

        for piece in source.json["meshes"][node["mesh"]]["primitives"]:
            held = piece["attributes"]
            places = source.read(held["POSITION"]).astype(float)
            faces = source.read(piece["indices"])[:, 0].reshape(-1, 3)
            corners = places[faces]
            owners, shares = spread(corners, [])
            normals = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
            normals /= np.linalg.norm(normals, axis=1, keepdims=True) + 1e-12
            material = source.json.get("materials", [{}])[piece.get("material", 0)] if source.json.get("materials") else {}
            part = {
                "places": (corners[owners] * shares[..., None]).sum(1), "normals": normals[owners], "node": index,
                "lit": "emissiveFactor" in material or "Power" in material.get("name", "") or "Eyes" in material.get("name", ""),
                "cloth": "Cloth" in material.get("name", ""), "crest": "Crest" in material.get("name", ""),
            }

            if "JOINTS_0" in held:
                near = faces[owners, shares.argmax(1)]
                part |= {"bones": source.read(held["JOINTS_0"]).astype(int)[near], "weights": source.read(held["WEIGHTS_0"]).astype(float)[near], "skin": node["skin"]}

            parts.append(part)

    return parts


def in_world(source: Glb, parts: list, world: list) -> list:
    """(places, normals) of each part, skinned to the pose."""
    found = []

    for part in parts:
        if "bones" not in part:
            turn = world[part["node"]]
            found.append((part["places"] @ turn[:3, :3].T + turn[:3, 3], part["normals"] @ turn[:3, :3].T))
            continue

        skin = source.json["skins"][part["skin"]]
        inverse = source.read(skin["inverseBindMatrices"]).astype(float).reshape(-1, 4, 4).transpose(0, 2, 1)
        carried = np.stack([world[joint] for joint in skin["joints"]]) @ inverse
        mixed = (carried[part["bones"]] * part["weights"][..., None, None]).sum(1)
        found.append((np.einsum("nij,nj->ni", mixed[:, :3, :3], part["places"]) + mixed[:, :3, 3], np.einsum("nij,nj->ni", mixed[:, :3, :3], part["normals"])))

    return found


class Eye:
    def __init__(self, view: str) -> None:
        place, target, high = VIEWS[view]
        self.place = np.array(place)
        ahead = np.array(target) - self.place
        self.ahead = ahead / np.linalg.norm(ahead)
        self.right = np.cross(self.ahead, (0.0, 1.0, 0.0))
        self.right /= np.linalg.norm(self.right)
        self.up = np.cross(self.right, self.ahead)
        self.scale = SIZE[1] / 2.0 / np.tan(np.radians(high / 2.0))

    def see(self, places: np.ndarray) -> tuple:
        from_eye = places - self.place
        deep = np.maximum(from_eye @ self.ahead, 0.05)

        return SIZE[0] / 2 + from_eye @ self.right / deep * self.scale, SIZE[1] / 2 - from_eye @ self.up / deep * self.scale, deep


def paint(picture: np.ndarray, depth: np.ndarray, eye: Eye, places: np.ndarray, colours: np.ndarray) -> None:
    across, down, deep = eye.see(places)

    for right in (0, 1):
        for below in (0, 1):
            column, row = across.astype(int) + right, down.astype(int) + below
            seen = (column >= 0) & (column < SIZE[0]) & (row >= 0) & (row < SIZE[1])
            order = np.argsort(-deep[seen])
            column, row, near, colour = column[seen][order], row[seen][order], deep[seen][order], colours[seen][order]
            closer = near < depth[row, column]
            picture[row[closer], column[closer]] = colour[closer]
            depth[row[closer], column[closer]] = near[closer]


def coloured(part: dict, normals: np.ndarray, silhouette: bool, base: tuple) -> np.ndarray:
    if silhouette:
        return np.zeros((len(normals), 3))

    colour = (90, 190, 255) if part["lit"] else (70, 80, 190) if part["cloth"] else (220, 60, 50) if part["crest"] else base
    light = 0.45 + 0.55 * np.abs(normals @ np.array([-0.45, 0.75, 0.48]))

    return np.array(colour) * (1.0 if part["lit"] else light[:, None]) + np.zeros((len(normals), 3))


def ground(eye: Eye, picture: np.ndarray) -> None:
    lines = [np.stack([np.full(400, at), np.zeros(400), np.linspace(-3, 5, 400)], 1) for at in np.arange(-2, 2.01, 0.5)]
    lines += [np.stack([np.linspace(-2, 2, 400), np.zeros(400), np.full(400, at)], 1) for at in np.arange(-3, 5.01, 0.5)]
    paint(picture, np.full(SIZE[::-1], 1e9), eye, np.concatenate(lines), np.full((400 * len(lines), 3), 150.0))


def option(name: str, usual: str) -> str:
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else usual


def main() -> None:
    library, out, clip = Glb(Path(sys.argv[1])), sys.argv[2], sys.argv[3]
    body = Glb(ROOT / option("--body", "art/bosses/forsworn_knight.glb"))
    weapon_name = option("--holds", "adaga")
    weapon = Glb(ROOT / "art/weapons" / f"{weapon_name}.glb")
    size = 1.6 if weapon_name == "adaga" else 1.0
    hands = ("hand_r", "hand_l") if weapon_name == "adaga" else ("hand_r",)
    grip = next((matrix(*Glb.local(node))[:3, 3] for node in weapon.nodes if "grip" in node.get("name", "").lower()), np.zeros(3))
    parts, blade, eye = cloud(body), cloud(weapon), Eye(option("--view", "quarter"))
    blade_world = posed(weapon, {}, 0.0)
    steel = [(places, normals) for places, normals in in_world(weapon, blade, blade_world)]
    tracks, seconds = library.clip(clip)
    first, last, every = (float(option(*pair)) for pair in (("--from", "0"), ("--to", "999"), ("--every", "2")))
    frames = np.arange(first, min(last, seconds * FPS) + 1e-6, every)
    silhouette, columns = "--silhouette" in sys.argv, int(option("--columns", "6"))
    sheet = Image.new("RGB", (SIZE[0] * columns, SIZE[1] * -(-len(frames) // columns)), (40, 40, 44))

    for index, frame in enumerate(frames):
        picture, depth = np.full((SIZE[1], SIZE[0], 3), 205.0), np.full(SIZE[::-1], 1e9)
        ground(eye, picture)
        world = posed(body, tracks, frame / FPS)

        for part, (places, normals) in zip(parts, in_world(body, parts, world)):
            paint(picture, depth, eye, places, coloured(part, normals, silhouette, (62, 64, 78)))

        for hand in hands:
            basis, offset = GRIPS[hand]
            turn = world[body.by_name[hand]]

            for part, (places, normals) in zip(blade, steel):
                in_hand = (places - grip) * size @ basis.T + offset
                paint(picture, depth, eye, in_hand @ turn[:3, :3].T + turn[:3, 3], coloured(part, normals, silhouette, (235, 240, 250)))

        tile = Image.fromarray(picture.clip(0, 255).astype(np.uint8))
        ImageDraw.Draw(tile).text((6, 4), f"{frame:g}", fill=(200, 30, 30), font_size=22)
        sheet.paste(tile, (index % columns * SIZE[0], index // columns * SIZE[1]))

    sheet.save(out, quality=88)
    print(f"SHEET {clip}: {len(frames)} frames of {seconds:.2f} s")


if __name__ == "__main__":
    main()
