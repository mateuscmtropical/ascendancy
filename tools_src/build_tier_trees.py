"""Builds the two trees whose crown stands in tiers: flat domes of leaves, one above the other, on limbs that spread wide.

tier_tree_1 is upright and wide; tier_tree_2 leans and bends back. The skeleton (materials, texture links) comes from
old_tree_4. This script makes the wood and the dark hearts of the crown; grow_crowns.py puts the leaves on them:

Run: python tools_src/build_tier_trees.py && python tools_src/grow_crowns.py tier_tree_1 tier_tree_2
Then tools_src/bake_tree_impostors.gd.

  model        trunk_r  crown reach  crown base  height
  tier_tree_1  0.42     5.2          3.9         9.6
  tier_tree_2  0.38     5.0          2.9         8.4
"""

import re

import numpy as np

import grow_crowns as crowns

SKELETON = crowns.TOWN / "old_tree_4.gltf"
BARK = np.array([0.125, 0.078, 0.036])
MOSS = np.array([0.07, 0.115, 0.03])
SIDES = 9
# trunk: the points it bends through and its girth. tiers: middle of a dome (x, y, z), its reach, its height.
TREES = {
    "tier_tree_1": {
        "trunk": [(0, -0.2, 0), (0.12, 0.8, 0.05), (0.42, 1.9, -0.1), (0.3, 3.0, -0.3), (0.0, 3.9, -0.15)],
        "girth": 0.42,
        "tiers": [
            ((0.2, 7.9, 0.1), 3.0, 1.35),
            ((3.1, 5.9, 0.9), 2.0, 0.85),
            ((-2.7, 6.3, 1.5), 2.1, 0.9),
            ((-1.6, 5.5, -2.9), 1.9, 0.8),
            ((1.9, 6.4, -2.5), 1.8, 0.8),
            ((0.6, 4.9, 3.2), 1.6, 0.7),
        ],
    },
    "tier_tree_2": {
        "trunk": [(0, -0.2, 0), (0.45, 0.7, 0.1), (1.35, 1.6, 0.25), (2.1, 2.7, 0.1), (2.2, 3.9, -0.2)],
        "girth": 0.38,
        "tiers": [
            ((1.5, 6.9, -0.2), 2.6, 1.2),
            ((4.4, 5.3, 0.6), 1.9, 0.8),
            ((-1.0, 5.0, 0.9), 2.0, 0.8),
            ((2.4, 4.9, -2.7), 1.7, 0.7),
            ((3.0, 4.3, 2.6), 1.5, 0.65),
            ((-0.9, 3.5, -1.3), 1.2, 0.55),
        ],
    },
}


def curve(points, steps):
    """A smooth way through the points (Catmull-Rom)."""
    points = np.asarray(points, float)
    padded = np.concatenate([[2 * points[0] - points[1]], points, [2 * points[-1] - points[-2]]])
    way = []

    for index in range(len(points) - 1):
        a, b, c, d = padded[index : index + 4]

        for t in np.linspace(0, 1, steps, endpoint=False):
            way.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2 + (3 * b - a - 3 * c + d) * t**3))

    return np.array([*way, points[-1]])


class Wood:
    def __init__(self, rng):
        self.rng = rng
        self.rows = {"POSITION": [], "NORMAL": [], "TEXCOORD_0": [], "COLOR_0": [], "indices": []}
        self.count = 0

    def limb(self, way, radii, sides=SIDES, flute=0.1, twist=0.5):
        """A tube along the way; ridges turn round it, and moss lies on what faces up."""
        along = np.gradient(way, axis=0)
        along = crowns.unit(along)
        side = crowns.unit(np.cross(along, [0.13, 0.05, 1.0]))
        up = np.cross(side, along)
        length = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(way, axis=0), axis=1))])
        turn = np.linspace(0, 2 * np.pi, sides + 1)[None] + length[:, None] * twist
        ridge = 1 + flute * np.sin(np.linspace(0, 2 * np.pi, sides + 1) * 3)[None]
        out = np.cos(turn)[..., None] * side[:, None] + np.sin(turn)[..., None] * up[:, None]
        points = way[:, None] + out * (np.asarray(radii)[:, None] * ridge)[..., None]
        moss = np.clip(out[..., 1] * 1.4 - 0.25, 0, 1) + np.clip(0.5 - points[..., 1], 0, 0.5)
        shade = self.rng.uniform(0.88, 1.1, moss.shape) * (0.8 + 0.2 * np.sin(np.linspace(0, 2 * np.pi, sides + 1) * 3))
        color = (BARK + (MOSS - BARK) * np.clip(moss, 0, 0.85)[..., None]) * shade[..., None]
        color[:, -1] = color[:, 0]
        uv = np.stack(np.broadcast_arrays(np.linspace(0, 2, sides + 1)[None], -length[:, None] * 0.4), -1)
        ring = np.arange(len(way) - 1)[:, None] * (sides + 1) + np.arange(sides)[None] + self.count
        a, b, c, d = ring, ring + 1, ring + sides + 1, ring + sides + 2
        self.rows["indices"].append(np.stack([a, c, b, b, c, d], -1).reshape(-1))

        for name, rows in (("POSITION", points), ("NORMAL", out), ("TEXCOORD_0", uv), ("COLOR_0", color)):
            self.rows[name].append(np.asarray(rows).reshape(-1, rows.shape[-1]))

        self.count += points.shape[0] * points.shape[1]

    def packed(self):
        rows = {name: np.concatenate(parts) for name, parts in self.rows.items()}
        return crowns.pack(rows["POSITION"], rows["NORMAL"], rows["TEXCOORD_0"], rows["COLOR_0"], rows["indices"])


def dome(middle, reach, height, rng):
    """The clumps of one tier: a high one in the middle and a ring of low ones, flat underneath."""
    middle = np.asarray(middle, float)
    clumps = [(middle + [0, height * 0.12, 0], np.array([reach * 0.62, height * 0.8, reach * 0.62]))]
    ring = 4 if reach < 2 else 6
    start = rng.uniform(0, 2 * np.pi)

    for index in range(ring):
        turn = start + 2 * np.pi * (index + rng.uniform(-0.2, 0.2)) / ring
        wide = reach * rng.uniform(0.4, 0.5)
        out = (reach - wide) * rng.uniform(0.92, 1.1)
        spot = middle + [np.cos(turn) * out, -height * rng.uniform(0.18, 0.36), np.sin(turn) * out]
        clumps.append((spot, np.array([wide, height * rng.uniform(0.48, 0.62), wide])))

    return clumps


def build(name, plan):
    rng = np.random.default_rng(sum(name.encode()))
    wood = Wood(rng)
    trunk = curve(plan["trunk"], 4)
    high = np.clip(trunk[:, 1] / trunk[-1, 1], 0, 1)
    girth = plan["girth"] * (1.0 - 0.32 * high + 0.55 * np.exp(-np.clip(trunk[:, 1], 0, None) * 2.6))
    clumps = []

    wood.limb(trunk, girth, SIDES + 2)

    for index in range(6):
        turn = 2 * np.pi * (index + rng.uniform(-0.25, 0.25)) / 6
        way, reach = np.array([np.cos(turn), 0, np.sin(turn)]), rng.uniform(1.0, 1.9)
        bend = np.array([-way[2], 0, way[0]]) * rng.uniform(-0.4, 0.4)
        root = [way * 0.1 + [0, 0.55, 0], way * 0.5 + [0, 0.22, 0], way * reach * 0.7 + bend + [0, 0.04, 0], way * reach + bend * 2 - [0, 0.16, 0]]
        wood.limb(curve(root, 3), np.linspace(plan["girth"] * 0.5, 0.05, 10), 6)

    for middle, reach, height in plan["tiers"]:
        middle = np.asarray(middle, float)
        start = trunk[-1] if middle[1] > 5.5 else trunk[-4]
        foot = middle - [0, height * 0.3, 0]
        elbow = start + (foot - start) * [0.55, 0.3, 0.55]
        wood.limb(curve([start - [0, 0.15, 0], elbow, foot], 5), np.linspace(plan["girth"] * 0.52, 0.09, 11), 7)

        for _ in range(2):
            tip = middle + [*(rng.uniform(-0.6, 0.6, 1) * reach), -height * 0.12, *(rng.uniform(-0.6, 0.6, 1) * reach)]
            wood.limb(curve([elbow + (foot - elbow) * 0.55, (foot + tip) / 2 - [0, 0.12, 0], tip], 3), np.linspace(0.1, 0.035, 7), 4)

        clumps += dome(middle, reach, height, rng)

    save(name, wood.packed(), clumps, rng)


def save(name, wood, clumps, rng):
    path = crowns.TOWN / f"{name}.gltf"
    model = crowns.Model(SKELETON)
    ends = np.array([np.min([c - r for c, r in clumps], 0), np.max([c + r for c, r in clumps], 0)])
    middle, reach = ends.mean(0), (ends[1] - ends[0]) / 2
    cores = crowns.grow_cores(clumps, np.array([0.3, 0.5, 0.1]), (ends[0][1], ends[1][1], middle, reach), rng)
    fresh = {id(part): wood if model.material_of(part) == "M_OldBark" else cores for _, part in model.primitives()}

    # The name that lets the groves change the colour of the leaves (WildsFoliage).
    next(m for m in model.data["materials"] if m["name"] == "M_OldLeafCard")["name"] = "Leaves_NormalTree"
    model.path = path
    model.data["asset"]["extras"] = {"core_size": crowns.CORE_SIZE}
    model.data["asset"]["generator"] = "build_tier_trees.py"
    model.save(fresh)
    settings = path.with_suffix(".gltf.import")

    if not settings.exists():
        # Only the materials and the parameters: Godot gives the copy its own uid and files.
        text = SKELETON.with_suffix(".gltf.import").read_text().replace(SKELETON.stem, name)
        lines = re.sub(r',\n"M_OldLeafCard": \{.*?\}', "", text, flags=re.S).splitlines()
        settings.write_text("\n".join(line for line in lines if not line.startswith(("uid=", "path=", "dest_files="))) + "\n")

    print(name, "clumps", len(clumps), "wood triangles", len(wood["indices"]) // 3, "from", ends[0].round(1), "to", ends[1].round(1))


if __name__ == "__main__":
    for name, plan in TREES.items():
        build(name, plan)
