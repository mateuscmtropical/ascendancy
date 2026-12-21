"""O set do cavaleiro renegado para o jogador vestir (art/apparel/<peça>_<male|female>.glb, PlayerOutfit): as mesmas
placas do chefe (boss_knight_armor.py, boss_knight_helm.py) feitas no corpo de cada sexo e cortadas pelos slots do
jogo. HEAD elmo_cavaleiro, BODY peitoral_cavaleiro (com as ombreiras: não há slot de ombro), CLOAK capa_cavaleiro
(com os ossos soltos que o ApparelSway balança), HANDS manoplas_cavaleiro e LEGS grevas_cavaleiro (com os pés, como
as grevas de ferro). O chefe veste todas (build_boss_knight.py usa slots()).

Uso (Colab, ferramentas/colab/blender.sh, sem pacotes):
  blender -b --factory-startup -P tools_src/build_knight_set.py
"""

import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))

import boss_knight_armor as armor  # noqa: E402
import boss_knight_helm as helm  # noqa: E402
import build_apparel as apparel  # noqa: E402

# as cascas do corpo passam de 2000 triângulos cada; reduzidas antes de juntar, as faixas acesas e os espinhos
# ficam inteiros (o slim do build_apparel reduziria a peça toda junta)
SHELL_TRIANGLES = 1600
MAX_TRIANGLES = 14000
SHELLS = ("cota", "bracais", "avambracos", "manoplas", "coxotes", "grevas", "escarpes")


def slots(armature, meshes: dict, sex: str) -> dict:
    """id da peça -> função que faz as malhas dela, no corpo de meshes."""
    body, sleeves, legs, feet = (apparel.part(meshes, sex, word) for word in ("Body", "Arms", "Legs", "Feet"))

    return {
        "elmo_cavaleiro": lambda: helm.helm(armature, meshes),
        "peitoral_cavaleiro": lambda: armor.breastplate(armature, body, sleeves, legs),
        "capa_cavaleiro": lambda: armor.cape(armature, body, sleeves),
        "manoplas_cavaleiro": lambda: armor.gauntlets(armature, sleeves),
        "grevas_cavaleiro": lambda: armor.greaves(armature, legs, feet),
    }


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


def main() -> None:
    apparel.MAX_TRIANGLES = MAX_TRIANGLES
    apparel.OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    for sex in apparel.SEXES:
        for piece in list(slots(*apparel.load_body(sex), sex)):
            armature, meshes = apparel.load_body(sex)
            made = slots(armature, meshes, sex)[piece]()

            for obj in made:
                thin(obj, SHELL_TRIANGLES if obj.name.startswith(SHELLS) else MAX_TRIANGLES)

            armor.light_up()
            apparel.export_piece(armature, made, apparel.OUTPUT_DIR / f"{piece}_{sex.lower()}.glb")


if __name__ == "__main__":
    main()
