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

static var _falling_by_mesh: Dictionary[Mesh, Mesh] = {}

## A malha que volta quando ninguém mais cai.
var standing_mesh: Mesh

var _group: MultiMeshInstance3D
## A queda de cada instância (ver fallen_matrix no shader); zero na que não cai.
var _falls: PackedFloat32Array = []


func _init(group: MultiMeshInstance3D, kind: WildsFlora.Kind) -> void:
	_group = group
	standing_mesh = group.multimesh.mesh
	_falls.resize(group.multimesh.instance_count * FALL_FLOATS)
	_reshape(falling_mesh(standing_mesh, kind), true)
	# A árvore em pé fica fora da caixa dela deitada.
	group.extra_cull_margin = standing_mesh.get_aabb().size.length() * 2.0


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
		falling = standing.duplicate() as ShaderMaterial
		falling.shader = FOLIAGE_SHADER

		return falling

	falling.shader = BARK_SHADER

	if base == null:
		return falling

	falling.set_shader_parameter(&"albedo_color", base.albedo_color)
	falling.set_shader_parameter(&"use_vertex_color", base.vertex_color_use_as_albedo)
	falling.set_shader_parameter(&"roughness", base.roughness)
	falling.set_shader_parameter(&"specular", base.metallic_specular)

	if base.albedo_texture != null:
		falling.set_shader_parameter(&"albedo_texture", base.albedo_texture)

	if base.normal_enabled:
		falling.set_shader_parameter(&"normal_texture", base.normal_texture)
		falling.set_shader_parameter(&"normal_depth", base.normal_scale)

	return falling


## A instância index cai como fall diz (ver fallen_matrix no shader).
func drop(index: int, fall: Vector4) -> void:
	for axis in FALL_FLOATS:
		_falls[index * FALL_FLOATS + axis] = fall[axis]


func land(index: int) -> void:
	drop(index, Vector4.ZERO)


## Manda para a placa as transformações do grupo (sem a queda, como WildsChunkContent as guarda).
func upload(transforms: PackedFloat32Array) -> void:
	var buffer: PackedFloat32Array = PackedFloat32Array()

	for index in _group.multimesh.instance_count:
		var offset: int = index * FLOATS
		var fall_offset: int = index * FALL_FLOATS

		buffer.append_array(transforms.slice(offset, offset + FLOATS))
		buffer.append_array(_falls.slice(fall_offset, fall_offset + FALL_FLOATS))

	_group.multimesh.buffer = buffer


## Ninguém mais cai: o grupo volta a ser como antes da queda.
func finish(transforms: PackedFloat32Array) -> void:
	_reshape(standing_mesh, false)
	_group.extra_cull_margin = 0.0
	_group.multimesh.buffer = transforms


func _reshape(mesh: Mesh, has_falls: bool) -> void:
	var multimesh: MultiMesh = _group.multimesh
	var count: int = multimesh.instance_count

	multimesh.instance_count = 0
	multimesh.use_custom_data = has_falls
	multimesh.instance_count = count
	multimesh.mesh = mesh
