"""Ascendancy: hooded ward crossbowman. Reference-led original armor construction.

Design authority: the user's example of a cloth hood and mask over a fitted
pointed steel cuirass and split dark coat. New authored shell, folds, faceted
steel and woven/burnished PBR textures. No third-party imagery or mesh data.
Only the compatible 65-bone bind hierarchy, articulated grip fingers and
foot-roll weighting map are read from the existing warrior.
Primary visual authority: the user's reference (charcoal hood, face wrap,
wing cuirass and split coat); keep the game's crossbow and spectral eyes.
Construction consulted: Weald & Downland Historic Clothing Project ca.1380
(hood lining, gussets), Metropolitan Museum object 2013.28 (layered tassets
and turning pins). No ornaments, scans, or photographs are incorporated.
Build: python3 tools_src/build_living_armor_archer.py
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
    axis = [
        (0.95, "pelvis"),
        (1.09, "spine_01"),
        (1.21, "spine_02"),
        (1.365, "spine_03"),
    ]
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
        self.joints = {
            d["nodes"][i]["name"]: j for j, i in enumerate(d["skins"][0]["joints"])
        }
        self.group = [dict(p=[], n=[], uv=[], c=[], j=[], w=[], f=[]) for _ in range(6)]
        self.metrics = {}
        self.full_detail = False

    def patch(
        self,
        label,
        material,
        rows,
        bone,
        tint=(1.0, 1.0, 1.0),
        closed=False,
        reverse=False,
        holes=(),
    ):
        """Rows from bottom to top, outward winding in +Z front. May pass per-vertex function."""
        pts = np.array(rows, dtype=float)
        # Select only verified low-information interior subdivisions. All
        # boundaries, seams, high-information profile ridge rows and material
        # groups survive. Tint samples continue to use the *authored* indices.
        # The high-detail diagnostic is independently regenerated for QA.
        if not self.full_detail and not holes:
            nr, nc = pts.shape[:2]
            rids = np.arange(nr)
            cids = np.arange(nc)
            row_keep = None
            col_keep = None
            if label.startswith("tailored ribbed aketon"):
                row_keep = [0, 1, 2, 4, 6, 8, 10]
            elif "shaped wing of chest" in label:
                row_keep = [0, 2, 4, 6, 7, 8, 9, 10, 11, 12, 13]
                col_keep = [7 * i + j for i in range(10) for j in (0, 2, 3, 5, 6)]
            elif label == "central smooth curvature of wing":
                col_keep = [7 * i + j for i in range(10) for j in (0, 2, 3, 5, 6)]
            elif label in (
                "five broad overlapping tassets",
                "returned broad tasset lower bevel",
            ):
                col_keep = list(range(0, 17, 2))
                if label == "five broad overlapping tassets":
                    row_keep = [0, 1, 2, 4, 6, 7]
            elif label == "long split ash cloth coat panel":
                col_keep = list(range(0, 21, 2))
                row_keep = [0, 1, 2, 4, 6, 8]
            elif label == "bound long cloth hem":
                col_keep = list(range(0, 21, 2))
            elif label == "bound coat hem return":
                col_keep = list(range(0, 21, 2))
            elif label.startswith("laminated scalloped pauldron"):
                col_keep = [0, 1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 22]
                row_keep = [0, 1, 2, 4, 6, 7]
            elif label == "rolled terminal of shoulder plate":
                col_keep = [0, 1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 22]
            elif label == "cowl tucked around clavicles":
                col_keep = list(range(0, 36, 2))
                row_keep = [0, 1, 2, 4, 5, 6]
            elif label in (
                "full dark vambrace foundations",
                "flexible elbow articulation lining",
                "boot lining around calf",
                "articulated padded knee bearing",
            ):
                col_keep = list(range(0, nc, 2))
            elif label in (
                "closed articulated leather boot vamp with raised gomos",
                "closed toe and heel seam",
            ):
                col_keep = [0, 2, 3, 5, 7, 9, 11, 12, 14]
            elif (
                label == "reinforced case cuffs"
                or label == "dark waxed hide bolt quiver"
            ):
                col_keep = list(range(0, nc, 2))
            if row_keep is not None and max(row_keep) < nr:
                rids = np.asarray(row_keep)
            if col_keep is not None and max(col_keep) < nc:
                cids = np.asarray(col_keep)
            if len(rids) != nr or len(cids) != nc:
                pts = pts[rids][:, cids]
                if callable(tint):
                    f = tint

                    def sampled_tint(v, j, k, f=f, r=rids, c=cids):
                        return f(v, int(r[j]), int(c[k]))

                    tint = sampled_tint
        nr, raw_nc = pts.shape[:2]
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
        quads = np.stack(
            (np.stack((a, b, c), axis=-1), np.stack((a, c, e), axis=-1)), axis=-2
        )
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
        re = 0.20 if material == WOOL else 0.24 if material == HIDE else 0.42
        vv = (
            np.r_[
                0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=2).mean(axis=1))
            ]
            / re
        )
        if closed:
            arc = np.c_[
                np.zeros(nr),
                np.cumsum(np.linalg.norm(np.diff(pts, axis=1), axis=2), axis=1),
            ]
            full = arc[:, -1]
            # Consistent longitudinal scale along a band; avoid swirling fabric
            # when the collar or helmet shrinks to a pole.
            repeat = float(np.median(full)) / re
            # Large shells make a whole number of wraps. Very small fittings
            # retain physical texel density instead of packing a whole house
            # normal into every 5 mm rivet.
            uu = (
                arc
                / np.maximum(full[:, None], 1e-9)
                * (round(repeat) if repeat >= 0.7 else repeat)
            )
        else:
            uu = (
                np.c_[
                    np.zeros(nr),
                    np.cumsum(np.linalg.norm(np.diff(pts, axis=1), axis=2), axis=1),
                ]
                / re
            )
        for j, (pt, no) in enumerate(zip(p, normals)):
            weights = sorted(wt(bone, pt).items(), key=lambda item: -item[1])[:4]
            s = sum(w for _, w in weights)
            g["j"].append(([self.joints[k] for k, _ in weights] + [0] * 4)[:4])
            g["w"].append(([w / s for _, w in weights] + [0] * 4)[:4])
            r, k = divmod(j, nc)
            if "shaped wing" in label or label in (
                "central smooth curvature of wing",
                "inset chased lower wing border",
                "sternum raised lap fastening",
            ):
                g["uv"].append([pt[0] / 0.42, pt[1] / 0.42])
            else:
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
                tone *= np.array(
                    [0.85 + 0.15 * cloud, 0.90 + 0.10 * cloud, 0.90 + 0.10 * cloud]
                )
            if material == HIDE:
                tone *= np.array(
                    [0.85 + 0.15 * cloud, 0.78 + 0.20 * cloud, 0.77 + 0.19 * cloud]
                )
            if material == WOOL:
                tone *= np.array(
                    [0.83 + 0.17 * cloud, 0.86 + 0.14 * cloud, 0.82 + 0.16 * cloud]
                )
            g["c"].append((*np.clip(tone, 0, 1), 1.0))
        g["p"].extend(p)
        g["n"].extend(normals)
        g["f"].extend(f + used)
        self.metrics[label] = self.metrics.get(label, 0) + len(f)

    def ring(
        self, label, m, rows, bone, tint=(1.0, 1.0, 1.0), n=20, profile=None, cap=False
    ):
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

    def limb(
        self,
        label,
        m,
        start,
        end,
        sections,
        bone,
        tint=(1.0, 1.0, 1.0),
        n=12,
        profile=None,
        cap=False,
    ):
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

    def rivet(
        self, label, center, out, size, bone, m=BRASS, tint=(0.76, 0.70, 0.61), n=7
    ):
        """Low domed hammered rivet, broad enough to read but not a sparkling texture."""
        p = np.asarray(center)
        d = unit(out)
        u = (
            unit(np.cross([0, 1, 0], d))
            if abs(d[1]) < 0.96
            else np.array([1.0, 0.0, 0.0])
        )
        v = np.cross(u, d)
        rows = []
        for h, s in (
            [(-0.0008, 1.0), (0.0034, 0.0)]
            if size < 0.008
            else [(-0.0008, 1.0), (0.0019, 0.93), (0.0043, 0.0)]
        ):
            rows.append(
                [
                    p
                    + d * h
                    + size
                    * s
                    * (u * math.sin(2 * PI * i / n) + v * math.cos(2 * PI * i / n))
                    for i in range(n)
                ]
            )
        # u x d = v, equivalent to the limb basis.
        self.patch(label, m, rows, bone, tint, True)

    def ribbon(
        self,
        label,
        m,
        centres,
        width,
        bone,
        tint,
        front=1,
        axis=(1.0, 0.0, 0.0),
        raised=0.002,
    ):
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
            fields = {
                k: accessor(self.doc, self.src, a)
                for k, a in prim["attributes"].items()
            }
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
            g["c"].extend([[0.84, 0.86, 0.81, 1]] * len(u))
            g["f"].extend(ind.reshape(-1, 3) + ix)
            self.metrics["original grip glove"] = self.metrics.get(
                "original grip glove", 0
            ) + len(f)

    def attr(self, arr, ct, kind, extrema=False):
        a = np.ascontiguousarray(arr, dtype=DTYPES[ct]).reshape(-1, SIZES[kind])
        while len(self.buffer) % 4:
            self.buffer.append(0)
        self.views.append(
            {"buffer": 0, "byteOffset": len(self.buffer), "byteLength": a.nbytes}
        )
        self.buffer.extend(a.tobytes())
        d = {
            "bufferView": len(self.views) - 1,
            "componentType": ct,
            "count": len(a),
            "type": kind,
        }
        if extrema:
            d["min"] = a.min(0).tolist()
            d["max"] = a.max(0).tolist()
        self.acc.append(d)
        return len(self.acc) - 1

    def texture(self, doc, name, pixels):
        def chunk(tag, data):
            return (
                struct.pack(">I", len(data))
                + tag
                + data
                + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
            )

        pixels = np.ascontiguousarray(np.uint8(np.clip(pixels, 0, 255)))
        h, w = pixels.shape[:2]
        png = b"\x89PNG\r\n\x1a\n" + chunk(
            b"IHDR",
            struct.pack(">IIBBBBB", w, h, 8, 2 if pixels.ndim == 3 else 0, 0, 0, 0),
        )
        png += chunk(
            b"IDAT", zlib.compress(b"".join(b"\0" + r.tobytes() for r in pixels), 9)
        ) + chunk(b"IEND", b"")
        while len(self.buffer) % 4:
            self.buffer.append(0)
        offset = len(self.buffer)
        self.buffer.extend(png)
        self.views.append(dict(buffer=0, byteOffset=offset, byteLength=len(png)))
        image = len(doc.setdefault("images", []))
        doc["images"].append(
            dict(bufferView=len(self.views) - 1, mimeType="image/png", name=name)
        )
        tex = len(doc.setdefault("textures", []))
        doc["textures"].append(dict(source=image, sampler=0))
        return tex

    def grain_texture(self, doc, material, size=256):
        # Tileable original procedural yarn, pebbled leather and blue-grey
        # mill marks. Not a scan or a pixel from the user's example.
        yy, xx = np.indices((size, size))
        x = xx / size
        y = yy / size
        rng = np.random.default_rng(3105 + material * 31)

        def fbm():
            s = np.zeros_like(x)
            amp = 1.0
            for band in (2, 5, 11, 23, 49):
                ph = rng.random(4) * TAU
                s += amp * (
                    np.sin(TAU * (band * x + 2 * y) + ph[0])
                    + np.sin(TAU * (2 * x - band * y) + ph[1])
                    + np.cos(TAU * (band * y + 3 * x) + ph[2])
                )
                amp *= 0.63
            return s / np.std(s)

        field = fbm()
        if material == WOOL:
            phase = np.floor_divide(xx, 4) + np.floor_divide(yy, 4)
            warp = 0.5 + 0.5 * np.cos(TAU * xx / 4)
            weft = 0.5 + 0.5 * np.cos(TAU * yy / 4)
            weave = np.where(phase % 4 < 2, warp, weft)
            height = 0.52 * weave + 0.13 * field + 0.03 * rng.normal(0, 1, x.shape)
            value = 230 + 11 * field + 12 * weave + 2 * rng.normal(0, 1, x.shape)
            rgba_rough = 240 - 8 * weave - 3 * field
            nscale = 0.14
            title = "Ash_woven_twill"
        elif material == HIDE:
            fold = 0.5 + 0.5 * np.cos(
                TAU * (19 * x + 2 * y) + 0.4 * np.sin(TAU * 7 * y)
            )
            pores = 0.5 + 0.5 * np.sin(
                TAU * (31 * y - 24 * x) + 0.83 * np.cos(TAU * 7 * x)
            )
            valley = (
                0.5 + 0.5 * np.cos(TAU * (27 * x + 16 * y) + 1.2 * np.sin(TAU * 5 * y))
            ) ** 8
            height = 0.25 * fold + 0.23 * pores - 0.30 * valley + 0.06 * field
            value = 219 + 8 * field + 6 * fold - 10 * valley
            rgba_rough = 236 - 11 * pores - 6 * field
            nscale = 0.11
            title = "Waxed_charcoal_hide"
        else:
            scratch = 0.5 + 0.5 * np.sin(
                TAU * (37 * x + 2 * y) + 0.8 * np.cos(TAU * (3 * x - y))
            )
            pits = (np.sin(TAU * (21 * x - 33 * y)) * 0.5 + 0.5) ** 8
            height = 0.11 * field + 0.06 * scratch - 0.04 * pits
            value = (
                236
                + 6 * field
                + 4 * scratch
                - 8 * pits
                + 1.2 * rng.normal(0, 1, x.shape)
            )
            rgba_rough = 226 + 13 * field - 11 * scratch
            nscale = 0.035
            title = "Grey_forged_steel"

        # Exact neutral RGB albedo tint is deliberate: geometry/material base
        # colors remain coherent when the renderer's mip filters reduce them.
        Albedo = np.repeat(np.clip(value, 160, 255)[..., None], 3, axis=2)
        idx = self.texture(doc, title + "_albedo", Albedo)
        mat = doc["materials"][material]
        pbr = mat["pbrMetallicRoughness"]
        pbr["baseColorTexture"] = {"index": idx}
        rr = np.ones_like(x) * 255
        packed = np.stack((rr, np.clip(rgba_rough, 185, 255), rr), axis=-1)
        pbr["metallicRoughnessTexture"] = {
            "index": self.texture(doc, title + "_roughness", packed)
        }
        # Original fine tangent-space relief for each material. Integration
        # preserves this authored map on specialist steel; warrior is untouched.
        dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * nscale
        dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * nscale
        n = np.stack((-dx, -dy, np.ones_like(x)), axis=-1)
        n /= np.linalg.norm(n, axis=-1)[..., None]
        mat["normalTexture"] = {
            "index": self.texture(
                doc, title + "_normal", np.rint((n * 0.5 + 0.5) * 255)
            ),
            "scale": 0.40 if material == STEEL else 0.75,
        }

    def save(self, out):
        doc = copy.deepcopy(self.doc)
        self.views = []
        self.acc = []
        prims = []
        doc["asset"]["generator"] = (
            "Ascendancy | Hooded Ward | living crossbowman | original shell"
        )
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
                arr = (
                    np.rint(np.asarray(g[short]) * 255)
                    if key == "COLOR_0"
                    else g[short]
                )
                a[key] = self.attr(arr, ct, kind, key == "POSITION")
                if key == "COLOR_0":
                    self.acc[a[key]]["normalized"] = True
            prims.append(
                dict(
                    attributes=a, indices=self.attr(g["f"], 5123, "SCALAR"), material=m
                )
            )
        src_bind = accessor(
            self.doc, self.src, self.doc["skins"][0]["inverseBindMatrices"]
        )
        doc["skins"][0]["inverseBindMatrices"] = self.attr(src_bind, 5126, "MAT4")
        doc["meshes"][0]["primitives"] = prims
        # Names of six roles stay compatible with living_armor_model's wake/weather code.
        for m, (col, met, rough) in {
            # Moss wool, caramel hide and copper (28/12): in the first greys she was a dark shape at fighting
            # distance, and could be taken for the assassin.
            STEEL: ((0.300, 0.315, 0.300), 0.77, 0.58),
            BRASS: ((0.560, 0.290, 0.110), 0.73, 0.54),
            HIDE: ((0.250, 0.125, 0.052), 0.02, 0.75),
            WOOL: ((0.098, 0.142, 0.062), 0.0, 0.91),
        }.items():
            mat = doc["materials"][m]
            mat["pbrMetallicRoughness"] = dict(
                baseColorFactor=[*col, 1.0], metallicFactor=met, roughnessFactor=rough
            )
        doc["samplers"] = [
            dict(magFilter=9729, minFilter=9987, wrapS=10497, wrapT=10497)
        ]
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


# Shared construction language: cold blue-grey forged facets, broad charcoal
# ash cloth and thin pale polished edges. No saturated old moss brigandine.
TAU = 2 * PI
IRON = np.array([0.83, 0.86, 0.88])
EDGE = np.array([0.88, 0.9, 0.84])
OXIDE = np.array([0.60, 0.65, 0.65])
ASH = np.array([0.86, 0.88, 0.84])
CLOAK = np.array([0.57, 0.61, 0.58])
BIND = np.array([0.53, 0.57, 0.52])
LEATHER = np.array([0.79, 0.81, 0.76])
SHADOW = np.array([0.42, 0.46, 0.43])
FIT = np.array(
    [
        [1.025, 0.164, 0.118, -0.018],
        [1.078, 0.168, 0.120, -0.016],
        [1.113, 0.160, 0.107, -0.017],
        [1.174, 0.172, 0.122, -0.012],
        [1.242, 0.186, 0.135, -0.003],
        [1.306, 0.202, 0.141, 0.001],
        [1.378, 0.207, 0.143, -0.004],
        [1.437, 0.208, 0.128, -0.012],
        [1.484, 0.181, 0.102, -0.022],
        [1.528, 0.111, 0.084, -0.025],
    ]
)


def sign(a, p):
    return math.copysign(abs(a) ** p, a)


def fit(y, a, pad=0, fold=0):
    wx, rz, zc = [float(np.interp(y, FIT[:, 0], FIT[:, i])) for i in (1, 2, 3)]
    sn, cs = math.sin(a), math.cos(a)
    side = max(0, (y - 1.339) / 0.189) ** 1.9 * 0.115 * abs(sn) ** 3.5
    # The stock seat across the right pectoral is carved back instead of a
    # big protruding armoured chest. The left side is fully shaped.
    seat = (
        max(0, -sn) ** 1.5 * max(0, cs) ** 0.8 * math.exp(-(((y - 1.339) / 0.095) ** 2))
    )
    xx = (wx + pad + fold) * sign(sn, 0.89) + 0.031 * seat
    zz = zc + (rz + pad + fold) * sign(cs, 0.86) - 0.043 * seat
    yy = y - side - 0.018 * max(0, cs) ** 6 * max(0, (y - 1.4) / 0.128) ** 1.5
    return np.array([xx, yy, zz])


def folded_hose(h):
    # Every row is in the actual upper-body proportions, with tailored
    # waist/armscye. Broad longitudinal bellows catch light below chest.
    n = 72
    angles = np.arange(n) * TAU / n
    levels = [
        1.027,
        1.068,
        1.115,
        1.164,
        1.215,
        1.265,
        1.321,
        1.381,
        1.435,
        1.485,
        1.528,
    ]
    rows = []
    for y in levels:
        g = []
        for a in angles:
            rib = 0.0071 * (0.23 + 0.77 * math.cos(a * n / 4)) + 0.0015 * math.cos(
                a * 3 + 0.3
            ) * math.sin((y - 1.01) * 16)
            rib *= 1 - 0.6 * max(0, (y - 1.42) / 0.11)
            g.append(fit(y, a, fold=rib))
        rows.append(g)
    h.patch(
        "tailored ribbed aketon",
        WOOL,
        rows,
        trunk,
        lambda p, j, k: ASH
        * (0.53 + 0.25 * math.cos(angles[k] * n / 4) + 0.06 * math.sin(j * 0.62)),
        True,
    )
    for a in (-1.19, 1.21, 2.56, -2.49):
        rr = []
        for y in levels:
            rr.append([fit(y, a + v, 0.0045) for v in (-0.02, -0.015, 0.015, 0.02)])
        h.patch(
            "doublet chorded tailoring",
            HIDE,
            rr,
            trunk,
            lambda p, j, k: BIND * [0.73, 1, 0.95, 0.65][k],
        )


def border_loop(
    h, label, mat, points, outward, bone, tint=EDGE, width=0.0038, depth=0.003
):
    """Three-dimensional folded narrow lip, instead of tessellated decals.
    outward is the normal direction; widths follow the local edge tangent."""
    P = np.asarray(points)
    normal = unit(outward)
    strip = []
    for i, p in enumerate(P):
        d = unit(P[min(i + 1, len(P) - 1)] - P[max(0, i - 1)])
        b = unit(np.cross(d, normal))
        strip.append(
            [
                p + b * sg * width + normal * lift
                for sg, lift in [(-1, 0), (-0.67, depth), (0.60, depth), (1, 0)]
            ]
        )
    h.patch(
        label,
        mat,
        strip,
        bone,
        lambda p, j, k: np.asarray(tint) * [0.60, 0.95, 1.0, 0.65][k],
        reverse=True,
    )


def cuirass(h):
    # The first design read as a continuous rounded bib. This version
    # actually forges two distinct hard-edged wing plates with a centre
    # seam. Their contours are specified in chest coordinates (around, up),
    # then fitted to the rig; every outline corner is cut and chamfered.
    # The lower laminar shell makes the larger second V visible.
    ANG = np.linspace(-1.57, 1.57, 45)
    shell = []

    def lower_lo(a):
        return float(
            np.interp(
                abs(a),
                [0, 0.09, 0.43, 0.89, 1.23, 1.57],
                [1.266, 1.255, 1.221, 1.185, 1.184, 1.202],
            )
        )

    for j, t in enumerate((0, 0.04, 0.10, 0.17, 0.32, 0.56, 0.80, 0.95, 1.0)):
        rr = []
        for a in ANG:
            y = lower_lo(a) * (1 - t) + (1.397 - 0.032 * abs(math.sin(a))) * t
            p = fit(y, a, 0.011 + 0.007 * math.sin(PI * t))
            # Shallow forged edge; stock seat remains pared back.
            p[2] -= 0.004 * max(0, -math.sin(a)) * max(0, math.cos(a))
            rr.append(p)
        shell.append(rr)
    h.patch(
        "lower shaped chevron breastplate shell",
        STEEL,
        shell,
        trunk,
        lambda p, j, k: IRON
        * 0.87
        * [0.52, 1.08, 0.92, 0.86, 0.83, 0.88, 0.91, 0.96, 0.59][j],
    )
    lip = np.array(shell[0])
    inside = lip.copy()
    inside[:, 1] += 0.005
    inside[:, 2] -= 0.005
    bent = lip.copy()
    bent[:, 2] += 0.0035
    h.patch(
        "lower roll of chevron steel",
        STEEL,
        [inside, bent, lip],
        trunk,
        lambda p, j, k: IRON * [0.48, 1.16, 0.73][j],
    )
    # Upper plates individually formed, but structured in a curvilinear
    # quad grid from hem to neckline. No radial fan or implausible creased
    # triangles across the broad forged plane.
    U = np.array(
        sorted(
            set(np.linspace(0.015, 1.480, 27))
            | {
                0.035,
                0.065,
                0.109,
                0.270,
                0.390,
                0.596,
                0.834,
                0.854,
                0.950,
                1.146,
                1.324,
                1.414,
                1.450,
            }
        )
    )

    def bottom(a):
        return float(
            np.interp(
                a,
                [0.015, 0.109, 0.391, 0.854, 1.146, 1.480],
                [1.326, 1.314, 1.286, 1.244, 1.278, 1.332],
            )
        )

    def top(a):
        return float(
            np.interp(
                a,
                [0.015, 0.270, 0.595, 0.950, 1.324, 1.480],
                [1.481, 1.487, 1.483, 1.434, 1.386, 1.374],
            )
        )

    T = np.array(
        [0, 0.021, 0.049, 0.082, 0.145, 0.27, 0.44, 0.62, 0.78, 0.89, 0.936, 0.970, 1.0]
    )
    for s in (-1, 1):
        line = []

        def wing(t, u, extra=0):
            a = u
            # A bit of chamfer in outline's four corners, leaving V shape
            # and the broad side legible from the camera. Full plate fits
            # inside the already-tested radius along the right stock.
            corner = 1 - min(t, 1 - t) * 12
            if corner > 0:
                if u < 0.22:
                    a += 0.018 * corner * (1 - (u - 0.015) / 0.205)
                if u > 1.30:
                    a -= 0.019 * corner * ((u - 1.30) / 0.18)
            y = bottom(a) * (1 - t) + top(a) * t
            side = min((a - 0.015) / 1.465, (1.480 - a) / 1.465)
            dist = max(0, min(t, 1 - t, side))
            trim = 0.0032 * math.exp(
                -(((dist - 0.054) / 0.023) ** 2)
            ) - 0.0030 * math.exp(-((dist / 0.018) ** 2))
            pad = (
                0.016
                + 0.005 * math.sin(PI * t) * math.sin(PI * max(0, (a - 0.015) / 1.465))
                + trim
                + extra
            )
            p = fit(y, a * s, pad)
            p[2] -= 0.010 * max(0, -math.sin(a * s)) ** 1.3 * max(0, math.cos(a)) ** 1.1
            return p, dist

        for t in T:
            rr = [wing(t, a)[0] for a in U]
            line.append(rr if s > 0 else rr[::-1])

        def color(p, j, k):
            a = U[k if s > 0 else len(U) - 1 - k]
            d = max(0, min(T[j], 1 - T[j], (a - 0.015) / 1.465, (1.480 - a) / 1.465))
            # Thin crisp ridge and recessed line around broad blue-grey
            # panel. Interior uniform; no circular stamped tint gradient.
            v = (
                0.93
                + 0.21 * math.exp(-(((d - 0.045) / 0.025) ** 2))
                - 0.22 * math.exp(-((d / 0.016) ** 2))
            )
            return IRON * v

        h.patch(
            "structured left shaped wing" if s > 0 else "structured right shaped wing",
            STEEL,
            line,
            trunk,
            color,
        )
        # Lower rolled bevel continuous from sternum to outside corner.
        edge = np.array(line[0])
        roll = edge.copy()
        roll[:, 2] += 0.0038
        behind = roll.copy()
        behind[:, 1] += 0.004
        behind[:, 2] -= 0.008
        h.patch(
            "solid rolled wing lower bevel",
            STEEL,
            [behind, roll, edge],
            trunk,
            lambda p, j, k: IRON * [0.45, 1.07, 0.76][j],
        )
        # Polished rolled edge tracing the sharply descending wing border.
        # It is a physical bevel: dark undercut, thin bright crest, then
        # turned edge. The profile follows the same authored wing function.
        band = []
        for t, lift in ((0.022, 0.0012), (0.040, 0.005), (0.064, 0.0017)):
            r = [wing(t, a, lift)[0] for a in U]
            band.append(r if s > 0 else r[::-1])
        h.patch(
            "bright metal raised lower chevron tracing",
            BRASS,
            band,
            trunk,
            lambda p, j, k: EDGE * 0.87 * [0.67, 1.0, 0.65][j],
        )
        for u0 in (0.047, 1.432):
            row = []
            for t in T[1:-1]:
                values = [
                    wing(t, u0 + d, ex)[0]
                    for d, ex in [(-0.017, 0.001), (0.0, 0.004), (0.017, 0.0012)]
                ]
                row.append(values)
            h.patch(
                "curved side rolled border of wing",
                BRASS,
                row,
                trunk,
                lambda p, j, k: EDGE * 0.87 * [0.56, 1, 0.65][k],
                reverse=s < 0,
            )
        # The neck-facing edge is slimmer, beneath the cowl fabric.
        band = []
        for t, lift in ((0.945, 0.001), (0.964, 0.0036), (0.984, 0.001)):
            r = [wing(t, a, lift)[0] for a in U]
            band.append(r if s > 0 else r[::-1])
        h.patch(
            "narrow polished neckline edge",
            BRASS,
            band,
            trunk,
            lambda p, j, k: EDGE * 0.90 * [0.60, 0.91, 0.55][j],
        )
        # Two discreet locking rivets are fixed in the actual overlapping
        # plane inside the plate, not at floating decals.
        for u in (0.47, 1.11):
            q, d = wing(0.142, u, 0.002)
            h.rivet(
                "upper wing fastening",
                q,
                [0.37 * s, 0, 0.92],
                0.0057,
                trunk,
                BRASS,
                EDGE,
                n=7,
            )
        # Crisp near-perimeter groove following the same cut; generated
        # structural shape as visible in the supplied V armor example.
        for side in (-1, 1):
            a = 0.060 if side < 0 else 1.423
            r = []
            for t in (0.057, 0.10, 0.22, 0.42, 0.65, 0.81, 0.90, 0.945):
                r.append([wing(t, a + d, 0.0012)[0] for d in (-0.014, 0.0, 0.014)])
            h.patch(
                "shallow chased wing side crease",
                STEEL,
                r,
                trunk,
                lambda p, j, k: IRON * [0.54, 0.90, 1.09][k],
                reverse=(s > 0) == (side > 0),
            )
    # Short sternum fastening ridge. The two halves meet narrowly and their
    # bevels slope away: reinforcement is hammered, not a long plastic tube.
    stem = []
    for y in (1.325, 1.344, 1.377, 1.414, 1.454, 1.479):
        q = fit(y, 0, 0.019)
        stem.append(
            [
                q + [-0.007, 0, -0.001],
                q + [-0.003, 0, 0.002],
                q + [0, 0, 0.004],
                q + [0.003, 0, 0.002],
                q + [0.007, 0, -0.001],
            ]
        )
    h.patch(
        "sternum raised lap fastening",
        STEEL,
        stem,
        trunk,
        lambda p, j, k: IRON * [0.46, 0.82, 1.0, 0.82, 0.46][k],
    )
    # A fitted rear half-plate follows the actual scapula and exposed hip.
    # The single diagonal sling runs across it, secured by two attachment tabs.
    aa = np.linspace(1.56, TAU - 1.56, 29)
    rows = []
    for j, t in enumerate((0, 0.045, 0.14, 0.4, 0.66, 0.85, 0.95, 1)):
        rr = []
        for a in aa:
            co = math.cos(a)
            si = math.sin(a)
            lo = 1.208 + 0.054 * abs(si) ** 1.7
            hi = 1.483 - 0.042 * max(-co, 0) ** 5 - 0.116 * abs(si) ** 2
            y = lo * (1 - t) + hi * t
            rr.append(fit(y, a, 0.015 + 0.012 * math.sin(PI * t)))
        rows.append(rr)
    h.patch(
        "sculpted backplates",
        STEEL,
        rows,
        trunk,
        lambda p, j, k: IRON * [0.52, 1, 0.91, 0.75, 0.82, 0.91, 1, 0.6][j],
    )
    rr = []
    for j, row in enumerate(rows):
        a = np.array(row)
        v = a[len(a) // 2].copy()
        v[2] -= 0.004
        rr.append([v + [-0.004, 0, 0.003], v, v + [0.004, 0, 0.003]])
    h.patch("raised medial crease of backplate", STEEL, rr, trunk, EDGE, reverse=True)


def belt_and_sling(h):
    angles = np.arange(48) * TAU / 48
    for label, y1, y2, pad in [
        ("wide embossed waist cinch", 1.071, 1.129, 0.009),
        ("under suspension cinch", 1.047, 1.082, 0.012),
    ]:
        rows = [
            [fit(y, a, pad + lift) for a in angles]
            for y, lift in [(y1, 0), (y1 + 0.004, 0.003), (y2 - 0.006, 0.003), (y2, 0)]
        ]
        h.patch(
            label,
            HIDE,
            rows,
            trunk,
            lambda p, j, k: LEATHER * [0.55, 1, 0.94, 0.61][j],
            True,
        )
    # Actual framed buckle, rounded corners with metal cross-section.
    # It stands on a doubled leather belt with two stitched keepers.
    c = fit(1.099, 0.01, 0.016)
    outline = []
    for cx0, cy0, ph in (
        (0.026, 0.016, 0),
        (-0.026, 0.016, PI / 2),
        (-0.026, -0.016, PI),
        (0.026, -0.016, 3 * PI / 2),
    ):
        for t in np.linspace(0, PI / 2, 6, endpoint=False):
            outline.append(
                np.array(
                    [cx0 + 0.010 * math.cos(ph + t), cy0 + 0.009 * math.sin(ph + t)]
                )
            )
    # Orientation sequence clockwise around the frame gives a closed
    # rounded rectangular ring, with chamfered front & return sides.
    A = np.array(outline)
    rows = []
    for scale, d in (
        (0.78, 0.000),
        (0.78, 0.005),
        (1.0, 0.006),
        (1.04, 0.003),
        (1.04, -0.003),
        (1.0, -0.006),
        (0.78, -0.006),
    ):
        row = [c + np.array([xy[0] * scale, xy[1] * scale, d]) for xy in A]
        rows.append(row)
    h.patch(
        "cast and chamfered open waist buckle",
        BRASS,
        rows,
        trunk,
        lambda p, j, k: EDGE * [0.46, 0.86, 1.04, 0.81, 0.59, 0.45, 0.35][j],
        True,
        reverse=True,
    )
    # The pin is round and projects out from the left hinge over belt.
    h.limb(
        "forged buckle pin",
        BRASS,
        c + [-0.027, 0, 0.008],
        c + [0.018, -0.002, 0.009],
        ((0, 0.0028, 0.0027), (1, 0.0022, 0.0022)),
        trunk,
        EDGE,
        n=8,
        cap=True,
    )
    # Shaped tip of fastening strap, with actual stud and subtle bevel.
    p = np.array([0.042, 1.088, 0.131])
    q = np.array([0.051, 1.015, 0.126])
    r = np.array([0.061, 0.960, 0.130])
    arr = []
    for t in (0, 0.10, 0.36, 0.67, 0.93, 1):
        pt = (1 - t) ** 2 * r + 2 * (1 - t) * t * q + t * t * p
        hw = (0.019 + 0.003 * math.sin(PI * t)) * (0.74 + 0.26 * min(1, t / 0.14))
        arr.append(
            [
                pt + [-hw, 0, 0],
                pt + [-hw * 0.80, 0, 0.002],
                pt + [hw * 0.79, 0, 0.002],
                pt + [hw, 0, 0],
            ]
        )
    h.patch(
        "folded taper of waist keeper",
        HIDE,
        arr,
        trunk,
        lambda p, j, k: LEATHER * [0.55, 0.91, 0.95, 0.58][k],
    )
    for i in range(3):
        t = 0.28 + 0.20 * i
        pt = (1 - t) ** 2 * r + 2 * (1 - t) * t * q + t * t * p
        h.rivet(
            "small dark punched keeper marks",
            pt + [0, 0, 0.002],
            [0, 0, 1],
            0.0031,
            trunk,
            HIDE,
            BIND,
            n=6,
        )
    for a in (-0.42, 0.36, 0.65, -1.96):
        rows = [
            [fit(y, a + dd, 0.017) for dd in (-0.024, -0.017, 0.017, 0.024)]
            for y in (1.069, 1.075, 1.125, 1.131)
        ]
        h.patch(
            "stitched waist keepers",
            HIDE,
            rows,
            trunk,
            lambda p, j, k: LEATHER * [0.50, 0.96, 1, 0.56][k],
        )
    # Continuous stitching on front belt edge and subtle pin holes visible
    # at inspection distance. Do not model thousands of individual stitches.
    for y in (1.081, 1.119):
        rr = [
            [fit(y + d, a, 0.0128) for a in np.linspace(-1.50, 1.50, 25)]
            for d in (-0.0011, 0.0011)
        ]
        h.patch("edge thread of waist belt", HIDE, rr, trunk, LEATHER * 0.70)
    # Sling largely on back and shoulder rather than a tan line across the V.
    front = []
    rear = []
    for t in np.linspace(0, 1, 24):
        y = 1.105 + t * 0.388
        a = -1.52 + 0.44 * t
        p = fit(y, a, 0.019)
        q = fit(y, PI - (1.32 * (1 - t) - 0.96 * t), 0.033)
        front.append(p)
        rear.append(q)
    h.ribbon(
        "narrow front quiver sling",
        HIDE,
        front,
        0.013,
        trunk,
        LEATHER,
        axis=lambda i, p: (
            math.cos(-1.52 + 0.44 * i / 23),
            0.42,
            -math.sin(-1.52 + 0.44 * i / 23),
        ),
    )
    h.ribbon(
        "load-bearing back quiver sling",
        HIDE,
        rear,
        0.026,
        trunk,
        LEATHER,
        front=-1,
        axis=lambda i, p: (
            math.cos(1.32 * (1 - i / 23) - 0.96 * i / 23),
            0.52,
            math.sin(1.32 * (1 - i / 23) - 0.96 * i / 23),
        ),
    )
    # Neck of strap bridges cloth over the same shoulder; no isolated band.
    P = np.array(front[-1])
    R = np.array(rear[-1])
    strip = []
    for t in np.linspace(0, 1, 10):
        p = (
            (1 - t) * P
            + t * R
            + [-0.012 * math.sin(PI * t), 0.018 * math.sin(PI * t), 0]
        )
        strip.append([p + [-0.017, 0, 0], p + [0.017, 0, 0]])
    h.patch("over-collar suspension bridge", HIDE, strip, trunk, LEATHER)


def hood(h):
    # A cloth hood shaped in the head's actual skeleton coordinates. The
    # hood begins with a real oval open face; recedes into the back crown.
    # All the biased folds are deliberately textile-like, not a round sallet.
    # Rows have variable angular opening, independent cheek and brow levels.
    sec = [
        (1.590, 0.103, 0.112, -0.014, 1.06),
        (1.610, 0.118, 0.125, -0.010, 0.96),
        (1.634, 0.126, 0.133, -0.007, 0.91),
        (1.663, 0.128, 0.130, -0.009, 0.86),
        (1.696, 0.134, 0.139, -0.009, 0.77),
        (1.729, 0.137, 0.145, -0.016, 0.67),
        (1.761, 0.132, 0.146, -0.010, 0.52),
        (1.785, 0.118, 0.138, -0.017, 0.32),
        (1.805, 0.102, 0.118, -0.024, 0.0),
        (1.827, 0.080, 0.104, -0.028, 0.0),
        (1.847, 0.052, 0.073, -0.042, 0.0),
        (1.859, 0.022, 0.041, -0.046, 0.0),
        (1.864, 0.004, 0.012, -0.046, 0.0),
    ]

    def clothpoint(j, t):
        y, rx, rz, zc, gap = sec[j]
        a = gap + (TAU - 2 * gap) * t
        sn, co = math.sin(a), math.cos(a)
        f = max(0, co)
        back = max(0, -co)
        right = max(0, -sn)
        # Gentle ridges descending from a pinched brow apex and folding
        # around the two sides. Deep enough to cast actual geometry shadows.
        env = (math.sin(PI * (j + 0.6) / len(sec))) ** 0.7
        wrinkle = (
            (0.0065 * math.cos(5 * a + 0.22 * j) + 0.0039 * math.sin(10 * a - 0.43 * j))
            * env
            * (0.42 + 0.58 * (1 - f**4))
        )
        wrinkle += (
            0.009
            * math.exp(-(((a - 0.98 - 0.07 * j) / 0.39) ** 2))
            * math.sin(PI * j / 13)
        )
        wrinkle -= (
            0.006
            * math.exp(-(((a - 1.40 - 0.055 * j) / 0.31) ** 2))
            * math.sin(PI * j / 13)
        )
        y += 0.0095 * math.sin(a - 0.2) * math.sin(PI * j / 13) - 0.012 * math.sin(
            3 * a
        ) * max(0, 1 - j / 7)
        xx = (rx + wrinkle) * sign(sn, 0.93)
        zz = zc + (rz + wrinkle) * sign(co, 0.89)
        # Low swept stock side, retained shadow opening; actual shot stock
        # passes the jaw. Here taper the front RIGHT edge rather than make
        # all sides into a floppy cowboy hood.
        zz -= 0.028 * right**1.4 * f * math.exp(-(((y - 1.674) / 0.087) ** 2))
        zz += (
            0.047
            * back**1.06
            * (0.55 + 0.45 * right)
            * math.exp(-(((y - 1.774) / 0.135) ** 2))
        )
        if j <= 2:
            # Draped tails descend into cowl and widen slightly down the back.
            y -= 0.014 * back**1.5
            xx *= 1 - 0.025 * max(0, co)
        return np.array([xx, y, zz])

    grid = [[clothpoint(j, t) for t in np.linspace(0, 1, 37)] for j in range(len(sec))]
    h.patch(
        "draped open charcoal hood",
        WOOL,
        grid,
        "Head",
        lambda p, j, k: ASH
        * (0.81 + 0.11 * math.cos(k * 0.51 + j * 0.20) + 0.05 * math.sin(j * 0.74)),
    )
    h.patch(
        "closed hood crown",
        WOOL,
        [grid[-1], np.tile([0, 1.865, -0.046], (37, 1))],
        "Head",
        ASH,
    )

    def hoodneck(p):
        q = float(np.clip((p[1] - 1.528) / 0.075, 0, 1))
        return {"Head": q, "neck_01": 1 - q}

    drape = []
    for t in (1.0, 0.85, 0.50, 0.0):
        row = []
        for a in np.linspace(1.20, TAU - 1.20, 32):
            sn, cs = math.sin(a), math.cos(a)
            y = 1.612 - 0.080 * t - 0.008 * max(0, -cs)
            x = (0.111 + 0.012 * t) * sn
            z = -0.026 + (0.109 + 0.013 * t) * cs + 0.039 * max(0, -sn) * max(0, -cs)
            row.append([x, y, z])
        drape.append(row)
    h.patch(
        "hood tail connecting to shoulder wrap", WOOL, drape, (hoodneck,), ASH * 0.77
    )

    # The hood is cut from two broad pieces with diagonal tailoring seams
    # descending from crown toward side, and one recessed pleat at neck.
    for side in (-1, 1):
        patch = []
        for j in range(1, len(sec) - 1):
            t0 = 0.237 + 0.0135 * j
            if side < 0:
                t0 = 1 - t0
            row = []
            for d, lift in (
                (-0.0062, 0),
                (-0.0029, 0.0017),
                (0.0029, 0.0021),
                (0.0062, 0),
            ):
                v = clothpoint(j, t0 + d)
                rad = unit([v[0], 0.3 * (v[1] - 1.72), v[2] + 0.014])
                row.append(v + rad * lift)
            patch.append(row)
        h.patch(
            "side tailored hood seam",
            WOOL,
            patch,
            "Head",
            lambda p, j, k: ASH * [0.59, 0.93, 1.02, 0.64][k],
        )
    # Back flatlocked seam follows crown and drops onto the nape. A single
    # center sewing line is more convincing than random glowing trim.
    for shift in (-0.020, 0.020):
        rows = []
        for j in range(0, len(sec) - 1):
            t = 0.5 + shift
            row = [clothpoint(j, t + d) for d in (-0.003, -0.001, 0.001, 0.003)]
            row = [p + np.array([0, 0.0007, -0.001]) for p in row]
            rows.append(row)
        h.patch(
            "hood double flatlock seam",
            WOOL,
            rows,
            "Head",
            lambda p, j, k: CLOAK * [0.73, 0.95, 1.12, 0.70][k],
        )
    # Folded face opening, true thickness and stitched return. Use a separate
    # interior cloth facing so the dark hollow is legible rather than grey.
    edge = (
        [grid[j][0] for j in range(8)]
        + [grid[7][-1]]
        + [grid[j][-1] for j in range(6, -1, -1)]
    )
    # Top connects through row 8 aperture, where both opening sides converge.
    edge = [grid[j][0] for j in range(9)] + [grid[j][-1] for j in range(7, -1, -1)]
    er = []
    lining = []
    for p in edge:
        p = np.asarray(p)
        rad = unit(np.array([p[0], 0.18 * (p[1] - 1.70), p[2] + 0.014]))
        inner = p - rad * 0.008 + [0, 0, -0.004]
        lip = p + rad * 0.0042 + [0, 0, 0.0014]
        er.append([inner, p, lip, p + [0, 0, -0.005]])
        lining.append(
            [
                inner,
                inner - rad * 0.010 + [0, 0, -0.016],
                inner - rad * 0.014 + [0, 0, -0.037],
            ]
        )
    # Face perimeter turns across the interior; lining uses material's
    # two-sided base for cloth. Pinned head weights, no neck collision.
    h.patch(
        "hood rolled face binding",
        WOOL,
        er,
        "Head",
        lambda p, j, k: ASH * [0.45, 0.83, 1.08, 0.64][k],
        reverse=True,
    )
    h.patch("hood recessed cloth lining", WOOL, lining, "Head", SHADOW)
    seam = []
    for p in edge:
        p = np.asarray(p)
        rad = unit(np.array([p[0], 0.30 * (p[1] - 1.70), p[2] + 0.014]))
        mid = p + rad * 0.006
        seam.append([mid + [0, 0, -0.004], mid + [0, 0, -0.002], mid + [0, 0, 0.001]])
    h.patch("cloth folded outer seam at face", WOOL, seam, "Head", ASH * 0.82)
    # Alternating tiny angled stitches over the heavy seam, at intervals
    # large enough to be present in a portrait but not bright rivet dots.
    # Broad hem stitching set inside the folded binding; alternating
    # dyed seams in a continuous strip read even without floating triangles.
    # Tiny stitch detail is supplied by fabric albedo and normal tile.
    # Hollow ocular cavity. Visible eyes float well behind the aperture,
    # as prescribed for living armor (no copied human face).
    aa = np.linspace(-1.2, 1.2, 22)
    h.patch(
        "void within eye opening",
        VOID,
        [
            [[0.104 * math.sin(a), y, -0.008 + 0.094 * math.cos(a)] for a in aa]
            for y in (1.679, 1.717, 1.763, 1.786)
        ],
        "Head",
    )
    # Small dark metal/burnished leather upper face rim under hood. Reference
    # has dark eyes and masked lower face; keep only the gaze as magical glow.
    for s in (-1, 1):
        # Eyes slightly hooded, in shadow, centered around actual original
        # rest-space ocular position rather than the outer brow geometry.
        c = np.array([s * 0.040, 1.720, 0.096])
        uu = np.array([s, 0, -0.22])
        uu = unit(uu)
        lows = [
            c + uu * x - [0, y, 0]
            for x, y in [
                (-0.014, 0.0008),
                (-0.007, 0.004),
                (0.005, 0.0042),
                (0.016, 0.001),
            ]
        ]
        ups = [
            c + uu * x + [0, y, 0]
            for x, y in [
                (-0.014, 0.001),
                (-0.006, 0.0038),
                (0.005, 0.0048),
                (0.016, 0.001),
            ]
        ]
        h.patch("glow hidden behind cloth", EYES, [lows, ups], "Head", reverse=s < 0)
        # The mask has two little diagonal cloth creases above nose.
    # Shaped face wrap, not a metal muzzle. Its front ridge goes under nose
    # and wraps diagonally down toward the lower hood/neck without a flat box.
    radius = [
        (1.583, 0.077, 0.084, 0.003),
        (1.613, 0.088, 0.106, 0.004),
        (1.634, 0.095, 0.114, 0.007),
        (1.653, 0.100, 0.117, 0.012),
        (1.675, 0.101, 0.113, 0.015),
        (1.697, 0.105, 0.112, 0.017),
        (1.706, 0.105, 0.111, 0.014),
    ]

    def maskpoint(j, a):
        y, rx, rz, lift = radius[j]
        sn, co = math.sin(a), math.cos(a)
        front = max(0, co)
        xx = rx * sn
        zz = (
            -0.014
            + rz * co
            + 0.0044 * math.sin(j * 1.8 + a * 3.2)
            + 0.002 * math.cos(2.0 * a + j * 1.7)
        )
        yy = (
            y
            + lift * front**5
            - 0.014 * sn * (0.58 + 0.42 * j / 6)
            + 0.0035 * math.sin(5 * a + j * 0.7)
        )
        zz += 0.012 * math.exp(-((a / 0.31) ** 2)) * max(0, 1 - abs(y - 1.675) / 0.056)
        zz -= 0.028 * max(0, -sn) ** 1.2 * front**1.5
        return np.array([xx, yy, zz])

    aa = np.linspace(-1.68, 1.70, 27)
    rows = [[maskpoint(j, a) for a in aa] for j in range(len(radius))]
    h.patch(
        "fitted diagonal wrap mask",
        WOOL,
        rows,
        "Head",
        lambda p, j, k: ASH * [0.48, 0.57, 0.62, 0.66, 0.73, 0.58, 0.51][j],
    )
    # Two restrained fabric planes edged at the opening, not huge armored mouth.
    for j in (2, 5):
        strip = []
        for a in aa:
            v = maskpoint(j, a)
            radial = unit([v[0], 0, v[2] + 0.014])
            strip.append(
                [
                    v + [0, -0.0038, 0],
                    v + radial * 0.0025 + [0, 0.0005, 0],
                    v + [0, 0.004, 0],
                ]
            )
        h.patch("face wrap folded edge", WOOL, strip, "Head", CLOAK, reverse=True)

    # A tucked cowl under the hood. Original creature has an empty neck, so
    # a genuine cloth collar has a recessed inner ring behind it. The cowl
    # fold broadens toward the shoulders with fabric weighting, not head-only.
    def neckw(p):
        q = np.clip((p[1] - 1.49) / 0.12, 0, 1)
        return {"spine_03": float(1 - q), "neck_01": float(q)}

    n = 36
    aa = np.arange(n) * TAU / n
    h.ring(
        "interior throat cloth",
        WOOL,
        [
            (1.480, 0.108, 0.095, 0, -0.025),
            (1.536, 0.076, 0.074, 0, -0.025),
            (1.591, 0.077, 0.076, 0, -0.018),
            (1.625, 0.069, 0.069, 0, -0.017),
        ],
        (neckw,),
        SHADOW,
        n=28,
    )
    for k, (j0, j1, r0, r1) in enumerate(
        [(1.490, 1.549, 0.187, 0.103), (1.515, 1.577, 0.137, 0.088)]
    ):
        rows = []
        for it, t in enumerate((0, 0.07, 0.27, 0.55, 0.82, 0.96, 1)):
            rr = []
            for a in aa:
                sn, co = math.sin(a), math.cos(a)
                f = max(0, co)
                cascade = (
                    -0.041 * f**2
                    + 0.005 * math.sin(a)
                    + 0.007 * math.sin(a * 3 + k * 0.8 + t * 0.9)
                )
                y = j0 * (1 - t) + j1 * t + cascade
                r = (1 - t) * r0 + t * r1 + (0.008 + 0.002 * k) * math.sin(PI * t)
                xx = r * sn
                zz = (
                    -0.026
                    + (r * 0.69 + 0.008 * max(0, co)) * co
                    - 0.028 * max(0, -sn) * f
                )
                rr.append([xx, y, zz])
            rows.append(rr)
        h.patch(
            "cowl tucked around clavicles",
            WOOL,
            rows,
            (neckw,),
            lambda p, j, col: ASH
            * [0.38, 0.67, 0.84, 0.91, 0.84, 0.63, 0.45][j]
            * (0.91 + 0.09 * math.cos(col * 0.32 - k)),
            True,
        )


def arms(h):
    for s, side in ((1, "l"), (-1, "r")):
        up = "upperarm_" + side
        fore = "lowerarm_" + side
        clav = "clavicle_" + side

        def bone(x):
            return {up: float(x), clav: float(1 - x)}

        # Under-pauldron quilted cloth. Hidden air at the elbow belongs
        # to the living-armor construction, but the sleeve hangs down
        # into a small flexible joint instead of floating cuffs.
        start = [s * 0.193, 1.456, -0.065]
        end = [s * 0.443, 1.456, -0.073]
        cross = [
            (0.02, 0.061, 0.068),
            (0.11, 0.080, 0.084),
            (0.22, 0.081, 0.084),
            (0.38, 0.077, 0.079),
            (0.58, 0.066, 0.071),
            (0.77, 0.051, 0.060),
            (0.91, 0.044, 0.050),
            (1.01, 0.039, 0.045),
        ]

        def cloth_fold(j, a, p):
            z = p.copy()
            f = (
                0.95
                + 0.04 * math.cos(8 * a + 0.74 * j)
                + 0.02 * math.cos(a * 3 - j * 0.51)
            )
            z[1] = 1.456 + (p[1] - 1.456) * f
            z[2] = -0.069 + (p[2] + 0.069) * f
            return z

        scale = 0.72 if s == 1 else 0.59
        cross = [
            (t * scale, ry * (0.69 if s > 0 else 0.57), rz * (0.76 if s > 0 else 0.62))
            for t, ry, rz in cross
        ]
        h.limb(
            "quilted under-shoulder sleeve " + side,
            WOOL,
            start,
            end,
            cross,
            up,
            CLOAK,
            20,
            cloth_fold,
        )

        def sleeve_weight(p):
            t = float(
                np.clip((abs(p[0]) - (0.310 if s > 0 else 0.274)) / 0.112, 0.0, 1.0)
            )
            return {up: 1 - t, fore: t}

        bridge = []
        bridge_sections = [
            (0.298, 0.046, 0.051),
            (0.326, 0.046, 0.051),
            (0.351, 0.040, 0.048),
            (0.373, 0.040, 0.046),
            (0.393, 0.037, 0.039),
            (0.414, 0.027, 0.031),
            (0.434, 0.027, 0.030),
            (0.452, 0.026, 0.029),
        ]
        if s < 0:
            bridge_sections = [
                (0.335, 0.028, 0.034),
                (0.351, 0.038, 0.044),
                (0.373, 0.040, 0.046),
                (0.393, 0.037, 0.039),
                (0.414, 0.027, 0.031),
                (0.434, 0.027, 0.030),
                (0.452, 0.026, 0.029),
            ]
        for j, (x, ry, rz) in enumerate(bridge_sections):
            ring = []
            for a in np.linspace(0, TAU, 20, endpoint=False):
                sc = 0.67 if s < 0 else 0.85
                # Flatten the inside front (stock path), give an outer
                # continuous textile shell and flexible cuff.
                front = max(0, math.sin(a))
                co = math.cos(a)
                ring.append(
                    [
                        s * x,
                        1.456 + ry * co * sc,
                        -0.070
                        + rz
                        * math.sin(a)
                        * sc
                        * (
                            1
                            - 0.52 * front
                            - 0.58
                            * max(0, -math.sin(a))
                            * float(np.clip((x - 0.310) / 0.085, 0, 1))
                            if s < 0
                            else 1 - 0.23 * front
                        ),
                    ]
                )
            bridge.append(ring)
        h.patch(
            "protected elbow joint cloth bridge",
            WOOL,
            bridge,
            (sleeve_weight,),
            CLOAK * 0.83,
            True,
            reverse=s < 0,
        )

        # Curved, quilted shoulder socket underneath both pauldron and
        # front/back armor. A tucked hollow shell (not a flat polygonal
        # flap on top of the chest) fills the visible gap at the shoulder.
        def socket_weights(p):
            t = float(np.clip((abs(p[0]) - 0.128) / 0.142, 0, 1))
            return {"spine_03": 1 - t, clav: t * 0.61, up: t * 0.39}

        A0 = [s * 0.128, 1.449, -0.064]
        A1 = [s * 0.268, 1.456, -0.067]

        def under_shape(j, a, p):
            out = p.copy()
            if s < 0:
                out[2] = -0.064 + (p[2] + 0.064) * (0.54 if p[2] > -0.064 else 0.72)
            else:
                out[2] = -0.064 + (p[2] + 0.064) * (0.76 if p[2] > -0.064 else 0.82)
            out[1] = (
                1.454
                + (p[1] - 1.454) * (0.64 if s < 0 else 0.78)
                - 0.003 * math.sin(a * 3 + j * 0.6)
            )
            return out

        h.limb(
            "quilted arming jacket shoulder join",
            WOOL,
            A0,
            A1,
            [
                (0, 0.045, 0.066),
                (0.15, 0.062, 0.073),
                (0.36, 0.075, 0.080),
                (0.60, 0.076, 0.082),
                (0.82, 0.072, 0.077),
                (1, 0.060, 0.069),
            ],
            (socket_weights,),
            CLOAK * 0.90,
            18,
            under_shape,
        )
        # Broad pair of scalloped shoulders. Right plates hug the shoulder
        # tighter so the stock still nests under the mask/upper arm.
        for i in range(3):
            x0 = 0.149 + 0.047 * i
            x1 = (0.284 + 0.027 * i) if s == 1 else (0.247 + 0.028 * i)
            peak = (0.101 - 0.020 * i) * (1 if s > 0 else 0.83)
            rad = (0.107 - 0.007 * i) * (1 if s > 0 else 0.84)
            shell = []
            ar = np.linspace(-1.97, 1.70 if s == 1 else 1.49, 23)
            for j, t in enumerate((0, 0.045, 0.12, 0.34, 0.63, 0.85, 0.96, 1)):
                rr = []
                for a in ar:
                    co, si = math.cos(a), math.sin(a)
                    x = (
                        x0
                        + (0.009 + 0.007 * i) * abs(si) ** 3
                        + (x1 - x0 - 0.014 * abs(si) ** 2) * t
                        + 0.007 * math.cos(a * 1.4) * math.sin(PI * t)
                    ) * s
                    y = (
                        1.454
                        + peak * co
                        - 0.027 * t
                        + 0.012 * math.sin(PI * t) * max(0, co)
                    )
                    z = (
                        -0.065
                        + rad * si
                        + 0.009 * math.cos(a * 3) * math.sin(PI * t) * si
                    )
                    # Stock side's anterior corner recedes to allow shoulder
                    # rotation. The other side's outer lip fans down.
                    if s < 0:
                        z -= 0.022 * max(0, si) ** 2 * (1 - 0.40 * t)
                        z += 0.021 * max(0, si) ** 1.3 * (1 - 0.4 * t) * (1 - i / 3)
                    rr.append([x, y, z])
                shell.append(rr if s > 0 else rr[::-1])
            wb = bone((0.48 + 0.225 * i) if s > 0 else (0.55 + 0.205 * i))
            h.patch(
                "laminated scalloped pauldron " + side,
                STEEL,
                shell,
                wb,
                lambda p, j, k: IRON
                * [0.57, 0.86, 1.13, 0.94, 0.89, 0.87, 0.99, 0.71][j],
            )
            outer = np.asarray(shell[-1])
            lip = outer.copy()
            lip[:, 0] += 0.0025 * s
            lower = lip.copy()
            lower[:, 1] = 1.452 + (lower[:, 1] - 1.452) * 0.95
            lower[:, 2] = -0.064 + (lower[:, 2] + 0.064) * 0.954
            h.patch(
                "rolled terminal of shoulder plate",
                STEEL,
                [outer, lip, lower],
                wb,
                EDGE,
                reverse=False,
            )
            for k in (3, 19):
                p = np.array(shell[3][k])
                out = [0.12 * s, 0.28, 1 if (k > 12) == (s > 0) else -1]
                h.rivet("sliding lame pin", p, out, 0.0070, wb, BRASS, EDGE, n=7)
            if i == 0:
                # Parallel raised catch line on the rim of the broad top
                # shell. Lines are restrained, not chrome sci-fi ornament.
                hem = []
                for t in (0, 0.4, 1):
                    r = np.array(shell[2]).copy()
                    r[:, 0] += s * t * 0.008
                    r[:, 1] += 0.0015
                    hem.append(r)
                h.patch("restruck pauldron edge", STEEL, hem, wb, OXIDE, reverse=s < 0)

        # Arm guard lower tube is leather, and steel outer bracer extends
        # along the bow-support elbow into the gauntlet. Both sides have
        # plates, stock side is reduced and touches only its existing corridor.
        A = np.array([s * 0.442, 1.456, -0.073])
        B = np.array([s * 0.683, 1.456, -0.065])
        h.limb(
            "full dark vambrace foundations",
            HIDE,
            A,
            B,
            [
                (0.075, 0.035, 0.041),
                (0.14, 0.043, 0.047),
                (0.31, 0.049, 0.050),
                (0.48, 0.044, 0.048),
                (0.73, 0.036, 0.040),
                (0.88, 0.029, 0.032),
                (0.96, 0.028, 0.032),
            ],
            fore,
            LEATHER,
            18,
        )
        # Metal shell torsion and lip; exterior is opposite underside that
        # holds the crossbow. Fit the guard, don't increase inner radius.
        ar = np.linspace(-1.57, 1.12, 19)
        guard = []
        spec = [
            (0.10, 0.049, 0.051),
            (0.14, 0.053, 0.054),
            (0.31, 0.054, 0.060),
            (0.52, 0.050, 0.055),
            (0.71, 0.043, 0.049),
            (0.90, 0.038, 0.041),
            (0.96, 0.036, 0.038),
        ]
        for j, (t, ry, rz) in enumerate(spec):
            rr = []
            for a in ar:
                co, si = math.cos(a), math.sin(a)
                width = 1 if s > 0 else 0.93
                rr.append(
                    [
                        s * (0.442 + 0.24 * t + 0.006 * co * (1 - 2 * t)),
                        1.456 + ry * co * width,
                        -0.073
                        + 0.008 * t
                        + rz * si * width
                        - 0.004 * max(si, 0) * (s < 0),
                    ]
                )
            guard.append(rr)
        h.patch(
            "drawn steel forearm guard",
            STEEL,
            guard,
            fore,
            lambda p, j, k: IRON * [0.45, 0.9, 0.97, 0.91, 0.93, 0.99, 0.62][j],
            reverse=s < 0,
        )
        for i in (0, -1):
            ed = np.array(guard[i])
            et = ed.copy()
            et[:, 1] += 0.002
            inside = et.copy()
            inside[:, 2] = -0.070 + (inside[:, 2] + 0.070) * 0.94
            h.patch(
                "turned bracer cuff", STEEL, [ed, et, inside], fore, EDGE, reverse=s < 0
            )
        # Two actual leather straps and metal buckles wrap below the steel.
        for spot in (0.26, 0.73):
            rows = []
            for t, ds in [
                (spot - 0.038, 0),
                (spot - 0.025, 0.002),
                (spot + 0.027, 0.002),
                (spot + 0.038, 0),
            ]:
                rr = []
                for a in np.linspace(1.25, 4.65, 14):
                    rx = 0.053 * (1 - 0.30 * t) + ds
                    rz = 0.059 * (1 - 0.27 * t) + ds
                    rr.append(
                        [
                            s * (0.442 + 0.24 * t),
                            1.456 + rx * math.cos(a),
                            -0.073 + 0.008 * t + rz * math.sin(a),
                        ]
                    )
                rows.append(rr)
            h.patch(
                "leather bracer attachment", HIDE, rows, fore, LEATHER, reverse=s < 0
            )
            p = (s * (0.442 + 0.24 * spot), 1.456 - 0.016, -0.113 + 0.009 * spot)
            h.rivet(
                "bracer fastening on back",
                p,
                [0, -0.3, -1],
                0.0065,
                fore,
                BRASS,
                EDGE,
                n=7,
            )

        # Low elbow articulation. A small tapered steel plate over a dark
        # flexible leather bellows, fitted along the joint axis, not a ball.
        elbow = {fore: 1.0}
        jointA = [s * 0.405, 1.456, -0.073]
        jointB = [s * 0.479, 1.456, -0.073]
        h.limb(
            "flexible elbow articulation lining",
            HIDE,
            jointA,
            jointB,
            [
                (0, 0.026, 0.031),
                (0.19, 0.032, 0.036),
                (0.46, 0.034, 0.039),
                (0.73, 0.033, 0.038),
                (1, 0.029, 0.033),
            ],
            elbow,
            LEATHER * 0.80,
            18,
        )
        ar = np.linspace(-1.72, 1.55, 19)
        rr = []
        for j, (t, ry, rz) in enumerate(
            (
                (0, 0.031, 0.038),
                (0.14, 0.040, 0.045),
                (0.35, 0.045, 0.051),
                (0.63, 0.043, 0.050),
                (0.86, 0.033, 0.037),
                (1, 0.028, 0.033),
            )
        ):
            ring = []
            for a in ar:
                co, si = math.cos(a), math.sin(a)
                f = max(0, co)
                xx = s * (0.407 + 0.066 * t - 0.005 * f * (1 - 2 * t))
                yy = 1.456 + ry * co
                zz = -0.073 + rz * si - 0.005 * f
                ring.append([xx, yy, zz])
            rr.append(ring)
        h.patch(
            "low tapered steel couter",
            STEEL,
            rr,
            elbow,
            lambda p, j, k: IRON * [0.48, 0.92, 1.04, 0.86, 0.97, 0.60][j],
            reverse=s < 0,
        )
        edge = np.array(rr[-1])
        fold = edge.copy()
        fold[:, 0] += 0.002 * s
        inner = fold.copy()
        inner[:, 1] = 1.456 + (inner[:, 1] - 1.456) * 0.94
        inner[:, 2] = -0.073 + (inner[:, 2] + 0.073) * 0.94
        h.patch(
            "turned return at couter",
            STEEL,
            [edge, fold, inner],
            elbow,
            EDGE,
            reverse=s < 0,
        )
        h.rivet(
            "elbow joint pivot",
            [s * 0.447, 1.483, -0.099],
            [0, 0.6, -0.8],
            0.0063,
            elbow,
            BRASS,
            EDGE,
            n=7,
        )

        # Exact original grip fit field. This leather connector was designed
        # around actual hand root; its new shader and segmented cuff fit the
        # dark iron/leather construction. Never reassign the fingers.
        def wrist_w(p):
            q = min(1, max(0, (abs(float(p[0])) - 0.646) / 0.049))
            return {fore: 1 - q, "hand_" + side: q}

        cuff = []
        profiles = [
            (0.637, 1.452, -0.071, 0.030, 0.030),
            (0.659, 1.452, -0.070, 0.032, 0.032),
            (0.677, 1.449, -0.066, 0.032, 0.032),
            (0.691, 1.442, -0.060, 0.033, 0.034),
            (0.710, 1.433, -0.053, 0.032, 0.037),
            (0.729, 1.421, -0.045, 0.030, 0.039),
            (0.748, 1.415, -0.038, 0.024, 0.040),
            (0.766, 1.410, -0.036, 0.018, 0.032),
        ]
        for j, (x, y, z, ry, rz) in enumerate(profiles):
            rr = []
            for an in np.linspace(0, TAU, 14, endpoint=False):
                sy, co = math.sin(an), math.cos(an)
                cut = (
                    max(sy, 0) * max(co, 0) * 2
                    if s > 0
                    else max(sy, 0) * max(-co, 0) * 1.2
                ) * min(1, max(0, (0.730 - x) / 0.035))
                rr.append(
                    [
                        s * x,
                        y + ry * sy * (1 - 0.56 * cut),
                        z + rz * co * (1 - 0.56 * cut),
                    ]
                )
            cuff.append(rr)
        h.patch(
            "jointed gauntlet leather palm",
            HIDE,
            cuff,
            (wrist_w,),
            lambda p, j, k: LEATHER
            * [0.74, 0.94, 0.79, 0.91, 0.77, 0.91, 0.87, 0.78][j],
            True,
            reverse=s > 0,
        )
        h.limb(
            "gauntlet rolled fastening",
            HIDE,
            A,
            B,
            [(0.83, 0.031, 0.036), (0.85, 0.037, 0.040), (0.90, 0.032, 0.037)],
            fore,
            LEATHER,
            18,
        )
    h.original_gloves()


def faldons(h):
    # Long split riding coat fitted around individual thighs, like the
    # reference. It is NOT a single mesh spanning both legs. At extreme
    # bending the narrow upper gusset blends while the long panels follow
    # each femur; riveted metal bands follow the same thigh.
    for s, side in ((1, "l"), (-1, "r")):
        b = "thigh_" + side

        def hipw(p):
            frac = float(np.clip((1.068 - p[1]) / 0.080, 0, 1))
            return {"pelvis": 1 - frac, b: frac}

        # Narrow, high belt-facing band with short flexible bridges.
        rr = []
        for t in (1, 0.88, 0.52, 0):
            row = []
            for a in np.linspace(0.02, PI - 0.04, 20):
                si, co = math.sin(a), math.cos(a)
                y = (
                    1.090 * (1 - t)
                    + (0.986 - 0.009 * abs(si) + 0.020 * max(0, co) ** 3) * t
                )
                x = s * (0.161 + 0.027 * t) * si
                z = (
                    -0.020
                    + (0.104 + 0.014 * t) * co
                    - 0.032 * max(0, -s) * max(0, co) ** 1.6
                )
                row.append([x, y, z])
            rr.append(row if s == 1 else row[::-1])
        h.patch("short belt facing and divided skirt gusset", WOOL, rr, (hipw,), CLOAK)
        for back in (False, True):
            gusset = []
            for j, t in enumerate([1, 0.94, 0.72, 0.40, 0]):
                row = []
                for q in np.linspace(0, 1, 13):
                    xx = s * (0.008 + 0.118 * q)
                    yy = 1.052 * (1 - t) + (0.925 + 0.035 * (1 - q) ** 2) * t
                    zz = (
                        (-0.088 - 0.039 * math.sin(q * PI / 2))
                        if back
                        else (0.083 + 0.016 * math.sin(q * PI / 2) - 0.020 * q * t)
                    )
                    if s < 0 and not back:
                        zz -= 0.022 * q**0.8
                    row.append([xx, yy, zz])
                gusset.append(row if (s > 0) != back else row[::-1])
            h.patch(
                "shadowed inner riding hip gusset", WOOL, gusset, (hipw,), SHADOW * 0.74
            )

        # Four quarters per wearer's hip, coherent construction with central
        # split. Forward and rear edges open at the medial legs. The coat
        # length is similar to reference: just above each poleyn.
        def front_panel(t, q, offset=0):
            tail = 0.601 + (0.009 if s < 0 else 0)
            inner = 0.013 + 0.013 * t
            outer = 0.227 - 0.008 * t
            x = s * (
                inner
                + (outer - inner) * q
                + 0.0018 * math.sin(q * TAU * 2 + 0.1 * s) * t * t
            )
            y = (
                0.995 * (1 - t)
                + (tail + 0.022 * (1 - q) + 0.0034 * math.cos(q * 2.0 * PI)) * t
            )
            z = 0.117 + 0.018 * math.sin(PI * q) - 0.067 * q**2.55 + 0.011 * t
            z += 0.007 * math.cos(q * 4.2 * PI + 0.21 * s) * t * t
            # Stock side tassets/cloth form a deep swept relief at the top
            # thigh seat; repair the actual hip-shot collision locus rather
            # than change a game animation or remove the long panel.
            if s < 0:
                z -= (
                    0.047
                    * max(0, 1 - (q - 0.60) ** 2 / 0.24)
                    * math.exp(-(((y - 0.968) / 0.078) ** 2))
                )
            if s > 0:
                z -= 0.017 * (1 - q) ** 4 * t**5
            return np.array([x, y, z + offset])

        for back in (False, True):
            aa = np.linspace(
                (0 if not back else 1.65), (1 if not back else PI + 0.04), 21
            )

            def panel_point(t, a, offset=0):
                tail = (0.601 if not back else 0.615) + (0.009 if s < 0 else 0)
                if not back:
                    return front_panel(t, a, offset)
                si, co = math.sin(a), math.cos(a)
                y = 0.994 * (1 - t) + (tail + 0.031 * math.cos(a * 2.5) ** 2) * t
                rx = 0.109 + 0.025 * t + 0.0045 * math.sin(7 * a + 0.37 * s) * t * t
                rz = 0.129 + 0.018 * t + 0.0043 * math.cos(7 * a + 0.36 * s) * t * t
                z = -0.036 + (rz + offset) * co - 0.008 * t * max(-co, 0)
                backness = float(np.clip((-0.044 - z) / 0.145, 0, 1))
                low = float(np.clip((0.995 - y) / 0.38, 0, 1))
                y += 0.240 * backness**0.75 * low**0.72
                z += 0.025 * backness**1.5 * low**0.70
                return np.array([s * (0.093 + 0.004 * t + (rx + offset) * si), y, z])

            tt = [1, 0.98, 0.94, 0.87, 0.70, 0.53, 0.34, 0.16, 0]
            panel = []
            for t in tt:
                row = [panel_point(t, a) for a in aa]
                panel.append(row if s > 0 else row[::-1])
            h.patch(
                "long split ash cloth coat panel",
                WOOL,
                panel,
                b,
                lambda p, j, k: ASH
                * 0.68
                * [0.75, 0.98, 1, 0.94, 0.89, 0.97, 1, 0.99, 0.91][j]
                * (0.92 + 0.11 * math.cos(k * 0.55 + j * 0.2)),
            )
            hem = np.array(panel[0])
            inside = hem.copy()
            inside[:, 1] += 0.004
            inside[:, 0] = s * 0.093 + (inside[:, 0] - s * 0.093) * 0.97
            inside[:, 2] = -0.036 + (inside[:, 2] + 0.036) * 0.97
            h.patch("bound coat hem return", WOOL, [inside, hem], b, ASH * 0.78)
            # Dark contrasting outline on hem and two vertical edges, in
            # the reference's cut/seamed fabric vocabulary.
            for ed in (aa[0], aa[-1]):
                band = []
                for t in tt:
                    band.append(
                        [
                            panel_point(t, ed + d * (1 if ed == aa[0] else -1), 0.0025)
                            for d in (0, 0.018, 0.070, 0.088)
                        ]
                    )
                h.patch(
                    "leather folded seam at riding slit",
                    HIDE,
                    band,
                    b,
                    lambda p, j, k: LEATHER * [0.64, 1, 0.94, 0.71][k],
                    reverse=(s > 0) == (ed == aa[-1]),
                )
                facing = []
                for t in tt:
                    if not back:
                        vals = (0.024, 0.039, 0.077, 0.089)
                    else:
                        vals = (0.014, 0.024, 0.046, 0.057)
                    facing.append(
                        [
                            panel_point(t, ed + d * (1 if ed == aa[0] else -1), 0.0032)
                            for d in vals
                        ]
                    )
                h.patch(
                    "double stitched cloth edge facing",
                    WOOL,
                    facing,
                    b,
                    lambda p, j, k: ASH * [0.65, 0.98, 1.03, 0.67][k],
                    reverse=(s > 0) == (ed == aa[-1]),
                )
            # Hem facing is actual strip in the wool surface, with top
            # crease cast by slight ridge. Contrasts subtly with grey twill.
            rows = []
            for t, off in (
                (1, 0.0015),
                (0.985, 0.0032),
                (0.955, 0.0027),
                (0.947, 0.001),
            ):
                aa2 = [panel_point(t, a, off) for a in aa]
                rows.append(aa2 if s > 0 else aa2[::-1])
            h.patch("bound long cloth hem", WOOL, rows, b, ASH * 1.05)
        # Visible 5 metal thigh lames over the long cloth. Stock side cut
        # narrower and shorter at the inside. Their overlapping toothed ends
        # are actual bent iron, not textures or a checkerboard of rectangles.
        for i in range(5):
            top = 0.991 - 0.056 * i - (0.012 if s < 0 else 0.0)
            bottom = top - 0.071
            seg = []
            qs = np.linspace(0.38 if s == 1 else 0.57, 0.958, 17)
            for j, t in enumerate((0, 0.032, 0.09, 0.31, 0.63, 0.84, 0.96, 1)):
                row = []
                for q in qs:
                    y = bottom * (1 - t) + top * t + 0.009 * (q - 0.65)
                    topY = front_panel(0, q)[1]
                    lowY = front_panel(1, q)[1]
                    f = float(np.clip((topY - y) / (topY - lowY), 0.0, 1.0))
                    p = front_panel(f, q, 0.014 + 0.006 * math.sin(PI * t))
                    row.append(p)
                seg.append(row if s > 0 else row[::-1])
            h.patch(
                "five broad overlapping tassets",
                STEEL,
                seg,
                b,
                lambda p, j, k: IRON
                * 0.88
                * [0.47, 0.90, 1.21, 0.86, 0.82, 0.88, 0.99, 0.56][j],
            )
            lip = np.array(seg[0])
            bevel = lip.copy()
            bevel[:, 2] += 0.004
            inside = bevel.copy()
            inside[:, 1] += 0.003
            inside[:, 2] -= 0.006
            h.patch(
                "returned broad tasset lower bevel",
                STEEL,
                [inside, bevel, lip],
                b,
                EDGE,
            )
            for edge in (np.array(seg)[:, 0], np.array(seg)[:, -1]):
                border_loop(
                    h,
                    "thin plate edge ridge",
                    STEEL,
                    edge,
                    [0, 0.04, 1],
                    b,
                    EDGE,
                    width=0.0021,
                    depth=0.0011,
                )
            for k in (2, 14):
                p = np.array(seg[5][k])
                h.rivet(
                    "articulated plate rivets",
                    p,
                    [0.16 * s, 0.03, 1],
                    0.0059,
                    b,
                    BRASS,
                    EDGE,
                    n=7,
                )
            if i == 0:
                for q in (0.64, 0.85):
                    p0 = front_panel(0.023, q, 0.014)
                    # Attach from outer leather belt, around stock-side
                    # hip, rather than putting support on the frontal hip.
                    an = s * (0.75 + 0.40 * q) if s > 0 else -1.57
                    p1 = fit(1.040, an, 0.014)
                    p2 = fit(1.108, an, 0.014)
                    if s < 0:
                        p1[2] -= 0.020
                        p2[2] -= 0.017
                    h.ribbon(
                        "hanging thigh plate leather support",
                        HIDE,
                        [p0, p0 * 0.55 + p1 * 0.45, p1, p2],
                        0.012,
                        (hipw,),
                        LEATHER,
                    )
                    h.rivet(
                        "attachment nail at waist belt",
                        p2,
                        [0.8 * s, 0, 0.35],
                        0.0055,
                        (hipw,),
                        BRASS,
                        EDGE,
                        n=7,
                    )


def legs(h):
    for s, side in ((1, "l"), (-1, "r")):
        th = "thigh_" + side
        shin = "calf_" + side
        cx = s * 0.091
        # Shaping the dark riding trousers and flex at knee underneath
        # hanging cloth. Thigh weight fitting prevents any hidden human
        # leg mesh; the pants themselves are this hollow inhabitant.
        rows = [
            (0.532, 0.045, 0.051, cx, -0.036),
            (0.561, 0.051, 0.059, cx, -0.033),
            (0.594, 0.064, 0.074, cx, -0.035),
            (0.665, 0.078, 0.088, cx + s * 0.005, -0.034),
            (0.747, 0.084, 0.094, cx + s * 0.009, -0.038),
            (0.831, 0.090, 0.100, cx + s * 0.006, -0.038),
            (0.912, 0.082, 0.094, cx + s * 0.003, -0.035),
            (0.970, 0.069, 0.078, cx, -0.032),
        ]

        def wrink(j, a, p):
            r = (
                1
                - 0.036 * math.cos(6 * a + j * 0.54)
                - 0.018 * math.cos(a * 9 - j * 0.63)
            )
            return cx + (p[0] - cx) * r, p[1], -0.035 + (p[2] + 0.035) * r

        h.ring("seamed brown riding hose", WOOL, rows, th, ASH * [0.92, 0.36, 0.62], 20, wrink)

        # Low knee sleeve, two stiff folded couters on either side of each
        # kneecap, bevelled but not a polished isolated ball.
        def knw(p):
            k = float(np.clip((0.577 - p[1]) / 0.069, 0.12, 1.0))
            return {shin: k, th: 1 - k}

        def knee_inner(j, a, p):
            out = np.array(p, dtype=float)
            if s > 0:
                local = float(np.clip((0.566 - p[1]) / 0.077, 0, 1))
                out[0] -= 0.018 * max(0.0, math.sin(a)) * local
                out[2] -= 0.019 * max(0, math.cos(a)) * local
            return out

        h.ring(
            "articulated padded knee bearing",
            HIDE,
            [
                (0.448, 0.040, 0.051, cx, -0.045),
                (0.482, 0.046, 0.055, cx, -0.039),
                (0.512, 0.050, 0.060, cx, -0.037),
                (0.549, 0.055, 0.063, cx, -0.037),
                (0.575, 0.049, 0.056, cx, -0.036),
                (0.595, 0.043, 0.049, cx, -0.035),
            ],
            (knw,),
            LEATHER,
            18,
            knee_inner,
        )
        ar = np.linspace(-1.72, 1.72, 21)
        rows = []
        sec = [
            (0.487, 0.031, 0.061),
            (0.502, 0.050, 0.075),
            (0.533, 0.071, 0.089),
            (0.553, 0.075, 0.098),
            (0.571, 0.065, 0.088),
            (0.596, 0.044, 0.057),
        ]
        for j, (y, w, r) in enumerate(sec):
            rr = []
            for a in ar:
                co, si = math.cos(a), math.sin(a)
                out = max(0, s * si)
                yy = y - (
                    0.030 * max(0, co) ** 3
                    if j == 0
                    else 0.010 * max(0, co) ** 4
                    if j == 1
                    else 0
                )
                xx = cx + w * si + 0.008 * s * out**3
                zz = -0.036 + r * co + 0.006 * max(0, co) ** 7
                if s > 0:
                    local = float(np.clip((0.563 - y) / 0.074, 0, 1))
                    zz -= 0.014 * max(0, co) * max(
                        0, math.sin(a)
                    ) + 0.030 * local * max(0, co)
                    xx -= 0.020 * local * max(0, math.sin(a))
                rr.append([xx, yy, zz])
            rows.append(rr)
        h.patch(
            "tapered pressed steel poleyn",
            STEEL,
            rows,
            (knw,),
            lambda p, j, k: IRON * [0.55, 0.8, 0.95, 1.08, 0.83, 0.63][j],
        )
        low = np.array(rows[0])
        inner = low.copy()
        inner[:, 1] += 0.003
        inner[:, 2] -= 0.004
        h.patch("rolled poleyn front edge", STEEL, [inner, low], (knw,), EDGE)
        for j in (-1, 1):
            p = (cx + j * 0.075, 0.551, -0.020)
            h.rivet(
                "riveted poleyn pivots",
                p,
                [j, 0.12, 0.25],
                0.008,
                (knw,),
                BRASS,
                EDGE,
                n=8,
            )
        # Tailored greave: long taper from knee to ankle, ridge narrows
        # to the heel. Full front shell with bevelled V-shaped opening.
        sleeve = [
            (0.110, 0.040, 0.052, cx, -0.070),
            (0.157, 0.044, 0.054, cx, -0.068),
            (0.213, 0.043, 0.056, cx, -0.064),
            (0.294, 0.052, 0.060, cx, -0.058),
            (0.370, 0.061, 0.074, cx + s * 0.003, -0.053),
            (0.433, 0.061, 0.067, cx + s * 0.002, -0.045),
            (0.482, 0.049, 0.061, cx, -0.038),
        ]
        h.ring("boot lining around calf", HIDE, sleeve, shin, LEATHER * 0.72, 18)
        sections = [
            (0.142, 0.046, 0.068),
            (0.168, 0.044, 0.069),
            (0.213, 0.042, 0.068),
            (0.295, 0.054, 0.073),
            (0.375, 0.064, 0.079),
            (0.435, 0.065, 0.077),
            (0.473, 0.055, 0.068),
            (0.491, 0.050, 0.062),
        ]
        ar = np.array(
            [
                -1,
                -0.94,
                -0.84,
                -0.70,
                -0.55,
                -0.36,
                -0.18,
                -0.065,
                0,
                0.065,
                0.18,
                0.36,
                0.55,
                0.70,
                0.84,
                0.94,
                1.0,
            ]
        )
        grid = []
        for j, (y, w, d) in enumerate(sections):
            rr = []
            for x in ar:
                c = abs(x)
                cen = -0.067 + 0.033 * (y - 0.142) / 0.35
                yy = y + (
                    0.017 * (1 - c) ** 2
                    if j <= 1
                    else -0.036 * (1 - c) ** 1.75
                    if j >= 5
                    else 0
                )
                xx = cx + (w + 0.004) * x
                # A broad plate with central pressed keel and two nearly
                # plane sloping cheeks, not two longitudinal cylinders.
                zz = cen + d * (1 - 0.34 * c - 0.46 * c**2.2) + 0.008 * (1 - c) ** 8
                rr.append([xx, yy, zz])
            grid.append(rr)
        h.patch(
            "paired bevelled V edged greaves",
            STEEL,
            grid,
            shin,
            lambda p, j, k: IRON
            * [0.54, 0.91, 0.96, 0.87, 0.88, 0.94, 1.01, 0.61][j]
            * (0.94 + 0.05 * math.cos((k - 8) * 0.43)),
        )
        for j in (0, -1):
            outer = np.asarray(grid[j])
            rim = outer.copy()
            rim[:, 2] += 0.0025
            rim[:, 1] += 0.004 * (1 if j == 0 else -1)
            inside = rim.copy()
            inside[:, 2] -= 0.006
            inside[:, 1] += 0.001 * (1 if j == 0 else -1)
            h.patch(
                "greave shaped V rim",
                STEEL,
                [inside, rim, outer],
                shin,
                lambda p, j, k: IRON * [0.47, 1.12, 0.60][j],
            )
        # Receding edge faces make seam believable from behind instead of an
        # open straight stripe through the shin. Trim less brightly than
        # the central keel; the rear straps close the plate to the boot.
        for k in (0, -1):
            aa = np.array(grid)[:, k]
            back = aa.copy()
            back[:, 2] -= 0.012
            border_loop(
                h,
                "thin chased greave side edge",
                STEEL,
                aa[1:-1],
                [1 if k == -1 else -1, 0, 0.68],
                shin,
                EDGE * 0.84,
                width=0.0016,
                depth=0.0008,
            )
            h.patch(
                "greave turned side flange",
                STEEL,
                [[p, q] for p, q in zip(aa, back)],
                shin,
                OXIDE,
                reverse=k == -1,
            )
        # Covered rear straps, side hinge line and two dark iron pins.
        for y, rx, rz in ((0.267, 0.052, 0.060), (0.402, 0.066, 0.075)):
            rr = []
            for j, delta in enumerate((-0.011, -0.005, 0.007, 0.012)):
                rr.append(
                    [
                        [
                            cx + (rx + 0.0012) * math.sin(a),
                            y + delta,
                            -0.05 + (rz + 0.002) * math.cos(a),
                        ]
                        for a in np.linspace(1.02, 5.26, 16)
                    ]
                )
            h.patch("hinged greave rear straps", HIDE, rr, shin, LEATHER)
            for e in (-1, 1):
                h.rivet(
                    "greave rear rivet",
                    (cx + rx * e, y, -0.052),
                    [e, 0, 0.2],
                    0.0065,
                    shin,
                    BRASS,
                    EDGE,
                    n=7,
                )

        # Shape of a well-fitted dark field boot, including complete closed
        # sole. Weight field from the source gives normal toe flex.
        weights = h.boot_weight_field(side)
        cuts = np.array(
            [
                [-0.153, 0.020, 0.076, 0.026],
                [-0.143, 0.037, 0.098, 0.023],
                [-0.113, 0.043, 0.124, 0.021],
                [-0.071, 0.045, 0.151, 0.021],
                [-0.027, 0.042, 0.143, 0.020],
                [0.013, 0.049, 0.113, 0.02],
                [0.055, 0.057, 0.093, 0.022],
                [0.091, 0.054, 0.078, 0.024],
                [0.125, 0.046, 0.063, 0.026],
                [0.150, 0.032, 0.055, 0.030],
                [0.164, 0.012, 0.048, 0.036],
                [0.169, 0.003, 0.043, 0.039],
            ]
        )

        def sec(z, a, lift=0):
            w, ht, welt = [np.interp(z, cuts[:, 0], cuts[:, j]) for j in (1, 2, 3)]
            w *= 1.0 - 0.065 * float(np.clip((z - 0.026) / 0.110, 0.0, 1.0))
            return np.array(
                [
                    cx + s * 0.016 * max(z, 0) / 0.169 + w * math.sin(a),
                    welt + (ht - welt) * max(0, math.cos(a)) ** 0.72 + lift,
                    z - 0.004,
                ]
            )

        aa = np.linspace(-PI / 2, PI / 2, 15)
        zs = sorted(
            set(cuts[:, 0])
            | {
                0.004,
                0.016,
                0.024,
                0.031,
                0.042,
                0.055,
                0.059,
                0.065,
                0.076,
                0.084,
                0.091,
                0.096,
                0.108,
                0.114,
                0.122,
                0.134,
                0.140,
                0.148,
                0.156,
            }
        )

        def raised_strip(z):
            # Interlocking segmented buckle grooves across the upper. Fold
            # crest is biased toward toe, with narrow dark recess behind.
            h = 0.0
            for lo, hi in ((0.010, 0.058), (0.059, 0.105), (0.106, 0.156)):
                if lo <= z <= hi:
                    t = (z - lo) / (hi - lo)
                    h = max(h, 0.0066 * math.sin(PI * t) ** 0.72)
            return h

        shoe = []
        for z in zs:
            shoe.append(
                [sec(z, a, raised_strip(z) * max(0, math.cos(a)) ** 0.64) for a in aa]
            )
        h.patch(
            "closed articulated leather boot vamp with raised gomos",
            HIDE,
            shoe,
            weights,
            lambda p, j, k: LEATHER * (0.65 + 0.37 * (raised_strip(zs[j]) / 0.0066)),
            reverse=True,
        )
        rim = np.array(
            [sec(z, -PI / 2) for z in cuts[:, 0]]
            + [sec(z, PI / 2) for z in cuts[::-1, 0]]
        )
        base = rim.copy()
        base[:, 1] = np.maximum(0.001, 0.004 + np.maximum(0, base[:, 2] - 0.117) * 0.22)
        base[:, 1] += np.interp(
            base[:, 2], [-0.158, -0.018, 0.165], [-0.002, -0.002, -0.014]
        )
        if s < 0:
            base[:, 1] += 0.0035 * np.clip((-0.139 - base[:, 2]) / 0.019, 0, 1)

        bevel = base.copy()
        bevel[:, 1] += 0.005
        bevel[:, 0] = cx + (bevel[:, 0] - cx) * 1.008
        h.patch(
            "welt and stitched dark outsole",
            HIDE,
            [base, bevel, rim],
            weights,
            LEATHER * 0.75,
            True,
        )
        center = np.tile(np.mean(base, axis=0), (len(base), 1))
        center[:, 1] = base[:, 1].min()
        h.patch("closed boot outsole", HIDE, [center, base], weights, SHADOW, True)
        for z, rev in ((cuts[0, 0], True), (cuts[-1, 0], False)):
            edge = np.array([sec(z, a) for a in aa])
            low = edge.copy()
            low[:, 1] = np.interp(z, cuts[:, 0], cuts[:, 3])
            h.patch(
                "closed toe and heel seam",
                HIDE,
                [low, edge],
                weights,
                LEATHER,
                reverse=rev,
            )
        # Single wrap above the boot ankle, fitted to shin/foot directly
        # so the greave stops where the grooved toe articulation begins.
        for y, rx, rz in ((0.151, 0.043, 0.056),):
            rr = []
            for t in (0, 0.20, 0.73, 1.0):
                rr.append(
                    [
                        [
                            cx + rx * math.sin(a),
                            y + 0.018 * t,
                            -0.065 + rz * math.cos(a),
                        ]
                        for a in np.linspace(-1.40, 1.40, 15)
                    ]
                )
            h.patch("low folded greave boot collar", HIDE, rr, shin, LEATHER)


def quiver(h):
    # Compact tapered cylindrical/oval bolt quiver on the back. Fletchings
    # at varying heights silhouette a ranged specialist, but the body reads
    # before the accessory. Original wood crossbow remains untouched.
    low = np.array([0.082, 0.943, -0.170])
    high = np.array([-0.208, 1.580, -0.177])
    axis = unit(high - low)
    vv = unit(np.array([0, 0, 1]) - axis * axis[2])
    uu = unit(np.cross(axis, vv))
    bone = "spine_03"
    n = 24
    angles = np.arange(n) * TAU / n

    def ring(t, w, r, lift=0):
        c = low + (high - low) * t
        c[2] -= 0.023 * math.sin(PI * t)
        return [
            c
            + uu * (w + lift) * sign(math.sin(a), 0.86)
            + vv * (r + lift) * sign(math.cos(a), 0.86)
            for a in angles
        ]

    # Fitted rigid placement relative to the case's mouth. From actual
    # Death01/Death/fallen matrices, 195 independent samples:
    # raw original quiver penetrated over 17 cm beyond shared body.
    # A slightly shorter/deeper-cut case oriented 22.91° across the back
    # clears the same collision envelope without any animation edits.
    axes = np.stack((uu, axis, vv), axis=-1)
    az = math.radians(22.91156)
    ax = math.radians(-0.40255)
    rz = np.array(
        [
            [math.cos(az), -math.sin(az), 0],
            [math.sin(az), math.cos(az), 0],
            [0, 0, 1],
        ]
    )
    rx = np.array(
        [
            [1, 0, 0],
            [0, math.cos(ax), -math.sin(ax)],
            [0, math.sin(ax), math.cos(ax)],
        ]
    )
    rotation = rx @ rz
    shift = np.array([0.02368, 0.04026, -0.00762])

    def case_point(point):
        pos = np.asarray(point)
        q = (pos - high) @ axes
        q[..., 1] *= np.where(q[..., 1] < 0, 0.90797, 0.85 + 0.15 * 0.90797)
        q[..., 0] *= 0.95004
        q[..., 2] *= 0.82075
        return (q @ axes.T) @ rotation.T + high + shift

    # Transform the authoring points before their actual normals and UVs
    # are calculated. Not a runtime transformation, morph, or extra mesh.
    original_patch = h.patch

    def fitted_patch(label, material, geometry, *args, **kwargs):
        original_patch(label, material, case_point(geometry), *args, **kwargs)

    h.patch = fitted_patch
    dims = [
        (0, 0.053, 0.034),
        (0.03, 0.059, 0.039),
        (0.12, 0.054, 0.038),
        (0.36, 0.051, 0.038),
        (0.70, 0.056, 0.040),
        (0.93, 0.063, 0.042),
        (1, 0.065, 0.043),
    ]
    rows = [ring(t, w, r) for t, w, r in dims]
    h.patch("dark waxed hide bolt quiver", HIDE, rows, bone, LEATHER, True)
    h.patch(
        "sealed base of bolt case",
        HIDE,
        [np.tile(low, (n, 1)), rows[0]],
        bone,
        LEATHER,
        True,
    )
    for t, w, r in [
        (0, 0.057, 0.039),
        (0.19, 0.053, 0.039),
        (0.70, 0.056, 0.040),
        (0.949, 0.064, 0.042),
    ]:
        rr = [
            ring(t + d, w, r, lift)
            for d, lift in [(0, 0), (0.008, 0.005), (0.036, 0.004), (0.043, 0)]
        ]
        h.patch(
            "reinforced case cuffs",
            STEEL if t in (0, 0.949) else HIDE,
            rr,
            bone,
            OXIDE if t in (0, 0.949) else LEATHER,
            True,
        )
    mouth = np.asarray(rows[-1])
    inner = ring(1, 0.057, 0.036)
    h.patch("folded quiver leather mouth", HIDE, [mouth, inner], bone, LEATHER, True)
    h.patch(
        "void inside quiver",
        VOID,
        [ring(0.924, 0.057, 0.036), inner],
        bone,
        SHADOW,
        True,
    )
    # Cylindrical short wooden quarrels, correctly tail-up rather than
    # exposed spear tips. Each feather is a separate dark taper plane.
    for i, (ox, oz, ex) in enumerate(
        [
            (-0.039, -0.013, 0.152),
            (-0.012, 0.012, 0.183),
            (0.016, -0.016, 0.130),
            (0.040, 0.007, 0.168),
            (0.011, 0.024, 0.196),
            (-0.032, 0.021, 0.124),
        ]
    ):
        start = high + uu * ox + vv * oz - axis * 0.019
        drift = unit(axis + uu * (i - 2.5) * 0.035 + vv * (i % 2 - 0.5) * 0.055)
        end = start + drift * ex
        h.limb(
            "ash shaft of quarrel",
            HIDE,
            start,
            end,
            [(0, 0.0038, 0.0038), (1, 0.0038, 0.0038)],
            bone,
            LEATHER * 0.88,
            9,
        )
        for k, a in enumerate((0, 2 * PI / 3, 4 * PI / 3)):
            radial = unit(uu * math.cos(a) + vv * math.sin(a))
            parts = []
            for t, w in (
                (0.36, 0.001),
                (0.43, 0.009),
                (0.58, 0.013),
                (0.81, 0.011),
                (0.93, 0.002),
            ):
                p = start + drift * ex * t
                parts.append(
                    [p + radial * 0.001, p + radial * w * 0.84, p + radial * w]
                )
            h.patch("dark feathered bolt fletching", WOOL, parts, bone, ASH * 0.76)
    h.patch = original_patch
    # Two saddles actually join the refitted case to the shaped backplate.
    # Use the inner case surface plus the nearest authored back surface,
    # not the old pre-fit endpoints (which would float after retargeting
    # the accessory). Case remains rigidly tied to spine_03.
    for spot in (0.22, 0.76):
        raw = low + (high - low) * spot
        p = case_point(raw + [0, 0, 0.025])
        yy = float(np.clip(p[1], 1.12, 1.49))
        points = [fit(yy, z, 0.018) for z in np.linspace(1.58, TAU - 1.58, 91)]
        q = min(points, key=lambda v: abs(v[0] - p[0]))
        u = unit(np.cross(q - p, [0, 0, 1])) * 0.022
        h.patch(
            "stitched quiver attachment saddles",
            HIDE,
            [[p - u, p + u], [(p + q) * 0.5 - u, (p + q) * 0.5 + u], [q - u, q + u]],
            bone,
            LEATHER,
        )
        h.rivet(
            "case anchoring rivets",
            case_point(raw + [0, 0, -0.025]),
            [0, 0, -1],
            0.0065,
            bone,
            BRASS,
            EDGE,
            n=7,
        )


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--source", type=Path, default=ORIGINAL)
    ap.add_argument("--out", type=Path, default=OUTPUT)
    ap.add_argument(
        "--full-detail",
        action="store_true",
        help="QA only: retain all interior source subdivisions",
    )
    opt = ap.parse_args()
    if opt.out.resolve() == opt.source.resolve():
        raise SystemExit("The warrior source is read-only; choose a separate output.")
    d, blob = read_glb(opt.source)
    required = [
        "M_ArmorPlate",
        "M_ArmorRim",
        "M_ArmorLeather",
        "M_ArmorVoid",
        "M_ArmorEyes",
        "M_ArmorCloth",
    ]
    if (
        [m["name"] for m in d["materials"]] != required
        or len(d.get("skins", [])) != 1
        or len(d["skins"][0]["joints"]) != 65
    ):
        raise SystemExit("Unexpected source rig or surface names.")
    if d.get("images") or d.get("textures"):
        raise SystemExit("Unexpected source textures; update the art contract.")
    h = Shell(d, blob)
    h.full_detail = opt.full_detail
    for builder in (
        folded_hose,
        cuirass,
        belt_and_sling,
        hood,
        arms,
        faldons,
        legs,
        quiver,
    ):
        builder(h)
    # Cull unused cap vertices (including zero normals) and reject
    # non-unit normals on every *exported* vertex rather than leave
    # placeholder vertices for Godot's deduplication.
    for g in h.group:
        used, indices = np.unique(np.asarray(g["f"], dtype="i4"), return_inverse=True)
        for channel in ("p", "n", "uv", "c", "j", "w"):
            g[channel] = np.asarray(g[channel])[used]
        g["f"] = indices.reshape(-1, 3)
        norm = np.linalg.norm(g["n"], axis=1)
        if np.any(~np.isfinite(norm)) or np.any(norm < 1e-8):
            raise SystemExit("A visible face has invalid normal.")
        g["n"] = g["n"] / norm[:, None]
    h.save(opt.out)
    print(
        opt.out,
        opt.out.stat().st_size,
        "bytes",
        sum(h.metrics.values()),
        "triangles",
        sum(len(g["p"]) for g in h.group),
        "vertices; preserved gloves",
        h.metrics.get("original grip glove", 0),
    )


if __name__ == "__main__":
    main()
