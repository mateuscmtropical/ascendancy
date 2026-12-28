"""Verify a new living armor's bind pose, geometry and game-facing contracts.

No third-party imports. Uses the unchanged original actor as the oracle for the
65 bones and all inverse-bind matrices. Prints static mesh costs, not an FPS
estimate. The visual/animated fit of the armor is a separate check.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path
import struct


COMPONENT = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
DEFAULT_BODY = Path(__file__).resolve().parents[1] / "art/creatures/living_armor/living_armor_body.glb"
WARRIOR_SHA256 = "7f6e4b8c785ae897f33e007d78de6b6af521a964f8c88b8bdde5af8e6fda37e5"


def check(value, message):
    if not value:
        raise ValueError(message)


class Model:
    def __init__(self, source):
        data = Path(source).read_bytes()
        self.size = len(data)
        self.sha256 = hashlib.sha256(data).hexdigest()
        magic, version, length = struct.unpack_from("<4sII", data)
        check((magic, version, length) == (b"glTF", 2, len(data)), "invalid GLB header")
        size, kind = struct.unpack_from("<I4s", data, 12)
        check(kind == b"JSON", "missing glTF JSON")
        self.doc = json.loads(data[20:20 + size])
        offset = 20 + size
        size, kind = struct.unpack_from("<I4s", data, offset)
        check(kind == b"BIN\0" and offset + 8 + size == len(data), "missing or truncated binary chunk")
        self.bin = memoryview(data)[offset + 8:]
        buffers = self.doc["buffers"]
        check(len(buffers) == 1 and "uri" not in buffers[0], "external buffers not supported")
        check(0 <= len(self.bin) - buffers[0]["byteLength"] < 4, "bad embedded buffer length")
        check(all("uri" not in i for i in self.doc.get("images", [])), "unexpected external images")

    def rows(self, index, normalized=False):
        a = self.doc["accessors"][index]
        check("sparse" not in a and a["count"] > 0, "empty or sparse accessor")
        view = self.doc["bufferViews"][a["bufferView"]]
        check(view["buffer"] == 0, "invalid buffer index")
        fmt = struct.Struct("<" + COMPONENT[a["componentType"]] * WIDTH[a["type"]])
        start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = view.get("byteStride", fmt.size)
        end = view.get("byteOffset", 0) + view["byteLength"]
        check(stride >= fmt.size and start + (a["count"]-1) * stride + fmt.size <= end <= len(self.bin),
              "accessor out of bounds")
        for k in range(a["count"]):
            row = fmt.unpack_from(self.bin, start + k * stride)
            if normalized and a.get("normalized"):
                maximum = {5120: 127, 5121: 255, 5122: 32767, 5123: 65535}[a["componentType"]]
                row = tuple(max(-1.0, v/maximum) for v in row)
            yield row

    def skeleton(self):
        doc = self.doc
        check(len(doc["skins"]) == 1, "expected one skin")
        skin = doc["skins"][0]
        nodes = doc["nodes"]
        parents = {child: k for k, node in enumerate(nodes) for child in node.get("children", [])}
        def lineage(start):
            result = []
            while start in parents:
                start = parents[start]
                check(start not in result, "cycle in skeleton")
                result.append(start)
            return result
        # Include non-joint ancestors too. A root transform can offset every bone.
        def pose(k):
            node = nodes[k]
            return {p: node[p] for p in ("matrix", "translation", "rotation", "scale") if p in node}
        joints = skin["joints"]
        result = [(nodes[k]["name"], [(nodes[p].get("name"), pose(p)) for p in reversed(lineage(k))], pose(k))
                  for k in joints]
        return result, list(self.rows(skin["inverseBindMatrices"]))

    def shell_frame(self):
        # The game exchanges ArrayMesh resources while keeping the original
        # MeshInstance3D, skin and its cached counterpart for the shadow.
        nodes = self.doc["nodes"]
        mesh_nodes = [i for i, n in enumerate(nodes) if "mesh" in n]
        check(len(mesh_nodes) == 1, "expected a single fitted shell mesh")
        i = mesh_nodes[0]
        check(nodes[i].get("skin") == 0, "shell mesh must use the original skin")
        parents = {child: k for k, node in enumerate(nodes) for child in node.get("children", [])}
        transforms, seen = [], set()
        while i is not None:
            check(i not in seen, "cycle in mesh ancestry")
            seen.add(i)
            transforms.append({p: nodes[i][p] for p in ("matrix", "translation", "rotation", "scale") if p in nodes[i]})
            i = parents.get(i)
        return transforms

    def audit(self, reference, *, strict_art=False):
        check(self.skeleton() == reference.skeleton(), "rest pose, parent chain or inverse bind matrices changed")
        check(self.shell_frame() == reference.shell_frame(), "shell is not in the original local frame")
        joint_count = len(self.doc["skins"][0]["joints"])
        check(joint_count == 65, "wrong skeleton")
        check(not self.doc.get("animations"), "clips belong to the game, not to the mesh")
        costs = {"triangles": 0, "vertices": 0, "surfaces": 0, "images": len(self.doc.get("images", [])),
                 "bytes": self.size, "bones": joint_count, "sha256": self.sha256,
                 "zero_or_bad_normal": 0, "zero_area_triangles": 0, "unstable_uvs": 0,
                 "normal_mapped_surfaces": 0, "embedded_image_bytes": 0, "alpha_modes": []}
        materials = self.doc["materials"]
        image_payloads = []
        for image in self.doc.get("images", []):
            check("bufferView" in image and image.get("mimeType") in ("image/png", "image/jpeg", "image/webp", "image/ktx2"),
                  "unsupported or external image")
            view = self.doc["bufferViews"][image["bufferView"]]
            check(view["buffer"] == 0, "misplaced image buffer")
            start, length = view.get("byteOffset", 0), view["byteLength"]
            check(start >= 0 and length > 0 and start + length <= len(self.bin), "invalid image bounds")
            image_payloads.append(bytes(self.bin[start:start + length]))
        costs["embedded_image_bytes"] = sum(len(p) for p in image_payloads)
        surfaces = set()
        for node in self.doc["nodes"]:
            if "mesh" not in node:
                continue
            check(node.get("skin") == 0, "geometry is not bound to the body")
            for part in self.doc["meshes"][node["mesh"]]["primitives"]:
                check(part.get("mode", 4) == 4, "expected triangle geometry")
                at = part["attributes"]
                points = list(self.rows(at["POSITION"]))
                normals = list(self.rows(at["NORMAL"], True))
                bones = list(self.rows(at["JOINTS_0"]))
                weights = list(self.rows(at["WEIGHTS_0"], True))
                check(len(points) == len(normals) == len(bones) == len(weights), "vertex attribute mismatch")
                check(all(math.isfinite(v) for row in points + normals for v in row), "non-finite position/normal")
                check(all(0 <= k < joint_count for row in bones for k in row), "joint index out of bounds")
                check(all(all(math.isfinite(v) and 0 <= v <= 1.00001 for v in w)
                          and abs(sum(w) - 1.0) < 0.006 for w in weights), "invalid skin weights")
                indices = [i[0] for i in self.rows(part["indices"])] if "indices" in part else range(len(points))
                check(len(indices) % 3 == 0 and all(0 <= i < len(points) for i in indices), "invalid triangle indices")
                look = materials[part["material"]]
                surfaces.add(look["name"])
                costs["alpha_modes"].append(look.get("alphaMode", "OPAQUE"))
                costs["zero_or_bad_normal"] += sum(
                    1 for normal in normals if abs(sum(x * x for x in normal) - 1) > .02)
                author_normal = look.get("normalTexture")
                if author_normal is not None:
                    costs["normal_mapped_surfaces"] += 1
                uv = None
                if "TEXCOORD_0" in at:
                    uv = list(self.rows(at["TEXCOORD_0"], True))
                    check(len(uv) == len(points) and all(math.isfinite(v) for pair in uv for v in pair), "invalid UVs")
                for i in range(0, len(indices), 3):
                    a, b, c = indices[i:i+3]
                    x, y, z = points[a], points[b], points[c]
                    u = tuple(v-q for v,q in zip(y,x))
                    v = tuple(w-q for w,q in zip(z,x))
                    cross = (u[1]*v[2]-u[2]*v[1], u[2]*v[0]-u[0]*v[2], u[0]*v[1]-u[1]*v[0])
                    if sum(q*q for q in cross) <= 1e-24:
                        costs["zero_area_triangles"] += 1
                    if author_normal is not None:
                        check(uv is not None, "normal map without per-vertex UV")
                        s,t,w=uv[a],uv[b],uv[c]
                        area=(t[0]-s[0])*(w[1]-s[1])-(t[1]-s[1])*(w[0]-s[0])
                        if abs(area) < 1e-12:
                            costs["unstable_uvs"] += 1
                costs["triangles"] += len(indices)//3
                costs["vertices"] += len(points)
                costs["surfaces"] += 1
        check({"M_ArmorEyes", "M_ArmorVoid"} <= surfaces, "missing eye or visor material used by the game")
        if strict_art:
            check(costs["zero_or_bad_normal"] == 0, "non-unit or zero vertex normal")
            check(costs["zero_area_triangles"] == 0, "zero-area geometry")
            check(costs["unstable_uvs"] == 0, "singular tangent UV on normal-mapped triangle")
            check(set(costs["alpha_modes"]) <= {"OPAQUE"}, "transparent materials require a different shadow pipeline")
        costs["alpha_modes"] = sorted(set(costs["alpha_modes"]))
        costs["materials"] = sorted(surfaces)
        return costs


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("candidate", type=Path, nargs="+")
    parser.add_argument("--warrior", type=Path, default=DEFAULT_BODY)
    parser.add_argument("--strict-art", action="store_true", help="Check unit normals, tangent UV and opaque shadow contract.")
    args = parser.parse_args()
    reference = Model(args.warrior)
    check(reference.sha256 == WARRIOR_SHA256, "warrior is not the approved untouched source")
    for path in args.candidate:
        print(json.dumps({"file": path.name, **Model(path).audit(reference, strict_art=args.strict_art)}, ensure_ascii=False))


if __name__ == "__main__":
    main()
