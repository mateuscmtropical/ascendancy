extends GutTest
## A planta do forte dos bandidos (world/wilds_fort_layout.gd): todos os prédios, o muro fechado
## menos o portão, a vala cavada e o morro erguido no chão de verdade, o pátio cheio de miudeza, e
## de dentro do pátio se sai pelo portão andando. Também os pontos livres onde um bando nasce.

## Corpo de um bandido (m) e o passo da grade em que se procura caminho.
const BODY: float = 0.5
const STEP: float = 1.5
## Até onde (m do muro, para fora) a busca de caminho vai.
const OUTSIDE: float = 22.0
const NEIGHBORS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

var _terrain: WildsTerrain
var _fort: WildsPlace
var _layout: WildsFortLayout


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null)
	var forts: Array = _terrain.clearing.pads.places.filter(
		func(place: WildsPlace) -> bool: return place.kind == WildsPlace.Kind.STRONGHOLD
	)

	_fort = forts[0]
	_layout = _fort.layout


func test_the_fort_has_every_building_of_a_bandit_town() -> void:
	var once: Array[int] = [
		WildsOutlawParts.Part.FORT_GATEHOUSE,
		WildsOutlawParts.Part.FORT_BRIDGE,
		WildsOutlawParts.Part.FORT_HALL,
		WildsOutlawParts.Part.FORT_FORGE,
		WildsOutlawParts.Part.FORT_CORRAL,
	]

	assert_eq(once.filter(func(part: int) -> bool: return _count([part]) != 1), [], "one of each")
	assert_eq(_count([WildsOutlawParts.Part.FORT_TOWER]), WildsFortLayout.CORNERS, "one a corner")
	assert_gt(_count([WildsOutlawParts.Part.FORT_SHED]), 3, "storehouses by the wall")
	assert_gt(
		_count([WildsOutlawParts.Part.TENT_RIDGE, WildsOutlawParts.Part.TENT_ROUND]), 7, "the band"
	)
	assert_gt(
		_count(
			[
				WildsOutlawParts.Part.WOODPILE,
				WildsOutlawParts.Part.STOOLS,
				WildsOutlawParts.Part.CLOTH_HEAP,
				WildsOutlawParts.Part.BONES,
			]
		),
		25,
		"a lived-in yard"
	)


func test_the_wall_is_closed_but_for_the_gate() -> void:
	var gaps: Array = _wall_line().filter(
		func(point: Vector2) -> bool:
			return _layout.house_distance(point) > 0.5 and _layout.street_distance(point) > 0.5
	)

	assert_eq(gaps, [], "every metre of the ring is wall or tower")
	assert_lt(_layout.street_distance(_gate()), 0.0, "the road goes through the gate")


## The fort of this floor stands on the plain; the other is the same place with a hill at its back.
func test_the_fort_has_rock_only_where_a_hill_leans_on_it() -> void:
	var measured: PackedFloat32Array = _fort.hills.duplicate()
	var layout: WildsFortLayout

	assert_eq(_count(WildsPlaceProbe.ROCKS), 0, "no rock on the plain")

	for index in WildsPlace.HILL_WAYS:
		var way: Vector2 = Vector2.from_angle(TAU * index / WildsPlace.HILL_WAYS)

		_fort.hills[index] = 20.0 if way.dot(-_gate_way()) > 0.7 else 0.0

	layout = WildsFortLayout.of(_fort)
	_fort.hills = measured

	var rocks: Array = layout.pieces.filter(
		func(piece: Array) -> bool: return piece[0] in WildsPlaceProbe.ROCKS
	)

	assert_gt(rocks.size(), 3, "the hill shows behind the hall")
	assert_eq(
		rocks.filter(
			func(piece: Array) -> bool: return (piece[1] - _fort.center).dot(-_gate_way()) < 0.0
		),
		[],
		"and only on its side"
	)


func test_the_ditch_is_dug_and_the_hall_stands_on_its_mound() -> void:
	var gate: Vector2 = WildsPlacePlan.side_toward(_fort, Vector2.ZERO)
	var ditch: Vector2 = _gate() + gate * WildsFortLayout.DITCH_OUT
	var mound: Vector2 = _spot_of(WildsOutlawParts.Part.FORT_HALL)
	var floor_height: float = _fort.floor_at(_fort.center.x, _fort.center.y)

	assert_lt(_terrain.height_at(ditch.x, ditch.y), _fort.floor_at(ditch.x, ditch.y) - 1.8)
	assert_gt(
		_terrain.height_at(mound.x, mound.y),
		_fort.floor_at(mound.x, mound.y) + WildsFortLayout.MOUND_HEIGHT - 0.2
	)
	assert_almost_eq(_terrain.height_at(_fort.center.x, _fort.center.y), floor_height, 0.2)
	assert_lt(_steepest_across(_gate() + gate * 2.0, gate, 20), 0.85, "one walks out of the ditch")
	assert_lt(_steepest_across(mound, -gate, 30), 0.85, "and up the mound")


func test_the_walk_up_to_the_hall_is_trodden_earth() -> void:
	var hall: Vector2 = _spot_of(WildsOutlawParts.Part.FORT_HALL)
	var grassy: Array[Vector2] = []

	for meters in range(8, roundi(_fort.center.distance_to(hall))):
		for aside: float in [-5.0, 0.0, 5.0]:
			var spot: Vector2 = hall + _gate_way() * meters + _gate_way().orthogonal() * aside

			if _layout.earth_share(spot) < WildsOutlawLayout.BARE_SHARE:
				grassy.append(spot)

	assert_eq(grassy, [], "no lawn cut across the slope")


## A maior subida, metro a metro, em `count` metros de `from` na direção `way`.
func _steepest_across(from: Vector2, way: Vector2, count: int) -> float:
	var rises: Array = range(count).map(
		func(step: int) -> float:
			var low: Vector2 = from + way * step
			var high: Vector2 = low + way

			return absf(_terrain.height_at(high.x, high.y) - _terrain.height_at(low.x, low.y))
	)

	return rises.max()


func test_from_the_yard_one_walks_out_of_the_gate() -> void:
	var reached: Dictionary[Vector2i, bool] = _walk_from_road()
	var yard: Array = _cells().filter(
		func(cell: Vector2i) -> bool:
			return _is_free(cell) and _layout.wall_distance(_spot(cell)) < -6.0
	)
	var stuck: Array = yard.filter(func(cell: Vector2i) -> bool: return not reached.has(cell))
	var hall: Vector2 = _spot_of(WildsOutlawParts.Part.FORT_HALL)

	assert_true(reached.has(_cell(_fort.center)), "the plaza")
	assert_true(reached.has(_cell(hall + _gate_way() * 9.0)), "the steps of the hall")
	assert_lt(stuck.size() * STEP * STEP, 40.0, "pockets with no way out (m²)")


func test_a_band_is_never_born_inside_a_tent_or_a_rock() -> void:
	var inside: Array = _layout.floors().map(
		func(lot: WildsPlaceLot) -> Vector2: return _layout.free_spot(lot.center, 4.0)
	)

	assert_eq(
		inside.filter(func(spot: Vector2) -> bool: return _layout.house_distance(spot) < 4.0), []
	)
	assert_eq(
		_terrain.clearing.pads.free_spot(_fort.center, 4.0), _layout.free_spot(_fort.center, 4.0)
	)
	assert_eq(_terrain.clearing.pads.free_spot(Vector2.ZERO, 4.0), Vector2.ZERO, "only theirs")


func _spot_of(part: int) -> Vector2:
	var found: Array = _layout.pieces.filter(func(piece: Array) -> bool: return piece[0] == part)

	return found[0][1]


func _count(parts: Array) -> int:
	return _layout.pieces.filter(func(piece: Array) -> bool: return piece[0] in parts).size()


func _gate_way() -> Vector2:
	return WildsPlacePlan.side_toward(_fort, Vector2.ZERO)


## O meio do lado do portão: no meio dos dois cantos mais perto da estrada.
func _gate() -> Vector2:
	var line: Array = _wall_line()

	return line.reduce(
		func(best: Vector2, point: Vector2) -> Vector2:
			return point if _layout.street_distance(point) < _layout.street_distance(best) else best,
		line[0]
	)


## Pontos de metro em metro sobre o muro.
func _wall_line() -> Array:
	var corners: PackedVector2Array = _layout.corners()
	var line: Array = []

	for index in corners.size():
		var from: Vector2 = corners[index - 1]
		var to: Vector2 = corners[index]

		line.append_array(
			range(ceili(from.distance_to(to))).map(
				func(meters: int) -> Vector2: return from.move_toward(to, meters)
			)
		)

	return line


func _cells() -> Array:
	var reach: float = _fort.core_half * WildsFortLayout.WALL_SHARE * 1.1 + OUTSIDE
	var side: int = roundi(reach * 2.0 / STEP)

	return range(side * side).map(
		func(index: int) -> Vector2i:
			@warning_ignore("integer_division")
			return Vector2i(index % side, index / side) - Vector2i.ONE * (side / 2)
	)


func _spot(cell: Vector2i) -> Vector2:
	return _fort.center + Vector2(cell) * STEP


func _cell(spot: Vector2) -> Vector2i:
	return Vector2i(((spot - _fort.center) / STEP).round())


func _is_free(cell: Vector2i) -> bool:
	var spot: Vector2 = _spot(cell)

	if _layout.wall_distance(spot) > OUTSIDE:
		return false

	return _layout.house_distance(spot) > BODY


## Toda célula aonde se chega andando a partir da estrada, fora da vala.
func _walk_from_road() -> Dictionary[Vector2i, bool]:
	var start: Vector2i = _cell(_gate() + _gate_way() * (OUTSIDE - 2.0))
	var reached: Dictionary[Vector2i, bool] = {start: true}
	var waiting: Array[Vector2i] = [start]

	while not waiting.is_empty():
		var cell: Vector2i = waiting.pop_back()
		var ahead: Array = (
			NEIGHBORS
			. map(func(way: Vector2i) -> Vector2i: return cell + way)
			. filter(func(next: Vector2i) -> bool: return not reached.has(next) and _is_free(next))
		)

		ahead.map(func(next: Vector2i) -> void: reached[next] = true)
		waiting.append_array(ahead)

	return reached
