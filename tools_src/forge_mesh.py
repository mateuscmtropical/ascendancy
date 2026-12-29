"""Superfícies de forja em metros, no espaço de repouso do glTF. Requer NumPy."""
from pathlib import Path
import json
import struct

import numpy as np


# Fatores lineares. Lumes pequenos de esmalte, sem luz projetada na cena.
FINISHES = {
    "felt": ((.024, .018, .024), .04, .87),
    "iron": ((.115, .175, .215), .69, .32),
    "blue": ((.028, .071, .094), .56, .38),
    "edge": ((.56, .68, .72), .74, .25),
    "gold": ((.67, .315, .085), .72, .32),
    "wrap": ((.145, .035, .023), .06, .68),
    "glass": ((.04, .54, .49), .3, .21),
}


def material(name):
    rgb, metal, rough = FINISHES[name]
    m = dict(name="Flood_" + name, doubleSided=True, pbrMetallicRoughness=dict(
        baseColorFactor=[*rgb, 1], metallicFactor=metal, roughnessFactor=rough))
    if name == "glass":
        m["emissiveFactor"] = [.04, .75, .6]
    elif name == "coals":
        m["emissiveFactor"] = [.86, .117, .008]
    return m


def unit(a):
    return a / np.maximum(1e-12, np.linalg.norm(a, axis=-1, keepdims=True))


def load_glb(path):
    blob = path.read_bytes()
    end = 20 + struct.unpack_from("<I", blob, 12)[0]
    return json.loads(blob[20:end]), bytearray(blob[end+8:])


class Forge:
    def __init__(self, apparel=None):
        self.groups = {}
        self.joints = {}
        if apparel is None:
            self.g = dict(asset=dict(version="2.0"), buffers=[{}], bufferViews=[], accessors=[],
                          materials=[], scenes=[dict(nodes=[])], scene=0, nodes=[],
                          meshes=[dict(name="Tidewake", primitives=[])])
            self.buf = bytearray()
            return

        # Mesmo vínculo do Quaternius, inclusive nas peças que cobrem só uma junta.
        self.g, self.buf = load_glb(apparel)
        g = self.g
        skin = g["skins"][0]
        self.joints = {g["nodes"][j]["name"]: i for i, j in enumerate(skin["joints"])}
        mesh = g["meshes"][0]
        # A receita do Blender fornece o forro e o esqueleto. Permite refazer só as placas.
        if "FloodBase" not in g["asset"].get("extras", {}):
            if apparel.name.startswith("elmo_"):
                mesh["primitives"].clear()
            stats = [len(self.buf), len(mesh["primitives"]), len(g["materials"]),
                     len(g["accessors"]), len(g["bufferViews"])]
            g["asset"].setdefault("extras", {})["FloodBase"] = stats
        size, count, mats, acc, views = g["asset"]["extras"]["FloodBase"]
        del self.buf[size:]
        del mesh["primitives"][count:]
        del g["materials"][mats:]
        del g["accessors"][acc:]
        del g["bufferViews"][views:]
        for i in range(mats):
            g["materials"][i] = material("felt")

    def surface(self, mat, bone, rows, flip=False):
        """Fileiras de pontos. Repetir o primeiro para fechar uma volta."""
        grid = np.array(rows, dtype=float)
        h, w, _ = grid.shape
        i = (np.arange(h-1)[:, None] * w + np.arange(w-1)).ravel()
        faces = np.vstack([np.stack((i, i+1, i+w), 1), np.stack((i+1, i+w+1, i+w), 1)])
        if flip:
            faces = faces[:, ::-1]
        xyz = grid.reshape(-1, 3)
        a, b, c = xyz[faces].transpose(1, 0, 2)
        normal = np.cross(b-a, c-a)
        valid = np.linalg.norm(normal, axis=1) > 1e-10
        faces, normal = faces[valid], unit(normal[valid])
        normals = np.zeros_like(xyz)
        for col in faces.T:
            np.add.at(normals, col, normal)
        if np.allclose(grid[:, 0], grid[:, -1]):
            ns = normals.reshape(grid.shape)
            ns[:, 0] += ns[:, -1]
            ns[:, -1] = ns[:, 0]
        # Vértices coincidentes de uma ponta.
        for idx in np.where(np.linalg.norm(normals, axis=1) < 1e-9)[0]:
            normals[idx] = normals[np.linalg.norm(xyz-xyz[idx], axis=1) < 1e-9].sum(0)
        skin = []
        if self.joints:
            for p in xyz:
                mix = bone(p) if callable(bone) else {bone: 1}
                skin.append(([self.joints[j] for j in mix] + [0]*4)[:4] +
                            (list(mix.values()) + [0]*4)[:4])
        self.groups.setdefault(mat, []).append((xyz, unit(normals), faces, skin))

    def loft(self, mat, bone, profile, n=20, deform=None, span=(-np.pi, np.pi), flip=False):
        """Perfil (altura, semilargura, profundidade, centro Z, centro X)."""
        rows = []
        for i, entry in enumerate(profile):
            y, w, d, z, x = (list(entry) + [0, 0])[:5]
            row = []
            for t in np.linspace(*span, n+1):
                p = (x+w*np.sin(t), y, z+d*np.cos(t))
                row.append(deform(*p, t, i) if deform else p)
            rows.append(row)
        self.surface(mat, bone, rows, flip)
        return rows

    def wire(self, mat, bone, points, r, n=6):
        """Filete de seção circular. Transporte do eixo lateral ao longo do contorno."""
        line = np.asarray(points)
        tangents = unit(np.gradient(line, axis=0))
        side = np.eye(3)[np.argmin(abs(tangents[0]))]
        rows = []
        for p, tangent, radius in zip(line, tangents, np.broadcast_to(r, len(line))):
            side = unit(side - np.dot(side, tangent)*tangent)
            other = np.cross(side, tangent)
            rows.append([p + radius*(np.cos(t)*other + np.sin(t)*side)
                         for t in np.linspace(0, 2*np.pi, n+1)])
        self.surface(mat, bone, rows)

    def jewel(self, mat, bone, p, size, n=8):
        x, y, z = p
        w, h, d = size
        self.loft(mat, bone, [(y+h*dy, w*s, d*s, z, x)
                              for dy, s in [(-1, 0), (0, 1), (1, 0)]], n)

    def field(self, data, dtype, code, bounds=False):
        g = self.g
        array = np.array(data, dtype=dtype)
        raw = array.tobytes()
        self.buf.extend(bytes(-len(self.buf) % 4))
        view = dict(buffer=0, byteOffset=len(self.buf), byteLength=len(raw))
        acc = dict(bufferView=len(g["bufferViews"]), componentType=code, count=len(data),
                   type="SCALAR" if array.ndim == 1 else "VEC%d" % array.shape[1])
        if bounds:
            acc.update(min=array.min(0).tolist(), max=array.max(0).tolist())
        self.buf.extend(raw)
        g["bufferViews"].append(view)
        g["accessors"].append(acc)
        return len(g["accessors"])-1

    def save(self, path):
        g = self.g
        mesh = g["meshes"][0]
        for finish, group in self.groups.items():
            xyz, normals, tris, skin = zip(*group)
            offsets = np.cumsum([0] + [len(v) for v in xyz[:-1]])
            indices = np.concatenate([f + i for f, i in zip(tris, offsets)]).ravel()
            assert indices.max() < 65536 and np.allclose(
                np.linalg.norm(np.vstack(normals), axis=1), 1)
            attrs = dict(POSITION=self.field(np.vstack(xyz), "<f4", 5126, True),
                         NORMAL=self.field(np.vstack(normals), "<f4", 5126))
            if self.joints:
                pairs = np.vstack(skin)
                attrs.update(JOINTS_0=self.field(pairs[:, :4], "<u2", 5123),
                             WEIGHTS_0=self.field(pairs[:, 4:], "<f4", 5126))
            mesh["primitives"].append(dict(attributes=attrs, material=len(g["materials"]),
                                           indices=self.field(indices, "<u2", 5123)))
            g["materials"].append(material(finish))

        self.buf.extend(bytes(-len(self.buf) % 4))
        g["buffers"][0]["byteLength"] = len(self.buf)
        text = json.dumps(g, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        header = struct.pack("<4sIII4s", b"glTF", 2, 28+len(text)+len(self.buf), len(text), b"JSON")
        path.write_bytes(header + text + struct.pack("<I4s", len(self.buf), b"BIN\0") + self.buf)
        print(path.name, sum(g["accessors"][p["indices"]]["count"]//3 for p in mesh["primitives"]))
