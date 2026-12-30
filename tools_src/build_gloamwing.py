"""The Gloamwing (Creature.Species.GLOAMWING), the cave moth whose wings shine: art/creatures/gloamwing/gloamwing.glb.
Loose pieces the game moves itself (features/mobs/gloamwing_model.gd): a fore wing and a hind wing of the left side (the
right one is mirrored there), the furry chest with the head, the belly with its lantern, and one hooked leg. She looks to
-Y here (+Z in the game), the root of the wings at the origin. Drawn here, no third-party part. Sizes and colours are
Claude's, the owner chose none.

    blender -b --factory-startup -P tools_src/build_gloamwing.py"""

import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

import build_roc as brush  # noqa: E402
from build_shelltick import dome  # noqa: E402
from roc_pose import unit, vec  # noqa: E402

OUTPUT = Path(__file__).resolve().parent.parent / "art" / "creatures" / "gloamwing" / "gloamwing.glb"
GLOW = "M_GloamGlow"
NIGHT, PLUM, LILAC, PALE, FUR, FUR_DARK, CHITIN, LIGHT = [brush.linear(tone) for tone in ("1E1B3A", "4A2F6B", "8D7BC4", "D9CDF2", "C9BEDD", "4B4468", "2A2436", "5FF2DC")]
dice = random.Random(5)
SPAN, CHORD = 26, 16


def wing(skin, long, lead, chord, spot, ring, scallops, tail=0.0):
    """A membrane out along +X. lead(u): how far ahead its front edge is; chord(u): how deep it is; spot: (u, v) of the eye."""
    rows = []

    for step in range(SPAN + 1):
        u = step / SPAN
        rows.append([])

        for cross in range(CHORD + 1):
            v = cross / CHORD
            deep = chord(u) * (1 + 0.07 * math.cos(u * math.tau * scallops) * v)
            x = long * u * (1 - 0.1 * v * v)
            y = -lead(u) + deep * v + tail * max(0.0, 1 - abs(u - 0.62) / 0.14) * v ** 4
            off = math.hypot((x - long * spot[0]) / ring, (y - (-lead(spot[0]) + chord(spot[0]) * spot[1])) / ring)
            vein = abs(math.sin(u * 0.5 * math.pi * 7 + v * 1.2)) < 0.16
            tone = NIGHT * (1 - u * 0.5) + PLUM * u * 0.8

            if v > 0.86 or u > 0.95:
                tone = LILAC * 0.9 if (step + cross) % 3 else PALE

            if vein:
                tone = LILAC * 0.7

            if off < 1.35:
                tone = PALE * 0.8 if off > 1.0 else (LIGHT if off > 0.5 else NIGHT * 0.3)

            lift = 0.05 * math.sin(u * math.pi) * math.sin(v * math.pi) + 0.01 * vein
            rows[-1].append((skin.point(vec(x, y, lift), tone, "all"), off, vein, u, v))

    for first, second in zip(rows, rows[1:]):
        for cross in range(CHORD):
            corners = (first[cross], first[cross + 1], second[cross + 1], second[cross])
            off = sum(corner[1] for corner in corners) / 4
            u, v = corners[0][3], corners[0][4]
            shines = 0.5 < off < 1.0 or (sum(corner[2] for corner in corners) >= 3 and 0.25 < u < 0.9 and v < 0.8)
            skin.face([corner[0] for corner in corners], GLOW if shines else brush.FEATHER)


def fore_wing(skin):
    wing(skin, 1.12, lambda u: 0.1 + 0.4 * math.sin(u * 1.75) ** 1.4, lambda u: 0.26 + 0.42 * math.sin(math.pi * min(u * 0.8 + 0.12, 1.0)), (0.66, 0.5), 0.13, 5)


def hind_wing(skin):
    wing(skin, 0.82, lambda u: 0.02 + 0.1 * u, lambda u: 0.2 + 0.5 * math.sin(math.pi * min(u * 0.75 + 0.14, 1.0)), (0.55, 0.62), 0.09, 4, 0.34)


def chest(skin):
    dome(skin, 0.15, 0.24, 0.15, 9, 16, lambda up, turn: FUR * (0.75 + 0.35 * up), 0.0, 0.06, 0.95)

    for _ in range(90):  # a collar of fur
        turn, up = dice.uniform(0, math.tau), dice.uniform(-0.5, 1.0)
        out = vec(math.cos(turn) * 0.13 * math.sqrt(1 - up * up * 0.8), dice.uniform(-0.17, 0.12), up * 0.13)
        skin.feather(out, unit(out * vec(1, 0.3, 1) + vec(0, 0.12, 0)), unit(out + vec(0.01, 0.2, 0)), dice.uniform(0.08, 0.14), 0.045, "all", lambda along, side: FUR * (0.7 + 0.5 * along) if along > 0.3 else FUR_DARK, 3, 0.2)

    skin.tube([vec(0, -0.18, 0.02), vec(0, -0.27, 0.01), vec(0, -0.34, -0.02)], [0.1, 0.105, 0.05], [FUR, FUR_DARK, CHITIN], "all", brush.HARD, 10)

    for side in (-1, 1):
        dome_at = vec(0.085 * side, -0.29, 0.03)
        rows = [[skin.point(dome_at + vec(math.cos(math.tau * index / 10) * math.sin(angle), math.sin(math.tau * index / 10) * math.sin(angle), math.cos(angle)) * 0.055, LIGHT, "all") for index in range(10)] for angle in (0.35, 0.8, 1.3, 1.9, 2.6)]
        skin.grid(rows, GLOW)
        skin.face(rows[0], GLOW)
        line = [vec(0.04 * side, -0.31, 0.08), vec(0.12 * side, -0.42, 0.2), vec(0.26 * side, -0.5, 0.26), vec(0.38 * side, -0.5, 0.24)]
        skin.tube(line, [0.012, 0.01, 0.008, 0.003], PALE, "all", brush.HARD, 5)

        for share in range(12):  # combs of the antenna
            at = share / 11 * 2.999
            spot = line[int(at)] + (line[int(at) + 1] - line[int(at)]) * (at % 1)

            for way in (-1, 1):
                skin.feather(spot, vec(0.3 * side, way * 0.9, 0.2), vec(0, 0, 1), 0.1 * (1 - share / 16), 0.018, "all", lambda along, _: PALE * (0.6 + 0.4 * along), 2)

    skin.tube([vec(0, -0.33, -0.04), vec(0, -0.4, -0.1), vec(0, -0.36, -0.17), vec(0, -0.31, -0.13)], [0.018, 0.014, 0.01, 0.004], CHITIN * 2, "all", brush.HARD, 6)


def belly(skin):
    """Hangs back from the chest, in rings; the last ones are the lantern."""
    line = [vec(0, 0.02 + 0.085 * step, -0.02 - 0.004 * step * step) for step in range(8)]
    radii = [0.09, 0.125, 0.135, 0.13, 0.115, 0.095, 0.065, 0.02]
    skin.tube(line[:6], [radius * (1.0 if step % 2 else 0.9) for step, radius in enumerate(radii[:6])], [FUR_DARK if step % 2 else FUR for step in range(6)], "all", brush.HARD, 12)
    skin.tube(line[5:], [radius * 0.97 for radius in radii[5:]], LIGHT, "all", GLOW, 12)


def leg(skin):
    """Hangs from its joint, bent outward (+X), with a hook."""
    skin.tube([vec(0, 0, 0), vec(0.13, -0.02, 0.02), vec(0.2, -0.04, -0.14), vec(0.16, -0.08, -0.32), vec(0.12, -0.14, -0.38)], [0.022, 0.018, 0.013, 0.012, 0.002], [FUR_DARK, CHITIN * 1.6, CHITIN * 1.4, CHITIN, PALE * 0.6], "all", brush.HARD, 6)


def shine():
    made = brush.material(GLOW, 0.4, 0.0, 1.0)
    made.use_backface_culling = False
    made.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (0.12, 0.85, 0.72, 1)

    return made


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    looks = [brush.material(brush.FEATHER, 0.75), brush.material(brush.HARD, 0.5), shine()]
    slots = [brush.FEATHER, brush.HARD, GLOW]
    total = 0

    for build in (fore_wing, hind_wing, chest, belly, leg):
        skin = brush.Skin()
        build(skin)
        mesh = bpy.data.meshes.new(build.__name__)
        mesh.from_pydata([tuple(spot) for spot in skin.points], [], skin.faces)

        for look in looks:
            mesh.materials.append(look)

        mesh.polygons.foreach_set("material_index", [slots.index(slot) for slot in skin.slots])
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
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
    print(f"BUILT gloamwing {total} triangles, {OUTPUT.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
