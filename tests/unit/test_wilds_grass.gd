extends GutTest

const SEED: int = 4242


func test_a_point_is_zero_metres_from_its_own_tile() -> void:
	var tile: Vector2i = WildsGrass.tile_of(37.0, -5.0)

	assert_eq(tile, Vector2i(2, -1))
	assert_eq(WildsGrass.tile_distance(tile, Vector2(37.0, -5.0)), 0.0)
	assert_almost_eq(
		WildsGrass.tile_distance(tile + Vector2i(2, 0), Vector2(37.0, -5.0)), 27.0, 0.001
	)


func test_flowers_are_known_colours_and_only_a_few() -> void:
	var grass: WildsGrass = WildsGrass.new()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var known: Array[float] = [0.0]
	var flowered: int = 0
	var samples: int = 4000

	known.append_array(range(1, GrassCover.FLOWER_KINDS + 1).map(GrassCover.flower_code))
	grass.world_seed = SEED
	add_child_autofree(grass)
	random.seed = SEED

	for index in samples:
		var code: float = grass.flower_at(
			random.randf_range(-500.0, 500.0), random.randf_range(-500.0, 500.0), random.randf()
		)

		assert_has(known, code)
		flowered += int(code > 0.0)

	assert_between(float(flowered) / samples, 0.01, 0.2)


func test_no_tuft_on_shore_or_rock_and_roots_sit_on_the_ground() -> void:
	var grass: WildsGrass = WildsGrass.new()
	var chunk: WildsChunk = _sloped_chunk()
	var samples: Dictionary
	var buffer: PackedFloat32Array
	var accepts: PackedByteArray
	var worst_miss: float = 0.0

	grass.world_seed = SEED
	add_child_autofree(grass)
	samples = grass._tile_samples(chunk, Vector2.ZERO)
	accepts = samples["accepts"]
	buffer = grass._tuft_buffer(Vector2i.ZERO, Vector2.ZERO, samples, true)

	assert_eq(accepts[0], 0, "areia da margem não leva grama")
	assert_eq(accepts[WildsGrass.SAMPLES_PER_TILE - 1], 1)
	assert_gt(buffer.size(), 0)

	for offset in range(0, buffer.size(), GrassCover.FLOATS_PER_INSTANCE):
		var expected: float = chunk.height_at(buffer[offset + 3], buffer[offset + 11])

		worst_miss = maxf(worst_miss, absf(buffer[offset + 7] - expected))

	assert_lt(worst_miss, 0.01)


## Pedaço de rampa suave em x (sobe 1 m a cada 10 m), com o vértice do canto como areia de margem.
func _sloped_chunk() -> WildsChunk:
	var chunk: WildsChunk = WildsChunk.new(Vector2i.ZERO)
	var side: int = WildsChunk.SAMPLES_PER_SIDE

	for index in side * side:
		var x: float = (index % side) * WildsChunk.CELL

		chunk.heights.append(x * 0.1)
		chunk.normals.append(Vector3(-0.1, 1.0, 0.0).normalized())
		chunk.colors.append(Color(WildsChunkBuilder.MEADOW_GRASS, 0.0))

	chunk.colors[0] = Color(WildsChunkBuilder.MEADOW_GRASS, 1.0)

	return chunk


func test_no_grass_on_town_ground_but_grass_in_the_blend_ring() -> void:
	var grass: WildsGrass = WildsGrass.new()
	var city: Rect2 = WildsClearing.HUB_CITY_FOOTPRINT

	grass.clearing = WildsClearing.hub_default()
	add_child_autofree(grass)

	assert_true(grass._is_town_tile(city.get_center()), "ladrilho no meio da vila fica vazio")
	assert_true(grass._is_town_ground(Vector2(city.end.x + 1.0, city.get_center().y)))
	assert_false(grass._is_town_ground(Vector2(city.position.x - 20.0, city.get_center().y)))
	assert_false(grass._is_town_tile(Vector2(city.position.x - 40.0, city.get_center().y)))
	assert_false(
		grass._is_town_tile(WildsClearing.HUB_RUINS_FIELD.get_center()), "as ruínas têm grama"
	)


func test_no_grass_tufts_spawn_on_road_vertices() -> void:
	var clearing: WildsClearing = WildsClearing.hub_default()
	var terrain: WildsTerrain = WildsTerrain.new(SEED, 0, clearing)
	var chunk: WildsChunk = WildsChunkBuilder.build(terrain, Vector2i(-3, -1))
	var grass: WildsGrass = WildsGrass.new()
	var tile_coords: Vector2i = Vector2i(-9, -4)
	var corner: Vector2 = Vector2(tile_coords) * WildsGrass.TILE_SIZE
	var samples: Dictionary
	var accepts: PackedByteArray
	var buffer: PackedFloat32Array
	var road_vertices: int = 0
	var road_accepted: int = 0
	var tufts_on_road: int = 0
	var first: Vector2i = Vector2i(
		((corner - Vector2(chunk.coords) * WildsChunk.SIZE) / WildsChunk.CELL).round()
	)

	grass.world_seed = SEED
	grass.clearing = clearing
	add_child_autofree(grass)
	samples = grass._tile_samples(chunk, corner)
	accepts = samples["accepts"]
	buffer = grass._tuft_buffer(tile_coords, corner, samples, true)

	for index in WildsGrass.SAMPLES_PER_TILE * WildsGrass.SAMPLES_PER_TILE:
		@warning_ignore("integer_division")
		var local: Vector2i = Vector2i(
			index % WildsGrass.SAMPLES_PER_TILE, index / WildsGrass.SAMPLES_PER_TILE
		)
		var sample: Vector2i = first + local
		var vertex: int = sample.y * WildsChunk.SAMPLES_PER_SIDE + sample.x

		if chunk.roads[vertex] > 0:
			road_vertices += 1
			road_accepted += int(accepts[index] > 0)

	for offset in range(0, buffer.size(), GrassCover.FLOATS_PER_INSTANCE):
		var local_spot: Vector2 = Vector2(buffer[offset + 3], buffer[offset + 11])
		var grid: Vector2 = local_spot / WildsChunk.CELL
		var nearest: Vector2i = Vector2i(grid.round()).clampi(0, WildsGrass.CELLS_PER_TILE)
		var sample: Vector2i = first + nearest
		var vertex: int = sample.y * WildsChunk.SAMPLES_PER_SIDE + sample.x

		tufts_on_road += int(chunk.roads[vertex] > 0)

	assert_gt(road_vertices, 0, "o ladrilho cruza a estrada oeste")
	assert_eq(road_accepted, 0, "nenhum vértice de estrada aceita grama")
	assert_gt(buffer.size(), 0, "a grama continua nascendo dos lados da estrada")
	assert_eq(tufts_on_road, 0, "nenhum tufo de grama nasce sobre vértice de estrada")
