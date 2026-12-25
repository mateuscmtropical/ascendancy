"""The Tower Roc, the giant bird of the link towers: art/creatures/roc/roc.glb, bones and clips included (roc_pose.py). Slate
back, barred cream belly, a crest like a crown, and on one foot the iron ring the wardens of the chain left on her. Drawn
here, no third-party part. Sizes and colours are Claude's, the owner chose none.

    blender -b --factory-startup -P tools_src/build_roc.py"""

import math
import random
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Quaternion

sys.path.insert(0, str(Path(__file__).resolve().parent))

import roc_pose as rig  # noqa: E402
from roc_pose import UP, frame, turn, unit, vec  # noqa: E402

OUTPUT = Path(__file__).resolve().parent.parent / "art" / "creatures" / "roc" / "roc.glb"
RATE = 30
linear = lambda tone: np.array([(int(tone[at:at + 2], 16) / 255.0) ** 2.2 for at in (0, 2, 4)])  # noqa: E731
SLATE, DEEP, RUST, CREAM, SAND = linear("56657A"), linear("28303F"), linear("A85A34"), linear("EADFC4"), linear("B99B6B")
HORN, HORN_TIP, SKIN, IRON, RED = linear("D9A441"), linear("4A3524"), linear("C98E3C"), linear("3C3E42"), linear("B23A2B")
FEATHER, HARD, EYE, METAL = "M_RocFeather", "M_RocHorn", "M_RocEye", "M_RocIron"
dice = random.Random(41)
nudge = lambda tone, by=0.12: tone * dice.uniform(1 - by, 1 + by)  # noqa: E731


class Skin:
    """Points with a colour and the bones that move them; faces with a material."""

    def __init__(self):
        self.points, self.tones, self.weights, self.faces, self.slots = [], [], [], [], []

    def point(self, spot, tone, weight) -> int:
        self.points.append(np.asarray(spot, float))
        self.tones.append(np.clip(tone, 0, 1))
        self.weights.append(weight if isinstance(weight, dict) else {weight: 1.0})

        return len(self.points) - 1

    def face(self, corners, slot):
        self.faces.append(tuple(corners))
        self.slots.append(slot)

    def grid(self, rows, slot, closed=True):
        for first, second in zip(rows, rows[1:]):
            count = len(first)

            for index in range(count if closed else count - 1):
                after = (index + 1) % count
                self.face((first[index], first[after], second[after], second[index]), slot)

    def tube(self, line, radii, tone, weight, slot, sides=8, cap=True):
        rows = []

        for index, spot in enumerate(line):
            ahead = line[min(index + 1, len(line) - 1)] - line[max(index - 1, 0)]
            base = frame(ahead, vec(1, 0, 0.01))
            each = weight[index] if isinstance(weight, list) else weight
            paint = tone[index] if isinstance(tone, list) else tone
            rows.append([self.point(spot + (base[:, 1] * math.cos(math.tau * side / sides) + base[:, 2] * math.sin(math.tau * side / sides)) * radii[index], paint * (0.9 + 0.2 * (side % 2)), each) for side in range(sides)])

        self.grid(rows, slot)

        if cap:
            self.face(rows[0][::-1], slot)
            self.face(rows[-1], slot)

    def feather(self, root, way, face, long, wide, weight, paint, steps=6, droop=0.0, point=0.35, camber=0.12):
        """A blade with a rib: paint(share along, side -1..1) gives the colour."""
        base = frame(way, face)
        rows = []

        for step in range(steps + 1):
            share = step / steps
            half = wide * 0.5 * (0.5 + 0.5 * min(share * 4, 1.0)) * (1.0 if share < 1 - point else math.sqrt(max(0.0, 1 - ((share - 1 + point) / point) ** 2)) * 0.92 + 0.05)
            middle = root + base[:, 0] * long * share - base[:, 2] * droop * long * share * share
            rows.append([self.point(middle + base[:, 1] * half * side - base[:, 2] * abs(side) * half * camber * 2, paint(share, side), weight) for side in (-1, 0, 1)])

        self.grid(rows, FEATHER, False)


skin = Skin()


# ---- body, neck and head: one skin along a spine -------------------------------------------------------------------

# y, z, half width, half height, bones
SPINE = [
    (2.05, 2.92, 0.16, 0.12, {"body": 1}), (1.75, 2.93, 0.42, 0.34, {"body": 1}), (1.2, 2.95, 0.68, 0.62, {"body": 1}), (0.4, 3.0, 0.9, 0.88, {"body": 1}),
    (-0.4, 3.1, 1.0, 1.0, {"body": 1}), (-1.1, 3.3, 0.92, 0.95, {"body": 1}), (-1.55, 3.62, 0.72, 0.74, {"body": 0.6, "neck1": 0.4}),
    (-1.85, 3.95, 0.52, 0.54, {"neck1": 0.9, "body": 0.1}), (-2.12, 4.3, 0.42, 0.44, {"neck1": 0.5, "neck2": 0.5}), (-2.35, 4.6, 0.38, 0.4, {"neck2": 0.9, "neck1": 0.1}),
    (-2.55, 4.82, 0.41, 0.42, {"neck2": 0.35, "head": 0.65}), (-2.8, 4.98, 0.43, 0.41, {"head": 1}), (-3.1, 5.02, 0.36, 0.33, {"head": 1}), (-3.35, 4.98, 0.2, 0.2, {"head": 1}),
]
SIDES = 18


def body_tone(share, up):
    """share: 0 tail, 1 face; up: -1 belly, 1 back."""
    back = SLATE * (1 - share * 0.25) + DEEP * share * 0.25
    belly = CREAM if up < -0.25 else CREAM * 0.5 + SAND * 0.5
    tone = belly + (back - belly) * rig.ease((up + 0.35) / 0.55)

    if 0.42 < share < 0.72 and up > -0.6:  # a rust mantle over the shoulders and the throat
        tone = tone * 0.35 + RUST * 0.65

    return tone


def spine_ring(index):
    y, z, wide, tall, weight = SPINE[index]
    before, after = SPINE[max(index - 1, 0)], SPINE[min(index + 1, len(SPINE) - 1)]
    along = unit(vec(0, after[0] - before[0], after[1] - before[1]))
    upward = np.cross(vec(1, 0, 0), along)
    upward = upward if upward[2] > 0 or along[2] > 0.99 else -upward

    return vec(0, y, z), upward, wide, tall, weight


def build_body():
    rows = []

    for index in range(len(SPINE)):
        middle, upward, wide, tall, weight = spine_ring(index)
        rows.append([])

        for side in range(SIDES):
            angle = math.tau * side / SIDES
            up = math.sin(angle)
            spot = middle + vec(1, 0, 0) * math.cos(angle) * wide + upward * up * tall * (1.0 if up > 0 else 1.08)
            rows[-1].append(skin.point(spot, nudge(body_tone(index / (len(SPINE) - 1), up), 0.05), weight))

    skin.grid(rows, FEATHER)
    skin.face(rows[0][::-1], FEATHER)
    skin.face(rows[-1], FEATHER)

    # small feathers in overlapping rows, from the tail to the head so the front ones lie on top
    for step in range(3, 62):
        share = step / 62 * (len(SPINE) - 2)
        small = 1.0 if share < 6 else (1.15 if share < 8.4 else 0.6)
        count = int(24 * (spine_at(share)[2] + 0.4) / (1.0 if share < 8.4 else 0.8))

        for side in range(count):
            angle = math.tau * (side + 0.5 * (step % 2)) / count + dice.uniform(-0.05, 0.05)
            up = math.sin(angle)
            spot, out, weight = on_body(share, angle)
            way = unit(on_body(max(share - 0.7, 0.0), angle)[0] - spot)
            tone = nudge(body_tone(share / (len(SPINE) - 1), up), 0.16)
            dark = tone * (0.55 if up > -0.3 else 0.74)
            long = dice.uniform(0.42, 0.56) * small * (1.45 if 5.4 < share < 7.6 else 1.0)  # a ruff where the neck begins
            skin.feather(spot + out * 0.015, way + out * dice.uniform(0.1, 0.22), out, long, 0.3 * small, weight, lambda along, _, tone=tone, dark=dark: dark if along > 0.6 else tone, 3, 0.1, 0.5)


def spine_at(share):
    index, part = int(share), share % 1
    first, second = spine_ring(index), spine_ring(min(index + 1, len(SPINE) - 1))
    weight = {name: first[4].get(name, 0) * (1 - part) + second[4].get(name, 0) * part for name in {**first[4], **second[4]}}

    return [first[at] * (1 - part) + second[at] * part for at in range(4)] + [weight]


def on_body(share, angle):
    middle, upward, wide, tall, weight = spine_at(share)
    up = math.sin(angle)
    out = unit(vec(1, 0, 0) * math.cos(angle) / wide + upward * up / tall)

    return middle + vec(1, 0, 0) * math.cos(angle) * wide + upward * up * tall * (1.0 if up > 0 else 1.08), out, weight


def build_head():
    # beak: the upper half hooked over the lower
    line = [vec(0, -3.2, 5.0), vec(0, -3.5, 5.01), vec(0, -3.82, 4.95), vec(0, -4.05, 4.79), vec(0, -4.13, 4.52)]
    skin.tube(line, [0.23, 0.2, 0.145, 0.085, 0.012], [HORN * 0.8, HORN, HORN, HORN * 0.6 + HORN_TIP * 0.4, HORN_TIP], "head", HARD, 9)
    skin.tube([vec(0, -3.0, 4.77), vec(0, -3.4, 4.75), vec(0, -3.72, 4.72), vec(0, -3.95, 4.68)], [0.19, 0.15, 0.1, 0.02], [HORN * 0.7, HORN * 0.9, HORN * 0.8, HORN_TIP], "jaw", HARD, 8)
    skin.tube([vec(0, -3.05, 4.86), vec(0, -3.5, 4.83)], [0.12, 0.05], RED * 0.6, "jaw", HARD, 6)

    for side in (-1, 1):
        middle = vec(0.31 * side, -3.02, 5.1)
        out = unit(vec(side, -0.5, 0.15))
        base = frame(out, UP)
        skin.tube([middle - out * 0.08, middle + out * 0.03, middle + out * 0.075], [0.125, 0.115, 0.05], linear("F2B632"), "head", EYE, 12)
        skin.tube([middle + out * 0.066, middle + out * 0.094], [0.058, 0.04], linear("0B0806"), "head", HARD, 10)
        # the frown over it
        skin.feather(middle + vec(-0.02 * side, -0.24, 0.1), vec(side * 0.12, 1, 0.22), unit(vec(side * 0.6, 0, 1)), 0.62, 0.2, "head", lambda along, _: DEEP, 3, 0.0, 0.5)
        del base

    for index in range(9):  # the crown
        side = (index / 8) * 2 - 1
        way = unit(vec(side * 0.55, 0.85, 0.52 - abs(side) * 0.3))
        skin.feather(rig.CREST + vec(side * 0.24, 0.05, -0.08 - abs(side) * 0.08), way, unit(vec(side * 0.4, -0.5, 1)), 1.25 - abs(side) * 0.4, 0.2, "crest", lambda along, _: RUST * 1.1 if along < 0.55 else (CREAM if along < 0.72 else DEEP), 5, -0.12, 0.5)


# ---- wings and tail ------------------------------------------------------------------------------------------------


def barred(base, tip, bars, tone=0.55):
    def paint(share, side):
        if share > 0.86:
            return tip

        stripe = math.sin(share * math.pi * 2 * bars) > 0.45
        shade = base * (tone if stripe else 1.0)

        return shade * (1.12 if side == 0 else 1.0)

    return paint


def build_wings():
    joints = [rig.SHOULDER, rig.ELBOW, rig.WRIST, rig.HAND]

    for sign, tag in ((1, "_l"), (-1, "_r")):
        flip = vec(sign, 1, 1)

        for name, segment, root, way, long, wide in rig.flight_feathers():
            base = nudge(SLATE * 0.55 + DEEP * 0.45 if name.startswith("pri") else SLATE * 0.8 + DEEP * 0.2, 0.1)
            skin.feather(root * flip, way * flip, UP, long, wide, name + tag, barred(base, DEEP * 0.6 if name.startswith("pri") else CREAM * 0.8, 3.2), 9, 0.05, 0.3, 0.1)

        # the arm inside, thick at the shoulder
        line = [rig.SHOULDER * vec(0.5, 1, 1), rig.SHOULDER, (rig.SHOULDER + rig.ELBOW) / 2, rig.ELBOW, (rig.ELBOW + rig.WRIST) / 2, rig.WRIST, rig.HAND]
        names = [{"body": 1}, {"body": 0.5, "arm1": 0.5}, {"arm1": 1}, {"arm1": 0.5, "arm2": 0.5}, {"arm2": 1}, {"arm2": 0.5, "arm3": 0.5}, {"arm3": 1}]
        skin.tube([spot * flip for spot in line], [0.5, 0.42, 0.3, 0.24, 0.2, 0.17, 0.06], SLATE, [{(key if key == "body" else key + tag): value for key, value in each.items()} for each in names], FEATHER, 9)

        # coverts: three rows above and two below, shorter towards the edge the wind meets
        for segment in range(3):
            start, end = joints[segment], joints[segment + 1]
            count = (9, 13, 9)[segment]

            for index in range(count):
                share = (index + 0.5) / count
                spot = start + (end - start) * share
                kind, last = (("ter", rig.TERTIALS), ("sec", rig.SECONDARIES), ("pri", rig.PRIMARIES))[segment]
                bone = f"{kind}{min(int(share * last), last - 1)}{tag}"
                fanned = vec(0.05, 1, 0) if segment < 2 else unit(vec(0.15 + 0.75 * share, 1 - 0.55 * share, 0))

                for row, (long, ahead, lift, tone) in enumerate(((1.35, 0.14, 0.05, SLATE), (0.92, 0.0, 0.11, SLATE * 0.6 + RUST * 0.4), (0.6, -0.14, 0.16, RUST))):
                    long *= 1.0 if segment < 2 else 0.85
                    tone = nudge(tone, 0.14)
                    edge = CREAM * 0.75 if row == 0 else tone * 0.5
                    root = (spot + vec(0, ahead, lift)) * flip
                    skin.feather(root, (fanned + vec(0, 0, 0.03)) * flip, UP, long, 0.44, bone, lambda along, _, tone=tone, edge=edge: edge if along > 0.75 else tone, 4, 0.1, 0.45, 0.16)

                for long, ahead, lift in ((1.2, 0.05, -0.06), (0.7, -0.1, -0.12)):
                    tone = nudge(CREAM * 0.8 + SAND * 0.2, 0.1)
                    skin.feather((spot + vec(0, ahead, lift)) * flip, fanned * flip, -UP, long * (1.0 if segment < 2 else 0.85), 0.44, bone, lambda along, _, tone=tone: SAND * 0.6 if 0.55 < along < 0.8 else tone, 4, 0.06, 0.45, 0.16)

    rest = rig.bones()

    for name, side in sorted(rig.tail_feathers(), key=lambda one: -abs(one[1])):
        head, end = rest[name][1:]
        lift = vec(0, 0, 0.05 * (1 - abs(side)))
        skin.feather(head + lift, end - head, UP, 2.75 - abs(side) * 0.45, 0.62, name, barred(nudge(SLATE * 0.7 + CREAM * 0.1, 0.08), CREAM, 3.0), 8, 0.03, 0.22, 0.08)
        skin.feather(head + lift + vec(0, -0.1, 0.07), end - head, UP, 1.25, 0.5, name, lambda along, _: SLATE if along < 0.8 else RUST, 4, 0.04, 0.4, 0.1)


# ---- legs ----------------------------------------------------------------------------------------------------------


def claw_toe(root, way, long, weight, tag):
    """Three knuckles and a hooked nail."""
    way = unit(way)
    line = [root, root + way * long * 0.4 + vec(0, 0, 0.07), root + way * long * 0.8 + vec(0, 0, 0.03), root + way * long]
    skin.tube(line, [0.13, 0.115, 0.1, 0.09], [SKIN * 0.7, SKIN, SKIN * 0.85, SKIN], weight, HARD, 8)
    nail = line[-1]
    skin.tube([nail - way * 0.03 + vec(0, 0, 0.03), nail + way * 0.17 + vec(0, 0, 0.05), nail + way * 0.32 - vec(0, 0, 0.04), nail + way * 0.37 - vec(0, 0, 0.17)], [0.085, 0.075, 0.045, 0.006], [HORN_TIP * 1.6, HORN_TIP, HORN_TIP * 0.7, HORN_TIP * 0.5], weight, HARD, 7)


def build_legs():
    for sign, tag in ((1, "_l"), (-1, "_r")):
        flip = vec(sign, 1, 1)
        hip, knee, ankle, foot = [spot * flip for spot in (rig.HIP, rig.KNEE, rig.ANKLE, rig.FOOT)]
        shin = knee + (ankle - knee) * 0.55
        skin.tube([hip + vec(0, 0, 0.3), hip, (hip + knee) / 2, knee, shin, ankle + vec(0, 0, 0.1)], [0.5, 0.55, 0.47, 0.34, 0.2, 0.12], CREAM * 0.8, [{"body": 0.6, "leg1" + tag: 0.4}, {"leg1" + tag: 0.8, "body": 0.2}, {"leg1" + tag: 1}, {"leg1" + tag: 0.5, "leg2" + tag: 0.5}, {"leg2" + tag: 1}, {"leg2" + tag: 0.6, "leg3" + tag: 0.4}], FEATHER, 10)

        for spot, radius, bone, long in ((hip + vec(0, 0, 0.28), 0.5, "leg1", 0.75), (hip, 0.55, "leg1", 0.75), ((hip + knee) / 2, 0.47, "leg1", 0.7), (knee, 0.34, "leg1", 0.6), ((knee + shin) / 2, 0.27, "leg2", 0.5), (shin, 0.2, "leg2", 0.42)):
            for index in range(11):
                angle = math.tau * (index + dice.random() * 0.4) / 11
                out = vec(math.cos(angle), math.sin(angle), 0)
                tone = nudge(CREAM if index % 3 else SAND, 0.12)
                skin.feather(spot + out * radius * 0.92, vec(0, 0.35, -1) + out * 0.25, out, long, 0.32, bone + tag, lambda along, _, tone=tone: tone if along < 0.6 else tone * 0.6, 3, 0.15, 0.5)

        skin.tube([ankle + vec(0, 0.02, 0.06), ankle, (ankle + foot) / 2, foot], [0.13, 0.16, 0.115, 0.16], [SKIN * 0.8, SKIN, SKIN * 0.9, SKIN], "leg3" + tag, HARD, 9)

        for angle, long in ((-0.5, 0.72), (0.0, 0.86), (0.5, 0.72)):
            claw_toe(foot + vec(0, -0.08, 0), vec(math.sin(angle), -math.cos(angle), -0.03), long, "toes" + tag, tag)

        claw_toe(foot + vec(0, 0.06, 0), vec(0, 1, -0.03), 0.55, "claw" + tag, tag)

        if sign > 0:  # the wardens' ring, and what is left of its chain
            middle = (ankle + foot) / 2 + vec(0, 0.05, 0.1)
            way = unit(foot - ankle)
            base = frame(way, vec(1, 0, 0))
            ring = [middle + (base[:, 1] * math.cos(math.tau * at / 14) + base[:, 2] * math.sin(math.tau * at / 14)) * 0.2 for at in range(15)]
            skin.tube(ring, [0.055] * 15, IRON, "leg3" + tag, METAL, 7, False)
            down = middle + base[:, 2] * 0.24

            for link in range(3):
                start = down + vec(0.02 * link, 0.07 * link, -0.21 * link)
                wide = vec(1, 0, 0) if link % 2 else vec(0, 1, 0)
                loop = [start + wide * 0.07 * math.cos(math.tau * at / 10) + vec(0, 0, -0.1 + 0.13 * math.sin(math.tau * at / 10)) for at in range(11)]
                skin.tube(loop, [0.026] * 11, IRON * (1.2 - 0.2 * link), "leg3" + tag, METAL, 5, False)


# ---- into Blender --------------------------------------------------------------------------------------------------


def material(name, rough, metal=0.0, glow=0.0):
    made = bpy.data.materials.new(name)
    made.use_nodes = True
    made.use_backface_culling = name != FEATHER
    shader = made.node_tree.nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value, shader.inputs["Metallic"].default_value = rough, metal

    if glow:
        shader.inputs["Emission Color"].default_value = (1.0, 0.6, 0.12, 1)
        shader.inputs["Emission Strength"].default_value = glow

    return made


def raise_bones():
    data = bpy.data.armatures.new("RocBones")
    owner = bpy.data.objects.new("Roc", data)
    bpy.context.collection.objects.link(owner)
    bpy.context.view_layer.objects.active = owner
    bpy.ops.object.mode_set(mode="EDIT")

    for name, (parent, head, tail) in rig.bones().items():
        bone = data.edit_bones.new(name)
        bone.head, bone.tail = head, tail

    for name, (parent, _, _) in rig.bones().items():
        if parent:
            data.edit_bones[name].parent = data.edit_bones[parent]

    bpy.ops.object.mode_set(mode="OBJECT")

    return owner


def hang_skin(owner):
    mesh = bpy.data.meshes.new("RocSkin")
    mesh.from_pydata([tuple(spot) for spot in skin.points], [], skin.faces)
    slots = [FEATHER, HARD, EYE, METAL]

    for name, look in zip(slots, ((0.92, 0.0, 0.0), (0.45, 0.0, 0.0), (0.25, 0.0, 0.5), (0.5, 0.8, 0.0))):
        mesh.materials.append(material(name, *look))

    mesh.polygons.foreach_set("material_index", [slots.index(slot) for slot in skin.slots])
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    colors = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    colors.data.foreach_set("color", np.column_stack([np.array(skin.tones), np.ones(len(skin.tones))]).ravel())
    mesh.color_attributes.active_color = colors
    body = bpy.data.objects.new("RocSkin", mesh)
    bpy.context.collection.objects.link(body)
    groups = {name: body.vertex_groups.new(name=name) for name in rig.bones()}

    for index, weight in enumerate(skin.weights):
        for name, share in weight.items():
            if share > 0.01:
                groups[name].add([index], share, "REPLACE")

    body.parent = owner
    body.modifiers.new("Armature", "ARMATURE").object = owner

    return body


def bake(owner):
    """One action per clip, a key per frame on every bone that moves."""
    owner.animation_data_create()
    rest = {bone.name: np.array(bone.matrix_local.to_3x3()) for bone in owner.data.bones}
    parents = {name: parent for name, (parent, _, _) in rig.bones().items()}

    for bone in owner.pose.bones:
        bone.rotation_mode = "QUATERNION"

    for clip, (seconds, loops, shape) in rig.CLIPS.items():
        action = bpy.data.actions.new(clip)
        owner.animation_data.action = action
        last = {}

        for step in range(round(seconds * RATE) + 1):
            moment = step / RATE
            turns, place = rig.pose(shape(0.0 if loops and step == round(seconds * RATE) else moment))

            for name, spin in turns.items():
                above = turns[parents[name]] if parents[name] else np.eye(3)
                quaternion = Matrix((rest[name].T @ above.T @ spin @ rest[name]).tolist()).to_quaternion()

                if name in last and last[name].dot(quaternion) < 0:
                    quaternion.negate()

                last[name] = Quaternion(quaternion)
                owner.pose.bones[name].rotation_quaternion = quaternion
                owner.pose.bones[name].keyframe_insert("rotation_quaternion", frame=step)

            owner.pose.bones["body"].location = Matrix(rest["body"].T.tolist()) @ __import__("mathutils").Vector((place - rig.BODY).tolist())
            owner.pose.bones["body"].keyframe_insert("location", frame=step)

        track = owner.animation_data.nla_tracks.new()
        track.name = clip
        track.strips.new(clip, 0, action)

    owner.animation_data.action = None


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = RATE
    build_body()
    build_head()
    build_wings()
    build_legs()
    owner = raise_bones()
    body = hang_skin(owner)
    bake(owner)
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    owner.select_set(True)
    body.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_format="GLB", use_selection=True, export_skins=True, export_animations=True, export_animation_mode="NLA_TRACKS", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_force_sampling=False, export_optimize_animation_size=True)
    triangles = sum(len(face) - 2 for face in skin.faces)
    print(f"BUILT roc {triangles} triangles, {len(rig.bones())} bones, {OUTPUT.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
