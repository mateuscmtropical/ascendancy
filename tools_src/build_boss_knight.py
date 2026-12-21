"""The forsworn knight of the south-west castle (BossCatalog boss_2) and what the bosses leave: his great sword
(art/weapons/espada_renegada.glb, his weapon and the prize), his body (art/bosses/forsworn_knight.glb) and the
floor key (art/bosses/floor_key.glb). The armour itself is in boss_knight_armor.py.

The body is the adventurer's, on the same 65-bone skeleton, so every two-handed clip of the hero fits him; nothing
of the hero shows: the skin under the plate is dyed as mail and every plate is made here, the same plates as the set
he leaves (build_knight_set.py). He is made at the hero's size; the game grows him (BossCatalog "size"). The eyes, the
veins of light on the plates and the edges and runes of the blade have their own materials (M_KnightEyes,
M_KnightVeins, M_KnightRunes), already lit blue in the .glb: KnightModel lights them brighter in the second phase.

Usage:
  blender -b --factory-startup -P tools_src/build_boss_knight.py [-- espada chave corpo]
"""

import math
import random
import sys
import tempfile
from pathlib import Path

import bpy
from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).resolve().parent))

import boss_knight_armor as armor  # noqa: E402
import build_apparel as apparel  # noqa: E402
import build_knight_set as knight_set  # noqa: E402
import build_starter_weapons as arms  # noqa: E402
import build_town_houses as town  # noqa: E402
from shop_props_common import lathe, ring  # noqa: E402

BOSS_DIR = town.PROJECT_DIR / "art" / "bosses"
SWORD = "espada_renegada"
# aço azul quase preto; os fios da lâmina são da cor das runas, acesos
STEEL_EDGE, STEEL_FLAT, GUARD = "8FA6C8", "1E2638", "2A3550"
STEEL_DARK, BRASS = "3A3844", "9A7436"  # a chave do andar
RUNE_BLUE = "3FA2FF"
RUNE_GLOW = 4.0


# ---------- the great sword ----------

GRIP_TOP = 0.07
OFF_HAND_Z = -0.0875  # sword_rig.HILT_SPACING
GRIP_BOTTOM = -0.20
SWORD_BLADE = 1.06


def great_sword(b: town.Builder) -> dict:
    """A broad two-edged blade, notched, over a wrapped ricasso with two hooked lugs; the dark flat carries lit edges
    of blue light, as the blade of the reference; the cross guard drops its arms like a bent wing, the left one broken
    short; runes run up the fuller."""
    guard_z = GRIP_TOP + 0.02
    base = guard_z + 0.02
    stations = [  # share of the blade, half width left, right, thickness, ridge; notches on both edges
        (0.0, 0.030, 0.030, 0.0085, 0.6), (0.10, 0.030, 0.030, 0.0085, 0.6), (0.115, 0.062, 0.062, 0.0085, 0.6),
        (0.135, 0.046, 0.046, 0.008, 0.55), (0.30, 0.050, 0.050, 0.0078, 0.5), (0.335, 0.050, 0.043, 0.0078, 0.5),
        (0.36, 0.051, 0.051, 0.0078, 0.5), (0.52, 0.052, 0.052, 0.0074, 0.5), (0.56, 0.042, 0.052, 0.0074, 0.52),
        (0.585, 0.052, 0.052, 0.0074, 0.55), (0.74, 0.053, 0.053, 0.007, 0.65), (0.765, 0.053, 0.046, 0.007, 0.7),
        (0.79, 0.052, 0.052, 0.0068, 0.8), (0.90, 0.044, 0.044, 0.006, 1.0), (1.0, 0.0, 0.0, 0.0, 1.0),
    ]
    guard = [  # x, middle z, half height, half thickness: right arm whole, left one snapped
        (-0.10, guard_z - 0.004, 0.017, 0.011), (-0.07, guard_z + 0.004, 0.013, 0.012), (-0.03, guard_z + 0.008, 0.016, 0.016),
        (0.0, guard_z + 0.008, 0.022, 0.02), (0.03, guard_z + 0.008, 0.016, 0.016), (0.08, guard_z + 0.003, 0.013, 0.012),
        (0.13, guard_z - 0.018, 0.012, 0.011), (0.165, guard_z - 0.045, 0.016, 0.01), (0.18, guard_z - 0.064, 0.004, 0.004),
    ]
    grip = [(0.0, GRIP_BOTTOM), (0.017, GRIP_BOTTOM)]

    for turn in range(8):
        middle = GRIP_BOTTOM + 0.022 + turn * 0.03
        grip += [(0.0165, middle - 0.011), (0.0195, middle), (0.0165, middle + 0.011)]

    grip += [(0.017, GRIP_TOP), (0.0, GRIP_TOP)]
    lit_blade(b, [(base + share * SWORD_BLADE, *rest) for share, *rest in stations])
    arms.bar(b, guard, GUARD)
    arms.SMOOTH_PIECES.append(lathe(b, grip, 12, "madeira", arms.NO_TINT, Matrix.Identity(4), uv=arms.band_uv("couro")))
    arms.SMOOTH_PIECES.append(ring(b, (0.0, 0.0, GRIP_BOTTOM - 0.035), 0.026, 0.0095, "metal", GUARD, Matrix.Identity(4), 18, 8, "Y"))
    rune_marks(b, base + 0.17 * SWORD_BLADE, base + 0.72 * SWORD_BLADE)

    return {
        "grip_main": (0.0, 0.0, 0.0), "grip_off": (0.0, 0.0, OFF_HAND_Z), "blade_base": (0.0, 0.0, base),
        "blade_tip": (0.0, 0.0, base + SWORD_BLADE),
    }


def lit_blade(b: town.Builder, stations: list) -> None:
    """A lâmina de arms.blade com os dois fios no material das runas: o lado escuro e o fio aceso."""
    first = b.count
    arms.blade(b, stations)

    # o miolo é a primeira peça de arms.blade, os fios as duas seguintes
    for piece in (bpy.data.objects[f"P{first + 2}"], bpy.data.objects[f"P{first + 3}"]):
        piece.data.materials[0] = b.materials["runas"]
        piece["tint"] = town.WHITE


def rune_marks(b: town.Builder, bottom: float, top: float) -> None:
    """Angular strokes in the fuller of both faces, lit in the second phase."""
    generator = random.Random(11)
    count = 9

    for index in range(count):
        z = bottom + (top - bottom) * index / (count - 1)
        slant = generator.choice((-1.0, 1.0))
        strokes = [(0.0, 0.0), (0.011 * slant, 0.013), (-0.009 * slant, generator.uniform(-0.014, 0.0))]

        for (x, lift), side in ((stroke, side) for stroke in strokes for side in (-1.0, 1.0)):
            lean = math.radians(math.copysign(38.0, x)) if x else 0.0
            frame = Matrix.Translation((x, side * 0.0052, z + lift)) @ Matrix.Rotation(lean, 4, "Y")
            length = 0.011 if x else 0.021
            b.box((-0.0024, -0.0015, -length), (0.0024, 0.0015, length), "runas", town.WHITE, frame)


# ---------- the floor key ----------

def floor_key(b: town.Builder) -> dict:
    """An old iron key with a gold crowned bow and a toothed bit."""
    still = Matrix.Identity(4)
    iron = town.srgb(STEEL_DARK)
    shaft = [
        (0.0, -0.10), (0.012, -0.10), (0.012, -0.095), (0.0085, -0.09), (0.0085, 0.05), (0.014, 0.055), (0.014, 0.065),
        (0.0095, 0.07), (0.0095, 0.085), (0.0, 0.085),
    ]
    arms.SMOOTH_PIECES.append(lathe(b, shaft, 12, "metal", STEEL_DARK, still))
    arms.SMOOTH_PIECES.append(ring(b, (0.0, 0.0, 0.125), 0.038, 0.008, "metal", BRASS, still, 24, 8, "Y"))

    for angle in (90.0, 40.0, 140.0):
        turn = math.radians(angle)
        frame = Matrix.Translation((math.cos(turn) * 0.05, 0.0, 0.125 + math.sin(turn) * 0.05)) @ Matrix.Rotation(math.radians(90.0 - angle), 4, "Y")
        arms.SMOOTH_PIECES.append(lathe(b, [(0.0, -0.011), (0.007, 0.0), (0.0, 0.022)], 8, "metal", BRASS, frame))

    b.box((0.006, -0.0045, -0.092), (0.030, 0.0045, -0.050), "metal", iron, still)

    for low, reach in ((-0.092, 0.050), (-0.076, 0.042), (-0.060, 0.050)):
        b.box((0.028, -0.0045, low), (reach, 0.0045, low + 0.010), "metal", iron, still)

    b.box((-0.006, -0.012, 0.119), (0.006, 0.012, 0.131), "runas", town.WHITE, still)

    return {}


def build_prop(name: str, recipe, folder: Path) -> None:
    with tempfile.TemporaryDirectory(prefix="chefe_") as texture_dir:
        builder = town.Builder(name)
        builder.materials["madeira"] = town.textured_material("M_WeaponWood", arms.painted_texture(Path(texture_dir)), roughness=0.85)
        builder.materials["runas"] = town.plain_material("M_KnightRunes", town.srgb(RUNE_BLUE), 0.4, 0.0, RUNE_GLOW)
        arms.SMOOTH_PIECES.clear()
        arms.IRON_EDGE, arms.IRON_FLAT = STEEL_EDGE, STEEL_FLAT
        arms.OUTPUT_DIR = folder
        arms.export(builder, name, recipe(builder))


# ---------- the body ----------

def build_body() -> None:
    armature, meshes = apparel.load_body("Male")
    # o tronco do herói fica sob a cota do peitoral (build_knight_set.slots) e sai; mangas, pernas e pés viram malha
    sleeves, legs, feet = kept = [apparel.part(meshes, "Male", word) for word in ("Arms", "Legs", "Feet")]

    made = [piece for make in knight_set.slots(armature, meshes, "Male").values() for piece in make()]

    for obj in [obj for obj in meshes.values() if obj not in kept]:
        bpy.data.objects.remove(obj, do_unlink=True)

    # what is left of the hero's clothes is the mail under the plates
    for obj in kept:
        obj.data.materials.clear()
        obj.data.materials.append(apparel.material(armor.MAIL))
        obj.data.polygons.foreach_set("material_index", [0] * len(obj.data.polygons))

    # the boots alone are 9 thousand triangles and hide under the sabatons
    for obj in (feet, next(piece for piece in made if piece.name.startswith("escarpes"))):
        with bpy.context.temp_override(object=obj, active_object=obj):
            modifier = obj.modifiers.new("Decimate", "DECIMATE")
            modifier.ratio = 0.22
            bpy.ops.object.modifier_move_to_index(modifier="Decimate", index=0)
            bpy.ops.object.modifier_apply(modifier="Decimate")

    armor.light_up()
    export_body(armature, [*kept, *made])


def export_body(armature, pieces: list) -> None:
    for obj in pieces:
        for layer in list(obj.data.uv_layers):
            obj.data.uv_layers.remove(layer)

        for attribute in list(obj.data.color_attributes):
            obj.data.color_attributes.remove(attribute)

    with bpy.context.temp_override(active_object=pieces[0], selected_editable_objects=pieces):
        bpy.ops.object.join()

    knight = pieces[0]
    knight.name = "ForswornKnight"
    BOSS_DIR.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    knight.select_set(True)
    armature.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(BOSS_DIR / "forsworn_knight.glb"), export_format="GLB", use_selection=True, export_skins=True,
        export_animations=False, export_yup=True,
    )
    triangles = sum(len(polygon.vertices) - 2 for polygon in knight.data.polygons)
    print(f"BUILT forsworn_knight: {triangles} triangles, {len(knight.material_slots)} materials")


if __name__ == "__main__":
    chosen = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else ["espada", "chave", "corpo"]
    recipes = {
        "espada": lambda: build_prop(SWORD, great_sword, town.PROJECT_DIR / "art" / "weapons"),
        "chave": lambda: build_prop("floor_key", floor_key, BOSS_DIR),
        "corpo": build_body,
    }

    for name in chosen:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        recipes[name]()
