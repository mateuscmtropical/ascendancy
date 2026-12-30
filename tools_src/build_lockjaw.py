"""The Lockjaw (Creature.Species.LOCKJAW), the thing that moves into empty chests: art/creatures/lockjaw/lockjaw.glb.
Only what lives inside: the two gums with their teeth, the tongue in links, an eye on a stalk, the soft belly and one
leg in two parts. The chest itself is the kit's own (DungeonChest's), so closed it cannot be told from a real one. The
game moves every piece (features/mobs/lockjaw_model.gd). She looks to -Y here (+Z in the game). Drawn here, no
third-party part. Sizes and colours are Claude's, the owner chose none.

    blender -b --factory-startup -P tools_src/build_lockjaw.py"""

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
from roc_pose import vec  # noqa: E402

OUTPUT = Path(__file__).resolve().parent.parent / "art" / "creatures" / "lockjaw" / "lockjaw.glb"
GUM, DEEP, TOOTH, ROOT, TONGUE, GROOVE, SHELL, JOINT, CLAW, PALE = [brush.linear(tone) for tone in ("A34150", "2A0E16", "F0E2BE", "9A7443", "C2526B", "6E2438", "B08A63", "6B4433", "2B1B17", "E3C9B0")]
MOUTH = (0.49, 0.29)  # half width and half depth of the rim
dice = random.Random(12)


def rim(count, wide, deep):
    """Points round a rectangle with soft corners."""
    spots = []

    for index in range(count):
        turn = math.tau * index / count
        x, y = math.cos(turn), math.sin(turn)
        square = (abs(x) ** 5 + abs(y) ** 5) ** (-1 / 5)
        spots.append((x * square * wide, y * square * deep))

    return spots


def gum(skin, up):
    """up: 1, the jaw whose teeth point up; -1, the one of the lid."""
    count, sides = 44, 8
    rows = []

    for index, (x, y) in enumerate(rim(count, *MOUTH)):
        thick = 0.05 * (1 + 0.16 * math.sin(index * 2.4))
        out = np.array([x / MOUTH[0], y / MOUTH[1], 0.0])
        out /= np.linalg.norm(out)
        rows.append([skin.point(vec(x, y, 0.012 * up) + out * math.cos(math.tau * side / sides) * thick + vec(0, 0, 1) * math.sin(math.tau * side / sides) * thick * 0.7, GUM * (0.75 + 0.45 * (math.sin(math.tau * side / sides) * up > 0.3)) * dice.uniform(0.9, 1.1), "all") for side in range(sides)])

    skin.grid(rows + [rows[0]], brush.HARD)
    throat = []

    for ring, share in enumerate((0.96, 0.8, 0.6, 0.38, 0.16)):  # ribs that go down the dark throat
        lift = (0.03 if ring % 2 else 0.012) * up
        throat.append([skin.point(vec(x * share, y * share, lift), (GUM * 0.8 if ring % 2 else DEEP) * (0.35 + 0.65 * share), "all") for x, y in rim(count, *MOUTH)])

    skin.grid(throat, brush.HARD)
    skin.face(throat[-1], brush.HARD)

    for index, (x, y) in enumerate(rim(34, MOUTH[0] * 0.97, MOUTH[1] * 0.97)):
        if y > MOUTH[1] * 0.55:  # none at the hinge
            continue

        is_front = y < -MOUTH[1] * 0.6
        long = dice.uniform(0.1, 0.15) if is_front else dice.uniform(0.06, 0.1)

        if is_front and index % 5 == 0:
            long = 0.2

        wide = 0.026 + long * 0.08
        inward = vec(-x, -y, 0) * 0.1
        side = vec(dice.uniform(-0.02, 0.02), 0, 0)
        root = vec(x, y, 0.02 * up)
        skin.tube([root, root + vec(0, 0, long * 0.5 * up) - inward * 0.25 + side, root + vec(0, 0, long * up) + inward + side], [wide, wide * 0.78, 0.003], [ROOT, TOOTH * 0.9, TOOTH], "all", brush.HARD, 6)


def gum_low(skin):
    gum(skin, 1)


def gum_high(skin):
    gum(skin, -1)


def link(skin):
    """One link of the tongue; the game strings eight of them, each smaller."""
    dome(skin, 0.13, 0.15, 0.05, 8, 14, lambda up, turn: GROOVE if up > 0.7 and abs(math.cos(turn)) < 0.5 else TONGUE * (0.8 + 0.35 * up), 0.0, 0.03, 0.9)


def tip(skin):
    dome(skin, 0.11, 0.13, 0.045, 7, 12, lambda up, turn: TONGUE * (0.85 + 0.3 * up), 0.0, 0.0, 0.9)

    for side in (-1, 1):
        skin.tube([vec(0.04 * side, -0.08, 0), vec(0.08 * side, -0.2, 0.0), vec(0.13 * side, -0.32, 0.05)], [0.045, 0.03, 0.004], [TONGUE, TONGUE * 1.15, PALE], "all", brush.HARD, 7)


def eye(skin):
    """Looks to -Y from the top of its stalk, which starts at the origin."""
    skin.tube([vec(0, 0.02, -0.06), vec(0, 0.03, 0.05), vec(0, 0.0, 0.13)], [0.034, 0.024, 0.03], [GUM * 0.8, PALE * 0.8, GUM], "all", brush.HARD, 8)
    rows = []

    for ring in range(1, 8):
        angle = math.pi * ring / 8
        rows.append([skin.point(vec(math.cos(math.tau * side / 12) * math.sin(angle), -math.cos(angle), math.sin(math.tau * side / 12) * math.sin(angle)) * 0.058 + vec(0, -0.01, 0.165), PALE, "all") for side in range(12)])

    skin.grid(rows, brush.EYE)
    skin.face(rows[0][::-1], brush.EYE)
    skin.face(rows[-1], brush.EYE)
    slit = [(-0.012, 0.0), (0.0, -0.045), (0.012, 0.0), (0.0, 0.045)]
    skin.face([skin.point(vec(x, -0.0745 + abs(z) * 0.28, 0.165 + z), CLAW * 0.4, "all") for x, z in slit], brush.HARD)


def belly(skin):
    dome(skin, 0.5, 0.33, 0.05, 11, 22, lambda up, turn: (PALE if math.sin(up * 16) > 0 else GUM * 0.9) * (0.65 + 0.25 * (up + 1)), 0.0, 0.03, 3.6)


def thigh(skin):
    """Goes out along +X from its joint."""
    skin.tube([vec(0, 0, 0), vec(0.1, 0, 0.09), vec(0.26, 0, 0.18), vec(0.38, 0, 0.2)], [0.05, 0.078, 0.066, 0.045], [JOINT, SHELL, SHELL * 1.1, JOINT], "all", brush.HARD, 8)

    for along, high in ((0.13, 0.17), (0.25, 0.24)):
        skin.tube([vec(along, 0, high - 0.03), vec(along + 0.05, 0, high + 0.06)], [0.026, 0.003], [SHELL, PALE], "all", brush.HARD, 5)


def shin(skin):
    skin.tube([vec(-0.02, 0, 0.02), vec(0.1, 0, -0.04), vec(0.19, 0, -0.22), vec(0.21, 0, -0.5), vec(0.17, 0, -0.77)], [0.05, 0.068, 0.05, 0.03, 0.004], [JOINT, SHELL, SHELL * 0.85, JOINT, CLAW], "all", brush.HARD, 8)
    skin.tube([vec(0.15, 0, -0.1), vec(0.25, 0, -0.06)], [0.026, 0.003], [SHELL, PALE], "all", brush.HARD, 5)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    looks = [brush.material(name, *look) for name, look in ((brush.FEATHER, (0.6, 0.0, 0.0)), (brush.HARD, (0.34, 0.0, 0.0)), (brush.EYE, (0.3, 0.0, 1.6)))]

    for look in looks:
        look.use_backface_culling = False  # the inside of the mouth is a sheet

    slots = [brush.FEATHER, brush.HARD, brush.EYE]
    total = 0

    for build in (gum_low, gum_high, link, tip, eye, belly, thigh, shin):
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
    print(f"BUILT lockjaw {total} triangles, {OUTPUT.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
