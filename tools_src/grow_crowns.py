"""Grows the crowns of the wild and town trees and bushes again: full round clumps of small leaves.

Keeps every model's trunk, fruit and flowers and the place of its clumps, and puts on each clump a
dark core and a coat of leaf cards. Three things make a crown read as light and dark masses instead
of torn cards: the normals come from the clump (not from the card), the vertex color carries the
shade under and between clumps, and the core is darker than the leaves in front of it.
Also paints the two broadleaf card textures (one drawing) and the pine branch.
A card stays a hexagon fan (WildsThinCrown counts on it). Run tools_src/leaf_outlines.py and
tools_src/bake_tree_impostors.gd afterwards.

Run: python tools_src/grow_crowns.py [--textures] [name ...]
"""

import json
import pathlib
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = pathlib.Path(__file__).parent.parent
NATURE = ROOT / "art/nature"
TOWN = ROOT / "art/town/trees"
WILDS = ROOT / "art/wilds"
CARD_TEXTURES = [NATURE / "Leaves_NormalTree_C.png", TOWN / "textures/T_LeafCluster.png"]
PINE_TEXTURE = NATURE / "Leaf_Pine_C.png"
CARD_MATERIALS = ("Leaves_NormalTree", "Leaves_TwistedTree", "M_OldLeafCard")
CORE_MATERIAL = "M_OldLeaf"
PINE_MATERIAL = "Leaves_Pine"
# Leaf color (sRGB), how many cards, clumps to look for when the model has no cores, card size.
GREEN, OLIVE, EMERALD = (0.58, 0.76, 0.25), (0.7, 0.78, 0.24), (0.43, 0.72, 0.32)
MODELS = {
    NATURE / "CommonTree_1.gltf": (GREEN, 760, 9, 0.62),
    NATURE / "CommonTree_2.gltf": (OLIVE, 760, 8, 0.62),
    NATURE / "CommonTree_3.gltf": (EMERALD, 860, 10, 0.64),
    NATURE / "CommonTree_4.gltf": (GREEN, 980, 6, 0.64),
    NATURE / "CommonTree_5.gltf": (OLIVE, 820, 8, 0.62),
    NATURE / "Bush_Common.gltf": (EMERALD, 230, 5, 0.66),
    NATURE / "Bush_Common_Flowers.gltf": (GREEN, 230, 5, 0.66),
    WILDS / "berry_bush.gltf": (EMERALD, 260, 0, 0.62),
    WILDS / "apple_tree.gltf": (GREEN, 760, 0, 0.56),
    WILDS / "orange_tree.gltf": (EMERALD, 700, 0, 0.56),
    TOWN / "old_tree_1.gltf": (GREEN, 1250, 0, 0.5),
    TOWN / "old_tree_2.gltf": (GREEN, 1150, 0, 0.5),
    TOWN / "old_tree_3.gltf": (OLIVE, 1050, 0, 0.5),
    TOWN / "old_tree_4.gltf": (GREEN, 1250, 0, 0.5),
    TOWN / "old_tree_5.gltf": (EMERALD, 1250, 0, 0.5),
    TOWN / "old_tree_6.gltf": (GREEN, 950, 0, 0.5),
    TOWN / "tier_tree_1.gltf": (EMERALD, 1250, 0, 0.44),
    TOWN / "tier_tree_2.gltf": (GREEN, 1100, 0, 0.44),
    TOWN / "tree_bloom_1.gltf": ((1.0, 0.72, 0.8), 860, 0, 0.54),
    TOWN / "tree_bloom_2.gltf": ((1.0, 0.78, 0.86), 760, 0, 0.54),
}
# Clumps that the first drawing of a tree did not have: bare branches and thin waists. (x, y, z), reach.
ADDED_CLUMPS = {
    "CommonTree_2": [((1.5, 4.0, -0.3), 0.85)],
    "CommonTree_3": [((0.3, 6.1, 0.5), 1.0), ((0.2, 5.3, -0.9), 0.95)],
    "CommonTree_4": [((1.0, 5.6, 0.6), 1.1), ((-1.35, 6.0, -0.5), 1.05), ((-0.6, 5.3, 1.05), 0.9), ((0.9, 6.5, -0.8), 1.0), ((-0.1, 6.7, 1.0), 1.0)],
    "CommonTree_5": [((0.95, 3.9, -0.6), 0.8), ((0.9, 3.4, 0.7), 0.75)],
}
PINES = {
    NATURE / "Pine_1.gltf": ((0.34, 0.6, 0.3), 15, 2.2, 1.2),
    NATURE / "Pine_2.gltf": ((0.3, 0.57, 0.33), 16, 2.45, 0.9),
    NATURE / "Pine_3.gltf": ((0.4, 0.62, 0.3), 14, 1.75, 1.7),
}
CORE_SHARE = 0.4
# How much of its clump a core fills; written in the file, so a grown model can be grown again.
CORE_SIZE = 0.62
FORMATS = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTHS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def linear(color):
    color = np.asarray(color, np.float64)
    return np.where(color <= 0.04045, color / 12.92, ((color + 0.055) / 1.055) ** 2.4)


# ------------------------------------------------------------------ textures


def leaf_shape(length, width, turn, at, curl):
    along = np.linspace(0, 1, 14)
    half = width * np.sin(np.pi * along**0.8) ** 0.85
    spine = np.stack([along * length, curl * length * np.sin(np.pi * along)], 1)
    edge = np.concatenate([spine + np.stack([0 * half, half], 1), (spine - np.stack([0 * half, half], 1))[::-1]])
    way = np.array([[np.cos(turn), np.sin(turn)], [-np.sin(turn), np.cos(turn)]])
    return edge @ way + at, spine @ way + at


def paint_leaf_cluster(size=1024):
    """A round puff of small leaves, back ones darker, pointing out from the middle and up."""
    rng = np.random.default_rng(5)
    scale = 2
    side = size * scale
    color = Image.new("RGB", (side, side), (150, 150, 150))
    cover = Image.new("L", (side, side), 0)
    draw, mask = ImageDraw.Draw(color), ImageDraw.Draw(cover)
    count = 300
    for index in range(count):
        depth = index / count
        reach = 0.43 * np.sqrt(rng.random()) * (1.0 - 0.18 * depth)
        angle = rng.uniform(0, 2 * np.pi)
        length = rng.uniform(0.06, 0.095)
        middle = np.array([0.5 + reach * np.cos(angle), 0.5 + reach * np.sin(angle)])
        turn = angle + rng.normal() * 0.7
        start = middle - 0.5 * length * np.array([np.cos(turn), np.sin(turn)])
        reach_end = np.linalg.norm(start + length * np.array([np.cos(turn), np.sin(turn)]) - 0.5)
        if reach_end > 0.487:
            continue
        outline, spine = leaf_shape(length, length * rng.uniform(0.25, 0.33), turn, start, rng.normal() * 0.08)
        tone = (0.56 + 0.34 * depth) * rng.uniform(0.9, 1.07)
        warm = rng.uniform(-0.02, 0.035)
        shade = lambda t: tuple(int(255 * np.clip(t * k, 0, 1)) for k in (1 + warm, 1.0, 1 - 1.5 * warm))
        points = [tuple(p * side) for p in outline]
        draw.polygon(points, fill=shade(tone * 0.86))
        # The half that faces up catches the light.
        half = [tuple(p * side) for p in np.concatenate([outline[:14], spine[::-1]])]
        other = [tuple(p * side) for p in np.concatenate([outline[14:], spine])]
        lit, dim = (half, other) if np.cos(turn) < 0 else (other, half)
        draw.polygon(lit, fill=shade(tone * 1.08))
        draw.polygon(dim, fill=shade(tone * 0.9))
        draw.line([tuple(p * side) for p in spine], fill=shade(tone * 1.18), width=scale * 2)
        mask.polygon(points, fill=255)
    save_card(color, cover, size, CARD_TEXTURES)


def paint_pine_branch(size=1024):
    """A drooping branch seen from above: twigs along the stem, thick soft needles."""
    rng = np.random.default_rng(9)
    scale = 2
    side = size * scale
    color = Image.new("RGB", (side, side), (120, 120, 120))
    cover = Image.new("L", (side, side), 0)
    draw, mask = ImageDraw.Draw(color), ImageDraw.Draw(cover)

    def needles(start, turn, length, tone):
        steps = max(6, int(length * 95))
        for step in range(steps):
            share = step / steps
            at = start + length * share * np.array([np.cos(turn), np.sin(turn)])
            for hand in (-1, 1):
                lean = turn + hand * rng.uniform(0.5, 0.85)
                long = 0.052 * (1.0 - 0.55 * share) * rng.uniform(0.8, 1.15)
                outline, _ = leaf_shape(long, 0.0065, lean, at, 0.0)
                level = int(255 * np.clip(tone * rng.uniform(0.78, 1.12) * (0.82 + 0.3 * share), 0, 1))
                points = [tuple(p * side) for p in outline]
                draw.polygon(points, fill=(level, level, level))
                mask.polygon(points, fill=255)

    # v grows down the image: the stem starts at the bottom, the tip is at the top.
    for share in np.linspace(0.02, 0.9, 13):
        for hand in (-1, 1):
            start = np.array([0.5, 0.97 - 0.86 * share])
            length = 0.44 * (1.0 - share) ** 0.75 * rng.uniform(0.9, 1.06) + 0.05
            needles(start, -np.pi / 2 + hand * rng.uniform(0.85, 1.02), length, 0.62 + 0.25 * share)
    needles(np.array([0.5, 0.97]), -np.pi / 2, 0.9, 0.92)
    save_card(color, cover, size, [PINE_TEXTURE])


def save_card(color, cover, size, paths):
    # Color bleeds out past the leaves, so the filtered edge never shows a dark rim.
    filled = np.asarray(color, np.float32)
    known = np.asarray(cover, np.float32)[..., None] / 255
    total = np.asarray(Image.fromarray((filled * known).astype(np.uint8)).filter(ImageFilter.GaussianBlur(24)), np.float32)
    weight = np.asarray(cover.filter(ImageFilter.GaussianBlur(24)), np.float32)[..., None] / 255
    around = np.where(weight > 0.02, total / np.maximum(weight, 0.02), 150)
    pixels = np.where(known > 0.5, filled, around).clip(0, 255).astype(np.uint8)
    # Apart: resizing RGBA turns the clear pixels black, and the mips speckle the far crowns with it.
    card = Image.fromarray(pixels, "RGB").resize((size, size), Image.LANCZOS)
    card.putalpha(cover.resize((size, size), Image.LANCZOS))
    for path in paths:
        card.save(path, optimize=True)


# ------------------------------------------------------------------ glTF


class Model:
    def __init__(self, path):
        self.path = path
        self.data = json.loads(path.read_text())
        self.blob = (path.parent / self.data["buffers"][0]["uri"]).read_bytes()

    def read(self, index):
        accessor = self.data["accessors"][index]
        view = self.data["bufferViews"][accessor["bufferView"]]
        kind, width = FORMATS[accessor["componentType"]], WIDTHS[accessor["type"]]
        start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        step = view.get("byteStride", np.dtype(kind).itemsize * width)
        rows = np.ndarray((accessor["count"], width), kind, self.blob, start, (step, np.dtype(kind).itemsize))
        rows = rows.copy()
        return rows.astype(np.float32) / np.iinfo(kind).max if accessor.get("normalized") else rows

    def material_of(self, primitive):
        return self.data["materials"][primitive["material"]]["name"]

    def primitives(self):
        for mesh in self.data["meshes"]:
            for primitive in mesh["primitives"]:
                yield mesh, primitive

    def save(self, fresh):
        """fresh: id(primitive) -> dict of arrays that replace what the file had."""
        chunks, views, accessors, offset = [], [], [], 0

        def store(rows, kind, target, bounds=False, normalized=False):
            nonlocal offset
            raw = rows.astype(kind).tobytes()
            raw += b"\0" * (-len(raw) % 4)
            views.append({"buffer": 0, "byteOffset": offset, "byteLength": len(raw), "target": target})
            entry = {
                "bufferView": len(views) - 1,
                "componentType": next(k for k, v in FORMATS.items() if v == kind),
                "count": len(rows),
                "type": next(k for k, v in WIDTHS.items() if v == rows.shape[1]),
            }
            if normalized:
                entry["normalized"] = True
            if bounds:
                entry["min"], entry["max"] = rows.min(0).tolist(), rows.max(0).tolist()
            accessors.append(entry)
            chunks.append(raw)
            offset += len(raw)
            return len(accessors) - 1

        for _, primitive in self.primitives():
            arrays = fresh.get(id(primitive))
            if arrays is None:
                arrays = {name: self.read(index) for name, index in primitive["attributes"].items()}
                arrays["indices"] = self.read(primitive["indices"])
            count = len(arrays["POSITION"])
            primitive["indices"] = store(arrays["indices"].reshape(-1, 1), np.uint32 if count > 65535 else np.uint16, 34963)
            primitive["attributes"] = {
                name: store(
                    np.round(rows[:, :4].clip(0, 1) * 65535) if name == "COLOR_0" else rows,
                    np.uint16 if name == "COLOR_0" else np.float32, 34962, name == "POSITION", name == "COLOR_0",
                )
                for name, rows in arrays.items() if name != "indices"
            }
        blob = b"".join(chunks)
        self.data["bufferViews"], self.data["accessors"] = views, accessors
        self.data["buffers"] = [{"byteLength": len(blob), "uri": self.path.stem + ".bin"}]
        (self.path.parent / (self.path.stem + ".bin")).write_bytes(blob)
        self.path.write_text(json.dumps(self.data, indent=1) + "\n")


# ------------------------------------------------------------------ crowns


def unit(rows):
    return rows / np.maximum(np.linalg.norm(rows, axis=-1, keepdims=True), 1e-6)


def pieces_of(points, faces):
    """Connected parts of a mesh whose equal points are welded."""
    keys = np.unique(np.round(points, 4), axis=0, return_inverse=True)[1].reshape(-1)
    label = np.arange(keys.max() + 1)
    faces = keys[faces.reshape(-1, 3)]
    while True:
        low = label[faces].min(1)
        fresh = label.copy()
        for corner in range(3):
            np.minimum.at(fresh, faces[:, corner], low)
        fresh = fresh[fresh]
        if (fresh == label).all():
            break
        label = fresh
    return [points[label[keys] == part] for part in np.unique(label)]


def clumps_from_cards(centers, count, rng):
    spots = centers[rng.choice(len(centers), count, replace=False)]
    for _ in range(40):
        nearest = np.linalg.norm(centers[:, None] - spots[None], axis=2).argmin(1)
        spots = np.array([centers[nearest == k].mean(0) if (nearest == k).any() else spots[k] for k in range(count)])
    clumps = []
    for k in range(count):
        mine = centers[nearest == k]
        if len(mine) > 3:
            clumps.append((mine.mean(0), np.full(3, np.percentile(np.linalg.norm(mine - mine.mean(0), axis=1), 80) * 1.55)))
    return clumps


def clumps_of(model, count, rng):
    clumps = []
    centers = []
    grown = model.data["asset"].get("extras", {}).get("core_size")
    for _, primitive in model.primitives():
        points = model.read(primitive["attributes"]["POSITION"])
        faces = model.read(primitive["indices"]).reshape(-1)
        if model.material_of(primitive) == CORE_MATERIAL:
            for part in pieces_of(points, faces):
                low, high = part.min(0), part.max(0)
                clumps.append(((low + high) / 2, (high - low) / 2 * (1 / grown if grown else 1.06)))
        elif model.material_of(primitive) in CARD_MATERIALS:
            centers += [part.mean(0) for part in pieces_of(points, faces)]
    if clumps:
        for spot, reach in ADDED_CLUMPS.get(model.path.stem, []):
            # A grown model already has them.
            if all(np.linalg.norm(center - spot) > 0.35 for center, _ in clumps):
                clumps.append((np.array(spot), np.full(3, reach)))
        return clumps
    return clumps_from_cards(np.array(centers), count, rng)


def shade_at(points, clump, crown_low, crown_high, crown_middle, crown_reach):
    """0 deep in the crown and under a clump, 1 on top of the outer ones."""
    center, radii = clump
    way = unit((points - center) / radii)
    lift = np.clip(way[:, 1] * 0.5 + 0.5, 0, 1)
    out = np.clip(np.linalg.norm((points - crown_middle) / crown_reach, axis=1), 0, 1)
    height = np.clip((points[:, 1] - crown_low) / (crown_high - crown_low), 0, 1)
    return (0.16 + 0.84 * lift**1.5) * (0.5 + 0.5 * out**1.5) * (0.62 + 0.38 * height)


def grow(model, color, cards, count, card_share, rng, is_bloom=False):
    clumps = clumps_of(model, count, rng)
    low = min((c - r)[1] for c, r in clumps)
    high = max((c + r)[1] for c, r in clumps)
    ends = np.array([np.min([c - r for c, r in clumps], 0), np.max([c + r for c, r in clumps], 0)])
    middle, reach = ends.mean(0), (ends[1] - ends[0]) / 2
    base = linear(color)
    weight = np.array([np.prod(r) ** (2 / 3) for _, r in clumps])
    share = np.round(cards * weight / weight.sum()).astype(int)
    points, normals, uvs, colors = [], [], [], []

    for index, (center, radii) in enumerate(clumps):
        made, tries = 0, 0
        total = max(int(share[index]), 6)
        while made < total and tries < total * 6:
            step = (tries * 0.7548777) % 1.0
            tries += 1
            y = 1 - 2 * step
            if y < -0.6 and rng.random() < 0.2:
                continue
            turn = tries * 0.5698403 * 2 * np.pi
            flat = np.sqrt(max(1 - y * y, 0))
            way = unit(np.array([flat * np.cos(turn), y, flat * np.sin(turn)]) + rng.normal(size=3) * 0.12)
            spot = center + way * radii * rng.uniform(0.78, 0.98)
            # Buried in a neighbour: nobody would see it.
            if any(k != index and np.linalg.norm((spot - c) / r) < 0.64 for k, (c, r) in enumerate(clumps)):
                continue
            made += 1
            face = unit(way + rng.normal(size=3) * 0.42)
            side = unit(np.cross(face, rng.normal(size=3)))
            up = np.cross(face, side)
            size = card_share * radii.mean() * rng.uniform(0.85, 1.2)
            corner = np.arange(6) * np.pi / 3
            ring = np.stack([np.cos(corner), np.sin(corner)], 1) * 1.155
            card = spot + size * (ring[:, :1] * side + ring[:, 1:] * up)
            points.append(card)
            normals.append(unit(0.78 * unit((card - center) / radii) + 0.22 * unit((card - middle) / reach) + 0.25 * face))
            uvs.append(0.5 + ring * 0.5 * 0.985)
            tone = shade_at(card, (center, radii), low, high, middle, reach) * rng.uniform(0.88, 1.12)
            cool = np.clip(1 - tone, 0, 1)[:, None] * np.array([-0.35, -0.05, 0.35]) + 1
            # Blossom is thin and lit through: its shade stays pink, never wine red.
            low_light, gain = (0.72, 0.62) if is_bloom else (0.36, 1.3)
            cool = cool * 0.4 + 0.6 if is_bloom else cool
            colors.append(base * (low_light + gain * tone[:, None]) * cool)

    amount = len(points)
    fan = np.array([0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 5])
    leaves = pack(np.concatenate(points), np.concatenate(normals), np.concatenate(uvs), np.concatenate(colors),
                  (np.arange(amount)[:, None] * 6 + fan).reshape(-1))
    return leaves, grow_cores(clumps, base * (2.0 if is_bloom else 1.0), (low, high, middle, reach), rng)


def grow_cores(clumps, base, crown, rng):
    ball, faces = icosphere()
    points, normals, colors, indices = [], [], [], []
    for number, clump in enumerate(clumps):
        center, radii = clump
        wobble = 1 + 0.05 * np.sin(ball @ rng.normal(size=3) * 3.1 + rng.uniform(0, 6))[:, None]
        rows = center + ball * radii * CORE_SIZE * wobble
        tone = shade_at(rows, clump, *crown)[:, None]
        points.append(rows)
        normals.append(ball)
        colors.append(base * CORE_SHARE * (0.3 + 0.95 * tone) * np.array([0.72, 0.96, 1.2]))
        indices.append(faces + number * len(ball))
    rows = np.concatenate(points)
    return pack(rows, np.concatenate(normals), np.zeros((len(rows), 2)), np.concatenate(colors), np.concatenate(indices))


def icosphere():
    t = (1 + 5**0.5) / 2
    points = [unit(np.array(p, float)) for p in [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]]
    faces = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    known, split = {}, []

    def half(a, b):
        key = (min(a, b), max(a, b))
        if key not in known:
            points.append(unit(points[a] + points[b]))
            known[key] = len(points) - 1
        return known[key]

    for a, b, c in faces:
        ab, bc, ca = half(a, b), half(b, c), half(c, a)
        split += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]
    return np.array(points), np.array(split)


def pack(points, normals, uvs, colors, indices):
    alpha = np.ones((len(points), 1))
    return {
        "POSITION": np.asarray(points, np.float32),
        "NORMAL": np.asarray(unit(np.asarray(normals)), np.float32),
        "TEXCOORD_0": np.asarray(uvs, np.float32),
        "COLOR_0": np.concatenate([np.asarray(colors), alpha], 1).clip(0, 1).astype(np.float32),
        "indices": np.asarray(indices).reshape(-1),
    }


def spine_of(bark):
    """The middle of a trunk that bends: heights, and its x and z at each of them."""
    heights = np.arange(0.3, bark[:, 1].max(), 0.4)
    middles = [np.median(bark[np.abs(bark[:, 1] - height) < 0.35][:, [0, 2]], axis=0) for height in heights]
    return heights, np.array(middles)


def grow_pine(color, tiers, reach, low, bark, rng):
    """Tiers of drooping branches around the trunk, wide at the foot and pointed on top."""
    heights, middles = spine_of(bark)
    high = bark[:, 1].max() + 0.45
    base = linear(color)
    points, normals, uvs, colors, indices = [], [], [], [], []
    for tier in range(tiers):
        share = tier / (tiers - 1)
        root = low + (high - low) * (0.06 + 0.86 * share**0.92)
        length = reach * (1 - share) ** 0.85 + 0.32
        trunk = np.array([np.interp(root, heights, middles[:, 0]), 0, np.interp(root, heights, middles[:, 1])])
        branches = max(5, round(10 - 4 * share))
        for branch in range(branches):
            turn = (branch + 0.5 * (tier % 2) + rng.normal() * 0.12) * 2 * np.pi / branches
            out = np.array([np.cos(turn), 0, np.sin(turn)])
            side = np.array([-out[2], 0, out[0]])
            long = length * rng.uniform(0.86, 1.1)
            wide = long * 0.46 + 0.14
            droop = (0.62 + 0.12 * (1 - share)) * rng.uniform(0.85, 1.15)
            start = len(points)
            for step in range(3):
                along = step / 2
                spot = np.array([0, root + 0.12 * long * along - droop * long * along**1.4, 0]) + out * long * along
                for hand in (-1, 0, 1):
                    # The branch sags at its sides like a roof.
                    sag = -abs(hand) * wide * 0.5
                    points.append(trunk + spot + side * hand * wide + np.array([0, sag, 0]))
                    normals.append(unit(out * 0.85 + np.array([0, 0.6, 0]) + side * hand * 0.5))
                    uvs.append((0.5 + hand * 0.49, 0.985 - 0.97 * along))
                    tone = 0.26 + 0.72 * along**0.9 + 0.1 * share
                    cool = np.array([1 - 0.3 * (1 - tone), 1.0, 1 + 0.35 * (1 - tone)])
                    colors.append(base * tone * 1.25 * cool * rng.uniform(0.95, 1.05))
            for step in range(2):
                for hand in range(2):
                    a = start + step * 3 + hand
                    indices += [a, a + 1, a + 3, a + 1, a + 4, a + 3]
    return pack(np.array(points), np.array(normals), np.array(uvs), np.array(colors), np.array(indices))


def core_primitive(model, mesh):
    names = [m["name"] for m in model.data["materials"]]
    if CORE_MATERIAL not in names:
        model.data["materials"].append({"name": CORE_MATERIAL, "doubleSided": False, "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.9}})
        names.append(CORE_MATERIAL)
    primitive = {"attributes": {}, "indices": 0, "material": names.index(CORE_MATERIAL)}
    mesh["primitives"].append(primitive)
    return primitive


def main():
    wanted = [a for a in sys.argv[1:] if not a.startswith("--")]
    if "--textures" in sys.argv:
        paint_leaf_cluster()
        paint_pine_branch()
    for path, (color, cards, count, size) in MODELS.items():
        if wanted and path.stem not in wanted:
            continue
        model, fresh = Model(path), {}
        rng = np.random.default_rng(sum(path.stem.encode()))
        leaves, cores = grow(model, color, cards, count, size, rng, "bloom" in path.stem)
        parts = list(model.primitives())
        for _, primitive in parts:
            if model.material_of(primitive) in CARD_MATERIALS:
                fresh[id(primitive)] = leaves
                owner = _
            elif model.material_of(primitive) == CORE_MATERIAL:
                fresh[id(primitive)] = cores
        if not any(model.material_of(p) == CORE_MATERIAL for _, p in parts):
            fresh[id(core_primitive(model, owner))] = cores
        model.data["asset"]["extras"] = {"core_size": CORE_SIZE}
        model.save(fresh)
        print(path.stem, "cards", len(leaves["POSITION"]) // 6, "cores", len(cores["POSITION"]) // 42)
    for path, (color, tiers, reach, low) in PINES.items():
        if wanted and path.stem not in wanted:
            continue
        model = Model(path)
        rng = np.random.default_rng(sum(path.stem.encode()))
        fresh = {}
        bark = [model.read(p["attributes"]["POSITION"]) for _, p in model.primitives() if model.material_of(p) != PINE_MATERIAL]
        for _, primitive in model.primitives():
            if model.material_of(primitive) == PINE_MATERIAL:
                fresh[id(primitive)] = grow_pine(color, tiers, reach, low, np.concatenate(bark), rng)
                print(path.stem, "triangles", len(fresh[id(primitive)]["indices"]) // 3)
        model.save(fresh)


if __name__ == "__main__":
    main()
