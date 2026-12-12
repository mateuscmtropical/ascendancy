"""Alaúde do menestrel da taverna: art/props/menestrel_lute.glb.

Modelado aqui em código, sem malha de terceiros: corpo em pera (bojo de aduelas claras e escuras,
tampo de abeto com a rosácea, a boca e a ponte), braço com escala de ébano e trastes, cravelheiro
dobrado para trás com as cravelhas dos dois lados, seis cordas. Uma só cor de vértice no material
(sem textura): barato e legível de longe.

Origem no meio do tampo; o comprimento corre em +Z do Blender (+Y no Godot) e o tampo olha para
-Y do Blender (+Z no Godot). Marcadores vazios: hand_left (a mão do braço, perto da pestana) e
hand_right (a mão que dedilha, entre a boca e a ponte).

Uso:
  blender -b --factory-startup -P tools_src/build_lute.py
"""

import itertools
import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

OUTPUT_PATH = Path(__file__).resolve().parent.parent / "art" / "props" / "menestrel_lute.glb"
BODY_HALF_LENGTH = 0.25
BODY_STATIONS = 17
STAVES = 14
NUT_Z = 0.52
STRING_COUNT = 6
SPRUCE = "D9B27C"
LIGHT_STAVE = "B9783E"
DARK_STAVE = "8A5128"
EBONY = "2B1D16"
MAPLE = "C48F55"
GUT = "EADFC4"
BRASS = "C9A24A"
PEG = "3B2618"
ROSETTE = "6B4426"


def linear(channel: float) -> float:
    """Canal sRGB (0 a 1) para linear: a cor de vértice do glTF é linear."""
    return channel / 12.92 if channel <= 0.04045 else ((channel + 0.055) / 1.055) ** 2.4


def color_of(code: str) -> tuple:
    return (*[linear(int(code[index : index + 2], 16) / 255.0) for index in (0, 2, 4)], 1.0)


class Lute:
    """Malha única: cada face guarda a própria cor."""

    def __init__(self) -> None:
        self.mesh = bmesh.new()
        self.colors = []

    def paint_new(self, first: int, code: str) -> None:
        self.mesh.faces.ensure_lookup_table()
        self.colors.extend([color_of(code)] * (len(self.mesh.faces) - len(self.colors)))
        assert len(self.colors) == len(self.mesh.faces) and first <= len(self.colors)

    def quad(self, points: list, code: str) -> None:
        first = len(self.mesh.faces)
        self.mesh.faces.new([self.mesh.verts.new(point) for point in points])
        self.paint_new(first, code)

    def beam(self, start: tuple, end: tuple, width: float, thick: float, code: str) -> None:
        """Barra de seção retangular de start a end; a largura corre em x, a espessura em y."""
        first = len(self.mesh.faces)
        along = (Vector(end) - Vector(start)).normalized()
        side = Vector((1.0, 0.0, 0.0))
        up = along.cross(side).normalized()
        corners = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        ring = [[Vector(origin) + side * sx * width / 2 + up * sy * thick / 2 for sx, sy in corners]
                for origin in (start, end)]
        verts = [[self.mesh.verts.new(point) for point in loop] for loop in ring]

        for index in range(4):
            following = (index + 1) % 4
            self.mesh.faces.new([verts[0][index], verts[0][following], verts[1][following], verts[1][index]])

        self.mesh.faces.new(list(reversed(verts[0])))
        self.mesh.faces.new(verts[1])
        self.paint_new(first, code)

    def peg(self, base: Vector, side: float, code: str) -> None:
        first = len(self.mesh.faces)
        turn = Matrix.Rotation(side * math.pi / 2.0, 4, "Y")
        bmesh.ops.create_cone(
            self.mesh, cap_ends=True, segments=6, radius1=0.008, radius2=0.011, depth=0.05,
            matrix=Matrix.Translation(base + Vector((side * 0.045, 0.0, 0.0))) @ turn,
        )
        self.paint_new(first, code)

    def ball(self, center: Vector, radius: float, code: str) -> None:
        first = len(self.mesh.faces)
        bmesh.ops.create_uvsphere(
            self.mesh, u_segments=8, v_segments=6, radius=radius, matrix=Matrix.Translation(center)
        )
        self.paint_new(first, code)

    def disc(self, center: tuple, radius: float, code: str, sides: int = 16) -> None:
        first = len(self.mesh.faces)
        verts = [
            self.mesh.verts.new((center[0] + radius * math.cos(a), center[1], center[2] + radius * math.sin(a)))
            for a in [2.0 * math.pi * index / sides for index in range(sides)]
        ]
        self.mesh.faces.new(verts)
        self.paint_new(first, code)


def half_width(unit: float) -> float:
    """Meia-largura do corpo em pera pelo comprimento (0 = fundo bojudo, 1 = onde nasce o braço)."""
    return 0.17 * max(math.sin(math.pi * unit**0.75), 0.0) ** 0.8 + 0.04 * unit**3


def station_z(index: int) -> float:
    return -BODY_HALF_LENGTH + 2.0 * BODY_HALF_LENGTH * index / (BODY_STATIONS - 1)


def build_body(lute: Lute) -> None:
    """Bojo de meia pera (aduelas) e o tampo plano de abeto em y = 0."""
    stations = []

    for index in range(BODY_STATIONS):
        unit = index / (BODY_STATIONS - 1)
        width = half_width(unit)
        ring = [
            lute.mesh.verts.new((width * math.cos(math.pi * step / STAVES), 0.95 * width * math.sin(math.pi * step / STAVES), station_z(index)))
            for step in range(STAVES + 1)
        ]
        stations.append(ring)

    for (low, high), step in itertools.product(list(zip(stations, stations[1:])), range(STAVES)):
        first = len(lute.mesh.faces)
        lute.mesh.faces.new([low[step], low[step + 1], high[step + 1], high[step]])
        lute.paint_new(first, LIGHT_STAVE if step % 2 == 0 else DARK_STAVE)

    for index, sign in itertools.product(range(BODY_STATIONS - 1), (1.0, -1.0)):
        z_low, z_high = station_z(index), station_z(index + 1)
        w_low, w_high = stations[index][0].co.x, stations[index + 1][0].co.x
        points = [(0.0, 0.0, z_low), (sign * w_low, 0.0, z_low), (sign * w_high, 0.0, z_high), (0.0, 0.0, z_high)]

        lute.quad(points if sign < 0 else list(reversed(points)), SPRUCE)


def build_front(lute: Lute) -> None:
    """Rosácea, boca e ponte sobre o tampo."""
    lute.disc((0.0, -0.002, 0.06), 0.075, ROSETTE)
    lute.disc((0.0, -0.004, 0.06), 0.052, EBONY)
    lute.disc((0.0, -0.006, 0.06), 0.044, BRASS, sides=3)
    lute.disc((0.0, -0.008, 0.06), 0.040, EBONY)
    lute.beam((-0.085, -0.014, -0.15), (0.085, -0.014, -0.15), 0.03, 0.026, EBONY)


def build_neck(lute: Lute) -> None:
    """Braço, escala de ébano, trastes, pestana, cravelheiro dobrado para trás e cravelhas."""
    lute.beam((0.0, 0.012, 0.2), (0.0, 0.012, NUT_Z), 0.058, 0.05, MAPLE)
    lute.beam((0.0, -0.016, 0.22), (0.0, -0.016, NUT_Z), 0.052, 0.012, EBONY)

    for fret in range(7):
        z = 0.27 + 0.034 * fret
        lute.beam((0.0, -0.024, z), (0.0, -0.024, z + 0.004), 0.056, 0.006, GUT)

    lute.beam((0.0, -0.024, NUT_Z), (0.0, -0.024, NUT_Z + 0.008), 0.056, 0.012, GUT)

    toward_back = Vector((0.0, 0.93, 0.37)).normalized()
    start = Vector((0.0, 0.012, NUT_Z))
    end = start + toward_back * 0.19

    lute.beam(start, end, 0.062, 0.05, MAPLE)
    lute.beam(start + Vector((0.0, -0.02, 0.0)), end + Vector((0.0, -0.02, 0.0)), 0.05, 0.01, EBONY)

    for index in range(4):
        base = start + toward_back * (0.03 + 0.04 * index)
        lute.peg(base, 1.0, PEG)
        lute.peg(base + toward_back * 0.02, -1.0, PEG)

    lute.ball(end + toward_back * 0.01, 0.034, MAPLE)


def build_strings(lute: Lute) -> None:
    for index in range(STRING_COUNT):
        slot = index - (STRING_COUNT - 1) / 2.0
        lute.beam((slot * 0.0185, -0.03, -0.15), (slot * 0.0085, -0.03, NUT_Z), 0.003, 0.003, GUT)


def attach_materials_and_export(lute: Lute) -> None:
    mesh = bpy.data.meshes.new("menestrel_lute")
    lute.mesh.to_mesh(mesh)

    layer = mesh.color_attributes.new("Color", "BYTE_COLOR", "CORNER")

    # os cantos de cada polígono são contíguos e na ordem dos polígonos: uma cor por canto, em fila
    per_corner = [lute.colors[polygon.index] for polygon in mesh.polygons for _ in range(polygon.loop_total)]
    layer.data.foreach_set("color", [channel for color in per_corner for channel in color])

    material = bpy.data.materials.new("M_Lute")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    shader = nodes["Principled BSDF"]
    vertex_color = nodes.new("ShaderNodeVertexColor")

    vertex_color.layer_name = "Color"
    material.node_tree.links.new(vertex_color.outputs["Color"], shader.inputs["Base Color"])
    shader.inputs["Roughness"].default_value = 0.55
    mesh.materials.append(material)
    mesh.polygons.foreach_set("use_smooth", [False] * len(mesh.polygons))

    piece = bpy.data.objects.new("menestrel_lute", mesh)
    bpy.context.scene.collection.objects.link(piece)

    for name, position in {"hand_left": (0.0, -0.03, 0.36), "hand_right": (0.02, -0.03, -0.06)}.items():
        marker = bpy.data.objects.new(name, None)
        marker.location = position
        bpy.context.scene.collection.objects.link(marker)

    OUTPUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(OUTPUT_PATH), export_format="GLB", export_yup=True,
        export_vertex_color="ACTIVE", export_active_vertex_color_when_no_material=True, use_visible=True,
    )
    print(f"BUILT menestrel_lute: {sum(len(p.vertices) - 2 for p in mesh.polygons)} triângulos, {[round(v, 3) for v in piece.dimensions]}")


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    built = Lute()
    build_body(built)
    build_front(built)
    build_neck(built)
    build_strings(built)
    attach_materials_and_export(built)
