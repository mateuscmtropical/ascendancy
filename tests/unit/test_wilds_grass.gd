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
		var code: float = grass.fields.flower_at(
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
	assert_false(_is_turf(grass.clearing, Vector2(city.end.x + 1.0, city.get_center().y)))
	assert_true(_is_turf(grass.clearing, Vector2(city.position.x - 20.0, city.get_center().y)))
	assert_false(grass._is_town_tile(Vector2(city.position.x - 40.0, city.get_center().y)))
	assert_false(
		grass._is_town_tile(WildsClearing.HUB_RUINS_FIELD.get_center()), "as ruínas têm grama"
	)


func test_grass_stops_at_the_road_and_is_low_on_its_verge() -> void:
	var clearing: WildsClearing = WildsClearing.hub_default()
	var terrain: WildsTerrain = WildsTerrain.new(SEED, 0, clearing)
	var chunk: WildsChunk = WildsChunkBuilder.build(terrain, Vector2i(-2, -1))
	var grass: WildsGrass = WildsGrass.new()
	var tile_coords: Vector2i = Vector2i(-8, -4)
	var corner: Vector2 = Vector2(tile_coords) * WildsGrass.TILE_SIZE
	var buffer: PackedFloat32Array
	var on_road: int = 0
	var tallest_on_verge: float = 0.0
	var tallest: float = 0.0

	grass.world_seed = SEED
	grass.clearing = clearing
	add_child_autofree(grass)
	buffer = grass._tuft_buffer(tile_coords, corner, grass._tile_samples(chunk, corner), true)

	for offset in range(0, buffer.size(), GrassCover.FLOATS_PER_INSTANCE):
		var spot: Vector2 = corner + Vector2(buffer[offset + 3], buffer[offset + 11])
		var road_spot: Vector3 = clearing.road_map.spot_at(spot.x, spot.y)
		var height: float = buffer[offset + 5]

		on_road += int(road_spot.x < -WildsRoadside.VERGE_RAGGEDNESS)
		tallest = maxf(tallest, height)

		if road_spot.x < 0.2:
			tallest_on_verge = maxf(tallest_on_verge, height)

	assert_eq(on_road, 0, "nenhum tufo nasce na pista perto da vila")
	assert_gt(tallest_on_verge, 0.0, "a relva encosta na pista")
	assert_almost_eq(tallest, WildsGrass.NEAR_SCALE, 0.01, "longe dela tem a altura toda")
	assert_lt(tallest_on_verge, WildsGrass.NEAR_SCALE * 0.6, "na beira pisada é rasteira")


func test_a_low_strip_of_grass_grows_between_the_ruts_far_from_the_village() -> void:
	var on_strip: Vector3 = Vector3(-3.0, 0.1, WildsRoadside.STRIP_FROM + 5.0)
	var near_gate: Vector3 = Vector3(-3.0, 0.1, 10.0)
	var on_rut: Vector3 = Vector3(-2.2, 0.85, WildsRoadside.STRIP_FROM + 5.0)

	assert_eq(WildsRoadside.tuft_height(on_strip, 0.5), WildsRoadside.STRIP_HEIGHT)
	assert_eq(WildsRoadside.tuft_height(near_gate, 0.5), 0.0)
	assert_eq(WildsRoadside.tuft_height(on_rut, 0.5), 0.0)


func test_grass_reaches_the_foot_of_the_city_wall() -> void:
	var clearing: WildsClearing = WildsClearing.hub_default()
	var wall_side: float = WildsClearing.HUB_CITY_CUTOUT.position.x

	assert_true(clearing.is_built(wall_side - 1.0, 10.0), "o muro")
	assert_false(clearing.is_built(wall_side - 2.0, 10.0), "logo depois dele já é campo")


## Um canto do ladrilho numa trilha de Holdfast avermelhava 16 m de relva, num quadrado.
func test_the_grass_beside_a_path_is_not_the_colour_of_the_earth() -> void:
	var earth: Color = Color(WildsChunkBuilder.PACKED_EARTH, WildsChunkBuilder.PACKED_EARTH_ALPHA)
	var forest: Color = Color(WildsChunkBuilder.FOREST_GRASS, 0.0)

	assert_eq(
		Color(WildsRoadside.tuft_tint(null, Vector2.ZERO, earth), 0.0),
		Color(WildsChunkBuilder.MEADOW_GRASS, 0.0)
	)
	assert_eq(WildsRoadside.tuft_tint(null, Vector2.ZERO, forest), forest)


## A relva pode nascer neste ponto de chão sem terra.
func _is_turf(clearing: WildsClearing, spot: Vector2) -> bool:
	return WildsRoadside.is_turf(clearing, null, spot, 0.0)
