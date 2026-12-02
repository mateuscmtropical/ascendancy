"""Boitatá (giant fire serpent of Brazilian folklore): game model from the Tripo source mesh.

Run: blender --background --python tools_src/build_boitata.py [-- --preview <folder>]

The source (tools/vendor/mobs/boitata_tripo/boitata_h25.glb, outside git, ~222k triangles posed in an S) is
turned into art/mobs/boitata/boitata.gltf:

1. the spine of the S is traced (distance over the surface from the tail tip, then cross-section centres with the
   flame crest trimmed off) and a chain of frames is fitted along it;
2. the mesh is unrolled along that chain into a straight serpent lying on its belly, head towards the game's +Z:
   the rest pose is straight, so the game bends it from a neutral shape and the crest shader knows where "up" is;
3. the unpainted grey patches of the source colour are repainted from the nearest painted surface;
4. a ~26k triangle game mesh is decimated from it, split in two surfaces (body, flame crest), unwrapped, and
   colour + relief are baked from the full mesh into 2K textures;
5. the skeleton is a flat chain of spine bones along the body (no parents: the game writes every bone in model
   space), plus Head and its child Jaw; weights fade linearly from one bone to the next along the spine.

The second UV set of the crest carries (height above the back 0..1, place along the body 0..1) for the fire shader.
"""

import hashlib
import heapq
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "tools" / "vendor" / "mobs" / "boitata_tripo" / "boitata_h25.glb"
OUTPUT = ROOT / "art" / "mobs" / "boitata" / "boitata.gltf"

LENGTH = 14.0  # metres from snout to tail tip, unrolled
TRIANGLES = 26000
TEXTURE_SIZE = 2048
SPINE_BONES = 24
SPINE_FRAMES = 240
# Share of the unrolled length taken by the head (kept rigid) and by the tail tip, both continued straight.
HEAD_SHARE = 0.105
TAIL_TIP_SHARE = 0.02
BODY_PERCENTILE = 40.0
CREST_START = 1.15
BRIDGE_STRETCH = 4.0  # an edge this many times longer once the body is straight joined two coils of the S
BRIDGE_LENGTH = 0.12
TUBE_STRIPS = 2  # the body tube takes this many strips of the texture...
TUBE_SHARE = 0.6  # ...over this share of its width; head and crest take the rest
TUBE_GUTTER = 0.04  # share of a strip left free at its ends and (twice) after its seam, where faces spill over
CREST_REACH = 1.0  # metres above the back; body flames standing higher came from another coil
HEAD_FIRE_AHEAD = 0.6  # flame-coloured paint farther ahead on the head is skin (nostrils, lips), not crest
CREST_HEIGHT = 1.1  # metres above the back where the fire shader reaches full sway
GREY_SATURATION = 0.22
GREY_VALUE = (0.38, 0.68)
FLAME_HUE = (18.0, 70.0)
FILL_NEIGHBOURS = 6
BAKE_CAGE = 0.03
BAKE_MARGIN = 16  # pixels around every island at 2K (texture-baking skill)
SHARD_FACES = 60  # a floating piece of the decimated mesh with fewer faces is a shard, not a part
BAKE_REACH = 0.2
FILL_REACH = 300  # texels a missed patch of the bake is filled inwards from its rim
THROAT_FADE = (0.15, 0.6)  # metres behind the skull over which the glowing throat of the head turns into scales
ROOT_GLOW = (1.0, 0.6, 0.14)  # ember line painted along the back, under the roots of the crest
ROOT_GLOW_HALF_TURN = 0.022
SKIN_TOLERANCE = 0.13  # paint farther than this from the usual scale colour, in a patch wider than PATCH_TEXELS, is not skin
PATCH_TEXELS = 9
MEND_FEATHER = 7  # texels over which a mended patch blends into the paint around it
MEND_SHIFTS = (0.0, 0.8, -0.8, 1.7, -1.7, 2.9, -2.9, 4.3, -4.3, 6.1, -6.1)  # metres along the body where replacement scales are looked for
# The body behind the head is rebuilt as one closed tube lofted through the skin of the source (which is torn and
# fused where the coils of the S touched): rings this far apart, this many sides, starting NECK_CUT behind the
# head joint. The head ahead of the cut keeps the sculpted mesh and tapers onto the tube over NECK_BLEND.
RING_SPACING = 0.06
RING_SIDES = 28
NECK_CUT = 0.3
NECK_BLEND = 0.25
TUBE_INSIDE_HEAD = 0.8  # share of its radius the tube keeps where it runs hidden inside the neck of the head mesh
RADIUS_SLACK = (0.75, 1.3)  # a skin point this far from the middle radius of its ring is a shred, not skin
RING_COVER = 0.6  # a ring with skin on a smaller share of its sides sat where two coils fused: rebuilt from its neighbours
PROFILE_RINGS = 25  # rings over which the middle radius of the body is smoothed
LIFT_RAMP = 0.6  # metres behind the start of the tube over which its belly comes down to the ground
FLAT_CREST = 0.07  # a crest face with every corner this close to the tube is flame painted on the skin, not a tongue
ROOT_REACH = 0.12  # crest vertices this close to the tube are roots: they sink ROOT_SINK into it
ROOT_SINK = 0.03
CREST_ISLAND_FACES = 30
HEAD_CREST_END = 1.05  # the crest of the head is kept as it came; behind it only its best stretch is, see spread_crest
# Copies of that stretch along the back: where each one starts and ends (metres behind the skull) and its height share.
CREST_COPIES = ((0.7, 3.25, 0.92), (5.9, 8.7, 0.8), (8.45, 11.5, 0.48))
CREST_HOLE_SIDES = 8
# Lower jaw: head vertices ahead of the hinge and under the plane through it (metres ahead of the head joint,
# metres above the ground, slope of the plane towards the snout). Read off the --preview head render.
JAW_HINGE_AHEAD = 0.42
JAW_HINGE_HEIGHT = 0.52
JAW_PLANE_SLOPE = -0.2
JAW_OPEN_DEGREES = 24.0


def import_source(path: Path):
    bpy.ops.import_scene.gltf(filepath=str(path))
    source = next(scene_object for scene_object in bpy.context.scene.objects if scene_object.type == "MESH")

    bpy.ops.object.select_all(action="DESELECT")
    source.select_set(True)
    bpy.context.view_layer.objects.active = source
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    for other in list(bpy.context.scene.objects):
        if other != source:
            bpy.data.objects.remove(other)

    weld = bmesh.new()
    weld.from_mesh(source.data)
    bmesh.ops.remove_doubles(weld, verts=weld.verts, dist=1.0e-6)
    weld.to_mesh(source.data)
    weld.free()

    return source


def mesh_arrays(mesh) -> tuple:
    positions = np.empty(len(mesh.vertices) * 3, np.float64)
    edges = np.empty(len(mesh.edges) * 2, np.int64)

    mesh.vertices.foreach_get("co", positions)
    mesh.edges.foreach_get("vertices", edges)

    return positions.reshape(-1, 3), edges.reshape(-1, 2)


def vertex_colours(mesh) -> np.ndarray:
    """Source base colour under each vertex, as displayed (sRGB values)."""
    material = mesh.materials[0]
    image = next(node.image for node in material.node_tree.nodes if node.type == "TEX_IMAGE" and node.image
                 and node.image.colorspace_settings.name == "sRGB")
    small = image.copy()
    small.scale(2048, 2048)
    pixels = np.empty(2048 * 2048 * 4, np.float32)
    small.pixels.foreach_get(pixels)
    pixels = pixels.reshape(2048, 2048, 4)
    bpy.data.images.remove(small)

    loop_vertices = np.empty(len(mesh.loops), np.int64)
    loop_uvs = np.empty(len(mesh.loops) * 2, np.float64)
    mesh.loops.foreach_get("vertex_index", loop_vertices)
    mesh.uv_layers[0].data.foreach_get("uv", loop_uvs)
    loop_uvs = loop_uvs.reshape(-1, 2)

    vertex_uvs = np.zeros((len(mesh.vertices), 2))
    vertex_uvs[loop_vertices] = loop_uvs
    columns = np.clip((vertex_uvs[:, 0] % 1.0) * 2048, 0, 2047).astype(int)
    rows = np.clip((vertex_uvs[:, 1] % 1.0) * 2048, 0, 2047).astype(int)

    return pixels[rows, columns, :3].astype(np.float64)


def hue_saturation_value(colours: np.ndarray) -> tuple:
    """Hue in degrees, saturation and value of display (sRGB) colours."""
    display = np.clip(colours, 0.0, 1.0)
    high, low = display.max(1), display.min(1)
    spread = np.maximum(high - low, 1.0e-6)
    red, green, blue = display[:, 0], display[:, 1], display[:, 2]
    hue = np.where(high == red, ((green - blue) / spread) % 6.0, np.where(high == green, (blue - red) / spread + 2.0, (red - green) / spread + 4.0))

    return hue * 60.0, np.where(high > 0.0, (high - low) / np.maximum(high, 1.0e-6), 0.0), high


def surface_distances(positions: np.ndarray, edges: np.ndarray, start: int) -> np.ndarray:
    """Distance over the mesh edges from one vertex to every other (inf where the mesh is not connected)."""
    lengths = np.linalg.norm(positions[edges[:, 0]] - positions[edges[:, 1]], axis=1)
    neighbours = [[] for _ in range(len(positions))]

    for (first, second), length in zip(edges.tolist(), lengths.tolist()):
        neighbours[first].append((second, length))
        neighbours[second].append((first, length))

    distances = [math.inf] * len(positions)
    distances[start] = 0.0
    queue = [(0.0, start)]

    while queue:
        distance, vertex = heapq.heappop(queue)

        if distance > distances[vertex]:
            continue

        for other, length in neighbours[vertex]:
            if distance + length < distances[other]:
                distances[other] = distance + length
                heapq.heappush(queue, (distance + length, other))

    return np.array(distances)


def farthest(distances: np.ndarray) -> int:
    return int(np.argmax(np.where(np.isfinite(distances), distances, -1.0)))


def skin_distances(positions: np.ndarray, edges: np.ndarray, is_skin: np.ndarray) -> np.ndarray:
    """Distance from the tail tip over the scaled skin only. The flame crest is left out of the walk: its tongues
    touch the next coil of the S and would be a shortcut from the neck to the back."""
    skin_edges = edges[is_skin[edges[:, 0]] & is_skin[edges[:, 1]]]
    candidates = np.flatnonzero(is_skin)
    distances = surface_distances(positions, skin_edges, int(candidates[0]))

    for candidate in candidates[::997]:  # the first vertex may sit on a small island of skin
        if np.isfinite(distances).sum() > is_skin.sum() * 0.5:
            break

        distances = surface_distances(positions, skin_edges, int(candidate))

    first_end = farthest(distances)
    second_end = farthest(surface_distances(positions, skin_edges, first_end))
    span = np.ptp(positions, axis=0).max()
    crowd = [int((np.linalg.norm(positions - positions[end], axis=1) < span * 0.08).sum()) for end in (first_end, second_end)]
    tail_tip = first_end if crowd[0] < crowd[1] else second_end  # the two ends are the farthest pair; the tail is the thin one

    return surface_distances(positions, skin_edges, tail_tip)


def spread_to_unreached(positions: np.ndarray, edges: np.ndarray, distances: np.ndarray) -> np.ndarray:
    """Crest and unpainted vertices take the distance of the skin vertex nearest to them over the surface."""
    lengths = np.linalg.norm(positions[edges[:, 0]] - positions[edges[:, 1]], axis=1)
    neighbours = [[] for _ in range(len(positions))]

    for (first, second), length in zip(edges.tolist(), lengths.tolist()):
        neighbours[first].append((second, length))
        neighbours[second].append((first, length))

    reached = np.flatnonzero(np.isfinite(distances))
    labels = distances.copy()
    walked = np.where(np.isfinite(distances), 0.0, np.inf).tolist()
    queue = [(0.0, int(vertex)) for vertex in reached]

    while queue:
        distance, vertex = heapq.heappop(queue)

        if distance > walked[vertex]:
            continue

        for other, length in neighbours[vertex]:
            if distance + length < walked[other]:
                walked[other] = distance + length
                labels[other] = labels[vertex]
                heapq.heappush(queue, (distance + length, other))

    return fill_unreached(positions, labels)


def fill_unreached(positions: np.ndarray, distances: np.ndarray) -> np.ndarray:
    reached = np.flatnonzero(np.isfinite(distances))
    tree = KDTree(len(reached))

    for slot, vertex in enumerate(reached):
        tree.insert(positions[vertex], slot)

    tree.balance()
    filled = distances.copy()

    for vertex in np.flatnonzero(~np.isfinite(distances)):
        filled[vertex] = distances[reached[tree.find(positions[vertex])[1]]]

    return filled


def smoothed(values: np.ndarray, window: int) -> np.ndarray:
    kernel = np.ones(window) / window
    padded = np.pad(values, [(window // 2, window // 2)] + [(0, 0)] * (values.ndim - 1), mode="edge")

    if values.ndim == 1:
        return np.convolve(padded, kernel, mode="valid")

    return np.stack([np.convolve(padded[:, axis], kernel, mode="valid") for axis in range(values.shape[1])], axis=1)


def unit(vectors: np.ndarray) -> np.ndarray:
    return vectors / np.maximum(np.linalg.norm(vectors, axis=1, keepdims=True), 1.0e-12)


def frame_means(frames: np.ndarray, values: np.ndarray, crowd_needed: int) -> np.ndarray:
    """Mean of `values` per spine frame; frames with too few members take it from their neighbours."""
    crowd = np.bincount(frames, minlength=SPINE_FRAMES)
    known = np.flatnonzero(crowd > crowd_needed)
    means = np.stack([np.bincount(frames, values[:, axis], SPINE_FRAMES) for axis in range(values.shape[1])], axis=1)
    means = means[known] / crowd[known, None]

    return np.stack([np.interp(np.arange(SPINE_FRAMES), known, means[:, axis]) for axis in range(values.shape[1])], axis=1)


def frame_percentile(frames: np.ndarray, values: np.ndarray, percentile: float) -> np.ndarray:
    """One percentile of `values` per spine frame, smoothed along the spine."""
    order = np.argsort(frames, kind="stable")
    cuts = np.searchsorted(frames[order], np.arange(SPINE_FRAMES + 1))
    results = np.full(SPINE_FRAMES, np.nan)

    for frame in range(SPINE_FRAMES):
        members = values[order[cuts[frame]:cuts[frame + 1]]]

        if len(members) > 30:
            results[frame] = np.percentile(members, percentile)

    known = np.flatnonzero(~np.isnan(results))

    return smoothed(np.interp(np.arange(SPINE_FRAMES), known, results[known]), 7)


class Spine:
    """Centre line of the serpent, tail tip to snout: SPINE_FRAMES frames, one per equal step of the distance walked
    over the skin from the tail tip. Each frame has a centre, a heading (toward the head), a back (toward the flame
    crest) and a side, and its place in metres along the line."""

    def __init__(self, positions: np.ndarray, distances: np.ndarray, is_skin: np.ndarray, is_flame: np.ndarray) -> None:
        self.where = distances / distances.max() * SPINE_FRAMES - 0.5  # fractional frame of every vertex
        self.frames = np.clip(np.rint(self.where).astype(int), 0, SPINE_FRAMES - 1)
        self.tail_frame, self.head_frame = int(TAIL_TIP_SHARE * SPINE_FRAMES), int((1.0 - HEAD_SHARE) * SPINE_FRAMES)
        centres = frame_means(self.frames[is_skin], positions[is_skin], 20)
        centres = self._with_straight_ends(centres, positions, is_skin)
        self.centres = smoothed(centres, 9)
        self.heading = unit(np.gradient(self.centres, axis=0))
        crest = smoothed(frame_means(self.frames[is_flame], (positions - self.centres[self.frames])[is_flame], 15), 31)
        self.back = unit(crest - self.heading * np.einsum("ij,ij->i", crest, self.heading)[:, None])
        self.side = np.cross(self.back, self.heading)
        self.places = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(self.centres, axis=0), axis=1))])

    def _with_straight_ends(self, centres: np.ndarray, positions: np.ndarray, is_skin: np.ndarray) -> np.ndarray:
        """Head and tail tip are not tubes (jaws, horns, a point): there the line runs straight to the end."""
        snout = positions[is_skin & (self.frames >= SPINE_FRAMES - 4)].mean(0)
        tip = positions[is_skin & (self.frames <= 1)].mean(0)
        snout[2] = centres[self.head_frame][2]  # the skull is level in the source; the open jaw must not tilt it
        head_share = np.linspace(0.0, 1.0, SPINE_FRAMES - self.head_frame)[:, None]
        tail_share = np.linspace(1.0, 0.0, self.tail_frame + 1)[:, None]
        straightened = centres.copy()
        straightened[self.head_frame:] = centres[self.head_frame] * (1.0 - head_share) + snout * head_share
        straightened[:self.tail_frame + 1] = centres[self.tail_frame] * (1.0 - tail_share) + tip * tail_share

        return straightened

    def _seen_from(self, positions: np.ndarray, frames: np.ndarray) -> np.ndarray:
        offsets = positions - self.centres[frames]

        return np.stack([
            np.einsum("ij,ij->i", offsets, self.side[frames]),
            self.places[frames] + np.einsum("ij,ij->i", offsets, self.heading[frames]),
            np.einsum("ij,ij->i", offsets, self.back[frames]),
        ], axis=1)

    def unrolled(self, positions: np.ndarray) -> np.ndarray:
        """(side, place along the line, toward the back) of every vertex: where it sits as seen from its two nearest
        frames, blended. This is the body straightened, each cross-section carried rigidly."""
        low = np.clip(np.floor(self.where).astype(int), 0, SPINE_FRAMES - 2)
        blend = np.clip(self.where - low, 0.0, 1.0)[:, None]

        return self._seen_from(positions, low) * (1.0 - blend) + self._seen_from(positions, low + 1) * blend


def unroll(source) -> dict:
    """Straighten the S: every vertex keeps its place around the spine and moves to a straight spine."""
    mesh = source.data
    positions, edges = mesh_arrays(mesh)
    colours = vertex_colours(mesh)
    hue, saturation, value = hue_saturation_value(colours)
    is_grey = (saturation < GREY_SATURATION) & (value > GREY_VALUE[0]) & (value < GREY_VALUE[1])
    is_flame = (hue > FLAME_HUE[0]) & (hue < FLAME_HUE[1]) & (saturation > 0.5) & (value > 0.5)
    is_fire = (value > 0.5) & (saturation > 0.5) & ((hue < FLAME_HUE[1]) | (hue > 340.0))  # red tips too
    walked = skin_distances(positions, edges, ~is_fire)
    is_skin = np.isfinite(walked)
    spine = Spine(positions, spread_to_unreached(positions, edges, walked), is_skin, is_fire)
    local = spine.unrolled(positions)
    side, places, back, frames = local[:, 0], local[:, 1], local[:, 2], spine.frames
    radial = np.hypot(side, back)
    radius = frame_percentile(frames[is_skin], radial[is_skin], BODY_PERCENTILE)
    belly = -frame_percentile(frames[is_skin], back[is_skin], 4.0)
    radius[spine.head_frame:] = radius[spine.head_frame]
    belly[spine.head_frame:] = belly[spine.head_frame]

    snout, tail_tip = np.percentile(places, 99.9), np.percentile(places, 0.1)
    head_joint = spine.places[spine.head_frame]
    scale = LENGTH / (snout - tail_tip)
    behind = (head_joint - places) * scale
    is_bright = value > GREY_VALUE[0]
    sticks_out = (radial > CREST_START * radius[frames]) & (back > 0.3 * radius[frames]) & is_bright
    on_head_top = is_flame & (back > 0.55 * radius[frames]) & (behind > -HEAD_FIRE_AHEAD)
    is_crest = np.where(behind > 0.0, sticks_out, on_head_top)
    height = np.clip((radial - radius[frames]) * scale / CREST_HEIGHT, 0.0, 1.0)
    floor = np.interp(spine.where, np.arange(SPINE_FRAMES), belly)
    straight = np.stack([side * scale, behind, (back + floor) * scale], axis=1)
    stretch = np.linalg.norm(straight[edges[:, 0]] - straight[edges[:, 1]], axis=1) / np.maximum(
        np.linalg.norm(positions[edges[:, 0]] - positions[edges[:, 1]], axis=1) * scale, 1.0e-9)
    print(f"SPINE {is_skin.mean():.2f} of the vertices are skin, {spine.places[-1]:.3f} long, scale {scale:.3f}, "
          f"edge stretch 99% {np.percentile(stretch, 99):.2f} 99.9% {np.percentile(stretch, 99.9):.2f} max {stretch.max():.1f}")

    lengths = np.linalg.norm(straight[edges[:, 0]] - straight[edges[:, 1]], axis=1)
    bridges = edges[(stretch > BRIDGE_STRETCH) & (lengths > BRIDGE_LENGTH)]

    mesh.vertices.foreach_set("co", straight.ravel())
    mesh.update()
    remove_bridges(mesh, bridges, (behind > 0.5) & ((radial - radius[frames]) * scale > CREST_REACH))

    return {
        "tube_behind": (head_joint - spine.places[::-1]) * scale, "tube_height": belly[::-1] * scale, "bridge_edges": int(len(bridges)),
        "positions": straight, "colours": colours, "is_grey": is_grey, "is_flame": is_flame, "is_crest": is_crest, "height": height,
        "length": float((snout - tail_tip) * scale), "body_length": float((head_joint - tail_tip) * scale), "head_length": float((snout - head_joint) * scale),
        "scale": float(scale),
    }


def remove_bridges(mesh, bridges: np.ndarray, is_stray: np.ndarray) -> None:
    """Flame tongues that touch the next coil of the S are fused to it in the source: once the body is straight
    those faces span metres, and the half of the tongue that went with the wrong coil stands far off the body
    (`is_stray`). They go; the vertices stay, so every per-vertex array still lines up."""
    keys = {tuple(sorted(edge)) for edge in bridges.tolist()}
    edit = bmesh.new()
    edit.from_mesh(mesh)
    doomed = [face for face in edit.faces
              if any(tuple(sorted((edge.verts[0].index, edge.verts[1].index))) in keys for edge in face.edges)
              or any(is_stray[vertex.index] for vertex in face.verts)]
    bmesh.ops.delete(edit, geom=doomed, context="FACES_ONLY")
    edit.to_mesh(mesh)
    edit.free()


def repaint_grey(source, surface: dict) -> None:
    """Unpainted grey of the source colour is replaced, vertex by vertex, by the nearest painted surface of the
    same kind (crest takes flame colour from the other face of the sheet; body takes scales or belly)."""
    mesh = source.data
    positions = surface["positions"]
    count = len(mesh.vertices)

    assert count == len(positions)

    grey = surface["is_grey"].copy()
    edges = mesh_arrays(mesh)[1]

    for _ in range(2):  # the blurred rim of each patch is grey mixed into colour
        touched = np.zeros(count, bool)
        touched[edges[grey[edges[:, 0]], 1]] = True
        touched[edges[grey[edges[:, 1]], 0]] = True
        grey |= touched

    fixed = surface["colours"].copy()
    pools = {True: np.flatnonzero(~grey & surface["is_flame"]), False: np.flatnonzero(~grey & ~surface["is_flame"])}

    for is_crest, pool in pools.items():
        tree = KDTree(len(pool))

        for slot, vertex in enumerate(pool):
            tree.insert(positions[vertex], slot)

        tree.balance()

        for vertex in np.flatnonzero(grey & (surface["is_crest"] == is_crest)):
            found = tree.find_n(positions[vertex], FILL_NEIGHBOURS)
            weights = np.array([1.0 / (distance + 1.0e-4) for _, _, distance in found])
            fixed[vertex] = (surface["colours"][pool[[slot for _, slot, _ in found]]] * weights[:, None]).sum(0) / weights.sum()

    fix_layer = mesh.color_attributes.new("fix", "FLOAT_COLOR", "POINT")
    linear = np.where(fixed <= 0.04045, fixed / 12.92, ((fixed + 0.055) / 1.055) ** 2.4)
    fix_layer.data.foreach_set("color", np.concatenate([linear, grey[:, None].astype(float)], axis=1).ravel())
    mesh.color_attributes.active_color = fix_layer
    surface["grey_share"] = float(grey.mean())


def build_paint_material(source):
    """Emission = source colour, or the repaint where the vertex is marked grey (alpha of the `fix` attribute)."""
    original = source.data.materials[0]
    material = bpy.data.materials.new("BoitataPaint")
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    nodes.clear()
    source_image = next(node.image for node in original.node_tree.nodes if node.type == "TEX_IMAGE" and node.image.colorspace_settings.name == "sRGB")
    texture = nodes.new("ShaderNodeTexImage")
    fix = nodes.new("ShaderNodeAttribute")
    blend = nodes.new("ShaderNodeMix")
    emission = nodes.new("ShaderNodeEmission")
    output = nodes.new("ShaderNodeOutputMaterial")

    texture.image = source_image
    fix.attribute_name = "fix"
    blend.data_type = "RGBA"
    links.new(fix.outputs["Alpha"], blend.inputs[0])
    links.new(texture.outputs["Color"], blend.inputs[6])
    links.new(fix.outputs["Color"], blend.inputs[7])
    links.new(blend.outputs[2], emission.inputs["Color"])
    links.new(emission.outputs[0], output.inputs["Surface"])

    return material


def build_game_mesh(source, surface: dict):
    """Decimated copy of the unrolled serpent with the crest as a second surface and fresh UVs."""
    bpy.ops.object.select_all(action="DESELECT")
    source.select_set(True)
    bpy.context.view_layer.objects.active = source
    bpy.ops.object.duplicate()
    game = bpy.context.view_layer.objects.active
    game.name = "Boitata"
    game.data.name = "Boitata"

    while game.data.uv_layers:
        game.data.uv_layers.remove(game.data.uv_layers[0])

    game.data.color_attributes.remove(game.data.color_attributes["fix"])
    triangles = sum(len(polygon.vertices) - 2 for polygon in game.data.polygons)
    decimate = game.modifiers.new("Decimate", "DECIMATE")
    decimate.ratio = TRIANGLES / triangles
    bpy.ops.object.modifier_apply(modifier=decimate.name)
    bpy.ops.object.shade_smooth()
    surface["shards_removed"] = clean(game.data)

    tree = KDTree(len(surface["positions"]))

    for vertex, position in enumerate(surface["positions"]):
        tree.insert(position, vertex)

    tree.balance()
    nearest = [tree.find(vertex.co)[1] for vertex in game.data.vertices]
    is_crest = surface["is_crest"][nearest]
    height = surface["height"][nearest]

    body_material = bpy.data.materials.new("M_BoitataBody")
    crest_material = bpy.data.materials.new("M_BoitataCrest")
    game.data.materials.clear()
    game.data.materials.append(body_material)
    game.data.materials.append(crest_material)

    for polygon in game.data.polygons:
        polygon.material_index = int(sum(is_crest[vertex] for vertex in polygon.vertices) * 2 > len(polygon.vertices))

    surface["loft"] = loft_body(game.data, surface)
    on_crest = np.zeros(len(game.data.vertices), dtype=bool)

    for polygon in game.data.polygons:
        on_crest[list(polygon.vertices)] |= polygon.material_index == 1

    height = np.where(on_crest, surface["height"][[tree.find(vertex.co)[1] for vertex in game.data.vertices]], 0.0)
    unwrap(game, surface)

    flame_layer = game.data.uv_layers.new(name="flame")
    game.data.uv_layers.active = game.data.uv_layers[0]

    for loop in game.data.loops:
        along = game.data.vertices[loop.vertex_index].co.y / surface["body_length"]
        # glTF flips V on export
        flame_layer.data[loop.index].uv = (height[loop.vertex_index], 1.0 - min(max(along, 0.0), 1.0))

    surface["triangles"] = {
        "body": sum(1 for polygon in game.data.polygons if polygon.material_index == 0),
        "crest": sum(1 for polygon in game.data.polygons if polygon.material_index == 1),
    }

    return game


class Tube:
    """Radius of the body skin by place along the spine and angle around it (0 = back, half a turn = belly),
    measured on the straightened source and cleaned: the middle value of each cell, shreds clamped to the ring,
    empty cells (holes in the source) filled from their neighbours, then smoothed."""

    def __init__(self, surface: dict) -> None:
        positions = surface["positions"]
        is_skin = ~surface["is_crest"] & ~surface["is_flame"] & (positions[:, 1] > NECK_CUT - NECK_BLEND - 0.3)
        skin = positions[is_skin]

        self.behind, self.heights = surface["tube_behind"], surface["tube_height"]
        self.start = NECK_CUT - NECK_BLEND
        self.rings = int(math.ceil((surface["body_length"] - self.start) / RING_SPACING)) + 1
        self.end = self.start + (self.rings - 1) * RING_SPACING

        radius, turn = self.around(skin)
        ring = np.clip(np.rint((skin[:, 1] - self.start) / RING_SPACING).astype(int), 0, self.rings - 1)
        side = np.floor(turn * RING_SIDES).astype(int) % RING_SIDES
        cell = ring * RING_SIDES + side
        order = np.argsort(cell, kind="stable")
        starts = np.searchsorted(cell[order], np.arange(self.rings * RING_SIDES + 1))
        field = np.full(self.rings * RING_SIDES, np.nan)

        for index in np.flatnonzero(starts[1:] > starts[:-1]):
            field[index] = np.median(radius[order[starts[index]:starts[index + 1]]])

        field = field.reshape(self.rings, RING_SIDES)
        covered = (~np.isnan(field)).mean(axis=1) >= RING_COVER
        places = np.arange(self.rings)
        middle = np.interp(places, places[covered], np.nanmedian(field[covered], axis=1))
        middle = smoothed(self._running_median(middle, PROFILE_RINGS), PROFILE_RINGS // 2)[:self.rings]
        field[~covered] = np.nan
        field = np.clip(field, middle[:, None] * RADIUS_SLACK[0], middle[:, None] * RADIUS_SLACK[1])
        self.holes_filled = int(np.isnan(field).sum())
        self.rings_rebuilt = int((~covered).sum())
        self.field = self._smoothed(self._filled(field))

        ring_behind = self.start + places * RING_SPACING
        belly = (self.field[:, 0] + self.field[:, -1]) * 0.5
        ramp = np.clip((ring_behind - self.start) / LIFT_RAMP, 0.0, 1.0)
        self.lift_behind = ring_behind
        self.lift = (smoothed(belly, 9)[:self.rings] - np.interp(ring_behind, self.behind, self.heights)) * ramp * ramp * (3.0 - 2.0 * ramp)

    def lift_at(self, behind: np.ndarray) -> np.ndarray:
        """How far up the tube (and what stands on it) moves at each place so that its belly lies on the ground."""
        return np.interp(behind, self.lift_behind, self.lift, left=0.0)

    def around(self, points: np.ndarray) -> tuple:
        """Distance from the spine and turn around it (0..1, 0.5 = straight up) of each point."""
        centre = np.interp(points[:, 1], self.behind, self.heights)
        radius = np.hypot(points[:, 0], points[:, 2] - centre)
        turn = np.arctan2(points[:, 0], points[:, 2] - centre) / math.tau + 0.5

        return radius, turn

    def radius_at(self, points: np.ndarray) -> np.ndarray:
        """Radius of the tube surface on the ray from the spine through each point."""
        _, turn = self.around(points)
        along = np.clip((points[:, 1] - self.start) / RING_SPACING, 0.0, self.rings - 1.001)
        across = turn * RING_SIDES - 0.5
        ring, side = np.floor(along).astype(int), np.floor(across).astype(int)
        ring_share, side_share = along - ring, across - side
        near, far = side % RING_SIDES, (side + 1) % RING_SIDES
        low = self.field[ring, near] * (1.0 - side_share) + self.field[ring, far] * side_share
        high = self.field[ring + 1, near] * (1.0 - side_share) + self.field[ring + 1, far] * side_share

        return (low * (1.0 - ring_share) + high * ring_share) * self.hidden_share(points[:, 1])

    @staticmethod
    def hidden_share(behind: np.ndarray) -> np.ndarray:
        """1 from the neck cut back; TUBE_INSIDE_HEAD ahead of the blend, where the head mesh covers the tube."""
        share = np.clip((behind - (NECK_CUT - NECK_BLEND)) / NECK_BLEND, 0.0, 1.0)

        return TUBE_INSIDE_HEAD + (1.0 - TUBE_INSIDE_HEAD) * share * share * (3.0 - 2.0 * share)

    @staticmethod
    def _running_median(values: np.ndarray, window: int) -> np.ndarray:
        padded = np.pad(values, window // 2, mode="edge")

        return np.median(np.lib.stride_tricks.sliding_window_view(padded, window), axis=1)

    @staticmethod
    def _neighbours(field: np.ndarray) -> list:
        ahead = np.vstack([field[:1], field[:-1]])
        behind = np.vstack([field[1:], field[-1:]])

        return [ahead, behind, np.roll(field, 1, axis=1), np.roll(field, -1, axis=1)]

    def _filled(self, field: np.ndarray) -> np.ndarray:
        while np.isnan(field).any():
            around = np.stack(self._neighbours(field))
            known = ~np.isnan(around)
            mean = np.where(known, around, 0.0).sum(axis=0) / np.maximum(known.sum(axis=0), 1)
            field = np.where(np.isnan(field) & known.any(axis=0), mean, field)

        return field

    def _smoothed(self, field: np.ndarray) -> np.ndarray:
        for _ in range(2):
            field = (field * 2.0 + sum(self._neighbours(field))) / 6.0

        return field

    def ring_points(self) -> np.ndarray:
        """Vertices of the tube: rings x sides x 3, the first side on the belly seam."""
        behind = self.start + np.arange(self.rings) * RING_SPACING
        turn = (np.arange(RING_SIDES) + 0.5) / RING_SIDES
        angle = (turn - 0.5) * math.tau
        radius = self.field * self.hidden_share(behind)[:, None]
        centre = np.interp(behind, self.behind, self.heights)

        return np.stack([
            radius * np.sin(angle)[None, :],
            np.repeat(behind[:, None], RING_SIDES, axis=1),
            (centre + self.lift)[:, None] + radius * np.cos(angle)[None, :],
        ], axis=2)


def loft_body(mesh, surface: dict) -> dict:
    """Swaps the torn body skin behind the neck cut for the closed Tube, tapers the neck of the head mesh onto it,
    sinks the roots of the crest into it and drops the crest pieces left attached to nothing."""
    tube = Tube(surface)
    edit = bmesh.new()
    edit.from_mesh(mesh)

    body = [face for face in edit.faces if face.material_index == 0 and any(vertex.co.y > NECK_CUT for vertex in face.verts)]
    bmesh.ops.delete(edit, geom=body, context="FACES")
    edit.verts.ensure_lookup_table()
    edit.verts.index_update()

    places = np.array([vertex.co[:] for vertex in edit.verts])
    radius, _ = tube.around(places)
    wanted = tube.radius_at(places)
    is_low = (radius - wanted < FLAT_CREST) & (places[:, 1] > NECK_CUT)
    painted = [face for face in edit.faces if face.material_index == 1 and all(is_low[vertex.index] for vertex in face.verts)]
    bmesh.ops.delete(edit, geom=painted, context="FACES_ONLY")
    on_crest = np.array([any(face.material_index == 1 for face in vertex.link_faces) for vertex in edit.verts])
    behind_blend = np.clip((places[:, 1] - (NECK_CUT - NECK_BLEND)) / NECK_BLEND, 0.0, 1.0)
    neck_pull = np.where(on_crest, 0.0, behind_blend * behind_blend * (3.0 - 2.0 * behind_blend))
    is_root = on_crest & (places[:, 1] > NECK_CUT - NECK_BLEND) & (radius - wanted < ROOT_REACH)
    target = np.where(is_root, wanted - ROOT_SINK, radius + (wanted - radius) * neck_pull)
    centre = np.interp(places[:, 1], tube.behind, tube.heights)
    grow = target / np.maximum(radius, 1.0e-6)

    lift = tube.lift_at(places[:, 1])

    for vertex, share, middle, rise in zip(edit.verts, grow.tolist(), centre.tolist(), lift.tolist()):
        vertex.co.x *= share
        vertex.co.z = middle + (vertex.co.z - middle) * share + rise

    crest = [face for face in edit.faces if face.material_index == 1]
    rooted = set(np.flatnonzero(is_root | (places[:, 1] <= NECK_CUT)).tolist())
    islands = islands_of(edit, crest)
    best = max((island for island in islands if min(vertex.co.y for face in island for vertex in face.verts) > HEAD_CREST_END), key=len)
    adrift = [face for island in islands
              if len(island) < CREST_ISLAND_FACES or not any(vertex.index in rooted for face in island for vertex in face.verts)
              or (island is not best and max(vertex.co.y for face in island for vertex in face.verts) > HEAD_CREST_END)
              for face in island]
    bmesh.ops.delete(edit, geom=adrift, context="FACES")

    open_edges = [edge for edge in edit.edges if len(edge.link_faces) == 1 and edge.link_faces[0].material_index == 1]
    patched = bmesh.ops.holes_fill(edit, edges=open_edges, sides=CREST_HOLE_SIDES)["faces"]

    for face in patched:
        face.material_index = 1
        face.smooth = True

    rings = tube.ring_points()
    grid = [[edit.verts.new(point) for point in ring] for ring in rings.tolist()]
    front = edit.verts.new(np.mean(rings[0], axis=0).tolist())
    tip = edit.verts.new((np.mean(rings[-1], axis=0) + np.array([0.0, RING_SPACING, 0.0])).tolist())
    skin = []

    for ring in range(tube.rings - 1):
        for side in range(RING_SIDES):
            after = (side + 1) % RING_SIDES
            skin.append(edit.faces.new((grid[ring][side], grid[ring][after], grid[ring + 1][after], grid[ring + 1][side])))

    for side in range(RING_SIDES):
        after = (side + 1) % RING_SIDES
        skin.append(edit.faces.new((front, grid[0][after], grid[0][side])))
        skin.append(edit.faces.new((tip, grid[-1][side], grid[-1][after])))

    for face in skin:
        face.material_index = 0
        face.smooth = True

    bmesh.ops.recalc_face_normals(edit, faces=skin)
    bmesh.ops.triangulate(edit, faces=[face for face in edit.faces if len(face.verts) > 3])
    bmesh.ops.delete(edit, geom=[vertex for vertex in edit.verts if not vertex.link_faces], context="VERTS")
    edit.to_mesh(mesh)
    edit.free()

    surface["tube_height"] = surface["tube_height"] + tube.lift_at(surface["tube_behind"])
    surface["back"] = (rings[:, RING_SIDES // 2, 1], rings[:, RING_SIDES // 2, 2])

    return {"rings": tube.rings, "sides": RING_SIDES, "holes_filled": tube.holes_filled, "rings_rebuilt": tube.rings_rebuilt,
            "crest_faces_painted_on_skin": len(painted), "crest_faces_adrift": len(adrift), "crest_holes_patched": len(patched)}


def islands_of(edit, faces=None) -> list:
    """Groups of faces joined by edges."""
    unseen = set(edit.faces if faces is None else faces)
    islands = []

    while unseen:
        island = [unseen.pop()]

        for face in island:  # grows while it is walked
            for edge in face.edges:
                fresh = [other for other in edge.link_faces if other in unseen]
                unseen.difference_update(fresh)
                island.extend(fresh)

        islands.append(island)

    return islands


def clean(mesh) -> int:
    """Asset QA cleanup of the decimated mesh: collapsed faces dissolved, the shards of flame left floating where
    a bridge between coils was cut deleted, loose vertices and edges gone. Returns the faces deleted as shards."""
    edit = bmesh.new()
    edit.from_mesh(mesh)
    bmesh.ops.dissolve_degenerate(edit, dist=1.0e-4, edges=edit.edges)
    shards = [face for island in islands_of(edit) if len(island) < SHARD_FACES for face in island]
    bmesh.ops.delete(edit, geom=shards, context="FACES")
    bmesh.ops.delete(edit, geom=[vertex for vertex in edit.verts if not vertex.link_faces], context="VERTS")
    edit.to_mesh(mesh)
    edit.free()

    return len(shards)


def quality_of(game, body_length: float) -> dict:
    """The numbers of the asset QA checklist, for the sidecar: what the game mesh is, and what is wrong with it."""
    mesh = game.data
    edit = bmesh.new()
    edit.from_mesh(mesh)
    uv_layer = edit.loops.layers.uv[0]
    uvs = np.array([loop[uv_layer].uv[:] for face in edit.faces for loop in face.loops])
    uv_areas = [abs(sum(first[uv_layer].uv.cross(second[uv_layer].uv) for first, second in zip(face.loops, face.loops[1:] + face.loops[:1])))
                for face in edit.faces]
    influences = [sum(1 for group in vertex.groups if group.weight > 0.0) for vertex in mesh.vertices]
    weights = [sum(group.weight for group in vertex.groups) for vertex in mesh.vertices]
    report = {
        "vertices": len(edit.verts), "triangles": sum(len(face.verts) - 2 for face in edit.faces),
        "islands": len(islands_of(edit)),
        "degenerate_faces": sum(1 for face in edit.faces if face.calc_area() < 1.0e-9),
        "nonmanifold_edges": sum(1 for edge in edit.edges if len(edge.link_faces) > 2),
        "boundary_edges": sum(1 for edge in edit.edges if len(edge.link_faces) == 1),
        "flipped_neighbour_edges": sum(1 for edge in edit.edges if len(edge.link_faces) == 2 and not edge.is_contiguous),
        "zero_area_uv_faces": sum(1 for area in uv_areas if area < 1.0e-12),
        "uv_range": [round(float(uvs.min()), 3), round(float(uvs.max()), 3)],
        "max_influences": max(influences), "unweighted_vertices": sum(1 for count in influences if count == 0),
        "weight_sum_range": [round(min(weights), 3), round(max(weights), 3)],
        "materials": len(mesh.materials), "uv_maps": len(mesh.uv_layers),
        "tube_texels_per_metre_along": round(TEXTURE_SIZE * (1.0 - 2.0 * TUBE_GUTTER) * TUBE_STRIPS / body_length),
        "scale_applied": all(abs(value - 1.0) < 1.0e-6 for value in game.scale),
    }
    edit.free()

    return report


def spread_crest(game, surface: dict) -> None:
    """The crest of the source is whole on one stretch of the back and torn on the rest: that stretch, already painted,
    is repeated along the back (every other copy mirrored), following its height and shrinking towards the tail."""
    edit = bmesh.new()
    edit.from_mesh(game.data)
    flame = edit.loops.layers.uv["flame"]
    back_at = lambda behind: float(np.interp(behind, *surface["back"]))
    best = [face for face in edit.faces if face.material_index == 1 and min(vertex.co.y for vertex in face.verts) > HEAD_CREST_END]
    first, last = (pick(vertex.co.y for face in best for vertex in face.verts) for pick in (min, max))

    for index, (start, end, share) in enumerate(CREST_COPIES):
        parts = bmesh.ops.duplicate(edit, geom=best)["geom"]

        for vertex in (part for part in parts if isinstance(part, bmesh.types.BMVert)):
            behind = start + (vertex.co.y - first) / (last - first) * (end - start)
            vertex.co = (vertex.co.x * share * (-1.0) ** (index + 1), behind, back_at(behind) + (vertex.co.z - back_at(vertex.co.y)) * share)

        for loop in (loop for part in parts if isinstance(part, bmesh.types.BMFace) for loop in part.loops):
            loop[flame].uv = (loop[flame].uv[0] * share, 1.0 - loop.vert.co.y / surface["body_length"])

    edit.to_mesh(game.data)
    edit.free()
    surface["triangles"]["crest"] = sum(1 for polygon in game.data.polygons if polygon.material_index == 1)


def unwrap(game, surface: dict) -> None:
    """The body is a straight tube: it is unrolled around its axis (seam along the belly) into TUBE_STRIPS strips
    side by side on the left of the texture. Head and crest, which are not tubes, get Smart UV on the right."""
    mesh = game.data
    is_tube = [polygon.material_index == 0 and all(mesh.vertices[vertex].co.y > 0.0 for vertex in polygon.vertices)
               for polygon in mesh.polygons]

    bpy.context.tool_settings.mesh_select_mode = (False, False, True)

    for polygon, on_tube in zip(mesh.polygons, is_tube):
        polygon.select = not on_tube

    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")

    layer = mesh.uv_layers[0].data
    strip_length = surface["body_length"] / TUBE_STRIPS
    strip_width = TUBE_SHARE / TUBE_STRIPS

    for polygon, on_tube in zip(mesh.polygons, is_tube):
        if not on_tube:
            for loop in polygon.loop_indices:
                layer[loop].uv = (TUBE_SHARE + layer[loop].uv[0] * (1.0 - TUBE_SHARE), layer[loop].uv[1])

            continue

        places = [mesh.vertices[vertex].co for vertex in polygon.vertices]
        centres = np.interp([place.y for place in places], surface["tube_behind"], surface["tube_height"])
        turns = [math.atan2(place.x, place.z - centre) / math.tau + 0.5 for place, centre in zip(places, centres)]
        turns = [turn + 1.0 if max(turns) - turn > 0.5 else turn for turn in turns]  # a face across the seam stays whole
        strip = min(int(sum(place.y for place in places) / len(places) / strip_length), TUBE_STRIPS - 1)

        for loop, place, turn in zip(polygon.loop_indices, places, turns):
            layer[loop].uv = (
                (strip + TUBE_GUTTER + turn * (1.0 - 3.0 * TUBE_GUTTER)) * strip_width,
                TUBE_GUTTER + (place.y / strip_length - strip) * (1.0 - 2.0 * TUBE_GUTTER),
            )


def principled_of(material):
    """The material's Principled shader wired to its output (new materials may come without nodes)."""
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    shader = next((node for node in nodes if node.type == "BSDF_PRINCIPLED"), None)

    if shader is None:
        shader = nodes.new("ShaderNodeBsdfPrincipled")
        output = next((node for node in nodes if node.type == "OUTPUT_MATERIAL"), None) or nodes.new("ShaderNodeOutputMaterial")
        links.new(shader.outputs[0], output.inputs["Surface"])

    return shader


def fill_missed(image, fill: tuple) -> None:
    """Texels whose ray found no source surface (the holes the Tube closed) take the colour around them."""
    size = image.size[0]
    pixels = np.array(image.pixels[:], dtype=np.float32).reshape(size, size, 4)
    colour = pixels[:, :, :3]
    known = (np.abs(colour - np.array(fill[:3], dtype=np.float32)).max(axis=2) > 0.004) & (colour.max(axis=2) > 0.002)

    for _ in range(FILL_REACH):
        if known.all():
            break

        shifted = [(np.roll(colour, step, axis=axis), np.roll(known, step, axis=axis)) for axis in (0, 1) for step in (1, -1)]
        total = sum(pixel * seen[:, :, None] for pixel, seen in shifted)
        count = sum(seen.astype(np.float32) for _, seen in shifted)
        fresh = ~known & (count > 0)
        colour[fresh] = (total / np.maximum(count, 1.0)[:, :, None])[fresh]
        known |= fresh

    image.pixels.foreach_set(pixels.ravel())


def box_mean(field: np.ndarray, reach: int) -> np.ndarray:
    """Mean of each cell and its neighbours up to reach away; the columns wrap (they go around the body)."""
    window = reach * 2 + 1

    for axis, mode in ((0, "edge"), (1, "wrap")):
        widths = [(0, 0), (0, 0)]
        widths[axis] = (reach + 1, reach)
        total = np.cumsum(np.pad(field.astype(np.float64), widths, mode=mode), axis=axis)
        ahead, behind = [slice(None)] * 2, [slice(None)] * 2
        ahead[axis], behind[axis] = slice(window, None), slice(None, -window)
        field = (total[tuple(ahead)] - total[tuple(behind)]) / window

    return field


def tube_lookup(body_length: float) -> tuple:
    """The unrolled skin as one grid (rows along the body, columns around it): the texel each cell comes from, and
    the cell each texel of the strips shows. Writing back through it makes both sides of the belly seam agree."""
    size = TEXTURE_SIZE
    strip_texels = size * TUBE_SHARE / TUBE_STRIPS
    columns, rows = int(strip_texels * (1.0 - 3.0 * TUBE_GUTTER)), int(size * (1.0 - 2.0 * TUBE_GUTTER)) * TUBE_STRIPS
    turn, along = (np.arange(columns) + 0.5) / columns, (np.arange(rows) + 0.5) / rows * TUBE_STRIPS
    strip = np.minimum(along.astype(int), TUBE_STRIPS - 1)
    from_x = (strip[:, None] + TUBE_GUTTER + turn[None, :] * (1.0 - 3.0 * TUBE_GUTTER)) * strip_texels
    from_y = np.broadcast_to(((TUBE_GUTTER + (along - strip) * (1.0 - 2.0 * TUBE_GUTTER)) * size)[:, None], from_x.shape)

    across = (np.arange(int(size * TUBE_SHARE)) + 0.5) / strip_texels
    to_strip = np.minimum(across.astype(int), TUBE_STRIPS - 1)
    to_turn = ((across - to_strip - TUBE_GUTTER) / (1.0 - 3.0 * TUBE_GUTTER)) % 1.0
    to_along = ((np.arange(size) + 0.5) / size - TUBE_GUTTER) / (1.0 - 2.0 * TUBE_GUTTER)
    to_row = (to_along[:, None] + to_strip[None, :]) / TUBE_STRIPS * rows

    return (from_y.astype(int), from_x.astype(int), np.clip(to_row.astype(int), 0, rows - 1),
            np.broadcast_to((to_turn * columns).astype(int), to_row.shape), rows / body_length)


def mend_tube(albedo, normal, hit: np.ndarray, body_length: float) -> float:
    """Where the source had no skin (two coils fused, holes) or wore the paint of another coil, the tube takes real
    scales from the other side of the body or from a little farther along it. Returns the share mended."""
    from_y, from_x, to_row, to_column, rows_per_metre = tube_lookup(body_length)
    size = TEXTURE_SIZE
    sheets = [np.array(image.pixels[:], dtype=np.float32).reshape(size, size, 4) for image in (albedo, normal)]
    paint, relief = (sheet[from_y, from_x, :3] for sheet in sheets)
    is_hit = hit[from_y, from_x]
    rows, columns = is_hit.shape
    from_back = np.abs((np.arange(columns) + 0.5) / columns - 0.5)[None, :]
    usual = np.median(paint[is_hit & (np.broadcast_to(from_back, is_hit.shape) > 0.2)], axis=0)
    is_odd = np.abs(paint - usual).max(axis=2) > SKIN_TOLERANCE
    is_patch = box_mean(box_mean(is_odd | ~is_hit, PATCH_TEXELS // 2) > 0.98, PATCH_TEXELS) > 0.001
    is_good = ~(is_patch | (box_mean(~is_hit, 2) > 0.001))
    mended, mended_relief, is_done = paint.copy(), relief.copy(), is_good.copy()

    for shift in MEND_SHIFTS:
        source_rows = np.clip(np.arange(rows) + int(shift * rows_per_metre), 0, rows - 1)

        for step in (-1, 1):  # the other side of the body first
            fits = ~is_done & is_good[source_rows][:, ::step]
            turned = relief[source_rows][:, ::step] * np.array([step, 1.0, 1.0]) + np.array([float(step < 0), 0.0, 0.0])
            mended[fits] = paint[source_rows][:, ::step][fits]
            mended_relief[fits] = turned[fits]
            is_done |= fits

    mended[~is_done], mended_relief[~is_done] = usual, (0.5, 0.5, 1.0)
    keep = np.clip(box_mean(is_good, MEND_FEATHER) * 2.0 - 1.0, 0.0, 1.0) * is_good
    behind = (np.arange(rows) / rows_per_metre)[:, None]
    throat = np.clip((THROAT_FADE[1] - behind) / (THROAT_FADE[1] - THROAT_FADE[0]), 0.0, 1.0) * is_hit
    keep = np.maximum(keep, throat * throat * (3.0 - 2.0 * throat))[:, :, None]
    wobble = 1.0 + 0.35 * np.sin(behind * 5.3) + 0.25 * np.sin(behind * 13.7 + 1.0)
    ember = (np.exp(-np.square(from_back / (ROOT_GLOW_HALF_TURN * wobble))) * np.clip(behind - THROAT_FADE[1], 0.0, 1.0))[:, :, None]
    mended = mended * (1.0 - ember) + np.array(ROOT_GLOW) * ember
    paint = paint * (1.0 - ember) + np.array(ROOT_GLOW) * ember

    for image, sheet, old, new in zip((albedo, normal), sheets, (paint, relief), (mended, mended_relief)):
        sheet[:, :to_row.shape[1], :3] = (old * keep + new * (1.0 - keep))[to_row, to_column]
        image.pixels.foreach_set(sheet.astype(np.float32).ravel())

    return float(1.0 - is_good.mean())


def emission_material(name: str):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    nodes.clear()
    links.new(nodes.new("ShaderNodeEmission").outputs[0], nodes.new("ShaderNodeOutputMaterial").inputs["Surface"])

    return material


def bake_textures(source, game, paint_material, surface: dict) -> dict:
    """Colour (with the repaint) and relief of the full mesh onto the game mesh."""
    scene = bpy.context.scene
    original_material = source.data.materials[0]
    images = {}

    scene.render.engine = "CYCLES"
    scene.cycles.samples = 1
    scene.render.bake.use_selected_to_active = True
    scene.render.bake.cage_extrusion = BAKE_CAGE
    scene.render.bake.max_ray_distance = BAKE_REACH
    bpy.ops.object.select_all(action="DESELECT")
    source.select_set(True)
    game.select_set(True)
    bpy.context.view_layer.objects.active = game

    for polygon in source.data.polygons:
        polygon.use_smooth = True

    hit_material = emission_material("M_Hit")

    for name, bake_type, colour_space, fill, high_material in (
        ("boitata_hit", "EMIT", "Non-Color", (0.0, 0.0, 0.0, 1.0), hit_material),
        ("boitata_albedo", "EMIT", "sRGB", (0.05, 0.03, 0.03, 1.0), paint_material),
        ("boitata_normal", "NORMAL", "Non-Color", (0.5, 0.5, 1.0, 1.0), original_material),
    ):
        image = bpy.data.images.new(name, TEXTURE_SIZE, TEXTURE_SIZE, alpha=False)
        image.colorspace_settings.name = colour_space
        image.generated_color = fill
        source.data.materials[0] = high_material
        targets = []

        for material in game.data.materials:
            principled_of(material)
            target = material.node_tree.nodes.new("ShaderNodeTexImage")
            target.image = image
            material.node_tree.nodes.active = target
            targets.append((material, target))

        bpy.ops.object.bake(type=bake_type, margin=0 if high_material == hit_material else BAKE_MARGIN)
        images[name] = image

        if high_material == paint_material:
            fill_missed(image, fill)

        for material, target in targets:
            material.node_tree.nodes.remove(target)

    hit = np.array(images.pop("boitata_hit").pixels[:], dtype=np.float32).reshape(TEXTURE_SIZE, TEXTURE_SIZE, 4)[:, :, 0] > 0.5
    surface["tube_mended_share"] = round(mend_tube(images["boitata_albedo"], images["boitata_normal"], hit, surface["body_length"]), 3)

    for image in images.values():
        image.pack()

    for material in game.data.materials:
        nodes, links = material.node_tree.nodes, material.node_tree.links
        shader = principled_of(material)
        colour = nodes.new("ShaderNodeTexImage")
        relief = nodes.new("ShaderNodeTexImage")
        bump = nodes.new("ShaderNodeNormalMap")

        colour.image = images["boitata_albedo"]
        relief.image = images["boitata_normal"]
        links.new(colour.outputs["Color"], shader.inputs["Base Color"])
        links.new(relief.outputs["Color"], bump.inputs["Color"])
        links.new(bump.outputs["Normal"], shader.inputs["Normal"])
        shader.inputs["Roughness"].default_value = 0.55
        nodes.active = colour

    return images


def spine_bone_places(body_length: float) -> list:
    spacing = body_length / SPINE_BONES

    return [spacing * (index + 1) for index in range(SPINE_BONES)]


def rig(game, surface: dict):
    """Flat chain of spine bones (the game writes each in model space), Head at the skull base and its Jaw."""
    places = spine_bone_places(surface["body_length"])
    spacing = places[0]
    armature_data = bpy.data.armatures.new("BoitataRig")
    armature = bpy.data.objects.new("BoitataRig", armature_data)
    heights = np.interp([0.0] + places, surface["tube_behind"], surface["tube_height"]).tolist()

    bpy.context.scene.collection.objects.link(armature)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")

    def add_bone(name: str, behind: float, height: float):
        bone = armature_data.edit_bones.new(name)
        bone.head = Vector((0.0, behind, height))
        bone.tail = Vector((0.0, behind + 0.3, height))
        bone.roll = 0.0

        return bone

    head = add_bone("Head", 0.0, heights[0])
    jaw = add_bone("Jaw", -JAW_HINGE_AHEAD, JAW_HINGE_HEIGHT)
    jaw.parent = head

    for index, place in enumerate(places):
        add_bone(f"Spine{index + 1:02d}", place, heights[index + 1])

    bpy.ops.object.mode_set(mode="OBJECT")

    names = ["Head"] + [f"Spine{index + 1:02d}" for index in range(SPINE_BONES)]
    groups = [game.vertex_groups.new(name=name) for name in names]
    jaw_group = game.vertex_groups.new(name="Jaw")
    jaw_count = 0

    for vertex in game.data.vertices:
        along = min(max(vertex.co.y / spacing, 0.0), float(SPINE_BONES))
        lower = int(math.floor(along))
        share = along - lower
        ahead = -vertex.co.y
        plane_height = JAW_HINGE_HEIGHT + JAW_PLANE_SLOPE * (ahead - JAW_HINGE_AHEAD)

        if ahead > JAW_HINGE_AHEAD and vertex.co.z < plane_height:
            jaw_group.add([vertex.index], 1.0, "REPLACE")
            jaw_count += 1

            continue

        groups[lower].add([vertex.index], 1.0 - share, "REPLACE")

        if share > 0.0 and lower + 1 < len(groups):
            groups[lower + 1].add([vertex.index], share, "REPLACE")

    game.parent = armature
    game.modifiers.new("Armature", "ARMATURE").object = armature
    surface["jaw_vertices"] = jaw_count
    surface["bones"] = {"spine": SPINE_BONES, "spacing": round(spacing, 4), "heights": [round(height, 4) for height in heights]}

    return armature


def stamp_buffer_hash(gltf_path: Path) -> None:
    """Godot only reimports when the .gltf text changes: write the hash of the buffer into it."""
    document = json.loads(gltf_path.read_text(encoding="utf-8"))
    buffer_hash = hashlib.md5(gltf_path.with_suffix(".bin").read_bytes()).hexdigest()

    document["asset"]["extras"] = {"buffer_md5": buffer_hash}
    gltf_path.write_text(json.dumps(document, indent="\t"), encoding="utf-8", newline="\n")


def render_previews(folder: Path, subject, tag: str, length: float) -> None:
    """Flat-lit orthographic looks at the straight serpent: whole side, whole top and the head from the side."""
    scene = bpy.context.scene
    camera_data = bpy.data.cameras.new("PreviewCamera")
    camera = bpy.data.objects.new("PreviewCamera", camera_data)
    views = {
        "side": ((-30.0, length * 0.42, 1.0), (math.radians(90.0), 0.0, math.radians(-90.0)), length * 1.05, (2400, 500)),
        "top": ((0.0, length * 0.42, 30.0), (0.0, 0.0, math.radians(-90.0)), length * 1.05, (2400, 500)),
        "head": ((-30.0, -0.3, 0.9), (math.radians(90.0), 0.0, math.radians(-90.0)), 4.2, (1600, 1100)),
        "head_top": ((0.0, -0.3, 30.0), (0.0, 0.0, math.radians(-90.0)), 4.2, (1600, 1100)),
    }

    scene.collection.objects.link(camera)
    scene.camera = camera
    camera_data.type = "ORTHO"
    camera_data.clip_end = 200.0
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "FLAT"
    scene.display.shading.color_type = "VERTEX" if tag == "source" else "TEXTURE"
    scene.render.film_transparent = False
    folder.mkdir(parents=True, exist_ok=True)

    for scene_object in scene.objects:
        scene_object.hide_render = scene_object.type == "MESH" and scene_object != subject

    for name, (location, rotation, span, size) in views.items():
        camera.location = location
        camera.rotation_euler = rotation
        camera_data.ortho_scale = span
        scene.render.resolution_x, scene.render.resolution_y = size
        scene.render.filepath = str(folder / f"{tag}_{name}.png")
        bpy.ops.render.render(write_still=True)

    for scene_object in scene.objects:
        scene_object.hide_render = False

    bpy.data.objects.remove(camera)


def build(preview: Path | None) -> dict:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    source = import_source(SOURCE)
    surface = unroll(source)

    repaint_grey(source, surface)
    paint_material = build_paint_material(source)

    if preview is not None:
        render_previews(preview, source, "source", surface["length"])

    game = build_game_mesh(source, surface)
    images = bake_textures(source, game, paint_material, surface)
    bpy.data.objects.remove(source)
    spread_crest(game, surface)
    rig(game, surface)
    quality = quality_of(game, surface["body_length"])

    if preview is not None:
        for name, image in images.items():
            image.save(filepath=str(preview / f"{name}.png"))

        render_previews(preview, game, "game", surface["length"])

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_format="GLTF_SEPARATE", export_texture_dir="textures", export_yup=True,
                              export_animations=False, export_vertex_color="NONE", export_image_format="AUTO")
    stamp_buffer_hash(OUTPUT)

    sidecar = {
        "source": SOURCE.name, "length": round(surface["length"], 3), "body_length": round(surface["body_length"], 3),
        "head_length": round(surface["head_length"], 3), "scale": round(surface["scale"], 4), "triangles": surface["triangles"],
        "bones": surface["bones"], "jaw_vertices": surface["jaw_vertices"], "jaw_open_degrees": JAW_OPEN_DEGREES,
        "grey_share_repainted": round(surface["grey_share"], 3), "bridge_edges_removed": surface["bridge_edges"], "shards_removed": surface["shards_removed"], "loft": surface["loft"], "tube_mended_share": surface["tube_mended_share"],
        "quality": quality,
    }
    OUTPUT.with_suffix(".json").write_text(json.dumps(sidecar, indent=1), encoding="utf-8", newline="\n")

    return sidecar


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    preview_folder = Path(arguments[arguments.index("--preview") + 1]) if "--preview" in arguments else None

    print(f"BUILT boitata: {build(preview_folder)}")
