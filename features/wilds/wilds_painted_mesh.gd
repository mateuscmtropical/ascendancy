class_name WildsPaintedMesh
extends RefCounted
## Junta malhas numa só, com a cor em cada vértice: as formas simples dos lugares do plano
## (WildsPlaceShapes) e a massa de longe das casas. Um material serve para tudo, então o que entra
## aqui vira um desenho só.

## Reboco quase branco: dá a pincelada dos materiais da vila por cima da cor do vértice.
const GRAIN_TEXTURE: Texture2D = preload("res://art/town/textures/T_TownPlaster_BaseColor.png")
## Cor média dela (sRGB), tirada da cor pedida para o resultado sair na cor pedida.
const GRAIN_AVERAGE: Color = Color(0.9, 0.89, 0.87)
const PAINTED_SHADER: Shader = preload("res://art/shaders/painted_mass.gdshader")
## A vidraça leva no alfa do vértice o sorteio dela (de 0 a PANE_DRAW), que diz se acende à noite;
## o resto da massa tem alfa 1. Duas vidraças no mesmo cubo de PANE_CELL metros acendem juntas.
const PANE_DRAW: float = 0.9
const PANE_CELL: float = 1.4
const ARRAYS_META: StringName = &"arrays"

static var _material: ShaderMaterial

var _vertices: PackedVector3Array = PackedVector3Array()
var _normals: PackedVector3Array = PackedVector3Array()
var _colors: PackedColorArray = PackedColorArray()


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = PAINTED_SHADER
		_material.set_shader_parameter(&"grain", GRAIN_TEXTURE)

	return _material


## A cor do vértice que, com o grão por cima, dá `color` (sRGB).
static func tint_of(color: Color) -> Color:
	var wanted: Color = color.srgb_to_linear()
	var grain: Color = GRAIN_AVERAGE.srgb_to_linear()

	return Color(wanted.r / grain.r, wanted.g / grain.g, wanted.b / grain.b, color.a)


## O alfa da vidraça que está em `spot`, sempre o mesmo para o mesmo lugar da peça.
static func pane_draw(spot: Vector3) -> float:
	return posmod(hash(Vector3i((spot / PANE_CELL).floor())), 100) * 0.01 * PANE_DRAW


func triangle_count() -> int:
	@warning_ignore("integer_division")
	return _vertices.size() / 3


## arrays: as de uma superfície (Mesh.surface_get_arrays); a cor (linear) multiplica a do vértice.
func add_surface(arrays: Array, placed: Transform3D, tint: Color) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var has_colors: bool = arrays[Mesh.ARRAY_COLOR] != null
	var upright: Basis = placed.basis.inverse().transposed()

	for vertex: int in arrays[Mesh.ARRAY_INDEX]:
		_vertices.append(placed * points[vertex])
		_normals.append((upright * normals[vertex]).normalized())
		_colors.append(tint * arrays[Mesh.ARRAY_COLOR][vertex] if has_colors else tint)


## As vidraças de um modelo: como add_surface, e cada triângulo com o sorteio da vidraça dele.
func add_panes(arrays: Array, placed: Transform3D, tint: Color) -> void:
	var first: int = _colors.size()

	add_surface(arrays, placed, tint)

	for corner in range(first, _colors.size(), 3):
		var middle: Vector3 = _vertices[corner] + _vertices[corner + 1] + _vertices[corner + 2]
		var draw: float = pane_draw(middle / 3.0)

		for index in 3:
			_colors[corner + index].a = draw


## Mais uma cópia de uma malha pintada inteira (as arrays dela, sem índice), posta em `placed`. Tudo
## em conta nativa: juntar as centenas de peças de um pedaço não pode travar o quadro.
func add_copy(arrays: Array, placed: Transform3D) -> void:
	var upright: Transform3D = Transform3D(placed.basis.inverse().transposed(), Vector3.ZERO)

	_vertices.append_array(placed * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	_normals.append_array(upright * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array))
	_colors.append_array(arrays[Mesh.ARRAY_COLOR])


## keeps_arrays: guarda as arrays na própria malha, para quem for copiá-la (add_copy) não ter de
## pedi-las de volta à placa, o que trava o quadro.
func commit(keeps_arrays: bool = false) -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	var arrays: Array = []

	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material())

	if keeps_arrays:
		mesh.set_meta(ARRAYS_META, arrays)

	return mesh
