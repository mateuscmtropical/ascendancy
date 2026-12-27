"""CPU regression for the offline exterior-mineral pigment bake.

Run: python -m unittest discover -s tools_src -p test_town_pigments.py
ASTRA_PIGMENT_BASE can point at an unpainted checkout for an exhaustive binary
comparison. The ordinary tests remain independent of Git history.
"""
import hashlib
import json
import os
import shutil
import tempfile
import unittest
from pathlib import Path

import numpy as np

from town_pigments import interesting, linear, repaint, swatches


ROOT = Path(__file__).resolve().parent.parent / "art" / "town"


class TownPigmentsTest(unittest.TestCase):
    def test_scope_excludes_shared_textures_landmarks_indoor_and_props(self):
        for relative in ["cathedral.gltf", "ground.gltf", "houses/pedra_w8_0.gltf",
                         "houses/alley_gate.gltf", "shops/shop_armor_interior.gltf",
                         "shops/shop_tavern_sign.gltf", "farm/casarao.gltf"]:
            self.assertFalse(interesting(ROOT / relative))
        self.assertFalse(swatches(ROOT / "houses/terrea_w6_0.gltf", "M_TownSlate"))
        self.assertFalse(swatches(ROOT / "shops/shop_armor.gltf", "M_TownPlaster"))

    def test_explicit_roof_finish_is_not_collapsed_to_the_family_default(self):
        regular = swatches(ROOT / "houses/sobrado_w10_0.gltf", "M_TownTiles")
        pale = swatches(ROOT / "houses/mediterranea_w8_0.gltf", "M_TownTiles")
        old = swatches(ROOT / "shops/shop_tavern.gltf", "M_TownTiles")
        self.assertEqual(set(regular), {"D0745A"})
        self.assertEqual(set(pale), {"E59A78"})
        self.assertEqual(set(old), {"9A5A48"})
        # Pale-clay, standard, and weathered clay preserve their relative firing tones.
        self.assertGreater(linear(pale["E59A78"]).mean(), linear(regular["D0745A"]).mean())
        self.assertGreater(linear(regular["D0745A"]).mean(), linear(old["9A5A48"]).mean())

    def test_repaint_is_rgb_only_and_idempotent(self):
        # A deliberately interleaved VEC3 position and VEC4 normalized colour:
        # adjacent positions, alpha, UVs, materials, etc., may not change.
        with tempfile.TemporaryDirectory() as td:
            path = Path(td) / "town/houses/sobrado_w10_0.gltf"
            path.parent.mkdir(parents=True)
            positions = np.array([[1., 2., 3.], [4., 5., 6.]], dtype="<f4")
            original = np.rint(np.array([*linear("D0745A"), .75]) * 65535).astype("<u2")
            other = np.array([500, 1200, 1700, 65535], dtype="<u2")
            payload = positions[0].tobytes() + original.tobytes() + positions[1].tobytes() + other.tobytes()
            accessor = {"bufferView": 0, "byteOffset": 12, "componentType": 5123, "type": "VEC4",
                        "normalized": True, "count": 2}
            doc = {"asset": {"version": "2.0"},
                   "buffers": [{"uri": path.with_suffix(".bin").name, "byteLength": len(payload)}],
                   "bufferViews": [{"buffer": 0, "byteLength": len(payload), "byteStride": 20}],
                   "accessors": [{"bufferView": 0, "componentType": 5126, "type": "VEC3", "count": 2},
                                 accessor], "materials": [{"name": "M_TownTiles"}],
                   "meshes": [{"primitives": [{"attributes": {"POSITION": 0, "COLOR_0": 1}, "material": 0}]}]}
            path.with_suffix(".bin").write_bytes(payload)
            path.write_text(json.dumps(doc), encoding="utf-8")
            count, ids = repaint(path)
            self.assertEqual((count, ids), (1, {1}))
            result = path.with_suffix(".bin").read_bytes()
            expected = np.rint(linear("D8DCCB") * 65535).astype("<u2").tobytes()
            self.assertEqual(result, payload[:12] + expected + payload[18:])
            self.assertEqual(repaint(path), (0, set()))
            self.assertEqual(path.with_suffix(".bin").read_bytes(), result)

    def test_checked_in_shells_are_reproducible_without_vendor_kit(self):
        count = 0
        with tempfile.TemporaryDirectory() as td:
            for shell in sorted(ROOT.glob("*/*.gltf")):
                if not interesting(shell):
                    continue
                target = Path(td) / "town" / shell.parent.name / shell.name
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(shell, target)
                shutil.copyfile(shell.with_suffix(".bin"), target.with_suffix(".bin"))
                self.assertEqual(repaint(target), (0, set()), shell.name)
                self.assertEqual(target.with_suffix(".bin").read_bytes(), shell.with_suffix(".bin").read_bytes())
                count += 1
        self.assertGreaterEqual(count, 16)


def verify_base(root: Path) -> dict:
    """All differences must be RGB of authorized COLOR_0; no other accessor or draw/sampler changes."""
    report = {}
    for path in sorted(ROOT.glob("*/*.gltf")):
        base_path = root / path.relative_to(ROOT)
        if not base_path.exists():
            continue
        old, new = json.loads(base_path.read_text()), json.loads(path.read_text())
        original, painted = base_path.with_suffix(".bin").read_bytes(), path.with_suffix(".bin").read_bytes()
        if original == painted:
            continue
        assert len(original) == len(painted) and interesting(path), path
        assert old["materials"] == new["materials"], path
        assert old["meshes"] == new["meshes"], path
        assert old["nodes"] == new["nodes"], path
        assert old["textures"] == new["textures"], path
        assert old["bufferViews"] == new["bufferViews"], path
        allowable = set()
        for mesh in old["meshes"]:
            for prim in mesh["primitives"]:
                if "COLOR_0" not in prim["attributes"] or "material" not in prim:
                    continue
                material = old["materials"][prim["material"]]["name"]
                if not swatches(path, material):
                    continue
                a = old["accessors"][prim["attributes"]["COLOR_0"]]
                view = old["bufferViews"][a["bufferView"]]
                width = int(a["type"][-1])
                byte_count = {5121: 1, 5123: 2, 5126: 4}[a["componentType"]]
                start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
                stride = view.get("byteStride", byte_count * width)
                for i in range(a["count"]):
                    allowable.update(range(start + i * stride, start + i * stride + byte_count * 3))
        actual = {i for i, (a, b) in enumerate(zip(original, painted)) if a != b}
        assert actual and actual <= allowable, path
        # The read-only asset hash is the invalidation trigger for Godot.
        assert new["asset"]["extras"]["buffer_md5"] == hashlib.md5(painted).hexdigest()
        old["asset"] = new["asset"]
        assert old == new, path
        with tempfile.TemporaryDirectory() as td:
            tmp = Path(td) / "town" / path.parent.name / path.name
            tmp.parent.mkdir(parents=True)
            shutil.copyfile(base_path, tmp)
            shutil.copyfile(base_path.with_suffix(".bin"), tmp.with_suffix(".bin"))
            count, ids = repaint(tmp)
            assert count and ids and tmp.with_suffix(".bin").read_bytes() == painted, path
            assert json.loads(tmp.read_text()) == new, path
        report[path.name] = {"buffer_bytes": len(painted), "changed_rgb_bytes": len(actual),
                             "primitives": sum(len(m["primitives"]) for m in new["meshes"]),
                             "materials": len(new["materials"]), "textures": len(new["textures"])}
    return report


class SourceComparisonTest(unittest.TestCase):
    @unittest.skipUnless(os.getenv("ASTRA_PIGMENT_BASE"), "base checkout not requested")
    def test_regenerated_base_matches_candidate_without_any_other_binary_differences(self):
        root = Path(os.environ["ASTRA_PIGMENT_BASE"]) / "art" / "town"
        report = verify_base(root)
        self.assertEqual(len(report), 16)
        print(json.dumps(report, indent=2))
