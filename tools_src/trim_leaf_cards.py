"""Apara a borda vazia dos cartões de folha das árvores e moitas de art/nature (direto no glTF).

A folha ocupa só o miolo da textura; o resto do cartão é alfa 0 e mesmo assim passa pela placa em
cada uma das dezenas de camadas da copa. Cada cartão encolhe até a caixa do que é visível na
textura, com posição, normal, UV e cor acompanhando: a imagem fica igual e ~20% da área some.

Uso (na raiz do projeto): python tools_src/trim_leaf_cards.py
Rodar de novo não muda nada: o que já está dentro da caixa fica.
"""

import json
from pathlib import Path

import numpy as np
from PIL import Image

NATURE = Path("art/nature")
MODELS = [f"CommonTree_{number}" for number in range(1, 6)] + ["Bush_Common", "Bush_Common_Flowers"]
LEAF_MATERIALS = {"Leaves_NormalTree", "Leaves_TwistedTree"}
# Folga em volta da folha: de longe o mipmap espalha o alfa para fora dela.
MIP_MARGIN = 0.02
# Todos os cartões do kit têm os cantos na mesma ordem: vizinho de cada um na horizontal e na vertical.
EDGE_NEIGHBORS = {0: [1, 0, 3, 2], 1: [3, 2, 1, 0]}
COMPONENT_TYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
COMPONENT_COUNTS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def accessor_view(document, data, index):
    accessor = document["accessors"][index]
    view = document["bufferViews"][accessor["bufferView"]]
    width = COMPONENT_COUNTS[accessor["type"]]
    kind = COMPONENT_TYPES[accessor["componentType"]]
    start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)

    assert view.get("byteStride", 0) in (0, width * kind().itemsize), "dados intercalados"

    return np.frombuffer(data, kind, accessor["count"] * width, start).reshape(-1, width)


def visible_box(image_path):
    alpha = np.asarray(Image.open(image_path).convert("RGBA"))[:, :, 3]
    rows, columns = np.where(alpha > 0)
    size = np.array([alpha.shape[1], alpha.shape[0]])
    low = np.array([columns.min(), rows.min()]) / size - MIP_MARGIN
    high = np.array([columns.max() + 1, rows.max() + 1]) / size + MIP_MARGIN

    return low.clip(0, 1), high.clip(0, 1)


def pull_corners(views, corners, tile, axis, box):
    """Leva cada canto que passa da caixa, pela borda do cartão, até a linha dela neste eixo."""
    uv = views["TEXCOORD_0"][corners][:, :, axis] - tile[:, :, axis]
    neighbors = EDGE_NEIGHBORS[axis]
    beyond = uv - uv.clip(box[0][axis], box[1][axis])
    run = uv - uv[:, neighbors]
    share = np.divide(beyond, run, out=np.zeros_like(run), where=np.abs(run) > 1e-4)

    for name, view in views.items():
        old = view[corners].astype(np.float64)
        new = old + (old[:, neighbors] - old) * share[:, :, None]

        if name == "NORMAL":
            new /= np.linalg.norm(new, axis=2, keepdims=True).clip(1e-6)

        view[corners] = np.round(new) if view.dtype.kind == "u" else new


def card_area(views, corners):
    points = views["POSITION"][corners].astype(np.float64)

    return np.linalg.norm(
        np.cross(points[:, 2] - points[:, 0], points[:, 3] - points[:, 1]), axis=1
    ).sum()


def trim(document, data, primitive, box):
    """Encolhe os cartões da superfície até a caixa; devolve quanto da área sobrou."""
    views = {name: accessor_view(document, data, i) for name, i in primitive["attributes"].items()}
    indices = accessor_view(document, data, primitive["indices"])[:, 0]
    corners = np.array([list(dict.fromkeys(card)) for card in indices.reshape(-1, 6).tolist()])
    tile = np.floor(views["TEXCOORD_0"][corners].min(axis=1, keepdims=True) + 1e-3)
    position = document["accessors"][primitive["attributes"]["POSITION"]]
    area = card_area(views, corners)

    pull_corners(views, corners, tile, 0, box)
    pull_corners(views, corners, tile, 1, box)
    position["min"] = views["POSITION"].min(axis=0).tolist()
    position["max"] = views["POSITION"].max(axis=0).tolist()

    return card_area(views, corners) / area


def leaf_image(document, material):
    texture = material["pbrMetallicRoughness"]["baseColorTexture"]["index"]

    return NATURE / document["images"][document["textures"][texture]["source"]]["uri"]


def main():
    for name in MODELS:
        path = NATURE / f"{name}.gltf"
        document = json.loads(path.read_text(encoding="utf-8"))
        data_path = NATURE / document["buffers"][0]["uri"]
        data = bytearray(data_path.read_bytes())

        for primitive in (part for mesh in document["meshes"] for part in mesh["primitives"]):
            material = document["materials"][primitive["material"]]

            if material["name"] not in LEAF_MATERIALS:
                continue

            box = visible_box(leaf_image(document, material))
            print(f"{name}: sobra {trim(document, data, primitive, box):.1%} da área de folha")

        data_path.write_bytes(data)
        text = json.dumps(document, indent="\t", separators=(",", ":"), ensure_ascii=False)
        path.write_text(text, encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
