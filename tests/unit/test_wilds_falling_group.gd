extends GutTest
## A árvore que o vento derruba (WildsTreeFalls) cai na placa de vídeo: o pedaço já a guarda
## deitada, e o grupo dela só muda de malha enquanto alguma cai (WildsFallingGroup).

const KIND: WildsFlora.Kind = WildsFlora.Kind.BROADLEAF_ROUND
const PLANT: Vector2i = Vector2i(KIND, 0)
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


func test_a_group_falls_and_then_is_drawn_as_before() -> void:
	var group: MultiMeshInstance3D = _content.groups_of(KIND)[0]
	var mesh: Mesh = group.multimesh.mesh

	_fell()
	await wait_process_frames(1)

	assert_true(_content.is_falling())
	assert_ne(group.multimesh.mesh, mesh, "a malha que sabe cair")
	assert_gt(_fall_seconds(group), 0.0)
	assert_almost_eq(_drawn().basis.y, _lying.basis.y, Vector3.ONE * 0.01, "já deitada no pedaço")

	_falls._process(LONG_ENOUGH)

	assert_false(_content.is_falling())
	assert_false(_falls.is_falling())
	assert_eq(group.multimesh.mesh, mesh)
	assert_false(group.multimesh.use_custom_data)

	await wait_process_frames(1)
	assert_eq(group.multimesh.buffer, _content.chunk().flora[int(KIND)], "deitada")


## O fim da queda mandava o grupo na hora, e o que mais mudasse nele no quadro (uma planta que o
## fogo esconde, o mundo restaurado) mandava de novo: agora vai tudo num envio só, no fim do quadro.
func test_the_end_of_a_fall_sends_the_group_once_with_the_rest_of_the_frame() -> void:
	var group: MultiMeshInstance3D = _content.groups_of(KIND)[0]

	_fell()
	await wait_process_frames(1)
	_content.finish_falls()
	_content.place(group, 0, _standing)

	assert_eq(_content._dirty_groups.keys(), _content.groups_of(KIND), "na fila do quadro, uma vez")

	await wait_process_frames(1)
	assert_true(_content._dirty_groups.is_empty())
	assert_eq(group.multimesh.buffer, _content._live_by_group[group], "com a planta mudada")


func test_restoring_the_world_sends_each_group_once() -> void:
	var group: MultiMeshInstance3D = _content.groups_of(KIND)[0]

	_fell()
	await wait_process_frames(1)
	_content.restore()

	assert_eq(_content._dirty_groups.keys(), _content.groups_of(KIND))

	await wait_process_frames(1)
	assert_eq(group.multimesh.buffer, _content.chunk().flora[int(KIND)])
	assert_almost_eq(_drawn().basis.y, _standing.basis.y, Vector3.ONE * 0.01, "de pé de novo")


## Com um lote único no mundo, a placa desenhava a árvore longe com todo o detalhe, sem corte por
## distância: a explosão ficava mais lenta do que com a conta no processador.
func test_a_falling_tree_keeps_the_reach_and_detail_of_its_group() -> void:
	var group: MultiMeshInstance3D = _content.groups_of(KIND)[0]
	var reach: float = group.visibility_range_end
	var nodes: int = _content.get_child_count()

	_fell()

	assert_gt(reach, 0.0)
	assert_eq(group.visibility_range_end, reach)
	assert_eq(_content.get_child_count(), nodes, "nenhum nó a mais")


## Compilado só na primeira queda, o shader parava o jogo por mais de um segundo. Junto vão a
## árvore e a casca com fuligem (SootyMaterials.warm), que o fogo da magia lança.
func test_the_falling_shaders_are_drawn_once_before_any_fall() -> void:
	var warmed: Array[Node]

	_falls.prepare(KIND)
	warmed = _falls.get_children()

	assert_gt(warmed.size(), 0)

	for instance: GeometryInstance3D in warmed:
		assert_true(instance.visible)
		assert_gt(instance.extra_cull_margin, 10000.0, "a câmera nunca a descarta")

	await wait_process_frames(3)
	assert_eq(_falls.get_child_count(), 0, "e some")


func test_a_tree_struck_in_the_air_stops_falling() -> void:
	var group: MultiMeshInstance3D = _content.groups_of(KIND)[0]

	_fell()
	_content.set_base(KIND, 0, WildsChunkContent.NOTHING)

	assert_eq(_fall_seconds(group), 0.0)


func test_restoring_the_world_stops_the_fall_and_stands_the_tree() -> void:
	_fell()
	_content.restore()
	_falls.clear()

	assert_false(_content.is_falling())
	assert_true(_drawn().is_equal_approx(_standing))


func test_a_chunk_that_leaves_takes_its_falls_along() -> void:
	_fell()
	remove_child(_content)

	assert_false(_falls.is_falling())
	add_child(_content)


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
	var falling: ShaderMaterial = WildsFallingGroup.falling_material(standing)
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
	_falls.start(_content, PLANT, _standing, _lying)


## Quanto a árvore leva para cair (0 na que não cai).
func _fall_seconds(group: MultiMeshInstance3D) -> float:
	return _content._falling.fall_of(group, 0).w


func _drawn() -> Transform3D:
	return _content.placed_transform(_content.groups_of(KIND)[0], 0)
