"""The Brinebell (Creature.Species.BRINEBELL), the drifting jelly of the sunken temple: art/creatures/brinebell/brinebell.glb.
One skin with bones the game moves itself (features/mobs/brinebell_model.gd): the clear bell with its ribs and two eye marks,
the four-lobed lantern inside it, four frilled arms and eight stinging tentacles, each a chain of bones hanging straight
down at rest. It looks to -Y here (+Z in the game), the mouth of the bell at the origin. Drawn here, no third-party part.
Sizes and colours are Claude's, the owner chose none.

    blender -b --factory-startup -P tools_src/build_brinebell.py"""

import math
import random
import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

import build_roc as brush  # noqa: E402
from roc_pose import vec  # noqa: E402

OUTPUT = Path(__file__).resolve().parent.parent / "art" / "creatures" / "brinebell" / "brinebell.glb"
BELL, FLESH, GLOW = "M_BrineBell", "M_BrineFlesh", "M_BrineGlow"
DEEP, SEA, FOAM, ROSE, BLUSH, LIGHT, INK = [brush.linear(tone) for tone in ("17395C", "2F7F9E", "BDEBE6", "C4567F", "F0B6C0", "7DF5E0", "10202E")]
RADIUS, HIGH = 0.56, 0.6
SIDES, RINGS = 48, 14
TENTACLES, LINKS, LINK = 8, 4, 0.3
ARMS, ARM_LINKS, ARM_LINK = 4, 2, 0.34
dice = random.Random(17)


def profile(share):
    """Radius and height of the bell from its crown (0) to its lip (1): round above, flared at the lip."""
    angle = share * math.pi * 0.5
    out = math.sin(angle) ** 0.86 * RADIUS * (1.0 - 0.1 * math.exp(-((share - 0.86) / 0.07) ** 2))

    return out, math.cos(angle) ** 0.9 * HIGH if share < 1 else 0.0


def bell(skin):
    """The clear outside, ribbed, its lip cut in sixteen lobes; two dark eye marks look ahead."""
    rows = []

    for ring in range(1, RINGS + 1):
        share = ring / RINGS
        out, up = profile(share)
        rows.append([])

        for side in range(SIDES):
            turn = math.tau * side / SIDES
            lobe = abs(math.cos(turn * 8))
            rib = math.cos(turn * 16) * 0.5 + 0.5
            far = out * (1 + 0.02 * rib * math.sin(share * math.pi)) * (1 + 0.05 * lobe * (share > 0.95))
            low = up - (0.075 * lobe if share > 0.99 else 0.0)
            tone = DEEP * (1 - share) + SEA * share + FOAM * 0.35 * max(0.0, share - 0.8) * 5
            tone = tone * (0.72 + 0.5 * rib)

            if math.sin(turn * 5 + ring * 2.3) * math.sin(ring * 1.7 + turn * 3) > 0.55:
                tone = tone * 0.5 + ROSE * 0.6

            lip = max(0.0, (share - 0.55) / 0.45)
            rows[-1].append(skin.point(vec(math.sin(turn) * far, -math.cos(turn) * far, low), tone, {"bell": 1 - lip, "lip": lip} if lip > 0 else "bell"))

    crown = skin.point(vec(0, 0, HIGH), DEEP * 1.4, "bell")
    skin.grid(rows, BELL)

    for side in range(SIDES):
        skin.face((crown, rows[0][side], rows[0][(side + 1) % SIDES]), BELL)

    # The inside of the lip, so the mouth is not a paper edge.
    under = []

    for ring, (far, up) in enumerate(((0.94, 0.0), (0.72, 0.1), (0.4, 0.16), (0.1, 0.17))):
        under.append([skin.point(vec(math.sin(math.tau * side / SIDES) * RADIUS * far, -math.cos(math.tau * side / SIDES) * RADIUS * far, up), DEEP * (0.7 + 0.2 * ring), "lip" if ring < 2 else "bell") for side in range(SIDES)])

    skin.grid(under[::-1], BELL)

    for side in (-1, 1):
        eye(skin, side)


def on_bell(turn, share, off=0.012):
    out, up = profile(share)

    return vec(math.sin(turn) * (out + off), -math.cos(turn) * (out + off), up + off * 0.5)


def eye(skin, side):
    """A leaning almond of ink with a bright slit: how one tells which way it looks."""
    middle_turn, middle_share = 0.42 * side, 0.6
    rings = []

    for size in (1.0, 0.62):
        rings.append([])

        for step in range(16):
            angle = math.tau * step / 16
            wide, tall = math.cos(angle) * 0.2 * size, math.sin(angle) * abs(math.sin(angle)) ** 0.4 * 0.1 * size
            tilt = -0.42 * side
            across, along = wide * math.cos(tilt) - tall * math.sin(tilt), wide * math.sin(tilt) + tall * math.cos(tilt)
            rings[-1].append(skin.point(on_bell(middle_turn + across, middle_share - along, 0.012 + 0.012 * (1 - size)), INK, "bell"))

    skin.grid(rings, FLESH)
    slit = [skin.point(on_bell(middle_turn + math.cos(math.tau * step / 16) * 0.105, middle_share - math.sin(math.tau * step / 16) * 0.05 - math.cos(math.tau * step / 16) * 0.045 * -side, 0.024), LIGHT, "bell") for step in range(16)]
    skin.face(rings[1], FLESH)
    skin.face(slit, GLOW)


def lantern(skin):
    """Four lobes that shine through the bell, on a dark stalk."""
    for lobe in range(4):
        turn = math.tau * (lobe + 0.5) / 4
        middle = vec(math.sin(turn) * 0.17, -math.cos(turn) * 0.17, 0.27)
        rows = []

        for ring in range(1, 7):
            angle = math.pi * ring / 7
            rows.append([skin.point(middle + vec(math.cos(math.tau * step / 12) * math.sin(angle) * 0.125, math.sin(math.tau * step / 12) * math.sin(angle) * 0.125, math.cos(angle) * 0.085), LIGHT * (0.8 + 0.2 * math.cos(angle)), "bell") for step in range(12)])

        skin.grid(rows, GLOW)
        skin.face(rows[0][::-1], GLOW)
        skin.face(rows[-1], GLOW)

    skin.tube([vec(0, 0, 0.42), vec(0, 0, 0.25), vec(0, 0, 0.08), vec(0, 0, -0.06)], [0.07, 0.1, 0.12, 0.07], [ROSE * 0.6, ROSE * 0.8, ROSE, BLUSH], "bell", FLESH, 12)


def chain_weight(name, links, link, down):
    """Who moves a point this far down a chain: the bone it lies on, shared near the joints."""
    at = min(down / link, links - 0.001)
    index = int(at)
    inside = at - index
    weight = {f"{name}_{index}": 1.0}

    if inside > 0.7 and index + 1 < links:
        weight = {f"{name}_{index}": 1 - (inside - 0.7) / 0.6, f"{name}_{index + 1}": (inside - 0.7) / 0.6}
    elif inside < 0.3 and index > 0:
        weight = {f"{name}_{index}": 0.5 + inside / 0.6, f"{name}_{index - 1}": 0.5 - inside / 0.6}

    return weight


def tentacle_root(index):
    turn = math.tau * (index + 0.5) / TENTACLES

    return vec(math.sin(turn) * RADIUS * 0.9, -math.cos(turn) * RADIUS * 0.9, 0.0)


def arm_root(index):
    turn = math.tau * index / ARMS

    return vec(math.sin(turn) * 0.13, -math.cos(turn) * 0.13, -0.02)


def tentacle(skin, index):
    name, root, long = f"sting{index}", tentacle_root(index), LINKS * LINK
    line, radii, tones, weights = [], [], [], []

    for step in range(21):
        share = step / 20
        line.append(root - vec(0, 0, long * share))
        radii.append((0.034 * (1 - share) + 0.012) * (1.25 if step % 2 else 0.85))
        tones.append(SEA * (1 - share) + BLUSH * share if step % 2 else DEEP * (1 - share) + ROSE * share)
        weights.append(chain_weight(name, LINKS, LINK, long * share))

    skin.tube(line, radii, tones, weights, FLESH, 7)
    end = line[-1]
    rows = [[skin.point(end + vec(math.cos(math.tau * step / 8) * out, math.sin(math.tau * step / 8) * out, up), LIGHT, f"{name}_{LINKS - 1}") for step in range(8)] for out, up in ((0.02, 0.05), (0.045, 0.01), (0.04, -0.04), (0.008, -0.11))]
    skin.grid(rows, GLOW)
    skin.face(rows[-1], GLOW)


def frilled_arm(skin, index):
    """A ribbon with a ruffled edge, folded along its middle."""
    name, root, long = f"arm{index}", arm_root(index), ARM_LINKS * ARM_LINK
    out = vec(math.sin(math.tau * index / ARMS), -math.cos(math.tau * index / ARMS), 0)
    side = vec(-out[1], out[0], 0)
    rows = []

    for step in range(25):
        share = step / 24
        wide = 0.13 * math.sin(math.pi * min(share * 0.9 + 0.12, 1.0)) + 0.015
        wave = math.sin(share * 34 + index)
        middle = root - vec(0, 0, long * share)
        weight = chain_weight(name, ARM_LINKS, ARM_LINK, long * share)
        tone = ROSE * (1 - share) + BLUSH * share
        rows.append([skin.point(middle + side * wide * way + out * (0.05 * wave * abs(way) * (1 if way > 0 else -1) + 0.03 * (1 - abs(way))), tone * (0.65 + 0.35 * abs(way)) + FOAM * 0.25 * (abs(way) > 0.9), weight) for way in (-1.0, -0.5, 0.0, 0.5, 1.0)])

    skin.grid(rows, FLESH, False)


def bones():
    """name -> (parent, head, tail); the chains hang from "core", which nothing squeezes."""
    made = {"core": (None, vec(0, 0, 0), vec(0, 0, 0.2)), "bell": ("core", vec(0, 0, 0), vec(0, 0, 0.3)), "lip": ("core", vec(0, 0, 0), vec(0, 0, 0.3))}

    for count, links, link, tag, root_of in ((TENTACLES, LINKS, LINK, "sting", tentacle_root), (ARMS, ARM_LINKS, ARM_LINK, "arm", arm_root)):
        for index in range(count):
            for step in range(links):
                head = root_of(index) - vec(0, 0, link * step)
                made[f"{tag}{index}_{step}"] = (f"{tag}{index}_{step - 1}" if step else "core", head, head - vec(0, 0, link))

    return made


def looks():
    clear = brush.material(BELL, 0.12)
    clear.surface_render_method = "BLENDED"
    clear.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = 0.62
    flesh = brush.material(FLESH, 0.4)
    flesh.use_backface_culling = False
    shine = brush.material(GLOW, 0.4, 0.0, 1.0)
    shine.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (0.16, 0.9, 0.78, 1)

    return [flesh, shine, clear]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    skin = brush.Skin()
    lantern(skin)

    for index in range(ARMS):
        frilled_arm(skin, index)

    for index in range(TENTACLES):
        tentacle(skin, index)

    bell(skin)
    data = bpy.data.armatures.new("BrineBones")
    owner = bpy.data.objects.new("Brinebell", data)
    bpy.context.collection.objects.link(owner)
    bpy.context.view_layer.objects.active = owner
    bpy.ops.object.mode_set(mode="EDIT")

    for name, (parent, head, tail) in bones().items():
        bone = data.edit_bones.new(name)
        bone.head, bone.tail = head, tail

        if parent:
            bone.parent = data.edit_bones[parent]

    bpy.ops.object.mode_set(mode="OBJECT")
    mesh = bpy.data.meshes.new("BrineSkin")
    mesh.from_pydata([tuple(spot) for spot in skin.points], [], skin.faces)
    slots = [FLESH, GLOW, BELL]

    for look in looks():
        mesh.materials.append(look)

    mesh.polygons.foreach_set("material_index", [slots.index(slot) for slot in skin.slots])
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    colors = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    colors.data.foreach_set("color", np.column_stack([np.array(skin.tones), np.ones(len(skin.tones))]).ravel())
    mesh.color_attributes.active_color = colors
    body = bpy.data.objects.new("BrineSkin", mesh)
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
    print(f"BUILT brinebell {triangles} triangles, {len(bones())} bones, {OUTPUT.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
