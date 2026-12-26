"""Lofted cross sections and a small GLB writer for the two canids (NumPy, Pillow).
Coordinates in metres in Godot space. All parts share the same opaque surface.
"""
import io
import json
import struct
from math import cos, sin, tau

import numpy as np
from PIL import Image


def unit(v):
    return v / np.maximum(1e-10, np.linalg.norm(v, axis=-1, keepdims=True))


class Skin:
    def __init__(self, rig):
        self.rig = rig
        self.points, self.faces, self.uv, self.colors = [], [], [], []
        self.joints, self.weights = [], []
        self.data = bytearray()
        self.doc = dict(asset=dict(version="2.0"), bufferViews=[], accessors=[], animations=[])

    def loft(self, sections, sides=10, vertical=False, pointed=False, buried=False):
        """Each section is (x,y,z,width,depth,binding,colour). Run toward +Z or down.
        Colours may depend on the section angle. A pair of bones shares a seam.
        """
        first = len(self.points)
        for row, (x, y, z, w, h, bind, tint) in enumerate(sections):
            a, b, mix = (bind, bind, 0) if isinstance(bind, str) else bind
            ids = [self.rig.names.index(j) for j in (a, b)]
            # The last ring of a lock of hair converges to a single tip.
            tip = pointed and row == len(sections)-1
            for i in range(1 if tip else sides):
                u, v = (0, 0) if tip else (cos(tau*i/sides), sin(tau*i/sides))
                self.points.append([x+w*u, y if vertical else y+h*v, z+h*v if vertical else z])
                self.uv.append([u*.45+.5, row/(len(sections)-1)])
                self.colors.append(tint(u, v) if callable(tint) else tint)
                self.joints.append(ids+[0, 0])
                self.weights.append([1-mix, mix, 0, 0])
                p = first+row*sides+i
                q = first+row*sides+(i+1)%sides
                if tip:
                    for j in range(sides):
                        self.faces.append([p-sides+j, p-sides+(j+1)%sides, p])
                elif row:
                    self.faces.extend([[p-sides, q-sides, p], [q-sides, q, p]])
        last = len(self.points)-sides
        for i in range(1, sides-1):
            if not buried:  # Hair roots inside the skin need no cap.
                self.faces.append([first, first+i+1, first+i])
            if not pointed:
                self.faces.append([last, last+i, last+i+1])

    def view(self, data):
        views = self.doc["bufferViews"]
        views.append(dict(buffer=0, byteOffset=len(self.data), byteLength=len(data)))
        self.data.extend(data)
        self.data.extend(bytes(-len(self.data)%4))
        return len(views)-1

    def array(self, values, kind, integer=False):
        arr = np.asarray(values, dtype="<u2" if integer else "<f4")
        entry = dict(bufferView=self.view(arr.tobytes()), count=len(arr), type=kind,
                     componentType=5123 if integer else 5126)
        if kind in ("SCALAR", "VEC3"):
            entry.update(min=np.atleast_1d(arr.min(0)).tolist(), max=np.atleast_1d(arr.max(0)).tolist())
        self.doc["accessors"].append(entry)
        return len(self.doc["accessors"])-1

    def coat(self):
        # Fine streaks run along each loft. Share the height field between all PBR maps.
        rng = np.random.default_rng(12)
        hair = sum(np.array(Image.fromarray(rng.normal(size=(n, 256)).astype("f")).resize(
            (256, 256), Image.Resampling.BICUBIC)) for n in (9, 24, 60))
        # Bend the grain into locks, alternating bands of softer undercoat and guard hair.
        y, x = np.indices(hair.shape)
        offset = np.rint(3*np.sin(y*.055+x*.09)+1.5*np.sin(y*.12-x*.07)).astype(int)
        hair = hair[y, (x+offset) % 256]
        dy, dx = np.gradient(hair)
        maps = [np.repeat((232+hair*10)[:, :, None], 3, axis=2),
                np.stack([128-10*dx, 128-10*dy, 253+0*dx], axis=2),
                np.stack([255+0*dx, 202+hair*9, 0*dx], axis=2)]
        self.doc.update(images=[], textures=[])
        for i, pixels in enumerate(maps):
            buf = io.BytesIO()
            Image.fromarray(pixels.clip(0, 255).astype("uint8")).save(buf, "PNG")
            self.doc["images"].append(dict(bufferView=self.view(buf.getvalue()), mimeType="image/png"))
            self.doc["textures"].append(dict(source=i))
        self.doc["materials"] = [dict(name="GuardHair", normalTexture=dict(index=1),
            pbrMetallicRoughness=dict(baseColorTexture=dict(index=0), metallicRoughnessTexture=dict(index=2)))]

    def animation(self, name, frames, rate):
        anim = dict(name=name, channels=[], samplers=[])
        self.doc["animations"].append(anim)
        times = self.array(np.arange(len(frames))/rate, "SCALAR")
        for i, bone in enumerate(self.rig.names):
            for path, k, kind in [("translation", 0, "VEC3"), ("rotation", 1, "VEC4")]:
                values = np.array([frame[bone][k] for frame in frames])
                if np.allclose(values, self.rig.local[bone] if not k else [0, 0, 0, 1]):
                    continue
                anim["channels"].append(dict(sampler=len(anim["samplers"]), target=dict(node=i, path=path)))
                anim["samplers"].append(dict(input=times, output=self.array(values, kind)))

    def save(self, path):
        self.coat()
        pos, faces = np.array(self.points), np.array(self.faces)
        a, b, c = pos[faces].transpose(1, 0, 2)
        normals = np.zeros_like(pos)
        np.add.at(normals, faces, unit(np.cross(b-a, c-a))[:, None, :])
        attrs = dict(POSITION=self.array(pos, "VEC3"), NORMAL=self.array(unit(normals), "VEC3"),
                     TEXCOORD_0=self.array(self.uv, "VEC2"), COLOR_0=self.array(self.colors, "VEC3"),
                     WEIGHTS_0=self.array(self.weights, "VEC4"), JOINTS_0=self.array(self.joints, "VEC4", True))
        primitive = dict(attributes=attrs, indices=self.array(faces.flatten(), "SCALAR", True), material=0)
        names = self.rig.names
        nodes, inverse = [], []
        for i, name in enumerate(names):
            node = dict(name=name, translation=self.rig.local[name].tolist())
            children = [j for j, child in enumerate(names) if self.rig.parent[child] == name]
            if children:
                node["children"] = children
            nodes.append(node)
            matrix = np.eye(4)
            matrix[3, :3] = -self.rig.rest[name]
            inverse.append(matrix)
        nodes.append(dict(name="WolfSkin", mesh=0, skin=0))
        skin = dict(joints=list(range(len(names))), inverseBindMatrices=self.array(inverse, "MAT4"))
        self.doc.update(nodes=nodes, skins=[skin], scene=0, scenes=[dict(nodes=[0, len(names)])],
                        meshes=[dict(primitives=[primitive])], buffers=[dict(byteLength=len(self.data))])
        header = json.dumps(self.doc, separators=(",", ":")).encode()
        header += b" "*(-len(header)%4)
        path.write_bytes(struct.pack("<4s4I", b"glTF", 2, 28+len(header)+len(self.data), len(header), 0x4E4F534A)
                         +header+struct.pack("<I4s", len(self.data), b"BIN\0")+self.data)
        print(path, len(faces), "triangles")
