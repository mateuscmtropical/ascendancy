"""The plates of the forsworn knight (build_boss_knight.py), skinned to the hero's skeleton.

What makes him read as a boss from afar is the outline, as with Elden Ring's Crucible Knight and Banished Knight:
pauldrons far wider than the shoulders and spiked, a horned great helm with one horn broken, a torn cape on loose
bones (ApparelSway swings it) and a blade almost as tall as the hero. The plates are thin curved sheets with a real
edge (plate()), dark steel with worn brass rims.

Blender axes: the body faces -Y, its left is +X. Measures in metres at the hero's size, all the Claude's.
"""

import math
import random

import bmesh
import bpy
from mathutils import Vector

import build_apparel as apparel

PLATE, RIM, MAIL, TABARD, LEATHER = "M_KnightPlate", "M_KnightRim", "M_KnightMail", "M_KnightCloth", "M_KnightLeather"
EYES, HORN = "M_KnightEyes", "M_KnightHorn"
# linear colour, roughness, metal (the table build_apparel.py reads)
apparel.CLOTH.update({
    PLATE: ((0.085, 0.092, 0.12), 0.42, 0.85),
    RIM: ((0.36, 0.22, 0.07), 0.4, 0.9),
    MAIL: ((0.035, 0.036, 0.045), 0.7, 0.5),
    TABARD: ((0.16, 0.012, 0.016), 0.95, 0.0),
    LEATHER: ((0.05, 0.028, 0.018), 0.75, 0.0),
    EYES: ((1.0, 0.16, 0.03), 0.5, 0.0),
    HORN: ((0.3, 0.24, 0.17), 0.65, 0.0),
})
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


def cup_ring(at: Vector, turn, size: float, depth: float, angle: float, sides: int) -> list:
    """The ring of a cup at `angle` from its top."""
    around = [2.0 * math.pi * side / sides for side in range(sides)]
    width = size * math.sin(angle)

    return [at + turn @ Vector((width * math.cos(spot), width * math.sin(spot), depth * math.cos(angle))) for spot in around]


def dome(armature, name: str, at: Vector, axis: Vector, size: float, depth: float, weights, cloth: str, reach: float = 1.35, sides: int = 16, thickness: float = PLATE_THICKNESS):
    """A shallow cup over `axis` (the plates of shoulder, elbow and knee)."""
    turn = facing(axis)
    rings = [cup_ring(at, turn, size, depth, 0.02 + reach * step / 5.0, sides) for step in range(6)]

    return plate(armature, name, rings, weights, cloth, True, thickness)


def rim(armature, at: Vector, axis: Vector, size: float, depth: float, weights, reach: float = 1.35):
    """The worn brass edge round a dome of the same measures."""
    turn = facing(axis)
    rings = [cup_ring(at, turn, size * grow, depth, reach + lean, 18) for grow, lean in ((1.035, -0.12), (1.045, 0.06))]

    return plate(armature, "aro", rings, weights, RIM)


def spike(armature, name: str, at: Vector, axis: Vector, radius: float, length: float, weights, cloth: str, bend: Vector = Vector(), rows: int = 2):
    """A cone, or a horn when bent: each row moves further along bend."""
    turn = facing(axis)
    rings = []

    for step in range(rows + 1):
        share = step / rows
        middle = at + axis.normalized() * length * share + bend * share * share
        rings.append(cup_ring(middle, turn, max(radius * (1.0 - share) ** 0.8, 0.0015), 0.0, math.pi / 2.0, 8))

    return plate(armature, name, rings, weights, cloth, True, 0.0)


# ---------- helm ----------

def helm(armature, meshes: dict) -> list:
    """A great helm: narrow at the chin, the face drawn out to a keel with a slit for the eyes, a broken circlet round
    the brow (the crown he swore to) and two horns swept back, the left one snapped."""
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
    nose = [
        [Vector((center.x + side * 0.008, center.y - half_y - 0.052 - bulge, top + height)) for side in (-1.0, 0.0, 1.0)]
        for height, bulge in ((-0.27, -0.03), (-0.12, 0.004), (-0.02, -0.01))
    ]

    return [
        plate(armature, "elmo_baixo", lower, head, PLATE), plate(armature, "elmo_alto", upper, head, PLATE),
        # behind the slit: the dark inside of the helm
        plate(armature, "elmo_fundo", [wall(slit - 0.03, 0.9, 0.03), wall(slit + 0.03, 0.9, 0.03)], head, MAIL, True, 0.0),
        plate(armature, "elmo_nasal", nose, head, RIM, False),
        plate(armature, "elmo_aro", [wall(slit + 0.012, 1.04, 0.05), wall(slit + 0.034, 1.05, 0.05)], head, RIM),
        plate(armature, "elmo_gola", [wall(-0.292, 0.84, 0.014), wall(-0.272, 0.87, 0.016)], head, RIM),
        *eyes(armature, center, half_y, top + slit), *studs(armature, center, half_x, half_y, top - 0.18),
        *circlet(armature, center, half_x, half_y, top + slit + 0.03), *horns(armature, center, half_x, top - 0.035),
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


def circlet(armature, center: Vector, half_x: float, half_y: float, height: float) -> list:
    """Twelve points round the brow, three of them gone."""
    points = []

    for index in (0, 1, 2, 3, 5, 8, 9, 10, 11):
        angle = 2.0 * math.pi * index / 12.0
        keel = 0.05 * max(0.0, math.cos(angle)) ** 6
        spot = Vector((center.x + half_x * 1.05 * math.sin(angle), center.y - half_y * 1.05 * math.cos(angle) - keel, height))
        axis = Vector((math.sin(angle) * 0.25, -math.cos(angle) * 0.25, 1.0))
        points.append(spike(armature, "coroa", spot, axis, 0.014, 0.042 if index % 3 else 0.062, only("Head"), RIM))

    return points


def horns(armature, center: Vector, half_x: float, height: float) -> list:
    pieces = []

    for side, length in ((-1.0, 0.30), (1.0, 0.13)):
        root = Vector((center.x + side * half_x * 0.9, center.y + 0.01, height))
        axis = Vector((side, 0.35, 0.35))
        bend = Vector((side * -0.03, 0.10, 0.20)) * (length / 0.30)
        pieces += [
            spike(armature, "chifre", root, axis, 0.034, length * 0.75, only("Head"), HORN, bend, 7 if length > 0.2 else 2),
            dome(armature, "chifre_base", root, axis, 0.044, 0.03, only("Head"), RIM, 1.4, 10),
        ]

    return pieces


# ---------- shoulders ----------

def shoulders(armature) -> list:
    """Three cups a side, wider than the arm, the top one with a guard standing beside the neck and three spikes: the
    outline of the figure is here."""
    return [piece for side in ("l", "r") for piece in shoulder(armature, side)]


def shoulder(armature, side: str) -> list:
    joint = apparel.bone_head(armature, f"upperarm_{side}")
    elbow = apparel.bone_head(armature, f"lowerarm_{side}")
    sign = math.copysign(1.0, joint.x)
    along = (elbow - joint).normalized()
    out = Vector((sign, 0.0, 0.0))
    held, swung = only(f"upperarm_{side}", f"clavicle_{side}"), only(f"upperarm_{side}")
    top = joint + Vector((sign * 0.012, 0.0, 0.055))
    up = (Vector((0.0, 0.0, 1.0)) + out * 0.55).normalized()
    second, third = joint + along * 0.085 + out * 0.01, joint + along * 0.15 + out * 0.008
    neck_guard = [
        [top + Vector((sign * (0.025 * lift - 0.055), -0.10 * math.cos(math.pi * step / 8.0), 0.05 + 0.10 * lift * math.sin(math.pi * (step + 0.6) / 9.2))) for step in range(9)]
        for lift in (0.0, 0.5, 1.0)
    ]
    aims = [((up + out * 0.5 + Vector((0.0, tilt, 0.0))).normalized(), length) for tilt, length in ((-0.5, 0.085), (0.0, 0.12), (0.5, 0.085))]

    return [
        dome(armature, "ombro_a", top, up, 0.165, 0.10, held, PLATE), rim(armature, top, up, 0.165, 0.10, held),
        dome(armature, "ombro_b", second, up.lerp(out, 0.45), 0.125, 0.075, swung, PLATE), rim(armature, second, up.lerp(out, 0.45), 0.125, 0.075, swung),
        dome(armature, "ombro_c", third, up.lerp(out, 0.7), 0.10, 0.06, swung, PLATE),
        plate(armature, "ombro_gorjal", neck_guard, held, RIM, False),
        *(spike(armature, "ombro_ponta", top + aim * 0.105, aim, 0.02, length, held, RIM) for aim, length in aims),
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
    """Two plates, as on a gothic harness: a smooth shell round the chest, full at the breast and drawn in at the
    waist, and the belly plate over it, rising to a point under the sternum with a brass edge. Grown out of the hero's
    shirt instead, the plate kept every fold and buckle of it (seen on 2026-12-20)."""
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

    low_hold = only("spine_01", "spine_02")

    return [
        plate(armature, "couraca", [around(step / 12.0, 0.0) for step in range(13)], hold, PLATE),
        plate(armature, "ventre", [belly(step / 5.0, 0.012) for step in range(6)], low_hold, PLATE),
        plate(armature, "ventre_aro", [belly(1.0, 0.017, lift) for lift in (-0.012, 0.012)], low_hold, RIM),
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
        plate(armature, "gorjal_aro", [hoop(neck, 0.11, 0.116, neck.z + 0.05), hoop(neck, 0.112, 0.118, neck.z + 0.066)], throat, RIM),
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
            plate(armature, "fraldao_aro", [hoop(middle, wide + 0.014, deep + 0.014, low + 0.006), hoop(middle, wide + 0.017, deep + 0.017, low - 0.006)], hold, RIM, True, 0.006),
        ]

    return pieces


# ---------- arms and legs ----------

def limbs(armature, sleeves, legs, feet) -> list:
    """Vambraces, cuffs and elbow cups; cuisses, greaves and spiked knees; tassets hanging over the thighs."""
    shells = [
        apparel.shell(armature, sleeves, "bracais", 0.012, lambda g, p, s: g.startswith("upperarm"), MAIL),
        apparel.shell(armature, sleeves, "avambracos", 0.020, lambda g, p, s: g.startswith("lowerarm"), PLATE),
        apparel.shell(armature, sleeves, "manoplas", 0.009, lambda g, p, s: apparel.is_hand(g), PLATE),
        apparel.shell(armature, legs, "coxotes", 0.016, lambda g, p, s: g.startswith("thigh"), PLATE),
        apparel.shell(armature, legs, "grevas", 0.022, lambda g, p, s: g.startswith(("calf", "foot")), PLATE),
        apparel.shell(armature, feet, "escarpes", 0.016, lambda g, p, s: True, PLATE),
    ]

    return [*shells, *(piece for side in ("l", "r") for piece in (*arm(armature, side), *leg(armature, side)))]


def arm(armature, side: str) -> list:
    elbow, wrist = apparel.bone_head(armature, f"lowerarm_{side}"), apparel.bone_head(armature, f"hand_{side}")
    sign = math.copysign(1.0, elbow.x)
    forearm = (wrist - elbow).normalized()
    lower = only(f"lowerarm_{side}")
    cuff = [cup_ring(elbow.lerp(wrist, share), facing(forearm), radius, 0.0, math.pi / 2.0, 14) for share, radius in ((0.94, 0.056), (0.74, 0.068), (0.60, 0.084))]
    joint = elbow + Vector((sign * 0.012, 0.022, 0.0))

    return [
        plate(armature, "punho", cuff, lower, PLATE),
        plate(armature, "punho_aro", [[point + forearm * lift for point in cuff[2]] for lift in (-0.004, 0.012)], lower, RIM),
        dome(armature, "cotovelo", joint, Vector((sign * 0.4, 1.0, 0.1)), 0.078, 0.062, only(f"upperarm_{side}", f"lowerarm_{side}"), RIM, 1.4, 12),
    ]


def leg(armature, side: str) -> list:
    hip, knee, ankle = (apparel.bone_head(armature, f"{bone}_{side}") for bone in ("thigh", "calf", "foot"))
    shin, bent = only(f"calf_{side}"), only(f"thigh_{side}", f"calf_{side}")
    under_knee = [hoop(knee, 0.088 - 0.006 * row, 0.094 - 0.006 * row, knee.z - 0.04 - 0.045 * row, 11, -1.4, 2.8, False) for row in range(3)]

    return [
        dome(armature, "joelho", knee + Vector((0.0, -0.022, 0.012)), Vector((0.0, -1.0, 0.12)), 0.085, 0.088, bent, PLATE, 1.45, 14),
        spike(armature, "joelho_ponta", knee + Vector((0.0, -0.095, 0.012)), Vector((0.0, -1.0, 0.45)), 0.022, 0.07, bent, RIM),
        plate(armature, "joelho_aba", under_knee, shin, PLATE, False),
        plate(armature, "greva_aro", [hoop(ankle, 0.078, 0.088, ankle.z + 0.05, 14), hoop(ankle, 0.080, 0.090, ankle.z + 0.072, 14)], shin, RIM),
        *(piece for step in range(2) for piece in tasset(armature, side, hip, step)),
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
SHEET_ROWS, SHEET_COLUMNS = 9, 9


def torn(obj, rows: int, columns: int, depth: float, seed: int) -> None:
    """Pulls the last two rows of a hanging sheet up by uneven bites: a hem torn to rags."""
    generator = random.Random(seed)
    scale = obj.matrix_world.to_scale().z

    for column in range(columns):
        bite = generator.uniform(0.0, depth) * (1.0 if column % 2 else 0.35)
        obj.data.vertices[(rows - 1) * columns + column].co.z += bite / scale
        obj.data.vertices[(rows - 2) * columns + column].co.z += bite * 0.45 / scale


def cloths(armature, body, sleeves, legs) -> list:
    """The torn cape (build_apparel's, on loose bones), the tabard that still shows half of his old order's sun, and
    the cloth behind the thighs."""
    calf = apparel.bone_head(armature, "calf_l").z
    pelvis = apparel.bone_head(armature, "pelvis")
    _, _, hip_y = apparel.body_ring([legs], pelvis.z, 0.05)
    cape = apparel.cape(armature, [body, sleeves], "capa", TABARD, calf - 0.26, -1.0)

    torn(cape, CAPE_ROWS, CAPE_COLUMNS, 0.22, 4)

    return [
        cape, hanging_sheet(armature, "tabardo", pelvis, -(hip_y + 0.088), 0.115, calf - 0.05, 9),
        hanging_sheet(armature, "saia", pelvis, hip_y + 0.088, 0.17, calf - 0.10, 12),
        *broken_sun(armature, Vector((pelvis.x, pelvis.y - hip_y - 0.118, pelvis.z - 0.17))),
    ]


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


def broken_sun(armature, middle: Vector) -> list:
    """The upper half of a sun in brass: the lower one was scratched away."""

    def hold(_point, _row) -> dict:
        return {"pelvis": 0.75, "thigh_l": 0.125, "thigh_r": 0.125}

    angles = [math.pi * step / 10.0 for step in range(11)]
    disc = [[middle + Vector((radius * math.cos(angle), 0.0, radius * math.sin(angle))) for angle in angles] for radius in (0.002, 0.028)]
    pieces = [plate(armature, "sol_disco", disc, hold, RIM, False, 0.004)]

    for angle in (math.pi * index / 6.0 for index in range(7)):
        out = Vector((math.cos(angle), 0.0, math.sin(angle)))
        side = Vector((-math.sin(angle), 0.0, math.cos(angle))) * 0.009
        root, tip = middle + out * 0.034, middle + out * 0.075
        pieces.append(plate(armature, "sol", [[root - side, root + side], [tip - side * 0.2, tip + side * 0.2]], hold, RIM, False, 0.004))

    return pieces
