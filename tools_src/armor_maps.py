"""Tiling maps of the warrior's iron, cloth and leather, and of his shield, and how they enter a GLB that has none
(build_living_armor_warrior.py). All drawn here with NumPy and Pillow from seeded noise: no photo, no third-party art.
"""

import io
import json
import math
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIZE = 512


def cloud(low: float, high: float, seed: int, size: int = SIZE) -> np.ndarray:
    """Noise that repeats at the edges, with only the detail between `low` and `high` waves per tile."""
    rng = np.random.default_rng(seed)
    waves = np.hypot(*np.meshgrid(np.fft.fftfreq(size, 1.0 / size), np.fft.fftfreq(size, 1.0 / size)))
    kept = np.fft.fft2(rng.standard_normal((size, size))) * ((waves >= low) & (waves <= high)) / np.maximum(waves, 1.0)
    made = np.fft.ifft2(kept).real

    return made / made.std()


def strokes(count: int, reach: tuple, seed: int, slant: float = math.pi) -> np.ndarray:
    """Fine scratches, 0 to 1, that go on from one side of the tile to the other."""
    rng = np.random.default_rng(seed)
    sheet = Image.new("L", (SIZE * 3, SIZE * 3), 0)
    pen = ImageDraw.Draw(sheet)

    for _ in range(count):
        x, y, turn = rng.uniform(0, SIZE), rng.uniform(0, SIZE), rng.uniform(-slant / 2, slant / 2)
        length, tone = rng.uniform(*reach), int(rng.uniform(70, 255))

        for across in range(3):
            for down in range(3):
                start = (x + across * SIZE, y + down * SIZE)
                pen.line([start, (start[0] + length * math.cos(turn), start[1] + length * math.sin(turn))], fill=tone)

    return np.asarray(sheet.filter(ImageFilter.GaussianBlur(0.5)).crop((SIZE, SIZE, SIZE * 2, SIZE * 2)), float) / 255.0


def relief(height: np.ndarray, strength: float) -> Image.Image:
    """The normal map (OpenGL, +Y up) of a height that repeats."""
    across = (np.roll(height, 1, 1) - np.roll(height, -1, 1)) * strength
    down = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    normal = np.dstack((across, down, np.ones_like(height)))
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)

    return Image.fromarray(np.uint8(np.clip(normal * 127.5 + 127.5, 0, 255)))


def picture(values: np.ndarray) -> Image.Image:
    return Image.fromarray(np.uint8(np.clip(values, 0.0, 1.0) * 255.0))


def packed(rough: np.ndarray, metal: np.ndarray) -> Image.Image:
    """glTF keeps roughness in green and metalness in blue."""
    return picture(np.dstack((np.ones_like(rough), rough, metal)))


def iron() -> dict:
    """Hammered plate: shallow blows, scratches bright at the bottom, rust that sits in the pits."""
    blows, grain, stain = cloud(5, 16, 11), cloud(70, 200, 12), cloud(3, 40, 13)
    cuts = strokes(260, (12, 110), 14)
    pits = np.clip(cloud(24, 90, 15) - 1.5, 0.0, 1.0)
    rust = np.clip((stain - 1.25) * 1.2, 0.0, 1.0) * (0.65 + 0.35 * np.clip(grain, -1, 1))
    height = blows * 0.50 + grain * 0.04 - pits * 0.35 - cuts * 0.40 + rust * 0.15
    tone = 0.78 + 0.045 * blows + 0.02 * grain + cuts * 0.18 - pits * 0.14
    color = tone[..., None] * np.array((0.97, 0.98, 1.0))
    color = color * (1.0 - rust[..., None]) + rust[..., None] * np.array((0.62, 0.38, 0.23)) * (0.8 + 0.15 * grain[..., None])
    rough = 0.50 + 0.04 * blows - cuts * 0.10 + pits * 0.12 + rust * 0.35

    return {"color": picture(color), "normal": relief(height, 1.5), "surface": packed(rough, 1.0 - rust * 0.85)}


def damask() -> dict:
    """Heavy wool with the lozenge of the keep woven in, tone on tone, and the threads showing."""
    y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    warp = np.sin(x * math.tau * 128) * 0.5 + np.sin(y * math.tau * 128) * 0.5
    far = np.abs((x * 4 + 0.5 * (np.floor(y * 4) % 2)) % 1.0 - 0.5) + np.abs((y * 4) % 1.0 - 0.5)
    ring = np.exp(-(((far - 0.36) / 0.030) ** 2)) + np.exp(-((far / 0.10) ** 2)) + 0.6 * np.exp(-(((far - 0.24) / 0.014) ** 2))
    worn = np.clip(cloud(3, 14, 21) * 0.5 + 0.5, 0.0, 1.0)
    dirt = cloud(2, 9, 22)
    woven = np.clip(ring, 0.0, 1.0) * (0.35 + 0.65 * worn)
    tone = 0.66 + 0.05 * warp + 0.06 * dirt + 0.05 * cloud(40, 160, 23)
    color = tone[..., None] * np.ones(3) + woven[..., None] * np.array((0.30, 0.22, 0.10))

    return {
        "color": picture(color),
        "normal": relief(warp * 0.35 + woven * 1.3 + cloud(6, 30, 24) * 0.25, 0.9),
        "surface": packed(0.93 - woven * 0.22, np.zeros_like(x)),
    }


def hide() -> dict:
    grain, folds = cloud(50, 130, 31), cloud(6, 22, 32)
    tone = 0.80 + 0.07 * folds + 0.05 * grain

    return {"color": picture(tone[..., None] * np.ones(3)), "normal": relief(np.abs(grain) * -0.5 + folds * 0.4, 0.9), "surface": packed(0.72 + 0.07 * grain, np.zeros_like(tone))}


def smaller(maps: dict) -> dict:
    """Half the side, for what is small on the screen."""
    return {name: image.resize((SIZE // 2, SIZE // 2), Image.Resampling.LANCZOS) for name, image in maps.items()}


def painted_board() -> dict:
    """The face of the oath shield: a red field, the gold lozenge, boards under the paint and blows across it."""
    y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    board = np.minimum((x * 5) % 1.0, 1.0 - (x * 5) % 1.0)
    seams = np.exp(-((board / 0.03) ** 2))
    veins = np.sin((x * 60 + cloud(2, 8, 41) * 0.9) * math.tau) * 0.5 + 0.5
    far = np.abs(x - 0.5) / 0.30 + np.abs(y - 0.44) / 0.33
    gold = np.clip(1.0 - np.abs(far - 0.88) / 0.10, 0.0, 1.0) ** 0.4 + (far < 0.42)
    edge = np.maximum(np.abs(x - 0.5) * 2.0, np.abs(y - 0.5) * 2.0)
    cuts = strokes(70, (30, 190), 42, 2.2)
    bare = np.clip((cloud(5, 60, 43) - 1.15 + np.clip(edge - 0.72, 0, 1) * 3.2) * 1.8 + cuts * 1.3, 0.0, 1.0)
    wood = (0.55 + 0.25 * veins)[..., None] * np.array((0.42, 0.28, 0.17))
    field = (0.78 + 0.07 * cloud(3, 30, 44))[..., None] * np.array((0.36, 0.045, 0.035))
    paint = field * (1.0 - np.clip(gold, 0, 1)[..., None]) + np.clip(gold, 0, 1)[..., None] * np.array((0.66, 0.47, 0.17)) * (0.85 + 0.08 * cloud(8, 60, 45))[..., None]
    color = paint * (1.0 - bare[..., None]) + wood * bare[..., None]
    color *= (1.0 - 0.55 * seams)[..., None]

    return {
        "color": picture(np.sqrt(np.clip(color, 0, 1))),
        "normal": relief(-seams * 1.6 - cuts * 1.2 - bare * 0.5 + np.clip(gold, 0, 1) * 1.4 + veins * 0.12, 1.1),
        "surface": packed(0.62 + 0.25 * bare - 0.2 * np.clip(gold, 0, 1) * (1 - bare), np.clip(gold, 0, 1) * (1 - bare) * 0.7),
    }


def dress(path: Path, wear: dict) -> None:
    """Puts maps in the GLB: wear = material name -> (maps, normal scale). The factors already there stay."""
    data = path.read_bytes()
    size = struct.unpack("<I", data[12:16])[0]
    told, blob = json.loads(data[20 : 20 + size]), bytearray(data[28 + size :])
    told["samplers"] = [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}]
    told["images"], told["textures"], known = [], [], {}

    def add(image: Image.Image, name: str) -> dict:
        if id(image) not in known:
            kept = io.BytesIO()
            image.save(kept, "PNG", optimize=True)
            blob.extend(b"\0" * (-len(blob) % 4))
            told["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(kept.getvalue())})
            blob.extend(kept.getvalue())
            told["images"].append({"name": name, "mimeType": "image/png", "bufferView": len(told["bufferViews"]) - 1})
            told["textures"].append({"sampler": 0, "source": len(told["images"]) - 1})
            known[id(image)] = len(told["textures"]) - 1

        return {"index": known[id(image)]}

    for look in told["materials"]:
        if look["name"] in wear:
            maps, depth = wear[look["name"]]
            surface = look.setdefault("pbrMetallicRoughness", {})
            surface["baseColorTexture"] = add(maps["color"], look["name"] + "_color")
            surface["metallicRoughnessTexture"] = add(maps["surface"], look["name"] + "_surface")
            look["normalTexture"] = {**add(maps["normal"], look["name"] + "_normal"), "scale": depth}

    blob.extend(b"\0" * (-len(blob) % 4))
    told["buffers"][0]["byteLength"] = len(blob)
    text = json.dumps(told, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    path.write_bytes(
        struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(blob)) + struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(blob), b"BIN\0") + bytes(blob)
    )
