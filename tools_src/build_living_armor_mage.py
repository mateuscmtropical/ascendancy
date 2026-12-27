"""The Meridian Keeper: an open iron bell, overlapping cope and split orphrey hem.

Own mesh, no external model or texture. All dimensions in metres, +Y up, +Z front.
Run with Python 3 + numpy: python tools_src/build_living_armor_mage.py [base.glb output.glb]
Guardian armor is never rewritten. Original fingers and eye sparks retain their exact fit.
Wide supporting mantle, narrow casting shoulder; the robe is open at the knees. A weighted
toe roll is transferred from the source bindings instead of freezing the sabatons to the ankles.

Design references (shape/construction only; no assets or motifs copied):
Met 461113 (cope and orphrey), 464662 (hinged morse), 444408 (astrolabe), 35846 (vambrace);
Cleveland 1951.429 (Schongauer's engraved censer).
"""

import argparse
import copy
import json
import math as M
import struct
import tempfile
from collections import defaultdict
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT / "art/creatures/living_armor/living_armor_body.glb"
OUT = BASE.with_name("living_armor_mage.glb")
PLATE, RIM, LEATHER, VOID, EYES, CLOTH = range(6)
SIN, COS, PI = M.sin, M.cos, M.pi
METAL = (0.74, 0.86, 0.94)
PALE = (0.91, 0.88, 0.76)
GILT = (0.93, 0.73, 0.47)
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
        if uv is None and m in (PLATE, RIM):
            # Use the warrior's real 0.6 m box projection for the already loaded plaster normal.
            # A single XY projection squashes detail on crowns, sleeves and shoe tops. Split only
            # UV chart boundaries, keep authored normals and original skin weights on both sides.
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
            uv = np.column_stack((across, up)) / 0.6
        elif uv is None:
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
            if ds[k] <= epsilon or k == 0 or k == len(q) - 1:
                return [q[0], q[-1]]
            return reduce(q[: k + 1], epsilon)[:-1] + reduce(q[k:], epsilon)

        if not isinstance(r, list) and len(ps) > 4:
            ps = reduce(ps, 0.0015 if r > 0.0038 else 0.0023)
        sides = 3 if not isinstance(r, list) and r <= 0.0042 else min(sides, 4)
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
                col[:, :3] = np.maximum(col[:, :3], 0.68) * [0.70, 0.8, 0.85]
            self.emit(
                s,
                att["POSITION"][ids],
                remap.reshape(-1, 3),
                bones,
                col,
                att["TEXCOORD_0"][ids],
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
            ((0.232, 0.275, 0.30), 0.78, 0.52),
            ((0.49, 0.33, 0.15), 0.72, 0.49),
            ((0.12, 0.12, 0.13), 0.20, 0.82),
            None,
            None,
            ((0.85, 0.87, 0.88), 0.0, 0.92),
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
        g.d["meshes"] = [{"name": "MeridianKeeper", "primitives": prs}]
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
    n = max(8, round(n * 0.71))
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


def limb(B, m, center, direction, rings, bone, col, n=14):
    """Ring profiles on a slightly tapering vambrace or greave, never a scaled box."""
    n = max(8, round(n * 0.54))
    center = np.array(center)
    d = unit(direction)
    a = unit(np.cross((0, 0, 1), d))
    b = unit(np.cross(d, a))
    rows = []
    for distance, ra, rb in rings:
        rows.append(
            [
                center + d * distance + ra * a * COS(2 * PI * i / n) + rb * b * SIN(2 * PI * i / n)
                for i in range(n + 1)
            ]
        )
    B.patch(m, rows, bone, col, flip=True)
    return rows


def gem(B, m, center, dx, dy, height, bone, col):
    p = np.array(center)
    x = vec3(dx, 0, 0)
    y = vec3(0, dy, 0)
    z = vec3(0, 0, height)
    B.emit(m, [p + x, p + y, p - x, p - y, p + z], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], [bone] * 5, col)


def elliptical_y(a, rx, rz, y, z=-0.026):
    return vec3(rx * SIN(a), y, z + rz * COS(a))


def body(B):
    # The inner cuirass is open at the neck and underarms. Its stepped fauld floats on the pelvis.
    profiles = [
        (0.976, 0.148, 0.117, -0.029),
        (0.994, 0.151, 0.119, -0.026),
        (1.039, 0.130, 0.097, -0.026),
        (1.089, 0.119, 0.098, -0.022),
        (1.15, 0.139, 0.120, -0.024),
        (1.27, 0.171, 0.143, -0.024),
        (1.36, 0.183, 0.139, -0.024),
        (1.425, 0.172, 0.120, -0.038),
        (1.459, 0.104, 0.095, -0.033),
    ]
    lathe(B, PLATE, profiles, trunkbone, lambda p: tint(METAL, 0.72 + 0.16 * clamp((p[1] - 1) / 0.45)))
    for y, rx, rz in [(1.048, 0.132, 0.101)]:
        lathe(
            B,
            RIM,
            [(y, rx, rz, -0.024), (y + 0.005, rx + 0.002, rz + 0.002, -0.024), (y + 0.010, rx, rz, -0.024)],
            "spine_01",
            GILT,
        )
    # Gorget gives the empty vessel a throat, with no mannequin under the helm.
    lathe(
        B,
        LEATHER,
        [
            (1.443, 0.091, 0.073, -0.029),
            (1.467, 0.084, 0.075, -0.030),
            (1.505, 0.075, 0.070, -0.034),
            (1.534, 0.068, 0.066, -0.031),
        ],
        "neck_01",
        METAL,
        22,
    )
    # The inner rim is hidden by the mantle; do not spend vertices on a concealed second necklace.
    B.own_hands_eyes()


def corselet(B):
    """Over a load-bearing dark core, leaf-shaped hinged ribs converge at a low sternum keel.
    Side lacing and the opposite spine carry the smaller, four-piece back shell."""
    for back in (False, True):
        sign = -1 if back else 1
        for s in (-1, 1):
            for k in range(3):
                # Each lamina meets its neighbour at a different angle. Real ridgeline and bevel;
                # quiet eye-level shoulder, strongest interval central chest.
                upper = [1.181, 1.256, 1.322][k]
                rows = []
                for course in (0, 1, 2, 3, 4, 5):
                    row = []
                    for u in (0, 0.25, 0.55, 0.82, 1):
                        # A chased, oblique standing flute. The ridge is formed into the plate;
                        # it has no second floating outline and vanishes into the lateral hinge.
                        crest = 0.28 + 0.21 * u
                        v = (0.0, crest - 0.14, crest, crest + 0.16, 0.90, 1.0)[course]
                        a = 0.085 + 1.29 * u
                        lo = upper - 0.107 + 0.059 * SIN(PI * u * 0.88)
                        hi = upper + 0.034 + 0.048 * SIN(PI * u * 0.90)
                        y = hi + (lo - hi) * v
                        # Shift back crest so front/back are not mirrored. Shell tapers abruptly into the waist.
                        if back:
                            y += 0.023 + 0.018 * u
                        rx = sample([(1.07, 0.127), (1.15, 0.151), (1.26, 0.182), (1.39, 0.19), (1.47, 0.17)], y)
                        rz = sample([(1.07, 0.106), (1.15, 0.131), (1.26, 0.156), (1.36, 0.153), (1.47, 0.110)], y)
                        lift = (
                            0.002
                            + 0.004 * SIN(PI * v)
                            + 0.006 * (v > 0.8)
                            + (0.012 if course == 2 else -0.001) * (0.3 + 0.70 * SIN(PI * (u * 0.76 + 0.11)))
                        )
                        if back:
                            rz += 0.008
                        row.append(vec3(s * (rx + lift) * SIN(a), y, -0.027 + sign * (rz + lift) * COS(a)))
                    rows.append(row)
                col = tint(METAL, 0.42 + 0.16 * k) if not back else tint(METAL, 0.41 + 0.115 * k)
                B.patch(PLATE, rows, trunkbone, col, outward=(s * 0.58, 0, sign * 0.8))
                if k == 0 or k == 2:
                    B.tube(PLATE, rows[-1], 0.0035, trunkbone, PALE)
                # Broad straps from lateral edges lock the independent ribs to the waist.
        if not back:
            # Floating construction replaced by an actual hourglass-aperture front bridge.
            for s in (-1, 1):
                pts = [
                    vec3(s * x, y, z)
                    for x, y, z in (
                        (0.036, 1.384, 0.127),
                        (0.040, 1.344, 0.140),
                        (0.025, 1.286, 0.153),
                        (0.016, 1.202, 0.132),
                        (0.018, 1.14, 0.111),
                        (0.012, 1.092, 0.087),
                    )
                ]
                rr = [
                    [p + vec3(s * d, 0, hh) for d, hh in ((-0.006, -0.001), (0, 0.006), (0.007, -0.001))]
                    for p in pts
                ]
                B.patch(
                    RIM, rr, trunkbone, lambda p: tint(GILT, 0.76 + 0.16 * (p[1] - 1.08) / 0.32), outward=(0, 0, 1)
                )
        else:
            # Strong segmented spine keys, distinguish rear from front without a new texture.
            for y, z in ((1.168, -0.159), (1.107, -0.139)):
                pp = vec3(0, y, z)
                pts = [
                    pp + vec3(0, 0.035, -0.005),
                    pp + vec3(0.033, 0.004, 0),
                    pp + vec3(0, -0.023, -0.007),
                    pp + vec3(-0.033, 0.004, 0),
                    pp + vec3(0, 0.035, -0.005),
                ]
                B.tube(PLATE, pts, 0.005, trunkbone, PALE)
    # Real belt/fitted textile, not a hairline floating at pelvis.
    lathe(
        B,
        LEATHER,
        [
            (0.999, 0.146, 0.120, -0.026),
            (1.013, 0.146, 0.117, -0.026),
            (1.033, 0.140, 0.106, -0.026),
            (1.050, 0.138, 0.106, -0.026),
        ],
        trunkbone,
        PALE,
        22,
    )
    gem(B, RIM, (0, 1.017, 0.097), 0.036, 0.024, 0.009, "pelvis", GILT)


def hood(B):
    """A hollow bell hood forged from two cheek leaves plus one folded cap. An actual eye aperture."""
    # Keep the black interior recessed behind the two original eye sparks, not a black face surface in front.
    H0 = "Head"
    lathe(
        B,
        VOID,
        [
            (1.572, 0.058, 0.074, -0.002),
            (1.633, 0.086, 0.098, -0.002),
            (1.70, 0.082, 0.109, 0.000),
            (1.767, 0.070, 0.086, -0.006),
        ],
        H0,
        (1, 1, 1),
        24,
    )

    # Side fronts leave an ogee opening between them. Back grows toward the base like a short hood.
    def rad(t):
        return (
            sample([(0, 0.110), (0.12, 0.117), (0.45, 0.104), (0.72, 0.092), (1, 0.063)], t),
            sample([(0, 0.109), (0.12, 0.121), (0.45, 0.128), (0.72, 0.101), (1, 0.078)], t),
        )

    for s in (-1, 1):

        def pt(u, t):
            rx, rz = rad(t)
            first = sample([(0, 0.42), (0.13, 0.60), (0.42, 0.64), (0.65, 0.47), (1, 0.22)], t)
            a = s * (first + (PI - first) * u)
            sy = 1.594 + 0.214 * t - 0.021 * (1 - t) * (COS(a * 0.87) + 0.6)
            # Turn the outer cheek leaves forward, the nape backward.
            return elliptical_y(a, rx, rz, sy, -0.003 - 0.015 * t)

        rows = [[pt(i / 13, t) for i in range(14)] for t in (0, 0.12, 0.27, 0.45, 0.63, 0.80, 1)]
        B.patch(
            PLATE,
            rows,
            H0,
            lambda p: tint(METAL, 0.72 + 0.17 * clamp((p[1] - 1.55) / 0.25)),
            outward=(s, 0, -0.25),
        )
        B.tube(RIM, [pt(0, t) for t in (0, 0.12, 0.27, 0.45, 0.63, 0.8, 1)], 0.0038, H0, GILT, 6)
        B.tube(PLATE, rows[0], 0.006, H0, PALE, 6)
        # Thin rib sweeping from the low nape forward, cut in relief rather than drawn on the material.
        B.tube(PLATE, [pt(0.72 - 0.40 * t, t) for t in (0, 0.12, 0.27, 0.45, 0.63, 0.8, 1)], 0.0032, H0, PALE, 5)
    # Bell folds converge up to a small blunt finial, not a cone/witch hat.
    levels = [
        (1.737, 0.120, 0.141, 0.025),
        (1.743, 0.122, 0.143, 0.025),
        (1.753, 0.119, 0.137, 0.026),
        (1.785, 0.107, 0.123, 0.020),
        (1.825, 0.088, 0.106, 0.014),
        (1.863, 0.057, 0.078, -0.004),
        (1.895, 0.024, 0.039, -0.017),
        (1.902, 0.005, 0.015, -0.023),
    ]

    def crown(p, a, k):
        # A brim with a front arch, sides descending to the cheek.
        opening = 0.025 * COS(2 * a) * max(0, 1 - k / 5) + 0.008 * COS(a)
        reeding = 1 + 0.028 * COS(8 * a) * SIN(PI * k / (len(levels) - 1))
        p[0] *= reeding * 0.97
        p[2] = (p[2] - 0.02) * 0.83 + 0.012
        p[1] = 1.717 + (p[1] - 1.717) * 0.70 + opening
        return p

    def cap(a, t):
        k = max(0, min(len(levels) - 2, int(t)))
        f = t - k
        h, rx, rz, zc = lerp(levels[k], levels[k + 1], f)
        return crown(elliptical_y(a, rx, rz, h, zc), a, t)

    # Sector pairs on the side and rear carry through-cut pear-shaped apertures. A rolled wall
    # makes their dark interiors legible without black marks, extra textures or an emissive trick.
    dr = PI / 8
    bands = (0, 1, 2, 3, 5, 6, 7)
    for j in range(16):
        a0 = -PI + dr * j
        a1 = a0 + dr
        mid = (a0 + a1) * 0.5
        hue = tint(METAL, 0.52 + 0.12 * COS(mid * 6 + 0.4))
        for t0, t1 in zip(bands[:-1], bands[1:]):
            window = t0 == 3 and j in (1, 3, 5, 10, 12, 14)
            if not window:
                B.patch(
                    PLATE,
                    [[cap(a, t) for a in (a0, mid, a1)] for t in (t0, t1)],
                    H0,
                    hue,
                    outward=(SIN(mid), 0.22, COS(mid)),
                )
                continue
            # Seven sided rim fan and matching seven-sided window, centre remains unfilled.
            edge = [
                (0.0, 0.0),
                (0.5, 0.0),
                (1.0, 0.0),
                (1.0, 0.56),
                (1.0, 1.0),
                (0.5, 1.0),
                (0.0, 1.0),
                (0.0, 0.56),
            ]
            inn = [
                (0.25, 0.20),
                (0.5, 0.13),
                (0.75, 0.20),
                (0.76, 0.43),
                (0.63, 0.66),
                (0.5, 0.84),
                (0.37, 0.66),
                (0.24, 0.43),
            ]

            def physical(xy):
                u, v = xy
                return cap(a0 + dr * u, t0 + (t1 - t0) * v)

            rim = [physical(uv) for uv in inn]
            outside = [physical(uv) for uv in edge]
            # Finite thickness of a repousse bronze lip, with a darker oxidised inside wall.
            inner = []
            for q in rim:
                inward = unit([q[0], 0.05, q[2]]) * 0.0038
                inner.append(q - inward)
            p0 = rim + [rim[0]]
            p1 = outside + [outside[0]]
            pr = inner + [inner[0]]
            B.patch(PLATE, [p0, p1], H0, hue, outward=(SIN(mid), 0.32, COS(mid)))
            # Surface normal is into the open hole. Double wall not needed.
            for i in range(len(rim)):
                n = (i + 1) % len(rim)
                direction = np.mean(rim, axis=0) - (rim[i] + rim[n]) * 0.5
                B.patch(RIM, [[rim[i], rim[n]], [inner[i], inner[n]]], H0, tint(GILT, 0.68), outward=direction)
    around = [cap(a, 1) for a in np.linspace(-PI, PI, 33)]
    B.tube(RIM, around, 0.0038, H0, GILT, 5)
    # Cast meridians flank the perforated chambers. One polished front ridge, two blue steel spines.
    for a in (0.0, -0.5 * PI, 0.5 * PI):
        B.tube(
            RIM if a == 0 else PLATE,
            [cap(a, t) for t in (2.0, 3.0, 4.0, 5.0, 6.0, 7.0)],
            0.0036,
            H0,
            GILT if a == 0 else PALE,
            5,
        )
    for s in (-1, 1):
        # The projecting jaw lip is a shield-shaped curled plate below the void, not a painted face.
        rr = [
            [vec3(s * x, yy, zz) for x, yy, zz in pts]
            for pts in (
                ((0.002, 1.621, 0.093), (0.032, 1.625, 0.092), (0.061, 1.642, 0.087), (0.077, 1.661, 0.075)),
                ((0.002, 1.603, 0.091), (0.031, 1.606, 0.093), (0.057, 1.618, 0.092), (0.077, 1.642, 0.077)),
                ((0.002, 1.588, 0.068), (0.030, 1.592, 0.075), (0.056, 1.606, 0.076), (0.076, 1.63, 0.069)),
            )
        ]
        B.patch(PLATE, rr, H0, tint(METAL, 0.76), outward=(s * 0.3, 0, 1))


def mantle(B):
    # A short load-bearing cope over iron: leaves run to the sides of a functional, hinged chest clasp.
    # Larger rear surface, clear unlocked arm arcs; no pauldron pretending to be a human shoulder.
    def pt(s, u, t, layer=0):
        # Front wings scallop inwards, back hangs past the scapula. Weight shoulder extremities, not chest, to clavicles.
        st = sample([(0, 0.07), (0.45, 0.235), (1, 0.39)], t)
        a = s * (st + (PI - st) * u)
        front = max(0, COS(a))
        back = max(0, -COS(a))
        sidew = abs(SIN(a))
        rx = 0.091 + t * (0.142 + 0.057 * sidew)
        if layer == 1:
            rx *= 1.016
        rz = 0.089 + t * (0.076 + 0.040 * back - 0.013 * sidew)
        y = 1.545 - t * (0.127 + 0.095 * back + 0.061 * front) + 0.012 * COS(3 * a + 0.45) * t * t
        z = -0.036 + rz * COS(a)
        x = rx * SIN(a)
        # weave follows long radial folds; do not texture paint physical seams.
        # The staff shoulder folds back. A cutaway at the forequarter opens the wood's
        # real idle/release sweep without changing the grip or horn/animation.
        side_cut = clamp((sidew - 0.40) / 0.56) * t * t
        x *= 1 - (0.23 if s < 0 else 0.14) * side_cut
        z -= 0.029 * front * side_cut
        # Front cape must cover the upper course of steel; keep genuine overlap instead of z-fighting.
        z += 0.044 * front**2 * min(1, t * 2.5)
        # The open spin casts the back of the staff across the noncasting scapula at +.18,1.37,-.17.
        rear_tuck = max(0, -COS(a)) * clamp((sidew - 0.38) / 0.45) * t * t
        z += 0.052 * rear_tuck
        y += 0.049 * rear_tuck
        x *= 1 - 0.16 * rear_tuck
        y += (0.053 if s < 0 else 0.041) * side_cut
        a_detail = 0.006 * t * t * SIN(7 * abs(a) + 0.4)
        return vec3(x + a_detail * SIN(a), y, z + a_detail * COS(a))

    def bon(p):
        s = 1 if p[0] > 0 else -1
        q = clamp((abs(p[0]) - 0.125) / 0.12) * 0.78
        return {"spine_03": 1 - q, "clavicle" + side(s): q}

    for s in (-1, 1):
        rows = [[pt(s, i / 15, t) for i in range(16)] for t in (0, 0.085, 0.31, 0.58, 0.88, 1)]
        B.patch(
            CLOTH,
            rows,
            bon,
            lambda p: tint(TEAL, 0.83 + 0.13 * SIN(15 * p[0] - 9 * p[2])),
            outward=(s, -0.1, -0.1),
        )
        # Rolled ochre hem and a dented silver seam, distinctly thinner than cloth.
        B.tube(RIM, rows[-1], 0.0038, bon, GILT, 6)
        B.tube(CLOTH, [pt(s, i / 15, 0.92) for i in range(16)], 0.0031, bon, LINEN, 5)
        B.tube(RIM, [pt(s, 0, t) for t in (0, 0.085, 0.31, 0.58, 0.88, 1)], 0.0041, bon, GILT, 6)
        # Small overlapping articulated shoulder lames; three planes, no satin fully rounded domes.
        for idx, (t0, t1) in enumerate(((0.07, 0.36), (0.34, 0.66), (0.61, 0.80))):
            us = np.linspace(0.18, 0.80, 10)
            rs = []
            for k, t in enumerate((t0, (t0 + t1) * 0.5, t1)):
                row = []
                for u in us:
                    edge = (u - 0.18) / 0.62
                    scall = 0.044 * SIN(PI * edge)
                    p = pt(s, u, t + scall * (k / 2), 1)
                    p[1] += 0.010 + 0.008 * COS(PI * edge)
                    p[0] *= 1.012
                    p[2] += (p[2] + 0.036) * 0.03
                    row.append(p)
                rs.append(row)
            B.patch(
                PLATE, rs, bon, lambda p: tint(METAL, 0.81 + 0.14 * (p[1] - 1.35) / 0.16), outward=(s, 0.5, -0.1)
            )
            B.tube(RIM if idx == 0 else PLATE, rs[-1], 0.0028, bon, GILT if idx == 0 else PALE, 5)
        # Original open hinge clasp: asymmetrical two disks interlock at sternum, bronze pins.
    c = vec3(0, 1.398, 0.169)
    for s in (-1, 1):
        ctr = c + vec3(s * 0.023, 0, -0.002)
        # Plates flare on the fabric, narrow toward the hinge. Back bevel is a true second contour.
        outline = [
            (0.004, -0.017),
            (0.027, -0.024),
            (0.047, -0.009),
            (0.048, 0.011),
            (0.028, 0.026),
            (0.005, 0.014),
        ]
        front = [c + vec3(s * x, y, 0.002 - 0.10 * x) for x, y in outline]
        back = [p + vec3(-s * 0.002, 0, -0.0065) for p in front]
        face = front + [ctr + vec3(0, 0, 0.009)]
        tris = [(i, (i + 1) % 6, 6) if s > 0 else (i, 6, (i + 1) % 6) for i in range(6)]
        B.emit(RIM, face, tris, ["spine_03"] * 7, tint(GILT, 0.83))
        for i in range(6):
            j = (i + 1) % 6
            B.patch(
                PLATE,
                [[front[i], front[j]], [back[i], back[j]]],
                "spine_03",
                tint(METAL, 0.49),
                outward=(s * 0.55, 0.05, 1),
            )
        # An enamel recess inset on the left plate and a burnished tracker on the right.
        gem(B, PLATE, ctr + vec3(0, 0, 0.010), 0.012, 0.014, 0.003, "spine_03", GLASS if s > 0 else PALE)
    B.tube(RIM, [c + vec3(0, -0.020, 0.003), c + vec3(0, 0.020, 0.003)], 0.005, "spine_03", GILT, 5)
    # Small short linkage sits on top of front opening. It should read as an engineered fastening, not a cross.
    for s in (-1, 1):
        B.tube(
            RIM,
            [c + vec3(s * 0.038, 0, 0), c + vec3(s * 0.062, 0.012, -0.008), c + vec3(s * 0.077, 0.024, -0.017)],
            0.0042,
            "spine_03",
            GILT,
            6,
        )
    # Dorsal leaf/point like a flattened cope hood. Front and rear silhouettes are intentionally not mirror copies.
    rows = []
    for rx, y, z in (
        (0.109, 1.47, -0.171),
        (0.098, 1.397, -0.199),
        (0.067, 1.320, -0.214),
        (0.029, 1.25, -0.200),
        (0.0018, 1.227, -0.182),
    ):
        rows.append([vec3(rx * u, y + 0.013 * abs(u), z + 0.024 * u * u) for u in np.linspace(-1, 1, 9)])
    B.patch(CLOTH, rows, "spine_03", LINEN, outward=(0, 0, -1))
    for i in (0, 8):
        B.tube(RIM, [r[i] for r in rows], 0.0030, "spine_03", GILT, 5)


def skirts(B):
    """A divided cassock, hollow beneath. Each side is one piece with woven bands laid ON it,
    not separate rigid ribbons. The lower hem hangs near the leg from a longitudinal pleat."""
    for s in (-1, 1):
        suf = side(s)

        def bon(p):
            # Same weights used by the greave at knee level, to limit poke-through under full flexion.
            return weights3(-p[1], -0.989, -0.695, -0.410, "pelvis", "thigh" + suf, "calf" + suf)

        def pt(u, t):
            # A half-wrap around the waist becomes a leg-local full lantern cut at the inside knee.
            a0 = 0.075
            a1 = PI - 0.045
            wa = a0 + (a1 - a0) * u
            # Outer surfaces are seamless through the anterior/lateral/posterior sides; flare comes from side/back.
            a = u * 1.02 * PI - 0.025
            # small projected vertical stem from the lower skirt, rather than a tentacle in sagittal profile
            btn = 0.39 + 0.16 * abs(COS(a)) ** 2 + 0.038 * COS(2 * a + 0.6) + 0.02 * COS(6 * a + 0.35)
            y = 1.034 + (btn - 1.034) * t
            center = clamp(t / 0.49) * 0.089
            rx = sample([(0, 0.145), (0.13, 0.172), (0.32, 0.159), (0.53, 0.122), (0.76, 0.142), (1, 0.157)], t)
            rz = sample([(0, 0.121), (0.12, 0.144), (0.28, 0.153), (0.55, 0.132), (0.78, 0.122), (1, 0.118)], t)
            # Gradual movement of the roll toward the outside of each leg; cloth never lies >12cm in front of the shin.
            x = s * (center + rx * SIN(a))
            z = -0.026 + rz * COS(a) - 0.031 * t
            fold = 0.004 + 0.009 * t
            x += s * fold * SIN(a) * COS(a * 7 + 1.2 * t)
            z += fold * 0.64 * COS(a) * COS(a * 7 + 1.2 * t)
            # At belt, connect along actual waist ellipse rather than folding two closed trouser tubes.
            c = clamp(t / 0.38)
            x = (1 - c) * s * (0.146 * SIN(wa)) + c * x
            return vec3(x, y, z)

        us = np.array(
            [0, 0.035, 0.079, 0.119, 0.151, 0.235, 0.313, 0.39, 0.48, 0.57, 0.644, 0.725, 0.81, 0.91, 0.966, 1.0]
        )
        ts = (0, 0.085, 0.24, 0.42, 0.61, 0.80, 0.91, 0.966, 1.0)

        def band(u1, u2, mat, col):
            sub = [float(u) for u in us if u1 <= u <= u2]
            if sub[0] != u1:
                sub = [u1] + sub
            if sub[-1] != u2:
                sub.append(u2)
            rows = [[pt(u, t) for u in sub] for t in ts]
            mid = (sub[0] + sub[-1]) / 2
            B.patch(
                mat,
                rows,
                bon,
                lambda p: tint(col, 0.90 + 0.08 * SIN(16 * p[1] + 9 * p[0] - 7 * p[2])),
                outward=(s * SIN(mid * PI), 0, COS(mid * PI)),
            )

        # The quiet majority of the cloth is midnight blue; a facing is inlaid, not another layer of free-hanging cloth.
        # The outer half-bell already covers this portion. Leave an honest vent behind the staff leg;
        # carrying a second hidden panel here clipped the wood late in a backhand.
        stop = 0.39 if s < 0 else 0.725
        for l, h, band_color in (
            (0, 0.035, BLUE),
            (0.035, 0.079, LINEN),
            (0.079, 0.119, TEAL),
            (0.119, 0.151, LINEN),
            (0.151, 0.725, TEAL),
        ):
            if l < stop:
                band(l, min(h, stop), CLOTH, band_color)
        for u, col, mat in ((0, GILT, RIM), (0.035, LINEN, CLOTH), (0.15, LINEN, CLOTH), (stop, BLUE, CLOTH)):
            B.tube(mat, [pt(u, t) for t in ts], 0.0026, bon, col)
        B.tube(CLOTH, [pt(u, 1.0) for u in us if u <= stop], 0.0037, bon, LINEN)
        # Fold the opening back, preserving inside material when a forward knee lifts.
        for inner in (0,):
            rows = []
            for t in ts:
                p0 = pt(float(inner), t)
                w = 0.018 + 0.049 * t
                rows.append(
                    [
                        p0,
                        p0 + vec3(-s * w * 0.52, 0.004 * t, (-0.008 if inner == 0 else 0.008)),
                        p0 + vec3(-s * w, 0.020 * t, (-0.032 if inner == 0 else 0.032)),
                    ]
                )
            B.patch(CLOTH, rows, bon, DEEP, outward=(0, 0, 1 if inner == 0 else -1))
        # Weighted, segmented brocade border follows the external hem, no subpixel field of runes.
        for u in (0.065, 0.111):
            p = pt(u, 0.846)
            p[2] += 0.002 * (1 if u < 0.5 else -1)
            gem(B, RIM, p, 0.004, 0.009, 0.003, bon(p), GILT)


def train(B):
    """Structured, half-bell surcoat: a short right forequarter and a deep left/back hem.
    The diagonal termination never crosses the staff arm's neutral vertical silhouette.
    The front remains open: movement shows the limb, not a painted robe over a rigid skirt."""
    for s in (-1, 1):
        sf = side(s)

        def bon(p):
            # The hip carries the flared yoke. Coverage and progressively articulated fabric below
            # the knees are balanced against the official run, staff and conjuring clips.
            t = clamp((1.00 - p[1]) / 0.64)
            outer_thigh = 0.19 * t + 0.21 * t * t
            outer_calf = 0.058 * t * t
            # The rigid yoke carries the side bell, while its divided rear tails ride the raised leg.
            # A pelvis-only skirt lets a kicking heel emerge THROUGH the back in native Run_Armed_Free.
            rear = clamp((-p[2] - 0.002) / 0.055)
            below = clamp((0.995 - p[1]) / 0.205)
            roll = clamp((0.755 - p[1]) / 0.238)
            roll = roll * roll * (3.0 - 2.0 * roll)
            rear_calf = 0.995 * roll
            rear_thigh = 0.92 * below * (1.0 - rear_calf)
            # A fixed lateral shell crossed the forward greave during native spell lunges.
            # Leave one quarter of its yoke-led motion, while the hem folds with the planted leg.
            flank_follow = 0.76
            outer_thigh = (1.0 - flank_follow) * outer_thigh + flank_follow * rear_thigh
            outer_calf = (1.0 - flank_follow) * outer_calf + flank_follow * rear_calf
            th = (1.0 - rear) * outer_thigh + rear * rear_thigh
            calf = (1.0 - rear) * outer_calf + rear * rear_calf
            return {"pelvis": 1 - th - calf, "thigh" + sf: th, "calf" + sf: calf}

        def point(u, t):
            a0 = 0.75 if s > 0 else 1.13
            # Release slit from just below the yoke: a tailored rear V, not an intact panel
            # across a boot's backward running path. Full side bell stays at the lateral hip.
            vent = clamp((t - 0.045) / 0.45)
            vent = vent * vent * (3.0 - 2.0 * vent)
            a1 = PI - 0.018 - 1.1 * vent
            a = a0 + (a1 - a0) * u
            # Distinct interval: high over free knee, then drop a broad leaf behind lower calves.
            side_zone = SIN(a)
            low = (0.333 if s > 0 else 0.37) + (0.28 if s > 0 else 0.22) * (1 - u) ** 2 + 0.025 * COS(2.8 * PI * u)
            low -= 0.053 * SIN(PI * u) ** 2
            # Short and deliberately narrower only on the staff side: the native healing
            # recovery swings the ferrule beside the calf, unlike the opposite, full bell hem.
            if s < 0:
                low += 0.165 * (0.66 + 0.34 * u)
            y = 1.015 * (1 - t) + low * t
            # Waist–hip apron is cut in a quarter-circle; vertical light break along each real fold.
            rx = sample(
                [
                    (0, 0.149),
                    (0.13, 0.203),
                    (0.31, 0.243),
                    (0.56, 0.280),
                    (0.78, 0.316),
                    (1, 0.357 if s > 0 else 0.313),
                ],
                t,
            )
            rz = sample([(0, 0.119), (0.15, 0.161), (0.36, 0.170), (0.60, 0.189), (0.81, 0.218), (1, 0.234)], t)
            fold = (0.004 + 0.016 * t) * COS(3 * PI * u + 0.35 * t) * SIN(PI * u) ** 0.55
            rx += 0.019 * t * (1.0 - u)
            if s < 0:
                rx -= 0.113 * t ** 0.62
                rz -= 0.022 * t
            p = elliptical_y(s * a, rx + fold, rz + 0.8 * fold, y, -0.026 - 0.030 * t)
            return p

        us = (0, 0.065, 0.125, 0.23, 0.38, 0.54, 0.69, 0.82, 0.935, 1.0)
        ts = (0, 0.15, 0.34, 0.55, 0.77, 0.90, 1.0)
        for u0, u1, col in (
            (0, 0.065, BLUE),
            (0.065, 0.125, LINEN),
            (0.125, 0.82, TEAL),
            (0.82, 0.935, DEEP),
            (0.935, 1.0, BLUE),
        ):
            sub = [u for u in us if u0 <= u <= u1]
            rows = [[point(u, t) for u in sub] for t in ts]
            m = (u0 + u1) / 2
            a0 = 0.75 if s > 0 else 1.13
            a = a0 + (PI - 0.018 - a0) * m
            B.patch(
                CLOTH,
                rows,
                bon,
                lambda p: tint(col, 0.84 + 0.10 * SIN(17 * p[0] - 11 * p[2] + 5 * p[1])),
                outward=(s * SIN(a), 0, COS(a)),
            )
        # Combined narrow woven hem and actual raised hem cord; no texture, no per-frame physics.
        B.tube(CLOTH, [point(u, 1.0) for u in us], 0.004, bon, LINEN)
        B.tube(RIM, [point(0, t) for t in ts], 0.0038, bon, GILT)
        edge = [point(u, 0.91 + 0.021 * COS(u * 2 * PI)) for u in us]
        B.tube(CLOTH, edge, 0.004, bon, LINEN)
        # On the free-hand flank only: a single woven meridian, two open turning arcs about one
        # fastener. Original construction motif; no alphabet, sigil, texture, or borrowed icon.
        if s > 0:

            def thread(u, t):
                p = point(u, t)
                # project onto the *actual triangular cloth cell*, not an unseen mathematical
                # curve which could poke through the cloth between folds in a crouch.
                ui = np.searchsorted(us, u, side="right") - 1
                ti = np.searchsorted(ts, t, side="right") - 1
                ul, uh = us[ui : ui + 2]
                tl, th = ts[ti : ti + 2]
                iu = (u - ul) / (uh - ul)
                it = (t - tl) / (th - tl)
                if iu + it <= 1:
                    p = (1 - iu - it) * point(ul, tl) + it * point(ul, th) + iu * point(uh, tl)
                else:
                    p = (iu + it - 1) * point(uh, th) + (1 - iu) * point(ul, th) + (1 - it) * point(uh, tl)
                outward = unit(vec3(p[0], 0, p[2] + 0.043))
                return p + outward * 0.0028

            def arc(cu, ct, du, dt, start, end, width, col):
                a = np.linspace(start, end, 15)
                pp = []
                for f in (-1, 1):
                    pp.append([thread(cu + (du + f * width) * COS(v), ct + (dt + f * width) * SIN(v)) for v in a])
                p_mid = pp[0][len(a) // 2]
                B.patch(CLOTH, pp, bon, col, outward=(p_mid[0], 0, p_mid[2] + 0.043))

            arc(0.305, 0.682, 0.065, 0.105, -1.05 * PI, 0.62 * PI, 0.0050, LINEN)
            arc(0.305, 0.682, 0.041, 0.073, 0.02 * PI, 1.65 * PI, 0.0037, BLUE)
            # A cross-axis extends *past both sides* of the oval and ends in two terminals:
            # legibly a measuring instrument, not a letter G in the cloth.
            track = [thread(0.211, 0.742), thread(0.305, 0.683), thread(0.393, 0.626)]
            B.tube(CLOTH, track, 0.0028, bon, LINEN, 4)
            for u, t in ((0.211, 0.742), (0.393, 0.626)):
                B.tube(CLOTH, [thread(u - 0.008, t - 0.006), thread(u + 0.008, t + 0.006)], 0.0033, bon, LINEN, 4)
        # Calf-high hand buckle, not symbols or a texture copied from ceremonial vestments.
        for u, t in ((0.082, 0.80), (0.09, 0.86)):
            q = point(u, t)
            q[0] += s * 0.002
            q[2] += 0.002
            B.tube(
                RIM,
                [
                    q + vec3(0, 0.013, 0),
                    q + vec3(s * 0.005, 0, 0.007),
                    q + vec3(0, -0.013, 0),
                    q + vec3(-s * 0.005, 0, -0.007),
                    q + vec3(0, 0.013, 0),
                ],
                0.0022,
                bon,
                GILT,
                4,
            )
        # Integral hip saddle keeps the weight-bearing top of the cloth from appearing glued to a belt.
        # Rolled leather yoke, deep inner shadow; the end tapers away obliquely into the cloth.
        # Integral welt and fastening only, never a rectangular plate sitting on the outerwear.
        rr = []
        for v in (0, 0.52, 1.0):
            row = []
            for u in (0.045, 0.17, 0.36, 0.59, 0.86, 0.94):
                width = 0.012 + 0.078 * SIN(PI * (u - 0.045) / 0.895) ** 0.80
                q = point(u, 0.036 + width * v + 0.012 * u)
                q += vec3(s * 0.004, 0.002, -0.002)
                row.append(q)
            rr.append(row)
        B.patch(LEATHER, rr, bon, tint(PALE, 0.62), outward=(s * 0.84, 0.2, -0.43))
        B.tube(CLOTH, rr[0], 0.0032, bon, LINEN)
        # Functional rivets sit on the physical yoke. The facet normals face outward from the hip.
        for u in (0.18, 0.77):
            q = point(u, 0.060)
            a = (0.75 if s > 0 else 1.13) + (PI - 0.018 - (0.75 if s > 0 else 1.13)) * u
            out = vec3(s * SIN(a), 0, COS(a))
            tang = vec3(s * COS(a), 0, -SIN(a))
            q += out * 0.006
            P = [
                q + tang * 0.004,
                q + vec3(0, 0.005, 0),
                q - tang * 0.004,
                q - vec3(0, 0.005, 0),
                q + out * 0.0035,
            ]
            fs = [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)]
            if np.dot(np.cross(P[1] - P[0], P[4] - P[0]), out) < 0:
                fs = [(u, w, v) for u, v, w in fs]
            B.emit(RIM, P, fs, [bon(q)] * 5, GILT)


def limbs(B):
    for s in (-1, 1):
        suffix = side(s)
        upper = "upperarm" + suffix
        fore = "lowerarm" + suffix
        hand = "hand" + suffix
        shoulder = vec3(s * 0.192, 1.456, -0.065)
        d = vec3(s, 0, -0.025)
        elbow = vec3(s * 0.443, 1.456, -0.073)
        # Assembled, not solid arms: a slim upper sleeve of three separated lamellae reveals air below.
        limb(
            B,
            LEATHER,
            shoulder,
            d,
            [(0.056, 0.046, 0.05), (0.07, 0.052, 0.051), (0.117, 0.045, 0.048), (0.14, 0.040, 0.048)],
            upper,
            DEEP,
        )
        # Clerical sleeves flare toward the elbow; overlapping lames have a front bevel and notch rather than warrior's cups.
        for k, (t, r) in enumerate(((0.054, 0.072), (0.100, 0.064), (0.143, 0.057))):
            angles = np.linspace(-PI, PI, 11)
            rr = []
            for v in (0, 0.13, 1.0):
                row = []
                for a in angles:
                    # Longer on the outside of the biceps, scooped back on the inside.
                    shell = 0.052 + (0.021 * COS(a) + 0.009 * COS(2 * a)) * v
                    dist = t + shell * v
                    radial = r * (0.91 + 0.10 * SIN(0.12 + v * PI * 0.8))
                    row.append(shoulder + vec3(s * dist, radial * COS(a), radial * SIN(a) - 0.017 * dist))
                rr.append(row)
            B.patch(PLATE, rr, upper, tint(METAL, 0.65 + 0.105 * k), outward=(0, 1, 0))
            if k == 0:
                B.tube(RIM, rr[-1], 0.0030, upper, GILT, 4)
        # Two webbing stirrups bridge the mantle and upper-arm leaves. The arm remains hollow.
        for fb in (-1, 1):
            path = [
                vec3(s * 0.164, 1.489, -0.062 + fb * 0.047),
                vec3(s * 0.213, 1.471, -0.064 + fb * 0.057),
                vec3(s * 0.248, 1.469, -0.064 + fb * (0.053 if fb < 0 else 0.063)),
                vec3(s * 0.265, 1.463, -0.064 + fb * (0.051 if fb < 0 else 0.065)),
            ]
            rr = [[q + vec3(0, dy, 0) for dy in (-0.010, 0.010)] for q in path]

            def suspend(q):
                w = clamp((abs(q[0]) - 0.175) / 0.079)
                return {"clavicle" + suffix: 1 - w, upper: w}

            B.patch(LEATHER, rr, suspend, tint(PALE, 0.60), outward=(0, 0, fb))
        # Cast functional side studs, not new sockets; below the casting forequarter.
        # Exposed elbow gap and small original hinge pin; guard is kept narrow at wrist for the staff.
        limb(
            B,
            LEATHER,
            elbow,
            d,
            [(-0.033, 0.046, 0.046), (-0.018, 0.054, 0.05), (0.014, 0.051, 0.048), (0.032, 0.044, 0.043)],
            fore,
            DEEP,
        )
        rr = []
        angles = np.linspace(-PI, PI, 15)
        for t, r in (
            (0.017, 0.058),
            (0.032, 0.069),
            (0.055, 0.071),
            (0.117, 0.059),
            (0.175, 0.047),
            (0.214, 0.043),
        ):
            row = []
            for a in angles:
                out = COS(a)
                fr = SIN(a)
                # Profile has a shallow curved elbow scallop, broad front ridge and flared wrist bell.
                ham = clamp((0.090 - t) / 0.072)
                x = t + ham * (0.019 - 0.038 * out)
                y = r * COS(a)
                z = r * SIN(a) + 0.003 * max(0, fr) ** 2
                row.append(elbow + vec3(s * x, y, z - 0.014 * x))
            rr.append(row)
        B.patch(PLATE, rr, fore, tint(METAL, 0.83), outward=(0, 1, 0))
        B.tube(RIM, rr[0], 0.0035, fore, GILT, 4)
        B.tube(RIM, rr[-1], 0.0035, fore, GILT, 4)
        # A distinct sloping, hinged couter wraps the OUTSIDE of the elbow, not a cuff balanced on skin.
        q = elbow + vec3(s * 0.012, 0.026, 0.051)
        po = []
        uv = ((-1, -0.22), (-0.62, -0.8), (0.32, -0.94), (0.92, -0.42), (1, 0.35), (0.49, 0.92), (-0.48, 0.76))
        for scale, h in ((1.0, 0), (0.90, 0.004), (0.48, 0.008)):
            po.append(
                [
                    q + vec3(s * 0.047 * x * scale, 0.041 * y * scale, 0.009 * y * scale + h - 0.010 * x * x)
                    for x, y in uv
                ]
            )
        for u, v in ((0, 1), (1, 2)):
            B.patch(
                RIM if u == 0 else PLATE,
                [po[u] + [po[u][0]], po[v] + [po[v][0]]],
                fore,
                GILT if u == 0 else tint(METAL, 0.64),
                outward=(0, 0, 1),
            )
        B.emit(
            PLATE,
            [*po[-1], q + vec3(0, 0, 0.014)],
            [
                (i, (i + 1) % len(uv), len(uv)) if s > 0 else (i, len(uv), (i + 1) % len(uv))
                for i in range(len(uv))
            ],
            [fore] * (len(uv) + 1),
            tint(METAL, 0.70),
        )
        gem(B, RIM, q + vec3(s * 0.002, 0.003, 0.016), 0.006, 0.006, 0.003, fore, GILT)
        # A pair of convex raised rails taper into a wrist point, widely spaced at the elbow.
        rr = []
        for distance, half, z in (
            (0.032, 0.031, 0.066),
            (0.054, 0.039, 0.076),
            (0.100, 0.031, 0.069),
            (0.155, 0.019, 0.055),
            (0.197, 0.002, 0.044),
        ):
            rr.append(
                [
                    elbow + vec3(s * distance, half * u - 0.005, z - 0.013 * u * u + 0.008 * (1 - abs(u)))
                    for u in (-1.0, -0.33, 0.0, 0.33, 1.0)
                ]
            )
        B.patch(PLATE, rr, fore, tint(METAL, 0.48), outward=(0, 0, 1))
        B.tube(RIM, [r[0] for r in rr], 0.0027, fore, GILT, 4)
        # A clasp seated flush on the metal leaf, with the taper echoed by the forward greave.
        q = elbow + vec3(s * 0.088, -0.005, 0.074)
        gem(B, RIM, q, 0.014, 0.009, 0.003, fore, GILT)
        wrist = vec3(s * 0.675, 1.453, -0.064)
        # The outer glove stays on its original fingers. Below its cuff is a thin hollow,
        # two-bone sleeve (not a naked wrist). It follows the forearm at the first fold
        # and disappears inside the palm at the last, even in the orb-palm pose.
        cuff_rows = []
        for x, y, z, ry, rz in (
            (0.623, 1.454, -0.067, 0.038, 0.041),
            (0.653, 1.453, -0.065, 0.042, 0.045),
            (0.680, 1.448, -0.065, 0.044, 0.049),
            (0.706, 1.436, -0.063, 0.044, 0.052),
            (0.731, 1.424, -0.057, 0.042, 0.047),
            (0.746, 1.417, -0.054, 0.036, 0.041),
        ):
            cuff_rows.append([vec3(s * x, y + ry * COS(a), z + rz * SIN(a)) for a in np.linspace(-PI, PI, 9)])

        def wrist_mix(point):
            t = clamp((abs(point[0]) - 0.627) / 0.103)
            t = t * t * (3.0 - 2.0 * t)
            return {fore: 1.0 - t, hand: t}

        B.patch(CLOTH, cuff_rows, wrist_mix, TEAL, outward=(0, 1, 0))
        limb(B, RIM, wrist, d, [(-0.008, 0.049, 0.051), (0, 0.048, 0.051), (0.005, 0.046, 0.05)], hand, GILT, 14)
        # Articulated legs: polished fluted shin split by a narrow brass keel, toe in three stepped sabatons.
        thigh = "thigh" + suffix
        shin = "calf" + suffix
        foot = "foot" + suffix
        knee = vec3(s * 0.091, 0.542, -0.036)
        ankle = vec3(s * 0.091, 0.086, -0.088)
        down = vec3(0.015 * s, -1, -0.088)
        thtop = vec3(s * 0.097, 0.959, -0.034)
        # Only the inside/front of the greave has a textile foundation. The outside of the upper thigh
        # is already covered by the coat; omitting it prevents a dark crescent punching through cloth on bent poses.
        rr = []
        for y, rx, rz in (
            (0.915, 0.049, 0.048),
            (0.848, 0.058, 0.052),
            (0.740, 0.053, 0.047),
            (0.657, 0.048, 0.045),
            (0.596, 0.047, 0.044),
        ):
            rr.append(
                [vec3(s * (0.091 + rx * SIN(a)), y, -0.037 + rz * COS(a)) for a in np.linspace(-2.97, 0.03, 11)]
            )
        B.patch(CLOTH, rr, thigh, DEEP, outward=(-s, 0, 0.08))
        # The anterior knee poleyn emerges deliberately UNDER the divided skirt.
        # Full thigh plates under a cloth shell added hidden cost and poked into the cloth on bends.
        for outer in (False, True):
            a0 = 0.45 if outer else -0.65
            a1 = 1.35 if outer else 0.28
            rr = []
            for h, rx, rz in (
                (0.644, 0.059, 0.065),
                (0.616, 0.066, 0.068),
                (0.584, 0.060, 0.064),
                (0.571, 0.051, 0.059),
            ):
                rr.append(
                    [
                        vec3(s * (0.09 + rx * SIN(a)), h + 0.012 * COS(3 * a), -0.046 + rz * COS(a))
                        for a in np.linspace(a0, a1, 6)
                    ]
                )
            B.patch(PLATE, rr, thigh, tint(METAL, 0.84), outward=(s * SIN((a0 + a1) / 2), 0, COS((a0 + a1) / 2)))
        limb(
            B,
            LEATHER,
            knee,
            down,
            [(-0.043, 0.057, 0.055), (-0.021, 0.061, 0.062), (0.029, 0.057, 0.059), (0.046, 0.058, 0.058)],
            shin,
            METAL,
            16,
        )
        for ds, m, r in [(0.006, RIM, 0.064), (0.02, PLATE, 0.066)]:
            limb(
                B,
                m,
                knee,
                down,
                [(ds, r, r), (ds + 0.005, r + 0.002, r + 0.002), (ds + 0.012, r * 0.98, r * 0.98)],
                shin,
                PALE if m == PLATE else GILT,
                16,
            )
        # Architectural leg profile narrows emphatically toward ankle.
        limb(
            B,
            PLATE,
            knee,
            down,
            [
                (0.046, 0.064, 0.064),
                (0.053, 0.071, 0.071),
                (0.109, 0.076, 0.074),
                (0.177, 0.070, 0.073),
                (0.265, 0.059, 0.061),
                (0.357, 0.045, 0.046),
                (0.398, 0.040, 0.043),
            ],
            shin,
            METAL,
            18,
        )
        for ds, r in [(0.052, 0.073)]:
            limb(
                B,
                RIM,
                knee,
                down,
                [(ds, r, r), (ds + 0.005, r + 0.001, r + 0.001), (ds + 0.009, r * 0.98, r * 0.98)],
                shin,
                GILT,
                18,
            )
        for q in (1,):
            B.tube(
                PLATE,
                [
                    knee + vec3(q * 0.029, -0.064, 0.065),
                    knee + vec3(q * 0.032, -0.14, 0.062),
                    knee + vec3(q * 0.017, -0.27, 0.035),
                    knee + vec3(q * 0.010, -0.357, 0.018),
                ],
                0.0035,
                shin,
                PALE,
                6,
            )
        limb(
            B,
            CLOTH,
            ankle,
            (0, 1, 0),
            [(0.010, 0.042, 0.046), (0.03, 0.05, 0.052), (0.063, 0.043, 0.046)],
            foot,
            BLUE,
            16,
        )
        # Full shoe with heel and sole (within warrior bounds); toe quillons would snag, do not add.
        for m, rows_profile, col in [
            (
                LEATHER,
                [(0.001, 0.059, 0.125, -0.026), (0.008, 0.062, 0.135, -0.02), (0.019, 0.06, 0.137, -0.022)],
                PALE,
            ),
            (
                PLATE,
                [
                    (0.017, 0.060, 0.137, -0.022),
                    (0.028, 0.062, 0.135, -0.021),
                    (0.045, 0.057, 0.118, -0.033),
                    (0.069, 0.051, 0.083, -0.055),
                    (0.088, 0.045, 0.056, -0.073),
                ],
                METAL,
            ),
            (
                RIM,
                [(0.020, 0.061, 0.138, -0.022), (0.024, 0.062, 0.138, -0.022), (0.028, 0.061, 0.137, -0.022)],
                GILT,
            ),
        ]:

            def xp(p, a, k):
                p[0] += s * 0.091 + s * 0.012 * max(0, COS(a))
                return p

            lathe(B, m, rows_profile, foot, col, 20, extra=xp)
        # Forged three-piece toe box: each shell overlaps the next. A bent medial ridge throws a long highlight.

        for k, (z, y, rx) in enumerate(((0.087, 0.039, 0.042), (0.053, 0.054, 0.049), (0.014, 0.066, 0.051))):
            rr = []
            for v in (0.0, 0.13, 0.54, 1.0):
                row = []
                for u in np.linspace(-1, 1, 9):
                    rise = (1 - abs(u) ** 1.47) * 0.016
                    row.append(
                        vec3(
                            s * (0.092 + 0.009 * max(0, z / 0.1)) + rx * u,
                            y - 0.019 * (u * u) + rise + 0.006 * v,
                            z - 0.029 * v + 0.007 * (1 - u * u),
                        )
                    )
                rr.append(row)
            B.patch(PLATE, rr, foot, lambda p: tint(METAL, 0.72 + 0.14 * (k % 2)), outward=(0, 1, 0.3))
            if k == 2:
                B.tube(RIM, [rr[0][i] for i in (0, 2, 4, 6, 8)], 0.003, foot, GILT, 4)
        lathe(
            B,
            LEATHER,
            [(0.003, 0.049, 0.033, -0.130), (0.012, 0.053, 0.036, -0.130), (0.041, 0.047, 0.034, -0.126)],
            foot,
            PALE,
            14,
            extra=lambda p, a, k: p + vec3(s * 0.091, 0, 0),
        )
        # Backstay leather and ankle latch, not a horn at the heel.
        B.tube(
            RIM,
            [vec3(s * 0.099, 0.033, -0.158), vec3(s * 0.099, 0.069, -0.141), vec3(s * 0.099, 0.11, -0.114)],
            0.0043,
            foot,
            GILT,
            4,
        )


def make(base, out):
    if Path(base).resolve() == Path(out).resolve() or Path(out).resolve() == BASE.resolve():
        raise ValueError("Refusing to overwrite the original warrior GLB")
    b = Body(base)
    body(b)
    corselet(b)
    hood(b)
    mantle(b)
    skirts(b)
    train(b)
    limbs(b)
    b.finish(out)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Build Ascendancy's hollow Meridian Keeper mage armor")
    parser.add_argument("base", nargs="?", type=Path, default=BASE, help="original living_armor_body.glb")
    parser.add_argument("output", nargs="?", type=Path, default=OUT, help="separate generated mage GLB")
    opts = parser.parse_args()
    make(opts.base, opts.output)
