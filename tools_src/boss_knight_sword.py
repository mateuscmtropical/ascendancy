"""A espada grande do cavaleiro renegado (build_boss_knight.py): lâmina larguíssima na base, que abre em duas asas
para trás em V, e o cabo sai do meio delas, sem guarda em cruz. Os dois fios têm degraus e dentes curvos perto da
base, desiguais entre si, e correm lisos do meio até a ponta comprida. O miolo é de aço escuro; os fios e o galho de luz em
curva do miolo são energia, não aço: um material só (POWER), que o jogo anima (knight_power.tres). A UV diz ao
shader onde está cada ponto: U é a parte do comprimento e V, a largura do fio (POWER_V). Proporção: a lâmina vai quase do ombro dele ao chão.

A pegada fica na origem e a lâmina sobe em +Z, larga em X. `build_sword` serve a qualquer tamanho.
"""

import json
import math

import bmesh
from mathutils import Matrix, Vector

import build_starter_weapons as arms
import build_town_houses as town
from shop_props_common import lathe

STEEL_FLAT, GRIP, SOCKET = "10151F", "141824", "1C2434"
POWER = "runas"
POWER_V = {1.0: 0.0, -1.0: 2.0}  # V na raiz do fio forte e do fraco (+1 na borda); no galho do miolo, DRAWING_V
DRAWING_V = -1.0
WING_BACK = 0.058  # quanto as pontas das asas voltam para o cabo, em partes do comprimento
WING_END = 0.17  # onde a linha da lâmina já é reta de lado a lado
RIDGE = 0.72  # o sulco raso do meio
# (parte do comprimento, meia largura em partes do comprimento): as pontas dos dentes de cada fio, depois a parte lisa
TEETH = {
    1.0: ((0.0, 0.130), (0.125, 0.083), (0.215, 0.063), (0.31, 0.051)),
    -1.0: ((0.0, 0.122), (0.095, 0.090), (0.17, 0.073), (0.245, 0.060), (0.33, 0.050)),
}
SMOOTH = ((0.345, 0.0435), (0.56, 0.0425), (0.76, 0.040), (0.88, 0.029), (0.95, 0.0145), (1.0, 0.0))
CORE = ((0.0, 0.084), (0.125, 0.048), (0.22, 0.036), (0.33, 0.031), (0.56, 0.029), (0.76, 0.027), (0.88, 0.018), (0.95, 0.007), (1.0, 0.0))
THICK = ((0.0, 0.0085), (0.3, 0.0068), (0.8, 0.005), (1.0, 0.003))


def along(profile: tuple, share: float) -> float:
    """O valor do perfil neste ponto, em reta entre os pontos dele."""
    index = max(0, min(len(profile) - 2, sum(1 for spot, _ in profile if spot <= share) - 1))
    (low, one), (high, two) = profile[index], profile[index + 1]

    return one + (two - one) * (share - low) / (high - low)


def edge(teeth: tuple, share: float) -> float:
    """Meia largura do fio: arcos fundos entre as pontas dos dentes e, passado o último, o fio liso."""

    if share > teeth[-1][0]:
        return min(along(SMOOTH, max(share, SMOOTH[0][0])), 1.0)

    if any(abs(share - spot) < 1e-6 for spot, _ in teeth):
        return along(teeth, share)

    start = max(spot for spot, _ in teeth if spot <= share)
    end = min(spot for spot, _ in teeth if spot > share)

    # cai logo depois do dente e sobe devagar até o próximo: a curva de garra
    return along(teeth, share) - 0.22 * (end - start) * math.sin(math.pi * ((share - start) / (end - start)) ** 0.6)


def stations(both: dict) -> list:
    teeth = [spot for side in both.values() for spot, _ in side]
    after = [spot + 0.006 for spot in teeth]
    even = [step * 0.0165 for step in range(1, 21) if min(abs(step * 0.0165 - spot) for spot in teeth + after) > 0.005]

    return sorted({*teeth, *after, *even, *(spot for spot, _ in SMOOTH), *(0.36 + 0.03 * step for step in range(21))})


class Blade:
    """A lâmina de comprimento `length` a partir de `base`: pontos dela em metros. `width` engorda a lâmina e `bend`
    a curva para +X na ponta, em partes do comprimento (as adagas dele; a espada é reta)."""

    def __init__(self, base: float, length: float, width: float = 1.0, bend: float = 0.0, teeth: dict | None = None) -> None:
        self.base, self.length, self.width, self.bend = base, length, width, bend
        self.teeth = teeth or TEETH
        self.spots = stations(self.teeth)

    def aside(self, share: float) -> float:
        """Quanto o meio da lâmina já saiu da reta: volta um pouco antes de curvar, como uma presa."""
        return self.bend * self.length * (share**1.9 - 0.32 * math.sin(math.pi * min(share / 0.62, 1.0)))

    def height(self, x: float, share: float) -> float:
        """A altura do ponto a `x` do meio: perto da base as laterais descem, em V."""
        fall = WING_BACK * max(0.0, 1.0 - share / WING_END) ** 1.3

        return self.base + (share - fall * abs(x) / 0.126 / self.length) * self.length

    def core(self, share: float) -> float:
        return along(CORE, share) * self.length * self.width

    def thick(self, share: float) -> float:
        return along(THICK, share) * self.length * self.width

    def face(self, x: float, share: float, side: float) -> Vector:
        """O ponto da face `side` (-1 ou 1) logo acima do aço."""
        half = self.core(share)
        x = max(-0.86 * half, min(0.86 * half, x))
        deep = self.thick(share) * (RIDGE + (1.0 - RIDGE) * abs(x) / half)

        return Vector((self.aside(share) + x, side * (deep + 0.0011), self.height(x, share)))

    def rings(self) -> tuple:
        """Os anéis do miolo e dos dois fios, da base à ponta."""
        core, edges = [], {1.0: [], -1.0: []}

        for share in self.spots:
            half, thick, aside = self.core(share), self.thick(share), self.aside(share)

            if half <= 0.0:
                tip = [(aside, 0.0, self.base + self.length)]
                core.append(tip)
                edges[1.0].append(tip)
                edges[-1.0].append(tip)
                continue

            level = self.height(half, share)
            core.append([
                (aside + half, -thick, level), (aside, -thick * RIDGE, self.height(0.0, share)), (aside - half, -thick, level),
                (aside - half, thick, level), (aside, thick * RIDGE, self.height(0.0, share)), (aside + half, thick, level),
            ])

            for side, rows in edges.items():
                reach = edge(self.teeth[side], share) * self.length * self.width
                root = aside + side * half
                rows.append([(root, -side * thick, level), (aside + side * reach, 0.0, self.height(reach, share)), (root, side * thick, level)])

        return core, edges


def mark(piece, places: list):
    """Grava a UV da energia: places[vértice] = (parte do comprimento, V)."""
    layer = piece.data.uv_layers.new(name="UVMap")

    for loop in piece.data.loops:
        share, across = places[loop.vertex_index]
        layer.data[loop.index].uv = (share, 1.0 - across)  # o exportador glTF vira o V

    piece["uv"] = json.dumps(("keep",))

    return piece


def ribbon(b: town.Builder, blade: Blade, line: list, width: float) -> None:
    """Um traço de luz nas duas faces, por pontos (x, parte do comprimento), fino nas pontas."""
    mesh = bmesh.new()
    places = []

    for face in (-1.0, 1.0):
        spots = [blade.face(x, share, face) for x, share in line]
        pairs = []

        for index, spot in enumerate(spots):
            way = (spots[min(index + 1, len(spots) - 1)] - spots[max(index - 1, 0)]).normalized()
            half = width * 0.5 * (0.25 + 0.75 * math.sin(math.pi * (index + 0.6) / (len(spots) + 0.2)))
            across = Vector((-way.z, 0.0, way.x)) * half
            pairs.append((mesh.verts.new(spot - across), mesh.verts.new(spot + across)))
            places += [(line[index][1], DRAWING_V)] * 2

        for (one, two), (three, four) in zip(pairs, pairs[1:]):
            mesh.faces.new((one, two, four, three) if face < 0.0 else (three, four, two, one))

    mark(b._link(mesh, POWER, town.WHITE, None, Matrix.Identity(4)), places)


def branch(b: town.Builder, blade: Blade, curls: int) -> None:
    """O desenho do miolo: um galho que serpenteia da base ao meio, volutas que nascem dele e, adiante, duas linhas
    que se fecham em ponta de lança."""
    size = blade.length

    def stem(share: float) -> float:
        return 0.42 * blade.core(share) * math.sin(share * 21.0 + 0.5)

    ribbon(b, blade, [(stem(0.03 + 0.021 * step), 0.03 + 0.021 * step) for step in range(27)], 0.0056 * size)

    for index in range(curls):
        root = 0.05 + 0.44 * (index / (curls - 1)) ** 0.9
        side = -1.0 if index % 2 else 1.0
        radius = 0.55 * blade.core(root) * (1.0 if index % 3 else 0.75)
        turns = [step / 9.0 for step in range(10)]
        line = [
            (stem(root) + side * radius * (1.0 - math.cos(turn * 4.4)) * (1.0 - 0.45 * turn), root + radius * math.sin(turn * 4.4) * (1.0 - 0.45 * turn) / size)
            for turn in turns
        ]
        ribbon(b, blade, line, 0.0042 * size)

    for side in (-1.0, 1.0):
        lance = [(0.50, 0.10), (0.55, 0.66), (0.62, 0.52), (0.70, 0.30), (0.78, 0.0)]
        ribbon(b, blade, [(side * part * blade.core(share), share) for share, part in lance], 0.0034 * size)


def build_sword(b: town.Builder, base: float, length: float, grip_top: float, grip_bottom: float, curls: int = 9) -> None:
    """A espada: lâmina a partir de `base`, cabo enrolado de `grip_bottom` a `grip_top`."""
    build_blade(b, Blade(base, length), grip_top, grip_bottom, curls)


def build_blade(b: town.Builder, blade: Blade, grip_top: float, grip_bottom: float, curls: int) -> None:
    """A lâmina, o desenho dela e o cabo: o mesmo ferreiro faz a espada e as adagas."""
    base = blade.base
    core, edges = blade.rings()
    arms.loft(b, core, "metal", STEEL_FLAT)

    for side, rows in edges.items():
        places = [(share, POWER_V[side] + float(point[1] == 0.0)) for share, row in zip(blade.spots, rows) for point in row]
        mark(arms.loft(b, rows, POWER, "FFFFFF"), places)

    branch(b, blade, curls)

    # o cabo enrolado: voltas de couro escuro, um remate curto embaixo e o encaixe que some entre as asas
    grip = [(0.0, grip_bottom - 0.028), (0.010, grip_bottom - 0.022), (0.021, grip_bottom - 0.004), (0.017, grip_bottom)]
    wraps = max(2, round((grip_top - grip_bottom) / 0.026))
    pitch = (grip_top - grip_bottom) / wraps

    for turn in range(wraps):
        middle = grip_bottom + pitch * (turn + 0.5)
        grip += [(0.0160, middle - pitch * 0.42), (0.0190, middle), (0.0160, middle + pitch * 0.42)]

    grip += [(0.017, grip_top), (0.0, grip_top)]
    socket = [(0.0, grip_top - 0.004), (0.022, grip_top - 0.004), (0.026, grip_top + 0.012), (0.017, base + 0.035), (0.0, base + 0.06)]
    arms.SMOOTH_PIECES.append(lathe(b, grip, 12, "metal", GRIP, Matrix.Identity(4)))
    arms.SMOOTH_PIECES.append(lathe(b, socket, 10, "metal", SOCKET, Matrix.Identity(4)))
