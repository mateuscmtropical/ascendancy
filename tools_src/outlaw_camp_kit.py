"""Textures, Godot materials and primitives shared by build_outlaw_camp.py: logs, planks, hides, rope, sandstone.

Blender coordinates: Z up, the front of a model is -Y (Godot +Z). Every vertex carries its own colour (tint, dirt at the
foot and ambient occlusion traced against the whole model), and every material is a .tres of art/materials that multiplies
the texture by it."""

import json
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
import numpy
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))

import build_trees as trees  # noqa: E402
from build_town_houses import TEXTURE_DIR, load_image, srgb, stamp_buffer_hash  # noqa: E402
from dome_village_kit import normal_from_height, save_texture, smooth_noise  # noqa: E402

PROJECT_DIR = Path(__file__).resolve().parent.parent
OUTPUT_DIR = PROJECT_DIR / "art" / "outlaw_camp"
MATERIAL_DIR = PROJECT_DIR / "art" / "materials"
LIGHT_BAND = (0.73, 0.97)  # faixas de madeira de T_WoodTrim: clara e escura
DARK_BAND = (0.43, 0.66)
WOOD_REPEAT = 1.6
AO_RAYS = 22
AO_REACH = 2.6
AO_FLOOR = 0.34  # o vértice mais fechado ainda fica com esta parte da cor
DIRT_HEIGHT = 0.5

# nome -> (arquivo .tres, textura, normal, repetições por metro quando triplanar, rugosidade, metal, emissão, dois lados)
MATERIALS = {
    "rock": ("camp_rock", "T_Sandstone_BaseColor", "T_Sandstone_Normal", 0.3, 1.0, 0.0, None, False),
    "wood": ("camp_wood", "T_WoodTrim_BaseColor", "T_WoodTrim_Normal", None, 0.9, 0.0, None, False),
    "hide": ("camp_hide", "T_Hide_BaseColor", "T_Hide_Normal", 0.55, 0.92, 0.0, None, True),
    "daub": ("camp_daub", "T_TownPlaster_BaseColor", "T_Plaster_Normal", 0.5, 1.0, 0.0, None, False),
    "thatch": ("camp_thatch", "T_FarmHay_BaseColor", None, None, 1.0, 0.0, None, True),
    "iron": ("camp_iron", None, None, None, 0.55, 0.6, None, False),
    "ember": ("camp_ember", None, None, None, 1.0, 0.0, "FF6A1E", False),
    # pedra e cal dos postos dos soldados
    "stone": ("camp_stone", "T_TownStone_BaseColor", None, 0.33, 0.95, 0.0, None, False),
    "ashlar": ("camp_ashlar", "T_CathedralStone_BaseColor", None, 0.45, 0.9, 0.0, None, False),
    "plaster": ("camp_plaster", "T_TownPlaster_BaseColor", "T_Plaster_Normal", 0.45, 1.0, 0.0, None, False),
    "tiles": ("camp_tiles", "T_RoundTiles_BaseColor", "T_RoundTiles_Normal", None, 0.85, 0.0, None, True),
    "paving": ("camp_paving", "T_Pavement_BaseColor", None, 0.5, 0.95, 0.0, None, False),
    "gravel": ("camp_gravel", "T_TownStone_BaseColor", None, 1.6, 1.0, 0.0, None, False),
}


def hex_mix(first: tuple, second: tuple, share: float) -> tuple:
    share = min(1.0, max(0.0, share))

    return tuple(low + (high - low) * share for low, high in zip(first, second))


# ---------- textures ----------

def sandstone_maps() -> tuple:
    """Thin strata, bedding cracks and the pits that wind and water leave; near white, the vertices paint it."""
    generator = numpy.random.default_rng(31)
    size = 512
    rows = numpy.arange(size)[:, None] / size
    wave = (smooth_noise(generator, 4, 3) - 0.5) * 0.06
    layers = numpy.interp(((rows + wave) % 1.0).ravel(), numpy.linspace(0.0, 1.0, 42), numpy.append(line := generator.random(41), line[0])).reshape(size, size)
    cracks = numpy.zeros((size, size))

    for start in generator.random(7):
        gap = numpy.abs((rows + wave * 1.6 - start + 0.5) % 1.0 - 0.5)
        cracks = numpy.maximum(cracks, numpy.clip(1.0 - gap / 0.006, 0.0, 1.0) * (smooth_noise(generator, 7, 4) > 0.36))

    grain = smooth_noise(generator, 170, 170)
    blotch = smooth_noise(generator, 9, 7)
    pits = numpy.clip((smooth_noise(generator, 38, 52) - 0.7) / 0.16, 0.0, 1.0) * (blotch > 0.5)
    value = 0.84 + (layers - 0.5) * 0.16 + (grain - 0.5) * 0.16 + (blotch - 0.5) * 0.14 - cracks * 0.34 - pits * 0.28
    height = layers * 0.5 + grain * 0.16 - cracks * 0.9 - pits * 0.8

    return numpy.repeat(value[..., None], 3, axis=-1), normal_from_height(height, 2.0)


def hide_maps() -> tuple:
    """Scraped leather: soft creases, worn blotches and short fibre."""
    generator = numpy.random.default_rng(47)
    blotch = smooth_noise(generator, 6, 6) * 0.6 + smooth_noise(generator, 14, 14) * 0.4
    crease = 1.0 - numpy.clip(numpy.abs(smooth_noise(generator, 10, 12) - 0.5) / 0.035, 0.0, 1.0)
    fibre = smooth_noise(generator, 60, 190)
    value = 0.86 + (blotch - 0.5) * 0.34 + (fibre - 0.5) * 0.12 - crease * 0.14

    return numpy.repeat(value[..., None], 3, axis=-1), normal_from_height(blotch * 0.5 + fibre * 0.12 - crease * 0.35, 1.5)


def ensure_textures() -> None:
    for name, maps in {"Sandstone": sandstone_maps, "Hide": hide_maps}.items():
        if not (TEXTURE_DIR / f"T_{name}_Normal.png").exists():
            color, normal = maps()
            save_texture(f"T_{name}_BaseColor", color, True)
            save_texture(f"T_{name}_Normal", normal, False)


# ---------- materials ----------

def write_godot_material(key: str) -> str:
    file_name, color_map, normal_map, triplanar, roughness, metallic, glow, two_sided = MATERIALS[key]
    textures = [name for name in (color_map, normal_map) if name]
    lines = [f'[gd_resource type="StandardMaterial3D" load_steps={len(textures) + 1} format=3]', ""]
    lines += [f'[ext_resource type="Texture2D" path="res://art/town/textures/{name}.png" id="{index}"]' for index, name in enumerate(textures)]
    lines += ["", "[resource]", f'resource_name = "M_{file_name}"', "vertex_color_use_as_albedo = true", f"roughness = {roughness}", "metallic_specular = 0.25"]

    if two_sided:
        lines.append("cull_mode = 2")

    if color_map:
        lines.append('albedo_texture = ExtResource("0")')

    if normal_map:
        lines += ["normal_enabled = true", "normal_scale = 0.9", 'normal_texture = ExtResource("1")']

    if metallic:
        lines.append(f"metallic = {metallic}")

    if glow:
        red, green, blue = (int(glow[index:index + 2], 16) / 255.0 for index in (0, 2, 4))
        lines += ["emission_enabled = true", f"emission = Color({red:.3f}, {green:.3f}, {blue:.3f}, 1)", "emission_energy_multiplier = 2.2"]

    if triplanar:
        lines += [f"uv1_scale = Vector3({triplanar}, {triplanar}, {triplanar})", "uv1_triplanar = true"]

    (MATERIAL_DIR / f"{file_name}.tres").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")

    return f"res://art/materials/{file_name}.tres"


def blender_material(key: str):
    """The same look for the preview: texture (box projection when triplanar) times the vertex colour."""
    file_name, color_map, _normal, triplanar, roughness, metallic, glow, _two_sided = MATERIALS[key]
    material = bpy.data.materials.new(f"M_{file_name}")
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    shader, tint = nodes["Principled BSDF"], nodes.new("ShaderNodeVertexColor")
    tint.layer_name = "Color"
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    links.new(tint.outputs[0], shader.inputs["Base Color"])

    if glow:
        shader.inputs["Emission Color"].default_value = (*srgb(glow), 1.0)
        shader.inputs["Emission Strength"].default_value = 3.0

    if color_map:
        image, mix = nodes.new("ShaderNodeTexImage"), nodes.new("ShaderNodeVectorMath")
        image.image = load_image(TEXTURE_DIR / f"{color_map}.png", True)
        mix.operation = "MULTIPLY"
        links.new(image.outputs[0], mix.inputs[0])
        links.new(tint.outputs[0], mix.inputs[1])
        links.new(mix.outputs[0], shader.inputs["Base Color"])

        if triplanar:
            place, scale = nodes.new("ShaderNodeTexCoord"), nodes.new("ShaderNodeVectorMath")
            image.projection, image.projection_blend = "BOX", 0.3
            scale.operation = "SCALE"
            scale.inputs["Scale"].default_value = triplanar
            links.new(place.outputs["Object"], scale.inputs[0])
            links.new(scale.outputs[0], image.inputs[0])

    return material


# ---------- model ----------

def hull_mesh(points: list):
    mesh = bmesh.new()

    for point in points:
        mesh.verts.new(point)

    result = bmesh.ops.convex_hull(mesh, input=mesh.verts)
    bmesh.ops.delete(mesh, geom=list({item for item in result["geom_interior"] + result["geom_unused"] if isinstance(item, bmesh.types.BMVert)}), context="VERTS")

    return mesh


class Model:
    """Pieces of one model. `tint` is a colour or a function of the vertex position and normal."""

    def __init__(self, name: str) -> None:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        ensure_textures()
        self.name = name
        self.random = random.Random(name)
        self.materials = {key: blender_material(key) for key in MATERIALS}
        self.pieces = []
        self.frame = Matrix.Identity(4)

    def add(self, key: str, points: list, faces: list, tint, uvs: dict = None, smooth: float = 40.0):
        """uvs: {(face index, corner index): (u, v)}. smooth: edges sharper than this angle stay hard."""
        data = bpy.data.meshes.new(f"P{len(self.pieces)}")
        data.from_pydata([self.frame @ Vector(point) for point in points], [], faces)
        piece = bpy.data.objects.new(data.name, data)
        bpy.context.scene.collection.objects.link(piece)
        data.materials.append(self.materials[key])
        layer = data.uv_layers.new(name="UVMap")

        for (face, corner), uv in (uvs or {}).items():
            layer.data[data.polygons[face].loop_start + corner].uv = uv

        mesh = bmesh.new()
        mesh.from_mesh(data)
        bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces)
        mesh.to_mesh(data)
        mesh.free()
        data.shade_smooth()
        data.set_sharp_from_angle(angle=math.radians(smooth))
        self.pieces.append((piece, tint))

        return piece

    def tone(self, color: tuple, spread: float = 0.1) -> tuple:
        shade = 1.0 + self.random.uniform(-spread, spread)

        return tuple(channel * shade for channel in color)

    def tube(self, key: str, path: list, radii: list, sides: int, tint, band: tuple = LIGHT_BAND, rough: float = 0.0, smooth: float = 50.0):
        """Closed tube along the points of `path`; the grain runs along it."""
        path = [Vector(point) for point in path]
        points, faces, uvs, travelled = [], [], {}, 0.0
        start_u = self.random.random()

        for index, center in enumerate(path):
            ahead = (path[min(index + 1, len(path) - 1)] - path[max(index - 1, 0)]).normalized()
            side = ahead.cross(Vector((0.0, 0.0, 1.0)) if abs(ahead.z) < 0.9 else Vector((1.0, 0.0, 0.0))).normalized()
            other = ahead.cross(side)

            for step in range(sides):
                angle = math.tau * step / sides
                radius = radii[index] * (1.0 + self.random.uniform(-rough, rough))
                points.append(center + (side * math.cos(angle) + other * math.sin(angle)) * radius)

        for index in range(len(path) - 1):
            length = (path[index + 1] - path[index]).length

            for step in range(sides):
                following = (step + 1) % sides
                v_low, v_high = (band[0] + (band[1] - band[0]) * abs(1.0 - 2.0 * share / sides) for share in (step, step + 1))
                u_low, u_high = start_u + travelled / WOOD_REPEAT, start_u + (travelled + length) / WOOD_REPEAT
                face = len(faces)
                faces.append([index * sides + step, index * sides + following, (index + 1) * sides + following, (index + 1) * sides + step])
                uvs.update({(face, 0): (u_low, v_low), (face, 1): (u_low, v_high), (face, 2): (u_high, v_high), (face, 3): (u_high, v_low)})

            travelled += length

        for ring in (list(range(sides))[::-1], [(len(path) - 1) * sides + step for step in range(sides)]):
            uvs.update({(len(faces), corner): (0.03 + 0.02 * math.cos(corner), LIGHT_BAND[0] + 0.1 + 0.02 * math.sin(corner)) for corner in range(sides)})
            faces.append(ring)

        return self.add(key, points, faces, tint, uvs, smooth)

    def log(self, start, end, radius: float, tint, taper: float = 0.85, sides: int = 8, point: float = 0.0, bend: float = 0.03, band: tuple = LIGHT_BAND):
        """Tree trunk or pole; point: metres of sharpened tip at the end."""
        start, end = Vector(start), Vector(end)
        length = (end - start).length
        middle = (start + end) / 2.0 + Vector([self.random.uniform(-bend, bend) * length for _ in range(3)])
        path, radii = [start, middle, end], [radius, radius * (1.0 + taper) / 2.0, radius * taper]

        if point > 0.0:
            path[2:] = [end - (end - middle).normalized() * point, end]
            radii[2:] = [radius * taper, radius * 0.06]

        return self.tube("wood", path, radii, sides, tint, band, 0.06)

    def rope(self, path: list, radius: float = 0.02, tint: tuple = srgb("A98E5E")):
        return self.tube("wood", path, [radius] * len(path), 5, tint)

    def plank(self, start, end, width: float, thick: float, tint, up=(0.0, 0.0, 1.0), band: tuple = LIGHT_BAND, key: str = "wood"):
        """Board from start to end; `up` is the side its width faces along."""
        start, end = Vector(start), Vector(end)
        along = (end - start).normalized()
        across = along.cross(Vector(up)).normalized()
        normal = across.cross(along).normalized()
        wobble = lambda: self.random.uniform(-0.06, 0.06) * width  # noqa: E731
        points = [base + across * (width * 0.5 * u + wobble()) + normal * thick * 0.5 * v for base in (start, end) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        faces = [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [3, 2, 1, 0], [4, 5, 6, 7]]
        length, start_u = (end - start).length / WOOD_REPEAT, self.random.random()
        strip = (band[0] + self.random.uniform(0.0, 0.5) * (band[1] - band[0]), band[1])
        uvs = {(face, corner): uv for face in range(6) for corner, uv in enumerate(((start_u, strip[0]), (start_u, strip[1]), (start_u + length, strip[1]), (start_u + length, strip[0])))}

        return self.add(key, points, faces, tint, uvs, 25.0)

    def box(self, key: str, center, size, tint, turn: float = 0.0, round_by: float = 0.0):
        """Box with optional rounded edges, turned around Z by `turn` degrees."""
        mesh = bmesh.new()
        bmesh.ops.create_cube(mesh, size=1.0)
        bmesh.ops.scale(mesh, vec=size, verts=mesh.verts)

        if round_by > 0.0:
            bmesh.ops.bevel(mesh, geom=mesh.edges[:], offset=round_by, segments=2, affect="EDGES", profile=0.6)

        return self.take(key, mesh, Matrix.Translation(center) @ Matrix.Rotation(math.radians(turn), 4, "Z"), tint)

    def take(self, key: str, mesh, placed: Matrix, tint, smooth: float = 40.0):
        """A bmesh as a piece; wood maps each face along its longest side."""
        bmesh.ops.transform(mesh, matrix=placed, verts=mesh.verts)
        mesh.verts.index_update()
        mesh.faces.ensure_lookup_table()
        mesh.normal_update()
        points, faces = [vertex.co.copy() for vertex in mesh.verts], [[vertex.index for vertex in face.verts] for face in mesh.faces]
        uvs = {}

        for index, face in enumerate(faces):
            corners = [points[vertex] for vertex in face]
            along = max((corners[step] - corners[step - 1] for step in range(len(corners))), key=lambda edge: edge.length).normalized()
            across = mesh.faces[index].normal.cross(along)
            spread = [corner.dot(across) for corner in corners]
            low, span = min(spread), max(max(spread) - min(spread), 1e-4)
            uvs.update({(index, step): (corner.dot(along) / WOOD_REPEAT, LIGHT_BAND[0] + (value - low) / span * (LIGHT_BAND[1] - LIGHT_BAND[0])) for step, (corner, value) in enumerate(zip(corners, spread))})

        mesh.free()

        return self.add(key, points, faces, tint, uvs, smooth)

    def blob(self, key: str, center, size, tint, lump: float = 0.12, detail: int = 2, turn: float = 0.0):
        """Lumpy ball: sacks, stones, bundles."""
        mesh = bmesh.new()
        bmesh.ops.create_icosphere(mesh, subdivisions=detail, radius=1.0)
        seed = Vector([self.random.uniform(0, 50) for _ in range(3)])

        for vertex in mesh.verts:
            grown = vertex.co * (1.0 + lump * noise.noise(vertex.co * 1.6 + seed) * 2.0)
            vertex.co = Vector((grown.x * size[0], grown.y * size[1], grown.z * size[2]))

        return self.take(key, mesh, Matrix.Translation(center) @ Matrix.Rotation(math.radians(turn), 4, "Z"), tint, 60.0)

    def hull(self, key: str, points: list, tint):
        return self.take(key, hull_mesh([Vector(point) for point in points]), Matrix.Identity(4), tint, 30.0)

    def lathe(self, key: str, center, profile: list, sides: int, tint, turn: Matrix = None):
        """Surface of revolution, profile [(radius, z)] from the bottom up."""
        placed = Matrix.Translation(center) @ (turn or Matrix.Identity(4))
        points = [placed @ Vector((radius * math.cos(math.tau * step / sides), radius * math.sin(math.tau * step / sides), z)) for radius, z in profile for step in range(sides)]
        faces = [[ring * sides + step, ring * sides + (step + 1) % sides, (ring + 1) * sides + (step + 1) % sides, (ring + 1) * sides + step] for ring in range(len(profile) - 1) for step in range(sides)]
        faces += [list(range(sides))[::-1], [(len(profile) - 1) * sides + step for step in range(sides)]]
        uvs = {(face, corner): (0.1 * corner, LIGHT_BAND[0] + 0.05 * (corner % 3)) for face in range(len(faces)) for corner in range(len(faces[face]))}

        return self.add(key, points, faces, tint, uvs, 35.0)

    def sheet(self, key: str, shape, columns: int, rows: int, tint, thick: float = 0.0, repeat: float = 1.0):
        """Cloth, hide or thatch: shape(u, v) gives the point for u, v in 0..1; v runs down the cloth."""
        points = [Vector(shape(column / columns, row / rows)) for row in range(rows + 1) for column in range(columns + 1)]
        width = columns + 1
        faces = [[row * width + column, row * width + column + 1, (row + 1) * width + column + 1, (row + 1) * width + column] for row in range(rows) for column in range(columns)]
        size = ((points[columns] - points[0]).length, (points[-1] - points[columns]).length)
        uvs = {(face, corner): ((vertex // width) / rows * size[1] / repeat, (vertex % width) / columns * size[0] / repeat) for face, indices in enumerate(faces) for corner, vertex in enumerate(indices)}
        piece = self.add(key, points, faces, tint, uvs, 60.0)

        if thick > 0.0:
            solid = piece.modifiers.new("Thick", "SOLIDIFY")
            solid.thickness, solid.offset = thick, 0.0
            with bpy.context.temp_override(object=piece, active_object=piece):
                bpy.ops.object.modifier_apply(modifier=solid.name)

        return piece

    def collider(self, points: list, name: str = "Body") -> None:
        """Convex collision around the points (already in the frame of the model)."""
        mesh = hull_mesh([self.frame @ Vector(point) for point in points])
        data = bpy.data.meshes.new(f"{name}{len(bpy.data.objects)}-convcolonly")
        mesh.to_mesh(data)
        mesh.free()
        bpy.context.scene.collection.objects.link(bpy.data.objects.new(data.name, data))

    def box_collider(self, minimum, maximum) -> None:
        self.collider([(x, y, z) for x in (minimum[0], maximum[0]) for y in (minimum[1], maximum[1]) for z in (minimum[2], maximum[2])])

    # -- finish --

    def paint(self) -> None:
        """Tint, occlusion against every piece and the ground, and dirt near the foot."""
        joined = bmesh.new()

        for piece, _tint in self.pieces:
            joined.from_mesh(piece.data)

        bmesh.ops.create_grid(joined, x_segments=1, y_segments=1, size=60.0)
        tree = BVHTree.FromBMesh(joined)
        joined.free()
        rays = [Vector((math.cos(2.4 * index) * math.sqrt(1.0 - height * height), math.sin(2.4 * index) * math.sqrt(1.0 - height * height), height)) for index in range(AO_RAYS) for height in [(index + 0.5) / AO_RAYS]]

        for piece, tint in self.pieces:
            data = piece.data
            colors = numpy.ones((len(data.vertices), 4), dtype=numpy.float32)
            glows = data.materials[0].name == "M_camp_ember"

            for vertex in data.vertices:
                turn = vertex.normal.to_track_quat("Z", "Y")
                origin = vertex.co + vertex.normal * 0.03
                open_share = sum(tree.ray_cast(origin, turn @ ray, AO_REACH)[0] is None for ray in rays) / AO_RAYS
                color = tint(vertex.co, vertex.normal) if callable(tint) else tint
                shade = 1.0 if glows else AO_FLOOR + (1.0 - AO_FLOOR) * min(1.0, open_share * 1.15)
                dirt = 0.0 if glows else 0.35 * max(0.0, 1.0 - max(vertex.co.z, 0.0) / DIRT_HEIGHT)
                colors[vertex.index, :3] = [channel * shade for channel in hex_mix(color, srgb("6E5236"), dirt)]

            layer = data.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
            layer.data.foreach_set("color", colors.ravel())
            data.color_attributes.active_color = layer
            data.color_attributes.render_color_index = 0

    def finish(self) -> int:
        """Paint, join one object per model and export it with its Godot materials. Returns the triangle count."""
        self.paint()
        visible = [piece for piece, _tint in self.pieces]

        with bpy.context.temp_override(active_object=visible[0], selected_editable_objects=visible):
            bpy.ops.object.join()

        visible[0].name = visible[0].data.name = self.name
        path = OUTPUT_DIR / f"{self.name}.gltf"
        OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

        bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLTF_SEPARATE", export_yup=True, export_vertex_color="ACTIVE", export_image_format="NONE", use_visible=True)
        stamp_buffer_hash(path)
        self.link_materials(path)

        return sum(len(polygon.vertices) - 2 for polygon in visible[0].data.polygons)

    @staticmethod
    def link_materials(path: Path) -> None:
        keys = {f"M_{spec[0]}": key for key, spec in MATERIALS.items()}
        trees.link_godot_materials(path, lambda name: write_godot_material(keys[name]))
        document = json.loads(path.read_text(encoding="utf-8"))

        for used in document.get("materials", []):
            used.pop("pbrMetallicRoughness", None)

        path.write_text(json.dumps(document, indent=1), encoding="utf-8", newline="\n")
