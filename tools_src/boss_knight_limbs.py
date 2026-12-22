"""Braços e pernas do cavaleiro renegado: a malha justa em volta dos ossos e as placas por cima (as formas em
boss_knight_shapes.py, os materiais em boss_knight_armor.py). Servem o chefe e as peças do jogador: a parte do braço
acima do cotovelo é do peitoral, o resto das manoplas; as pernas e os pés são das grevas.

Num membro, t conta pelos ossos: 0 na raiz (ombro, quadril), 1 na dobra (cotovelo, joelho), 2 no fim (punho,
tornozelo). O ângulo 0 é a frente e 90 o lado de fora com o braço caído, que na pose do esqueleto é o alto do braço.
"""

import math

from mathutils import Vector

import build_apparel as apparel
from boss_knight_armor import MAIL, PLATE, RIM, SIDES
from boss_knight_shapes import DIAMOND, FRONT, POWER, SCALE, SHIELD, SMOOTH, TORN, UP, Rig, Surface, blade, hoop, leaf, scale, sheet, thorn, tube, vein

# t e raios: frente, trás, fora, dentro
ARM = (
    (-0.10, 0.048, 0.048, 0.046, 0.046), (0.25, 0.050, 0.050, 0.046, 0.046), (0.60, 0.046, 0.046, 0.042, 0.042), (0.90, 0.039, 0.041, 0.037, 0.037),
    (1.10, 0.038, 0.040, 0.037, 0.037), (1.35, 0.041, 0.043, 0.038, 0.038), (1.70, 0.032, 0.033, 0.030, 0.030), (2.05, 0.026, 0.027, 0.025, 0.025),
)
LEG = (
    (0.04, 0.096, 0.102, 0.082, 0.074), (0.28, 0.094, 0.094, 0.080, 0.072), (0.60, 0.078, 0.076, 0.064, 0.058), (0.90, 0.056, 0.054, 0.046, 0.043),
    (1.05, 0.048, 0.056, 0.042, 0.040), (1.25, 0.044, 0.078, 0.048, 0.044), (1.50, 0.038, 0.064, 0.040, 0.037), (1.80, 0.031, 0.036, 0.028, 0.027),
    (2.00, 0.030, 0.032, 0.026, 0.026),
)
# o calção: altura de desenho, meia largura, fundo
HIPS = ((0.835, 0.100, 0.070), (0.865, 0.146, 0.098), (0.92, 0.143, 0.100), (0.98, 0.134, 0.097), (1.04, 0.118, 0.086))
HIPS_Y = 0.030
FINGERS = ("thumb", "index", "middle", "ring", "pinky")
# o pé: y a partir do tornozelo (frente negativa), meia largura, altura do peito do pé
FOOT = ((0.056, 0.022, 0.050), (0.036, 0.034, 0.100), (-0.024, 0.037, 0.130), (-0.072, 0.040, 0.106), (-0.122, 0.042, 0.080), (-0.166, 0.037, 0.058), (-0.206, 0.025, 0.042), (-0.250, 0.017, 0.036), (-0.300, 0.010, 0.025), (-0.355, 0.0015, 0.009))
FOOT_BEND = -0.143  # a dobra dos dedos (ball)


class Limb:
    """Um braço ou uma perna: os três pontos dos ossos, a superfície e os pesos."""

    def __init__(self, rig: Rig, bones: tuple, side: str, sizes: tuple, out: Vector):
        self.bones = [f"{bone}_{side}" for bone in bones]
        self.joints = [rig.head(bone) for bone in self.bones]
        self.surface = Surface([(spot, self.at(spot), *radii) for spot, *radii in sizes], FRONT, out)

    def at(self, spot: float) -> Vector:
        step = 0 if spot < 1.0 else 1

        return self.joints[step].lerp(self.joints[step + 1], spot - step)

    def hold(self, point: Vector, _row=None) -> dict:
        """Dobra macia em volta da junta do meio."""
        root, bend, end = self.joints
        along = (end - root).normalized()
        share = min(1.0, max(0.0, 0.5 + (point - bend).dot(along) / 0.09))

        return {self.bones[0]: 1.0 - share, self.bones[1]: share}

    def suit(self, rig: Rig, name: str, start: float, end: float, rows: int):
        return tube(rig, name, self.surface.rows([start + (end - start) * step / (rows - 1) for step in range(rows)], 12), self.hold, MAIL)

    def plates(self, rig: Rig, name: str, spots: tuple, cloth: str = PLATE, **more) -> list:
        """Várias folhas: (ângulo, giro até a ponta, começo, fim, meia largura, altura da ponta)."""
        return [
            leaf(rig, name, self.surface, turn, start, end, width, self.hold, cloth, lean, lift=(more.get("low", 0.003), tip), keel=more.get("keel", 0.008), shape=more.get("shape", TORN), columns=more.get("columns", 5))
            for turn, lean, start, end, width, tip in spots
        ]

    def veins(self, rig: Rig, plates: list, lines: tuple) -> list:
        """Fendas de poder sobre as placas: (caminho em (ângulo, t), meia largura)."""
        return [vein(rig, "fenda", plates, self.surface, path, width, self.hold) for path, width in lines]


# ---------- braços ----------

def arm_of(rig: Rig, side: str) -> Limb:
    return Limb(rig, ("upperarm", "lowerarm", "hand"), side, ARM, UP)


def upper_arms(rig: Rig) -> list:
    return [piece for side in SIDES for piece in upper_arm(rig, arm_of(rig, side))]


def upper_arm(rig: Rig, arm: Limb) -> list:
    """Escamas claras na frente do braço e placas escuras por fora e por trás."""
    return [
        arm.suit(rig, "malha_braco", -0.08, 1.12, 9),
        *(piece for step in range(4) for turn in (-14.0 + 10.0 * (step % 2), 26.0 + 10.0 * (step % 2)) for piece in scale(rig, "braco_escama", arm.surface, turn, 0.36 + 0.13 * step, 0.55 + 0.13 * step, 0.017, arm.hold)),
        *arm.plates(rig, "braco_placa", ((92.0, 0.0, 0.22, 0.62, 0.040, 0.016), (150.0, 0.0, 0.20, 0.64, 0.038, 0.016), (104.0, 4.0, 0.48, 0.92, 0.036, 0.014), (164.0, 0.0, 0.50, 0.94, 0.034, 0.014))),
    ]


def forearms(rig: Rig, sleeves) -> list:
    """Manoplas: do cotovelo aos dedos."""
    # as mãos do herói, com os dedos dele, servem de luva: a pega e os gestos continuam certos
    hands = apparel.shell(rig.armature, sleeves, "manoplas", 0.003, lambda group, point, slot: apparel.is_hand(group), MAIL)

    return [hands, *(piece for side in SIDES for piece in [*forearm(rig, arm_of(rig, side)), *hand(rig, side)])]


def forearm(rig: Rig, arm: Limb) -> list:
    along = (arm.joints[2] - arm.joints[1]).normalized()
    elbow = arm.at(1.0)
    back = -FRONT

    def spike(way: Vector, length: float, at: float = 1.0) -> object:
        way = way.normalized()
        root = arm.at(at) + way * 0.030
        shares = ((0.0, 0.017), (0.22, 0.010), (0.30, 0.013), (0.42, 0.007), (1.0, 0.0))

        return blade(rig, "cotovelo_espinho", [root + way * length * share for share, _ in shares], [wide for _, wide in shares], FRONT, arm.hold, RIM, 0.6)

    # os espinhos curtos de trás do antebraço, virados para o cotovelo
    barbs = [
        thorn(rig, "antebraco_espinho", arm.surface.point(118.0, spot) + UP * 0.006, (UP + back * 0.5), -along, length, 0.012, back, arm.hold, RIM)
        for spot, length in ((1.34, 0.055), (1.50, 0.048), (1.66, 0.042))
    ]

    plates = [
        arm.suit(rig, "malha_antebraco", 0.88, 2.06, 9),
        # a cotoveleira: folhas abertas para cima e para baixo da dobra, e a estrela de espinhos por fora
        *arm.plates(rig, "cotovelo", ((20.0, 0.0, 1.06, 0.76, 0.036, 0.026), (88.0, 0.0, 1.06, 0.70, 0.038, 0.034), (156.0, 0.0, 1.06, 0.74, 0.036, 0.030)), low=0.012, keel=0.010),
        *arm.plates(rig, "cotovelo_baixo", ((14.0, 0.0, 0.94, 1.26, 0.036, 0.022), (84.0, 0.0, 0.94, 1.32, 0.040, 0.026), (152.0, 0.0, 0.94, 1.28, 0.038, 0.026)), low=0.010, keel=0.012),
        spike(UP + back * 0.2, 0.150), spike(UP - along * 0.8 + back * 0.15, 0.110, 0.92), spike(UP + along * 0.8 + back * 0.15, 0.105, 1.10), spike(back + UP * 0.35, 0.090),
        *arm.plates(rig, "antebraco", ((86.0, 0.0, 1.16, 1.86, 0.034, 0.010), (22.0, -6.0, 1.18, 1.80, 0.030, 0.010), (152.0, 4.0, 1.18, 1.82, 0.031, 0.012), (-52.0, 0.0, 1.16, 1.78, 0.028, 0.008), (222.0, 0.0, 1.16, 1.78, 0.028, 0.008)), shape=SHIELD),
        # o punho abre para trás, em pontas
        *arm.plates(rig, "punho", ((84.0, 0.0, 2.02, 1.62, 0.030, 0.040), (140.0, 0.0, 2.02, 1.66, 0.028, 0.032), (28.0, 0.0, 2.02, 1.68, 0.027, 0.026), (-40.0, 0.0, 2.02, 1.74, 0.026, 0.018), (212.0, 0.0, 2.02, 1.74, 0.026, 0.020)), low=0.006, keel=0.008),
        *barbs,
    ]

    return plates + arm.veins(rig, plates, ((((62.0, 1.06), (88.0, 1.18), (116.0, 1.06)), 0.0034), (((-20.0, 1.30), (4.0, 1.52), (22.0, 1.80)), 0.0026), (((128.0, 1.34), (118.0, 1.55), (112.0, 1.80)), 0.0026), (((40.0, 1.88), (70.0, 1.78), (100.0, 1.88)), 0.0030)))


def hand(rig: Rig, side: str) -> list:
    """O dorso em lâminas e cada dedo com três placas e uma garra."""
    wrist = rig.head(f"hand_{side}")
    knuckle = rig.head(f"middle_01_{side}")
    along = (knuckle - wrist).normalized()
    held = {f"hand_{side}": 1.0}
    pieces = [
        blade(rig, "dorso_mao", [wrist + Vector((0.0, shift, 0.018)) - along * 0.01, wrist.lerp(knuckle, 0.5) + Vector((0.0, shift, 0.024)), knuckle + Vector((0.0, shift, 0.020)) + along * reach], [0.012, 0.021, 0.002], UP, lambda _point: held, PLATE, 0.4)
        for shift, reach in ((-0.026, 0.006), (0.0, 0.014), (0.028, 0.004))
    ]

    for finger in FINGERS:
        joints = [rig.head(f"{finger}_{step:02d}_{side}") for step in (1, 2, 3)]
        tip = joints[2] + (joints[2] - joints[1]) * 0.95
        joints.append(tip)

        for step in range(3):
            one, two = joints[step], joints[step + 1]
            way = (two - one).normalized()
            top = way.cross(FRONT).normalized()
            top = top if top.z > 0.0 else -top
            weights = {f"{finger}_{step + 1:02d}_{side}": 1.0}
            is_claw = step == 2
            path = [one + top * 0.008 - way * 0.004, one.lerp(two, 0.5) + top * 0.013, two + (way * 0.044 - top * 0.016 if is_claw else top * 0.012 + way * 0.004)]
            pieces.append(blade(rig, "garra" if is_claw else "dedo", path, [0.010, 0.0115, 0.0 if is_claw else 0.005], top, lambda _point, weights=weights: weights, RIM if is_claw else PLATE, 0.7))

    return pieces


# ---------- pernas ----------

def legs(rig: Rig) -> list:
    return [breeches(rig), *(piece for side in SIDES for piece in [*leg(rig, side), *foot(rig, side)])]


def breeches(rig: Rig):
    """O calção de malha entre as coxas e a cintura: sem o peitoral, é o que se vê sob a túnica do herói (a calça dele
    some, PlayerOutfit.COVERED_BY); com o peitoral, fica dentro do cinto."""
    rows = [hoop(Vector((0.0, HIPS_Y, 0.0)), half * rig.hips, deep, rig.z(height)) for height, half, deep in HIPS]

    def hold(point: Vector, _row=None) -> dict:
        """Embaixo e dos lados acompanha um pouco a coxa."""
        swing = 0.5 * min(1.0, max(0.0, (rig.z(0.93) - point.z) / 0.09)) * min(1.0, abs(point.x) / 0.08)

        return {"pelvis": 1.0 - swing, "thigh_l" if point.x > 0.0 else "thigh_r": swing}

    return tube(rig, "malha_quadril", rows, hold, MAIL)


def leg(rig: Rig, side: str) -> list:
    sign = SIDES[side]
    out = Vector((sign, 0.0, 0.0))
    leg = Limb(rig, ("thigh", "calf", "foot"), side, LEG, out)

    def hook(turn: float, spot: float, length: float, way: Vector) -> object:
        root = leg.surface.point(turn, spot) + leg.surface.normal(turn, spot) * 0.004

        return thorn(rig, "gancho", root, way, UP, length, 0.013, way.cross(UP), leg.hold, RIM)

    plates = [
        leg.suit(rig, "malha_perna", 0.04, 2.0, 15),
        # a coxa: poucas placas grandes e lisas, a de fora por cima da da frente, com uma fenda em diagonal entre elas
        *leg.plates(rig, "coxa_tras", ((184.0, 0.0, 0.08, 0.66, 0.072, 0.010), (-88.0, 0.0, 0.14, 0.74, 0.056, 0.008), (186.0, 0.0, 0.52, 0.90, 0.052, 0.010)), shape=SMOOTH),
        *leg.plates(rig, "coxa", ((-14.0, 6.0, 0.08, 0.80, 0.072, 0.012),), keel=0.014, shape=SMOOTH),
        *leg.plates(rig, "coxa_fora", ((104.0, -22.0, 0.10, 0.70, 0.074, 0.014), (96.0, -58.0, 0.46, 0.88, 0.056, 0.016)), keel=0.012, shape=SMOOTH, low=0.007),
        # os V das placas do tronco seguem pela coxa: lâminas dos dois lados que se encontram na frente
        *leg.plates(rig, "coxa_lamina", tuple((sided * 70.0, sided * -60.0, start, start + 0.34, 0.044, 0.020) for sided in (1.0, -1.0) for start in (0.12, 0.32, 0.50)), keel=0.009, low=0.010),
        # o joelho: uma ponta larga sobre outra, e a asa grande do lado de fora
        *leg.plates(rig, "joelho", ((0.0, 0.0, 0.94, 1.40, 0.052, 0.012), (0.0, 0.0, 0.74, 1.18, 0.062, 0.028)), keel=0.026, shape=DIAMOND, low=0.010),
        *leg.plates(rig, "joelho_asa", ((82.0, 14.0, 0.84, 1.30, 0.056, 0.050), (-78.0, -10.0, 0.88, 1.22, 0.040, 0.014)), low=0.002, keel=0.014, shape=DIAMOND),
        # a canela: a quilha da frente e as lâminas que sobem de dentro para fora
        *leg.plates(rig, "canela", ((0.0, 0.0, 1.14, 1.98, 0.026, 0.005),), keel=0.014, shape=SCALE),
        *leg.plates(rig, "canela_lamina", tuple((sided * 84.0, sided * -58.0, start, start + 0.34, 0.034, 0.008) for sided in (1.0, -1.0) for start in (1.14, 1.36, 1.58)), keel=0.007, low=0.002),
        *leg.plates(rig, "panturrilha", ((142.0, 14.0, 1.08, 1.62, 0.052, 0.010), (218.0, -14.0, 1.08, 1.62, 0.050, 0.010), (180.0, 0.0, 1.40, 1.92, 0.030, 0.010))),
        # o tornozelo abre em pontas
        *leg.plates(rig, "tornozelo", tuple((turn, 0.0, 1.80, 2.02, 0.020, tip) for turn, tip in ((50.0, 0.008), (100.0, 0.016), (180.0, 0.016), (260.0, 0.012), (310.0, 0.007))), low=0.004, keel=0.006),
        hook(96.0, 1.22, 0.075, out), hook(100.0, 1.70, 0.130, out), hook(-92.0, 1.84, 0.055, -out),
        hook(168.0, 1.34, 0.085, -FRONT + out * 0.3), hook(180.0, 1.76, 0.095, -FRONT),
    ]
    creases = tuple((((sided * 58.0, start), (sided * 30.0, start + 0.13), (sided * 6.0, start + 0.27)), width) for sided in (1.0, -1.0) for start, width in ((0.16, 0.0028), (0.38, 0.0026), (1.22, 0.0024), (1.44, 0.0022), (1.66, 0.0020)))

    return plates + leg.veins(rig, plates, (*creases, (((-26.0, 0.94), (0.0, 1.12), (26.0, 0.94)), 0.0030)))


def foot(rig: Rig, side: str) -> list:
    """A bota em ponta: casco de quilha, cinco lâminas sobre os dedos, o bico comprido adiante delas, duas garras e dois ganchos no peito do pé."""
    ankle = rig.head(f"foot_{side}")
    base = Vector((ankle.x, ankle.y, 0.0))

    def hold(point: Vector, _row=None) -> dict:
        share = min(1.0, max(0.0, 0.5 - (point.y - ankle.y - FOOT_BEND) / 0.04))

        return {f"foot_{side}": 1.0 - share, f"ball_{side}": share}

    def section(back: float, wide: float, tall: float, lift: float = 0.0) -> list:
        edge = wide + lift

        return [
            base + Vector((-edge * 0.88, back, 0.004)), base + Vector((-edge, back, tall * 0.34)), base + Vector((-edge * 0.42, back, tall * 0.80 + lift)), base + Vector((0.0, back, tall + lift)),
            base + Vector((edge * 0.42, back, tall * 0.80 + lift)), base + Vector((edge, back, tall * 0.34)), base + Vector((edge * 0.88, back, 0.004)),
        ]

    def between(back: float) -> tuple:
        step = next(index for index in range(len(FOOT) - 1) if FOOT[index + 1][0] <= back)
        one, two = FOOT[step], FOOT[step + 1]
        share = (back - one[0]) / (two[0] - one[0])

        return one[1] + (two[1] - one[1]) * share, one[2] + (two[2] - one[2]) * share

    lames = []

    for start, end in ((0.014, -0.066), (-0.046, -0.104), (-0.088, -0.142), (-0.126, -0.178), (-0.166, -0.226)):
        rows = [section(start, *between(start), 0.003), section((start + end) / 2.0, *between((start + end) / 2.0), 0.006), section(end, *between(end), 0.007)]
        # a borda da frente em bico
        rows[2] = [point + Vector((0.0, -0.022 * (1.0 - abs(index - 3) / 3.0), 0.0)) for index, point in enumerate(rows[2])]
        center = base + Vector((0.0, (start + end) / 2.0, 0.02))
        lames.append(sheet(rig, "escarpe", rows, [[(center - point).normalized() * 0.005 for point in row] for row in rows], hold, PLATE))

    # as garras, dos lados do bico: do alto dos dedos avançam e descem em gancho
    claws = [
        blade(rig, "bota_garra", [base + Vector((aside, back, up)) for back, up in ((start, tall), (start - reach * 0.45, tall + 0.008), (start - reach * 0.82, tall * 0.62), (start - reach, 0.005))], [0.011, 0.012, 0.007, 0.0], UP, hold, RIM, 0.75)
        for aside, start, reach, tall in ((0.030, -0.176, 0.080, 0.036), (-0.030, -0.176, 0.080, 0.036))
    ]
    crest = base + Vector((0.0, -0.046, 0.116))

    return [
        tube(rig, "bota", [section(*ring) for ring in FOOT], hold, PLATE, True), *lames, *claws,
        thorn(rig, "bota_gancho", crest, FRONT * 0.6 + UP * 0.5, UP, 0.075, 0.012, Vector((1.0, 0.0, 0.0)), hold, RIM),
        thorn(rig, "bota_gancho", crest + Vector((0.0, -0.100, -0.044)), FRONT * 0.5 + UP * 0.6, UP + FRONT * -0.3, 0.075, 0.010, Vector((1.0, 0.0, 0.0)), hold, RIM),
        thorn(rig, "bota_espora", base + Vector((0.0, 0.050, 0.050)), -FRONT, UP, 0.060, 0.012, Vector((1.0, 0.0, 0.0)), hold, RIM),
    ]
