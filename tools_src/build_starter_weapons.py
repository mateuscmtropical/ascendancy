"""Armas iniciais do Ascendancy (andar 1): espada curta gasta, broquel de madeira, lança de madeira com
ponta de ferro simples e clava de madeira com cinta de ferro. Simples e um pouco gastas: armas de
começo, não de loja. A forma vem das peças históricas (arming sword com pomo de roda, broquel de
tábuas com bossa, lança de folha com alvado, porrete de madeira dura) exagerada no jeito da bíblia
de estilo: guarda e pomo maiores, lâmina mais larga, para ler a 10 m.

Cada uma sai em art/weapons/<nome>.glb com a origem no ponto da mão (grip_main), o comprimento em +Z
do Blender (+Y no Godot) e o lado chato virado para -Y, e com marcadores vazios: grip_main, grip_off
(a segunda mão), blade_base e blade_tip (rastro e raio do acerto). O broquel tem grip_main,
face_center (o meio da frente, onde o golpe bate) e board_back (o meio das costas da tábua, que a
mão fechada na alça não pode passar).

Madeira e couro usam uma textura pequena pintada aqui (faixas de veio e de tira, sem normal map); o
ferro é cor de vértice no material de metal da cidade, como a espada do herói (build_hero_sword.py).

Uso:
  blender -b --factory-startup -P tools_src/build_starter_weapons.py [-- nome...]
"""

import itertools
import math
import random
import sys
import tempfile
from pathlib import Path

import bmesh
import bpy
import numpy
from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).resolve().parent))

import build_town_houses as town  # noqa: E402
from shop_props_arms import gem, hull  # noqa: E402
from shop_props_common import lathe, ring  # noqa: E402

OUTPUT_DIR = town.PROJECT_DIR / "art" / "weapons"
NO_TINT = "FFFFFF"

# Ferro de arma de começo: gasto e mais escuro que o aço da loja, puxando para o violeta (bíblia).
IRON_EDGE = "C2CAD6"  # o fio, afiado de novo, é a parte mais clara
IRON_FLAT = "868D9E"  # o lado da lâmina, fosco de uso
IRON_DARK = "6C6880"  # guarda, pomo, alvado, aro e cinta
IRON_RIVET = "857F96"
PITCH = "3A2A22"  # fundo escuro atrás das tábuas: a fresta entre elas lê como junta, não como furo

# Textura pintada: uma faixa horizontal por material, de baixo para cima (v = 0 embaixo).
TEXTURE_SIZE = 256
BAND_MARGIN = 0.01
TEXTURE_BANDS = {  # nome -> (cor sRGB, tipo de pintura)
    "freixo": ("CDA571", "veio"),  # haste da lança: madeira clara e reta
    "carvalho": ("9A6842", "veio"),  # clava: madeira dura e escura
    "tabua": ("B3875A", "veio"),  # tábuas do broquel
    "couro": ("6E4430", "tira"),  # tiras de couro enroladas no cabo
}
METERS_BY_BAND = {"freixo": 0.6, "carvalho": 0.35, "tabua": 0.3, "couro": 0.09}

SWORD_SHOULDER = 0.55  # parte da meia-largura onde o lado chato vira o chanfro do fio
SMOOTH_PIECES = []


# ---------- textura pintada ----------

def painted_wood(width: int, height: int, color: numpy.ndarray, generator: numpy.random.Generator) -> numpy.ndarray:
    """Veio ao longo de u (o comprimento da peça): linhas finas escuras quase retas, de espaço
    desigual, e listras largas de tom; tudo periódico em u para a textura repetir sem emenda."""
    u = numpy.linspace(0.0, 1.0, width, endpoint=False)[None, :]
    v = numpy.linspace(0.0, 1.0, height, endpoint=False)[:, None]
    sway = 0.018 * numpy.sin(2.0 * math.pi * (u + generator.uniform())) + 0.008 * numpy.sin(2.0 * math.pi * (3.0 * u + generator.uniform()))
    warp = v + 0.05 * numpy.sin(2.0 * math.pi * (2.0 * v + generator.uniform())) + sway
    lines = (0.5 + 0.5 * numpy.sin(2.0 * math.pi * 7.0 * warp)) ** 10
    streaks = numpy.repeat(generator.uniform(-0.07, 0.07, (height // 4, 1)), 4, axis=0)
    flecks = 0.05 * numpy.sin(2.0 * math.pi * (17.0 * u + 3.0 * v)) * numpy.sin(2.0 * math.pi * (11.0 * u - 2.0 * v))

    return color * (1.0 - 0.2 * lines + streaks + flecks)[..., None]


def painted_strap(width: int, height: int, color: numpy.ndarray, generator: numpy.random.Generator) -> numpy.ndarray:
    """Tira de couro em espiral: a volta diagonal (u + v) com a borda de cima clara e a de baixo escura."""
    u = numpy.linspace(0.0, 1.0, width, endpoint=False)[None, :]
    v = numpy.linspace(0.0, 1.0, height, endpoint=False)[:, None]
    turn = numpy.mod(8.0 * u + v, 1.0)
    shade = numpy.where(turn < 0.12, -0.35, numpy.where(turn > 0.85, 0.12, 0.0))
    scuffs = generator.uniform(-0.05, 0.05, (height, width))

    return color * (1.0 + shade + scuffs)[..., None]


PAINTERS = {"veio": painted_wood, "tira": painted_strap}


def painted_texture(directory: Path) -> Path:
    generator = numpy.random.default_rng(7)
    band_height = TEXTURE_SIZE // len(TEXTURE_BANDS)
    bands = [
        PAINTERS[kind](TEXTURE_SIZE, band_height, numpy.array([int(hex_color[index:index + 2], 16) / 255.0 for index in (0, 2, 4)]), generator)
        for hex_color, kind in TEXTURE_BANDS.values()
    ]
    rgb = numpy.clip(numpy.concatenate(bands, axis=0), 0.0, 1.0)
    rgba = numpy.concatenate([rgb, numpy.ones((TEXTURE_SIZE, TEXTURE_SIZE, 1))], axis=-1)
    image = bpy.data.images.new("T_StarterWeapons", TEXTURE_SIZE, TEXTURE_SIZE, alpha=False)
    path = directory / "T_StarterWeapons.png"

    image.pixels.foreach_set(rgba.astype(numpy.float32).ravel())
    image.filepath_raw = str(path)
    image.file_format = "PNG"
    image.save()

    return path


def band_uv(name: str) -> tuple:
    index = list(TEXTURE_BANDS).index(name)
    count = len(TEXTURE_BANDS)

    return ("band", index / count + BAND_MARGIN, (index + 1) / count - BAND_MARGIN, METERS_BY_BAND[name])


# ---------- formas ----------

def loft(b: town.Builder, rings: list, material: str, tint: str, uv: tuple = None, smooth: bool = False):
    """Malha por anéis de pontos (todos com o mesmo número de pontos, ou um ponto só numa ponta); os
    anéis das pontas com três pontos ou mais ganham tampa."""
    mesh = bmesh.new()
    vertices = [[mesh.verts.new(point) for point in points] for points in rings]
    sides = max(len(points) for points in vertices)

    for (lower, upper), index in itertools.product(zip(vertices, vertices[1:]), range(sides)):
        corners = [lower[index % len(lower)], lower[(index + 1) % len(lower)], upper[(index + 1) % len(upper)], upper[index % len(upper)]]
        unique = list(dict.fromkeys(corners))

        if len(unique) >= 3:
            mesh.faces.new(unique)

    for end in (vertices[0], vertices[-1]):
        if len(end) >= 3:
            mesh.faces.new(end)

    piece = b._link(mesh, material, town.srgb(tint), uv, Matrix.Identity(4))

    if smooth:
        SMOOTH_PIECES.append(piece)

    return piece


def round_rings(stations: list, sides: int, generator: random.Random = None, jitter: float = 0.0) -> list:
    """Anéis redondos (z, raio, desvio x, desvio y); com jitter cada ponto varia o raio (madeira lavrada à mão)."""
    angles = [2.0 * math.pi * (index + 0.5) / sides for index in range(sides)]

    def point(z: float, radius: float, x: float, y: float, angle: float) -> tuple:
        reach = radius * (1.0 + (generator.uniform(-jitter, jitter) if generator else 0.0))

        return (x + reach * math.cos(angle), y + reach * math.sin(angle), z)

    return [[point(z, radius, x, y, angle) for angle in angles] if radius > 0.0 else [(x, y, z)] for z, radius, x, y in stations]


def blade(b: town.Builder, stations: list) -> None:
    """Lâmina por estações (z, meia-largura esquerda, meia-largura direita, espessura, quilha): o miolo e
    os dois fios em peças separadas, o fio mais claro que o lado. Quilha < 1 cava um sulco no meio
    (espada); > 1 levanta uma nervura (ponta de lança). Largura zero é a ponta."""
    core, right, left = [], [], []

    for z, half_left, half_right, thickness, keel in stations:
        if half_left <= 0.0:
            core.append([(0.0, 0.0, z)])
            right.append([(0.0, 0.0, z)])
            left.append([(0.0, 0.0, z)])
            continue

        right_shoulder, left_shoulder = SWORD_SHOULDER * half_right, -SWORD_SHOULDER * half_left
        core.append([(right_shoulder, -thickness, z), (0.0, -thickness * keel, z), (left_shoulder, -thickness, z), (left_shoulder, thickness, z), (0.0, thickness * keel, z), (right_shoulder, thickness, z)])
        right.append([(right_shoulder, -thickness, z), (half_right, 0.0, z), (right_shoulder, thickness, z)])
        left.append([(left_shoulder, thickness, z), (-half_left, 0.0, z), (left_shoulder, -thickness, z)])

    loft(b, core, "metal", IRON_FLAT)
    loft(b, right, "metal", IRON_EDGE)
    loft(b, left, "metal", IRON_EDGE)


def bar(b: town.Builder, profile: list, tint: str) -> None:
    """Barra ao longo de X (guarda): perfil (x, z do meio, meia-altura, meia-espessura), seção de oito lados."""
    corners = [(0.45, 1.0), (1.0, 0.45), (1.0, -0.45), (0.45, -1.0), (-0.45, -1.0), (-1.0, -0.45), (-1.0, 0.45), (-0.45, 1.0)]
    rings = [[(x, depth * across, middle + height * up) for across, up in corners] for x, middle, height, depth in profile]

    loft(b, rings, "metal", tint)


def wheel_frame(center: tuple, facing: str) -> Matrix:
    """Base onde o eixo Z local do lathe aponta para +Y ou -Y (pomo de roda, bossa)."""
    angle = -math.pi / 2.0 if facing == "+Y" else math.pi / 2.0

    return Matrix.Translation(center) @ Matrix.Rotation(angle, 4, "X")


# ---------- espada curta gasta ----------

GRIP_HALF = 0.06
GUARD_TOP = GRIP_HALF + 0.024
SWORD_BLADE = 0.64
# A hand-and-a-half hilt: the wood runs below the sword hand far enough for the whole second hand, which the
# two-handed clips put OFF_HAND_Z under the first (sword_rig.HILT_SPACING). With 6 cm below the hand the second
# one closed on the pommel and hung under the sword (owner, 2026-12-12).
OFF_HAND_Z = -0.09
GRIP_BOTTOM = OFF_HAND_Z - 0.045
POMMEL_Z = GRIP_BOTTOM - 0.03


def short_sword(b: town.Builder) -> dict:
    blade_stations = [  # fração da lâmina, meia-largura esq., dir., espessura, quilha; dois dentes no fio
        (0.0, 0.032, 0.032, 0.005, 0.55), (0.16, 0.031, 0.031, 0.005, 0.55), (0.29, 0.0305, 0.0305, 0.005, 0.55),
        (0.315, 0.0305, 0.0255, 0.005, 0.55), (0.34, 0.03, 0.03, 0.005, 0.55), (0.52, 0.0285, 0.0285, 0.0048, 0.6),
        (0.575, 0.0235, 0.028, 0.0047, 0.6), (0.6, 0.0278, 0.0278, 0.0047, 0.62), (0.76, 0.025, 0.025, 0.0045, 0.75),
        (0.88, 0.018, 0.018, 0.004, 0.95), (0.95, 0.01, 0.01, 0.0035, 1.0), (1.0, 0.0, 0.0, 0.0, 1.0),
    ]
    guard = [  # x, z do meio, meia-altura, meia-espessura; a ponta da direita torta para baixo
        (-0.108, GRIP_HALF + 0.011, 0.0125, 0.0085), (-0.1, GRIP_HALF + 0.0112, 0.0118, 0.0082), (-0.075, GRIP_HALF + 0.0118, 0.0098, 0.008),
        (-0.03, GRIP_HALF + 0.012, 0.0095, 0.0105), (0.0, GRIP_HALF + 0.012, 0.012, 0.013), (0.03, GRIP_HALF + 0.012, 0.0095, 0.0105),
        (0.075, GRIP_HALF + 0.0105, 0.0098, 0.008), (0.1, GRIP_HALF + 0.0085, 0.0118, 0.0082), (0.108, GRIP_HALF + 0.007, 0.0125, 0.0085),
    ]
    pommel = [(0.0, -0.018), (0.012, -0.018), (0.016, -0.0135), (0.025, -0.0135), (0.034, -0.008), (0.036, 0.0), (0.034, 0.008), (0.025, 0.0135), (0.016, 0.0135), (0.012, 0.018), (0.0, 0.018)]
    collar = [(0.033 * math.cos(angle), 0.0055 * math.sin(angle)) for angle in (2.0 * math.pi * index / 10.0 for index in range(10))]  # couro na base da lâmina
    grip = [(0.0, GRIP_BOTTOM), (0.0165, GRIP_BOTTOM)] + [
        (radius, z) for middle in (-0.12, -0.09, -0.06, -0.03, 0.0, 0.03) for radius, z in ((0.0165, middle - 0.004), (0.0188, middle), (0.0165, middle + 0.004))
    ] + [(0.0165, GRIP_HALF), (0.0, GRIP_HALF)]

    blade(b, [(GUARD_TOP + fraction * SWORD_BLADE, *rest) for fraction, *rest in blade_stations])
    bar(b, guard, IRON_DARK)
    SMOOTH_PIECES.append(lathe(b, pommel, 18, "metal", IRON_DARK, wheel_frame((0.0, 0.0, POMMEL_Z), "+Y")))
    SMOOTH_PIECES.append(lathe(b, grip, 12, "madeira", NO_TINT, Matrix.Identity(4), uv=band_uv("couro")))
    SMOOTH_PIECES.append(lathe(b, [(0.0045, POMMEL_Z - 0.044), (0.0075, POMMEL_Z - 0.04), (0.0075, POMMEL_Z - 0.034)], 8, "metal", IRON_RIVET, Matrix.Identity(4)))
    loft(b, [[(x * 1.15, y * 1.6, GUARD_TOP - 0.002) for x, y in collar] , [(x * 0.95, y * 1.25, GUARD_TOP + 0.02) for x, y in collar], [(x * 0.75, y * 1.1, GUARD_TOP + 0.03) for x, y in collar]], "madeira", NO_TINT, band_uv("couro"), smooth=True)

    return {"grip_main": (0.0, 0.0, 0.0), "grip_off": (0.0, 0.0, OFF_HAND_Z), "blade_base": (0.0, 0.0, GUARD_TOP), "blade_tip": (0.0, 0.0, GUARD_TOP + SWORD_BLADE)}


# ---------- broquel de madeira ----------

BUCKLER_RADIUS = 0.17
# a alça (grip_main, na origem) fica longe da tábua o bastante para o punho e o bracelete de quem fecha a mão nela:
# a 2,6 cm, o pulso atravessava a tábua ao lado da bossa
BOARD_BACK = -0.071
BOARD_FRONT = -0.085
PLANK_SEAMS = (-0.088, -0.004, 0.083)
PLANK_GAP = 0.0015


def plank_outline(left: float, right: float) -> list:
    """Contorno (x, z) da tábua entre left e right, cortada pelo círculo do broquel."""
    xs = [left + (right - left) * step / 4.0 for step in range(5)]
    top = [(x, math.sqrt(max(BUCKLER_RADIUS ** 2 - x ** 2, 0.0))) for x in xs]

    return top + [(x, -z) for x, z in reversed(top)]


def buckler(b: town.Builder) -> dict:
    edges = (-BUCKLER_RADIUS, *PLANK_SEAMS, BUCKLER_RADIUS)
    boss = [(0.063, 0.0), (0.063, 0.004), (0.049, 0.006), (0.047, 0.018), (0.039, 0.031), (0.024, 0.04), (0.0, 0.043)]
    boss_frame = wheel_frame((0.0, BOARD_FRONT, 0.0), "-Y")

    for left, right in zip(edges, edges[1:]):
        outline = plank_outline(left + PLANK_GAP, right - PLANK_GAP)
        loft(b, [[(x, depth, z) for x, z in outline] for depth in (BOARD_FRONT, BOARD_BACK)], "madeira", NO_TINT, band_uv("tabua"))

    backing = [(0.985 * BUCKLER_RADIUS * math.cos(angle), 0.985 * BUCKLER_RADIUS * math.sin(angle)) for angle in (2.0 * math.pi * index / 24 for index in range(24))]
    loft(b, [[(x, depth, z) for x, z in backing] for depth in (BOARD_FRONT + 0.004, BOARD_BACK - 0.002)], "paint", PITCH)

    for z in (-0.095, 0.095):
        half = math.sqrt(BUCKLER_RADIUS ** 2 - z ** 2) - 0.02
        b.box((-half, BOARD_BACK, z - 0.02), (half, BOARD_BACK + 0.012, z + 0.02), "madeira", town.WHITE, uv=band_uv("tabua"))

    b.box((-0.065, -0.012, -0.016), (0.065, 0.012, 0.016), "madeira", town.WHITE, uv=band_uv("couro"))

    for x in (-0.07, 0.07):
        b.box((x - 0.012, -0.014, -0.018), (x + 0.012, BOARD_BACK, 0.018), "madeira", town.WHITE, uv=band_uv("tabua"))

    SMOOTH_PIECES.append(ring(b, (0.0, (BOARD_FRONT + BOARD_BACK) / 2.0, 0.0), BUCKLER_RADIUS, 0.0085, "metal", IRON_DARK, Matrix.Identity(4), sides=40, tube_sides=6, axis="Y"))
    SMOOTH_PIECES.append(lathe(b, boss, 20, "metal", IRON_DARK, boss_frame))

    for index in range(10):
        angle = 2.0 * math.pi * (index + 0.3) / 10.0
        gem(b, Matrix.Identity(4), (0.148 * math.cos(angle), BOARD_FRONT - 0.001, 0.148 * math.sin(angle)), 0.0065, "metal", IRON_RIVET)

    for index in range(4):
        angle = 2.0 * math.pi * (index + 0.5) / 4.0
        gem(b, Matrix.Identity(4), (0.056 * math.cos(angle), BOARD_FRONT - 0.005, 0.056 * math.sin(angle)), 0.006, "metal", IRON_RIVET)

    return {
        "grip_main": (0.0, 0.0, 0.0),
        "face_center": (0.0, BOARD_FRONT - 0.043, 0.0),
        "board_back": (0.0, BOARD_BACK, 0.0),
    }


# ---------- lança de madeira ----------

SPEAR_MAIN = 0.8  # onde a mão de trás segura, medido do pé da haste
SPEAR_OFF = 0.32
SOCKET_TOP = 1.81
SPEAR_HEAD = 0.27


def spear(b: town.Builder) -> dict:
    generator = random.Random(11)
    shaft = [(0.0, 0.012, 0.0, 0.0), (0.012, 0.0185, 0.0, 0.0)] + [
        (s, 0.0195 - 0.0035 * s / 1.66, generator.uniform(-0.0015, 0.0015), generator.uniform(-0.0015, 0.0015))
        for s in (0.15, 0.3, 0.45, 0.6, 0.75, 0.9, 1.05, 1.2, 1.35, 1.5, 1.68)
    ]
    socket = [(0.0215, 1.645), (0.0232, 1.665), (0.0205, 1.68), (0.0185, 1.74), (0.0135, 1.79), (0.0158, 1.797), (0.0158, 1.805), (0.0115, SOCKET_TOP)]
    head = [  # fração da ponta, meia-largura esq., dir., espessura, quilha: folha com nervura
        (0.0, 0.011, 0.011, 0.0042, 1.6), (0.06, 0.017, 0.017, 0.0041, 1.7), (0.12, 0.024, 0.024, 0.004, 1.8),
        (0.22, 0.03, 0.0298, 0.0039, 1.85), (0.34, 0.034, 0.0335, 0.0038, 1.9), (0.45, 0.0335, 0.0332, 0.0037, 1.9),
        (0.55, 0.0305, 0.031, 0.0036, 1.9), (0.67, 0.0245, 0.025, 0.0034, 1.85), (0.78, 0.017, 0.0175, 0.0032, 1.8),
        (0.87, 0.011, 0.0112, 0.0029, 1.7), (0.93, 0.0065, 0.0065, 0.0025, 1.5), (1.0, 0.0, 0.0, 0.0, 1.0),
    ]
    wrap = [(s, 0.0202 - 0.0035 * s / 1.66, 0.0, 0.0) for s in (SPEAR_MAIN - 0.1, SPEAR_MAIN + 0.1)]
    cord = [(s, 0.0198 + (0.0018 if index % 2 else 0.0), 0.0, 0.0) for index, s in enumerate(numpy.linspace(1.6, 1.65, 9))]  # cordão em voltas

    loft(b, round_rings(shaft, 12), "madeira", NO_TINT, band_uv("freixo"), smooth=True)
    loft(b, round_rings(wrap, 12), "madeira", NO_TINT, band_uv("couro"), smooth=True)
    loft(b, round_rings(cord, 12), "madeira", NO_TINT, band_uv("couro"), smooth=True)
    SMOOTH_PIECES.append(lathe(b, socket, 12, "metal", IRON_DARK, Matrix.Identity(4)))
    blade(b, [(SOCKET_TOP + fraction * SPEAR_HEAD, *rest) for fraction, *rest in head])

    for side in (-1.0, 1.0):
        gem(b, Matrix.Identity(4), (0.0, side * 0.021, 1.705), 0.005, "metal", IRON_RIVET)

    with_origin(-SPEAR_MAIN)

    return {"grip_main": (0.0, 0.0, 0.0), "grip_off": (0.0, 0.0, SPEAR_OFF - SPEAR_MAIN), "blade_base": (0.0, 0.0, SOCKET_TOP - SPEAR_MAIN), "blade_tip": (0.0, 0.0, SOCKET_TOP + SPEAR_HEAD - SPEAR_MAIN)}


# ---------- clava de madeira com cinta de ferro ----------

def knot(b: town.Builder, center: tuple, radius: float) -> None:
    """Nó da madeira: octaedro esticado ao longo da clava, com o veio do carvalho."""
    x, y, z = center
    points = [(x + radius, y, z), (x - radius, y, z), (x, y + radius, z), (x, y - radius, z), (x, y, z + radius * 1.5), (x, y, z - radius * 1.5)]

    hull(b, points, "madeira", town.WHITE, uv=band_uv("carvalho"))


# Duas mãos: a segunda mão (grip_off) fica HILT_SPACING abaixo da primeira, onde os clipes melee/*_2H põem a palma
# esquerda (tools_src/sword_rig.py), perto do pomo. O cabo cresce para baixo da mão o mesmo tanto que a mão subiu, então
# da mão à cabeça nada muda (mesmo alcance). Pomo a 8,5 cm da mão de baixo: número do Claude, dono não escolheu.
HILT_SPACING = 0.0875
CLUB_OFF = 0.085
CLUB_MAIN = CLUB_OFF + HILT_SPACING
CLUB_HANDLE_EXTRA = CLUB_MAIN - 0.12  # a mão ficava a 12 cm do pomo
CLUB_HEAD = 0.24 + CLUB_HANDLE_EXTRA  # onde o cabo fino vira a cabeça
CLUB_STRIKE = 0.42 + CLUB_HANDLE_EXTRA
CLUB_LENGTH = 0.725 + CLUB_HANDLE_EXTRA
BAND_BOTTOM = 0.47 + CLUB_HANDLE_EXTRA
BAND_TOP = 0.515 + CLUB_HANDLE_EXTRA


def club_radius(s: float) -> float:
    """Raio do corpo da clava ao longo do comprimento: pomo, cabo fino e a cabeça que engrossa."""
    head = [(0.24, 0.019), (0.32, 0.026), (0.42, 0.036), (0.52, 0.045), (0.6, 0.051), (0.66, 0.05), (0.69, 0.045), (0.708, 0.036), (0.72, 0.02), (0.725, 0.0)]
    profile = [(0.0, 0.012), (0.012, 0.024), (0.03, 0.023), (0.05, 0.0175)] + [(s + CLUB_HANDLE_EXTRA, radius) for s, radius in head]

    return float(numpy.interp(s, [s_ for s_, _ in profile], [radius for _, radius in profile]))


def club(b: town.Builder) -> dict:
    generator = random.Random(23)
    head_s = (0.24, 0.28, 0.32, 0.37, 0.42, 0.47, 0.52, 0.56, 0.6, 0.63, 0.66, 0.69, 0.708, 0.72, 0.725)
    body_s = (0.0, 0.012, 0.03, 0.05) + tuple(s + CLUB_HANDLE_EXTRA for s in head_s)
    body = [(s, club_radius(s), 0.0, 0.0) for s in body_s[:5]] + [
        (s, club_radius(s), generator.uniform(-0.002, 0.002), generator.uniform(-0.002, 0.002)) for s in body_s[5:]
    ]
    rough_head = round_rings(body[5:], 14, generator, 0.06)
    smooth_handle = round_rings(body[:5], 14)
    wrap = [(s, club_radius(s) + 0.0028, 0.0, 0.0) for s in (0.055, (0.055 + CLUB_HEAD - 0.025) / 2.0, CLUB_HEAD - 0.025)]
    band = [(s, club_radius(s) * 1.08 + 0.004, 0.0, 0.0) for s in (BAND_BOTTOM, BAND_TOP)]

    loft(b, smooth_handle + rough_head, "madeira", NO_TINT, band_uv("carvalho"), smooth=True)
    loft(b, round_rings(wrap, 14), "madeira", NO_TINT, band_uv("couro"), smooth=True)
    loft(b, round_rings(band, 16), "metal", IRON_DARK, smooth=True)

    for index in range(4):  # cravos da cinta
        angle = 2.0 * math.pi * (index + 0.125) / 4.0
        radius = club_radius((BAND_BOTTOM + BAND_TOP) / 2.0) * 1.08 + 0.006
        gem(b, Matrix.Identity(4), (radius * math.cos(angle), radius * math.sin(angle), (BAND_BOTTOM + BAND_TOP) / 2.0), 0.0055, "metal", IRON_RIVET)

    for along, angle in ((0.36, 0.4), (0.57, 2.3), (0.63, 4.4), (0.44, 3.6), (0.3, 2.9), (0.6, 0.9), (0.4, 5.5)):  # nós da madeira
        s = along + CLUB_HANDLE_EXTRA
        knot(b, (club_radius(s) * 0.98 * math.cos(angle), club_radius(s) * 0.98 * math.sin(angle), s), 0.011)

    with_origin(-CLUB_MAIN)

    return {"grip_main": (0.0, 0.0, 0.0), "grip_off": (0.0, 0.0, CLUB_OFF - CLUB_MAIN), "blade_base": (0.0, 0.0, CLUB_STRIKE - CLUB_MAIN), "blade_tip": (0.0, 0.0, CLUB_LENGTH - CLUB_MAIN)}


# ---------- saída ----------

def with_origin(shift: float) -> None:
    """Desce todas as peças para a origem cair na mão (grip_main)."""
    for piece in bpy.context.scene.objects:
        if piece.type == "MESH":
            piece.data.transform(Matrix.Translation((0.0, 0.0, shift)))


def export(b: town.Builder, name: str, markers: dict) -> None:
    pieces = [piece for piece in bpy.context.scene.objects if piece.type == "MESH"]

    for piece in SMOOTH_PIECES:
        piece.data.polygons.foreach_set("use_smooth", [True] * len(piece.data.polygons))

    for piece in pieces:
        town.strip_extra_layers(piece)
        town.map_uvs(piece)
        town.paint_vertex_colors(piece)

    town.unify_materials(pieces)
    ordered = town.untinted_first(pieces)

    with bpy.context.temp_override(active_object=ordered[0], selected_editable_objects=ordered):
        bpy.ops.object.join()

    weapon = ordered[0]
    weapon.name = name
    triangulated = bmesh.new()  # o exportador triangula os polígonos de muitos lados (tábuas) cada vez de um jeito
    triangulated.from_mesh(weapon.data)
    bmesh.ops.triangulate(triangulated, faces=triangulated.faces[:], quad_method="BEAUTY", ngon_method="BEAUTY")
    triangulated.to_mesh(weapon.data)
    triangulated.free()

    for marker_name, position in markers.items():
        marker = bpy.data.objects.new(marker_name, None)
        marker.location = position
        bpy.context.scene.collection.objects.link(marker)

    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(OUTPUT_DIR / f"{name}.glb"),
        export_format="GLB",
        export_yup=True,
        export_vertex_color="ACTIVE",
        export_active_vertex_color_when_no_material=True,
        use_visible=True,
    )
    triangles = sum(len(polygon.vertices) - 2 for polygon in weapon.data.polygons)
    print(f"BUILT {name}: {triangles} triângulos, medidas {[round(value, 3) for value in weapon.dimensions]}")


WEAPONS = {"espada_curta": short_sword, "broquel": buckler, "lanca": spear, "clava": club}


def requested(weapons: dict) -> dict:
    """As armas pedidas depois de `--` (todas sem nome)."""
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

    return {name: build for name, build in weapons.items() if not names or name in names}


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="armas_") as texture_dir:
        for weapon_name, build in requested(WEAPONS).items():
            builder = town.Builder(weapon_name)
            builder.materials["madeira"] = town.textured_material("M_WeaponWood", painted_texture(Path(texture_dir)), roughness=0.85)
            SMOOTH_PIECES.clear()
            export(builder, weapon_name, build(builder))
