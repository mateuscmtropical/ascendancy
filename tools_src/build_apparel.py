"""Roupas e armaduras do andar 1 (art/apparel/<peça>_<male|female>.glb), skinadas no mesmo esqueleto de 65
ossos dos heróis (art/characters/adventurer_*.gltf), para o jogo só pôr a malha no esqueleto do personagem
(PlayerOutfit) sem material caro nem osso novo.

Quase tudo nasce do próprio corpo: a casca é a malha do corpo (tronco, mangas, pernas, pés, mãos) copiada,
cortada pela região dos ossos e empurrada para fora pela normal, e herda os pesos do corpo, então dobra
igual a ele. O que não existe no corpo é feito aqui: a saia do sobretudo (abas que seguem as coxas, como o
casaco do caçador do Bloodborne), a capa (folha atrás das costas, presa no peito e solta para baixo), o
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


def cape(armature, body, name: str, cloth: str, hem_height: float, front: float):
    """Capa: folha nas costas, dos ombros à barra, abrindo para baixo; presa no peito em cima, na pelve no
    meio e só um pouco nas coxas embaixo."""
    top = bone_head(armature, "neck_01").z - 0.02
    center, half_x, half_y = body_ring([body], top - 0.12, 0.05)
    rows, columns = 9, 9
    vertices, weights = [], []

    for row in range(rows):
        t = row / (rows - 1)
        height = top + (hem_height - top) * t
        width = half_x * (1.05 + 0.55 * t)
        back = center.y - front * (half_y + 0.05 + 0.1 * t)

        for column in range(columns):
            u = -1.0 + 2.0 * column / (columns - 1)
            curl = (1.0 - u * u) * 0.06
            vertices.append((center.x + u * width, back - front * curl, height))
            upper = max(0.0, 1.0 - t * 2.5)
            legs = max(0.0, t - 0.6) * 0.5
            weights.append({"spine_03": upper, "pelvis": 1.0 - upper - legs, "thigh_l": legs / 2.0, "thigh_r": legs / 2.0})

    return add_weighted_mesh(armature, name, vertices, grid_faces(rows, columns, False), weights, cloth, True)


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
        "capa_viagem": [lambda: cape(armature, body, "capa", "red_wool", knee - 0.1, front)],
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
