extends GutTest
## Regras da clareira da vila no mundo gerado (world/wilds_clearing.gd): achatamento na altura da
## vila, transição suave no anel de 60 m, ausência de plantas, bichos, rios e lagos dentro da
## pegada + anel, e recortes de malha/colisão para a cidade murada e o campo de ruínas.

const SEED: int = 20261128
const EXTRA_SEEDS: Array[int] = [7, 42, 101, 5150]
const SAMPLES: int = WildsChunk.SAMPLES_PER_SIDE
const RING_CHUNK_MIN: Vector2i = Vector2i(-3, -3)
const RING_CHUNK_SPAN: Vector2i = Vector2i(9, 6)
const FOOTPRINT_POINTS: Array[Vector2] = [
	Vector2(0.0, 0.0),
	Vector2(-38.4, -13.0),
	Vector2(35.0, 0.0),
	Vector2(-103.0, 0.0),
	Vector2(0.0, -97.0),
	Vector2(0.0, 89.0),
	Vector2(125.0, -20.0),
	Vector2(145.0, 35.0),
	Vector2(165.0, 0.0),
	Vector2(200.0, 0.0),
]
## Pontos na borda externa da pegada e direção para fora (oeste, leste, norte, sul).
const BLEND_RAYS: Array[Array] = [
	[Vector2(-108.0, 0.0), Vector2(-1.0, 0.0)],
	[Vector2(228.0, 0.0), Vector2(1.0, 0.0)],
	[Vector2(0.0, -102.0), Vector2(0.0, -1.0)],
	[Vector2(0.0, 94.0), Vector2(0.0, 1.0)],
]
const HIDDEN_CITY_CHUNKS: Array[Vector2i] = [
	Vector2i(-1, -1),
	Vector2i(0, -1),
	Vector2i(-1, 0),
	Vector2i(0, 0),
]
const VISIBLE_BORDER_CHUNKS: Array[Vector2i] = [
	Vector2i(-2, -1),
	Vector2i(1, 0),
	Vector2i(-1, -2),
	Vector2i(-1, 1),
	Vector2i(2, 0),
	Vector2i(3, 0),
]
const WATER_GRID_MIN: Vector2 = Vector2(-168.0, -162.0)
const WATER_GRID_STEP: float = 16.0
const WATER_GRID_SPAN: Vector2i = Vector2i(29, 20)

var _clearing: WildsClearing
var _natural: WildsTerrain
var _cleared: WildsTerrain
var _ring_chunks: Array[WildsChunk] = []


func before_all() -> void:
	_clearing = WildsClearing.hub_default()
	_natural = WildsTerrain.new(SEED)
	_cleared = WildsTerrain.new(SEED, 0, _clearing)
	_ring_chunks = _build_ring_chunks(_cleared)


func test_footprint_is_flat_at_town_ground_height() -> void:
	var target: float = WildsClearing.HUB_GROUND_HEIGHT
	var origin_normal: Vector3 = _cleared.normal_at(0.0, 0.0)
	var farm_normal: Vector3 = _cleared.normal_at(130.0, 0.0)

	for spot in FOOTPRINT_POINTS:
		var height: float = _cleared.height_at(spot.x, spot.y)
		var horizon_height: float = _cleared.raw_height(spot.x, spot.y)
		var biome: WildsTerrain.Biome = _cleared.biome_at(spot.x, spot.y)

		assert_almost_eq(height, target, 0.0001, "altura achatada em %s" % [spot])
		assert_almost_eq(horizon_height, target, 0.0001, "horizonte achatado em %s" % [spot])
		assert_eq(biome, WildsTerrain.Biome.MEADOW, "bioma de campo dentro da pegada")

	assert_almost_eq(origin_normal.y, 1.0, 0.0001, "chão plano na origem")
	assert_almost_eq(farm_normal.y, 1.0, 0.0001, "chão plano nas lavouras")


func test_blend_ring_transitions_smoothly_to_natural_terrain() -> void:
	for ray in BLEND_RAYS:
		_assert_blend_ray(ray[0] as Vector2, ray[1] as Vector2)


func test_no_flora_fruit_or_obstacles_inside_footprint_and_ring() -> void:
	var intruding_flora: int = 0
	var intruding_fruit: int = 0
	var intruding_obstacles: int = 0
	var outside_flora: int = 0

	for chunk in _ring_chunks:
		intruding_flora += _count_intruding_transforms(chunk, chunk.flora)
		intruding_fruit += _count_intruding_transforms(chunk, chunk.fruit)
		intruding_obstacles += _count_intruding_obstacles(chunk)
		outside_flora += _count_outside_transforms(chunk, chunk.flora)

	assert_eq(intruding_flora, 0, "nenhuma planta nasce dentro da pegada + anel")
	assert_eq(intruding_fruit, 0, "nenhuma fruta nasce dentro da pegada + anel")
	assert_eq(intruding_obstacles, 0, "nenhum tronco ou pedra nasce dentro da pegada + anel")
	assert_gt(outside_flora, 200, "fora do anel o mato continua nascendo normalmente")


func test_no_fauna_inside_footprint_and_ring() -> void:
	var intruding_animals: int = _count_intruding_animals(_ring_chunks)
	var outside_animals: int = _count_outside_animals(_ring_chunks)

	for extra_seed in EXTRA_SEEDS:
		var terrain: WildsTerrain = WildsTerrain.new(extra_seed, 0, _clearing)
		var chunks: Array[WildsChunk] = _build_ring_chunks(terrain)

		intruding_animals += _count_intruding_animals(chunks)
		outside_animals += _count_outside_animals(chunks)

	assert_eq(intruding_animals, 0, "nenhum bicho selvagem nasce na pegada + anel")
	assert_gt(outside_animals, 0, "bichos selvagens continuam nascendo fora do anel")


func test_no_rivers_or_lakes_inside_footprint_and_ring() -> void:
	var wet_samples: int = _count_wet_samples_in_clearing(_cleared)
	var intruding_water: int = _count_intruding_water_vertices(_ring_chunks)
	var outer_rivers: Array = _cleared.rivers.rivers_of_region(Vector2i(2, 2))

	for extra_seed in EXTRA_SEEDS:
		var terrain: WildsTerrain = WildsTerrain.new(extra_seed, 0, _clearing)

		wet_samples += _count_wet_samples_in_clearing(terrain)

	assert_eq(wet_samples, 0, "nenhum rio ou lago cobre pontos dentro da pegada + anel")
	assert_eq(intruding_water, 0, "nenhum vértice de água cai dentro da pegada + anel")
	assert_gt(outer_rivers.size(), 0, "rios continuam existindo fora da clareira")


func test_cutouts_hide_city_chunks_and_open_ground_holes() -> void:
	var west_border: WildsChunk = WildsChunkBuilder.build(_cleared, Vector2i(-2, 0))
	var ruins_chunk: WildsChunk = WildsChunkBuilder.build(_cleared, Vector2i(3, 0))
	var full_index_count: int = WildsChunk.CELLS_PER_SIDE * WildsChunk.CELLS_PER_SIDE * 6
	var inside_ruins_sample: int = 8 + 0 * WildsChunk.COLLISION_SAMPLES
	var rim_ruins_sample: int = 32 + 0 * WildsChunk.COLLISION_SAMPLES
	var west_cutout_tris: int = _count_cutout_triangles(west_border)
	var ruins_cutout_tris: int = _count_cutout_triangles(ruins_chunk)

	for coords in HIDDEN_CITY_CHUNKS:
		var area: Rect2 = WildsChunk.new(coords).area()
		var is_hidden: bool = _cleared.is_area_hidden(area)

		assert_true(is_hidden, "pedaço %s fica escondido sob a vila" % [coords])

	for coords in VISIBLE_BORDER_CHUNKS:
		var area: Rect2 = WildsChunk.new(coords).area()
		var is_hidden: bool = _cleared.is_area_hidden(area)

		assert_false(is_hidden, "pedaço %s tem chão fora do recorte" % [coords])

	assert_lt(west_border.indices.size(), full_index_count, "borda oeste abre furo da cidade")
	assert_lt(ruins_chunk.indices.size(), full_index_count, "pedaço das ruínas abre furo do chão")
	assert_eq(west_cutout_tris, 0, "nenhum triângulo dentro do recorte urbano")
	assert_eq(ruins_cutout_tris, 0, "nenhum triângulo dentro do BlastGround")
	assert_lt(
		ruins_chunk.collision_heights[inside_ruins_sample],
		WildsClearing.HUB_GROUND_HEIGHT - 10.0,
		"colisão dentro do BlastGround afunda para não tampar crateras"
	)
	assert_almost_eq(
		ruins_chunk.collision_heights[rim_ruins_sample],
		WildsClearing.HUB_GROUND_HEIGHT,
		0.001,
		"borda externa do BlastGround mantém a altura da vila"
	)


func test_neighbour_chunks_match_at_seam_across_blend_ring() -> void:
	var west: WildsChunk = WildsChunkBuilder.build(_cleared, Vector2i(-3, 0))
	var east: WildsChunk = WildsChunkBuilder.build(_cleared, Vector2i(-2, 0))
	var mismatches: int = 0

	for row in SAMPLES:
		var west_edge: int = row * SAMPLES + SAMPLES - 1
		var east_edge: int = row * SAMPLES

		mismatches += int(west.heights[west_edge] != east.heights[east_edge])
		mismatches += int(west.normals[west_edge] != east.normals[east_edge])
		mismatches += int(west.colors[west_edge] != east.colors[east_edge])

	assert_eq(mismatches, 0, "emenda exata entre pedaços atravessando o anel de mistura")


func _assert_blend_ray(edge_point: Vector2, direction: Vector2) -> void:
	var blend_width: float = _clearing.blend_width
	var midpoint: Vector2 = edge_point + direction * (blend_width * 0.5)
	var outside_point: Vector2 = edge_point + direction * (blend_width + 20.0)
	var edge_share: float = _clearing.wilds_share(edge_point.x, edge_point.y)
	var midpoint_share: float = _clearing.wilds_share(midpoint.x, midpoint.y)
	var outside_share: float = _clearing.wilds_share(outside_point.x, outside_point.y)
	var cleared_outside: float = _cleared.raw_height(outside_point.x, outside_point.y)
	var natural_outside: float = _natural.raw_height(outside_point.x, outside_point.y)
	var previous_share: float = -1.0
	var previous_height: float = _cleared.raw_height(edge_point.x, edge_point.y)
	var max_step_jump: float = 0.0

	assert_almost_eq(edge_share, 0.0, 0.0001)
	assert_almost_eq(midpoint_share, 0.5, 0.0001)
	assert_almost_eq(outside_share, 1.0, 0.0001)
	assert_almost_eq(
		cleared_outside,
		natural_outside,
		0.0001,
		"fora do anel a altura coincide com o relevo natural"
	)

	for step in range(1, 31):
		var distance: float = float(step) * 2.0
		var spot: Vector2 = edge_point + direction * distance
		var share: float = _clearing.wilds_share(spot.x, spot.y)
		var height: float = _cleared.raw_height(spot.x, spot.y)

		assert_gt(share, previous_share, "mistura cresce de forma monotônica no anel")
		max_step_jump = maxf(max_step_jump, absf(height - previous_height))
		previous_share = share
		previous_height = height

	assert_lt(max_step_jump, 4.0, "sem degrau brusco ao atravessar o anel de 60 m")


func _build_ring_chunks(terrain: WildsTerrain) -> Array[WildsChunk]:
	var chunks: Array[WildsChunk] = []
	var total: int = RING_CHUNK_SPAN.x * RING_CHUNK_SPAN.y

	for offset in total:
		@warning_ignore("integer_division")
		var step: Vector2i = Vector2i(offset % RING_CHUNK_SPAN.x, offset / RING_CHUNK_SPAN.x)
		var coords: Vector2i = RING_CHUNK_MIN + step
		var area: Rect2 = WildsChunk.new(coords).area()

		if terrain.is_area_hidden(area):
			continue

		chunks.append(WildsChunkBuilder.build(terrain, coords))

	return chunks


func _count_intruding_transforms(
	chunk: WildsChunk, groups: Dictionary[int, PackedFloat32Array]
) -> int:
	var intruding: int = 0

	for key: int in groups:
		intruding += _count_group_transforms(chunk, groups[key], true)

	return intruding


func _count_outside_transforms(
	chunk: WildsChunk, groups: Dictionary[int, PackedFloat32Array]
) -> int:
	var outside: int = 0

	for key: int in groups:
		outside += _count_group_transforms(chunk, groups[key], false)

	return outside


func _count_group_transforms(
	chunk: WildsChunk, transforms: PackedFloat32Array, count_inside: bool
) -> int:
	var corner: Vector3 = chunk.origin()
	@warning_ignore("integer_division")
	var item_count: int = transforms.size() / WildsChunk.TRANSFORM_FLOATS
	var matches: int = 0

	for item_index in item_count:
		var base: int = item_index * WildsChunk.TRANSFORM_FLOATS
		var world_x: float = corner.x + transforms[base + WildsFlora.ORIGIN_X]
		var world_z: float = corner.z + transforms[base + WildsFlora.ORIGIN_Z]
		var is_inside: bool = _clearing.is_excluded(world_x, world_z)

		matches += int(is_inside == count_inside)

	return matches


func _count_intruding_obstacles(chunk: WildsChunk) -> int:
	var corner: Vector3 = chunk.origin()
	var intruding: int = 0

	for obstacle in chunk.obstacles:
		var world_x: float = corner.x + obstacle.x
		var world_z: float = corner.z + obstacle.z

		intruding += int(_clearing.is_excluded(world_x, world_z))

	return intruding


func _count_intruding_animals(chunks: Array[WildsChunk]) -> int:
	var intruding: int = 0

	for chunk in chunks:
		intruding += _count_chunk_animals(chunk, true)

	return intruding


func _count_outside_animals(chunks: Array[WildsChunk]) -> int:
	var outside: int = 0

	for chunk in chunks:
		outside += _count_chunk_animals(chunk, false)

	return outside


func _count_chunk_animals(chunk: WildsChunk, count_inside: bool) -> int:
	var matches: int = 0

	for spot in chunk.animal_spots:
		var is_inside: bool = _clearing.is_excluded(spot.x, spot.z)

		matches += int(is_inside == count_inside)

	return matches


func _count_wet_samples_in_clearing(terrain: WildsTerrain) -> int:
	var wet_count: int = 0
	var total: int = WATER_GRID_SPAN.x * WATER_GRID_SPAN.y

	for offset in total:
		@warning_ignore("integer_division")
		var step: Vector2 = Vector2(offset % WATER_GRID_SPAN.x, offset / WATER_GRID_SPAN.x)
		var spot: Vector2 = WATER_GRID_MIN + step * WATER_GRID_STEP
		var water_level: float
		var has_water: bool

		if not _clearing.is_excluded(spot.x, spot.y):
			continue

		water_level = terrain.water_level_at(spot.x, spot.y)
		has_water = water_level != WildsRivers.NO_WATER or terrain.is_water_at(spot.x, spot.y)
		wet_count += int(has_water)

	return wet_count


func _count_intruding_water_vertices(chunks: Array[WildsChunk]) -> int:
	var intruding: int = 0

	for chunk in chunks:
		intruding += _count_chunk_water_vertices(chunk)

	return intruding


func _count_chunk_water_vertices(chunk: WildsChunk) -> int:
	var corner: Vector3 = chunk.origin()
	var intruding: int = 0

	for vertex in chunk.water_vertices:
		var world_x: float = corner.x + vertex.x
		var world_z: float = corner.z + vertex.z

		intruding += int(_clearing.is_excluded(world_x, world_z))

	return intruding


func _count_cutout_triangles(chunk: WildsChunk) -> int:
	var corner: Vector3 = chunk.origin()
	@warning_ignore("integer_division")
	var triangle_count: int = chunk.indices.size() / 3
	var intruding: int = 0

	for triangle in triangle_count:
		var first: Vector3 = chunk.vertices[chunk.indices[triangle * 3]]
		var second: Vector3 = chunk.vertices[chunk.indices[triangle * 3 + 1]]
		var third: Vector3 = chunk.vertices[chunk.indices[triangle * 3 + 2]]
		var center: Vector3 = (first + second + third) / 3.0

		intruding += int(_clearing.is_in_cutout(corner.x + center.x, corner.z + center.z))

	return intruding
