"""Contract tests of the driver/probe failure paths; no fake gameplay images are produced."""

import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from log_checks import split_engine_errors

HERE = Path(__file__).resolve().parent
GODOT = str(Path(sys.argv.pop(1)).resolve(strict=True)) if len(sys.argv) > 1 else None


class CaptureContracts(unittest.TestCase):
    def test_help_explains_software_limit(self):
        p = subprocess.run(
            [sys.executable, str(HERE / "capture_ab.py"), "--help"],
            capture_output=True,
            text=True,
        )
        self.assertEqual(p.returncode, 0)
        self.assertIn("--shots-only", p.stdout)
        self.assertIn("--allow-software", p.stdout)

    def test_rejects_output_in_checkout_before_creating_anything(self):
        with tempfile.TemporaryDirectory() as tmp:
            a, b = Path(tmp) / "a", Path(tmp) / "b"
            a.mkdir()
            b.mkdir()
            out = a / "evidence"
            cp = subprocess.run(
                [
                    sys.executable,
                    str(HERE / "capture_ab.py"),
                    "--godot",
                    sys.executable,
                    "--base",
                    str(a),
                    "--candidate",
                    str(b),
                    "--out",
                    str(out),
                ],
                capture_output=True,
                text=True,
            )
            self.assertNotEqual(cp.returncode, 0)
            self.assertIn("outside", cp.stderr.lower())
            self.assertFalse(out.exists())

    def test_only_known_post_finalize_cleanup_is_separate_from_frame_errors(self):
        leak = (
            "ERROR: 16 resources still in use at exit (run with --verbose for details)."
        )
        broken = "ERROR: Unable to load requested scene."
        script = "SCRIPT ERROR: Parse Error: expected expression"
        errors, cleanup = split_engine_errors(
            "\n".join([leak, "QA_MEM {}", leak, broken, script])
        )
        self.assertEqual(errors, [leak, broken, script])
        self.assertEqual(cleanup, [leak])

    def invoke(self, scene):
        if not GODOT:
            self.skipTest("pass an actual Godot 4.7.2 binary")
        with tempfile.TemporaryDirectory() as tmp:
            d = Path(tmp)
            (d / "project.godot").write_text(
                'config_version=5\n[application]\nconfig/name="QA probe"\n'
            )
            shot = d / "never.png"
            cp = subprocess.run(
                [
                    GODOT,
                    "--headless",
                    "--path",
                    str(d),
                    "--script",
                    str(HERE / "graphics_probe.gd"),
                    "--",
                    "--qa-scene=" + scene,
                    "--shot-out=" + str(shot),
                ],
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                text=True,
                timeout=40,
                env={**os.environ, "XDG_DATA_HOME": tmp, "APPDATA": tmp},
            )
            self.assertFalse(shot.exists())
            return cp

    def test_invalid_scene(self):
        p = self.invoke("res://arbitrary.tscn")
        self.assertEqual(p.returncode, 2, p.stdout)
        self.assertIn("invalid scene", p.stdout)

    def test_headless_has_no_drawable_device(self):
        p = self.invoke("res://tests/shots/hub_shots.tscn")
        self.assertEqual(p.returncode, 3, p.stdout)
        self.assertIn("no drawable native", p.stdout)


if __name__ == "__main__":
    unittest.main()
