extends GutTest
## A árvore que o vento derruba (WildsTreeFalls) cai na placa de vídeo: sai do MultiMesh do pedaço,
## entra no lote das que caem (WildsFallingBatch) e volta deitada. Nunca some nem aparece em dobro.

const KIND: WildsFlora.Kind = WildsFlora.Kind.BROADLEAF_ROUND
const PLANT: Vector2i = Vector2i(KIND, 0)
const HEIGHT: float = 8.0
const LONG_ENOUGH: float = 10.0
const FALL_INCLUDE: String = "res://art/shaders/tree_fall.gdshaderinc"

var _content: WildsChunkContent
var _falls: WildsTreeFalls
var _standing: Transform3D
var _lying: Transform3D


func before_each() -> void:
	var chunk: WildsChunk = WildsChunk.new(Vector2i.ZERO)
	var buffer: PackedFloat32Array = PackedFloat32Array()

	_standing = Transform3D(Basis(Vector3.UP, 0.7), Vector3(10.0, 2.0, 5.0))
	_lying = Transform3D(Basis(Vector3.RIGHT, PI / 2.0) * _standing.basis, _standing.origin)
	buffer.resize(WildsChunk.TRANSFORM_FLOATS)
	WildsChunkContent.write_transform(buffer, 0, _standing)
	chunk.flora[int(KIND)] = buffer
	_content = add_child_autofree(WildsChunkContent.build(chunk))
	_falls = add_child_autofree(WildsTreeFalls.new())


func test_a_falling_tree_is_drawn_by_the_batch_and_comes_back_lying() -> void:
	_fell()

	assert_eq(_drawn(), WildsChunkContent.NOTHING, "saiu do pedaço")
	assert_eq(_falling_counts(), [1], "um lugar em cada lote da espécie")

	_falls._process(LONG_ENOUGH)

	assert_true(_drawn().is_equal_approx(_lying), "voltou deitada")
	assert_eq(_falling_counts(), [0])
	assert_false(_falls.is_falling())


## O chão de cratera acerta a altura de todas as plantas enquanto as árvores ainda caem.
func test_nothing_draws_the_tree_in_the_chunk_while_it_falls() -> void:
	_fell()

	for group: MultiMeshInstance3D in _content.groups_of(KIND):
		_content.place(group, 0, _lying)

	assert_eq(_drawn(), WildsChunkContent.NOTHING, "duas árvores: uma caindo e outra já deitada")


func test_a_tree_struck_in_the_air_stops_falling() -> void:
	_fell()
	_content.set_base(KIND, 0, WildsChunkContent.NOTHING)
	_falls._process(0.01)

	assert_eq(_falling_counts(), [0])
	assert_eq(_drawn(), WildsChunkContent.NOTHING)


func test_restoring_the_world_stops_the_fall_and_stands_the_tree() -> void:
	_fell()
	_content.restore()
	_falls.clear()

	assert_eq(_falling_counts(), [0])
	assert_true(_drawn().is_equal_approx(_standing))


func test_a_batch_grows_and_reuses_its_places() -> void:
	var batch: WildsFallingBatch = WildsFallingBatch.of_kind(KIND)[0]
	var slots: Array = range(WildsFallingBatch.FIRST_CAPACITY + 4).map(
		func(_tree: int) -> int: return batch.add(_standing, Vector4.ONE)
	)

	autofree(batch)
	assert_eq(slots.filter(func(slot: int) -> bool: return slots.count(slot) > 1), [])
	batch.remove(slots[3])
	assert_eq(batch.add(_standing, Vector4.ONE), slots[3])


func test_a_falling_tree_looks_like_the_standing_one() -> void:
	for mesh: Mesh in WildsChunkContent.meshes_of(KIND):
		for surface in mesh.get_surface_count():
			_check_material(mesh.surface_get_material(surface))


func test_script_and_shader_agree_on_the_fall() -> void:
	var code: String = FileAccess.get_file_as_string(FALL_INCLUDE)

	assert_almost_eq(
		code.get_slice("FALL_BOUNCE_SECONDS = ", 1).to_float(), WildsTreeFalls.BOUNCE_SECONDS, 0.001
	)
	assert_true(ProjectSettings.has_setting("shader_globals/%s" % WildsTreeFalls.CLOCK_NAME))


func _check_material(standing: Material) -> void:
	var falling: ShaderMaterial = WildsFallingBatch.falling_material(standing)
	var base: BaseMaterial3D = standing as BaseMaterial3D

	if base == null:
		for uniform: Dictionary in (standing as ShaderMaterial).shader.get_shader_uniform_list():
			assert_eq(
				falling.get_shader_parameter(uniform["name"]),
				standing.get_shader_parameter(uniform["name"]),
				uniform["name"]
			)

		return

	assert_eq(falling.get_shader_parameter(&"albedo_texture"), base.albedo_texture)
	assert_eq(falling.get_shader_parameter(&"albedo_color"), base.albedo_color)
	assert_eq(falling.get_shader_parameter(&"roughness"), base.roughness)
	assert_eq(base.cull_mode, BaseMaterial3D.CULL_DISABLED, "o shader desenha os dois lados")


func _fell() -> void:
	_content.set_base(KIND, 0, _lying)
	_falls.start(_content, PLANT, _standing, _lying, HEIGHT)


func _drawn() -> Transform3D:
	return _content.placed_transform(_content.groups_of(KIND)[0], 0)


## Quantas árvores há em cada lote, sem repetir (todos os da espécie têm de concordar).
func _falling_counts() -> Array:
	var counts: Dictionary[int, bool] = {}

	for batch: WildsFallingBatch in _falls.get_children():
		counts[batch.count()] = true

	return counts.keys()
