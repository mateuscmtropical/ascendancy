"""Desenha as texturas do FlatFinish (tinta pincelada e metal batido, que emendam nas bordas, e o
brilho das texturas da vila que só tinham cor e relevo) e as guarda como .res do Godot. Uso: python tools_src/make_flat_finish.py <godot>"""
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "art/materials/finish"
SIZE = 512
TOWN = ROOT / "art/town/textures"
# textura da vila -> quanto o brilho varia: telha e ardósia polidas pela chuva mais que o reboco
COLOURS = {
    "Sandstone": 0.07, "TownStone": 0.07, "TownBrick": 0.07, "CathedralStone": 0.07, "TownPlaster": 0.04, "RockTrim": 0.07,
    "CathedralTrim": 0.07, "WoodTrim": 0.08, "BoardWall": 0.08, "RoundTiles": 0.10, "SlateTiles": 0.10,
}
SAVER = """extends SceneTree
func _init() -> void:
	for path in OS.get_cmdline_user_args():
		var image: Image = Image.load_from_file(path)
		var is_normal: bool = path.contains("normal")
		image.convert(Image.FORMAT_RGB8 if is_normal else Image.FORMAT_L8)
		image.generate_mipmaps(is_normal)
		var out: String = "res://art/materials/finish/%s.res" % path.get_file().get_basename()
		assert(ResourceSaver.save(ImageTexture.create_from_image(image), out, 32) == OK)
	quit()
"""


def noise(rng, wide: float, tall: float) -> np.ndarray:
    """Ruído que emenda: branco filtrado em frequência, com manchas de wide x tall pontos."""
    white = np.fft.fft2(rng.standard_normal((SIZE, SIZE)))
    fy, fx = np.meshgrid(np.fft.fftfreq(SIZE), np.fft.fftfreq(SIZE), indexing="ij")
    kept = np.real(np.fft.ifft2(white * np.exp(-((fx * wide) ** 2 + (fy * tall) ** 2) * 6.0)))
    return (kept - kept.mean()) / kept.std()


def dents(rng, count: int) -> np.ndarray:
    """Marcas de martelo: distância ao ponto mais perto, emendando."""
    spots = rng.random((count, 2)) * SIZE
    y, x = np.mgrid[0:SIZE, 0:SIZE]
    near = np.full((SIZE, SIZE), 1e9)
    for sy, sx in spots:
        dy = np.minimum(abs(y - sy), SIZE - abs(y - sy))
        dx = np.minimum(abs(x - sx), SIZE - abs(x - sx))
        near = np.minimum(near, dx * dx + dy * dy)
    return np.sqrt(near) / np.sqrt(near).max()


def save(folder: Path, name: str, height: np.ndarray, strength: float, rough: np.ndarray) -> list:
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    normal = np.dstack([-dx, dy, np.ones_like(dx)])
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    pictures = {"normal": (normal * 0.5 + 0.5) * 255, "roughness": np.clip(rough, 0, 1) * 255}
    paths = []
    for kind, pixels in pictures.items():
        paths.append(str(folder / f"{name}_{kind}.png"))
        Image.fromarray(np.round(pixels).astype(np.uint8)).save(paths[-1])
    return paths


def roughness_of(folder: Path, name: str, swing: float) -> str:
    """O brilho que a cor conta: o claro é o alto, gasto e mais liso; a fresta escura é fosca. Só o
    detalhe conta: a mancha grande da pintura sai fora."""
    grey = Image.open(TOWN / f"T_{name}_BaseColor.png").convert("L").resize((SIZE, SIZE), Image.LANCZOS)
    broad = np.asarray(grey.filter(ImageFilter.GaussianBlur(SIZE / 16)), dtype=float)
    detail = np.asarray(grey, dtype=float) - broad
    rough = 0.88 - swing * np.clip(detail / max(detail.std(), 1e-3), -1.6, 2.5)
    path = folder / f"T_{name}_roughness.png"
    Image.fromarray(np.round(np.clip(rough, 0, 1) * 255).astype(np.uint8)).save(path)
    return str(path)


def main() -> None:
    rng = np.random.default_rng(63)
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as folder:
        folder = Path(folder)
        strokes = noise(rng, 60, 5) + 0.5 * noise(rng, 110, 16) + 0.3 * noise(rng, 4, 4)
        paths = save(folder, "paint", strokes, 0.8, 0.88 + 0.05 * strokes + 0.03 * noise(rng, 90, 90))
        beaten = dents(rng, 170)
        scratches = noise(rng, 90, 2.5)
        worn = noise(rng, 70, 70)
        paths += save(folder, "metal", beaten * 5 + 0.12 * scratches, 1.6, 0.8 + 0.08 * worn + 0.06 * scratches)
        paths += [roughness_of(folder, name, swing) for name, swing in COLOURS.items()]
        saver = folder / "saver.gd"
        saver.write_text(SAVER)
        subprocess.run([sys.argv[1], "--headless", "--path", str(ROOT), "-s", str(saver), "--", *paths], check=True)


main()
