"""The surfaces of Westfold: art/westfold/T_westfold_<iron|straw|sack>_BaseColor.png, _Normal.png and _ORM.png (occlusion,
roughness, metal). Every tile wraps. The colours are near white and only darken: the hue comes from the vertex colours.

Iron: rust comes off in flat scales, one under the other, with pits between; the scales are the level lines of a soft
noise. Straw: three layers of long strands, each combed a little aside, the high ones over the low. Sack: a coarse plain
weave, threads of uneven thickness.

    python tools_src/bake_westfold_looks.py"""

import math
import struct
import zlib
from pathlib import Path

import numpy as np

SIDE = 1024
FOLDER = Path(__file__).resolve().parents[1] / "art" / "westfold"
SCALES = 7
THREADS = 64
dice = np.random.default_rng(64)


def waves() -> tuple:
    line = np.fft.fftfreq(SIDE, 1.0 / SIDE)

    return line[None, :], line[:, None]


def field(power: np.ndarray) -> np.ndarray:
    """Noise that tiles, about 0 to 1, made of the waves `power` lets through."""
    made = np.fft.ifft2(np.fft.fft2(dice.normal(size=(SIDE, SIDE))) * power).real
    made = (made - made.mean()) / made.std()

    return np.clip(made * 0.22 + 0.5, 0.0, 1.0)


def cloud(low: float, high: float, slope: float = 1.0) -> np.ndarray:
    reach = np.hypot(*waves())

    return field(np.where((reach >= low) & (reach <= high), 1.0 / np.maximum(reach, 1.0) ** slope, 0.0))


def strands(low: float, high: float, lean: float, stray: float) -> np.ndarray:
    """Long threads down the picture, `lean` aside."""
    across, down = waves()

    return field(np.where((np.abs(across) >= low) & (np.abs(across) <= high) & (np.abs(down - across * lean) <= stray), 1.0, 0.0))


def write(path: Path, pixels: np.ndarray) -> None:
    if "iron" not in path.name:  # small tiles: half the side already has a pixel a millimetre or two
        pixels = pixels.reshape(SIDE // 2, 2, SIDE // 2, 2, 3).mean(axis=(1, 3))

    rows = b"".join(b"\0" + row.tobytes() for row in (np.clip(pixels, 0.0, 1.0) * 255.0).round().astype(np.uint8))
    chunk = lambda kind, data: struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))  # noqa: E731
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", *pixels.shape[1::-1], 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))


def save(name: str, height: np.ndarray, tone: np.ndarray, shade: np.ndarray, rough: np.ndarray, metal: np.ndarray, steep: float) -> None:
    """height in tiles; `tone` is grey, or three layers of colour."""
    rise_x = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * SIDE * steep
    rise_y = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * SIDE * steep
    normal = np.dstack([-rise_x, rise_y, np.ones_like(rise_x)])
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    write(FOLDER / f"T_westfold_{name}_BaseColor.png", tone if tone.ndim == 3 else np.dstack([tone] * 3))
    write(FOLDER / f"T_westfold_{name}_Normal.png", normal * 0.5 + 0.5)
    write(FOLDER / f"T_westfold_{name}_ORM.png", np.dstack([shade, rough, metal]))
    print(f"BAKED {name}: rough {rough.mean():.2f} metal {metal.mean():.2f} tone {tone.mean():.2f}")


def iron() -> None:
    steps = (cloud(2, 40, 1.5) + 0.1 * (cloud(20, 160, 0.6) - 0.5)) * SCALES
    level, inside = np.floor(steps), np.mod(steps, 1.0)
    lip = np.clip(inside / 0.16, 0.0, 1.0)  # each scale is thin at its edge and stands over the next
    pits = np.clip((0.23 - cloud(26, 110, 0.4)) / 0.1, 0.0, 1.0) * np.clip((cloud(2, 9) - 0.35) / 0.2, 0.0, 1.0)
    grain = cloud(90, 400, 0.0)
    height = (level + 0.75 * lip) * 0.016 + grain * 0.0022 - pits * 0.017
    tone = 0.74 + 0.05 * np.mod(level * 2.6, 1.7) + 0.1 * (grain - 0.5) - 0.24 * (1.0 - lip) - 0.3 * pits
    warm = np.dstack([tone, tone * (0.985 - 0.05 * pits), tone * (0.965 - 0.09 * pits)])
    worn = np.clip((np.mod(level * 1.7, 1.0) - 0.45) / 0.4, 0.0, 1.0) * lip * (1.0 - pits)  # scales rubbed to the metal
    rough = 0.86 - 0.34 * worn + 0.16 * (grain - 0.5)
    save("iron", height, warm, 1.0 - 0.35 * (1.0 - lip) - 0.5 * pits, rough, 0.18 + 0.5 * worn, 0.05)


def straw() -> None:
    low, middle, high = (strands(18, 90, lean, 5.0) for lean in (0.0, 0.09, -0.07))
    over = np.maximum(np.maximum(low - 0.14, middle - 0.06), high)
    height = np.clip((over - 0.35) / 0.5, 0.0, 1.0)
    husk = strands(1, 24, 0.0, 2.0)  # whole wisps paler or darker than the next
    tone = 0.62 + 0.36 * height + 0.18 * (husk - 0.5) + 0.05 * (cloud(60, 300, 0.0) - 0.5)
    save("straw", height * 0.012, np.dstack([tone, tone * 0.985, tone * 0.94]), 0.55 + 0.45 * height, 0.92 - 0.24 * height, np.zeros_like(tone), 0.35)


def sack() -> None:
    row, column = np.mgrid[0:SIDE, 0:SIDE] / SIDE * THREADS * math.pi
    wander = (cloud(2, 14) - 0.5) * 1.1
    warp, weft = np.abs(np.sin(column + wander)), np.abs(np.sin(row + wander))
    over = np.sin(column + wander) * np.sin(row + wander) > 0.0  # one over, one under
    fuzz = cloud(120, 480, 0.0) - 0.5
    height = np.where(over, warp ** 0.6 * (0.45 + 0.55 * weft), weft ** 0.6 * (0.45 + 0.55 * warp))
    slub = cloud(3, 40, 0.8) - 0.5
    tone = 0.6 + 0.34 * height + 0.22 * slub + 0.12 * fuzz
    save("sack", (height + 0.2 * fuzz) * 0.0035, tone, 0.6 + 0.4 * height, 0.97 - 0.12 * height, np.zeros_like(tone), 0.5)


def main() -> None:
    FOLDER.mkdir(parents=True, exist_ok=True)
    iron()
    straw()
    sack()


if __name__ == "__main__":
    main()
