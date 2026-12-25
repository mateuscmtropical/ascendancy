extends GutTest
## As pedras caídas ao pé dos degraus do campo (world/wilds_ledge_rocks.gd).

const SEED: int = 20261128
const SIDE: int = 12

var _terrain: WildsTerrain


func before_all() -> void:
	_terrain = WildsTerrain.new(SEED)


func test_rocks_fall_dry_and_inside_their_own_chunk() -> void:
	var chunks_with_rocks: int = 0
	var most: int = 0
	var astray: int = 0

	for index in SIDE * SIDE:
		@warning_ignore("integer_division")
		var coords: Vector2i = Vector2i(index % SIDE, index / SIDE) * 3 - Vector2i(18, 18)
		var chunk: WildsChunk = _bare_chunk(coords)

		WildsLedgeRocks.scatter(chunk, _terrain)

		for foot in chunk.obstacle_feet:
			var world: Vector2 = foot + chunk.area().position
			var water: float = _terrain.water_level_at(world.x, world.y)

			astray += int(not chunk.area().has_point(world))
			astray += int(_terrain.is_road_at(world.x, world.y, 0.0))
			astray += int(
				water != WildsRivers.NO_WATER and _terrain.height_at(world.x, world.y) < water
			)

		chunks_with_rocks += int(not chunk.obstacle_feet.is_empty())
		most = maxi(most, chunk.obstacle_feet.size())

	gut.p("pedaços com pedras %d de %d, no máximo %d" % [chunks_with_rocks, SIDE * SIDE, most])
	assert_gt(chunks_with_rocks, 3, "há degraus com pedras")
	assert_lt(chunks_with_rocks, SIDE * SIDE * 3 / 4, "e campo sem elas")
	assert_eq(astray, 0, "nenhuma na água, na estrada ou no pedaço do vizinho")
	assert_lte(most, WildsLedgeRocks.MOST_GROUPS * (1 + WildsLedgeRocks.CHIPS.y))


func test_the_same_chunk_gets_the_same_rocks() -> void:
	var first: WildsChunk = _bare_chunk(Vector2i(5, 4))
	var second: WildsChunk = _bare_chunk(Vector2i(5, 4))

	WildsLedgeRocks.scatter(first, _terrain)
	WildsLedgeRocks.scatter(second, _terrain)

	assert_eq(first.obstacles, second.obstacles)


## Só o chão do pedaço, sem as plantas sorteadas.
func _bare_chunk(coords: Vector2i) -> WildsChunk:
	var chunk: WildsChunk = WildsChunkBuilder.build(_terrain, coords)

	chunk.flora.clear()
	chunk.obstacles.clear()
	chunk.obstacle_feet.clear()

	return chunk
