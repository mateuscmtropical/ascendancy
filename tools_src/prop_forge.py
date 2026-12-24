"""The workshop of the hand-finished props: detailed pieces with procedural paint (forge_paint.py, forge_shapes.py), baked onto
one light mesh with one material and three textures (colour, normal, occlusion-roughness-metal).

    forge = Forge("bread", "items", texture=512)
    forge.add(loaf, crust, low=1200)      # a piece, its paint and how many triangles stay in the game
    forge.add_clear(glass, "item_glass")  # a piece that keeps a shared Godot material instead of being baked
    forge.finish()

finish() writes art/<folder>/<name>.glb (or the path the game already loads), art/<folder>/textures/T_<Name>_*.webp,
art/<folder>/materials/<name>.tres and the .import files that tie them together. Runs inside Blender; Cycles uses the GPU when
there is one.
"""

import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
import numpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

from forge_paint import Paint  # noqa: E402
from forge_shapes import Shape  # noqa: E402

PROJECT_DIR = Path(__file__).resolve().parent.parent
ART_DIR = PROJECT_DIR / "art"
OVERSAMPLE = 2  # assado no dobro e reduzido: borda de ilha sem serrilhado
SAMPLES = {"color": 48, "surface": 48, "relief": 12}
SUFFIXES = {"color": "BaseColor", "relief": "Normal", "surface": "ORM"}
WEBP_QUALITY = {"color": 92, "relief": 100, "surface": 92}  # 100 é sem perda: a normal não aguenta a cor em meia resolução
MATERIAL = """[gd_resource type="ORMMaterial3D" load_steps=4 format=3]

[ext_resource type="Texture2D" path="res://{folder}/textures/T_{title}_BaseColor.webp" id="1_color"]
[ext_resource type="Texture2D" path="res://{folder}/textures/T_{title}_ORM.webp" id="2_orm"]
[ext_resource type="Texture2D" path="res://{folder}/textures/T_{title}_Normal.webp" id="3_normal"]

[resource]
resource_name = "M_{name}"
albedo_texture = ExtResource("1_color")
orm_texture = ExtResource("2_orm")
normal_enabled = true
normal_texture = ExtResource("3_normal")
"""
TEXTURE_IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://{path}"

[params]

compress/mode=2
compress/high_quality={fine}
compress/normal_map={is_normal}
mipmaps/generate=true
detect_3d/compress_to=0
"""
SCENE_IMPORT = """[remap]

importer="scene"
importer_version=1
type="PackedScene"

[deps]

source_file="res://{path}"

[params]

meshes/ensure_tangents=true
meshes/generate_lods=true
meshes/create_shadow_meshes=true
import_script/path="res://features/audio/tag_ground_surfaces.gd"
_subresources={{}}
gltf/naming_version=2
gltf/embedded_image_handling=1
"""


def use_gpu() -> None:
    preferences = bpy.context.preferences.addons["cycles"].preferences

    for kind in ("OPTIX", "CUDA"):
        try:
            preferences.compute_device_type = kind
        except TypeError:
            continue

        preferences.get_devices()

        for device in preferences.devices:
            device.use = device.type == kind

        if any(device.use for device in preferences.devices):
            bpy.context.scene.cycles.device = "GPU"

            return


class Forge:
    def __init__(self, name: str, folder: str, texture: int = 512, seed: int = 0) -> None:
        """name: file name in art/<folder>. texture: side of the finished textures in pixels."""
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.name, self.folder, self.texture = name, folder, texture
        self.title = "".join(part.capitalize() for part in name.split("_"))
        self.random = random.Random(f"{name}{seed}")
        self.groups = {}  # alcance do assado em metros -> [peças leves]
        self.high = {}  # o mesmo -> [peças detalhadas]
        self.clear = []
        self.paints = []

    # -- pieces --

    def add(self, shape, paint: Paint, low=None, place: Matrix = None, reach: float = 0.002) -> None:
        """low: None keeps the piece as it is, a number reduces it to that many triangles, a Shape stands in for it.
        reach: how far (metres) the light mesh may lie from the detailed one."""
        place = place or Matrix.Identity(4)
        shapes = shape if isinstance(shape, list) else [shape]

        if paint not in self.paints:
            self.paints.append(paint)

        for one in shapes:
            shift = Vector([self.random.uniform(-9.0, 9.0) for _ in range(3)])
            detailed = self._object(one.moved(place), shift, "high")
            detailed.data.materials.append(paint.material)
            light = self._object((low if isinstance(low, Shape) else one).moved(place), shift, "low")

            if isinstance(low, int):
                reduce_to(light, low)

            unfold(light)
            light.visible_shadow = False  # a oclusão enxerga só as peças detalhadas
            self.groups.setdefault(reach, []).append(light)
            self.high.setdefault(reach, []).append(detailed)

    def add_clear(self, shape, material: str, place: Matrix = None, low: int = None) -> None:
        """material: name of a hand-written .tres in art/<folder>/materials."""
        for one in shape if isinstance(shape, list) else [shape]:
            piece = self._object(one.moved(place or Matrix.Identity(4)), Vector(), "clear")
            piece.data.materials.append(bpy.data.materials.get(material) or bpy.data.materials.new(material))
            piece.visible_shadow = False

            if low:
                reduce_to(piece, low)

            self.clear.append(piece)

    def _object(self, shape: Shape, shift: Vector, kind: str):
        data = bpy.data.meshes.new(f"{kind}{len(bpy.data.objects)}")
        data.from_pydata([tuple(point) for point in shape.points], [], shape.faces)
        layer = data.uv_layers.new(name="UVMap")

        if shape.uvs:
            for (face, corner), uv in shape.uvs.items():
                layer.data[data.polygons[face].loop_start + corner].uv = uv

        data["unfolded"] = bool(shape.uvs)
        local = data.attributes.new("local", "FLOAT_VECTOR", "POINT")
        local.data.foreach_set("vector", numpy.array([Vector(spot) + shift for spot in shape.local], dtype=numpy.float32).ravel())

        for name, numbers in shape.marks.items():
            data.attributes.new(name, "FLOAT", "POINT").data.foreach_set("value", numpy.array(numbers, dtype=numpy.float32))

        mesh = bmesh.new()
        mesh.from_mesh(data)
        bmesh.ops.remove_doubles(mesh, verts=mesh.verts, dist=1e-6)  # o eixo de uma peça torneada é um ponto só
        bmesh.ops.dissolve_degenerate(mesh, edges=mesh.edges, dist=1e-6)
        bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces)
        mesh.to_mesh(data)
        mesh.free()
        data.shade_smooth()

        if shape.smooth < 179.0:
            data.set_sharp_from_angle(angle=math.radians(shape.smooth))

        made = bpy.data.objects.new(data.name, data)
        bpy.context.scene.collection.objects.link(made)

        return made

    # -- finish --

    def finish(self, path: Path = None) -> None:
        """path: where the game loads the model from, when it is not art/<folder>/<name>.glb."""
        path = path or ART_DIR / self.folder / f"{self.name}.glb"
        lights = [joined(pieces) for pieces in self.groups.values()]

        if lights:
            self._pack(lights)
            self._bake(lights)
            model = joined(lights)
            model.data.materials.clear()
            model.data.materials.append(bpy.data.materials.new(f"M_{self.name}"))
            model.data.polygons.foreach_set("material_index", [0] * len(model.data.polygons))
        else:
            model = self.clear.pop(0)

        model.name = model.data.name = self.name
        shown = [model] + ([joined(self.clear)] if self.clear else [])

        for made in shown[1:]:
            made.name = made.data.name = f"{self.name}_clear"

        for made in shown:
            for attribute in [found.name for found in made.data.attributes if found.name in ("local", "face", "tip") or found.name.startswith("mark")]:
                made.data.attributes.remove(made.data.attributes[attribute])

        self._export(shown, path)
        triangles = [sum(len(polygon.vertices) - 2 for polygon in made.data.polygons) for made in shown]
        print(f"FORGED {self.name} triangles={triangles} texture={self.texture if lights else 0} -> {path.relative_to(PROJECT_DIR)}")

    def _pack(self, lights: list) -> None:
        """All the islands of the light meshes on one sheet, at one scale."""
        bpy.ops.object.select_all(action="DESELECT")

        for light in lights:
            light.select_set(True)

        bpy.context.view_layer.objects.active = lights[0]
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.select_all(action="SELECT")
        bpy.ops.uv.average_islands_scale()
        bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=4.0 / self.texture, shape_method="CONCAVE")
        bpy.ops.object.mode_set(mode="OBJECT")

    def _bake(self, lights: list) -> None:
        scene = bpy.context.scene
        scene.render.engine = "CYCLES"
        scene.cycles.use_denoising = False
        use_gpu()
        side = self.texture * OVERSAMPLE
        target = bpy.data.materials.new("BakeTarget")
        target.use_nodes = True
        holder = target.node_tree.nodes.new("ShaderNodeTexImage")
        target.node_tree.nodes.active = holder

        for light in lights:
            light.data.materials.clear()
            light.data.materials.append(target)
            light.data.polygons.foreach_set("material_index", [0] * len(light.data.polygons))

        for what, suffix in SUFFIXES.items():
            image = bpy.data.images.new(f"T_{self.title}_{suffix}", side, side, alpha=False, float_buffer=False)
            image.colorspace_settings.name = "sRGB" if what == "color" else "Non-Color"
            image.generated_color = (0.5, 0.5, 1.0, 1.0) if what == "relief" else (0.0, 0.0, 0.0, 1.0)
            holder.image = image
            scene.cycles.samples = SAMPLES[what]

            for paint in self.paints:
                paint.show(what)

            for light, (reach, detailed) in zip(lights, self.high.items()):
                bpy.ops.object.select_all(action="DESELECT")

                for piece in detailed:
                    piece.select_set(True)

                light.select_set(True)
                bpy.context.view_layer.objects.active = light
                bpy.ops.object.bake(type="NORMAL" if what == "relief" else "EMIT", use_selected_to_active=True, cage_extrusion=reach, max_ray_distance=reach * 2.5, margin=3 * OVERSAMPLE, margin_type="EXTEND", use_clear=False)

            self._save(image, what)

    def _save(self, image, what: str) -> None:
        folder = ART_DIR / self.folder / "textures"
        folder.mkdir(parents=True, exist_ok=True)
        path = folder / f"{image.name}.webp"

        if what != "color":  # reduzido à mão: Image.scale() mistura bem, mas a normal precisa voltar ao comprimento 1
            pixels = numpy.empty(len(image.pixels), dtype=numpy.float32)
            image.pixels.foreach_get(pixels)
            side = image.size[0]
            pixels = pixels.reshape(self.texture, OVERSAMPLE, self.texture, OVERSAMPLE, 4) if side else pixels
            pixels = pixels.mean(axis=(1, 3))

            if what == "relief":
                normal = pixels[..., :3] * 2.0 - 1.0
                pixels[..., :3] = normal / numpy.maximum(numpy.linalg.norm(normal, axis=-1, keepdims=True), 1e-4) * 0.5 + 0.5

            image.scale(self.texture, self.texture)
            image.pixels.foreach_set(pixels.ravel())
        else:
            image.scale(self.texture, self.texture)

        image.file_format = "WEBP"
        image.save(filepath=str(path), quality=WEBP_QUALITY[what])
        write_once(path, TEXTURE_IMPORT, fine="true" if what == "color" else "false", is_normal=int(what == "relief"))

    def _export(self, shown: list, path: Path) -> None:
        bpy.ops.object.select_all(action="DESELECT")

        for made in shown:
            made.select_set(True)

        path.parent.mkdir(parents=True, exist_ok=True)
        bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True, export_yup=True, export_image_format="NONE", export_apply=False, export_vertex_color="NONE")
        materials = ART_DIR / self.folder / "materials"
        materials.mkdir(exist_ok=True)
        names = list(dict.fromkeys(slot.name for made in shown for slot in made.data.materials))

        if self.groups:
            (materials / f"{self.name}.tres").write_text(MATERIAL.format(folder=f"art/{self.folder}", title=self.title, name=self.name), encoding="utf-8", newline="\n")

        write_once(path, SCENE_IMPORT)
        link_materials(path, {name: f"res://art/{self.folder}/materials/{name.removeprefix('M_')}.tres" for name in names})


# ---------- meshes ----------

def joined(pieces: list):
    if len(pieces) > 1:
        with bpy.context.temp_override(active_object=pieces[0], selected_editable_objects=pieces):
            bpy.ops.object.join()

    return pieces[0]


def reduce_to(piece, triangles: int) -> None:
    now = sum(len(polygon.vertices) - 2 for polygon in piece.data.polygons)

    if now <= triangles:
        return

    fewer = piece.modifiers.new("Fewer", "DECIMATE")
    fewer.ratio = triangles / now
    fewer.use_collapse_triangulate = True

    with bpy.context.temp_override(object=piece, active_object=piece):
        bpy.ops.object.modifier_apply(modifier=fewer.name)

    piece.data["unfolded"] = False


def unfold(piece) -> None:
    """Pieces without a layout of their own are unfolded by angle."""
    if piece.data["unfolded"]:
        return

    bpy.ops.object.select_all(action="DESELECT")
    piece.select_set(True)
    bpy.context.view_layer.objects.active = piece
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.0, area_weight=0.3)
    bpy.ops.object.mode_set(mode="OBJECT")


# ---------- Godot files ----------

def write_once(path: Path, template: str, **words) -> None:
    """The .import of a new file; an old one keeps its uid and what Godot added to it."""
    sidecar = path.with_name(path.name + ".import")

    if not sidecar.exists():
        sidecar.write_text(template.format(path=path.relative_to(PROJECT_DIR).as_posix(), **words), encoding="utf-8", newline="\n")


def link_materials(path: Path, material_paths: dict) -> None:
    """Point each material of the model at its .tres in the .import."""
    entries = [f'"{name}": {{\n"use_external/enabled": true,\n"use_external/fallback_path": "{found}",\n"use_external/path": "{found}"\n}}' for name, found in material_paths.items()]
    sidecar = path.with_name(path.name + ".import")
    text = sidecar.read_text(encoding="utf-8")
    start, end = text.index("_subresources="), text.index("\ngltf/naming_version")
    sidecar.write_text(text[:start] + '_subresources={\n"materials": {\n' + ",\n".join(entries) + "\n}\n}" + text[end:], encoding="utf-8", newline="\n")


def run(builders: dict) -> None:
    """Build the models named after "--", or all of them."""
    chosen = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

    for name in chosen or list(builders):
        builders[name]()
