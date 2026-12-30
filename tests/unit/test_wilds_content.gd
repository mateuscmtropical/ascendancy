extends GutTest
## Regras do que nasce sobre o mundo gerado: plantas (world/wilds_flora.gd) e quem as desenha
## (features/wilds/).

const SEED: int = 20261128
const OTHER_SEED: int = 7
## Pedaços varridos (de 3 em 3) à procura de floresta, campo e planalto.
const SURVEY_SIDE: int = 12
const FRUIT_BY_KIND: Dictionary[WildsFlora.Kind, WildsFlora.Fruit] = {
	WildsFlora.Kind.APPLE_TREE: WildsFlora.Fruit.APPLE,
	WildsFlora.Kind.ORANGE_TREE: WildsFlora.Fruit.ORANGE,
	WildsFlora.Kind.BERRY_BUSH: WildsFlora.Fruit.BERRY,
}

var _terrain: WildsTerrain
var _survey: Array[WildsChunk] = []


func before_all() -> void:
	_terrain = WildsTerrain.new(SEED)

	for chunk_index in SURVEY_SIDE * SURVEY_SIDE:
		@warning_ignore("integer_division")
		var coords: Vector2i = Vector2i(chunk_index % SURVEY_SIDE, chunk_index / SURVEY_SIDE)

		_survey.append(WildsChunkBuilder.build(_terrain, coords * 3))


func test_same_seed_places_the_same_flora() -> void:
	var first: WildsChunk = WildsChunkBuilder.build(WildsTerrain.new(SEED), Vector2i(-3, 5))
	var again: WildsChunk = WildsChunkBuilder.build(WildsTerrain.new(SEED), Vector2i(-3, 5))
	var other: WildsChunk = WildsChunkBuilder.build(WildsTerrain.new(OTHER_SEED), Vector2i(-3, 5))

	assert_false(first.flora.is_empty())
	assert_eq(first.flora, again.flora)
	assert_eq(first.fruit, again.fruit)
	assert_eq(first.obstacles, again.obstacles)
	assert_ne(first.flora, other.flora, "outra semente, outro mato")


func test_flora_respects_biome_and_stays_dry() -> void:
	var strays: int = 0
	var planted: int = 0

	for chunk: WildsChunk in _survey:
		strays += _count_chunk_strays(chunk)
		planted += _count_all_plants(chunk)

	assert_gt(planted, 1000)
	assert_eq(strays, 0, "nada nasce fora do bioma, do clima ou dentro da água")


func test_forest_grows_more_trees_than_meadow() -> void:
	var trees_by_biome: Dictionary[WildsTerrain.Biome, int] = {
		WildsTerrain.Biome.MEADOW: 0, WildsTerrain.Biome.FOREST: 0, WildsTerrain.Biome.HIGHLAND: 0
	}
	var chunks_by_biome: Dictionary[WildsTerrain.Biome, int] = trees_by_biome.duplicate()

	for chunk: WildsChunk in _survey:
		var middle: Vector2 = chunk.area().get_center()
		var biome: WildsTerrain.Biome = _terrain.biome_at(middle.x, middle.y)

		trees_by_biome[biome] += _count_plants(chunk, WildsFlora.Kind.BROADLEAF_ROUND)
		trees_by_biome[biome] += _count_plants(chunk, WildsFlora.Kind.PINE_FULL)
		chunks_by_biome[biome] += 1

	assert_gt(chunks_by_biome[WildsTerrain.Biome.MEADOW], 0, "a varredura tem campo")
	assert_gt(chunks_by_biome[WildsTerrain.Biome.FOREST], 0, "a varredura tem floresta")
	assert_gt(
		(
			float(trees_by_biome[WildsTerrain.Biome.FOREST])
			/ chunks_by_biome[WildsTerrain.Biome.FOREST]
		),
		4.0 * trees_by_biome[WildsTerrain.Biome.MEADOW] / chunks_by_biome[WildsTerrain.Biome.MEADOW]
	)


func test_spires_rise_in_the_meadow_not_in_the_forest() -> void:
	var spires_by_biome: Dictionary[WildsTerrain.Biome, int] = {
		WildsTerrain.Biome.MEADOW: 0, WildsTerrain.Biome.FOREST: 0, WildsTerrain.Biome.HIGHLAND: 0
	}

	for chunk: WildsChunk in _survey:
		var middle: Vector2 = chunk.area().get_center()
		var biome: WildsTerrain.Biome = _terrain.biome_at(middle.x, middle.y)

		spires_by_biome[biome] += _count_plants(chunk, WildsFlora.Kind.SPIRE_TALL)

	assert_gt(spires_by_biome[WildsTerrain.Biome.MEADOW], 0, "pináculo é a marca do campo")
	assert_lt(
		float(spires_by_biome[WildsTerrain.Biome.FOREST]),
		spires_by_biome[WildsTerrain.Biome.MEADOW] / 4.0
	)


func test_only_fruit_species_bear_fruit() -> void:
	var bearing: Dictionary[WildsFlora.Kind, WildsFlora.Fruit] = {}
	var rules: Dictionary[WildsFlora.Kind, WildsFloraRule] = WildsFlora.rules()

	for kind: WildsFlora.Kind in rules:
		if rules[kind].fruit >= 0:
			bearing[kind] = rules[kind].fruit as WildsFlora.Fruit

	assert_eq(bearing, FRUIT_BY_KIND)


func test_fruit_marks_sit_on_bearing_plants() -> void:
	var mismatches: int = 0
	var marked: int = 0

	for chunk: WildsChunk in _survey:
		mismatches += _count_fruit_mismatches(chunk)
		marked += chunk.fruit.size()

	assert_gt(marked, 0, "a varredura tem fruta")
	assert_eq(mismatches, 0, "cada fruta marcada é uma planta que dá essa fruta, e só ela")


func test_every_species_has_a_model() -> void:
	var missing: Array[String] = []

	for kind: int in WildsFlora.Kind.values():
		var path: String = WildsChunkContent.MODEL_BY_KIND.get(kind, "")

		if not ResourceLoader.exists(path):
			missing.append(WildsFlora.Kind.keys()[kind])

	assert_eq(missing, [] as Array[String])


func test_content_draws_each_species_and_shadows_can_turn_off() -> void:
	var chunk: WildsChunk = _richest_chunk()
	var content: WildsChunkContent = add_child_autofree(WildsChunkContent.build(chunk))
	var instances: Array[Node] = content.find_children("*", "MultiMeshInstance3D", false, false)
	var shadow_only: Array[Node] = instances.filter(_is_shadow_only)
	var shown: Array[Node] = instances.filter(
		func(instance: Node) -> bool: return not _is_shadow_only(instance)
	)
	var drawn: int = 0
	var unbounded: int = 0

	for instance: MultiMeshInstance3D in shown:
		drawn += instance.multimesh.instance_count
		unbounded += int(instance.visibility_range_end <= 0.0)

	assert_gt(shadow_only.size(), 0, "a copa faz sombra pela malha rala")
	assert_eq(
		shadow_only.size() + shown.filter(_casts_shadow).size(),
		shown.filter(_is_tall).size(),
		"toda planta alta faz sombra uma vez só, e o chão nenhuma"
	)
	content.set_shadowed(false)
	assert_eq(instances.filter(_is_visible_caster).size(), 0, "sem sombra ligada, nada faz sombra")

	assert_eq(drawn, _count_drawn_parts(chunk))
	assert_eq(unbounded, 0, "todo grupo some com a distância")


func test_obstacles_collide_only_when_solid() -> void:
	var chunk: WildsChunk = _richest_chunk()
	var content: WildsChunkContent = add_child_autofree(WildsChunkContent.build(chunk))
	var nodes_before: int = content.get_child_count()
	var body: StaticBody3D

	content.set_solid(true)
	body = content.get_node("Obstacles")

	assert_gt(chunk.obstacles.size(), 0)
	assert_eq(body.get_shape_owners().size(), chunk.obstacles.size())
	assert_eq(content.get_child_count(), nodes_before + 1)
	assert_eq(body.get_child_count(), 0, "um nó por tronco engasgava a explosão")
	content.set_solid(false)
	assert_false(content.is_solid())


func test_chunk_world_obstacles_are_shifted_to_the_world_and_follow_what_still_stands() -> void:
	var chunk: WildsChunk = WildsChunk.new(Vector2i(2, -1))

	chunk.obstacles = PackedVector3Array([Vector3(5.0, 0.5, 7.0), Vector3(9.0, 1.0, 3.0)])
	chunk.obstacles.remove_at(1)

	assert_eq(
		chunk.world_obstacles(),
		PackedVector3Array([Vector3(2.0 * WildsChunk.SIZE + 5.0, -WildsChunk.SIZE + 7.0, 0.5)]),
		"(x, z, raio) no mundo; o tronco que caiu já não está"
	)


func test_chunk_knows_its_water_without_the_terrain() -> void:
	var water_points: int = 0
	var wet_points: int = 0

	for chunk in _survey:
		var hits: Vector2i = _water_hits(chunk)

		water_points += hits.x
		wet_points += hits.y

	assert_gt(water_points, 20, "a varredura acha rio ou lago")
	assert_gt(float(wet_points) / water_points, 0.9, "o pedaço sabe onde é água")


## Pedaço da varredura com mais espécies diferentes.
func _richest_chunk() -> WildsChunk:
	var richest: WildsChunk = _survey[0]

	for chunk: WildsChunk in _survey:
		if chunk.flora.size() > richest.flora.size():
			richest = chunk

	return richest


## Quantas instâncias o pedaço desenha: cada planta uma vez por peça do modelo dela.
func _count_drawn_parts(chunk: WildsChunk) -> int:
	var drawn: int = 0

	for key: int in chunk.flora:
		var parts: int = WildsChunkContent.meshes_of(WildsFlora.kind_of(key)).size()
		@warning_ignore("integer_division")
		var plants: int = chunk.flora[key].size() / WildsChunk.TRANSFORM_FLOATS

		drawn += plants * parts

	return drawn


func _is_shadow_only(instance: MultiMeshInstance3D) -> bool:
	return instance.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func _casts_shadow(instance: MultiMeshInstance3D) -> bool:
	return instance.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _is_visible_caster(instance: MultiMeshInstance3D) -> bool:
	return instance.visible and _casts_shadow(instance)


func _is_tall(instance: MultiMeshInstance3D) -> bool:
	return instance.visibility_range_end > WildsPlantFade.group_end_of(WildsFlora.Kind.FLOWER_TALL)


## A marca de cada fruta tem de ser igual às plantas da espécie que a dá, sem sobra.
func _count_fruit_mismatches(chunk: WildsChunk) -> int:
	var mismatches: int = 0
	var expected_keys: int = 0

	for kind: WildsFlora.Kind in FRUIT_BY_KIND:
		var plants: PackedFloat32Array = chunk.flora.get(kind, PackedFloat32Array())
		var marks: PackedFloat32Array = chunk.fruit.get(FRUIT_BY_KIND[kind], PackedFloat32Array())

		mismatches += int(plants != marks)
		expected_keys += int(not plants.is_empty())

	return mismatches + absi(chunk.fruit.size() - expected_keys)


func _count_chunk_strays(chunk: WildsChunk) -> int:
	var strays: int = 0

	for key: int in chunk.flora:
		strays += _count_strays(chunk, key)

	return strays


func _count_all_plants(chunk: WildsChunk) -> int:
	var plants: int = 0

	for key: int in chunk.flora:
		@warning_ignore("integer_division")
		plants += chunk.flora[key].size() / WildsChunk.TRANSFORM_FLOATS

	return plants


## Plantas da espécie no pedaço, somando as células em que o chão miúdo vem repartido.
func _count_plants(chunk: WildsChunk, kind: WildsFlora.Kind) -> int:
	var floats: int = 0

	for key: int in chunk.flora:
		floats += chunk.flora[key].size() * int(WildsFlora.kind_of(key) == kind)

	@warning_ignore("integer_division")
	return floats / WildsChunk.TRANSFORM_FLOATS


## Plantas do grupo fora do lugar: bioma em que a espécie não nasce, clima errado ou pé na água.
func _count_strays(chunk: WildsChunk, key: int) -> int:
	var rule: WildsFloraRule = WildsFlora.rules()[WildsFlora.kind_of(key)]
	var plants: PackedFloat32Array = chunk.flora[key]
	var corner: Vector3 = chunk.origin()
	var strays: int = 0
	@warning_ignore("integer_division")
	var plant_count: int = plants.size() / WildsChunk.TRANSFORM_FLOATS

	for plant in plant_count:
		var x: float = corner.x + plants[plant * WildsChunk.TRANSFORM_FLOATS + 3]
		var z: float = corner.z + plants[plant * WildsChunk.TRANSFORM_FLOATS + 11]
		var density: float = rule.density_at(
			_terrain.forest_share(x, z), _terrain.highland_share(x, z)
		)
		var temperature: float = _terrain.temperature_at(x, z)
		var placed: Transform3D = WildsChunk.read_transform(
			plants, plant * WildsChunk.TRANSFORM_FLOATS
		)
		var stretch: float = placed.basis.y.length() / placed.basis.x.length()
		# As de beira de lagoa, que se conhecem pela forma, têm o frio delas.
		var is_pond_tree: bool = stretch >= WildsPondTrees.STRETCH.x - 0.001
		var coldest: float = WildsPondTrees.COLDEST if is_pond_tree else rule.temperature.x
		var is_in_climate: bool = temperature >= coldest and temperature <= rule.temperature.y

		strays += int(density <= 0.0 or not is_in_climate or _terrain.is_water_at(x, z))

	return strays


## Vértices do pedaço no meio da água pelo WildsTerrain (x) e quantos deles o pedaço sabe que
## são água (y).
func _water_hits(chunk: WildsChunk) -> Vector2i:
	var hits: Vector2i = Vector2i.ZERO
	var samples: int = WildsChunk.SAMPLES_PER_SIDE

	for sample in samples * samples:
		@warning_ignore("integer_division")
		var cell: Vector2 = Vector2(sample % samples, sample / samples)
		var point: Vector2 = chunk.area().position + cell * WildsChunk.CELL
		var depth: float = (
			_terrain.water_level_at(point.x, point.y) - _terrain.height_at(point.x, point.y)
		)
		var is_deep: bool = depth > 0.3

		hits += Vector2i(int(is_deep), int(is_deep and chunk.is_wet_at(point.x, point.y)))

	return hits
