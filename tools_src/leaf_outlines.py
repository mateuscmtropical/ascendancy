"""Mede o contorno das folhas pintadas nos cartões de copa e escreve features/wilds/wilds_leaf_outlines.gd.

No mapa de sombra o cartão recortado por alfa faz a placa testar ponto por ponto. WildsThinCrown põe no
lugar dele as próprias folhas, opacas, com a mesma área. Textura de folhas soltas: cada folha vira um
polígono. Textura de um maço só: o contorno dele. Mede também o menor cartão de quatro cantos em que o
desenho cabe, para a copa de longe. Rodar de novo se a textura mudar.

Uso: python tools_src/leaf_outlines.py [imagem de conferência.png]
"""
import pathlib
import sys

import cv2
import numpy as np
from PIL import Image

from trim_leaf_cards import BLURRED_SIZE, ROOT, convex_hull, simplify

TARGET = ROOT / "features/wilds/wilds_leaf_outlines.gd"
# Textura, corte de alfa, cantos de cada polígono de perto e de longe.
LOOSE_LEAVES = ("res://art/nature/Leaves_NormalTree_C.png", 0.2, 4, 3)
LEAF_CLUSTERS = ("res://art/town/trees/textures/T_LeafCluster.png", 0.5, 22, 6)
SMALLEST_LEAF = 0.002
FEWEST_JAGGED = 10
# Inclinações tentadas para os lados do cartão de quatro cantos, e o menor giro (rad) entre dois deles.
CARD_SIDES = 240
LEAST_TURN = 0.01


def area_of(outline):
    following = np.roll(outline, -1, 0)
    return abs((outline[:, 0] * following[:, 1] - outline[:, 1] * following[:, 0]).sum()) / 2


def centroid_of(outline):
    following = np.roll(outline, -1, 0)
    turn = outline[:, 0] * following[:, 1] - outline[:, 1] * following[:, 0]
    return ((outline + following) * turn[:, None]).sum(0) / (3 * turn.sum())


def loose_leaves(shown, corners):
    """Um polígono por folha, com a área que ela tem na textura."""
    count, owners, sizes, _ = cv2.connectedComponentsWithStats(shown.astype(np.uint8))
    outlines = []
    for leaf in range(1, count):
        share = sizes[leaf, cv2.CC_STAT_AREA] / shown.size
        if share < SMALLEST_LEAF:
            continue
        rows, columns = np.nonzero(owners == leaf)
        outline = simplify(convex_hull((np.stack([columns, rows], 1) + 0.5) / shown.shape[0]), corners)
        center = centroid_of(outline)
        outlines.append(center + (outline - center) * np.sqrt(share / area_of(outline)))
    return outlines


def cluster(shown, corners):
    """O contorno de fora do maço com até corners cantos e a área pintada, sem os furos."""
    contours, _ = cv2.findContours(shown.astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    contour = max(contours, key=cv2.contourArea)
    tolerance = 1.0
    outline = contour
    while len(outline) > corners:
        outline = cv2.approxPolyDP(contour, tolerance, True)
        tolerance *= 1.05
    outline = outline[:, 0].astype(float) / shown.shape[0]
    # Com poucos cantos o contorno vira um bloco torto: melhor o convexo.
    if corners < FEWEST_JAGGED:
        outline = simplify(convex_hull(contour[:, 0] / shown.shape[0]), corners)
    center = centroid_of(outline)
    return [center + (outline - center) * np.sqrt(shown.mean() / area_of(outline))]


def painted_hull(alpha, cut):
    """Contorno convexo dos pontos pintados (inteiros, com a borda) e dos da textura reduzida."""
    side = alpha.shape[0]
    rows, columns = np.nonzero(alpha > cut)
    sharp = [np.stack([columns + right, rows + down], 1) / side for right in (0, 1) for down in (0, 1)]
    blurred = alpha.reshape(BLURRED_SIZE, side // BLURRED_SIZE, BLURRED_SIZE, -1).mean((1, 3))
    rows, columns = np.nonzero(blurred > cut)
    coarse = (np.stack([columns, rows], 1) + 0.5) / BLURRED_SIZE
    return np.array(convex_hull(np.concatenate([*sharp, coarse])))


def four_corner_card(hull):
    """O menor quadrilátero em volta de hull sem sair da textura: fora dela apareceria o lado oposto.

    Cada lado encosta em hull. A área é uma soma por par de lados vizinhos, então basta achar, para cada
    par de lados opostos, o melhor lado entre um e outro na ida e na volta.
    """
    middle = hull.mean(0)
    angles = np.arange(CARD_SIDES) * 2 * np.pi / CARD_SIDES
    outward = np.stack([np.cos(angles), np.sin(angles)], 1)
    along = np.stack([-outward[:, 1], outward[:, 0]], 1)
    reach = ((hull - middle) @ outward.T).max(0)
    turn = (angles[None] - angles[:, None]) % (2 * np.pi)
    meets = (turn > LEAST_TURN) & (turn < np.pi - LEAST_TURN)
    sine = np.where(meets, np.sin(turn), 1)
    ahead = (reach[None] - reach[:, None] * np.cos(turn)) / sine
    behind = (reach[:, None] - reach[None] * np.cos(turn)) / sine
    corners = middle + outward[:, None] * reach[:, None, None] + along[:, None] * ahead[..., None]
    fits = meets & ((corners >= 0) & (corners <= 1)).all(-1)
    areas = np.where(fits, (reach[:, None] * ahead + reach[None] * behind) / 2, np.inf)
    through = areas[:, :, None] + areas[None]
    between, half = through.argmin(1), through.min(1)
    first, third = np.unravel_index((half + half.T).argmin(), half.shape)
    sides = [first, between[first, third], third, between[third, first]]
    assert np.isfinite(half[first, third] + half[third, first]), "o desenho não cabe em quatro cantos"
    return corners[sides, sides[1:] + sides[:1]]


def measure(recipe, shape):
    path, cut, near, far = recipe
    alpha = np.asarray(Image.open(ROOT / path.removeprefix("res://")).convert("RGBA"))[..., 3] / 255
    shown = alpha > cut
    levels = [shape(shown, corners) for corners in (near, far)]
    card = four_corner_card(painted_hull(alpha, cut))
    return path, shown, [(len(outlines[0]), outlines) for outlines in levels], card


def written(measured):
    lines = []
    for path, _, levels, _ in measured:
        for corners, outlines in levels:
            points = ", ".join(f"Vector2({x:.3f}, {y:.3f})" for x, y in np.concatenate(outlines))
            lines.append((path, corners, points))
    blocks = [
        f"\t\"{path}\":\n\t{{\n" + "".join(f"\t\t{corners}: [{points}],\n" for own, corners, points in lines if own == path) + "\t},\n"
        for path, *_ in measured
    ]
    cards = [
        f"\t\"{path}\": [" + ", ".join(f"Vector2({x:.4f}, {y:.4f})" for x, y in card) + "],\n"
        for path, _, _, card in measured
    ]
    return (
        "class_name WildsLeafOutlines\nextends RefCounted\n"
        "## Contorno das folhas de cada textura de cartão, do mais fino ao mais simples: cantos por folha ->\n"
        "## os cantos de todas (UV), folha por folha. Escrito por tools_src/leaf_outlines.py.\n\n"
        "const BY_TEXTURE: Dictionary[String, Dictionary] = {\n" + "".join(blocks) + "}\n"
        "## O menor cartão de quatro cantos (UV) em que cabe tudo o que cada textura pinta.\n"
        "const CARD_BY_TEXTURE: Dictionary[String, PackedVector2Array] = {\n" + "".join(cards) + "}\n"
    )


def check_sheet(measured, target):
    side = 400
    sheet = np.zeros((side * len(measured), side * 3), np.uint8)
    for row, (_, shown, levels, _) in enumerate(measured):
        tiles = [cv2.resize(shown.astype(np.uint8) * 255, (side, side))]
        for _, outlines in levels:
            tile = np.zeros((side, side), np.uint8)
            for outline in outlines:
                cv2.fillPoly(tile, [np.round(outline * side).astype(np.int32)], 255)
            tiles.append(tile)
        sheet[row * side : (row + 1) * side] = np.concatenate(tiles, 1)
    Image.fromarray(sheet).save(target)


if __name__ == "__main__":
    measured = [measure(LOOSE_LEAVES, loose_leaves), measure(LEAF_CLUSTERS, cluster)]
    TARGET.write_text(written(measured), encoding="utf-8", newline="\n")
    for path, shown, levels, card in measured:
        print(path, f"pintado {shown.mean():.3f}, cartão {area_of(card):.3f}", *(f"{len(o)} x {c} cantos, area {sum(map(area_of, o)):.3f}" for c, o in levels))
    if len(sys.argv) > 1:
        check_sheet(measured, sys.argv[1])
