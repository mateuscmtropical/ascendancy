extends GutTest
## A planta dos acampamentos de bandidos (world/wilds_camp_layout.gd): cinco diferentes, cada um com
## a fogueira, o rancho, a vigia, a carroça tombada e a carga; nada em cima de nada; o portal
## aberto; de qualquer ponto onde um bando pode nascer se chega à fogueira andando; o terreiro tem
## miudeza; e o bando nunca nasce dentro de pedra ou barraca.

## Corpo de um bandido (m) e o passo da grade em que se procura caminho.
const BODY: float = 0.5
const STEP: float = 1.0
## Até onde os bandos do acampamento nascem (CreatureWildSites: 60% do raio de 110 m).
const BAND_REACH: float = 66.0
const NEIGHBORS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

var _terrain: WildsTerrain
var _camps: Array[WildsPlace] = []


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null)
	_camps = _terrain.clearing.pads.places.filter(
		func(place: WildsPlace) -> bool: return place.kind == WildsPlace.Kind.CAMP
	)


func test_every_camp_has_its_whole_story() -> void:
	var wanted: Array[int] = [
		WildsOutlawParts.Part.FIRE,
		WildsOutlawParts.Part.GATE,
		WildsOutlawParts.Part.RANCHO,
		WildsOutlawParts.Part.WATCH_TOWER,
		WildsOutlawParts.Part.WAGON_WRECK,
		WildsOutlawParts.Part.ROCK_GOBLET,
	]

	assert_eq(_camps.size(), 5)

	for camp in _camps:
		assert_eq(
			wanted.filter(func(part: int) -> bool: return _count(camp, [part]) != 1),
			[],
			"%s: one of each" % camp.name
		)

		assert_gt(
			_count(camp, [WildsOutlawParts.Part.TENT_RIDGE, WildsOutlawParts.Part.TENT_ROUND]),
			2,
			"%s sleeps a band" % camp.name
		)
		assert_gt(_count(camp, [WildsOutlawParts.Part.LOOT_PILE]), 0)
		assert_gt(_count(camp, [WildsOutlawParts.Part.PALISADE]), 12)


func test_no_two_camps_are_alike() -> void:
	var plans: Array = _camps.map(
		func(camp: WildsPlace) -> Array:
			return camp.layout.houses.map(
				func(lot: WildsPlaceLot) -> Vector2: return (lot.center - camp.center).snappedf(1.0)
			)
	)

	for index in plans.size():
		assert_eq(plans.find(plans[index]), index, "camp %d is its own" % index)


func test_the_same_camp_is_drawn_the_same_every_time() -> void:
	var again: WildsCampLayout = WildsCampLayout.of(_camps[0])

	assert_eq(again.pieces, _camps[0].layout.pieces)


func test_things_in_the_yard_do_not_overlap() -> void:
	for camp in _camps:
		var layout: WildsCampLayout = camp.layout
		var clashes: Array = layout.floors().filter(
			func(lot: WildsPlaceLot) -> bool:
				return layout.houses.any(
					func(other: WildsPlaceLot) -> bool:
						return other.center != lot.center and other.overlaps(lot)
				)
		)

		assert_eq(clashes.size(), 0, camp.name)


func test_whoever_is_born_at_the_camp_walks_to_the_fire() -> void:
	for camp in _camps:
		var reached: Dictionary[Vector2i, bool] = _walk_from_road(camp)
		var stuck: Array = _cells().filter(
			func(cell: Vector2i) -> bool: return _is_free(camp, cell) and not reached.has(cell)
		)

		assert_true(reached.has(_gate_cell(camp)), "%s: the gate is open" % camp.name)
		assert_lt(stuck.size(), 12, "%s: pockets with no way out (m²)" % camp.name)


func test_the_ground_is_worn_at_the_fire_and_grassy_by_the_palisade() -> void:
	for camp in _camps:
		var edge: Vector2 = camp.center + Vector2.ONE * (camp.core_half - 1.0)

		assert_eq(_terrain.clearing.pads.earth_share(camp.center.x, camp.center.y), 1.0)
		assert_true(_terrain.clearing.pads.is_built(camp.center.x, camp.center.y))
		assert_false(_terrain.clearing.pads.is_built(edge.x, edge.y), "grass at the corner")


func test_the_yard_is_lived_in() -> void:
	var clutter: Array[int] = [
		WildsOutlawParts.Part.WOODPILE,
		WildsOutlawParts.Part.STOOLS,
		WildsOutlawParts.Part.CLOTH_HEAP,
		WildsOutlawParts.Part.BONES,
		WildsPlaceParts.Part.BUCKET,
	]

	for camp in _camps:
		assert_gt(_count(camp, clutter), 10, "%s: firewood, stools, bones, cloth" % camp.name)


func test_the_fallen_wagon_shows_its_canvas_to_whoever_comes_up_the_road() -> void:
	for camp in _camps:
		var gate: Vector2 = WildsPlacePlan.side_toward(camp, Vector2.ZERO)
		var wreck: Array = _pieces(camp, WildsOutlawParts.Part.WAGON_WRECK)[0]
		# O lado +X do modelo (lona e carga) no mundo, para o giro em Y da peça.
		var canvas: Vector2 = Vector2(cos(wreck[2]), -sin(wreck[2]))

		assert_gt(canvas.dot(gate), 0.8, camp.name)


func test_a_band_is_never_born_inside_a_tent_or_a_rock() -> void:
	for camp in _camps:
		var layout: WildsCampLayout = camp.layout
		var moved: Array = layout.houses.map(
			func(lot: WildsPlaceLot) -> Vector2: return layout.free_spot(lot.center, 4.0)
		)

		assert_eq(
			moved.filter(func(spot: Vector2) -> bool: return layout.house_distance(spot) < 4.0),
			[],
			camp.name
		)


func _pieces(camp: WildsPlace, part: int) -> Array:
	return camp.layout.pieces.filter(func(piece: Array) -> bool: return piece[0] == part)


func _count(camp: WildsPlace, parts: Array) -> int:
	return camp.layout.pieces.filter(func(piece: Array) -> bool: return piece[0] in parts).size()


func _cells() -> Array:
	var side: int = roundi(BAND_REACH * 2.0 / STEP)

	return range(side * side).map(
		func(index: int) -> Vector2i:
			@warning_ignore("integer_division")
			return Vector2i(index % side, index / side) - Vector2i.ONE * (side / 2)
	)


func _is_free(camp: WildsPlace, cell: Vector2i) -> bool:
	var spot: Vector2 = camp.center + Vector2(cell) * STEP

	if Vector2(cell).length() * STEP > BAND_REACH:
		return false

	return camp.layout.houses.all(
		func(lot: WildsPlaceLot) -> bool: return lot.distance_to(spot) > BODY
	)


func _gate_cell(camp: WildsPlace) -> Vector2i:
	var gate: Vector2 = WildsPlacePlan.side_toward(camp, Vector2.ZERO)

	return Vector2i((gate * camp.core_half * 0.5).round())


## Toda célula aonde se chega andando a partir da estrada, 60 m fora do portal.
func _walk_from_road(camp: WildsPlace) -> Dictionary[Vector2i, bool]:
	var gate: Vector2 = WildsPlacePlan.side_toward(camp, Vector2.ZERO)
	var start: Vector2i = Vector2i((gate * 60.0).round())
	var reached: Dictionary[Vector2i, bool] = {start: true}
	var waiting: Array[Vector2i] = [start]

	while not waiting.is_empty():
		var cell: Vector2i = waiting.pop_back()
		var ahead: Array = (
			NEIGHBORS
			. map(func(way: Vector2i) -> Vector2i: return cell + way)
			. filter(
				func(next: Vector2i) -> bool: return not reached.has(next) and _is_free(camp, next)
			)
		)

		ahead.map(func(next: Vector2i) -> void: reached[next] = true)
		waiting.append_array(ahead)

	return reached
