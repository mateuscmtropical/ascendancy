"""The Murkcap (Creature.Species.MURKCAP), the mushroom of the flooded cells that pulled up its roots:
art/creatures/murkcap/murkcap.glb. One skin on bones the game moves itself (features/mobs/murkcap_model.gd): a stalk of
three links with the face, a wide warty cap with lit gills under it, and six roots, each a chain hanging straight down at
rest. It looks to -Y here (+Z in the game), the foot of the stalk at the origin. Drawn here, no third-party part. Sizes
and colours are Claude's, the owner chose none.

    blender -b --factory-startup -P tools_src/build_murkcap.py"""

import math
import random
import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

import build_roc as brush  # noqa: E402
from build_brinebell import chain_weight  # noqa: E402
from roc_pose import unit, vec  # noqa: E402

OUTPUT = Path(__file__).resolve().parent.parent / "art" / "creatures" / "murkcap" / "murkcap.glb"
CAP, FLESH, GLOW = "M_MurkCap", "M_MurkFlesh", "M_MurkGlow"
RUST, EMBER, UMBER, WART, PALE, STEM, STEM_DARK, INK, LIGHT, BARK, BARK_DARK, MOSS = [
    brush.linear(tone) for tone in ("A8431F", "D9772B", "4A2415", "F0D9A8", "E8D2A6", "C9A878", "6B5138", "1C1310", "FFC24A", "6A4B33", "34241A", "4F6B2C")
]
LINKS, LINK = 3, 0.21
ROOTS, ROOT_LINKS, ROOT = 6, 3, 0.27
TOP = LINKS * LINK
RADIUS, HIGH = 0.68, 0.46
SIDES = 36
dice = random.Random(83)


def around(turn, far, up):
    return vec(math.sin(turn) * far, -math.cos(turn) * far, up)


def stalk_weight(up):
    at = min(max(up / LINK, 0.0), LINKS - 0.001)
    index, inside = int(at), at - int(at)

    if inside > 0.6 and index + 1 < LINKS:
        return {f"stalk{index}": 1 - (inside - 0.6) / 0.8, f"stalk{index + 1}": (inside - 0.6) / 0.8}

    if inside < 0.4 and index > 0:
        return {f"stalk{index}": 0.5 + inside / 0.8, f"stalk{index - 1}": 0.5 - inside / 0.8}

    return {f"stalk{index}": 1.0}


def stalk(skin):
    """A fat, streaked stem, with the ragged skirt mushrooms keep under the cap."""
    rows = []

    for step in range(13):
        share = step / 12
        far = 0.27 - 0.1 * share + 0.03 * math.exp(-((share - 0.05) / 0.12) ** 2)
        rows.append([skin.point(around(math.tau * side / 18, far * (1 + 0.05 * math.sin(side * 3)), share * (TOP + 0.05)), (STEM if side % 3 else STEM_DARK * 1.4) * (0.55 + 0.5 * share), stalk_weight(share * TOP)) for side in range(18)])

    skin.grid(rows, FLESH)
    skin.face(rows[0][::-1], FLESH)
    skirt = [[skin.point(around(math.tau * side / 24, far, up - (0.05 if side % 2 else 0) * ragged), tone, stalk_weight(up)) for side in range(24)] for far, up, ragged, tone in ((0.2, 0.52, 0, PALE), (0.27, 0.46, 0, PALE * 0.9), (0.31, 0.38, 1, STEM))]
    skin.grid(skirt, FLESH)
    face(skin)


def on_stalk(turn, up, off):
    return around(turn, 0.27 - 0.1 * up / TOP + off, up)


def face(skin):
    """Two deep slanted eyes with a spark in each, and a wide crooked mouth."""
    weight = stalk_weight(0.3)

    for side in (-1, 1):
        for size, off, tone, slot in ((1.0, 0.012, INK, FLESH), (0.42, 0.024, LIGHT, GLOW)):
            skin.face([skin.point(on_stalk(0.4 * side + math.cos(math.tau * step / 12) * 0.24 * size, 0.31 + math.sin(math.tau * step / 12) * 0.062 * size + math.cos(math.tau * step / 12) * 0.03 * side * size, off), tone, weight) for step in range(12)], slot)

    top = [on_stalk(across * 0.62, 0.185 + 0.03 * across * across + 0.008 * math.sin(across * 9), 0.014) for across in np.linspace(-1, 1, 11)]
    low = [on_stalk(across * 0.62, 0.17 + 0.045 * across * across - 0.045 * (1 - across * across), 0.014) for across in np.linspace(-1, 1, 11)]
    skin.grid([[skin.point(spot, INK, weight) for spot in top], [skin.point(spot, INK * 0.7, weight) for spot in low]], FLESH, False)

    for index in range(1, 10, 2):
        root = top[index]
        skin.tube([root, root + vec(0, -0.012, -0.026), root + vec(0, -0.008, -0.05)], [0.012, 0.009, 0.001], PALE, weight, FLESH, 5)


def cap(skin):
    """Domed, with a rolled lip, wart rings and moss on the crown; gills like spokes below."""
    rows = []

    for ring in range(1, 14):
        share = ring / 13
        angle = share * math.pi * 0.54
        rows.append([])

        for side in range(SIDES):
            turn = math.tau * side / SIDES
            far = math.sin(angle) ** 0.85 * RADIUS * (1 + 0.035 * math.sin(turn * 7) * share)
            up = TOP + math.cos(angle) * HIGH + 0.03 * math.sin(turn * 4 + ring) * share
            tone = EMBER * (1 - share) + RUST * share if (side // 3 + ring // 3) % 2 else RUST * (1 - share * 0.4)
            tone = tone * 0.45 + UMBER * 0.6 if share > 0.9 else tone

            if share < 0.42 and math.sin(turn * 3 + ring) > 0.1:
                tone = MOSS * (0.7 + 0.4 * share)

            rows[-1].append(skin.point(around(turn, far, up), brush.nudge(tone, 0.06), "cap"))

    crown = skin.point(vec(0, 0, TOP + HIGH), MOSS, "cap")
    skin.grid(rows, CAP)

    for side in range(SIDES):
        skin.face((crown, rows[0][side], rows[0][(side + 1) % SIDES]), CAP)

    lip = [skin.point(around(math.tau * side / SIDES, RADIUS * 0.9, TOP - 0.055), UMBER, "cap") for side in range(SIDES)]
    skin.grid([rows[-1], lip], CAP)
    count = 40
    ridges = [[], []]

    for side in range(count * 2):  # the gills: dark ridges with light between them
        turn = math.tau * side / (count * 2)
        ridge = side % 2
        ridges[0].append(skin.point(around(turn, RADIUS * 0.9, TOP - 0.055 - 0.02 * ridge), PALE * 0.7 if ridge else LIGHT, "cap"))
        ridges[1].append(skin.point(around(turn, 0.15, TOP + 0.05 - 0.06 * ridge), PALE * 0.6 if ridge else LIGHT, "cap"))

    skin.grid(ridges, GLOW)

    for ring, number, size in ((0.32, 5, 0.075), (0.58, 9, 0.065), (0.8, 13, 0.05)):
        for index in range(number):
            turn = math.tau * (index + dice.uniform(-0.25, 0.25)) / number
            angle = ring * math.pi * 0.54
            root = around(turn, math.sin(angle) ** 0.85 * RADIUS, TOP + math.cos(angle) * HIGH)
            wart(skin, root, unit(around(turn, math.sin(angle), math.cos(angle) + 0.15)), size * dice.uniform(0.7, 1.25))


def wart(skin, root, way, size):
    side = unit(np.cross(way, vec(0.1, 0.2, 1)))
    over = np.cross(way, side)
    rows = [[skin.point(root + (side * math.cos(math.tau * step / 7) + over * math.sin(math.tau * step / 7)) * size * wide + way * size * up, WART * tone, "cap") for step in range(7)] for wide, up, tone in ((1.05, -0.2, 0.6), (0.95, 0.3, 0.85), (0.5, 0.65, 1.0))]
    skin.grid(rows, CAP)
    skin.face(rows[-1], CAP)


def root_at(index):
    return around(math.tau * (index + 0.5) / ROOTS, 0.2, 0.05)


def roots(skin):
    for index in range(ROOTS):
        name, root, long = f"root{index}_", root_at(index), ROOT_LINKS * ROOT
        line, radii, tones, weights = [], [], [], []

        for step in range(13):
            share = step / 12
            line.append(root - vec(0, 0, long * share))
            radii.append(0.082 * (1 - share) ** 0.8 + 0.014 + 0.008 * (step % 3 == 1))
            tones.append(BARK * (1 - 0.3 * share) if step % 3 else BARK_DARK)
            weight = chain_weight(f"root{index}", ROOT_LINKS, ROOT, long * share)
            weights.append(weight)

        skin.tube(line, radii, tones, weights, FLESH, 8)

        for hair in range(5):  # rootlets
            share = 0.35 + hair * 0.13
            start = root - vec(0, 0, long * share)
            way = unit(vec(math.sin(hair * 2.4 + index), math.cos(hair * 2.4 + index), -0.5))
            skin.tube([start, start + way * 0.07, start + way * 0.12 + vec(0, 0, -0.04)], [0.014, 0.009, 0.002], BARK_DARK, chain_weight(f"root{index}", ROOT_LINKS, ROOT, long * share), FLESH, 4)


def bones():
    made = {"core": (None, vec(0, 0, -0.2), vec(0, 0, 0))}

    for index in range(LINKS):
        made[f"stalk{index}"] = (f"stalk{index - 1}" if index else "core", vec(0, 0, LINK * index), vec(0, 0, LINK * (index + 1)))

    made["cap"] = (f"stalk{LINKS - 1}", vec(0, 0, TOP), vec(0, 0, TOP + 0.3))

    for index in range(ROOTS):
        for step in range(ROOT_LINKS):
            head = root_at(index) - vec(0, 0, ROOT * step)
            made[f"root{index}_{step}"] = (f"root{index}_{step - 1}" if step else "core", head, head - vec(0, 0, ROOT))

    return made


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    skin = brush.Skin()

    for build in (stalk, cap, roots):
        build(skin)

    data = bpy.data.armatures.new("MurkBones")
    owner = bpy.data.objects.new("Murkcap", data)
    bpy.context.collection.objects.link(owner)
    bpy.context.view_layer.objects.active = owner
    bpy.ops.object.mode_set(mode="EDIT")

    for name, (parent, head, tail) in bones().items():
        bone = data.edit_bones.new(name)
        bone.head, bone.tail = head, tail

        if parent:
            bone.parent = data.edit_bones[parent]

    bpy.ops.object.mode_set(mode="OBJECT")
    mesh = bpy.data.meshes.new("MurkSkin")
    mesh.from_pydata([tuple(spot) for spot in skin.points], [], skin.faces)
    shine = brush.material(GLOW, 0.5, 0.0, 1.0)
    shine.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (1.0, 0.5, 0.1, 1)
    looks = {CAP: brush.material(CAP, 0.4), FLESH: brush.material(FLESH, 0.8), GLOW: shine}
    slots = list(looks)

    for look in looks.values():
        look.use_backface_culling = False
        mesh.materials.append(look)

    mesh.polygons.foreach_set("material_index", [slots.index(slot) for slot in skin.slots])
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    colors = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    colors.data.foreach_set("color", np.column_stack([np.array(skin.tones), np.ones(len(skin.tones))]).ravel())
    mesh.color_attributes.active_color = colors
    body = bpy.data.objects.new("MurkSkin", mesh)
    bpy.context.collection.objects.link(body)
    groups = {name: body.vertex_groups.new(name=name) for name in bones()}

    for index, weight in enumerate(skin.weights):
        for name, share in weight.items():
            if share > 0.01:
                groups[name].add([index], share, "REPLACE")

    body.parent = owner
    body.modifiers.new("Armature", "ARMATURE").object = owner
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_format="GLB", export_skins=True, export_animations=False, export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    triangles = sum(len(face) - 2 for face in skin.faces)
    print(f"BUILT murkcap {triangles} triangles, {len(bones())} bones, {OUTPUT.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
