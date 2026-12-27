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
        self.assertIn("lagoon-wide-gold", p.stdout)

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

    def invoke(self, scene, *extra):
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
                    *extra,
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

    def test_lagoon_cameras_match_world_points_in_godot(self):
        if not GODOT:
            self.skipTest("pass the actual Godot 4.7.2 binary")
        with tempfile.TemporaryDirectory() as tmp:
            d = Path(tmp)
            (d / "project.godot").write_text(
                'config_version=5\n[application]\nconfig/name="Camera QA"\n'
            )
            (d / "graphics_probe.gd").write_bytes(
                (HERE / "graphics_probe.gd").read_bytes()
            )
            (d / "pose_test.gd").write_text(
                """extends "res://graphics_probe.gd"

func _initialize() -> void:
    exercise.call_deferred()

func exercise() -> void:
    var scene := Node3D.new()
    root.add_child(scene)
    current_scene = scene
    var cam := Camera3D.new()
    scene.add_child(cam)
    cam.make_current()
    for mode: String in ["near", "far", "wide"]:
        _map_pose = mode
        _apply_map_pose()
        var point: Vector3 = MAP_POSES[mode][0]
        var target: Vector3 = MAP_POSES[mode][1]
        var facing: Vector3 = -cam.global_basis.z
        if cam.global_position != point or not is_equal_approx(cam.fov, 53.0):
            quit(8)
            return
        if facing.dot(point.direction_to(target)) < 0.99999:
            quit(9)
            return
    print("POSE_CONTRACT_OK")
    quit()
"""
            )
            p = subprocess.run(
                [
                    GODOT,
                    "--headless",
                    "--path",
                    str(d),
                    "--script",
                    "res://pose_test.gd",
                ],
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                text=True,
                timeout=30,
                env={**os.environ, "XDG_DATA_HOME": tmp, "APPDATA": tmp},
            )
            self.assertEqual(p.returncode, 0, p.stdout)
            self.assertIn("POSE_CONTRACT_OK", p.stdout)
            self.assertNotIn("SCRIPT ERROR:", p.stdout)

    def test_rejects_invalid_lagoon_pose(self):
        for scene, mode in [
            ("wilds_shots", "other"),
            ("hub_shots", "near"),
        ]:
            with self.subTest(scene=scene, mode=mode):
                p = self.invoke(
                    "res://tests/shots/" + scene + ".tscn", "--qa-map-pose=" + mode
                )
                self.assertEqual(p.returncode, 2, p.stdout)
                self.assertIn("invalid fixed lagoon", p.stdout)

    def test_headless_has_no_drawable_device(self):
        p = self.invoke("res://tests/shots/hub_shots.tscn")
        self.assertEqual(p.returncode, 3, p.stdout)
        self.assertIn("no drawable native", p.stdout)


if __name__ == "__main__":
    unittest.main()
