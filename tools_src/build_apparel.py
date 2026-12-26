"""Roupas e armaduras do andar 1 (art/apparel/<peça>_<male|female>.glb), skinadas no mesmo esqueleto de 65
ossos dos heróis (art/characters/adventurer_*.gltf), para o jogo só pôr a malha no esqueleto do personagem
(PlayerOutfit) sem material caro nem osso novo.

Quase tudo nasce do próprio corpo: a casca é a malha do corpo (tronco, mangas, pernas, pés, mãos) copiada,
cortada pela região dos ossos e empurrada para fora pela normal, e herda os pesos do corpo, então dobra
igual a ele. O que não existe no corpo é feito aqui: a saia do sobretudo (abas que seguem as coxas, como o
casaco do caçador do Bloodborne), a capa (mantelete nos ombros e, por cima dele, o pano das costas, que cai a
prumo do ponto mais saliente e tem ossos soltos sway_* para o jogo balançar: a única peça com osso novo), o
elmo de aba larga (casco de revolução preso na cabeça) e a gola. O capuz é o do pacote CC0 do Quaternius
(Male/Female_Ranger_Head_Hood), já skinado.

Cores lineares (o Blender trabalha em linear). Materiais simples e opacos; a capa tem as duas faces.

Uso (Colab, ferramentas/colab/blender.sh, pacote outfits):
  blender -b --factory-startup -P tools_src/build_apparel.py
"""

import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

PROJECT_DIR = Path(__file__).resolve().parent.parent
CHARACTER_DIR = PROJECT_DIR / "art" / "characters"
OUTPUT_DIR = PROJECT_DIR / "art" / "apparel"
HOOD_DIR = PROJECT_DIR / "tools" / "vendor" / "outfits" / "Modular Character Outfits - Fantasy[Standard]" / "Exports" / "glTF (Godot-Unreal)" / "Modular Parts"
SEXES = ("Male", "Female")
HOOD_TEXTURE_SIZE = 512
MAX_TRIANGLES = 2500

# Cor linear, rugosidade e metal de cada pano
CLOTH = {
    "iron": ((0.32, 0.34, 0.4), 0.38, 0.85),
    "iron_dark": ((0.16, 0.16, 0.2), 0.45, 0.8),
    "linen": ((0.62, 0.52, 0.36), 0.95, 0.0),
    "brown_leather": ((0.2, 0.09, 0.035), 0.6, 0.0),
    "black_leather": ((0.018, 0.017, 0.022), 0.42, 0.0),
    "black_trim": ((0.25, 0.17, 0.05), 0.35, 0.7),
    "red_wool": ((0.35, 0.035, 0.03), 0.9, 0.0),
    "glove_leather": ((0.13, 0.06, 0.025), 0.65, 0.0),
}

HAND_GROUPS = ("hand_", "index_", "middle_", "pinky_", "ring_", "thumb_")

# Capa: o pano das costas. O jogo (PlayerOutfit) balança os ossos sway_<corrente>_<elo> que vêm na peça.
SWAY_BONE = "sway_{}_{}"
CAPE_CHAINS = (-0.8, 0.0, 0.8)  # onde fica cada corrente na largura do pano (-1 a 1)
CAPE_LINKS = 4  # ossos por corrente, do fim da parte presa até a barra
CAPE_PINNED = 0.1  # metros do alto do pano presos no peito (spine_03), sem balançar
CAPE_CLEARANCE = 0.042  # folga do pano sobre a pele: passa por cima do mantelete e do peitoral de ferro
CAPE_OVER_PLATE = 0.03  # folga a mais, depois do mantelete: a placa das costas do peitoral de ferro furava o pano
CAPE_MANTLE = 0.03  # folga do mantelete dos ombros
CAPE_ROWS, CAPE_COLUMNS = 15, 9  # a malha do pano
CAPE_PROFILE_STEPS = 8  # medidas do perfil das costas entre duas linhas da malha do pano


def material(name: str, double_sided: bool = False):
    color, roughness, metallic = CLOTH[name]
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    mat.use_backface_culling = not double_sided

    return mat


# ---------- o corpo ----------

def load_body(sex: str):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(CHARACTER_DIR / f"adventurer_{sex.lower()}.gltf"))
    armature = next(obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE")
    meshes = {obj.name: obj for obj in bpy.context.scene.objects if obj.type == "MESH"}

    return armature, meshes


def part(meshes: dict, sex: str, word: str):
    """A malha do corpo pelo nome depois de <Sexo>_Ranger_ (Body, Arms, Legs, Feet...)."""
    names = sorted((name for name in meshes if name.startswith(f"{sex}_Ranger_{word}")), key=len)

    return meshes[names[0]]


def bone_head(armature, bone: str) -> Vector:
    return armature.matrix_world @ armature.data.bones[bone].head_local


def dominant_group(obj, vertex) -> str:
    best = max(vertex.groups, key=lambda group: group.weight, default=None)

    return obj.vertex_groups[best.group].name if best else ""


def shell(armature, source, name: str, offset: float, keep, cloth: str):
    """Cópia da malha do corpo com só os vértices que keep(grupo dominante, ponto no mundo, índice do
    material) aceita, empurrada `offset` metros para fora pela normal. Pesos e modificador de armadura
    vêm juntos."""
    obj = source.copy()
    obj.data = source.data.copy()
    obj.name = name
    bpy.context.scene.collection.objects.link(obj)
    scale = obj.matrix_world.to_scale().x
    mesh = bmesh.new()
    mesh.from_mesh(obj.data)
    deform = mesh.verts.layers.deform.active
    names = {index: group.name for index, group in enumerate(obj.vertex_groups)}
    material_by_vertex = {}

    for face in mesh.faces:
        for vertex in face.verts:
            material_by_vertex.setdefault(vertex.index, face.material_index)

    doomed = []

    for vertex in mesh.verts:
        weights = vertex[deform]
        group = names.get(max(weights.keys(), key=lambda key: weights[key]), "") if weights else ""

        if not keep(group, obj.matrix_world @ vertex.co, material_by_vertex.get(vertex.index, 0)):
            doomed.append(vertex)

    bmesh.ops.delete(mesh, geom=doomed, context="VERTS")
    mesh.normal_update()

    for vertex in mesh.verts:
        vertex.co += vertex.normal * (offset / scale)

    mesh.to_mesh(obj.data)
    mesh.free()
    obj.data.materials.clear()
    obj.data.materials.append(material(cloth))

    for polygon in obj.data.polygons:
        polygon.material_index = 0
        polygon.use_smooth = True

    return obj


# ---------- peças feitas aqui ----------

def add_weighted_mesh(armature, name: str, vertices: list, faces: list, weights: list, cloth: str, double_sided: bool = False):
    """Malha nova presa na armadura: weights[i] = {osso: peso} de cada vértice (no mundo)."""
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.materials.append(material(cloth, double_sided))
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)

    for polygon in data.polygons:
        polygon.use_smooth = True

    for index, bones in enumerate(weights):
        for bone, weight in bones.items():
            group = obj.vertex_groups.get(bone) or obj.vertex_groups.new(name=bone)
            group.add([index], weight, "REPLACE")

    obj.parent = armature
    modifier = obj.modifiers.new("Armature", "ARMATURE")
    modifier.object = armature

    return obj


def grid_faces(rows: int, columns: int, closed: bool) -> list:
    """Quads de uma grade de rows x columns pontos (closed: a última coluna liga na primeira)."""
    span = columns if closed else columns - 1

    return [
        (row * columns + column, row * columns + (column + 1) % columns, (row + 1) * columns + (column + 1) % columns, (row + 1) * columns + column)
        for row in range(rows - 1) for column in range(span)
    ]


def body_ring(sources: list, height: float, band: float) -> tuple:
    """Centro e meias-larguras (x, y) do corpo numa altura, pelos vértices das malhas a ±band dela."""
    points = [obj.matrix_world @ vertex.co for obj in sources for vertex in obj.data.vertices]
    near = [point for point in points if abs(point.z - height) < band] or points
    xs = [point.x for point in near]
    ys = [point.y for point in near]

    return Vector(((max(xs) + min(xs)) / 2.0, (max(ys) + min(ys)) / 2.0, height)), (max(xs) - min(xs)) / 2.0, (max(ys) - min(ys)) / 2.0


def skirt(armature, legs, name: str, cloth: str, hem_height: float, front: float, flare: float):
    """Saia do sobretudo, da cintura à barra: anel elíptico aberto na frente. Em cima segue a pelve; para
    baixo, cada lado segue a coxa do seu lado (as abas acompanham o passo)."""
    waist = bone_head(armature, "pelvis").z + 0.06
    left_x = bone_head(armature, "thigh_l").x
    rows, columns = 7, 22
    gap = math.radians(38.0)
    vertices, weights = [], []

    for row in range(rows):
        t = row / (rows - 1)
        height = waist + (hem_height - waist) * t
        center, half_x, half_y = body_ring([legs], height, 0.04)
        grow = 0.035 + flare * t

        for column in range(columns):
            angle = gap / 2.0 + (2.0 * math.pi - gap) * column / (columns - 1)
            # ângulo 0 aponta para a frente (front = sinal de y da frente)
            x = center.x + math.sin(angle) * (half_x + grow)
            y = center.y + front * math.cos(angle) * (half_y + grow)
            share_left = min(max(0.5 + 0.5 * math.sin(angle) * math.copysign(1.0, left_x), 0.0), 1.0)
            vertices.append((x, y, height))
            weights.append({"pelvis": 1.0 - t, "thigh_l": t * share_left, "thigh_r": t * (1.0 - share_left)})

    return add_weighted_mesh(armature, name, vertices, grid_faces(rows, columns, False), weights, cloth, True)


def back_tree(sources: list) -> BVHTree:
    points, faces = [], []

    for obj in sources:
        first = len(points)
        points += [obj.matrix_world @ vertex.co for vertex in obj.data.vertices]
        faces += [tuple(first + index for index in polygon.vertices) for polygon in obj.data.polygons]

    return BVHTree.FromPolygons(points, faces)


def rear_at(tree: BVHTree, x: float, height: float, front: float) -> float:
    """Quanto as costas saem para trás em (x, altura), por um raio vindo de trás; 0 onde não há corpo."""
    hit = tree.ray_cast(Vector((x, -front, height)), Vector((0.0, front, 0.0)))[0]

    return -front * hit.y if hit else 0.0


def hanging(rears: list) -> list:
    """O pano pendurado sobre um perfil das costas (de cima para baixo): não entra no corpo, cai a prumo abaixo
    de cada saliência e fica esticado em linha reta entre dois pontos de apoio (dos ombros até a bolsa do cinto)."""
    plumb = [max(rears[:row + 1]) for row in range(len(rears))]
    last = len(plumb) - 1

    return [
        max(plumb[above] + (plumb[below] - plumb[above]) * (row - above) / max(below - above, 1) for above in range(row + 1) for below in range(row, last + 1))
        for row in range(len(plumb))
    ]


def cape_weights(u: float, links: float) -> dict:
    """Pesos de um ponto do pano: `links` elos abaixo da parte presa (até 0: preso em spine_03) e u na largura.
    No meio de um elo o ponto é dele; na junta, metade de cada vizinho; entre duas correntes, das duas."""
    if links <= 0.0:
        return {"spine_03": 1.0}

    link = min(int(links), CAPE_LINKS - 1)
    share = min(links - link, 1.0)
    neighbour = link - 1 if share < 0.5 else min(link + 1, CAPE_LINKS - 1)
    along = [(link, 1.0 - abs(share - 0.5)), (neighbour, abs(share - 0.5))]
    spacing = CAPE_CHAINS[1] - CAPE_CHAINS[0]
    reach = min(max(u, CAPE_CHAINS[0]), CAPE_CHAINS[-1])
    across = [(chain, max(0.0, 1.0 - abs(reach - spot) / spacing)) for chain, spot in enumerate(CAPE_CHAINS)]
    weights = {}

    for (bone_link, link_weight), (chain, chain_weight) in ((a, b) for a in along for b in across):
        bone = "spine_03" if bone_link < 0 else SWAY_BONE.format(chain, bone_link)
        weights[bone] = weights.get(bone, 0.0) + link_weight * chain_weight

    return {bone: weight for bone, weight in weights.items() if weight > 0.0}


def add_sway_bones(armature, joints: dict) -> None:
    """Correntes de ossos soltos na armadura: joints[corrente] = pontos (mundo) de cada junta, a última só a ponta."""
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    to_local = armature.matrix_world.inverted()

    for (chain, points), link in ((item, link) for item in joints.items() for link in range(CAPE_LINKS)):
        bone = armature.data.edit_bones.new(SWAY_BONE.format(chain, link))
        bone.head = to_local @ points[link]
        bone.tail = to_local @ points[link + 1]
        bone.parent = armature.data.edit_bones[SWAY_BONE.format(chain, link - 1) if link else "spine_03"]

    bpy.ops.object.mode_set(mode="OBJECT")


def cape(armature, sources: list, name: str, cloth: str, hem_height: float, front: float, flare: float = 0.45):
    """O pano da capa: sai do pé do pescoço por cima do mantelete, veste as costas em cima (cada coluna pendurada
    no perfil das costas ali, hanging) e cai até a barra, abrindo para baixo. Os primeiros CAPE_PINNED metros vão
    presos no peito; o resto segue três correntes de ossos soltos (add_sway_bones), que o jogo balança. flare: quanto
    a barra abre além da largura dos ombros."""
    top = bone_head(armature, "neck_01").z + 0.01
    free = top - CAPE_PINNED
    shoulder = abs(bone_head(armature, "upperarm_l").x)
    tree = back_tree(sources)
    rows, columns = CAPE_ROWS, CAPE_COLUMNS
    fine = CAPE_PROFILE_STEPS * (rows - 1) + 1  # o perfil das costas é medido mais fino que a malha: o cinto cabe entre duas linhas
    heights = [top + (hem_height - top) * step / (fine - 1) for step in range(fine)]
    widths = [shoulder * (0.92 + flare * step / (fine - 1)) for step in range(fine)]
    sides = [-1.0 + 2.0 * column / (columns - 1) for column in range(columns)]
    # depths[coluna][passo]: o pano pendurado naquela faixa das costas
    depths = [hanging([rear_at(tree, u * widths[step], heights[step], front) + CAPE_CLEARANCE + CAPE_OVER_PLATE * min((top - heights[step]) / 0.08, 1.0) for step in range(fine)]) for u in sides]
    link_length = (free - hem_height) / CAPE_LINKS

    def point(row: int, column: int) -> Vector:
        step = row * CAPE_PROFILE_STEPS

        return Vector((sides[column] * widths[step], -front * depths[column][step], heights[step]))

    def joint(spot: float, link: int) -> Vector:
        """Ponto do pano na largura `spot` (-1 a 1), `link` elos abaixo da parte presa."""
        column = (spot + 1.0) / 2.0 * (columns - 1)
        row = min((top - free + link_length * link) / (top - hem_height) * (rows - 1), rows - 1.001)
        upper = point(int(row), int(column)).lerp(point(int(row), min(int(column) + 1, columns - 1)), column - int(column))
        lower = point(int(row) + 1, int(column)).lerp(point(int(row) + 1, min(int(column) + 1, columns - 1)), column - int(column))

        return upper.lerp(lower, row - int(row))

    vertices = [tuple(point(row, column)) for row in range(rows) for column in range(columns)]
    weights = [cape_weights(sides[column], (free - point(row, column).z) / link_length) for row in range(rows) for column in range(columns)]
    add_sway_bones(armature, {chain: [joint(spot, link) for link in range(CAPE_LINKS + 1)] for chain, spot in enumerate(CAPE_CHAINS)})

    return add_weighted_mesh(armature, name, vertices, grid_faces(rows, columns, False), weights, cloth, True)


def mantle(armature, body, arms, name: str, cloth: str, front: float):
    """Mantelete da capa: a casca dos ombros e do pé do pescoço, que é o que deixa a capa vestida no corpo. Atrás
    desce um palmo abaixo do ombro (o pano sai dali); na frente fica na altura da clavícula, como gola."""
    shoulder = bone_head(armature, "upperarm_l")
    spine = bone_head(armature, "spine_03")
    edge = lambda point: shoulder.z - 0.1 + 0.11 * min(max(front * (point.y - spine.y) / 0.08, 0.0), 1.0)
    covered = lambda group, point, slot: point.z > edge(point) and abs(point.x) < abs(shoulder.x) + 0.06

    return [
        lambda: shell(armature, body, name, CAPE_MANTLE, covered, cloth),
        lambda: shell(armature, arms, name + "_ombros", CAPE_MANTLE, lambda g, p, s: s == 0 and covered(g, p, s), cloth),
    ]


def collar(armature, body, name: str, cloth: str, front: float):
    """Gola alta dobrada do sobretudo, em volta do pescoço, aberta na frente."""
    neck = bone_head(armature, "neck_01")
    center, half_x, half_y = body_ring([body], neck.z - 0.03, 0.03)
    rows, columns = 3, 14
    gap = math.radians(70.0)
    vertices, weights = [], []

    for row in range(rows):
        height = neck.z - 0.05 + 0.07 * row
        grow = 0.02 + 0.025 * row

        for column in range(columns):
            angle = gap / 2.0 + (2.0 * math.pi - gap) * column / (columns - 1)
            vertices.append((center.x + math.sin(angle) * (half_x * 0.75 + grow), center.y + front * math.cos(angle) * (half_y * 0.8 + grow), height))
            weights.append({"spine_03": 1.0})

    return add_weighted_mesh(armature, name, vertices, grid_faces(rows, columns, False), weights, cloth, True)


def kettle_helm(armature, meshes: dict, name: str):
    """Chapéu de ferro (kettle hat): casco redondo sobre a cabeça e aba larga, preso no osso Head."""
    head_points = [obj.matrix_world @ vertex.co for key, obj in meshes.items() if key.startswith("Head") for vertex in obj.data.vertices]
    top = max(point.z for point in head_points)
    xs = [point.x for point in head_points]
    ys = [point.y for point in head_points]
    center = Vector(((max(xs) + min(xs)) / 2.0, (max(ys) + min(ys)) / 2.0))
    radius = max(max(xs) - min(xs), max(ys) - min(ys)) / 2.0 + 0.02
    # perfil (raio, altura a partir do topo), de dentro da aba para o cume: assim as faces olham
    # para fora. A aba fica na testa, acima dos olhos.
    profile = [
        (radius * 0.94, -0.055), (radius * 0.98, -0.075), (radius * 1.5, -0.1), (radius * 1.6, -0.105), (radius * 1.55, -0.09),
        (radius * 1.02, -0.065), (radius, -0.055), (radius * 0.9, 0.005), (radius * 0.55, 0.045), (0.0, 0.06),
    ]
    columns = 24
    vertices = [(center.x + r * math.cos(2.0 * math.pi * c / columns), center.y + r * math.sin(2.0 * math.pi * c / columns), top + z) for r, z in profile for c in range(columns)]
    weights = [{"Head": 1.0}] * len(vertices)

    return add_weighted_mesh(armature, name, vertices, grid_faces(len(profile), columns, True), weights, "iron")


# ---------- cada peça ----------

def is_hand(group: str) -> bool:
    return group.startswith(HAND_GROUPS)


def piece_recipes(armature, meshes: dict, sex: str) -> dict:
    """Cada peça: lista de funções que fazem as malhas (unidas no fim)."""
    body, arms, legs, feet = (part(meshes, sex, word) for word in ("Body", "Arms", "Legs", "Feet"))
    torso = [obj for key, obj in meshes.items() if f"{sex}_Ranger_Body" in key or f"{sex}_Ranger_Legs" in key]  # com os cintos
    eyes = [meshes["Eyes"].matrix_world @ vertex.co for vertex in meshes["Eyes"].data.vertices]
    front = 1.0 if sum(point.y for point in eyes) / len(eyes) > bone_head(armature, "Head").y else -1.0
    knee = bone_head(armature, "calf_l").z
    chest = ("spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r", "neck_01")
    sleeve = lambda group, point, slot: slot == 0 and group.startswith(("upperarm", "lowerarm", "clavicle"))

    return {
        "peitoral_ferro": [lambda: shell(armature, body, "peitoral", 0.022, lambda g, p, s: g.startswith(chest), "iron")],
        "gibao": [
            lambda: shell(armature, body, "gibao", 0.014, lambda g, p, s: True, "linen"),
            lambda: shell(armature, arms, "gibao_mangas", 0.01, sleeve, "linen"),
        ],
        "sobretudo_couro": coat(armature, body, arms, legs, "brown_leather", knee, front),
        "sobretudo_preto": coat(armature, body, arms, legs, "black_leather", knee - 0.12, front),
        "capa_viagem": mantle(armature, body, arms, "capa_mantelete", "red_wool", front) + [lambda: cape(armature, torso + [arms], "capa", "red_wool", knee - 0.1, front)],
        "elmo_ferro": [lambda: kettle_helm(armature, meshes, "elmo")],
        "manoplas_ferro": [lambda: shell(armature, arms, "manoplas", 0.008, lambda g, p, s: is_hand(g) or g.startswith("lowerarm"), "iron")],
        "luvas_couro": [lambda: shell(armature, arms, "luvas", 0.004, lambda g, p, s: s == 1 and is_hand(g), "glove_leather")],
        "grevas_ferro": [
            lambda: shell(armature, legs, "grevas", 0.016, lambda g, p, s: g.startswith(("calf", "foot")), "iron"),
            lambda: shell(armature, feet, "grevas_pes", 0.01, lambda g, p, s: True, "iron_dark"),
        ],
        "botas_couro": [lambda: shell(armature, feet, "botas", 0.006, lambda g, p, s: True, "brown_leather")],
    }


def coat(armature, body, arms, legs, cloth: str, hem: float, front: float) -> list:
    return [
        lambda: shell(armature, body, "casaco", 0.026, lambda g, p, s: True, cloth),
        lambda: shell(armature, arms, "casaco_mangas", 0.018, lambda g, p, s: s == 0 and g.startswith(("upperarm", "lowerarm", "clavicle")), cloth),
        lambda: skirt(armature, legs, "casaco_saia", cloth, hem, front, 0.12),
        lambda: collar(armature, body, "casaco_gola", cloth, front),
    ]


def slim(piece) -> None:
    """Cor lisa não precisa de UV nem de cor de vértice; acima de MAX_TRIANGLES a malha é reduzida
    (colapso, que mistura os pesos dos vértices juntados): roupa é uma malha a mais no skinning."""
    triangles = sum(len(polygon.vertices) - 2 for polygon in piece.data.polygons)

    for layer in list(piece.data.uv_layers):
        piece.data.uv_layers.remove(layer)

    for attribute in list(piece.data.color_attributes):
        piece.data.color_attributes.remove(attribute)

    if triangles <= MAX_TRIANGLES:
        return

    modifier = piece.modifiers.new("Decimate", "DECIMATE")
    modifier.ratio = MAX_TRIANGLES / triangles

    with bpy.context.temp_override(object=piece, active_object=piece):
        bpy.ops.object.modifier_move_to_index(modifier="Decimate", index=0)
        bpy.ops.object.modifier_apply(modifier="Decimate")


def export_piece(armature, objects: list, path: Path) -> None:
    with bpy.context.temp_override(active_object=objects[0], selected_editable_objects=objects):
        bpy.ops.object.join()

    piece = objects[0]
    slim(piece)
    bpy.ops.object.select_all(action="DESELECT")
    piece.select_set(True)
    armature.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True, export_skins=True, export_animations=False, export_yup=True)
    print(f"BUILT {path.name}: {sum(len(p.vertices) - 2 for p in piece.data.polygons)} triângulos")


def build_hood(sex: str) -> None:
    """O capuz CC0 do Quaternius, com a textura reduzida (o atlas de 2048 é do traje inteiro)."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(HOOD_DIR / f"{sex}_Ranger_Head_Hood.gltf"))

    for image in bpy.data.images:
        if image.size[0] > HOOD_TEXTURE_SIZE:
            image.scale(HOOD_TEXTURE_SIZE, HOOD_TEXTURE_SIZE)

    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT_DIR / f"capuz_{sex.lower()}.glb"), export_format="GLB", use_selection=True, export_skins=True, export_animations=False, export_yup=True, export_image_format="JPEG")
    print(f"BUILT capuz_{sex.lower()}.glb")


def main() -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    chosen = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

    for sex in SEXES:
        armature, meshes = load_body(sex)
        recipes = piece_recipes(armature, meshes, sex)

        for piece_name in [name for name in recipes if not chosen or name in chosen]:
            built = [make() for make in recipes[piece_name]]
            export_piece(armature, built, OUTPUT_DIR / f"{piece_name}_{sex.lower()}.glb")
            armature, meshes = load_body(sex)
            recipes = piece_recipes(armature, meshes, sex)

        if not chosen or "capuz" in chosen:
            build_hood(sex)


if __name__ == "__main__":
    main()
