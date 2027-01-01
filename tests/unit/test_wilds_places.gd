extends GutTest
## O chão dos lugares do plano do andar 1 (world/wilds_place.gd, world/wilds_pads.gd): miolo plano
## (ou em patamares), anel sem paredão, emenda exata entre pedaços, nada de planta, pedra ou água no
## miolo (a vila tem o próprio teste: test_wilds_village.gd), a mesma semente
## dando os mesmos pedaços, e o mundo fora dos lugares igual ao de antes.
## Os números saem de tools_src/place_relief.gd.

const SEED: int = Wilds.DEFAULT_SEED
const CORE_SIDE_BY_KIND: Dictionary[WildsPlace.Kind, float] = {
	WildsPlace.Kind.CITY_BIG: 700.0,
	WildsPlace.Kind.CITY_MEDIUM: 450.0,
	WildsPlace.Kind.VILLAGE: 130.0,
	WildsPlace.Kind.POST: 120.0,
	WildsPlace.Kind.POST_TAKEN: 120.0,
}
const COUNT_BY_KIND: Dictionary[WildsPlace.Kind, int] = {
	WildsPlace.Kind.CITY_BIG: 1,
	WildsPlace.Kind.CITY_MEDIUM: 1,
	WildsPlace.Kind.VILLAGE: 2,
	WildsPlace.Kind.POST: 2,
	WildsPlace.Kind.POST_TAKEN: 1,
	WildsPlace.Kind.CAMP: 5,
	WildsPlace.Kind.STRONGHOLD: 1,
	WildsPlace.Kind.DUNGEON: 8,
}
const GRID: int = 13
## Quanto o anel pode ser mais íngreme que o relevo natural no mesmo passo (medido: 0,41).
const RING_EXTRA_SLOPE: float = 0.5
## O mesmo num acampamento com morro, onde o pé dele desce até as costas da pedra.
const BANK_EXTRA_SLOPE: float = 0.9
## A rampa mais íngreme entre dois patamares (medido: 0,53, no acampamento do morro).
const RAMP_SLOPE: float = 0.6
const SLOPE_STEP: float = 2.0
const SLOPE_LINES: int = 7
## Alturas do mundo antes dos lugares, em pontos longe deles (sem vila): não podem mudar. O segundo
## desceu de 57 m quando a margem do rio deixou de acabar em paredão (GENERATOR_VERSION 7),
## e fica na beira de uma lagoa que ganhou enseadas (GENERATOR_VERSION 20). Os morros do campo
## cresceram na 23 (WildsSwell).
const OLD_HEIGHTS: Dictionary[Vector2, float] = {
	Vector2(300.0, 250.0): 23.295615,
	Vector2(-900.0, 700.0): 38.863255,
	Vector2(1200.0, -2600.0): 29.315867,
	Vector2(-2000.0, -1500.0): 18.032610,
	Vector2(2600.0, 3300.0): 0.212967,
	Vector2(0.0, -400.0): -6.532345,
	Vector2(2800.0, -3650.0): 85.450515,
}
## Plantas por pedaço antes dos lugares (sem vila).
const OLD_FLORA: Dictionary[Vector2i, int] = {
	# Eram 2436 antes de a estrada da Old Barrow passar por aqui (GENERATOR_VERSION 12). Um lugar da
	# beira da estrada (WaysidePlan) neste pedaço tira algumas. Contas refeitas na
	# GENERATOR_VERSION 24: árvores em bosquetes, menos árvores soltas no campo.
	# A 31 somou as pedras ao pé dos degraus e as árvores das lagoas (57, 49 e 7 a mais em três).
	Vector2i(4, 3): 1665,
	Vector2i(-14, 11): 1315,
	Vector2i(19, -41): 797,
	Vector2i(-3, 5): 573,
	Vector2i(2, -1): 2230,
	Vector2i(40, 50): 1991,
}

var _terrain: WildsTerrain
var _places: Array[WildsPlace] = []


func before_all() -> void:
	_terrain = WildsTerrain.new(SEED, 0, null)
	_places = _terrain.clearing.pads.places


func test_the_plan_gives_every_place_its_kind_and_size() -> void:
	var count_by_kind: Dictionary[WildsPlace.Kind, int] = {}
	var layout: FloorLayout = FloorLayout.of_floor(1)

	for place in _places:
		count_by_kind[place.kind] = count_by_kind.get(place.kind, 0) + 1

		if CORE_SIDE_BY_KIND.has(place.kind):
			assert_almost_eq(place.core_half * 2.0, CORE_SIDE_BY_KIND[place.kind], 0.01, place.name)

	assert_eq(count_by_kind, COUNT_BY_KIND)

	for camp: Dictionary in layout.bandit_camps:
		var place: WildsPlace = _place_at(FloorLayout.spot_of(camp))
		var share: float = WildsPlace.CORE_SHARE_OF_RADIUS[place.kind]

		assert_almost_eq(place.core_half, camp["radius"] * share, 0.01, "core from the JSON radius")
		assert_lt(place.core_half, camp["radius"] * 0.6, "bandit bands also roam outside the core")


func _flattened() -> Array[WildsPlace]:
	return _places.filter(func(one: WildsPlace) -> bool: return not one.shapes_own_ground())


func test_the_core_is_flat_at_the_height_of_its_level() -> void:
	for place in _flattened():
		var worst: float = 0.0

		for point in _grid_over(place.core()):
			var height: float = _flat_height(point.x, point.y)

			worst = maxf(worst, absf(height - place.floor_at(point.x, point.y)))

		assert_lt(worst, 0.001, "%s core follows its floor" % place.name)

		if place.levels.size() == 1:
			assert_almost_eq(
				_terrain.height_at(place.center.x, place.center.y), place.levels[0], 0.001
			)


func test_only_rough_cores_are_terraced_and_ramps_stay_walkable() -> void:
	for place in _flattened():
		var natural: Array = _grid_over(place.core()).map(
			func(point: Vector2) -> float: return _terrain._ground_without_lake(point.x, point.y)
		)
		var relief: float = natural.max() - natural.min()

		assert_between(place.levels.size(), 1, WildsPads.MAX_LEVELS, place.name)

		if relief < WildsPads.TERRACE_RELIEF * 0.8:
			assert_eq(place.levels.size(), 1, "%s is gentle: one level" % place.name)

		# A masmorra em dois patamares tem um paredão entre eles, que se desce por dentro dela.
		if place.step > 0.0:
			assert_almost_eq(place.levels[1] - place.levels[0], place.step, 0.001)
		else:
			assert_lt(_steepest(place, true), RAMP_SLOPE, "%s ramps" % place.name)


func test_the_ring_never_makes_a_cliff() -> void:
	for place in _places:
		var has_bank: bool = (
			place.kind == WildsPlace.Kind.CAMP
			and Array(place.hills).any(
				func(rise: float) -> bool: return rise >= WildsPlace.HILL_RISE
			)
		)

		assert_lt(
			_steepest(place, false),
			BANK_EXTRA_SLOPE if has_bank else RING_EXTRA_SLOPE,
			"%s ring beyond the natural slope" % place.name
		)


func test_the_ground_is_natural_again_past_the_ring() -> void:
	var pads: WildsPads = _terrain.clearing.pads

	for place in _flattened():
		var reach: float = place.core_half + place.ring + 0.5
		var point: Vector2 = place.center + Vector2(reach, place.core_half * 0.3)

		assert_eq(pads.blend_height(point.x, point.y, 123.25), 123.25, place.name)
		assert_eq(_terrain.height_at(point.x, point.y), _natural_height(point.x, point.y))
		assert_true(
			place.clear_half >= place.core_half + place.ring, "ring inside the cleared ground"
		)


func test_neighbor_chunks_meet_exactly_on_cores_and_rings() -> void:
	var samples: int = WildsChunk.SAMPLES_PER_SIDE

	for place in [_places[0], _places[2], _places[5], _places[10]]:
		var edge: Vector2 = place.center + Vector2(place.core_half + place.ring * 0.4, 0.0)
		var coords: Vector2i = Vector2i((edge / WildsChunk.SIZE).floor())
		var west: WildsChunk = WildsChunkBuilder.build(_terrain, coords)
		var east: WildsChunk = WildsChunkBuilder.build(_terrain, coords + Vector2i(1, 0))

		for row in samples:
			assert_eq(
				west.heights[row * samples + samples - 1], east.heights[row * samples], place.name
			)


func test_no_plant_rock_or_water_stands_in_a_core() -> void:
	for place in _places.filter(_has_no_layout):
		var probe: WildsPlaceProbe = WildsPlaceProbe.new(_terrain, place)
		var core: Rect2 = place.core()
		var inside: Array = probe.flora_spots().filter(core.intersection(place.bare()).has_point)
		var wet: Array = _grid_over(core).filter(
			func(point: Vector2) -> bool: return _terrain.is_water_at(point.x, point.y)
		)

		assert_eq(inside.size(), 0, "%s: flora in the core" % place.name)
		assert_eq(wet.size(), 0, "%s: water in the core" % place.name)


func test_core_ground_is_packed_earth_where_no_grass_grows() -> void:
	var clearing: WildsClearing = _terrain.clearing

	for place in _places.filter(_has_no_layout):
		var rects: Array[Rect2] = place.built_rects()
		var widest: Rect2 = rects.reduce(
			func(best: Rect2, one: Rect2) -> Rect2:
				return one if one.get_area() > best.get_area() else best
		)
		var center: Vector2 = widest.get_center()
		# Na masmorra o piso de pedra cobre o chão: terra pisada é a estrada dela, ou o caminho.
		var earth: Vector2 = center if place.trodden.is_empty() else place.trodden[0].get_center()

		if place.yard != null:
			earth = place.yard.gate + Vector2(6.0, 0.0)

		var color: Color = WildsChunkBuilder.ground_color(
			_terrain, earth.x, earth.y, _terrain.height_at(earth.x, earth.y)
		)
		var eastmost: Rect2 = rects.reduce(
			func(far: Rect2, one: Rect2) -> Rect2: return one if one.end.x > far.end.x else far
		)
		var outside: Vector2 = Vector2(
			eastmost.end.x + WildsPlace.EARTH_FADE + 2.0, eastmost.get_center().y
		)

		assert_gt(color.a, 0.3, "%s: above the grass and clutter limit" % place.name)
		assert_lt(color.a, WildsChunk.WET_SHORE, "not wet ground")
		assert_true(clearing.is_built(center.x, center.y), "near grass stays out")
		if not place.shapes_own_ground():
			var middle: Rect2 = Rect2(center - Vector2.ONE * 8.0, Vector2.ONE * 16.0)

			assert_true(clearing.is_area_built(middle), "%s: whole tiles skip" % place.name)

		assert_false(clearing.is_built(outside.x, outside.y), "grass grows right outside the core")


func test_the_same_seed_gives_the_same_place_chunks() -> void:
	var again: WildsTerrain = WildsTerrain.new(SEED, 0, null)

	for place in [_places[0], _places[4], _places[7], _places[12]]:
		var corner: Vector2 = place.center - Vector2.ONE * (place.core_half - 6.0)
		# Acampamento e forte são redondos: o canto do miolo pode ficar vazio, o meio nunca.
		var spot: Vector2 = place.center if place.layout is WildsOutlawLayout else corner
		var coords: Vector2i = Vector2i((spot / WildsChunk.SIZE).floor())
		var first: WildsChunk = WildsChunkBuilder.build(_terrain, coords)
		var second: WildsChunk = WildsChunkBuilder.build(again, coords)

		assert_false(first.places.is_empty(), "%s has pieces there" % place.name)
		assert_eq(first.places, second.places)
		assert_eq(first.heights, second.heights)


func test_another_seed_measures_its_own_heights_on_the_same_clearing() -> void:
	var shared: WildsClearing = WildsClearing.hub_default()
	var first: WildsTerrain = WildsTerrain.new(SEED, 0, shared)
	var second: WildsTerrain = WildsTerrain.new(SEED + 1, 0, shared)
	var alone: WildsTerrain = WildsTerrain.new(SEED + 1, 0, WildsClearing.hub_default())
	var spot: Vector2 = _places[5].center

	assert_true(shared.pads.places.is_empty(), "the floor's clearing is left as it came")
	assert_ne(first.clearing, shared)
	assert_eq(first.height_at(spot.x, spot.y), _terrain.height_at(spot.x, spot.y))
	assert_eq(second.height_at(spot.x, spot.y), alone.height_at(spot.x, spot.y))
	assert_ne(first.height_at(spot.x, spot.y), second.height_at(spot.x, spot.y))
	assert_eq(first.clearing.road_map, shared.road_map, "same roads, not measured again")
	assert_eq(first.height_at(0.0, 0.0), WildsClearing.HUB_GROUND_HEIGHT)


func test_a_floor_without_a_plan_keeps_no_clearing() -> void:
	assert_null(WildsTerrain.new(SEED, 1, null).clearing)
	assert_not_null(_terrain.clearing, "the plan's places clear ground even without a village")


func test_places_stand_off_the_border_the_lake_the_village_and_each_other() -> void:
	var lake: WildsGreatLake = _terrain.great_lake
	var village: Rect2 = WildsClearing.HUB_CITY_FOOTPRINT.merge(WildsClearing.HUB_RUINS_FIELD)

	for place in _places:
		var clear: Rect2 = place.clear()
		var corner: Vector2 = clear.end if place.center.x > 0.0 else clear.position
		var others: Array = _places.filter(
			func(other: WildsPlace) -> bool:
				return other != place and other.clear().intersects(clear)
		)

		assert_eq(WildsTerrain.edge_share(corner.x, corner.y), 0.0, "%s off the range" % place.name)
		assert_false(clear.grow(WildsClearing.HUB_BLEND_WIDTH).intersects(village), place.name)
		assert_eq(others.size(), 0, "%s overlaps another place" % place.name)

		# O templo fica na ilha do lago: o que vale ali é o chão estar acima da água.
		if place.boss_id == &"mini_island":
			assert_gt(
				_terrain.height_at(place.center.x, place.center.y),
				lake.water_level(place.center) + 1.0,
				place.name
			)
		else:
			assert_eq(lake.water_level(place.center), WildsRivers.NO_WATER, place.name)


func test_a_chunk_away_from_every_core_builds_no_piece() -> void:
	var place: WildsPlace = _places[0]
	var beside: Vector2 = place.center + Vector2(place.core_half + WildsChunk.SIZE * 1.5, 0.0)
	var far: WildsChunk = WildsChunkBuilder.build(_terrain, Vector2i(4, 3))
	var in_ring: WildsChunk = WildsChunkBuilder.build(
		_terrain, Vector2i((beside / WildsChunk.SIZE).floor())
	)

	assert_true(far.places.is_empty())
	assert_true(in_ring.places.is_empty(), "cleared ground outside the core has no piece")
	assert_null(WildsPlaceView.build(far), "and no node")


func test_the_world_away_from_places_is_the_one_from_before() -> void:
	for point: Vector2 in OLD_HEIGHTS:
		assert_almost_eq(_terrain.height_at(point.x, point.y), OLD_HEIGHTS[point], 0.00001)

	for coords: Vector2i in OLD_FLORA:
		var chunk: WildsChunk = WildsChunkBuilder.build(_terrain, coords)
		var count: int = 0

		for key: int in chunk.flora:
			@warning_ignore("integer_division")
			count += chunk.flora[key].size() / WildsChunk.TRANSFORM_FLOATS

		assert_eq(count, OLD_FLORA[coords], str(coords))


func test_rivers_only_lose_what_reached_a_place() -> void:
	var free: WildsRivers = WildsRivers.new(SEED, 0, _terrain._raw_smooth_height, null)
	var pads: WildsPads = _terrain.clearing.pads
	var kept: int = 0
	var lost: int = 0
	var grown: int = 0

	for index in 60 * 60:
		@warning_ignore("integer_division")
		var point: Vector2 = Vector2(index % 60, index / 60) * 160.0 - Vector2(4720.0, 4720.0)
		var was_wet: bool = free.water_level(point) != WildsRivers.NO_WATER
		var is_wet: bool = _terrain.rivers.water_level(point) != WildsRivers.NO_WATER

		kept += int(was_wet and is_wet)
		lost += int(was_wet and not is_wet)
		grown += int(is_wet and not was_wet and not HoldfastGround.is_near(point.x, point.y))

		if is_wet:
			assert_gt(pads.distance_to_clear(point.x, point.y), 0.0, "water on cleared ground")

	assert_eq(grown, 0, "no river appears because of the places")
	assert_gt(kept, lost * 4, "a river is dropped whole only when it reaches a place")


func test_flora_thins_out_only_at_the_edge_of_the_cleared_ground() -> void:
	var place: WildsPlace = _places[2]
	var clearing: WildsClearing = _terrain.clearing
	var edge: Vector2 = place.center + Vector2(place.clear_half, 0.0)

	assert_eq(clearing.flora_share(place.center.x, place.center.y, 0.0), 0.0)
	assert_eq(clearing.flora_share(edge.x - 1.0, edge.y, 0.0), 0.0)
	assert_between(clearing.flora_share(edge.x + WildsPads.FLORA_RING * 0.5, edge.y, 0.0), 0.2, 0.8)
	assert_eq(clearing.flora_share(edge.x + WildsPads.FLORA_RING + 1.0, edge.y, 0.0), 1.0)
	assert_true(_terrain.is_cleared(place.center.x, place.center.y))
	assert_false(
		_terrain.is_cleared(edge.x + 1.0, edge.y), "fauna and lairs come back right outside"
	)


func _has_no_layout(place: WildsPlace) -> bool:
	return place.layout == null


func _place_at(spot: Vector2) -> WildsPlace:
	for place in _places:
		if place.center.is_equal_approx(spot):
			return place

	return null


func _grid_over(rect: Rect2) -> Array[Vector2]:
	var points: Array[Vector2] = []

	for index in GRID * GRID:
		@warning_ignore("integer_division")
		var unit: Vector2 = Vector2(index % GRID, index / GRID) / (GRID - 1)

		points.append(rect.position + unit * rect.size)

	return points


## A maior inclinação no miolo (`in_core`), ou no anel além da inclinação natural do mesmo passo.
## A altura do chão sem o que a planta cava ou ergue (a vala e o morro do forte têm o teste deles).
func _flat_height(x: float, z: float) -> float:
	var height: float = _terrain.height_at(x, z)

	for place: WildsPlace in _terrain.clearing.pads.near(x, z):
		if place.layout != null and place.distance_to_core(x, z) < place.ring:
			height -= place.layout.relief(Vector2(x, z))

	return height


func _steepest(place: WildsPlace, in_core: bool) -> float:
	var reach: float = place.core_half + place.ring
	var steps: int = int(reach * 2.0 / SLOPE_STEP)
	var steepest: float = 0.0

	for index in steps * SLOPE_LINES * 2:
		@warning_ignore("integer_division")
		var line: int = index / steps
		var along: float = -reach + (index % steps) * SLOPE_STEP
		var across: float = reach * ((line % SLOPE_LINES) / float(SLOPE_LINES - 1) * 1.9 - 0.95)
		var is_east: bool = line < SLOPE_LINES
		var from: Vector2 = (
			place.center + (Vector2(along, across) if is_east else Vector2(across, along))
		)
		var to: Vector2 = from + (Vector2(SLOPE_STEP, 0.0) if is_east else Vector2(0.0, SLOPE_STEP))
		var is_core: bool = (
			place.distance_to_core(from.x, from.y) == 0.0
			and place.distance_to_core(to.x, to.y) == 0.0
		)
		var slope: float = absf(_rise(_flat_height if in_core else _terrain.height_at, from, to))

		var is_meant: bool = _is_behind_rock(place, from, to) or _is_carved(from) or _is_carved(to)

		if is_core == in_core and not is_meant:
			var natural: float = 0.0 if in_core else absf(_rise(_natural_height, from, to))

			steepest = maxf(steepest, slope - natural)

	return steepest


## A terra encostada nas costas de um paredão é íngreme, e ele a segura: ninguém anda ali.
func _is_behind_rock(place: WildsPlace, from: Vector2, to: Vector2) -> bool:
	if place.kind != WildsPlace.Kind.CAMP:
		return false

	return range(place.layout.houses.size()).any(
		func(index: int) -> bool:
			return (
				place.layout.house_parts[index] in WildsPlaceProbe.ROCKS
				and (
					minf(
						place.layout.houses[index].distance_to(from),
						place.layout.houses[index].distance_to(to)
					)
					< 1.5
				)
			)
	)


## A garganta dos Arcos Longos entra no anel da cidade grande: é paredão de propósito.
func _is_carved(point: Vector2) -> bool:
	var is_beside: bool = point.x > ArchesGround.RIVER[0].x

	return is_beside and ArchesGround.river_at(point.x, point.y).x < ArchesGround.RIM_REACH.y


## O chão sem os lugares: a conta de WildsTerrain.height_at antes de a clareira entrar.
func _natural_height(x: float, z: float) -> float:
	var point: Vector2 = Vector2(x, z)
	var dry_share: float = _terrain.rivers.detail_share(point)
	var base: float = _terrain._raw_smooth_height(x, z) + _terrain.detail_height(x, z) * dry_share
	var natural: float = _terrain._carve_lake(point, _terrain.rivers.carve(point, base))

	# As estradas do andar também são chão de antes do lugar: elas chegam até o portão dele.
	return lerpf(natural, _terrain.clearing.trails.graded(x, z, natural), dry_share)


func _rise(height: Callable, from: Vector2, to: Vector2) -> float:
	return (height.call(to.x, to.y) - height.call(from.x, from.y)) / SLOPE_STEP
