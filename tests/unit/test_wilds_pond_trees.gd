extends GutTest
## As árvores de outono em volta das lagoas (world/wilds_pond_trees.gd).

const SEED: int = 20261128
## Abaixo disto árvore de folha larga não nasce (WildsFlora).
const COLDEST: float = -0.2
const SEARCH: Rect2 = Rect2(-2500.0, -2500.0, 5000.0, 5000.0)

var _terrain: WildsTerrain
var _ponds: PackedVector3Array


func before_all() -> void:
	_terrain = WildsTerrain.new(SEED)

	for tile in 25:
		@warning_ignore("integer_division")
		var step: Vector2 = Vector2(tile % 5, tile / 5) * 1000.0

		_ponds.append_array(
			WildsPondTrees.ponds_in(_terrain, Rect2(SEARCH.position + step, Vector2.ONE * 1000.0))
		)


func test_ponds_in_the_open_get_dry_trees_on_the_shore() -> void:
	var with_trees: int = 0
	var astray: int = 0

	for pond in _ponds:
		var trees: Array[Dictionary] = _trees_around(pond)

		with_trees += int(trees.size() >= 6)

		for tree in trees:
			var world: Vector2 = tree["world"]
			var water: float = _terrain.water_level_at(world.x, world.y)

			astray += int(water != WildsRivers.NO_WATER and tree["ground_y"] < water)
			astray += int(_terrain.temperature_at(world.x, world.y) < COLDEST)

	gut.p("lagoas %d, com bosquete %d" % [_ponds.size(), with_trees])
	assert_gt(_ponds.size(), 3)
	assert_gt(with_trees, 0)
	assert_eq(astray, 0, "nenhuma dentro da água nem no frio")


## O shader conhece a árvore de lagoa pela forma: as faixas não podem se tocar.
func test_only_pond_trees_are_stretched_past_the_shader_mark() -> void:
	var shader: String = FileAccess.get_file_as_string("res://art/shaders/autumn_grove.gdshaderinc")
	var mark: float = shader.get_slice("POND_TREE_STRETCH = ", 1).to_float()

	assert_gt(mark, WildsFlora.HEIGHT_STRETCH.y)
	assert_lt(mark, WildsPondTrees.STRETCH.x)


func test_near_tree_and_far_picture_stand_on_the_same_spot() -> void:
	var tree: Dictionary = {}
	var coords: Vector2i
	var spot: Vector2
	var feet: PackedVector2Array
	var far_count: int = 0

	for pond in _ponds:
		var trees: Array[Dictionary] = _trees_around(pond)

		if not trees.is_empty():
			tree = trees[0]

			break

	assert_false(tree.is_empty())
	coords = Vector2i((tree["world"] / WildsChunk.SIZE).floor())
	spot = tree["world"] - Vector2(coords) * WildsChunk.SIZE
	feet = WildsChunkBuilder.build(_terrain, coords).obstacle_feet
	assert_true(Array(feet).any(func(foot: Vector2) -> bool: return foot.distance_to(spot) < 0.01))

	for far in WildsImpostors.trees_in_chunk(_terrain, coords, 4):
		far_count += int(far["world"].distance_to(tree["world"]) < 0.01)

	assert_eq(far_count, 1, "a placa não pula árvore de lagoa")


func _trees_around(pond: Vector3) -> Array[Dictionary]:
	var trees: Array[Dictionary] = []
	var reach: Vector2 = Vector2.ONE * WildsPondTrees.REACH
	var first: Vector2i = Vector2i(((Vector2(pond.x, pond.y) - reach) / WildsChunk.SIZE).floor())
	var last: Vector2i = Vector2i(((Vector2(pond.x, pond.y) + reach) / WildsChunk.SIZE).floor())

	for x in range(first.x, last.x + 1):
		for y in range(first.y, last.y + 1):
			trees.append_array(WildsPondTrees.in_chunk(_terrain, Vector2i(x, y)))

	return trees
