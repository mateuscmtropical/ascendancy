"""Lança de ferro da Corrente. Rodar da raiz com Python e NumPy."""
from math import sin, cos, tau
from pathlib import Path

import numpy as np

from forge_mesh import Forge


def shaft(f):
    def turn(name, profile):
        f.loft(name, None, [(h, r, r) for h, r in profile], 12)

    turn("blue", [(-.795, .011), (-.743, .022), (-.59, .017), (.32, .018),
                  (.676, .021), (.81, .033), (.846, .009)])
    turn("edge", [(-.813, 0), (-.755, .031), (-.72, .025), (-.692, .021)])
    turn("gold", [(.626, .021), (.724, .031), (.739, .031), (.772, .026)])
    turn("iron", [(.74, .028), (.803, .046), (.85, .024)])
    for y, r in [(-.704, .027), (-.581, .022), (-.385, .022), (-.124, .023),
                 (.136, .022), (.368, .022), (.573, .025), (.68, .03), (.785, .041)]:
        turn("gold", [(y-.012, r-.005), (y-.005, r+.002), (y+.006, r+.002), (y+.013, r-.005)])
    for y in (-.571, .594, .652, .719, .764):
        r = .023 if y < .65 else .032
        turn("glass", [(y, r), (y+.007, r)])
    for start, end in [(-.572, -.392), (-.115, .126)]:
        turn("wrap", [(start, .021), (end, .021)])
        pts = [(.021*sin(t*tau*7), start+(end-start)*t, .021*cos(t*tau*7))
               for t in np.linspace(0., 1., 85)]
        f.wire("felt", None, pts, .0017, 4)
    for angle in (0., tau/3, 2*tau/3):
        f.wire("gold", None, [(.021*sin(angle+t*tau), .149+t*.478, .021*cos(angle+t*tau))
                              for t in np.linspace(0., 1., 32)], .002, 4)


def point(f):
    # Dois ganchos de amarração cercam o prumo. A aresta de cada bisel tem normal própria.
    for s in (-1, 1):
        hook = [(s*x, y, 0) for x, y in [
            (.009, .743), (.036, .82), (.086, .867), (.107, .956),
            (.081, 1.022), (.029, 1.069), (.019, 1.14)]]
        f.wire("blue", None, hook, [.014, .03, .029, .021, .019, .012, .001], 8)
        f.wire("edge", None, [(x+s*d, y, z) for (x, y, z), d in
               zip(hook, [.016, .021, .024, .02, .015, .01, .001])],
               [.001, .007, .01, .006, .005, .003, .001])
        f.wire("gold", None, [(x, y, z+d) for (x, y, z), d in
               zip(hook, [.016, .028, .029, .022, .019, .012, .001])],
               [.001, .006, .006, .005, .005, .005, .001])
        f.wire("gold", None, [(s*.048, .837, 0), (s*.101, .808, 0), (s*.14, .714, 0)],
               [.024, .015, .0003])
        f.jewel("glass", None, (s*.086, .87, 0), (.014, .04, .033), 6)
    f.jewel("gold", None, (0, .922, 0), (.037, .151, .022), 4)
    f.jewel("glass", None, (0, .923, 0), (.024, .108, .03), 4)
    shape = [(1.008, .003, .008), (1.047, .046, .024), (1.101, .066, .028),
             (1.216, .039, .021), (1.363, .0003, .0003)]
    for s in (-1, 1):
        for face in (-1, 1):
            rib = []
            bevel = []
            for y, w, d in shape:
                seam = (s*w*.69, y, face*d*.45)
                rib.append([(0., y, face*d), seam])
                bevel.append([seam, (s*w, y, 0.)])
            f.surface("iron", None, rib, s != face)
            f.surface("edge", None, bevel, s != face)
        f.wire("glass", None, [(0, y, s*d) for y, w, d in shape],
               [.001, .006, .006, .004, .0001], 4)


def main():
    f = Forge()
    shaft(f)
    point(f)
    for name, h in [("blade_base", .768), ("blade_tip", 1.363),
                    ("grip_main", 0.), ("grip_off", -.48)]:
        f.g["nodes"].append(dict(name=name, translation=[0, h, 0]))
    f.g["nodes"].append(dict(name="tidewake", mesh=0))
    f.g["scenes"][0]["nodes"] = list(range(len(f.g["nodes"])))
    f.save(Path("art/weapons/tidewake.glb"))


if __name__ == "__main__":
    main()
