"""Regression cases for the binary armor design checker. Run from tools_src."""
import os
from pathlib import Path
import struct
import unittest

from check_living_armor_design import DEFAULT_BODY, Model, WARRIOR_SHA256


class ArmorDesignCheck(unittest.TestCase):
    def setUp(self):
        source = Path(os.environ.get("ARMOR_TEST_WARRIOR", DEFAULT_BODY))
        self.original = Model(source)
        self.subject = Model(source)
        self.part = self.subject.doc["meshes"][0]["primitives"][0]

    def change_first_scalar(self, accessor_index, value, component_format):
        doc = self.subject.doc
        accessor = doc["accessors"][accessor_index]
        view = doc["bufferViews"][accessor["bufferView"]]
        offset = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        binary = bytearray(self.subject.bin)
        struct.pack_into("<" + component_format, binary, offset, value)
        self.subject.bin = memoryview(binary)

    def test_original(self):
        stats = self.subject.audit(self.original)
        self.assertEqual((stats["triangles"], stats["surfaces"], stats["sha256"]),
                         (9749, 6, WARRIOR_SHA256))

    def test_skeleton_mismatch(self):
        joint = self.subject.doc["skins"][0]["joints"][4]
        self.subject.doc["nodes"][joint]["scale"] = [1.1, 1.0, 1.0]
        with self.assertRaisesRegex(ValueError, "rest pose"):
            self.subject.audit(self.original)

    def test_bad_bind_matrix(self):
        accessor_index = self.subject.doc["skins"][0]["inverseBindMatrices"]
        self.change_first_scalar(accessor_index, 93.0, "f")
        with self.assertRaisesRegex(ValueError, "inverse bind"):
            self.subject.audit(self.original)

    def test_shell_offset_not_safe_to_apply_as_mesh_only(self):
        mesh = next(n for n in self.subject.doc["nodes"] if "mesh" in n)
        mesh["translation"] = [0.0, 0.23, 0.0]
        with self.assertRaisesRegex(ValueError, "local frame"):
            self.subject.audit(self.original)

    def test_split_mesh_cannot_be_applied_as_one_resource(self):
        mesh = next(n for n in self.subject.doc["nodes"] if "mesh" in n)
        self.subject.doc["nodes"].append({"mesh": mesh["mesh"], "skin": 0})
        with self.assertRaisesRegex(ValueError, "single fitted shell mesh"):
            self.subject.audit(self.original)

    def test_out_of_bounds_index(self):
        a = self.part["indices"]
        formats = {5121: ("B", 255), 5123: ("H", 65535), 5125: ("I", 4294967295)}
        fmt, maximum = formats[self.subject.doc["accessors"][a]["componentType"]]
        self.change_first_scalar(a, maximum, fmt)
        with self.assertRaisesRegex(ValueError, "triangle indices"):
            self.subject.audit(self.original)

    def test_nonfinite_positions(self):
        self.change_first_scalar(self.part["attributes"]["POSITION"], float("nan"), "f")
        with self.assertRaisesRegex(ValueError, "non-finite position"):
            self.subject.audit(self.original)

    def test_strict_rejects_zero_normals(self):
        accessor_index = self.part["attributes"]["NORMAL"]
        self.change_first_scalar(accessor_index, 12.0, "f")
        with self.assertRaisesRegex(ValueError, "vertex normal"):
            self.subject.audit(self.original, strict_art=True)

    def test_strict_rejects_blend_in_single_opaque_shadow_pipeline(self):
        self.subject.doc["materials"][0]["alphaMode"] = "BLEND"
        with self.assertRaisesRegex(ValueError, "shadow pipeline"):
            self.subject.audit(self.original, strict_art=True)

    def test_missing_eye_surface(self):
        for mat in self.subject.doc["materials"]:
            if mat["name"] == "M_ArmorEyes":
                mat["name"] = "NotTheAnimatedEyes"
        with self.assertRaisesRegex(ValueError, "eye or visor"):
            self.subject.audit(self.original)


if __name__ == "__main__":
    unittest.main()
