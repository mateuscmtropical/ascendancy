"""Mais armas do andar 1 (loja do ferreiro): adaga de caça, espada longa de cavaleiro, machado de lenhador
barbado e maça de flanges. Mesmo jeito e mesmas regras das armas iniciais (build_starter_weapons.py, de onde
vêm as formas, as cores e a saída): forma histórica exagerada pela bíblia de estilo, origem na mão
(grip_main), comprimento em +Z, marcadores grip_main, grip_off, blade_base e blade_tip. Todas usam os
mesmos golpes da espada; o que muda é o status em ItemCatalog (força, alcance, velocidade).

Rodar este arquivo não refaz as quatro armas iniciais.

Uso:
  blender -b --factory-startup -P tools_src/build_more_weapons.py [-- nome...]
"""

import math
import random
import sys
import tempfile
from pathlib import Path

from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).resolve().parent))

import kilnfall
import build_starter_weapons as base  # noqa: E402
import build_town_houses as town  # noqa: E402
from shop_props_arms import gem  # noqa: E402
from shop_props_common import lathe  # noqa: E402


def wrapped_grip(b: town.Builder, half: float, radius: float) -> None:
    """Cabo de couro em voltas, de -half a +half."""
    middles = [-half + (2.0 * half) * (index + 0.5) / 4.0 for index in range(4)]
    grip = [(0.0, -half), (radius, -half)] + [
        (r, z) for middle in middles for r, z in ((radius, middle - 0.006), (radius * 1.13, middle), (radius, middle + 0.006))
    ] + [(radius, half), (0.0, half)]

    base.SMOOTH_PIECES.append(lathe(b, grip, 12, "madeira", base.NO_TINT, Matrix.Identity(4), uv=base.band_uv("couro")))


def wheel_pommel(b: town.Builder, z: float, size: float) -> None:
    pommel = [(0.0, -0.018), (0.012, -0.018), (0.016, -0.0135), (0.025, -0.0135), (0.034, -0.008), (0.036, 0.0), (0.034, 0.008), (0.025, 0.0135), (0.016, 0.0135), (0.012, 0.018), (0.0, 0.018)]

    base.SMOOTH_PIECES.append(lathe(b, [(r * size, h * size) for r, h in pommel], 18, "metal", base.IRON_DARK, base.wheel_frame((0.0, 0.0, z), "+Y")))


# ---------- adaga de caça ----------

def dagger(b: town.Builder) -> dict:
    half = 0.045
    guard_top = half + 0.02
    length = 0.27
    stations = [(0.0, 0.026, 0.026, 0.0055, 0.6), (0.4, 0.024, 0.024, 0.005, 0.65), (0.75, 0.017, 0.017, 0.0045, 0.8), (0.92, 0.008, 0.008, 0.0035, 1.0), (1.0, 0.0, 0.0, 0.0, 1.0)]
    guard = [(-0.055, half + 0.01, 0.009, 0.008), (0.0, half + 0.01, 0.011, 0.011), (0.055, half + 0.01, 0.009, 0.008)]

    base.blade(b, [(guard_top + fraction * length, *rest) for fraction, *rest in stations])
    base.bar(b, guard, base.IRON_DARK)
    wrapped_grip(b, half, 0.015)
    wheel_pommel(b, -half - 0.022, 0.75)

    return {"grip_main": (0.0, 0.0, 0.0), "grip_off": (0.0, 0.0, -half), "blade_base": (0.0, 0.0, guard_top), "blade_tip": (0.0, 0.0, guard_top + length)}


# ---------- espada longa de cavaleiro ----------

def longsword(b: town.Builder) -> dict:
    half = 0.085
    guard_top = half + 0.026
    length = 0.86
    stations = [(0.0, 0.034, 0.034, 0.0055, 0.5), (0.3, 0.032, 0.032, 0.0053, 0.5), (0.6, 0.029, 0.029, 0.005, 0.55), (0.82, 0.023, 0.023, 0.0046, 0.7), (0.93, 0.013, 0.013, 0.004, 0.9), (1.0, 0.0, 0.0, 0.0, 1.0)]
    guard = [(-0.15, half + 0.016, 0.011, 0.009), (-0.12, half + 0.013, 0.0115, 0.009), (-0.04, half + 0.012, 0.01, 0.011), (0.0, half + 0.013, 0.013, 0.014), (0.04, half + 0.012, 0.01, 0.011), (0.12, half + 0.013, 0.0115, 0.009), (0.15, half + 0.016, 0.011, 0.009)]

    base.blade(b, [(guard_top + fraction * length, *rest) for fraction, *rest in stations])
    base.bar(b, guard, base.IRON_DARK)
    wrapped_grip(b, half, 0.017)
    wheel_pommel(b, -half - 0.03, 1.1)

    return {"grip_main": (0.0, 0.0, 0.0), "grip_off": (0.0, 0.0, -half), "blade_base": (0.0, 0.0, guard_top), "blade_tip": (0.0, 0.0, guard_top + length)}


# ---------- machado de lenhador ----------

# Duas mãos como nas espadas: a segunda mão (grip_off) fica base.HILT_SPACING abaixo da primeira, perto do pé do cabo;
# o cabo cresce para baixo o mesmo tanto que a mão subiu, então da mão à cabeça nada muda (mesmo alcance). Mão de baixo a
# 7 cm do pé do cabo: número do Claude, dono não escolheu.
AXE_OFF = 0.07
AXE_MAIN = AXE_OFF + base.HILT_SPACING
AXE_HANDLE_EXTRA = AXE_MAIN - 0.12  # a mão ficava a 12 cm do pé
AXE_LENGTH = 0.66 + AXE_HANDLE_EXTRA


def axe(b: town.Builder) -> dict:
    generator = random.Random(31)
    up = AXE_HANDLE_EXTRA
    haft = [(0.0, 0.017, 0.0, 0.0), (0.02, 0.019, 0.0, 0.0)] + [
        (s, 0.0165 + 0.004 * s / AXE_LENGTH, generator.uniform(-0.001, 0.001), generator.uniform(-0.001, 0.001)) for s in (0.12, 0.25 + up, 0.38 + up, 0.5 + up, 0.6 + up, AXE_LENGTH)
    ]
    # cabeça barbada, no plano X-Z (o fio em +X), espessura em Y: contorno do olho ao fio
    head = [(-0.035, 0.6), (0.02, 0.615), (0.075, 0.64), (0.135, 0.665), (0.15, 0.6), (0.145, 0.53), (0.12, 0.47), (0.09, 0.455), (0.06, 0.51), (0.02, 0.545), (-0.035, 0.55)]
    edge = [(0.13, 0.662), (0.15, 0.665), (0.163, 0.6), (0.157, 0.525), (0.12, 0.455), (0.11, 0.47), (0.14, 0.53), (0.145, 0.6)]

    base.loft(b, base.round_rings(haft, 12), "madeira", base.NO_TINT, base.band_uv("carvalho"), smooth=True)
    base.loft(b, base.round_rings([(s, 0.0205, 0.0, 0.0) for s in (0.03, 0.15 + up)], 12), "madeira", base.NO_TINT, base.band_uv("couro"), smooth=True)
    base.loft(b, [[(x, y, z + up) for x, z in head] for y in (-0.012, 0.012)], "metal", base.IRON_FLAT)
    base.loft(b, [[(x, y * 0.35, z + up) for x, z in edge] for y in (-0.012, 0.012)], "metal", base.IRON_EDGE)
    base.loft(b, base.round_rings([(0.53 + up, 0.026, 0.0, 0.0), (0.625 + up, 0.026, 0.0, 0.0)], 10), "metal", base.IRON_DARK)
    gem(b, Matrix.Identity(4), (0.0, 0.0, AXE_LENGTH + 0.004), 0.012, "metal", base.IRON_RIVET)
    base.with_origin(-AXE_MAIN)

    return {"grip_main": (0.0, 0.0, 0.0), "grip_off": (0.0, 0.0, AXE_OFF - AXE_MAIN), "blade_base": (0.0, 0.0, 0.46 - 0.12), "blade_tip": (0.0, 0.0, 0.67 - 0.12)}


# ---------- maça de flanges ----------

# Duas mãos como na clava e no machado (grip_off base.HILT_SPACING abaixo de grip_main, cabo mais comprido embaixo, mesmo
# alcance). Mão de baixo a 7 cm do pé: número do Claude, dono não escolheu.
MACE_OFF = 0.07
MACE_MAIN = MACE_OFF + base.HILT_SPACING
MACE_HANDLE_EXTRA = MACE_MAIN - 0.1  # a mão ficava a 10 cm do pé
MACE_LENGTH = 0.58 + MACE_HANDLE_EXTRA


def mace(b: town.Builder) -> dict:
    up = MACE_HANDLE_EXTRA
    haft = [(0.0, -0.01), (0.02, -0.004), (0.017, 0.03), (0.016, 0.4 + up), (0.02, 0.42 + up), (0.0, 0.44 + up)]
    core = [(0.0, 0.42), (0.028, 0.42), (0.032, 0.47), (0.03, 0.54), (0.02, 0.565), (0.0, 0.575)]

    base.SMOOTH_PIECES.append(lathe(b, haft, 12, "metal", base.IRON_DARK, Matrix.Identity(4)))
    base.loft(b, base.round_rings([(s, 0.0195, 0.0, 0.0) for s in (0.035, 0.19 + up)], 12), "madeira", base.NO_TINT, base.band_uv("couro"), smooth=True)
    base.SMOOTH_PIECES.append(lathe(b, [(r, z + up) for r, z in core], 14, "metal", base.IRON_DARK, Matrix.Identity(4)))

    for index in range(6):  # flanges: lâminas de ferro em volta do núcleo
        angle = 2.0 * math.pi * index / 6.0
        out = (math.cos(angle), math.sin(angle))
        side = (-out[1], out[0])
        outline = [(0.02, 0.425), (0.05, 0.445), (0.062, 0.49), (0.058, 0.535), (0.035, 0.56), (0.02, 0.555)]
        rings = [[(out[0] * r + side[0] * t, out[1] * r + side[1] * t, z + up) for r, z in outline] for t in (-0.006, 0.006)]
        base.loft(b, rings, "metal", base.IRON_FLAT if index % 2 else base.IRON_EDGE)

    gem(b, Matrix.Identity(4), (0.0, 0.0, 0.585 + up), 0.014, "metal", base.IRON_RIVET)
    gem(b, Matrix.Identity(4), (0.0, 0.0, -0.005), 0.016, "metal", base.IRON_RIVET)
    base.with_origin(-MACE_MAIN)

    return {"grip_main": (0.0, 0.0, 0.0), "grip_off": (0.0, 0.0, MACE_OFF - MACE_MAIN), "blade_base": (0.0, 0.0, 0.36 - 0.1), "blade_tip": (0.0, 0.0, 0.58 - 0.1)}


WEAPONS = {"adaga": dagger, "espada_longa": longsword, "machado": axe, "maca": mace}


if __name__ == "__main__":
    import bpy

    with tempfile.TemporaryDirectory(prefix="armas_") as texture_dir:
        for weapon_name, build in base.requested(WEAPONS).items():
            if weapon_name == "machado":
                kilnfall.build(base.OUTPUT_DIR / "machado.glb")
                continue
            bpy.ops.wm.read_factory_settings(use_empty=True)
            builder = town.Builder(weapon_name)
            builder.materials["madeira"] = town.textured_material("M_WeaponWood", base.painted_texture(Path(texture_dir)), roughness=0.85)
            base.SMOOTH_PIECES.clear()
            base.export(builder, weapon_name, build(builder))
