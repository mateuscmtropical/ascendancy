"""O elmo do cavaleiro renegado (boss_knight_armor.py), do chefe e da peça elmo_cavaleiro do jogador.

Elmo estreito, menor que a cabeça do herói (que some sob ele: PlayerOutfit.COVERED_BY), afinando para o queixo e
puxado em quilha no rosto. As placas do rosto nascem da fenda dos olhos, um V largo que desce em bico e segue num fio
até o queixo; as da testa sobem e viram a coroa de pontas. Do cume sai a crina vermelha, de muitos fios finos: um arco preso na cabeça e a queda até o ombro em ossos soltos (PLUME_BONE), que o
jogo balança (ApparelSway).

Eixos do Blender: o corpo olha para -Y, a esquerda dele é +X. Medidas em metros no tamanho do herói.
"""

import math
import random

import bpy
from mathutils import Matrix, Vector

from boss_knight_armor import CREST, EYES, MAIL, PLATE, RIM, SIDES
from boss_knight_shapes import FRONT, OWN_UV, POWER, SCALE, SHIELD, SMOOTH, TORN, Rig, Surface, blade, hoop, leaf, only, tube, vein

HEAD_Y = 0.004
# o casco: altura de desenho, frente, trás, meia largura
SHELL = (
    (1.590, 0.074, 0.040, 0.026), (1.625, 0.088, 0.066, 0.042), (1.665, 0.092, 0.086, 0.054), (1.710, 0.088, 0.094, 0.060), (1.750, 0.076, 0.092, 0.057),
    (1.785, 0.052, 0.072, 0.044), (1.808, 0.026, 0.042, 0.024), (1.818, 0.004, 0.006, 0.004),
)
KEEL = 0.018
EYE_LOW, EYE_LIFT, EYE_REACH = 1.660, 0.052, 66.0  # o bico do V dos olhos, quanto as pontas sobem e até onde vão
PLUME_BONE = "plume_{}_{}"
PLUME_CHAINS = (-0.8, 0.0, 0.8)
PLUME_LINKS = 3
# a crina de lado: (para trás, para cima) a partir do cume, e a meia largura da mecha em cada ponto
PLUME_PATH = ((0.0, -0.015), (0.008, 0.120), (0.065, 0.225), (0.170, 0.225), (0.245, 0.120), (0.265, -0.02), (0.250, -0.16), (0.290, -0.30))
PLUME_WIDTH = (0.012, 0.022, 0.036, 0.042, 0.038, 0.030, 0.018, 0.001)
PLUME_TURN = math.radians(-32.0)  # o arco cai para trás e para a direita dele: da frente, a coroa fica livre
PLUME_HELD = 4  # daqui para baixo a mecha pende dos ossos soltos
# cada mecha: lado (-1 a 1), tamanho do arco, tamanho da queda, largura
LOCK_COUNT = 110
LOCK_SIDES = 3  # cada fio é um prisma de três lados: muitos e finos pelo preço de poucos grossos
# a segunda mecha, que sai por trás do ombro esquerdo: pontos a partir do pescoço, a corrente de ossos dela e os fios
TAIL_PATH = ((0.03, 0.085, 0.02), (0.10, 0.135, 0.045), (0.19, 0.165, 0.030), (0.275, 0.175, -0.015), (0.345, 0.170, -0.085), (0.375, 0.160, -0.170), (0.360, 0.150, -0.245), (0.395, 0.140, -0.310))
TAIL_CHAIN, TAIL_LOCKS = 3, 26


def helm(rig: Rig) -> list:
    """O elmo inteiro: casco, pescoço, fenda dos olhos, placas do rosto, coroa, nuca e crina."""
    rings = [(rig.z(height), Vector((0.0, HEAD_Y, rig.z(height))), front, back, half, half) for height, front, back, half in SHELL]
    skull = Surface(rings, FRONT, Vector((1.0, 0.0, 0.0)), KEEL, 0.92)
    head, neck = only("Head"), rig.head("neck_01")

    def put(name: str, turn: float, lean: float, start: float, end: float, width: float, tip: float, cloth: str = PLATE, **more) -> list:
        """A mesma folha dos dois lados do rosto."""
        return [
            leaf(rig, name, skull, sign * turn, rig.z(start), rig.z(end), width, head, cloth, sign * lean, lift=(more.get("low", 0.003), tip), keel=more.get("keel", 0.007), shape=more.get("shape", SCALE), thick=0.005, columns=more.get("columns", 5))
            for sign in SIDES.values()
        ]

    def slit(half: float, rise: float) -> list:
        spots = [step / 8.0 for step in range(-8, 9)]

        return [
            [skull.point(spot * EYE_REACH, height) + skull.normal(spot * EYE_REACH, height) * rise for spot in spots for height in [rig.z(EYE_LOW + EYE_LIFT * abs(spot) ** 0.9 + side * (half * (1.0 - 0.6 * spot * spot)))]]
            for side in (-1.0, 1.0)
        ]

    low, high = slit(0.0065, 0.004)
    chin = [skull.point(0.0, rig.z(height)) + FRONT * 0.026 for height in (1.664, 1.640, 1.600, 1.560)]

    # a máscara: uma placa grande por lado, da têmpora ao queixo, que afina em V e desce até o alto do peito
    face = [
        *put("elmo_queixada", 100.0, -30.0, 1.735, 1.600, 0.046, 0.012, shape=SMOOTH, low=0.002),
        *put("elmo_face", 66.0, -60.0, 1.700, 1.545, 0.044, 0.014, keel=0.010, low=0.006, shape=SMOOTH),
    ]

    return [
        tube(rig, "elmo_casco", skull.rows([ring[0] for ring in rings], 20), head, MAIL),
        tube(rig, "pescoco", [hoop(neck, 0.052, 0.056, neck.z - 0.03), hoop(neck, 0.046, 0.050, rig.z(1.64))], lambda point, _row=None: {"Head": 1.0} if point.z > neck.z else {"neck_01": 1.0}, MAIL),
        tube(rig, "olhos", [[one, two, two - FRONT * -0.004] for one, two in zip(low, high)], head, EYES, True),
        blade(rig, "elmo_bico", chin, [0.0045, 0.0035, 0.003, 0.0], FRONT, head, POWER, 0.5),
        blade(rig, "elmo_nariz", [skull.point(0.0, rig.z(height)) + FRONT * rise for height, rise in ((1.672, 0.006), (1.640, 0.014), (1.590, 0.018), (1.535, 0.016))], [0.004, 0.013, 0.010, 0.0], FRONT, head, PLATE, 0.6),
        # a nuca, em telhas
        *(piece for step, top in enumerate((1.800, 1.750, 1.700)) for piece in put("elmo_nuca", 146.0, 8.0, top, top - 0.095, 0.040, 0.016 + 0.005 * step, shape=TORN)),
        *(leaf(rig, "elmo_espinha", skull, 180.0, rig.z(top), rig.z(top - 0.085), 0.022, head, RIM, lift=(0.008, 0.024), keel=0.010, shape=SHIELD, columns=3) for top in (1.805, 1.755, 1.705, 1.655)),
        *(vein(rig, "elmo_fenda", face, skull, tuple((sign * turn, rig.z(height)) for turn, height in path), width, head) for path, width in ((((58.0, 1.665), (30.0, 1.630), (10.0, 1.590)), 0.0028), (((40.0, 1.735), (24.0, 1.712), (8.0, 1.690)), 0.0024)) for sign in SIDES.values()),
        *face, *crown(rig, skull), *plume(rig, Vector((0.0, HEAD_Y + 0.020, rig.z(1.798)))),
    ]


def crown(rig: Rig, skull: Surface) -> list:
    """As pontas da coroa: a do meio na quilha, as dos lados mais altas, nascendo largas da testa, e duas menores
    atrás. O vão entre elas é um U."""
    pieces = []

    # (rumo, pé na testa, ponta, meia largura, quanto cai para trás, quanto abre de lado)
    for turn, foot, top, width, back, spread in (
        (-112.0, 1.735, 1.850, 0.030, 0.030, 1.10), (112.0, 1.735, 1.850, 0.030, 0.030, 1.10), (-54.0, 1.698, 1.930, 0.034, 0.006, 1.22), (54.0, 1.698, 1.930, 0.034, 0.006, 1.22), (0.0, 1.676, 1.985, 0.031, 0.016, 1.0),
    ):
        normal = skull.normal(turn, rig.z(1.73))
        flat = Vector((normal.x, normal.y, 0.0)).normalized()
        # rente ao casco na testa, larga; acima dele sobe solta e afina depressa: o vão entre as pontas é um U
        path = [skull.point(turn, rig.z(foot + (1.755 - foot) * share)) + flat * 0.009 for share in (0.0, 0.4, 1.0)]
        stem = path[-1]
        path += [Vector((stem.x * (1.0 + (spread - 1.0) * share), stem.y + back * share, stem.z + (rig.z(top) - stem.z) * share)) for share in (0.22, 0.45, 1.0)]
        pieces.append(blade(rig, "coroa", path, [0.004, width * 0.8, width, width * 0.66, width * 0.36, 0.0], flat, only("Head"), PLATE, 0.42))

    return pieces


def locks() -> list:
    """Muitas mechas finas: lado (-1 a 1), tamanho do arco, tamanho da queda, largura. As de fora do arco são as mais
    compridas; uma em cada três é um fio solto."""
    generator = random.Random(5)
    shapes = []

    for index in range(LOCK_COUNT):
        side = -1.0 + 2.0 * ((index * 0.618) % 1.0)
        full = generator.uniform(0.66, 1.2) - 0.18 * side * side
        is_stray = index % 3 == 2
        shapes.append((side, full, generator.uniform(0.55, 1.1) + 0.35 * is_stray + 0.12 * full, generator.uniform(0.07, 0.12) if is_stray else generator.uniform(0.16, 0.30)))

    return shapes


def plume(rig: Rig, top: Vector) -> list:
    """As mechas da crina e as três correntes de ossos soltos em que a queda delas pende."""
    loose = random.Random(3)

    def path(side: float, arc: float, fall: float, width: float = 1.0) -> list:
        # as pontas se soltam do feixe, cada uma para um lado; os fios soltos, mais
        points, stray = [], Vector((loose.uniform(-1.0, 1.0), loose.uniform(-0.5, 1.0), 0.0)) * (0.020 if width > 0.13 else 0.042)

        for index, (back, lift) in enumerate(PLUME_PATH):
            drop = PLUME_PATH[PLUME_HELD - 1][1] * arc + (lift - PLUME_PATH[PLUME_HELD - 1][1]) * fall if index >= PLUME_HELD else lift * arc
            spread = 0.008 + 0.074 * min(index / 3.0, 1.0) ** 2 + 0.016 * max(0, index - 5)
            points.append(top + Matrix.Rotation(-PLUME_TURN, 3, "Z") @ (Vector((side * spread, back * (0.7 + 0.45 * arc), drop)) + stray * max(0, index - 3) * 0.5 * (width < 1.0)))

        return points

    joints = {chain: path(side, 1.0, 1.0)[PLUME_HELD:] for chain, side in enumerate(PLUME_CHAINS)}
    neck = rig.head("neck_01")
    tail = [neck + Vector(point) for point in TAIL_PATH]
    joints[TAIL_CHAIN] = tail[PLUME_HELD:]
    add_plume_bones(rig.armature, joints)
    generator = random.Random(9)
    strays = []

    for _ in range(TAIL_LOCKS):
        shift, reach = Vector([generator.uniform(-1.0, 1.0) for _ in range(3)]), generator.uniform(0.82, 1.08)
        strays.append(lock(rig, [tail[0].lerp(point, reach) + shift * (0.003 * index + 0.0012 * index * index) for index, point in enumerate(tail)], TAIL_CHAIN, generator.uniform(0.07, 0.24)))

    return strays + [lock(rig, path(*shape), min(range(3), key=lambda chain: abs(PLUME_CHAINS[chain] - shape[0])), shape[3]) for shape in locks()]


def add_plume_bones(armature, joints: dict) -> None:
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    to_local = armature.matrix_world.inverted()

    for (chain, points), link in ((item, link) for item in joints.items() for link in range(PLUME_LINKS)):
        bone = armature.data.edit_bones.new(PLUME_BONE.format(chain, link))
        bone.head, bone.tail = to_local @ points[link], to_local @ points[link + 1]
        bone.parent = armature.data.edit_bones[PLUME_BONE.format(chain, link - 1) if link else "Head"]

    bpy.ops.object.mode_set(mode="OBJECT")


def lock(rig: Rig, points: list, chain: int, width: float):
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
        rows.append([point + Vector((wide * math.cos(turn), 0.0, 0.0)) + out * wide * 0.6 * math.sin(turn) for turn in (2.0 * math.pi * step / LOCK_SIDES for step in range(LOCK_SIDES))])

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

    return strand(rig, rows, hold)


def strand(rig: Rig, rows: list, hold):
    """O tubo da mecha com o peso de cada anel (dois anéis podem passar pela mesma altura: o peso é pela linha)."""
    share = {tuple(point): hold(point, index) for index, row in enumerate(rows) for point in row}

    hair = tube(rig, "crina", rows, lambda point: share[tuple(point)], CREST)
    layer = hair.data.uv_layers.new(name="UVMap")

    # U = da raiz (0) à ponta (1): a cor do fio muda por ele (art/vfx/knight_crest.tres)
    for loop in hair.data.loops:
        layer.data[loop.index].uv = (loop.vertex_index // LOCK_SIDES / (len(rows) - 1), 0.0)

    hair[OWN_UV] = True

    return hair
