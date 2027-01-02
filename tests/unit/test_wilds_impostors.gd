extends GutTest
## Testes dos impostores de arvores distantes (world/wilds_impostors.gd) e das faixas de alcance
## e crossfade em features/wilds/wilds_chunk_content.gd.

const SEED: int = 20261128
const SURVEY_SIDE: int = 8
const HUB_RING_RADIUS: int = 4
const POSITION_TOLERANCE: float = 0.001

var _terrain: WildsTerrain
var _survey_coords: Array[Vector2i] = []


class CountedTerrain:
	extends WildsTerrain
	var samples: int = 0
	var corners: Dictionary[Vector2, bool] = {}

	func _init(seed_of_world: int) -> void:
		super(seed_of_world)

	func raw_height(x: float, z: float) -> float:
		corners[Vector2(x, z)] = true
		samples += 1
		return super(x, z)


func before_all() -> void:
	_terrain = WildsTerrain.new(SEED)

	for index in SURVEY_SIDE * SURVEY_SIDE:
		@warning_ignore("integer_division")
		var coords: Vector2i = Vector2i(index % SURVEY_SIDE, index / SURVEY_SIDE) * 3

		_survey_coords.append(coords)


## O worker que monta os impostores só mede cada canto uma vez por pedaço: plantas
## vizinhas compartilham o horizonte, mas continuam na altura do triângulo delas.
func test_nearby_impostors_share_only_their_horizon_corner_samples() -> void:
	var terrain: CountedTerrain = CountedTerrain.new(SEED)
	var repeats: int = 0
	var held: int = 0
	var wrong_height: int = 0

	for coords: Vector2i in [Vector2i(-20, -12), Vector2i(-19, -12), Vector2i(-18, -12)]:
		terrain.corners.clear()
		terrain.samples = 0

		var trees: Array[Dictionary] = WildsImpostors.trees_in_chunk(terrain, coords)

		repeats += terrain.samples - terrain.corners.size()
		held += trees.size()
		for tree in trees:
			var point: Vector2 = tree["world"]
			var separate: float = WildsImpostors.horizon_surface_height(terrain, point.x, point.y)

			if tree["horizon_y"] != separate:
				wrong_height += 1

	assert_gt(held, 3)
	assert_eq(repeats, 0, "no repeated raw_height calls in one chunk")
	assert_eq(wrong_height, 0, "each tree still sits at exactly its own interpolated height")


func test_every_impostor_species_fits_in_atlas_and_has_model() -> void:
	var capacity: int = WildsImpostors.ATLAS_COLUMNS * WildsImpostors.ATLAS_ROWS
	var seen_slots: Dictionary[int, bool] = {}
	var missing_models: Array[String] = []

	assert_lte(WildsImpostors.TREE_KINDS.size(), capacity)

	for kind: WildsFlora.Kind in WildsImpostors.TREE_KINDS:
		var slot: int = WildsImpostors.SLOT_BY_KIND[kind]
		var model_path: String = WildsChunkContent.MODEL_BY_KIND.get(kind, "")
		var kind_name: String = WildsFlora.Kind.keys()[kind]

		assert_between(slot, 0, capacity - 1)
		seen_slots[slot] = true

		if not ResourceLoader.exists(model_path):
			missing_models.append(kind_name)

	assert_eq(seen_slots.size(), WildsImpostors.TREE_KINDS.size())
	assert_eq(missing_models, [] as Array[String])


func test_impostors_sit_at_same_spots_as_real_trees() -> void:
	var total_real: int = 0
	var exact_matches: int = 0
	var match_ratio: float

	for coords: Vector2i in _survey_coords:
		var chunk: WildsChunk = WildsChunkBuilder.build(_terrain, coords)
		var impostors: Array[Dictionary] = WildsImpostors.trees_in_chunk(_terrain, coords, 1)
		var counts: Vector2i = _compare_chunk_trees(chunk, impostors)

		total_real += counts.x
		exact_matches += counts.y

	match_ratio = float(exact_matches) / maxf(float(total_real), 1.0)
	assert_gt(total_real, 40, "a varredura precisa ter arvores reais")
	assert_gte(match_ratio, 0.95, "impostores nascem exatamente no mesmo ponto das arvores reais")


func test_sparse_impostors_keep_forest_denser_than_meadow() -> void:
	var far_stride: int = WildsImpostors.stride_for_ring(2)
	var trees_by_biome: Dictionary[WildsTerrain.Biome, int] = {
		WildsTerrain.Biome.MEADOW: 0,
		WildsTerrain.Biome.FOREST: 0,
		WildsTerrain.Biome.HIGHLAND: 0,
	}
	var chunks_by_biome: Dictionary[WildsTerrain.Biome, int] = trees_by_biome.duplicate()
	var forest_average: float
	var meadow_average: float

	for coords: Vector2i in _survey_coords:
		var center: Vector2 = (Vector2(coords) + Vector2.ONE * 0.5) * WildsChunk.SIZE
		var biome: WildsTerrain.Biome = _terrain.biome_at(center.x, center.y)
		var impostors: Array[Dictionary] = WildsImpostors.trees_in_chunk(
			_terrain, coords, far_stride
		)

		trees_by_biome[biome] += impostors.size()
		chunks_by_biome[biome] += 1

	forest_average = (
		float(trees_by_biome[WildsTerrain.Biome.FOREST])
		/ maxf(float(chunks_by_biome[WildsTerrain.Biome.FOREST]), 1.0)
	)
	meadow_average = (
		float(trees_by_biome[WildsTerrain.Biome.MEADOW])
		/ maxf(float(chunks_by_biome[WildsTerrain.Biome.MEADOW]), 1.0)
	)

	assert_gt(chunks_by_biome[WildsTerrain.Biome.FOREST], 0)
	assert_gt(chunks_by_biome[WildsTerrain.Biome.MEADOW], 0)
	assert_gt(forest_average, meadow_average * 3.0, "floresta continua parecendo floresta ao longe")


func test_crossfade_and_mid_detail_ranges_are_consistent() -> void:
	var ground_range: float = WildsChunkContent.RANGE_BY_REACH[WildsChunkContent.Reach.GROUND]
	var shrub_range: float = WildsChunkContent.RANGE_BY_REACH[WildsChunkContent.Reach.SHRUB]
	var tree_range: float = WildsChunkContent.RANGE_BY_REACH[WildsChunkContent.Reach.TREE]
	var tree_margin: float = WildsChunkContent.FADE_MARGIN_BY_REACH[WildsChunkContent.Reach.TREE]
	var tree_fade_start: float = tree_range - tree_margin

	assert_gte(ground_range, 90.0, "detalhe de chao alcanca ~90 m")
	assert_gte(shrub_range, 220.0, "arbustos alcancam ~220 m")
	assert_lt(WildsImpostors.FADE_IN_START, tree_range, "impostor entra antes da arvore sumir")
	assert_lte(WildsImpostors.FADE_IN_END, tree_range, "impostor fecha antes do corte da arvore")
	assert_gt(WildsImpostors.FADE_IN_END, tree_fade_start, "faixas de crossfade se sobrepoem")
	assert_gte(WildsImpostors.FADE_OUT_END, 2500.0, "impostores cobrem pelo menos 2,5 km")
	assert_lt(WildsImpostors.FADE_OUT_START, WildsImpostors.FADE_OUT_END)


func test_no_impostors_on_town_roads_or_water() -> void:
	var clearing: WildsClearing = WildsClearing.hub_default()
	var hub_terrain: WildsTerrain = WildsTerrain.new(SEED, 0, clearing)
	var side: int = HUB_RING_RADIUS * 2 + 1
	var total_checked: int = 0
	var violations: int = 0

	for index in side * side:
		@warning_ignore("integer_division")
		var offset: Vector2i = Vector2i(index % side, index / side) - Vector2i.ONE * HUB_RING_RADIUS
		var impostors: Array[Dictionary] = WildsImpostors.trees_in_chunk(hub_terrain, offset, 1)

		total_checked += impostors.size()
		violations += _count_invalid_impostors(hub_terrain, clearing, impostors)

	for coords: Vector2i in _survey_coords:
		var impostors: Array[Dictionary] = WildsImpostors.trees_in_chunk(hub_terrain, coords, 1)

		total_checked += impostors.size()
		violations += _count_invalid_impostors(hub_terrain, clearing, impostors)

	assert_gt(total_checked, 100, "teste verifica centenas de impostores")
	assert_eq(violations, 0, "nenhum impostor nasce na vila, em estrada ou na agua")


func test_impostors_sit_on_horizon_mesh_surface() -> void:
	var new_horizon: WildsHorizon = WildsHorizon.new()
	var horizon: WildsHorizon = add_child_autofree(new_horizon)
	var center_a: Vector2i = Vector2i.ZERO
	var center_b: Vector2i = Vector2i(7, -5)
	var vertices_a: PackedVector3Array
	var vertices_b: PackedVector3Array
	var checked: int = 0
	var max_error: float = 0.0
	var max_recenter_diff: float = 0.0
	var inside_y: float = WildsImpostors.seated_ground_height(12.5, 4.0, 200.0, 374.0)
	var outside_y: float = WildsImpostors.seated_ground_height(12.5, 4.0, 500.0, 374.0)

	assert_eq(WildsImpostors.HORIZON_CELL, WildsHorizon.CELL)
	assert_eq(WildsImpostors.HORIZON_SINK, WildsHorizon.SINK)
	horizon._build_in_background(_terrain, center_a)
	vertices_a = horizon._arrays[Mesh.ARRAY_VERTEX]
	horizon._build_in_background(_terrain, center_b)
	vertices_b = horizon._arrays[Mesh.ARRAY_VERTEX]

	for coords: Vector2i in _survey_coords:
		var impostors: Array[Dictionary] = WildsImpostors.trees_in_chunk(_terrain, coords, 1)
		var errors: Vector2 = _measure_horizon_errors(
			impostors, vertices_a, center_a, vertices_b, center_b
		)

		checked += impostors.size()
		max_error = maxf(max_error, errors.x)
		max_recenter_diff = maxf(max_recenter_diff, errors.y)

	assert_gt(checked, 40, "teste verifica dezenas de impostores sobre o horizonte")
	assert_lt(max_error, 0.02, "impostor assenta a menos de 2 cm da superficie real do horizonte")
	assert_lt(max_recenter_diff, 0.01, "recentralizar o horizonte mantem a mesma altura")
	assert_almost_eq(inside_y, 12.5, 0.001, "dentro dos pedacos carregados usa a altura exata")
	assert_almost_eq(
		outside_y, 4.0, 0.001, "fora dos pedacos carregados usa a altura da malha do horizonte"
	)


## Regressão de uma borda de tile real: as árvores velhas de copa larga passam da folga fixa
## de 12 m. O shader vira os cartões para a câmera em qualquer direção e escolhe uma de duas
## alturas; a caixa precisa conter o cartão inteiro em ambos os casos, não só seus pés.
func test_impostor_tile_bounds_contain_the_billboards_from_all_sides() -> void:
	var layer: WildsFarTrees = add_child_autofree(WildsFarTrees.new())
	var coords: Vector2i = Vector2i(-2, -6)
	var data: Dictionary
	var buffer: PackedFloat32Array
	var tile: MultiMeshInstance3D
	var expected: AABB
	var missed: int = 0

	layer._terrain = WildsTerrain.new(SEED, 0, WildsClearing.hub_default())
	data = layer._build_tile_data(coords, 2)
	buffer = data["buffer"]
	layer._install_tile(data)
	tile = layer._tiles[coords]
	expected = _billboard_bounds(buffer)

	# A caixa exata cobre os extremos nas orientações de eixo (logo também os ângulos entre elas).
	for corner in 8:
		missed += int(not tile.custom_aabb.has_point(expected.get_endpoint(corner)))

	assert_gt(buffer.size(), WildsImpostors.FLOATS_PER_INSTANCE, "real tile, multiple trees")
	assert_eq(missed, 0, "the shader's geometry must never lie outside the culling box")
	assert_lt(tile.custom_aabb.position.distance_to(expected.position), 0.10, "tight lower bound")
	assert_lt(tile.custom_aabb.end.distance_to(expected.end), 0.10, "tight upper bound")
	assert_gte(
		tile.visibility_range_end,
		WildsImpostors.FADE_OUT_END + tile.custom_aabb.size.length() * 0.5,
		"the tile cannot vanish while any foot is still inside the fade range"
	)


func _billboard_bounds(buffer: PackedFloat32Array) -> AABB:
	var result: AABB
	var initialized: bool = false

	for first in range(0, buffer.size(), WildsImpostors.FLOATS_PER_INSTANCE):
		var placed: Transform3D = WildsChunk.read_transform(buffer, first)
		var half_width: float = placed.basis.x.length() * 0.5
		var height: float = placed.basis.y.length()

		for y in [placed.origin.y, placed.origin.y + buffer[first + 15]]:
			var foot: Vector3 = Vector3(placed.origin.x, y, placed.origin.z)

			for axis in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
				var bottom: Vector3 = foot + axis * half_width
				var top: Vector3 = bottom + Vector3.UP * height

				if not initialized:
					result = AABB(bottom, Vector3.ZERO)
					initialized = true

				result = result.expand(bottom).expand(top)

	return result


func _compare_chunk_trees(chunk: WildsChunk, impostors: Array[Dictionary]) -> Vector2i:
	var real_trees: int = 0
	var matched: int = 0
	var corner: Vector3 = chunk.origin()

	for key: int in chunk.flora:
		var kind: WildsFlora.Kind = WildsFlora.kind_of(key)
		var counts: Vector2i

		if not WildsImpostors.SLOT_BY_KIND.has(kind):
			continue

		counts = _match_kind_transforms(kind, chunk.flora[key], corner, impostors)
		real_trees += counts.x
		matched += counts.y

	return Vector2i(real_trees, matched)


func _match_kind_transforms(
	kind: WildsFlora.Kind,
	transforms: PackedFloat32Array,
	corner: Vector3,
	impostors: Array[Dictionary]
) -> Vector2i:
	@warning_ignore("integer_division")
	var plant_count: int = transforms.size() / WildsChunk.TRANSFORM_FLOATS
	var matched: int = 0

	for index in plant_count:
		var start: int = index * WildsChunk.TRANSFORM_FLOATS
		var world_x: float = corner.x + transforms[start + WildsFlora.ORIGIN_X]
		var world_z: float = corner.z + transforms[start + WildsFlora.ORIGIN_Z]
		var world: Vector2 = Vector2(world_x, world_z)

		if _has_matching_impostor(impostors, kind, world):
			matched += 1

	return Vector2i(plant_count, matched)


func _has_matching_impostor(
	impostors: Array[Dictionary], kind: WildsFlora.Kind, world: Vector2
) -> bool:
	var expected_slot: int = WildsImpostors.SLOT_BY_KIND[kind]

	for entry: Dictionary in impostors:
		var entry_world: Vector2 = entry["world"]
		var is_same_kind: bool = entry["kind"] == kind and entry["slot"] == expected_slot

		if is_same_kind and entry_world.distance_to(world) <= POSITION_TOLERANCE:
			return true

	return false


func _count_invalid_impostors(
	terrain: WildsTerrain, clearing: WildsClearing, impostors: Array[Dictionary]
) -> int:
	var invalid: int = 0

	for entry: Dictionary in impostors:
		var world: Vector2 = entry["world"]
		var ground_y: float = entry["ground_y"]
		var water: float = terrain.water_level_at(world.x, world.y)
		var in_town: bool = (
			clearing.is_in_town(world.x, world.y, WildsClearing.FLORA_TREE_START)
			or clearing.distance_to_footprint(world.x, world.y) <= 0.0
		)
		var on_road: bool = terrain.is_road_at(world.x, world.y)
		var in_water: bool = (
			terrain.is_water_at(world.x, world.y)
			or (water != WildsRivers.NO_WATER and ground_y < water + WildsFlora.DRY_MARGIN)
		)

		if in_town or on_road or in_water:
			invalid += 1

	return invalid


func _chunk_with_flora() -> WildsChunk:
	var best: WildsChunk = WildsChunkBuilder.build(_terrain, _survey_coords[0])

	for coords: Vector2i in _survey_coords:
		var candidate: WildsChunk = WildsChunkBuilder.build(_terrain, coords)

		if candidate.flora.size() > best.flora.size():
			best = candidate

	return best


func _measure_horizon_errors(
	impostors: Array[Dictionary],
	vertices_a: PackedVector3Array,
	center_a: Vector2i,
	vertices_b: PackedVector3Array,
	center_b: Vector2i
) -> Vector2:
	var max_error: float = 0.0
	var max_recenter_diff: float = 0.0

	for entry: Dictionary in impostors:
		var world: Vector2 = entry["world"]
		var impostor_horizon_y: float = entry["horizon_y"]
		var mesh_y_a: float = _horizon_mesh_height_at(vertices_a, center_a, world)
		var mesh_y_b: float = _horizon_mesh_height_at(vertices_b, center_b, world)
		var helper_y: float = WildsHorizon.surface_height(_terrain, world.x, world.y)

		max_error = maxf(max_error, absf(impostor_horizon_y - mesh_y_a))
		max_error = maxf(max_error, absf(helper_y - mesh_y_a))
		max_recenter_diff = maxf(max_recenter_diff, absf(mesh_y_a - mesh_y_b))

	return Vector2(max_error, max_recenter_diff)


## Altura real do triangulo renderizado na malha de WildsHorizon em (world.x, world.y).
func _horizon_mesh_height_at(
	vertices: PackedVector3Array, center: Vector2i, world: Vector2
) -> float:
	@warning_ignore("integer_division")
	var half_cells: int = WildsHorizon.CELLS_PER_SIDE / 2
	var local: Vector2 = world - Vector2(center) * WildsHorizon.CELL
	var col_float: float = local.x / WildsHorizon.CELL + float(half_cells)
	var row_float: float = local.y / WildsHorizon.CELL + float(half_cells)
	var col: int = floori(col_float)
	var row: int = floori(row_float)
	var u: float = col_float - float(col)
	var v: float = row_float - float(row)
	var corner: int = row * WildsHorizon.SAMPLES_PER_SIDE + col
	var y00: float = vertices[corner].y
	var y10: float = vertices[corner + 1].y
	var y01: float = vertices[corner + WildsHorizon.SAMPLES_PER_SIDE].y
	var y11: float = vertices[corner + WildsHorizon.SAMPLES_PER_SIDE + 1].y
	var surface: float

	if u + v <= 1.0:
		surface = y00 + (y10 - y00) * u + (y01 - y00) * v
	else:
		surface = y11 + (y01 - y11) * (1.0 - u) + (y10 - y11) * (1.0 - v)

	return surface - WildsHorizon.SINK
