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
const TREES_WITH_LIGHT_LEVEL: Array[WildsFlora.Kind] = [
	TREE,
	WildsFlora.Kind.BROADLEAF_TALL,
	WildsFlora.Kind.BROADLEAF_SLIM,
	WildsFlora.Kind.BROADLEAF_FULL,
	WildsFlora.Kind.BROADLEAF_WIDE,
	WildsFlora.Kind.APPLE_TREE,
	WildsFlora.Kind.ORANGE_TREE,
	WildsFlora.Kind.OLD_TREE_WIDE,
	WildsFlora.Kind.OLD_TREE_TALL,
]
## Até estes metros da câmera a copa tem todos os cartões.
const WHOLE_CROWN_REACH: float = 28.0
## Parte da textura que o maior cartão aparado cobre: o tufo é redondo, e quatro cantos em volta
## dele já levam mais de 0,8.
const LARGEST_CARD: float = 0.86
## Corte de alfa de cada textura de cartão (WildsFoliage.STYLE_CONFIG); dela o teste olha um ponto a
## cada TEXEL_STEP.
const CUT_BY_TEXTURE: Dictionary[String, float] = {
	"res://art/nature/Leaves_NormalTree_C.png": 0.2,
	"res://art/town/trees/textures/T_LeafCluster.png": 0.5,
}
const TEXEL_STEP: int = 3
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
	var levels: Dictionary = MeshLods.of(tree, BARK_SURFACE)

	assert_eq(_index_count(shadow, BARK_SURFACE), _index_count(tree, BARK_SURFACE))
	assert_gt(levels.size(), 0, "the import made some")
	assert_eq(MeshLods.of(shadow, BARK_SURFACE), levels)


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

	assert_eq(
		_index_count(WildsThinCrown.of(tree, WildsThinCrown.use_at(1)), LEAF_SURFACE),
		_index_count(tree, LEAF_SURFACE),
		"whole around the player"
	)
	assert_lt(_index_count(middle, LEAF_SURFACE), _index_count(tree, LEAF_SURFACE))
	assert_lt(_index_count(far, LEAF_SURFACE), _index_count(middle, LEAF_SURFACE))

	for thin: Mesh in [middle, far]:
		var corners: int = thin.surface_get_arrays(LEAF_SURFACE)[Mesh.ARRAY_VERTEX].size()

		assert_eq(corners * 6, _index_count(thin, LEAF_SURFACE) * 4, "cartões de quatro cantos")


## Entre o jogador e os anéis de copa rala iam todas as camadas: as árvores mais caras da mata.
func test_a_whole_crown_has_a_level_with_half_the_cards_for_the_way_out() -> void:
	for kind in TREES_WITH_LIGHT_LEVEL:
		var crown: Vector2i = _card_surface_of(kind)
		var mesh: Mesh = WildsChunkContent.meshes_of(kind)[crown.x]
		var whole: Mesh = WildsThinCrown.of(mesh, WildsThinCrown.Use.WHOLE)
		var levels: Dictionary = MeshLods.of(whole, crown.y)
		@warning_ignore("integer_division")
		var cards: int = _index_count(mesh, crown.y) / WildsThinCrown.CARD_INDICES
		var label: String = WildsFlora.Kind.find_key(kind)

		assert_eq(_index_count(whole, crown.y), _index_count(mesh, crown.y), label)
		assert_eq(levels.size(), 1, label)
		assert_eq(
			levels.values()[0].size(), ceili(cards / 2.0) * WildsThinCrown.CARD_INDICES, label
		)
		assert_gt(_distance_of_level(levels.keys()[0]), WHOLE_CROWN_REACH, label)


func test_a_bush_never_loses_cards_around_the_player() -> void:
	for kind: WildsFlora.Kind in [WildsFlora.Kind.BUSH, WildsFlora.Kind.FLOWER_BUSH]:
		var mesh: Mesh = WildsChunkContent.meshes_of(kind)[0]

		assert_eq(WildsThinCrown.of(mesh, WildsThinCrown.Use.WHOLE), mesh)


## De longe quatro triângulos por cartão davam poucos pontos a cada um: metade pinta o mesmo.
func test_a_far_crown_has_the_same_cards_with_half_the_triangles() -> void:
	for kind in CARD_PLANTS:
		WildsChunkContent.meshes_of(kind).map(_check_far_cards.bind(WildsFlora.Kind.find_key(kind)))


func test_the_far_card_holds_every_painted_point_and_stays_in_the_texture() -> void:
	for path in CUT_BY_TEXTURE:
		var card: PackedVector2Array = WildsLeafOutlines.CARD_BY_TEXTURE[path]
		var image: Image = Image.load_from_file(ProjectSettings.globalize_path(path))

		for corner in card:
			assert_true(Rect2(0.0, 0.0, 1.0, 1.0).has_point(corner), "fora, a textura se repete")

		assert_eq(_count_cut_texels(image, CUT_BY_TEXTURE[path], card), 0, path)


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

	far = WildsThinCrown.of(WildsChunkContent.meshes_of(TREE)[0], WildsThinCrown.Use.FAR)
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


## Peça do modelo e superfície dela em que estão os cartões de folha da espécie.
func _card_surface_of(kind: WildsFlora.Kind) -> Vector2i:
	var meshes: Array = WildsChunkContent.meshes_of(kind)

	for piece in meshes.size():
		var surface: int = range(meshes[piece].get_surface_count()).find_custom(
			_is_card_surface.bind(meshes[piece])
		)

		if surface >= 0:
			return Vector2i(piece, surface)

	return Vector2i(-1, -1)


func _is_card_surface(surface: int, mesh: Mesh) -> bool:
	return WildsThinCrown._is_cut_by_alpha(mesh.surface_get_material(surface))


## Metros da câmera em que o motor passa para o nível de erro error, em 1080p com 60 graus.
func _distance_of_level(error: float) -> float:
	var bias: float = WildsChunkContent.LOD_BIAS_BY_REACH[WildsChunkContent.Reach.TREE]

	return error * bias * 1080.0 / (2.0 * tan(deg_to_rad(30.0)))


func _check_far_cards(mesh: Mesh, label: String) -> void:
	for surface in mesh.get_surface_count():
		var material: Material = mesh.surface_get_material(surface)
		var hexagons: Array = mesh.surface_get_arrays(surface)
		var squares: Array

		if not _is_card_surface(surface, mesh):
			continue

		squares = hexagons.duplicate()
		WildsThinCrown._square_cards(
			squares, WildsLeafOutlines.CARD_BY_TEXTURE[WildsThinCrown._texture_of(material)]
		)
		assert_eq(
			squares[Mesh.ARRAY_INDEX].size() * 2,
			hexagons[Mesh.ARRAY_INDEX].size(),
			"%s: metade" % label
		)
		assert_lt(
			_worst_card_change(hexagons, squares),
			0.02,
			"%s: mesmo tamanho e lado da frente" % label
		)


## Maior diferença entre um cartão e o de quatro cantos dele: para onde olha e quanto mede a textura
## inteira nele (m2), que é o tamanho em que as folhas saem pintadas.
func _worst_card_change(hexagons: Array, squares: Array) -> float:
	var worst: float = 0.0

	@warning_ignore("integer_division")
	for card in squares[Mesh.ARRAY_INDEX].size() / WildsThinCrown.FAR_CARD_TRIANGLES.size():
		var before: Vector3 = _texture_size(hexagons, card * WildsThinCrown.CARD_INDICES + 3)
		var after: Vector3 = _texture_size(squares, card * WildsThinCrown.FAR_CARD_TRIANGLES.size())

		worst = maxf(worst, before.distance_to(after) / before.length())

	return worst


## Perpendicular ao triângulo que começa em first, do tamanho da textura inteira no plano dele.
func _texture_size(arrays: Array, first: int) -> Vector3:
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX].slice(first, first + 3)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var side: Vector3 = positions[corners[1]] - positions[corners[0]]
	var other: Vector3 = positions[corners[2]] - positions[corners[0]]
	var painted: Vector2 = uvs[corners[1]] - uvs[corners[0]]

	return side.cross(other) / absf(painted.cross(uvs[corners[2]] - uvs[corners[0]]))


## Pontos pintados da textura que ficam fora do cartão.
func _count_cut_texels(image: Image, cut: float, card: PackedVector2Array) -> int:
	var columns: int = ceili(float(image.get_width()) / TEXEL_STEP)
	var rows: int = ceili(float(image.get_height()) / TEXEL_STEP)
	var missing: int = 0

	for index in columns * rows:
		@warning_ignore("integer_division")
		var texel: Vector2i = Vector2i(index % columns, index / columns) * TEXEL_STEP
		var spot: Vector2 = (Vector2(texel) + Vector2.ONE * 0.5) / Vector2(image.get_size())
		var is_painted: bool = image.get_pixelv(texel).a > cut

		missing += int(is_painted and not Geometry2D.is_point_in_polygon(spot, card))

	return missing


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
