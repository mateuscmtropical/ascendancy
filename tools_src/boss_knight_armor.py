"""As placas do cavaleiro renegado (build_boss_knight.py), skinadas no esqueleto do herói; o elmo e a crista estão
em boss_knight_helm.py. As mesmas funções vestem o chefe inteiro e fazem as peças do set que ele deixa
(build_knight_set.py: elmo, peitoral, capa, manoplas e grevas do jogador).

O que faz dele um chefe de longe é a silhueta, como no Cavaleiro do Crisol e no Cavaleiro Banido do Elden Ring:
ombreiras bem mais largas que os ombros e cheias de espinhos em lâmina, elmo fechado com crista, capa rasgada em
ossos soltos (ApparelSway a balança) e uma lâmina quase da altura do herói. As placas são chapas finas curvas com
borda de verdade (plate()), de aço azul quase preto, com frestas de luz azul (VEINS) nas bordas, nas costelas do
peitoral e em veios nas coxas, canelas e antebraços.

Eixos do Blender: o corpo olha para -Y, a esquerda dele é +X. Medidas em metros no tamanho do herói.
"""

import math
import random

import bmesh
import bpy
from mathutils import Vector

import build_apparel as apparel

PLATE, RIM, MAIL, TABARD, LEATHER = "M_KnightPlate", "M_KnightRim", "M_KnightMail", "M_KnightCloth", "M_KnightLeather"
EYES, VEINS, CREST = "M_KnightEyes", "M_KnightVeins", "M_KnightCrest"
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
})
# força da emissão no .glb (o Godot importa como emission); o KnightModel ainda a sobe na segunda fase
GLOW = {EYES: 4.0, VEINS: 4.0, CREST: 0.35}
VEIN_RISE = 0.003  # quanto a fresta acesa sai da chapa
PLATE_THICKNESS = 0.012
CREASE = math.radians(38.0)
TRINKET_SIZE = 0.075
CUIRASS_SIDES = 28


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


def rim(armature, at: Vector, axis: Vector, size: float, depth: float, weights, reach: float = 1.35, cloth: str = VEINS):
    """A borda acesa em volta de uma cúpula das mesmas medidas."""
    turn = facing(axis)
    rings = [cup_ring(at, turn, size * grow, depth, reach + lean, 18) for grow, lean in ((1.035, -0.12), (1.045, 0.06))]

    return plate(armature, "aro", rings, weights, cloth)


def spike(armature, name: str, at: Vector, axis: Vector, radius: float, length: float, weights, cloth: str, bend: Vector = Vector(), rows: int = 2, squash: float = 1.0):
    """Um cone, ou um chifre quando curvo: cada linha anda mais por bend. Com squash < 1 vira lâmina chata, com o lado
    largo para a frente quando o eixo atravessa o corpo (os espinhos das ombreiras)."""
    turn = facing(axis)
    rings = []

    for step in range(rows + 1):
        share = step / rows
        middle = at + axis.normalized() * length * share + bend * share * share
        rings.append(cup_ring(middle, turn, max(radius * (1.0 - share) ** 0.8, 0.0015), 0.0, math.pi / 2.0, 8, squash))

    return plate(armature, name, rings, weights, cloth, True, 0.0)


def light_up() -> None:
    """Põe a emissão de GLOW nos materiais acesos, antes de exportar."""
    for material in filter(None, map(bpy.data.materials.get, GLOW)):
        shader = next(node for node in material.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
        shader.inputs["Emission Color"].default_value = shader.inputs["Base Color"].default_value
        shader.inputs["Emission Strength"].default_value = GLOW[material.name]


def vein(armature, name: str, tree, path: list, weights, width: float = 0.008):
    """Uma fresta de luz sobre a chapa: cada ponto de path é levado à superfície da árvore (BVH das cascas) por um
    raio vindo da frente e sai VEIN_RISE para fora; a faixa tem `width` de largura."""
    hits = [tree.ray_cast(point - Vector((0.0, 1.0, 0.0)), Vector((0.0, 1.0, 0.0))) for point in path]
    # a normal da face atingida, virada para quem olha de frente
    spots = [(location + normal * math.copysign(VEIN_RISE, -normal.y), normal * math.copysign(1.0, -normal.y)) for location, normal, *_ in hits if location is not None]
    rows = [[], []]

    for index, (spot, normal) in enumerate(spots):
        along = spots[min(index + 1, len(spots) - 1)][0] - spots[max(index - 1, 0)][0]
        side = along.cross(normal).normalized() * width / 2.0
        rows[0].append(spot - side)
        rows[1].append(spot + side)

    return plate(armature, name, rows, weights, VEINS, False, 0.0)


def zigzag(start: Vector, end: Vector, steps: int, reach: float, seed: int) -> list:
    """Pontos de start a end que desviam de lado (em X) como um raio."""
    generator = random.Random(seed)

    return [start.lerp(end, step / steps) + Vector((generator.uniform(-reach, reach) if 0 < step < steps else 0.0, 0.0, 0.0)) for step in range(steps + 1)]


# ---------- shoulders ----------

def shoulders(armature) -> list:
    """Três cúpulas de cada lado, mais largas que o braço; a de cima com uma guarda em pé ao lado do pescoço e um
    leque de cinco espinhos em lâmina, mais dois na segunda: a silhueta da figura está aqui."""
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
    neck_guard = [
        [top + Vector((sign * (0.025 * lift - 0.055), -0.10 * math.cos(math.pi * step / 8.0), 0.05 + 0.10 * lift * math.sin(math.pi * (step + 0.6) / 9.2))) for step in range(9)]
        for lift in (0.0, 0.5, 1.0)
    ]
    aims = [((up + out * 0.2 + Vector((0.0, tilt, 0.0))).normalized(), length) for tilt, length in ((-0.7, 0.14), (-0.35, 0.22), (0.0, 0.32), (0.35, 0.22), (0.7, 0.14))]
    low_aim = (out + Vector((0.0, 0.0, -0.25))).normalized()

    return [
        dome(armature, "ombro_a", top, up, 0.165, 0.10, held, PLATE), rim(armature, top, up, 0.165, 0.10, held),
        dome(armature, "ombro_b", second, up.lerp(out, 0.45), 0.125, 0.075, swung, PLATE), rim(armature, second, up.lerp(out, 0.45), 0.125, 0.075, swung, cloth=RIM),
        dome(armature, "ombro_c", third, up.lerp(out, 0.7), 0.10, 0.06, swung, PLATE),
        plate(armature, "ombro_gorjal", neck_guard, held, RIM, False),
        *(spike(armature, "ombro_ponta", top + aim * 0.105, aim, 0.03, length, held, RIM, squash=0.4) for aim, length in aims),
        *(spike(armature, "ombro_ponta", second + low_aim * 0.11 + Vector((0.0, tilt, 0.0)), low_aim, 0.016, 0.09, swung, RIM, squash=0.4) for tilt in (-0.035, 0.035)),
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
        rings.append((center, min(half_x, joint - 0.012) + 0.022 + 0.012 * full, half_y + 0.026 + 0.020 * full, 0.014 + 0.022 * full))

    def around(share: float, grow: float) -> list:
        spot = min(share * (rows - 1), rows - 1.001)
        one, two, blend = rings[int(spot)], rings[int(spot) + 1], spot % 1.0
        center, half_x, half_y, keel = (one[part] + (two[part] - one[part]) * blend for part in range(4))

        return keeled(center, half_x + grow, half_y + grow, center.z, keel)

    def hold(_point, row: int, count: int = 13) -> dict:
        share = row / (count - 1)

        return {"spine_01": max(0.0, 1.0 - 2.0 * share), "spine_02": 1.0 - abs(1.0 - 2.0 * share), "spine_03": max(0.0, 2.0 * share - 1.0)}

    def belly(share: float, grow: float, lift: float = 0.0) -> list:
        """Round the body at `share` of the way up to an edge that peaks in front."""
        peaks = [0.20 + 0.36 * max(0.0, math.cos(2.0 * math.pi * side / CUIRASS_SIDES)) ** 3 for side in range(CUIRASS_SIDES)]

        return [around(peak * share + lift, grow)[side] for side, peak in enumerate(peaks)]

    def rib(share: float, grow: float, reach: int, slope: float) -> list:
        """Uma costela acesa em V: do esterno, na altura share, desce para os lados até `reach` colunas."""
        columns = range(-reach, reach + 1)

        return [[around(share - slope * abs(column) / reach + lift, grow)[column % CUIRASS_SIDES] for column in columns] for lift in (0.0, 0.024)]

    low_hold, chest_hold = only("spine_01", "spine_02"), only("spine_02", "spine_03")

    return [
        plate(armature, "couraca", [around(step / 12.0, 0.0) for step in range(13)], hold, PLATE),
        plate(armature, "ventre", [belly(step / 5.0, 0.012) for step in range(6)], low_hold, PLATE),
        plate(armature, "ventre_aro", [belly(1.0, 0.017, lift) for lift in (-0.012, 0.012)], low_hold, VEINS),
        *(plate(armature, "costela", rib(share, 0.009, 5, 0.22), chest_hold, VEINS, False, 0.0) for share in (0.60, 0.69, 0.78)),
        *(plate(armature, "costela", rib(share, 0.021, 3, 0.12), low_hold, VEINS, False, 0.0) for share in (0.16, 0.26, 0.36)),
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
        plate(armature, "gorjal_aro", [hoop(neck, 0.11, 0.116, neck.z + 0.05), hoop(neck, 0.112, 0.118, neck.z + 0.066)], throat, VEINS),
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
        grow = 0.045 + step * 0.017
        middle = center.lerp(hip_center, share)
        wide, deep = half_x + (hip_x - half_x) * share + grow, half_y + (hip_y - half_y) * share + grow
        hold = only("pelvis") if step else only("spine_01", "pelvis")
        pieces += [
            plate(armature, "fraldao", [hoop(middle, wide - 0.012, deep - 0.012, low + 0.06), hoop(middle, wide + 0.012, deep + 0.012, low)], hold, PLATE),
            plate(armature, "fraldao_aro", [hoop(middle, wide + 0.014, deep + 0.014, low + 0.006), hoop(middle, wide + 0.017, deep + 0.017, low - 0.006)], hold, VEINS if step == 2 else RIM, True, 0.006),
        ]

    return pieces


# ---------- the set: breastplate, gauntlets, greaves, cape ----------

def breastplate(armature, body, sleeves, legs) -> list:
    """Peitoral do set: couraça, gorjal, fraldão, ombreiras, a cota por baixo (tronco e braços: a roupa do herói não
    aparece nas frestas), as escarcelas e os panos da cintura."""
    drop_trinkets(body)
    pelvis = apparel.bone_head(armature, "pelvis")
    calf = apparel.bone_head(armature, "calf_l").z
    hip = {side: apparel.bone_head(armature, f"thigh_{side}") for side in ("l", "r")}
    _, _, hip_y = apparel.body_ring([legs], pelvis.z, 0.05)

    return [
        *trunk(armature, body, legs), *shoulders(armature),
        apparel.shell(armature, body, "cota", 0.008, lambda g, p, s: True, MAIL),
        apparel.shell(armature, sleeves, "bracais", 0.012, lambda g, p, s: g.startswith("upperarm"), MAIL),
        *(piece for side, step in ((side, step) for side in hip for step in range(2)) for piece in tasset(armature, side, hip[side], step)),
        hanging_sheet(armature, "tabardo", pelvis, -(hip_y + 0.088), 0.115, calf - 0.05, 9),
        hanging_sheet(armature, "saia", pelvis, hip_y + 0.088, 0.17, calf - 0.10, 12),
    ]


def gauntlets(armature, sleeves) -> list:
    """Manoplas do set: avambraços e manoplas (cascas do braço), punhos em sino com borda acesa, cotoveleiras com
    espinho, uma aleta atrás do punho e um veio aceso no antebraço."""
    forearms = apparel.shell(armature, sleeves, "avambracos", 0.020, lambda g, p, s: g.startswith("lowerarm"), PLATE)
    tree = apparel.back_tree([forearms])

    return [
        forearms, apparel.shell(armature, sleeves, "manoplas", 0.009, lambda g, p, s: apparel.is_hand(g), PLATE),
        *(piece for side in ("l", "r") for piece in arm(armature, side, tree)),
    ]


def arm(armature, side: str, tree) -> list:
    elbow, wrist = apparel.bone_head(armature, f"lowerarm_{side}"), apparel.bone_head(armature, f"hand_{side}")
    sign = math.copysign(1.0, elbow.x)
    forearm = (wrist - elbow).normalized()
    lower, both = only(f"lowerarm_{side}"), only(f"upperarm_{side}", f"lowerarm_{side}")
    cuff = [cup_ring(elbow.lerp(wrist, share), facing(forearm), radius, 0.0, math.pi / 2.0, 14) for share, radius in ((0.94, 0.056), (0.74, 0.068), (0.60, 0.084))]
    joint = elbow + Vector((sign * 0.012, 0.022, 0.0))
    point = Vector((sign * 0.4, 1.0, 0.1)).normalized()
    fin = (Vector((0.0, 1.0, 0.5)) + forearm * 0.3).normalized()

    return [
        plate(armature, "punho", cuff, lower, PLATE),
        plate(armature, "punho_aro", [[spot + forearm * lift for spot in cuff[2]] for lift in (-0.004, 0.012)], lower, VEINS),
        dome(armature, "cotovelo", joint, point, 0.078, 0.062, both, RIM, 1.4, 12),
        spike(armature, "cotovelo_ponta", joint + point * 0.05, point, 0.02, 0.09, both, RIM, squash=0.5),
        spike(armature, "punho_aleta", elbow.lerp(wrist, 0.62) + Vector((0.0, 0.075, 0.0)), fin, 0.018, 0.08, lower, RIM, squash=0.4),
        vein(armature, "veio", tree, zigzag(elbow.lerp(wrist, 0.12), elbow.lerp(wrist, 0.55), 6, 0.008, 3 if sign > 0 else 5), lower),
    ]


def greaves(armature, legs, feet) -> list:
    """Grevas do set: coxotes, grevas e escarpes (cascas da perna), joelheiras com espinho, aba sob o joelho, borda
    acesa no tornozelo, uma aleta na canela e veios acesos na coxa e na canela."""
    thighs = apparel.shell(armature, legs, "coxotes", 0.016, lambda g, p, s: g.startswith("thigh"), PLATE)
    shins = apparel.shell(armature, legs, "grevas", 0.022, lambda g, p, s: g.startswith(("calf", "foot")), PLATE)
    tree = apparel.back_tree([thighs, shins])

    return [
        thighs, shins, apparel.shell(armature, feet, "escarpes", 0.016, lambda g, p, s: True, PLATE),
        *(piece for side in ("l", "r") for piece in leg(armature, side, tree)),
    ]


def leg(armature, side: str, tree) -> list:
    hip, knee, ankle = (apparel.bone_head(armature, f"{bone}_{side}") for bone in ("thigh", "calf", "foot"))
    sign = math.copysign(1.0, hip.x)
    shin, thigh, bent = only(f"calf_{side}"), only(f"thigh_{side}"), only(f"thigh_{side}", f"calf_{side}")
    under_knee = [hoop(knee, 0.088 - 0.006 * row, 0.094 - 0.006 * row, knee.z - 0.04 - 0.045 * row, 11, -1.4, 2.8, False) for row in range(3)]
    outward = Vector((sign, 0.35, 0.5)).normalized()
    seed = 7 if sign > 0 else 9

    return [
        dome(armature, "joelho", knee + Vector((0.0, -0.022, 0.012)), Vector((0.0, -1.0, 0.12)), 0.085, 0.088, bent, PLATE, 1.45, 14),
        spike(armature, "joelho_ponta", knee + Vector((0.0, -0.095, 0.012)), Vector((0.0, -1.0, 0.45)), 0.024, 0.10, bent, RIM),
        plate(armature, "joelho_aba", under_knee, shin, PLATE, False),
        plate(armature, "greva_aro", [hoop(ankle, 0.078, 0.088, ankle.z + 0.05, 14), hoop(ankle, 0.080, 0.090, ankle.z + 0.072, 14)], shin, VEINS),
        spike(armature, "greva_aleta", knee.lerp(ankle, 0.4) + Vector((sign * 0.06, 0.02, 0.0)), outward, 0.02, 0.08, shin, RIM, squash=0.4),
        vein(armature, "veio", tree, zigzag(hip.lerp(knee, 0.55) + Vector((sign * 0.015, 0.0, 0.0)), hip.lerp(knee, 0.88), 5, 0.01, seed), thigh),
        vein(armature, "veio", tree, zigzag(knee.lerp(ankle, 0.30), knee.lerp(ankle, 0.82), 6, 0.01, seed + 1), shin),
    ]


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

    return [plate(armature, "escarcela", rows, hold, PLATE, False), plate(armature, "escarcela_aro", edge, hold, RIM, False, 0.006)]


# ---------- cloth ----------

CAPE_ROWS, CAPE_COLUMNS = 15, 9  # of build_apparel.cape
CAPE_FLARE = 1.0  # a barra abre o dobro da de viagem: a capa grande da referência
SHEET_ROWS, SHEET_COLUMNS = 9, 9


def torn(obj, rows: int, columns: int, depth: float, seed: int) -> None:
    """Puxa a barra de um pano pendurado para cima em mordidas desiguais (farrapos); as linhas de cima sobem menos e
    nunca passam umas das outras."""
    generator = random.Random(seed)
    scale = obj.matrix_world.to_scale().z
    vertices = obj.data.vertices
    gap = (vertices[(rows - 2) * columns].co.z - vertices[(rows - 1) * columns].co.z) * scale
    bites = [generator.uniform(0.0, depth) * (1.0 if column % 2 else 0.35) for column in range(columns)]

    for row, column in ((row, column) for row in range(rows) for column in range(columns)):
        lift = max(0.0, bites[column] - (rows - 1 - row) * gap * 0.8)
        vertices[row * columns + column].co.z += lift / scale


def cape(armature, body, sleeves):
    """A capa do set: a de build_apparel (pano das costas em ossos soltos), azul-marinho, bem mais larga embaixo que
    a de viagem e com a barra em farrapos."""
    calf = apparel.bone_head(armature, "calf_l").z
    cloak = apparel.cape(armature, [body, sleeves], "capa", TABARD, calf - 0.26, -1.0, CAPE_FLARE)

    torn(cloak, CAPE_ROWS, CAPE_COLUMNS, 0.42, 4)

    return [cloak]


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
    torn(sheet, SHEET_ROWS, SHEET_COLUMNS, 0.16, seed)

    return sheet
