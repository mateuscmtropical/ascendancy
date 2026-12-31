"""Pinta musgo e a sombra do pé nos troncos da mata, na cor dos vértices: nada a mais para desenhar.

    python3 tools_src/moss_trunks.py            # as árvores e os pinheiros de art/nature
    python3 tools_src/moss_trunks.py ARQUIVO... # só estes (depois de refazer um modelo)

O musgo sobe do chão pelo lado da sombra e deita nas raízes e nos galhos virados para cima. A cor de
antes (só claro e escuro) fica guardada no alfa, que a casca opaca não usa: rodar outra vez dá o
mesmo arquivo. A textura da casca é laranja: a cor do musgo já vem dividida pela média dela."""

import json
import sys
import zlib
from pathlib import Path

import numpy as np
from PIL import Image

NATURE = Path(__file__).resolve().parent.parent / "art/nature"
BARK = "Bark_NormalTree"
MARK = "mossy"
MOSS = np.array([0.088, 0.21, 0.035])
MOSS_SHADE = np.array([0.045, 0.125, 0.035])
# O pé do tronco na sombra da relva: um verde-escuro que o prende ao chão.
FOOT_TINT = np.array([0.82, 0.86, 0.82])
FOOT_HEIGHT = 0.5
# Até onde o musgo sobe, em metros, do lado do sol e do lado da sombra.
CLIMB = (0.3, 1.15)
SHADED_SIDE = np.array([-0.55, -0.83])
MOST = 0.8
# A luz gravada no modelo desce a um quarto no pé: somada à sombra do jogo, o tronco ficava preto.
LEAST_LIGHT = 0.55


def column(document: dict, blob: bytearray, index: int, kind: str, width: int) -> np.ndarray:
    accessor = document["accessors"][index]
    view = document["bufferViews"][accessor["bufferView"]]
    row = np.dtype(kind).itemsize * width

    return np.ndarray(
        (accessor["count"], width), kind, blob, view.get("byteOffset", 0) + accessor.get("byteOffset", 0),
        (view.get("byteStride", row), np.dtype(kind).itemsize),
    )


def ripple(points: np.ndarray, scale: float) -> np.ndarray:
    """Ruído liso de 0 a 1 feito de ondas tortas."""
    x, y, z = (points * scale).T
    waves = np.sin(x * 2.1 + 1.7 * np.sin(z * 1.3 + y)) + np.sin(z * 2.4 + 1.5 * np.sin(y * 1.7 - x)) + np.sin(y * 1.9 + x - z)

    return np.clip(waves / 6.0 + 0.5, 0.0, 1.0)


def step(low: float, high: float, value: np.ndarray) -> np.ndarray:
    share = np.clip((value - low) / (high - low), 0.0, 1.0)

    return share * share * (3.0 - 2.0 * share)


def paint(points: np.ndarray, normals: np.ndarray, light: np.ndarray, average: np.ndarray) -> np.ndarray:
    light = LEAST_LIGHT + (1.0 - LEAST_LIGHT) * light
    height = np.maximum(points[:, 1], 0.0)
    shaded = step(-0.5, 0.8, normals[:, [0, 2]] @ SHADED_SIDE)
    rough = ripple(points, 2.6) * 0.6 + ripple(points, 7.0) * 0.4
    climb = CLIMB[0] + (CLIMB[1] - CLIMB[0]) * shaded * (0.5 + rough)
    moss = step(0.32, 0.55, rough + 0.75 * (1.0 - height / climb) - 0.35)
    lying = step(0.45, 0.85, normals[:, 1]) * step(0.35, 0.6, rough)
    moss = np.maximum(moss, lying * 0.8)[:, None] * MOST
    green = (MOSS_SHADE + (MOSS - MOSS_SHADE) * step(0.3, 0.7, rough)[:, None]) / average
    foot = (1.0 - step(0.0, FOOT_HEIGHT, height))[:, None]
    bark = light[:, None] * (1.0 + (FOOT_TINT - 1.0) * foot)

    return np.clip(bark * (1.0 - moss) + green * light[:, None] * (1.0 - 0.15 * foot) * moss, 0.0, 1.0)


def moss(path: Path, average: np.ndarray) -> int:
    document = json.loads(path.read_text(encoding="utf-8"))
    store = path.parent / document["buffers"][0]["uri"]
    blob = bytearray(store.read_bytes())
    count = 0

    for surface in (surface for mesh in document["meshes"] for surface in mesh["primitives"]):
        material = document["materials"][surface["material"]]

        if material["name"] != BARK:
            continue

        attributes = surface["attributes"]
        colors = column(document, blob, attributes["COLOR_0"], "u2", 4)
        light = colors[:, 3 if MARK in material.get("extras", {}) else 0] / 65535.0
        painted = paint(
            column(document, blob, attributes["POSITION"], "f4", 3).astype(float),
            column(document, blob, attributes["NORMAL"], "f4", 3).astype(float), light, average,
        )
        colors[:, :3] = np.round(painted * 65535.0)
        colors[:, 3] = np.round(light * 65535.0)
        # A soma da pintura fica no .gltf: o Godot não olha o .bin, e sem isto não importa de novo.
        material.setdefault("extras", {})[MARK] = zlib.crc32(colors.tobytes())
        count += len(colors)

    store.write_bytes(bytes(blob))
    path.write_text(json.dumps(document, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")

    return count


def main() -> None:
    paths = [Path(name) for name in sys.argv[1:]] or sorted([*NATURE.glob("CommonTree_*.gltf"), *NATURE.glob("Pine_*.gltf")])
    picture = np.asarray(Image.open(NATURE / f"{BARK}.png").convert("RGB")) / 255.0
    average = np.where(picture <= 0.04045, picture / 12.92, ((picture + 0.055) / 1.055) ** 2.4).mean((0, 1))

    for path in paths:
        print(path.name, moss(path, average))


if __name__ == "__main__":
    main()
