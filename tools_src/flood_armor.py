"""Armadura da guarda da cheia. python3 tools_src/flood_armor.py após build_apparel."""
from math import sin, cos, pi
from pathlib import Path

import numpy as np

from forge_mesh import Forge


def blend(top, bottom, start, end):
    def mix(p):
        t = min(1., max(0., (p[1]-start)/(end-start)))
        return {top: t, bottom: 1.-t}
    return mix


def seal(f, bone, x, y, z, scale):
    # O elo aberto e o prumo de medir a água.
    def path(points):
        return [(x+u*scale, y+v*scale, z+scale*.06) for u, v in points]
    for s in (-1, 1):
        rim = [(0, -1.4), (.72*s, -.18), (.68*s, .51), (.28*s, .96)]
        f.wire("gold", bone, path(rim), scale*np.array([.06, .115, .1, .015]))
    f.jewel("gold", bone, (x, y, z), (scale*.38, scale*1.1, scale*.28), 4)
    f.jewel("glass", bone, (x, y, z+.15*scale), (scale*.26, scale*.8, scale*.18), 4)


def helm(f, female):
    bone = "Head"
    lift = -.05 if female else 0

    def dome(x, y, z, t, i):
        return x, y+lift, z + .009*max(cos(t), 0)**14
    f.loft("blue", bone, [
        (1.539, .068, .087, -.013), (1.572, .104, .127), (1.689, .121, .144, -.01),
        (1.762, .111, .134, -.012), (1.811, .078, .104, -.025),
        (1.844, .026, .05, -.042), (1.85, 0, 0, -.06)], 24, dome)

    def visor(x, y, z, t, i):
        ridge = max(cos(t), 0)**9
        return x, y+lift-.027*ridge, z+.028*ridge
    for mat, profile, arc in [
        ("iron", [(1.561, .077, .124), (1.582, .096, .139), (1.683, .125, .159)], 1.58),
        ("iron", [(1.713, .132, .164), (1.732, .129, .155),
                  (1.794, .09, .116, -.015), (1.833, .051, .076, -.046)], 1.69),
        ("felt", [(1.681, .123, .155), (1.714, .124, .157)], 1.44),
        ("glass", [(1.691, .125, .157), (1.700, .126, .159)], 1.07)
    ]:
        rows = f.loft(mat, bone, profile, 24, visor, (-arc, arc))
        if mat == "iron":
            f.wire("gold", bone, rows[0], .004)
            f.wire("edge", bone, rows[-1], .0025)
    # Nervura da testa recua até o bico da nuca.
    crest = [(0, lift+y, z) for y, z in [
        (1.63, .187), (1.69, .196), (1.772, .155), (1.839, .07), (1.871, -.055),
        (1.849, -.146), (1.799, -.203)]]
    f.wire("gold", bone, crest, [.001, .01, .016, .021, .025, .016, .001], 8)
    f.wire("glass", bone, [(x, y+.018, z) for x, y, z in crest[3:]], [.003, .007, .004, .0002])
    for sign in (-1, 1):
        f.jewel("gold", bone, (.127*sign, 1.701+lift, 0), (.018, .04, .04), 12)
        f.jewel("glass", bone, (.142*sign, 1.701+lift, 0), (.006, .021, .016), 4)
        for a in (.4, .59, .78, .97):
            line = [visor(sign*w*sin(a), y, d*cos(a), a, 0)
                    for y, w, d in [(1.611, .109, .149), (1.662, .122, .159)]]
            f.wire("felt", bone, line, [.001, .0045])
        # Caneluras convergem atrás do visor.
        for a in (.45, .87, 1.28):
            line = [visor(sign*w*sin(a), y, d*cos(a)+z, a, 0) for y, w, d, z in
                    [(1.728, .132, .158, 0), (1.792, .094, .119, -.015),
                     (1.83, .055, .08, -.045), (1.852, .018, .05, -.064)]]
            f.wire("edge", bone, line, [.001, .004, .003, .001])
    for i in range(2):
        y = 1.557+lift+i*.044
        nape = f.loft("iron", bone, [(y, .122, .166, -.009), (y+.069, .119, .139)],
                      16, span=(1.47, 2*pi-1.47))
        f.wire("gold" if i == 0 else "edge", bone, nape[0], .003)


def cuirass(f, female):
    lift = -.025 if female else 0
    shoulder = 1.418 if female else 1.456
    sx, extra = (.91, .027) if female else (1., 0.)
    spine = blend("spine_03", "spine_02", 1.17+lift, 1.36+lift)
    waist = blend("spine_02", "spine_01", 1.09+lift, 1.21+lift)

    def shape(x, y, z, t, i):
        ridge = max(cos(t), 0)
        return x*sx, y+lift-.055*ridge**5, z+.023*ridge**18 + extra*ridge
    breast = f.loft("iron", spine, [
        (1.257, .181, .139), (1.281, .196, .153), (1.396, .222, .18, -.003),
        (1.483, .218, .164, -.009), (1.53, .192, .14, -.018),
        (1.562, .111, .106, -.028)], 32, shape)
    f.wire("gold", spine, breast[0], .007)
    f.wire("edge", spine, breast[1], .003)
    for s in (-1, 1):
        for k in (1, 2, 3, 4):
            points = [row[16+s*min(7, k+offset)] for row, offset in zip(breast, [-1, 0, 1, 2, 2])]
            f.wire("edge" if k != 1 else "gold", spine, points,
                   [.0015, .005, .006, .004, .0008])
        for k in (2, 4, 6):
            f.jewel("gold", spine, breast[1][16+s*k], (.007, .007, .007))
    seal(f, spine, 0, 1.357+lift, .202+extra, .063)
    # Três lâminas recolhem ventre e flancos sob o peitoral.
    for j in range(3):
        y, w, d = 1.111+j*.052, .164+j*.011, .131+j*.007
        ring = f.loft("blue", waist, [(y, w, d), (y+.018, w+.006, d+.004),
                                      (y+.088, w+.005, d+.003)], 24, shape)
        f.wire("edge", waist, ring[0], .003)
    collar = f.loft("blue", "spine_03", [
        (1.522, .157, .13, -.018), (1.592, .113, .114, -.024),
        (1.619, .122, .123, -.024)], 24, shape)
    f.wire("gold", "spine_03", collar[-1], .005)
    belt = blend("spine_01", "pelvis", .974+lift, 1.081+lift)
    for j in range(2):
        y = .965+j*.058
        rim = f.loft("iron", belt, [(y, .212-j*.012, .175-j*.011),
                                    (y+.084, .175-j*.007, .148-j*.007)], 24, shape)
        f.wire("edge", belt, rim[0], .0035)
    strap = f.loft("wrap", belt, [(1.067, .184, .156), (1.126, .18, .148)], 24, shape)
    for row in strap:
        f.wire("gold", belt, row, .003)
    seal(f, belt, 0, 1.043+lift, .181+extra, .031)
    for side, s in (("l", 1), ("r", -1)):
        # As escarcelas dobram separadas, com a perna correspondente.
        leg = blend("pelvis", "thigh_"+side, .856+lift, .986+lift)
        for j in range(3):
            y = .776+j*.061+lift
            def tasset(x, h, z, t, i):
                return s*x, h-.038*sin(2*t), z
            rows = f.loft("blue" if j == 0 else "iron", leg, [
                (y, .26-j*.014, .199-j*.009), (y+.019, .259-j*.014, .198-j*.009),
                (y+.108, .219-j*.014, .167-j*.009)], 14, tasset, (.19, 2.27), s < 0)
            f.wire("gold" if j == 0 else "edge", leg, rows[0], .004)
            for k in (1, 12):
                f.jewel("gold", leg, rows[1][k], (.007, .007, .007))
        # Calota no ombro e duas escamas no braço. O topo segue a clavícula.
        x0 = (.164 if female else .199)*s
        z0 = -.056
        for j in (2, 1, 0):
            bone = ("clavicle_" if j == 0 else "upperarm_") + side
            def pauldron(x, y, z, t, i):
                return x0+x+s*.048*j, shoulder+y+.027*abs(sin(t)), z+z0
            h = .01-j*.036
            dome = f.loft("iron" if j != 1 else "blue", bone, [
                (h-.031, .122-j*.013, .155-j*.015), (h-.016, .128-j*.013, .155-j*.015),
                (h+.046, .112-j*.012, .135-j*.014), (h+.096, .072, .092),
                (h+.128, .014, .023), (h+.128, 0, 0)], 20, pauldron)
            f.wire("gold" if j == 0 else "edge", bone, dome[0], .004)
            if j == 0:
                for k in range(6, 15, 2):
                    f.wire("edge", bone, [row[k] for row in dome[:5]], [.002,.005,.006,.004,.001])
                seal(f, bone, x0, shoulder+.014, .096, .027)


def gloves(f, female):
    for side, s in (("l", 1), ("r", -1)):
        y0, x0, z0 = (1.418, .641, -.054) if female else (1.456, .683, -.066)
        bone = "lowerarm_"+side

        def arm(x, y, z, t, i):
            return s*(x0+y), y0-x, z0+z
        for j in range(3):
            x, r = -.244+j*.072, .089-.009*j
            row = f.loft("iron" if j != 1 else "blue", bone, [
                (x, r, r), (x+.014, r+.003, r+.003), (x+.105, r-.014, r-.012)],
                16, arm, flip=s < 0)
            f.wire("gold" if j == 0 else "edge", bone, row[0], .003)
            for k in (6, 8, 10):
                f.wire("edge", bone, [r[k] for r in row], [.001, .004, .002])
        bone = "hand_"+side
        for j in range(3):
            x = -.025+.043*j
            back = f.loft("iron", bone, [(x, .065, .08), (x+.057, .068-j*.005, .074)],
                          10, arm, (-pi, -.18), s < 0)
            f.wire("gold" if j == 0 else "edge", bone, back[0], .003)


def boots(f, female):
    for side, s in (("l", 1), ("r", -1)):
        x0 = (.111 if female else .091)*s
        bone = "calf_"+side

        def leg(x, y, z, t, i):
            return x0+x, y, z+.012*cos(t)**12
        shin = f.loft("iron", bone, [
            (.118, .073, .068, -.052), (.21, .069, .075, -.064),
            (.38, .092, .12, -.052), (.467, .093, .123, -.046)], 16, leg, (-1.79, 1.79))
        for i in (0, -1):
            f.wire("gold", bone, shin[i], .004)
        for i in (4, 6, 8, 10, 12):
            f.wire("edge", bone, [row[i] for row in shin], [.001, .004, .006, .001])
        for y, w, d in [(.172, .086, .112), (.367, .095, .125)]:
            f.loft("wrap", bone, [(y, w, d, -.058, x0), (y+.025, w, d, -.058, x0)], 16)
        knee = blend("thigh_"+side, bone, .486, .59)
        f.jewel("blue", knee, (x0, .533, .051), (.096, .117, .07))
        seal(f, knee, x0, .53, .121, .035)
        for j in range(3):
            def toe(x, y, z, t, i):
                return x0-z, .034-x, y
            z, r = .017+.047*j, .108-.011*j
            toe_cap = f.loft("iron", "foot_"+side, [(z, r, .084), (z+.052, r-.013, .081),
                             (z+.082, r-.046, .059)], 12, toe, (-pi, 0))
            f.wire("edge", "foot_"+side, toe_cap[0], .003)


PIECES = {"elmo_ferro": helm, "peitoral_ferro": cuirass,
          "manoplas_ferro": gloves, "grevas_ferro": boots}


def plate(path, piece, sex):
    f = Forge(path)
    PIECES[piece](f, sex.lower() == "female")
    f.save(path)


if __name__ == "__main__":
    for sex in ("male", "female"):
        for part in PIECES:
            plate(Path(f"art/apparel/{part}_{sex}.glb"), part, sex)
