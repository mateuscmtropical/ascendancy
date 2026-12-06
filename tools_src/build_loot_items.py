"""Itens do andar 1 que o jogador carrega no inventário: o que cada bicho
deixa (presa de javali, geleia de slime, pele de lobo enrolada, amuleto de goblin). Formas simples e
gordas, cores chapadas no jeito estilizado do jogo, para ler bem num ícone pequeno: o inventário
renderiza cada glb num cartão (features/inventory/item_icons.gd), como os itens do Genshin.

Cada um sai em art/items/<nome>.glb, centrado na origem, com uns 0,3 m na maior medida.

Uso:
  blender -b --factory-startup -P tools_src/build_loot_items.py
"""

import math
from pathlib import Path

import bpy

PROJECT_DIR = Path(__file__).resolve().parent.parent
OUTPUT_DIR = PROJECT_DIR / "art" / "items"


def material(name: str, color: tuple, roughness: float = 0.6, alpha: float = 1.0, emission: float = 0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Alpha"].default_value = alpha

    if emission > 0.0:
        shader.inputs["Emission Color"].default_value = (*color, 1.0)
        shader.inputs["Emission Strength"].default_value = emission

    if alpha < 1.0:
        mat.surface_render_method = "BLENDED"

    return mat


def finish(obj, mat, smooth: bool = True):
    obj.data.materials.append(mat)

    if smooth:
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.shade_smooth()

    return obj


def sphere(name: str, radius: float, location: tuple, scale: tuple = (1.0, 1.0, 1.0), segments: int = 32):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=segments // 2, radius=radius, location=location)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    return obj


def cylinder(name: str, radius: float, depth: float, location: tuple, rotation: tuple = (0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=radius, depth=depth, location=location, rotation=rotation)
    obj = bpy.context.active_object
    obj.name = name
    return obj


def torus(name: str, major: float, minor: float, location: tuple, rotation: tuple = (0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=major, minor_radius=minor, major_segments=40, minor_segments=12, location=location,
        rotation=rotation,
    )
    obj = bpy.context.active_object
    obj.name = name
    return obj


def cone(name: str, radius: float, depth: float, location: tuple, rotation: tuple = (0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cone_add(vertices=24, radius1=radius, radius2=0.0, depth=depth, location=location,
                                    rotation=rotation)
    obj = bpy.context.active_object
    obj.name = name
    return obj


def boar_tusk() -> None:
    ivory = material("ivory", (0.96, 0.9, 0.74), roughness=0.45)
    root = material("root", (0.45, 0.3, 0.22), roughness=0.8)
    tusk = cone("tusk", 0.05, 0.34, (0.0, 0.0, 0.0))
    bend = tusk.modifiers.new("bend", "SIMPLE_DEFORM")

    bend.deform_method = "BEND"
    bend.angle = math.radians(110.0)
    bend.deform_axis = "Y"
    finish(tusk, ivory)
    finish(cylinder("root", 0.052, 0.05, (0.0, 0.0, -0.17)), root)


def slime_jelly() -> None:
    jelly = material("jelly", (0.35, 0.9, 0.35), roughness=0.15, alpha=0.8, emission=0.25)
    shine = material("shine", (1.0, 1.0, 1.0), roughness=0.1, emission=1.0)
    blob = sphere("blob", 0.15, (0.0, 0.0, 0.0), (1.0, 1.0, 0.7))
    wobble = blob.modifiers.new("wobble", "DISPLACE")
    texture = bpy.data.textures.new("lumps", "CLOUDS")

    texture.noise_scale = 0.12
    wobble.texture = texture
    wobble.strength = 0.03
    finish(blob, jelly)
    finish(sphere("drop", 0.05, (0.13, 0.05, -0.05)), jelly)
    finish(sphere("shine", 0.025, (-0.05, -0.08, 0.07), (1.0, 0.6, 0.5)), shine)


def wolf_pelt() -> None:
    fur = material("fur", (0.36, 0.38, 0.44), roughness=0.95)
    belly = material("belly", (0.72, 0.68, 0.6), roughness=0.95)
    strap = material("strap", (0.42, 0.26, 0.16), roughness=0.8)
    roll = cylinder("roll", 0.1, 0.3, (0.0, 0.0, 0.0), (0.0, math.radians(90.0), 0.0))

    finish(roll, fur)
    finish(cylinder("inner", 0.06, 0.305, (0.0, 0.0, 0.0), (0.0, math.radians(90.0), 0.0)), belly)
    finish(torus("strap_a", 0.105, 0.012, (-0.08, 0.0, 0.0), (0.0, math.radians(90.0), 0.0)), strap)
    finish(torus("strap_b", 0.105, 0.012, (0.08, 0.0, 0.0), (0.0, math.radians(90.0), 0.0)), strap)
    finish(cone("tail", 0.04, 0.16, (0.0, -0.1, -0.06), (math.radians(110.0), 0.0, 0.0)), fur)


def goblin_charm() -> None:
    cord = material("cord", (0.45, 0.3, 0.18), roughness=0.9)
    bone = material("bone", (0.93, 0.88, 0.75), roughness=0.5)
    bead = material("bead", (0.85, 0.15, 0.12), roughness=0.3)
    jade = material("jade", (0.25, 0.7, 0.45), roughness=0.25, emission=0.3)

    finish(torus("cord", 0.11, 0.008, (0.0, 0.0, 0.05), (math.radians(90.0), 0.0, 0.0)), cord)
    finish(cone("fang", 0.03, 0.13, (0.0, 0.0, -0.11), (math.radians(180.0), 0.0, 0.0)), bone)
    finish(sphere("stone", 0.035, (0.0, -0.01, -0.03), (1.0, 0.6, 1.0)), jade)
    finish(sphere("bead_l", 0.018, (-0.06, 0.0, -0.035)), bead)
    finish(sphere("bead_r", 0.018, (0.06, 0.0, -0.035)), bead)


def export(name: str) -> None:
    path = OUTPUT_DIR / f"{name}.glb"
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True)
    print("WROTE", path)


BUILDERS = {
    "boar_tusk": boar_tusk,
    "slime_jelly": slime_jelly,
    "wolf_pelt": wolf_pelt,
    "goblin_charm": goblin_charm,
}


if __name__ == "__main__":
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    for item_name, build in BUILDERS.items():
        bpy.ops.wm.read_factory_settings(use_empty=True)
        build()
        export(item_name)
