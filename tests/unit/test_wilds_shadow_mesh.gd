extends GutTest
## A sombra das árvores usa a malha de verdade com menos cartões de folha (WildsShadowMesh).

const TREE: WildsFlora.Kind = WildsFlora.Kind.BROADLEAF_ROUND
const PINE: WildsFlora.Kind = WildsFlora.Kind.PINE_FULL
const BARK_SURFACE: int = 0
const LEAF_SURFACE: int = 1
const RIM: float = 0.05


func test_a_dense_crown_casts_its_shadow_with_fewer_cards() -> void:
	var tree: Mesh = WildsChunkContent.meshes_of(TREE)[0]
	var shadow: Mesh = WildsShadowMesh.of(tree)
	var full: int = _index_count(tree, LEAF_SURFACE)
	var kept: int = _index_count(shadow, LEAF_SURFACE)

	assert_lt(float(kept), full / 3.0, "most of the layers never show in the shadow")
	assert_gt(float(kept), full / 10.0, "enough cards stay to close the shadow")
	assert_almost_eq(
		shadow.get_aabb().size, tree.get_aabb().size, Vector3.ONE, "the crown keeps its size"
	)


func test_a_sparse_crown_keeps_its_own_mesh() -> void:
	var pine: Mesh = WildsChunkContent.meshes_of(PINE)[0]

	assert_eq(WildsShadowMesh.of(pine), pine)


## Sem os níveis de detalhe o tronco inteiro ia para a sombra: triplicou os triângulos dela.
func test_the_trunk_goes_whole_into_the_shadow_with_its_detail_levels() -> void:
	var tree: Mesh = WildsChunkContent.meshes_of(TREE)[0]
	var shadow: Mesh = WildsShadowMesh.of(tree)
	var levels: Dictionary = WildsShadowMesh._lods_of(tree, BARK_SURFACE)

	assert_eq(_index_count(shadow, BARK_SURFACE), _index_count(tree, BARK_SURFACE))
	assert_gt(levels.size(), 0, "the import made some")
	assert_eq(WildsShadowMesh._lods_of(shadow, BARK_SURFACE), levels)


## Casca é opaca: com recorte por alfa ela custava como folha na tela e na sombra.
func test_bark_is_never_alpha_tested() -> void:
	var barks: Array[BaseMaterial3D] = []

	for kind: WildsFlora.Kind in WildsFlora.Kind.values():
		barks.append_array(_barks_of(kind))

	assert_gt(barks.size(), 0)
	assert_eq(barks.filter(_is_alpha_tested).size(), 0)


## A borda vazia do cartão custa em cada camada da copa; tools_src/trim_leaf_cards.py apara.
func test_leaf_cards_have_no_empty_border() -> void:
	var leaf_uvs: PackedVector2Array = PackedVector2Array()

	for kind: WildsFlora.Kind in [TREE, WildsFlora.Kind.FLOWER_BUSH]:
		var mesh: Mesh = WildsChunkContent.meshes_of(kind)[0]
		var leaf: int = LEAF_SURFACE if kind == TREE else 0

		leaf_uvs.append_array(mesh.surface_get_arrays(leaf)[Mesh.ARRAY_TEX_UV])

	assert_gt(leaf_uvs.size(), 0)
	assert_eq(Array(leaf_uvs).filter(_is_on_the_card_rim).size(), 0)


func _is_on_the_card_rim(uv: Vector2) -> bool:
	var inside: Vector2 = uv.posmod(1.0)

	return minf(inside.x, inside.y) < RIM or maxf(inside.x, inside.y) > 1.0 - RIM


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
