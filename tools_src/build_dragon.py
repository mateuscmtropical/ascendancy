"""The golden dragon: `art/vfx/dragon/dragon.glb`, solid and painted (a legendary creature to be), and the two
`dragon_light_*.png` that turn the same model into the energy dragon of the spell (audit item P26). In Blender 5.2:

    blender -b --factory-startup --python-exit-code 1 -P tools_src/build_dragon.py

The head is our own Tripo model (`tools/vendor/creatures_tripo/dragon_head.glb`, raw export, out of git; see
CREDITS.md): display base, neck and a stray knob are cut away, the jaw is closed and the rest is repainted. Body,
tail, legs and whiskers are modelled here; `dragon_skin.py` paints their scales.

Straight model for `dragon_path.gdshaderinc`, in metres: snout at 0, body towards -Z in the engine (+Y here), spine
up. The pieces are separate meshes because the game repeats the trunk and bends everything along the path. Every
vertex carries in UV2.x how far from the start of its piece it bends; rigid parts (head, legs) carry their root's.
Vertex colour red 0 = jaw, which opens around HINGE.
"""

import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

import creature_pipeline as pipeline  # noqa: E402
import dragon_face as face  # noqa: E402
import dragon_light as energy  # noqa: E402
import dragon_skin as skin  # noqa: E402

OUTPUT = pipeline.ROOT / "art/vfx/dragon/dragon.glb"
RADIUS = 2.8
TRUNK_METRES = 12.0
TAIL_METRES = 24.0
RING_METRES = 0.75
SIDES = 32
FACE_AHEAD = 2.0  # metres the longer muzzle needs in front of where the round one ended
HEAD_ANCHOR = 9.0 + FACE_AHEAD  # the head is rigid and hangs from this point of the path, where the first trunk starts

# Raw head units: the snout looks at -Y, the neck used to go down.
RAW_RADIUS = 0.135
RAW_SNOUT = -0.445
RAW_AXIS = 0.62
SCALE = RADIUS / RAW_RADIUS
RAW_HINGE = (-0.15, 0.60)
JAW_CLOSE = math.radians(27.0)
HEAD_TRIANGLES = 16000
HEAD_VOXEL = 0.0035
HEAD_IMAGE = 2048
CUTTERS = (
    # (half width, outline in (y, z)): neck, everything under it, the knob behind the nape
    (0.135, [(-0.155, -0.1), (0.5, -0.1), (0.5, 0.575), (0.15, 0.575), (-0.10, 0.50), (-0.155, 0.505)]),
    (0.4, [(-0.5, -0.1), (0.5, -0.1), (0.5, 0.36), (-0.5, 0.36)]),
    (0.4, [(-0.2, -0.1), (0.5, -0.1), (0.5, 0.44), (-0.2, 0.44)]),
    (0.075, [(0.168, 0.44), (0.5, 0.44), (0.5, 0.80), (0.168, 0.80)]),
)

# sRGB, like dragon_skin.
MOUTH = np.array([0.5, 0.07, 0.05])
TONGUE = np.array([0.8, 0.2, 0.14])
TOOTH = np.array([0.98, 0.94, 0.8])

smoothstep, mix = skin.smoothstep, skin.mix


def new_object(name: str, vertices: list, faces: list):
    mesh = bpy.data.meshes.new(name)
    made = bpy.data.objects.new(name, mesh)

    mesh.from_pydata(vertices, [], faces)
    bpy.context.scene.collection.objects.link(made)

    return made


def recalculate(target) -> None:
    edit = bmesh.new()
    edit.from_mesh(target.data)
    bmesh.ops.recalc_face_normals(edit, faces=edit.faces)
    edit.to_mesh(target.data)
    edit.free()


# ---------------------------------------------------------------- head

def cutter(half_width: float, outline: list):
    count = len(outline)
    vertices = [(-half_width, y, z) for y, z in outline] + [(half_width, y, z) for y, z in outline]
    walls = [(index + count, (index + 1) % count + count, (index + 1) % count, index) for index in range(count)]
    made = new_object("Cutter", vertices, [tuple(range(count)), tuple(range(2 * count - 1, count - 1, -1))] + walls)

    recalculate(made)

    return made


def cut_head(source) -> None:
    edit = bmesh.new()
    edit.from_mesh(source.data)
    bmesh.ops.remove_doubles(edit, verts=edit.verts, dist=1e-6)
    edit.to_mesh(source.data)
    edit.free()

    for half_width, outline in CUTTERS:
        tool = cutter(half_width, outline)
        cut = source.modifiers.new("Cut", "BOOLEAN")
        cut.object = tool
        cut.operation = "DIFFERENCE"
        cut.solver = "EXACT"
        pipeline.apply_modifier(source, cut)
        bpy.data.objects.remove(tool)
        bpy.context.view_layer.update()

    pipeline.say("HEAD", {"triangles": len(source.data.polygons), "crumbs": pipeline.drop_small_islands(source, 0.05)})


def below_hinge(positions: np.ndarray) -> np.ndarray:
    """Degrees under the horizon, seen from the hinge towards the snout."""
    return np.degrees(np.arctan2(RAW_HINGE[1] - positions[:, 2], RAW_HINGE[0] - positions[:, 1]))


def jaw_weights(positions: np.ndarray) -> np.ndarray:
    """1 on the lower jaw and the beard, 0 on the skull; the cheeks stretch in between."""
    ahead = smoothstep(0.0, 0.07, RAW_HINGE[0] + 0.01 - positions[:, 1])

    return smoothstep(13.5, 18.0, below_hinge(positions)) * ahead


def within(value: np.ndarray, low, high, soft: float = 0.002) -> np.ndarray:
    return np.clip((value - low) / soft + 0.5, 0.0, 1.0) * np.clip((high - value) / soft + 0.5, 0.0, 1.0)


def mouth_masks(x: np.ndarray, y: np.ndarray, z: np.ndarray, normals: np.ndarray) -> tuple:
    """Inside, tongue and teeth, read off the raw head with a ruler (side view: y along, z up)."""
    lip = np.interp(y, (-0.36, -0.30, -0.25, -0.21), (0.602, 0.617, 0.638, 0.63))
    lower_gum = np.interp(y, (-0.335, -0.30, -0.27, -0.22), (0.495, 0.528, 0.549, 0.571))
    tongue_low = np.interp(y, (-0.315, -0.20, -0.165), (0.505, 0.555, 0.58))
    palate = within(x, -1, 0.076) * within(y, -0.372, -0.165) * within(z, 0.605, 0.655) * (normals[:, 2] < -0.3)
    floor = within(x, -1, 0.064) * within(y, -0.348, -0.30) * within(z, 0.47, 0.515)
    tongue = within(x, -1, 0.068) * within(y, -0.32, -0.16) * within(z, tongue_low, tongue_low + 0.05)
    teeth = (
        within(x, 0.05, 0.096) * within(y, -0.40, -0.355) * within(z, 0.53, 0.601),  # upper fangs
        within(x, -1, 0.066) * within(y, -0.4075, -0.37) * within(z, 0.585, 0.6305),  # upper front
        within(x, 0.05, 0.092) * within(y, -0.36, -0.215) * within(z, 0.582, lip),  # upper sides
        within(x, 0.0405, 0.07) * within(y, -0.372, -0.34) * within(z, 0.48, 0.54),  # lower fangs
        within(x, -1, 0.0425) * within(y, -0.376, -0.335) * within(z, 0.481, 0.52),  # lower front
        within(x, 0.062, 0.1) * within(y, -0.34, -0.212) * within(z, lower_gum, lower_gum + 0.03),  # lower sides
    )

    return np.maximum(palate, floor), tongue, np.maximum.reduce(teeth)


def carve_head(source) -> tuple:
    """Plates and snarl folds on the raw skin (they end up in the normal image). Returns the sRGB and
    the light (dragon_light) of every vertex."""
    mesh = source.data
    positions = pipeline.positions_of(mesh)
    normals = np.empty(len(positions) * 3)
    mesh.vertices.foreach_get("normal", normals)
    normals = normals.reshape(-1, 3)
    x, y, z = np.abs(positions[:, 0]), positions[:, 1], positions[:, 2]
    ones = np.ones((len(positions), 3))
    from_axis = np.hypot(x, z - RAW_AXIS)
    mane = smoothstep(-0.08, 0.02, y)
    crown = smoothstep(0.80, 0.83, z) * (1.0 - smoothstep(0.085, 0.1, x)) * smoothstep(-0.17, -0.15, y)
    horn = smoothstep(0.815, 0.835, z) * smoothstep(0.1, 0.11, x)
    beard = smoothstep(0.49, 0.46, z)
    mouth = mouth_masks(x, y, z, normals)
    eye = np.linalg.norm(np.column_stack((x, y, z)) - face.EYE_CENTRE, axis=1)
    bare = (1.0 - np.maximum.reduce((mane, crown, horn, beard, *mouth))) * smoothstep(face.EYE_RADIUS, face.EYE_RADIUS + 0.006, eye)
    height, crease = face.plates(positions, bare > 0.02)
    fold = face.wrinkles(x, y, z)
    colour = face.skin_paint(x, y, z, crease * bare, fold)
    colour = mix(colour, face.mane_paint(from_axis, y), np.maximum.reduce((mane, crown, beard)))
    colour = mix(colour, face.horn_paint(z), horn)

    for value, mask in zip((MOUTH, TONGUE, TOOTH), mouth):
        colour = mix(colour, value * ones, mask)

    colour = face.paint_eyes(colour, x, y, z)
    glow = energy.head(x, y, z, crease * bare, fold, np.maximum.reduce((mane, crown, beard)), horn, mouth)
    carved = positions + normals * ((height * face.PLATE_HEIGHT + fold * 0.004) * bare)[:, None]
    mesh.vertices.foreach_set("co", carved.ravel())
    mesh.update()

    return colour, glow


def paint_vertices(mesh, name: str, values: np.ndarray) -> None:
    mesh.color_attributes.new(name, "FLOAT_COLOR", "POINT").data.foreach_set("color", np.column_stack((values, np.ones(len(values)))).ravel())


def linear_of(colour: np.ndarray) -> np.ndarray:
    return np.where(colour <= 0.04045, colour / 12.92, ((colour + 0.055) / 1.055) ** 2.4)


def bake(source, game, kind: str, samples: int) -> np.ndarray:
    """One bake of the raw head onto the game head, as an array (rows from v = 0 up)."""
    scene = bpy.context.scene
    material = game.data.materials[0]
    image = bpy.data.images.new(f"Bake_{kind}", HEAD_IMAGE, HEAD_IMAGE, alpha=False, float_buffer=True)
    texture = material.node_tree.nodes.new("ShaderNodeTexImage")

    image.colorspace_settings.name = "Non-Color"
    texture.image = image
    material.node_tree.nodes.active = texture
    scene.cycles.samples = samples
    bpy.ops.object.bake(type=kind)

    return np.array(image.pixels[:], dtype=np.float32).reshape(HEAD_IMAGE, HEAD_IMAGE, 4)[..., :3]


def bake_head(source, game) -> tuple:
    scene = bpy.context.scene
    paint = bpy.data.materials.new("Raw")
    paint.use_nodes = True
    nodes = paint.node_tree.nodes
    nodes.clear()
    attribute, emission, output = (nodes.new(kind) for kind in ("ShaderNodeVertexColor", "ShaderNodeEmission", "ShaderNodeOutputMaterial"))
    attribute.layer_name = "Paint"
    paint.node_tree.links.new(attribute.outputs["Color"], emission.inputs["Color"])
    paint.node_tree.links.new(emission.outputs["Emission"], output.inputs["Surface"])
    source.data.materials.clear()
    source.data.materials.append(paint)
    target = bpy.data.materials.new("Bake")
    target.use_nodes = True
    game.data.materials.clear()
    game.data.materials.append(target)
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.render.bake.use_selected_to_active = True
    scene.render.bake.cage_extrusion = 0.012
    scene.render.bake.max_ray_distance = 0.03
    scene.render.bake.margin = 16
    scene.render.bake.margin_type = "EXTEND"
    pipeline.activate(game)
    source.select_set(True)
    colour = bake(source, game, "EMIT", 4)
    attribute.layer_name = "Light"
    glow = bake(source, game, "EMIT", 4)
    normal = bake(source, game, "NORMAL", 4)
    shade = bake(source, game, "AO", 48)

    return colour, glow, normal, shade


def head_image(colour: np.ndarray, shade: np.ndarray) -> np.ndarray:
    """Vertex paint darkened towards warm shadow where the light does not reach, like the scales of the body."""
    painted = np.where(colour <= 0.0031308, colour * 12.92, 1.055 * np.maximum(colour, 0.0) ** (1.0 / 2.4) - 0.055)
    open_share = smoothstep(0.15, 0.85, shade.mean(axis=2))
    edge = smoothstep(0.9, 1.0, shade.mean(axis=2))
    lit = mix(painted * skin.SHADOW / skin.GOLD * 1.1, painted, open_share)

    return np.clip(mix(lit, painted * 1.08, edge * 0.5), 0.0, 1.0)


def close_jaw(target, weights: np.ndarray = None) -> None:
    """`weights`: how much of the jaw's turn each vertex follows; left out, it is read from where it sits."""
    positions = pipeline.positions_of(target.data)
    weights = jaw_weights(positions) if weights is None else weights
    angle = -JAW_CLOSE * weights
    ahead, up = positions[:, 1] - RAW_HINGE[0], positions[:, 2] - RAW_HINGE[1]
    turned = positions.copy()
    # Looking at -Y, closing lifts what lies ahead of the hinge.
    turned[:, 1] = RAW_HINGE[0] + ahead * np.cos(angle) - up * np.sin(angle)
    turned[:, 2] = RAW_HINGE[1] + ahead * np.sin(angle) + up * np.cos(angle)
    target.data.vertices.foreach_set("co", face.warp(turned).ravel())
    set_jaw(target, 1.0 - weights)


def set_flame(target, weights: np.ndarray) -> None:
    """How much each vertex flickers when the dragon is energy (tips of the crest, mane and whiskers)."""
    target.data.attributes.new("Flame", "FLOAT", "POINT").data.foreach_set("value", weights)


def set_jaw(target, red: np.ndarray) -> None:
    """Vertex colour: red 0 = jaw, green 0 = flickers."""
    colours = np.ones((len(target.data.vertices), 4))
    colours[:, 0] = red
    attribute = target.data.color_attributes.new("Jaw", "FLOAT_COLOR", "POINT")
    attribute.data.foreach_set("color", colours.ravel())
    weight = target.data.attributes.get("Flame")

    if weight is not None:
        values = np.empty(len(target.data.vertices))
        weight.data.foreach_get("value", values)
        colours[:, 1] = 1.0 - values
        attribute.data.foreach_set("color", colours.ravel())

    target.data.color_attributes.render_color_index = target.data.color_attributes.active_color_index = 0


def to_metres(target) -> None:
    target.data.transform(Matrix.Scale(SCALE, 4) @ Matrix.Translation((0.0, FACE_AHEAD / SCALE - RAW_SNOUT, -RAW_AXIS)))


def build_head() -> tuple:
    source = pipeline.load_raw({"species": "dragon_head"})
    cut_head(source)
    game = pipeline.build_game_mesh(source, {"species": "head", "voxel_size": HEAD_VOXEL, "smooth_iterations": 1, "triangles": HEAD_TRIANGLES})
    colour, glow = carve_head(source)
    paint_vertices(source.data, "Paint", linear_of(colour))
    paint_vertices(source.data, "Light", glow)
    game.name = game.data.name = "Head"

    while game.data.color_attributes:
        game.data.color_attributes.remove(game.data.color_attributes[0])

    pipeline.unwrap(game, {})
    colour, glow, normal, shade = bake_head(source, game)
    game.data.vertices.foreach_set("co", face.sharper_fangs(pipeline.positions_of(game.data)).ravel())
    raw = pipeline.positions_of(game.data)
    lock = smoothstep(0.2, 0.32, np.hypot(raw[:, 0], raw[:, 2] - RAW_AXIS)) * smoothstep(-0.08, 0.02, raw[:, 1]) * (np.abs(raw[:, 0]) > 0.14)
    set_flame(game, lock)
    close_jaw(game)
    to_metres(game)
    bpy.data.objects.remove(source)
    bpy.context.view_layer.update()

    return game, head_image(colour, shade), energy.head_image(glow, shade), normal


# ---------------------------------------------------------------- body

def tube(name: str, metres: float, radius_at, rows_at):
    """A straight piece of body along +Y. `radius_at(share)`: girth; `rows_at(share)`: image v."""
    rings = round(metres / RING_METRES) + 1
    shares = np.repeat(np.arange(rings) / (rings - 1), SIDES + 1)
    turns = np.tile(np.arange(SIDES + 1) / SIDES, rings)
    radius = np.array([radius_at(share) for share in shares]) * RADIUS
    flat = 1.0 - 0.12 * smoothstep(0.55, 1.0, -np.cos(turns * 2 * np.pi))  # the belly is flatter
    places = np.column_stack((np.sin(turns * 2 * np.pi) * radius, shares * metres, np.cos(turns * 2 * np.pi) * radius * flat))
    corners = [index for index in range((rings - 1) * (SIDES + 1)) if index % (SIDES + 1) < SIDES]
    faces = [(index, index + SIDES + 1, index + SIDES + 2, index + 1) for index in corners]
    made = new_object(name, places.tolist(), faces)
    around = (1.0 - np.abs(1.0 - 2.0 * turns)) * skin.BODY_SHARE

    set_uv(made, np.column_stack((around, [rows_at(share) for share in shares])))

    return made


def set_uv(target, per_vertex: np.ndarray, layer: str = "UVMap") -> None:
    corners = np.empty(len(target.data.loops), dtype=np.int64)
    uv = target.data.uv_layers.get(layer) or target.data.uv_layers.new(name=layer)

    target.data.loops.foreach_get("vertex_index", corners)
    uv.data.foreach_set("uv", per_vertex[corners].ravel())


def set_bend(target, bend: np.ndarray) -> None:
    set_uv(target, np.column_stack((bend, np.zeros(len(bend)))), "Bend")


def flame(root: Vector, along: Vector, up: Vector, length: float, width: float, curl: float, name: str = "Flame"):
    """A flat curved lock (crest, tail tuft, elbow): `up` is where it grows, `along` where the tip blows to."""
    steps = 6
    side = along.cross(up).normalized()
    shares = np.arange(steps + 1) / steps
    vertices, uv = [], []

    for share in shares:
        middle = root + up * length * (share - 0.35 * share * share) + along * length * curl * share * share
        half = width * (1.0 - share) ** 0.8 * (0.75 + 0.6 * share)
        thick = width * 0.22 * (1.0 - share)
        vertices += [middle - along * half, middle + side * thick, middle + along * half, middle - side * thick]
        uv += [(0.02, share), (0.5, share), (0.98, share), (0.5, share)]

    faces = [(4 * step + k, 4 * step + (k + 1) % 4, 4 * step + 4 + (k + 1) % 4, 4 * step + 4 + k) for step in range(steps) for k in range(4)]
    made = new_object(name, [tuple(vertex) for vertex in vertices], faces)
    recalculate(made)
    uv = np.array(uv)
    uv[:, 0] = skin.BODY_SHARE + uv[:, 0] * (1.0 - skin.BODY_SHARE)
    uv[:, 1] = 0.02 + uv[:, 1] * 0.96
    set_uv(made, uv)
    set_flame(made, np.repeat(shares, 4) ** 1.5)

    return made


def crest(metres: float, radius_at, least: float = 0.0) -> list:
    """Locks along the spine, every 1.2 m, every other one shorter."""
    count = int(metres / 1.2)
    starts = [(index + 0.5) * metres / count for index in range(count)]

    return [
        flame(
            Vector((0, start, RADIUS * radius_at(start / metres) * 0.94)), Vector((0, 1, 0)), Vector((0, 0, 1)),
            max(radius_at(start / metres), least) * (2.3 if index % 2 else 1.7), 0.75 * max(radius_at(start / metres), least), 0.85,
        )
        for index, start in enumerate(starts)
    ]


def join(name: str, parts: list):
    pipeline.activate(parts[0])

    for part in parts:
        part.select_set(True)

    if len(parts) > 1:
        bpy.ops.object.join()

    parts[0].name = parts[0].data.name = name
    parts[0].data.polygons.foreach_set("use_smooth", [True] * len(parts[0].data.polygons))

    return parts[0]


def bend_everywhere(target) -> None:
    set_bend(target, pipeline.positions_of(target.data)[:, 1])


def tail_radius(share: float) -> float:
    return max((1.0 - share) ** 0.75, 0.05)


def tail_rows() -> np.ndarray:
    """The scales shrink with the girth: image rows pass faster towards the tip."""
    shares = np.linspace(0.0, 1.0, 200)
    speed = np.array([1.0 / max(tail_radius(share), 0.25) for share in shares])

    return np.concatenate(([0.0], np.cumsum((speed[1:] + speed[:-1]) / 2.0))) / 199.0 * TAIL_METRES / TRUNK_METRES


def build_body() -> list:
    rows = tail_rows()
    trunk = join("Trunk", [tube("Trunk", TRUNK_METRES, lambda share: 1.0, lambda share: share), *crest(TRUNK_METRES, lambda share: 1.0)])
    tuft = [
        flame(
            Vector((0, TAIL_METRES * (0.86 + 0.02 * (index % 4)), 0)), Vector((0, 1, 0)),
            Vector((math.sin(index * 2.4) * 0.6, 0.55, math.cos(index * 2.4))).normalized(), 3.4 + 1.4 * (index % 3), 0.8, 1.1,
        )
        for index in range(14)
    ]
    tail = join("Tail", [
        tube("Tail", TAIL_METRES, tail_radius, lambda share: float(np.interp(share, np.linspace(0, 1, 200), rows))),
        *crest(TAIL_METRES * 0.85, lambda share: tail_radius(share * 0.85), 0.5), *tuft,
    ])

    bend_everywhere(trunk)
    bend_everywhere(tail)

    return [trunk, tail]


# ---------------------------------------------------------------- legs and whiskers

def rope(points: list, radii: list, sides: int, uv_of, steps: int = 5, name: str = "Rope"):
    """A smooth tube through `points` (Catmull-Rom), as thick as `radii`."""
    spots, girths = [], []

    for index in range(len(points) - 1):
        before, start, end, after = (Vector(points[max(0, min(len(points) - 1, index + shift))]) for shift in (-1, 0, 1, 2))
        last = index == len(points) - 2

        for step in range(steps + int(last)):
            t = step / steps
            spots.append(0.5 * (2 * start + (end - before) * t + (2 * before - 5 * start + 4 * end - after) * t**2 + (3 * start - before - 3 * end + after) * t**3))
            girths.append(radii[index] + (radii[index + 1] - radii[index]) * t)

    vertices, uv = [], []
    guide = Vector((1, 0, 0.001))

    for index, spot in enumerate(spots):
        ahead = (spots[min(index + 1, len(spots) - 1)] - spots[max(index - 1, 0)]).normalized()
        side = (guide - ahead * guide.dot(ahead)).normalized()
        guide = side
        other = ahead.cross(side)
        turns = [2 * math.pi * k / sides for k in range(sides + 1)]
        vertices += [tuple(spot + (side * math.cos(turn) + other * math.sin(turn)) * girths[index]) for turn in turns]
        uv += [uv_of(index / (len(spots) - 1), k / sides) for k in range(sides + 1)]

    ring = sides + 1
    faces = [(i, i + 1, i + ring + 1, i + ring) for i in range((len(spots) - 1) * ring) if i % ring < sides]
    made = new_object(name, vertices, faces)
    recalculate(made)
    set_uv(made, np.array(uv))

    return made


def scale_uv(rows: float):
    return lambda share, turn: ((1.0 - abs(1.0 - 2.0 * turn)) * 0.66 * skin.BODY_SHARE, share * rows)


def claw_uv(share: float, turn: float) -> tuple:
    return (skin.BODY_SHARE + (0.1 + 0.8 * abs(1 - 2 * turn)) * (1 - skin.BODY_SHARE), 0.55 + 0.4 * share)


def leg(side: float, sweep: float) -> list:
    """One short dragon arm: thigh, forearm, four toes spread with hooked claws. `sweep`: knee ahead (-) or behind."""
    hip = Vector((side * 1.9, 0.0, -0.9))
    knee = hip + Vector((side * 2.4, sweep * 1.9, -1.4))
    wrist = knee + Vector((side * 0.5, -sweep * 2.3, -2.3))
    parts = [rope([hip, hip.lerp(knee, 0.5) + Vector((0, 0, 0.25)), knee, knee.lerp(wrist, 0.5), wrist], [1.45, 1.25, 0.85, 0.72, 0.6], 12, scale_uv(0.55))]

    for index, spread in enumerate((-0.75, -0.25, 0.25, 0.75, 3.0)):
        ahead = Vector((math.sin(spread) * 1.0, -math.cos(spread), 0.0))
        knuckle = wrist + ahead * 0.95 + Vector((0, 0, -0.05))
        tip = wrist + ahead * 1.75 + Vector((0, 0, -0.75))
        point = wrist + ahead * 2.15 + Vector((0, 0, -1.95))
        parts.append(rope([wrist, knuckle, tip], [0.42, 0.42, 0.3], 8, scale_uv(0.3), 4))
        parts.append(rope([tip - ahead * 0.1, tip + ahead * 0.5 + Vector((0, 0, -0.35)), point], [0.3, 0.2, 0.01], 8, claw_uv, 4))

    for index in range(3):
        parts.append(flame(knee + Vector((side * 0.2 * index, 0.3, 0.2)), Vector((side * 0.3, 1, 0)).normalized(), Vector((side * 0.4, 0.3, 0.8)).normalized(), 1.9 + 0.5 * index, 0.5, 0.9))

    return parts


def build_legs(name: str, sweep: float):
    """Both legs of one pair, hung from where the piece starts (rigid: one bend for all)."""
    made = join(name, leg(1.0, sweep) + leg(-1.0, sweep))
    set_bend(made, np.zeros(len(made.data.vertices)))

    return made


def whisker(side: float):
    points = [(side * 1.55, 2.2, 0.6), (side * 2.9, 1.5, 1.0), (side * 4.5, 3.2, 0.3), (side * 5.3, 6.4, 1.2), (side * 6.6, 9.8, 0.1), (side * 6.5, 13.5, 1.3)]

    return rope(points, [0.26, 0.22, 0.17, 0.13, 0.08, 0.02], 7, claw_uv, 7, "Whisker")


def tooth_uv(share: float, turn: float) -> tuple:
    """Plain ivory: the bright part of one belly plate."""
    return (0.70 * skin.BODY_SHARE + 0.12 * abs(1.0 - 2.0 * turn), (0.45 + 0.4 * share) / skin.PLATE_ROWS)


def spike(base: tuple, tip: tuple, radius: float, side: float):
    """A curved cone in raw head units: thick at the root, hooked towards the tip."""
    start, end = (Vector((spot[0] * side, spot[1], spot[2])) for spot in (base, tip))
    root = start - (end - start) * 0.25
    middle = start.lerp(end, 0.5) + Vector((0.0, (end - start).length * 0.10, 0.0))

    return rope([root, start, middle, end], [radius * 1.1, radius, radius * 0.66, radius * 0.04], 8, tooth_uv if radius < face.TOOTH_RADIUS else claw_uv, 3, "Spike")


def build_spikes():
    """Teeth, brow horns and cheek spikes: rigid with the head, the lower ones turn with the jaw."""
    skull = [spike(*one, side) for one in face.SKULL_SPIKES for side in (1.0, -1.0)] + [spike(*one, 1.0) for one in face.RIDGE_SPIKES]
    jaw = [spike(*one, side) for one in face.JAW_SPIKES for side in (1.0, -1.0)]
    parts = []

    for name, group, weight in (("Spikes", skull, 0.0), ("JawSpikes", jaw, 1.0)):
        part = join(name, group)
        close_jaw(part, np.full(len(part.data.vertices), weight))
        to_metres(part)
        parts.append(part)

    return join("Spikes", parts)


def build_aura():
    """Two ribbons winding round one trunk, half a turn each, so the next trunk carries them on (energy dragon only)."""
    steps = 32
    vertices, faces, uv = [], [], []

    for strand in (0, 1):
        for step in range(steps + 1):
            share = step / steps
            turn = math.pi * (share + strand)
            away = RADIUS * (1.75 + 0.35 * math.sin(2 * math.pi * share))
            middle = Vector((math.sin(turn) * away, share * TRUNK_METRES, math.cos(turn) * away))
            vertices += [tuple(middle + Vector((0, half, 0))) for half in (-0.9, 0.9)]
            uv += [(0.0, strand), (1.0, strand)]

        start = strand * 2 * (steps + 1)
        faces += [(start + 2 * k, start + 2 * k + 1, start + 2 * k + 3, start + 2 * k + 2) for k in range(steps)]

    made = new_object("Aura", vertices, faces)
    set_uv(made, np.array(uv, dtype=float))
    bend_everywhere(made)

    return made


# ---------------------------------------------------------------- materials, export

def image_of(name: str, pixels: np.ndarray, is_data: bool):
    size = pixels.shape[0]
    image = bpy.data.images.new(name, size, size, alpha=False)
    image.colorspace_settings.name = "Non-Color" if is_data else "sRGB"
    image.pixels.foreach_set(np.dstack((pixels, np.ones((size, size)))).astype(np.float32).ravel())
    image.pack()

    return image


def material_of(name: str, colour: np.ndarray, normal: np.ndarray):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    shader = next(node for node in nodes if node.type == "BSDF_PRINCIPLED")
    paint, relief, bump = nodes.new("ShaderNodeTexImage"), nodes.new("ShaderNodeTexImage"), nodes.new("ShaderNodeNormalMap")
    paint.image = image_of(f"{name}_colour", colour, False)
    relief.image = image_of(f"{name}_normal", normal, True)
    shader.inputs["Roughness"].default_value = 0.45
    links.new(paint.outputs["Color"], shader.inputs["Base Color"])
    links.new(relief.outputs["Color"], bump.inputs["Color"])
    links.new(bump.outputs["Normal"], shader.inputs["Normal"])

    return material


def wear(target, material) -> None:
    target.data.materials.clear()
    target.data.materials.append(material)


def finish(target, bend: float = None) -> None:
    if bend is not None:
        set_bend(target, np.full(len(target.data.vertices), bend))

    if not target.data.color_attributes:
        set_jaw(target, np.ones(len(target.data.vertices)))


def build() -> None:
    head, head_colour, head_light, head_normal = build_head()
    body = build_body()
    legs = [build_legs("LegsFront", 1.0), build_legs("LegsBack", -1.0)]
    spikes = build_spikes()
    aura = build_aura()
    whiskers = join("Whiskers", [whisker(1.0), whisker(-1.0)])
    body_material = material_of("M_DragonBody", *skin.paint_body(math.pi * RADIUS, TRUNK_METRES))

    wear(head, material_of("M_DragonHead", head_colour, head_normal))
    finish(head, HEAD_ANCHOR)
    finish(whiskers, HEAD_ANCHOR)
    finish(spikes, HEAD_ANCHOR)

    for piece in (*body, *legs, aura):
        finish(piece)

    for piece in (*body, *legs, whiskers, spikes, aura):
        wear(piece, body_material)

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)

    for name, pixels in (("head", head_light), ("body", energy.body())):
        image = image_of(f"dragon_light_{name}", pixels, True)
        image.filepath_raw = str(OUTPUT.parent / f"{image.name}.png")
        image.file_format = "PNG"
        image.save()

    pipeline.say("DRAGON", {piece.name: sum(len(face.vertices) - 2 for face in piece.data.polygons) for piece in (head, whiskers, spikes, *body, *legs)})
    bpy.ops.wm.save_as_mainfile(filepath=str(pipeline.CACHE.parent / "dragon.blend"))
    bpy.ops.export_scene.gltf(
        filepath=str(OUTPUT), export_format="GLB", export_yup=True, export_tangents=True, export_vertex_color="ACTIVE",
        export_all_vertex_colors=False, export_animations=False, export_image_format="AUTO",
    )


if __name__ == "__main__":
    build()
