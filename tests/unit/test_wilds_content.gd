extends GutTest
## Regras do que nasce sobre o mundo gerado: plantas (world/wilds_flora.gd), bichos
## (world/wilds_fauna.gd) e quem desenha e cuida deles (features/wilds/).

const SEED: int = 20261128
const OTHER_SEED: int = 7
## Pedaços varridos (de 3 em 3) à procura de floresta, campo e planalto.
const SURVEY_SIDE: int = 12
const FRUIT_BY_KIND: Dictionary[WildsFlora.Kind, WildsFlora.Fruit] = {
	WildsFlora.Kind.APPLE_TREE: WildsFlora.Fruit.APPLE,
	WildsFlora.Kind.ORANGE_TREE: WildsFlora.Fruit.ORANGE,
	WildsFlora.Kind.BERRY_BUSH: WildsFlora.Fruit.BERRY,
}
const FILLING_KINDS: Array[WildsFlora.Kind] = [
	WildsFlora.Kind.BUSH,
	WildsFlora.Kind.BROADLEAF_ROUND,
	WildsFlora.Kind.BROADLEAF_TALL,
	WildsFlora.Kind.BROADLEAF_SLIM,
	WildsFlora.Kind.PINE_FULL,
	WildsFlora.Kind.PINE_SLIM,
]
const NEAR_SPOT: Vector3 = Vector3(6.0, 0.0, 4.0)
const FAR_SPOT: Vector3 = Vector3(400.0, 0.0, 4.0)

var _terrain: WildsTerrain
var _survey: Array[WildsChunk] = []


func before_all() -> void:
	_terrain = WildsTerrain.new(SEED)

	for chunk_index in SURVEY_SIDE * SURVEY_SIDE:
		@warning_ignore("integer_division")
		var coords: Vector2i = Vector2i(chunk_index % SURVEY_SIDE, chunk_index / SURVEY_SIDE)

		_survey.append(WildsChunkBuilder.build(_terrain, coords * 3))


func test_same_seed_places_the_same_flora_and_animals() -> void:
	var first: WildsChunk = WildsChunkBuilder.build(WildsTerrain.new(SEED), Vector2i(-3, 5))
	var again: WildsChunk = WildsChunkBuilder.build(WildsTerrain.new(SEED), Vector2i(-3, 5))
	var other: WildsChunk = WildsChunkBuilder.build(WildsTerrain.new(OTHER_SEED), Vector2i(-3, 5))

	assert_false(first.flora.is_empty())
	assert_eq(first.flora, again.flora)
	assert_eq(first.fruit, again.fruit)
	assert_eq(first.obstacles, again.obstacles)
	assert_eq(first.animal_species, again.animal_species)
	assert_eq(first.animal_spots, again.animal_spots)
	assert_ne(first.flora, other.flora, "outra semente, outro mato")


func test_flora_respects_biome_and_stays_dry() -> void:
	var strays: int = 0
	var planted: int = 0

	for chunk: WildsChunk in _survey:
		strays += _count_chunk_strays(chunk)
		planted += _count_all_plants(chunk)

	assert_gt(planted, 1000)
	assert_eq(strays, 0, "nada nasce fora do bioma, do clima ou dentro da água")


## Num grupo de 64 m a placa desenha também as árvores de trás da câmera.
func test_the_species_that_fill_the_forest_come_in_small_groups() -> void:
	var checked: int = 0

	for chunk: WildsChunk in _survey:
		for kind: WildsFlora.Kind in FILLING_KINDS:
			checked += _check_small_groups(chunk, kind)

	assert_gt(checked, 100)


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


func test_animal_cap_holds() -> void:
	var alive: int = 0

	for chunk: WildsChunk in _survey:
		alive += WildsFauna.admitted_count(alive, chunk.animal_species.size())

	assert_eq(WildsFauna.admitted_count(WildsFauna.CAP, 4), 0)
	assert_eq(WildsFauna.admitted_count(WildsFauna.CAP - 1, 4), 1)
	assert_eq(WildsFauna.admitted_count(0, 4), 4)
	assert_between(alive, 1, WildsFauna.CAP)


func test_keeper_holds_the_animal_cap() -> void:
	var keeper: WildsFaunaKeeper = add_child_autofree(WildsFaunaKeeper.new())
	var herd_size: int = 5
	@warning_ignore("integer_division")
	var chunk_count: int = WildsFauna.CAP / herd_size + 3

	for chunk_index in chunk_count:
		keeper.add_chunk(_herd_chunk(Vector2i(chunk_index, 0), herd_size, NEAR_SPOT))

	assert_eq(keeper.alive_count(), WildsFauna.CAP)
	assert_false(keeper.waiting_herds().is_empty(), "quem não coube espera")
	keeper.remove_chunk(Vector2i(0, 0))
	assert_eq(keeper.alive_count(), WildsFauna.CAP, "nunca passa do teto")


func test_freed_room_goes_to_the_nearest_waiting_herd() -> void:
	var keeper: WildsFaunaKeeper = add_child_autofree(WildsFaunaKeeper.new())
	var herd_size: int = 6
	@warning_ignore("integer_division")
	var full_chunks: int = WildsFauna.CAP / herd_size
	var far_chunk: WildsChunk = _herd_chunk(Vector2i(40, 40), herd_size, FAR_SPOT)
	var near_chunk: WildsChunk = _herd_chunk(Vector2i(0, 1), herd_size, NEAR_SPOT)

	for chunk_index in full_chunks:
		keeper.add_chunk(_herd_chunk(Vector2i(chunk_index + 2, 0), herd_size, NEAR_SPOT))

	keeper.add_chunk(far_chunk)
	keeper.add_chunk(near_chunk)
	keeper.remove_chunk(Vector2i(2, 0))

	assert_eq(keeper.alive_count(), WildsFauna.CAP, "a vaga não fica parada")
	assert_eq(keeper.waiting_herds(), [far_chunk.coords] as Array[Vector2i], "o de perto entra")


func test_animals_stop_at_the_water() -> void:
	var animal: WildAnimal = WildAnimal.new()
	var shore: float = 2.0
	var farthest: float = 0.0

	animal.pen = Rect2(Vector2(6.0, -2.0), Vector2(6.0, 4.0))
	animal.is_water = func(x: float, _z: float) -> bool: return x > shore
	animal.wander_seed = 3
	animal.sync_to_physics = false
	add_child_autofree(animal)
	Engine.time_scale = 20.0

	for check in 60:
		await wait_physics_frames(3)
		farthest = maxf(farthest, animal.global_position.x)

	Engine.time_scale = 1.0

	assert_gt(farthest, 0.2, "o bicho saiu andando para o pasto")
	assert_lt(farthest, shore, "e parou antes da água")


func test_chunk_knows_its_water_without_the_terrain() -> void:
	var water_points: int = 0
	var wet_points: int = 0

	for chunk in _survey:
		var hits: Vector2i = _water_hits(chunk)

		water_points += hits.x
		wet_points += hits.y

	assert_gt(water_points, 20, "a varredura acha rio ou lago")
	assert_gt(float(wet_points) / water_points, 0.9, "o pedaço sabe onde é água")
	assert_false(_survey.any(_has_wet_herd_spot), "bicho não nasce na água")


## Pelo passo da física, num quadro lento da explosão (três passos por quadro) nasciam três bichos
## de uma vez: um quadro de 43 ms no PC do dono.
func test_animals_hatch_one_per_drawn_frame_at_a_steady_pace() -> void:
	var keeper: WildsFaunaKeeper = add_child_autofree(WildsFaunaKeeper.new())
	var spacing: float = 1.0 / WildsFaunaKeeper.SPAWNS_PER_SECOND

	keeper.set_process(false)
	keeper.set_physics_process(false)
	keeper.add_chunk(_herd_chunk(Vector2i.ZERO, 3, NEAR_SPOT))
	assert_eq(keeper.get_child_count(), 0, "nada nasce no quadro em que o pedaço chega")

	for physics_step in 3:
		keeper._physics_process(1.0 / 60.0)

	assert_eq(keeper.get_child_count(), 0, "o passo da física não faz nascer")
	keeper._process(spacing * 3.0)
	assert_eq(keeper.get_child_count(), 1, "um só, mesmo num quadro longo")
	keeper._process(spacing * 0.5)
	assert_eq(keeper.get_child_count(), 1, "o próximo espera a vez")
	keeper._process(spacing * 0.5)
	assert_eq(keeper.get_child_count(), 2)


func test_far_animals_freeze_and_near_ones_roam() -> void:
	var keeper: WildsFaunaKeeper = add_child_autofree(WildsFaunaKeeper.new())
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	var chunk: WildsChunk = _herd_chunk(Vector2i.ZERO, 1, NEAR_SPOT)
	var near: WildAnimal
	var far: WildAnimal

	camera.make_current()
	chunk.animal_species.append(WildsFauna.Species.HORSE)
	chunk.animal_spots.append(FAR_SPOT)
	keeper.add_chunk(chunk)
	await wait_seconds(3.0 / WildsFaunaKeeper.SPAWNS_PER_SECOND)
	await wait_physics_frames(2)
	near = keeper.get_child(0) as WildAnimal
	far = keeper.get_child(1) as WildAnimal

	assert_false(near.is_frozen(), "perto passeia")
	assert_true(near.is_physics_processing())
	assert_true(far.is_frozen(), "longe congela")
	assert_false(far.is_physics_processing(), "congelado não roda IA")
	assert_false(far.visible, "bem longe nem desenha")


## Quantas plantas da espécie estão no pedaço, todas em grupos de 32 m.
func _check_small_groups(chunk: WildsChunk, kind: WildsFlora.Kind) -> int:
	for key: int in chunk.flora:
		if WildsFlora.kind_of(key) == kind:
			assert_lte(_group_side(chunk.flora[key]), WildsChunk.SIZE / 2.0)

	return _count_plants(chunk, kind)


## Lado maior (m) da área em que estão os pés das plantas do grupo.
@warning_ignore("integer_division")
func _group_side(plants: PackedFloat32Array) -> float:
	var area: Rect2 = Rect2(_foot(plants, 0), Vector2.ZERO)

	for plant in plants.size() / WildsChunk.TRANSFORM_FLOATS:
		area = area.expand(_foot(plants, plant))

	return maxf(area.size.x, area.size.y)


func _foot(plants: PackedFloat32Array, plant: int) -> Vector2:
	var start: int = plant * WildsChunk.TRANSFORM_FLOATS

	return Vector2(plants[start + WildsFlora.ORIGIN_X], plants[start + WildsFlora.ORIGIN_Z])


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


func _herd_chunk(coords: Vector2i, herd_size: int, spot: Vector3) -> WildsChunk:
	var chunk: WildsChunk = WildsChunk.new(coords)

	for member in herd_size:
		chunk.animal_species.append(WildsFauna.Species.COW)
		chunk.animal_spots.append(spot + Vector3(member * 3.0, 0.0, 0.0))

	return chunk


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
		var is_in_climate: bool = (
			temperature >= rule.temperature.x and temperature <= rule.temperature.y
		)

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


func _has_wet_herd_spot(chunk: WildsChunk) -> bool:
	return Array(chunk.animal_spots).any(
		func(spot: Vector3) -> bool: return chunk.is_wet_at(spot.x, spot.z)
	)
