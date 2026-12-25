"""The Delvemaw (Creature.Species.DELVEMAW), the worm that swims under the orchard: art/creatures/delvemaw/delvemaw.glb.
One skin on a chain of bones the game bends itself (features/mobs/delvemaw_model.gd), standing straight up at rest with
its cut end at the origin; horn plates over the back, soft rings below, and a mouth of four petals with a lit throat.
Two loose pieces of earth go with it: the mound it pushes along while it digs and the broken ring of its hole. It looks
to -Y here (+Z in the game). Drawn here, no third-party part. Sizes and colours are Claude's, the owner chose none.

    blender -b --factory-startup -P tools_src/build_delvemaw.py"""

import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

import build_roc as brush  # noqa: E402
from roc_pose import unit, vec  # noqa: E402

OUTPUT = Path(__file__).resolve().parent.parent / "art" / "creatures" / "delvemaw" / "delvemaw.glb"
PLATE, FLESH, GLOW, SOIL = "M_DelvePlate", "M_DelveFlesh", "M_DelveGlow", "M_DelveSoil"
HORN, HORN_DARK, HORN_PALE, SKIN, SKIN_PALE, GUM, TOOTH, THROAT, EARTH, EARTH_DARK, ROOT = [
    brush.linear(tone) for tone in ("6E4A2C", "33241A", "C49A62", "4A3A3C", "7A5A50", "8E2F33", "EFE2C4", "FFB347", "5C4433", "33261D", "8A6E4C")
]
LINKS, LINK = 10, 0.32
LONG = LINKS * LINK
PETALS, PETAL = 4, 0.42
SIDES = 20
dice = random.Random(29)


def girth(share):
    """Half the width along the body: a thick middle, a neck, and a head that swells."""
    return 0.2 + 0.07 * math.sin(math.pi * min(share * 1.25, 1.0)) + 0.06 * math.exp(-((share - 0.97) / 0.07) ** 2)


def weight_at(up):
    at = min(max(up / LINK, 0.0), LINKS - 0.001)
    index, inside = int(at), at - int(at)

    if inside > 0.6 and index + 1 < LINKS:
        return {f"seg{index}": 1 - (inside - 0.6) / 0.8, f"seg{index + 1}": (inside - 0.6) / 0.8}

    if inside < 0.4 and index > 0:
        return {f"seg{index}": 0.5 + inside / 0.8, f"seg{index - 1}": 0.5 - inside / 0.8}

    return {f"seg{index}": 1.0}


def around(turn, far, up):
    return vec(math.sin(turn) * far, -math.cos(turn) * far, up)


def rings(skin):
    """The leathery body, deeply pinched between its rings."""
    rows = []
    steps = LINKS * 6

    for step in range(steps + 1):
        share = step / steps
        pinch = 1 - 0.2 * (0.5 + 0.5 * math.cos(math.tau * share * LINKS * 1.5))
        rows.append([])

        for side in range(SIDES):
            turn = math.tau * side / SIDES
            belly = max(0.0, math.cos(turn))
            tone = SKIN * (0.5 + 0.45 * pinch) * (1 - belly) + SKIN_PALE * belly * (0.55 + 0.4 * pinch)
            rows[-1].append(skin.point(around(turn, girth(share) * pinch, share * LONG), tone, weight_at(share * LONG)))

    skin.grid(rows, FLESH)
    skin.face(rows[0][::-1], FLESH)


def scutes(skin):
    """Horn bars across the belly, like a snake's, and a row of stiff bristles beside them."""
    count = LINKS * 3

    for index in range(count):
        share = (index + 0.5) / count
        middle, weight = share * LONG, weight_at(share * LONG)
        rows = []

        for row in range(3):
            along = row / 2
            half = 0.95 - 0.12 * abs(along - 0.5)
            up = middle + (along - 0.5) * LONG / count * 1.15
            far = girth(share) + 0.004 + 0.03 * (1 - along)
            rows.append([skin.point(around(across * half, far, up - 0.03 * (1 - across * across)), brush.nudge((HORN_PALE * 0.55 if row == 0 else HORN * 0.6) * (1 - 0.35 * abs(across)), 0.07), weight) for across in (-1, -0.5, 0, 0.5, 1)])

        skin.grid(rows, PLATE, False)

        for side in (-1, 1):
            root = around(side * 1.12, girth(share) * 0.95, middle)
            way = unit(vec(root[0], root[1], 0) * 3 + vec(0, 0, -0.35))
            skin.tube([root, root + way * 0.07, root + way * 0.13 + vec(0, 0, -0.03)], [0.012, 0.008, 0.001], [HORN_DARK, HORN_DARK, HORN], weight, PLATE, 4)


def plates(skin):
    """Horn over the back and the flanks, each plate lapping the one below, with a keel."""
    count = LINKS * 2

    for index in range(count):
        share = (index + 0.4) / count
        low, high = share * LONG, min(share * LONG + LONG / count * 1.45, LONG - 0.02)
        weight = weight_at((low + high) * 0.5)
        rows = []

        for row in range(4):
            along = row / 3
            up = low + (high - low) * along
            rows.append([])

            for side in range(11):
                across = side / 10 * 2 - 1
                turn = math.pi + across * 1.95
                keel = 0.05 * max(0.0, 1 - abs(across) * 5)
                far = girth(up / LONG) + 0.02 + 0.055 * (1 - along) ** 1.5 * (1 - 0.6 * abs(across)) + keel * (1 - along * 0.6)
                edge = up - 0.06 * (1 - along) * (1 - across * across)
                tone = HORN_PALE * 0.8 if row == 0 else HORN * (1.05 - 0.3 * along)
                rows[-1].append(skin.point(around(turn, far, edge), brush.nudge(tone * (0.8 if abs(across) > 0.75 else 1.0) + HORN_DARK * 0.2, 0.08), weight))

        skin.grid(rows, PLATE, False)

        for side in (-1, 1):  # a hook on each flank: they grip the walls of its tunnel
            root = around(math.pi - side * 1.55, girth(share) + 0.03, low + 0.05)
            way = unit(vec(root[0], root[1], 0)) + vec(0, 0, -0.9)
            skin.tube([root, root + way * 0.07, root + way * 0.12 + vec(0, 0, -0.05)], [0.028, 0.016, 0.002], [HORN_DARK, HORN_PALE * 0.6, TOOTH], weight, PLATE, 6)


def petals(skin):
    """Four jaws that shut into a point and open like a flower, horn outside, gum and teeth inside."""
    for index in range(PETALS):
        turn = math.tau * (index + 0.5) / PETALS
        name = f"petal{index}"
        outside, inside = [], []

        for row in range(8):
            along = row / 7
            half = 0.86 * math.cos(along * math.pi * 0.5) ** 0.7
            far = (girth(1.0) + 0.015) * (1 - along ** 2.2) + 0.012
            up = LONG - 0.02 + PETAL * along
            outside.append([skin.point(around(turn + across * half, far * (1 + 0.1 * (1 - across * across)), up), brush.nudge((HORN if row % 2 else HORN * 0.75) * (1 - along * 0.3) + HORN_PALE * 0.25 * abs(across), 0.06), name) for across in (-1, -0.6, -0.2, 0.2, 0.6, 1)])
            inside.append([skin.point(around(turn + across * half * 0.97, far * 0.82, up + 0.004), GUM * (0.6 + 0.5 * along), name) for across in (-1, -0.6, -0.2, 0.2, 0.6, 1)])

        skin.grid(outside, PLATE, False)
        skin.grid([row[::-1] for row in inside], FLESH, False)

        for row in range(1, 7):  # teeth along both edges and down the middle
            for across in (-0.92, 0.0, 0.92):
                along = row / 7
                half = 0.86 * math.cos(along * math.pi * 0.5) ** 0.7
                far = (girth(1.0) + 0.015) * (1 - along ** 2.2) * 0.82 + 0.01
                root = around(turn + across * half, far, LONG - 0.02 + PETAL * along)
                inward = unit(vec(-root[0], -root[1], 0) + vec(0, 0, -0.05 * 3))
                long = 0.075 if across else 0.05
                skin.tube([root, root + inward * long * 0.6, root + inward * long], [0.016, 0.01, 0.001], [TOOTH * 0.8, TOOTH, TOOTH], name, PLATE, 5)


def throat(skin):
    """The lit pit behind the petals."""
    top = weight_at(LONG)
    rows = [[skin.point(around(math.tau * side / 14, far, up), tone, top) for side in range(14)] for far, up, tone in ((0.21, LONG - 0.01, GUM), (0.16, LONG - 0.06, THROAT * 0.7), (0.09, LONG - 0.09, THROAT), (0.02, LONG - 0.1, THROAT))]
    skin.grid(rows[:2], FLESH)
    skin.grid(rows[1:], GLOW)
    skin.face(rows[-1], GLOW)

    for side in range(6):  # slits of the same light down the neck
        turn = 0.9 * (1 if side % 2 else -1)
        up = LONG - 0.2 - 0.14 * (side // 2)
        far = girth(up / LONG) + 0.04
        skin.face([skin.point(around(turn + across, far, up + lift), THROAT, weight_at(up)) for across, lift in ((-0.17, 0.0), (0.0, -0.028), (0.17, 0.0), (0.0, 0.028))], GLOW)


def clods(skin, ring, count, near, far, size):
    """Broken lumps of earth in a ring."""
    for index in range(count):
        turn = math.tau * index / count + dice.uniform(-0.15, 0.15)
        middle = around(turn, dice.uniform(near, far), dice.uniform(0.0, 0.05))
        big = size * dice.uniform(0.6, 1.25)
        tone = EARTH * dice.uniform(0.7, 1.2)
        rows = [[skin.point(middle + around(math.tau * side / 6 + level, big * wide * dice.uniform(0.8, 1.2), big * up), tone * (0.7 + 0.4 * up), "all") for side in range(6)] for level, (wide, up) in enumerate(((1.0, -0.4), (0.95, 0.25), (0.5, 0.75)))]
        skin.grid(rows, SOIL)
        skin.face(rows[-1], SOIL)


def mound(skin):
    """The swell of earth over its back while it digs, cracked along the top; the front is steeper."""
    rows = []

    for ring in range(9):
        share = ring / 8
        rows.append([])

        for side in range(28):
            turn = math.tau * side / 28
            crack = 0.86 if (side * 5 + ring * 3) % 7 == 0 else 1.0
            far = 0.78 * share * (1 + 0.08 * math.sin(turn * 5 + ring))
            spot = around(turn, far, 0.34 * math.cos(share * math.pi * 0.5) ** 1.3 * crack - 0.05 * share)
            spot[1] = spot[1] * (0.8 if spot[1] < 0 else 1.7)
            rows[-1].append(skin.point(spot, brush.nudge(EARTH * (1.1 - 0.4 * share) if crack == 1.0 else EARTH_DARK, 0.12), "all"))

    skin.grid(rows[::-1], SOIL)
    clods(skin, 0, 12, 0.3, 0.62, 0.11)


def rim(skin):
    """The lip of the hole."""
    rows = [[skin.point(around(math.tau * side / 26, far * (1 + 0.1 * math.sin(side * 2.4)), up * (1 + 0.35 * math.sin(side * 1.7))), brush.nudge(tone, 0.12), "all") for side in range(26)] for far, up, tone in ((0.74, -0.04, EARTH), (0.5, 0.12, EARTH * 1.1), (0.34, 0.16, EARTH * 0.8), (0.27, 0.0, EARTH_DARK), (0.24, -0.25, EARTH_DARK * 0.5))]
    skin.grid(rows, SOIL)
    clods(skin, 0, 15, 0.42, 0.72, 0.1)

    for _ in range(7):  # torn roots
        turn = dice.uniform(0, math.tau)
        root = around(turn, 0.4, 0.08)
        way = around(turn + dice.uniform(-0.8, 0.8), 0.22, dice.uniform(0.1, 0.25))
        skin.tube([root, root + way * 0.6 + vec(0, 0, 0.05), root + way * 1.2], [0.018, 0.012, 0.003], [EARTH_DARK, ROOT, ROOT], "all", SOIL, 5)


def bones():
    made = {"core": (None, vec(0, 0, -0.3), vec(0, 0, 0))}

    for index in range(LINKS):
        made[f"seg{index}"] = (f"seg{index - 1}" if index else "core", vec(0, 0, LINK * index), vec(0, 0, LINK * (index + 1)))

    for index in range(PETALS):
        root = around(math.tau * (index + 0.5) / PETALS, girth(1.0), LONG - 0.02)
        made[f"petal{index}"] = (f"seg{LINKS - 1}", root, root + vec(0, 0, PETAL))

    return made


def looks():
    shine = brush.material(GLOW, 0.4, 0.0, 1.0)
    shine.use_backface_culling = False
    shine.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (1.0, 0.45, 0.1, 1)
    horn, soil = brush.material(PLATE, 0.45), brush.material(SOIL, 0.95)
    horn.use_backface_culling = False

    return {PLATE: horn, FLESH: brush.material(FLESH, 0.42), GLOW: shine, SOIL: soil}


def hang(name, skin, slots, made):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(spot) for spot in skin.points], [], skin.faces)

    for slot in slots:
        mesh.materials.append(made[slot])

    mesh.polygons.foreach_set("material_index", [slots.index(slot) for slot in skin.slots])
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    colors = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    colors.data.foreach_set("color", np.column_stack([np.array(skin.tones), np.ones(len(skin.tones))]).ravel())
    mesh.color_attributes.active_color = colors

    if SOIL in slots:
        shaped = bmesh.new()
        shaped.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(shaped, faces=shaped.faces)
        shaped.to_mesh(mesh)
        shaped.free()

    body = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(body)

    return body


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    made = looks()
    skin = brush.Skin()

    for build in (rings, scutes, plates, petals, throat):
        build(skin)

    data = bpy.data.armatures.new("DelveBones")
    owner = bpy.data.objects.new("Delvemaw", data)
    bpy.context.collection.objects.link(owner)
    bpy.context.view_layer.objects.active = owner
    bpy.ops.object.mode_set(mode="EDIT")

    for name, (parent, head, tail) in bones().items():
        bone = data.edit_bones.new(name)
        bone.head, bone.tail = head, tail

        if parent:
            bone.parent = data.edit_bones[parent]

    bpy.ops.object.mode_set(mode="OBJECT")
    body = hang("DelveSkin", skin, [PLATE, FLESH, GLOW], made)
    groups = {name: body.vertex_groups.new(name=name) for name in bones()}

    for index, weight in enumerate(skin.weights):
        for name, share in weight.items():
            if share > 0.01:
                groups[name].add([index], share, "REPLACE")

    body.parent = owner
    body.modifiers.new("Armature", "ARMATURE").object = owner
    triangles = sum(len(face) - 2 for face in skin.faces)

    for build in (mound, rim):
        piece = brush.Skin()
        build(piece)
        hang(build.__name__, piece, [SOIL], made)
        triangles += sum(len(face) - 2 for face in piece.faces)

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_format="GLB", export_skins=True, export_animations=False, export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    print(f"BUILT delvemaw {triangles} triangles, {len(bones())} bones, {OUTPUT.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
