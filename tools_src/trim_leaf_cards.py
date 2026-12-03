"""Apara os cartões de folha das árvores e moitas, sem mudar a imagem.

Uma folhagem é feita de quadrados com o desenho das folhas recortado por alfa. A placa pinta o
quadrado inteiro, o vazio também, três vezes (sombra, profundidade e cor). Aqui cada quadrado vira um
hexágono rente ao desenho (CORNERS cantos, CORNERS - 2 triângulos) e some o cartão que não aparece de
ângulo nenhum (miolo da copa). Os que ficam vão para o arquivo do mais visto para o menos visto: de
longe o jogo desenha só o começo da lista (WildsThinCrown). Reescreve o .gltf e o .bin no lugar; rodar
depois de build_trees.py, build_wilds_props.py ou fetch_assets.py. Modelo já pronto é pulado.

Uso: python tools_src/trim_leaf_cards.py            (todos de MODELS)
     python tools_src/trim_leaf_cards.py <gltf>...
"""
import concurrent.futures
import json
import pathlib
import sys

import numpy as np
from PIL import Image

ROOT = pathlib.Path(__file__).parent.parent
MODELS = [
    *(ROOT / "art/nature").glob("CommonTree_?.gltf"),
    *(ROOT / "art/nature").glob("Bush_Common*.gltf"),
    *(ROOT / "art/town/trees").glob("*.gltf"),
    *(ROOT / "art/wilds" / name for name in ("apple_tree.gltf", "orange_tree.gltf", "berry_bush.gltf")),
]
LEAF_MATERIALS = {"Leaves_NormalTree", "Leaves_TwistedTree", "M_OldLeafCard"}
TRIMMED_MARK = "trimmed_leaf_cards"
SORTED_MARK = "leaf_cards_sorted_by_sight"
SQUARE_INDICES = 6
CORNERS = 6
TRIMMED_INDICES = (CORNERS - 2) * 3
# De longe a placa lê a textura reduzida, em que a folha borra para fora do desenho.
BLURRED_SIZE = 32
VIEW_COUNT = 48
VIEW_SIZE = 384
COMPONENT_TYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
INDEX_TYPES = {np.uint16: 5123, np.uint32: 5125}
WIDTHS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
ARRAY_BUFFER, ELEMENT_ARRAY_BUFFER = 34962, 34963


def read_accessor(gltf, blob, index):
    accessor = gltf["accessors"][index]
    view = gltf["bufferViews"][accessor["bufferView"]]
    kind = np.dtype(COMPONENT_TYPES[accessor["componentType"]])
    width = WIDTHS[accessor["type"]]
    start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
    stride = view.get("byteStride") or width * kind.itemsize
    rows = np.frombuffer(blob, np.uint8, count=stride * (accessor["count"] - 1) + width * kind.itemsize, offset=start)
    places = np.arange(accessor["count"])[:, None] * stride + np.arange(width * kind.itemsize)

    return rows[places].copy().view(kind).reshape(-1, width)


def convex_hull(points):
    def half(ordered):
        chain = []
        for point in ordered:
            while len(chain) > 1 and cross(chain[-1] - chain[-2], point - chain[-2]) <= 0:
                chain.pop()
            chain.append(point)
        return chain[:-1]

    ordered = points[np.lexsort((points[:, 1], points[:, 0]))]
    return half(ordered) + half(ordered[::-1])


def cross(first, second):
    return first[0] * second[1] - first[1] * second[0]


def corner_without_edge(before, start, end, after):
    """Onde os lados vizinhos da aresta se encontram se ela sair; None se não se encontram por fora."""
    along, back = start - before, end - after
    turn = cross(along, back)
    if abs(turn) < 1e-12:
        return None
    share = cross(after - before, back) / turn
    return before + share * along if share > 1 else None


def simplify(outline, corners):
    """Tira arestas do contorno convexo até sobrarem corners cantos, sempre por fora dele."""
    while len(outline) > corners:
        options = []
        for index in range(len(outline)):
            before, start, end, after = (outline[(index + step) % len(outline)] for step in range(4))
            corner = corner_without_edge(before, start, end, after)
            if corner is not None:
                options.append((abs(cross(start - corner, end - corner)), index, corner))
        _, index, corner = min(options, key=lambda option: option[0])
        rolled = [outline[(index + 1 + step) % len(outline)] for step in range(len(outline))]
        outline = [corner, *rolled[2:]]

    return np.array(outline)


def leaf_outline(alpha, cut):
    size = alpha.shape[0]
    blurred = alpha.reshape(BLURRED_SIZE, size // BLURRED_SIZE, BLURRED_SIZE, -1).mean((1, 3))
    rows, columns = np.nonzero(alpha > cut)
    coarse_rows, coarse_columns = np.nonzero(blurred > cut)
    sharp = np.stack([columns, rows], 1) + 0.5
    coarse = (np.stack([coarse_columns, coarse_rows], 1) + 0.5) * size / BLURRED_SIZE

    return simplify(convex_hull(np.concatenate([sharp, coarse]) / size), CORNERS)


def view_directions():
    turn = np.arange(VIEW_COUNT) + 0.5
    tilt = np.arccos(1 - 2 * turn / VIEW_COUNT)
    angle = np.pi * (1 + 5**0.5) * turn

    return np.stack([np.cos(angle) * np.sin(tilt), np.cos(tilt), np.sin(angle) * np.sin(tilt)], 1)


def draw_triangle(depth, owners, owner, corners, uvs, alpha, cut):
    """Pinta um triângulo (x, y na imagem, z para quem olha) no mapa de profundidade e de donos."""
    (x0, y0, _), (x1, y1, _), (x2, y2, _) = corners
    area = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
    if abs(area) < 1e-9:
        return
    left, top = np.floor(corners[:, :2].min(0)).astype(int)
    right, bottom = np.ceil(corners[:, :2].max(0)).astype(int) + 1
    rows, columns = np.mgrid[top:bottom, left:right]
    first = ((y1 - y2) * (columns - x2) + (x2 - x1) * (rows - y2)) / area
    second = ((y2 - y0) * (columns - x2) + (x0 - x2) * (rows - y2)) / area
    weights = np.stack([first, second, 1 - first - second], -1)
    nearness = weights @ corners[:, 2]
    seen = (weights > -1e-6).all(-1) & (nearness > depth[top:bottom, left:right])
    if alpha is not None:
        texel = ((weights @ uvs) % 1 * alpha.shape[0]).astype(int) % alpha.shape[0]
        seen &= alpha[texel[..., 1], texel[..., 0]] > cut
    depth[top:bottom, left:right][seen] = nearness[seen]
    owners[top:bottom, left:right][seen] = owner


def points_seen(surfaces, target, card_indices):
    """Quantos pontos de cada cartão de target aparecem, somando as vistas em volta do modelo inteiro."""
    everything = np.concatenate([surface["POSITION"] for surface in surfaces])
    middle = (everything.min(0) + everything.max(0)) / 2
    radius = np.linalg.norm(everything - middle, axis=1).max() * 1.01
    seen = np.zeros(len(target["indices"]) // card_indices, int)

    for direction in view_directions():
        side = np.cross([1.0, 0, 0] if abs(direction[1]) > 0.95 else [0, 1.0, 0], direction)
        side /= np.linalg.norm(side)
        axes = np.stack([side, np.cross(direction, side), direction], 1)
        depth = np.full((VIEW_SIZE, VIEW_SIZE), -np.inf)
        owners = np.full((VIEW_SIZE, VIEW_SIZE), -1)
        for surface in surfaces:
            placed = (surface["POSITION"] - middle) / radius @ axes
            placed[:, :2] = (placed[:, :2] / 2 + 0.5) * (VIEW_SIZE - 2)
            for number, triangle in enumerate(surface["indices"].reshape(-1, 3)):
                owner = number * 3 // card_indices if surface is target else -1
                uvs = surface["TEXCOORD_0"][triangle] if surface["alpha"] is not None else None
                draw_triangle(depth, owners, owner, placed[triangle], uvs, surface["alpha"], surface["cut"])
        seen += np.bincount(owners[owners >= 0], minlength=len(seen))

    return seen


def trim_surface(surface, hidden):
    """Um leque de CORNERS cantos por cartão que fica; cada atributo é plano no cartão."""
    outline = leaf_outline(surface["alpha"], surface["cut"])
    if np.sign(cross(outline[1] - outline[0], outline[2] - outline[1])) < 0:
        outline = outline[::-1]
    fan = np.array([[0, step, step + 1] for step in range(1, CORNERS - 1)]).ravel()
    names = [name for name in surface if name.isupper() and isinstance(surface[name], np.ndarray)]
    trimmed = {name: [] for name in names}
    indices = []

    for card in surface["indices"].reshape(-1, SQUARE_INDICES)[~hidden]:
        corners = np.unique(card)
        assert len(corners) == 4, "cartão que não é um quadrado solto"
        uvs = surface["TEXCOORD_0"][corners].astype(float)
        # O mesmo lado da frente: a volta dos cantos segue a dos triângulos do cartão.
        first = surface["TEXCOORD_0"][card[:3]].astype(float)
        is_flipped = cross(first[1] - first[0], first[2] - first[1]) < 0
        # O kit repete a textura: o cartão pode estar em qualquer ladrilho dela.
        tile = np.floor(uvs.min(0) + 1e-3)
        ring = tile + (outline[::-1] if is_flipped else outline)
        shares = np.c_[ring, np.ones(CORNERS)] @ np.linalg.pinv(np.c_[uvs, np.ones(4)])
        indices.append(fan + len(indices) * CORNERS)
        for name in names:
            trimmed[name].append(shares @ surface[name][corners].astype(float))

    result = {name: np.concatenate(rows) for name, rows in trimmed.items()}
    result["NORMAL"] /= np.linalg.norm(result["NORMAL"], axis=1, keepdims=True)
    for name in names:
        kind = surface[name].dtype
        limits = (0, np.iinfo(kind).max) if kind.kind == "u" else (-np.inf, np.inf)
        result[name] = np.clip(np.round(result[name]) if kind.kind == "u" else result[name], *limits).astype(kind)

    return result | {"indices": np.concatenate(indices)}


def load_surfaces(gltf, blob, folder):
    surfaces = []
    for mesh in gltf["meshes"]:
        for primitive in mesh["primitives"]:
            material = gltf["materials"][primitive["material"]]
            is_masked = material.get("alphaMode") == "MASK"
            surface = {name: read_accessor(gltf, blob, index) for name, index in primitive["attributes"].items()}
            surface["indices"] = read_accessor(gltf, blob, primitive["indices"]).ravel().astype(int)
            surface["cut"] = material.get("alphaCutoff", 0.5)
            surface["alpha"] = None
            surface["primitive"] = primitive
            surface["is_leaf"] = material["name"] in LEAF_MATERIALS and is_masked
            if is_masked:
                texture = material["pbrMetallicRoughness"]["baseColorTexture"]["index"]
                image = gltf["images"][gltf["textures"][texture]["source"]]["uri"]
                surface["alpha"] = np.asarray(Image.open(folder / image).convert("RGBA"))[:, :, 3] / 255
            surfaces.append(surface)

    return surfaces


def write_surfaces(gltf, surfaces):
    """Refaz acessores e .bin com o que as superfícies têm agora."""
    old, chunks = gltf["accessors"], []
    gltf["accessors"], gltf["bufferViews"] = [], []

    def store(values, template, target):
        data = values.tobytes()
        view = {"buffer": 0, "byteOffset": sum(map(len, chunks)), "byteLength": len(data), "target": target}
        accessor = {key: template[key] for key in ("componentType", "normalized", "type") if key in template}
        accessor |= {"bufferView": len(gltf["bufferViews"]), "count": len(values)}
        if target == ELEMENT_ARRAY_BUFFER:
            accessor["componentType"] = INDEX_TYPES[values.dtype.type]
        if "min" in template:
            accessor |= {"min": values.min(0).tolist(), "max": values.max(0).tolist()}
        gltf["bufferViews"].append(view)
        gltf["accessors"].append(accessor)
        chunks.append(data + bytes(1) * (-len(data) % 4))
        return len(gltf["accessors"]) - 1

    for surface in surfaces:
        primitive = surface["primitive"]
        kind = np.uint16 if len(surface["POSITION"]) < 65536 else np.uint32
        primitive["attributes"] = {
            name: store(surface[name], old[index], ARRAY_BUFFER) for name, index in primitive["attributes"].items()
        }
        primitive["indices"] = store(surface["indices"].astype(kind), old[primitive["indices"]], ELEMENT_ARRAY_BUFFER)

    blob = b"".join(chunks)
    gltf["buffers"][0]["byteLength"] = len(blob)
    return blob


def trim_model(path):
    gltf = json.loads(path.read_text(encoding="utf-8"))
    marks = gltf["asset"].setdefault("extras", {})
    if marks.get(SORTED_MARK):
        return f"{path.name}: já pronto"
    bin_path = path.parent / gltf["buffers"][0]["uri"]
    surfaces = load_surfaces(gltf, bin_path.read_bytes(), path.parent)
    leaves = [surface for surface in surfaces if surface["is_leaf"]]
    report = [] if marks.get(TRIMMED_MARK) else trim_leaves(surfaces, leaves)

    for surface in leaves:
        most_seen_first = np.argsort(-points_seen(surfaces, surface, TRIMMED_INDICES), kind="stable")
        surface["indices"] = surface["indices"].reshape(-1, TRIMMED_INDICES)[most_seen_first].ravel()
        report.append(f"{len(most_seen_first)} cartões em ordem")

    blob = write_surfaces(gltf, surfaces)
    marks |= {TRIMMED_MARK: True, SORTED_MARK: True}
    bin_path.write_bytes(blob)
    path.write_text(json.dumps(gltf, indent=1, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")

    return f"{path.name}: {'; '.join(report)}"


def trim_leaves(surfaces, leaves):
    hidden = [points_seen(surfaces, surface, SQUARE_INDICES) == 0 for surface in leaves]
    report = []

    for surface, is_hidden in zip(leaves, hidden):
        before = card_area(surface)
        surface |= trim_surface(surface, is_hidden)
        share = card_area(surface) / before
        report.append(f"{len(is_hidden)} -> {(~is_hidden).sum()} cartões, {share:.0%} dos {before:.0f} m2")

    return report


def card_area(surface):
    corners = surface["POSITION"][surface["indices"].reshape(-1, 3)].astype(float)
    return np.linalg.norm(np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0]), axis=1).sum() / 2


if __name__ == "__main__":
    wanted = [pathlib.Path(name).resolve() for name in sys.argv[1:]] or MODELS
    with concurrent.futures.ProcessPoolExecutor(8) as pool:
        for line in pool.map(trim_model, wanted):
            print(line, flush=True)
