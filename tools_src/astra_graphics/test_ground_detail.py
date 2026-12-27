"""Offline guard for the packed ground detail atlas (NumPy + Pillow).

The red channel is painted turf. Other channels are earth, pebbles and
flagstones shared by roads, villages and distant surfaces. Never change them
while iterating grass. One lossless RGBA8 1024² atlas and its mipmaps are kept.
Run: python tools_src/astra_graphics/test_ground_detail.py
"""

import hashlib
import unittest
from copy import deepcopy
from pathlib import Path
import sys

import numpy as np
from PIL import Image

TOOLS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS))
import make_ground_detail_texture as turf  # noqa: E402

ATLAS = TOOLS.parent / "art/wilds/T_GroundDetail.png"
# Actual packed channels / sorted red values from integrated R4 ad0d3bcf.
PACKED_HASHES = (
    "9e4127b0a1367ab7c12edc05f9e37705326ecc40012fd29695f985ab4a5d9cf5",
    "4371bf03448dc32c3aaf94bacb18dd7159c7e9cc8770e82988caa73cfbbc83df",
    "4141ee55cb3eeaf710c0d9de2252064bb27ea55c1bfa70d4525ba2e7a521cb58",
)
RED_HISTOGRAM = "cfa3eea6d799f1acc5918d55a46d1cdbab60c777ca14ccb86fc7be44cc06ef6c"
RED_MEAN = 0.5380028294581993
BASE_MIP_STD = (0.12821, 0.12032, 0.10532, 0.08534, 0.06875, 0.05569, 0.04189, 0.02158, 0.01082)
BASE_RED_HASH = "870c33cc3876ad33c09c91de92e2fb3b77b397b78f7e507a6211e1bd34b99d78"


def sha(values):
    return hashlib.sha256(values.tobytes()).hexdigest()


class GroundDetail(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with Image.open(ATLAS) as image:
            cls.mode = image.mode
            cls.size = image.size
            cls.pixels = np.asarray(image).copy()

    def test_one_lossless_1024_atlas_and_unchanged_packed_channels(self):
        self.assertEqual(self.size, (1024, 1024))
        self.assertEqual(self.mode, "RGBA")
        self.assertEqual(self.pixels.dtype, np.uint8)
        self.assertEqual(tuple(sha(self.pixels[:, :, c]) for c in (1, 2, 3)), PACKED_HASHES)
        settings = Path(str(ATLAS) + ".import").read_text()
        self.assertIn("compress/mode=0", settings)
        self.assertIn("mipmaps/generate=true", settings)
        self.assertIn("mipmaps/limit=-1", settings)

    def test_turf_retains_exact_histogram_and_old_mip_brightness(self):
        red = self.pixels[:, :, 0]
        self.assertNotEqual(sha(red), BASE_RED_HASH, "a real new brush pattern, not the legacy atlas")
        self.assertEqual(sha(np.sort(red.ravel())), RED_HISTOGRAM)
        mip = red.astype(float) / 255.0
        for base in BASE_MIP_STD:
            half = mip.shape[0] // 2
            mip = mip.reshape(half, 2, half, 2).mean((1, 3))
            self.assertAlmostEqual(float(mip.mean()), RED_MEAN, places=12)
            self.assertLess(abs(float(mip.std()) - base), 0.012, "no noisy/coarse mip change")
        self.assertAlmostEqual(float(mip.mean()), RED_MEAN, places=12)

    def test_toroidal_seams_are_not_more_contrasty_than_interior(self):
        red = self.pixels[:, :, 0].astype(float) / 255.0
        for tile in (red, red.T):
            interior = float(np.mean(abs(np.diff(tile, axis=0))))
            seam = float(np.mean(abs(tile[0] - tile[-1])))
            self.assertLess(seam, interior * 1.25)
            self.assertGreater(seam, interior * 0.55)

    def test_generator_recreates_the_shipped_atlas_without_changing_legacy_stream(self):
        turf.random = np.random.default_rng(20261202)
        legacy = turf.paint_turf()
        state = deepcopy(turf.random.bit_generator.state)
        brushed = turf.paint_brushed_turf(legacy)
        self.assertEqual(turf.random.bit_generator.state, state, "independent brush stream")
        channels = [brushed, turf.paint_earth(), turf.paint_pebbles(), turf.paint_flagstones()]
        generated = (np.clip(np.stack(channels, axis=2), 0.0, 1.0) * 255.0).round().astype(np.uint8)
        np.testing.assert_array_equal(generated, self.pixels)


if __name__ == "__main__":
    unittest.main()
