"""Props of the generated wilds outside the town (Blender bmesh -> glTF in art/wilds/).

  model             what                                                         height
  spire_tall        conical sandstone spire, layered and lumpy (termite mound)   ~2.8 m
  spire_twin        two spires fused at the base                                 ~2.5 m
  spire_stub        short broad spire with a broken top                          ~1.5 m
  apple_tree        small orchard tree, green crown, red-yellow apples baked in  ~4.5 m
  orange_tree       rounder dark-green crown, oranges baked in                   ~5 m
  berry_bush        low leafy bush with clusters of red berries                  ~0.9 m
  grass_patch       dense patch of bent blades, vertex-colored, no alpha         ~0.4 m

Fruit is part of the model (no floating fruit, no extra draw call). The sidecar JSON keeps the fruit anchors
(local metres) for a future harvest feature. The fruit trees reuse build_trees.py (same bark, leaves and cards as
the town trees). Spires get a tiling grain texture (triplanar in Godot) multiplied by vertex colors.

Origin = base center, +Y up in Godot. Ground sink is the game's job (WildsFloraRule.sink).

Usage:
  blender -b --factory-startup -P tools_src/build_wilds_props.py [-- spire_tall apple_tree ...]
"""

import json
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
import numpy
from mathutils import Matrix, Vector
from mathutils import noise as mathutils_noise
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))

import build_trees as trees  # noqa: E402

TOWN_MATERIAL_WRITER = trees.write_godot_material
trees.CARDS_PER_CLUMP = 96  # smaller crowns than the town trees: more cards so the leaf mass never shows bare

OUTPUT_DIR = trees.PROJECT_DIR / "art" / "wilds"
SPIRE_STOPS = ("#7E6248", "#B8946A", "#D9BC8E", "#EEDDB8")  # groove -> ledge highlight, sandy beige
SPIRE_STAIN = "#B0704A"  # iron-red band
SPIRE_DIRT = "#6E5A40"
SPIRE_VARIANTS = {
    # height, base radius, profile power (higher = slimmer top), band height range, lump, tip radius, broken top
    "spire_tall": [dict(seed=5, height=2.8, radius=0.62, power=1.25, bands=(0.16, 0.3), lump=0.16, tip=0.05, offset=(0.0, 0.0), lean=0.12)],
    "spire_twin": [
        dict(seed=9, height=2.5, radius=0.55, power=1.2, bands=(0.14, 0.26), lump=0.15, tip=0.05, offset=(-0.32, 0.0), lean=-0.16),
        dict(seed=12, height=1.7, radius=0.48, power=1.15, bands=(0.14, 0.24), lump=0.15, tip=0.06, offset=(0.38, 0.12), lean=0.2),
    ],
    "spire_stub": [dict(seed=17, height=1.5, radius=0.72, power=0.85, bands=(0.12, 0.22), lump=0.18, tip=0.26, offset=(0.0, 0.0), lean=0.06, broken=True)],
}
SPIRE_SIDES = 20
SPIRE_RING_STEP = 0.07
RUBBLE_COUNT = 5

trees.BLOOM_STOPS["citrus"] = ("#123A24", "#2A6A3C", "#69A653")
TREE_BUILD_SCALE = 2.0  # fruit trees are built at 2x (town-sized leaf cards) and shrunk, so the cards stay in proportion
FRUIT_TREES = {  # build-scale numbers (halved in the model)
    "apple_tree": dict(seed=101, trunk_r=0.36, fork=2.8, lean=0.5, primaries=4, secondaries=1, leader=1.6, tops=1, length=(2.8, 3.4), elevation=(48, 62), bend=0.25, clump=(1.9, 2.4), flatten=0.8, roots=0, canopy_base=3.4),
    "orange_tree": dict(seed=113, trunk_r=0.32, fork=2.3, lean=0.3, primaries=5, secondaries=0, leader=2.4, tops=2, length=(2.4, 3.0), elevation=(32, 46), bend=0.15, clump=(2.2, 2.7), flatten=0.92, roots=0, canopy_base=2.8, palette="citrus"),
}
FRUIT_LOOKS = {
    # radius, squash (y/x), color stops low -> high, count, stem
    # radius, squash (z/x), color stops low -> high, how many, stem, band of leaf normals (z) that may carry fruit
    "apple_tree": dict(radius=0.11, squash=0.88, stops=("#8E1E1E", "#D4372B", "#E9B648"), count=30, stem=True, band=(-0.75, 0.45)),
    "orange_tree": dict(radius=0.12, squash=1.0, stops=("#C4561A", "#F08A24", "#FFB54A"), count=34, stem=False, band=(-0.75, 0.45)),
    "berry_bush": dict(radius=0.035, squash=1.0, stops=("#4A0B1E", "#A3192F", "#E04A55"), count=20, stem=False, band=(-0.35, 0.85), detail=1),
}
GRASS_STOPS = ("#2F6E36", "#4F9E3E", "#8BCB4E", "#C8E57A")  # blade root -> sunlit tip, bright meadow green
GRASS_BLADES = 46
GRASS_REACH = 0.42  # radius of the patch
GRASS_HEIGHT = (0.22, 0.5)
BUSH_BUILD_SCALE = 3.0  # bush leaves are built at 3x (the town card size) and shrunk, so the cards stay in proportion
BUSH_CLUMPS = [((0.0, 0.0, 1.2), 1.15), ((0.9, 0.4, 0.95), 0.9), ((-0.8, 0.5, 0.9), 0.85), ((0.1, -0.9, 0.9), 0.85)]

GODOT_MATERIALS = {
    "M_GrassPatch": ("wilds_grass_patch", None, 1.0, False),
    "M_Spire": ("wilds_spire", "res://art/wilds/textures/T_SpireGrain.png", 1.0, True),
    "M_Fruit": ("wilds_fruit", None, 0.45, False),
}


def tiling_noise(generator: numpy.random.Generator, size: int, across: float, down: float) -> numpy.ndarray:
    """Smooth noise from 0 to 1 that tiles both ways; across, down: how many blots fit in the side."""
    waves = numpy.fft.fft2(generator.standard_normal((size, size)))
    x = numpy.fft.fftfreq(size) * size / across
    y = numpy.fft.fftfreq(size)[:, None] * size / down
    blots = numpy.real(numpy.fft.ifft2(waves * numpy.exp(-(x**2 + y**2))))

    return (blots - blots.min()) / (blots.max() - blots.min())


def paint_spire_grain() -> numpy.ndarray:
    """Neutral grey dried earth in uneven layers: a lit lip on top of each, a dark seam under it
    and chips along the seams; tiles both ways."""
    size = 512
    generator = numpy.random.default_rng(21)
    rows = numpy.arange(size)[:, None] / size
    sway = (tiling_noise(generator, size, 3.0, 1.5) - 0.5) * 0.09
    chips = (tiling_noise(generator, size, 26.0, 10.0) - 0.5) * 0.022
    height = (rows + sway + chips) % 1.0
    edges = numpy.sort((numpy.arange(9) + generator.uniform(-0.3, 0.3, 9)) / 9.0 % 1.0)
    layer = numpy.searchsorted(edges, height) % 9
    thickness = (edges - numpy.roll(edges, 1)) % 1.0
    inside = ((height - numpy.roll(edges, 1)[layer]) % 1.0) / thickness[layer]
    value = 0.76 + generator.uniform(-0.07, 0.07, 9)[layer]
    value += 0.13 * numpy.exp(-(((inside - 0.13) / 0.09) ** 2)) - 0.1 * numpy.clip(inside - 0.55, 0.0, 1.0)
    value *= 1.0 - 0.42 * numpy.exp(-((numpy.minimum(inside, 1.0 - inside) * thickness[layer] / 0.006) ** 2))
    value += 0.12 * (tiling_noise(generator, size, 7.0, 7.0) - 0.5)
    value += 0.07 * (tiling_noise(generator, size, 60.0, 34.0) - 0.5)
    value = numpy.clip(value, 0.35, 1.0)[::-1]  # Blender keeps the bottom row first

    return numpy.dstack([value, value * 0.98, value * 0.95, numpy.ones_like(value)])


def spire_radius(params: dict, height: float, angle: float, band_index: int, band_share: float) -> float:
    share = height / params["height"]
    seed = params["seed"]
    body = params["radius"] * (1.0 - share) ** params["power"] + params["tip"]
    depth = 0.05 + 0.08 * (0.5 + 0.5 * mathutils_noise.noise(Vector((band_index * 0.7, seed, 0.3))))
    ledge = depth * (2.0 * math.sin(math.pi * band_share) ** 0.6 - 1.0)  # strata bulge, seams pinch; depth varies per band
    point = Vector((math.cos(angle) * 1.1, math.sin(angle) * 1.1, height * 1.3 + seed))
    lump = params["lump"] * mathutils_noise.noise(point) + 0.05 * mathutils_noise.noise(point * 3.7)
    flute = 0.05 * math.sin(5 * angle + 2.0 * mathutils_noise.noise(Vector((height * 0.8, seed, 1.7))))  # termite-mound ribs
    base_flare = 0.35 * max(0.0, 1.0 - height / 0.35) ** 2

    return max(0.03, body * (1.0 + ledge + lump + flute + base_flare))


def spire_axis(params: dict, height: float) -> Vector:
    """The spire's center line: a slow lean plus a noisy wobble, so no two read as a straight cone."""
    share = height / params["height"]
    wobble = Vector((mathutils_noise.noise(Vector((height * 0.9, params["seed"], 0.0))), mathutils_noise.noise(Vector((height * 0.9, 0.0, params["seed"]))), 0.0))

    return Vector((params["lean"], 0.0, 0.0)) * share ** 2 + wobble * 0.12 * params["radius"] * (0.3 + share)


def spire_color(height: float, params: dict, band_share: float, band_index: int, rng: random.Random) -> tuple:
    share = height / params["height"]
    amount = 0.25 + 0.55 * math.sin(math.pi * band_share) + 0.2 * share + rng.uniform(-0.06, 0.06)
    color = trees.ramp_color(SPIRE_STOPS, amount)

    if band_index % 5 == 2:
        color = trees.mix_colors(color, trees.hex_color(SPIRE_STAIN), 0.3)

    return trees.mix_colors(color, trees.hex_color(SPIRE_DIRT), max(0.0, 1.0 - height / 0.3) * 0.6)


def band_layout(params: dict, rng: random.Random) -> list:
    """Heights where each stratum starts, bottom to top."""
    starts = [0.0]

    while starts[-1] < params["height"]:
        starts.append(starts[-1] + rng.uniform(*params["bands"]) * rng.choice((0.6, 1.0, 1.0, 1.6)))

    return starts


def build_spire(part: trees.Part, params: dict) -> None:
    rng = random.Random(params["seed"])
    bands = band_layout(params, rng)
    ring_count = max(8, round(params["height"] / SPIRE_RING_STEP))
    offset = Vector((params["offset"][0], params["offset"][1], 0.0))
    rings = []

    for ring_index in range(ring_count + 1):
        height = params["height"] * ring_index / ring_count
        band_index = max(index for index, start in enumerate(bands) if start <= height + 1e-6)
        band_share = (height - bands[band_index]) / (bands[band_index + 1] - bands[band_index]) if band_index + 1 < len(bands) else 0.5
        lean = spire_axis(params, height)
        top_cut = params.get("broken") and ring_index == ring_count
        ring = []

        for side in range(SPIRE_SIDES):
            angle = 2 * math.pi * side / SPIRE_SIDES
            radius = spire_radius(params, height, angle, band_index, band_share)
            jag = rng.uniform(-0.12, 0.05) if top_cut else 0.0
            position = offset + lean + Vector((math.cos(angle) * radius, math.sin(angle) * radius, height + jag - 0.08))
            ring.append((part.mesh.verts.new(position), spire_color(height, params, band_share, band_index, rng)))

        rings.append(ring)

    for ring_index in range(ring_count):
        lower, upper = rings[ring_index], rings[ring_index + 1]

        for side in range(SPIRE_SIDES):
            following = (side + 1) % SPIRE_SIDES
            corners = [lower[side], lower[following], upper[following], upper[side]]
            part.add_face([corner[0] for corner in corners], [corner[1] for corner in corners], [(0, 0)] * 4)

    top = rings[-1]
    part.add_face([corner[0] for corner in top], [corner[1] for corner in top], [(0, 0)] * len(top), smooth=False)


def build_rubble(part: trees.Part, rng: random.Random, reach: float) -> None:
    for _ in range(RUBBLE_COUNT):
        angle = rng.uniform(0, 2 * math.pi)
        center = Vector((math.cos(angle), math.sin(angle), 0.0)) * rng.uniform(reach, reach + 0.5)
        size = rng.uniform(0.1, 0.24)
        result = bmesh.ops.create_icosphere(part.mesh, subdivisions=1, radius=1.0)

        for vertex in result["verts"]:
            vertex.co = center + Vector((vertex.co.x * size * rng.uniform(0.8, 1.3), vertex.co.y * size, vertex.co.z * size * 0.6))

        color = trees.ramp_color(SPIRE_STOPS, rng.uniform(0.45, 0.8))
        faces = {face for vertex in result["verts"] for face in vertex.link_faces}

        for face in faces:
            face.smooth = False

            for loop in face.loops:
                loop[part.color_layer] = color


def build_spire_model(name: str) -> dict:
    grain = bpy.data.images.get("T_SpireGrain") or trees.new_image("T_SpireGrain", paint_spire_grain())
    part = trees.Part("Spire", trees.make_material("M_Spire", grain, roughness=1.0))
    rng = random.Random(len(name))

    for params in SPIRE_VARIANTS[name]:
        build_spire(part, params)

    build_rubble(part, rng, max(params["radius"] for params in SPIRE_VARIANTS[name]) * 1.4)

    return {"objects": [part.to_object()], "fruit": []}


def add_fruit(part: trees.Part, rng: random.Random, center: Vector, look: dict) -> None:
    radius = look["radius"]
    result = bmesh.ops.create_icosphere(part.mesh, subdivisions=look.get("detail", 2), radius=radius)
    blush = rng.uniform(0.0, 1.0)

    for vertex in result["verts"]:
        vertex.co = center + Vector((vertex.co.x, vertex.co.y, vertex.co.z * look["squash"]))

    for face in {face for vertex in result["verts"] for face in vertex.link_faces}:
        face.smooth = True

        for loop in face.loops:
            up = (loop.vert.co.z - center.z) / radius * 0.5 + 0.5
            loop[part.color_layer] = trees.ramp_color(look["stops"], 0.25 + 0.5 * up * blush + 0.25 * up)

    if look["stem"]:
        stem_color = trees.hex_color("#4A3020")
        trees.tube(part, [center + Vector((0, 0, radius * 0.7)), center + Vector((0.01, 0, radius * 1.35))], [0.008, 0.005], 4, lambda *_: stem_color)


def foliage_tree(objects: list) -> BVHTree:
    """BVH of the leaf mass and the leaf cards together: the outer skin of the crown as seen from outside."""
    builder = bmesh.new()

    for scene_object in objects:
        if scene_object.name in ("LeafMass", "LeafCards"):
            builder.from_mesh(scene_object.data)

    return BVHTree.FromBMesh(builder)


def hang_fruit_on_leaves(objects: list, fruit_part: trees.Part, rng: random.Random, look: dict) -> list:
    """Fruit nestles in the outer skin of the crown (first leaf hit by a ray coming in from outside), half
    showing, on the sides and underside where it reads from the ground."""
    leaf_mesh = next(scene_object for scene_object in objects if scene_object.name == "LeafMass").data
    skin = foliage_tree(objects)
    low, high = look["band"]
    candidates = [vertex for vertex in leaf_mesh.vertices if low < vertex.normal.z < high]
    anchors = []

    for vertex in rng.sample(candidates, min(look["count"], len(candidates))):
        outward = (vertex.normal + Vector((rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 0.0))).normalized()
        hit, _normal, _index, _distance = skin.ray_cast(vertex.co + outward * 2.0, -outward)
        center = (hit if hit is not None else vertex.co) + outward * look["radius"] * 0.35
        add_fruit(fruit_part, rng, center, look)
        anchors.append([round(center.x, 3), round(center.z, 3), round(-center.y, 3)])  # Godot: x, y = z, z = -y

    return anchors


def build_fruit_tree_model(name: str) -> dict:
    result = trees.build_old_tree(name, FRUIT_TREES[name])
    shrink_objects(result["objects"], 1.0 / TREE_BUILD_SCALE)
    fruit_part = trees.Part("Fruit", trees.make_material("M_Fruit", None, roughness=0.45))
    anchors = hang_fruit_on_leaves(result["objects"], fruit_part, random.Random(FRUIT_TREES[name]["seed"]), FRUIT_LOOKS[name])

    return {"objects": result["objects"] + [fruit_part.to_object()], "fruit": anchors}


def shrink_objects(objects: list, factor: float) -> None:
    for scene_object in objects:
        scene_object.data.transform(Matrix.Scale(factor, 4))
        scene_object.data.update()


def build_berry_bush_model(name: str) -> dict:
    rng = random.Random(131)
    leaf = trees.Part("LeafMass", trees.make_material("M_OldLeaf", None, roughness=0.9))
    card_image = bpy.data.images.get("T_LeafCluster") or trees.new_image("T_LeafCluster", trees.paint_leaf_cluster_image())
    cards = trees.Part("LeafCards", trees.make_material("M_OldLeafCard", card_image, use_alpha=True, roughness=0.9))
    shrink = 1.0 / BUSH_BUILD_SCALE

    for center, radius in BUSH_CLUMPS:
        trees.add_clump(leaf, cards, rng, Vector(center), radius, 0.85, (0.0, 2.6))

    objects = [leaf.to_object(), cards.to_object()]
    shrink_objects(objects, shrink)

    fruit_part = trees.Part("Fruit", trees.make_material("M_Fruit", None, roughness=0.45))
    anchors = hang_berry_clusters(objects, fruit_part, rng)

    return {"objects": objects + [fruit_part.to_object()], "fruit": anchors}


def hang_berry_clusters(objects: list, fruit_part: trees.Part, rng: random.Random) -> list:
    look = FRUIT_LOOKS["berry_bush"]
    anchors = hang_fruit_on_leaves(objects, trees.Part("Scratch", None), rng, {**look, "count": look["count"]})

    for anchor in anchors:
        base = Vector((anchor[0], -anchor[2], anchor[1]))
        offsets = [Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 0.4))) * look["radius"] * 1.6 for _ in range(4)]

        for offset in offsets:
            add_fruit(fruit_part, rng, base + offset, look)

    return anchors


def build_grass_patch_model(name: str) -> dict:
    """A dense patch of bent blades (one tapered triangle pair each), no texture and no alpha: cheap and thick.
    Normals all point up so the blades light like the ground they grow from."""
    rng = random.Random(211)
    part = trees.Part("Grass", trees.make_material("M_GrassPatch", None, roughness=1.0))

    for _ in range(GRASS_BLADES):
        add_grass_blade(part, rng)

    grass = part.to_object()
    grass.data.normals_split_custom_set_from_vertices([(0.0, 0.0, 1.0)] * len(grass.data.vertices))

    return {"objects": [grass], "fruit": []}


def add_grass_blade(part: trees.Part, rng: random.Random) -> None:
    distance = GRASS_REACH * math.sqrt(rng.random())
    angle = rng.uniform(0, 2 * math.pi)
    root = Vector((math.cos(angle) * distance, math.sin(angle) * distance, -0.02))
    height = rng.uniform(*GRASS_HEIGHT) * (1.0 - 0.35 * distance / GRASS_REACH)
    facing = rng.uniform(0, 2 * math.pi)
    side = Vector((math.cos(facing), math.sin(facing), 0.0)) * rng.uniform(0.018, 0.03)
    lean = Vector((math.cos(angle), math.sin(angle), 0.0)) * height * rng.uniform(0.15, 0.45)
    middle = root + lean * 0.35 + Vector((0, 0, height * 0.55))
    tip = root + lean + Vector((0, 0, height))
    shade = rng.uniform(-0.08, 0.08)
    low, mid, top = (trees.ramp_color(GRASS_STOPS, amount + shade) for amount in (0.05, 0.5, 0.95))
    corners = [part.mesh.verts.new(point) for point in (root - side, root + side, middle + side * 0.7, middle - side * 0.7, tip)]

    part.add_face(corners[:4], [low, low, mid, mid], [(0, 0)] * 4)
    part.add_face([corners[3], corners[2], corners[4]], [mid, mid, top], [(0, 0)] * 3)


def write_godot_material(material_name: str) -> str:
    if material_name in trees.GODOT_MATERIALS:
        return TOWN_MATERIAL_WRITER(material_name)

    file_name, texture_path, roughness, triplanar = GODOT_MATERIALS[material_name]
    lines = ['[gd_resource type="StandardMaterial3D" format=3]', ""]

    if texture_path:
        lines = ['[gd_resource type="StandardMaterial3D" load_steps=2 format=3]', "", f'[ext_resource type="Texture2D" path="{texture_path}" id="1_texture"]', ""]

    lines += ["[resource]", f'resource_name = "{material_name}"', "vertex_color_use_as_albedo = true", f"roughness = {roughness}"]

    if texture_path:
        lines += ['albedo_texture = ExtResource("1_texture")']

    if triplanar:
        lines += ["uv1_scale = Vector3(0.8, 0.8, 0.8)", "uv1_triplanar = true", "uv1_world_triplanar = false"]

    if material_name == "M_GrassPatch":
        lines += ["cull_mode = 2"]

    (trees.PROJECT_DIR / "art" / "materials" / f"{file_name}.tres").write_text("\n".join(lines) + "\n", encoding="utf-8")

    return f"res://art/materials/{file_name}.tres"


BUILDERS = {
    **{name: build_spire_model for name in SPIRE_VARIANTS},
    **{name: build_fruit_tree_model for name in FRUIT_TREES},
    "berry_bush": build_berry_bush_model,
    "grass_patch": build_grass_patch_model,
}


def build_model(name: str) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    result = BUILDERS[name](name)
    output_path = OUTPUT_DIR / f"{name}.gltf"
    stats = trees.measure(result["objects"]) if any(scene_object.name == "LeafMass" for scene_object in result["objects"]) else {}
    height = max(vertex.co.z for scene_object in result["objects"] for vertex in scene_object.data.vertices)
    triangles = sum(len(polygon.vertices) - 2 for scene_object in result["objects"] for polygon in scene_object.data.polygons)

    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(output_path), export_format="GLTF_SEPARATE", export_texture_dir="textures", export_yup=True, export_vertex_color="ACTIVE", export_apply=False)
    trees.patch_gltf_materials(output_path, ("M_OldLeafCard",))
    trees.write_godot_material = write_godot_material
    trees.link_godot_materials(output_path)
    sidecar = {"height": round(height, 3), "tris": triangles, "fruit_anchors": result["fruit"], **{key: round(value, 3) for key, value in stats.items()}}
    output_path.with_suffix(".json").write_text(json.dumps(sidecar, indent=1), encoding="utf-8")
    print(f"BUILT {name}: height={height:.2f} tris={triangles} fruit={len(result['fruit'])} -> {output_path}")


if __name__ == "__main__":
    script_arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

    for requested_model in script_arguments or list(BUILDERS):
        build_model(requested_model)
