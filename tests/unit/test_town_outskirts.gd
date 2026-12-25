extends GutTest
## O lado de fora do muro da vila inicial (TownOutskirts): tudo o que foi desenhado cabe, fica
## seco e em chão plano, fora da vila, das estradas e do que já existe em volta.

const MOST_UNEVEN: float = 0.35

var _clearing: WildsClearing
var _outskirts: TownOutskirts
var _terrain: WildsTerrain


func before_all() -> void:
	_clearing = WildsClearing.hub_default()
	_outskirts = _clearing.outskirts
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, _clearing)


func test_every_house_and_field_has_its_place() -> void:
	assert_eq(_outskirts.layout.houses.size(), TownOutskirts.HOUSES.size(), "casas")
	assert_eq(_outskirts.fields.size(), TownOutskirts.FIELDS.size(), "lavouras")


func test_houses_stand_on_level_dry_ground_outside_the_wall() -> void:
	for lot in _outskirts.layout.houses:
		var middle: float = _terrain.height_at(lot.center.x, lot.center.y)

		for corner in lot.outline():
			var ground: float = _terrain.height_at(corner.x, corner.y)

			assert_almost_eq(ground, middle, MOST_UNEVEN, str(lot.center))
			assert_false(_terrain.is_water_at(corner.x, corner.y), "seca %s" % lot.center)
			assert_gt(_clearing.distance_to_town(corner.x, corner.y), 0.0, "fora %s" % lot.center)


func test_nothing_wild_grows_on_a_field_or_a_house() -> void:
	for lot in _outskirts.fields + _outskirts.layout.houses:
		assert_true(_terrain.is_road_at(lot.center.x, lot.center.y), str(lot.center))


func test_the_path_goes_from_one_gate_to_the_other() -> void:
	for path in [TownOutskirts.SOUTH_PATH, TownOutskirts.NORTH_PATH]:
		assert_lt(_clearing.road_map.spot_at(path[0].x, path[0].y).x, 0.0, "sai da estrada")

		for spot: Vector2 in path.slice(1, -1):
			assert_false(_terrain.is_water_at(spot.x, spot.y), "seco em %s" % spot)


func test_houses_and_trees_reach_the_chunks() -> void:
	var spot: Vector2 = _outskirts.layout.houses[0].at(0.0, 0.0)
	var coords: Vector2i = Vector2i((spot / WildsChunk.SIZE).floor())
	var chunk: WildsChunk = WildsChunkBuilder.build(_terrain, coords)

	assert_true(chunk.places.has(TownOutskirts.HOUSES[0][0]), "a casa está no pedaço")
