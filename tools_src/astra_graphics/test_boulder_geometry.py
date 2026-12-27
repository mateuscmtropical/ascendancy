"""Run with python3 tools_src/astra_graphics/test_boulder_geometry.py (NumPy/Pillow).

The rock is visual. WildsLedgeRocks places an independent 1.5 m tall obstacle, and
WildsFlora sinks its mesh 0.25 m. Compare against the original four parent solids,
not just an AABB: an unchanged box can hide a hole under a character's feet.
"""

import json
import sys
import unittest
from pathlib import Path

import numpy as np

TOOLS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS))
import build_boulder as rock  # noqa: E402

ART = TOOLS.parent / "art/wilds"


def top_at(points, tris, xz):
    result = np.full(len(xz), -np.inf)
    for triangle in tris:
        v = points[triangle]
        ab, ac = (v[1] - v[0])[[0, 2]], (v[2] - v[0])[[0, 2]]
        det = ab[0] * ac[1] - ab[1] * ac[0]
        if abs(det) < 1e-9:
            continue
        q = xz - v[0, [0, 2]]
        b = (q[:, 0] * ac[1] - q[:, 1] * ac[0]) / det
        c = (ab[0] * q[:, 1] - ab[1] * q[:, 0]) / det
        inside = (b >= -1e-6) & (c >= -1e-6) & (b + c <= 1 + 1e-6)
        y = v[0, 1] + b[inside] * (v[1, 1] - v[0, 1]) + c[inside] * (v[2, 1] - v[0, 1])
        result[inside] = np.maximum(result[inside], y)
    return result


class BoulderGeometry(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.points, cls.normals, cls.uv, cls.tris = rock.build()
        cls.original = []
        for centre, half, lean, turn, seed in rock.BLOCKS:
            spin = rock.turned(lean, turn)
            cuts = rock.planes_of(half, np.random.default_rng(seed))
            ns = np.array([spin @ n for n, _ in cuts])
            ds = np.array([d for _, d in cuts]) + ns @ centre
            cls.original.append((ns, ds))

    def test_each_triangle_stays_inside_one_original_solid(self):
        faces = self.points[self.tris]
        inside = np.zeros(len(faces), dtype=bool)
        for ns, ds in self.original:
            inside |= np.all(faces @ ns.T <= ds + 2e-5, axis=(1, 2))
        self.assertTrue(inside.all())

    def test_four_original_anchored_pieces_and_no_suspended_faces(self):
        # glTF splits corners to carry flat normals/UVs. Weld positions before counting
        # connected pieces: a leftover floating face is otherwise easy to miss.
        xyz, inverse = np.unique(self.points.round(5), axis=0, return_inverse=True)
        neighbors = [set() for _ in xyz]
        for a, b, c in inverse[self.tris]:
            neighbors[a].update((b, c))
            neighbors[b].update((a, c))
            neighbors[c].update((a, b))
        remaining = set(range(len(xyz)))
        pieces = []
        while remaining:
            todo = [remaining.pop()]
            seen = set(todo)
            while todo:
                next_vertices = neighbors[todo.pop()] & remaining
                todo.extend(next_vertices)
                remaining -= next_vertices
                seen |= next_vertices
            pieces.append(xyz[list(seen)])
        self.assertEqual(len(pieces), 4)
        for piece in pieces:
            self.assertGreaterEqual(np.linalg.matrix_rank(piece - piece[0]), 3)
            self.assertLess(float(piece[:, 1].min()), 0.0)

    def test_central_landing_and_original_walkable_top(self):
        grid = np.arange(-48, 49) * 0.025
        x, z = np.meshgrid(grid, grid)
        xz = np.column_stack((x.ravel(), z.ravel()))
        xz = xz[np.linalg.norm(xz, axis=1) <= 1.2]
        old = np.full(len(xz), -np.inf)
        for ns, ds in self.original:
            # Vertical line clipped by each outward half-space of the parent hull.
            reach = ds - xz @ ns[:, [0, 2]].T
            hi = np.min(reach[:, ns[:, 1] > 0] / ns[ns[:, 1] > 0, 1], axis=1)
            lo = np.max(reach[:, ns[:, 1] < 0] / ns[ns[:, 1] < 0, 1], axis=1)
            old = np.maximum(old, np.where(hi >= lo, hi, -np.inf))
        actual = top_at(self.points, self.tris, xz)
        central = np.linalg.norm(xz, axis=1) <= 0.70
        np.testing.assert_allclose(actual[central], old[central], rtol=0, atol=2e-5)
        walkable = old >= 1.5 + 0.25
        self.assertGreater(walkable.sum(), 100)
        self.assertTrue((actual[walkable] >= 1.5 + 0.25 - 2e-5).all())
        self.assertAlmostEqual(float(self.points[:, 1].max()), 1.9448953, places=5)

    def test_normals_atlas_bands_and_face_winding(self):
        verts = self.points[self.tris]
        face_vec = np.cross(verts[:, 1] - verts[:, 0], verts[:, 2] - verts[:, 0])
        facing = np.einsum("ij,ij->i", face_vec, self.normals[self.tris[:, 0]])
        self.assertTrue((facing > 1e-9).all())
        np.testing.assert_allclose(np.linalg.norm(self.normals, axis=1), 1.0, atol=1e-6)
        v = self.uv[self.tris, 1]
        self.assertTrue(((v.max(1) < rock.SIDES) | (v.min(1) > rock.SIDES)).all())

    def test_single_batch_budget_and_shipped_asset_match(self):
        meta = json.loads((ART / "boulder.gltf").read_text())
        prims = meta["meshes"][0]["primitives"]
        self.assertEqual((len(meta["meshes"]), len(prims), len(meta["materials"])), (1, 1, 1))
        self.assertEqual(meta["images"], [{"uri": "T_Boulder.png"}])
        self.assertLessEqual(len(self.tris), 146)
        data = b"".join(a.tobytes() for a in (self.points, self.normals, self.uv, self.tris))
        self.assertEqual(data, (ART / "boulder.bin").read_bytes())
        self.assertEqual(meta["buffers"][0]["byteLength"], len(data))
        self.assertEqual(meta["accessors"][3]["count"], self.tris.size)
        np.testing.assert_allclose(meta["accessors"][0]["min"], self.points.min(0))
        np.testing.assert_allclose(meta["accessors"][0]["max"], self.points.max(0))


if __name__ == "__main__":
    unittest.main()
