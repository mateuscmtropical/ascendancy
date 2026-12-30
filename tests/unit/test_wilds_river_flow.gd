extends GutTest
## Correnteza do rio (WildsRiverFlow, WildsRivers.flow_at) e a cor de vértice que o shader lê.

const SEED: int = 20261128
## Linhas (z) que cruzam a margem onde o chão caía de 15 a 21 m num passo só, em x = -320.
const OLD_CLIFF_ROWS: Array[float] = [-1000.0, -950.0, -900.0]
const STEP: float = 0.1
const MAX_RISE_PER_STEP: float = 1.0

var _terrain: WildsTerrain
var _rivers: Array = []


func before_all() -> void:
	_terrain = WildsTerrain.new(SEED)

	for offset in 9:
		@warning_ignore("integer_division")
		var region: Vector2i = Vector2i(offset % 3 - 1, offset / 3 - 1)

		_rivers.append_array(_terrain.rivers.rivers_of_region(region))


## A margem do rio termina no chão em volta, sem paredão no fim do alcance do trecho.
func test_the_river_bank_melts_into_the_ground() -> void:
	for row in OLD_CLIFF_ROWS:
		assert_lt(_steepest_rise(row), MAX_RISE_PER_STEP, "sem paredão em z = %s" % row)


func _steepest_rise(row: float) -> float:
	var steepest: float = 0.0
	var before: float = _terrain.height_at(-330.0, row)

	for step in 200:
		var height: float = _terrain.height_at(-330.0 + (step + 1) * STEP, row)

		steepest = maxf(steepest, absf(height - before))
		before = height

	return steepest


func test_speed_grows_with_slope_and_narrowness() -> void:
	var gentle: float = WildsRiverFlow.speed_of(0.1, 8.0, 3.0)
	var steep: float = WildsRiverFlow.speed_of(1.2, 8.0, 3.0)
	var narrow: float = WildsRiverFlow.speed_of(0.1, 8.0, 1.2)

	assert_gt(steep, gentle, "trecho íngreme corre mais")
	assert_gt(narrow, gentle, "canal estreito corre mais")
	assert_between(WildsRiverFlow.speed_of(99.0, 1.0, 0.1), 0.0, WildsRiverFlow.MAX_SPEED)


func test_flow_points_downstream_along_every_river() -> void:
	var rivers: WildsRivers = _terrain.rivers
	var backwards: int = 0
	var checked: int = 0

	assert_gt(_rivers.size(), 0, "o mundo tem rios")

	for river: PackedVector3Array in _rivers:
		@warning_ignore("integer_division")
		var node: int = river.size() / 2
		var here: Vector2 = Vector2(river[node].x, river[node].z)
		var ahead: Vector2 = Vector2(river[node + 1].x, river[node + 1].z)
		var flow: Vector2 = rivers.flow_at(here)

		checked += 1
		backwards += int(flow.dot(ahead - here) <= 0.0)

	assert_eq(backwards, 0, "a água corre da nascente para o lago em %d rios" % checked)


func test_no_flow_on_dry_land_or_in_the_lake_center() -> void:
	var river: PackedVector3Array = _rivers[0]
	var mouth: Vector2 = Vector2(river[river.size() - 1].x, river[river.size() - 1].z)
	var lake_center: Vector2 = (mouth / WildsRivers.LAKE_GRID).round() * WildsRivers.LAKE_GRID

	assert_eq(_terrain.rivers.flow_at(Vector2(1.0e6, 1.0e6)), Vector2.ZERO)
	assert_eq(_terrain.rivers.flow_at(lake_center), Vector2.ZERO, "o lago não corre")


func test_chunk_water_colors_match_vertices_and_encode_flow() -> void:
	var river: PackedVector3Array = _rivers[0]
	@warning_ignore("integer_division")
	var node: Vector3 = river[river.size() / 2]
	var chunk: WildsChunk = WildsChunkBuilder.build(_terrain, WildsChunk.coords_of(node.x, node.z))
	var best_speed: float = 0.0

	assert_gt(chunk.water_vertices.size(), 0, "o pedaço do meio do rio tem água")
	assert_eq(chunk.water_colors.size(), chunk.water_vertices.size())

	for color in chunk.water_colors:
		assert_eq(color.a, WildsRiverFlow.SHELTERED, "água de rio e lago é cortada pelas crateras")
		best_speed = maxf(best_speed, color.b)

	assert_gt(best_speed, 0.0, "algum vértice corre")


func test_vertex_color_roundtrip() -> void:
	var color: Color = WildsRiverFlow.vertex_color(Vector2(0.0, 1.0), WildsRiverFlow.MAX_SPEED)

	assert_almost_eq(color.r, 0.5, 0.001)
	assert_almost_eq(color.g, 1.0, 0.001)
	assert_almost_eq(color.b, 1.0, 0.001)
	assert_eq(WildsRiverFlow.direction_of_side(Vector2(0.0, -1.0)), Vector2(1.0, 0.0))
