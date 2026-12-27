"""Numeric art-source regressions; run: python -m unittest discover -s tools_src/tests.

These checks require NumPy (the generator dependency), not Blender/Godot or a
rendering device. Runtime artbook, slot selection and camera checks live separately.
"""
from __future__ import annotations

import importlib.util
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np


# Installed location: tools_src/tests/test_living_armor_assassin.py
TOOLS = Path(__file__).resolve().parents[1]
ROOT = TOOLS.parent
spec = importlib.util.spec_from_file_location(
    "ascendancy_living_armor_assassin", TOOLS / "build_living_armor_assassin.py"
)
maker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(maker)


def primitive_arrays(gltf, binary, primitive):
    attrs = {key: maker.access(gltf, binary, accessor) for key, accessor
             in primitive["attributes"].items()}
    faces = maker.access(gltf, binary, primitive["indices"]).reshape(-1, 3)
    return attrs, faces


class TestLivingArmorAssassin(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.baseline = maker.BASE
        cls.baked = maker.DEST
        cls.old, cls.old_buffer = maker.read(cls.baseline)
        cls.new, cls.buffer = maker.read(cls.baked)

    def test_only_new_shell_not_new_actor(self):
        for key in ("nodes", "scene", "scenes"):
            self.assertEqual(self.old[key], self.new[key], key)
        self.assertEqual(len(self.new["meshes"]), len(self.old["meshes"]))
        self.assertNotIn("animations", self.new)
        for key in ("skins", "materials", "images", "textures", "samplers"):
            self.assertEqual(len(self.new.get(key, [])), len(self.old.get(key, [])), key)
        for a, b in zip(self.old["skins"], self.new["skins"]):
            self.assertEqual(a["joints"], b["joints"])
            x = maker.access(self.old, self.old_buffer, a["inverseBindMatrices"])
            y = maker.access(self.new, self.buffer, b["inverseBindMatrices"])
            np.testing.assert_array_equal(x, y)
        self.assertEqual(len(self.new["skins"][0]["joints"]), 65)
        self.assertEqual([m["name"] for m in self.old["materials"]],
                         [m["name"] for m in self.new["materials"]])

    def test_vertex_and_material_budget(self):
        def tris(gltf):
            return sum(gltf["accessors"][p["indices"]]["count"] // 3
                       for mesh in gltf["meshes"] for p in mesh["primitives"])
        self.assertLessEqual(tris(self.new), tris(self.old))
        self.assertEqual(len(self.new["meshes"][0]["primitives"]), 6)
        self.assertLessEqual(self.baked.stat().st_size, self.baseline.stat().st_size)

    def test_normal_winding_and_skin_weights_per_surface(self):
        for primitive in self.new["meshes"][0]["primitives"]:
            attrs, faces = primitive_arrays(self.new, self.buffer, primitive)
            xyz = attrs["POSITION"]
            normals = attrs["NORMAL"]
            self.assertTrue(np.isfinite(xyz).all())
            np.testing.assert_allclose(np.linalg.norm(normals, axis=1), 1., atol=1e-4)
            weights = attrs["WEIGHTS_0"]
            self.assertTrue(np.all((weights >= 0.) & (weights <= 1.)))
            self.assertTrue(np.all(attrs["JOINTS_0"] < 65))
            np.testing.assert_allclose(weights.sum(1), 1., atol=1e-5)
            a, b, c = xyz[faces].transpose(1, 0, 2)
            cross = np.cross(b - a, c - a)
            twice_area = np.linalg.norm(cross, axis=1)
            self.assertGreater(twice_area.min(), 1e-10)
            self.assertTrue(np.all((cross * normals[faces].mean(1)).sum(1)
                                   >= -.001 * twice_area))

    def test_all_normal_mapped_steel_faces_have_stable_tangent_uvs(self):
        for primitive in self.new["meshes"][0]["primitives"]:
            material = self.new["materials"][primitive["material"]]["name"]
            if material not in ("M_ArmorPlate", "M_ArmorRim"):
                continue
            attrs, faces = primitive_arrays(self.new, self.buffer, primitive)
            xyz = attrs["POSITION"].astype(np.float64)
            a, b, c = xyz[faces].transpose(1, 0, 2)
            cross = np.cross(b - a, c - a)
            a, b, c = attrs["TEXCOORD_0"].astype(np.float64)[faces].transpose(1, 0, 2)
            d, e = b-a, c-a
            signed_area = d[:, 0]*e[:, 1] - d[:, 1]*e[:, 0]
            # Dominant-axis box projection, 0.60 metres/UV unit, consistently
            # oriented on both sides of every steel panel, not a point/line UV.
            expected = np.abs(cross).max(1)
            self.assertTrue((signed_area > 0.).all())
            np.testing.assert_allclose(.60**2*signed_area, expected,
                                       rtol=2e-3, atol=4e-9)

    def test_rebuild_has_the_committed_geometry(self):
        with TemporaryDirectory() as temp:
            output = Path(temp)/"new.glb"
            maker.build(self.baseline, output)
            regenerated, binary = maker.read(output)
            self.assertEqual(len(regenerated["meshes"]), 1)
            baked = self.new["meshes"][0]["primitives"]
            for p, q in zip(baked, regenerated["meshes"][0]["primitives"]):
                a, f = primitive_arrays(self.new, self.buffer, p)
                b, g = primitive_arrays(regenerated, binary, q)
                np.testing.assert_array_equal(f, g)
                self.assertEqual(a.keys(), b.keys())
                for name in a:
                    if a[name].dtype.kind == "f":
                        np.testing.assert_allclose(a[name], b[name], rtol=3e-6, atol=2e-7)
                    else:
                        np.testing.assert_array_equal(a[name], b[name])
            self.assertEqual(self.new["materials"], regenerated["materials"])


if __name__ == "__main__":
    unittest.main()
