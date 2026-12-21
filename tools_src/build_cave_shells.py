"""Sculpts the rock of the dungeons dug into a hill (tools_src/cave_shells.py): art/dungeons/<name>.glb.

The rock is one signed distance field: below the hill top and outside the air. The hill top follows the natural
ground of the world (tools_src/data/*_ground.json, dumped from the generator) wherever the flattened floor of the
place cut it, so the hill reads as the mountain it was, and rises over every roof by COVER metres. OpenVDB turns the
field into one closed surface in a fine box around the air; outside the box a coarse height field finishes the hill.
Rock faces get layers (sandstone ledges, schist foliation) and noise, never the floors. Pieces are cut into CHUNK-metre
squares (named shell_*) with their own mesh collision; slots: <style>_wall, <style>_floor and turf (dressed by the
game as the ground of the world, with the ground colour in the vertex).

Usage:
  blender -b --factory-startup -P tools_src/build_cave_shells.py -- [mine] [den]
"""

import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
import openvdb as vdb

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))

from cave_field import FLOOR_CLEAR, STYLE, Ground, Hill, air, fbm, hollow, polygon_distance  # noqa: E402
from cave_shells import SHELLS  # noqa: E402

OUTPUT = TOOLS.parent / "art" / "dungeons"
VOXEL = 0.33
CHUNK = 24.0
COLLISION_SHARE = 0.25  # of the shown triangles kept in the collision


# ---------- the hill ----------

def pillar(spec, x, y, z):
    cx, cz, foot, height, low, high = spec
    share = np.clip((y - foot) / height, 0.0, 1.0)
    radius = low + (high - low) * np.clip((share - 0.35) / 0.5, 0.0, 1.0) ** 1.6
    return np.maximum(np.maximum(np.hypot(x - cx, z - cz) - radius, y - foot - height), foot - 2.0 - y) * 0.8


# ---------- the surface ----------

def rock_field(shell, hill):
    x0, z0, x1, z1 = shell["box"]
    xs, zs = np.arange(x0, x1 + VOXEL, VOXEL), np.arange(z0, z1 + VOXEL, VOXEL)
    gx, gz = np.meshgrid(xs, zs, indexing="ij")  # [x, z]
    top = hill.sample(gx, gz)
    pillar_top = max([p[2] + p[3] for p in shell["pillars"]] + [0.0])
    ys = np.arange(-1.6, max(top.max(), pillar_top) + 1.5, VOXEL)
    x, y, z = np.meshgrid(xs, ys, zs, indexing="ij")
    space = hollow(shell, x, y, z)
    yard = polygon_distance(shell["yard"], gx, gz)[:, None, :] + 0.8 * fbm(x, y, z, 0.25, 4.0, 2)
    rock = np.maximum(np.maximum(y - top[:, None, :], -space), -yard)
    rock = np.maximum(rock, -1.4 - y)
    for spec in shell["pillars"]:
        rock = np.minimum(rock, pillar(spec, x, y, z) + 0.6 * fbm(x, y, z, 0.3, 5.0, 2))
    return rock.astype(np.float32), (xs[0], ys[0], zs[0]), top


def fine_mesh(shell, hill):
    field, origin, _ = rock_field(shell, hill)
    grid = vdb.FloatGrid(3.0)
    grid.copyFromArray(np.clip(field, -3.0, 3.0))
    points, triangles, quads = grid.convertToPolygons(isovalue=0.0, adaptivity=0.0)
    points = np.asarray(points, dtype=float)
    lists = [np.asarray(triangles, dtype=int).reshape(-1, 3), np.asarray(quads, dtype=int).reshape(-1, 4)]
    world = points * VOXEL + np.array(origin)
    x0, z0, x1, z1 = shell["box"]
    edge = VOXEL * 0.8
    kept = []
    for faces in lists:
        corners = world[faces]
        drop = np.zeros(len(faces), bool)
        for axis, value in ((0, x0), (0, x1), (2, z0), (2, z1)):
            drop |= np.all(np.abs(corners[:, :, axis] - value) < edge, axis=1)
        drop |= np.all(corners[:, :, 1] < -1.0, axis=1)
        kept.append(faces[~drop])
    # a face looks out of the rock: if not, the whole surface is turned around
    tri = kept[1][:, :3] if len(kept[1]) else kept[0]
    normal = np.cross(points[tri[:, 1]] - points[tri[:, 0]], points[tri[:, 2]] - points[tri[:, 0]])
    probe = np.clip(np.round(points[tri].mean(1) + normal / (np.linalg.norm(normal, axis=1, keepdims=True) + 1e-9)).astype(int), 0, np.array(field.shape) - 1)
    is_out = field[probe[:, 0], probe[:, 1], probe[:, 2]] > 0.0
    turn = is_out.mean() < 0.5
    print(f"FINE faces {sum(len(f) for f in kept)} outward {is_out.mean():.2f}")
    faces = [list(face[::-1] if turn else face) for group in kept for face in group]
    points, normals = relax(world, faces)
    return layer(shell, points, normals), faces


def layer(shell, points, normals):
    """The rock layers, pushed out along the normal after meshing (in the field they alias into saw teeth)."""
    _, _, spacing, depth, axis = STYLE[shell["style"]]
    x, y, z = points.T
    hollow, floor = air(shell, x, y, z)
    wall = np.where(hollow > 2.0, 1.0, np.clip((y - floor) / FLOOR_CLEAR - 0.3, 0.0, 1.0))
    wall *= 1.0 - np.clip((normals[:, 1] - 0.45) / 0.3, 0.0, 1.0)
    grain = (x * axis[0] + y * axis[1] + z * axis[2]) / spacing + 0.35 * fbm(x, y, z, 0.12, 7.0, 2)
    return points + normals * (depth * np.sin(np.pi * grain) ** 2 * wall)[:, None]


def relax(points, faces, rounds=2, share=0.5):
    """Laplacian smoothing of the steep vertices only: the voxel steps go, the floors stay flat."""
    edges = np.array([(face[i], face[(i + 1) % len(face)]) for face in faces for i in range(len(face))])
    normals = np.zeros(points.shape)
    for face in faces:
        a, b, c = points[face[0]], points[face[1]], points[face[2]]
        normals[face] += np.cross(b - a, c - a)
    normals /= np.linalg.norm(normals, axis=1, keepdims=True) + 1e-9
    steep = np.abs(normals[:, 1]) < 0.93
    for _ in range(rounds):
        total, count = np.zeros(points.shape), np.zeros(len(points))
        np.add.at(total, edges[:, 0], points[edges[:, 1]])
        np.add.at(count, edges[:, 0], 1.0)
        average = total / np.maximum(count, 1.0)[:, None]
        points = np.where((steep & (count > 0))[:, None], points + (average - points) * share, points)
    return points, normals


def coarse_mesh(shell, ground, hill):
    """The hill outside the fine box: a height field where the rock stands over the world."""
    step = 2.0
    xs = np.arange(ground.x0, ground.x0 + step * (ground.natural.shape[1] - 1) + 0.1, step)
    zs = np.arange(ground.z0, ground.z0 + step * (ground.natural.shape[0] - 1) + 0.1, step)
    gx, gz = np.meshgrid(xs, zs)
    top = hill.sample(gx, gz)
    above = top > ground.world + 0.05
    x0, z0, x1, z1 = shell["box"]
    inner = (gx > x0 + 1.0) & (gx < x1 - 1.0) & (gz > z0 + 1.0) & (gz < z1 - 1.0)
    points = np.stack([gx, top, gz], -1).reshape(-1, 3)
    width = len(xs)
    faces = []
    for k in range(len(zs) - 1):
        for i in range(width - 1):
            corners = [k * width + i, (k + 1) * width + i, (k + 1) * width + i + 1, k * width + i + 1]
            block = (slice(k, k + 2), slice(i, i + 2))
            if above[block].any() and not inner[block].all():
                faces.append(corners)
    return points, faces


# ---------- Blender ----------

def to_blender(points):
    return np.stack([points[:, 0], -points[:, 2], points[:, 1]], -1)


def build(name, shell):
    ground = Ground(shell)
    hill = Hill(shell, ground)
    style = shell["style"]
    parts = [fine_mesh(shell, hill), coarse_mesh(shell, ground, hill)]
    materials = {slot: bpy.data.materials.get(slot) or bpy.data.materials.new(slot) for slot in (f"{style}_wall", f"{style}_floor", "turf")}
    by_chunk = {}

    for part, (points, faces) in enumerate(parts):
        for face in faces:
            middle = points[face].mean(0)
            by_chunk.setdefault((int(math.floor(middle[0] / CHUNK)), int(math.floor(middle[2] / CHUNK))), []).append((part, face))

    total = 0
    for (cx, cz), members in by_chunk.items():
        total += make_chunk(f"shell_{cx + 50}_{cz + 50}", shell, ground, hill, parts, members, materials)
    path = OUTPUT / shell["output"]
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_yup=True, export_materials="EXPORT", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_normals=True)
    print(f"BUILT {name} {total} tris {path.stat().st_size // 1024} KB")
    for thing in list(bpy.data.objects):
        bpy.data.objects.remove(thing)


def make_chunk(chunk_name, shell, ground, hill, parts, members, materials):
    style = shell["style"]
    verts, polys, keys = [], [], {}
    coarse = np.array([part == 1 for part, _ in members])
    for part, face in members:
        points = parts[part][0]
        loop = []
        for index in face:
            if (part, index) not in keys:
                keys[part, index] = len(verts)
                verts.append(points[index])
            loop.append(keys[part, index])
        polys.append(loop)
    verts = np.array(verts)
    mesh = bpy.data.meshes.new(chunk_name)
    mesh.from_pydata(to_blender(verts).tolist(), [], polys)
    mesh.update()
    normals = np.array([to_godot(p.normal) for p in mesh.polygons])
    middles = np.array([to_godot(p.center) for p in mesh.polygons])
    hollow, _ = air(shell, *(middles + normals * 0.6).T)
    inside = hollow < 0.0
    top = hill.sample(middles[:, 0], middles[:, 2])
    is_turf = ((~inside) & (normals[:, 1] > 0.55) & (middles[:, 1] > top - 1.5)) | coarse
    for slot in materials.values():
        mesh.materials.append(slot)
    order = list(materials)
    for polygon, wet, turf, normal in zip(mesh.polygons, inside, is_turf, normals):
        polygon.use_smooth = True
        slot = "turf" if turf else (f"{style}_floor" if wet and normal[1] > 0.7 else f"{style}_wall")
        polygon.material_index = order.index(slot)
    shape = bmesh.new()
    shape.from_mesh(mesh)
    bmesh.ops.triangulate(shape, faces=shape.faces[:], quad_method="BEAUTY", ngon_method="BEAUTY")
    shape.to_mesh(mesh)
    shape.free()
    paint(mesh, shell, ground, verts, order.index("turf"))
    shown = bpy.data.objects.new(chunk_name, mesh)
    bpy.context.scene.collection.objects.link(shown)
    body = bpy.data.objects.new(f"{chunk_name}S0-colonly", collision_of(mesh))
    body.parent = shown
    bpy.context.scene.collection.objects.link(body)
    return sum(len(p.vertices) - 2 for p in mesh.polygons)


def collision_of(mesh):
    """The chunk's collision: the same rock with a quarter of the triangles (the hero never feels the grain)."""
    rough = mesh.copy()
    shape = bmesh.new()
    shape.from_mesh(rough)
    bmesh.ops.remove_doubles(shape, verts=shape.verts[:], dist=0.01)
    shape.to_mesh(rough)
    shape.free()
    holder = bpy.data.objects.new("rough", rough)
    bpy.context.scene.collection.objects.link(holder)
    thinning = holder.modifiers.new("thin", "DECIMATE")
    thinning.ratio = COLLISION_SHARE
    thinning.use_collapse_triangulate = True
    bpy.context.view_layer.update()
    result = bpy.data.meshes.new_from_object(holder.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(holder)
    bpy.data.meshes.remove(rough)
    result.materials.clear()
    return result


def to_godot(vector):
    return np.array([vector[0], vector[2], -vector[1]])


def paint(mesh, shell, ground, verts, turf_slot):
    """Corner colours: the ground colour on turf; on rock, how open the spot is (dark in cracks and corners)."""
    normals = np.array([to_godot(v.normal) for v in mesh.vertices])
    probe = verts + normals * 1.1
    hollow, _ = air(shell, *probe.T)
    openness = np.where(hollow < 0.0, np.clip(-hollow / 1.1, 0.0, 1.0), 1.0)
    shade = 0.35 + 0.65 * openness
    grass = ground.sample(ground.color, verts[:, 0], verts[:, 2])
    colors = mesh.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    for polygon in mesh.polygons:
        turf = polygon.material_index == turf_slot
        for loop_index, vertex in zip(polygon.loop_indices, polygon.vertices):
            colors.data[loop_index].color = (*grass[vertex], 0.0) if turf else (shade[vertex], shade[vertex], shade[vertex], 1.0)
    mesh.color_attributes.active_color_index = 0
    mesh.color_attributes.render_color_index = 0


if __name__ == "__main__":
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(SHELLS)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for shell_name in wanted:
        build(shell_name, SHELLS[shell_name])
