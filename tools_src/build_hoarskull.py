"""The Hoarskull (Creature.Species.HOARSKULL), the cold that wears a dead wolf's skull: art/creatures/hoarskull/hoarskull.glb.
Loose pieces the game flies itself (features/mobs/hoarskull_model.gd): the skull with lit sockets, its jaw, and three
shards of ice, long, middling and chip, each with its point along +Z (+Y in the game) and its middle at the origin. The
skull looks to -Y here (+Z in the game). Drawn here, no third-party part. Sizes and colours are Claude's, the owner chose
none.

    blender -b --factory-startup -P tools_src/build_hoarskull.py"""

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

OUTPUT = Path(__file__).resolve().parent.parent / "art" / "creatures" / "hoarskull" / "hoarskull.glb"
BONE, ICE, GLOW = "M_HoarBone", "M_HoarIce", "M_HoarGlow"
IVORY, OLD, PIT, TOOTH, FROST, CLEAR, BLUE, DEEP, LIGHT = [brush.linear(tone) for tone in ("CFC6B0", "8C8270", "2A2530", "EDE6D2", "DDF1FA", "A9DBF2", "5FA9DC", "2B5F9A", "9FE6FF")]
dice = random.Random(61)
# y, z of the middle, half width, half height: from the back of the head to the nose.
SPINE = [(0.3, 0.1, 0.05, 0.05), (0.26, 0.11, 0.13, 0.11), (0.16, 0.12, 0.17, 0.14), (0.05, 0.12, 0.175, 0.145), (-0.06, 0.1, 0.165, 0.125), (-0.16, 0.06, 0.125, 0.095), (-0.27, 0.035, 0.095, 0.075), (-0.39, 0.02, 0.08, 0.065), (-0.49, 0.01, 0.07, 0.052), (-0.55, 0.0, 0.04, 0.03)]
SIDES = 20


def ridge(turn, along):
    """The skull is not a tube: a crest on top, cheekbones at the side, flat below."""
    up, out = math.cos(turn), abs(math.sin(turn))

    return 1 + 0.16 * max(0.0, up) ** 6 * (along < 0.5) + 0.3 * math.exp(-((along - 0.42) / 0.1) ** 2) * out ** 5 - 0.25 * max(0.0, -up) ** 2


def skull(skin):
    rows = []

    for index, (y, z, wide, high) in enumerate(SPINE):
        along = index / (len(SPINE) - 1)
        rows.append([])

        for side in range(SIDES):
            turn = math.tau * side / SIDES
            far = ridge(turn, along)
            stain = 0.72 + 0.28 * math.cos(turn) + 0.08 * math.sin(side * 3 + index * 2)
            rows[-1].append(skin.point(vec(math.sin(turn) * wide * far, y, z + math.cos(turn) * high * far), IVORY * stain + OLD * (1 - stain) * 0.6 + FROST * 0.25 * max(0.0, math.cos(turn)) ** 2, "all"))

    skin.grid(rows, BONE)
    skin.face(rows[0][::-1], BONE)
    skin.face(rows[-1], BONE)

    for side in (-1, 1):
        socket(skin, vec(0.105 * side, -0.115, 0.135), unit(vec(0.75 * side, -0.72, 0.35)), 0.062)
        pit(skin, vec(0.028 * side, -0.535, 0.032), unit(vec(0.3 * side, -1, 0.5)), 0.022)
        skin.tube([vec(0.06 * side, 0.2, 0.2), vec(0.13 * side, 0.27, 0.3), vec(0.17 * side, 0.36, 0.37), vec(0.18 * side, 0.46, 0.41)], [0.04, 0.034, 0.02, 0.003], [FROST * 0.7, CLEAR, FROST, FROST], "all", ICE, 6)  # horns of ice
        bow = [vec(0.13 * side, 0.12, 0.05), vec(0.205 * side, 0.03, 0.03), vec(0.195 * side, -0.07, 0.04), vec(0.12 * side, -0.15, 0.035)]
        skin.tube(bow, [0.022, 0.025, 0.024, 0.02], IVORY * 0.85, "all", BONE, 7)

        for step in range(6):  # upper teeth; the second is the fang
            y = -0.5 + step * 0.055
            long = 0.125 if step == 1 else 0.05 - step * 0.004
            root = vec((0.052 + step * 0.009) * side, y, -0.035 + step * 0.004)
            skin.tube([root + vec(0, 0, 0.02), root - vec(0, 0.004, long * 0.6), root + vec(0, 0.012 if step == 1 else 0, -long)], [0.017, 0.012, 0.002], [OLD, TOOTH, TOOTH], "all", BONE, 6)

    for step in range(5):  # frost needles along the crest
        root = vec(0, 0.24 - step * 0.075, 0.26 - 0.012 * step * step)
        skin.tube([root, root + vec(0, 0.03, 0.06), root + vec(0, 0.07, 0.13 - step * 0.016)], [0.024, 0.016, 0.002], [CLEAR, CLEAR, FROST], "all", ICE, 5)


def ring_on(way, spot, size):
    side = unit(np.cross(way, vec(0, 0, 1)))
    up = np.cross(side, way)

    return [spot + side * math.cos(math.tau * step / 12) * size + up * math.sin(math.tau * step / 12) * size * 0.8 for step in range(12)]


def socket(skin, spot, way, size):
    """A dark pit with a light floating in it."""
    rows = [[skin.point(at, tone, "all") for at in ring_on(way, spot + way * lift, size * wide)] for lift, wide, tone in ((-0.01, 1.25, IVORY * 0.6), (0.018, 1.02, OLD * 0.5), (0.008, 0.8, PIT), (0.0, 0.3, PIT * 0.4))]
    skin.grid(rows, BONE)
    skin.face(rows[-1], BONE)
    rows = [[skin.point(at, LIGHT, "all") for at in ring_on(way, spot + way * lift, size * wide)] for lift, wide in ((0.012, 0.3), (0.026, 0.46), (0.042, 0.2))]
    skin.grid(rows, GLOW)
    skin.face(rows[-1], GLOW)


def pit(skin, spot, way, size):
    skin.face([skin.point(at, PIT * 0.5, "all") for at in ring_on(way, spot, size)], BONE)


def jaw(skin):
    """Hinged at the origin, reaching ahead."""
    for side in (-1, 1):
        line = [vec(0.13 * side, 0.02, 0.05), vec(0.135 * side, -0.02, -0.03), vec(0.11 * side, -0.16, -0.06), vec(0.075 * side, -0.32, -0.055), vec(0.035 * side, -0.45, -0.045), vec(0.0, -0.49, -0.04)]
        skin.tube(line, [0.022, 0.034, 0.03, 0.026, 0.024, 0.022], [OLD, IVORY * 0.9, IVORY * 0.85, IVORY * 0.9, IVORY, IVORY], "all", BONE, 8)

        for step in range(5):
            root = vec((0.034 + step * 0.015) * side, -0.45 + step * 0.06, -0.03)
            long = 0.1 if step == 0 else 0.045
            skin.tube([root, root + vec(0, -0.004, long * 0.6), root + vec(0, 0.01, long)], [0.015, 0.011, 0.002], [OLD, TOOTH, TOOTH], "all", BONE, 6)


def shard(skin, long, wide, sides, crooked):
    """A crystal: six uneven faces, a long point ahead and a broken foot."""
    turns = [math.tau * (side + dice.uniform(-0.2, 0.2)) / sides for side in range(sides)]
    rows = []

    for share, girth, tone in ((-0.5, 0.35, DEEP), (-0.36, 0.85, BLUE), (0.08, 1.0, CLEAR), (0.3, 0.62, CLEAR)):
        lean = vec(math.sin(share * 5) * crooked, math.cos(share * 4) * crooked, 0)
        rows.append([skin.point(lean + vec(math.cos(turn) * wide * girth * dice.uniform(0.85, 1.12), math.sin(turn) * wide * girth * dice.uniform(0.85, 1.12), long * share + dice.uniform(-0.03, 0.03) * long), tone * dice.uniform(0.85, 1.15), "all") for turn in turns])

    skin.grid(rows, ICE)
    tip, foot = skin.point(vec(0, 0, long * 0.5), FROST, "all"), skin.point(vec(0, 0, -long * 0.5), DEEP, "all")

    for side in range(sides):
        after = (side + 1) % sides
        skin.face((rows[-1][side], rows[-1][after], tip), ICE)
        skin.face((rows[0][after], rows[0][side], foot), ICE)


def shard_long(skin):
    shard(skin, 0.95, 0.105, 6, 0.012)


def shard_mid(skin):
    shard(skin, 0.52, 0.085, 6, 0.01)
    shard(skin, 0.3, 0.05, 5, 0.05)


def shard_chip(skin):
    shard(skin, 0.24, 0.05, 5, 0.006)


def looks():
    ice = brush.material(ICE, 0.08, 0.0, 1.0)
    ice.surface_render_method = "BLENDED"
    shader = ice.node_tree.nodes["Principled BSDF"]
    shader.inputs["Alpha"].default_value = 0.86
    shader.inputs["Emission Color"].default_value = (0.1, 0.32, 0.55, 1)
    shine = brush.material(GLOW, 0.4, 0.0, 1.0)
    shine.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (0.3, 0.8, 1.0, 1)

    return [brush.material(BONE, 0.7), ice, shine]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    made = looks()
    slots = [BONE, ICE, GLOW]
    total = 0

    for build in (skull, jaw, shard_long, shard_mid, shard_chip):
        skin = brush.Skin()
        build(skin)
        mesh = bpy.data.meshes.new(build.__name__)
        mesh.from_pydata([tuple(spot) for spot in skin.points], [], skin.faces)

        for look in made:
            mesh.materials.append(look)

        mesh.polygons.foreach_set("material_index", [slots.index(slot) for slot in skin.slots])
        mesh.polygons.foreach_set("use_smooth", [slot != ICE for slot in skin.slots])
        colors = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        colors.data.foreach_set("color", np.column_stack([np.array(skin.tones), np.ones(len(skin.tones))]).ravel())
        mesh.color_attributes.active_color = colors
        shaped = bmesh.new()
        shaped.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(shaped, faces=shaped.faces)
        shaped.to_mesh(mesh)
        shaped.free()
        bpy.context.collection.objects.link(bpy.data.objects.new(build.__name__, mesh))
        total += sum(len(face) - 2 for face in skin.faces)

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    print(f"BUILT hoarskull {total} triangles, {OUTPUT.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
