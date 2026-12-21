"""O set do cavaleiro renegado para o jogador vestir (art/apparel/<peça>_<male|female>.glb, PlayerOutfit): as mesmas
placas do chefe (boss_knight_armor.py, boss_knight_helm.py) feitas no corpo de cada sexo e cortadas pelos slots do
jogo. HEAD elmo_cavaleiro, BODY peitoral_cavaleiro (com as ombreiras: não há slot de ombro), CLOAK capa_cavaleiro
(com os ossos soltos que o ApparelSway balança), HANDS manoplas_cavaleiro e LEGS grevas_cavaleiro (com os pés, como
as grevas de ferro). O chefe veste todas (build_boss_knight.py usa slots()).

A luz azul não contorna as placas (as bordas são de aço escuro): são rachaduras finas e tortas, como raios, nas
costelas do peito, nas ombreiras, nas coxas, canelas e antebraços.

Uso (Colab, ferramentas/colab/blender.sh, sem pacotes):
  blender -b --factory-startup -P tools_src/build_knight_set.py
"""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

import boss_knight_helm as helm  # noqa: E402
import build_apparel as apparel  # noqa: E402
from boss_knight_armor import (  # noqa: E402
    MAIL, PLATE, RIM, TABARD, cup_ring, dome, drop_trinkets, facing, hanging_sheet, hoop, light_up, only, plate, scales,
    shoulders, spike, tasset, torn, trunk, vein, zigzag,
)

# as cascas do corpo passam de 2000 triângulos cada; reduzidas antes de juntar, as rachaduras acesas e os espinhos
# ficam inteiros (o slim do build_apparel reduziria a peça toda junta)
SHELL_TRIANGLES = {"cota": 500, "bracais": 350}
LIMB_TRIANGLES = 1400
MAX_TRIANGLES = 14000
SHELLS = ("cota", "bracais", "avambracos", "manoplas", "coxotes", "grevas", "escarpes")
CAPE_ROWS, CAPE_COLUMNS = 17, 21  # malha mais fina que a da capa de viagem: a barra é toda rasgada
# quanto (m) cada coluna da barra sobe, de um lado ao outro: pontas compridas e desiguais, com rasgos fundos entre elas
CAPE_RAGS = (
    0.16, 0.0, 0.34, 0.50, 0.24, 0.05, 0.30, 0.58, 0.42, 0.12, 0.0, 0.26, 0.46, 0.20, 0.54, 0.36, 0.08, 0.40, 0.62, 0.22, 0.03,
)
CAPE_FLARE = 1.6  # a barra abre bem mais que a da capa de viagem (0.45): a capa grande da referência
CAPE_HEM = 0.1  # metros do chão
CAPE_LINKS = 5  # elos da parte solta
CAPE_UNDER_BOARD = 0.20  # a capa vai presa nas costas até isto abaixo de spine_02: o broquel guardado fica por fora dela
CAPE_ROOM = 0.022  # folga do pano sobre as placas


def slots(armature, meshes: dict, sex: str) -> dict:
    """id da peça -> função que faz as malhas dela, no corpo de meshes."""
    body, sleeves, legs, feet = (apparel.part(meshes, sex, word) for word in ("Body", "Arms", "Legs", "Feet"))

    return {
        "elmo_cavaleiro": lambda: helm.helm(armature, meshes),
        "peitoral_cavaleiro": lambda: breastplate(armature, body, sleeves, legs),
        "capa_cavaleiro": lambda: cape(armature, body, sleeves, legs),
        "manoplas_cavaleiro": lambda: gauntlets(armature, sleeves),
        "grevas_cavaleiro": lambda: greaves(armature, legs, feet),
    }


# ---------- as peças ----------

def breastplate(armature, body, sleeves, legs) -> list:
    """Peitoral: couraça, gorjal, fraldão, ombreiras, a cota por baixo (tronco e braços: a roupa do herói não aparece
    nas frestas), as escarcelas e o pano da frente (atrás, um pano preso no quadril furava a capa)."""
    drop_trinkets(body)
    pelvis = apparel.bone_head(armature, "pelvis")
    calf = apparel.bone_head(armature, "calf_l").z
    hip = {side: apparel.bone_head(armature, f"thigh_{side}") for side in ("l", "r")}
    _, _, hip_y = apparel.body_ring([legs], pelvis.z, 0.05)
    bracers = apparel.shell(armature, sleeves, "bracais", 0.014, lambda g, p, s: not apparel.is_hand(g) and not g.startswith("lowerarm"), MAIL)

    return [
        *trunk(armature, body, legs), *shoulders(armature),
        apparel.shell(armature, body, "cota", 0.008, lambda g, p, s: True, MAIL),
        bracers, *arm_scales(armature, bracers, ("upperarm", "lowerarm"), (0.60, 0.72)),
        apparel.shell(armature, legs, "calcao", 0.008, lambda g, p, s: not g.startswith(("thigh", "calf", "foot")), MAIL),
        *(piece for side, step in ((side, step) for side in hip for step in range(2)) for piece in tasset(armature, side, hip[side], step)),
        hanging_sheet(armature, "tabardo", pelvis, -(hip_y + 0.08), 0.105, calf - 0.05, 9),
    ]


def near(armature, point: Vector, joint: str, reach: float = 0.07) -> bool:
    """Perto da junta: as cascas vizinhas se sobrepõem ali, porque o jogo esconde a roupa do herói sob o set."""
    return any((point - apparel.bone_head(armature, f"{joint}_{side}")).length < reach for side in ("l", "r"))


def arm_scales(armature, shell, bones: tuple, shares: tuple) -> list:
    """As escamas acesas do lado de fora dos dois braços, sobre a casca deles."""
    tree = apparel.back_tree([shell])

    return [
        piece for side in ("l", "r")
        for piece in scales(armature, tree, *(apparel.bone_head(armature, f"{bone}_{side}") for bone in bones), shares, only(f"{bones[0]}_{side}"))
    ]


def gauntlets(armature, sleeves) -> list:
    """Manoplas: avambraços e manoplas (cascas do braço), punhos em sino, cotoveleiras com espinho, uma aleta atrás do
    punho e uma rachadura de luz com um galho no antebraço."""
    forearms = apparel.shell(armature, sleeves, "avambracos", 0.020, lambda g, p, s: g.startswith("lowerarm") or near(armature, p, "lowerarm"), PLATE)
    tree = apparel.back_tree([forearms])

    return [
        forearms, *arm_scales(armature, forearms, ("lowerarm", "hand"), (0.24, 0.36, 0.48)),
        apparel.shell(armature, sleeves, "manoplas", 0.008, lambda g, p, s: apparel.is_hand(g) or near(armature, p, "hand"), PLATE),
        *(piece for side in ("l", "r") for piece in arm(armature, side, tree)),
    ]


def arm(armature, side: str, tree) -> list:
    elbow, wrist = apparel.bone_head(armature, f"lowerarm_{side}"), apparel.bone_head(armature, f"hand_{side}")
    sign = math.copysign(1.0, elbow.x)
    forearm = (wrist - elbow).normalized()
    lower, both = only(f"lowerarm_{side}"), only(f"upperarm_{side}", f"lowerarm_{side}")
    cuff = [cup_ring(elbow.lerp(wrist, share), facing(forearm), radius, 0.0, math.pi / 2.0, 12) for share, radius in ((0.94, 0.05), (0.74, 0.06), (0.60, 0.074))]
    joint = elbow + Vector((sign * 0.01, 0.02, 0.0))
    point = Vector((sign * 0.4, 1.0, 0.1)).normalized()
    fin = (Vector((0.0, 1.0, 0.5)) + forearm * 0.3).normalized()
    seed = 3 if sign > 0 else 5
    middle = elbow.lerp(wrist, 0.33)

    return [
        plate(armature, "punho", cuff, lower, PLATE),
        plate(armature, "punho_aro", [[spot + forearm * lift for spot in cuff[2]] for lift in (-0.004, 0.012)], lower, RIM),
        dome(armature, "cotovelo", joint, point, 0.07, 0.056, both, RIM, 1.4, 10),
        spike(armature, "cotovelo_ponta", joint + point * 0.045, point, 0.02, 0.09, both, RIM, squash=0.5),
        spike(armature, "punho_aleta", elbow.lerp(wrist, 0.62) + Vector((0.0, 0.066, 0.0)), fin, 0.018, 0.08, lower, RIM, squash=0.4),
        vein(armature, tree, zigzag(elbow.lerp(wrist, 0.1), elbow.lerp(wrist, 0.56), 7, 0.012, seed), lower),
        vein(armature, tree, zigzag(middle, middle + (wrist - elbow) * 0.18 + Vector((sign * 0.03, 0.0, -0.02)), 3, 0.006, seed + 10), lower),
    ]


def greaves(armature, legs, feet) -> list:
    """Grevas: coxotes, grevas e escarpes (cascas da perna), joelheiras com espinho, aba sob o joelho, uma aleta na
    canela e rachaduras de luz na coxa e na canela, a da canela com um galho."""
    thighs = apparel.shell(armature, legs, "coxotes", 0.012, lambda g, p, s: g.startswith("thigh") or near(armature, p, "calf", 0.09), PLATE)
    shins = apparel.shell(armature, legs, "grevas", 0.016, lambda g, p, s: g.startswith(("calf", "foot")), PLATE)
    tree = apparel.back_tree([thighs, shins])

    return [
        thighs, shins, apparel.shell(armature, feet, "escarpes", 0.014, lambda g, p, s: True, PLATE),
        *(piece for side in ("l", "r") for piece in leg(armature, side, tree)),
    ]


def leg(armature, side: str, tree) -> list:
    hip, knee, ankle = (apparel.bone_head(armature, f"{bone}_{side}") for bone in ("thigh", "calf", "foot"))
    sign = math.copysign(1.0, hip.x)
    shin, thigh, bent = only(f"calf_{side}"), only(f"thigh_{side}"), only(f"thigh_{side}", f"calf_{side}")
    under_knee = [hoop(knee, 0.08 - 0.006 * row, 0.086 - 0.006 * row, knee.z - 0.04 - 0.045 * row, 11, -1.4, 2.8, False) for row in range(3)]
    outward = Vector((sign, 0.35, 0.5)).normalized()
    seed = 7 if sign > 0 else 9
    middle = knee.lerp(ankle, 0.5)

    return [
        dome(armature, "joelho", knee + Vector((0.0, -0.02, 0.012)), Vector((0.0, -1.0, 0.12)), 0.078, 0.08, bent, PLATE, 1.45, 12),
        spike(armature, "joelho_ponta", knee + Vector((0.0, -0.088, 0.012)), Vector((0.0, -1.0, 0.45)), 0.022, 0.10, bent, RIM),
        plate(armature, "joelho_aba", under_knee, shin, PLATE, False),
        plate(armature, "greva_aro", [hoop(ankle, 0.072, 0.082, ankle.z + 0.05, 12), hoop(ankle, 0.074, 0.084, ankle.z + 0.072, 12)], shin, RIM),
        spike(armature, "greva_aleta", knee.lerp(ankle, 0.4) + Vector((sign * 0.054, 0.02, 0.0)), outward, 0.02, 0.08, shin, RIM, squash=0.4),
        vein(armature, tree, zigzag(hip.lerp(knee, 0.55) + Vector((sign * 0.015, 0.0, 0.0)), hip.lerp(knee, 0.9), 6, 0.014, seed), thigh),
        vein(armature, tree, zigzag(knee.lerp(ankle, 0.28), knee.lerp(ankle, 0.85), 8, 0.014, seed + 1), shin),
        vein(armature, tree, zigzag(middle, middle + Vector((-sign * 0.035, 0.0, -0.09)), 3, 0.006, seed + 2), shin),
    ]


def cape(armature, body, sleeves, legs) -> list:
    """Capa: a de build_apparel (pano das costas em ossos soltos), azul-marinho, larga e até perto do chão, com a
    barra em farrapos."""
    # moldada sobre as placas (a couraça e o fraldão furavam o pano), que só servem de forma e saem
    plates = trunk(armature, body, legs)
    apparel.CAPE_CLEARANCE, apparel.CAPE_OVER_PLATE, apparel.CAPE_LINKS = CAPE_ROOM, 0.0, CAPE_LINKS
    apparel.CAPE_PINNED = apparel.bone_head(armature, "neck_01").z + 0.01 - apparel.bone_head(armature, "spine_02").z + CAPE_UNDER_BOARD
    apparel.CAPE_ROWS, apparel.CAPE_COLUMNS = CAPE_ROWS, CAPE_COLUMNS
    cloak = apparel.cape(armature, [*plates, sleeves], "capa", TABARD, CAPE_HEM, -1.0, CAPE_FLARE)

    for obj in plates:
        bpy.data.objects.remove(obj, do_unlink=True)

    follow_spine(armature, cloak)
    torn(cloak, CAPE_ROWS, CAPE_COLUMNS, CAPE_RAGS)

    return [cloak]


def follow_spine(armature, cloak) -> None:
    """A parte presa, que build_apparel põe toda em spine_03, passa a dobrar com a coluna, como a couraça, e as
    correntes soltas nascem da cintura."""
    spine = [(name, apparel.bone_head(armature, name).z) for name in ("spine_01", "spine_02", "spine_03")]
    groups = {name: cloak.vertex_groups.get(name) or cloak.vertex_groups.new(name=name) for name, _ in spine}
    chest = groups["spine_03"].index

    for vertex in cloak.data.vertices:
        held = next((group.weight for group in vertex.groups if group.group == chest), 0.0)
        height = (cloak.matrix_world @ vertex.co).z
        step = 0 if height < spine[1][1] else 1
        (low, low_z), (high, high_z) = spine[step], spine[step + 1]
        share = min(1.0, max(0.0, (height - low_z) / (high_z - low_z)))

        if held:
            groups["spine_03"].remove([vertex.index])
            groups[low].add([vertex.index], held * (1.0 - share), "ADD")
            groups[high].add([vertex.index], held * share, "ADD")

    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")

    for chain in range(len(apparel.CAPE_CHAINS)):
        armature.data.edit_bones[apparel.SWAY_BONE.format(chain, 0)].parent = armature.data.edit_bones["spine_01"]

    bpy.ops.object.mode_set(mode="OBJECT")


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
    """As cascas do corpo reduzidas, cada uma ao seu limite."""
    for obj in (obj for obj in made if obj.name.startswith(SHELLS)):
        thin(obj, next((limit for name, limit in SHELL_TRIANGLES.items() if obj.name.startswith(name)), LIMB_TRIANGLES))


def main() -> None:
    apparel.MAX_TRIANGLES = MAX_TRIANGLES
    apparel.OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    for sex in apparel.SEXES:
        for piece in list(slots(*apparel.load_body(sex), sex)):
            armature, meshes = apparel.load_body(sex)
            made = slots(armature, meshes, sex)[piece]()
            thin_shells(made)
            heaviest = sorted(((sum(len(p.vertices) - 2 for p in obj.data.polygons), obj.name) for obj in made), reverse=True)[:6]
            print(f"BUILT partes de {piece}_{sex}: {heaviest}")
            light_up()
            apparel.export_piece(armature, made, apparel.OUTPUT_DIR / f"{piece}_{sex.lower()}.glb")


if __name__ == "__main__":
    main()
