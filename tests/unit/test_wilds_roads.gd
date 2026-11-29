extends GutTest
## Regras das estradas de terra que saem das aberturas da vila (world/wilds_roads.gd): partem no
## nível da rua sem degrau, estendem-se por pelo menos 150 m serpenteando no mundo aberto, pintam
## cor de terra nos vértices sem mexer no alfa da margem, marcam `chunk.roads` e impedem flora.

const SEED: int = 20261128
const SAMPLES: int = WildsChunk.SAMPLES_PER_SIDE
const ROAD_CHUNKS: Array[Vector2i] = [
	Vector2i(-6, -1),
	Vector2i(-5, -1),
	Vector2i(-4, -1),
	Vector2i(-3, -1),
	Vector2i(-2, -1),
	Vector2i(1, -1),
	Vector2i(2, -1),
	Vector2i(3, -2),
	Vector2i(4, -1),
	Vector2i(5, -2),
	Vector2i(2, 0),
	Vector2i(3, 0),
	Vector2i(4, 0),
	Vector2i(5, 0),
	Vector2i(6, 0),
]

var _clearing: WildsClearing
var _terrain: WildsTerrain
var _road_chunks: Array[WildsChunk] = []


func before_all() -> void:
	_clearing = WildsClearing.hub_default()
	_terrain = WildsTerrain.new(SEED, 0, _clearing)

	for coords in ROAD_CHUNKS:
		_road_chunks.append(WildsChunkBuilder.build(_terrain, coords))


func test_hub_roads_start_at_openings_at_street_level_and_extend_far() -> void:
	var west_mouth: Vector2 = WildsRoads.WEST_AVENUE_POINTS[0]
	var east_mouth: Vector2 = WildsRoads.EAST_AVENUE_POINTS[0]
	var farm_mouth: Vector2 = WildsRoads.FARM_GATE_POINTS[0]
	var mouths: Array[Vector2] = [west_mouth, east_mouth, farm_mouth]
	var road_total: int = _clearing.roads.road_count()
	var west_length: float = _polyline_length(WildsRoads.WEST_AVENUE_POINTS)
	var east_length: float = _polyline_length(WildsRoads.EAST_AVENUE_POINTS)
	var farm_length: float = _polyline_length(WildsRoads.FARM_GATE_POINTS)
	var west_spread: float = _z_spread(WildsRoads.WEST_AVENUE_POINTS)
	var east_spread: float = _z_spread(WildsRoads.EAST_AVENUE_POINTS)
	var farm_spread: float = _z_spread(WildsRoads.FARM_GATE_POINTS)

	assert_eq(road_total, 3, "três estradas saindo das aberturas da vila")
	assert_gt(west_length, 150.0, "estrada oeste passa de 150 m")
	assert_gt(east_length, 150.0, "estrada leste da avenida passa de 150 m")
	assert_gt(farm_length, 150.0, "estrada da fazenda passa de 150 m")
	assert_gt(west_spread, 5.0, "estrada oeste serpenteia")
	assert_gt(east_spread, 5.0, "estrada leste serpenteia")
	assert_gt(farm_spread, 5.0, "estrada da fazenda serpenteia")

	for mouth in mouths:
		var share: float = _terrain.road_share_at(mouth.x, mouth.y)
		var height: float = _terrain.height_at(mouth.x, mouth.y)

		assert_almost_eq(share, 1.0, 0.01, "estrada chega cheia na abertura %s" % [mouth])
		assert_almost_eq(
			height,
			WildsClearing.HUB_GROUND_HEIGHT,
			0.0001,
			"estrada encontra o nível da rua sem degrau em %s" % [mouth]
		)


func test_road_vertices_are_painted_dirt_and_marked_without_shore_alpha() -> void:
	var west_chunk: WildsChunk = WildsChunkBuilder.build(_terrain, Vector2i(-3, -1))
	var marked_vertices: int = 0
	var shore_alpha_hits: int = 0
	var dirt_matches: int = 0
	var core_vertices: int = 0
	var corner: Vector2 = Vector2(west_chunk.coords) * WildsChunk.SIZE

	for sample in west_chunk.roads.size():
		@warning_ignore("integer_division")
		var cell: Vector2 = Vector2(sample % SAMPLES, sample / SAMPLES)
		var world: Vector2 = corner + cell * WildsChunk.CELL
		var vertex_color: Color = west_chunk.colors[sample]
		var road_share: float

		if west_chunk.roads[sample] == 0:
			continue

		road_share = _terrain.road_share_at(world.x, world.y)
		marked_vertices += 1
		shore_alpha_hits += int(vertex_color.a >= WildsGrass.SHORE_LIMIT)

		if road_share >= 0.95:
			core_vertices += 1
			dirt_matches += int(_is_closer_to_dirt(vertex_color))

	assert_gt(marked_vertices, 20, "pedaço na estrada oeste marca vértices de estrada")
	assert_eq(shore_alpha_hits, 0, "estrada não abusa do alfa de areia da margem")
	assert_gt(core_vertices, 10, "miolo da estrada tem vários vértices puros")
	assert_eq(dirt_matches, core_vertices, "vértices do miolo levam a cor de terra")


func test_no_flora_fruit_or_obstacles_spawn_on_roads() -> void:
	var flora_on_road: int = 0
	var fruit_on_road: int = 0
	var obstacles_on_road: int = 0

	for chunk in _road_chunks:
		flora_on_road += _count_groups_on_road(chunk, chunk.flora)
		fruit_on_road += _count_groups_on_road(chunk, chunk.fruit)
		obstacles_on_road += _count_obstacles_on_road(chunk)

	assert_eq(flora_on_road, 0, "nenhuma planta nasce sobre as estradas")
	assert_eq(fruit_on_road, 0, "nenhuma fruta nasce sobre as estradas")
	assert_eq(obstacles_on_road, 0, "nenhum tronco ou pedra nasce sobre as estradas")


func test_neighbour_chunks_match_road_flag_at_seam() -> void:
	var west: WildsChunk = WildsChunkBuilder.build(_terrain, Vector2i(-3, -1))
	var east: WildsChunk = WildsChunkBuilder.build(_terrain, Vector2i(-2, -1))
	var mismatches: int = 0
	var seam_roads: int = 0

	for row in SAMPLES:
		var west_edge: int = row * SAMPLES + SAMPLES - 1
		var east_edge: int = row * SAMPLES

		seam_roads += int(west.roads[west_edge] > 0)
		mismatches += int(west.roads[west_edge] != east.roads[east_edge])
		mismatches += int(west.colors[west_edge] != east.colors[east_edge])

	assert_gt(seam_roads, 0, "a estrada oeste cruza a emenda entre os pedaços")
	assert_eq(mismatches, 0, "cor e marcação de estrada casam exatamente na emenda")


func test_chunk_view_passes_road_mask_in_ground_uvs() -> void:
	var chunk: WildsChunk = WildsChunkBuilder.build(_terrain, Vector2i(-3, -1))
	var built_view: WildsChunkView = WildsChunkView.build(chunk)
	var view: WildsChunkView = add_child_autofree(built_view)
	var ground: MeshInstance3D = view.get_node("Ground") as MeshInstance3D
	var arrays: Array = ground.mesh.surface_get_arrays(0)
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var mismatches: int = 0
	var road_uvs: int = 0

	for vertex in chunk.roads.size():
		var expected: float = float(chunk.roads[vertex])

		road_uvs += int(expected > 0.0)
		mismatches += int(not is_equal_approx(uvs[vertex].x, expected))

	assert_eq(uvs.size(), chunk.roads.size(), "UV de estrada cobre todos os vértices do chão")
	assert_gt(road_uvs, 20, "há vértices de estrada marcados na UV")
	assert_eq(mismatches, 0, "UV.x repassa exatamente chunk.roads para o shader")


func _count_groups_on_road(chunk: WildsChunk, groups: Dictionary[int, PackedFloat32Array]) -> int:
	var hits: int = 0

	for key: int in groups:
		hits += _count_transforms_on_road(chunk, groups[key])

	return hits


func _count_transforms_on_road(chunk: WildsChunk, transforms: PackedFloat32Array) -> int:
	var corner: Vector3 = chunk.origin()
	@warning_ignore("integer_division")
	var item_count: int = transforms.size() / WildsChunk.TRANSFORM_FLOATS
	var hits: int = 0

	for item_index in item_count:
		var base: int = item_index * WildsChunk.TRANSFORM_FLOATS
		var world_x: float = corner.x + transforms[base + WildsFlora.ORIGIN_X]
		var world_z: float = corner.z + transforms[base + WildsFlora.ORIGIN_Z]

		hits += int(_terrain.is_road_at(world_x, world_z))

	return hits


func _count_obstacles_on_road(chunk: WildsChunk) -> int:
	var corner: Vector3 = chunk.origin()
	var hits: int = 0

	for obstacle in chunk.obstacles:
		var world_x: float = corner.x + obstacle.x
		var world_z: float = corner.z + obstacle.z

		hits += int(_terrain.is_road_at(world_x, world_z))

	return hits


static func _polyline_length(points: PackedVector2Array) -> float:
	var total: float = 0.0

	for index in range(1, points.size()):
		total += points[index - 1].distance_to(points[index])

	return total


static func _z_spread(points: PackedVector2Array) -> float:
	var low: float = INF
	var high: float = -INF

	for point in points:
		low = minf(low, point.y)
		high = maxf(high, point.y)

	return high - low


static func _is_closer_to_dirt(color: Color) -> bool:
	var rgb: Vector3 = Vector3(color.r, color.g, color.b)
	var dirt: Vector3 = Vector3(
		WildsChunkBuilder.ROAD_DIRT.r, WildsChunkBuilder.ROAD_DIRT.g, WildsChunkBuilder.ROAD_DIRT.b
	)
	var grass: Vector3 = Vector3(
		WildsChunkBuilder.MEADOW_GRASS.r,
		WildsChunkBuilder.MEADOW_GRASS.g,
		WildsChunkBuilder.MEADOW_GRASS.b
	)

	return rgb.distance_squared_to(dirt) < rgb.distance_squared_to(grass)
