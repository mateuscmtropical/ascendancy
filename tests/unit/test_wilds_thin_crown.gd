extends GutTest
## Na sombra e de longe as árvores usam a malha de verdade com menos cartões de folha
## (WildsThinCrown).

const TREE: WildsFlora.Kind = WildsFlora.Kind.BROADLEAF_ROUND
const PINE: WildsFlora.Kind = WildsFlora.Kind.PINE_FULL
const BARK_SURFACE: int = 0
const LEAF_SURFACE: int = 1
const CARD_PLANTS: Array[WildsFlora.Kind] = [
	TREE,
	WildsFlora.Kind.BUSH,
	WildsFlora.Kind.BERRY_BUSH,
	WildsFlora.Kind.APPLE_TREE,
	WildsFlora.Kind.OLD_TREE_WIDE,
]
## Parte da textura que o maior cartão aparado cobre.
const LARGEST_CARD: float = 0.65
## Parte do cartão aparado que as folhas da árvore comum pintam.
const PAINTED_SHARE: float = 0.38


func test_a_dense_crown_casts_its_shadow_with_fewer_cards() -> void:
	var tree: Mesh = WildsChunkContent.meshes_of(TREE)[0]
	var shadow: Mesh = WildsThinCrown.of(tree, WildsThinCrown.Use.SHADOW)
	var full: float = _leaf_area(tree) * PAINTED_SHARE
	var kept: float = _leaf_area(shadow)

	assert_lt(kept, full / 2.0, "most of the layers never show in the shadow")
	assert_gt(kept, full / 10.0, "enough leaves stay to close the shadow")
	assert_almost_eq(
		shadow.get_aabb().size, tree.get_aabb().size, Vector3.ONE, "the crown keeps its size"
	)


## O cartão recortado por alfa fazia a placa testar o mapa de sombra ponto por ponto: 1 ms na mata.
func test_the_shadow_of_a_crown_never_reads_the_leaf_texture() -> void:
	for kind in CARD_PLANTS:
		var shadow: Mesh = WildsThinCrown.of(
			WildsChunkContent.meshes_of(kind)[0], WildsThinCrown.Use.SHADOW
		)
		var alpha_tested: Array = range(shadow.get_surface_count()).filter(
			func(surface: int) -> bool:
				var leaves: ShaderMaterial = shadow.surface_get_material(surface) as ShaderMaterial

				return leaves != null and leaves.get_shader_parameter(&"use_alpha_scissor")
		)

		assert_eq(alpha_tested, [], WildsFlora.Kind.find_key(kind))


func test_a_sparse_crown_keeps_its_own_mesh() -> void:
	var pine: Mesh = WildsChunkContent.meshes_of(PINE)[0]

	for use: WildsThinCrown.Use in WildsThinCrown.Use.values():
		assert_eq(WildsThinCrown.of(pine, use), pine)


## Sem os níveis de detalhe o tronco inteiro ia para a sombra: triplicou os triângulos dela.
func test_the_trunk_goes_whole_into_the_shadow_with_its_detail_levels() -> void:
	var tree: Mesh = WildsChunkContent.meshes_of(TREE)[0]
	var shadow: Mesh = WildsThinCrown.of(tree, WildsThinCrown.Use.SHADOW)
	var levels: Dictionary = WildsThinCrown._lods_of(tree, BARK_SURFACE)

	assert_eq(_index_count(shadow, BARK_SURFACE), _index_count(tree, BARK_SURFACE))
	assert_gt(levels.size(), 0, "the import made some")
	assert_eq(WildsThinCrown._lods_of(shadow, BARK_SURFACE), levels)


## Casca é opaca: com recorte por alfa ela custava como folha na tela e na sombra.
func test_bark_is_never_alpha_tested() -> void:
	var barks: Array[BaseMaterial3D] = []

	for kind: WildsFlora.Kind in WildsFlora.Kind.values():
		barks.append_array(_barks_of(kind))

	assert_gt(barks.size(), 0)
	assert_eq(barks.filter(_is_alpha_tested).size(), 0)


func test_a_crown_gets_thinner_with_the_distance() -> void:
	var tree: Mesh = WildsChunkContent.meshes_of(TREE)[0]
	var middle: Mesh = WildsThinCrown.of(tree, WildsThinCrown.use_at(2))
	var far: Mesh = WildsThinCrown.of(tree, WildsThinCrown.use_at(3))

	assert_eq(WildsThinCrown.of(tree, WildsThinCrown.use_at(1)), tree, "whole around the player")
	assert_lt(_index_count(middle, LEAF_SURFACE), _index_count(tree, LEAF_SURFACE))
	assert_lt(_index_count(far, LEAF_SURFACE), _index_count(middle, LEAF_SURFACE))


func test_a_chunk_shows_the_crown_of_its_distance_and_gets_the_whole_one_back() -> void:
	var chunk: WildsChunk = WildsChunk.new(Vector2i.ZERO)
	var plants: PackedFloat32Array = PackedFloat32Array()
	var content: WildsChunkContent
	var tree: MultiMeshInstance3D
	var whole: Mesh
	var far: Mesh

	WildsFlora.append_transform(plants, Vector3(16.0, 0.0, 16.0), 0.0, Vector3.ONE)
	chunk.flora[TREE] = plants
	content = add_child_autofree(WildsChunkContent.build(chunk))
	tree = content.groups_of(TREE)[0]
	whole = tree.multimesh.mesh

	far = WildsThinCrown.of(whole, WildsThinCrown.Use.FAR)
	far = WildsPlantFade.worn_at(far, TREE, WildsThinCrown.Use.FAR)

	content.set_crown(WildsThinCrown.Use.FAR)
	assert_eq(tree.multimesh.mesh, far)

	content.set_crown(WildsThinCrown.Use.WHOLE)
	assert_eq(tree.multimesh.mesh, whole)
	assert_eq(tree.multimesh.buffer, plants, "a planta continua no lugar")

	content = add_child_autofree(WildsChunkContent.build(chunk, WildsThinCrown.Use.FAR))
	tree = content.groups_of(TREE)[0]
	assert_eq(tree.multimesh.mesh, far, "já nasce rala")

	content.set_crown(WildsThinCrown.Use.WHOLE)
	assert_eq(tree.multimesh.mesh, whole)


## Cruzar a divisa de um pedaço mandava de novo à placa as plantas de dezenas de outros.
func test_a_new_crown_does_not_send_the_plants_again() -> void:
	var content: WildsChunkContent = _content_with(TREE)
	var tree: MultiMeshInstance3D = content.groups_of(TREE)[0]
	var sent: PackedFloat32Array = tree.multimesh.buffer

	content._live_by_group[tree][3] += 1.0
	content.set_crown(WildsThinCrown.Use.FAR)

	assert_eq(tree.multimesh.buffer, sent)


## O tronco longe ficava no nível de perto, com triângulos menores que um ponto da tela.
func test_bark_takes_a_lighter_level_far_away_and_fruit_never() -> void:
	var content: WildsChunkContent = _content_with(WildsFlora.Kind.APPLE_TREE)
	var bark: MultiMeshInstance3D = content.groups_of(WildsFlora.Kind.APPLE_TREE)[0]
	var near: float = bark.lod_bias
	var rest: Array = content.groups_of(WildsFlora.Kind.APPLE_TREE).slice(1)
	var middle: float

	assert_almost_eq(
		near,
		WildsChunkContent.LOD_BIAS_BY_REACH[WildsChunkContent.Reach.TREE],
		0.001,
		"perto, como sempre"
	)
	content.set_crown(WildsThinCrown.Use.MIDDLE)
	middle = bark.lod_bias
	content.set_crown(WildsThinCrown.Use.FAR)

	assert_lt(middle, near)
	assert_lt(bark.lod_bias, middle)
	assert_true(rest.all(func(group: Node) -> bool: return group.lod_bias == near), "a fruta não")
	content.set_crown(WildsThinCrown.Use.WHOLE)
	assert_eq(bark.lod_bias, near)
	content = _content_with(TREE, WildsThinCrown.Use.FAR)
	assert_lt(content.groups_of(TREE)[0].lod_bias, middle, "já nasce leve")


## O vazio em volta da folha custa em cada camada da copa; tools_src/trim_leaf_cards.py apara.
func test_leaf_cards_are_cut_close_to_the_drawing() -> void:
	for kind: WildsFlora.Kind in CARD_PLANTS:
		var shares: Array[float] = []

		for mesh: Mesh in WildsChunkContent.meshes_of(kind):
			shares.append_array(_card_shares(mesh))

		assert_gt(shares.size(), 0)
		assert_lt(shares.max(), LARGEST_CARD, WildsFlora.Kind.find_key(kind))


func _content_with(
	kind: WildsFlora.Kind, use: WildsThinCrown.Use = WildsThinCrown.Use.WHOLE
) -> WildsChunkContent:
	var chunk: WildsChunk = WildsChunk.new(Vector2i.ZERO)
	var plants: PackedFloat32Array = PackedFloat32Array()

	WildsFlora.append_transform(plants, Vector3(16.0, 0.0, 16.0), 0.0, Vector3.ONE)
	chunk.flora[kind] = plants

	return add_child_autofree(WildsChunkContent.build(chunk, use))


## Parte da textura que cada cartão de folha da planta cobre (1 = o quadrado inteiro).
func _card_shares(mesh: Mesh) -> Array[float]:
	var shares: Array[float] = []

	for surface in mesh.get_surface_count():
		if WildsFoliage.is_foliage_material(mesh.surface_get_material(surface)):
			shares.append_array(_card_shares_of(mesh.surface_get_arrays(surface)))

	return shares


func _card_shares_of(arrays: Array) -> Array[float]:
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var shares: Array[float] = []

	shares.resize(ceili(float(indices.size()) / WildsThinCrown.CARD_INDICES))
	shares.fill(0.0)

	for first in range(0, indices.size(), 3):
		var corner: Vector2 = uvs[indices[first]]
		var side: Vector2 = uvs[indices[first + 1]] - corner
		var other: Vector2 = uvs[indices[first + 2]] - corner

		@warning_ignore("integer_division")
		shares[first / WildsThinCrown.CARD_INDICES] += absf(side.cross(other)) / 2.0

	return shares


func _is_alpha_tested(material: BaseMaterial3D) -> bool:
	return material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED


func _barks_of(kind: WildsFlora.Kind) -> Array[BaseMaterial3D]:
	var barks: Array[BaseMaterial3D] = []

	for mesh: Mesh in WildsChunkContent.meshes_of(kind):
		var bark: BaseMaterial3D = mesh.surface_get_material(BARK_SURFACE) as BaseMaterial3D

		if bark != null and bark.resource_name.contains("Bark"):
			barks.append(bark)

	return barks


func _index_count(mesh: Mesh, surface: int) -> int:
	return mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX].size()


## Área das folhas de mesh no nível mais fino.
func _leaf_area(mesh: Mesh) -> float:
	var arrays: Array = mesh.surface_get_arrays(LEAF_SURFACE)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var area: float = 0.0

	for first in range(0, indices.size(), 3):
		var corner: Vector3 = positions[indices[first]]
		var side: Vector3 = positions[indices[first + 1]] - corner

		area += side.cross(positions[indices[first + 2]] - corner).length() / 2.0

	return area
