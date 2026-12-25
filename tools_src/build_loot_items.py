"""Itens do andar 1 que o jogador carrega no inventário: o que cada bicho
deixa (presa de javali, geleia de slime, pele de lobo enrolada, amuleto de goblin). Formas simples e
gordas, cores chapadas no jeito estilizado do jogo, para ler bem num ícone pequeno: o inventário
renderiza cada glb num cartão (features/inventory/item_icons.gd), como os itens do Genshin.

Cada um sai em art/items/<nome>.glb, centrado na origem, com uns 0,3 m na maior medida.

Também a comida e as poções que as lojas vendem (pão, carne assada, poções de vida e de mana,
cristal de mana).

Uso:
  blender -b --factory-startup -P tools_src/build_loot_items.py [-- item item ...]
"""

import math
import sys
from pathlib import Path

import bpy
import mathutils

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


def swept_tusk(name: str, materials: list, root_share: float, stain_share: float):
    """Presa varrida ao longo de um arco: seção oval que afina até a ponta (fechada num vértice) e
    tampa na raiz. As faixas até root_share do comprimento levam o material da raiz (índice 1) e as
    seguintes, até stain_share, o marfim amarelado (índice 2)."""
    rings = 30
    segments = 20
    arc_radius = 0.16
    arc_angle = math.radians(120.0)
    root_radius = 0.042
    flatten = 0.78
    mesh = bpy.data.meshes.new(name)
    verts = []
    faces = []
    face_materials = []

    for ring in range(rings):
        share = ring / rings
        angle = arc_angle * share
        center = (arc_radius * math.sin(angle), 0.0, arc_radius * (1.0 - math.cos(angle)))
        normal = (-math.sin(angle), 0.0, math.cos(angle))
        radius = root_radius * (1.0 - share) ** 0.7 * (1.0 + 0.12 * max(0.0, 0.1 - share) * 10.0)

        for segment in range(segments):
            turn = math.tau * segment / segments
            along_normal = radius * math.cos(turn)
            sideways = radius * flatten * math.sin(turn)
            verts.append((center[0] + normal[0] * along_normal, sideways,
                          center[2] + normal[2] * along_normal))

    tip_angle = arc_angle
    verts.append((arc_radius * math.sin(tip_angle), 0.0, arc_radius * (1.0 - math.cos(tip_angle))))
    tip = len(verts) - 1

    for ring in range(rings - 1):
        middle = (ring + 0.5) / rings
        material_index = 1 if middle < root_share else 2 if middle < stain_share else 0

        for segment in range(segments):
            following = (segment + 1) % segments
            faces.append((ring * segments + segment, ring * segments + following,
                          (ring + 1) * segments + following, (ring + 1) * segments + segment))
            face_materials.append(material_index)

    for segment in range(segments):
        following = (segment + 1) % segments
        faces.append(((rings - 1) * segments + segment, (rings - 1) * segments + following, tip))
        face_materials.append(0)

    faces.append(tuple(reversed(range(segments))))
    face_materials.append(1)
    mesh.from_pydata(verts, [], faces)
    mesh.validate()

    for polygon, material_index in zip(mesh.polygons, face_materials):
        polygon.material_index = material_index
        polygon.use_smooth = True

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)

    for mat in materials:
        obj.data.materials.append(mat)

    return obj


def boar_tusk() -> None:
    """Presa curva de marfim que afina até a ponta, com a raiz escura de onde saiu da queixada."""
    ivory = material("ivory", (0.95, 0.89, 0.72), roughness=0.4)
    root = material("root", (0.2, 0.12, 0.07), roughness=0.85)
    stain = material("stain", (0.8, 0.66, 0.44), roughness=0.55)
    tusk = swept_tusk("tusk", [ivory, root, stain], root_share=0.18, stain_share=0.34)
    bounds = [tusk.matrix_world @ mathutils.Vector(corner) for corner in tusk.bound_box]
    middle = sum(bounds, mathutils.Vector()) / len(bounds)

    tusk.data.transform(mathutils.Matrix.Translation(-middle))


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


def bread() -> None:
    """Pão de campo: filão oval dourado, mais escuro na casca de cima, com três talhos claros."""
    crust = material("crust", (0.72, 0.42, 0.16), roughness=0.75)
    crumb = material("crumb", (0.96, 0.84, 0.6), roughness=0.9)
    loaf = sphere("loaf", 0.14, (0.0, 0.0, 0.0), (1.0, 0.62, 0.5))

    finish(loaf, crust)

    for index, x in enumerate((-0.07, 0.0, 0.07)):
        cut = sphere(f"cut_{index}", 0.05, (x, 0.0, 0.062), (0.25, 1.05, 0.18))
        cut.rotation_euler = (0.0, 0.0, math.radians(20.0))
        finish(cut, crumb)


def roast_meat() -> None:
    """Coxa assada: carne marrom-avermelhada em gota com o osso claro saindo e a ponta redonda."""
    meat = material("meat", (0.5, 0.2, 0.08), roughness=0.55)
    glaze = material("glaze", (0.75, 0.38, 0.12), roughness=0.3)
    bone = material("bone", (0.95, 0.9, 0.78), roughness=0.5)
    chunk = sphere("chunk", 0.11, (-0.04, 0.0, 0.0), (1.25, 1.0, 0.95))

    finish(chunk, meat)
    finish(sphere("glaze", 0.06, (-0.07, -0.06, 0.05), (1.2, 0.6, 0.8)), glaze)
    finish(cylinder("shaft", 0.022, 0.16, (0.12, 0.0, 0.0), (0.0, math.radians(90.0), 0.0)), bone)
    finish(sphere("knob_a", 0.03, (0.2, 0.02, 0.0)), bone)
    finish(sphere("knob_b", 0.03, (0.2, -0.02, 0.0)), bone)


def boar_cut(flesh: tuple, fat: tuple, glossy: float, seared: bool) -> None:
    """Pernil de javali: bloco de carne em gota com a capa de gordura por cima, o osso saindo e,
    assada, as marcas escuras do fogo."""
    meat = material("meat", flesh, roughness=glossy)
    rind = material("rind", fat, roughness=0.5)
    bone = material("bone", (0.95, 0.9, 0.78), roughness=0.5)
    char = material("char", (0.12, 0.06, 0.03), roughness=0.8)

    finish(sphere("chunk", 0.12, (-0.04, 0.0, 0.0), (1.3, 1.0, 0.8)), meat)
    finish(sphere("fat_cap", 0.1, (-0.05, 0.0, 0.05), (1.25, 0.95, 0.45)), rind)
    finish(cylinder("shaft", 0.022, 0.17, (0.13, 0.0, 0.0), (0.0, math.radians(90.0), 0.0)), bone)
    finish(sphere("knob_a", 0.03, (0.21, 0.02, 0.0)), bone)
    finish(sphere("knob_b", 0.03, (0.21, -0.02, 0.0)), bone)

    if seared:
        for index, x in enumerate((-0.12, -0.05, 0.02)):
            mark = cylinder(f"sear_{index}", 0.008, 0.2, (x, 0.0, 0.085), (math.radians(90.0), 0.0, 0.0))
            finish(mark, char)


def boar_meat() -> None:
    boar_cut((0.78, 0.25, 0.27), (0.95, 0.85, 0.8), 0.35, False)


def roasted_boar_meat() -> None:
    boar_cut((0.45, 0.17, 0.06), (0.8, 0.45, 0.15), 0.3, True)


def potion(liquid_color: tuple, glow: float) -> None:
    """Frasco redondo de vidro com o líquido colorido dentro, gargalo, rolha e um brilho."""
    glass = material("glass", (0.85, 0.92, 0.95), roughness=0.05, alpha=0.35)
    liquid = material("liquid", liquid_color, roughness=0.2, emission=glow)
    cork = material("cork", (0.6, 0.42, 0.24), roughness=0.9)
    shine = material("shine", (1.0, 1.0, 1.0), roughness=0.1, emission=1.0)

    finish(sphere("liquid", 0.095, (0.0, 0.0, -0.02)), liquid)
    finish(sphere("flask", 0.11, (0.0, 0.0, -0.02)), glass)
    finish(cylinder("neck", 0.035, 0.09, (0.0, 0.0, 0.11)), glass)
    finish(cylinder("cork", 0.032, 0.05, (0.0, 0.0, 0.17)), cork)
    finish(sphere("shine", 0.02, (-0.05, -0.08, 0.03), (1.0, 0.5, 1.4)), shine)


def honey() -> None:
    """Pote baixo de barro claro com mel até a boca, pano amarrado na tampa e um favo encostado."""
    clay = material("clay", (0.78, 0.62, 0.42), roughness=0.7)
    gold = material("gold", (1.0, 0.62, 0.08), roughness=0.12, emission=0.25)
    cloth = material("cloth", (0.93, 0.88, 0.76), roughness=0.95)
    cord = material("cord", (0.55, 0.16, 0.18), roughness=0.9)

    finish(sphere("pot", 0.11, (0.0, 0.0, 0.0), (1.0, 1.0, 0.82)), clay)
    finish(cylinder("band", 0.108, 0.05, (0.0, 0.0, 0.012)), gold)
    finish(cylinder("lid", 0.082, 0.05, (0.0, 0.0, 0.1)), cloth)
    finish(sphere("tuft", 0.075, (0.0, 0.0, 0.125), (1.0, 1.0, 0.35)), cloth)
    finish(torus("cord", 0.084, 0.009, (0.0, 0.0, 0.088)), cord)

    for index, (x, z) in enumerate(((0.12, -0.05), (0.16, 0.0), (0.12, 0.05), (0.2, -0.05), (0.2, 0.05), (0.08, 0.0))):
        cell = cylinder(f"cell_{index}", 0.03, 0.035, (x - 0.02, -0.09, z - 0.03), (math.radians(90.0), 0.0, 0.0))
        finish(cell, gold)


def health_potion() -> None:
    potion((0.85, 0.08, 0.1), 0.35)


def mana_potion() -> None:
    potion((0.15, 0.35, 0.95), 0.6)


def stamina_potion() -> None:
    potion((0.25, 0.8, 0.2), 0.45)


def bandage() -> None:
    """Rolo de linho: cilindro claro com a ponta solta caindo e uma fita marrom amarrando."""
    linen = material("linen", (0.92, 0.88, 0.78), roughness=0.95)
    tie = material("tie", (0.45, 0.28, 0.15), roughness=0.8)

    finish(cylinder("roll", 0.07, 0.1, (0.0, 0.0, 0.0), (math.radians(90.0), 0.0, 0.0)), linen)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -0.075, -0.06), scale=(0.09, 0.006, 0.12))
    finish(bpy.context.active_object, linen, smooth=False)
    finish(torus("tie", 0.071, 0.006, (0.0, 0.0, 0.0), (math.radians(90.0), 0.0, 0.0)), tie)


def stew() -> None:
    """Tigela de madeira com ensopado: carne, batata e cenoura boiando no caldo e a colher."""
    wood = material("wood", (0.45, 0.27, 0.13), roughness=0.8)
    broth = material("broth", (0.55, 0.28, 0.1), roughness=0.3)
    potato = material("potato", (0.9, 0.78, 0.45), roughness=0.7)
    carrot = material("carrot", (0.95, 0.45, 0.08), roughness=0.6)
    bowl = sphere("bowl", 0.13, (0.0, 0.0, 0.0), (1.0, 1.0, 0.55))

    finish(bowl, wood)
    finish(cylinder("broth", 0.115, 0.01, (0.0, 0.0, 0.045)), broth)
    finish(sphere("potato", 0.035, (0.04, 0.02, 0.055)), potato)
    finish(sphere("meat", 0.03, (-0.04, -0.03, 0.055)), material("meat", (0.45, 0.18, 0.07), roughness=0.6))
    finish(cylinder("carrot", 0.015, 0.03, (-0.01, 0.05, 0.055), (math.radians(90.0), 0.0, 0.0)), carrot)
    finish(cylinder("spoon", 0.008, 0.2, (0.07, -0.02, 0.1), (math.radians(60.0), 0.0, math.radians(30.0))), wood)


def mana_crystal() -> None:
    """Cristal de mana: bipirâmide azul lapidada (oito lados), brilhando por dentro."""
    crystal = material("crystal", (0.35, 0.6, 1.0), roughness=0.1, emission=0.8)
    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.08, radius2=0.0, depth=0.2, location=(0.0, 0.0, 0.1))
    top = bpy.context.active_object
    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.08, radius2=0.0, depth=0.12, location=(0.0, 0.0, -0.06),
                                    rotation=(math.radians(180.0), 0.0, 0.0))
    bottom = bpy.context.active_object

    finish(top, crystal, smooth=False)
    finish(bottom, crystal, smooth=False)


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
    "bread": bread,
    "roast_meat": roast_meat,
    "honey": honey,
    "health_potion": health_potion,
    "mana_potion": mana_potion,
    "mana_crystal": mana_crystal,
    "stamina_potion": stamina_potion,
    "bandage": bandage,
    "stew": stew,
    "boar_meat": boar_meat,
    "roasted_boar_meat": roasted_boar_meat,
}


if __name__ == "__main__":
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    chosen = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(BUILDERS)

    for item_name in chosen:
        build = BUILDERS[item_name]
        bpy.ops.wm.read_factory_settings(use_empty=True)
        build()
        export(item_name)
