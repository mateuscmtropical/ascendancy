"""Shared pipeline of the floor-1 creatures (boar, wolf, slime, goblin): raw Tripo model -> game GLB.

Each `tools_src/build_<species>.py` holds only that creature's numbers (where to cut the display base, real size,
joints, clips) and calls `build(config)`. Run in Blender 5.2 in the background:

    blender -b --factory-startup --python-exit-code 1 -P tools_src/build_boar.py

Source: `tools/vendor/creatures_tripo/<species>.glb` (raw Tripo export, out of git; see CREDITS.md).
Output: `art/creatures/<species>/<species>.glb` (faces +Z in the engine, origin on the ground between the feet,
metres, one material, 1K albedo + normal, armature with one action per clip) and review sheets in
`tools_src/_out/` (ignored by git).

Stage A (mesh + bake, slow) is cached in `tools/vendor/creatures_tripo/cache/` and redone only when its numbers
change. Stage B (rig, skin, clips, export, checks) runs every time.

In Blender the creature faces -Y with +X as its left side, which the glTF exporter turns into +Z forward.
"""

import hashlib
import json
import math
import struct
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Quaternion, Vector

ROOT = Path(__file__).resolve().parent.parent
SOURCES = ROOT / "tools/vendor/creatures_tripo"
CACHE = SOURCES / "cache"
REVIEW = ROOT / "tools_src/_out"
SKILLS = ROOT / ".claude/skills"
FPS = 30
TEXTURE_SIZE = 1024
BAKE_SIZE = 2048
LOOPING = ("Idle", "Walk", "Run")
FENCE_BAND = 0.08
STANCE_BAND = 0.012  # a foot this close to its lowest point of the cycle is on the ground
GAIT_TOLERANCE = 0.12
BRIDGE_SHARE = 0.3  # a vertex belongs to a leg from this much of its weight on
SHEET_MARGIN = 1.08  # room left around a clip that outgrows the usual review tile
UNDER_TOP = {}  # leg ("front.L") -> metres along Y from where the foot rests to right under its hip or shoulder
VIEW_AXES = {
    # name: (direction the camera looks from, horizontal axis on screen, vertical axis on screen)
    "front": (Vector((0, -1, 0)), Vector((1, 0, 0)), Vector((0, 0, 1))),
    "back": (Vector((0, 1, 0)), Vector((-1, 0, 0)), Vector((0, 0, 1))),
    "left": (Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))),
    "right": (Vector((-1, 0, 0)), Vector((0, -1, 0)), Vector((0, 0, 1))),
    "top": (Vector((0, 0, 1)), Vector((1, 0, 0)), Vector((0, 1, 0))),
    "bottom": (Vector((0, 0, -1)), Vector((1, 0, 0)), Vector((0, -1, 0))),
    "quarter": (Vector((0.62, -0.7, 0.35)).normalized(), None, None),
}

for skill in ("blender-asset-qa", "blender-character-rigging", "blender-animation"):
    sys.path.insert(0, str(SKILLS / skill / "scripts"))


def say(tag: str, data) -> None:
    """One line per result, tag in capitals (the remote runner only shows such lines)."""
    print(f"{tag} {json.dumps(data, default=str)}", flush=True)


# ---------------------------------------------------------------- small helpers

def activate(target) -> None:
    for scene_object in bpy.context.view_layer.objects:
        scene_object.select_set(False)

    target.select_set(True)
    bpy.context.view_layer.objects.active = target


def positions_of(mesh) -> np.ndarray:
    positions = np.empty(len(mesh.vertices) * 3)

    mesh.vertices.foreach_get("co", positions)

    return positions.reshape(-1, 3)


def apply_modifier(target, modifier) -> None:
    activate(target)
    bpy.ops.object.modifier_apply(modifier=modifier.name)


def island_labels(mesh) -> np.ndarray:
    """Connected part of every vertex (smallest vertex index of the part)."""
    edges = np.empty(len(mesh.edges) * 2, dtype=np.int64)
    labels = np.arange(len(mesh.vertices))

    mesh.edges.foreach_get("vertices", edges)
    edges = edges.reshape(-1, 2)

    while True:
        lowest = np.minimum(labels[edges[:, 0]], labels[edges[:, 1]])
        spread = labels.copy()
        np.minimum.at(spread, edges[:, 0], lowest)
        np.minimum.at(spread, edges[:, 1], lowest)
        spread = spread[spread]

        if (spread == labels).all():
            return labels

        labels = spread


def drop_small_islands(target, least_share: float) -> int:
    """Removes loose crumbs (leftovers of the base, shards inside the body)."""
    mesh = target.data
    labels = island_labels(mesh)
    names, counts = np.unique(labels, return_counts=True)
    small = names[counts < least_share * len(labels)]
    doomed = np.isin(labels, small)

    if not doomed.any():
        return 0

    edit = bmesh.new()
    edit.from_mesh(mesh)
    edit.verts.ensure_lookup_table()
    bmesh.ops.delete(edit, geom=[edit.verts[index] for index in np.flatnonzero(doomed)], context="VERTS")
    edit.to_mesh(mesh)
    edit.free()

    return len(small)


# ---------------------------------------------------------------- stage A: game mesh and textures

def load_raw(config: dict):
    """The raw model as one object, turned by `yaw_degrees` so it faces -Y."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(SOURCES / f"{config.get('source', config['species'])}.glb"))
    meshes = [scene_object for scene_object in bpy.context.scene.objects if scene_object.type == "MESH"]
    source = meshes[0]

    activate(source)

    for mesh_object in meshes:
        mesh_object.select_set(True)

    if len(meshes) > 1:
        bpy.ops.object.join()

    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    source.rotation_euler.rotate(Euler((0, 0, math.radians(config.get("yaw_degrees", 0.0)))))
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    for scene_object in list(bpy.context.scene.objects):
        if scene_object != source:
            bpy.data.objects.remove(scene_object)

    source.name = "Source"

    return source


def first_look(config: dict) -> None:
    """A creature without numbers yet: the raw model from every side with a 0.1 ruler in its own units, to read
    where the display base ends (`cut_z`), where the height is measured (`height_mark_z`) and which way it faces."""
    source = load_raw(config)
    positions = positions_of(source.data)
    low, high = positions.min(axis=0), positions.max(axis=0)
    camera = review_camera()
    span = float((high - low).max()) * 1.05
    centre = Vector((low + high) / 2)

    bpy.context.scene.display.shading.light = "FLAT"
    say("RAW", {"min": [round(value, 3) for value in low], "max": [round(value, 3) for value in high], "triangles": len(source.data.polygons)})
    join_sheet([render_tile(camera, view, centre, span, 512, 0.1, []) for view in ("left", "front", "top", "back", "quarter", "right")], REVIEW / f"{config['species']}_raw.jpg", 3)


def import_source(config: dict):
    """The raw model with the base cut off, at real size, standing on the origin."""
    source = load_raw(config)

    if "move_islands" in config:
        move_islands(source, config)

    cut_base(source, config)

    if config.get("align_spine"):
        straighten(source)

    scale = config["height"] / (config["height_mark_z"] - config["cut_z"])
    mesh = source.data
    mesh.transform(Matrix.Scale(scale, 4) @ Matrix.Translation((0, 0, -config["cut_z"])))
    positions = positions_of(mesh)
    feet = positions[positions[:, 2] < 0.06 * config["height"]]
    centre = (feet.min(axis=0) + feet.max(axis=0)) / 2
    mesh.transform(Matrix.Translation((-centre[0], -centre[1], 0)))
    positions = positions_of(mesh)
    say("SOURCE", {"scale": round(scale, 4), "size": [round(float(value), 3) for value in positions.max(axis=0) - positions.min(axis=0)], "triangles": len(mesh.polygons)})

    return source


def straighten(source) -> None:
    """Turns a long body so its spine lies on the Y axis (the raw pose often stands a little askew)."""
    flat = positions_of(source.data)[:, :2]
    flat = flat - flat.mean(axis=0)
    _, axes = np.linalg.eigh(flat.T @ flat)
    long_axis = axes[:, 1] * np.sign(axes[1, 1])
    askew = math.atan2(long_axis[0], long_axis[1])

    source.data.transform(Matrix.Rotation(askew, 4, "Z"))
    say("STRAIGHTEN", {"degrees": round(math.degrees(askew), 1)})


def move_islands(source, config: dict) -> None:
    """Loose parts of the raw model (a tail floating behind the rump) pushed until they sink into the body, so
    the voxel skin joins them. `move_islands`: [{"box": (low corner, high corner), "by": (x, y, z)}] in raw
    units; a part moves when its middle is inside the box."""
    edit = bmesh.new()
    edit.from_mesh(source.data)
    bmesh.ops.remove_doubles(edit, verts=edit.verts, dist=1e-6)
    edit.to_mesh(source.data)
    edit.free()
    labels = island_labels(source.data)
    positions = positions_of(source.data)
    names, inverse, counts = np.unique(labels, return_inverse=True, return_counts=True)
    middles = np.stack([np.bincount(inverse, positions[:, axis]) / counts for axis in range(3)], axis=1)

    for move in config["move_islands"]:
        low, high = (np.array(corner) for corner in move["box"])
        chosen = ((middles >= low) & (middles <= high)).all(axis=1) & (counts >= move.get("least_vertices", 0))
        positions[chosen[inverse]] += np.array(move["by"])  # "by" far under the ground drops the part: the base cut takes it
        say("MOVED", {"islands": int(chosen.sum()), "vertices": int(counts[chosen].sum()), "by": move["by"]})

    source.data.vertices.foreach_set("co", positions.ravel())
    source.data.update()


def nearest_on_path(positions: np.ndarray, path: np.ndarray) -> tuple:
    """For every point, the nearest place on a polyline: (the place, how far along the line it is in corners:
    1.5 = halfway between the second and the third, and whether it lies beside the line and not past an end)."""
    best = np.full(len(positions), np.inf)
    place, along = np.zeros_like(positions), np.zeros(len(positions))
    beside = np.zeros(len(positions), dtype=bool)

    for index in range(len(path) - 1):
        start, span = path[index], path[index + 1] - path[index]
        raw = (positions - start) @ span / (span @ span)
        share = np.clip(raw, 0.0, 1.0)
        candidate = start + np.outer(share, span)
        apart = np.linalg.norm(positions - candidate, axis=1)
        closer = apart < best
        best[closer], place[closer], along[closer] = apart[closer], candidate[closer], index + share[closer]
        beside[closer] = ((raw > 0.0) | (index > 0))[closer] & ((raw < 1.0) | (index < len(path) - 2))[closer]

    return place, along, beside


def reshape_tube(source, part: dict) -> int:
    """Presses a shaggy mane into the body: along `path` (a line through the neck and back, metres) nothing
    stays further out than `across` to the sides or `up` above the line (one number per corner of the path).
    Skin more than `below` under the line (the legs) is left alone."""
    positions = positions_of(source.data)
    path = np.array(part["path"], dtype=float)
    place, along, beside = nearest_on_path(positions, path)
    corners = np.arange(len(path))
    across, up = np.interp(along, corners, part["across"]), np.interp(along, corners, part["up"])
    offset = positions - place
    over = np.hypot(offset[:, 0] / across, np.maximum(offset[:, 2], 0.0) / up)
    pressed = beside & (over > 1.0) & (offset[:, 2] > -part.get("below", 0.1))

    positions[pressed, 0] = place[pressed, 0] + offset[pressed, 0] / over[pressed]
    positions[pressed, 2] = place[pressed, 2] + np.where(offset[pressed, 2] > 0.0, offset[pressed, 2] / over[pressed], offset[pressed, 2])
    source.data.vertices.foreach_set("co", positions.ravel())

    return int(pressed.sum())


def reshape_stretch(source, part: dict) -> int:
    """Pulls a muzzle longer: everything in front of `from_y` goes `by` times as far forward (-Y) and narrows
    toward `centre` (x, z) by `taper` of its width over `reach` metres."""
    positions = positions_of(source.data)
    ahead = np.maximum(part["from_y"] - positions[:, 1], 0.0)
    narrow = 1.0 - part.get("taper", 0.0) * np.clip(ahead / part.get("reach", 0.1), 0.0, 1.0)

    positions[:, 1] = np.where(ahead > 0.0, part["from_y"] - ahead * part["by"], positions[:, 1])
    positions[:, 0] = part["centre"][0] + (positions[:, 0] - part["centre"][0]) * narrow
    positions[:, 2] = part["centre"][1] + (positions[:, 2] - part["centre"][1]) * narrow
    source.data.vertices.foreach_set("co", positions.ravel())

    return int((ahead > 0.0).sum())


def reshape_lathe(source, part: dict) -> int:
    """Adds a round part the raw model lacks (a pointed ear, a brush of a tail): rings of `radii` around `path`,
    pressed to `thin` of their width along the `thin_axis`, painted with the fur found at `colour_at`; `segments`
    corners per ring (10)."""
    path = [Vector(point) for point in part["path"]]
    thin_axis = Vector(part.get("thin_axis", (0, 1, 0))).normalized()
    edit = bmesh.new()
    edit.from_mesh(source.data)
    uv_layer = edit.loops.layers.uv.active
    nearest = min(edit.verts, key=lambda vertex: (vertex.co - Vector(part["colour_at"])).length_squared)
    fur = nearest.link_loops[0][uv_layer].uv.copy()
    rings = []
    corners = part.get("segments", 10)

    for index, (point, radius) in enumerate(zip(path, part["radii"])):
        along = (path[min(index + 1, len(path) - 1)] - path[max(index - 1, 0)]).normalized()
        side = along.cross(Vector((0, 0, 1)) if abs(along.z) < 0.9 else Vector((0, 1, 0))).normalized()
        other = along.cross(side)
        ring = []

        for segment in range(corners):
            angle = segment * 2.0 * math.pi / corners
            offset = (side * math.cos(angle) + other * math.sin(angle)) * max(radius, 1e-4)
            offset -= thin_axis * offset.dot(thin_axis) * (1.0 - part.get("thin", 1.0))
            ring.append(edit.verts.new(point + offset))

        rings.append(ring)

    faces = [edit.faces.new((lower[segment], lower[(segment + 1) % corners], upper[(segment + 1) % corners], upper[segment])) for lower, upper in zip(rings, rings[1:]) for segment in range(corners)]
    faces += [edit.faces.new(rings[0]), edit.faces.new(rings[-1])]

    for face in faces:
        for loop in face.loops:
            loop[uv_layer].uv = fur

    bmesh.ops.recalc_face_normals(edit, faces=faces)
    edit.to_mesh(source.data)
    edit.free()

    return len(faces)


def reshape_tuck(source, part: dict) -> int:
    """Folds the legs of the raw model away into the belly, so new ones can be added (`lathe`) standing square:
    everything under the belly line `floor` ([(y, z), ...]; the belly rounds up by `round` metres at `half_width`
    from the middle) is lifted onto it and pulled to `narrow` of its distance from the middle, which leaves it
    inside the body; with `widest`, nothing beside the belly stays further out than that. Also takes the crumbs
    of the display base."""
    positions = positions_of(source.data)
    along, height = zip(*part["floor"])
    side = np.minimum(np.abs(positions[:, 0]) / part.get("half_width", 0.2), 1.0)
    floor = np.interp(positions[:, 1], along, height) + part.get("round", 0.0) * side * side
    under = positions[:, 2] < floor

    positions[under, 2] = floor[under]
    positions[under, 0] *= part.get("narrow", 0.5)

    if "widest" in part:  # what still sticks out of the flanks (a pressed mane, the top of a thigh) is laid on them
        beside = (positions[:, 1] > along[0]) & (positions[:, 1] < along[-1])
        positions[beside, 0] = np.clip(positions[beside, 0], -part["widest"], part["widest"])
    source.data.vertices.foreach_set("co", positions.ravel())

    return int(under.sum())


def reshape(source, config: dict) -> None:
    """Changes to the raw model before its skin is rebuilt, in metres on the standing creature: `reshape` is a
    list of {"kind": "tube" | "stretch" | "lathe" | "tuck", ...} done in order."""
    kinds = {"tube": reshape_tube, "stretch": reshape_stretch, "lathe": reshape_lathe, "tuck": reshape_tuck}

    for part in config.get("reshape", ()):
        say("RESHAPE", {"kind": part["kind"], "changed": kinds[part["kind"]](source, part)})

    source.data.update()


def tint(image, config: dict) -> None:
    """The coat in another colour: `tint` = {"grey": share of the colour taken out, "by": (r, g, b) multiplied in}."""
    pixels = np.empty(image.size[0] * image.size[1] * 4, dtype=np.float32)
    image.pixels.foreach_get(pixels)
    pixels = pixels.reshape(-1, 4)
    light = pixels[:, :3] @ np.array((0.2126, 0.7152, 0.0722), dtype=np.float32)
    share = config["tint"]["grey"]
    pixels[:, :3] = (pixels[:, :3] * (1.0 - share) + light[:, None] * share) * np.array(config["tint"]["by"], dtype=np.float32)
    image.pixels.foreach_set(np.clip(pixels, 0.0, 1.0).ravel())


def cut_base(source, config: dict) -> None:
    """Slices the display base away at `cut_z` (source units) and closes the soles."""
    edit = bmesh.new()
    edit.from_mesh(source.data)
    bmesh.ops.remove_doubles(edit, verts=edit.verts, dist=1e-6)  # the raw mesh is split along its UV seams
    geometry = edit.verts[:] + edit.edges[:] + edit.faces[:]
    cut = bmesh.ops.bisect_plane(edit, geom=geometry, plane_co=(0, 0, config["cut_z"]), plane_no=(0, 0, 1), clear_inner=True)
    rim = [element for element in cut["geom_cut"] if isinstance(element, bmesh.types.BMEdge)]

    bmesh.ops.holes_fill(edit, edges=rim, sides=0)
    edit.to_mesh(source.data)
    edit.free()
    removed = drop_small_islands(source, config.get("least_island_share", 0.01))
    say("CUT", {"rim_edges": len(rim), "crumbs_removed": removed})


def build_game_mesh(source, config: dict):
    """Closed skin around the source (voxels), reduced to the triangle budget."""
    game = source.copy()
    game.data = source.data.copy()
    game.name = config["species"].capitalize()
    game.data.name = game.name
    bpy.context.scene.collection.objects.link(game)
    game.data.materials.clear()

    remesh = game.modifiers.new("Skin", "REMESH")
    remesh.mode = "VOXEL"
    remesh.voxel_size = config.get("voxel_size", 0.008)
    remesh.adaptivity = 0.0
    apply_modifier(game, remesh)
    drop_small_islands(game, 0.02)
    voxel_triangles = len(game.data.polygons) * 2

    smooth = game.modifiers.new("Calm", "SMOOTH")
    smooth.factor = 0.5
    smooth.iterations = config.get("smooth_iterations", 2)
    apply_modifier(game, smooth)

    decimate = game.modifiers.new("Budget", "DECIMATE")
    decimate.ratio = config.get("triangles", 7800) / voxel_triangles
    apply_modifier(game, decimate)

    edit = bmesh.new()
    edit.from_mesh(game.data)
    bmesh.ops.remove_doubles(edit, verts=edit.verts, dist=1e-4)
    bmesh.ops.dissolve_degenerate(edit, edges=edit.edges, dist=1e-5)

    bmesh.ops.triangulate(edit, faces=edit.faces)

    for _ in range(8):  # thin wisps collapse into fins (an edge shared by 3+ faces): keep the two largest faces
        extra = {face for edge in edit.edges if len(edge.link_faces) > 2 for face in sorted(edge.link_faces, key=lambda face: face.calc_area())[:-2]}

        if not extra:
            break

        bmesh.ops.delete(edit, geom=list(extra), context="FACES")

    bmesh.ops.recalc_face_normals(edit, faces=edit.faces)
    edit.to_mesh(game.data)
    edit.free()
    game.data.polygons.foreach_set("use_smooth", [True] * len(game.data.polygons))
    say("MESH", {"voxel_triangles": voxel_triangles, "triangles": len(game.data.polygons), "vertices": len(game.data.vertices)})

    return game


def unwrap(game, config: dict) -> None:
    activate(game)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(config.get("uv_angle", 76.0)), island_margin=0.004, area_weight=0.0, scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(margin=0.004, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")


def image_node_of(material, socket_name: str):
    principled = next(node for node in material.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    links = principled.inputs[socket_name].links

    return links[0].from_node if links else None


def use_gpu() -> None:
    scene = bpy.context.scene
    preferences = bpy.context.preferences.addons["cycles"].preferences

    scene.render.engine = "CYCLES"

    for device_type in ("OPTIX", "CUDA"):
        try:
            preferences.compute_device_type = device_type
            preferences.get_devices()

            for device in preferences.devices:
                device.use = True

            scene.cycles.device = "GPU"

            return
        except TypeError:
            continue


def bake_textures(source, game, config: dict) -> None:
    """Paints the game mesh from the source: colour (as emission, so no light gets in) and tangent normals."""
    scene = bpy.context.scene
    species = game.name
    paint = source.data.materials[0]
    colour_node = image_node_of(paint, "Base Color")
    principled = next(node for node in paint.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    output = next(node for node in paint.node_tree.nodes if node.type == "OUTPUT_MATERIAL")
    emission = paint.node_tree.nodes.new("ShaderNodeEmission")
    material = bpy.data.materials.new(f"M_{species}")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    shader = next(node for node in nodes if node.type == "BSDF_PRINCIPLED")
    images = {}

    game.data.materials.append(material)
    shader.inputs["Roughness"].default_value = 0.85
    shader.inputs["Metallic"].default_value = 0.0
    use_gpu()
    scene.cycles.samples = 4
    scene.render.bake.use_selected_to_active = True
    scene.render.bake.cage_extrusion = config.get("bake_extrusion", 0.03)
    scene.render.bake.max_ray_distance = config.get("bake_extrusion", 0.03) * 2.5
    scene.render.bake.margin = 24
    scene.render.bake.margin_type = "EXTEND"

    for scene_object in scene.objects:
        scene_object.select_set(scene_object in (source, game))

    bpy.context.view_layer.objects.active = game

    for suffix, bake_type, is_data in (("BC", "EMIT", False), ("N", "NORMAL", True)):
        image = bpy.data.images.new(f"T_{species}_{suffix}", BAKE_SIZE, BAKE_SIZE, alpha=False)
        image.colorspace_settings.name = "Non-Color" if is_data else "sRGB"
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = image
        nodes.active = texture
        images[suffix] = (image, texture)

        if bake_type == "EMIT":
            paint.node_tree.links.new(colour_node.outputs["Color"], emission.inputs["Color"])
            paint.node_tree.links.new(emission.outputs["Emission"], output.inputs["Surface"])
        else:
            paint.node_tree.links.new(principled.outputs["BSDF"], output.inputs["Surface"])

        bpy.ops.object.bake(type=bake_type)

        if bake_type == "EMIT" and "tint" in config:
            tint(image, config)

        image.scale(TEXTURE_SIZE, TEXTURE_SIZE)
        image.pack()

    normal_map = nodes.new("ShaderNodeNormalMap")
    material.node_tree.links.new(images["BC"][1].outputs["Color"], shader.inputs["Base Color"])
    material.node_tree.links.new(images["N"][1].outputs["Color"], normal_map.inputs["Color"])
    material.node_tree.links.new(normal_map.outputs["Normal"], shader.inputs["Normal"])


def uv_island_count(mesh) -> int:
    """Islands of the unwrap = connected groups of faces that share UV corners."""
    corners = np.empty(len(mesh.loops) * 2)
    loop_vertices = np.empty(len(mesh.loops), dtype=np.int64)

    mesh.uv_layers.active.data.foreach_get("uv", corners)
    mesh.loops.foreach_get("vertex_index", loop_vertices)
    keys = np.round(corners.reshape(-1, 2) * 8192).astype(np.int64)
    _, split_vertices = np.unique(np.column_stack((loop_vertices, keys)), axis=0, return_inverse=True)
    split_vertices = split_vertices.reshape(-1, 3)
    labels = np.arange(split_vertices.max() + 1)

    while True:
        lowest = labels[split_vertices].min(axis=1)
        spread = labels.copy()

        for corner in range(3):
            np.minimum.at(spread, split_vertices[:, corner], lowest)

        spread = spread[spread]

        if (spread == labels).all():
            return len(np.unique(labels))

        labels = spread


def stage_a(config: dict) -> None:
    """Opens the cached mesh + textures of this creature, building them when the numbers changed."""
    if "sculpt" in config:  # a creature modelled by its own build file: it leaves `Source` and the game mesh in the scene
        config["sculpt"](config)

        return

    keys = ("species", "source", "yaw_degrees", "cut_z", "height", "height_mark_z", "voxel_size", "smooth_iterations", "triangles", "uv_angle", "align_spine",
            "bake_extrusion", "least_island_share", "move_islands", "reshape", "tint")
    stamp = hashlib.sha256(json.dumps([config.get(key) for key in keys] + [TEXTURE_SIZE, BAKE_SIZE]).encode()).hexdigest()[:12]
    cached = CACHE / f"{config['species']}_{stamp}.blend"

    if cached.exists():
        bpy.ops.wm.open_mainfile(filepath=str(cached))
        say("CACHE", {"used": cached.name})

        return

    source = import_source(config)
    reshape(source, config)
    game = build_game_mesh(source, config)
    unwrap(game, config)
    say("UVS", {"islands": uv_island_count(game.data)})
    bake_textures(source, game, config)
    CACHE.mkdir(parents=True, exist_ok=True)
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(cached))
    say("CACHE", {"built": cached.name})


# ---------------------------------------------------------------- review sheets

def join_sheet(tiles: list, path: Path, columns: int) -> None:
    """Tiles (H x W x 4 float arrays, top row first) side by side into one JPEG."""
    rows = [np.hstack(tiles[start:start + columns]) for start in range(0, len(tiles), columns)]
    widest = max(row.shape[1] for row in rows)
    rows = [np.pad(row, ((0, 0), (0, widest - row.shape[1]), (0, 0))) for row in rows]
    full = np.vstack(rows)[::-1]
    image = bpy.data.images.new("Sheet", full.shape[1], full.shape[0])

    image.pixels.foreach_set(np.ascontiguousarray(full, dtype=np.float32).ravel())
    image.filepath_raw = str(path)
    image.file_format = "JPEG"
    image.save(quality=62)
    bpy.data.images.remove(image)


def render_tile(camera, view: str, centre: Vector, span: float, size: int, grid: float, segments: list) -> np.ndarray:
    """One look at the visible objects; `grid` (m) draws ruler lines, `segments` draws bones (ortho views)."""
    scene = bpy.context.scene
    direction, across, up = VIEW_AXES[view]

    camera.location = centre + direction * 20.0
    camera.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()

    if across is not None:
        camera.rotation_euler = Matrix((across, up, direction)).transposed().to_euler()

    camera.data.ortho_scale = span
    scene.render.resolution_x = scene.render.resolution_y = size
    scene.render.filepath = str(REVIEW / "_tile.png")
    bpy.ops.render.render(write_still=True)
    image = bpy.data.images.load(scene.render.filepath)
    pixels = np.empty(size * size * 4, dtype=np.float32)
    image.pixels.foreach_get(pixels)
    bpy.data.images.remove(image)
    tile = pixels.reshape(size, size, 4)[::-1].copy()

    if across is None:
        return tile

    def to_pixel(point: Vector) -> tuple:
        offset = point - centre

        return (int((offset.dot(across) / span + 0.5) * size), int((0.5 - offset.dot(up) / span) * size))

    if grid:
        for step in range(-40, 41):
            column, row = to_pixel(across * step * grid + up * step * grid)
            shade = 0.25 if step % 5 == 0 else 0.7
            shade = 0.0 if step == 0 else shade

            if 0 <= column < size:
                tile[:, column, :3] *= shade

            if 0 <= row < size:
                tile[row, :, :3] *= shade

    for head, tail in segments:
        start, end = np.array(to_pixel(head)), np.array(to_pixel(tail))

        for share in np.linspace(0.0, 1.0, 200):
            column, row = (start + (end - start) * share).astype(int)

            if 0 <= column < size - 1 and 0 <= row < size - 1:
                tile[row:row + 2, column:column + 2] = (1.0, 0.1 + 0.9 * share, 0.0, 1.0)

    return tile


def review_camera():
    scene = bpy.context.scene
    data = bpy.data.cameras.new("ReviewCamera")
    camera = bpy.data.objects.new("ReviewCamera", data)

    scene.collection.objects.link(camera)
    scene.camera = camera
    data.type = "ORTHO"
    data.clip_end = 100.0
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "TEXTURE"
    scene.render.film_transparent = False
    REVIEW.mkdir(exist_ok=True)

    return camera


def show_only(shown: list) -> None:
    for scene_object in bpy.context.scene.objects:
        scene_object.hide_render = scene_object.type == "MESH" and scene_object not in shown


def show_colour(game) -> None:
    """Workbench draws the active image of the material: make it the albedo, not the normal map."""
    nodes = game.data.materials[0].node_tree.nodes

    nodes.active = next(node for node in nodes if node.type == "TEX_IMAGE" and node.image.name.endswith("_BC"))


def review_static(config: dict, bones: list) -> None:
    """Two sheets: `<species>_look` = source above, game mesh below (flat colour, then lit) from every side;
    `<species>_rig` = game mesh with a 10 cm ruler (bold every 50 cm, black = origin) and the bones."""
    camera = review_camera()
    scene = bpy.context.scene
    span = config.get("review_span", 2.0)
    centre = Vector((0, 0, span * 0.42))
    game = bpy.data.objects[config["species"].capitalize()]
    tiles = []

    show_colour(game)

    for subject, light in ((bpy.data.objects["Source"], "FLAT"), (game, "FLAT"), (game, "STUDIO")):
        show_only([subject])
        scene.display.shading.light = light
        tiles += [render_tile(camera, view, centre, span, 400, 0.0, []) for view in ("left", "front", "top", "back", "quarter")]

    join_sheet(tiles, REVIEW / f"{config['species']}_look.jpg", 5)
    scene.display.shading.light = "FLAT"
    scene.display.shading.color_type = "SINGLE"
    scene.display.shading.single_color = (0.8, 0.8, 0.8)
    tiles = [render_tile(camera, view, centre, span, 800, 0.1, bones) for view in ("left", "front", "top", "right", "back", "bottom")]
    join_sheet(tiles, REVIEW / f"{config['species']}_rig.jpg", 3)
    bpy.data.objects.remove(camera)


# ---------------------------------------------------------------- stage B: rig and skin

def with_mirrors(bones: list) -> list:
    """Every `.L` bone also as `.R` on the other side of the body."""
    both = []

    for name, parent, head, tail in bones:
        both.append((name, parent, head, tail))

        if name.endswith(".L"):
            other_parent = parent[:-2] + ".R" if parent.endswith(".L") else parent
            both.append((name[:-2] + ".R", other_parent, (-head[0], head[1], head[2]), (-tail[0], tail[1], tail[2])))

    return both


def legs_of(config: dict) -> dict:
    """Leg name -> (upper, lower, foot) bones, both sides; a leg built from `joints` may have a fourth bone
    between the lower one and the foot (the hock of a hind leg, the pastern of a fore leg)."""
    legs = {}

    for name, leg in config["legs"].items():
        legs[f"{name}.L"] = tuple(f"{bone}.L" for bone in leg["bones"])
        legs[f"{name}.R"] = tuple(f"{bone}.R" for bone in leg["bones"])

    return legs


def leg_bones(config: dict, game) -> list:
    """Leg joints from where each foot really stands (the raw pose is mid-stride, left and right differ):
    `top` is the hip or shoulder (left side; mirrored), the ankle sits `ankle_height` above the sole and the
    knee halfway, pushed `bend` metres along Y so the leg folds the right way."""
    if not config["legs"]:
        return []

    positions = positions_of(game.data)
    soles = positions[positions[:, 2] < 0.035]
    middle = float(np.mean([leg["top"][1] for leg in config["legs"].values() if "top" in leg] or [0.0]))
    bones = []

    for name, leg in config["legs"].items():
        if "joints" in leg:  # a leg the build file made itself (`lathe`): its joints are known, both sides alike
            for side, sign in ((".L", 1.0), (".R", -1.0)):
                points = [Vector((point[0] * sign, point[1], point[2])) for point in leg["joints"]]
                names = [f"{bone}{side}" for bone in leg["bones"]]
                bones += list(zip(names, [leg["parent"]] + names, points, points[1:]))
                UNDER_TOP[name + side] = float(points[0].y - points[-2].y)

            continue

        is_front = leg["top"][1] <= middle
        along = soles[(soles[:, 1] <= middle) == is_front] if len(config["legs"]) > 1 else soles

        for side, sign in ((".L", 1.0), (".R", -1.0)):
            own = along[along[:, 0] * sign > 0.0]
            sole = (own.min(axis=0) + own.max(axis=0)) / 2
            top = Vector((leg["top"][0] * sign, leg["top"][1], leg["top"][2]))
            ankle = Vector((sole[0], sole[1] + leg.get("heel", 0.02), leg["ankle_height"]))
            knee = (top + ankle) / 2 + Vector((0, leg["bend"], 0))
            toe = Vector((sole[0], own[:, 1].min() + 0.01, 0.015))
            upper, lower, foot = (f"{bone}{side}" for bone in leg["bones"])
            bones += [(upper, leg["parent"], top, knee), (lower, upper, knee, ankle), (foot, lower, ankle, toe)]
            UNDER_TOP[name + side] = float(top.y - ankle.y)
            say("FOOT", {"leg": name + side, "sole": [round(float(value), 3) for value in sole]})

    return bones


def build_rig(config: dict, game):
    """Armature from the creature's joint list, plus one loose foot handle per leg that the leg follows (IK)."""
    species = config["species"].capitalize()
    data = bpy.data.armatures.new(f"{species}Rig")
    rig = bpy.data.objects.new(f"{species}Rig", data)

    bpy.context.scene.collection.objects.link(rig)
    activate(rig)
    bpy.ops.object.mode_set(mode="EDIT")

    spine_bones = with_mirrors(config["bones"]) if config.get("mirror", True) else config["bones"]

    for name, parent, head, tail in spine_bones + leg_bones(config, game):
        bone = data.edit_bones.new(name)
        bone.head, bone.tail = head, tail

        if parent:
            bone.parent = data.edit_bones[parent]
            bone.use_connect = (bone.head - bone.parent.tail).length < 1e-4

    for leg, chain in legs_of(config).items():
        foot = data.edit_bones[chain[-1]]
        handle = data.edit_bones.new(f"ik.{leg}")
        handle.head, handle.tail, handle.roll = foot.head, foot.tail, foot.roll

        if len(chain) == 4:  # the hock stands on the paw: `ik.flex.<leg>` turns it about the paw, the leg follows the hock
            flex, heel, pastern = data.edit_bones.new(f"ik.flex.{leg}"), data.edit_bones.new(f"ik.heel.{leg}"), data.edit_bones[chain[2]]
            flex.head, flex.tail, flex.parent = foot.head, foot.head + Vector((0, -0.05, 0)), handle
            heel.head, heel.tail, heel.roll, heel.parent = pastern.head, pastern.tail, pastern.roll, flex

    bpy.ops.object.mode_set(mode="OBJECT")
    data.bones["root"].use_deform = False

    for bone in data.bones:
        bone.use_deform = bone.use_deform and not bone.name.startswith("ik.")

    for leg, chain in legs_of(config).items():
        reach = rig.pose.bones[chain[1]].constraints.new("IK")
        reach.target, reach.subtarget, reach.chain_count = rig, f"ik.heel.{leg}" if len(chain) == 4 else f"ik.{leg}", 2
        followed = {chain[-1]: f"ik.{leg}", **({chain[2]: f"ik.heel.{leg}"} if len(chain) == 4 else {})}

        for bone, target in followed.items():
            level = rig.pose.bones[bone].constraints.new("COPY_ROTATION")
            level.target, level.subtarget = rig, target

    return rig


def fence_legs(game, config: dict) -> None:
    """A leg bone starts deep inside a shaggy body and heat weights let it drag the belly: above the leg's
    `skin_below` height its weights fade out (over `FENCE_BAND`, or the leg's own `fence_band`: a wide one lets
    the shoulder give like muscle where a narrow one pulls a flat sheet out of the belly at full reach) and go
    to the bone the leg hangs from."""
    groups = game.vertex_groups

    for leg in config["legs"].values():
        if "skin_below" not in leg:
            continue

        parent = groups[leg["parent"]]
        band = leg.get("fence_band", FENCE_BAND)
        chain = {groups[f"{bone}{side}"].index for bone in leg["bones"] for side in (".L", ".R")}

        for vertex in game.data.vertices:
            keep = min(1.0, max(0.0, (leg["skin_below"] + band - vertex.co.z) / band))
            taken = 0.0

            for membership in vertex.groups:
                if membership.group in chain:
                    taken += membership.weight * (1.0 - keep)
                    membership.weight *= keep

            if taken > 0.0:
                parent.add([vertex.index], taken, "ADD")


def limbs_of(config: dict) -> dict:
    """The legs plus the other bone chains that must not share skin with them (`part_chains`: {"tail": (bones)})."""
    return {**legs_of(config), **config.get("part_chains", {})}


def distance_to_segment(point: np.ndarray, start: np.ndarray, end: np.ndarray) -> float:
    along = float(np.clip((point - start) @ (end - start) / ((end - start) @ (end - start)), 0.0, 1.0))

    return float(np.linalg.norm(point - start - along * (end - start)))


def part_legs(rig, game, config: dict, to_body: bool = False) -> int:
    """A raw pose with one foot resting against another lets heat weights leak from leg to leg, and the skin
    between them stretches into a blade as soon as the feet part. Every vertex held by more than one leg goes
    whole to the leg that already holds most of it (to that leg's nearest bone); returns how many were sorted out.
    `to_body`: legs that stand apart only share the belly between them, so the weaker leg's share goes to the bone
    that leg hangs from (chest or hips) and the belly follows the trunk instead of being dragged by one leg."""
    groups = game.vertex_groups
    body_of = {leg: groups[config["legs"][leg.split(".")[0]]["parent"]] for leg in legs_of(config)}
    legs = {leg: [(groups[bone].index, np.array(rig.data.bones[bone].head_local), np.array(rig.data.bones[bone].tail_local)) for bone in bones] for leg, bones in limbs_of(config).items()}
    leg_of_group = {index: leg for leg, chain in legs.items() for index, _, _ in chain}
    parted = 0

    for vertex in game.data.vertices:
        held = {leg_of_group[membership.group] for membership in vertex.groups if membership.group in leg_of_group and membership.weight > 0.0}

        if len(held) < 2:
            continue

        point = np.array(vertex.co)
        nearest = {leg: min(chain, key=lambda bone: distance_to_segment(point, bone[1], bone[2])) for leg, chain in legs.items() if leg in held}
        shares = {leg: sum(membership.weight for membership in vertex.groups if leg_of_group.get(membership.group) == leg) for leg in held}
        keeper = max(shares, key=shares.get)
        moved = 0.0
        to_bodies = []  # added after the loop: adding a group to a vertex while walking its groups breaks the walk

        for membership in vertex.groups:
            leg = leg_of_group.get(membership.group, keeper)

            if leg != keeper:
                if to_body and leg in body_of:
                    to_bodies.append((body_of[leg], membership.weight))
                else:
                    moved += membership.weight

                membership.weight = 0.0

        for body, weight in to_bodies:
            body.add([vertex.index], weight, "ADD")

        groups[nearest[keeper][0]].add([vertex.index], moved, "ADD")
        parted += 1

    return parted


def limb_of_vertices(game, config: dict) -> dict:
    """Vertex -> the limb that holds at least `BRIDGE_SHARE` of its weight (most of it, when two do), or None."""
    groups = game.vertex_groups
    limb_of_group = {groups[bone].index: limb for limb, bones in limbs_of(config).items() for bone in bones}
    limbs = {}

    for vertex in game.data.vertices:
        shares = {}

        for membership in vertex.groups:
            limb = limb_of_group.get(membership.group)
            shares[limb] = shares.get(limb, 0.0) + membership.weight

        shares.pop(None, None)
        limb = max(shares, key=shares.get) if shares else None
        limbs[vertex.index] = limb if limb and shares[limb] >= BRIDGE_SHARE else None

    return limbs


def absorb_scraps(rig, game, config: dict) -> int:
    """After the legs are parted, a toe that rests against another leg can end up given to that
    leg: a scrap of skin that would be cut loose and fly off with the wrong foot. Every patch of one limb other
    than that limb's largest goes to the limb it touches; returns how many vertices moved."""
    groups = game.vertex_groups
    limb_of = limb_of_vertices(game, config)
    chains = {limb: [(groups[bone].index, np.array(rig.data.bones[bone].head_local), np.array(rig.data.bones[bone].tail_local)) for bone in bones] for limb, bones in limbs_of(config).items()}
    limb_groups = {index for chain in chains.values() for index, _, _ in chain}
    neighbours = {index: [] for index in limb_of}

    for edge in game.data.edges:
        first, second = edge.vertices
        neighbours[first].append(second)
        neighbours[second].append(first)

    patch_of, patches = {}, []

    for seed, limb in limb_of.items():
        if limb is None or seed in patch_of:
            continue

        patch, queue = [seed], [seed]
        patch_of[seed] = len(patches)

        while queue:
            for other in neighbours[queue.pop()]:
                if other not in patch_of and limb_of[other] == limb:
                    patch_of[other] = len(patches)
                    patch.append(other)
                    queue.append(other)

        patches.append(patch)

    largest = {}

    for patch in patches:
        largest[limb_of[patch[0]]] = max(largest.get(limb_of[patch[0]], 0), len(patch))

    moved = 0

    for patch in patches:
        own = limb_of[patch[0]]
        touched = [limb_of[other] for index in patch for other in neighbours[index] if limb_of[other] not in (None, own)]

        if len(patch) == largest[own] or not touched:
            continue

        host = max(set(touched), key=touched.count)

        for index in patch:
            vertex = game.data.vertices[index]
            point = np.array(vertex.co)
            weight = sum(membership.weight for membership in vertex.groups if membership.group in limb_groups)

            for membership in vertex.groups:
                if membership.group in limb_groups:
                    membership.weight = 0.0

            nearest = min(chains[host], key=lambda bone: distance_to_segment(point, bone[1], bone[2]))
            groups[nearest[0]].add([index], weight, "ADD")

        moved += len(patch)

    return moved


def cut_bridges(game, config: dict) -> int:
    """Where two legs touch in the raw pose the rebuilt skin is one piece across both. The faces that join one
    leg to another are cut out and each leg is closed again (the patch takes the colour around it); returns
    how many faces were cut."""
    leg_of_vertex = limb_of_vertices(game, config)

    mesh = bmesh.new()
    mesh.from_mesh(game.data)
    mesh.verts.ensure_lookup_table()
    uv_layer = mesh.loops.layers.uv.active
    bridges = [face for face in mesh.faces if len({leg_of_vertex[vertex.index] for vertex in face.verts} - {None}) > 1]

    if not bridges:
        mesh.free()

        return 0

    uv_of = {loop.vert: loop[uv_layer].uv.copy() for face in mesh.faces for loop in face.loops}
    bmesh.ops.delete(mesh, geom=bridges, context="FACES")
    rims = [edge for edge in mesh.edges if edge.is_boundary]
    patches = bmesh.ops.holes_fill(mesh, edges=rims, sides=0)["faces"]
    patches = bmesh.ops.triangulate(mesh, faces=patches)["faces"]

    for face in patches:
        face.smooth = True

        for loop in face.loops:
            loop[uv_layer].uv = uv_of[loop.vert]

    mesh.to_mesh(game.data)
    mesh.free()

    return len(bridges)


def stiffen(game, config: dict) -> None:
    """Hard things the creature holds (shield, blade) follow one bone only. `rigid`: [{"bone", "from", "to",
    "radius"}]: every vertex within `radius` of the segment; with "flat" (metres) only those that close to the
    plane through `from` square to the segment (a disc: `to` gives the way it faces)."""
    positions = positions_of(game.data)

    for part in config.get("rigid", ()):
        start, end = np.array(part["from"], dtype=float), np.array(part["to"], dtype=float)
        axis = (end - start) / np.linalg.norm(end - start)
        along = (positions - start) @ axis
        inside = np.abs(along) < part["flat"] if "flat" in part else np.ones(len(positions), dtype=bool)
        along = np.zeros(len(positions)) if "flat" in part else np.clip(along, 0.0, np.linalg.norm(end - start))
        apart = np.linalg.norm(positions - start - np.outer(along, axis) - (np.outer((positions - start) @ axis, axis) if "flat" in part else 0.0), axis=1)
        chosen = [int(index) for index in np.flatnonzero(inside & (apart < part["radius"]))]

        for group in game.vertex_groups:
            group.remove(chosen)

        game.vertex_groups[part["bone"]].add(chosen, 1.0, "REPLACE")
        say("RIGID", {"bone": part["bone"], "vertices": len(chosen)})


def skin(rig, game, config: dict) -> dict:
    """Heat weights through the vendored binder (voxel proxy when heat fails), 4 bones per vertex at most."""
    import bind_mesh

    report = bind_mesh.run(armature=rig.name, meshes=[game.name], method="auto", limit=4)
    fence_legs(game, config)
    activate(game)
    bpy.ops.object.mode_set(mode="WEIGHT_PAINT")
    bpy.ops.object.vertex_group_smooth(group_select_mode="ALL", factor=0.5, repeat=config.get("weight_smooth", 2))
    bpy.ops.object.mode_set(mode="OBJECT")

    if config.get("limbs_touch", True):  # legs the build file made stand apart: nothing to part, nothing to cut
        report["parted"] = part_legs(rig, game, config)
        report["scraps"] = absorb_scraps(rig, game, config)
        report["bridges_cut"] = cut_bridges(game, config)
    else:
        report["parted"] = part_legs(rig, game, config, to_body=True)

    stiffen(game, config)
    bind_mesh.cleanup(game, 4, 0.01)

    return report


def bone_segments(rig) -> list:
    return [(bone.head_local.copy(), bone.tail_local.copy()) for bone in rig.data.bones if not bone.name.startswith("ik.")]


# ---------------------------------------------------------------- stage B: clips

def smooth(value: float) -> float:
    value = min(1.0, max(0.0, value))

    return value * value * (3.0 - 2.0 * value)


def ramp(time: float, start: float, end: float) -> float:
    """0 before `start`, 1 after `end`, eased in between."""
    return smooth((time - start) / (end - start))


def pulse(time: float, start: float, peak: float, end: float) -> float:
    """0 -> 1 -> 0: up from `start` to `peak`, back down by `end`."""
    return ramp(time, start, peak) * (1.0 - ramp(time, peak, end))


def wave(time: float, period: float, shift: float = 0.0) -> float:
    return math.sin(2.0 * math.pi * (time / period + shift))


def step(phase: float, duty: float, stride: float, lift: float, toe_degrees: float = 20.0, centre: float = 0.0) -> dict:
    """Foot handle of a leg in a gait, in place: on the ground sliding back for `duty` of the cycle, then swung
    forward in an arc with the toe trailing. Forward is -Y. `centre` moves the whole step along Y (a raw model
    caught mid-stride rests with its feet staggered: `UNDER_TOP[leg]` puts the step under the leg's own top, so
    a long step is within reach at both ends)."""
    phase %= 1.0

    if phase < duty:
        return {"loc": (0.0, centre + stride * (phase / duty - 0.5), 0.0)}

    swing = (phase - duty) / (1.0 - duty)
    height = math.sin(math.pi * swing)

    return {"loc": (0.0, centre + stride * (0.5 - smooth(swing)), lift * height), "rot": (-toe_degrees * math.sin(math.pi * min(1.0, swing * 1.4)), 0.0, 0.0)}


def stride_for(speed: float, duty: float, seconds: float) -> float:
    """Length of the step that keeps a foot still on the ground when the game moves the body at `speed` (m/s):
    the foot is down for `duty` of a cycle of `seconds`."""
    return speed * duty * seconds


def turn(pitch_up: float, yaw_left: float, roll_left: float) -> Matrix:
    """Rotation in the creature's own axes (degrees): nose up, turn to its left, lean to its left."""
    return Matrix.Rotation(math.radians(yaw_left), 3, "Z") @ Matrix.Rotation(math.radians(-pitch_up), 3, "X") @ Matrix.Rotation(math.radians(roll_left), 3, "Y")


def apply_pose(rig, pose: dict) -> None:
    """`pose`: bone -> {"rot": (pitch up, yaw left, roll left), "loc": metres in body axes, "scale": bone axes};
    "ik" (0..1) says how much the legs follow their foot handles (`ik.<leg>` bones)."""
    follow = pose.get("ik", 1.0)

    for pose_bone in rig.pose.bones:
        pose_bone.location, pose_bone.rotation_quaternion, pose_bone.scale = (0, 0, 0), (1, 0, 0, 0), (1, 1, 1)

        for constraint in pose_bone.constraints:
            constraint.influence = follow

    for name, channels in pose.items():
        if name == "ik":
            continue

        pose_bone = rig.pose.bones[name]
        rest = pose_bone.bone.matrix_local.to_3x3()
        pose_bone.rotation_quaternion = (rest.inverted() @ turn(*channels.get("rot", (0, 0, 0))) @ rest).to_quaternion()
        pose_bone.location = rest.inverted() @ Vector(channels.get("loc", (0, 0, 0)))
        pose_bone.scale = channels.get("scale", (1, 1, 1))


def rest_on_ground(rig, game, pose: dict) -> None:
    """Lifts the body so nothing is under the ground (a falling body is held up by whatever touches first)."""
    hips = dict(pose.get("hips", {}))

    for _ in range(3):  # the legs answer to the lifted body, so settle in a few rounds
        sink = float(posed_positions(game)[:, 2].min())

        if sink >= -0.002:
            return

        place = hips.get("loc", (0.0, 0.0, 0.0))
        hips["loc"] = (place[0], place[1], place[2] - sink)
        apply_pose(rig, {**pose, "hips": hips})
        bpy.context.view_layer.update()


def sample_clips(rig, game, config: dict) -> dict:
    """Plays every clip on the control rig and records where each exported bone ends up, frame by frame."""
    kept = [bone.name for bone in rig.data.bones if not bone.name.startswith("ik.")]
    samples = {}

    for name, (seconds, pose_at) in config["clips"].items():
        last = round(seconds * FPS)
        frames = []

        for frame in range(last + 1):
            time = (frame % last if name in LOOPING else frame) / FPS
            pose = pose_at(time)
            apply_pose(rig, pose)
            bpy.context.view_layer.update()

            if name.startswith("Death") or name in config.get("grounded", ()):
                rest_on_ground(rig, game, pose)

            frames.append({bone: rig.pose.bones[bone].matrix.copy() for bone in kept})

        samples[name] = frames

    return samples


def drop_controls(rig) -> None:
    for pose_bone in rig.pose.bones:
        for constraint in list(pose_bone.constraints):
            pose_bone.constraints.remove(constraint)

        pose_bone.location, pose_bone.rotation_quaternion, pose_bone.scale = (0, 0, 0), (1, 0, 0, 0), (1, 1, 1)

    activate(rig)
    bpy.ops.object.mode_set(mode="EDIT")

    for bone in [bone for bone in rig.data.edit_bones if bone.name.startswith("ik.")]:
        rig.data.edit_bones.remove(bone)

    bpy.ops.object.mode_set(mode="OBJECT")


def bone_channels(rig, frames: list) -> dict:
    """Recorded armature-space matrices -> each bone's own location / rotation / scale per frame."""
    channels = {}

    for bone in rig.data.bones:
        rest = bone.matrix_local
        rows = []
        previous = None

        for frame in frames:
            basis = rest.inverted() @ frame[bone.name]

            if bone.parent:
                basis = (bone.parent.matrix_local.inverted() @ rest).inverted() @ (frame[bone.parent.name].inverted() @ frame[bone.name])

            location, rotation, scale = basis.decompose()

            if previous is not None and rotation.dot(previous) < 0.0:
                rotation.negate()

            previous = rotation
            rows.append((tuple(location), tuple(rotation), tuple(scale)))

        channels[bone.name] = rows

    return channels


def write_actions(rig, samples: dict) -> None:
    """One action per clip, a key on every frame, each on its own muted NLA track so the exporter takes them all."""
    rig.animation_data_create()

    for name, frames in samples.items():
        action = bpy.data.actions.new(name)
        slot = action.slots.new(id_type="OBJECT", name=rig.name)
        bag = action.layers.new("Layer").strips.new(type="KEYFRAME").channelbag(slot, ensure=True)
        action.use_fake_user = True

        for bone_name, rows in bone_channels(rig, frames).items():
            bone = rig.data.bones[bone_name]
            moves = not bone.use_connect and max(Vector(row[0]).length for row in rows) > 1e-5
            stretches = max((Vector(row[2]) - Vector((1, 1, 1))).length for row in rows) > 1e-4
            wanted = [("rotation_quaternion", 1, 4, True), ("location", 0, 3, moves), ("scale", 2, 3, stretches)]

            for path, column, size, is_wanted in wanted:
                for index in range(size if is_wanted else 0):
                    curve = bag.fcurves.new(f'pose.bones["{bone_name}"].{path}', index=index, group_name=bone_name)
                    curve.keyframe_points.add(len(rows))
                    curve.keyframe_points.foreach_set("co", [value for frame, row in enumerate(rows) for value in (frame, row[column][index])])

                    for point in curve.keyframe_points:
                        point.interpolation = "LINEAR"

                    curve.update()

        track = rig.animation_data.nla_tracks.new()
        track.name = name
        strip = track.strips.new(name, 0, action)
        strip.action_slot = slot
        track.mute = True


def play(rig, name: str, frame: int) -> None:
    action = bpy.data.actions[name]

    for pose_bone in rig.pose.bones:  # a channel the clip does not key would keep the last clip's value
        pose_bone.location, pose_bone.rotation_quaternion, pose_bone.scale = (0, 0, 0), (1, 0, 0, 0), (1, 1, 1)

    rig.animation_data.action = action
    rig.animation_data.action_slot = action.slots[0]
    bpy.context.scene.frame_set(frame)


def posed_positions(game) -> np.ndarray:
    evaluated = game.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = evaluated.to_mesh()
    positions = positions_of(mesh).copy()

    evaluated.to_mesh_clear()

    return positions


def check_clips(rig, game, samples: dict) -> None:
    """Numbers per clip: lowest point over the clip (sinking under the ground), height at the end (Death must end
    low), and how far the worst vertex is between first and last frame (loops must close)."""
    for name, frames in samples.items():
        lowest = []

        for frame in range(len(frames)):
            play(rig, name, frame)
            positions = posed_positions(game)
            lowest.append(float(positions[:, 2].min()))
            first = positions if frame == 0 else first

        report = {"clip": name, "seconds": round((len(frames) - 1) / FPS, 3), "lowest_z": round(min(lowest), 3), "highest_floor_z": round(max(lowest), 3),
                  "end_top_z": round(float(positions[:, 2].max()), 3), "first_to_last_mm": round(float(np.linalg.norm(positions - first, axis=1).max()) * 1000, 2)}
        report["ok"] = report["lowest_z"] > -0.03 and (name not in LOOPING or report["first_to_last_mm"] < 0.5)
        say("CLIP", report)

    rig.animation_data.action = None
    bpy.context.scene.frame_set(0)


def stance_speed(heights: np.ndarray, forward: np.ndarray, seconds_per_frame: float) -> float:
    """Speed (m/s) at which one foot goes back while it is down: the ground speed its clip is keyed for."""
    down = heights < heights.min() + STANCE_BAND
    both = down[:-1] & down[1:]

    return float(-np.diff(forward)[both].mean() / seconds_per_frame) if both.any() else 0.0


def check_gaits(config: dict, rig, samples: dict) -> None:
    """Ground speed each gait is keyed for, foot by foot, against `config["speeds"]` (the game's own speeds):
    the game moves the body, so a foot that goes back at another speed slides. Read from the written clips."""
    feet = [bones[-1] for bones in legs_of(config).values()]

    for name, wanted in config.get("speeds", {}).items():
        places = {foot: [] for foot in feet}

        for frame in range(len(samples[name])):
            play(rig, name, frame)
            bpy.context.view_layer.update()

            for foot in feet:
                places[foot].append(tuple(rig.pose.bones[foot].matrix.translation))

        tracks = {foot: np.array(place) for foot, place in places.items()}
        speeds = {foot: round(stance_speed(track[:, 2], -track[:, 1], 1.0 / FPS), 2) for foot, track in tracks.items()}
        say("GAIT", {"clip": name, "wanted": wanted, "feet": speeds, "ok": all(abs(speed - wanted) < GAIT_TOLERANCE * wanted for speed in speeds.values())})

    rig.animation_data.action = None
    bpy.context.scene.frame_set(0)


def clip_frame(rig, game, name: str, moments: list, centre: Vector, span: float) -> tuple:
    """Centre and width of the review tiles of one clip: the usual ones, moved along the body and widened only
    when the clip leaves them (a lunge that would be cut at the edge of the tile)."""
    low, high = np.full(3, np.inf), np.full(3, -np.inf)

    for moment in moments:
        play(rig, name, moment)
        positions = posed_positions(game)
        low, high = np.minimum(low, positions.min(axis=0)), np.maximum(high, positions.max(axis=0))

    reach = max(abs(float(low[1]) - centre.y), abs(float(high[1]) - centre.y), float(high[2]) - centre.z, centre.z - float(low[2]))

    if reach <= span / 2:
        return centre, span

    middle = Vector((centre.x, float(low[1] + high[1]) / 2, centre.z))
    needed = max(float(high[1] - low[1]), 2 * (float(high[2]) - centre.z), 2 * (centre.z - float(low[2]))) * SHEET_MARGIN

    return middle, max(span, needed)


def review_clips(config: dict, rig, game, samples: dict) -> None:
    """Per clip one sheet in `docs/review/creatures/<species>/<Clip>.jpg`: eight moments in a row seen from the
    side (50 cm ruler) and the same moments from three quarters. All clips from the side also go to
    `tools_src/_out/<species>_clips_left.jpg`."""
    camera = review_camera()
    span = config.get("review_span", 2.0)
    centre = Vector((0, 0, span * 0.36))
    folder = ROOT / f"docs/review/creatures/{config['species']}"
    side_tiles = []

    folder.mkdir(parents=True, exist_ok=True)
    show_only([game] + [bpy.data.objects[name] for name in config.get("review_extras", ())])
    show_colour(game)
    bpy.context.scene.display.shading.light = "FLAT"

    for name, frames in samples.items():
        tiles = []
        moments = [round(float(moment)) for moment in np.linspace(0, len(frames) - 1, 8)]
        clip_centre, clip_span = clip_frame(rig, game, name, moments, centre, span)

        for view in ("left", "quarter"):
            for moment in moments:
                play(rig, name, moment)
                tiles.append(render_tile(camera, view, clip_centre, clip_span, 256, 0.5 if view != "quarter" else 0.0, []))

        side_tiles += tiles[:8]
        join_sheet(tiles, folder / f"{name}.jpg", 8)

    join_sheet(side_tiles, REVIEW / f"{config['species']}_clips_left.jpg", 8)
    rig.animation_data.action = None
    bpy.context.scene.frame_set(0)
    bpy.data.objects.remove(camera)


# ---------------------------------------------------------------- stage B: export and checks

def export(config: dict, rig, game) -> Path:
    path = ROOT / f"art/creatures/{config['species']}/{config['species']}.glb"

    path.parent.mkdir(parents=True, exist_ok=True)

    for scene_object in bpy.context.scene.objects:
        scene_object.select_set(scene_object in (rig, game))

    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True, export_yup=True, export_animations=True,
                              export_animation_mode="ACTIONS", export_force_sampling=True, export_anim_slide_to_zero=True,
                              export_image_format="WEBP", export_image_quality=config.get("image_quality", 90), export_vertex_color="NONE",
                              export_tangents=False, export_skins=True, export_rest_position_armature=True)

    with path.open("rb") as file:
        file.seek(12)
        length = struct.unpack("<I4s", file.read(8))[0]
        document = json.loads(file.read(length))

    say("GLB", {"bytes": path.stat().st_size, "clips": [animation["name"] for animation in document.get("animations", [])],
                "bones": len(document["skins"][0]["joints"]), "materials": len(document["materials"]), "images": [image.get("mimeType") for image in document["images"]],
                "triangles": sum(document["accessors"][primitive["indices"]]["count"] for mesh in document["meshes"] for primitive in mesh["primitives"]) // 3})

    return path


def write_import(config: dict, path: Path) -> None:
    """Godot import settings next to the GLB: textures kept inside and GPU-compressed; the import script
    (`features/mobs/creature_import.gd`) flags the looping clips."""
    resource = f"res://art/creatures/{config['species']}/{path.name}"
    imported = f"res://.godot/imported/{path.name}-{hashlib.md5(resource.encode()).hexdigest()}.scn"
    number = int.from_bytes(hashlib.sha256(resource.encode()).digest()[:8], "big") >> 1
    letters = "abcdefghijklmnopqrstuvwxy012345678"
    uid = ""

    while number:
        number, digit = divmod(number, len(letters))
        uid = letters[digit] + uid

    lines = [
        "[remap]", "", 'importer="scene"', "importer_version=1", 'type="PackedScene"', f'uid="uid://{uid}"', f'path="{imported}"', "",
        "[deps]", "", f'source_file="{resource}"', f'dest_files=["{imported}"]', "", "[params]", "",
        'nodes/root_type=""', 'nodes/root_name=""', "nodes/root_script=null", "mesh_library/use_node_names_as_mesh_names=false",
        "array_mesh/deduplicate_surfaces=true", "nodes/apply_root_scale=true", "nodes/root_scale=1.0", "nodes/import_as_skeleton_bones=false",
        "nodes/use_name_suffixes=true", "nodes/use_node_type_suffixes=true", "meshes/ensure_tangents=true", "meshes/generate_lods=true",
        "meshes/create_shadow_meshes=true", "meshes/light_baking=0", "meshes/lightmap_texel_size=0.2", "meshes/force_disable_compression=false",
        "skins/use_named_skins=true", "animation/import=true", f"animation/fps={FPS}", "animation/trimming=false",
        "animation/remove_immutable_tracks=true", "animation/import_rest_as_RESET=false", 'import_script/path="res://features/mobs/creature_import.gd"', "materials/extract=0",
        "materials/extract_format=0", 'materials/extract_path=""', "_subresources={}",
        "gltf/naming_version=2", "gltf/embedded_image_handling=2", "gltf/texture_map_mode=1", "",
    ]

    Path(f"{path}.import").write_text("\n".join(lines), encoding="utf-8", newline="\n")


def quality_gate(rig, game) -> None:
    """The vendored checks: mesh (z-fighting, loose parts, normals, UVs, weights, materials) and rig."""
    import qa_check
    import rig_check

    mesh_report = qa_check.run(objects=[game.name], profile="game")
    rig_report = rig_check.run(armature=rig.name, meshes=[game.name], profile="game")
    say("MESHQA", {"pass": mesh_report.get("pass"), "errors": mesh_report.get("errors"), "warnings": mesh_report.get("warnings")})
    say("RIG", {key: value for key, value in rig_report.items() if key != "bones"})


def build(config: dict) -> None:
    if "cut_z" not in config:
        first_look(config)

        return

    stage_a(config)
    bpy.context.scene.render.fps = FPS
    game = bpy.data.objects[config["species"].capitalize()]

    if "bones" not in config:
        review_static(config, [])

        return

    rig = build_rig(config, game)
    say("SKIN", skin(rig, game, config))
    review_static(config, bone_segments(rig))

    if "clips" not in config:
        return

    samples = sample_clips(rig, game, config)
    drop_controls(rig)
    write_actions(rig, samples)
    check_clips(rig, game, samples)
    check_gaits(config, rig, samples)
    review_clips(config, rig, game, samples)
    quality_gate(rig, game)
    write_import(config, export(config, rig, game))
