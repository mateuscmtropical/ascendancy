extends GutTest
## Regras do mundo gerado por semente (world/wilds_*.gd): mesma semente = mesmo mundo, pedaços
## vizinhos casam na emenda, rio só desce (plantas e bichos: test_wilds_content.gd).

const SEED: int = 20261128
const OTHER_SEED: int = 7
const SAMPLES: int = WildsChunk.SAMPLES_PER_SIDE

var _terrain: WildsTerrain


func before_all() -> void:
	_terrain = WildsTerrain.new(SEED)


func test_sub_seed_is_stable_and_separates_layers() -> void:
	var flora: int = WildsSeed.sub_seed(SEED, 0, 3, -2, WildsSeed.Layer.FLORA)
	var fauna: int = WildsSeed.sub_seed(SEED, 0, 3, -2, WildsSeed.Layer.FAUNA)

	assert_eq(flora, WildsSeed.sub_seed(SEED, 0, 3, -2, WildsSeed.Layer.FLORA))
	assert_ne(flora, fauna, "cada camada tem a sua semente")
	assert_ne(flora, WildsSeed.sub_seed(SEED, 0, -2, 3, WildsSeed.Layer.FLORA))
	assert_ne(flora, WildsSeed.sub_seed(SEED, 1, 3, -2, WildsSeed.Layer.FLORA))
	assert_between(flora, 0, WildsSeed.MASK_32_BITS)


func test_same_seed_builds_the_same_chunk() -> void:
	var first: WildsChunk = WildsChunkBuilder.build(_terrain, Vector2i(2, -1))
	var again: WildsChunk = WildsChunkBuilder.build(WildsTerrain.new(SEED), Vector2i(2, -1))

	assert_eq(first.heights, again.heights)
	assert_eq(first.colors, again.colors)
	assert_eq(first.water_vertices, again.water_vertices)
	assert_eq(first.flora, again.flora)
	assert_eq(first.fruit, again.fruit)
	assert_eq(first.animal_spots, again.animal_spots)


func test_other_seed_builds_another_world() -> void:
	var first: WildsChunk = WildsChunkBuilder.build(_terrain, Vector2i(2, -1))
	var other: WildsChunk = WildsChunkBuilder.build(WildsTerrain.new(OTHER_SEED), Vector2i(2, -1))

	assert_ne(first.heights, other.heights)


func test_build_order_does_not_change_a_chunk() -> void:
	var fresh: WildsTerrain = WildsTerrain.new(SEED)
	var far_first: WildsChunk = WildsChunkBuilder.build(fresh, Vector2i(40, 33))
	var late: WildsChunk = WildsChunkBuilder.build(fresh, Vector2i(2, -1))
	var early: WildsChunk = WildsChunkBuilder.build(_terrain, Vector2i(2, -1))

	assert_not_null(far_first)
	assert_eq(late.heights, early.heights, "o rio não depende de quem pediu primeiro")


func test_neighbour_chunks_match_at_the_seam() -> void:
	var west: WildsChunk = WildsChunkBuilder.build(_terrain, Vector2i(0, 0))
	var east: WildsChunk = WildsChunkBuilder.build(_terrain, Vector2i(1, 0))
	var south: WildsChunk = WildsChunkBuilder.build(_terrain, Vector2i(0, 1))
	var mismatches: int = 0

	for row in SAMPLES:
		var west_edge: int = row * SAMPLES + SAMPLES - 1
		var east_edge: int = row * SAMPLES
		var north_edge: int = (SAMPLES - 1) * SAMPLES + row

		mismatches += int(west.heights[west_edge] != east.heights[east_edge])
		mismatches += int(west.normals[west_edge] != east.normals[east_edge])
		mismatches += int(west.colors[west_edge] != east.colors[east_edge])
		mismatches += int(west.heights[north_edge] != south.heights[row])
		mismatches += int(west.normals[north_edge] != south.normals[row])

	assert_eq(mismatches, 0, "altura, normal e cor iguais nos vértices da emenda")


func test_rivers_run_downhill_to_a_lake() -> void:
	var rivers: Array = _surveyed_rivers()
	var climbs: int = 0
	var dry_mouths: int = 0

	for river: PackedVector3Array in rivers:
		climbs += _count_climbs(river)
		dry_mouths += int(not _ends_in_water(river))

	assert_gt(rivers.size(), 0, "a varredura acha rios")
	assert_eq(climbs, 0, "o leito nunca sobe da nascente ao lago")
	assert_eq(dry_mouths, 0, "todo rio acaba num lago")


func test_river_water_stays_below_both_banks() -> void:
	var rivers: Array = _surveyed_rivers()
	var floods: int = 0

	for river: PackedVector3Array in rivers:
		floods += _count_floods(river)

	assert_eq(floods, 0, "a margem fica acima da água dos dois lados")


func test_river_carves_the_ground() -> void:
	var river: PackedVector3Array = _surveyed_rivers()[0]
	@warning_ignore("integer_division")
	var node: Vector3 = river[river.size() / 2]

	assert_almost_eq(_terrain.height_at(node.x, node.z), node.y, 0.75, "o chão desce ao leito")
	assert_true(_terrain.is_water_at(node.x, node.z))
	assert_lt(node.y, _terrain.smooth_height(node.x, node.z))


func _surveyed_rivers() -> Array:
	var rivers: Array = []

	for region_index in 9:
		@warning_ignore("integer_division")
		var region: Vector2i = Vector2i(region_index % 3, region_index / 3)

		rivers.append_array(_terrain.rivers.rivers_of_region(region))

	return rivers


func _count_climbs(river: PackedVector3Array) -> int:
	var climbs: int = 0

	for node in range(1, river.size()):
		climbs += int(river[node].y > river[node - 1].y)

	return climbs


func _ends_in_water(river: PackedVector3Array) -> bool:
	var mouth: Vector3 = river[river.size() - 1]

	return _terrain.is_water_at(mouth.x, mouth.z)


## Dos dois lados de cada nó, logo além da margem, o chão seco tem de estar acima da água do rio
## (onde outro rio chega junto, o ponto cai no canal dele e não conta).
func _count_floods(river: PackedVector3Array) -> int:
	var floods: int = 0

	for node in range(1, river.size() - 1):
		var along: Vector3 = river[node + 1] - river[node - 1]
		var side: Vector2 = Vector2(along.x, along.z).orthogonal().normalized()
		var center: Vector2 = Vector2(river[node].x, river[node].z)
		var water: float = _terrain.water_level_at(center.x, center.y)
		var reach: float = _terrain.rivers.half_width_at(node) * WildsRivers.BANK_REACH * 1.02

		floods += int(_is_flooded(center + side * reach, water))
		floods += int(_is_flooded(center - side * reach, water))

	return floods


func _is_flooded(bank: Vector2, water: float) -> bool:
	var is_dry_ground: bool = _terrain.water_level_at(bank.x, bank.y) == WildsRivers.NO_WATER

	return is_dry_ground and _terrain.height_at(bank.x, bank.y) <= water
