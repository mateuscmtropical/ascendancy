"""The three draughts of the bag (build_loot_items.py): each brew has a bottle of its own, told apart by the outline before the
colour. Glass and liquid keep shared shaders (art/shaders/item_glass.gdshader, item_liquid.gdshader); all the rest is baked."""

import math

import numpy
from mathutils import Matrix, Vector

from forge_paint import Paint, gold, leather, metal, wood
from forge_shapes import Clay, Shape, braid, curve, slab, soft_low, tube, turned
from loot_food import turn, twine
from prop_forge import Forge


def cork() -> Paint:
    p = Paint("cork")
    pits = p.step(p.cells(150.0, (1.0, 1.0, 0.6), "SMOOTH_F1"), 0.32, 0.16)
    p.color = p.mix(p.times(pits, 0.7), p.ramp(p.noise(60.0, 4.0), (0.3, "A9743F"), (0.7, "D9AE74")), "6B4220")
    p.rough, p.height, p.relief = p.value(0.88), p.times(pits, -1.0), 0.0016

    return p.finish(hollow=0.02, worn="F0CF9C", wear=0.6, rim=0.003)


def wax(dark: str, mid: str, light: str) -> Paint:
    p = Paint("wax")
    p.color = p.ramp(p.noise(38.0, 3.0, warp=0.5), (0.3, dark), (0.55, mid), (0.8, light))
    p.rough, p.height, p.relief = p.value(0.34), p.noise(70.0, 2.0), 0.0012

    return p.finish(hollow=0.015, worn=light, wear=0.7, rim=0.003, deep=dark)


def glass(profile: list, sides: int = 48, smooth: float = 60.0) -> Shape:
    return turned(profile, sides, smooth)


def health_potion() -> None:
    """Round flask sealed with red wax, a brass leaf on the cord around its neck."""
    forge = Forge("health_potion", "items")
    outer = [(0.0, -0.118), (0.052, -0.118), (0.066, -0.112), (0.086, -0.092), (0.1, -0.06), (0.1035, -0.028), (0.098, 0.004), (0.083, 0.034), (0.06, 0.056), (0.041, 0.069), (0.033, 0.083), (0.0315, 0.104), (0.0335, 0.111), (0.0415, 0.115), (0.0435, 0.121), (0.0405, 0.127), (0.031, 0.129)]
    inner = [(0.0, -0.108), (0.05, -0.107), (0.072, -0.091), (0.088, -0.062), (0.0925, -0.03), (0.0885, -0.004), (0.0815, 0.0135), (0.0, 0.0145)]
    forge.add_clear(glass(outer), "item_glass")
    forge.add_clear(turned(inner, 40, 70.0), "liquid_red")
    forge.add(turned([(0.0245, 0.085), (0.029, 0.118), (0.031, 0.134), (0.029, 0.15), (0.022, 0.153)], 18), cork())

    seal = Clay((-0.056, -0.056, 0.06), (0.056, 0.056, 0.17), 0.0012, 4)
    seal.join(seal.ball((0.0, 0.0, 0.148), (0.0365, 0.0365, 0.0165)))
    seal.join(seal.bar((0.0, 0.0, 0.12), (0.0, 0.0, 0.146), 0.037, 0.0345), 0.012)

    for angle, low, wide in ((262, 0.088, 0.0085), (300, 0.1, 0.0065), (228, 0.104, 0.007), (190, 0.095, 0.0075), (340, 0.107, 0.006), (20, 0.094, 0.0075), (75, 0.105, 0.007), (130, 0.098, 0.0075)):
        side = Vector((math.cos(math.radians(angle)), math.sin(math.radians(angle)), 0.0))
        seal.join(seal.path([tuple(side * 0.036 + Vector((0, 0, 0.13))), tuple(side * 0.0415 + Vector((0, 0, 0.116))), tuple(side * 0.0365 + Vector((0, 0, low)))], [wide * 0.8, wide * 0.8, wide]), 0.008)

    seal.cut(seal.bar((0.0, 0.0, 0.05), (0.0, 0.0, 0.1), 0.0312), 0.0)
    seal.swell(seal.noise(50.0, 2) * 0.0012)
    forge.add(seal.shape(), wax("5E0C10", "A81E22", "E2574A"), low=720, reach=0.0025)

    string = twine()
    around = [(0.0375 * math.cos(step * 0.5), 0.0375 * math.sin(step * 0.5), 0.069 + 0.0052 * step / 12.6) for step in range(26)]
    forge.add(braid(curve(around, 64), 0.0036, 2, 0.013, 5), string)
    forge.add(braid(curve([(-0.006, -0.038, 0.074), (-0.012, -0.052, 0.062), (-0.017, -0.078, 0.04), (-0.018, -0.094, 0.02)], 16), 0.0026, 2, 0.01, 5), string)
    forge.add(braid(curve([(0.004, -0.038, 0.072), (0.014, -0.05, 0.066), (0.024, -0.069, 0.046), (0.026, -0.088, 0.018)], 14), 0.0026, 2, 0.01, 5), string)
    forge.add(tube(curve([(0.026, -0.088, 0.018), (0.027, -0.093, 0.006)], 4), lambda share: 0.0022 + 0.0035 * share, 6), string)

    tag = Clay((-0.034, -0.012, -0.052), (0.034, 0.012, 0.022), 0.0009, 9)
    outline = tag.ball((0.0, 0.0, -0.018), (0.0225, 0.05, 0.026))
    outline = soft_low(outline, tag.bar((0.0, 0.0, -0.03), (0.0, 0.0, -0.049), 0.013, 0.001), 0.01)
    tag.join(outline).join(tag.bar((0.0, 0.0, 0.002), (0.0, 0.0, 0.014), 0.007), 0.006)
    tag.keep(abs(tag.y) - 0.0024 - 0.0022 * (outline < -0.0035), 0.0012)
    tag.join(tag.bar((0.0, -0.0042, 0.0), (0.0, -0.0042, -0.044), 0.0015, 0.0008), 0.0014)

    for low, reach in ((-0.036, 0.011), (-0.026, 0.015), (-0.014, 0.015), (-0.004, 0.011)):
        for side in (-1, 1):
            tag.join(tag.bar((0.0, -0.0042, low), (side * reach, -0.0042, low + 0.011), 0.0011, 0.0006), 0.0012)

    tag.cut(tag.bar((0.0, -0.02, 0.0145), (0.0, 0.02, 0.0145), 0.0036), 0.001)
    forge.add(tag.shape(), gold("brass"), low=520, place=Matrix.Translation((-0.0185, -0.1035, 0.008)) @ turn(-6.0, "Y") @ turn(10.0, "Z") @ turn(8.0, "X"), reach=0.0016)
    forge.finish()


def mana_potion() -> None:
    """Tall six-sided phial held between a pewter foot and a pewter crown; a splinter of mana crystal is the stopper."""
    forge = Forge("mana_potion", "items")
    outer = [(0.0, -0.125), (0.05, -0.125), (0.056, -0.119), (0.0775, -0.01), (0.0755, 0.012), (0.04, 0.062), (0.0325, 0.07), (0.0315, 0.09), (0.0, 0.09)]
    inner = [(0.0, -0.113), (0.0455, -0.113), (0.0665, -0.011), (0.065, 0.006), (0.052, 0.0255), (0.0, 0.0265)]
    forge.add_clear(glass(outer, 6, 20.0), "item_glass")
    forge.add_clear(turned(inner, 6, 20.0), "liquid_blue")
    pewter = metal("pewter", "4C5262", "868FA0", "C3CBD6", 60.0, shine=0.3)
    six = [math.radians(60.0 * step) for step in range(6)]
    foot = Clay((-0.085, -0.085, -0.15), (0.085, 0.085, -0.045), 0.0013, 3)
    foot.join(prism(foot, 0.0625, -0.146, -0.121))
    foot.join(prism(foot, 0.072, -0.148, -0.139), 0.004)

    for angle in six:  # as garras sobem pelas quinas do vidro
        side = Vector((math.cos(angle), math.sin(angle), 0.0))
        climb = [tuple(side * reach + Vector((0, 0, z))) for reach, z in ((0.062, -0.128), (0.0635, -0.1), (0.0695, -0.072), (0.0725, -0.055))]
        foot.join(foot.path(climb, [0.0088, 0.0072, 0.0058, 0.0022], 0.003), 0.005)

    for angle in six:  # arcos entre as garras
        middle = angle + math.radians(30.0)
        foot.cut(foot.ball((0.058 * math.cos(middle), 0.058 * math.sin(middle), -0.112), (0.0125, 0.0125, 0.0125)), 0.003)

    foot.cut(prism(foot, 0.049, -0.126, -0.03), 0.001)
    forge.add(foot.shape(smooth=180.0), pewter, low=1100, reach=0.0025)
    crown = Clay((-0.056, -0.056, 0.045), (0.056, 0.056, 0.15), 0.0012, 5)
    crown.join(prism(crown, 0.0385, 0.068, 0.104)).join(prism(crown, 0.046, 0.0985, 0.108), 0.003).join(prism(crown, 0.0445, 0.062, 0.0705), 0.003)

    for angle in six:
        side = Vector((math.cos(angle), math.sin(angle), 0.0))
        crown.join(crown.path([tuple(side * reach + Vector((0, 0, z))) for reach, z in ((0.04, 0.104), (0.041, 0.119), (0.034, 0.133))], [0.0058, 0.0046, 0.0014], 0.002), 0.003)
        petal = [tuple(side * reach + Vector((0, 0, z))) for reach, z in ((0.041, 0.066), (0.049, 0.056), (0.058, 0.043))]
        crown.join(crown.path(petal, [0.0062, 0.005, 0.0012], 0.002), 0.003)

    forge.add(crown.shape(), pewter, low=1100, reach=0.0025)
    stopper = turned([(0.0, 0.1), (0.022, 0.104), (0.0265, 0.13), (0.0, 0.176)], 6, 10.0)
    forge.add_clear(stopper, "crystal_blue", turn(30.0, "Z"))
    forge.finish()


def prism(clay: Clay, radius: float, low: float, high: float):
    """Six-sided block standing on Z, corners at 0, 60, 120 degrees."""
    flat = numpy.maximum.reduce([clay.x * math.cos(angle) + clay.y * math.sin(angle) for angle in (math.radians(30.0 + 60.0 * step) for step in range(6))]) - radius * math.cos(math.radians(30.0))

    return numpy.maximum(numpy.maximum(flat, clay.z - high), low - clay.z)


def stamina_potion() -> None:
    """Gourd-shaped bottle in a woven willow cradle, corked and corded for the road."""
    forge = Forge("stamina_potion", "items")
    outer = [(0.0, -0.118), (0.05, -0.118), (0.076, -0.102), (0.0905, -0.07), (0.0915, -0.045), (0.082, -0.016), (0.062, 0.006), (0.047, 0.0195), (0.0425, 0.03), (0.046, 0.041), (0.0535, 0.053), (0.0555, 0.066), (0.0505, 0.08), (0.038, 0.092), (0.0295, 0.1), (0.028, 0.112), (0.035, 0.117), (0.036, 0.124), (0.03, 0.128)]
    inner = [(0.0, -0.107), (0.047, -0.107), (0.069, -0.095), (0.0815, -0.068), (0.082, -0.046), (0.073, -0.021), (0.054, 0.0), (0.039, 0.0145), (0.0345, 0.03), (0.038, 0.043), (0.044, 0.0535), (0.0465, 0.0665), (0.044, 0.0715), (0.0, 0.0725)]
    forge.add_clear(glass(outer), "item_glass")
    forge.add_clear(turned(inner, 40, 70.0), "liquid_green")
    forge.add(turned([(0.0215, 0.09), (0.0265, 0.122), (0.0285, 0.142), (0.0265, 0.15), (0.02, 0.152)], 18), cork())
    willow = wood("willow", "6E4A22", "A87C3C", "D9B468", 2.6)
    basket = [(0.056, -0.121), (0.0775, -0.108), (0.0925, -0.082), (0.0965, -0.058), (0.0945, -0.04)]
    line = curve([(radius, 0.0, z) for radius, z in basket], 40)
    stakes = 22
    rows = []

    for row in range(9):
        spot = line[round((row + 0.4) / 9.0 * 39)]
        around = [((spot.x + 0.0022 * math.cos(stakes * 0.5 * angle + math.pi * (row % 2))) * math.cos(angle), (spot.x + 0.0022 * math.cos(stakes * 0.5 * angle + math.pi * (row % 2))) * math.sin(angle), spot.z) for angle in (math.tau * step / 88 for step in range(88))]
        rows.append(tube(around, 0.0044, 5, True))

    forge.add(rows, willow)
    forge.add([tube([(point.x * math.cos(angle), point.x * math.sin(angle), point.z) for point in line[::5] + [line[-1] + Vector((-0.001, 0.0, 0.006))]], 0.0026, 5) for angle in (math.tau * (step + 0.5) / stakes for step in range(stakes))], willow)
    rim = [((0.0935 + 0.0012 * math.sin(angle * 9.0)) * math.cos(angle), (0.0935 + 0.0012 * math.sin(angle * 9.0)) * math.sin(angle), -0.0335) for angle in (math.tau * step / 72 for step in range(72))]
    forge.add(braid(rim, 0.0068, 3, 0.034, 5, True), willow)
    foot = [(0.053 * math.cos(angle), 0.053 * math.sin(angle), -0.122) for angle in (math.tau * step / 40 for step in range(40))]
    forge.add(braid(foot, 0.006, 3, 0.03, 5, True), willow)
    string = twine()

    for step in range(5):  # cordões da cesta ao pescoço
        angle = math.radians(-90.0 + 36.0 + 72.0 * step)
        side = Vector((math.cos(angle), math.sin(angle), 0.0))
        climb = [side * reach + Vector((0, 0, z)) for reach, z in ((0.094, -0.036), (0.0845, -0.01), (0.063, 0.0095), (0.0475, 0.025), (0.052, 0.045), (0.0585, 0.063), (0.051, 0.083), (0.0335, 0.1))]
        forge.add(braid(curve(climb, 22), 0.0029, 2, 0.013, 4), string)

    neck = [(0.0335 * math.cos(step * 0.5), 0.0335 * math.sin(step * 0.5), 0.0985 + 0.0055 * step / 12.6) for step in range(26)]
    forge.add(braid(curve(neck, 56), 0.0035, 2, 0.013, 5), string)
    handle = [(0.033, 0.0, 0.104), (0.056, -0.006, 0.122), (0.064, -0.01, 0.152), (0.036, -0.008, 0.178), (0.006, -0.004, 0.168), (-0.004, 0.0, 0.153)]
    strap = leather("strap")
    forge.add(tube(curve(handle, 24), 0.0062, 6, squash=(1.0, 0.42)), strap)
    forge.add(slab([(0.017 * math.cos(angle), 0.017 * math.sin(angle)) for angle in (math.tau * step / 14 for step in range(14))], 0.004, 0.002), strap, place=Matrix.Translation((0.0, 0.0, 0.1545)))
    forge.finish()


FLASKS = {"health_potion": health_potion, "mana_potion": mana_potion, "stamina_potion": stamina_potion}
