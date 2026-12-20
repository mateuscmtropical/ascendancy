class_name WildsPaintedMesh
extends RefCounted
## Junta malhas numa só, com a cor em cada vértice: as formas simples dos lugares do plano
## (WildsPlaceShapes) e a massa de longe das casas. Um material serve para tudo, então o que entra
## aqui vira um desenho só.

## Reboco quase branco: dá a pincelada dos materiais da vila por cima da cor do vértice.
const GRAIN_TEXTURE: Texture2D = preload("res://art/town/textures/T_TownPlaster_BaseColor.png")
const GRAIN_SCALE: float = 0.35
## Cor média dela (sRGB), tirada da cor pedida para o resultado sair na cor pedida.
const GRAIN_AVERAGE: Color = Color(0.9, 0.89, 0.87)
const ARRAYS_META: StringName = &"arrays"

static var _material: StandardMaterial3D

var _vertices: PackedVector3Array = PackedVector3Array()
var _normals: PackedVector3Array = PackedVector3Array()
var _colors: PackedColorArray = PackedColorArray()


static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.albedo_texture = GRAIN_TEXTURE
		_material.uv1_triplanar = true
		_material.uv1_scale = Vector3.ONE * GRAIN_SCALE
		_material.roughness = 0.95
		_material.metallic_specular = 0.2

	return _material


## A cor do vértice que, com o grão por cima, dá `color` (sRGB).
static func tint_of(color: Color) -> Color:
	var wanted: Color = color.srgb_to_linear()
	var grain: Color = GRAIN_AVERAGE.srgb_to_linear()

	return Color(wanted.r / grain.r, wanted.g / grain.g, wanted.b / grain.b)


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
