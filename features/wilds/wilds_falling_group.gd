class_name WildsFallingGroup
extends RefCounted
## Um grupo de árvores do pedaço (MultiMeshInstance3D de WildsChunkContent) enquanto alguma delas
## cai. A árvore já está gravada deitada; o número a mais de cada instância diz a queda, e a placa
## (tree_fall.gdshaderinc) a mostra em pé, caindo e deitada: nada muda por quadro no processador. Só
## existe durante a queda; antes e depois o grupo usa a malha e os materiais de sempre.

const FOLIAGE_SHADER: Shader = preload("res://art/shaders/foliage_canopy_falling.gdshader")
const BARK_SHADER: Shader = preload("res://art/shaders/tree_bark_falling.gdshader")
const FLOATS: int = WildsChunk.TRANSFORM_FLOATS
const FALL_FLOATS: int = 4
## Transformação e queda de uma instância, juntas, como o MultiMesh as recebe.
const STRIDE: int = FLOATS + FALL_FLOATS

static var _falling_by_mesh: Dictionary[Mesh, Mesh] = {}

## A malha que volta quando ninguém mais cai.
var standing_mesh: Mesh

var _group: MultiMeshInstance3D
## Cada instância e a queda dela (ver fallen_matrix no shader); queda zero na que não cai.
var _buffer: PackedFloat32Array


## buffer: as instâncias do grupo como interleaved as junta.
func _init(group: MultiMeshInstance3D, kind: WildsFlora.Kind, buffer: PackedFloat32Array) -> void:
	_group = group
	_buffer = buffer
	standing_mesh = group.multimesh.mesh
	_reshape(falling_mesh(standing_mesh, kind), true)
	# A árvore em pé fica fora da caixa dela deitada.
	group.extra_cull_margin = standing_mesh.get_aabb().size.length() * 2.0


## As transformações de um grupo com a queda (falls: índice -> queda) de cada uma no meio.
@warning_ignore("integer_division")
static func interleaved(
	transforms: PackedFloat32Array, falls: Dictionary[int, Vector4] = {}
) -> PackedFloat32Array:
	var still: PackedFloat32Array = PackedFloat32Array()
	var buffer: PackedFloat32Array = PackedFloat32Array()

	still.resize(FALL_FLOATS)

	for index in transforms.size() / FLOATS:
		buffer.append_array(transforms.slice(index * FLOATS, (index + 1) * FLOATS))
		buffer.append_array(still)

	return delayed(buffer, falls)


## buffer (de interleaved) com as quedas de agora.
static func delayed(
	buffer: PackedFloat32Array, falls: Dictionary[int, Vector4]
) -> PackedFloat32Array:
	for index in falls:
		_write_fall(buffer, index, falls[index])

	return buffer


## A malha da árvore com os materiais na versão que cai.
static func falling_mesh(standing: Mesh, kind: WildsFlora.Kind) -> Mesh:
	var lift: float = (
		WildsFloraBreaker.size_of(kind, Transform3D.IDENTITY).x * WildsTreeFalls.TRUNK_LIFT
	)
	var falling: Mesh = _falling_by_mesh.get(standing)

	if falling != null:
		return falling

	falling = standing.duplicate() as Mesh

	for surface in falling.get_surface_count():
		var material: ShaderMaterial = falling_material(falling.surface_get_material(surface))

		material.set_shader_parameter(&"fall_lift", lift)
		falling.surface_set_material(surface, material)

	_falling_by_mesh[standing] = falling

	return falling


## O material da árvore em pé na versão que cai, com a mesma aparência.
static func falling_material(standing: Material) -> ShaderMaterial:
	var falling: ShaderMaterial = ShaderMaterial.new()
	var base: BaseMaterial3D = standing as BaseMaterial3D

	if WildsFoliage.is_foliage_material(standing):
		return WildsFoliage.with_shader(standing, FOLIAGE_SHADER)

	falling.shader = BARK_SHADER

	if base == null:
		return falling

	falling.set_shader_parameter(&"albedo_color", base.albedo_color)
	falling.set_shader_parameter(&"use_vertex_color", base.vertex_color_use_as_albedo)
	falling.set_shader_parameter(&"roughness", base.roughness)
	falling.set_shader_parameter(&"specular", base.metallic_specular)

	if base.albedo_texture != null:
		falling.set_shader_parameter(&"albedo_texture", base.albedo_texture)

	if base.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED:
		falling.set_shader_parameter(&"fade_start", base.distance_fade_max_distance)
		falling.set_shader_parameter(&"fade_end", base.distance_fade_min_distance)

	if base.normal_enabled:
		falling.set_shader_parameter(&"normal_texture", base.normal_texture)
		falling.set_shader_parameter(&"normal_depth", base.normal_scale)

	return falling


## A instância index cai como fall diz (ver fallen_matrix no shader).
func drop(index: int, fall: Vector4) -> void:
	_write_fall(_buffer, index, fall)


## A queda da instância index agora (zero na que não cai).
func fall_of(index: int) -> Vector4:
	var offset: int = index * STRIDE + FLOATS

	return Vector4(_buffer[offset], _buffer[offset + 1], _buffer[offset + 2], _buffer[offset + 3])


func place(index: int, placed: Transform3D) -> void:
	WildsChunkContent.write_transform(_buffer, index * STRIDE, placed)


## As instâncias de indices mudaram para o que está em transforms, caindo como falls diz ou paradas.
func change(
	indices: PackedInt32Array, falls: Dictionary[int, Vector4], transforms: PackedFloat32Array
) -> void:
	for index in indices:
		place(index, WildsChunkContent.read_transform(transforms, index * FLOATS))
		drop(index, falls.get(index, Vector4.ZERO))


## Manda o grupo para a placa.
func upload() -> void:
	_group.multimesh.buffer = _buffer


## Ninguém mais cai: o grupo volta a ser como antes da queda. Quem chama manda as instâncias para a
## placa junto com o que mais mudar nelas no quadro (WildsChunkContent).
func finish() -> void:
	_reshape(standing_mesh, false)
	_group.extra_cull_margin = 0.0
	WildsThinCrown.allow_swaps(_group.multimesh)


static func _write_fall(buffer: PackedFloat32Array, index: int, fall: Vector4) -> void:
	var offset: int = index * STRIDE + FLOATS

	for axis in FALL_FLOATS:
		buffer[offset + axis] = fall[axis]


func _reshape(mesh: Mesh, has_falls: bool) -> void:
	var multimesh: MultiMesh = _group.multimesh
	var count: int = multimesh.instance_count

	multimesh.instance_count = 0
	multimesh.use_custom_data = has_falls
	multimesh.instance_count = count
	multimesh.mesh = mesh
