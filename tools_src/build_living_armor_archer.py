"""Build the hollow garrison arbalester, not a recolour of the knight.

Read the warrior for the exact bind rig, moving grip fingers and foot-roll weights.
All other geometry is drawn here in rest space, glTF +Y up and +Z forward.
No Blender/hero source packs needed: python3 + numpy, and the shipped base GLB.
From the repo root: python3 tools_src/build_living_armor_archer.py

Historical visual research, not scanned or traced material:
Met Museum objects 23205 (armour from Chalcis), 23080 (brigandine),
25388 (Nuremberg sallet), 34069 (hide-covered crossbow-bolt case).
"""

from pathlib import Path
import argparse
import copy
import json
import math
import struct
import zlib

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
BODY = "art/creatures/living_armor"
ORIGINAL = ROOT / BODY / "living_armor_body.glb"
OUTPUT = ROOT / BODY / "living_armor_archer.glb"
PI = math.pi
STEEL, BRASS, HIDE, VOID, EYES, WOOL = range(6)
DTYPES = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}
SIZES = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4, MAT4=16)


def unit(v):
    v = np.asarray(v, dtype=float)
    return v / max(np.linalg.norm(v), 1e-10)


def read_glb(path):
    raw = path.read_bytes()
    size = struct.unpack_from("<I", raw, 12)[0]
    return json.loads(raw[20 : 20 + size]), raw[28 + size :]


def accessor(doc, blob, i):
    a = doc["accessors"][i]
    view = doc["bufferViews"][a["bufferView"]]
    off = view.get("byteOffset", 0) + a.get("byteOffset", 0)
    n = SIZES[a["type"]]
    types = np.dtype(DTYPES[a["componentType"]])
    return np.ndarray(
        (a["count"], n),
        dtype=types,
        buffer=blob,
        offset=off,
        strides=(view.get("byteStride", n * types.itemsize), types.itemsize),
    )


def trunk(y):
    axis = [(0.95, "pelvis"), (1.09, "spine_01"), (1.21, "spine_02"), (1.365, "spine_03")]
    if y <= axis[0][0]:
        return {axis[0][1]: 1}
    for (lo, bl), (hi, bh) in zip(axis, axis[1:]):
        if y < hi:
            t = (y - lo) / (hi - lo)
            return {bl: 1 - t, bh: t}
    return {axis[-1][1]: 1}


def wt(bone, pos):
    if isinstance(bone, str):
        return {bone: 1.0}
    # A rest-space fitted joint piece follows two adjacent bones through flexion.
    if isinstance(bone, tuple):
        return bone[0](pos)
    return bone(pos[1]) if callable(bone) else bone


class Shell:
    """Material groups share buffers and draw surfaces; hard edges split by construction."""

    def __init__(self, d, blob):
        self.doc = d
        self.src = blob
        self.buffer = bytearray()
        self.joints = {d["nodes"][i]["name"]: j for j, i in enumerate(d["skins"][0]["joints"])}
        self.group = [dict(p=[], n=[], uv=[], c=[], j=[], w=[], f=[]) for _ in range(6)]
        self.metrics = {}

    def patch(self, label, material, rows, bone, tint=(1.0, 1.0, 1.0), closed=False, reverse=False, holes=()):
        """Rows from bottom to top, outward winding in +Z front. May pass per-vertex function."""
        pts = np.array(rows, dtype=float)
        nr, raw_nc, _ = pts.shape
        # A tessellated hoop needs TWO coincident texture vertices at its UV
        # seam. Otherwise the final face interpolates all repeats backwards.
        if closed:
            pts = np.concatenate((pts, pts[:, :1]), axis=1)
        nc = pts.shape[1]
        g = self.group[material]
        used = len(g["p"])
        p = pts.reshape(-1, 3)
        ids = np.arange(nr * nc).reshape(nr, nc)
        a = ids[:-1, :-1]
        b = ids[:-1, 1:]
        c, e = b + nc, a + nc
        quads = np.stack((np.stack((a, b, c), axis=-1), np.stack((a, c, e), axis=-1)), axis=-2)
        if holes:
            mask = np.ones(quads.shape[:2], dtype=bool)
            for jj, kk in holes:
                mask[jj, kk] = False
            quads = quads[mask]
        f = quads.reshape(-1, 3)
        if reverse:
            f = f[:, ::-1]
        fn = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
        keep = np.linalg.norm(fn, axis=1) > 1e-11
        f, fn = f[keep], fn[keep]
        normals = np.zeros_like(p)
        for i in range(3):
            np.add.at(normals, f[:, i], fn)
        if closed:
            # Preserve the smooth normals across a seam, just separate the UV.
            seam = normals[ids[:, 0]] + normals[ids[:, -1]]
            normals[ids[:, 0]] = seam
            normals[ids[:, -1]] = seam
        normals /= np.maximum(np.linalg.norm(normals, axis=1)[:, None], 1e-11)
        # Per-part metric UVs follow the surface provided by the tailor/smith
        # instead of switching projection planes within triangles. Closing
        # rings round the number of repeats to avoid a visible seam.
        re = 0.16 if material == WOOL else 0.21 if material == HIDE else 0.60
        vv = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=2).mean(axis=1))] / re
        if closed:
            arc = np.c_[np.zeros(nr), np.cumsum(np.linalg.norm(np.diff(pts, axis=1), axis=2), axis=1)]
            full = arc[:, -1]
            # Consistent longitudinal scale along a band; avoid swirling fabric
            # when the collar or helmet shrinks to a pole.
            repeat = float(np.median(full)) / re
            # Large shells make a whole number of wraps. Very small fittings
            # retain physical texel density instead of packing a whole house
            # normal into every 5 mm rivet.
            uu = arc / np.maximum(full[:, None], 1e-9) * (round(repeat) if repeat >= 0.7 else repeat)
        else:
            uu = np.c_[np.zeros(nr), np.cumsum(np.linalg.norm(np.diff(pts, axis=1), axis=2), axis=1)] / re
        for j, (pt, no) in enumerate(zip(p, normals)):
            weights = sorted(wt(bone, pt).items(), key=lambda item: -item[1])[:4]
            s = sum(w for _, w in weights)
            g["j"].append(([self.joints[k] for k, _ in weights] + [0] * 4)[:4])
            g["w"].append(([w / s for _, w in weights] + [0] * 4)[:4])
            r, k = divmod(j, nc)
            g["uv"].append([uu[r, k], vv[r]])
            col = tint(pt, r, k % raw_nc) if callable(tint) else tint
            tone = np.array(col, dtype=float)
            # Coherent low-frequency hand rub and forge coloration. Fixed rest
            # space means the wear travels with the plates during animation.
            x, y, z = pt
            cloud = (
                0.5
                + 0.24 * math.sin(x * 23 + y * 19 - z * 11)
                + 0.16 * math.sin(y * 44 + z * 31)
                + 0.10 * math.cos(z * 59 + x * 27)
            )
            if material == STEEL:
                tone *= np.array([0.85 + 0.15 * cloud, 0.90 + 0.10 * cloud, 0.90 + 0.10 * cloud])
            if material == HIDE:
                tone *= np.array([0.85 + 0.15 * cloud, 0.78 + 0.20 * cloud, 0.77 + 0.19 * cloud])
            if material == WOOL:
                tone *= np.array([0.83 + 0.17 * cloud, 0.86 + 0.14 * cloud, 0.82 + 0.16 * cloud])
            g["c"].append((*np.clip(tone, 0, 1), 1.0))
        g["p"].extend(p)
        g["n"].extend(normals)
        g["f"].extend(f + used)
        self.metrics[label] = self.metrics.get(label, 0) + len(f)

    def ring(self, label, m, rows, bone, tint=(1.0, 1.0, 1.0), n=20, profile=None, cap=False):
        """Variable elliptical fitting form. Rows are (Y, Rx, Rz, centerX, centerZ)."""
        ar = list(np.arange(n) * 2 * PI / n)
        rings = []
        for j, (y, rx, rz, cx, cz) in enumerate(rows):
            ring = []
            for a in ar:
                x, z = math.sin(a), math.cos(a)
                xyz = (cx + rx * x, y, cz + rz * z)
                ring.append(profile(j, a, xyz) if profile else xyz)
            rings.append(ring)
        if cap:
            # Tiny cap rings give non-degenerate corners without special fan normals.
            first, last = np.array(rings[0]), np.array(rings[-1])
            for edge, at_start in [(last, False), (first, True)]:
                center = edge.mean(0)
                tiny = center + (edge - center) * 0.015
                if at_start:
                    rings.insert(0, tiny)
                else:
                    rings.append(tiny)
        self.patch(label, m, rings, bone, tint, True)

    def limb(self, label, m, start, end, sections, bone, tint=(1.0, 1.0, 1.0), n=12, profile=None, cap=False):
        """Oval bands around arbitrary fixed/rest bone. Sections (t, transverse width, front depth)."""
        a, b = np.asarray(start), np.asarray(end)
        d = unit(b - a)
        v = unit(np.array([0.0, 0.0, 1.0]) - d * d[2])
        u = unit(np.cross(d, v))
        if np.linalg.norm(v) < 0.1:
            v = unit(np.cross([1.0, 0.0, 0.0], d))
            u = unit(np.cross(d, v))
        rings = []
        for j, (t, rx, rz) in enumerate(sections):
            rr = []
            for i in range(n):
                th = i * 2 * PI / n
                loc = a + (b - a) * t + u * rx * math.sin(th) + v * rz * math.cos(th)
                rr.append(profile(j, th, loc) if profile else loc)
            rings.append(rr)
        if cap:
            for side in [0, -1]:
                edge = np.asarray(rings[side])
                c = edge.mean(0)
                tiny = c + 0.01 * (edge - c)
                if side == 0:
                    rings.insert(0, tiny)
                else:
                    rings.append(tiny)
        self.patch(label, m, rings, bone, tint, True)

    def rivet(self, label, center, out, size, bone, m=BRASS, tint=(0.76, 0.70, 0.61), n=7):
        """Low domed hammered rivet, broad enough to read but not a sparkling texture."""
        p = np.asarray(center)
        d = unit(out)
        u = unit(np.cross([0, 1, 0], d)) if abs(d[1]) < 0.96 else np.array([1.0, 0.0, 0.0])
        v = np.cross(u, d)
        rows = []
        for h, s in (
            [(-0.0008, 1.0), (0.0034, 0.0)]
            if size < 0.008
            else [(-0.0008, 1.0), (0.0019, 0.93), (0.0043, 0.0)]
        ):
            rows.append(
                [
                    p + d * h + size * s * (u * math.sin(2 * PI * i / n) + v * math.cos(2 * PI * i / n))
                    for i in range(n)
                ]
            )
        # u x d = v, equivalent to the limb basis.
        self.patch(label, m, rows, bone, tint, True)

    def ribbon(self, label, m, centres, width, bone, tint, front=1, axis=(1.0, 0.0, 0.0), raised=0.002):
        # Wrapped bindings/harness with a lightly bevelled lip.
        rows = []
        for i, p in enumerate(np.asarray(centres)):
            u = unit(axis(i, p) if callable(axis) else axis)
            half = width(i) if callable(width) else width
            rows.append(
                [
                    p + u * (d * half) + np.array([0, 0, front * lift])
                    for d, lift in [(-1, 0), (-0.86, raised), (0.83, raised), (1, 0)]
                ]
            )
        if rows[0][0][1] > rows[-1][0][1]:
            rows = rows[::-1]
        self.patch(
            label,
            m,
            rows,
            bone,
            lambda p, j, k: np.array(tint) * [0.98, 0.75, 0.83, 0.99][k],
            reverse=(front < 0),
        )

    def boot_weight_field(self, side):
        names = ["calf_" + side, "foot_" + side, "ball_" + side, "ball_leaf_" + side]
        joint_ids = [self.joints[n] for n in names]
        ps = []
        ws = []
        for prim in self.doc["meshes"][0]["primitives"]:
            at = prim["attributes"]
            pp = accessor(self.doc, self.src, at["POSITION"])
            jj = accessor(self.doc, self.src, at["JOINTS_0"])
            ww = accessor(self.doc, self.src, at["WEIGHTS_0"])
            mask = (pp[:, 1] < 0.19) & ((pp[:, 0] > 0) == (side == "l"))
            if not mask.any():
                continue
            vec = np.stack([(ww * (jj == q)).sum(1) for q in joint_ids], axis=1)
            mask &= vec.sum(1) > 0.99
            ps.extend(pp[mask])
            ws.extend(vec[mask])
        pts, ii = np.unique(np.asarray(ps), axis=0, return_index=True)
        weights = np.asarray(ws)[ii]

        def fitted(p):
            ds = np.sum((pts - p) ** 2, axis=1)
            nearest = np.argpartition(ds, 11)[:12]
            influence = np.exp(-(ds[nearest] - ds[nearest].min()) / (2 * 0.020**2))
            value = (weights[nearest] * influence[:, None]).sum(0)
            value /= value.sum()
            return {n: float(w) for n, w in zip(names, value) if w > 0.0001}

        return (fitted,)

    def original_gloves(self):
        """Only skin past the wrist is kept; exact finger weights protect contact with the bow."""
        for prim in self.doc["meshes"][0]["primitives"]:
            m = prim["material"]
            if m not in (STEEL, BRASS, HIDE):
                continue
            fields = {k: accessor(self.doc, self.src, a) for k, a in prim["attributes"].items()}
            p = fields["POSITION"]
            f = accessor(self.doc, self.src, prim["indices"]).reshape(-1, 3)
            keep = np.all(np.abs(p[f, 0]) >= 0.687, axis=1)
            if not keep.any():
                continue
            f = f[keep]
            u, ind = np.unique(f, return_inverse=True)
            g = self.group[HIDE if m == STEEL else m]
            ix = len(g["p"])
            g["p"].extend(p[u])
            g["n"].extend(fields["NORMAL"][u])
            g["uv"].extend(fields["TEXCOORD_0"][u])
            g["j"].extend(fields["JOINTS_0"][u])
            g["w"].extend(fields["WEIGHTS_0"][u])
            g["c"].extend([[0.62, 0.60, 0.56, 1]] * len(u))
            g["f"].extend(ind.reshape(-1, 3) + ix)
            self.metrics["original grip glove"] = self.metrics.get("original grip glove", 0) + len(f)

    def attr(self, arr, ct, kind, extrema=False):
        a = np.ascontiguousarray(arr, dtype=DTYPES[ct]).reshape(-1, SIZES[kind])
        while len(self.buffer) % 4:
            self.buffer.append(0)
        self.views.append({"buffer": 0, "byteOffset": len(self.buffer), "byteLength": a.nbytes})
        self.buffer.extend(a.tobytes())
        d = {"bufferView": len(self.views) - 1, "componentType": ct, "count": len(a), "type": kind}
        if extrema:
            d["min"] = a.min(0).tolist()
            d["max"] = a.max(0).tolist()
        self.acc.append(d)
        return len(self.acc) - 1

    def grain_texture(self, doc, material, size=64):
        # A tiny, seamless grayscale detail tile per material. No external
        # artist texture/scan, no runtime procedural shader and no new surface.
        # 3 x RGBA8 64² with mips <= 64 KiB in the uncompressed worst case.
        rng = np.random.default_rng(91 + material)
        y, x = np.indices((size, size))

        def smooth(field, n):
            z = field.copy()
            for _ in range(n):
                z = (z * 4 + np.roll(z, 1, 0) + np.roll(z, -1, 0) + np.roll(z, 1, 1) + np.roll(z, -1, 1)) / 8
            return (z - z.mean()) / max(z.std(), 1.0e-6)

        noise = rng.normal(0, 1, (size, size))
        cloud = smooth(noise, 13)
        if material == WOOL:
            # Two-over-two twill. A soft greyer fibre course crosses darker
            # warp threads without forming a checkerboard in lower mips.
            warp = np.cos(TAU * x / 4) * 0.45 + 0.5
            weft = np.cos(TAU * y / 4) * 0.45 + 0.5
            twill = np.floor_divide(x, 2) + np.floor_divide(y, 2)
            field = (
                239 + 3.8 * cloud - 9 * np.where(twill % 4 < 2, warp, weft) + rng.normal(0, 2.5, (size, size))
            )
        elif material == HIDE:
            f = smooth(noise, 2)
            valley = np.maximum(0, 1 - np.abs(f + 0.25) * 2)
            field = 236 + 4.4 * cloud - 14 * valley**2 + rng.normal(0, 2, (size, size))
        else:
            # Shallow oxidation and irregular brushed grain, restrained on
            # iron so the emitted eye slits remain the main face contrast.
            field = 239 + 4.1 * cloud + 2.9 * smooth(noise, 1) + 2.0 * np.sin(TAU * (2 * x + 13 * y) / size)
        pixel = np.uint8(np.clip(np.round(field), 205, 255))

        def chunk(tag, data):
            return (
                struct.pack(">I", len(data))
                + tag
                + data
                + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
            )

        png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 0, 0, 0, 0))
        png += chunk(b"IDAT", zlib.compress(b"".join(b"\0" + r.tobytes() for r in pixel), 9)) + chunk(
            b"IEND", b""
        )
        while len(self.buffer) % 4:
            self.buffer.append(0)
        v = len(self.views)
        self.views.append({"buffer": 0, "byteOffset": len(self.buffer), "byteLength": len(png)})
        self.buffer.extend(png)
        idx = len(doc.setdefault("images", []))
        doc["images"].append(
            {
                "bufferView": v,
                "mimeType": "image/png",
                "name": "Arbalester_" + {WOOL: "Twill", HIDE: "Hide", STEEL: "Forge"}[material],
            }
        )
        doc.setdefault("textures", []).append({"source": idx})
        doc["materials"][material]["pbrMetallicRoughness"]["baseColorTexture"] = {"index": idx}

    def save(self, out):
        doc = copy.deepcopy(self.doc)
        self.views = []
        self.acc = []
        prims = []
        doc["asset"]["generator"] = "Ascendancy | living arbalester | rig from the original warrior"
        for m, g in enumerate(self.group):
            a = {}
            for key, short, ct, kind in [
                ("POSITION", "p", 5126, "VEC3"),
                ("NORMAL", "n", 5126, "VEC3"),
                ("TEXCOORD_0", "uv", 5126, "VEC2"),
                ("COLOR_0", "c", 5121, "VEC4"),
                ("JOINTS_0", "j", 5121, "VEC4"),
                ("WEIGHTS_0", "w", 5126, "VEC4"),
            ]:
                arr = np.rint(np.asarray(g[short]) * 255) if key == "COLOR_0" else g[short]
                a[key] = self.attr(arr, ct, kind, key == "POSITION")
                if key == "COLOR_0":
                    self.acc[a[key]]["normalized"] = True
            prims.append(dict(attributes=a, indices=self.attr(g["f"], 5123, "SCALAR"), material=m))
        src_bind = accessor(self.doc, self.src, self.doc["skins"][0]["inverseBindMatrices"])
        doc["skins"][0]["inverseBindMatrices"] = self.attr(src_bind, 5126, "MAT4")
        doc["meshes"][0]["primitives"] = prims
        # Names of six roles stay compatible with living_armor_model's wake/weather code.
        for m, (col, met, rough) in {
            STEEL: ((0.21, 0.245, 0.255), 0.73, 0.57),
            BRASS: ((0.30, 0.19, 0.086), 0.61, 0.54),
            HIDE: ((0.145, 0.060, 0.030), 0.02, 0.68),
            WOOL: ((0.085, 0.155, 0.124), 0.0, 0.90),
        }.items():
            mat = doc["materials"][m]
            mat["pbrMetallicRoughness"] = dict(
                baseColorFactor=[*col, 1.0], metallicFactor=met, roughnessFactor=rough
            )
        for mid in (STEEL, HIDE, WOOL):
            self.grain_texture(doc, mid)
        doc["accessors"] = self.acc
        doc["bufferViews"] = self.views
        while len(self.buffer) % 4:
            self.buffer.append(0)
        doc["buffers"] = [{"byteLength": len(self.buffer)}]
        js = json.dumps(doc, ensure_ascii=True, separators=(",", ":")).encode()
        js += b" " * (-len(js) % 4)
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_bytes(
            struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(self.buffer))
            + struct.pack("<I4s", len(js), b"JSON")
            + js
            + struct.pack("<I4s", len(self.buffer), b"BIN\0")
            + self.buffer
        )


# Small construction palette (vertex tints are linear, never extra surfaces).
P = (0.81, 0.83, 0.81)
EDGE = (0.91, 0.90, 0.81)
FORGED = (0.59, 0.66, 0.68)
MOSS = (0.91, 0.89, 0.70)
SHADE = (0.53, 0.64, 0.57)
CUFF = (0.67, 0.65, 0.51)
CORD = (0.88, 0.76, 0.63)
DARK = (0.51, 0.54, 0.50)
CLASP = (0.81, 0.74, 0.60)
TAU = 2 * PI


def signed(x, e):
    return math.copysign(abs(x) ** e, x)


# The arming jacket has slightly flat fronts over the hidden plates, with a
# deep armhole (especially at the stock shoulder) and flared free skirts.
CUIR = np.array(
    [
        [1.036, 0.175, 0.121, -0.012],
        [1.053, 0.178, 0.124, -0.012],
        [1.098, 0.171, 0.112, -0.014],
        [1.133, 0.165, 0.112, -0.012],
        [1.193, 0.175, 0.125, -0.007],
        [1.263, 0.190, 0.140, -0.001],
        [1.339, 0.208, 0.142, 0.002],
        [1.404, 0.210, 0.136, -0.001],
        [1.469, 0.195, 0.115, -0.011],
        [1.515, 0.153, 0.094, -0.017],
    ],
    dtype=float,
)


def vestpoint(y, angle, pad=0):
    rx, rz, cz = [np.interp(y, CUIR[:, 0], CUIR[:, i]) for i in (1, 2, 3)]
    s, c = math.sin(angle), math.cos(angle)
    # No artificial A-pose shoulder bars. The opening descends into the side.
    cut = max(0, (y - 1.345) / 0.170) ** 2 * (0.123 if s < 0 else 0.109) * abs(s) ** 3.8
    cut += max(0, (y - 1.40) / 0.115) ** 2 * 0.027 * max(c, 0) ** 5
    tuck = max(0.0, min(1.0, (1.085 - y) / 0.049))
    rx -= 0.020 * tuck
    rz -= 0.017 * tuck
    x = (rx + pad) * signed(s, 0.84)
    x += 0.0085 * max(0, -s) ** 4 * math.exp(-(((y - 1.30) / 0.068) ** 2))
    z = cz + (rz + pad) * signed(c, 0.83)
    stock = math.exp(-(((y - 1.333) / 0.080) ** 2)) * max(-s, 0) ** 1.5 * max(c, 0) ** 0.70
    x += 0.044 * stock
    z -= 0.035 * stock
    return np.array([x, y - cut, z])


def torso(h):
    n = 20
    ang = np.arange(n) * TAU / n

    def fabric(p, j, k):
        a = ang[k]
        v = 0.97 - 0.086 * (0.5 + 0.5 * math.cos(7 * a + 0.2 * j)) ** 4 - 0.028 * math.cos(2 * a)
        return np.array(MOSS) * v

    grid = [[vestpoint(y, a) for a in ang] for y in CUIR[[0, 1, 3, 5, 7, 9], 0]]
    h.patch("fitted riveted brigandine", WOOL, grid, trunk, fabric, True)
    # Dark narrow inside facing on open neck; rolled top and hem, not a solid body.
    lip = [
        [vestpoint(1.511, a, 0.002) for a in ang],
        [vestpoint(1.515, a, 0.004) for a in ang],
        [vestpoint(1.515, a, -0.005) for a in ang],
    ]
    h.patch("brushed neck facing", HIDE, lip, trunk, CUFF, True)
    # The lower folded rim is inside the split coat below the belt. It is
    # not drawn on the outer cloth where an unweighted sash would cross.
    for a in [-1.21, 1.21, 2.34, -2.34]:
        h.patch(
            "piped tailored seam",
            HIDE,
            [
                [vestpoint(y, a + d, 0.002) for d in [-0.015, 0.015]]
                for y in [1.045, 1.135, 1.27, 1.36, 1.46, 1.50]
            ],
            trunk,
            (0.55, 0.55, 0.42),
        )
    # The cinch follows the actual pinched waist. Red-brown and visually
    # interrupted by the wider cross sling, rather than decorative sci-fi bands.
    h.patch(
        "broad waist belt",
        HIDE,
        [[vestpoint(y, a, 0.007) for a in ang] for y in [1.078, 1.085, 1.128]],
        trunk,
        (0.68, 0.60, 0.49),
        True,
    )
    front = []
    rear = []
    for t in np.linspace(0, 1, 17):
        y = 1.087 + 0.418 * t
        a = 1.26 * (1 - t) - 0.76 * t
        # Over the actual jacket surface throughout the three spine segments.
        p = vestpoint(y, a, 0.030)
        q = vestpoint(y, PI - a, 0.022)
        front.append(p)
        rear.append(q)

    def tangent(i, p):
        a = 1.26 * (1 - i / 16) - 0.76 * i / 16
        return (math.cos(a), 0.56, -math.sin(a))

    def backtan(i, p):
        a = 1.26 * (1 - i / 16) - 0.76 * i / 16
        return (math.cos(a), 0.56, math.sin(a))

    h.ribbon("quiver suspension front", HIDE, front, 0.024, trunk, CORD, axis=tangent)
    h.ribbon("quiver suspension back", HIDE, rear, 0.024, trunk, CORD, front=-1, axis=backtan)
    # A short curved bridge ties the two faces OVER the shoulder; its right
    # shoulder is bare of bulky steel so cheek and crossbow stock can meet.
    p, q = front[-1], rear[-1]
    bridge = []
    for t in np.linspace(0, 1, 9):
        a = (1 - t) * p + t * q + np.array([-0.028 * math.sin(PI * t), 0.025 * math.sin(PI * t), 0])
        bridge.append([a + np.array([w, 0, 0]) for w in (-0.023, 0.023)])
    h.patch("sling running over shoulder", HIDE, bridge, trunk, CORD)
    # Adjustable open rectangular frame on sling; NOT a solid sticker.
    idx = 8
    c = front[idx].copy()
    c[2] += 0.007
    u = unit(tangent(idx, c))
    v = unit([-u[1], u[0], 0.05])
    for a, b in [[-0.028, -0.024], [0.024, 0.028]]:
        line = [c + u * x + v * y for y in (-0.026, 0.026) for x in (a, b)]
        h.patch("buckle perimeter", BRASS, [line[:2], line[2:]], trunk, CLASP)
    for y in [-0.024, 0.024, 0.0]:
        edge = [c + u * x + v * (y + d) for d in (-0.0019, 0.0019) for x in (-0.027, 0.027)]
        h.patch("buckle bar", BRASS, [edge[:2], edge[2:]], trunk, CLASP)
    # Forged buckle sits on the fitted belt (not on the lower cloth),
    # paired with a doubled leather keeper. Shallow relief casts a real shadow.
    ca = -0.17
    yy = 1.104
    for side in (-1, 1):
        an = ca + side * 0.115
        q = [[vestpoint(y, an + d, 0.012) for d in (-0.014, 0.014)] for y in (yy - 0.023, yy + 0.023)]
        h.patch("open waist buckle side", BRASS, q, trunk, CLASP)
    for off in (-0.021, 0.021):
        q = [
            [vestpoint(yy + off + d, a, 0.012) for a in np.linspace(ca - 0.12, ca + 0.12, 5)]
            for d in (-0.002, 0.002)
        ]
        h.patch("open waist buckle crosspiece", BRASS, q, trunk, CLASP)
    h.patch(
        "waist buckle tongue",
        BRASS,
        [[vestpoint(y, a, 0.013) for a in (ca - 0.11, ca + 0.045)] for y in (yy - 0.0015, yy + 0.0017)],
        trunk,
        EDGE,
    )
    for off in (0.18, 0.305):
        h.patch(
            "belt keeper",
            HIDE,
            [
                [vestpoint(y, off + a, 0.011) for a in (-0.027, 0.029)]
                for y in [yy - 0.022, yy - 0.018, yy + 0.017, yy + 0.023]
            ],
            trunk,
            CORD,
        )
    # Surface-built triangular guard and two stout anchor studs at the belt.
    a = 0.46
    yy = 1.102
    c = vestpoint(yy, a, 0.011)
    for dx in (-0.013, 0.013):
        h.rivet("belt hook fixing", c + [dx, 0, 0.004], [0.30, 0, 1], 0.006, trunk, n=6)


def overjack(h):
    # Course construction reflects the steel inside the cloth. Four short
    # offset front sections, not a single shiny cuirass or padded sweater.
    # Broad step at the upper edge, bevel into the cloth and deep opening at
    # center; repeated muted nails form pairs, visible at normal play distance.
    for side in (-1, 1):
        for row, (lo, hi) in enumerate([(1.127, 1.206), (1.196, 1.278), (1.264, 1.351), (1.338, 1.425)]):
            angles = np.linspace(0.052, 1.46, 9) * side
            whole = []
            for t, rad in [(0, 0.012), (0.09, 0.015), (0.48, 0.010), (1.0, 0.003)]:
                rr = []
                for a in angles:
                    sweep = 0.023 * abs(math.sin(a)) - 0.018 * math.cos(a) ** 4
                    y = lo + (hi - lo) * t + sweep + 0.004 * (side > 0)
                    # Pronounced folded ridge running through each end.
                    bump = 0.005 * math.sin((abs(a) - 0.04) / 1.42 * PI)
                    rr.append(vestpoint(y, a, rad + bump))
                whole.append(rr if side > 0 else rr[::-1])
            val = [(0.73, 0.72, 0.53), (0.67, 0.76, 0.61), (0.79, 0.81, 0.63), (0.81, 0.89, 0.72)][row]
            h.patch(
                "overlapping cloth-wrapped brigandine courses",
                WOOL,
                whole[1:],
                trunk,
                lambda p, j, k: np.asarray(val) * ([1.0, 0.95, 0.83][j]),
            )
            # A visible thin rolled edge, dark rather than a bright sci-fi strip.
            h.patch("bound edge of jack course", HIDE, whole[:2], trunk, (0.38, 0.41, 0.32))
            for a in (0.23, 0.79, 1.255):
                for add in (-0.043, 0.040) if a < 1 else (0.0,):
                    an = (a + add) * side
                    y = (
                        lo
                        + 0.020
                        + 0.023 * abs(math.sin(an))
                        - 0.018 * math.cos(an) ** 4
                        + 0.004 * (side > 0)
                    )
                    at = vestpoint(y, an, 0.018)
                    h.rivet(
                        "paired rivet in jack course",
                        at,
                        [math.sin(an), 0.15, math.cos(an)],
                        0.0069,
                        trunk,
                        n=6,
                    )
    # Upper chest: tapered leather yoke, folded lips following the deep neckline
    # and shoulder straps. Seen over the vest in profile, not painted on it.
    for side in (-1, 1):
        rows = []
        for t in (0.0, 0.08, 0.26, 0.70, 1.0):
            aa = np.linspace(0.07, 1.41, 9) * side
            rr = []
            for a in aa:
                mid = 0.5 + 0.5 * math.cos(abs(a) * 2.6 - 0.9)
                hem = 1.417 + 0.013 * abs(math.sin(a)) - 0.019 * mid
                y = hem * (1 - t) + 1.503 * t
                rr.append(vestpoint(y, a, 0.008 + 0.007 * (1 - t)))
            rows.append(rr if side > 0 else rr[::-1])
        h.patch(
            "leather shoulder yoke",
            HIDE,
            rows,
            trunk,
            lambda p, j, k: np.array((0.65, 0.62, 0.48)) * ([0.57, 0.97, 0.86, 0.83, 0.80][j]),
        )
    for ordinal, yy in enumerate((1.454, 1.476)):
        # Small eyelets and two original tawny lacing tongues cross the front
        # opening of the leather yoke, like hand-set arming points.
        tab = []
        for tt in np.linspace(0, 1, 7):
            an = -0.25 + 0.52 * tt
            y = yy + 0.009 * math.sin(PI * tt) - 0.012 * tt
            tab.append([vestpoint(y + dy, an, 0.009) for dy in (-0.0035, 0.0035)])
        # Rows run in angle/left-to-right, columns run bottom-to-top.
        h.patch("arming points at yoke", HIDE, tab, trunk, (0.96, 0.78, 0.53), reverse=True)
        for an in (-0.248, 0.268):
            z = yy - (0.012 if an > 0 else 0)
            h.rivet(
                "dark eyelet at arming point",
                vestpoint(z, an, 0.010),
                [math.sin(an), 0.04, math.cos(an)],
                0.0058,
                trunk,
                n=5,
            )
    # Same design visible from behind: tailored center vent and leather wine
    # bindings separate the two back panels, replacing a slab of featureless cloth.
    for side in (-1, 1):
        rows = []
        for t in (0, 0.07, 0.30, 0.70, 1):
            rr = []
            for a in np.linspace(0.07, 1.42, 8):
                y = 1.168 + 0.215 * t + 0.034 * math.cos(a * 1.7)
                rr.append(vestpoint(y, PI + side * a, 0.006 + 0.006 * (1 - t)))
            rows.append(rr if side > 0 else rr[::-1])
        h.patch(
            "scapular jack panels",
            WOOL,
            rows,
            trunk,
            lambda p, j, k: np.array(SHADE) * ([0.56, 1, 0.91, 0.92, 0.78][j]),
        )
        for a in (0.25, 0.82, 1.23):
            aa = PI + side * a
            yy = 1.213 + 0.028 * math.cos(a * 1.7)
            h.rivet(
                "rear brigandine stud",
                vestpoint(yy, aa, 0.012),
                [math.sin(aa), 0.03, math.cos(aa)],
                0.007,
                trunk,
                n=5,
            )


def skirt(h):
    # A short peplum with separate, thigh-hung brigandine quarters. A single
    # piece weighted across the whole hip either spears through a raised leg or
    # folds up into a blade in fan_shot. The leather hinge is allowed to bend;
    # the tailored panel is NOT. No per-frame cloth simulation or scripts.
    for side in (1, -1):
        thigh = "thigh_l" if side > 0 else "thigh_r"
        for back in [False, True]:
            # Top cloth closely follows belt/small of back; shorten it over
            # the femoral crease so it clears a knee almost up to the chest.
            lo, hi = (0.015, 1.58) if not back else (1.48, PI - 0.038)
            upper = []
            rr = np.linspace(lo, hi, 8) * side
            for row, t in enumerate([1.0, 0.88, 0.45, 0.0]):
                pts = []
                for aa in rr:
                    si, co = math.sin(aa), math.cos(aa)
                    yc = 0.982 + 0.026 * max(co, 0) ** 2 - 0.035 * max(-co, 0) ** 2
                    yy = 1.093 * (1 - t) + yc * t
                    rr0 = 0.010 * math.cos(6 * aa + 0.3 * side) * t * t
                    xx = (0.161 + 0.047 * t + rr0) * si
                    zz = -0.018 + (0.109 + 0.041 * t + rr0) * co
                    # Stock side must stay within the known clearance of the hip.
                    xx += 0.005 * max(-si, 0) ** 3 * t
                    pts.append(np.array([xx, yy, zz]))
                upper.append(pts if side > 0 else pts[::-1])
            h.patch(
                "short gathered peplum",
                WOOL,
                upper,
                trunk,
                lambda p, j, k: np.array((0.65, 0.78, 0.54)) * [0.71, 0.95, 0.90, 0.81][j],
            )
            outer = np.array(upper[0])
            inside = outer.copy()
            inside[:, 0] *= 0.977
            inside[:, 2] *= 0.975
            inside[:, 1] += 0.003
            h.patch("peplum returned binding", HIDE, [inside, outer], trunk, (0.50, 0.48, 0.37))
            # Lower quarters are actually shaped around their respective
            # thighs. The overlapping upper edge hides under the short peplum.
            # Separate front-side and rear-side quarters leave the inner leg
            # free, like a riding doublet, not a tube or central knight tabard.
            angles = np.linspace((0.06 if not back else 1.74), (1.86 if not back else 3.26), 8)

            def lower_point(t, an):
                si, co = math.sin(an), math.cos(an)
                # Historical slashed/apron silhouette on the OUTER corners.
                tail = 0.810 if not back else 0.784
                cut = (
                    0.050 * (0.5 + 0.5 * math.cos((an - 0.17) * 2.4))
                    if not back
                    else 0.025 * (math.cos(an * 1.9) ** 2)
                )
                y = 0.965 * (1 - t) + (tail + cut + (0.012 if side < 0 else -0.006)) * t
                # Stocking's max radii here are .091/.103. Add a little
                # flare/crowned pleating, enough to clear the shaped hide too.
                fold = (0.0055 * math.sin(an * 7 + 0.36 * side) + 0.004 * math.cos(an * 4)) * t * t
                rx = 0.100 + 0.013 * t + fold
                rz = 0.118 + 0.016 * t + fold
                xx = side * (0.091 + (0.006 if y < 0.9 else 0.002) + rx * si)
                zz = -0.038 + rz * co
                return np.array([xx, y, zz])

            plate = []
            for t in [1.0, 0.92, 0.64, 0.26, 0.0]:
                q = [lower_point(t, an) for an in angles]
                plate.append(q if side > 0 else q[::-1])
            h.patch(
                "hinged riding quarter",
                WOOL,
                plate,
                thigh,
                lambda p, j, k: np.array((0.62, 0.71, 0.50))
                * [0.71, 0.86, 0.97, 0.89, 0.82][j]
                * (0.92 + 0.08 * math.cos(k * 0.73 * PI)),
            )
            hem = np.array(plate[0])
            in0 = hem.copy()
            in0[:, 0] = side * 0.093 + (in0[:, 0] - side * 0.093) * 0.963
            in0[:, 2] = -0.038 + (in0[:, 2] + 0.038) * 0.966
            in0[:, 1] += 0.003
            h.patch("bound riding hem", HIDE, [in0, hem], thigh, (0.60, 0.52, 0.40))
            if not back:
                # Tapered vertical seam at the open edge.
                for edge in (0, -1):
                    k = edge
                    kk = 1 if edge == 0 else -2
                    strips = []
                    for r in plate:
                        pt = np.array(r[k])
                        dx = np.array(r[kk]) - pt
                        nr = unit([pt[0] - side * 0.093, 0.0, pt[2] + 0.038])
                        strips.append([pt + nr * 0.0014, pt + dx * 0.17 + nr * 0.0014])
                    h.patch(
                        "riding panel selvedge", HIDE, strips, thigh, (0.53, 0.48, 0.38), reverse=edge == -1
                    )
                # An actual hinge of leather, below belt and above the mobile
                # plate. Small, hollow openings at the inner vent are intended.
                q = lower_point(0.025, 0.94)
                up = np.array([side * 0.168, 1.032, 0.060])

                def hinge_weights(pt):
                    t = min(1.0, max(0.0, (1.029 - pt[1]) / 0.063))
                    return {"pelvis": 1 - t, thigh: t}

                h.patch(
                    "short fauld leather hinge",
                    HIDE,
                    [
                        [c + np.array([dx, 0, 0.002]) for dx in (-0.016, 0.016)]
                        for c in [q, q * 0.65 + up * 0.35, up]
                    ],
                    (hinge_weights,),
                    CORD,
                )


def helmet(h):
    # A banded iron sallet on a hollow articulated bevor: the bell narrows
    # as it rises; its drawn-out nape is one continuous shell, never a cone
    # glued to a sphere. The visor and tail read against sky without color.
    n = 24
    aa = np.arange(n) * TAU / n

    def crown(i, a):
        si, co = math.sin(a), math.cos(a)
        f = max(co, 0)
        r = max(-co, 0)
        dims = [
            (0.128, 0.153, 0.130, 1.733),
            (0.129, 0.154, 0.133, 1.744),
            (0.127, 0.143, 0.139, 1.779),
            (0.112, 0.121, 0.136, 1.805),
            (0.083, 0.092, 0.118, 1.828),
            (0.036, 0.041, 0.065, 1.841),
            (0.004, 0.006, 0.016, 1.847),
        ]
        rx, rf, rd, y = dims[i]
        k = 1 - i / 6
        z = -0.008 + rf * f - rd * r - 0.016 * i / 6 + 0.034 * min(1.0, max(-si, 0) * 3.1) * r
        y -= 0.018 * k * abs(si) ** 2 + 0.012 * k * r
        # Rolled up by the shooter's right temple; the actual stock has
        # passage. Broad brow with slight centre nick; no conical cap.
        y += 0.017 * k * max(0, -si) * f + 0.003 * f * (1 - f**9)
        return np.array([rx * si, y, z])

    grid = [[crown(i, a) for a in aa] for i in range(7)]
    h.patch(
        "sallet low ellipsoidal crown",
        STEEL,
        grid,
        "Head",
        lambda p, j, k: np.array(P) * [0.55, 0.90, 0.96, 0.94, 0.96, 0.99, 0.95][j],
        True,
    )
    h.patch("closed forged crown", STEEL, [grid[-1], np.tile([0.0, 1.848, -0.031], (n, 1))], "Head", P, True)
    brim = []
    for j in range(7):
        left, cen, right = (crown(j, a) for a in (-0.061, 0.0, 0.061))
        tc = j / 6
        cen[1] += 0.0015 + 0.0025 * math.sin(PI * tc)
        cen[2] += 0.0018 * (1 - tc)
        brim.append([left + [0, 0.0007, 0.0009], cen, right + [0, 0.0007, 0.0009]])
    h.patch("raised median sallet crease", STEEL, brim, "Head", EDGE)
    # Form the nape and sidewalls through the same historic sweep as a sallet:
    # spherical crown, vertical temple, flared low spatulate tail. Unlike a
    # kettle hat, there is no exterior brim running round the head.
    ar = np.linspace(0.96, TAU - 0.96, 19)
    rear = []
    for t in (1.0, 0.94, 0.66, 0.30, 0.0):
        ring = []
        for a in ar:
            si, co = math.sin(a), math.cos(a)
            r = max(0, -co)
            top = crown(0, a)
            # Long side of the tail is biased to the bracing side. The return
            # on the shooting side remains short where the stock crosses behind
            # it during fan_shot, rather than clipping the original weapon.
            spat = max(0, math.cos(a - (PI - 0.42))) ** 13
            y = 1.608 - 0.007 * r + 0.024 * si * 0.45 + 0.025 * max(co, 0)
            end = np.array(
                [(0.113 + 0.016 * r) * si, y, -0.008 + 0.125 * max(co, 0) - 0.120 * r - 0.114 * spat]
            )
            w = t * t * (2 - t)
            pos = top * (1 - w) + end * w
            # Pressed inward behind both ears before opening into the tail.
            pos[0] *= 1 - 0.13 * math.sin(PI * t)
            ring.append(pos)
        rear.append(ring)
    h.patch(
        "one piece sidewalls and spatulate nape",
        STEEL,
        rear,
        "Head",
        lambda p, j, k: np.array(P) * [0.77, 0.96, 0.93, 0.90, 0.97][j],
    )
    lo = np.array(rear[0])
    edge = lo.copy()
    edge[:, 1] -= 0.004
    ins = edge.copy()
    ins[:, 0] *= 0.955
    ins[:, 2] *= 0.969
    ins[:, 1] += 0.0015
    h.patch("turned nape hem", STEEL, [ins, edge, lo], "Head", EDGE)
    # Movable slit visor is a different piece, its cheeks stepping under the
    # bell and terminating at round hinge pivots. It is NOT an empty black
    # neck under a wide tin hat. Flatten the RIGHT front quarter for the stock.
    # Three real pierced vents are confined to the left cheek, away from
    # the stock. A tapered radial ridge and clipped centre can catch daylight.
    vents = [(0.35, 0.401), (0.511, 0.563), (0.675, 0.728)]
    aa1 = sorted(set(np.linspace(-1.63, 1.63, 17)) | {t for pair in vents for t in pair})
    lower = []
    sec = [
        (0.095, 0.092, 1.596),
        (0.105, 0.099, 1.610),
        (0.117, 0.112, 1.653),
        (0.120, 0.118, 1.674),
        (0.127, 0.130, 1.691),
        (0.128, 0.133, 1.706),
    ]

    def visor(j, a):
        rx, rz, y = sec[j]
        si, co = math.sin(a), math.cos(a)
        yy = y + 0.030 * abs(si) ** 2 * (0.48 + min(j, 4) * 0.13)
        down = 0.012 * max(co, 0) ** 4 if j < 2 else 0.002 * max(co, 0) ** 4
        cut = min(1, max(0, (0.25 - a) / 0.60)) * max(co, 0)
        z = -0.009 + rz * co - cut * (0.010 if j < 2 else 0.023 if j < 5 else 0.018)
        z += 0.0048 * math.exp(-((a / 0.13) ** 2))
        return np.array([rx * si, yy - down, z])

    for j in range(len(sec)):
        lower.append([visor(j, a) for a in aa1])
    holes = [
        (2, i)
        for i in range(len(aa1) - 1)
        if any(lo <= aa1[i] + 1e-8 and aa1[i + 1] - 1e-8 <= hi for lo, hi in vents)
    ]
    h.patch(
        "hollow ridged visor and cheeks",
        STEEL,
        lower,
        "Head",
        lambda p, j, k: np.array(FORGED) * [0.75, 0.82, 0.88, 0.91, 0.95, 1.0][j],
        holes=holes,
    )
    for lo, hi in vents:
        out = np.array([visor(2, lo), visor(2, hi), visor(3, hi), visor(3, lo)])
        inside = out.copy()
        inside[:, 2] -= 0.0048
        inside[:, 0] *= 0.984
        h.patch("punched cheek vent return", STEEL, [inside, out], "Head", (0.43, 0.52, 0.52), True)
        b = inside.copy()
        b[:, 2] -= 0.003
        h.patch("recessed cheek vent dark", VOID, [[b[0], b[1]], [b[3], b[2]]], "Head")
    edge = np.array(lower[-1])
    er = edge.copy()
    er[:, 1] += 0.0035
    er[:, 2] += 0.003
    et = er.copy()
    et[:, 2] -= 0.005
    h.patch("turned visor lower lip", STEEL, [edge, er, et], "Head", EDGE)
    # No false solid cylindrical head: a concave, recessed escutcheon behind
    # the sight is confined to the ocular band. The skull and neck remain air.
    a = np.linspace(-1.2, 1.2, 16)
    h.patch(
        "deep ocular recess only",
        VOID,
        [[[0.104 * math.sin(t), y, -0.011 + 0.109 * math.cos(t)] for t in a] for y in [1.696, 1.752]],
        "Head",
    )
    ar = np.linspace(-1.29, 1.29, 15)
    brow = []
    for lift, rad in [(0, 0.002), (0.004, 0.005), (0.013, 0.003), (0.017, 0)]:
        brow.append([crown(0, t) + [rad * math.sin(t), lift, 0.006 * math.cos(t)] for t in ar])
    h.patch(
        "visor brow lip", STEEL, brow, "Head", lambda p, j, k: np.array(EDGE) * [0.64, 1.0, 0.92, 0.81][j]
    )
    # A pair of hinged side ears links the visor plate to the helmet. These
    # explicit riveted strips are readable construction, not surface dots.
    for side in (-1, 1):
        leaf = []
        for j, (yy, zc, half) in enumerate(
            [
                (1.670, 0.060, 0.012),
                (1.677, 0.065, 0.024),
                (1.690, 0.055, 0.030),
                (1.716, 0.032, 0.026),
                (1.746, 0.011, 0.019),
                (1.765, -0.001, 0.013),
            ]
        ):
            rr = []
            for k in (-1.0, -0.75, 0.0, 0.75, 1.0):
                zz = zc + half * k
                xx = (
                    0.132 * math.sqrt(max(0.12, 1 - ((zz + 0.008) / 0.137) ** 2))
                    + 0.0016
                    + (0.0018 * (1 - k * k))
                )
                rr.append([side * xx, yy + 0.002 * (1 - k * k), zz])
            leaf.append(rr if side < 0 else rr[::-1])
        h.patch(
            "visor cheek hinge plate",
            STEEL,
            leaf,
            "Head",
            lambda p, j, k: np.array(FORGED) * ([0.58, 0.91, 1.0, 0.91, 0.59][k]),
        )
    for side in (-1, 1):
        # Small blue source visible from 3/4; same named wake material as warrior.
        c = np.array([side * 0.040, 1.717, 0.104])
        u = unit([side, 0.09, -0.17])
        # Taper both ends of the actual eye plates so they read as cold motes
        # behind the visor instead of square LEDs placed on the outside.
        lower = [
            c + u * x - np.array([0, y, 0])
            for x, y in [(-0.013, 0.0007), (-0.006, 0.005), (0.006, 0.0048), (0.015, 0.001)]
        ]
        upper = [
            c + u * x + np.array([0, y, 0])
            for x, y in [(-0.013, 0.0007), (-0.006, 0.0047), (0.006, 0.0057), (0.015, 0.001)]
        ]
        h.patch("tapered wake ember", EYES, [lower, upper], "Head", reverse=side < 0)
        h.rivet("sallet visor hinge", (0.136 * side, 1.753, 0.002), [side, 0.14, 0.05], 0.011, "Head", n=8)
    # Gorget: outward facing, BACK high and FRONT low to leave the deliberate
    # collar opening black. Shoulders do not cover the silhouette of the sallet.
    h.ring(
        "under collar leather",
        HIDE,
        [(1.50, 0.086, 0.072, 0, -0.024), (1.548, 0.074, 0.067, 0, -0.022), (1.591, 0.068, 0.068, 0, -0.021)],
        "neck_01",
        (0.28, 0.33, 0.33),
        16,
    )
    h.ring(
        "hinged collar front",
        STEEL,
        [
            (1.499, 0.112, 0.102, 0, -0.019),
            (1.515, 0.106, 0.095, 0, -0.019),
            (1.553, 0.088, 0.078, 0, -0.023),
        ],
        "neck_01",
        FORGED,
        18,
        profile=lambda j, a, p: (p[0], p[1] - 0.019 * max(0.0, math.cos(a)) ** 3 * (1 - j / 3), p[2]),
    )


def shoulders_arms(h):
    for s, side in [(1, "l"), (-1, "r")]:
        upper = "upperarm_" + side
        fore = "lowerarm_" + side
        start = [s * 0.192, 1.456, -0.065]
        end = [s * 0.443, 1.456, -0.073]
        sleeve = [
            (0.03, 0.068, 0.076),
            (0.12, 0.088, 0.088),
            (0.22, 0.090, 0.088),
            (0.38, 0.085, 0.080),
            (0.60, 0.072, 0.071),
            (0.75, 0.055, 0.058),
            (0.82, 0.056, 0.057),
        ]

        def pleats(j, a, pt):
            # Gathered quilted cloth at the armscye under metal, with 10
            # non-radial soft folds running in the cloth rather than pipe ridges.
            p = pt.copy()
            f = 1 - 0.07 * (1 + math.cos(7 * a + 0.41 * j)) * 0.5 * (1 if j in [1, 2, 3, 4] else 0.38)
            p[1] = 1.456 + (p[1] - 1.456) * f
            p[2] = -0.068 + (p[2] + 0.068) * f
            return p

        if s > 0:
            sleeve = [(t * 0.89, ww * 0.75, dd * 0.81) for t, ww, dd in sleeve]
        if s < 0:
            sleeve = [(t * 0.69, ww * (0.96 - 0.18 * t), dd * (0.96 - 0.15 * t)) for t, ww, dd in sleeve]
        h.limb(
            "gathered shoulder doublet " + side,
            WOOL,
            start,
            end,
            sleeve,
            upper,
            (0.67, 0.71, 0.53) if s == 1 else (0.78, 0.82, 0.62),
            12,
            pleats,
        )
        h.limb(
            "sleeve turned wool piping",
            WOOL,
            start,
            end,
            [(0.65, 0.044, 0.047), (0.685, 0.046, 0.047), (0.714, 0.044, 0.046)]
            if s == 1
            else [(0.527, 0.047, 0.050), (0.550, 0.049, 0.050), (0.570, 0.046, 0.048)],
            upper,
            CUFF,
            n=14,
        )
        # A separate small left half-cannon. The stock-side (right) is
        # leather only, relieved on the inside so the weapon can seat properly.
        forestart = [s * 0.443, 1.456, -0.073]
        foreend = [s * 0.683, 1.456, -0.065]
        h.limb(
            "fitted vambrace leather " + side,
            HIDE,
            forestart,
            foreend,
            [
                (0.12, 0.043, 0.049),
                (0.19, 0.052, 0.053),
                (0.38, 0.051, 0.057),
                (0.67, 0.040, 0.047),
                (0.82, 0.033, 0.036),
                (0.91 if s == 1 else 0.98, 0.031, 0.036),
            ],
            fore,
            DARK,
            12,
        )
        rr = []
        for j, (t, rr1, rr2) in enumerate(
            [
                (0.20, 0.053, 0.055),
                (0.29, 0.055, 0.058),
                (0.53, 0.049, 0.056),
                (0.78, 0.042, 0.048),
                (0.91, 0.037, 0.042),
            ]
        ):
            ring = []
            for a in np.linspace(-1.42, 1.24, 9):
                eff = t + (0.042 * math.cos(a)) * (1 if j == 4 else -1 if j == 0 else 0)
                ring.append(
                    [
                        s * (0.443 + 0.24 * eff),
                        1.456 + rr1 * math.cos(a),
                        -0.073 + 0.008 * eff + rr2 * math.sin(a),
                    ]
                )
            rr.append(ring)
        h.patch(
            "split outer arm splint " + side,
            STEEL if s == 1 else HIDE,
            rr,
            fore,
            FORGED if s == 1 else CORD,
            reverse=s < 0,
        )
        # Joining the wrist to unchanged articulated fingers: subdued edge,
        # not identical buckles at every joint and not a long goalie glove.
        h.limb(
            "leather gauntlet cuff " + side,
            HIDE,
            forestart,
            foreend,
            [(0.82, 0.032, 0.036), (0.855, 0.036, 0.039), (0.907, 0.032, 0.037)]
            if s == 1
            else [(0.91, 0.035, 0.041), (0.95, 0.039, 0.043), (1.02, 0.040, 0.041)],
            fore,
            CUFF,
            14,
        )

        def wrist_w(p):
            q = min(1, max(0, (abs(float(p[0])) - 0.646) / 0.049))
            return {fore: 1 - q, "hand_" + side: q}

        # The original glove has a curled, LOWER, FORWARD palm (Y=1.41,
        # Z=-.035 by X=.74) rather than being co-axial with the lower arm.
        # Follow that bend all the way under the glove root, or its palm
        # genuinely detaches in side neutral views even if a wrist tube exists.
        cuff = []
        profile = [
            (0.643, 1.452, -0.071, 0.031, 0.031),
            (0.657, 1.452, -0.070, 0.033, 0.033),
            (0.675, 1.450, -0.066, 0.031, 0.032),
            (0.690, 1.443, -0.060, 0.033, 0.034),
            (0.709, 1.433, -0.053, 0.033, 0.038),
            (0.729, 1.421, -0.045, 0.030, 0.039),
            (0.748, 1.415, -0.038, 0.024, 0.040),
            (0.766, 1.410, -0.036, 0.018, 0.032),
        ]
        for j, (xx, cy, cz, ry, rz) in enumerate(profile):
            arr = []
            for an in np.linspace(0, TAU, 11)[:-1]:
                sy, co = math.sin(an), math.cos(an)
                cut = max(sy, 0) * max(co, 0) * 2 if s == 1 else max(sy, 0) * max(-co, 0) * 1.2
                cut *= min(1, max(0, (0.730 - xx) / 0.035))
                yy = cy + ry * sy * (1 - 0.56 * cut)
                zz = cz + rz * co * (1 - 0.56 * cut)
                arr.append([s * xx, yy, zz])
            cuff.append(arr)
        h.patch(
            "flexible two-bone glove palm " + side,
            HIDE,
            cuff,
            (wrist_w,),
            lambda p, j, k: np.array((0.55, 0.49, 0.38))
            * [0.75, 0.89, 0.75, 0.86, 0.80, 0.91, 0.88, 0.79][j],
            True,
            reverse=s > 0,
        )
        if s == 1:
            # Juncture at the upper bracer lip: one long angular ridge on
            # the OUTER portion and two slidably fixed, non-mirrored straps.
            splint = []
            for t, wd in [(0.15, 0.89), (0.20, 1.0), (0.35, 1.0), (0.59, 0.91), (0.85, 0.65)]:
                rr = []
                for an in np.linspace(-1.79, -0.16, 7):
                    ry = 0.050 * (1 - 0.32 * t)
                    rz = 0.068 * (1 - 0.30 * t)
                    rr.append(
                        [
                            0.443 + 0.24 * t,
                            1.454 + ry * math.cos(an) + 0.005,
                            -0.072 + rz * math.sin(an) * wd - 0.004,
                        ]
                    )
                splint.append(rr)
            h.patch(
                "support bracer outer ridge",
                STEEL,
                splint,
                fore,
                lambda p, j, k: np.array(FORGED) * [0.69, 0.95, 1, 0.94, 0.92, 0.82, 0.62][k],
            )
            for val in (0.34, 0.73):
                spans = []
                for t in [val - 0.017, val - 0.008, val + 0.010, val + 0.016]:
                    spans.append(
                        [
                            [
                                0.443 + 0.24 * t,
                                1.457 + 0.045 * (1 - 0.25 * t) * math.cos(an),
                                -0.073 + 0.067 * (1 - 0.28 * t) * math.sin(an),
                            ]
                            for an in np.linspace(-2.76, -0.64, 9)
                        ]
                    )
                h.patch("bracer back strap", HIDE, spans, fore, CORD)
        # Turned elbow cop bound to the forearm; visible air before the sleeve
        # in A-pose. Only a low ridge on the crossbow stock side.
        cx = s * 0.449
        h.ring(
            "small couter " + side,
            STEEL if s == 1 else HIDE,
            [
                (1.421, 0.038, 0.049, cx, -0.070),
                (1.451, 0.050, 0.061, cx, -0.071),
                (1.480, 0.044, 0.057, cx, -0.071),
                (1.498, 0.025, 0.034, cx, -0.075),
            ],
            fore,
            FORGED if s == 1 else DARK,
            14,
            cap=True,
        )
    # Left shoulder fan, tailored as a single three-lame shingle. Rather than
    # three concentric rings, the inner rim peels AWAY from the neck and the
    # back lames draw down behind the arm to cover the gaps on a forward shot.
    # Outer facets wrap the hanging upper arm rather than stacking three
    # soup bowls. A convex six-section supporting plate, asymmetric transverse
    # comb and low articulated lames span the bracing shoulder. Steel remains
    # open along its underside and rolls out into a rearward overlapping tip.
    for i, (x0, x1, high, bone) in enumerate(
        [
            (0.263, 0.342, 0.070, {"upperarm_l": 0.96, "clavicle_l": 0.04}),
            (0.230, 0.307, 0.092, {"upperarm_l": 0.88, "clavicle_l": 0.12}),
            (0.148, 0.281, 0.119, {"upperarm_l": 0.70, "clavicle_l": 0.30}),
        ]
    ):
        ar = np.linspace(-1.90, 1.72, 13)
        rows = []
        for j, t in enumerate([0, 0.07, 0.32, 0.68, 0.94, 1.0]):
            r = []
            for a in ar:
                f, b = max(math.sin(a), 0), max(-math.sin(a), 0)
                roll = math.cos(a)
                x = (
                    x0
                    + (x1 - x0) * t
                    + t * t * (0.011 * b - 0.005 * f + 0.005 * max(roll, 0))
                    + 0.009 * (1 - t) * f
                )
                y = 1.453 + high * roll - 0.018 * t + (0.009 * math.sin(PI * t) * max(roll, 0))
                z = (
                    -0.064
                    + (0.101 + 0.018 * (2 - i) / 2 + 0.007 * math.sin(PI * t)) * math.sin(a)
                    - 0.013 * b * t
                )
                r.append([x, y, z])
            rows.append(r)
        h.patch(
            "articulated sloped support shoulder",
            STEEL,
            rows,
            bone,
            lambda p, j, k: np.array(P)
            * ([0.50, 0.80, 0.91, 1.0, 0.83, 0.54][j])
            * (np.array([0.74, 0.81, 0.84]) if i == 2 else np.array([0.85, 0.88, 0.87])),
        )
        # lip plus an internal facing; open underside deliberately over sleeve.
        edge = np.array(rows[-1])
        out = edge.copy()
        out[:, 0] += 0.002
        under = out.copy()
        under[:, 1] = 1.45 + (under[:, 1] - 1.45) * 0.956
        under[:, 2] = -0.064 + (under[:, 2] + 0.064) * 0.965
        h.patch("peened shoulder hem", STEEL, [edge, out, under], bone, EDGE)
        if i == 2:
            # Two short chases opening like the vanes of a quarrel. The dyed
            # steel around them remains broad, not a pauldron of tiny bits.
            # Interpolate exact same support-shell coordinates, not a sticker
            # floating above a bent shoulder.
            def point(t, angle):
                co, si = math.cos(angle), math.sin(angle)
                f = max(si, 0)
                back = max(-si, 0)
                xx = (
                    x0
                    + (x1 - x0) * t
                    + t * t * (0.011 * back - 0.005 * f + 0.005 * max(co, 0))
                    + 0.009 * (1 - t) * f
                )
                yy = 1.453 + high * co - 0.018 * t + 0.009 * math.sin(PI * t) * max(co, 0)
                zz = -0.064 + (0.101 + 0.007 * math.sin(PI * t)) * si - 0.013 * back * t
                return np.array([xx, yy + 0.0013 * co, zz + 0.0013 * si])

            for angle_offset in (0.00, 0.35):
                strip = []
                for t, _a in [(0.26, 0.33), (0.40, 0.57), (0.56, 0.66), (0.72, 0.73)]:
                    an = _a + angle_offset
                    strip.append([point(t, an - 0.026), point(t, an + 0.027)])
                h.patch("split vane chase in pauldron", BRASS, strip, bone, (0.65, 0.58, 0.45))
        # Rivets lock slide bands on front and back lips.
        for k in [1, 11]:
            q = np.array(rows[3][k])
            n = [0.18, 0.22, 1 if k > 7 else -1]
            h.rivet("dark slider pivots", q, n, 0.0085 if i == 2 else 0.0064, bone, n=6)
    # Smaller right shoulder: a shaped wrapped cordovan reinforcement, not a
    # second pauldron disguised with different coloring.
    h.ring(
        "stock shoulder leather cap",
        HIDE,
        [
            (1.425, 0.073, 0.083, -0.231, -0.067),
            (1.438, 0.085, 0.091, -0.235, -0.069),
            (1.479, 0.081, 0.087, -0.226, -0.066),
            (1.518, 0.044, 0.053, -0.217, -0.066),
        ],
        {"upperarm_r": 0.81, "clavicle_r": 0.19},
        (0.72, 0.70, 0.60),
        16,
        cap=True,
    )
    h.original_gloves()


def legs(h):
    for s, side in [(1, "l"), (-1, "r")]:
        th = "thigh_" + side
        shin = "calf_" + side
        cx = s * 0.091
        # Riding hose of two fabrics. Shape to thigh muscle and narrower knee,
        # NOT the knight's original slab cuisses with a different color.
        hose = [
            (0.558, 0.053, 0.060, cx, -0.035),
            (0.585, 0.063, 0.073, cx, -0.032),
            (0.643, 0.077, 0.083, cx + s * 0.004, -0.031),
            (0.718, 0.083, 0.093, cx + s * 0.008, -0.035),
            (0.794, 0.091, 0.103, cx + s * 0.008, -0.042),
            (0.864, 0.087, 0.101, cx + s * 0.006, -0.043),
            (0.929, 0.080, 0.087, cx + s * 0.002, -0.036),
            (0.966, 0.073, 0.078, cx, -0.035),
        ]

        def fold(j, a, p):
            x, y, z = p
            f = 1 - 0.019 * math.sin(3 * a - 0.59 * j) - 0.012 * math.cos(6 * a - 0.72 * j)
            return (cx + (x - cx) * f, y, z * f)

        h.ring("cut and tailored hose " + side, WOOL, hose, th, (0.49, 0.32, 0.32), 12, fold)
        # Two free faceted thigh lames sit on top of the ACTUAL cloth-radius
        # profile, not inside it. They travel with the femur, with a cutaway
        # behind to avoid the crossbow as it is lowered for the hip shot.
        for k, (lo, hi) in enumerate([(0.637, 0.726), (0.706, 0.811)]):
            panel = []
            for t, pad in [(0.0, 0.007), (0.10, 0.010), (0.55, 0.008), (1.0, 0.005)]:
                r = []
                for a in np.linspace(0.18, 1.86, 11):
                    aa = a * s
                    y = lo + (hi - lo) * t + 0.022 * math.sin(a - 0.1) - 0.011 * math.cos(a * 1.9)
                    if s < 0:
                        y += 0.030
                    vv = np.array(hose)
                    rx = np.interp(y, vv[:, 0], vv[:, 1])
                    rz = np.interp(y, vv[:, 0], vv[:, 2])
                    x0 = np.interp(y, vv[:, 0], vv[:, 3])
                    z0 = np.interp(y, vv[:, 0], vv[:, 4])
                    ycut = 0.013 * math.cos((a - 0.85) * 2.5) * (1 - t)
                    r.append([x0 + (rx + pad) * math.sin(aa), y - ycut, z0 + (rz + pad) * math.cos(aa)])
                panel.append(r if s == 1 else r[::-1])
            h.patch(
                "smoked hide thigh lames " + side,
                HIDE,
                panel,
                th,
                lambda p, j, k: np.array(CORD) * [0.47, 0.87, 0.99, 0.75][j],
            )
        # The knee is an angular pointed fan around the patella, with a hinge
        # behind each edge. NO full smooth spheres or rubber-clothed kneecaps.
        kneebone = {shin: 0.80, th: 0.20}
        h.ring(
            "slim knee leather backing",
            HIDE,
            [
                (0.51, 0.043, 0.050, cx, -0.037),
                (0.543, 0.050, 0.059, cx, -0.036),
                (0.565, 0.044, 0.054, cx, -0.034),
            ],
            kneebone,
            DARK,
            12,
        )
        fan = []
        for j, (y, w, r0) in enumerate(
            [
                (0.508, 0.049, 0.074),
                (0.530, 0.067, 0.080),
                (0.553, 0.074, 0.090),
                (0.573, 0.060, 0.079),
                (0.594, 0.043, 0.061),
            ]
        ):
            rr = []
            for ang in np.linspace(-1.65, 1.65, 11):
                si, co = math.sin(ang), math.cos(ang)
                outer = max(0.0, s * si)
                yy = (
                    y
                    + 0.006 * outer
                    + (-0.031 * max(0.0, co) ** 2.5 if j == 0 else 0.015 * max(0.0, co) if j == 4 else 0)
                )
                rr.append(
                    [
                        cx + w * si + s * 0.017 * outer**4,
                        yy,
                        -0.036 + r0 * co + 0.003 * max(0, 1 - abs(si) * 4),
                    ]
                )
            fan.append(rr)
        h.patch(
            "articulated pointed poleyn " + side,
            STEEL if s == 1 else HIDE,
            fan,
            kneebone,
            lambda p, j, k: np.array(FORGED if s == 1 else CORD) * [0.64, 0.91, 1.0, 0.77, 0.72][j],
        )
        edge = np.array(fan[0])
        inside = edge.copy()
        inside[:, 2] -= 0.003
        inside[:, 1] += 0.004
        h.patch(
            "poleyn return hem", STEEL if s == 1 else HIDE, [inside, edge], kneebone, EDGE if s == 1 else DARK
        )
        h.rivet("lateral knee pivot", (cx + s * 0.079, 0.555, -0.023), [s, 0.04, 0.21], 0.0085, kneebone, n=6)
        sleeve = []
        for yy, ww, zz in [
            (0.468, 0.043, 0.050),
            (0.503, 0.047, 0.056),
            (0.541, 0.048, 0.053),
            (0.572, 0.045, 0.052),
        ]:
            sleeve.append(
                [
                    [cx + ww * math.sin(an), yy, -0.038 + zz * math.cos(an)]
                    for an in np.linspace(-1.72, 1.69, 8)
                ]
            )
        h.patch("opening of articulating knee lining", HIDE, sleeve, kneebone, (0.42, 0.44, 0.37))
        # High-quartered, slightly wrinkled boots with undercut ankles: the
        # silhouette alternates solid calf, narrow ankle, broad forward vamp.
        gaiter = [
            (0.106, 0.039, 0.054, cx, -0.071),
            (0.147, 0.047, 0.056, cx, -0.070),
            (0.178, 0.049, 0.058, cx, -0.066),
            (0.205, 0.043, 0.052, cx, -0.060),
            (0.233, 0.047, 0.056, cx, -0.060),
            (0.301, 0.053, 0.062, cx, -0.058),
            (0.383, 0.064, 0.073, cx + s * 0.002, -0.053),
            (0.439, 0.062, 0.070, cx + s * 0.002, -0.043),
            (0.470, 0.053, 0.066, cx, -0.037),
            (0.488, 0.058, 0.066, cx, -0.035),
        ]

        def upper(j, a, p):
            x, y, z = p
            cut = max(0, (y - 0.40) / 0.088) * (0.025 * math.cos(a + 1.12 * s))
            return (x, y + cut, z + 0.005 * math.sin(3 * a + j * 0.67) * (1 if j < 4 else 0.25))

        h.ring("tall leather field gaiter " + side, HIDE, gaiter, shin, (0.62, 0.55, 0.48), 14, upper)
        # A hand-formed tapered splint on one side; the stock side has a
        # lighter leather guard with the same notched construction vocabulary.
        panel = []
        for j, (y, ww, hh, span) in enumerate(
            [
                (0.212, 0.047, 0.060, 0.44),
                (0.238, 0.050, 0.064, 0.74),
                (0.316, 0.060, 0.071, 0.86),
                (0.388, 0.068, 0.081, 0.91),
                (0.443, 0.066, 0.079, 0.89),
                (0.466, 0.061, 0.073, 0.67),
            ]
        ):
            pts = []
            for a in np.linspace(-span, span, 9):
                ang = a + s * 0.32
                pts.append(
                    [
                        cx + ww * math.sin(ang),
                        y
                        + (
                            0.017 * math.cos(a * 1.8) if j == 5 else -0.014 * math.cos(a * 2) if j == 0 else 0
                        ),
                        -0.052 + hh * math.cos(ang) + 0.0025 * max(0, math.cos(4 * a)),
                    ]
                )
            panel.append(pts)
        h.patch(
            "offset greave tongue " + side,
            STEEL if s == 1 else HIDE,
            panel,
            shin,
            (0.48, 0.55, 0.54) if s == 1 else CORD,
        )
        # Turned over gaiter cuff has one high lateral lip and pronounced
        # asymmetry; the anchored left stays tall and flared, the right short.
        cap = []
        for j, (y, wx, wz) in enumerate(
            [(0.397, 0.065, 0.070), (0.401, 0.072, 0.078), (0.436, 0.076, 0.082), (0.455, 0.073, 0.080)]
        ):
            rr = []
            for ang in np.linspace(0, TAU, 15)[:-1]:
                si, co = math.sin(ang), math.cos(ang)
                out = max(0, si * s)
                skew = 0.047 * out - 0.016 * max(0, -si * s) - 0.012 * max(0, co)
                yy = y + skew * (0.60 + j * 0.12) - (0.025 if s < 0 else 0)
                rr.append([cx + wx * si + s * 0.007 * out, yy, -0.044 + wz * co])
            cap.append(rr)
        h.patch(
            "turned back gaiter collar " + side,
            HIDE,
            cap,
            shin,
            lambda p, j, k: np.array((0.82, 0.73, 0.58)) * [0.57, 1.0, 0.90, 0.65][j],
            True,
        )
        # Fore boot folds settle down into a broad instep, not an unmodulated
        # ankle tube. Two rolls on front only, cut down low at their open sides.
        for t, (y, rx, rz) in enumerate([(0.154, 0.051, 0.062), (0.186, 0.049, 0.061)]):
            folds = []
            for zt, fac in [(0, 0.96), (0.006, 1.04), (0.014, 0.97)]:
                folds.append(
                    [
                        [
                            cx + rx * fac * math.sin(a),
                            y + zt - 0.012 * max(0.0, math.cos(a)),
                            -0.065 + rz * fac * math.cos(a),
                        ]
                        for a in np.linspace(-1.52, 1.45, 8)
                    ]
                )
            h.patch("soft instep gaiter fold " + side, HIDE, folds, shin, (0.59, 0.53, 0.46))
        # Strap or lacing on rear/outside of boot rather than blocking its
        # neutral silhouette with identical full-circumference sci-fi rings.
        for y in (0.286,):
            rr = []
            rx = 0.058 if y < 0.35 else 0.067
            rz = rx + 0.01
            for yy in [y - 0.009, y - 0.003, y + 0.009]:
                rr.append(
                    [
                        [cx + rx * math.sin(a), yy + 0.009 * math.sin(a) * s, -0.055 + rz * math.cos(a)]
                        for a in np.linspace(0.86, 5.42, 10)
                    ]
                )
            h.patch("boot keeper " + side, HIDE, rr, shin, DARK)
        # Leather upper and sealed protective cap are adjacent sections of ONE
        # lasting surface. They meet at the same seam, instead of a plate laid
        # in mid-air above a generic shoe. Toe spring, ball, waist and narrow
        # heel are cut separately. Flat underside, rolled welt, low field heel.
        shoe_weights = h.boot_weight_field(side)
        cuts = np.array(
            [
                [-0.153, 0.020, 0.076, 0.026],
                [-0.143, 0.036, 0.096, 0.022],
                [-0.113, 0.043, 0.124, 0.021],
                [-0.071, 0.045, 0.151, 0.021],
                [-0.027, 0.042, 0.143, 0.020],
                [0.013, 0.049, 0.113, 0.020],
                [0.055, 0.058, 0.093, 0.022],
                [0.092, 0.055, 0.078, 0.024],
                [0.128, 0.046, 0.063, 0.026],
                [0.151, 0.032, 0.054, 0.030],
                [0.167, 0.012, 0.047, 0.036],
                [0.169, 0.003, 0.043, 0.039],
            ]
        )

        def section(z, a, lift=0.0):
            w, yt, yw = [np.interp(z, cuts[:, 0], cuts[:, j]) for j in (1, 2, 3)]
            turn = s * 0.016 * max(z, 0.0) / 0.169
            return np.array(
                [
                    cx + turn + w * math.sin(a),
                    yw + (yt - yw) * (max(0.0, math.cos(a)) ** 0.72) + lift,
                    z - 0.004,
                ]
            )

        aa = np.linspace(-PI / 2, PI / 2, 9)

        def bootpart(name, mat, zlist, tint):
            grid = [[section(z, a) for a in aa] for z in zlist]
            h.patch(name, mat, grid, shoe_weights, tint, reverse=True)

        bootpart("seamed field boot quarters", HIDE, cuts[:8, 0], (0.75, 0.62, 0.46))
        bootpart(
            "joined protective toe cap",
            STEEL if s == 1 else HIDE,
            cuts[7:, 0],
            FORGED if s == 1 else (0.64, 0.57, 0.46),
        )
        # The low toe edge is closed and flush to sole even in hard side light.
        rim = [section(z, -PI / 2) for z in cuts[:, 0]] + [section(z, PI / 2) for z in cuts[::-1, 0]]
        rim = np.array(rim)
        base = rim.copy()
        base[:, 1] = np.maximum(0.001, 0.004 + np.maximum(0.0, base[:, 2] - 0.117) * 0.22)
        bevel = base.copy()
        bevel[:, 1] += 0.004
        bevel[:, 0] = cx + (bevel[:, 0] - cx) * 1.02
        h.patch(
            "stitched sole and welt",
            HIDE,
            [base, bevel, rim],
            shoe_weights,
            lambda p, j, k: np.array((0.52, 0.44, 0.35)) * [0.52, 0.89, 0.80][j],
            True,
        )
        # Genuine sole occludes the field boot if seen from beneath in a leap.
        inside = np.tile(base.mean(0), (len(base), 1))
        inside[:, 1] = base[:, 1].min()
        h.patch("closed boot sole", HIDE, [inside, base], shoe_weights, DARK, True)
        for z, rev in [(cuts[0, 0], False), (cuts[-1, 0], True)]:
            edge = np.array([section(z, a) for a in aa])
            low = edge.copy()
            low[:, 1] = np.interp(z, cuts[:, 0], cuts[:, 3])
            h.patch("lasted heel and toe seal", HIDE, [low, edge], shoe_weights, DARK, reverse=rev)
        # One low reinforced counter and a broad instep band, right boot softer
        # at the toe, left boot iron-capped only where the steel is actually joined.
        grid = []
        for z, lift in [(0.082, 0.0), (0.086, 0.0019), (0.093, 0.0009)]:
            grid.append([section(z, a, lift) for a in aa])
        h.patch("toe seam bound to boot", HIDE, grid, shoe_weights, (0.69, 0.56, 0.42), reverse=True)
        for si in (-1, 1):
            grid = []
            for ht in (0.14, 0.78):
                arr = []
                for z in np.linspace(-0.147, -0.042, 5):
                    a0 = si * (PI / 2 - (0.29 + 0.45 * ht) * math.sin(PI * (z + 0.154) / 0.23))
                    pt = section(z, a0, 0.001)
                    pt[0] += 0.0018 * si
                    arr.append(pt)
                grid.append(arr)
            h.patch("heel-counter seam", HIDE, grid, shoe_weights, (0.65, 0.52, 0.42), reverse=si < 0)


def case(h):
    # A leather-covered wooden *quarrel case*, not a round fantasy bow quiver:
    # boxy section broader at its shoe for fletchings (Met 34069). Four short
    # bolts travel head-up. The hang is rotated onto the back for an animated
    # archer with a clear right-hand stock and hand path.
    low = np.array([0.105, 0.992, -0.179])
    high = np.array([-0.222, 1.567, -0.193])
    d = unit(high - low)
    v = unit(np.array([0, 0, 1]) - d * d[2])
    u = unit(np.cross(d, v))
    b = "spine_03"
    sec = np.array(
        [[-0.68, 1], [0.68, 1], [1, 0.70], [1, -0.70], [0.65, -1], [-0.65, -1], [-1, -0.68], [-1, 0.70]]
    )

    def wall(t, w, k):
        c = low + (high - low) * t
        # nudge toward the back in middle to clear the curve of the back.
        c[2] -= 0.018 * math.sin(PI * t)
        return [c + u * w * x + v * k * y for x, y in sec]

    rr = [
        wall(t, w, k)
        for t, w, k in [
            (0, 0.090, 0.031),
            (0.015, 0.096, 0.034),
            (0.075, 0.089, 0.034),
            (0.28, 0.061, 0.031),
            (0.70, 0.045, 0.029),
            (0.94, 0.047, 0.029),
            (1, 0.051, 0.032),
        ]
    ]
    h.patch("tapered leather quarrel case", HIDE, rr, b, CORD, True)
    # Closed wooden shoe, wrapped in the same hide; the downward shooting
    # pose must not reveal an empty open tube at the bottom of the case.
    foot = wall(0.0, 0.091, 0.032)
    center = np.asarray(foot).mean(0) - d * 0.001
    h.patch("sealed quarrel case shoe", HIDE, [np.tile(center, (len(foot), 1)), foot], b, DARK, True)
    for t, w, k in [(0, 0.096, 0.035), (0.74, 0.047, 0.031), (0.94, 0.051, 0.033)]:
        tint = EDGE if t in (0, 0.94) else (0.53, 0.53, 0.42)
        mat = BRASS if t in (0, 0.94) else HIDE
        h.patch(
            "protective case shoe and ties",
            mat,
            [wall(t, w, k), wall(t + 0.009, w + 0.001, k + 0.001), wall(t + 0.023, w, k)],
            b,
            tint,
            True,
        )
    # Give the mouth a dark 3 cm interior. Bolts emerge from the lining
    # rather than resting on top of a flat lid.
    mouth = wall(1.0, 0.051, 0.032)
    hole = wall(0.995, 0.044, 0.026)
    h.patch("case lip", HIDE, [mouth, hole], b, DARK, True)
    h.patch("black leather case lining", VOID, [wall(0.944, 0.041, 0.028), hole], b, DARK, True)
    # Indented side flap with tapered lower lobes; the lid is unfastened
    # to allow the four heads to show. Thick raised leather outer grain and
    # darker turned-down lining distinguish this from a circular pipe.
    flap = []
    xx = np.linspace(-0.050, 0.050, 9)
    for j, (t, zoff) in enumerate(
        [(0.837, -0.025), (0.854, -0.030), (0.928, -0.033), (0.982, -0.034), (1.016, -0.020)]
    ):
        rr = []
        for off in xx:
            yy = t + (0.072 * (abs(off) / 0.05) ** 1.45 + 0.024 * off / 0.05) * (1 - j / 4)
            c = low + (high - low) * yy
            c[2] -= 0.018 * math.sin(PI * yy)
            rr.append(c + u * off + v * zoff)
        flap.append(rr)
    h.patch(
        "case rolled lid and covering flap",
        HIDE,
        flap,
        b,
        lambda p, j, k: np.array((0.56, 0.47, 0.38)) * [0.69, 0.96, 0.87, 0.83, 0.63][j],
        reverse=True,
    )
    for off in (-0.028, 0.025):
        c = low + (high - low) * (0.91 + 0.018 * off / 0.028) + u * off - v * 0.036
        h.rivet("case cap studs", c, [0, 0, -1], 0.006, b, n=5)
    ends = [(-0.025, -0.010, 0.165), (0.008, 0.013, 0.122), (0.031, -0.013, 0.145), (-0.011, 0.007, 0.082)]
    for j, (ox, oz, height) in enumerate(ends):
        a = high + u * ox + v * oz - d * 0.027
        direction = unit(d + u * (j - 1.7) * 0.095 + v * (j % 2 - 0.4) * 0.14)
        tip = a + direction * height
        h.limb(
            "quarrel ash shaft",
            HIDE,
            a,
            tip,
            [(0, 0.0044, 0.0044), (1, 0.0044, 0.0044)],
            b,
            (0.96, 0.89, 0.66),
            n=7,
        )
        # Four-sided ochre-iron boltheads, blunt silhouette rather than
        # ornate feather clusters or spikes. Sparse grouping shows distinct shafts.
        h.limb(
            "quarrel square head",
            STEEL,
            tip,
            tip + direction * 0.040,
            [(0, 0.0055, 0.0055), (0.26, 0.0115, 0.0105), (0.34, 0.0105, 0.0105), (1, 0.0001, 0.0001)],
            b,
            FORGED,
            4,
            cap=True,
        )
    # Suspension tabs really connect the case to the back: broad ears with
    # an inset line of metal nails, not a floating canister.
    for i, (t, ax, ay) in enumerate([(0.18, 0.14, 1.098), (0.77, -0.124, 1.428)]):
        p = low + (high - low) * t
        p[2] -= 0.010
        q = np.array([ax, ay, -0.118])
        delta = q - p
        wide = unit(np.cross(delta, [0, 0, 1])) * 0.017
        h.patch(
            "case attachment cheeks",
            HIDE,
            [[p - wide, p + wide], [p + 0.45 * delta - wide, p + 0.45 * delta + wide], [q - wide, q + wide]],
            b,
            DARK,
        )


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--source", type=Path, default=ORIGINAL)
    ap.add_argument("--out", type=Path, default=OUTPUT)
    opt = ap.parse_args()
    if opt.out.resolve() == opt.source.resolve():
        raise SystemExit("The warrior base is read-only; choose a separate archer output.")
    d, blob = read_glb(opt.source)
    names = [m["name"] for m in d["materials"]]
    required = ["M_ArmorPlate", "M_ArmorRim", "M_ArmorLeather", "M_ArmorVoid", "M_ArmorEyes", "M_ArmorCloth"]
    if names != required or len(d.get("skins", [])) != 1 or len(d["skins"][0]["joints"]) != 65:
        raise SystemExit("Unexpected warrior rig or surface order; update the art contract before building.")
    if d.get("images") or d.get("textures"):
        raise SystemExit("Unexpected textured warrior source; cannot safely remap its buffer views.")
    h = Shell(d, blob)
    torso(h)
    overjack(h)
    skirt(h)
    helmet(h)
    shoulders_arms(h)
    legs(h)
    case(h)
    h.save(opt.out)
    print(
        opt.out,
        opt.out.stat().st_size,
        "bytes;",
        sum(h.metrics.values()),
        "triangles;",
        sum(len(g["p"]) for g in h.group),
        "vertices; original grip glove:",
        h.metrics.get("original grip glove", 0),
        "triangles",
    )


if __name__ == "__main__":
    main()
