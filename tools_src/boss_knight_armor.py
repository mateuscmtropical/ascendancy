"""As placas do cavaleiro renegado (build_boss_knight.py), skinadas no esqueleto do herói; o elmo e a crista estão
em boss_knight_helm.py. As mesmas funções vestem o chefe inteiro e fazem as peças do set que ele deixa
(build_knight_set.py: elmo, peitoral, capa, manoplas e grevas do jogador).

O que faz dele um chefe de longe é a silhueta, como no Cavaleiro do Crisol e no Cavaleiro Banido do Elden Ring:
ombreiras bem mais largas que os ombros e cheias de espinhos em lâmina, elmo fechado com crista, capa rasgada em
ossos soltos (ApparelSway a balança) e uma lâmina quase da altura do herói. As placas são chapas finas curvas com
borda de verdade (plate()), de aço azul quase preto de bordas escuras, rachado por luz azul (VEINS): costelas
tortas no peitoral, rachaduras nas ombreiras e veios em raio nas coxas, canelas e antebraços.

Eixos do Blender: o corpo olha para -Y, a esquerda dele é +X. Medidas em metros no tamanho do herói.
"""

import math
import random

import bmesh
import bpy
from mathutils import Vector

import build_apparel as apparel

PLATE, RIM, MAIL, TABARD, LEATHER = "M_KnightPlate", "M_KnightRim", "M_KnightMail", "M_KnightCloth", "M_KnightLeather"
EYES, VEINS, CREST, PANELS = "M_KnightEyes", "M_KnightVeins", "M_KnightCrest", "M_KnightPanels"
# cor linear, rugosidade, metal (a tabela que build_apparel.py lê)
apparel.CLOTH.update({
    PLATE: ((0.020, 0.028, 0.065), 0.34, 0.85),
    RIM: ((0.035, 0.05, 0.11), 0.3, 0.9),
    MAIL: ((0.012, 0.014, 0.024), 0.6, 0.6),
    TABARD: ((0.006, 0.010, 0.040), 0.9, 0.0),
    LEATHER: ((0.014, 0.014, 0.022), 0.7, 0.0),
    EYES: ((0.05, 0.40, 1.0), 0.4, 0.0),
    VEINS: ((0.05, 0.40, 1.0), 0.4, 0.0),
    CREST: ((0.015, 0.09, 0.55), 0.8, 0.0),
    PANELS: ((0.01, 0.05, 0.14), 0.5, 0.0),
})
# força da emissão no .glb (o Godot importa como emission); o KnightModel ainda a sobe na segunda fase
GLOW = {EYES: 4.0, VEINS: 4.0, CREST: 0.12, PANELS: 0.9}
PANELS_LIGHT = (0.07, 0.42, 1.0)  # a luz das placas inteiras: sobre base escura, para o sol não as levar ao branco
VEIN_RISE = 0.003  # quanto a rachadura acesa sai da chapa
VEIN_WIDTH = 0.004
PLATE_THICKNESS = 0.012
CREASE = math.radians(38.0)
TRINKET_SIZE = 0.075
CUIRASS_SIDES = 22


# ---------- sheets ----------

def plate(armature, name: str, rows: list, weights, cloth: str, closed: bool = True, thickness: float = PLATE_THICKNESS):
    """A sheet through rows of points (each row the same number of them) given a thickness and crisp edges;
    weights(point, row) -> {bone: share}."""
    columns = len(rows[0])
    vertices = [tuple(point) for row in rows for point in row]
    shares = [weights(Vector(point), index) for index, row in enumerate(rows) for point in row]
    obj = apparel.add_weighted_mesh(armature, name, vertices, apparel.grid_faces(len(rows), columns, closed), shares, cloth, not thickness)

    with bpy.context.temp_override(object=obj, active_object=obj, selected_editable_objects=[obj]):
        if thickness:
            solid = obj.modifiers.new("Solidify", "SOLIDIFY")
            solid.thickness = thickness
            solid.offset = 0.0
            solid.use_quality_normals = True
            apply_first("Solidify")

        # a crina é o único pano roliço: com as arestas partidas ela lia em blocos
        if cloth != CREST:
            edge = obj.modifiers.new("Edge", "EDGE_SPLIT")
            edge.split_angle = CREASE
            apply_first("Edge")

    return obj


def apply_first(name: str) -> None:
    """Applies the modifier of the object in the context, ahead of its armature."""
    bpy.ops.object.modifier_move_to_index(modifier=name, index=0)
    bpy.ops.object.modifier_apply(modifier=name)


def hoop(center: Vector, half_x: float, half_y: float, height: float, count: int = 20, start: float = 0.0, span: float = 2.0 * math.pi, closed: bool = True) -> list:
    """Points of an ellipse at a height; angle 0 looks to the front (-Y), turning to the body's left (+X)."""
    steps = count if closed else count - 1
    angles = [start + span * index / steps for index in range(count)]

    return [Vector((center.x + half_x * math.sin(angle), center.y - half_y * math.cos(angle), height)) for angle in angles]


def only(*bones: str):
    """Weights shared evenly by the bones, the same on the whole sheet."""
    return lambda point, row: {bone: 1.0 / len(bones) for bone in bones}


def facing(axis: Vector):
    return axis.normalized().to_track_quat("Z", "Y").to_matrix()


def cup_ring(at: Vector, turn, size: float, depth: float, angle: float, sides: int, squash: float = 1.0) -> list:
    """O anel de uma cúpula a `angle` do topo; squash < 1 achata o anel de lado (lâmina, não cone)."""
    around = [2.0 * math.pi * side / sides for side in range(sides)]
    width = size * math.sin(angle)

    return [at + turn @ Vector((width * squash * math.cos(spot), width * math.sin(spot), depth * math.cos(angle))) for spot in around]


def dome(armature, name: str, at: Vector, axis: Vector, size: float, depth: float, weights, cloth: str, reach: float = 1.35, sides: int = 16, thickness: float = PLATE_THICKNESS):
    """A shallow cup over `axis` (the plates of shoulder, elbow and knee)."""
    turn = facing(axis)
    rings = [cup_ring(at, turn, size, depth, 0.02 + reach * step / 5.0, sides) for step in range(6)]

    return plate(armature, name, rings, weights, cloth, True, thickness)


def spike(armature, name: str, at: Vector, axis: Vector, radius: float, length: float, weights, cloth: str, bend: Vector = Vector(), rows: int = 2, squash: float = 1.0, sides: int = 8):
    """Um cone, ou um chifre quando curvo: cada linha anda mais por bend. Com squash < 1 vira lâmina chata, com o lado
    largo para a frente quando o eixo atravessa o corpo (os espinhos das ombreiras)."""
    turn = facing(axis)
    rings = []

    for step in range(rows + 1):
        share = step / rows
        middle = at + axis.normalized() * length * share + bend * share * share
        rings.append(cup_ring(middle, turn, max(radius * (1.0 - share) ** 0.8, 0.0015), 0.0, math.pi / 2.0, sides, squash))

    return plate(armature, name, rings, weights, cloth, True, 0.0)


def light_up() -> None:
    """Põe a emissão de GLOW nos materiais acesos, antes de exportar."""
    for material in filter(None, map(bpy.data.materials.get, GLOW)):
        shader = next(node for node in material.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
        shader.inputs["Emission Color"].default_value = (*PANELS_LIGHT, 1.0) if material.name == PANELS else shader.inputs["Base Color"].default_value
        shader.inputs["Emission Strength"].default_value = GLOW[material.name]


def vein(armature, tree, path: list, weights):
    """Uma rachadura de luz sobre a chapa: cada ponto de path é levado à superfície da árvore (BVH das cascas) por um
    raio vindo da frente e sai VEIN_RISE para fora."""
    hits = [tree.ray_cast(point - Vector((0.0, 1.0, 0.0)), Vector((0.0, 1.0, 0.0))) for point in path]
    # a normal da face atingida, virada para quem olha de frente
    spots = [(location + normal * math.copysign(VEIN_RISE, -normal.y), normal * math.copysign(1.0, -normal.y)) for location, normal, *_ in hits if location is not None]

    return strip(armature, "veio", spots, weights)


def crack(armature, at: Vector, axis: Vector, size: float, depth: float, weights, spin: float, seed: int):
    """Uma rachadura de luz descendo uma cúpula das mesmas medidas (dome), do alto até a borda, desviando como raio."""
    generator = random.Random(seed)
    turn = facing(axis)
    spots = []

    for step in range(8):
        angle = 0.12 + 1.2 * step / 7
        around = spin + generator.uniform(-0.18, 0.18)
        local = Vector((size * math.sin(angle) * math.cos(around), size * math.sin(angle) * math.sin(around), depth * math.cos(angle)))
        normal = (turn @ Vector((local.x / size ** 2, local.y / size ** 2, local.z / depth ** 2))).normalized()
        spots.append((at + turn @ local + normal * (PLATE_THICKNESS / 2.0 + VEIN_RISE), normal))

    return strip(armature, "racha", spots, weights)


def scales(armature, tree, start: Vector, end: Vector, shares: tuple, weights) -> list:
    """Escamas acesas em V no lado de fora de um braço (o de cima, com ele aberto): levadas à superfície da árvore."""
    axis = (end - start).normalized()
    out = (Vector((0.0, 0.0, 1.0)) - axis * axis.z).normalized()
    side = axis.cross(out)
    made = []

    for share in shares:
        rows = [[], []]

        for column, edge in ((column, edge) for column in range(-3, 4) for edge in (0, 1)):
            turn = column * 0.30
            way = out * math.cos(turn) + side * math.sin(turn)
            half = 0.013 * (1.0 - (column / 3.0) ** 2) + 0.002
            base = start.lerp(end, share) + axis * ((edge * 2 - 1) * half - 0.006 * abs(column))
            hit = tree.ray_cast(base + way * 0.25, -way)[0] or base + way * 0.065
            rows[edge].append(hit + way * 0.006)

        made.append(plate(armature, "escama", rows, weights, PANELS, False, 0.0))

    return made


def strip(armature, name: str, spots: list, weights):
    """Faixa fina acesa por pontos (ponto, normal) sobre uma chapa."""
    rows = [[], []]

    for index, (spot, normal) in enumerate(spots):
        along = spots[min(index + 1, len(spots) - 1)][0] - spots[max(index - 1, 0)][0]
        side = along.cross(normal).normalized() * VEIN_WIDTH / 2.0
        rows[0].append(spot - side)
        rows[1].append(spot + side)

    return plate(armature, name, rows, weights, VEINS, False, 0.0)


def zigzag(start: Vector, end: Vector, steps: int, reach: float, seed: int) -> list:
    """Pontos de start a end que desviam de lado (em X) como um raio."""
    generator = random.Random(seed)

    return [start.lerp(end, step / steps) + Vector((generator.uniform(-reach, reach) if 0 < step < steps else 0.0, 0.0, 0.0)) for step in range(steps + 1)]


# ---------- shoulders ----------

def shoulders(armature) -> list:
    """Três cúpulas em camadas de cada lado, mais largas que o braço, e na de cima os espinhos longos: a silhueta da
    figura está aqui."""
    return [piece for side in ("l", "r") for piece in shoulder(armature, side)]


def shoulder(armature, side: str) -> list:
    joint = apparel.bone_head(armature, f"upperarm_{side}")
    elbow = apparel.bone_head(armature, f"lowerarm_{side}")
    sign = math.copysign(1.0, joint.x)
    along = (elbow - joint).normalized()
    out = Vector((sign, 0.0, 0.0))
    swung = only(f"upperarm_{side}")

    def held(_point, _row) -> dict:
        """A cúpula de cima vai mais com a clavícula: com o braço erguido na guarda, os espinhos seguem em pé."""
        return {f"clavicle_{side}": 0.7, f"upperarm_{side}": 0.3}

    top = joint + Vector((sign * 0.012, 0.0, 0.055))
    up = (Vector((0.0, 0.0, 1.0)) + out * 0.55).normalized()
    second, third = joint + along * 0.085 + out * 0.01, joint + along * 0.15 + out * 0.008
    # à direita um espinho grande, à esquerda dois, longos e limpos
    spikes = {"r": ((0.62, 0.0, 0.36),), "l": ((0.45, -0.12, 0.33), (1.15, 0.18, 0.30))}[side]
    aims = [(Vector((sign * lean, tilt, 1.0)).normalized(), length) for lean, tilt, length in spikes]

    return [
        dome(armature, "ombro_a", top, up, 0.165, 0.10, held, PLATE, sides=10),
        dome(armature, "ombro_b", second, up.lerp(out, 0.45), 0.125, 0.075, swung, PLATE, sides=10),
        dome(armature, "ombro_c", third, up.lerp(out, 0.7), 0.10, 0.06, swung, PLATE, sides=10),
        *(crack(armature, top, up, 0.165, 0.10, held, spin, seed) for spin, seed in ((-0.9 * sign, 1), (2.6, 2))),
        crack(armature, second, up.lerp(out, 0.45), 0.125, 0.075, swung, -1.2 * sign, 3),
        *(spike(armature, "ombro_ponta", top + aim * 0.085, aim, 0.03, length, held, RIM, rows=3, squash=0.7, sides=6) for aim, length in aims),
    ]


# ---------- trunk ----------

def drop_trinkets(obj) -> None:
    """Deletes the loose bits of the hero's clothes smaller than TRINKET_SIZE (buckles, studs): grown into plates they
    floated on the breastplate."""
    mesh = bmesh.new()
    mesh.from_mesh(obj.data)
    # the GLB splits vertices along every seam: welded, an island is one piece of cloth again
    bmesh.ops.remove_doubles(mesh, verts=mesh.verts, dist=0.0001)
    seen, loose = set(), []

    for start in mesh.verts:
        if start in seen:
            continue

        island, frontier = [], [start]
        seen.add(start)

        while frontier:
            vertex = frontier.pop()
            island.append(vertex)
            fresh = {edge.other_vert(vertex) for edge in vertex.link_edges} - seen
            seen |= fresh
            frontier += fresh

        points = [obj.matrix_world @ vertex.co for vertex in island]
        size = max(max(point[axis] for point in points) - min(point[axis] for point in points) for axis in range(3))

        if size < TRINKET_SIZE:
            loose += island

    print(f"BUILT trinkets dropped: {len(loose)} of {len(mesh.verts)} vertices of {obj.name}")
    bmesh.ops.delete(mesh, geom=loose, context="VERTS")
    mesh.to_mesh(obj.data)
    mesh.free()


def keeled(center: Vector, half_x: float, half_y: float, height: float, keel: float) -> list:
    """A hoop of the cuirass: squarer than an ellipse at the sides, the front drawn out to a keel."""
    points = []

    for point in hoop(center, 1.0, 1.0, height, CUIRASS_SIDES):
        x, y = point.x - center.x, point.y - center.y
        front = max(0.0, -y) ** 5
        points.append(Vector((center.x + half_x * math.copysign(abs(x) ** 0.85, x), center.y + half_y * math.copysign(abs(y) ** 0.85, y) - keel * front, height)))

    return points


def cuirass(armature, body, low: float, high: float) -> list:
    """Duas placas, como num arnês gótico: uma casca lisa em volta do peito, cheia no busto e fechada na cintura, e a
    placa da barriga por cima, subindo em ponta até o esterno com a borda acesa; costelas de luz em V nas duas. Feita
    da camisa do herói, a placa guardava cada dobra e fivela dela (visto em 20/12/2026)."""
    joint = abs(apparel.bone_head(armature, "upperarm_l").x)
    rings, rows = [], 7

    for step in range(rows):
        share = step / (rows - 1)
        height = low + (high - low) * share
        center, half_x, half_y = apparel.body_ring([body], height, 0.035)
        center = Vector((0.0, center.y, height))
        full = math.sin(math.pi * min(share * 0.85 + 0.12, 1.0))
        rings.append((center, min(half_x, joint - 0.012) + 0.014 + 0.008 * full, half_y + 0.016 + 0.012 * full, 0.012 + 0.018 * full))

    def around(share: float, grow: float) -> list:
        spot = min(share * (rows - 1), rows - 1.001)
        one, two, blend = rings[int(spot)], rings[int(spot) + 1], spot % 1.0
        center, half_x, half_y, keel = (one[part] + (two[part] - one[part]) * blend for part in range(4))

        return keeled(center, half_x + grow, half_y + grow, center.z, keel)

    def hold(_point, row: int, count: int = 9) -> dict:
        share = row / (count - 1)

        return {"spine_01": max(0.0, 1.0 - 2.0 * share), "spine_02": 1.0 - abs(1.0 - 2.0 * share), "spine_03": max(0.0, 2.0 * share - 1.0)}

    def belly(share: float, grow: float, lift: float = 0.0) -> list:
        """Round the body at `share` of the way up to an edge that peaks in front."""
        peaks = [0.20 + 0.36 * max(0.0, math.cos(2.0 * math.pi * side / CUIRASS_SIDES)) ** 3 for side in range(CUIRASS_SIDES)]

        return [around(peak * share + lift, grow)[side] for side, peak in enumerate(peaks)]

    def rib(share: float, grow: float, reach: int, slope: float, seed: int) -> list:
        """Uma costela de luz em V, fina e torta como uma rachadura: do esterno, na altura share, desce para os lados
        até `reach` colunas."""
        generator = random.Random(seed)
        bends = {column: generator.uniform(-0.02, 0.02) for column in range(-reach, reach + 1)}

        return [[around(share - slope * abs(column) / reach + bends[column] + lift, grow)[column % CUIRASS_SIDES] for column in bends] for lift in (0.0, 0.011)]

    def leaf(share: float, reach: int, slope: float, height: float, rise: float = 0.0) -> list:
        """Uma folha acesa em V: grossa no meio, subindo e afinando para os lados, rente à placa de baixo dela."""
        rows = []

        for edge in (-0.5, 0.5):
            spots = [(column, share + slope * abs(column) / reach + edge * (height * (1.0 - (column / reach) ** 2) + 0.006)) for column in range(-reach, reach + 1)]
            peaks = [0.20 + 0.36 * max(0.0, math.cos(2.0 * math.pi * column / CUIRASS_SIDES)) ** 3 for column, _spot in spots]
            rows.append([around(spot, (0.022 if spot < peak + 0.02 else 0.010) + rise)[column % CUIRASS_SIDES] for (column, spot), peak in zip(spots, peaks)])

        return rows

    low_hold, chest_hold = only("spine_01", "spine_02"), only("spine_02", "spine_03")

    return [
        plate(armature, "couraca", [around(step / 8.0, 0.0) for step in range(9)], hold, PLATE),
        plate(armature, "ventre", [belly(step / 3.0, 0.012) for step in range(4)], low_hold, PLATE),
        plate(armature, "ventre_aro", [belly(1.0, 0.017, lift) for lift in (-0.012, 0.012)], low_hold, RIM),
        *(plate(armature, "costela", rib(share, 0.009, 4, 0.22, seed), chest_hold, VEINS, False, 0.0) for seed, share in enumerate((0.60, 0.68))),
        *(plate(armature, "folha", leaf(share, reach, 0.13, 0.082), low_hold, PANELS, False, 0.0) for share, reach in ((0.11, 2), (0.21, 3), (0.31, 3), (0.41, 4))),
        # o veio escuro no meio de cada folha
        *(plate(armature, "folha_veio", leaf(share, reach, slope, 0.006, 0.002), hold_by, PLATE, False, 0.0) for share, reach, slope, hold_by in ((0.11, 2, 0.13, low_hold), (0.21, 3, 0.13, low_hold), (0.31, 3, 0.13, low_hold), (0.41, 4, 0.13, low_hold), (0.74, 2, 0.05, chest_hold), (0.82, 2, 0.05, chest_hold))),
        *(plate(armature, "folha", leaf(share, 2, 0.05, 0.06), chest_hold, PANELS, False, 0.0) for share in (0.74, 0.82)),
    ]


def trunk(armature, body, legs) -> list:
    """Cuirass, gorget, three lames of fauld and a belt."""
    neck = apparel.bone_head(armature, "neck_01")
    waist = apparel.bone_head(armature, "spine_01").z
    pelvis = apparel.bone_head(armature, "pelvis").z
    waist_center, waist_x, waist_y = apparel.body_ring([body], waist + 0.05, 0.04)
    throat = only("spine_03", "neck_01")

    return [
        *cuirass(armature, body, pelvis + 0.15, neck.z - 0.045),
        plate(armature, "gorjal", [hoop(neck, 0.150, 0.150, neck.z - 0.075), hoop(neck, 0.125, 0.128, neck.z - 0.03), hoop(neck, 0.098, 0.102, neck.z + 0.01), hoop(neck, 0.104, 0.11, neck.z + 0.055)], throat, PLATE),
        plate(armature, "gorjal_luz", [hoop(neck, 0.158, 0.158, neck.z - 0.072, 7, -0.08, 0.16, False), hoop(neck, 0.135, 0.139, neck.z - 0.034, 7, -0.6, 1.2, False)], throat, PANELS, False, 0.0),
        plate(armature, "gorjal_barra", [hoop(neck, 0.155, 0.155, neck.z - 0.082), hoop(neck, 0.152, 0.152, neck.z - 0.066)], throat, RIM),
        plate(armature, "cinto", [hoop(waist_center, waist_x + 0.042, waist_y + 0.044, pelvis + 0.175), hoop(waist_center, waist_x + 0.046, waist_y + 0.048, pelvis + 0.135)], only("spine_01"), LEATHER),
        *fauld(armature, legs, (waist_center, waist_x, waist_y), pelvis),
    ]


def fauld(armature, legs, waist: tuple, pelvis: float) -> list:
    """Three lames round the hips, each flaring out over the next."""
    hip_center, hip_x, hip_y = apparel.body_ring([legs], pelvis, 0.05)
    center, half_x, half_y = waist
    pieces = []

    for step in range(3):
        share = min(1.0, 0.5 + step * 0.3)
        low = pelvis + 0.075 - step * 0.052
        grow = 0.035 + step * 0.014
        middle = center.lerp(hip_center, share)
        wide, deep = half_x + (hip_x - half_x) * share + grow, half_y + (hip_y - half_y) * share + grow
        hold = only("pelvis") if step else only("spine_01", "pelvis")
        # as faixas acesas do quadril, dos dois lados do pano
        pieces += [
            plate(armature, "fraldao_luz", [hoop(middle, wide + grown, deep + grown, low + lift, 7, turn, 0.62, False) for grown, lift in ((0.014, 0.044), (0.025, 0.012))], hold, PANELS, False, 0.0)
            for turn in ((0.42, -1.04) if step == 0 else ())
        ]
        pieces.append(plate(armature, "fraldao", [hoop(middle, wide - 0.012, deep - 0.012, low + 0.06), hoop(middle, wide + 0.012, deep + 0.012, low)], hold, PLATE))

    return pieces


def tasset(armature, side: str, hip: Vector, step: int) -> list:
    """One lame of the plate that hangs from the belt over the thigh and follows it."""
    sign = math.copysign(1.0, hip.x)
    high = hip.z + 0.02 - step * 0.10
    reach = 0.135 + 0.012 * step
    middle = Vector((hip.x + sign * 0.012, hip.y, 0.0))
    start = sign * 0.55 - 0.95
    share = 0.55 - 0.3 * step
    rows = [hoop(middle, reach + grow, reach + 0.01 + grow, high - drop, 9, start, 1.9, False) for grow, drop in ((0.0, 0.0), (0.012, 0.06), (0.02, 0.125))]
    edge = [hoop(middle, reach + 0.026, reach + 0.036, high - 0.125 + lift, 9, start, 1.9, False) for lift in (-0.006, 0.012)]

    def hold(_point, _row) -> dict:
        return {"pelvis": share, f"thigh_{side}": 1.0 - share}

    pieces = [plate(armature, "escarcela", rows, hold, PLATE, False), plate(armature, "escarcela_aro", edge, hold, RIM, False, 0.006)]

    # as folhas acesas do quadril, em V como as da barriga, só na lâmina de cima
    for drop in (0.035, 0.075) if step == 0 else ():
        arcs = [hoop(middle, reach + 0.022, reach + 0.032, 0.0, 9, start, 1.9, False)[1:8] for _ in range(2)]
        bend = [(abs(column) / 3.0, 0.012 * (1.0 - (column / 3.0) ** 2) + 0.001) for column in range(-3, 4)]
        lit = [[Vector((spot.x, spot.y, high - drop + 0.018 * rise + side * half)) for spot, (rise, half) in zip(arc, bend)] for side, arc in zip((-1.0, 1.0), arcs)]
        pieces.append(plate(armature, "escarcela_luz", lit, hold, PANELS, False, 0.0))

    return pieces


# ---------- cloth ----------

SHEET_ROWS, SHEET_COLUMNS = 9, 9


def rags(columns: int, depth: float, seed: int) -> list:
    """Mordidas sorteadas, uma por coluna: fundas nas ímpares, rasas nas pares."""
    generator = random.Random(seed)

    return [generator.uniform(0.0, depth) * (1.0 if column % 2 else 0.35) for column in range(columns)]


def torn(obj, rows: int, columns: int, bites) -> None:
    """Puxa a barra de um pano pendurado para cima, `bites[coluna]` metros (farrapos); as linhas de cima sobem menos e
    nunca passam umas das outras."""
    scale = obj.matrix_world.to_scale().z
    vertices = obj.data.vertices
    gap = (vertices[(rows - 2) * columns].co.z - vertices[(rows - 1) * columns].co.z) * scale

    for row, column in ((row, column) for row in range(rows) for column in range(columns)):
        lift = max(0.0, bites[column] - (rows - 1 - row) * gap * 0.8)
        vertices[row * columns + column].co.z += lift / scale


def hanging_sheet(armature, name: str, pelvis: Vector, depth: float, half_width: float, hem: float, seed: int):
    """Cloth from the belt to the hem, `depth` ahead of the hips (negative: in front), following the thighs."""
    top = pelvis.z + 0.02
    points, shares = [], []

    for row, column in ((row, column) for row in range(SHEET_ROWS) for column in range(SHEET_COLUMNS)):
        drop = row / (SHEET_ROWS - 1)
        across = -1.0 + 2.0 * column / (SHEET_COLUMNS - 1)
        bulge = math.copysign(0.05 * drop - 0.03 * across * across, depth)
        swing = 0.75 * drop
        points.append((pelvis.x + across * half_width * (1.0 + 0.25 * drop), pelvis.y + depth + bulge, top + (hem - top) * drop))
        shares.append({"pelvis": 1.0 - swing, "thigh_l": swing * (0.5 + 0.5 * across), "thigh_r": swing * (0.5 - 0.5 * across)})

    sheet = apparel.add_weighted_mesh(armature, name, points, apparel.grid_faces(SHEET_ROWS, SHEET_COLUMNS, False), shares, TABARD, True)
    torn(sheet, SHEET_ROWS, SHEET_COLUMNS, rags(SHEET_COLUMNS, 0.16, seed))

    return sheet
