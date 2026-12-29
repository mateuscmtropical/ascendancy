"""O set do cavaleiro renegado para o jogador vestir (art/apparel/<peça>_<male|female>.glb, PlayerOutfit): as mesmas
placas do chefe (boss_knight_armor.py, boss_knight_limbs.py, boss_knight_helm.py) feitas no esqueleto de cada sexo e
cortadas pelos slots do jogo. HEAD elmo_cavaleiro, BODY peitoral_cavaleiro (com as ombreiras: não há slot de ombro), CLOAK capa_cavaleiro
(com os ossos soltos que o CapeDrape balança), HANDS manoplas_cavaleiro e LEGS grevas_cavaleiro (com os pés, como
as grevas de ferro). O chefe veste todas (build_boss_knight.py usa slots()).

Uso (Colab, ferramentas/colab/blender.sh, sem pacotes):
  blender -b --factory-startup -P tools_src/build_knight_set.py
"""

import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

import boss_knight_helm as helm  # noqa: E402
import boss_knight_limbs as limbs  # noqa: E402
import cape_panels as panels  # noqa: E402
import build_apparel as apparel  # noqa: E402
from boss_knight_armor import TABARD, collar, light_up, shoulders, torso_surface, trunk  # noqa: E402
from boss_knight_shapes import Rig, charge  # noqa: E402

HAND_TRIANGLES = 1400  # as luvas (cascas das mãos do herói) passam de 3 mil
MAX_TRIANGLES = 16000


def slots(armature, meshes: dict, sex: str) -> dict:
    """id da peça -> função que faz as malhas dela, no esqueleto deste sexo."""
    sleeves = apparel.part(meshes, sex, "Arms")
    rig = Rig(armature)

    return {
        "elmo_cavaleiro": lambda: helm.helm(rig),
        "peitoral_cavaleiro": lambda: [*trunk(rig), *collar(rig, torso_surface(rig)), *shoulders(rig), *limbs.upper_arms(rig)],
        "capa_cavaleiro": lambda: cape(armature),
        "manoplas_cavaleiro": lambda: limbs.forearms(rig, sleeves),
        "grevas_cavaleiro": lambda: limbs.legs(rig),
    }


# ---------- as peças ----------

def cape(armature) -> list:
    """The knight and both wearers share one panel with five seams (CapeDrape)."""
    spine = [apparel.bone_head(armature, f"spine_0{i}").z for i in (1, 2, 3)]
    waist = spine[1] - 0.20
    top = apparel.bone_head(armature, "neck_01").z + 0.01
    shoulder = abs(apparel.bone_head(armature, "upperarm_l").x)
    vertices, weights = [], []
    for point, u in panels.knight(top, waist, shoulder):
        vertices.append(point)
        weights.append(panels.weights(point[2], u, spine, waist))

    apparel.CAPE_LINKS = 5
    step = (waist - panels.HEM) / 5
    apparel.add_sway_bones(armature, {
        column: [Vector(((column - 2) * 0.145, 0.228, waist - row * step)) for row in range(6)]
        for column in range(5)
    })
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    for col in range(5):
        armature.data.edit_bones[apparel.SWAY_BONE.format(col, 0)].parent = armature.data.edit_bones["spine_01"]
    bpy.ops.object.mode_set(mode="OBJECT")
    faces = apparel.grid_faces(panels.ROWS, panels.COLUMNS, False)
    return [apparel.add_weighted_mesh(armature, "capa", vertices, faces, weights, TABARD, True)]


# ---------- exportar ----------

def thin(obj, limit: int) -> None:
    """Reduz a malha a `limit` triângulos (colapso, misturando os pesos)."""
    triangles = sum(len(polygon.vertices) - 2 for polygon in obj.data.polygons)

    if triangles <= limit:
        return

    with bpy.context.temp_override(object=obj, active_object=obj):
        modifier = obj.modifiers.new("Decimate", "DECIMATE")
        modifier.ratio = limit / triangles
        bpy.ops.object.modifier_move_to_index(modifier="Decimate", index=0)
        bpy.ops.object.modifier_apply(modifier="Decimate")


def thin_shells(made: list) -> None:
    for obj in (obj for obj in made if obj.name.startswith("manoplas")):
        thin(obj, HAND_TRIANGLES)


def main() -> None:
    apparel.MAX_TRIANGLES = MAX_TRIANGLES
    apparel.slim = lambda piece: None  # o poder precisa do UV, que slim apaga; as peças já saem no limite
    apparel.OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    for sex in apparel.SEXES:
        for piece in list(slots(*apparel.load_body(sex), sex)):
            armature, meshes = apparel.load_body(sex)
            made = slots(armature, meshes, sex)[piece]()
            thin_shells(made)
            heaviest = sorted(((sum(len(p.vertices) - 2 for p in obj.data.polygons), obj.name) for obj in made), reverse=True)[:6]
            print(f"BUILT partes de {piece}_{sex}: {heaviest}")
            light_up()
            charge(made)
            apparel.export_piece(armature, made, apparel.OUTPUT_DIR / f"{piece}_{sex.lower()}.glb")


if __name__ == "__main__":
    main()
