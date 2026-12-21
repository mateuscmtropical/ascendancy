"""O elmo do cavaleiro renegado (boss_knight_armor.py), do chefe e da peça elmo_cavaleiro do jogador.

Elmo fechado e estreito: queixo fino, rosto puxado em quilha com a fresta dos olhos, uma linha de luz azul
descendo a quilha (o T aceso do rosto), uma coroa de pontas altas na testa e, no cume, a crista de crina azul
caindo para trás até as escápulas (o penacho dos elmos de torneio, como o do Artorias de Dark Souls, só que
azul). Tudo preso no osso Head.

Eixos do Blender: o corpo olha para -Y, a esquerda dele é +X. Medidas em metros no tamanho do herói.
"""

import math
import random

from mathutils import Vector

from boss_knight_armor import CREST, EYES, PLATE, RIM, VEINS, dome, hoop, only, plate, spike

CREST_STRANDS = 17


def helm(armature, meshes: dict) -> list:
    """O elmo inteiro: casco, fundo escuro atrás da fresta, nasal aceso, aro, gola, olhos, cravos, coroa e crista."""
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
    upper = [
        wall(slit + 0.010, 1.0, 0.046), wall(-0.05, 1.0, 0.036), wall(0.01, 0.93, 0.02), wall(0.045, 0.66, 0.008),
        wall(0.058, 0.05, 0.0),
    ]
    # a linha acesa da quilha, da testa ao queixo, cruzando a fresta acesa: o T do rosto
    keel_line = [
        [wall(height, grow, keel)[0] + Vector((side * 0.008, -0.01, 0.0)) for side in (-1.0, 1.0)]
        for height, grow, keel in ((-0.23, 0.93, 0.034), (slit - 0.012, 1.0, 0.046), (slit + 0.010, 1.0, 0.046), (-0.05, 1.0, 0.036))
    ]

    return [
        plate(armature, "elmo_baixo", lower, head, PLATE), plate(armature, "elmo_alto", upper, head, PLATE),
        # atrás da fresta: a luz de dentro do elmo, que acende a fresta inteira
        plate(armature, "elmo_fundo", [wall(slit - 0.03, 0.9, 0.03), wall(slit + 0.03, 0.9, 0.03)], head, EYES, True, 0.0),
        plate(armature, "elmo_quilha", keel_line, head, VEINS, False, 0.004),
        plate(armature, "elmo_aro", [wall(slit + 0.012, 1.04, 0.05), wall(slit + 0.034, 1.05, 0.05)], head, RIM),
        plate(armature, "elmo_gola", [wall(-0.292, 0.84, 0.014), wall(-0.272, 0.87, 0.016)], head, RIM),
        *eyes(armature, center, half_y, top + slit), *studs(armature, center, half_x, half_y, top - 0.18),
        *crown(armature, center, half_x, half_y, top + slit + 0.03), *crest(armature, center, top),
    ]


def eyes(armature, center: Vector, half_y: float, height: float) -> list:
    spots = [Vector((center.x + side * 0.036, center.y - half_y * 0.9 - 0.012, height)) for side in (-1.0, 1.0)]

    return [
        plate(armature, "olho", [[spot + Vector((x * 0.017, abs(x) * 0.006, z)) for x in (-1.0, 0.0, 1.0)] for z in (-0.0055, 0.0055)], only("Head"), EYES, False, 0.0)
        for spot in spots
    ]


def studs(armature, center: Vector, half_x: float, half_y: float, height: float) -> list:
    outs = [Vector((math.sin(angle), -math.cos(angle), 0.0)) for angle in map(math.radians, (-50.0, -28.0, 28.0, 50.0))]

    return [
        dome(armature, "elmo_cravo", Vector((center.x + half_x * 0.98 * out.x, center.y + half_y * 0.98 * out.y - 0.02, height)), out, 0.009, 0.007, only("Head"), RIM, 1.4, 6, 0.0)
        for out in outs
    ]


def crown(armature, center: Vector, half_x: float, half_y: float, height: float) -> list:
    """Doze pontas em volta da testa, quase em pé, a da frente a mais alta e as de trás as mais baixas."""
    points = []

    for index in range(12):
        angle = 2.0 * math.pi * index / 12.0
        keel = 0.05 * max(0.0, math.cos(angle)) ** 6
        spot = Vector((center.x + half_x * 1.05 * math.sin(angle), center.y - half_y * 1.05 * math.cos(angle) - keel, height))
        axis = Vector((math.sin(angle) * 0.15, -math.cos(angle) * 0.15, 1.0))
        length = 0.07 + 0.11 * max(0.0, math.cos(angle)) ** 2
        points.append(spike(armature, "coroa", spot, axis, 0.016, length, only("Head"), RIM))

    return points


def crest(armature, center: Vector, top: float) -> list:
    """A crina: mechas grossas presas numa fileira do alto da testa à nuca, que sobem, fazem a curva e voam para trás
    abrindo em leque, como um rabo de cavalo ao vento."""
    generator = random.Random(21)
    strands = []

    for index in range(CREST_STRANDS):
        along = index / (CREST_STRANDS - 1)
        across = generator.uniform(-1.0, 1.0)
        root = Vector((center.x + across * 0.012, center.y - 0.04 + 0.10 * along, top + 0.045 - 0.035 * along * along))
        rise = Vector((across * 0.2, 0.35, 1.0))
        fall = Vector((across * 0.14, 0.40 + generator.uniform(0.0, 0.08), -0.46 - generator.uniform(0.0, 0.10)))
        strands.append(spike(armature, "crista", root, rise, 0.038, 0.16, only("Head"), CREST, fall, 8))

    return strands
