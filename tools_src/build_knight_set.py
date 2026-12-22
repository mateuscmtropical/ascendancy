"""O set do cavaleiro renegado para o jogador vestir (art/apparel/<peça>_<male|female>.glb, PlayerOutfit): as mesmas
placas do chefe (boss_knight_armor.py, boss_knight_limbs.py, boss_knight_helm.py) feitas no esqueleto de cada sexo e
cortadas pelos slots do jogo. HEAD elmo_cavaleiro, BODY peitoral_cavaleiro (com as ombreiras: não há slot de ombro), CLOAK capa_cavaleiro
(com os ossos soltos que o ApparelSway balança), HANDS manoplas_cavaleiro e LEGS grevas_cavaleiro (com os pés, como
as grevas de ferro). O chefe veste todas (build_boss_knight.py usa slots()).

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
import boss_knight_limbs as limbs  # noqa: E402
import build_apparel as apparel  # noqa: E402
from boss_knight_armor import TABARD, collar, light_up, shoulders, tongues, torn, torso_surface, trunk  # noqa: E402
from boss_knight_shapes import Rig, charge  # noqa: E402

HAND_TRIANGLES = 1400  # as luvas (cascas das mãos do herói) passam de 3 mil
MAX_TRIANGLES = 16000
CAPE_ROWS, CAPE_COLUMNS = 21, 77  # malha mais fina que a da capa de viagem: a barra é toda rasgada
# as línguas da barra, de um lado ao outro (boss_knight_armor.tongues): larguras e pontas desiguais, curvas para fora; as
# dos cantos têm a ponta na própria beira, senão o vão cortava o canto reto
CAPE_RAGS = (
    (0.11, 0.0, 0.10, 0.50, -0.10), (0.23, 0.15, 0.02, 0.58, -0.09), (0.31, 0.28, 0.26, 0.34, 0.06), (0.45, 0.36, 0.0, 0.52, -0.08), (0.53, 0.50, 0.30, 0.26, 0.05),
    (0.66, 0.60, 0.04, 0.56, 0.10), (0.75, 0.71, 0.26, 0.36, 0.07), (0.88, 0.82, 0.0, 0.58, 0.14), (1.0, 1.0, 0.06, 0.52, 0.16),
)
CAPE_FLARE = 2.8  # a barra abre bem mais que a da capa de viagem (0.45): a capa grande da referência
CAPE_BLOWN = 0.32  # metros que a barra voa para a esquerda dele, como na figura
CAPE_HEM = 0.17  # metros do chão: em pé de guarda o corpo abaixa uns 10 cm e a barra se arrastava
CAPE_CHAINS = (-0.8, -0.4, 0.0, 0.4, 0.8)  # com as três da capa de viagem a perna passava entre elas e furava o pano
CAPE_LINKS = 5  # elos da parte solta
# pedaços que se soltaram da barra e pairam junto dela: (parte da largura, para o lado, para cima, tamanho), em metros
CAPE_SCRAPS = ((0.99, 0.10, 0.06, 0.13), (0.93, 0.19, 0.18, 0.09), (0.85, 0.08, 0.02, 0.10), (0.78, 0.13, 0.22, 0.07), (0.62, 0.07, 0.05, 0.08), (0.99, 0.22, 0.30, 0.07))
CAPE_UNDER_BOARD = 0.20  # a capa vai presa nas costas até isto abaixo de spine_02: o broquel guardado fica por fora dela
CAPE_ROOM = 0.022  # folga do pano sobre as placas


def slots(armature, meshes: dict, sex: str) -> dict:
    """id da peça -> função que faz as malhas dela, no esqueleto deste sexo."""
    body, sleeves, legs = (apparel.part(meshes, sex, word) for word in ("Body", "Arms", "Legs"))
    rig = Rig(armature)

    return {
        "elmo_cavaleiro": lambda: helm.helm(rig),
        "peitoral_cavaleiro": lambda: [*trunk(rig), *collar(rig, torso_surface(rig)), *shoulders(rig), *limbs.upper_arms(rig)],
        "capa_cavaleiro": lambda: cape(armature, body, sleeves, legs),
        "manoplas_cavaleiro": lambda: limbs.forearms(rig, sleeves),
        "grevas_cavaleiro": lambda: limbs.legs(rig),
    }


# ---------- as peças ----------

def cape(armature, body, sleeves, legs) -> list:
    """Capa: a de build_apparel (pano das costas em ossos soltos), azul-marinho, larga e até perto do chão, com a
    barra em farrapos."""
    # moldada sobre as placas (a couraça e o fraldão furavam o pano), que só servem de forma e saem
    plates = trunk(Rig(armature))
    apparel.CAPE_CLEARANCE, apparel.CAPE_OVER_PLATE, apparel.CAPE_LINKS = CAPE_ROOM, 0.0, CAPE_LINKS
    apparel.CAPE_PINNED = apparel.bone_head(armature, "neck_01").z + 0.01 - apparel.bone_head(armature, "spine_02").z + CAPE_UNDER_BOARD
    apparel.CAPE_ROWS, apparel.CAPE_COLUMNS, apparel.CAPE_CHAINS = CAPE_ROWS, CAPE_COLUMNS, CAPE_CHAINS
    cloak = apparel.cape(armature, [*plates, sleeves], "capa", TABARD, CAPE_HEM, -1.0, CAPE_FLARE)

    for obj in plates:
        bpy.data.objects.remove(obj, do_unlink=True)

    follow_spine(armature, cloak)
    torn(cloak, CAPE_ROWS, CAPE_COLUMNS, tongues(CAPE_COLUMNS, CAPE_RAGS))
    blow(armature, cloak)

    return [cloak, *scraps(armature, cloak)]


def scraps(armature, cloak) -> list:
    """Os pedaços soltos da barra: gomos curvos de pano, presos ao último osso solto que passa por perto."""
    pieces = []
    last = max(CAPE_ROWS - 1, 0) * CAPE_COLUMNS

    for share, aside, rise, size in CAPE_SCRAPS:
        corner = cloak.data.vertices[last + round(share * (CAPE_COLUMNS - 1))]
        root = cloak.matrix_world @ corner.co + Vector((aside, 0.01, rise))
        chain = min(range(len(apparel.CAPE_CHAINS)), key=lambda index: abs(apparel.CAPE_CHAINS[index] - (2.0 * share - 1.0)))
        spine = [root + Vector((size * 0.55 * step ** 1.6, 0.0, -size * step)) for step in (0.0, 0.35, 0.7, 1.0)]
        points = [spot + Vector((side * size * wide, 0.0, 0.0)) for spot, wide in zip(spine, (0.02, 0.17, 0.13, 0.01)) for side in (-1.0, 1.0)]
        hold = {apparel.SWAY_BONE.format(chain, CAPE_LINKS - 1): 1.0}
        pieces.append(apparel.add_weighted_mesh(armature, "capa_farrapo", [tuple(point) for point in points], apparel.grid_faces(4, 2, False), [hold] * len(points), TABARD, True))

    return pieces


def blow(armature, cloak) -> None:
    """O pano solto pende torto, a barra levada para a esquerda: os ossos ficam retos, o vento está na malha.
    Mudou o desvio: conferir ApparelSway.KNIGHT_LEG_SHIFT, que põe as pernas onde os ossos as sentem."""
    top = apparel.bone_head(armature, "spine_02").z
    to_local = cloak.matrix_world.inverted()

    for vertex in cloak.data.vertices:
        point = cloak.matrix_world @ vertex.co
        fall = min(1.0, max(0.0, (top - point.z) / (top - CAPE_HEM)))
        vertex.co = to_local @ (point + Vector((CAPE_BLOWN * fall ** 1.4, 0.0, 0.05 * fall ** 2)))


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
