"""As formas de que a armadura do cavaleiro renegado é feita (boss_knight_armor.py, boss_knight_limbs.py,
boss_knight_helm.py).

Nada sai da roupa do herói: cada membro é um tubo fino em volta dos ossos (Surface) e as placas são folhas (leaf) que
andam sobre ele, em camadas, com quilha no meio, espessura, contorno rasgado e a ponta saindo da própria placa. O que
passa do corpo (espinhos, garras, coroa, ganchos) é lâmina de seção em losango (blade).

Os ombros são desenhados com o braço caído, como na figura, e levados à pose do esqueleto (braços abertos) por
Rig.settle, o inverso da pele.

Eixos do Blender: o corpo olha para -Y, a esquerda dele é +X. Medidas em metros, no corpo do herói homem (altura
desenhada, "z de desenho"); Rig.z as leva ao corpo de cada sexo.
"""

import math
from bisect import bisect_right

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

import build_apparel as apparel

OWN_UV = "own_uv"  # marca a malha que já traz o UV dela (charge não mexe)
POWER = "M_KnightPower"  # o azul que corre: no jogo vira art/vfx/knight_power.tres (knight_power_import.gd)
CREASE = math.radians(24.0)  # arestas vivas: só o que é quase plano fica liso
HANG_DEGREES = 80.0  # quanto o braço desce da pose do esqueleto até a pose da figura
FRONT, UP = Vector((0.0, -1.0, 0.0)), Vector((0.0, 0.0, 1.0))
# contornos de placa: (parte do comprimento, parte da meia largura)
SCALE = ((0.0, 0.78), (0.4, 1.0), (0.75, 0.72), (1.0, 0.04))
TORN = ((0.0, 0.7), (0.2, 1.0), (0.25, 0.8), (0.46, 1.06), (0.52, 0.78), (0.74, 0.74), (0.79, 0.48), (1.0, 0.03))
SHIELD = ((0.0, 0.45), (0.16, 1.0), (0.55, 0.92), (0.62, 0.74), (1.0, 0.03))
DIAMOND = ((0.0, 0.05), (0.3, 1.0), (0.42, 0.86), (1.0, 0.03))
SMOOTH = ((0.0, 0.82), (0.3, 1.0), (0.65, 0.92), (0.88, 0.5), (1.0, 0.04))
RISING = ((0.0, 0.95), (0.42, 1.0), (0.66, 0.8), (0.72, 0.58), (1.0, 0.03))
CRESCENT = ((0.0, 0.05), (0.3, 0.8), (0.55, 1.0), (0.8, 0.7), (1.0, 0.04))
BONES_UP = ("pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head")
MALE_HEIGHTS = (0.949, 1.072, 1.178, 1.311, 1.520, 1.600)


class Rig:
    """O esqueleto de um sexo: onde estão os ossos e como a altura desenhada no homem cai nele."""

    def __init__(self, armature):
        self.armature = armature
        self.heights = [self.head(bone).z for bone in BONES_UP]
        self.broad = (self.head("upperarm_l").x / 0.192) ** 0.6
        self.hips = (self.head("thigh_l").x / 0.091) ** 0.35

    def head(self, bone: str) -> Vector:
        return apparel.bone_head(self.armature, bone)

    def z(self, drawn: float) -> float:
        """A altura desenhada, neste corpo."""
        if drawn <= MALE_HEIGHTS[0]:
            return drawn * self.heights[0] / MALE_HEIGHTS[0]

        step = min(bisect_right(MALE_HEIGHTS, drawn) - 1, len(MALE_HEIGHTS) - 2)
        share = (drawn - MALE_HEIGHTS[step]) / (MALE_HEIGHTS[step + 1] - MALE_HEIGHTS[step])

        # acima da cabeça a medida é a mesma: o elmo é do mesmo tamanho nos dois
        if drawn >= MALE_HEIGHTS[-1]:
            return self.heights[-1] + drawn - MALE_HEIGHTS[-1]

        return self.heights[step] + (self.heights[step + 1] - self.heights[step]) * share

    def spine(self, point: Vector, _along=None) -> dict:
        """Pesos do tronco pela altura."""
        middles = [(low + high) / 2.0 for low, high in zip(self.heights, self.heights[1:])]
        step = bisect_right(middles, point.z)

        if step in (0, len(middles)):
            return {BONES_UP[max(0, step - 1) if step else 0]: 1.0}

        share = (point.z - middles[step - 1]) / (middles[step] - middles[step - 1])

        return {BONES_UP[step - 1]: 1.0 - share, BONES_UP[step]: share}

    def settle(self, point: Vector, side: str, swing: float) -> Vector:
        """Do braço caído para a pose do esqueleto, de um ponto que segue `swing` do braço e o resto da clavícula."""
        joint = self.head(f"upperarm_{side}")
        turn = Matrix.Rotation(math.copysign(math.radians(HANG_DEGREES), joint.x), 3, "Y")
        blend = Matrix.Identity(3) * (1.0 - swing) + turn * swing

        return joint + blend.inverted() @ (point - joint)


def only(*bones: str):
    """Pesos iguais entre os ossos, os mesmos na peça toda."""
    return lambda point, row=None: {bone: 1.0 / len(bones) for bone in bones}


def hoop(center: Vector, half_x: float, half_y: float, height: float, count: int = 20) -> list:
    """Pontos de uma elipse numa altura; o ângulo 0 olha para a frente (-Y) e gira para a esquerda do corpo (+X)."""
    angles = [2.0 * math.pi * index / count for index in range(count)]

    return [Vector((center.x + half_x * math.sin(angle), center.y - half_y * math.cos(angle), height)) for angle in angles]


# ---------- malhas ----------

def crisp(obj):
    """Parte as arestas vivas, para cada face ter a normal dela."""
    with bpy.context.temp_override(object=obj, active_object=obj, selected_editable_objects=[obj]):
        edge = obj.modifiers.new("Edge", "EDGE_SPLIT")
        edge.split_angle = CREASE
        bpy.ops.object.modifier_move_to_index(modifier="Edge", index=0)
        bpy.ops.object.modifier_apply(modifier="Edge")

    return obj


def mesh_of(rig: Rig, name: str, points: list, faces: list, weights: list, cloth: str, is_crisp: bool = True):
    """Malha fechada presa no esqueleto, com as normais para fora."""
    obj = apparel.add_weighted_mesh(rig.armature, name, [tuple(point) for point in points], faces, weights, cloth)
    mesh = bmesh.new()
    mesh.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces)
    mesh.to_mesh(obj.data)
    mesh.free()

    return crisp(obj) if is_crisp else obj


def sheet(rig: Rig, name: str, rows: list, inward: list, weights, cloth: str):
    """Chapa com espessura: rows[linha][coluna] por fora e o mesmo ponto somado de inward por dentro, com a borda."""
    tall, wide = len(rows), len(rows[0])
    size = tall * wide
    outer = [point for row in rows for point in row]
    inner = [point + step for row, steps in zip(rows, inward) for point, step in zip(row, steps)]
    front = apparel.grid_faces(tall, wide, False)
    border = [column for column in range(wide)] + [row * wide + wide - 1 for row in range(1, tall)]
    border += [(tall - 1) * wide + column for column in range(wide - 2, -1, -1)] + [row * wide for row in range(tall - 2, 0, -1)]
    rim = [(one, one + size, two + size, two) for one, two in zip(border, border[1:] + border[:1])]
    back = [tuple(index + size for index in reversed(face)) for face in front]

    return mesh_of(rig, name, outer + inner, [*front, *back, *rim], [weights(point) for point in outer] * 2, cloth)


def tube(rig: Rig, name: str, rows: list, weights, cloth: str, is_crisp: bool = False):
    """Anéis ligados, com tampa nas duas pontas."""
    wide = len(rows[0])
    last = (len(rows) - 1) * wide
    faces = [*apparel.grid_faces(len(rows), wide, True), tuple(range(wide)), tuple(range(last, last + wide))]
    points = [point for row in rows for point in row]

    return mesh_of(rig, name, points, faces, [weights(point) for point in points], cloth, is_crisp)


def blade(rig: Rig, name: str, path: list, widths: list, flat: Vector, weights, cloth: str, thick: float = 0.4):
    """Lâmina de seção em losango pelo caminho: meia largura widths[i], a face larga virada para `flat` e `thick` da
    largura de espessura, em ponta no fim."""
    rows = []

    for index, point in enumerate(path):
        along = (path[min(index + 1, len(path) - 1)] - path[max(index - 1, 0)]).normalized()
        side = along.cross(flat).normalized()
        face = side.cross(along).normalized()
        wide = max(widths[index], 0.0008)
        rows.append([point + side * wide, point + face * wide * thick, point - side * wide, point - face * wide * thick])

    return tube(rig, name, rows, weights, cloth, True)


def thorn(rig: Rig, name: str, base: Vector, way: Vector, curl: Vector, length: float, width: float, flat: Vector, weights, cloth: str):
    """Espinho que nasce rente à placa e se curva para `curl`, como os ganchos das grevas da figura."""
    way, curl = way.normalized(), curl.normalized()
    path = [base - way * width * 0.6]

    for step in range(1, 5):
        turn = math.radians(80.0) * step / 4.0
        path.append(base + (way * math.sin(turn) * 0.62 + curl * (1.0 - math.cos(turn)) * 1.05) * length)

    return blade(rig, name, path, [width, width * 0.62, width * 0.42, width * 0.24, 0.0], flat, weights, cloth, 0.45)


# ---------- o corpo por baixo ----------

class Surface:
    """Tubo de seção variável: rings = (t, centro, frente, trás, fora, dentro). O ângulo 0 é a frente e 90 é o lado de
    fora (no braço, com ele caído, o lado de fora do corpo). keel puxa a frente em quilha."""

    def __init__(self, rings: list, front: Vector, out: Vector, keel: float = 0.0, square: float = 1.0):
        self.rings, self.front, self.out, self.keel, self.square = rings, front, out, keel, square
        self.marks = [ring[0] for ring in rings]
        self.is_falling = self.marks[0] > self.marks[-1]

    def ring(self, spot: float) -> list:
        marks = [-mark for mark in self.marks] if self.is_falling else self.marks
        value = -spot if self.is_falling else spot
        step = max(0, min(bisect_right(marks, value) - 1, len(marks) - 2))
        share = (value - marks[step]) / (marks[step + 1] - marks[step])

        return [one + (two - one) * share for one, two in zip(self.rings[step][1:], self.rings[step + 1][1:])]

    def point(self, degrees: float, spot: float) -> Vector:
        center, front, back, out, inside = self.ring(spot)
        ahead, aside = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
        deep = math.copysign(abs(ahead) ** self.square, ahead) * (front if ahead > 0.0 else back) + self.keel * max(0.0, ahead) ** 5
        wide = math.copysign(abs(aside) ** self.square, aside) * (out if aside > 0.0 else inside)

        return center + self.front * deep + self.out * wide

    def normal(self, degrees: float, spot: float) -> Vector:
        step = (self.marks[-1] - self.marks[0]) * 0.01
        around = self.point(degrees + 4.0, spot) - self.point(degrees - 4.0, spot)
        along = self.point(degrees, spot + step) - self.point(degrees, spot - step)
        normal = around.cross(along).normalized()

        return normal if normal.dot(self.point(degrees, spot) - self.ring(spot)[0]) > 0.0 else -normal

    def rows(self, spots: list, sides: int, lift: float = 0.0) -> list:
        turns = [360.0 * side / sides for side in range(sides)]

        return [[self.point(turn, spot) + self.normal(turn, spot) * lift for turn in turns] for spot in spots]


def leaf(
    rig: Rig, name: str, surface: Surface, degrees: float, start: float, end: float, width: float, weights, cloth: str, lean: float = 0.0,
    lift: tuple = (0.004, 0.018), keel: float = 0.008, shape: tuple = SCALE, thick: float = 0.005, columns: int = 5, move=None,
):
    """Uma placa sobre a superfície, de `start` a `end`, no rumo `degrees` que gira `lean` até a ponta. A raiz fica a
    lift[0] do corpo e a ponta a lift[1]: a de cima cobre a raiz da de baixo. `move` leva cada ponto a outra pose."""
    rows, inner = [], []

    for share, wide in shape:
        spot, middle = start + (end - start) * share, degrees + lean * share
        reach = max((surface.point(middle, spot) - surface.ring(spot)[0]).length, 0.02)
        rise = lift[0] + (lift[1] - lift[0]) * share ** 1.4
        row, deep = [], []

        for column in range(columns):
            across = 2.0 * column / (columns - 1) - 1.0
            turn = middle + math.degrees(across * max(wide * width, 0.0012) / reach)
            normal = surface.normal(turn, spot)
            ridge = keel * (1.0 - abs(across)) * min(1.0, wide * 1.6)
            row.append(surface.point(turn, spot) + normal * (rise + ridge))
            deep.append(row[-1] - normal * thick)

        rows.append(row)
        inner.append(deep)

    return sheet(rig, name, *moved(rows, inner, move), weights, cloth)


def scale(rig: Rig, name: str, surface: Surface, degrees: float, start: float, end: float, width: float, weights, lean: float = 0.0, lift: tuple = (0.004, 0.013), keel: float = 0.004, shape: tuple = SHIELD, thick: float = 0.004) -> list:
    """Uma escama de poder e, por baixo, a moldura escura que passa dela em volta: sem ela as vizinhas acesas viram uma
    mancha só."""
    frame = (lift[0] - 0.002, lift[1] - 0.0025)

    return [
        leaf(rig, f"{name}_moldura", surface, degrees, start, end + (end - start) * 0.10, width * 1.26, weights, "M_KnightPlate", lean, frame, keel, shape, thick, 3),
        leaf(rig, name, surface, degrees, start, end, width, weights, POWER, lean, lift, keel, shape, thick, 3),
    ]


def moved(rows: list, inner: list, move) -> tuple:
    """As linhas de fora e o passo até as de dentro, depois de levadas por `move` a outra pose."""
    if move is not None:
        rows, inner = ([[move(point) for point in row] for row in side] for side in (rows, inner))

    return rows, [[deep - point for deep, point in zip(low, row)] for low, row in zip(inner, rows)]


def hem_rows(surface: Surface, high: float, tips: list, bay: float, low: float, steps: int, shares: tuple) -> list:
    """As linhas de uma lâmina larga (lame), do alto à borda: em cada uma, (ponto do corpo, normal, altura)."""
    hem = []

    for one, two in zip(tips, tips[1:]):
        for step in range(steps):
            share = step / steps
            arc = (4.0 * share * (1.0 - share)) ** 0.85
            turn, spot, flare = (first + (second - first) * share for first, second in zip(one, two))
            hem.append((turn, spot + (high - spot) * bay * arc, flare * (1.0 - 0.45 * arc)))

    hem.append(tips[-1])

    return [[(surface.point(turn, high + (spot - high) * share), surface.normal(turn, high + (spot - high) * share), low + flare * share ** 2.2) for turn, spot, flare in hem] for share in shares]


def lame(rig: Rig, name: str, surface: Surface, high: float, tips: list, weights, cloth: str, bay: float = 0.4, thick: float = 0.007, low: float = 0.004, steps: int = 4, move=None):
    """Uma lâmina larga que abraça o corpo, de borda curva entre pontas: tips = (ângulo, altura, quanto abre). Entre
    duas pontas a borda recua em arco, `bay` do caminho até o alto, e abre menos. A abertura cresce para a borda, então
    a ponta sai para fora como um bico."""
    rows = hem_rows(surface, high, tips, bay, low, steps, (0.0, 0.35, 0.7, 1.0))
    outer = [[point + normal * lift for point, normal, lift in row] for row in rows]
    inner = [[point + normal * (lift - thick) for point, normal, lift in row] for row in rows]

    return sheet(rig, name, *moved(outer, inner, move), weights, cloth)


def groove(rig: Rig, name: str, surface: Surface, high: float, tips: list, weights, bay: float = 0.4, low: float = 0.004, steps: int = 4, move=None, shares: tuple = (0.80, 0.865)):
    """O sulco de poder que acompanha a borda da lâmina de mesmas medidas (lame), um fio acima dela."""
    rows = hem_rows(surface, high, tips, bay, low, steps, shares)
    outer = [[point + normal * (lift + 0.0035) for point, normal, lift in row] for row in rows]
    inner = [[point + normal * (lift - 0.003) for point, normal, lift in row] for row in rows]

    return sheet(rig, name, *moved(outer, inner, move), weights, POWER)


def vein(rig: Rig, name: str, plates: list, surface: Surface, path: tuple, width: float, weights, steps: int = 5):
    """Uma fenda de poder que corre sobre as placas já feitas: path = (ângulo, altura) na superfície. Cada ponto é
    lançado de fora contra elas, então a fenda assenta em qualquer camada; afina nas duas pontas."""
    trees = [BVHTree.FromPolygons([obj.matrix_world @ vertex.co for vertex in obj.data.vertices], [polygon.vertices[:] for polygon in obj.data.polygons]) for obj in plates]
    spots = [(one[0] + (two[0] - one[0]) * step / steps, one[1] + (two[1] - one[1]) * step / steps) for one, two in zip(path, path[1:]) for step in range(steps)] + [path[-1]]
    points, normals = [], []

    for turn, spot in spots:
        normal, base = surface.normal(turn, spot), surface.point(turn, spot)
        hits = [hit[0] for hit in (tree.ray_cast(base + normal * 0.20, -normal, 0.20) for tree in trees) if hit[0]]
        points.append(max(hits, key=lambda hit: (hit - base).dot(normal), default=base) + normal * 0.0012)
        normals.append(normal)

    rows, inner = [], []

    for index, (point, normal) in enumerate(zip(points, normals)):
        along = (points[min(index + 1, len(points) - 1)] - points[max(index - 1, 0)]).normalized()
        side = along.cross(normal).normalized() * max(width * math.sin(math.pi * (0.06 + 0.88 * index / (len(points) - 1))), 0.0006)
        rows.append([point - side, point + normal * 0.0012, point + side])
        inner.append([deep - normal * 0.004 for deep in rows[-1]])

    return sheet(rig, name, *moved(rows, inner, None), weights, POWER)


def charge(pieces: list) -> None:
    """Escreve em toda malha o UV que blade_energy.gdshader lê no poder da armadura: x = a altura no corpo mais 1 e
    y abaixo de -0,5, que muda em volta dele. A capa usa o mesmo x para a cor (art/vfx/knight_cloth.tres). O
    exportador glTF vira o V."""
    for obj in (piece for piece in pieces if OWN_UV not in piece):
        for layer in list(obj.data.uv_layers):
            obj.data.uv_layers.remove(layer)

        layer = obj.data.uv_layers.new(name="UVMap")
        spots = [obj.matrix_world @ vertex.co for vertex in obj.data.vertices]

        for loop in obj.data.loops:
            spot = spots[loop.vertex_index]
            layer.data[loop.index].uv = (1.0 + spot.z, 1.0 + 1.6 + 0.5 * (spot.x + spot.y))


def swag(rig: Rig, name: str, surface: Surface, half: float, side_spot: float, middle_spot: float, width: float, lift: float, weights, cloth: str, thick: float = 0.006):
    """Uma faixa em arco pendurada de lado a lado da frente (as da peça central do quadril), grossa no meio."""
    rows, inner = [], []

    for edge in (-1.0, 0.0, 1.0):
        row = []

        for step in range(-6, 7):
            share = abs(step) / 6.0
            spot = middle_spot + (side_spot - middle_spot) * share ** 1.5 + edge * width * (1.0 - 0.75 * share ** 2)
            normal = surface.normal(step / 6.0 * half, spot)
            row.append((surface.point(step / 6.0 * half, spot), normal, lift + 0.007 * (edge == 0.0)))

        rows.append([point + normal * rise for point, normal, rise in row])
        inner.append([point + normal * (rise - thick) for point, normal, rise in row])

    return sheet(rig, name, *moved(rows, inner, None), weights, cloth)
