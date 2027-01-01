"""Diz a cada vidraça das casas onde ela começa e acaba, para o quarto de mentira de trás do vidro
(art/shaders/window_glass.gdshader) ter cortina na beira certa e o mesmo sorteio na janela inteira.

    python3 tools_src/frame_window_panes.py            # todos os glTF de art/ com o vidro da cidade
    python3 tools_src/frame_window_panes.py ARQUIVO... # só estes (depois de refazer um modelo)

Grava TEXCOORD_1 nas superfícies de vidro: em cada eixo, o inteiro é o sorteio da janela e a fração
vai de EDGE (esquerda, embaixo, vista de fora) a 1 - EDGE. Não mexe no .bin: os números vão num
segundo buffer, dentro do próprio .gltf. Rodar outra vez dá o mesmo arquivo."""

import base64
import json
import sys
from pathlib import Path

import numpy as np

ART = Path(__file__).resolve().parent.parent / "art"
GLASS = {"M_TownGlass", "M_FarmGlass"}
EDGE = 0.1
DRAWS = 8
SMALLEST_PANE = 0.12
MARK = "window_panes"
TYPES = {5120: "i1", 5121: "u1", 5122: "i2", 5123: "u2", 5125: "u4", 5126: "f4"}
SIZES = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def read(document: dict, buffers: list, index: int) -> np.ndarray:
    accessor = document["accessors"][index]
    view = document["bufferViews"][accessor["bufferView"]]
    kind = np.dtype(TYPES[accessor["componentType"]])
    width = SIZES[accessor["type"]]
    row = kind.itemsize * width
    stride = view.get("byteStride", row)
    start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
    rows = [buffers[view["buffer"]][start + stride * i:][:row] for i in range(accessor["count"])]

    return np.frombuffer(b"".join(rows), kind).reshape(-1, width)


def flat_faces(points: np.ndarray, normals: np.ndarray, triangles: np.ndarray) -> np.ndarray:
    """O número da face plana (triângulos vizinhos de mesma normal) de cada vértice."""
    corners: dict = {}
    facing = normals / np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-9)
    same = [corners.setdefault(tuple(np.round(np.r_[p, n], 2) + 0.0), len(corners)) for p, n in zip(points.astype(float), facing)]
    parent = list(range(len(corners)))

    def root(node: int) -> int:
        while parent[node] != node:
            node = parent[node]
        return node

    for triangle in triangles:
        first = root(same[triangle[0]])
        for corner in triangle[1:]:
            parent[root(same[corner])] = first

    return np.array([root(node) for node in same])


def framed(points: np.ndarray, normals: np.ndarray, triangles: np.ndarray, middle_of_house: np.ndarray) -> np.ndarray:
    faces = flat_faces(points, normals, triangles)
    result = np.zeros((len(points), 2), np.float32)

    for number, face in enumerate(dict.fromkeys(faces)):
        inside = faces == face
        normal = normals[inside][0].astype(float)
        right = np.array([normal[2], 0.0, -normal[0]])
        length = np.linalg.norm(right)

        # Tampas de cima e de baixo da vidraça: ninguém vê, ficam com o vidro de antes (zero).
        if length < 0.3 * np.linalg.norm(normal):
            continue

        # A face de dentro da vidraça (a que se vê de dentro da loja) fica com o vidro de antes: o
        # quarto de mentira é só para quem está na rua.
        if (points[inside].mean(0) - middle_of_house)[[0, 2]] @ normal[[0, 2]] <= 0.0:
            continue

        spots = np.c_[points[inside] @ (right / length), points[inside][:, 1]]
        low, size = spots.min(0), np.ptp(spots, axis=0)

        if size.min() < SMALLEST_PANE:
            continue

        middle = np.round((low + size / 2.0) * 10.0)
        draw = int(middle[0] * 7 + middle[1] * 13 + number * 5) % (DRAWS * DRAWS)
        result[inside] = np.array([draw % DRAWS, draw // DRAWS]) + EDGE + (1.0 - 2.0 * EDGE) * (spots - low) / size

    return result


def forget(document: dict) -> None:
    """Tira o que uma rodada anterior gravou: é sempre o último buffer."""
    if document["buffers"][-1].get("name") != MARK:
        return

    last = len(document["buffers"]) - 1
    gone = {i for i, view in enumerate(document["bufferViews"]) if view["buffer"] == last}
    lost = {i for i, accessor in enumerate(document["accessors"]) if accessor.get("bufferView") in gone}

    for mesh in document["meshes"]:
        for surface in mesh["primitives"]:
            for name in ("TEXCOORD_0", "TEXCOORD_1"):
                if surface["attributes"].get(name) in lost:
                    del surface["attributes"][name]

    document["accessors"] = document["accessors"][:min(lost)]
    document["bufferViews"] = document["bufferViews"][:min(gone)]
    document["buffers"].pop()


def frame(path: Path) -> int:
    text = path.read_text(encoding="utf-8")
    document = json.loads(text)
    panes = bytearray()
    count = 0

    forget(document)
    buffers = [(path.parent / buffer["uri"]).read_bytes() for buffer in document["buffers"]]

    for mesh in document["meshes"]:
        spans = [document["accessors"][surface["attributes"]["POSITION"]] for surface in mesh["primitives"]]
        middle = (np.min([span["min"] for span in spans], axis=0) + np.max([span["max"] for span in spans], axis=0)) / 2.0

        for surface in mesh["primitives"]:
            name = document["materials"][surface["material"]]["name"] if "material" in surface else ""

            if name not in GLASS:
                continue

            attributes = surface["attributes"]
            # O TEXCOORD_1 pede o 0 antes dele; a pedra pintada não tem nenhum.
            values = framed(
                read(document, buffers, attributes["POSITION"]),
                read(document, buffers, attributes["NORMAL"]),
                read(document, buffers, surface["indices"]).reshape(-1, 3),
                middle,
            )
            document["bufferViews"].append(
                {"buffer": len(buffers), "byteOffset": len(panes), "byteLength": values.nbytes, "target": 34962}
            )
            document["accessors"].append(
                {"bufferView": len(document["bufferViews"]) - 1, "componentType": 5126, "count": len(values), "type": "VEC2"}
            )
            attributes.setdefault("TEXCOORD_0", len(document["accessors"]) - 1)
            attributes["TEXCOORD_1"] = len(document["accessors"]) - 1
            panes += values.tobytes()
            count += 1

    if not panes:
        return 0

    document["buffers"].append(
        {
            "name": MARK,
            "byteLength": len(panes),
            "uri": "data:application/octet-stream;base64," + base64.b64encode(bytes(panes)).decode(),
        }
    )
    path.write_text(json.dumps(document, indent=1, ensure_ascii=False), encoding="utf-8")

    return count


def main() -> None:
    paths = [Path(name) for name in sys.argv[1:]] or sorted(ART.rglob("*.gltf"))

    for path in paths:
        if any(f'"{name}"' in path.read_text(encoding="utf-8") for name in GLASS):
            print(path.name, frame(path))


if __name__ == "__main__":
    main()
