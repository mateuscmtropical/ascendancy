"""The Shelltick (Creature.Species.SHELLTICK), the shelled tick that waits on the ceiling: art/creatures/shelltick/shelltick.glb.
Loose pieces the game moves itself (features/mobs/shelltick_model.gd): the shell, the sac that fills with blood, the head,
and one leg in two parts. She looks to -Y here (+Z in the game), the ground at 0. Drawn here, no third-party part. Sizes
and colours are Claude's, the owner chose none.

    blender -b --factory-startup -P tools_src/build_shelltick.py"""

import math
import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

import build_roc as brush  # noqa: E402
from roc_pose import unit, vec  # noqa: E402

OUTPUT = Path(__file__).resolve().parent.parent / "art" / "creatures" / "shelltick" / "shelltick.glb"
SHELL, EDGE, SAC, VEIN, LEG, HOOK = [brush.linear(tone) for tone in ("6B5A4A", "3A2E28", "8E2F2A", "D9685A", "4B3A30", "1D1613")]


def dome(skin, wide, long, high, rings, sides, tone_at, base=0.0, bumps=0.0, under=0.25):
    """A cushion: high above base, `under` of that below it."""
    rows = []

    for ring in range(1, rings):
        angle = math.pi * ring / rings
        up = math.cos(angle)
        rows.append([])

        for side in range(sides):
            turn = math.tau * side / sides
            out = math.sin(angle) ** 0.8 * (1 + bumps * math.sin(turn * 5 + ring * 1.7) * math.sin(angle))
            spot = vec(math.cos(turn) * wide * out, math.sin(turn) * long * out, base + up * high * (1 if up > 0 else under))
            rows[-1].append(skin.point(spot, tone_at(up, turn), "all"))

    skin.grid(rows, brush.HARD)
    top, foot = skin.point(vec(0, 0, base + high), tone_at(1, 0), "all"), skin.point(vec(0, 0, base - high * under), tone_at(-1, 0), "all")

    for side in range(sides):
        after = (side + 1) % sides
        skin.face((top, rows[0][side], rows[0][after]), brush.HARD)
        skin.face((foot, rows[-1][after], rows[-1][side]), brush.HARD)


def shell(skin):
    dome(skin, 0.4, 0.46, 0.24, 9, 22, lambda up, turn: SHELL * (0.75 + 0.45 * max(up, 0)) if up > 0.15 else EDGE, 0.0, 0.05, 0.12)

    for row, (y, wide, count) in enumerate(((-0.24, 0.24, 4), (-0.04, 0.32, 5), (0.18, 0.28, 4))):  # plates that ride over each other

        for index in range(count):
            x = (index / (count - 1) * 2 - 1) * wide
            lift = 0.235 * math.sqrt(max(0.05, 1 - (x / 0.42) ** 2 - (y / 0.48) ** 2)) + 0.012
            face = unit(vec(x * 1.1, y * 0.9, 0.32))
            skin.feather(vec(x, y - 0.1, lift), vec(x * 0.3, 1, -0.16 - 0.1 * row), face, 0.3, 0.2, "all", lambda along, side: SHELL * (1.25 if side == 0 else 0.95) if along < 0.7 else EDGE * 1.4, 4, 0.12, 0.55, 0.22)

    for index in range(9):  # thorns round the rim
        turn = math.tau * (index + 0.5) / 9
        root = vec(math.cos(turn) * 0.38, math.sin(turn) * 0.44, 0.03)
        skin.tube([root, root + vec(math.cos(turn), math.sin(turn), 0.35) * 0.1], [0.035, 0.004], EDGE * 1.6, "all", brush.HARD, 5)


def sac(skin):
    """At rest it is flat under the shell; the game blows it up."""
    dome(skin, 0.33, 0.4, 0.2, 10, 20, lambda up, turn: SAC * (0.7 + 0.5 * abs(up)) + VEIN * (0.4 if math.sin(turn * 7 + up * 5) > 0.82 else 0.0), 0.0, 0.02, 1.0)


def head(skin):
    skin.tube([vec(0, 0.06, 0), vec(0, -0.08, 0.0), vec(0, -0.17, -0.02)], [0.12, 0.11, 0.05], LEG * 1.3, "all", brush.HARD, 9)
    skin.tube([vec(0, -0.14, -0.02), vec(0, -0.32, -0.06)], [0.03, 0.006], HOOK * 2, "all", brush.HARD, 6)

    for side in (-1, 1):
        skin.tube([vec(0.06 * side, -0.12, 0), vec(0.12 * side, -0.22, 0.0), vec(0.05 * side, -0.31, -0.04)], [0.035, 0.03, 0.006], EDGE * 1.5, "all", brush.HARD, 6)
        skin.tube([vec(0.075 * side, -0.07, 0.07), vec(0.085 * side, -0.1, 0.09)], [0.026, 0.01], brush.linear("F29A3A"), "all", brush.EYE, 7)


def thigh(skin):
    """Goes out along +X from its joint."""
    skin.tube([vec(0, 0, 0), vec(0.16, 0, 0.08), vec(0.3, 0, 0.1)], [0.045, 0.042, 0.032], [LEG, LEG * 1.4, LEG], "all", brush.HARD, 7)


def shin(skin):
    skin.tube([vec(0, 0, 0), vec(0.13, 0, -0.1), vec(0.2, 0, -0.27), vec(0.21, 0, -0.33)], [0.034, 0.028, 0.014, 0.003], [LEG * 1.2, LEG, EDGE, HOOK], "all", brush.HARD, 7)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    looks = [brush.material(name, *look) for name, look in ((brush.FEATHER, (0.6, 0.0, 0.0)), (brush.HARD, (0.42, 0.0, 0.0)), (brush.EYE, (0.3, 0.0, 1.2)))]
    slots = [brush.FEATHER, brush.HARD, brush.EYE]
    total = 0

    for build in (shell, sac, head, thigh, shin):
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
        bpy.context.collection.objects.link(bpy.data.objects.new(build.__name__, mesh))
        total += sum(len(face) - 2 for face in skin.faces)

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    print(f"BUILT shelltick {total} triangles, {OUTPUT.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
