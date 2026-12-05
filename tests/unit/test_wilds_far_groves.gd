extends GutTest
## Os pedaços de longe de um bloco dividem um desenho por malha (WildsFarGroves): menos desenhos,
## as mesmas plantas nos mesmos lugares, e o pedaço que muda recebe os dele de volta.

const SEED: int = 20261128
## Pedaços varridos (de 3 em 3) à procura de mata.
const SURVEY_SIDE: int = 16
const NEIGHBOR: Vector2i = Vector2i(1, 0)

var _terrain: WildsTerrain
var _groves: WildsFarGroves
var _contents: Array[WildsChunkContent] = []


func before_all() -> void:
	_terrain = WildsTerrain.new(SEED)


func before_each() -> void:
	var coords: Vector2i = _wooded_chunk()

	_groves = add_child_autoqfree(WildsFarGroves.new())
	_contents.assign([_far_content(coords), _far_content(coords + NEIGHBOR)])

	for content in _contents:
		_groves.watch(content.chunk().coords, content)


func test_a_far_chunk_makes_one_draw_per_mesh() -> void:
	var apart: int = _visible_groups()
	var meshes: Dictionary[Mesh, bool] = {}

	for content in _contents:
		meshes.merge(_meshes_of(content))

	_groves.flush()

	assert_gt(apart, _groves.draw_count(), "a mata tem o mesmo modelo em várias células")
	assert_lte(_groves.draw_count(), meshes.size() * _contents.size())
	assert_eq(
		_groves.grove_of(_contents[0].chunk().coords).draw_count(), _meshes_of(_contents[0]).size()
	)
	assert_eq(_visible_groups(), 0, "o pedaço juntado para de desenhar as plantas altas")


## O sorteio de cor de cada árvore sai da posição dela no mundo, bit a bit: nem o canto nem os
## números das plantas podem ser refeitos.
func test_the_plants_keep_their_exact_numbers() -> void:
	var content: WildsChunkContent = _contents[0]
	var apart: Dictionary[Mesh, PackedFloat32Array] = _plants_by_mesh(content)
	var grove: WildsFarGrove

	_groves.flush()
	grove = _groves.grove_of(content.chunk().coords)

	assert_eq(grove.global_transform, content.global_transform)
	assert_eq(grove.meshes().size(), apart.size())

	for mesh in apart:
		assert_true(grove.plants_of(mesh) == apart[mesh], mesh.resource_name)


func test_a_chunk_that_changes_draws_itself_first() -> void:
	var changed: WildsChunkContent = _contents[0]
	var group: MultiMeshInstance3D = changed.far_draws().keys()[0]

	_groves.flush()
	changed.place(group, 0, WildsChunkContent.NOTHING)

	assert_null(_groves.grove_of(changed.chunk().coords), "quem mudou se desenha sozinho")
	assert_true(group.visible)
	assert_eq(_groves.draw_count(), _meshes_of(_contents[1]).size(), "o vizinho continua junto")


## O estouro varre e queima a relva de dezenas de pedaços em volta: se cada um devolvesse as
## árvores por isso, no pior segundo ninguém estaria junto.
func test_ground_plants_that_change_leave_the_far_draws_alone() -> void:
	var swept: WildsChunkContent = _contents[0]
	var grass: MultiMeshInstance3D = swept.flora_groups().keys().filter(_is_ground.bind(swept))[0]

	_groves.flush()
	swept.place(grass, 0, WildsChunkContent.NOTHING)

	assert_not_null(_groves.grove_of(swept.chunk().coords))
	assert_gt(swept.far_draws().size(), 0, "com a relva mexida o pedaço ainda pode ser juntado")


## O motor escolhe o detalhe pelo desenho inteiro: o do pedaço leva a margem que cobre a diferença
## para a célula mais próxima, e nenhuma árvore perde detalhe por ter sido juntada.
func test_joined_draws_keep_at_least_the_detail_of_the_cells() -> void:
	var content: WildsChunkContent = _contents[0]
	var group: MultiMeshInstance3D = content.far_draws().keys()[0]
	var grove: WildsFarGrove
	var joined: MultiMeshInstance3D

	_groves.flush()
	grove = _groves.grove_of(content.chunk().coords)
	joined = grove.get_children().filter(_draws_mesh.bind(group.multimesh.mesh))[0]

	assert_gt(WildsFarGrove.DETAIL_MARGIN, 1.0)
	assert_almost_eq(joined.lod_bias, group.lod_bias * WildsFarGrove.DETAIL_MARGIN, 0.0001)
	assert_gt(joined.visibility_range_end, group.visibility_range_end - 0.001)


func test_a_chunk_left_alone_comes_together_again_with_the_change() -> void:
	var changed: WildsChunkContent = _contents[0]
	var group: MultiMeshInstance3D = changed.far_draws().keys()[0]
	var mesh: Mesh = group.multimesh.mesh

	_groves.flush()
	changed.place(group, 0, WildsChunkContent.NOTHING)
	await wait_process_frames(2)

	_groves._process(WildsFarGroves.REST_SECONDS / 2.0)
	assert_null(_groves.grove_of(changed.chunk().coords), "ainda no sossego")

	_groves._process(WildsFarGroves.REST_SECONDS)
	assert_not_null(_groves.grove_of(changed.chunk().coords))
	assert_false(group.visible)
	assert_true(
		_groves.grove_of(changed.chunk().coords).plants_of(mesh) == _plants_by_mesh(changed)[mesh]
	)


func test_a_chunk_that_comes_near_draws_itself() -> void:
	var near: WildsChunkContent = _contents[0]

	_groves.flush()
	near.set_crown(WildsThinCrown.Use.MIDDLE)

	assert_null(_groves.grove_of(near.chunk().coords))
	assert_eq(near.far_draws().size(), 0)
	assert_gt(_visible_groups(), 0)

	_groves._process(WildsFarGroves.REST_SECONDS * 2.0)
	assert_null(_groves.grove_of(near.chunk().coords), "perto, ninguém o junta")


func test_a_chunk_that_casts_shadows_draws_itself() -> void:
	var shadowed: WildsChunkContent = _contents[0]

	_groves.flush()
	shadowed.set_shadowed(true)

	assert_null(_groves.grove_of(shadowed.chunk().coords))
	assert_eq(shadowed.far_draws().size(), 0)


func test_a_chunk_that_leaves_takes_its_draws() -> void:
	_groves.flush()
	_groves.forget(_contents[0].chunk().coords)

	assert_eq(_groves.draw_count(), _meshes_of(_contents[1]).size())


## Árvores que cada uma já é um grupo só: juntar não poupa nada, e o pedaço fica como está.
func test_a_chunk_with_nothing_to_join_is_left_alone() -> void:
	var grove: WildsFarGrove = add_child_autoqfree(WildsFarGrove.new())
	var content: WildsChunkContent = _contents[0]
	var lone: WildsChunkContent
	var chunk: WildsChunk = WildsChunkBuilder.build(_terrain, content.chunk().coords)

	for key: int in chunk.flora.keys():
		if key >= WildsFlora.Kind.size() * 2:
			chunk.flora.erase(key)

	lone = WildsChunkContent.build(chunk, WildsThinCrown.Use.FAR)
	add_child_autoqfree(lone)
	lone.set_shadowed(false)
	grove.gather(lone)

	assert_gt(lone.far_draws().size(), 0)
	assert_false(grove.is_holding())
	assert_eq(grove.draw_count(), 0)


func _far_content(coords: Vector2i) -> WildsChunkContent:
	var chunk: WildsChunk = WildsChunkBuilder.build(_terrain, coords)
	var content: WildsChunkContent = WildsChunkContent.build(chunk, WildsThinCrown.Use.FAR)

	content.position = chunk.origin()
	add_child_autoqfree(content)
	content.set_shadowed(false)

	return content


## Primeiro pedaço da varredura com a mesma árvore em mais de uma célula, ele e o vizinho.
func _wooded_chunk() -> Vector2i:
	for index in SURVEY_SIDE * SURVEY_SIDE:
		@warning_ignore("integer_division")
		var coords: Vector2i = Vector2i(index % SURVEY_SIDE, index / SURVEY_SIDE) * 3

		if _is_wooded(coords) and _is_wooded(coords + NEIGHBOR):
			return coords

	return Vector2i.ZERO


func _is_wooded(coords: Vector2i) -> bool:
	var chunk: WildsChunk = WildsChunkBuilder.build(_terrain, coords)
	var cells: Array = range(WildsFlora.FOREST_CELLS * WildsFlora.FOREST_CELLS)
	var wooded: Array = cells.filter(_has_tall_broadleaf.bind(chunk))

	return wooded.size() > 1


func _has_tall_broadleaf(cell: int, chunk: WildsChunk) -> bool:
	return chunk.flora.has(WildsFlora.kind_key(WildsFlora.Kind.BROADLEAF_TALL, cell))


func _meshes_of(content: WildsChunkContent) -> Dictionary[Mesh, bool]:
	var meshes: Dictionary[Mesh, bool] = {}

	for group in content.far_draws():
		meshes[group.multimesh.mesh] = true

	return meshes


## Malha -> plantas dela, na ordem dos grupos do pedaço.
func _plants_by_mesh(content: WildsChunkContent) -> Dictionary[Mesh, PackedFloat32Array]:
	var plants: Dictionary[Mesh, PackedFloat32Array] = {}
	var draws: Dictionary[MultiMeshInstance3D, PackedFloat32Array] = content.far_draws()

	for group in draws:
		var mesh: Mesh = group.multimesh.mesh

		plants[mesh] = plants.get(mesh, PackedFloat32Array()) + draws[group]

	return plants


func _visible_groups() -> int:
	var count: int = 0

	for content in _contents:
		count += content.flora_groups().keys().filter(_is_tall_and_drawn.bind(content)).size()

	return count


func _draws_mesh(draw: MultiMeshInstance3D, mesh: Mesh) -> bool:
	return draw.multimesh.mesh == mesh


func _is_ground(group: MultiMeshInstance3D, content: WildsChunkContent) -> bool:
	var kind: WildsFlora.Kind = WildsFlora.kind_of(content.key_of(group))

	return WildsChunkContent.reach_of(kind) == WildsChunkContent.Reach.GROUND


func _is_tall_and_drawn(group: MultiMeshInstance3D, content: WildsChunkContent) -> bool:
	var kind: WildsFlora.Kind = WildsFlora.kind_of(content.key_of(group))
	var is_tall: bool = WildsChunkContent.reach_of(kind) != WildsChunkContent.Reach.GROUND

	return (
		is_tall
		and group.visible
		and group.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	)


## Um pedaço saindo da cena (ainda na fila de soltar) muda as plantas por um restore tardio: ele
## voltava para a fila de juntar e o _regroup quebrava sem o pedaço.
func test_a_forgotten_chunk_that_changes_is_not_regrouped() -> void:
	var leaving: WildsChunkContent = _contents[0]
	var group: MultiMeshInstance3D = leaving.far_draws().keys()[0]

	_groves.flush()
	_groves.forget(leaving.chunk().coords)
	leaving.place(group, 0, WildsChunkContent.NOTHING)
	await wait_process_frames(2)
	_groves._process(WildsFarGroves.REST_SECONDS * 2.0)

	assert_true(_groves.is_settled())
	assert_engine_error_count(0)
