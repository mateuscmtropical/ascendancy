"""Só a forma do cavaleiro renegado, em argila cinza e CPU: faz o corpo do chefe (build_boss_knight.py), abaixa os
braços como na figura de referência e tira frente, lado e costas, com e sem a capa, de fundo transparente (a
silhueta sai do canal alfa). Tudo na mesma escala: PIXELS por metro, com o chão na mesma linha.

Uso (Colab, ferramentas/colab/blender.sh):
  blender -b --factory-startup -P tools_src/render_knight_form.py
Saídas em build/knight_form/<vista>.png
"""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

import build_boss_knight as boss  # noqa: E402
import render_knight_preview as preview  # noqa: E402

OUT = preview.PROJECT / "build" / "knight_form"
PIXELS, SIZE = 480, (900, 1120)
GROUND = 40  # pixels abaixo do chão
HANG, ELBOW, SPREAD, CURL = 78.0, 6.0, 1.0, 22.0
ABOVE = 7.0  # graus que a câmera olha de cima, como na figura (o peito do pé aparece)
# vista: giro da câmera em volta do corpo, a capa aparece?
VIEWS = {"frente": (14.0, True), "frente_sem_capa": (14.0, False), "lado": (90.0, False), "costas": (180.0, False), "costas_capa": (180.0, True)}
# de perto: giro, centro (x, z) e pixels por metro
CLOSE = {"perto_busto": (14.0, 0.0, 1.62, 1100), "perto_quadril": (14.0, 0.0, 1.05, 1100), "perto_pernas": (35.0, 0.0, 0.42, 1000)}


def turn_bone(armature, name: str, degrees: float, axis: str) -> None:
    """Gira o osso em volta da cabeça dele, num eixo do mundo."""
    bpy.context.view_layer.update()
    bone = armature.pose.bones[name]
    to_local = armature.matrix_world.to_3x3().normalized().inverted()
    turn = (to_local @ Matrix.Rotation(math.radians(degrees), 3, axis) @ to_local.inverted()).to_4x4()
    head = Matrix.Translation(bone.head)
    bone.matrix = head @ turn @ head.inverted() @ bone.matrix


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    boss.build_body()
    preview.stage()
    scene = bpy.context.scene
    bpy.data.objects.remove(next(obj for obj in bpy.data.objects if obj.type == "MESH"), do_unlink=True)
    pieces = preview.load(preview.BOSS)
    armature = next(obj for obj in pieces if obj.type == "ARMATURE")

    for side, sign in (("l", 1.0), ("r", -1.0)):
        turn_bone(armature, f"upperarm_{side}", sign * HANG, "Y")
        turn_bone(armature, f"lowerarm_{side}", sign * ELBOW, "Y")
        turn_bone(armature, f"lowerarm_{side}", -14.0, "X")
        turn_bone(armature, f"thigh_{side}", -sign * SPREAD, "Y")

        for finger, joint in ((finger, joint) for finger in ("index", "middle", "ring", "pinky") for joint in (1, 2, 3)):
            turn_bone(armature, f"{finger}_{joint:02d}_{side}", sign * CURL, "Y")

    clay = bpy.data.materials.new("argila")
    clay.use_nodes = True
    shader = next(node for node in clay.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = (0.20, 0.20, 0.21, 1.0)
    shader.inputs["Roughness"].default_value = 0.55
    hidden = bpy.data.materials.new("some")
    hidden.use_nodes = True
    hidden.node_tree.nodes.clear()
    clear = hidden.node_tree.nodes.new("ShaderNodeBsdfTransparent")
    hidden.node_tree.links.new(clear.outputs[0], hidden.node_tree.nodes.new("ShaderNodeOutputMaterial").inputs[0])
    slots = [(slot, "Cloth" in slot.material.name) for obj in pieces if obj.type == "MESH" for slot in obj.material_slots]

    scene.render.resolution_x, scene.render.resolution_y = SIZE
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = "RGBA"
    scene.cycles.samples = 24
    camera = scene.camera
    camera.data.clip_end = 30.0

    views = {name: (degrees, has_cape, (SIZE[1] / 2.0 - GROUND) / PIXELS, 0.0, PIXELS) for name, (degrees, has_cape) in VIEWS.items()}
    views |= {name: (degrees, False, height, aside, pixels) for name, (degrees, aside, height, pixels) in CLOSE.items()}

    for view, (degrees, has_cape, height, aside, pixels) in views.items():
        for slot, is_cloth in slots:
            slot.material = hidden if is_cloth and not has_cape else clay

        # a câmera vai para a direita do corpo: ele aparece virado para a direita de quem olha, como na figura
        way = Matrix.Rotation(math.radians(-degrees), 3, "Z") @ Vector((0.0, -1.0, math.tan(math.radians(ABOVE)))).normalized()
        camera.location = Vector((aside, 0.0, height)) + way * 8.0
        camera.data.ortho_scale = max(SIZE) / pixels
        camera.rotation_euler = (-way).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = str(OUT / f"{view}.png")
        bpy.ops.render.render(write_still=True)
        print(f"RENDER {view}.png")


if __name__ == "__main__":
    main()
