"""Food of the bag (build_loot_items.py): bread, stew and the cuts of meat, raw and roasted. The side the icon shows is the front
(-Y) and the left (-X), so cut faces look that way."""

import math

import numpy
from mathutils import Matrix, Vector

from forge_paint import Paint, bone, wood
from forge_shapes import Clay, Shape, braid, curve, sheet, soft_low, tube, turned
from prop_forge import Forge


def turn(degrees: float, axis: str) -> Matrix:
    return Matrix.Rotation(math.radians(degrees), 4, axis)


# ---------- paints ----------

def crust() -> Paint:
    """Baked crust: pale where the dough opened, golden on the shoulders, dark on top and on the lips of the cuts, dusted with
    flour. "mark_depth" (metres under the crust) tells the crumb apart."""
    p = Paint("crust")
    depth = p.attribute("mark_depth")
    baked = p.plus(p.times(p.upward(), 0.75), p.times(p.noise(26.0, 4.0, warp=0.6), 0.45))
    blisters = p.step(p.cells(120.0, feature="SMOOTH_F1", shift=2.0), 0.5, 0.2)
    p.color = p.ramp(baked, (0.24, "DDA24E"), (0.5, "C47A2C"), (0.74, "9A4F1B"), (0.95, "6E3212"))
    p.color = p.mix(p.times(blisters, 0.35), p.color, "E8B565")
    flour = p.times(p.step(p.noise(60.0, 5.0, warp=1.0, shift=4.0), 0.5, 0.68), p.step(p.upward(), 0.55, 0.9))
    p.color = p.mix(p.times(flour, 0.7), p.color, "F7E9CB")
    holes = p.step(p.cells(150.0, (1.0, 1.0, 0.8), "SMOOTH_F1", 6.0), 0.34, 0.16)
    wide = p.times(p.step(p.cells(62.0, feature="SMOOTH_F1", shift=1.0), 0.3, 0.14), 0.9)
    pores = p.math("MAXIMUM", holes, wide)
    crumb = p.mix(p.times(pores, 0.75), p.ramp(p.noise(40.0, 3.0), (0.3, "EBCB8E"), (0.65, "FBEBC4")), "B98242")
    is_crumb = p.step(depth, 0.0022, 0.0045)
    p.color = p.mix(is_crumb, p.color, p.mix(p.step(depth, 0.010, 0.004), crumb, "D99F52"))
    p.rough = p.blend(is_crumb, p.blend(flour, 0.5, 0.95), 0.95)
    p.height = p.math("SUBTRACT", p.times(blisters, 0.35), p.times(p.times(pores, is_crumb), 1.0))
    p.relief = 0.0022

    return p.finish(hollow=0.03, depth=0.6, worn="F3C478", wear=0.45, rim=0.003, deep="6A2E0E")


def raw_flesh(name: str, flesh: tuple = ("8E1F26", "C23A3A", "DE6A5E"), fat: tuple = ("E9B7A0", "F8E3CF"), cap: float = 0.007, marble: float = 0.5) -> Paint:
    """Wet meat with its fat: "mark_depth" is the distance under the outside, so a cut shows the ring of fat and the marbling."""
    p = Paint(name)
    depth = p.attribute("mark_depth")
    grain = p.noise(70.0, 3.0, (0.35, 1.0, 1.0), 0.8)
    red = p.ramp(p.plus(p.times(grain, 0.6), p.times(p.noise(14.0, 2.0), 0.45)), (0.35, flesh[0]), (0.55, flesh[1]), (0.75, flesh[2]))
    veins = p.times(p.step(p.cells(34.0, (0.5, 1.0, 1.0), "DISTANCE_TO_EDGE", 1.0), 0.07, 0.015), p.step(p.noise(22.0, 2.0, shift=3.0), 0.42, 0.6))
    white = p.ramp(p.noise(44.0, 4.0, warp=0.5), (0.3, fat[0]), (0.65, fat[1]))
    ragged = p.plus(depth, p.times(p.math("SUBTRACT", p.noise(55.0, 3.0, shift=5.0), 0.5), cap * 1.5))
    is_fat = p.step(ragged, cap * 1.12, cap * 0.9)
    bare = p.times(p.step(p.noise(16.0, 3.0, warp=0.8, shift=9.0), 0.5, 0.56), p.step(depth, 0.002, 0.0005))
    is_fat = p.times(is_fat, p.math("SUBTRACT", 1.0, bare))
    p.color = p.mix(is_fat, p.mix(p.times(veins, marble), red, white), white)
    p.rough = p.blend(is_fat, 0.26, 0.4)
    p.height = p.plus(p.times(grain, 0.3), p.times(is_fat, 0.5))
    p.relief = 0.0016

    return p.finish(hollow=0.035, depth=0.6, worn="FFE9DC", wear=0.3, rim=0.003, deep="5A0E16")


def roasted(name: str, tones: tuple = ("4E1D0B", "9A4316", "D98632"), char: float = 0.5, wet: float = 0.24) -> Paint:
    """Roasted skin under a glaze: taut and golden on the high spots, dark and sticky in the wrinkles, black where the fire bit."""
    p = Paint(name)
    wrinkles = p.cells(70.0, (0.45, 1.0, 1.0), "DISTANCE_TO_EDGE", 2.0)
    folds = p.step(wrinkles, 0.0, 0.16)
    heat = p.plus(p.times(p.noise(17.0, 4.0, warp=0.9), 0.75), p.times(folds, 0.28))
    p.color = p.ramp(heat, (0.36, tones[0]), (0.56, tones[1]), (0.8, tones[2]))
    burnt = p.times(p.step(p.noise(24.0, 4.0, warp=0.6, shift=7.0), 0.56, 0.7), char)
    p.color = p.mix(burnt, p.color, "26100A")
    drops = p.step(p.cells(110.0, feature="SMOOTH_F1", shift=3.0), 0.24, 0.12)
    p.color = p.mix(p.times(drops, 0.4), p.color, "F0B050")
    p.rough = p.plus(wet, p.times(burnt, 0.5))
    p.height = p.plus(p.times(folds, 0.7), p.times(drops, 0.35))
    p.relief = 0.002

    return p.finish(hollow=0.03, depth=0.7, worn="FFC46A", wear=0.4, rim=0.004, deep="3A0F06")


def greens(name: str = "greens", dark: str = "2F6A2E", light: str = "8CC152") -> Paint:
    p = Paint(name)
    ribs = p.step(p.cells(60.0, (0.5, 1.0, 1.0), "DISTANCE_TO_EDGE"), 0.08, 0.0)
    p.color = p.mix(p.times(ribs, 0.4), p.ramp(p.noise(24.0, 3.0), (0.3, dark), (0.7, light)), "C9E08A")
    p.rough = p.value(0.55)
    p.height, p.relief = p.times(ribs, 0.4), 0.001

    return p.finish(hollow=0.02, worn="D8EE9A", wear=0.5, rim=0.0015, deep="17380F")


# ---------- pieces ----------

def leaf(root: tuple, along: float, length: float, width: float, droop: float, tilt: float = 0.0, waves: float = 5.0) -> Shape:
    """A salad leaf lying on the table: ruffled rim, a fold along the middle."""
    def place(u: float, v: float) -> tuple:
        across = (u - 0.5) * 2.0
        wide = width * math.sin(math.pi * min(1.0, v * 0.86 + 0.1)) ** 0.7
        ruffle = 0.10 * width * abs(across) ** 2 * math.sin(v * math.tau * waves + across * 2.0)

        return (v * length, across * wide, abs(across) * width * 0.28 + ruffle - droop * v * v)

    return sheet(place, 10, 16, 0.0016).moved(Matrix.Translation(root) @ turn(along, "Z") @ turn(tilt, "X"))


def shank(length: float, thick: float, knuckle: float) -> Clay:
    """A leg bone lying along +X from the origin: shaft, neck and two knuckles."""
    clay = Clay((-0.02, -knuckle * 2.4, -knuckle * 2.4), (length + knuckle * 2.2, knuckle * 2.4, knuckle * 2.4), knuckle / 14.0)
    clay.join(clay.path([(-0.015, 0, 0), (length * 0.5, 0, 0), (length, 0, 0)], [thick * 1.05, thick * 0.88, thick * 1.15]))

    for side in (-1.0, 1.0):
        clay.join(clay.ball((length + knuckle * 0.5, side * knuckle * 0.62, knuckle * 0.1), (knuckle * 1.02, knuckle * 0.86, knuckle * 0.95)), knuckle * 0.7)

    return clay.swell(clay.noise(1.2 / knuckle, 2) * knuckle * 0.05)


def haunch(seed: int, reach: float = 0.13, fat: float = 0.085, waist: float = 0.03, cut_at: float = None):
    """Meat on the bone: a thigh that narrows toward +X. Returns the clay before and after the cut on the left."""
    cell = 0.0018
    clay = Clay((-reach - 0.045, -fat * 1.3, -fat * 1.25), (reach + 0.02, fat * 1.3, fat * 1.25), cell, seed)
    clay.join(clay.ball((-reach * 0.42, 0.0, 0.0), (reach * 0.8, fat * 0.98, fat * 0.92)))
    clay.join(clay.ball((-reach * 0.1, fat * 0.24, fat * 0.12), (reach * 0.72, fat * 0.68, fat * 0.7)), 0.03)
    clay.join(clay.bar((0.0, 0.0, 0.0), (reach * 0.92, 0.0, 0.0), fat * 0.62, waist), 0.045)
    clay.join(clay.ball((-reach * 0.35, -fat * 0.5, -fat * 0.22), (reach * 0.56, fat * 0.46, fat * 0.5)), 0.02)  # o músculo da frente
    clay.swell(clay.noise(16.0, 3) * 0.006)

    return clay


# ---------- models ----------

def bread() -> None:
    """Country loaf with three deep cuts, the heel sliced off and the slice leaning on it."""
    forge = Forge("bread", "items")
    baked = crust()

    def dough(seed: int) -> Clay:
        clay = Clay((-0.165, -0.115, -0.075), (0.165, 0.115, 0.092), 0.0017, seed)
        clay.join(clay.ball((0.0, 0.0, -0.008), (0.152, 0.096, 0.078)))
        clay.join(clay.ball((0.03, 0.01, 0.0), (0.105, 0.088, 0.08)), 0.03)
        clay.swell(clay.noise(15.0, 3) * 0.007)

        return clay.keep(clay.side((0, 0, -0.058), (0, 0, -1)), 0.022)

    loaf = dough(3)
    skin = loaf.field.copy()

    for x, lean in ((-0.052, 26.0), (0.012, 30.0), (0.074, 34.0)):
        tilt = turn(lean, "Z") @ turn(24.0, "Y")
        loaf.cut(loaf.ball((x, 0.0, 0.076), (0.0135, 0.082, 0.03), tilt), 0.008)
        loaf.join(soft_low(loaf.ball((x + 0.0155, 0.004, 0.0655), (0.0055, 0.066, 0.011), tilt), loaf.field, 0.0), 0.007)

    loaf.cut(loaf.side((-0.085, 0.0, 0.0), (1.0, 0.12, 0.05)), 0.0015)
    loaf.swell(loaf.noise(90.0, 2) * 0.0009)
    forge.add(loaf.shape({"mark_depth": -skin}), baked, low=1500, reach=0.004)

    slice_of = dough(3)
    skin = slice_of.field.copy()
    slice_of.keep(slice_of.side((-0.03, 0, 0), (1.0, 0.0, 0.0)), 0.002).cut(slice_of.side((-0.052, 0, 0), (1.0, 0.0, 0.0)), 0.002)
    slice_of.swell(slice_of.noise(80.0, 2) * 0.0009)
    lying = Matrix.Translation((-0.118, -0.052, -0.026)) @ turn(-24.0, "Z") @ turn(-38.0, "Y") @ Matrix.Translation((0.041, 0.0, 0.0))
    forge.add(slice_of.shape({"mark_depth": -skin}), baked, low=520, place=lying, reach=0.003)
    forge.finish()


def boar_meat() -> None:
    """Raw boar leg: dark flesh, a thick cap of fat, the bone through the middle."""
    forge = Forge("boar_meat", "items")
    clay = haunch(5)
    skin = clay.field.copy()
    clay.cut(clay.side((-0.112, 0.0, 0.0), (1.0, 0.16, -0.05)), 0.003)
    clay.swell(clay.noise(60.0, 2) * 0.0012)
    forge.add(clay.shape({"mark_depth": -skin}), raw_flesh("flesh"), low=1500, reach=0.004)
    marrow = bone("leg")
    forge.add(shank(0.105, 0.0165, 0.0235).shape(), marrow, low=420, place=Matrix.Translation((0.095, 0, 0)), reach=0.002)
    forge.add(turned([(0.021, -0.006), (0.0225, 0.0), (0.021, 0.0035), (0.012, 0.0035), (0.0105, -0.002), (0.0, -0.002)], 18), marrow, place=Matrix.Translation((-0.1165, 0.0, 0.004)) @ turn(-90.0, "Y") @ turn(9.0, "X"))
    forge.finish()


def twine(name: str = "twine") -> Paint:
    p = Paint(name)
    fibres = p.noise(420.0, 2.0, (0.12, 1.0, 1.0))
    p.color = p.ramp(fibres, (0.3, "8A6B42"), (0.65, "D9BE8C"))
    p.rough, p.height, p.relief = p.value(0.9), fibres, 0.0008

    return p.finish(hollow=0.006, worn="F3E2BC", wear=0.4, rim=0.0012, deep="3A2412")


def loop_around(clay: Clay, spot: tuple, normal: tuple, radius: float, count: int = 40, lift: float = 0.001) -> list:
    """Points of a string pulled tight around the clay, in the plane through `spot`."""
    normal = Vector(normal).normalized()
    side = normal.cross(Vector((0.0, 0.0, 1.0))).normalized()
    other = normal.cross(side)
    line = []

    for step in range(count):
        ray = side * math.cos(math.tau * step / count) + other * math.sin(math.tau * step / count)
        reach = radius

        while reach > 0.0 and value_at(clay, Vector(spot) + ray * reach) > 0.0:
            reach -= clay.cell * 0.5

        line.append(Vector(spot) + ray * (reach + lift))

    return [(line[step - 1] + line[step] * 2.0 + line[(step + 1) % count]) / 4.0 for step in range(count)]


def value_at(clay: Clay, spot: Vector) -> float:
    index = [min(max(round((place - low) / clay.cell), 0), size - 1) for place, low, size in zip(spot, clay.low, clay.field.shape)]

    return float(clay.field[tuple(index)])


def raw_beef() -> None:
    """A thick T-bone steak, seen from the cut side: two muscles, the bone between them, a rim of fat."""
    forge = Forge("raw_beef", "items")
    clay = Clay((-0.155, -0.024, -0.115), (0.155, 0.024, 0.115), 0.0015, 11)
    flat = lambda center, radii, lean=0.0: clay.ball(center, (radii[0], 0.4, radii[1]), turn(lean, "Y"))  # noqa: E731
    clay.join(flat((-0.052, 0.0, 0.008), (0.088, 0.082), 14.0)).join(flat((0.07, 0.0, -0.012), (0.066, 0.056), -24.0), 0.045)
    clay.join(flat((0.125, 0.0, -0.05), (0.022, 0.02)), 0.04)
    clay.swell(clay.noise(17.0, 2, (1.0, 0.0, 1.0)) * 0.006)
    skin = clay.field.copy()
    clay.keep(numpy.abs(clay.y) - 0.0175 - clay.noise(14.0, 2) * 0.0022, 0.006)
    clay.swell(clay.noise(55.0, 2) * 0.0011)
    leaning = turn(-16.0, "Z") @ turn(-14.0, "X")
    forge.add(clay.shape({"mark_depth": -skin}), raw_flesh("beef", ("7E1820", "B02B2E", "D4574C"), cap=0.0085, marble=0.75), low=1100, place=leaning, reach=0.003)
    rib = Clay((-0.05, -0.027, -0.07), (0.09, 0.027, 0.105), 0.0015, 12)
    rib.join(rib.path([(0.022, 0.0, 0.088), (0.02, 0.0, 0.03), (0.026, 0.0, -0.045)], [0.0135, 0.0095, 0.008], 0.01))
    rib.join(rib.path([(-0.022, 0.0, 0.086), (0.022, 0.0, 0.082), (0.066, 0.0, 0.07)], [0.0085, 0.0145, 0.0075], 0.01), 0.014)
    rib.swell(rib.noise(60.0, 2) * 0.0016)
    rib.keep(numpy.abs(rib.y) - 0.0192, 0.004)
    forge.add(rib.shape(), bone("chine", wear=0.25), low=420, place=leaning, reach=0.002)
    forge.finish()


def raw_pork() -> None:
    """A rack of four ribs: pale loin under a blanket of fat, the bones scraped clean."""
    forge = Forge("raw_pork", "items")
    clay = Clay((-0.14, -0.09, -0.085), (0.14, 0.09, 0.075), 0.0017, 21)
    clay.join(clay.bar((-0.16, 0.0, -0.03), (0.16, 0.0, -0.03), 0.05))
    clay.join(clay.bar((-0.16, 0.03, 0.005), (0.16, 0.03, 0.005), 0.033), 0.03)

    for step in range(4):
        x = -0.078 + step * 0.055
        clay.join(clay.path([(x, -0.035, -0.02), (x + 0.004, -0.028, 0.03)], [0.021, 0.013]), 0.018)

    clay.swell(clay.noise(18.0, 3) * 0.005)
    skin = clay.field.copy()
    clay.cut(clay.side((-0.108, 0.0, 0.0), (1.0, 0.1, 0.0)), 0.003).keep(clay.side((0.112, 0.0, 0.0), (1.0, -0.1, 0.0)), 0.006)
    clay.swell(clay.noise(60.0, 2) * 0.0011)
    forge.add(clay.shape({"mark_depth": -skin}), raw_flesh("pork", ("B4545A", "D98482", "EFB0A6"), ("F0CDBB", "FFF1E4"), 0.0095, 0.35), low=1300, reach=0.004)
    scraped = bone("ribs", wear=0.3)

    for step in range(4):
        x = -0.078 + step * 0.055
        reach = 0.112 - 0.006 * step
        rib = Clay((x - 0.02, -0.06, -0.03), (x + 0.032, 0.075, 0.135), 0.0014, 30 + step)
        rib.join(rib.path([tuple(spot) for spot in curve([(x, -0.036, -0.02), (x + 0.003, -0.03, 0.045), (x + 0.007, 0.004, 0.09), (x + 0.01, 0.048, reach)], 9)], [0.0085] * 6 + [0.0088, 0.0095, 0.0105], 0.004))
        rib.swell(rib.noise(70.0, 2) * 0.0012)
        forge.add(rib.shape(), scraped, low=230, reach=0.002)

    forge.finish()


def roast_meat() -> None:
    """A joint from the inn's spit: tied with string, glazed, a sprig on top and two leaves under it."""
    forge = Forge("roast_meat", "items")
    clay = haunch(8, 0.12, 0.08, 0.026)
    skin = clay.field.copy()
    loops = [loop_around(clay, (x, 0.0, 0.0), (1.0, lean, 0.0), 0.12) for x, lean in ((-0.075, 0.12), (-0.03, -0.05), (0.016, 0.08))]

    for line in loops:  # a corda morde a carne
        for start, end in zip(line, line[1:] + line[:1]):
            clay.field += 0.0052 * numpy.exp(-(clay.bar(start, end, 0.0) / 0.0062) ** 2) / 2.2

    clay.cut(clay.side((-0.112, 0.0, 0.0), (1.0, 0.22, 0.0)), 0.004)
    clay.swell(clay.noise(75.0, 2) * 0.0012)
    skinned = roasted("skin")
    depth = skinned.attribute("mark_depth")
    inside = skinned.step(skinned.plus(depth, skinned.times(skinned.noise(60.0, 3.0, shift=2.0), 0.004)), 0.004, 0.011)
    sliced = skinned.ramp(skinned.plus(skinned.times(skinned.noise(60.0, 3.0, (1.0, 1.0, 0.25), 0.6), 0.5), skinned.times(skinned.step(depth, 0.008, 0.06), 0.5)), (0.25, "8C4A2A"), (0.5, "B87050"), (0.8, "E0A08A"))
    skinned.color = skinned.mix(inside, skinned.color, sliced)
    forge.add(clay.shape({"mark_depth": -skin}), skinned, low=1700, reach=0.004)
    forge.add(shank(0.095, 0.0145, 0.021).shape(), bone("leg", "9A7040", "D9BE8E", "F2E4C2"), low=380, place=Matrix.Translation((0.09, 0, 0)))
    string = twine()

    for line in loops:
        forge.add(braid(line, 0.0036, 2, 0.013, 5, True), string)

    knot = loops[1][10]
    forge.add(tube(curve([knot, knot + Vector((0.012, -0.012, 0.014)), knot + Vector((0.03, -0.02, 0.006))], 8), 0.002, 5), string)
    forge.add(tube(curve([knot, knot + Vector((-0.012, -0.014, 0.012)), knot + Vector((-0.022, -0.028, -0.004))], 8), 0.002, 5), string)
    salad = greens()
    forge.add([leaf((0.02, -0.03, -0.074), 205.0, 0.17, 0.05, 0.012, 6.0), leaf((-0.02, -0.02, -0.077), 318.0, 0.16, 0.05, 0.02), leaf((-0.03, 0.03, -0.079), 152.0, 0.15, 0.048, 0.02)], salad, reach=0.0008)
    forge.finish()


def roasted_boar_meat() -> None:
    """The boar's leg done over an open fire: scored to the bone, black at the ridges, a green stick through it."""
    forge = Forge("roasted_boar_meat", "items")
    clay = haunch(14, 0.13, 0.09, 0.03)
    clay.swell(clay.noise(9.0, 2, seed=4) * 0.007)
    skin = clay.field.copy()

    for x in (-0.09, -0.045, 0.0):  # talhos que abriram no fogo
        clay.cut(clay.ball((x, -0.042, 0.052), (0.0075, 0.07, 0.034), turn(12.0, "Z") @ turn(38.0, "X")), 0.009)

    clay.swell(clay.noise(75.0, 2) * 0.0014)
    skinned = roasted("skin", ("35120A", "8A3A12", "CE7A28"), 0.85, 0.2)
    opened = skinned.step(skinned.attribute("mark_depth"), 0.005, 0.012)
    skinned.color = skinned.mix(opened, skinned.color, skinned.ramp(skinned.noise(80.0, 3.0, (1.0, 0.3, 1.0), 0.5), (0.3, "A8502E"), (0.7, "E39A6C")))
    forge.add(clay.shape({"mark_depth": -skin}), skinned, low=1700, reach=0.004)
    forge.add(shank(0.1, 0.017, 0.0245).shape(), bone("leg", "7A5230", "CDAA74", "EFDDB6"), low=380, place=Matrix.Translation((0.1, 0, 0)))
    stick = wood("stick", "4F5A2A", "7D7B3C", "B0A45C", 2.0)
    forge.add(tube(curve([(-0.215, -0.03, -0.05), (-0.13, -0.012, -0.02), (0.0, 0.0, 0.0)], 9), lambda share: 0.0085 + 0.0015 * math.sin(share * 9.0), 8), stick)
    forge.add(tube(curve([(-0.16, -0.018, -0.03), (-0.19, 0.012, -0.012), (-0.225, 0.03, 0.012)], 7), lambda share: 0.0068 - 0.002 * share, 7), stick)
    forge.finish()


def stew() -> None:
    """A turned bowl full to the rim: chunks of meat, carrot and potato in thick broth, green on top, the spoon standing in it."""
    forge = Forge("stew", "items")
    bowl = wood("bowl", "4E2E1A", "87562F", "BC8450", 1.4)
    profile = [(0.05, -0.075), (0.054, -0.07), (0.052, -0.062), (0.074, -0.05), (0.106, -0.022), (0.124, 0.012), (0.129, 0.03), (0.13, 0.036), (0.126, 0.041), (0.12, 0.039), (0.116, 0.03), (0.108, 0.012)]
    forge.add(turned(profile, 40, 50.0), bowl)

    for z, radius in ((0.018, 0.1262), (-0.03, 0.0985)):
        forge.add(turned([(radius, z - 0.0022), (radius + 0.0022, z), (radius, z + 0.0022)], 40, 80.0), bowl)

    broth = Paint("broth")
    cloud = broth.noise(24.0, 4.0, warp=1.2)
    fat = broth.step(broth.cells(75.0, feature="SMOOTH_F1"), 0.3, 0.24)
    broth.color = broth.mix(broth.times(fat, 0.55), broth.ramp(cloud, (0.3, "7A2E0C"), (0.5, "A94C14"), (0.72, "D07A26")), "F2AE4C")
    broth.rough, broth.height, broth.relief = broth.value(0.16), broth.plus(broth.times(fat, 0.3), cloud), 0.003
    broth.finish(hollow=0.03, depth=0.7, wear=0.0, deep="3A1204")
    soup = Clay((-0.12, -0.12, 0.005), (0.12, 0.12, 0.05), 0.002, 3)
    soup.join(soup.z - 0.026 - soup.noise(20.0, 2, (1.0, 1.0, 0.0)) * 0.0022)
    dice = forge.random
    chunks = []

    def spots(count: int, gap: float, taken: list) -> list:
        found = []

        while len(found) < count:
            angle, reach = dice.uniform(0.0, math.tau), 0.088 * math.sqrt(dice.random())
            spot = Vector((reach * math.cos(angle), reach * math.sin(angle), 0.0))

            if all((spot - other).length > gap for other in taken + found):
                found.append(spot)

        return found

    taken = [Vector((0.045, 0.03, 0.0))]  # o lugar da colher
    meat, carrot, potato = roasted("chunk", ("4A1D0E", "7C3A1C", "B06A38"), 0.2, 0.32), Paint("carrot"), Paint("potato")
    rings = carrot.step(carrot.math("PINGPONG", carrot.node("ShaderNodeVectorMath", {0: carrot.local((1.0, 1.0, 0.0))}, operation="LENGTH").outputs["Value"], 0.005), 0.0012, 0.003)
    carrot.color = carrot.mix(carrot.times(rings, 0.35), carrot.ramp(carrot.noise(60.0, 3.0), (0.3, "D8570E"), (0.7, "FF9A2E")), "FFC065")
    carrot.rough = carrot.value(0.35)
    carrot.finish(hollow=0.02, worn="FFD890", wear=0.5, rim=0.002, deep="6A1E04")
    potato.color = potato.ramp(potato.noise(46.0, 4.0, warp=0.4), (0.3, "D9A94A"), (0.7, "F7DE8E"))
    potato.rough = potato.value(0.5)
    potato.finish(hollow=0.02, worn="FFF3C4", wear=0.5, rim=0.003, deep="6A3A0C")

    for kind, count, gap in ((meat, 6, 0.042), (potato, 5, 0.038), (carrot, 6, 0.032)):
        for spot in spots(count, gap, taken):
            taken.append(spot)
            size = dice.uniform(0.017, 0.022)
            lump = Clay((-0.034, -0.034, -0.034), (0.034, 0.034, 0.034), 0.0014, dice.randrange(999))
            lean = turn(dice.uniform(-28, 28), "X") @ turn(dice.uniform(-28, 28), "Y") @ turn(dice.uniform(0, 360), "Z")

            if kind is carrot:
                disc = numpy.maximum(numpy.sqrt(lump.x ** 2 + lump.y ** 2) - size * 0.98, numpy.abs(lump.z) - size * 0.42)
                lump.join(disc).swell(lump.noise(50.0, 2) * 0.0016)
            else:
                lump.join(lump.box((0, 0, 0), (size, size * 0.82, size * 0.72), size * 0.34)).swell(lump.noise(38.0, 3) * (0.0045 if kind is meat else 0.002))

            place = Matrix.Translation(spot + Vector((0.0, 0.0, 0.027 + dice.uniform(-0.002, 0.006)))) @ lean
            forge.add(lump.shape({"mark_depth": -lump.field}), kind, low=130, place=place, reach=0.002)

    forge.add(soup.shape(), broth, low=260, reach=0.002)
    herbs = greens("herbs", "2E7A34", "9BD35E")

    for step in range(5):
        spot = Vector((-0.012 + 0.016 * math.cos(step * 1.26), -0.012 + 0.016 * math.sin(step * 1.26), 0.045 + 0.003 * (step % 2)))
        chunks.append(leaf(tuple(spot), step * 72.0 + 10.0, 0.034, 0.011, -0.004, 12.0, 2.0))

    forge.add(chunks, herbs, reach=0.0008)
    spoon = [(0.035, 0.02, 0.01), (0.06, 0.044, 0.05), (0.092, 0.075, 0.1), (0.122, 0.104, 0.15)]
    forge.add(tube(curve(spoon, 12), lambda share: 0.0062 + 0.003 * share ** 4 + 0.0025 * (1.0 - share) ** 3, 9, squash=(1.25, 0.8), pointed=False), wood("spoon", "5C3A20", "9A6A3E", "CB9A62", 2.0))
    forge.finish()


FOOD = {"bread": bread, "stew": stew, "boar_meat": boar_meat, "raw_beef": raw_beef, "raw_pork": raw_pork, "roast_meat": roast_meat, "roasted_boar_meat": roasted_boar_meat}
