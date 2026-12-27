extends GutTest
## A composição da copa não muda os troncos do mundo persistente, as células de
## desenho, nem a lista/posição das placas distantes.

const SEED: int = 20261128
const SEARCH: Rect2 = Rect2(-2500.0, -2500.0, 5000.0, 5000.0)
## Uma lagoa aberta perto da cidade no mundo original.
const PROBE_CENTER: Vector2 = Vector2(-832.0, -96.0)


func test_all_original_pond_trunks_and_instance_counts_are_preserved() -> void:
	var terrain: WildsTerrain = WildsTerrain.new(SEED)
	var checked: int = 0
	var sites: Dictionary[Vector3, bool] = {}

	for tile: int in 25:
		@warning_ignore("integer_division")
		var step: Vector2 = Vector2(tile % 5, tile / 5) * 1000.0

		for pond: Vector3 in WildsPondTrees.ponds_in(
			terrain, Rect2(SEARCH.position + step, Vector2.ONE * 1000.0)
		):
			sites[pond] = true

	for pond: Vector3 in sites:
		var center: Vector2 = Vector2(pond.x, pond.y)
		var reach: Vector2 = Vector2.ONE * WildsPondTrees.REACH
		var area: Rect2 = Rect2(center - reach, reach * 2.0)
		var before: Array[Dictionary] = _old_trees(terrain, pond, area)
		var after: Array[Dictionary] = []

		WildsPondTrees._add_around(terrain, pond, area, after)
		assert_eq(after.size(), before.size(), "número de árvores da lagoa")
		for i: int in mini(before.size(), after.size()):
			var old: Dictionary = before[i]
			var new: Dictionary = after[i]

			# Mesmo ponto/célula, espécie, largura, colisor, direção e altura do chão.
			# Só o eixo vertical da copa é redistribuído. Nem a RNG muda.
			for key: String in ["world", "kind", "size", "turn", "ground_y"]:
				assert_eq(new[key], old[key], key)
			assert_between(
				float(new["stretch"]), WildsPondTrees.STRETCH.x, WildsPondTrees.STRETCH.y
			)
			checked += 1

	assert_gt(sites.size(), 25)
	assert_gt(checked, 500)


func test_groves_have_different_heights_with_member_variation() -> void:
	var peak: float = WildsPondTrees._mass_height(0.0, 2, 0.0)
	var trough: float = WildsPondTrees._mass_height(PI * 0.5, 2, 0.0)

	assert_almost_eq(peak, 1.0, 0.0001)
	assert_almost_eq(trough, 0.0, 0.0001)
	var tall: float = WildsPondTrees._grove_stretch(peak, 1.375)
	var short: float = WildsPondTrees._grove_stretch(trough, 1.375)

	assert_gt(tall - short, 0.20)
	assert_gt(
		WildsPondTrees._grove_stretch(peak, 1.45),
		WildsPondTrees._grove_stretch(peak, 1.3),
		"duas árvores de uma massa não viram clones"
	)
	assert_gt(WildsPondTrees.STRETCH.x, WildsFlora.HEIGHT_STRETCH.y)


func test_even_shortest_grove_tree_covers_its_original_collider_and_has_no_fruit() -> void:
	for kind: WildsFlora.Kind in WildsPondTrees.KINDS:
		var rule: WildsFloraRule = WildsFlora.rules()[kind]
		var bark: AABB = WildsFloraBreaker.bark(kind).get_aabb()
		# O cilindro sobe HEIGHT-SUNK acima do solo e o pé do modelo é afundado
		# por rule.sink * size. Nem a menor árvore deve ter um colisor acima do tronco.
		var trunk_top: float = (
			bark.end.y * WildsPondTrees.SIZE.x * WildsPondTrees.STRETCH.x
			- rule.sink * WildsPondTrees.SIZE.x
		)

		assert_gt(trunk_top, WildsObstacles.HEIGHT - WildsObstacles.SUNK)
		assert_lt(rule.fruit, 0, "nenhuma fruta muda de altura")


func test_pond_near_collision_and_far_instance_match_across_chunks() -> void:
	var terrain: WildsTerrain = WildsTerrain.new(SEED)
	var ponds: PackedVector3Array = WildsPondTrees.ponds_in(
		terrain, Rect2(PROBE_CENTER - Vector2.ONE * 2.0, Vector2.ONE * 4.0)
	)
	var selected: Vector3 = Vector3.INF

	for pond: Vector3 in ponds:
		if Vector2(pond.x, pond.y) == PROBE_CENTER:
			selected = pond
			break

	assert_true(selected.is_finite())

	if not selected.is_finite():
		return

	var trees: Array[Dictionary] = []
	var by_chunk: Dictionary[Vector2i, Array] = {}
	var reach: Vector2 = Vector2.ONE * WildsPondTrees.REACH
	WildsPondTrees._add_around(terrain, selected, Rect2(PROBE_CENTER - reach, reach * 2.0), trees)

	for tree: Dictionary in trees:
		var coords: Vector2i = Vector2i((tree["world"] / WildsChunk.SIZE).floor())
		var subset: Array = by_chunk.get(coords, [])

		subset.append(tree)
		by_chunk[coords] = subset

	assert_gt(by_chunk.size(), 1)
	assert_gt(trees.size(), 20)
	assert_eq(
		trees.size(), _old_trees(terrain, selected, Rect2(PROBE_CENTER - reach, reach * 2.0)).size()
	)

	for coords: Vector2i in by_chunk:
		var chunk: WildsChunk = WildsChunkBuilder.build(terrain, coords)
		var far: Array[Dictionary] = WildsImpostors.trees_in_chunk(terrain, coords, 4)

		for tree: Dictionary in by_chunk[coords]:
			var spot: Vector2 = tree["world"] - Vector2(coords) * WildsChunk.SIZE
			var radius: float = WildsFlora.rules()[tree["kind"]].trunk_radius * tree["size"]
			var obstacle_found: bool = false
			var matches: Array[Dictionary] = []

			for other_obstacle: Vector3 in chunk.obstacles:
				if other_obstacle.distance_to(Vector3(spot.x, radius, spot.y)) < 0.001:
					obstacle_found = true

			for other_tree: Dictionary in far:
				if other_tree["kind"] == tree["kind"] and other_tree["world"] == tree["world"]:
					matches.append(other_tree)

			assert_true(obstacle_found, "mesma posição e raio do tronco original")
			assert_eq(matches.size(), 1, "nenhuma placa adicional ou omitida mesmo com stride 4")

			if matches.size() == 1:
				assert_eq(
					matches[0]["stretch"], tree["stretch"], "mesma altura visual nos dois LODs"
				)
				assert_eq(matches[0]["size"], tree["size"], "mesma largura nos dois LODs")


## O sorteio de pés de 47e6167f. Congelar a conta aqui permite provar que a
## composição nova não muda nem um tronco, sem depender de screenshots.
func _old_trees(terrain: WildsTerrain, pond: Vector3, area: Rect2) -> Array[Dictionary]:
	var trees: Array[Dictionary] = []
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	var center: Vector2 = Vector2(pond.x, pond.y)
	generator.seed = WildsSeed.kind_seed(
		terrain.world_seed, terrain.floor_index, Vector2i(center), WildsSeed.Layer.POND_TREES, 0
	)

	for group: int in generator.randi_range(5, 8):
		var toward: Vector2 = Vector2.from_angle(generator.randf() * TAU)
		var bank: float = (
			pond.z * WildsRivers.BANK_REACH * WildsRiverFlow.pond_reach(toward, center)
		)
		var middle: Vector2 = center + toward * bank * generator.randf_range(0.72, 1.12)

		for member: int in generator.randi_range(3, 7):
			var away: Vector2 = Vector2.from_angle(generator.randf() * TAU) * 9.0
			var tree: Dictionary = {
				"kind": WildsPondTrees.KINDS[generator.randi() % WildsPondTrees.KINDS.size()],
				"world": middle + away * sqrt(generator.randf()),
				"size": generator.randf_range(0.5, 0.85),
				"turn": generator.randf() * TAU,
				"stretch": generator.randf_range(1.3, 1.45),
			}

			if area.has_point(tree["world"]) and WildsPondTrees._holds(terrain, tree):
				trees.append(tree)

	return trees
