"""O tronco do cavaleiro renegado (build_boss_knight.py), skinado no esqueleto do herói: couraça, gola, ombreiras e
quadril. Braços e pernas em boss_knight_limbs.py, elmo e crista em boss_knight_helm.py, as formas em
boss_knight_shapes.py. As mesmas funções vestem o chefe inteiro e fazem as peças do set que ele deixa
(build_knight_set.py).

A silhueta é a da figura que o dono mandou (21/12): triângulo invertido, alto e esguio. Ombros largos quebrados em
lâminas sobrepostas em leque, cintura bem fina, placas do peito que descem em V até ela, escamas claras do peito ao
queixo sob uma gola de pontas, e o quadril em escudos pontudos. Por baixo de tudo, uma malha escura justa: as fendas
entre as placas dão nela.
"""

import math

import bpy
from mathutils import Vector

import build_apparel as apparel
from boss_knight_shapes import (
    CRESCENT, DIAMOND, FRONT, RISING, SCALE, SHIELD, SMOOTH, TORN, UP, POWER, Rig, Surface, blade, groove, lame, leaf, only, scale, swag, tube, vein,
)

PLATE, RIM, MAIL, TABARD, LEATHER = "M_KnightPlate", "M_KnightRim", "M_KnightMail", "M_KnightCloth", "M_KnightLeather"
EYES, CREST = "M_KnightEyes", "M_KnightCrest"
# cor linear, rugosidade, metal (a tabela que build_apparel.py lê)
apparel.CLOTH.update({
    PLATE: ((0.010, 0.014, 0.036), 0.33, 0.85),
    RIM: ((0.022, 0.034, 0.095), 0.26, 0.9),
    MAIL: ((0.008, 0.010, 0.020), 0.6, 0.6),
    TABARD: ((0.006, 0.010, 0.040), 0.9, 0.0),
    LEATHER: ((0.014, 0.014, 0.022), 0.7, 0.0),
    EYES: ((0.05, 0.40, 1.0), 0.4, 0.0),
    POWER: ((0.05, 0.40, 1.0), 0.4, 0.0),
    CREST: ((0.62, 0.012, 0.010), 0.55, 0.0),
})
# força da emissão no .glb; a do POWER só vale no Blender, no jogo ele é outro material
GLOW = {EYES: 4.0, POWER: 2.5, CREST: 0.55}
SIDES = {"l": 1.0, "r": -1.0}
CORE_Y = 0.028  # o meio do tronco, entre o peito e as costas
# altura de desenho, meia largura, frente, costas
TORSO = (
    (0.80, 0.180, 0.122, 0.122), (0.92, 0.152, 0.106, 0.122), (1.00, 0.140, 0.100, 0.118), (1.08, 0.122, 0.092, 0.098),
    (1.15, 0.104, 0.084, 0.084), (1.23, 0.108, 0.098, 0.090), (1.31, 0.136, 0.126, 0.108), (1.39, 0.160, 0.142, 0.122),
    (1.45, 0.158, 0.128, 0.122), (1.50, 0.122, 0.096, 0.106), (1.545, 0.076, 0.074, 0.082), (1.62, 0.050, 0.058, 0.056),
)
# a gola: do alto dos ombros, onde é larga, à queixada, e dali abre outra vez
COLLAR = ((1.44, 0.172, 0.128, 0.130), (1.50, 0.140, 0.106, 0.122), (1.56, 0.104, 0.092, 0.108), (1.62, 0.090, 0.088, 0.102), (1.72, 0.108, 0.104, 0.122))
SUIT_FROM = 0.90  # abaixo daqui a superfície é só o rumo dos escudos do quadril
# a ombreira, com o braço caído: altura de desenho e raio
SHOULDER = ((1.612, 0.012), (1.604, 0.076), (1.580, 0.112), (1.53, 0.122), (1.46, 0.112), (1.39, 0.094), (1.32, 0.076))
SHOULDER_DEPTH = 1.18  # de perfil a ombreira é mais funda do que larga


def light_up() -> None:
    """Põe a emissão de GLOW nos materiais acesos, antes de exportar."""
    for material in filter(None, map(bpy.data.materials.get, GLOW)):
        shader = next(node for node in material.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
        shader.inputs["Emission Color"].default_value = shader.inputs["Base Color"].default_value
        shader.inputs["Emission Strength"].default_value = GLOW[material.name]


def torso_surface(rig: Rig, sizes: tuple = TORSO) -> Surface:
    def wide(height: float) -> float:
        return rig.hips if height < 1.1 else rig.broad if height > 1.3 else (rig.hips + rig.broad) / 2.0

    rings = [(rig.z(height), Vector((0.0, CORE_Y, rig.z(height))), front, back, half * wide(height), half * wide(height)) for height, half, front, back in sizes]

    return Surface(rings, FRONT, Vector((1.0, 0.0, 0.0)), 0.014, 0.9)


# ---------- couraça ----------

def cuirass(rig: Rig, body: Surface) -> list:
    """A malha por baixo e as placas em V: peitorais, costelas e flancos, cada par saindo por baixo do de cima, a
    espinha de peixe da barriga e as costas."""
    def pair(name: str, degrees: float, high: float, low: float, width: float, lean: float, **more) -> list:
        return [leaf(rig, name, body, sign * degrees, rig.z(high), rig.z(low), width, rig.spine, more.get("cloth", PLATE), sign * lean, **{key: value for key, value in more.items() if key != "cloth"}) for sign in SIDES.values()]

    suit = [rig.z(SUIT_FROM + (1.60 - SUIT_FROM) * step / 14.0) for step in range(15)]

    plates = [
        # o fundo das fendas é poder: aparece onde uma placa não chega na outra
        tube(rig, "malha_tronco", body.rows(suit, 20), rig.spine, POWER),
        *pair("peitoral", 66.0, 1.485, 1.290, 0.088, -56.0, lift=(0.010, 0.030), keel=0.016, shape=TORN, thick=0.008),
        *pair("peitoral_alto", 34.0, 1.485, 1.385, 0.052, -26.0, lift=(0.022, 0.034), keel=0.010, shape=SHIELD, thick=0.007),
        *pair("costela", 90.0, 1.405, 1.200, 0.070, -60.0, lift=(0.006, 0.024), keel=0.012, shape=TORN, thick=0.007),
        *pair("costela_baixa", 102.0, 1.325, 1.135, 0.056, -58.0, lift=(0.004, 0.018), keel=0.010, shape=TORN, thick=0.006),
        *pair("flanco", 114.0, 1.255, 1.090, 0.050, -50.0, lift=(0.002, 0.016), keel=0.009, shape=TORN, thick=0.006),
        # a espinha de peixe: folhas claras que sobem do meio para os lados, e a lâmina escura que as parte
        *(piece for step in range(4) for sign in SIDES.values() for piece in scale(rig, "espinha", body, sign * 3.0, rig.z(1.135 + 0.040 * step), rig.z(1.215 + 0.042 * step), 0.0125 + 0.0025 * step, rig.spine, sign * (30.0 + 5.0 * step), (0.018, 0.016), 0.005, CRESCENT, 0.005)),
        leaf(rig, "quilha", body, 0.0, rig.z(1.330), rig.z(1.085), 0.013, rig.spine, RIM, lift=(0.030, 0.018), keel=0.010, shape=DIAMOND),
        # costas
        *pair("omoplata", 128.0, 1.490, 1.290, 0.092, 40.0, lift=(0.008, 0.024), keel=0.014, shape=TORN, thick=0.007),
        *pair("dorso", 118.0, 1.375, 1.190, 0.072, 46.0, lift=(0.004, 0.018), keel=0.010, shape=TORN, thick=0.006),
        *pair("dorso_baixo", 124.0, 1.265, 1.105, 0.056, 42.0, lift=(0.002, 0.014), keel=0.009, shape=TORN, thick=0.006),
        *(leaf(rig, "vertebra", body, 180.0, rig.z(high), rig.z(high - 0.085), 0.024, rig.spine, RIM, lift=(0.010, 0.030), keel=0.010, shape=SHIELD, columns=3) for high in (1.47, 1.40, 1.33, 1.26, 1.19)),
        *(piece for sign in SIDES.values() for piece in star(rig, body, sign)),
    ]
    # (caminho pela esquerda, meia largura): os V do peito, das costelas e das costas
    lines = (
        (((40.0, 1.405), (22.0, 1.355), (5.0, 1.300)), 0.0042), (((24.0, 1.440), (13.0, 1.395), (4.0, 1.350)), 0.0038), (((62.0, 1.420), (52.0, 1.350), (30.0, 1.305)), 0.0030),
        (((76.0, 1.330), (56.0, 1.270), (34.0, 1.235)), 0.0032), (((88.0, 1.255), (66.0, 1.200), (44.0, 1.165)), 0.0028),
        (((150.0, 1.440), (162.0, 1.380), (171.0, 1.310)), 0.0038), (((128.0, 1.360), (148.0, 1.280), (168.0, 1.220)), 0.0030),
    )

    return plates + [
        vein(rig, "fenda", plates, body, tuple((sign * turn, rig.z(height)) for turn, height in path), width, rig.spine)
        for path, width in lines
        for sign in SIDES.values()
    ]


def star(rig: Rig, body: Surface, sign: float) -> list:
    """A estrela de quatro pontas que prende o peitoral ao ombro."""
    spot = (sign * 38.0, rig.z(1.455))
    normal = body.normal(*spot)
    at = body.point(*spot) + normal * 0.044
    across = normal.cross(UP).normalized()
    rise = across.cross(normal).normalized() * -1.0
    rays = ((across, 0.036), (-across, 0.036), (rise, 0.030), (-rise, 0.052))

    return [
        blade(rig, "estrela", [at - way * 0.004, at + way * 0.012, at + way * length], [0.012, 0.007, 0.0], normal, rig.spine, RIM, 0.5)
        for way, length in rays
    ]


# ---------- gola ----------

def collar(rig: Rig, body: Surface) -> list:
    """Escamas claras do peito ao queixo, em V, e em volta delas a gola alta de lâminas irregulares, aberta na frente."""
    scales = [
        piece
        for high, count, spread, width, drop in ((1.605, 3, 30.0, 0.017, 0.045), (1.578, 4, 27.0, 0.018, 0.045), (1.550, 5, 24.0, 0.021, 0.048), (1.520, 4, 24.0, 0.023, 0.052), (1.488, 3, 19.0, 0.024, 0.060), (1.450, 2, 15.0, 0.023, 0.062))
        for index in range(count)
        for piece in scale(rig, "escama", body, (index - (count - 1) / 2.0) * spread, rig.z(high), rig.z(high - drop + abs(index - (count - 1) / 2.0) * 0.010), width * 0.86, rig.spine)
    ]
    neck = torso_surface(rig, COLLAR)
    hold = {"spine_03": 0.7, "neck_01": 0.3}
    # (ângulo, começo, ponta, meia largura, abertura): por dentro as altas, por fora as que se deitam nos ombros
    shards = [
        leaf(rig, "gola", neck, sign * turn, rig.z(low), rig.z(high), width, lambda _point, _row=None: hold, PLATE, sign * lean, lift=(0.004, out), keel=0.010, shape=RISING, thick=0.007)
        for sign in SIDES.values()
        for turn, lean, low, high, width, out in (
            (44.0, -8.0, 1.470, 1.640, 0.036, 0.006), (70.0, -4.0, 1.480, 1.675, 0.040, 0.008), (100.0, 0.0, 1.480, 1.700, 0.044, 0.010), (132.0, 4.0, 1.480, 1.715, 0.046, 0.010), (164.0, 6.0, 1.480, 1.705, 0.046, 0.010),
            (56.0, 6.0, 1.450, 1.585, 0.040, 0.034), (88.0, 8.0, 1.460, 1.625, 0.046, 0.044), (120.0, 10.0, 1.460, 1.640, 0.048, 0.044), (152.0, 10.0, 1.460, 1.615, 0.048, 0.036),
        )
    ]

    return scales + shards


# ---------- ombreiras ----------

def shoulders(rig: Rig) -> list:
    return [piece for side in SIDES for piece in shoulder(rig, side)]


def shoulder(rig: Rig, side: str) -> list:
    """Três lâminas largas que abraçam o ombro, de borda curva e ponta para fora, cada uma mais presa ao braço que a
    de cima, e os espinhos longos que nascem da de cima. Desenhada com o braço caído (Rig.settle)."""
    sign = SIDES[side]
    joint = rig.head(f"upperarm_{side}")
    lifted = joint.z - rig.z(1.456)
    rings = [
        (rig.z(height) + lifted, Vector((joint.x - sign * 0.006, joint.y - 0.022, rig.z(height) + lifted)), radius * SHOULDER_DEPTH, radius * SHOULDER_DEPTH, radius * 0.92, radius * 0.92)
        for height, radius in SHOULDER
    ]
    dome = Surface(rings, FRONT, Vector((sign, 0.0, 0.0)))

    def tier(name: str, swing: float, high: float, tips: tuple, bay: float) -> list:
        hold = {f"clavicle_{side}": 1.0 - swing, f"upperarm_{side}": swing}
        points = [(turn, rig.z(height) + lifted, out) for turn, height, out in tips]

        def settled(point: Vector) -> Vector:
            return rig.settle(point, side, swing)

        return [
            lame(rig, name, dome, rig.z(high) + lifted, points, lambda _point: hold, PLATE, bay, 0.008, move=settled),
            groove(rig, "ombreira_fenda", dome, rig.z(high) + lifted, points[1:-1], lambda _point: hold, bay, move=settled),
        ]

    # cada andar tem a ponta grande para fora (90 graus) noutra altura e outro tamanho
    return [
        tube(rig, "ombreira_base", [[rig.settle(point, side, 0.4) for point in row] for row in dome.rows([ring[0] for ring in rings[:-1]], 12, -0.014)], lambda _point: {f"clavicle_{side}": 0.6, f"upperarm_{side}": 0.4}, MAIL),
        *tier("ombreira_a", 0.65, 1.470, ((0.0, 1.400, 0.004), (34.0, 1.330, 0.022), (76.0, 1.318, 0.108), (108.0, 1.345, 0.092), (146.0, 1.325, 0.036), (182.0, 1.400, 0.004)), 0.42),
        *tier("ombreira_b", 0.40, 1.548, ((-38.0, 1.450, 0.006), (26.0, 1.390, 0.026), (70.0, 1.408, 0.104), (106.0, 1.432, 0.086), (134.0, 1.398, 0.050), (172.0, 1.410, 0.034), (222.0, 1.470, 0.006)), 0.44),
        *tier("ombreira_c", 0.20, 1.6115, ((-62.0, 1.520, 0.010), (16.0, 1.462, 0.028), (62.0, 1.482, 0.078), (100.0, 1.512, 0.062), (150.0, 1.480, 0.040), (242.0, 1.530, 0.010)), 0.40),
        *spears(rig, side, Vector((joint.x, joint.y - 0.01, rig.z(1.575) + lifted))),
    ]


def spears(rig: Rig, side: str, root: Vector) -> list:
    """Os espinhos longos, finos e farpados: um à direita, dois à esquerda. A base larga é a placa que se levanta."""
    sign, swing = SIDES[side], 0.20
    aims = {"r": ((0.245, 0.04, 0.215),), "l": ((0.115, 0.02, 0.225), (0.245, 0.05, 0.130))}[side]
    hold = {f"clavicle_{side}": 1.0 - swing, f"upperarm_{side}": swing}
    shares = ((-0.10, 0.044), (0.10, 0.026), (0.24, 0.011), (0.33, 0.009), (0.38, 0.021), (0.46, 0.013), (0.72, 0.010), (1.0, 0.0))

    return [
        blade(rig, "ombreira_lanca", [rig.settle(root + Vector((sign * out, back, up)) * share, side, swing) for share, _ in shares], [wide for _, wide in shares], FRONT, lambda _point: hold, RIM, 0.55)
        for out, back, up in aims
    ]


# ---------- quadril ----------

def hips(rig: Rig, body: Surface) -> list:
    """O cinto em três lâminas de borda curva, a lingueta da frente, a peça central em arcos claros e, dos lados, as
    placas em camadas que descem até o meio da coxa e abrem para fora."""
    def hang(point: Vector) -> dict:
        """Quanto mais baixo e mais de lado, mais a placa segue a coxa."""
        fall = min(1.0, max(0.0, (rig.z(1.0) - point.z) / 0.20))
        swing = 0.7 * fall * min(1.0, abs(point.x) / 0.10)

        return {"pelvis": 1.0 - swing, "thigh_l" if point.x > 0.0 else "thigh_r": swing}

    def belt(high: float, tips: tuple, cloth: str = PLATE) -> object:
        """Uma volta inteira do cinto: as pontas da metade esquerda, espelhadas."""
        half = [(turn, rig.z(height), out) for turn, height, out in tips]
        whole = [(-turn, spot, out) for turn, spot, out in reversed(half) if turn > 0.0] + half

        return lame(rig, "cinto", body, rig.z(high), whole, rig.spine, cloth, 0.38, 0.007, 0.008, 3)

    skirt = [
        belt(1.095, ((0.0, 0.985, 0.022), (46.0, 1.010, 0.022), (96.0, 0.985, 0.040), (140.0, 1.005, 0.026), (180.0, 0.985, 0.022))),
        belt(1.135, ((0.0, 1.035, 0.022), (34.0, 1.060, 0.022), (78.0, 1.035, 0.034), (128.0, 1.050, 0.024), (180.0, 1.035, 0.022))),
        belt(1.175, ((0.0, 1.090, 0.022), (56.0, 1.112, 0.022), (108.0, 1.092, 0.030), (180.0, 1.100, 0.022)), LEATHER),
        leaf(rig, "lingueta", body, 0.0, rig.z(1.150), rig.z(0.960), 0.030, rig.spine, RIM, lift=(0.032, 0.038), keel=0.016, shape=DIAMOND, thick=0.008),
        # a peça central: arcos claros um sob o outro, fechando em ponta
        *(swag(rig, "arco", body, 40.0 - 7.0 * step, rig.z(1.010 - 0.030 * step), rig.z(0.945 - 0.040 * step), 0.014, 0.014 - 0.003 * step, only("pelvis"), POWER) for step in range(3)),
        leaf(rig, "tanga", body, 0.0, rig.z(0.985), rig.z(0.800), 0.046, only("pelvis"), PLATE, lift=(0.002, 0.006), keel=0.012, shape=SCALE, thick=0.005),
        leaf(rig, "cauda", body, 180.0, rig.z(1.000), rig.z(0.800), 0.050, only("pelvis"), PLATE, lift=(0.010, 0.040), keel=0.016, shape=SHIELD, thick=0.007),
        *(
            leaf(rig, "escudo", body, sign * turn, rig.z(high), rig.z(low), width, hang, PLATE, sign * lean, lift=(0.004, out), keel=0.016, shape=shape, thick=0.008)
            for sign in SIDES.values()
            for turn, high, low, width, lean, out, shape in (
                (92.0, 0.930, 0.700, 0.066, 2.0, 0.072, SHIELD), (54.0, 0.990, 0.765, 0.052, 2.0, 0.034, SMOOTH), (130.0, 0.990, 0.755, 0.060, 2.0, 0.036, SMOOTH),
                (86.0, 1.010, 0.835, 0.076, 6.0, 0.066, TORN), (156.0, 1.000, 0.770, 0.050, 8.0, 0.030, SHIELD), (94.0, 1.075, 0.930, 0.074, 4.0, 0.058, TORN),
            )
        ),
    ]
    # um V aceso em cada escudo do lado
    marks = [
        vein(rig, "fenda", skirt, body, tuple((sign * turn, rig.z(height)) for turn, height in path), width, hang)
        for path, width in ((((74.0, 0.965), (90.0, 0.900), (108.0, 0.960)), 0.0030), (((44.0, 0.930), (54.0, 0.850), (66.0, 0.925)), 0.0026))
        for sign in SIDES.values()
    ]

    return skirt + marks


def trunk(rig: Rig) -> list:
    """O que a capa tem de cobrir: couraça e quadril."""
    body = torso_surface(rig)

    return [*cuirass(rig, body), *hips(rig, body)]


# ---------- pano ----------

SWAY_ROWS = 7.0


def torn(obj, rows: int, columns: int, bites: list) -> None:
    """Rasga a barra de um pano pendurado: cada coluna de `bites` = (quanto sobe, quanto a barra anda de lado). As
    linhas de cima sobem menos e nunca passam umas das outras, e cada ponto sobe pelo próprio pano (sem isso a barra
    larga subia reta e abria um canto dos lados). O desvio de lado faz a língua serpentear como chama: recua no meio
    dela e engancha na ponta, e some em SWAY_ROWS linhas."""
    scale = obj.matrix_world.to_scale().z
    vertices = obj.data.vertices

    for column, (lift, aside) in enumerate(bites):
        hung = [vertices[row * columns + column].co.copy() for row in range(rows)]
        gap = (hung[-2].z - hung[-1].z) * scale

        for row in range(rows):
            above = rows - 1 - row
            height = hung[row].z + max(0.0, lift - above * gap * 0.8) / scale
            step = max(1, next((index for index in range(rows) if hung[index].z <= height), rows - 1))
            share = (hung[step - 1].z - height) / max(hung[step - 1].z - hung[step].z, 1e-6)
            spot = hung[step - 1].lerp(hung[step], share)
            near = max(0.0, 1.0 - above / SWAY_ROWS)
            spot.x += aside * (near ** 2 - 0.55 * math.sin(math.pi * near)) / scale
            vertices[row * columns + column].co = spot


def tongues(columns: int, cuts: tuple) -> list:
    """A barra em línguas de pontas curvas e vãos redondos entre elas, para torn(): cuts = (fim, ponta, quanto a ponta sobe, fundura do rasgo,
    desvio de lado da ponta), em partes da largura."""
    bites, start = [], 0.0

    for end, tip, hem, depth, bend in cuts:
        tip = round(tip * (columns - 1)) / (columns - 1)  # a ponta cai numa coluna; entre duas ela sairia cortada

        for column in range(columns):
            share = column / (columns - 1)

            if not (start <= share < end or share == end == 1.0):
                continue

            away = abs(share - tip) / max(tip - start if share < tip else end - tip, 0.001)
            bites.append((hem + depth * math.sin(math.pi / 2.0 * min(away, 1.0)) ** 0.85, bend * (1.0 - min(away, 1.0)) ** 1.5))

        start = end

    return bites
