extends GutTest
## Regras da clareira da vila no mundo gerado (world/wilds_clearing.gd): achatamento na altura da
## vila, transição suave no anel de 60 m, ausência de plantas, bichos, rios e lagos dentro da
## pegada + anel, recorte de malha/colisão para a cidade murada e campo de ruínas no chão do mundo.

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


func test_flora_ramps_gradually_across_outer_blend_ring() -> void:
	var counts: Dictionary = _count_flora_by_band(_build_ring_chunks(_wild_terrain()))
	var edge: Vector2 = Vector2(-108.0, 0.0)
	var west: Vector2 = Vector2(-1.0, 0.0)
	var bush_at_10: float = _clearing.flora_share(
		edge.x + west.x * 10.0, edge.y, WildsClearing.FLORA_BUSH_START
	)
	var bush_at_25: float = _clearing.flora_share(
		edge.x + west.x * 25.0, edge.y, WildsClearing.FLORA_BUSH_START
	)
	var bush_at_50: float = _clearing.flora_share(
		edge.x + west.x * 50.0, edge.y, WildsClearing.FLORA_BUSH_START
	)
	var bush_at_60: float = _clearing.flora_share(
		edge.x + west.x * 60.0, edge.y, WildsClearing.FLORA_BUSH_START
	)
	var tree_at_25: float = _clearing.flora_share(
		edge.x + west.x * 25.0, edge.y, WildsClearing.FLORA_TREE_START
	)
	var tree_at_45: float = _clearing.flora_share(
		edge.x + west.x * 45.0, edge.y, WildsClearing.FLORA_TREE_START
	)
	var tree_at_60: float = _clearing.flora_share(
		edge.x + west.x * 60.0, edge.y, WildsClearing.FLORA_TREE_START
	)

	assert_almost_eq(bush_at_10, 0.0, 0.0001, "sem arbustos antes de 15 m")
	assert_gt(bush_at_25, 0.0, "arbustos já começam entre 15 e 30 m")
	assert_gt(bush_at_50, bush_at_25, "densidade de arbustos sobe no anel")
	assert_gt(bush_at_60, 0.9, "densidade normal em 60 m")
	assert_almost_eq(tree_at_25, 0.0, 0.0001, "sem árvores antes de 30 m")
	assert_between(tree_at_45, 0.1, 0.9, "árvores a meia força em 45 m")
	assert_gt(tree_at_60, 0.9, "árvores normais em 60 m")
	assert_eq(counts["inner_flora"], 0, "nenhuma planta nasce antes de 15 m da pegada")
	assert_eq(counts["inner_fruit"], 0, "nenhuma fruta nasce antes de 15 m da pegada")
	assert_eq(counts["inner_trees"], 0, "nenhuma árvore nasce antes de 30 m da pegada")
	assert_eq(counts["inner_obstacles"], 0, "nenhum tronco ou pedra nasce antes de 30 m")
	assert_gt(counts["near_ring_low"], 0, "flores e arbustos nascem entre 15 e 30 m")
	assert_gt(counts["outer_ring_trees"], 0, "árvores nascem entre 30 e 60 m")
	assert_gt(counts["outside_flora"], 200, "fora do anel o mato continua nascendo normalmente")


## Nem com o bando espalhado em volta do lugar. Na faixa de mistura pode: os anéis começam a 40 m.
func test_no_creature_group_lives_in_town() -> void:
	var rings: CreatureRings = autofree(CreatureRings.new())
	var intruding: Array

	rings.clearing = _clearing
	rings.place_sites(SEED)
	intruding = rings.sites().filter(_is_in_town)

	assert_gt(rings.sites().size(), 1000)
	assert_eq(intruding.size(), 0)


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
	var full_index_count: int = WildsChunk.CELLS_PER_SIDE * WildsChunk.CELLS_PER_SIDE * 6

	for coords in HIDDEN_CITY_CHUNKS:
		var area: Rect2 = WildsChunk.new(coords).area()

		assert_true(_cleared.is_area_hidden(area), "pedaço %s fica escondido sob a vila" % [coords])

	for coords in VISIBLE_BORDER_CHUNKS:
		var area: Rect2 = WildsChunk.new(coords).area()

		assert_false(_cleared.is_area_hidden(area), "pedaço %s tem chão fora do recorte" % [coords])

	assert_lt(west_border.indices.size(), full_index_count, "borda oeste abre furo da cidade")
	assert_eq(_count_cutout_triangles(west_border), 0, "nenhum triângulo dentro do recorte urbano")


## O campo de ruínas tinha um quadrado de chão próprio, que destoava do mundo em volta.
func test_the_ruins_field_stands_on_the_ground_of_the_world() -> void:
	var chunk: WildsChunk = WildsChunkBuilder.build(_cleared, Vector2i(3, 0))
	var whole: int = WildsChunk.CELLS_PER_SIDE * WildsChunk.CELLS_PER_SIDE * 6
	var field: Rect2 = WildsClearing.HUB_RUINS_FIELD
	var middle: Vector2 = field.get_center()
	var lowest: float = Array(chunk.collision_heights).min()

	assert_eq(chunk.indices.size(), whole, "sem furo na malha")
	assert_almost_eq(lowest, WildsClearing.HUB_GROUND_HEIGHT, 0.5, "nem na colisão")
	assert_false(_clearing.is_in_town(middle.x, middle.y), "tem grama, cratera e fogo do mundo")
	assert_eq(_clearing.flora_share(middle.x, middle.y, 0.0), 0.0, "sem árvore dentro das ruínas")
	assert_gt(
		_clearing.flora_share(field.end.x + 10.0, middle.y, WildsClearing.FLORA_TREE_START),
		0.0,
		"mas a mata chega perto delas"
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
		mismatches += int(west.roads[west_edge] != east.roads[east_edge])

	assert_eq(mismatches, 0, "emenda exata entre pedaços atravessando o anel de mistura")


func _assert_blend_ray(edge_point: Vector2, direction: Vector2) -> void:
	var blend_width: float = _clearing.blend_width
	var midpoint: Vector2 = edge_point + direction * (blend_width * 0.5)
	var outside: float = blend_width * WildsClearing.GROUND_RING + 20.0
	var outside_point: Vector2 = edge_point + direction * outside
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


## A mata que nasce sozinha: sem as hortas e os pomares plantados do lado de fora do muro.
func _wild_terrain() -> WildsTerrain:
	var clearing: WildsClearing = WildsClearing.hub_default()

	clearing.outskirts = null

	return WildsTerrain.new(SEED, 0, clearing)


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


func _count_flora_by_band(chunks: Array[WildsChunk]) -> Dictionary:
	var counts: Dictionary = {
		"inner_flora": 0,
		"inner_fruit": 0,
		"inner_trees": 0,
		"inner_obstacles": 0,
		"near_ring_low": 0,
		"outer_ring_trees": 0,
		"outside_flora": 0,
	}

	for chunk in chunks:
		_accumulate_chunk_flora(chunk, counts)
		_accumulate_chunk_fruit(chunk, counts)
		counts["inner_obstacles"] += _count_inner_obstacles(chunk)

	return counts


func _accumulate_chunk_flora(chunk: WildsChunk, counts: Dictionary) -> void:
	for key: int in chunk.flora:
		var kind: WildsFlora.Kind = WildsFlora.kind_of(key)
		var start_distance: float = WildsFlora.clearing_start_of(kind)

		_accumulate_group_flora(chunk, chunk.flora[key], start_distance, counts)


func _accumulate_group_flora(
	chunk: WildsChunk, transforms: PackedFloat32Array, start_distance: float, counts: Dictionary
) -> void:
	var corner: Vector3 = chunk.origin()
	var is_tree_band: bool = start_distance >= WildsClearing.FLORA_TREE_START
	@warning_ignore("integer_division")
	var item_count: int = transforms.size() / WildsChunk.TRANSFORM_FLOATS

	for item_index in item_count:
		var base: int = item_index * WildsChunk.TRANSFORM_FLOATS
		var world_x: float = corner.x + transforms[base + WildsFlora.ORIGIN_X]
		var world_z: float = corner.z + transforms[base + WildsFlora.ORIGIN_Z]
		var distance: float = _clearing.distance_to_town(world_x, world_z)

		counts["inner_flora"] += int(distance < WildsClearing.FLORA_BUSH_START)
		counts["inner_trees"] += int(is_tree_band and distance < WildsClearing.FLORA_TREE_START)
		counts["near_ring_low"] += int(
			(
				not is_tree_band
				and distance >= WildsClearing.FLORA_BUSH_START
				and distance < WildsClearing.FLORA_TREE_START
			)
		)
		counts["outer_ring_trees"] += int(
			(
				is_tree_band
				and distance >= WildsClearing.FLORA_TREE_START
				and distance < _clearing.blend_width
			)
		)
		counts["outside_flora"] += int(distance >= _clearing.blend_width)


func _accumulate_chunk_fruit(chunk: WildsChunk, counts: Dictionary) -> void:
	for key: int in chunk.fruit:
		counts["inner_fruit"] += _count_inner_transforms(chunk, chunk.fruit[key])


func _count_inner_transforms(chunk: WildsChunk, transforms: PackedFloat32Array) -> int:
	var corner: Vector3 = chunk.origin()
	@warning_ignore("integer_division")
	var item_count: int = transforms.size() / WildsChunk.TRANSFORM_FLOATS
	var matches: int = 0

	for item_index in item_count:
		var base: int = item_index * WildsChunk.TRANSFORM_FLOATS
		var world_x: float = corner.x + transforms[base + WildsFlora.ORIGIN_X]
		var world_z: float = corner.z + transforms[base + WildsFlora.ORIGIN_Z]
		var distance: float = _clearing.distance_to_town(world_x, world_z)

		matches += int(distance < WildsClearing.FLORA_BUSH_START)

	return matches


func _count_inner_obstacles(chunk: WildsChunk) -> int:
	var corner: Vector3 = chunk.origin()
	var intruding: int = 0

	for obstacle in chunk.obstacles:
		var world_x: float = corner.x + obstacle.x
		var world_z: float = corner.z + obstacle.z
		var distance: float = _clearing.distance_to_town(world_x, world_z)

		intruding += int(distance < WildsClearing.FLORA_TREE_START)

	return intruding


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


func _is_in_town(site: CreatureRings.Site) -> bool:
	return _clearing.distance_to_footprint(site.spot.x, site.spot.z) < CreatureRings.GROUP_SPREAD


## Confronta a grade inteira usada na física com o interpolador escalar do jogo,
## inclusive o limite compartilhado, o chão fixo urbano e a abertura sem colisão.
func test_collision_grid_matches_surface_at_every_meter_including_cutouts() -> void:
	var chunk_ids: Array[Vector2i] = [Vector2i(18, 6), Vector2i(-2, -1)]
	var with_mouth: bool = false

	for site: BossGround.Site in BossGround.sites():
		for hole: Rect2 in site.list("holes"):
			var center: Vector2 = site.origin + hole.get_center()

			if BossGround.is_open(center.x, center.y):
				chunk_ids.append(WildsChunk.coords_of(center.x, center.y))
				with_mouth = true
				break
		if with_mouth:
			break

	assert_true(with_mouth, "o controle inclui uma boca real do catálogo")
	for coords in chunk_ids:
		var terrain: WildsTerrain = WildsTerrain.new(SEED, 0, WildsClearing.hub_default())
		var chunk: WildsChunk = WildsChunkBuilder.build(terrain, coords)
		var expected: PackedFloat32Array = PackedFloat32Array()
		var side: int = WildsChunk.COLLISION_SAMPLES
		var origin: Vector3 = chunk.origin()

		expected.resize(side * side)
		for z in side:
			for x in side:
				var wx: float = origin.x + x
				var wz: float = origin.z + z
				var height: float = chunk.height_at(wx, wz)

				if terrain.clearing.is_strictly_in_cutout(wx, wz):
					height -= WildsChunkBuilder.CUTOUT_COLLISION_DROP
				elif terrain.has_arches and BossGround.is_open(wx, wz):
					height = NAN
				expected[z * side + x] = height

		assert_eq(
			chunk.collision_heights.to_byte_array(), expected.to_byte_array(),
			"4.225 alturas idênticas em %s, inclusive NaNs" % coords
		)
