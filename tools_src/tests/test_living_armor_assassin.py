"""Contract for the reference-driven Black Mantle shell; NumPy and Pillow only.

Run from Ascendancy:
    python -m unittest discover -v -s tools_src/tests -p test_living_armor_assassin.py

Runtime model/socket/weapon/animation and shadow selection are tested in Godot.
"""
from __future__ import annotations

import hashlib
import importlib.util
import io
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np
from PIL import Image

TOOLS = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location(
    "ascendancy_living_armor_assassin", TOOLS / "build_living_armor_assassin.py"
)
maker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(maker)


def array(gltf, binary, accessor):
    return maker.access(gltf, binary, accessor)


def primitive_arrays(gltf, binary, primitive):
    attrs = {key: array(gltf, binary, accessor)
             for key, accessor in primitive["attributes"].items()}
    faces = array(gltf, binary, primitive["indices"]).reshape(-1, 3)
    return attrs, faces


class TestLivingArmorAssassin(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.base, cls.glb = maker.BASE, maker.DEST
        cls.old, cls.old_buffer = maker.read(cls.base)
        cls.new, cls.buffer = maker.read(cls.glb)

    def test_shell_only_original_rig_and_material_slots(self):
        for key in ("nodes", "scene", "scenes"):
            self.assertEqual(self.old[key], self.new[key], key)
        self.assertEqual(len(self.new["meshes"]), 1)
        self.assertEqual(len(self.new["meshes"][0]["primitives"]), 6)
        self.assertNotIn("animations", self.new)
        self.assertEqual(len(self.old["skins"]), len(self.new["skins"]))
        for a, b in zip(self.old["skins"], self.new["skins"]):
            self.assertEqual(a["joints"], b["joints"])
            self.assertEqual(len(a["joints"]), 65)
            np.testing.assert_array_equal(
                array(self.old, self.old_buffer, a["inverseBindMatrices"]),
                array(self.new, self.buffer, b["inverseBindMatrices"]),
            )
        self.assertEqual([m["name"] for m in self.old["materials"]],
                         [m["name"] for m in self.new["materials"]])
        # The gameplay wakes this exact named eye material; retain all
        # emissive parameters except any cosmetic override already in runtime.
        self.assertEqual(self.old["materials"][4]["emissiveFactor"],
                         self.new["materials"][4]["emissiveFactor"])

    def test_native_quality_budget_is_intentional(self):
        # The user rejected the low-poly recolor threshold. This budget allows
        # modeled seams and folds near the camera, while preventing an accidental
        # 40k+ tessellation regression. Per-role Godot LODs are tested separately.
        tris = sum(self.new["accessors"][p["indices"]]["count"] // 3
                   for p in self.new["meshes"][0]["primitives"])
        self.assertLessEqual(tris, 30000)
        self.assertLess(self.glb.stat().st_size, 2_700_000)
        verts = np.vstack([array(self.new, self.buffer, p["attributes"]["POSITION"])
                           for p in self.new["meshes"][0]["primitives"]])
        self.assertGreaterEqual(float(verts[:, 1].min()), -.017)
        self.assertLessEqual(float(verts[:, 1].max()), 1.985)

    def test_normals_winding_and_exact_weights(self):
        for p in self.new["meshes"][0]["primitives"]:
            a, f = primitive_arrays(self.new, self.buffer, p)
            xyz, n = a["POSITION"], a["NORMAL"]
            self.assertTrue(np.isfinite(xyz).all())
            self.assertTrue(np.isfinite(n).all())
            np.testing.assert_allclose(np.linalg.norm(n, axis=1), 1., atol=1e-4)
            self.assertTrue(np.all((a["WEIGHTS_0"] >= 0.) & (a["WEIGHTS_0"] <= 1.)))
            self.assertTrue(np.all(a["JOINTS_0"] < 65))
            np.testing.assert_allclose(a["WEIGHTS_0"].sum(1), 1., atol=1e-5)
            self.assertLess(int(f.max()), len(xyz))
            aa, bb, cc = xyz[f].transpose(1,0,2)
            normal = np.cross(bb-aa, cc-aa); area2 = np.linalg.norm(normal, axis=1)
            self.assertGreater(float(area2.min()), 1e-10)
            self.assertTrue(np.all((normal*n[f].mean(1)).sum(1) >= -.001*area2))

    def test_mapped_steel_fabric_and_leather_have_tangent_area(self):
        scale_by_name={"M_ArmorPlate":.60,"M_ArmorRim":.60,
                       "M_ArmorLeather":.19,"M_ArmorCloth":.19}
        for p in self.new["meshes"][0]["primitives"]:
            material=self.new["materials"][p["material"]]["name"]
            if material not in scale_by_name:
                continue
            attrs, faces = primitive_arrays(self.new,self.buffer,p)
            xyz=attrs["POSITION"].astype(np.float64); uv=attrs["TEXCOORD_0"].astype(np.float64)
            a,b,c=xyz[faces].transpose(1,0,2);cross=np.cross(b-a,c-a)
            a,b,c=uv[faces].transpose(1,0,2);d=b-a;e=c-a
            signed=d[:,0]*e[:,1]-d[:,1]*e[:,0];scale=scale_by_name[material]
            # Dominant-face box unwrap deliberately uses each triangle's
            # true oriented area. Degenerate UVs would break Godot tangents.
            self.assertTrue((signed>0.).all(), material)
            np.testing.assert_allclose(scale*scale*signed,np.abs(cross).max(1),
                                       rtol=4e-3,atol=2e-8,err_msg=material)

    def test_embedded_textures_are_compact_authored_and_referenced(self):
        j=self.new
        self.assertEqual(len(j["images"]),8)
        self.assertEqual(len(j["textures"]),8)
        seen=set()
        for image in j["images"]:
            self.assertNotIn("uri",image)
            self.assertEqual(image["mimeType"],"image/png")
            bv=j["bufferViews"][image["bufferView"]]
            pos=bv.get("byteOffset",0);png=self.buffer[pos:pos+bv["byteLength"]]
            with Image.open(io.BytesIO(png)) as im:
                self.assertEqual(im.size,(256,256))
                self.assertEqual(im.mode,"RGB")
                pixels=np.array(im).astype(float)/255.
            self.assertGreater(float(pixels.std()),.002)
            if "Normal" in image["name"]:
                n=pixels*2.-1.
                self.assertGreater(float(n[:,:,2].min()),.9)
                np.testing.assert_allclose(np.linalg.norm(n,axis=2),1,atol=.017)
            self.assertNotIn(image["name"], seen)
            seen.add(image["name"])
        # Two metal slots share the same texture indices; the leather and cloth
        # actually use their own albedo, roughness and normal maps.
        p,r,l,void,eyes,c=j["materials"]
        self.assertEqual(p["normalTexture"]["index"],r["normalTexture"]["index"])
        self.assertEqual(p["pbrMetallicRoughness"]["metallicRoughnessTexture"],
                         r["pbrMetallicRoughness"]["metallicRoughnessTexture"])
        for mat in (l,c):
            self.assertIn("baseColorTexture",mat["pbrMetallicRoughness"])
            self.assertIn("metallicRoughnessTexture",mat["pbrMetallicRoughness"])
            self.assertIn("normalTexture",mat)
        self.assertNotEqual(l["normalTexture"]["index"],c["normalTexture"]["index"])

    def test_rebuild_without_writing_the_warrior(self):
        h=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
        original=h(self.base)
        with TemporaryDirectory() as d:
            out=Path(d)/"rebaked.glb";maker.build(self.base,out)
            regenerated,binary=maker.read(out)
            self.assertEqual(regenerated["nodes"],self.new["nodes"])
            self.assertEqual(regenerated["materials"],self.new["materials"])
            self.assertEqual(len(regenerated["images"]),len(self.new["images"]))
            for p,q in zip(self.new["meshes"][0]["primitives"],regenerated["meshes"][0]["primitives"]):
                a,f=primitive_arrays(self.new,self.buffer,p);b,g=primitive_arrays(regenerated,binary,q)
                np.testing.assert_array_equal(f,g)
                self.assertEqual(a.keys(),b.keys())
                for name in a:
                    if a[name].dtype.kind=="f":
                        np.testing.assert_allclose(a[name],b[name],rtol=4e-6,atol=3e-7)
                    else:np.testing.assert_array_equal(a[name],b[name])
            for p,q in zip(self.new["images"], regenerated["images"]):
                # lossless PNG contents, independent of compression metadata
                a=self.new["bufferViews"][p["bufferView"]];b=regenerated["bufferViews"][q["bufferView"]]
                x=self.buffer[a.get("byteOffset",0):a.get("byteOffset",0)+a["byteLength"]]
                y=binary[b.get("byteOffset",0):b.get("byteOffset",0)+b["byteLength"]]
                np.testing.assert_array_equal(np.asarray(Image.open(io.BytesIO(x))),np.asarray(Image.open(io.BytesIO(y))))
        self.assertEqual(original,h(self.base))


if __name__=="__main__":
    unittest.main()
