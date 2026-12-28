"""Covenant Spellguard — original mage cloth/armor design after user style examples.
Pure procedural geometry and authored vector brocade, no reference pixels or external asset.
Run: python tools_src/build_living_armor_mage.py [unchanged_warrior.glb distinct_mage.glb]
Requires NumPy and Pillow. Original skeleton, hands and blue eye panels use their existing binds.
The artwork is represented by one atlas set shared by the cloth and leather surfaces.
"""

import argparse
import copy
import json
import math as M
import struct
import tempfile
import io
from PIL import Image, ImageDraw
from collections import defaultdict
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT / "art/creatures/living_armor/living_armor_body.glb"
OUT = BASE.with_name("living_armor_mage.glb")
PLATE, RIM, LEATHER, VOID, EYES, CLOTH = range(6)
SIN, COS, PI = M.sin, M.cos, M.pi
METAL = (0.60, 0.73, 0.79)
PALE = (0.92, 0.92, 0.88)
GILT = (0.82, 0.58, 0.34)
DEEP = (0.027, 0.047, 0.063)
TEAL = (0.036, 0.094, 0.11)
BLUE = (0.047, 0.067, 0.098)
BROWN = (0.30, 0.25, 0.16)
LINEN = (0.51, 0.440, 0.285)
GLASS = (0.10, 0.40, 0.41)


def lerp(a, b, t):
    return np.asarray(a) * (1 - t) + np.asarray(b) * t


def clamp(x):
    return max(0, min(1, x))


def sample(v, t):
    pts = list(zip(*v))
    return float(np.interp(t, pts[0], pts[1]))


def unit(v):
    v = np.array(v, float)
    return v / max(np.linalg.norm(v), 1e-12)


def tint(c, f):
    return tuple(np.array(c) * f)


def vec3(x, y, z):
    return np.array((x, y, z), float)


class GLB:
    def __init__(self, path):
        p = Path(path).read_bytes()
        if len(p) < 28 or struct.unpack_from("<4sI", p, 0) != (b"glTF", 2):
            raise ValueError(f"Expected the original warrior as a binary glTF 2 file: {path}")
        n = struct.unpack_from("<I", p, 12)[0]
        self.d = json.loads(p[20 : 20 + n])
        self.b = p[28 + n :]

    def array(self, i):
        a = self.d["accessors"][i]
        v = self.d["bufferViews"][a["bufferView"]]
        k = {"MAT4": 16, "VEC4": 4, "VEC3": 3, "VEC2": 2, "SCALAR": 1}[a["type"]]
        tp = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]
        return np.frombuffer(self.b, tp, a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(
            (-1, k)
        )

    def extend(self, arr, kind, tp, normalized=False, pos=False):
        while len(self.b) % 4:
            self.b += bytes(1)
        offset = len(self.b)
        b = arr.tobytes()
        self.b += b
        self.d["bufferViews"].append({"buffer": 0, "byteOffset": offset, "byteLength": len(b)})
        a = {"bufferView": len(self.d["bufferViews"]) - 1, "componentType": tp, "count": len(arr), "type": kind}
        if normalized:
            a["normalized"] = True
        if pos:
            a.update({"min": arr.min(0).tolist(), "max": arr.max(0).tolist()})
        self.d["accessors"].append(a)
        return len(self.d["accessors"]) - 1

    def write(self, path):
        self.d["buffers"] = [{"byteLength": len(self.b)}]
        b = self.b
        j = json.dumps(self.d, separators=(",", ":")).encode()
        j += b" " * (-len(j) % 4)
        b += bytes(-len(b) % 4)
        data = (
            struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(b))
            + struct.pack("<I4s", len(j), b"JSON")
            + j
            + struct.pack("<I4s", len(b), b"BIN\0")
            + b
        )
        dest = Path(path)
        # Replace only after a complete write. Never publish a truncated scene.
        with tempfile.NamedTemporaryFile(dir=dest.parent, prefix=dest.name + ".", delete=False) as tmp:
            temporary = Path(tmp.name)
            try:
                tmp.write(data)
                tmp.flush()
            except BaseException:
                temporary.unlink(missing_ok=True)
                raise
        try:
            temporary.chmod(0o644)
            temporary.replace(dest)
        finally:
            temporary.unlink(missing_ok=True)


class Body:
    def __init__(self, base):
        self.src = GLB(base)
        self.out = copy.deepcopy(self.src)
        o = self.out
        self.bind = o.array(o.d["skins"][0]["inverseBindMatrices"]).copy()
        self.names = [o.d["nodes"][i]["name"] for i in o.d["skins"][0]["joints"]]
        required = ("M_ArmorPlate", "M_ArmorRim", "M_ArmorLeather", "M_ArmorVoid", "M_ArmorEyes", "M_ArmorCloth")
        if [m["name"] for m in o.d["materials"]] != list(required) or len(self.names) != 65:
            raise ValueError(
                "Unexpected warrior material order or skeleton; re-audit the role asset before export."
            )
        self.parts = [defaultdict(list) for _ in required]
        self.shoe_reference = {}
        for sf in ("_l", "_r"):
            tags = [self.names.index(b + sf) for b in ("foot", "ball", "ball_leaf")]
            vv = []
            ww = []
            for prim in self.src.d["meshes"][0]["primitives"]:
                at = prim["attributes"]
                pos = self.src.array(at["POSITION"])
                join = self.src.array(at["JOINTS_0"])
                wt = self.src.array(at["WEIGHTS_0"])
                mask = (pos[:, 1] < 0.128) & (pos[:, 0] * (1 if sf == "_l" else -1) > 0)
                if not mask.any():
                    continue
                weights = np.column_stack([np.sum(np.where(join == j, wt, 0), axis=1) for j in tags])
                mask &= weights.sum(axis=1) > 0.92
                if mask.any():
                    vv.extend(pos[mask])
                    ww.extend(weights[mask])
            _, ii = np.unique(np.round(np.array(vv), 6), axis=0, return_index=True)
            self.shoe_reference[sf] = (np.asarray(vv)[ii], np.asarray(ww)[ii], tags)

    def fit_boot(self, coords, bone):
        # The old hero distributes toe roll over ball and its terminal bind. Copy the local field,
        # not the original mesh: a rigid foot-only greave creeps through the floor during toe-off.
        sf = bone[-2:]
        sign = 1 if sf == "_l" else -1
        coords = np.array(coords, copy=True)
        z = coords[:, 2].copy()
        y = coords[:, 1].copy()
        # Taper the raised rear and extend the toe caps inside the original sole envelope.
        new_z = np.interp(
            z,
            [-0.170, -0.125, -0.050, 0.022, 0.073, 0.116, 0.13],
            [-0.149, -0.118, -0.052, 0.025, 0.103, 0.175, 0.185],
        )
        influence = np.clip((0.142 - y) / 0.059, 0.0, 1.0)
        coords[:, 2] += influence * (new_z - z)
        fore = np.clip((new_z - 0.015) / 0.09, 0.0, 1.0)
        coords[:, 0] = sign * (
            (sign * coords[:, 0] - 0.091) * (1 + 0.11 * fore * influence) + 0.091 + 0.004 * fore * influence
        )
        heelbias = np.exp(-(((new_z - 0.084) / 0.055) ** 2))
        coords[:, 1] += np.clip((0.094 - y) / 0.094, 0.0, 1.0) * (
            -0.0033 - 0.0045 * heelbias + 0.010 * np.clip((new_z - 0.12) / 0.058, 0.0, 1.0)
        )
        sources, values, tags = self.shoe_reference[sf]
        # Interpolate smooth original bone weights over the new forged plates; keep the original
        # three named binds and normalize. No per-frame solve, no new rig or dynamic cloth.
        delta = (coords[:, None, :] - sources[None, :, :]) * np.array((0.72, 0.78, 1.0))
        d2 = np.sum(delta * delta, axis=2)
        idx = np.argsort(d2, axis=1)[:, :5]
        score = 1.0 / np.maximum(np.take_along_axis(d2, idx, axis=1), 0.000025) ** 1.15
        blend = np.sum(score[:, :, None] * values[idx], axis=1)
        blend /= np.maximum(blend.sum(axis=1)[:, None], 1e-9)
        weights = [{self.names[j]: float(w) for j, w in zip(tags, row) if w > 0.000001} for row in blend]
        return coords, weights

    def emit(self, m, p, faces, bones, col, uv=None, norm=None):
        p = np.asarray(p, float)
        faces = np.asarray(faces, int)
        part = self.parts[m]
        if len(p) == 0:
            return
        if isinstance(bones[0], str) and bones[0] in ("foot_l", "foot_r") and all(b == bones[0] for b in bones):
            p, bones = self.fit_boot(p, bones[0])
        if norm is None:
            norm = np.zeros_like(p)
            nn = np.cross(p[faces[:, 1]] - p[faces[:, 0]], p[faces[:, 2]] - p[faces[:, 0]])
            for k in range(3):
                np.add.at(norm, faces[:, k], nn)
            norm /= np.maximum(np.linalg.norm(norm, axis=1)[:, None], 1e-12)
        if uv is None and m in (PLATE, RIM, LEATHER, CLOTH):
            # Dominant-axis atlas chart for small unpatterned details. Split only UV chart
            # boundaries, keeping authored normals and bind weights on both sides.
            tri = p[faces]
            axis = np.argmax(np.abs(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])), axis=1)
            keys = 3 * faces + axis[:, None]
            uniq, newfaces = np.unique(keys, return_inverse=True)
            vi = uniq // 3
            ax = uniq % 3
            if np.asarray(col).ndim > 1:
                col = np.asarray(col)[vi]
            p = p[vi]
            norm = norm[vi]
            bones = [bones[i] for i in vi]
            faces = newfaces.reshape(-1, 3)
            across = np.where(ax == 0, p[:, 2], p[:, 0])
            up = np.where(ax == 1, -p[:, 2], p[:, 1])
            u = np.clip((across - (across.min())) / max(np.ptp(across), 0.001), 0, 1)
            v = np.clip((up - (up.min())) / max(np.ptp(up), 0.001), 0, 1)
            tile = STEELPLAIN if m == PLATE else (BRONZE if m == RIM else NEUTRAL)
            # Pattern-free calf rings and base hand surfaces receive stable UVs; glove inner
            # surfaces use the existing armor geometry but a brown leather/metal hybrid finish.
            if m == PLATE and np.min(np.abs(p[:, 0])) > 0.687:
                tile = STEELDARK
            uv = fabric_uv(tile, u, v)
        elif uv is None:
            if m in (LEATHER, CLOTH):
                uv = fabric_uv(7, np.full(len(p), 0.5), np.full(len(p), 0.5))
            else:
                uv = np.column_stack(((p[:, 0] + p[:, 2] * 0.47) * 2, p[:, 1] * 2))
        j = []
        w = []
        for bone in bones:
            if isinstance(bone, str):
                bone = {bone: 1}
            bw = [(self.names.index(b), v) for b, v in bone.items() if v > 1e-6]
            ji = [i for i, _ in bw] + [0] * (4 - len(bw))
            wi = [v for _, v in bw] + [0.0] * (4 - len(bw))
            j.append(ji)
            w.append(np.array(wi) / sum(wi))
        col = np.asarray(col, float)
        if col.ndim == 1:
            col = np.tile(col, (len(p), 1))
        if col.shape[1] == 3:
            col = np.column_stack((col, np.ones(len(p))))
        if m in (PLATE, RIM) and len(p) > 2:
            # Worn ridges and mild, broad patina are vertex colour only. No noise/sampler at runtime.
            # Do not disturb the existing hand finish; a full circular bracelet stays a single material surface.
            pat = (
                0.946
                + 0.033 * np.sin(35 * p[:, 0] + 11 * p[:, 1] + 17 * p[:, 2])
                + 0.026 * np.sin(17 * p[:, 0] - 20 * p[:, 1] + 8 * p[:, 2])
            )
            local = np.asarray(norm)[:, 1]
            tone = np.clip(pat + 0.040 * np.maximum(local, 0) - 0.028 * np.maximum(-local, 0), 0.84, 1.04)
            col[:, :3] *= tone[:, None]
            if m == RIM:
                # Break up the brass where moisture collects; polished high spots stay gently warm.
                settle = np.clip(
                    (
                        0.51
                        + 0.26 * np.sin(44 * p[:, 0] + 12 * p[:, 1])
                        + 0.23 * np.cos(19 * p[:, 2] - 25 * p[:, 1])
                        - 0.43
                    )
                    * 2.1,
                    0.0,
                    1.0,
                )
                col[:, :3] *= 1.0 - settle[:, None] * np.array((0.28, 0.18, 0.09))
        off = sum(len(a) for a in part["POSITION"])
        for key, val in [
            ("POSITION", p),
            ("NORMAL", norm),
            ("TEXCOORD_0", uv),
            ("COLOR_0", col),
            ("JOINTS_0", j),
            ("WEIGHTS_0", w),
            ("indices", faces + off),
        ]:
            part[key].append(np.asarray(val))

    def patch(self, m, rows, bone, col, *, outward=None, flip=False):
        """Regular grid, counterclockwise; optional outward hint fixes mirrored windings."""
        p = np.array(rows)

        # Drop only near-collinear construction rows/columns (not mesh decimation).
        # 0.65 mm positional and 4 degree tangent tolerance, preserve nonrigid knee/shoulder sampling.
        # The many slope-preserving belt and shell rows otherwise spend triangles on straight lines.
        def simplify(g):
            kept = list(range(g.shape[0]))
            ix = 1
            while ix + 1 < len(kept):
                i, j, k = kept[ix - 1 : ix + 2]
                start = g[i]
                middle = g[j]
                end = g[k]
                ab = middle - start
                bc = end - middle
                ac = end - start
                lengths = np.linalg.norm(ac, axis=1)
                u = np.sum(ab * ac, axis=1) / np.maximum(lengths**2, 1e-15)
                dist = np.linalg.norm(ab - u[:, None] * ac, axis=1)
                cos = np.sum(ab * bc, axis=1) / np.maximum(
                    np.linalg.norm(ab, axis=1) * np.linalg.norm(bc, axis=1), 1e-15
                )
                if (
                    np.min(cos) > 0.9975
                    and np.max(dist) < 0.00065
                    and np.min(u) > 0.03
                    and np.max(u) < 0.97
                    and (not callable(bone) or np.max(lengths) < 0.074)
                ):
                    kept.pop(ix)
                else:
                    ix += 1
            return g[kept]

        p = simplify(p)
        p = simplify(p.transpose(1, 0, 2)).transpose(1, 0, 2)
        ny, nx = p.shape[:2]
        f = np.array(
            [
                (a, b, c)
                for j in range(ny - 1)
                for i in range(nx - 1)
                for a, b, c in (
                    (j * nx + i, (j + 1) * nx + i, j * nx + i + 1),
                    (j * nx + i + 1, (j + 1) * nx + i, (j + 1) * nx + i + 1),
                )
            ]
        )
        if outward is not None:
            a, b, c = p.reshape((-1, 3))[f[2 * ((ny - 2) // 2 * (nx - 1) + (nx - 2) // 2)]]
            flip ^= np.dot(np.cross(b - a, c - a), outward) < 0
        if flip:
            f = f[:, [0, 2, 1]]
        pts = p.reshape((-1, 3))
        bones = [bone(x) if callable(bone) else bone for x in pts]
        cols = [col(x) if callable(col) else col for x in pts]
        self.emit(m, pts, f, bones, cols)

    def tube(self, m, points, r, bone, col, sides=6):
        ps = list(map(np.array, points))

        # A four-sided cord whose hidden half sits in the parent surface. RDP retains corners,
        # not arbitrary every-other samples; avoids spending most of the budget on hems.
        def reduce(q, epsilon):
            if len(q) < 3:
                return q
            ax = q[-1] - q[0]
            dl = np.linalg.norm(ax)
            ds = [
                np.linalg.norm(np.cross(v - q[0], ax)) / dl if dl > 1e-6 else np.linalg.norm(v - q[0]) for v in q
            ]
            k = int(np.argmax(ds))
            if callable(bone) and dl > 0.042 and len(q) > 2:
                # Even a perfectly straight bind-space seam bends through multiple weighted joints.
                # Do not collapse its sampling into one long edge that stretches across the pose.
                k = len(q) // 2
            elif ds[k] <= epsilon or k == 0 or k == len(q) - 1:
                return [q[0], q[-1]]
            return reduce(q[: k + 1], epsilon)[:-1] + reduce(q[k:], epsilon)

        if not isinstance(r, list) and len(ps) > 4:
            ps = reduce(ps, 0.0015 if r > 0.0038 else 0.0023)
        sides = 4 if not isinstance(r, list) and r <= 0.0055 else min(max(5, sides), 6)
        rows = []
        tangents = [unit(ps[min(k + 1, len(ps) - 1)] - ps[max(0, k - 1)]) for k in range(len(ps))]
        # Parallel transport avoids the old abrupt reference-axis switch on curved hems.
        frames = []
        last = None
        for k, t in enumerate(tangents):
            if last is None:
                ref = np.eye(3)[int(np.argmin(np.abs(t)))]
                a = unit(np.cross(t, ref))
            else:
                old = tangents[k - 1]
                axis = np.cross(old, t)
                c = float(np.dot(old, t))
                a = last + np.cross(axis, last) + np.cross(axis, np.cross(axis, last)) / max(1 + c, 1e-7)
                a = unit(a - np.dot(a, t) * t)
            frames.append(a)
            last = a
        for k, (p, t, a) in enumerate(zip(ps, tangents, frames)):
            b = unit(np.cross(t, a))
            rr = r[k] if isinstance(r, list) else r
            rows.append(
                [p + rr * (a * COS(2 * PI * i / sides) + b * SIN(2 * PI * i / sides)) for i in range(sides + 1)]
            )
        self.patch(m, rows, bone, col, flip=True)

    def own_hands_eyes(self):
        g = self.src
        for s, pr in enumerate(g.d["meshes"][0]["primitives"]):
            att = {k: g.array(v) for k, v in pr["attributes"].items()}
            f = g.array(pr["indices"]).reshape(-1, 3)
            keep = np.min(np.abs(att["POSITION"][f, 0]), axis=1) > 0.687
            if s == EYES:
                keep[:] = True
            f = f[keep]
            if not len(f):
                continue
            ids, remap = np.unique(f, return_inverse=True)
            bones = []
            for ji, wi in zip(att["JOINTS_0"][ids], att["WEIGHTS_0"][ids]):
                bones.append({self.names[j]: w for j, w in zip(ji, wi) if w > 0})
            col = att["COLOR_0"][ids] / 65535
            if s != EYES:
                col = np.asarray(col)
                col[:, :3] = np.maximum(col[:, :3], 0.76) * [0.79, 0.70, 0.60]
            # Same original rest vertices and bindings, only the finish of this class glove differs.
            self.emit(
                s,
                att["POSITION"][ids],
                remap.reshape(-1, 3),
                bones,
                col,
                None if s in (PLATE, RIM, LEATHER, CLOTH) else att["TEXCOORD_0"][ids],
                att["NORMAL"][ids],
            )

    def finish(self, path):
        g = self.out
        g.b = b""
        g.d["accessors"] = []
        g.d["bufferViews"] = []
        g.d["skins"][0]["inverseBindMatrices"] = g.extend(self.bind.astype("<f4"), "MAT4", 5126)
        prs = []
        # Authored low-gloss, iron/bronze have different metalness; cloth uses physically matte response.
        props = [
            ((1.0, 1.0, 1.0), 0.84, 0.40),
            ((1.0, 1.0, 1.0), 0.76, 0.44),
            ((1.0, 1.0, 1.0), 0.0, 0.82),
            None,
            None,
            ((1.0, 1.0, 1.0), 0.0, 0.88),
        ]
        for m, part in enumerate(self.parts):
            cols = props[m]
            if cols:
                rgb, met, rough = cols
                g.d["materials"][m]["pbrMetallicRoughness"].update(
                    {"baseColorFactor": [*rgb, 1.0], "metallicFactor": met, "roughnessFactor": rough}
                )
            attrs = {}
            for k, kind, fmt, tp in [
                ("POSITION", "VEC3", "<f4", 5126),
                ("NORMAL", "VEC3", "<f4", 5126),
                ("TEXCOORD_0", "VEC2", "<f4", 5126),
                ("COLOR_0", "VEC4", "u1", 5121),
                ("JOINTS_0", "VEC4", "u1", 5121),
                ("WEIGHTS_0", "VEC4", "<f4", 5126),
            ]:
                val = np.concatenate(part[k])
                if k == "COLOR_0":
                    val = np.rint(255 * np.clip(val, 0, 1))
                attrs[k] = g.extend(val.astype(fmt), kind, tp, k == "COLOR_0", k == "POSITION")
            face_indices = np.concatenate(part["indices"]).flatten()
            if face_indices.max() > 65535:
                raise ValueError("Armor surface exceeds its 16-bit index budget")
            ind = face_indices.astype("<u2")
            prs.append({"attributes": attrs, "indices": g.extend(ind, "SCALAR", 5123), "material": m})
        g.d["meshes"] = [{"name": "CovenantSpellguard", "primitives": prs}]
        embed_fabric(g)
        g.write(path)
        print(
            path,
            sum(np.concatenate(p["indices"]).shape[0] for p in self.parts),
            "triangles",
            Path(path).stat().st_size,
            "bytes",
        )


def side(s):
    return "_l" if s > 0 else "_r"


def trunkbone(p):
    # A deliberately soft spine waist; same 65 animation channels as warrior.
    return weights3(p[1], 0.99, 1.17, 1.34, "pelvis", "spine_02", "spine_03")


def weights3(v, l, m, h, a, b, c):
    if v < m:
        t = clamp((v - l) / (m - l))
        return {a: 1 - t, b: t}
    t = clamp((v - m) / (h - m))
    return {b: 1 - t, c: t}


def lathe(B, m, profiles, bone, col, n=24, lo=-PI, hi=PI, extra=None):
    n = max(12, round(n))
    rows = []
    for k, (y, rx, rz, zc) in enumerate(profiles):
        row = []
        for i in range(n + 1):
            a = lo + (hi - lo) * i / n
            p = vec3(rx * SIN(a), y, zc + rz * COS(a))
            row.append(extra(p, a, k) if extra else p)
        rows.append(row)
    # Around +Y, from low y to high y. Outward winding at front determined by increasing y.
    orient = (SIN((lo + hi) / 2), 0, COS((lo + hi) / 2))
    B.patch(m, rows, bone, col, outward=orient)
    return rows


def gem(B, m, center, dx, dy, height, bone, col):
    p = np.array(center)
    x = vec3(dx, 0, 0)
    y = vec3(0, dy, 0)
    z = vec3(0, 0, height)
    B.emit(m, [p + x, p + y, p - x, p - y, p + z], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], [bone] * 5, col)


def elliptical_y(a, rx, rz, y, z=-0.026):
    return vec3(rx * SIN(a), y, z + rz * COS(a))


# Cloth tiles (UV in top-down glTF units) are sewn panels, so each corner follows its own cut.
(
    CREAM,
    TABARD,
    BLUEBROCADE,
    HOOD,
    SLEEVE,
    BROWN,
    BOOTS,
    NEUTRAL,
    LINING,
    BELT,
    TRIM,
    STEEL,
    STEELPLAIN,
    BRONZE,
    INLAY,
    STEELDARK,
) = range(16)
IVORY = (0.91, 0.83, 0.63)
INDIGO = (0.44, 0.59, 0.73)
DARKSTEEL = (0.47, 0.63, 0.76)
OXIDE = (0.27, 0.42, 0.52)
SILVER = (0.84, 0.90, 0.92)
BRASS = (0.91, 0.67, 0.33)
DULLBRASS = (0.58, 0.48, 0.32)
SEAM = (0.26, 0.15, 0.08)
SUEDE = (0.24, 0.125, 0.07)
WHITE = (1.0, 1.0, 1.0)
TILE = 512
PAD = 7
ATLAS = TILE * 4


def fabric_uv(tile, u, v):
    u = np.asarray(u)
    v = np.asarray(v)
    return np.stack(
        (
            (tile % 4 * TILE + PAD + u * (TILE - 2 * PAD)) / ATLAS,
            (tile // 4 * TILE + PAD + v * (TILE - 2 * PAD)) / ATLAS,
        ),
        axis=-1,
    )


def cubic(p0, p1, p2, p3, steps=30):
    t = np.linspace(0.0, 1.0, steps)[:, None]
    p0, p1, p2, p3 = (np.array(q, float) for q in (p0, p1, p2, p3))
    return (1 - t) ** 3 * p0 + 3 * (1 - t) ** 2 * t * p1 + 3 * (1 - t) * t * t * p2 + t * t * t * p3


def create_fabric():
    """Draw original cut-dependent ornaments. Height is a raised thread field, not image-derived detail."""
    size = TILE
    d = size - 2 * PAD
    rng = np.random.default_rng(98742)
    canvas = Image.new("RGB", (ATLAS, ATLAS), (255, 255, 255))
    elevation = Image.new("L", (ATLAS, ATLAS), 128)
    roughness = Image.new("L", (ATLAS, ATLAS), 213)
    yy, xx = np.mgrid[:d, :d]

    # Standardized dyed woven fabric: narrow warp and weft with deterministic slow tonal variation.
    def weave(base, rough, leather=False, metal=False):
        wave = np.sin(2 * PI * xx / 4.1) * np.sin(2 * PI * yy / 4.4)
        fibers = rng.normal(0.0, 1.35, (d, d))
        dye = (
            2.8 * np.cos(xx * 0.034 + yy * 0.013)
            + 2.5 * np.sin(yy * 0.026 - xx * 0.011)
            + 1.7 * np.cos(xx * 0.10 - yy * 0.10)
        )
        if metal:
            # Directional hand-polish and broad mottled iron oxides. Purely original procedural field.
            small = rng.normal(0, 1.0, (d, d))
            oxid = (
                5 * np.sin(xx * 0.016 + yy * 0.018)
                + 4 * np.cos(xx * 0.041 - yy * 0.027)
                + 2.6 * np.sin(xx * 0.063 + yy * 0.022)
            )
            brush = 1.2 * np.sin(yy * 1.72 + np.sin(xx * 0.039) * 0.8) + 0.9 * np.cos(yy * 0.92 + xx * 0.01)
            height = 128 + 0.65 * brush + 0.53 * small
            value = oxid + brush * 0.72 + small
            rough = rough + oxid * 1.4 + 2.2 * brush
        elif leather:
            height = (
                128
                + (np.sin(xx * 0.18 + np.sin(yy * 0.75) * 0.6) + np.cos(yy * 0.21 + np.sin(xx * 0.68) * 0.8)) * 2.0
                + fibers
            )
            value = dye + fibers * 1.2 + 1.2 * np.sin(xx * 0.039 * yy * 0.016)
        else:
            height = 128 + 2.8 * wave + fibers * 0.38
            value = dye + fibers + 0.85 * wave
        image = Image.fromarray(np.uint8(np.clip(np.asarray(base).reshape(1, 1, 3) + value[:, :, None], 0, 255)))
        relief = Image.fromarray(np.uint8(np.clip(height, 0, 255)))
        r = Image.fromarray(np.uint8(np.clip(rough + fibers * 1.5, 0, 255)))
        return image, relief, r

    def finish(tile, img, relief, rough):
        # Extend edge texels through the padding to prevent atlas bleed through imported mipmaps.
        def extrude(i):
            a = np.asarray(i)
            return Image.fromarray(np.pad(a, ((PAD, PAD), (PAD, PAD)) + ((0, 0),) * (a.ndim - 2), mode="edge"))

        at = (tile % 4 * size, tile // 4 * size)
        canvas.paste(extrude(img), at)
        elevation.paste(extrude(relief), at)
        roughness.paste(extrude(rough), at)

    def tile_art(tile, base, ink, shadow, highlight, recipe, shadow_level=218, leather=False):
        img, z, rough = weave(base, shadow_level, leather, tile >= STEEL)
        cd = ImageDraw.Draw(img)
        hd = ImageDraw.Draw(z)
        rd = ImageDraw.Draw(rough)

        def pave(points, c=None, stroke=2.1, h=139, shine=194):
            pts = [(float(a) * d, float(b) * d) for a, b in points]
            sw = max(1, round(stroke * d / 500))
            color = c or ink
            cd.line(pts, shadow, width=sw + 3, joint="curve")
            cd.line(pts, color, width=sw, joint="curve")
            hd.line(pts, (256 - h if tile >= STEEL else h), width=sw + 1, joint="curve")
            rd.line(pts, shine, width=sw, joint="curve")

        def path(coords, c=None, stroke=2.8, h=145):
            pts = cubic(*coords)
            pave(pts, c, stroke, h)

        def leaf(cx, cy, ang, scale=0.058):
            a = np.array([COS(ang), SIN(ang)])
            b = np.array([-a[1], a[0]]) * 0.45
            c = np.array([cx, cy])
            left = cubic(c, c + a * scale * 0.17 + b * scale, c + a * scale * 0.78 + b * scale, c + a * scale)
            right = cubic(c + a * scale, c + a * scale * 0.66 - b * scale, c + a * scale * 0.22 - b * scale, c)
            poly = (np.vstack((left, right)) * d).tolist()
            poly = [tuple(q) for q in poly]
            cd.polygon(poly, fill=ink)
            hd.polygon(poly, fill=144)
            rd.polygon(poly, fill=187)
            pave([c, c + a * scale], highlight, 1.15, 145)

        def bud(x, y, rad=0.009, fill=None):
            box = ((x - rad) * d, (y - rad) * d, (x + rad) * d, (y + rad) * d)
            cd.ellipse(box, fill=fill or ink, outline=shadow, width=1)
            hd.ellipse(box, 143)
            rd.ellipse(box, 186)
            if rad > 0.012:
                cd.ellipse(
                    ((x - rad * 0.4) * d, (y - rad * 0.4) * d, (x + rad * 0.1) * d, (y + rad * 0.1) * d),
                    fill=highlight,
                )

        def border(x0=0.043, x1=0.957, y0=0.038, y1=0.962):
            for off, thick, c in [(0, 8, shadow), (0.012, 4, ink), (0.023, 1.6, highlight)]:
                pave(
                    [
                        (x0 + off, y0 + off),
                        (x1 - off, y0 + off),
                        (x1 - off, y1 - off),
                        (x0 + off, y1 - off),
                        (x0 + off, y0 + off),
                    ],
                    c,
                    thick,
                    138,
                )
            for edge, sgn in ((x0 + 0.038, 1), (x1 - 0.038, -1)):
                for y in np.linspace(y0 + 0.065, y1 - 0.065, 20):
                    bud(edge, y, 0.0047, highlight)
                    if recipe != "leather":
                        leaf(edge, y, 0.6 * sgn + (PI if sgn < 0 else 0), 0.027)

        def flower(cx, cy, r):
            for a in np.arange(8) * PI / 4 + PI / 8:
                a0 = vec3(COS(a), SIN(a), 0)[:2]
                h = np.array((cx, cy))
                leaf(*(h + a0 * r * 0.13), a, r)
            bud(cx, cy, r * 0.16, highlight)

        def filigree(x, y, sx=1, sy=1, k=0.9):
            # Hand-authored branching arabesque. The motifs do not encode heraldry, logos or source imagery.
            def t(u, v):
                return (x + sx * u * k, y + sy * v * k)

            path([t(0, 0), t(0.22, 0.01), t(0.19, 0.15), t(0.072, 0.19)], ink, 4.0)
            path([t(0.072, 0.19), t(-0.012, 0.21), t(-0.021, 0.11), t(0.046, 0.103)], highlight, 2.1)
            path([t(0.043, 0.01), t(0.15, -0.067), t(0.245, -0.075), t(0.221, -0.16)], ink, 3.5)
            path([t(0.221, -0.16), t(0.200, -0.222), t(0.134, -0.195), t(0.148, -0.155)], highlight, 2.0)
            path([t(0.015, 0.022), t(0.082, 0.08), t(0.123, 0.195), t(0.183, 0.260)], ink, 2.5)
            for ux, uy, an, sz in [
                (0.105, 0.06, -0.9, 0.062),
                (0.13, 0.09, 0.64, 0.064),
                (0.17, 0.16, -0.80, 0.05),
                (0.189, 0.225, 0.7, 0.05),
                (0.138, -0.03, -1.15, 0.05),
                (0.21, -0.078, 0.22, 0.042),
            ]:
                a = t(ux, uy)
                leaf(*a, M.atan2(sy * SIN(an), sx * COS(an)), sz * k)
            for a, b in [(0.195, 0.254), (0.235, -0.16), (0.066, 0.105)]:
                bud(*t(a, b), 0.007 * k)

        if recipe in ("cream", "bronze", "hood", "sleeve", "tabard"):
            # Very low-contrast damask in the thread field. Designed at a second scale so the broad
            # motif and folded hem remain readable even when the fine texture falls into mips.
            weak = tuple(int((8 * x + y) / 9) for x, y in zip(base, ink))
            weak_hi = tuple(int((8 * x + y) / 9) for x, y in zip(base, highlight))
            for yy0 in np.linspace(0.12, 0.88, 9):
                for xx0 in np.linspace(0.15, 0.85, 7):
                    path(
                        [
                            (xx0 - 0.020, yy0),
                            (xx0 - 0.017, yy0 - 0.018),
                            (xx0 + 0.017, yy0 - 0.018),
                            (xx0 + 0.020, yy0),
                        ],
                        weak,
                        1.0,
                        130,
                    )
                    path(
                        [
                            (xx0 - 0.020, yy0),
                            (xx0 - 0.017, yy0 + 0.018),
                            (xx0 + 0.017, yy0 + 0.018),
                            (xx0 + 0.020, yy0),
                        ],
                        weak_hi,
                        1.0,
                        131,
                    )
            border()
            if recipe in ("cream", "tabard"):
                for y, r in [(0.26, 0.15), (0.68, 0.15)] if recipe == "tabard" else [(0.50, 0.17)]:
                    # Oval medallion construction; diamond suspension, broad two tone ornaments read at 128 px.
                    a = np.linspace(0, 2 * PI, 100)
                    pp = [(0.5 + r * 1.42 * COS(t), y + r * SIN(t)) for t in a]
                    pave(pp, ink, 3.8)
                    pave([(0.5 + r * 1.29 * COS(t), y + r * 0.84 * SIN(t)) for t in a], highlight, 1.5)
                    flower(0.5, y, r * 0.55)
                    for sx in (-1, 1):
                        for sy in (-1, 1):
                            filigree(0.50 + sx * 0.018, y + sy * 0.10, sx, sy, 0.85)
                for sx in (-1, 1):
                    for sy in (-1, 1):
                        filigree(0.5 + sx * 0.045, 0.46 if recipe == "tabard" else 0.30, sx, sy, 0.58)
                pave([(0.50, 0.065), (0.50, 0.935)], ink, 1.0, 138)
            else:
                for y in (0.22, 0.50, 0.78):
                    for s in (-1, 1):
                        filigree(0.51, y, s, 1, 0.9)
                        filigree(0.51, y, s, -1, 0.70)
                    flower(0.50, y, 0.060)
                    for side in (-1, 1):
                        bud(0.50 + side * 0.27, y - 0.13, 0.010)
                for x in (0.17, 0.83):
                    pave([(x, 0.1), (x, 0.9)], highlight, 1.2)
        elif recipe in ("engraved", "medal"):
            border(0.048, 0.952, 0.055, 0.945)
            for y in (0.32, 0.68):
                for j in (-1, 1):
                    filigree(0.5, y, j, 1, 0.73)
            if recipe == "medal":
                for r, stroke in ((0.22, 5), (0.185, 2), (0.11, 3)):
                    a = np.linspace(0, 2 * PI, 90)
                    pave([(0.5 + r * COS(t), 0.5 + r * SIN(t)) for t in a], ink, stroke, 139, 135)
                flower(0.5, 0.5, 0.085)
        elif recipe == "leather":
            border(0.028, 0.972, 0.055, 0.945)
            for y in (0.1, 0.9):
                for x in np.linspace(0.065, 0.935, 34):
                    pave([(x - 0.006, y), (x + 0.006, y + 0.001)], highlight, 2, 137, 220)
            # natural scattered, tiny tan grain variation sampled in local longitudinal direction.
            for j in range(430):
                x, y = rng.uniform(0.035, 0.965, 2)
                dx = rng.uniform(0.001, 0.006)
                cd.line(
                    ((x * d, y * d), ((x + dx) * d, (y + 0.001) * d)),
                    fill=tuple(max(0, v - 8) for v in base),
                    width=1,
                )
        finish(tile, img, z, rough)

    tile_art(CREAM, (205, 186, 145), (165, 131, 77), (110, 83, 45), (243, 216, 161), "cream")
    tile_art(TABARD, (226, 207, 164), (176, 141, 80), (132, 98, 51), (251, 230, 183), "tabard")
    tile_art(BLUEBROCADE, (53, 62, 61), (155, 111, 68), (40, 29, 20), (197, 148, 89), "bronze")
    tile_art(HOOD, (115, 80, 47), (211, 177, 117), (71, 44, 26), (237, 203, 141), "hood")
    tile_art(SLEEVE, (92, 63, 43), (153, 104, 59), (53, 34, 23), (193, 137, 83), "sleeve")
    tile_art(BROWN, (73, 47, 31), (109, 76, 51), (44, 27, 19), (153, 109, 72), "brown")
    tile_art(BOOTS, (65, 39, 25), (104, 64, 34), (36, 19, 12), (149, 106, 63), "leather", 225, True)
    img = Image.new("RGB", (d, d), (255, 255, 255))
    finish(NEUTRAL, img, Image.new("L", (d, d), 128), Image.new("L", (d, d), 220))
    tile_art(LINING, (39, 26, 21), (77, 49, 30), (28, 17, 14), (105, 70, 41), "brown")
    tile_art(BELT, (51, 27, 15), (93, 47, 23), (30, 15, 9), (160, 114, 68), "leather", 215, True)
    tile_art(TRIM, (156, 114, 63), (211, 171, 105), (80, 53, 23), (243, 207, 142), "hood")
    tile_art(STEEL, (69, 91, 111), (57, 78, 95), (32, 46, 63), (137, 158, 176), "engraved", 145, True)
    tile_art(STEELPLAIN, (94, 114, 132), (79, 101, 122), (46, 57, 71), (157, 178, 191), "plain", 137, True)
    tile_art(BRONZE, (173, 129, 71), (118, 82, 39), (76, 44, 22), (207, 171, 101), "plain", 135, True)
    tile_art(INLAY, (78, 98, 116), (157, 121, 65), (42, 57, 68), (180, 190, 190), "medal", 147, True)
    tile_art(STEELDARK, (62, 76, 87), (93, 115, 130), (35, 48, 61), (141, 160, 171), "plain", 155, True)
    # Tangent-space fabric normal generated independently in each tile to suppress seam halos.
    norm = Image.new("RGB", (ATLAS // 2, ATLAS // 2), (128, 128, 255))
    for tile in range(16):
        x, y = (tile % 4 * size, tile // 4 * size)
        z = elevation.crop((x, y, x + size, y + size)).resize((size // 2, size // 2), Image.Resampling.LANCZOS)
        f = np.array(z, dtype=np.float32)
        dy, dx = np.gradient(f)
        n = np.stack((-dx * 0.11, -dy * 0.11, np.ones_like(f)), axis=2)
        n /= np.linalg.norm(n, axis=2)[:, :, None]
        norm.paste(Image.fromarray(np.uint8(np.clip(n * 127.5 + 127.5, 0, 255))), (x // 2, y // 2))
    R = roughness.resize((ATLAS // 2, ATLAS // 2), Image.Resampling.LANCZOS)
    metal = Image.new("L", R.size, 0)
    md = ImageDraw.Draw(metal)
    for tile in (STEEL, STEELPLAIN, BRONZE, INLAY, STEELDARK):
        x, y = tile % 4 * size // 2, tile // 4 * size // 2
        md.rectangle((x, y, x + size // 2 - 1, y + size // 2 - 1), fill=242 if tile != BRONZE else 206)
    mr = Image.merge("RGB", (Image.new("L", R.size, 255), R, metal))
    return canvas.resize((ATLAS // 2, ATLAS // 2), Image.Resampling.LANCZOS), norm, mr


def embed_fabric(g):
    g.d["samplers"] = [{"magFilter": 9729, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071}]
    g.d["images"] = []
    g.d["textures"] = []
    for name, im in zip(
        ("spellguard_fabric_color", "spellguard_thread_normal", "spellguard_fabric_roughness"), create_fabric()
    ):
        mem = io.BytesIO()
        im.save(mem, format="PNG", compress_level=8)
        data = mem.getvalue()
        g.b += bytes(-len(g.b) % 4)
        start = len(g.b)
        g.b += data
        bv = len(g.d["bufferViews"])
        g.d["bufferViews"].append({"buffer": 0, "byteOffset": start, "byteLength": len(data)})
        g.d["images"].append({"name": name, "mimeType": "image/png", "bufferView": bv})
        g.d["textures"].append({"sampler": 0, "source": len(g.d["images"]) - 1})
    for m in (PLATE, RIM, LEATHER, CLOTH):
        p = g.d["materials"][m]["pbrMetallicRoughness"]
        p.update(
            {
                "baseColorTexture": {"index": 0},
                "metallicRoughnessTexture": {"index": 2},
                "metallicFactor": 1.0 if m in (PLATE, RIM) else 0.0,
                "roughnessFactor": 1.0,
            }
        )
        g.d["materials"][m]["normalTexture"] = {
            "index": 1,
            "scale": 0.60 if m == CLOTH else (0.38 if m in (PLATE, RIM) else 0.28),
        }


def fabric_patch(
    B, m, rows, bon, tile, colors=WHITE, outward=None, uvrot=False, flip=False, uv_bounds=(0, 1, 0, 1)
):
    """Pattern follows the us/ts sewn panel parametrization, never a world-space projection."""
    a = np.asarray(rows, float)
    ny0, nx0 = a.shape[:2]

    def retained(grid, eps):
        keep = list(range(grid.shape[0]))
        i = 1
        while i + 1 < len(keep):
            k0, k1, k2 = keep[i - 1 : i + 2]
            p, q, r = grid[k0], grid[k1], grid[k2]
            frac = (k1 - k0) / (k2 - k0)
            e = np.linalg.norm(q - (p + (r - p) * frac), axis=1)
            span = np.linalg.norm(r - p, axis=1)
            # Keep exact non-linear panel bulges; near-straight 1 mm subdivisions contribute no shape.
            if np.max(e) < eps and (
                not callable(bon) or np.max(span) < (0.036 if tile in (TABARD, BLUEBROCADE, BELT) else 0.075)
            ):
                keep.pop(i)
            else:
                i += 1
        return np.array(keep)

    hints = 0.00095 if tile in (HOOD, TRIM, INLAY) else (0.00215 if m in (LEATHER, CLOTH) else 0.00145)
    ix = retained(a, hints)
    a = a[ix]
    jx = retained(np.transpose(a, (1, 0, 2)), hints)
    a = a[:, jx]
    ny, nx = a.shape[:2]
    pos = a.reshape(-1, 3)
    ii = np.arange(ny * nx).reshape(ny, nx)
    f = np.stack(
        (
            np.stack((ii[:-1, :-1], ii[1:, :-1], ii[:-1, 1:]), -1),
            np.stack((ii[:-1, 1:], ii[1:, :-1], ii[1:, 1:]), -1),
        ),
        axis=2,
    ).reshape(-1, 3)
    if outward is not None:
        mid = 2 * ((ny - 2) // 2 * (nx - 1) + (nx - 2) // 2)
        x, y, z = pos[f[mid]]
        flip ^= (np.cross(y - x, z - x) @ outward) < 0
    if flip:
        f = f[:, ::-1]
    u, v = np.meshgrid(jx / (nx0 - 1), ix / (ny0 - 1))
    U, V = (v, u) if uvrot else (u, v)
    U = uv_bounds[0] + (uv_bounds[1] - uv_bounds[0]) * U
    V = uv_bounds[2] + (uv_bounds[3] - uv_bounds[2]) * V
    col = [colors(p) if callable(colors) else colors for p in pos]
    b = [bon(p) if callable(bon) else bon for p in pos]
    B.emit(m, pos, f, b, col, fabric_uv(tile, U.ravel(), V.ravel()))


# New sculpted body. All original dimensions are in bind-space metres.
TORSO = [
    (0.988, 0.154, 0.115, -0.036),
    (1.035, 0.148, 0.108, -0.025),
    (1.085, 0.139, 0.107, -0.024),
    (1.155, 0.145, 0.126, -0.030),
    (1.235, 0.168, 0.145, -0.030),
    (1.322, 0.182, 0.146, -0.034),
    (1.399, 0.189, 0.142, -0.038),
    (1.447, 0.165, 0.117, -0.040),
    (1.480, 0.110, 0.089, -0.034),
]


def torso_point(y, a, bias=0):
    rx, rz, zc = (sample([(v[0], v[i]) for v in TORSO], y) for i in (1, 2, 3))
    wrinkle = 0.0038 * SIN(a * 6 + y * 18) * SIN(y * 15) ** 2 + 0.0018 * COS(11 * a - y * 21)
    return elliptical_y(a, rx + bias + wrinkle, rz + bias + wrinkle, y, zc)


def cloth_body(B):
    ys = np.linspace(0.988, 1.478, 11)
    angs = np.linspace(-PI, PI, 25)
    fabric_patch(
        B,
        CLOTH,
        [[torso_point(y, a) for a in angs] for y in ys],
        trunkbone,
        SLEEVE,
        lambda p: tint(WHITE, 0.80 + 0.14 * clamp((p[1] - 1) / 0.45)),
        outward=(0, 0, 1),
    )
    # Two separate tailored panels are sewn to the doublet. V shoulder yoke covers the curved upper cut.
    for back in (False, True):

        def panel(u, t):
            y = 1.038 + t * 0.417
            # The hand-tailored bodice nips at the waist before expanding under the collar.
            span = sample([(0, 0.75), (0.19, 0.66), (0.46, 0.73), (0.70, 0.84), (1, 0.77)], t)
            a = (2 * u - 1) * span + (PI if back else 0)
            return torso_point(y, a, 0.0055)

        rows = [[panel(u, t) for u in np.linspace(0, 1, 11)] for t in np.linspace(0, 1, 10)]
        fabric_patch(
            B,
            CLOTH,
            rows,
            trunkbone,
            BLUEBROCADE if back else CREAM,
            lambda p: tint(WHITE, 0.96),
            outward=(0, 0, -1 if back else 1),
        )
        for i in (0, -1):
            # Quarter seam is bound with a wide warm leather strip stitched to the actual cut.
            if not back:
                seam = []
                for t in np.linspace(0.03, 0.96, 16):
                    y = 1.038 + t * 0.417
                    span = sample([(0, 0.75), (0.19, 0.66), (0.46, 0.73), (0.70, 0.84), (1, 0.77)], t)
                    a0 = (-1 if i == 0 else 1) * span
                    seam.append([torso_point(y, a0 + da, 0.008) for da in (-0.077, -0.054, 0, 0.054, 0.077)])
                fabric_patch(B, LEATHER, seam, trunkbone, BELT, WHITE, outward=(0, 0, 1))
            B.tube(
                LEATHER, [r[i] + vec3(0, 0, -0.002 if back else 0.002) for r in rows], 0.0036, trunkbone, SEAM, 5
            )
            # Decorative topstitch near the seam, softly dyed leather welt.
            q = [panel(0.027 if i == 0 else 0.973, t) for t in np.linspace(0.07, 0.94, 30)]
            for a, b in zip(q[::2], q[1::2]):
                B.tube(CLOTH, [a, b], 0.0013, trunkbone, (0.68, 0.45, 0.23), 4)
    # Collar under the armored gorget: thick folded dark linen scarf with three actual pleats.
    for k in range(3):
        rows = []
        for y, rx, rz in [
            (1.487 + k * 0.018, 0.089, 0.085),
            (1.499 + k * 0.018, 0.098, 0.092),
            (1.513 + k * 0.018, 0.090, 0.085),
        ]:
            rows.append(
                [
                    elliptical_y(
                        a,
                        rx + 0.003 * COS(5 * a + k),
                        rz + 0.003 * SIN(4 * a - k),
                        y + 0.005 * COS(2 * a + k),
                        -0.03,
                    )
                    for a in np.linspace(-PI, PI, 33)
                ]
            )
        fabric_patch(B, CLOTH, rows, "neck_01", LINING, WHITE, outward=(0, 0, 1))

    # Two folded scarf layers beneath the cheek opening. The upper scarf follows the same
    # head/neck transition as the hood, so its dark fabric cannot emerge through brocade
    # when the original palm spell turns the head. The exterior hood is untouched.
    def inner_cowl_weight(q):
        w = clamp((q[1] - 1.515) / 0.105)
        return {"Head": w, "neck_01": 1.0 - w}

    for j in range(2):
        rows = []
        for y, r in [(1.526 + j * 0.020, 0.093), (1.540 + j * 0.020, 0.104), (1.556 + j * 0.020, 0.095)]:
            # Throat cushion remains visible in the front aperture; its upper sides are tucked
            # inside the actual rounded hood. No facial geometry or change to the pose.
            row = []
            for a in np.linspace(-PI, PI, 23):
                inward = (0.008 + 0.010 * smooth((y - 1.53) / 0.05)) * (0.30 + 0.70 * abs(SIN(a)))
                row.append(
                    elliptical_y(
                        a,
                        r - inward,
                        r * 0.86 - inward * 0.65,
                        y + 0.014 * COS(a) + 0.004 * SIN(4 * a + j),
                        -0.025,
                    )
                )
            rows.append(row)
        fabric_patch(B, CLOTH, rows, inner_cowl_weight, LINING, WHITE, outward=(0, 0, 1))
    B.own_hands_eyes()


def wrap_belt(B):
    # Stacked broad leather belts, one crossing the other with a fitted hip twist and heavy bronze hardware.
    def pt(a, u, j):
        y0 = [0.994, 1.044, 0.976][j] + [0.007, 0.013, 0.054][j] * SIN(a + 0.1 + j * 0.9)
        w = [0.059, 0.044, 0.037][j]
        y = y0 + w * u
        rx = 0.151 + 0.008 * j / 2 + 0.015 * COS(a) ** 2
        rz = 0.120 + 0.004 * j
        return elliptical_y(a, rx + 0.004 * SIN(PI * u), rz + 0.004 * SIN(PI * u), y - 0.004 * COS(4 * a), -0.027)

    for j in range(3):
        for back in (False, True):
            ang = np.linspace((-PI * 0.58 if not back else PI * 0.42), (PI * 0.58 if not back else PI * 1.42), 19)
            rows = [[pt(a, u, j) for a in ang] for u in (0, 0.09, 0.5, 0.91, 1)]
            fabric_patch(B, LEATHER, rows, "pelvis", BELT, WHITE, uvrot=True, outward=(0, 0, -1 if back else 1))
            for k in (0, -1):
                B.tube(LEATHER, rows[k], 0.0032, "pelvis", (0.20, 0.082, 0.031), 6)
    lathe(
        B,
        LEATHER,
        [
            (0.976, 0.153, 0.121, -0.028),
            (0.998, 0.153, 0.122, -0.027),
            (1.026, 0.151, 0.117, -0.027),
            (1.067, 0.145, 0.114, -0.028),
            (1.085, 0.143, 0.112, -0.028),
        ],
        "pelvis",
        (0.15, 0.067, 0.031),
        32,
    )
    # Three manufactured closed oval buckles: torsion, no floating jewels.
    for idx, (cx, yy, z, rx, ry) in enumerate(
        [
            (0.025, 1.072, 0.104, 0.032, 0.024),
            (-0.061, 1.023, 0.099, 0.023, 0.017),
            (0.091, 1.007, 0.084, 0.019, 0.013),
        ]
    ):
        center = vec3(cx, yy, z)
        p = []
        for r in (1, 0.78):
            p.append(
                [
                    center + vec3(rx * r * COS(a), ry * r * SIN(a), 0.006 * (1 - r) + 0.003 * SIN(a) ** 2)
                    for a in np.linspace(0, 2 * PI, 15)
                ]
            )
        fabric_patch(B, RIM, p, "pelvis", BRONZE, WHITE, outward=(0, 0, 1))
        B.tube(RIM, p[0], 0.0033, "pelvis", BRASS, 6)
        B.tube(
            RIM,
            [center + vec3(-rx * 0.85, -ry * 0.28, 0.008), center + vec3(rx * 0.74, ry * 0.22, 0.008)],
            0.0031,
            "pelvis",
            DULLBRASS,
            6,
        )
        if idx < 2:
            rivet(B, center - vec3(0, 0, 0.002), vec3(0, 0, 1), min(rx, ry) * 0.80, 0.005, "pelvis", BRONZE)
            rivet(B, center + vec3(0, 0, 0.002), vec3(0, 0, 1), min(rx, ry) * 0.46, 0.003, "pelvis", STEELDARK)

        for a in (PI / 4, PI * 0.75, 1.25 * PI, 1.75 * PI):
            gem(
                B,
                RIM,
                center + vec3(rx * 0.94 * COS(a), ry * 0.94 * SIN(a), 0.005),
                0.0028,
                0.0028,
                0.0015,
                "pelvis",
                SILVER,
            )
    for s in (-1, 1):
        # A short vertical fastening strip stitched through both wraps.
        q = [vec3(s * 0.137, 0.98 + 0.015 * i, -0.006) for i in range(8)]
        rows = [[x + vec3(0, 0, z) for z in (-0.014, 0, 0.014)] for x in q]
        fabric_patch(B, LEATHER, rows, "pelvis", BELT, WHITE, outward=(s, 0, 0))


def hood(B):
    """Draped cut hood with large open face and rolled embroidered hem; no humanoid skin."""
    # Interior is recessed and dark. Source eye panels are retained at their precise bind positions.
    lathe(
        B,
        VOID,
        [
            (1.548, 0.057, 0.071, -0.035),
            (1.590, 0.072, 0.092, -0.021),
            (1.66, 0.082, 0.104, -0.012),
            (1.71, 0.081, 0.107, -0.012),
            (1.770, 0.068, 0.09, -0.021),
            (1.805, 0.034, 0.043, -0.028),
        ],
        "Head",
        WHITE,
        27,
    )
    prof = [
        (1.494, 0.119, 0.104, 0.22),
        (1.526, 0.121, 0.120, 0.27),
        (1.557, 0.114, 0.129, 0.50),
        (1.590, 0.115, 0.139, 0.66),
        (1.630, 0.115, 0.143, 0.82),
        (1.680, 0.117, 0.143, 0.87),
        (1.722, 0.112, 0.138, 0.79),
        (1.760, 0.105, 0.134, 0.59),
        (1.787, 0.091, 0.116, 0.14),
        (1.80, 0.080, 0.105, 0.00),
        (1.819, 0.066, 0.090, 0.00),
        (1.831, 0.038, 0.055, 0.00),
        (1.836, 0.016, 0.028, 0.00),
        (1.840, 0.005, 0.014, 0.00),
    ]

    def drop(q):
        # Nape and neck fold follow the existing neck channel, brow stays fixed with eyes.
        w = clamp((q[1] - 1.515) / 0.105)
        return {"Head": w, "neck_01": 1 - w}

    for s in (-1, 1):

        def p(u, y):
            rx, rz, oldcut = [sample([(k[0], k[i]) for k in prof], y) for i in (1, 2, 3)]
            if y >= 1.790:
                f = 0.0
            elif y >= 1.55:
                oval = 0.090 * M.sqrt(max(0, 1.0 - ((y - 1.670) / 0.120) ** 2))
                if y < 1.583:
                    oval = max(oval, 0.033 + 0.014 * smooth((y - 1.55) / 0.033))
                f = M.asin(min(0.96, oval / max(rx, 1e-6)))
            else:
                f = M.asin(min(0.93, (0.029 + 0.004 * smooth((y - 1.494) / 0.056)) / max(rx, 1e-6)))
            angle = f + (PI - f) * u
            a = s * angle
            lower = clamp((1.65 - y) / 0.156)
            wave = (0.0037 + 0.007 * lower) * SIN(5 * a + 3 * y) + 0.0024 * COS(11 * a - 8 * y)
            yy = (
                y
                - 0.025 * lower * max(0, -COS(a))
                + 0.004 * SIN(a * 3) * lower
                - 0.021 * smooth((y - 1.745) / 0.095)
            )
            z = -0.031 + (rz + wave) * COS(a) + 0.031 * (1 - u) ** 4 * clamp((1.78 - y) / 0.075) - 0.009 * lower
            return vec3(s * (rx + wave) * SIN(angle), yy, z)

        ys = np.concatenate([np.linspace(1.494, 1.787, 20), np.linspace(1.793, 1.840, 7)])
        us = np.linspace(0, 1, 19)
        rows = [[p(u, y) for u in us] for y in ys]
        fabric_patch(
            B,
            CLOTH,
            rows,
            drop,
            HOOD,
            lambda q: tint(WHITE, 0.94 + 0.04 * clamp((q[1] - 1.53) / 0.30)),
            outward=(s, 0.1, 0),
        )
        # The hem at the face is continuous, folded inwards and has a broad woven braid of its own.
        outer = [p(0, y) for y in np.r_[np.linspace(1.494, 1.775, 24), 1.782, 1.787, 1.790]]
        inn = [q + vec3(-s * 0.007, -0.001, -0.007) for q in outer]
        fold = [
            [
                q + vec3(s * dx, 0, dz)
                for dx, dz in ((-0.007, -0.006), (-0.003, 0.001), (0.002, 0.002), (0.007, -0.001), (0.012, -0.003))
            ]
            for q in outer
        ]
        fabric_patch(B, CLOTH, fold, drop, TRIM, WHITE, outward=(s, 0, 1))
        fabric_patch(
            B, CLOTH, [[inn[i], outer[i]] for i in range(len(inn))], drop, LINING, WHITE, outward=(0, 0, 1)
        )
        B.tube(CLOTH, [q + vec3(s * 0.002, 0, 0.0025) for q in outer], 0.0022, drop, (0.42, 0.22, 0.09), 5)
        edge = []
        for q in outer:
            edge.append(
                [
                    q + vec3(-s * 0.006, -0.0008, -0.004),
                    q + vec3(-s * 0.010, -0.001, -0.001),
                    q + vec3(-s * 0.015, -0.002, -0.014),
                ]
            )
        fabric_patch(B, CLOTH, edge, drop, LINING, WHITE, outward=(0, 0, 1))

        # Raised stitch on the rear seam and around lower edge. Hood folds softly onto the nape.
        B.tube(CLOTH, rows[0], 0.0040, drop, (0.42, 0.25, 0.15), 6)
        B.tube(CLOTH, [r[-1] + vec3(s * 0.001, 0, -0.002) for r in rows], 0.0024, drop, (0.55, 0.36, 0.21), 5)
    # Close the last tiny crown gap, without cone or metal cap.
    # A tiny sewn crown closure: the same patterned cloth, no separate flat cap.
    angles = np.linspace(-PI, PI, 21)
    q = [vec3(0.006 * SIN(a), 1.819, -0.031 + 0.015 * COS(a)) for a in angles]
    pp = np.array(q[:-1] + [vec3(0, 1.822, -0.031)])
    N = len(pp) - 1
    fs = [(j, (j + 1) % N, N) for j in range(N)]
    if np.cross(pp[1] - pp[0], pp[-1] - pp[0])[1] < 0:
        fs = [(a, c, b) for a, b, c in fs]
    B.emit(
        CLOTH,
        pp,
        fs,
        ["Head"] * len(pp),
        WHITE,
        fabric_uv(HOOD, 0.5 + pp[:, 0] * 55, 0.5 + (pp[:, 2] + 0.031) * 20),
    )


def gorget(B):
    """Crescent blue-steel gorjal, bright turned edge/raised escutcheons / overlapping strapped shoulders."""

    def p(a, t, lift=0):
        f = max(COS(a), 0)
        bk = max(-COS(a), 0)
        si = abs(SIN(a))
        sg = 1 if SIN(a) > 0 else -1
        y = 1.514 - (0.061 + 0.116 * f + 0.028 * bk) * t + 0.004 * si * t
        # Shape the yoke around the ACTUAL cloth bust. It must neither cut through the
        # chest panel in neutral pose nor use a detached large box in the action pose.
        rtor = torso_point(min(y, 1.478), a, 0.015 + 0.005 * t)
        ring = elliptical_y(a, 0.104, 0.103, y, -0.031)
        blend = smooth((t - 0.03) / 0.58)
        q = lerp(ring, rtor, blend)
        q[1] = y
        # Rolled side edge attaches to pauldron. Casting side modestly lower/closer.
        q[0] += SIN(a) * (0.005 + 0.014 * t * si) * (1.0 - 0.18 * (sg < 0))
        q[2] += 0.010 * f * t + 0.007 * bk * t * COS(a)
        q += vec3(SIN(a) * lift * 0.6, lift, COS(a) * lift)
        return q

    def bon(q):
        base = trunkbone(q)
        s = 1 if q[0] > 0 else -1
        w = clamp((abs(q[0]) - 0.144) / 0.094) * 0.42
        return {**{n: v * (1 - w) for n, v in base.items()}, "clavicle" + side(s): w}

    # Full crescent front; back yoke is shorter and timbred. Each pressed blue steel quarter has its own UV.
    for sidea, sideb in [(-PI / 2, PI / 2), (PI / 2, 3 * PI / 2)]:
        ang = np.linspace(sidea, sideb, 23)
        rows = [[p(a, t, 0.004 * SIN(PI * t) ** 0.6) for a in ang] for t in (0, 0.09, 0.24, 0.46, 0.70, 0.91, 1)]
        fabric_patch(
            B,
            PLATE,
            rows,
            bon,
            STEEL,
            lambda q: tint(WHITE, 0.89 + 0.1 * abs(q[0]) / 0.23),
            outward=(SIN((sidea + sideb) / 2), 0.3, COS((sidea + sideb) / 2)),
        )
        B.tube(PLATE, rows[-1], 0.0052, bon, SILVER, 7)
        B.tube(RIM, rows[0], 0.003, bon, BRASS, 6)
        B.tube(PLATE, [p(a, 0.84, 0.0045) for a in ang], 0.0018, bon, SILVER, 5)
    # Rivets spaced between emblems. Each head is a genuine convex metal disk embedded in the plate.
    for a in np.linspace(-PI, PI, 16, endpoint=False):
        q = p(a, 0.86, 0.006)
        normal = unit((SIN(a), 0.4, COS(a)))
        rivet(B, q, normal, 0.0045, 0.0024, bon(q), BRONZE)
    # Center and paired crafted circular bosses read as actual metal fasteners.
    for a, t, rr in ((0, 0.61, 0.023), (-0.78, 0.59, 0.013), (0.78, 0.59, 0.013), (PI, 0.65, 0.014)):
        q = p(a, t, 0.0085)
        normal = unit((SIN(a), 0.40, COS(a)))
        rivet(B, q, normal, rr, 0.0055, bon(q), INLAY)
        rivet(B, q + normal * 0.0040, normal, rr * 0.69, 0.0018, bon(q), BRONZE)
        rivet(B, q + normal * 0.0055, normal, rr * 0.46, 0.0015, bon(q), STEELDARK)
        if abs(a) < 0.1:
            gem(B, RIM, q + normal * 0.0062, 0.007, 0.009, 0.0019, bon(q), BRASS)
    shoulder_lames(B)


def rivet(B, center, normal, r, h, bon, tile=BRONZE):
    n = unit(normal)
    ref = np.eye(3)[np.argmin(np.abs(n))]
    u = unit(np.cross(n, ref))
    v = unit(np.cross(n, u))
    m = RIM if tile == BRONZE else PLATE
    ring = []
    for radius, z in ((1.0, 0), (0.67, h * 0.80)):
        ring.append([center + n * z + r * radius * (u * COS(a) + v * SIN(a)) for a in np.linspace(0, 2 * PI, 9)])
    fabric_patch(B, m, ring, bon, tile, WHITE, outward=n)
    pts = np.array(ring[-1][:-1])
    P = np.vstack([pts, center + n * (h + 0.0008)])
    fs = [(i, (i + 1) % len(pts), len(pts)) for i in range(len(pts))]
    if np.dot(np.cross(P[1] - P[0], P[-1] - P[0]), n) < 0:
        fs = [(x, z, y) for x, y, z in fs]
    B.emit(
        m,
        P,
        fs,
        [bon] * len(P),
        WHITE,
        fabric_uv(tile, 0.5 + (P - center) @ u / (2 * r), 0.5 + (P - center) @ v / (2 * r)),
    )


def shoulder_lames(B):
    # Assembled, three descending shoulder blades with rounded turned corners. Each blade covers cloth,
    # not the entire upper arm. Broad shape lies over the shoulder rather than a ball centered on it.
    for s in (-1, 1):
        sf = side(s)
        center = vec3(s * 0.192, 1.456, -0.065)

        def move(q):
            t = clamp((abs(q[0]) - 0.184) / 0.06)
            return {"clavicle" + sf: 1 - t, "upperarm" + sf: t}

        strap = []
        for x, y, z in (
            (0.145, 1.495, -0.042),
            (0.162, 1.509, -0.050),
            (0.181, 1.521, -0.057),
            (0.204, 1.523, -0.063),
            (0.218, 1.513, -0.066),
        ):
            strap.append([vec3(s * x, y - 0.003 * abs(u), z + 0.026 * u) for u in np.linspace(-1, 1, 7)])
        fabric_patch(B, LEATHER, strap, move, BELT, lambda p: tint(WHITE, 0.83), outward=(0, 1, 0))
        for j, (at, bt, basewidth) in enumerate(
            ((0.001, 0.105, 0.074), (0.074, 0.161, 0.070), (0.137, 0.206, 0.076))
        ):
            if s < 0:
                at += 0.013
                bt -= 0.006
                basewidth *= 0.92
            rows = []
            # Quarter-saddle around upper arm, front/rear descending to a rolled edge.
            for d in np.linspace(0, 1, 5):
                row = []
                for u in np.linspace(-1, 1, 13):
                    phi = u * (1.68 - 0.17 * d)
                    x = at + (bt - at) * d + 0.022 * d * COS(phi) ** 2 - 0.018 * (1 - d) * abs(u) ** 3
                    r = basewidth * (1 - 0.045 * d) + 0.006 * SIN(PI * d)
                    top = 1.455 + r * COS(phi) + 0.006 * (j == 0) - 0.002 * j
                    z = center[2] + (r + 0.012) * SIN(phi)
                    # scallop top plates gracefully outward, narrower casting arm prevents idle shaft contact
                    row.append(vec3(s * (abs(center[0]) + x - 0.039), top, z))
                rows.append(row)
            fabric_patch(
                B,
                PLATE,
                rows,
                move,
                INLAY if j == 0 else STEEL,
                lambda q: tint(WHITE, 1.0 - j * 0.075),
                outward=(s * 0.28, 0.8, 0),
            )
            B.tube(PLATE, rows[-1], 0.0038, move, SILVER, 7)
            B.tube(PLATE, rows[0], 0.0027, move, INDIGO, 6)
            # subtle brass side pin, steel border, no fantastical spikes.
            for i in (3, -4):
                q = rows[3][i]
                rivet(B, q + vec3(0, 0.004, 0), unit((0, 0.7, 1 if i > 0 else -1)), 0.0048, 0.002, move(q), BRONZE)


def smooth(t):
    t = clamp(t)
    return t * t * (3 - 2 * t)


def leg_bon(s, p, upper=0.98, middle=0.73, lower=0.57):
    return weights3(-p[1], -upper, -middle, -lower, "pelvis", "thigh" + side(s), "calf" + side(s))


def coat_bone(s, p):
    sf = side(s)
    # Same safe hinge progression used for the knees/boots, with solidly joined hip.
    rear = clamp((-p[2] - 0.015) / 0.079)
    below = clamp((0.996 - p[1]) / 0.195)
    roll = smooth((0.815 - p[1]) / 0.174) if s < 0 else smooth((0.785 - p[1]) / 0.247)
    rear_calf = 0.98 * roll
    rear_thigh = 0.96 * below * (1 - rear_calf)
    outer_calf = 0.98 * roll
    outer_thigh = 0.90 * below * (1 - outer_calf)
    th = (1 - rear) * outer_thigh + rear * rear_thigh
    calf = rear * rear_calf + (1 - rear) * outer_calf
    return {"pelvis": 1 - th - calf, "thigh" + sf: th, "calf" + sf: calf}


def coat_point(s, u, t, offset=0):
    # Exact physical sweep of broad coat skirt. It is not a skirt cylinder: rear slit stays open.
    low = (0.452 if s > 0 else 0.637) + 0.081 * (1 - u) ** 2 + 0.044 * u * u
    if s < 0:
        low += 0.087 * smooth((u - 0.24) / 0.76)
    y = 1.012 - (1.012 - low) * t
    a0 = 0.56 + 0.14 * t + (0.13 if s < 0 else 0) * smooth(t / 0.35)
    a1 = PI - 0.018 - (1.04 + (0.51 if s < 0 else 0)) * smooth((t - 0.018) / 0.32)
    a = a0 + (a1 - a0) * u
    rx = sample(
        [(0, 0.154), (0.18, 0.202), (0.39, 0.238), (0.62, 0.276), (0.84, 0.322), (1, 0.337 if s > 0 else 0.235)], t
    )
    rz = sample(
        [(0, 0.126), (0.15, 0.158), (0.40, 0.183), (0.66, 0.208), (0.84, 0.237), (1, 0.258 if s > 0 else 0.213)], t
    )
    if s < 0:
        rx -= 0.105 * t**0.63
        rz -= 0.017 * t
    y += 0.018 * COS(3 * u * PI + 0.65) * t**1.8 + 0.016 * SIN(2 * PI * u) * t
    fold = (0.004 + 0.022 * t) * SIN(3 * PI * u + 0.40 * t) + 0.007 * t * t * SIN(7 * PI * u + 0.25)
    return elliptical_y(s * a, rx + fold + offset, rz + 0.62 * fold + offset, y, -0.031 - 0.021 * t)


def apron_point(s, u, t):
    y = 1.017 - 0.472000 * t
    # Same continuous brocade panel across the waist. A proper vent begins as the
    # two thigh bind fields diverge; the upper inner edge remains a sewn seam.
    slit = 0.037 * smooth((t - 0.36) / 0.50)
    outer = sample([(0, 0.103), (0.16, 0.123), (0.40, 0.125), (0.68, 0.134), (1, 0.149)], t)
    x = s * lerp(slit, outer, u)
    z = sample(
        [(0, 0.092), (0.11, 0.119), (0.23, 0.144), (0.46, 0.148), (0.65, 0.132), (0.84, 0.111), (1, 0.097)], t
    )
    z += 0.009 * SIN(PI * u) ** 1.2 + 0.004 * SIN(3 * PI * u) * SIN(PI * t) + 0.029 * smooth((t - 0.45) / 0.5)
    y += 0.013 * (u - 0.5) ** 2 * smooth((t - 0.66) / 0.34)
    return vec3(x, y, z)


def apron_bone(s, q):
    sf = side(s)
    # Independent textile leaves after the vent, no opposite-thigh draw at any point.
    base = smooth((0.859 - q[1]) / 0.181)
    edge = 0.22 * smooth((abs(q[0]) - 0.027) / 0.095) * smooth((0.98 - q[1]) / 0.148)
    thigh = base + (1 - base) * edge
    calf = 0.28 * smooth((0.625 - q[1]) / 0.09)
    # Uppermost part carries the joined belt, the vent opens before weight reaches the thigh.
    return {"pelvis": (1 - thigh) * (1 - calf), "thigh" + sf: thigh * (1 - calf), "calf" + sf: calf}


def surface_triangles(point, s):
    u = np.linspace(0, 1, 34)
    v = np.linspace(0, 1, 42)
    p = np.array([[point(s, x, y) for x in u] for y in v])
    ii = np.arange(len(u) * len(v)).reshape(len(v), len(u))
    f = np.stack(
        (
            np.stack((ii[:-1, :-1], ii[1:, :-1], ii[:-1, 1:]), -1),
            np.stack((ii[:-1, 1:], ii[1:, :-1], ii[1:, 1:]), -1),
        ),
        axis=2,
    ).reshape(-1, 3)
    return p.reshape(-1, 3)[f]


def first_shell_hit(tri, origin, direction):
    a = tri[:, 0, :]
    e1 = tri[:, 1, :] - a
    e2 = tri[:, 2, :] - a
    h = np.cross(direction, e2)
    den = np.einsum("ij,ij->i", e1, h)
    non = np.abs(den) > 1e-9
    inv = np.where(non, 1.0 / np.where(non, den, 1.0), 0.0)
    v = origin - a
    u = np.einsum("ij,ij->i", v, h) * inv
    q = np.cross(v, e1)
    z = (q @ direction) * inv
    d = np.einsum("ij,ij->i", e2, q) * inv
    passed = non & (u >= -1e-7) & (z >= -1e-7) & (u + z <= 1 + 1e-7) & (d > 0.009)
    return float(np.min(d[passed])) if np.any(passed) else float("inf")


def mix_weights(a, b, t):
    return {n: a.get(n, 0.0) * (1 - t) + b.get(n, 0.0) * t for n in sorted(set(a) | set(b))}


def trousers(B):
    # Soft trousers in warm tobacco cloth, gathered into the knee straps instead of greave cylinders.
    for s in (-1, 1):
        prof = [
            (0.985, 0.087, 0.106, -0.033),
            (0.949, 0.098, 0.121, -0.027),
            (0.906, 0.099, 0.124, -0.024),
            (0.853, 0.104, 0.129, -0.027),
            (0.795, 0.104, 0.121, -0.022),
            (0.735, 0.100, 0.113, -0.032),
            (0.672, 0.093, 0.106, -0.041),
            (0.62, 0.080, 0.091, -0.044),
            (0.576, 0.064, 0.073, -0.037),
            (0.55, 0.058, 0.067, -0.038),
        ]
        ys = np.linspace(0.985, 0.55, 17)
        ang = np.linspace(-PI, PI, 23)
        rows = []

        def p(y, a):
            rx, rz, z = [sample([(q[0], q[i]) for q in prof[::-1]], y) for i in (1, 2, 3)]
            v = clamp((0.985 - y) / 0.435)
            fold = (0.007 + 0.004 * SIN(v * 7 * PI)) * SIN(7 * a + v * 2.9) + 0.0045 * SIN(11 * a - v * 6) * SIN(
                PI * v
            ) ** 0.6
            center = 0.089 + 0.010 * SIN(PI * v)
            covered = SIN(PI * clamp((y - 0.55) / 0.43)) ** 0.7
            out = max(0, SIN(a))
            fr = max(0, COS(a))
            # Keep the inner draped trouser volume. Only fabric beneath the tailored coat
            # sides is tapered, with matching knee transition above the greave.
            return vec3(
                s * (center + (rx + fold - 0.014 * out**1.5 * covered) * SIN(a)),
                y + 0.004 * COS(5 * a + v * 3) * SIN(PI * v),
                z + (rz + fold - 0.009 * fr**1.5 * covered) * COS(a),
            )

        shell = surface_triangles(coat_point, s)
        apron = surface_triangles(apron_point, s)
        # The actual skirt cut is evaluated in bind-space. Under the opaque blue / cream
        # panels, taper the hidden trouser volume to the nearest ray hit with a real lining gap.
        # Match the covered trouser skin to the exact panel bind field at that hit.
        pos_grid = np.array([[p(y, a) for a in ang] for y in ys])
        rad = np.ones(pos_grid.shape[:2])
        book = {}
        for j, y in enumerate(ys):
            for k, a in enumerate(ang):
                q = pos_grid[j, k]
                old = leg_bon(s, q)
                # Even the exposed edge eases into the coat-following bind field; otherwise
                # adjacent hidden and uncovered vertices fight through different knees.
                field = 0.64 * smooth((SIN(a) - 0.03) / 0.70) * smooth((y - 0.56) / 0.13)
                old = mix_weights(old, coat_bone(s, q), field)
                v = clamp((0.985 - y) / 0.435)
                cx = s * (0.089 + 0.010 * SIN(PI * v))
                zc = sample([(r[0], r[3]) for r in prof[::-1]], y)
                origin = vec3(cx, q[1], zc)
                direction = unit(vec3(q[0] - cx, 0, q[2] - zc))
                original = np.linalg.norm((q - origin)[[0, 2]])
                blue = first_shell_hit(shell, origin, direction)
                cream = first_shell_hit(apron, origin, direction)
                hit = min(blue, cream)
                if not np.isfinite(hit):
                    book[j, k] = (origin, direction, original, old, old, 0.0)
                    continue
                # Extra clearance is beneath a panel, not an exterior silhouette reduction.
                target = max(0.027, hit - 0.023)
                rad[j, k] = min(1.0, target / max(original, 0.001))
                which = coat_bone if blue < cream else apron_bone
                cover = which(s, origin + direction * hit)
                follow = smooth((original + 0.063 - hit) / 0.062)
                book[j, k] = (origin, direction, original, old, cover, follow)
        # A tapered quarter beneath a hem is sewn with a gradual seam, not a sudden notch.
        for _ in range(2):
            rr = rad.copy()
            for j in range(len(ys)):
                for k in range(len(ang) - 1):
                    nb = [rr[j, (k - 1) % (len(ang) - 1)], rr[j, (k + 1) % (len(ang) - 1)]]
                    if j:
                        nb.append(rr[j - 1, k])
                    if j + 1 < len(ys):
                        nb.append(rr[j + 1, k])
                    rad[j, k] = min(rad[j, k], 0.70 * rr[j, k] + 0.30 * min(nb))
                rad[j, -1] = rad[j, 0]
        joint_names = ("pelvis", "thigh" + side(s), "calf" + side(s))
        # Smooth the weight derivatives across the covered/exposed edge, with the already
        # tailored 23 mm lining clearance preserving the exterior under animation.
        weights = []
        for j in range(len(ys)):
            wrow = []
            for k in range(len(ang)):
                _, _, _, old, coat, f = book[j, k]
                w = mix_weights(old, coat, f)
                wrow.append([w.get(n, 0.0) for n in joint_names])
            weights.append(wrow)
        weights = np.array(weights, dtype=float)
        for iteration in range(3):
            prev = weights.copy()
            for j in range(len(ys)):
                for k in range(len(ang) - 1):
                    nb = [prev[j, (k - 1) % (len(ang) - 1)], prev[j, (k + 1) % (len(ang) - 1)]]
                    if j:
                        nb.append(prev[j - 1, k])
                    if j + 1 < len(ys):
                        nb.append(prev[j + 1, k])
                    weights[j, k] = 0.64 * prev[j, k] + 0.36 * np.mean(nb, axis=0)
                weights[j, -1] = weights[j, 0]
        weights /= np.maximum(weights.sum(-1, keepdims=True), 1e-12)
        bone_map = {}
        for j in range(len(ys)):
            rows.append([])
            for k in range(len(ang)):
                o, d, length, old, coat, f = book[j, k]
                q = o + d * length * rad[j, k]
                rows[-1].append(q)
                bone_map[tuple(q)] = {n: w for n, w in zip(joint_names, weights[j, k])}

        def sewn(q):
            return bone_map[tuple(q)]

        fabric_patch(B, CLOTH, rows, sewn, BROWN, lambda p: tint(WHITE, 0.93), outward=(0, 0, 1))
        # Knee gathers in two soft collars and a leather binding.
        for j in range(2):
            y = 0.577 + 0.018 * j
            rr = [
                [p(y + k, a) + vec3(s * 0.002 * SIN(a), 0, 0.002 * COS(a)) for a in ang]
                for k in (-0.005, 0, 0.005)
            ]
            fabric_patch(
                B, CLOTH, rr, lambda q: leg_bon(s, q), BROWN, lambda q: tint(WHITE, 0.8), outward=(0, 0, 1)
            )
        inner_idx = int(np.argmin(np.abs(ang + 1.35)))
        seam = [np.asarray(r[inner_idx]) + vec3(-s * 0.002, 0, 0.001) for r in rows]
        B.tube(CLOTH, seam, 0.0017, lambda q: leg_bon(s, q), (0.17, 0.085, 0.047), 4)


def tails(B):
    """Asymmetric brocade coat: cream forward tabard, bronze-bound blue side leaves,
    shorter casting side. Split front and rear folds follow the original joint chain."""
    for s in (-1, 1):

        def bon(p):
            return coat_bone(s, p)

        def pt(u, t, offset=0):
            return coat_point(s, u, t, offset)

        us = np.linspace(0, 1, 17)
        ts = np.linspace(0, 1, 15)
        rows = [[pt(u, t) for u in us] for t in ts]
        fabric_patch(
            B,
            CLOTH,
            rows,
            bon,
            BLUEBROCADE,
            lambda p: tint(WHITE, 0.90 + 0.09 * clamp((p[1] - 0.47) / 0.55)),
            outward=(s, -0.1, -0.15),
        )
        # Lined edge catches the light, cut panels are visibly fabric on both sides.
        for which in ("front", "back", "bottom"):
            if which == "front":
                outer = [pt(0, t) for t in ts]
                inner = [pt(0.086, t, -0.001) for t in ts]
            elif which == "back":
                outer = [pt(1, t) for t in ts]
                inner = [pt(0.924, t, -0.001) for t in ts]
            else:
                outer = [pt(u, 1.0) for u in us]
                inner = [pt(u, 0.942, -0.001) for u in us]
            rr = [
                [a + (b - a) * t + vec3(s * 0.001, 0, 0.001) for a, b in zip(outer, inner)]
                for t in (0, 0.16, 0.60, 1.0)
            ]
            fabric_patch(B, LEATHER, rr, bon, BELT, WHITE, outward=(s, 0, 0))
            B.tube(CLOTH, outer, 0.0036, bon, (0.42, 0.225, 0.10), 6)
            B.tube(CLOTH, inner, 0.0017, bon, (0.72, 0.51, 0.27), 4)
        # Hidden underside only at lower turned portion: allows thin physical contrasting hem.
        under = [[pt(u, t, -0.0034) for u in us] for t in ts[-3:]]
        fabric_patch(B, CLOTH, under, bon, LINING, WHITE, outward=(-s, 0, 0.2))

        # Cream tabard is cut into two articulated leaves. The inner border meets at waist;
        # the lower center slit prevents the knees passing through a dead rigid sheet.
        def tp(u, t):
            return apron_point(s, u, t)

        def tb(q):
            return apron_bone(s, q)

        rr = [[tp(u, t) for u in np.linspace(0, 1, 11)] for t in np.linspace(0, 1, 17)]
        fabric_patch(
            B,
            CLOTH,
            rr,
            tb,
            TABARD,
            WHITE,
            outward=(0, 0, 1),
            uv_bounds=(0.5, 1, 0, 1) if s > 0 else (0.5, 0, 0, 1),
        )
        # Brown outer binding and under-slit folds below the joined embroidered top.
        B.tube(LEATHER, [r[-1] + vec3(0, 0, 0.001) for r in rr], 0.0041, tb, (0.38, 0.19, 0.076), 6)
        slit_edge = []
        for r in rr[6:]:
            q, r1 = r[:2]
            slit_edge.append(
                [
                    q + vec3(0, 0, 0.0018),
                    lerp(q, r1, 0.18) + vec3(0, 0, 0.0014),
                    lerp(q, r1, 0.34) + vec3(0, 0, 0.001),
                ]
            )
        fabric_patch(B, LEATHER, slit_edge, tb, BELT, lambda p: tint(WHITE, 0.91), outward=(0, 0, 1))
        B.tube(LEATHER, rr[-1], 0.0043, tb, (0.43, 0.24, 0.108), 6)
    # Short drape at the sacrum bridges the waist visually, without crossing the boot path.
    ys = [1.013, 0.978, 0.943, 0.911]
    rows = []
    for y in ys:
        t = (1.013 - y) / 0.102
        rows.append(
            [
                vec3(
                    (0.135 + 0.015 * t) * SIN(a), y + 0.009 * COS(3 * a) * t, -0.04 - (0.128 + 0.016 * t) * COS(a)
                )
                for a in np.linspace(-1.05, 1.05, 21)
            ]
        )
    fabric_patch(B, CLOTH, rows, "pelvis", SLEEVE, WHITE, outward=(0, 0, -1))
    B.tube(LEATHER, rows[-1], 0.0037, "pelvis", SEAM, 6)


def sleeve_round(B, s, part, xrows, texture, bon):
    """Wrinkled sleeve cylinder along the arm axis, with circumferential drapery rather than hard tubes."""
    rows = []
    for i, (x, ry, rz) in enumerate(xrows):
        t = i / max(1, len(xrows) - 1)
        row = []
        for a in np.linspace(-PI, PI, 17):
            y = 1.455 + ry * COS(a) + (0.0044 * SIN(a * 7 + t * 6) + 0.0035 * SIN(a * 4 - t * 13)) * COS(a)
            z = -0.066 - 0.008 * t + rz * SIN(a) + (0.004 * SIN(a * 8 + t * 5)) * SIN(a)
            row.append(vec3(s * x, y, z))
        rows.append(row)
    fabric_patch(B, part, rows, bon, texture, WHITE, outward=(0, 1, 0))
    return rows


def sleeves(B):
    for s in (-1, 1):
        sf = side(s)
        up = "upperarm" + sf
        fore = "lowerarm" + sf
        hand = "hand" + sf

        def aw(p):
            a = abs(p[0])
            t = smooth((a - 0.386) / 0.099)
            q = clamp((a - 0.184) / 0.06)
            return {"clavicle" + sf: (1 - q) * (1 - t), up: q * (1 - t), fore: t}

        sleeve_round(
            B,
            s,
            CLOTH,
            [
                (0.149, 0.038, 0.042),
                (0.163, 0.043, 0.048),
                (0.179, 0.050, 0.052),
                (0.198, 0.049, 0.053),
                (0.219, 0.051, 0.055),
                (0.239, 0.050, 0.052),
            ],
            LINING,
            aw,
        )
        prof = []
        for x in np.linspace(0.202, 0.480, 19):
            t = (x - 0.202) / 0.278
            r = sample(
                [
                    (0, 0.048),
                    (0.13, 0.049),
                    (0.29, 0.052),
                    (0.47, 0.052),
                    (0.68, 0.058),
                    (0.85, 0.059),
                    (1, 0.052),
                ],
                t,
            )
            r += (0.002 + 0.001 * SIN(t * 3 * PI)) * SIN(t * 11 * PI)
            prof.append((x, r, r * 0.91))
        rows = sleeve_round(B, s, CLOTH, prof, SLEEVE, aw)
        # A laced binding at the biceps and shoulder with a broad leather web below the metal.
        for x, rx in ((0.368, 0.059), (0.421, 0.061)):
            sleeve_round(
                B,
                s,
                LEATHER,
                [
                    (x - 0.014, rx * 0.98, rx * 0.922),
                    (x - 0.010, rx + 0.003, rx * 0.964),
                    (x + 0.010, rx + 0.003, rx * 0.964),
                    (x + 0.014, rx * 0.98, rx * 0.922),
                ],
                BELT,
                aw,
            )

        def fw(p):
            a = abs(p[0])
            t = smooth((a - 0.625) / 0.111)
            return {fore: 1 - t, hand: t}

        rr = []
        for x in np.linspace(0.439, 0.739, 15):
            t = (x - 0.439) / 0.30
            r = sample(
                [
                    (0, 0.057),
                    (0.12, 0.057),
                    (0.21, 0.061),
                    (0.39, 0.059),
                    (0.62, 0.051),
                    (0.78, 0.047),
                    (1, 0.045),
                ],
                t,
            )
            r += 0.0026 * COS(11 * PI * t)
            rr.append((x, r, r * 0.97))
        sleeve_round(B, s, CLOTH, rr, SLEEVE, fw)
        cuff = sleeve_round(
            B,
            s,
            LEATHER,
            [
                (0.650, 0.043, 0.048),
                (0.661, 0.047, 0.05),
                (0.675, 0.048, 0.049),
                (0.686, 0.046, 0.05),
                (0.702, 0.044, 0.049),
            ],
            BELT,
            fw,
        )
        B.tube(LEATHER, cuff[-1], 0.0033, fw, SEAM, 6)
        # Hollow flexible cuff reaches into the actual hand under the cast pose, not a gap.
        wristrows = []
        for x, y, z, ry, rz in (
            (0.635, 1.454, -0.067, 0.042, 0.047),
            (0.662, 1.453, -0.065, 0.046, 0.050),
            (0.686, 1.447, -0.065, 0.050, 0.054),
            (0.710, 1.435, -0.063, 0.049, 0.054),
            (0.733, 1.425, -0.057, 0.045, 0.051),
            (0.765, 1.412, -0.054, 0.041, 0.045),
        ):
            wristrows.append([vec3(s * x, y + ry * COS(a), z + rz * SIN(a)) for a in np.linspace(-PI, PI, 25)])

        def wm(point):
            t = smooth((abs(point[0]) - 0.626) / 0.106)
            return {fore: 1 - t, hand: t}

        fabric_patch(B, LEATHER, wristrows, wm, BELT, WHITE, outward=(0, 1, 0))
        # Tapering steel vambrace, channel crease and return. Partial arc leaves warm leather in elbow and wrist.
        xseq = np.linspace(0.478, 0.666, 10)
        rows = []
        for x in xseq:
            t = clamp((x - 0.478) / 0.188)
            amax = sample([(0, 0.79), (0.16, 1.04), (0.73, 1.10), (1, 0.81)], t)

            row = []
            for u in np.linspace(-1, 1, 13):
                a = u * amax
                r = sample([(0, 0.061), (0.10, 0.069), (0.38, 0.067), (0.73, 0.056), (1, 0.049)], t)
                # Curved central ridge catches blue-white specular strip.
                crest = 0.009 * (1 - abs(u)) ** 2 * SIN(PI * t) ** 0.5
                xx = x + 0.017 * (1 - t) * abs(u) ** 3 - 0.008 * t * (1 - abs(u))
                row.append(vec3(s * xx, 1.453 + (r + crest) * SIN(a), -0.071 + (r + crest + 0.004) * COS(a)))
            rows.append(row)
        fabric_patch(B, PLATE, rows, fore, STEEL, WHITE, outward=(0, 0, 1))
        for i in (0, -1):
            B.tube(PLATE, [r[i] for r in rows], 0.0035, fore, SILVER, 6)
        B.tube(PLATE, rows[0], 0.0032, fore, INDIGO, 6)
        B.tube(RIM, rows[-1], 0.0026, fore, BRASS, 6)
        # A split raised shield motif and edge bevel, not a flat printed bracer.
        cp = [rows[j][len(rows[j]) // 2] + vec3(0, 0, 0.0026) for j in range(2, len(rows) - 2)]
        B.tube(PLATE, cp, 0.0028, fore, PALE, 6)
        for q in (rows[2][6], rows[2][-7], rows[-3][5], rows[-3][-6]):
            rivet(B, q + vec3(0, 0, 0.0015), vec3(0, 0, 1), 0.0035, 0.0018, fore, BRONZE)


def boots_and_greaves(B):
    for s in (-1, 1):
        sf = side(s)
        shin = "calf" + sf
        foot = "foot" + sf
        # A shaped leather boot foot and folded shaft, same source toes and roll. No plate toe box.
        shoe_sections = [
            (-0.158, 0.027, 0.047),
            (-0.148, 0.041, 0.066),
            (-0.130, 0.048, 0.087),
            (-0.102, 0.051, 0.112),
            (-0.073, 0.053, 0.124),
            (-0.043, 0.052, 0.101),
            (-0.015, 0.054, 0.079),
            (0.019, 0.058, 0.066),
            (0.055, 0.060, 0.059),
            (0.083, 0.058, 0.054),
            (0.102, 0.051, 0.049),
            (0.118, 0.035, 0.039),
            (0.123, 0.016, 0.029),
        ]

        def section(z, rx, top, a):
            # Rounded physical toe box. Broad forefoot and curved vamp with a heel.
            y = 0.010 + (top - 0.010) * max(0, SIN(a)) ** 0.8
            x = s * 0.091 + rx * COS(a) + s * 0.005 * max(0, z / 0.123)
            return vec3(x, y, z)

        aa = np.linspace(0, PI, 21)
        rows = [[section(z, rx, top, a) for a in aa] for z, rx, top in shoe_sections]
        fabric_patch(B, LEATHER, rows, foot, BOOTS, WHITE, outward=(0, 1, 0))
        # End quarters and a dark stacked sole with a welt. Both are correctly weight-interpolated.
        for idx in (0, -1):
            row = np.array(rows[idx])
            c = row.mean(0)
            c[1] = 0.017
            pp = np.vstack((row, c))
            n = len(row)
            fs = [(j, (j + 1) % n, n) for j in range(n)]
            normal = np.array((0, 0, -1 if idx == 0 else 1))
            if np.dot(np.cross(pp[n // 2 + 1] - pp[n // 2], pp[-1] - pp[n // 2]), normal) < 0:
                fs = [(x, z, y) for x, y, z in fs]
            U = (pp[:, 0] - pp[:, 0].min()) / max(np.ptp(pp[:, 0]), 1e-4)
            V = (pp[:, 1] - 0.006) / 0.060
            B.emit(LEATHER, pp, fs, [foot] * len(pp), WHITE, fabric_uv(BOOTS, U, V))

        outline = [r[0] for r in rows] + [r[-1] for r in rows[::-1]]
        outline.append(outline[0])
        rr = []
        for h, c in ((0.001, 0.99), (0.003, 1.035), (0.010, 1.035), (0.014, 0.997)):
            row = []
            for q in outline:
                x = s * 0.091 + (q[0] - s * 0.091) * c
                row.append(vec3(x, h, q[2]))
            rr.append(row)
        fabric_patch(B, LEATHER, rr, foot, BOOTS, lambda p: tint(WHITE, 0.48), outward=(1, 0, 0))
        B.tube(LEATHER, rr[-1], 0.0025, foot, (0.20, 0.084, 0.032), 5)
        # Close the plantar surface while keeping toe flex from the original skeleton.
        pp = np.array(rr[0][:-1])
        cc = pp.mean(0)
        cc[1] = 0.001
        n = len(pp)
        v = np.vstack((pp, cc))
        fs = [(j, (j + 1) % n, n) for j in range(n)]
        if np.cross(v[1] - v[0], v[-1] - v[0])[1] > 0:
            fs = [(a, c, b) for a, b, c in fs]
        B.emit(
            LEATHER,
            v,
            fs,
            [foot] * len(v),
            (0.22, 0.12, 0.06),
            fabric_uv(
                BOOTS, (v[:, 0] - v[:, 0].min()) / np.ptp(v[:, 0]), (v[:, 2] - v[:, 2].min()) / np.ptp(v[:, 2])
            ),
        )
        # Curved vamp seam truly follows selected cross-section, no pointed whisker.
        topseam = [q + vec3(0, 0.0013, 0) for q in rows[8][2:-2]]
        B.tube(LEATHER, topseam, 0.0013, foot, (0.21, 0.08, 0.032), 4)

        # boot upper folds bridge ankle to greave; smooth skin follows ankle up to calf.
        def fond(p):
            t = smooth((p[1] - 0.115) / 0.12)
            return {foot: 1 - t, shin: t}

        # Continuous gathered leather around the ankle, folds curve diagonally around boot,
        # rather than three detached torus bands.
        gathers = []
        for y in np.linspace(0.090, 0.249, 21):
            t = (y - 0.090) / 0.159
            rad = sample([(0, 0.046), (0.22, 0.049), (0.55, 0.048), (0.78, 0.054), (1, 0.058)], t)
            row = []
            for a in np.linspace(-PI, PI, 21):
                f = 0.006 * M.exp(-(((y - (0.140 + 0.010 * SIN(2 * a + 0.45))) / 0.012) ** 2))
                f += 0.0045 * M.exp(-(((y - (0.194 - 0.011 * SIN(a + 0.7))) / 0.014) ** 2))
                f -= 0.0028 * M.exp(-(((y - (0.166 + 0.006 * COS(a))) / 0.009) ** 2))
                r = rad + f + 0.002 * COS(3 * a + t * 4) * SIN(PI * t)
                row.append(vec3(s * 0.091 + r * SIN(a), y, -0.087 + 0.112 * (y - 0.10) + (r + 0.003) * COS(a)))
            gathers.append(row)
        fabric_patch(B, LEATHER, gathers, fond, BOOTS, lambda p: tint(WHITE, 0.95), outward=(0, 0, 1))
        shaft = []
        for y in np.linspace(0.18, 0.570, 15):
            t = (y - 0.18) / 0.39
            rx = sample([(0, 0.046), (0.23, 0.055), (0.53, 0.066), (0.80, 0.067), (1, 0.057)], t)
            rz = rx + 0.003
            z = -0.089 + 0.053 * t
            shaft.append(
                [
                    vec3(
                        s * 0.091 + (rx + 0.004 * SIN(PI * t * 5 + a * 5)) * SIN(a),
                        y + 0.0036 * COS(a * 6) * SIN(PI * t),
                        z + (rz - 0.009 * max(0, COS(a)) + 0.002 * COS(a * 3 + t * 5)) * COS(a),
                    )
                    for a in np.linspace(-PI, PI, 21)
                ]
            )
        fabric_patch(B, LEATHER, shaft, shin, BOOTS, lambda p: tint(WHITE, 0.92), outward=(0, 0, 1))

        # Tall greave shell on the front of calf; rear is a stitched boot shaft.
        def shape(u, t):
            # The knee shield is a gothic kite, flares above the joint and falls into a chevron ridge.
            a = u * (1.14 - 0.21 * t)
            y = 0.549 - 0.350 * t + (0.035 * (1 - abs(u)) ** 1.4) * (1 - t) ** 3
            rx = sample([(0, 0.066), (0.085, 0.072), (0.28, 0.075), (0.58, 0.067), (1, 0.047)], t)
            rz = sample([(0, 0.071), (0.17, 0.079), (0.40, 0.074), (0.72, 0.062), (1, 0.052)], t)
            zc = -0.036 - 0.058 * t
            r = (1 - abs(u)) ** 1.9 * (0.009 + 0.006 * SIN(PI * t)) * SIN(PI * clamp(t + 0.15))
            return vec3(s * 0.091 + rx * SIN(a), y, zc + rz * COS(a) + r + 0.006 * max(0, COS(a)))

        U = np.linspace(-1, 1, 15)
        T = np.linspace(0, 1, 15)
        rows = [[shape(u, t) for u in U] for t in T]
        fabric_patch(B, PLATE, rows, shin, STEELPLAIN, lambda q: tint(WHITE, 0.94), outward=(0, 0, 1))
        for u in (-1, 1):
            B.tube(PLATE, [shape(u, t) for t in T], 0.0035, shin, SILVER, 6)
        B.tube(PLATE, rows[0], 0.0040, shin, PALE, 7)
        B.tube(PLATE, rows[-1], 0.0035, shin, INDIGO, 6)
        # Three chased chevron ridges, distinct from cylindrical mail; lower points trace the calf.
        for j, t in enumerate((0.18, 0.36, 0.55, 0.73)):
            pts = []
            for u in np.linspace(-0.91, 0.91, 25):
                q = shape(u, t + 0.12 * (1 - abs(u)) ** 1.14)
                q[2] += 0.0032
                q[0] += 0.0019 * SIN(u)
                pts.append(q)
            B.tube(PLATE, pts, 0.0028, shin, PALE, 6)
            # An actual low relief dark recess above the standing edge, smaller than a boss.
            shadow = []
            for u in np.linspace(-0.84, 0.84, 23):
                q = shape(u, t + 0.103 * (1 - abs(u)) ** 1.3 - 0.012)
                q[2] += 0.0019
                shadow.append(q)
            B.tube(PLATE, shadow, 0.0018, shin, OXIDE, 5)
        B.tube(
            PLATE, [shape(0, t) + vec3(0, 0, 0.0022) for t in np.linspace(0.10, 0.89, 27)], 0.0027, shin, SILVER, 6
        )
        for t in (0.07, 0.88):
            rr = []
            for dy in (-0.015, -0.010, 0.01, 0.015):
                row = []
                y = 0.549 - 0.350 * t + dy
                rt = 0.068 * (1 - t) + 0.050 * t
                for a in np.linspace(1.1, 2 * PI - 1.1, 25):
                    row.append(vec3(s * 0.091 + rt * SIN(a), y, -0.036 - 0.058 * t + (rt + 0.003) * COS(a)))
                rr.append(row)
            fabric_patch(B, LEATHER, rr, shin, BELT, WHITE, outward=(0, 0, -1))
            # Warm antique brass clasp deliberately flush to the side of leg; dark boot remains dominant below.
            rivet(
                B,
                vec3(s * 0.091 + rt, 0.549 - 0.35 * t, -0.036 - 0.058 * t),
                vec3(1, 0, 0),
                0.006,
                0.003,
                shin,
                BRONZE,
            )


# The back of the spellguard: what the player sees when she turns to cast at someone else.
COPE_WIDTH = [(0.42, 0.315), (0.80, 0.248), (1.02, 0.196), (1.20, 0.164), (1.36, 0.168), (1.462, 0.126)]
COPE_DEPTH = [(0.42, -0.352), (0.80, -0.276), (1.00, -0.236), (1.15, -0.222), (1.30, -0.222), (1.40, -0.206), (1.462, -0.180)]


def cope_point(u, t, lift=0.0):
    """The pleated cope that hangs from under the gorget: u -1 to 1 across, t 0 to 1 down to a fishtail hem."""
    hem = 0.640 - 0.175 * abs(u) ** 1.15 + 0.012 * COS(9 * u)
    y = 1.462 - (1.462 - hem) * t
    free = smooth((1.30 - y) / 0.55)
    pleat = (0.004 + 0.021 * free) * COS(u * PI * 4.5) + 0.007 * free * SIN(u * 5.3 + 0.8)
    x = u * sample(COPE_WIDTH, y)
    z = sample(COPE_DEPTH, y) + (0.066 - 0.020 * free) * abs(u) ** 2.2 - pleat - lift
    return vec3(x + 0.25 * pleat * u, y, z)


def cope_bone(q):
    # The trunk above, the hips below, and the hem leaves with whichever leg is behind it.
    if q[1] > 1.0:
        return trunkbone(q)
    left = smooth(0.5 + q[0] / 0.24)
    calf = 0.34 * smooth((0.74 - q[1]) / 0.22)
    thigh = 0.60 * smooth((0.98 - q[1]) / 0.34) * (1 - calf)
    legs = {"thigh_l": thigh * left, "thigh_r": thigh * (1 - left)}
    if left > 0.5:
        legs["calf_l"] = calf
    else:
        legs["calf_r"] = calf
    return {"pelvis": 1 - thigh - calf, **legs}


def back_regalia(B):
    us, ts = np.linspace(-1, 1, 37), np.linspace(0, 1, 20)
    fabric_patch(
        B,
        CLOTH,
        [[cope_point(u, t) for u in us] for t in ts],
        cope_bone,
        BLUEBROCADE,
        lambda q: tint(WHITE, 0.92 + 0.08 * clamp((q[1] - 0.5) / 0.6)),
        outward=(0, 0, -1),
    )
    # Bronze braid along both sides and the hem, with a round cord at the very edge.
    for s in (-1, 1):
        braid = [[cope_point(s * u, t, 0.004) for u in (0.835, 0.90, 0.955, 1.0)] for t in ts]
        fabric_patch(B, CLOTH, braid, cope_bone, TRIM, WHITE, outward=(0, 0, -1))
        B.tube(CLOTH, [cope_point(s, t, 0.003) for t in ts], 0.0058, cope_bone, (0.62, 0.42, 0.19), 6)
        B.tube(CLOTH, [cope_point(s * 0.835, t, 0.006) for t in ts], 0.0030, cope_bone, (0.76, 0.56, 0.28), 4)
        hem = [[cope_point(s * u, t, 0.004) for u in np.linspace(0, 0.84, 14)] for t in (0.925, 0.965, 1.0)]
        fabric_patch(B, CLOTH, hem, cope_bone, TRIM, WHITE, outward=(0, 0, -1), uvrot=True)
        B.tube(CLOTH, [cope_point(s * u, 1.0, 0.003) for u in np.linspace(0, 1, 16)], 0.0058, cope_bone, (0.62, 0.42, 0.19), 6)

    # The stole: two cream bands off the shoulders that meet at the waist and part again, bound and tasselled.
    for s in (-1, 1):

        def band(across, t):
            middle = sample([(0, 0.50), (0.34, 0.20), (0.50, 0.17), (1, 0.42)], t)
            wide = sample([(0, 0.17), (0.40, 0.125), (1, 0.165)], t)
            q = cope_point(s * (middle + across * wide), 0.02 + 0.80 * t, 0.013)
            q[2] = min(q[2], cope_point(s * middle, 0.02 + 0.80 * t, 0.017)[2] + 0.004 * abs(across))
            return q

        steps = np.linspace(0, 1, 18)
        fabric_patch(
            B,
            CLOTH,
            [[band(a, t) for a in (-1, -0.5, 0, 0.5, 1)] for t in steps],
            cope_bone,
            CREAM,
            WHITE,
            outward=(0, 0, -1),
        )
        for a in (-1, 1):
            B.tube(LEATHER, [band(a, t) for t in steps], 0.0046, cope_bone, (0.45, 0.25, 0.11), 6)
        B.tube(RIM, [band(a, 1.0) + vec3(0, 0, -0.002) for a in (-1.05, 0, 1.05)], 0.0075, cope_bone, BRASS, 6)
        for a in (-0.8, -0.4, 0, 0.4, 0.8):
            top = band(a, 1.0) + vec3(0, -0.004, -0.002)
            tail = [top, top + vec3(0, -0.026, -0.002), top + vec3(0.002 * a, -0.066, -0.004)]
            B.tube(CLOTH, tail, [0.0040, 0.0066, 0.0030], cope_bone, (0.80, 0.60, 0.30), 5)

    # Four clasps down the spine; the stone in each one wakes with the eyes (M_ArmorEyes).
    for y, r in ((1.350, 0.034), (1.245, 0.029), (1.145, 0.025), (1.055, 0.021)):
        t = (1.462 - y) / (1.462 - 0.652)
        q = cope_point(0.0, t, 0.018)
        n = unit((0, 0.05, -1))
        hold = cope_bone(q)
        rivet(B, q, n, r, 0.008, hold, INLAY)
        rivet(B, q + n * 0.006, n, r * 0.72, 0.005, hold, BRONZE)
        for a in range(4):
            way = vec3(SIN(a * PI / 2), COS(a * PI / 2), 0)
            rivet(B, q + way * r * 0.98 + n * 0.002, n, r * 0.24, 0.006, hold, BRONZE)
        stone = q + n * 0.011
        ring = [stone + r * 0.40 * vec3(SIN(-a * PI / 3), 1.35 * COS(-a * PI / 3), 0) for a in range(6)]
        faces = [(i, (i + 1) % 6, 6) for i in range(6)]
        if np.dot(np.cross(ring[1] - ring[0], stone + n * 0.01 - ring[0]), n) < 0:
            faces = [(a, c, b) for a, b, c in faces]
        B.emit(EYES, [*ring, stone + n * 0.012], faces, [hold] * 7, WHITE, np.full((7, 2), 0.5))

    fan_collar(B)


def fan_collar(B):
    """Five steel leaves that stand behind the hood, bronze-lipped: her outline from the back and from afar."""

    def hold(_q):
        return {"spine_03": 0.88, "neck_01": 0.12}

    for middle, tall, wide in ((0.0, 0.205, 0.25), (0.50, 0.185, 0.23), (-0.50, 0.185, 0.23), (0.98, 0.140, 0.20), (-0.98, 0.140, 0.20)):

        def leaf(across, t, lift=0.0):
            shape = sample([(0, 0.80), (0.45, 1.0), (0.78, 0.74), (1, 0.05)], t)
            a = PI + middle + across * wide * shape
            r = 0.158 + 0.076 * t + 0.030 * t * t + 0.012 * (1 - abs(across)) + lift
            return vec3(1.06 * r * SIN(a), 1.458 + tall * t, -0.036 + r * COS(a))

        grid = lambda lift: [[leaf(a, t, lift) for a in np.linspace(-1, 1, 7)] for t in np.linspace(0, 1, 8)]
        away = (SIN(PI + middle), 0, COS(PI + middle))
        fabric_patch(B, PLATE, grid(0.003), hold, STEEL, WHITE, outward=away)
        fabric_patch(B, PLATE, grid(-0.003), hold, STEELDARK, WHITE, outward=tuple(-v for v in away))
        edge = [leaf(-1, t) for t in np.linspace(0.05, 1, 9)] + [leaf(1, t) for t in np.linspace(1, 0.05, 9)]
        B.tube(RIM, edge, 0.0058, hold, BRASS, 6)
        B.tube(RIM, [leaf(0, t, 0.004) for t in np.linspace(0.08, 0.86, 6)], 0.0034, hold, BRASS, 5)
        rivet(B, leaf(0, 0.12, 0.005), unit(away), 0.009, 0.005, hold(None), BRONZE)


def make(base, output):
    if Path(base).resolve() == Path(output).resolve() or Path(output).resolve() == BASE.resolve():
        raise ValueError("Refusing to overwrite warrior")
    b = Body(base)
    cloth_body(b)
    wrap_belt(b)
    start = len(b.parts[CLOTH]["POSITION"])
    hood(b)
    # Identical points of the two woven hood halves share the curved cloth normal at crown and nape.
    part = b.parts[CLOTH]
    pv = np.concatenate(part["POSITION"][start:])
    nv = np.concatenate(part["NORMAL"][start:])
    uid, inv = np.unique(np.round(pv, 5), axis=0, return_inverse=True)
    nr = np.zeros_like(uid)
    np.add.at(nr, inv, nv)
    nr = nr[inv]
    nr /= np.maximum(np.linalg.norm(nr, axis=1)[:, None], 1e-9)
    off = 0
    for i in range(start, len(part["NORMAL"])):
        n = len(part["NORMAL"][i])
        part["NORMAL"][i] = nr[off : off + n]
        off += n
    gorget(b)
    trousers(b)
    tails(b)
    sleeves(b)
    boots_and_greaves(b)
    back_regalia(b)
    b.finish(output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Build Ascendancy's Covenant Spellguard mage")
    parser.add_argument("base", nargs="?", type=Path, default=BASE)
    parser.add_argument("output", nargs="?", type=Path, default=OUT)
    z = parser.parse_args()
    make(z.base, z.output)
