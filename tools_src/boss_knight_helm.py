"""O elmo do cavaleiro renegado (boss_knight_armor.py), do chefe e da peça elmo_cavaleiro do jogador.

Elmo justo ao crânio, que afina para o queixo e se puxa em quilha no rosto: a luz dos olhos é um V largo que desce
em bico até o nariz e segue num fio até o queixo. Três pontas altas saem da testa. Do cume sobe a crina azul (o
penacho do Artorias de Dark Souls), de poucas mechas largas: um arco preso na cabeça e a queda até o ombro em ossos
soltos (PLUME_BONE), que o jogo balança (ApparelSway). A cabeça do herói some sob ele (PlayerOutfit.COVERED_BY), e
um tubo de malha faz o pescoço.

Eixos do Blender: o corpo olha para -Y, a esquerda dele é +X. Medidas em metros no tamanho do herói.
"""

import math

import bpy
from mathutils import Vector

import build_apparel as apparel
from boss_knight_armor import CREST, EYES, MAIL, PLATE, RIM, VEINS, hoop, only, plate, spike

SIDES = 24
# o casco, do queixo ao cume: altura a partir do alto da cabeça, quanto da largura e do fundo dela, quilha da frente
SHELL = (
    (-0.262, 0.68, 0.66, 0.030), (-0.220, 0.76, 0.74, 0.048), (-0.170, 0.86, 0.84, 0.050), (-0.120, 0.94, 0.93, 0.044),
    (-0.070, 0.97, 0.98, 0.034), (-0.020, 0.93, 0.95, 0.022), (0.018, 0.76, 0.78, 0.010), (0.042, 0.45, 0.46, 0.0),
    (0.050, 0.04, 0.04, 0.0),
)
VISOR_DEGREES, VISOR_LOW, VISOR_LIFT = 64.0, -0.158, 0.066  # meia abertura do V, o bico dele e quanto as pontas sobem
PLUME_BONE = "plume_{}_{}"
PLUME_CHAINS = (-0.8, 0.0, 0.8)
PLUME_LINKS = 3
# a crina de lado: (para trás, para cima) a partir do cume, e a meia largura da mecha em cada ponto
PLUME_PATH = ((0.0, -0.015), (0.025, 0.085), (0.09, 0.145), (0.17, 0.135), (0.225, 0.055), (0.24, -0.06), (0.225, -0.18), (0.265, -0.30))
PLUME_WIDTH = (0.020, 0.036, 0.046, 0.048, 0.045, 0.038, 0.026, 0.002)
PLUME_HELD = 4  # daqui para baixo a mecha pende dos ossos soltos
# cada mecha: lado (-1 a 1), tamanho do arco, tamanho da queda, largura
LOCKS = (
    (-1.0, 0.74, 0.86, 0.75), (-0.62, 0.95, 1.18, 1.15), (-0.3, 1.12, 0.92, 0.9), (0.0, 1.18, 1.26, 1.25), (0.33, 1.05, 1.02, 0.85),
    (0.62, 0.97, 1.22, 1.2), (1.0, 0.78, 0.8, 0.7), (-0.2, 0.84, 0.66, 1.0), (0.28, 0.66, 0.56, 1.1), (0.8, 0.6, 1.05, 0.55),
    # fios soltos, finos, que passam das mechas
    (-0.8, 1.02, 1.38, 0.32), (-0.45, 1.2, 1.3, 0.3), (0.16, 1.26, 1.42, 0.34), (0.48, 1.16, 1.34, 0.3), (0.9, 0.92, 1.36, 0.3),
)


def helm(armature, meshes: dict) -> list:
    """O elmo inteiro: casco, pescoço, V aceso, fio até o queixo, coroa e crina."""
    heads = [obj.matrix_world @ vertex.co for key, obj in meshes.items() if key.startswith("Head") for vertex in obj.data.vertices]
    low = Vector([min(point[axis] for point in heads) for axis in range(3)])
    high = Vector([max(point[axis] for point in heads) for axis in range(3)])
    center = (low + high) / 2.0
    half_x, half_y = (high.x - low.x) / 2.0, (high.y - low.y) / 2.0
    head, neck = only("Head"), apparel.bone_head(armature, "neck_01")

    def face(height: float, degrees: float, rise: float = 0.0) -> Vector:
        """O ponto do casco nesta altura e neste rumo (0 = frente), `rise` para fora."""
        index = max(0, min(len(SHELL) - 2, sum(1 for row in SHELL if row[0] <= height) - 1))
        one, two = SHELL[index], SHELL[index + 1]
        wide, deep, keel = (one[part] + (two[part] - one[part]) * (height - one[0]) / (two[0] - one[0]) for part in (1, 2, 3))
        turn = math.radians(degrees)
        front = keel * max(0.0, math.cos(turn)) ** 6

        return Vector((center.x + (half_x * wide + rise) * math.sin(turn), center.y - (half_y * deep + rise) * math.cos(turn) - front, high.z + height))

    def slash(lift: float, half: float, reach: float) -> list:
        """Um V de luz de lado a lado do rosto, grosso no bico e fino nas pontas."""
        spots = [step / 8.0 for step in range(-8, 9)]

        return [
            [face(VISOR_LOW + lift + VISOR_LIFT * abs(spot) ** 0.85 + side * (half * (1.0 - spot * spot) + 0.0015), spot * reach, 0.011) for spot in spots]
            for side in (-1.0, 1.0)
        ]

    # a aresta do cume, da testa à nuca, e as três lâminas da nuca, cada uma saindo por cima da de baixo
    ridge = [(height, 0.0) for height in (-0.03, 0.0, 0.03)] + [(height, 180.0) for height in (0.045, 0.02, -0.02, -0.07, -0.12)]
    comb = [[face(height, degrees, rise) + Vector((side * 0.011, 0.0, rise * 0.8)) for height, degrees in ridge] for side, rise in ((-1.0, 0.002), (0.0, 0.017), (1.0, 0.002))]
    nape = [
        [[face(top - drop, degrees, rise) for degrees in range(100, 261, 16)] for drop, rise in ((0.0, 0.006 + 0.004 * step), (0.035, 0.012 + 0.005 * step), (0.066, 0.021 + 0.006 * step))]
        for step, top in enumerate((-0.075, -0.125, -0.175))
    ]
    beak = [[face(VISOR_LOW - 0.092 * step / 3.0, side * (3.6 - step * 0.8), 0.011) for step in range(4)] for side in (-1.0, 1.0)]

    return [
        plate(armature, "elmo_casco", [[face(row[0], 360.0 * side / SIDES) for side in range(SIDES)] for row in SHELL], head, PLATE, True, 0.008),
        plate(armature, "elmo_gola", [[face(height, 360.0 * side / SIDES, rise) for side in range(SIDES)] for height, rise in ((-0.262, 0.006), (-0.246, 0.008))], head, RIM, True, 0.006),
        plate(armature, "pescoco", [hoop(neck, 0.074, 0.08, neck.z - 0.03), hoop(neck, 0.054, 0.058, high.z - 0.2)], lambda _point, row: {"Head": 1.0} if row else {"neck_01": 1.0}, MAIL, True, 0.0),
        plate(armature, "olhos", slash(0.0, 0.0105, VISOR_DEGREES), head, EYES, False, 0.0),
        plate(armature, "elmo_fio", slash(0.027, 0.001, 48.0), head, VEINS, False, 0.0),
        plate(armature, "elmo_bico", beak, head, VEINS, False, 0.0),
        plate(armature, "elmo_aresta", comb, head, RIM, False, 0.0),
        *(plate(armature, "elmo_nuca", rows, head, PLATE, False, 0.006) for rows in nape),
        *crown(armature, face), *plume(armature, Vector((center.x, center.y, high.z + 0.05))),
    ]


def crown(armature, face) -> list:
    """Três pontas finas da testa: as dos lados mais altas, a do meio na quilha."""
    return [
        spike(armature, "coroa", face(-0.06, degrees, -0.012), Vector((math.sin(math.radians(degrees)) * 0.12, -0.10, 1.0)), 0.036, length, only("Head"), PLATE, Vector((0.0, 0.03, 0.0)), 4, 0.6)
        for degrees, length in ((0.0, 0.20), (-52.0, 0.235), (52.0, 0.235))
    ]


def plume(armature, top: Vector) -> list:
    """As mechas da crina e as três correntes de ossos soltos em que a queda delas pende."""
    def path(side: float, arc: float, fall: float, _width: float = 1.0) -> list:
        points = []

        for index, (back, lift) in enumerate(PLUME_PATH):
            drop = PLUME_PATH[PLUME_HELD - 1][1] * arc + (lift - PLUME_PATH[PLUME_HELD - 1][1]) * fall if index >= PLUME_HELD else lift * arc
            spread = 0.014 + 0.078 * min(index / 3.0, 1.0) + 0.016 * max(0, index - 5)
            points.append(top + Vector((side * spread, back * (0.7 + 0.45 * arc), drop)))

        return points

    joints = {chain: path(side, 1.0, 1.0)[PLUME_HELD:] for chain, side in enumerate(PLUME_CHAINS)}
    add_plume_bones(armature, joints)

    return [lock(armature, path(*shape), min(range(3), key=lambda chain: abs(PLUME_CHAINS[chain] - shape[0])), shape[3]) for shape in LOCKS]


def add_plume_bones(armature, joints: dict) -> None:
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    to_local = armature.matrix_world.inverted()

    for (chain, points), link in ((item, link) for item in joints.items() for link in range(PLUME_LINKS)):
        bone = armature.data.edit_bones.new(PLUME_BONE.format(chain, link))
        bone.head, bone.tail = to_local @ points[link], to_local @ points[link + 1]
        bone.parent = armature.data.edit_bones[PLUME_BONE.format(chain, link - 1) if link else "Head"]

    bpy.ops.object.mode_set(mode="OBJECT")


def lock(armature, points: list, chain: int, width: float):
    """Uma mecha: tubo achatado pela curva que passa pelos pontos, largo no arco e em ponta no fim."""
    last = len(points) - 1
    curve, widths = [], []

    for step in range(2 * last + 1):
        index = step // 2

        if step % 2 == 0:
            curve.append(points[index])
            widths.append(PLUME_WIDTH[index])
            continue

        # o meio do trecho, na curva de Catmull-Rom
        before, after = points[max(index - 1, 0)], points[min(index + 2, last)]
        curve.append((points[index] + points[index + 1]) * 0.5625 - (before + after) * 0.0625)
        widths.append((PLUME_WIDTH[index] + PLUME_WIDTH[index + 1]) * 0.5)

    rows = []

    for index, point in enumerate(curve):
        along = (curve[min(index + 1, len(curve) - 1)] - curve[max(index - 1, 0)]).normalized()
        wide = widths[index] * width
        out = along.cross(Vector((1.0, 0.0, 0.0))).normalized()
        rows.append([point + Vector((wide * math.cos(turn), 0.0, 0.0)) + out * wide * 0.6 * math.sin(turn) for turn in (math.pi * step / 3.0 for step in range(6))])

    def at_joint(joint: int) -> dict:
        link = joint - PLUME_HELD

        if link < 0:
            return {"Head": 1.0}

        above = PLUME_BONE.format(chain, link - 1) if link else "Head"

        return {above: 0.5, PLUME_BONE.format(chain, link): 0.5} if link < PLUME_LINKS else {above: 1.0}

    def hold(_point, row: int) -> dict:
        shares = {}

        for joint in (row // 2, (row + 1) // 2):
            for bone, weight in at_joint(joint).items():
                shares[bone] = shares.get(bone, 0.0) + weight * 0.5

        return shares

    return plate(armature, "crina", rows, hold, CREST, True, 0.0)
