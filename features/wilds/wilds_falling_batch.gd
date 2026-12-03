class_name WildsFallingBatch
extends MultiMeshInstance3D
## As árvores de uma espécie que estão caindo agora, uma peça do modelo por lote, no mundo inteiro.
## Cada instância guarda a árvore em pé e a queda dela; quem gira é a placa (tree_fall.gdshaderinc),
## então árvore caindo não custa nada por quadro no processador. Usa a malha da árvore em pé com os
## materiais na versão que cai.

const FOLIAGE_SHADER: Shader = preload("res://art/shaders/foliage_canopy_falling.gdshader")
const BARK_SHADER: Shader = preload("res://art/shaders/tree_bark_falling.gdshader")
## Números por instância no buffer do MultiMesh: 12 da transformação e 4 da queda.
const STRIDE: int = 16
const FALL_OFFSET: int = 12
const FIRST_CAPACITY: int = 16

var _buffer: PackedFloat32Array = []
var _free_slots: PackedInt32Array = []
var _used: int = 0
var _is_dirty: bool = false


## Os lotes da espécie: um por peça do modelo e, se a sombra dela é de malha rala, outro só dela.
static func of_kind(kind: WildsFlora.Kind) -> Array[WildsFallingBatch]:
	var lift: float = (
		WildsFloraBreaker.size_of(kind, Transform3D.IDENTITY).x * WildsTreeFalls.TRUNK_LIFT
	)
	var batches: Array[WildsFallingBatch] = []

	for mesh: Mesh in WildsChunkContent.meshes_of(kind):
		var shadow_mesh: Mesh = WildsShadowMesh.of(mesh)
		var batch: WildsFallingBatch = _of_mesh(mesh, lift)

		batches.append(batch)

		if shadow_mesh == mesh:
			continue

		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch = _of_mesh(shadow_mesh, lift)
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		batches.append(batch)

	return batches


static func _of_mesh(mesh: Mesh, lift: float) -> WildsFallingBatch:
	var batch: WildsFallingBatch = WildsFallingBatch.new()
	var falling: Mesh = mesh.duplicate() as Mesh

	for surface in falling.get_surface_count():
		var material: ShaderMaterial = falling_material(falling.surface_get_material(surface))

		material.set_shader_parameter(&"fall_lift", lift)
		falling.surface_set_material(surface, material)

	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.use_custom_data = true
	batch.multimesh.mesh = falling
	# A árvore deita para fora da caixa dela em pé.
	batch.extra_cull_margin = falling.get_aabb().size.length() * 2.0
	batch._grow_to(FIRST_CAPACITY)

	return batch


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


## Põe uma árvore em pé em standing (do mundo) caindo como fall diz; devolve o lugar dela no lote.
func add(standing: Transform3D, fall: Vector4) -> int:
	var slot: int

	if _free_slots.is_empty():
		_grow_to(multimesh.instance_count * 2)

	slot = _free_slots[-1]
	_free_slots.resize(_free_slots.size() - 1)
	_used += 1
	_write(slot, standing, fall)

	return slot


func remove(slot: int) -> void:
	_free_slots.append(slot)
	_used -= 1
	_write(slot, WildsChunkContent.NOTHING, Vector4.ZERO)


func count() -> int:
	return _used


func _write(slot: int, placed: Transform3D, fall: Vector4) -> void:
	var offset: int = slot * STRIDE

	WildsChunkContent.write_transform(_buffer, offset, placed)

	for axis in 4:
		_buffer[offset + FALL_OFFSET + axis] = fall[axis]

	if not _is_dirty:
		_upload.call_deferred()

	_is_dirty = true


func _upload() -> void:
	multimesh.buffer = _buffer
	_is_dirty = false


func _grow_to(capacity: int) -> void:
	for slot in range(multimesh.instance_count, capacity):
		_free_slots.append(slot)

	_buffer.resize(capacity * STRIDE)
	multimesh.instance_count = capacity
	multimesh.buffer = _buffer
