"""Art-source checks: python -m unittest discover -s tools_src/tests.

These regenerate only copies of the three specialist shells. The warrior source
is pinned and never written by these tests. Requires NumPy + Pillow, no Godot.
"""
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess
import sys
import unittest

TOOLS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS))
from check_living_armor_design import Model, WARRIOR_SHA256  # noqa: E402

BODY = TOOLS.parent / "art/creatures/living_armor"
BASE = BODY / "living_armor_body.glb"
ROLES = ("assassin", "archer", "mage")


class ReferenceRoleBuilds(unittest.TestCase):
    def test_warrior_is_original(self):
        self.assertEqual(Model(BASE).sha256, WARRIOR_SHA256)

    def test_baked_assets_share_skin_not_shape_and_use_authored_maps(self):
        warrior = Model(BASE)
        used = set()
        for role in ROLES:
            with self.subTest(role=role):
                new = Model(BODY / f"living_armor_{role}.glb")
                stats = new.audit(warrior, strict_art=True)
                self.assertEqual(stats["bones"], 65)
                self.assertEqual(stats["surfaces"], 6)
                self.assertGreater(stats["embedded_image_bytes"], 0)
                self.assertGreaterEqual(stats["normal_mapped_surfaces"], 2)
                self.assertNotEqual(new.sha256, warrior.sha256)
                self.assertNotIn(new.sha256, used)
                used.add(new.sha256)

    def test_all_three_sources_rebuild_the_committed_assets_exactly(self):
        fingerprint = Model(BASE).sha256
        with TemporaryDirectory() as temporary:
            for role in ROLES:
                with self.subTest(role=role):
                    dest = Path(temporary) / f"{role}.glb"
                    builder = TOOLS / f"build_living_armor_{role}.py"
                    args = (
                        ["--source", str(BASE), "--out", str(dest)] if role == "archer"
                        else [str(BASE), str(dest)]
                    )
                    proc = subprocess.run(
                        [sys.executable, str(builder), *args],
                        cwd=TOOLS.parent, capture_output=True, timeout=180, check=False,
                    )
                    self.assertEqual(proc.returncode, 0, proc.stderr.decode(errors="replace"))
                    self.assertEqual(
                        Model(dest).sha256, Model(BODY / f"living_armor_{role}.glb").sha256,
                        f"{role} changed after generation",
                    )
        self.assertEqual(Model(BASE).sha256, fingerprint)


if __name__ == "__main__":
    unittest.main()
