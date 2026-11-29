extends GutTest
## Testes do detalhe de perto: novas especies da natureza, detalhe miudo agrupado
## (world/wilds_clutter.gd) e escurecimento de contato sob arvores e arbustos
## (world/wilds_chunk_builder.gd).

const SEED: int = 20261128
const OTHER_SEED: int = 7
const SURVEY_SIDE: int = 8
const HUB_SCAN_RADIUS: int = 3
const TILES_PER_CHUNK_SIDE: int = int(WildsChunk.SIZE / WildsClutter.TILE_SIZE)

var _terrain: WildsTerrain
var _survey: Array[WildsChunk] = []


func before_all() -> void:
	_terrain = WildsTerrain.new(SEED)

	for index in SURVEY_SIDE * SURVEY_SIDE:
		@warning_ignore("integer_division")
		var coords: Vector2i = Vector2i(index % SURVEY_SIDE, index / SURVEY_SIDE) * 3
		var built: WildsChunk = WildsChunkBuilder.build(_terrain, coords)

		_survey.append(built)


func test_new_nature_species_exist_and_scatter_in_biomes() -> void:
	var new_kinds: Array[WildsFlora.Kind] = [
		WildsFlora.Kind.BROADLEAF_FULL,
		WildsFlora.Kind.BROADLEAF_WIDE,
		WildsFlora.Kind.PINE_MEDIUM,
		WildsFlora.Kind.GRASS_SHORT,
	]

	for kind: WildsFlora.Kind in new_kinds:
		var path: String = WildsChunkContent.MODEL_BY_KIND.get(kind, "")
		var count: int = _count_species_in_survey(kind)

		assert_true(ResourceLoader.exists(path), "modelo da nova especie existe")
		assert_gt(count, 0, "nova especie nasce nos biomas da varredura")


func test_clutter_is_deterministic_for_same_seed() -> void:
	var chunk: WildsChunk = _chunk_with_many_trees()
	var tile: Vector2i = chunk.coords * TILES_PER_CHUNK_SIDE + Vector2i(1, 1)
	var first: Dictionary = WildsClutter.generate_tile(chunk, tile, SEED)
	var again: Dictionary = WildsClutter.generate_tile(chunk, tile, SEED)
	var other: Dictionary = WildsClutter.generate_tile(chunk, tile, OTHER_SEED)
	var total_first: int = _count_tile_props(first)

	assert_gt(total_first, 0, "ladrilho com arvores gera detalhe miudo")
	assert_eq(first, again, "mesma semente gera exatamente o mesmo detalhe miudo")
	assert_ne(first, other, "outra semente desloca o detalhe miudo")


func test_clutter_clusters_around_trees_and_rocks_with_expected_stone_scale() -> void:
	var with_anchors_total: int = 0
	var with_anchors_tiles: int = 0
	var open_total: int = 0
	var open_tiles: int = 0
	var bad_stone_scales: int = 0
	var avg_clustered: float
	var avg_open: float

	for chunk: WildsChunk in _survey:
		var stats: Dictionary = _measure_chunk_clutter(chunk)

		with_anchors_total += stats["anchored_props"]
		with_anchors_tiles += stats["anchored_tiles"]
		open_total += stats["open_props"]
		open_tiles += stats["open_tiles"]
		bad_stone_scales += stats["bad_stone_scales"]

	avg_clustered = float(with_anchors_total) / maxf(float(with_anchors_tiles), 1.0)
	avg_open = float(open_total) / maxf(float(open_tiles), 1.0)

	assert_gt(with_anchors_tiles, 0, "varredura tem ladrilhos com arvores ou pedras")
	assert_gt(open_tiles, 0, "varredura tem ladrilhos abertos sem ancoras")
	assert_gt(avg_clustered, avg_open * 2.5, "detalhe miudo se agrupa sob arvores e pedras")
	assert_eq(bad_stone_scales, 0, "pedrinhas ficam dentro da escala 0.12..0.40")


func test_clutter_excludes_town_roads_water_and_scars() -> void:
	var clearing: WildsClearing = WildsClearing.hub_default()
	var hub_terrain: WildsTerrain = WildsTerrain.new(SEED, 0, clearing)
	var side: int = HUB_SCAN_RADIUS * 2 + 1
	var checked: int = 0
	var violations: int = 0
	var rich_chunk: WildsChunk = _chunk_with_many_trees()
	var rich_tile: Vector2i = rich_chunk.coords * TILES_PER_CHUNK_SIDE + Vector2i(1, 1)
	var scar_corner: Vector2 = Vector2(rich_tile) * WildsClutter.TILE_SIZE
	var scar_rect: Rect2 = Rect2(scar_corner, Vector2.ONE * WildsClutter.TILE_SIZE)
	var scar_list: Array[Rect2] = [scar_rect]
	var scar_buffers: Dictionary = WildsClutter.generate_tile(
		rich_chunk, rich_tile, SEED, null, scar_list
	)
	var scar_prop_count: int = _count_tile_props(scar_buffers)
	var clutter_node: WildsNearClutter = WildsNearClutter.new()
	var near_clutter: WildsNearClutter = add_child_autofree(clutter_node)
	var active_scars: int

	for index in side * side:
		@warning_ignore("integer_division")
		var coords: Vector2i = Vector2i(index % side, index / side) - Vector2i.ONE * HUB_SCAN_RADIUS
		var chunk: WildsChunk = WildsChunkBuilder.build(hub_terrain, coords)
		var counts: Vector2i = _audit_hub_chunk_clutter(chunk, hub_terrain, clearing)

		checked += counts.x
		violations += counts.y

	assert_gt(checked, 40, "teste audita dezenas de instancias perto da vila e estradas")
	assert_eq(violations, 0, "detalhe miudo nunca nasce na vila, em estrada ou na agua")
	assert_eq(scar_prop_count, 0, "detalhe miudo nunca nasce sobre cratera")

	near_clutter.exclude_scar(scar_rect)
	active_scars = near_clutter.scar_rects().size()
	assert_eq(active_scars, 1)
	near_clutter.restore_scar(scar_rect)
	active_scars = near_clutter.scar_rects().size()
	assert_eq(active_scars, 0)


func test_canopy_contact_darkening_is_deterministic_and_preserves_seams_and_roads() -> void:
	var clearing: WildsClearing = WildsClearing.hub_default()
	var hub_terrain: WildsTerrain = WildsTerrain.new(SEED, 0, clearing)
	var forest_chunk: WildsChunk = _chunk_with_many_trees()
	var rebuilt: WildsChunk = WildsChunkBuilder.build(_terrain, forest_chunk.coords)
	var shade: PackedFloat32Array = WildsChunkBuilder.canopy_shade_of(forest_chunk)
	var road_chunk: WildsChunk = WildsChunkBuilder.build(hub_terrain, Vector2i(-2, 0))
	var border_shades: int = _count_shaded_border_vertices(shade)
	var dark_checks: Vector3i = _audit_darkened_vertices(forest_chunk, _terrain, shade)
	var road_violations: int = _count_darkened_road_vertices(road_chunk, hub_terrain)

	assert_eq(forest_chunk.colors, rebuilt.colors, "escurecimento de contato e deterministico")
	assert_eq(border_shades, 0, "bordas do pedaco ficam intactas para casar a emenda")
	assert_gt(dark_checks.x, 10, "floresta tem varios vertices escurecidos sob copas")
	assert_eq(dark_checks.y, 0, "vertices sob copas ficam mais escuros mantendo o alfa")
	assert_eq(dark_checks.z, 0, "escurecimento nao dispara matiz de estrada no shader")
	assert_eq(road_violations, 0, "estradas nao sao escurecidas pela sombra de copa")


func _count_species_in_survey(kind: WildsFlora.Kind) -> int:
	var total: int = 0

	for chunk: WildsChunk in _survey:
		total += _count_species_in_chunk(chunk, kind)

	return total


func _count_species_in_chunk(chunk: WildsChunk, kind: WildsFlora.Kind) -> int:
	var floats: int = 0

	for key: int in chunk.flora:
		if WildsFlora.kind_of(key) == kind:
			floats += chunk.flora[key].size()

	@warning_ignore("integer_division")
	return floats / WildsChunk.TRANSFORM_FLOATS


func _chunk_with_many_trees() -> WildsChunk:
	var best: WildsChunk = _survey[0]
	var best_trees: int = 0

	for chunk: WildsChunk in _survey:
		var count: int = _count_species_in_chunk(chunk, WildsFlora.Kind.BROADLEAF_ROUND)

		count += _count_species_in_chunk(chunk, WildsFlora.Kind.PINE_FULL)

		if count > best_trees:
			best_trees = count
			best = chunk

	return best


func _count_tile_props(buffers: Dictionary) -> int:
	var total: int = 0

	for prop: WildsClutter.Prop in buffers:
		var data: PackedFloat32Array = buffers[prop]

		@warning_ignore("integer_division")
		total += data.size() / WildsChunk.TRANSFORM_FLOATS

	return total


func _measure_chunk_clutter(chunk: WildsChunk) -> Dictionary:
	var first_tile: Vector2i = chunk.coords * TILES_PER_CHUNK_SIDE
	var anchored_props: int = 0
	var anchored_tiles: int = 0
	var open_props: int = 0
	var open_tiles: int = 0
	var bad_stone_scales: int = 0

	for tile_index in TILES_PER_CHUNK_SIDE * TILES_PER_CHUNK_SIDE:
		@warning_ignore("integer_division")
		var offset: Vector2i = Vector2i(
			tile_index % TILES_PER_CHUNK_SIDE, tile_index / TILES_PER_CHUNK_SIDE
		)
		var coords: Vector2i = first_tile + offset
		var anchors: Array[Dictionary] = WildsClutter.anchors_near_tile(chunk, coords)
		var buffers: Dictionary = WildsClutter.generate_tile(chunk, coords, SEED)
		var count: int = _count_tile_props(buffers)

		bad_stone_scales += _count_bad_stone_scales(buffers[WildsClutter.Prop.SMALL_STONE])

		if anchors.is_empty():
			open_props += count
			open_tiles += 1
		else:
			anchored_props += count
			anchored_tiles += 1

	return {
		"anchored_props": anchored_props,
		"anchored_tiles": anchored_tiles,
		"open_props": open_props,
		"open_tiles": open_tiles,
		"bad_stone_scales": bad_stone_scales,
	}


func _count_bad_stone_scales(transforms: PackedFloat32Array) -> int:
	@warning_ignore("integer_division")
	var count: int = transforms.size() / WildsChunk.TRANSFORM_FLOATS
	var bad: int = 0
	var min_scale: float = WildsClutter.STONE_SCALE_RANGE.x - 0.001
	var max_scale: float = WildsClutter.STONE_SCALE_RANGE.y + 0.001

	for index in count:
		var start: int = index * WildsChunk.TRANSFORM_FLOATS
		var scale_x: float = (
			Vector3(transforms[start], transforms[start + 4], transforms[start + 8]).length()
		)

		if scale_x < min_scale or scale_x > max_scale:
			bad += 1

	return bad


func _audit_hub_chunk_clutter(
	chunk: WildsChunk, terrain: WildsTerrain, clearing: WildsClearing
) -> Vector2i:
	var first_tile: Vector2i = chunk.coords * TILES_PER_CHUNK_SIDE
	var checked: int = 0
	var violations: int = 0

	for tile_index in TILES_PER_CHUNK_SIDE * TILES_PER_CHUNK_SIDE:
		@warning_ignore("integer_division")
		var offset: Vector2i = Vector2i(
			tile_index % TILES_PER_CHUNK_SIDE, tile_index / TILES_PER_CHUNK_SIDE
		)
		var coords: Vector2i = first_tile + offset
		var corner: Vector2 = Vector2(coords) * WildsClutter.TILE_SIZE
		var buffers: Dictionary = WildsClutter.generate_tile(chunk, coords, SEED, clearing)
		var result: Vector2i = _audit_tile_buffers(buffers, corner, chunk, terrain, clearing)

		checked += result.x
		violations += result.y

	return Vector2i(checked, violations)


func _audit_tile_buffers(
	buffers: Dictionary,
	corner: Vector2,
	chunk: WildsChunk,
	terrain: WildsTerrain,
	clearing: WildsClearing
) -> Vector2i:
	var checked: int = 0
	var violations: int = 0

	for prop: WildsClutter.Prop in buffers:
		var counts: Vector2i = _audit_prop_transforms(
			buffers[prop], corner, chunk, terrain, clearing
		)

		checked += counts.x
		violations += counts.y

	return Vector2i(checked, violations)


func _audit_prop_transforms(
	transforms: PackedFloat32Array,
	corner: Vector2,
	chunk: WildsChunk,
	terrain: WildsTerrain,
	clearing: WildsClearing
) -> Vector2i:
	@warning_ignore("integer_division")
	var count: int = transforms.size() / WildsChunk.TRANSFORM_FLOATS
	var violations: int = 0

	for index in count:
		var start: int = index * WildsChunk.TRANSFORM_FLOATS
		var world_x: float = corner.x + transforms[start + WildsFlora.ORIGIN_X]
		var world_z: float = corner.y + transforms[start + WildsFlora.ORIGIN_Z]
		var in_town: bool = clearing.is_excluded(
			world_x, world_z, WildsClutter.TOWN_MARGIN - clearing.blend_width
		)
		var on_road: bool = terrain.is_road_at(world_x, world_z)
		var in_water: bool = (
			terrain.is_water_at(world_x, world_z) or chunk.is_wet_at(world_x, world_z)
		)

		if in_town or on_road or in_water:
			violations += 1

	return Vector2i(count, violations)


func _count_shaded_border_vertices(shade: PackedFloat32Array) -> int:
	var samples: int = WildsChunk.SAMPLES_PER_SIDE
	var count: int = 0

	for index in samples:
		count += int(shade[index] > 0.0)
		count += int(shade[(samples - 1) * samples + index] > 0.0)
		count += int(shade[index * samples] > 0.0)
		count += int(shade[index * samples + samples - 1] > 0.0)

	return count


func _audit_darkened_vertices(
	chunk: WildsChunk, terrain: WildsTerrain, shade: PackedFloat32Array
) -> Vector3i:
	var samples: int = WildsChunk.SAMPLES_PER_SIDE
	var corner: Vector2 = Vector2(chunk.coords) * WildsChunk.SIZE
	var darkened_count: int = 0
	var bad_darkening: int = 0
	var bad_hue: int = 0

	for vertex in samples * samples:
		var amount: float = shade[vertex]
		@warning_ignore("integer_division")
		var col: int = vertex % samples
		@warning_ignore("integer_division")
		var row: int = vertex / samples
		var world_x: float = corner.x + col * WildsChunk.CELL
		var world_z: float = corner.y + row * WildsChunk.CELL
		var base: Color
		var final_color: Color

		if amount <= 0.0:
			continue

		base = WildsChunkBuilder.ground_color(terrain, world_x, world_z, chunk.heights[vertex])

		if base.a >= WildsChunkBuilder.CANOPY_SHORE_LIMIT:
			continue

		final_color = chunk.colors[vertex]
		darkened_count += 1

		if final_color.get_luminance() >= base.get_luminance():
			bad_darkening += 1

		if not is_equal_approx(final_color.a, base.a):
			bad_darkening += 1

		if final_color.g - final_color.r <= 0.03:
			bad_hue += 1

	return Vector3i(darkened_count, bad_darkening, bad_hue)


func _count_darkened_road_vertices(chunk: WildsChunk, terrain: WildsTerrain) -> int:
	var samples: int = WildsChunk.SAMPLES_PER_SIDE
	var corner: Vector2 = Vector2(chunk.coords) * WildsChunk.SIZE
	var violations: int = 0

	for vertex in samples * samples:
		@warning_ignore("integer_division")
		var col: int = vertex % samples
		@warning_ignore("integer_division")
		var row: int = vertex / samples
		var world_x: float = corner.x + col * WildsChunk.CELL
		var world_z: float = corner.y + row * WildsChunk.CELL
		var base: Color

		if chunk.roads[vertex] == 0:
			continue

		base = WildsChunkBuilder.ground_color(terrain, world_x, world_z, chunk.heights[vertex])

		if not chunk.colors[vertex].is_equal_approx(base):
			violations += 1

	return violations
