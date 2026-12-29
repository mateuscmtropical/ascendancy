"""Conferência dos binários da carvoaria fora do Godot, só com NumPy.

Da raiz, python3 -m unittest discover -s tools_src/tests -p test_coalward.py
"""
import itertools
import shutil
import sys
import unittest
import wave
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

TOOLS = Path(__file__).resolve().parents[1]
ART = TOOLS.parent / "art"
sys.path.insert(0, str(TOOLS))
import coalward
import kilnfall
from forge_mesh import load_glb


def apparel():
    for piece, sex in itertools.product(coalward.PARTS, ("male", "female")):
        yield piece, sex, ART / "apparel" / f"{piece}_{sex}.glb"


def array(scene, data, index):
    """Vista dos dados inclusive nos arquivos do Blender com atributos intercalados."""
    field = scene["accessors"][index]
    view = scene["bufferViews"][field["bufferView"]]
    offset = view.get("byteOffset", 0) + field.get("byteOffset", 0)
    columns = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[field["type"]]
    dtype = np.dtype({5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[field["componentType"]])
    step = view.get("byteStride", columns * dtype.itemsize)
    return np.ndarray((field["count"], columns), dtype, data, offset, (step, dtype.itemsize))


class TestCoalward(unittest.TestCase):
    def test_skin_and_normals(self):
        for _, _, path in apparel():
            with self.subTest(file=path.name):
                scene, data = load_glb(path)
                self.assertEqual(len(scene["skins"][0]["joints"]), 65)
                for face in scene["meshes"][0]["primitives"]:
                    a = face["attributes"]
                    p = array(scene, data, a["POSITION"])
                    n = array(scene, data, a["NORMAL"])
                    j = array(scene, data, a["JOINTS_0"])
                    w = array(scene, data, a["WEIGHTS_0"])
                    index = array(scene, data, face["indices"])
                    self.assertLess(index.max(), len(p))
                    self.assertTrue(np.isfinite(p).all())
                    self.assertEqual(n.shape, p.shape)
                    self.assertEqual(j.shape, (len(p), 4))
                    self.assertEqual(w.shape, j.shape)
                    self.assertLess(j.max(), 65)
                    self.assertGreaterEqual(w.min(), 0)
                    np.testing.assert_allclose(w.sum(axis=1), 1, atol=0.002)
                    np.testing.assert_allclose(np.linalg.norm(n, axis=1), 1, atol=0.002)

    def test_rebuilding_does_not_stack_parts(self):
        with TemporaryDirectory() as directory:
            for piece, sex, path in apparel():
                with self.subTest(file=path.name):
                    copy = Path(directory) / path.name
                    shutil.copyfile(path, copy)
                    coalward.dress(copy, piece, sex)
                    first = copy.read_bytes()
                    coalward.dress(copy, piece, sex)
                    self.assertTrue(first == copy.read_bytes())
                    scene, _ = load_glb(copy)
                    source, _ = load_glb(path)
                    for key in ("skins", "nodes", "images", "textures", "accessors"):
                        self.assertEqual(scene.get(key), source.get(key))

    def test_axe_and_prize_grips_agree(self):
        def markers(path):
            scene, _ = load_glb(path)
            return {n["name"]: n.get("translation", [0, 0, 0]) for n in scene["nodes"]}

        with TemporaryDirectory() as directory:
            path = Path(directory) / "machado.glb"
            kilnfall.build(path)
            current = markers(path)
            self.assertEqual(current, markers(ART / "weapons" / path.name))
            prize = markers(ART / "weapons" / "machado_do_rei.glb")
            for name in ("grip_main", "grip_off", "blade_tip"):
                np.testing.assert_allclose(current[name], prize[name], atol=0.011)
            self.assertGreater(current["coal_tip"][1], current["coal_heel"][1])
            scene, _ = load_glb(path)
            faces = scene["meshes"][0]["primitives"]
            count = sum(scene["accessors"][f["indices"]]["count"] // 3 for f in faces)
            self.assertLessEqual(count, 3000)

    def test_axe_sounds_have_headroom(self):
        for key in ("draw", "swing", "split"):
            path = ART / "audio" / f"kiln_{key}.wav"
            with self.subTest(sound=key), wave.open(str(path)) as track:
                self.assertEqual((track.getnchannels(), track.getsampwidth()), (1, 2))
                self.assertEqual(track.getframerate(), 44100)
                signal = np.frombuffer(track.readframes(track.getnframes()), dtype="<i2") / 32768
                self.assertGreater(signal.std(), 0.03)
                self.assertLess(np.abs(signal).max(), 0.94)
