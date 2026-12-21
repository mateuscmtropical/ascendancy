"""O elmo do cavaleiro renegado (boss_knight_armor.py), do chefe e da peça elmo_cavaleiro do jogador.

Elmo fechado, alto e pontudo: queixo fino, rosto puxado em quilha com a fresta dos olhos acesa, uma rachadura de
luz azul descendo a quilha (o T aceso do rosto), o casco estreitando até uma ponta bem acima da cabeça, com pontas
de coroa que nascem do próprio casco em duas fileiras, e uma crina azul densa presa na crista de trás, caindo em
volume até as costas (o penacho dos elmos de torneio, como o do Artorias de Dark Souls, só que azul). Tudo preso no
osso Head.

Eixos do Blender: o corpo olha para -Y, a esquerda dele é +X. Medidas em metros no tamanho do herói.
"""

import math
import random

from mathutils import Vector

from boss_knight_armor import CREST, EYES, PLATE, RIM, VEINS, dome, hoop, only, plate, spike

CREST_STRANDS = 38
# o casco de cima, da fresta à ponta: (altura acima do alto da cabeça, quanto da largura dela, quilha da frente)
DOME = ((0.0, 1.0, 0.046), (0.065, 0.99, 0.042), (0.125, 0.90, 0.034), (0.185, 0.74, 0.026), (0.245, 0.52, 0.016),
        (0.295, 0.28, 0.008), (0.335, 0.04, 0.0))


def helm(armature, meshes: dict) -> list:
    """O elmo inteiro: casco, fresta acesa, quilha acesa, aro, gola, cravos, coroa e crina."""
    heads = [obj.matrix_world @ vertex.co for key, obj in meshes.items() if key.startswith("Head") for vertex in obj.data.vertices]
    low = Vector([min(point[axis] for point in heads) for axis in range(3)])
    high = Vector([max(point[axis] for point in heads) for axis in range(3)])
    center = (low + high) / 2.0
    top = high.z
    half_x, half_y = (high.x - low.x) / 2.0 + 0.022, (high.y - low.y) / 2.0 + 0.022
    head = only("Head")
    count = 24
    slit = -0.105

    def wall(height: float, grow: float, keel: float) -> list:
        points = hoop(center, half_x * grow, half_y * grow, top + height, count)

        return [point - Vector((0.0, keel * max(0.0, math.cos(2.0 * math.pi * index / count)) ** 6, 0.0)) for index, point in enumerate(points)]

    lower = [wall(-0.285, 0.80, 0.012), wall(-0.23, 0.93, 0.034), wall(slit - 0.012, 1.0, 0.046)]
    upper = [wall(slit + 0.010 + lift, grow, keel) for lift, grow, keel in DOME]
    # a rachadura acesa da quilha, do queixo à testa, cruzando a fresta acesa: o T do rosto
    keel_line = [
        [wall(height, grow, keel)[0] + Vector((side * 0.0025 + bend, -0.009, 0.0)) for side in (-1.0, 1.0)]
        for height, grow, keel, bend in (
            (-0.23, 0.93, 0.034, 0.0), (-0.17, 0.965, 0.04, 0.004), (slit - 0.012, 1.0, 0.046, -0.002), (slit + 0.010, 1.0, 0.046, 0.0),
            (slit + 0.06, 0.99, 0.042, 0.003), (slit + 0.11, 0.91, 0.035, -0.002),
        )
    ]

    return [
        plate(armature, "elmo_baixo", lower, head, PLATE), plate(armature, "elmo_alto", upper, head, PLATE),
        # atrás da fresta: a luz de dentro do elmo, que acende a fresta inteira
        plate(armature, "elmo_fundo", [wall(slit - 0.03, 0.9, 0.03), wall(slit + 0.03, 0.9, 0.03)], head, EYES, True, 0.0),
        plate(armature, "elmo_quilha", keel_line, head, VEINS, False, 0.0),
        plate(armature, "elmo_aro", [wall(slit + 0.012, 1.04, 0.05), wall(slit + 0.034, 1.05, 0.05)], head, RIM),
        plate(armature, "elmo_gola", [wall(-0.292, 0.84, 0.014), wall(-0.272, 0.87, 0.016)], head, RIM),
        *studs(armature, center, half_x, half_y, top - 0.18),
        *crown(armature, wall, top + slit + 0.01), *crest(armature, center, half_y, top + slit + 0.01),
    ]


def studs(armature, center: Vector, half_x: float, half_y: float, height: float) -> list:
    outs = [Vector((math.sin(angle), -math.cos(angle), 0.0)) for angle in map(math.radians, (-50.0, -28.0, 28.0, 50.0))]

    return [
        dome(armature, "elmo_cravo", Vector((center.x + half_x * 0.98 * out.x, center.y + half_y * 0.98 * out.y - 0.02, height)), out, 0.009, 0.007, only("Head"), RIM, 1.4, 6, 0.0)
        for out in outs
    ]


def crown(armature, wall, base: float) -> list:
    """Pontas de coroa que nascem do casco em duas fileiras: doze na de baixo, a da frente a mais alta, e seis mais
    acima, mais em pé; as de trás ficam baixas para a crina passar. A raiz fica um pouco para dentro do casco."""
    points = []

    for row, (lift, grow, keel) in enumerate((DOME[2], DOME[4])):
        ring = wall(base + lift, grow * 0.97, keel * 0.9)

        for index in range(0, 24, 2 + 2 * row):
            angle = 2.0 * math.pi * index / 24.0
            out = Vector((math.sin(angle), -math.cos(angle), 0.0))
            length = (0.05 + (0.16 - 0.03 * row) * max(0.0, math.cos(angle)) ** 2) * (0.6 if math.cos(angle) < -0.3 else 1.0)
            points.append(spike(armature, "coroa", ring[index], out * (0.35 - 0.15 * row) + Vector((0.0, 0.0, 1.0)), 0.016, length, only("Head"), RIM, sides=6))

    return points


def crest(armature, center: Vector, half_y: float, base: float) -> list:
    """A crina: mechas grossas presas na crista de trás do casco, da ponta até a nuca, que saem para trás, fazem a
    curva e caem em volume até as costas, abrindo um pouco em leque."""
    generator = random.Random(21)
    strands = []

    for index in range(CREST_STRANDS):
        along = index / (CREST_STRANDS - 1)
        height = base + DOME[-1][0] * (1.0 - along) * 0.85
        reach = half_y * (0.15 + 0.85 * along)
        across = generator.uniform(-1.0, 1.0)
        root = Vector((center.x + across * 0.025, center.y + reach * 0.9, height))
        rise = Vector((across * 0.2, 0.8, 0.45 - 0.3 * along))
        fall = Vector((across * 0.16, 0.12 + generator.uniform(0.0, 0.12), -0.50 - generator.uniform(0.0, 0.18) + 0.2 * along))
        strands.append(spike(armature, "crina", root, rise, 0.042, 0.1, only("Head"), CREST, fall, 6, sides=6))

    return strands
