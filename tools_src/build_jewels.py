"""The necklaces and rings of the inventory (features/inventory/jewels.gd), each in art/items/<name>.glb.

They are only ever seen as an icon (features/inventory/item_icons.gd), so each one is drawn large and
simple: a chain with one thing hanging from it, or a band with one thing on it. Plain Python, no Blender:
the shapes are tubes along a path, lathed profiles, boxes and flat-faced gems, written straight to glTF.

Usage: python tools_src/build_jewels.py
"""

import json
import math
import struct
from pathlib import Path

OUTPUT_DIR = Path(__file__).resolve().parent.parent / "art" / "items"

# name: linear color, metallic, roughness, emission strength
MATERIALS = {
    "leather": ((0.13, 0.055, 0.025), 0.0, 0.8, 0.0),
    "ivory": ((0.84, 0.74, 0.55), 0.0, 0.4, 0.0),
    "bronze": ((0.55, 0.27, 0.09), 0.35, 0.35, 0.0),
    "copper": ((0.75, 0.27, 0.12), 0.35, 0.3, 0.0),
    "copper_dark": ((0.42, 0.13, 0.06), 0.35, 0.35, 0.0),
    "silver": ((0.68, 0.72, 0.8), 0.35, 0.28, 0.0),
    "steel": ((0.27, 0.31, 0.38), 0.35, 0.35, 0.0),
    "gold": ((0.95, 0.56, 0.1), 0.35, 0.28, 0.0),
    "moon": ((0.3, 0.62, 0.95), 0.0, 0.12, 0.35),
    "lake": ((0.02, 0.42, 0.5), 0.0, 0.1, 0.45),
    "lake_pale": ((0.35, 0.85, 0.85), 0.0, 0.1, 0.3),
    "ruby": ((0.75, 0.015, 0.03), 0.0, 0.1, 0.4),
    "leaf": ((0.03, 0.5, 0.16), 0.0, 0.12, 0.3),
}


def add(a, b):
    return tuple(x + y for x, y in zip(a, b))


def sub(a, b):
    return tuple(x - y for x, y in zip(a, b))


def mul(a, k):
    return tuple(x * k for x in a)


def dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def unit(a):
    size = math.sqrt(dot(a, a)) or 1.0
    return mul(a, 1.0 / size)


class Jewel:
    """Points, normals and triangles, by material."""

    def __init__(self):
        self.parts = {}

    def _put(self, material, points, normals, triangles):
        part = self.parts.setdefault(material, ([], [], []))
        first = len(part[0])
        part[0].extend(points)
        part[1].extend(normals)

        for a, b, c in triangles:
            face = cross(sub(points[b], points[a]), sub(points[c], points[a]))
            around = add(add(normals[a], normals[b]), normals[c])
            part[2].extend(first + i for i in ((a, b, c) if dot(face, around) >= 0.0 else (a, c, b)))

    def tube(self, material, path, radii, closed=False, sides=10, up=(0.0, 0.0, 1.0)):
        """A round tube along path; radii is one number or one per point."""
        count = len(path)
        radii = radii if isinstance(radii, list) else [radii] * count
        points, normals, triangles = [], [], []

        for i, center in enumerate(path):
            before = path[(i - 1) % count] if closed or i > 0 else path[i]
            after = path[(i + 1) % count] if closed or i < count - 1 else path[i]
            along = unit(sub(after, before))
            side = unit(cross(along, up))
            over = cross(side, along)

            for s in range(sides):
                turn = math.tau * s / sides
                out = add(mul(side, math.cos(turn)), mul(over, math.sin(turn)))
                points.append(add(center, mul(out, radii[i])))
                normals.append(out)

        for i in range(count if closed else count - 1):
            for s in range(sides):
                a, b = i * sides + s, i * sides + (s + 1) % sides
                c, d = (a + sides) % (count * sides), (b + sides) % (count * sides)
                triangles += [(a, b, d), (a, d, c)]

        self._put(material, points, normals, triangles)

    def lathe(self, material, profile, center, axis=(0.0, 0.0, 1.0), sides=40, squash=1.0):
        """profile: (radius, height along axis) from one end to the other; squash narrows it across."""
        side = unit(cross(axis, (0.0, 1.0, 0.0) if abs(axis[1]) < 0.9 else (1.0, 0.0, 0.0)))
        over = cross(axis, side)
        points, normals, triangles = [], [], []

        for i, (radius, height) in enumerate(profile):
            r0, h0 = profile[max(i - 1, 0)]
            r1, h1 = profile[min(i + 1, len(profile) - 1)]
            slope = unit((h1 - h0, r0 - r1))

            for s in range(sides):
                turn = math.tau * s / sides
                out = add(mul(side, math.cos(turn) * squash), mul(over, math.sin(turn)))
                points.append(add(center, add(mul(out, radius), mul(axis, height))))
                normals.append(unit(add(mul(out, slope[0]), mul(axis, slope[1]))))

        for i in range(len(profile) - 1):
            for s in range(sides):
                a, b = i * sides + s, i * sides + (s + 1) % sides
                triangles += [(a, b, b + sides), (a, b + sides, a + sides)]

        self._put(material, points, normals, triangles)

    def facets(self, material, rings, center, axis=(0.0, 0.0, 1.0)):
        """A cut gem: rings of points (across, up, along the axis), each ring joined to the next by flat
        faces; a ring of one point is a tip. The first and the last ring are closed."""
        side = unit(cross((0.0, 1.0, 0.0) if abs(axis[1]) < 0.9 else (0.0, 0.0, -1.0), axis))
        over = cross(axis, side)
        rings = [
            [add(center, add(add(mul(side, x), mul(over, y)), mul(axis, z))) for x, y, z in ring]
            for ring in rings
        ]
        faces = [ring for ring in (rings[0], rings[-1]) if len(ring) > 1]

        for lower, upper in zip(rings, rings[1:]):
            size = max(len(lower), len(upper))

            for i in range(size):
                j = (i + 1) % size
                corners = [lower[i % len(lower)], lower[j % len(lower)], upper[j % len(upper)], upper[i % len(upper)]]
                faces.append([p for k, p in enumerate(corners) if p not in corners[:k]])

        everything = [p for ring in rings for p in ring]
        middle = mul((sum(p[0] for p in everything), sum(p[1] for p in everything), sum(p[2] for p in everything)),
                     1.0 / len(everything))

        for face in faces:
            normal = unit(cross(sub(face[1], face[0]), sub(face[2], face[0])))
            normal = normal if dot(normal, sub(face[0], middle)) > 0.0 else mul(normal, -1.0)
            self._put(material, face, [normal] * len(face), [(0, i, i + 1) for i in range(1, len(face) - 1)])

    def box(self, material, center, size):
        x, y, z = (s * 0.5 for s in size)
        ring = [(-x, -y), (x, -y), (x, y), (-x, y)]
        self.facets(material, [[(a, b, -z) for a, b in ring], [(a, b, z) for a, b in ring]], center)

    def chain(self, material, path, link=0.0125, wire=0.0024):
        """Links along path (points evenly spread), every other one turned on its side."""
        for i, center in enumerate(path):
            along = unit(sub(path[(i + 1) % len(path)], path[i - 1]))
            across = unit(cross(along, (0.0, 0.0, 1.0)))
            across = across if i % 2 == 0 else unit(add(mul(across, 0.35), (0.0, 0.0, 1.0)))
            ring = []

            for s in range(12):
                turn = math.tau * s / 12
                ring.append(add(center, add(mul(along, link * math.cos(turn)), mul(across, link * 0.6 * math.sin(turn)))))

            self.tube(material, ring, wire, True, 6, unit(cross(along, across)))

    def save(self, name):
        data = bytearray()
        views, accessors, primitives, materials = [], [], [], []

        def store(values, fmt, kind, target, component, bounds=False):
            views.append({"buffer": 0, "byteOffset": len(data), "byteLength": 0, "target": target})
            flat = [v for value in values for v in (value if isinstance(value, tuple) else (value,))]
            data.extend(struct.pack(f"<{len(flat)}{fmt}", *flat))
            views[-1]["byteLength"] = len(data) - views[-1]["byteOffset"]
            data.extend(b"\0" * (-len(data) % 4))
            accessors.append({"bufferView": len(views) - 1, "componentType": component, "count": len(values), "type": kind})

            if bounds:
                accessors[-1]["min"] = [min(v[i] for v in values) for i in range(3)]
                accessors[-1]["max"] = [max(v[i] for v in values) for i in range(3)]

            return len(accessors) - 1

        for material, (points, normals, triangles) in self.parts.items():
            color, metallic, roughness, emission = MATERIALS[material]
            materials.append({
                "name": material,
                "pbrMetallicRoughness": {
                    "baseColorFactor": [*color, 1.0], "metallicFactor": metallic, "roughnessFactor": roughness,
                },
                "emissiveFactor": [c * emission for c in color],
            })
            primitives.append({
                "attributes": {
                    "POSITION": store(points, "f", "VEC3", 34962, 5126, True),
                    "NORMAL": store(normals, "f", "VEC3", 34962, 5126),
                },
                "indices": store(triangles, "I", "SCALAR", 34963, 5125),
                "material": len(materials) - 1,
            })

        document = json.dumps({
            "asset": {"version": "2.0", "generator": "build_jewels.py"},
            "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"name": name, "mesh": 0}],
            "meshes": [{"name": name, "primitives": primitives}], "materials": materials,
            "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(data)}],
        }).encode()
        document += b" " * (-len(document) % 4)
        body = struct.pack("<II", len(document), 0x4E4F534A) + document + struct.pack("<II", len(data), 0x004E4942) + data
        (OUTPUT_DIR / f"{name}.glb").write_bytes(struct.pack("<4sII", b"glTF", 2, 12 + len(body)) + body)
        print(name, sum(len(p[2]) // 3 for p in self.parts.values()), "triangles")


def neck_loop(count, width=0.115, height=0.115):
    """How a necklace lies on a table: round on top and drawn to a point at the bottom, at the origin.
    The points are evenly spread along it."""
    fine = []

    for i in range(720):
        turn = math.tau * i / 720
        low = (1.0 - math.cos(turn)) * 0.5
        fine.append((width * math.sin(turn) * (1.0 - 0.55 * low ** 3), height * (1.0 + math.cos(turn)), 0.0))

    lengths = [0.0]

    for a, b in zip(fine, fine[1:] + fine[:1]):
        lengths.append(lengths[-1] + math.dist(a, b))

    path, at = [], 0

    for i in range(count):
        while lengths[at + 1] < lengths[-1] * i / count:
            at += 1
        path.append(fine[at])

    return path


def arc(radius, start, end, count, center=(0.0, 0.0)):
    turns = [math.radians(start + (end - start) * i / (count - 1)) for i in range(count)]
    return [(center[0] + radius * math.cos(t), center[1] + radius * math.sin(t), 0.0) for t in turns]


def circle(radius, count=64):
    return arc(radius, 0.0, 360.0 * (count - 1) / count, count)


def round_ring(radius, height, sides, turn=0.0, stretch=1.0):
    return [
        (radius * math.sin(math.tau * (i + turn) / sides), stretch * radius * math.cos(math.tau * (i + turn) / sides),
         height)
        for i in range(sides)
    ]


def cut_gem(radius, stretch=1.0, sides=8):
    """Table, crown, girdle and point of a brilliant, looking along the axis."""
    return [
        [(0.0, 0.0, -radius * 0.9)],
        round_ring(radius, -radius * 0.08, sides, 0.5, stretch),
        round_ring(radius, radius * 0.08, sides, 0.5, stretch),
        round_ring(radius * 0.84, radius * 0.34, sides, 0.0, stretch),
        round_ring(radius * 0.56, radius * 0.48, sides, 0.5, stretch),
    ]


def boar_tusk_cord():
    jewel = Jewel()
    jewel.tube("leather", neck_loop(90), 0.0048, True)

    for x in (-0.03, 0.03):
        jewel.lathe("bronze", [(0.004, -0.009), (0.0095, -0.006), (0.0105, 0.0), (0.0095, 0.006), (0.004, 0.009)],
                    (x * 0.95, 0.022, 0.0), unit((x, 0.032, 0.0)))

    tusk = arc(0.095, 178.0, 285.0, 30, (0.082, -0.022))
    jewel.tube("ivory", tusk, [0.0205 * (1.0 - i / 29.0) ** 0.6 + 0.0004 for i in range(30)], sides=20)
    jewel.tube("bronze", arc(0.095, 170.0, 187.0, 6, (0.082, -0.022)), [0.016, 0.022, 0.0235, 0.0235, 0.0245, 0.0225],
               sides=20)
    jewel.tube("bronze", [add((-0.013, 0.004, 0.0), p) for p in circle(0.0095, 20)], 0.003, True)
    jewel.save("colar_presa")


def moonwater_pendant():
    jewel = Jewel()
    jewel.chain("silver", neck_loop(54))
    moon = arc(0.05, 62.0, -242.0, 48, (0.0, -0.062))
    jewel.tube("silver", moon, [0.0012 + 0.0125 * abs(math.sin(math.pi * i / 47.0)) ** 0.8 for i in range(48)], sides=14)
    jewel.tube("silver", [add((0.0, 0.002, 0.0), p) for p in circle(0.0095, 20)], 0.003, True)
    jewel.tube("silver", [(0.0, -0.008, 0.0), (0.0, -0.03, 0.0)], 0.0026)
    drop = [(0.0, 0.034), (0.005, 0.026), (0.012, 0.014), (0.019, 0.0), (0.0215, -0.012), (0.019, -0.024),
            (0.011, -0.0325), (0.0, -0.036)]
    jewel.lathe("moon", drop, (0.0, -0.06, 0.0), (0.0, 1.0, 0.0))
    jewel.lathe("silver", [(0.0, 0.04), (0.006, 0.036), (0.0098, 0.026), (0.0085, 0.025)], (0.0, -0.06, 0.0),
                (0.0, 1.0, 0.0))
    jewel.save("colar_lua")


def heart_of_the_lake():
    jewel = Jewel()
    jewel.chain("gold", neck_loop(46), 0.0145, 0.003)
    heart = (0.0, -0.066, 0.0)
    jewel.facets("lake", cut_gem(0.046, 1.12, 10), heart)
    rim = [(0.0485 * math.cos(t), 1.12 * 0.0485 * math.sin(t) - 0.066, 0.0) for t in (math.tau * i / 60 for i in range(60))]
    jewel.tube("gold", rim, 0.0062, True)

    for i in range(10):
        turn = math.tau * (i + 0.5) / 10
        x, y = math.sin(turn), 1.12 * math.cos(turn)
        jewel.tube("gold", [(0.05 * x, 0.05 * y - 0.066, 0.004), (0.046 * x, 0.046 * y - 0.066, 0.0125),
                            (0.039 * x, 0.039 * y - 0.066, 0.0165)], [0.0042, 0.0036, 0.0022], sides=8)

    jewel.tube("gold", [add((0.0, 0.0, 0.0), p) for p in circle(0.0115, 20)], 0.0036, True)

    for x in (-0.047, 0.047):
        spot = (x, 0.028, 0.004)
        jewel.facets("lake_pale", cut_gem(0.0135), spot)
        jewel.tube("gold", [add(spot, p) for p in circle(0.0145, 28)], 0.0034, True)

    jewel.lathe("gold", [(0.0, 0.012), (0.0055, 0.008), (0.0065, 0.0), (0.0, -0.02)], (0.0, -0.134, 0.0), (0.0, 1.0, 0.0))
    jewel.save("colar_lago")


def runners_band():
    jewel = Jewel()

    for material, shift in (("copper", 0.0), ("copper_dark", math.pi)):
        strand = []

        for i in range(180):
            turn = math.tau * i / 180
            twist = 9.0 * turn + shift
            reach = 0.1 + 0.0105 * math.cos(twist)
            strand.append((reach * math.sin(turn), reach * math.cos(turn), 0.0105 * math.sin(twist)))

        jewel.tube(material, strand, 0.0112, True)

    jewel.lathe("copper", [(0.016, -0.014), (0.023, -0.008), (0.025, 0.004), (0.021, 0.01)], (0.0, 0.112, 0.0),
                (0.0, 1.0, 0.0))
    jewel.facets("leaf", cut_gem(0.021), (0.0, 0.122, 0.0), (0.0, 1.0, 0.0))
    jewel.save("anel_corredor")


def band(jewel, material, radius, width, thick):
    """A plain band: a rounded strip turned about Z."""
    jewel.lathe(material, [(radius - thick, 0.0), (radius - thick, -width * 0.8), (radius - thick * 0.4, -width),
                           (radius + thick * 0.4, -width * 0.8), (radius + thick, 0.0), (radius + thick * 0.4, width * 0.8),
                           (radius - thick * 0.4, width), (radius - thick, width * 0.8), (radius - thick, 0.0)],
                (0.0, 0.0, 0.0), sides=72)


def watchmans_signet():
    jewel = Jewel()
    band(jewel, "steel", 0.098, 0.02, 0.009)
    jewel.lathe("steel", [(0.022, -0.02), (0.04, -0.008), (0.054, 0.008), (0.056, 0.016), (0.052, 0.021)],
                (0.0, 0.1, 0.0), (0.0, 1.0, 0.0), squash=0.86)
    jewel.lathe("silver", [(0.052, 0.021), (0.048, 0.022), (0.046, 0.0185), (0.0, 0.0185)], (0.0, 0.1, 0.0),
                (0.0, 1.0, 0.0), squash=0.86)
    top = 0.121

    # The watchtower stands on the face: up is away from us (-Z).
    for x, z, wide, deep in ((0.0, 0.006, 0.026, 0.04), (0.0, -0.016, 0.04, 0.01), (0.0, 0.028, 0.042, 0.008),
                             (-0.0155, -0.026, 0.009, 0.012), (0.0, -0.026, 0.009, 0.012), (0.0155, -0.026, 0.009, 0.012)):
        jewel.box("gold", (x, top, z), (wide, 0.008, deep))

    jewel.box("steel", (0.0, top + 0.002, 0.016), (0.009, 0.008, 0.016))
    jewel.save("anel_vigia")


def goblin_kings_ring():
    jewel = Jewel()
    band(jewel, "gold", 0.096, 0.021, 0.0105)
    seat = (0.0, 0.104, 0.0)
    jewel.lathe("gold", [(0.02, -0.016), (0.034, -0.004), (0.046, 0.008), (0.048, 0.014), (0.043, 0.016), (0.03, 0.01)], seat,
                (0.0, 1.0, 0.0))
    jewel.facets("ruby", cut_gem(0.039), (0.0, 0.127, 0.0), (0.0, 1.0, 0.0))

    # The points of a crown round the stone.
    for i in range(8):
        turn = math.tau * i / 8
        x, z = math.sin(turn), math.cos(turn)
        jewel.tube("gold", [(0.045 * x, 0.114, 0.045 * z), (0.0495 * x, 0.132, 0.0495 * z), (0.05 * x, 0.15, 0.05 * z)],
                   [0.0095, 0.0068, 0.0008], sides=8, up=(z, 0.0, -x))

    for turn in (-0.62, 0.62):
        spot = (0.106 * math.sin(turn), 0.106 * math.cos(turn), 0.0)
        axis = (math.sin(turn), math.cos(turn), 0.0)
        jewel.facets("ruby", cut_gem(0.0135), spot, axis)
        jewel.lathe("gold", [(0.012, -0.008), (0.0175, 0.0), (0.0155, 0.004)], spot, axis, 24)

    jewel.save("anel_rei")


if __name__ == "__main__":
    boar_tusk_cord()
    moonwater_pendant()
    heart_of_the_lake()
    runners_band()
    watchmans_signet()
    goblin_kings_ring()
