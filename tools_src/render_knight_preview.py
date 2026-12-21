"""Prévia do cavaleiro renegado e do set dele em CPU (Cycles), sem GPU: folhas de contato para comparar com a
referência antes do print no jogo. Lê os .glb já feitos (build_boss_knight.py, build_knight_set.py) e posa tudo na
guarda da arma pesada do herói (art/animations/melee.glb, o mesmo esqueleto). A espada fica fincada ao lado do
chefe: a pegada na mão só o jogo mostra (WeaponHands).

Uso (Colab, ferramentas/colab/blender.sh):
  blender -b --factory-startup -P tools_src/render_knight_preview.py
Folhas em build/knight_preview/: chefe.png, set_male.png, set_female.png e pecas_male.png.
"""

import math
from pathlib import Path

import bpy
import numpy
from mathutils import Matrix, Vector

PROJECT = Path(__file__).resolve().parent.parent
OUT = PROJECT / "build" / "knight_preview"
BOSS = PROJECT / "art" / "bosses" / "forsworn_knight.glb"
SWORD = PROJECT / "art" / "weapons" / "espada_renegada.glb"
POSES = PROJECT / "art" / "animations" / "melee.glb"
POSE, POSE_FRAME = "Guard_Heavy_2H", 6
PIECES = ("elmo_cavaleiro", "peitoral_cavaleiro", "capa_cavaleiro", "manoplas_cavaleiro", "grevas_cavaleiro")
VIEWS = {
    "frente": Vector((0.0, -1.0, 0.12)),
    "tres_quartos": Vector((0.85, -1.0, 0.25)),
    "lado": Vector((1.0, 0.0, 0.1)),
    "costas": Vector((-0.3, 1.0, 0.18)),
}
SIZE = (420, 630)
SAMPLES = 20


# ---------- palco ----------

def stage() -> None:
    """Cena vazia: Cycles em CPU, fundo azul-acinzentado escuro (o metal precisa de algo para refletir), chão escuro
    e três luzes (principal, contra-luz e enchimento)."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = SAMPLES
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = SIZE
    scene.render.resolution_percentage = 100

    if hasattr(scene.render.image_settings, "media_type"):
        scene.render.image_settings.media_type = "IMAGE"

    scene.render.image_settings.file_format = "PNG"
    scene.world = bpy.data.worlds.new("fundo")
    scene.world.use_nodes = True
    background = next(node for node in scene.world.node_tree.nodes if node.type == "BACKGROUND")
    background.inputs["Color"].default_value = (0.05, 0.06, 0.085, 1.0)
    bpy.ops.mesh.primitive_plane_add(size=30.0)
    ground = bpy.data.materials.new("chao")
    ground.use_nodes = True
    next(node for node in ground.node_tree.nodes if node.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.03, 0.03, 0.035, 1.0)
    bpy.context.object.data.materials.append(ground)

    for name, spot, power, color in (
        ("principal", (-2.5, -3.0, 3.5), 900.0, (1.0, 0.97, 0.92)),
        ("contra", (2.5, 3.0, 3.0), 700.0, (0.75, 0.85, 1.0)),
        ("enchimento", (3.0, -2.0, 1.5), 200.0, (0.9, 0.93, 1.0)),
    ):
        light = bpy.data.lights.new(name, "AREA")
        light.energy, light.size, light.color = power, 3.0, color
        holder = bpy.data.objects.new(name, light)
        holder.location = spot
        holder.rotation_euler = (Vector((0.0, 0.0, 1.0)) - Vector(spot)).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(holder)

    camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    camera.data.type = "ORTHO"
    scene.collection.objects.link(camera)
    scene.camera = camera


def load(path: Path) -> list:
    """Importa um .glb/.gltf e devolve os objetos novos."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))

    return [obj for obj in bpy.data.objects if obj not in before]


def pose_action():
    """A ação da guarda, de melee.glb; o esqueleto que veio junto sai da cena."""
    for obj in load(POSES):
        bpy.data.objects.remove(obj, do_unlink=True)

    action = next(action for action in bpy.data.actions if action.name.startswith(POSE))
    action.use_fake_user = True

    return action


def pose(objects: list, action) -> None:
    for armature in (obj for obj in objects if obj.type == "ARMATURE"):
        animation = armature.animation_data or armature.animation_data_create()
        animation.action = action

        if getattr(animation, "action_slot", True) is None and action.slots:
            animation.action_slot = action.slots[0]

    bpy.context.scene.frame_set(int(action.frame_range[0]) + POSE_FRAME)


# ---------- tomadas ----------

def bounds(objects: list) -> tuple:
    """Centro e tamanho da caixa dos objetos visíveis, já posados."""
    graph = bpy.context.evaluated_depsgraph_get()
    seen = [obj.evaluated_get(graph) for obj in objects if obj.type == "MESH" and not obj.hide_render]
    corners = [obj.matrix_world @ Vector(corner) for obj in seen for corner in obj.bound_box]
    low = Vector([min(corner[axis] for corner in corners) for axis in range(3)])
    high = Vector([max(corner[axis] for corner in corners) for axis in range(3)])

    return (low + high) / 2.0, high - low


def shoot(name: str, center: Vector, height: float, view: str) -> Path:
    camera = bpy.context.scene.camera
    direction = VIEWS[view].normalized()
    camera.data.ortho_scale = height * 1.1
    camera.location = center + direction * 8.0
    camera.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
    camera.data.clip_end = 30.0
    path = OUT / f"{name}.png"
    bpy.context.scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    print(f"RENDER {path.name}")

    return path


def whole(objects: list, name: str, view: str) -> Path:
    center, size = bounds(objects)

    return shoot(name, center, max(size.z, max(size.x, size.y) * SIZE[1] / SIZE[0]), view)


def sheet(paths: list, columns: int, name: str) -> None:
    """Junta as tomadas numa folha, da esquerda para a direita e de cima para baixo."""
    images = [bpy.data.images.load(str(path)) for path in paths]
    width, height = images[0].size
    rows = math.ceil(len(images) / columns)
    canvas = numpy.zeros((rows * height, columns * width, 4), dtype=numpy.float32)

    for index, image in enumerate(images):
        pixels = numpy.empty(width * height * 4, dtype=numpy.float32)
        image.pixels.foreach_get(pixels)
        row, column = divmod(index, columns)
        top = (rows - 1 - row) * height
        canvas[top:top + height, column * width:(column + 1) * width] = pixels.reshape(height, width, 4)

    result = bpy.data.images.new(name, columns * width, rows * height, alpha=True)
    result.pixels.foreach_set(canvas.ravel())
    result.filepath_raw = str(OUT / f"{name}.png")
    result.file_format = "PNG"
    result.save()
    print(f"RENDER folha {name}.png")


# ---------- o que sai ----------

def boss() -> None:
    stage()
    action = pose_action()
    knight = load(BOSS)
    sword = load(SWORD)
    pose(knight, action)
    _, size = bounds(knight)

    # fincada no chão à direita dele, a ponta para baixo
    for obj in (obj for obj in sword if obj.parent is None):
        obj.matrix_world = Matrix.Translation((size.x * 0.5 + 0.25, -0.1, 1.47)) @ Matrix.Rotation(math.pi, 4, "X") @ obj.matrix_world

    armature = next(obj for obj in knight if obj.type == "ARMATURE")
    head = armature.matrix_world @ armature.pose.bones["Head"].head
    shots = [whole(knight + sword, f"chefe_{view}", view) for view in VIEWS]
    shots.append(shoot("chefe_elmo", head + Vector((0.0, 0.05, 0.12)), 0.85, "tres_quartos"))
    shots.append(shoot("chefe_elmo_frente", head + Vector((0.0, 0.0, 0.12)), 0.85, "frente"))
    shots.append(shoot("chefe_espada", Vector((size.x * 0.5 + 0.25, -0.1, 0.86)), 1.75, "frente"))
    sheet(shots, 4, "chefe")


def hero(sex: str) -> tuple:
    stage()
    action = pose_action()
    body = load(PROJECT / "art" / "characters" / f"adventurer_{sex}.gltf")
    pieces = {piece: load(PROJECT / "art" / "apparel" / f"{piece}_{sex}.glb") for piece in PIECES}
    everything = body + [obj for objects in pieces.values() for obj in objects]
    pose(everything, action)

    for strand in (obj for obj in body if obj.name.startswith("Hair_")):
        strand.hide_render = True

    return body, pieces, everything


def full_set(sex: str) -> None:
    body, _, everything = hero(sex)

    # como o PlayerOutfit: a roupa dele some sob o set fechado
    for cloth in (obj for obj in body if "_Ranger_" in obj.name or obj.name in ("Head_Skin", "Eyes", "Eyebrows")):
        cloth.hide_render = True

    sheet([whole(everything, f"set_{sex}_{view}", view) for view in VIEWS], 4, f"set_{sex}")


def each_piece(sex: str) -> None:
    """Cada peça sozinha sobre o herói: o que a roupa dele mostra por baixo e o cabelo sob o elmo."""
    body, pieces, everything = hero(sex)
    shots = []

    for piece, objects in pieces.items():
        for obj in everything:
            obj.hide_render = obj not in body and obj not in objects

        for strand in (obj for obj in body if obj.name.startswith("Hair_")):
            strand.hide_render = piece == "elmo_cavaleiro"

        shots.append(whole(body + objects, f"peca_{piece}_{sex}", "costas" if piece == "capa_cavaleiro" else "tres_quartos"))

    sheet(shots, 5, f"pecas_{sex}")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    boss()
    full_set("male")
    full_set("female")
    each_piece("male")
