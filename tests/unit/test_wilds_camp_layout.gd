extends GutTest
## A planta dos acampamentos de bandidos (world/wilds_camp_layout.gd): cinco diferentes, cada um com
## a fogueira, o rancho, a vigia, a carroça tombada e a carga; nada em cima de nada; o portal
## aberto; de qualquer ponto onde um bando pode nascer se chega à fogueira andando; o terreiro tem
## miudeza; o bando nunca nasce dentro de pedra ou barraca; a roda é fechada fora o portal, e só há
## pedra onde um morro encosta no acampamento.

## Corpo de um bandido (m) e o passo da grade em que se procura caminho.
const BODY: float = 0.5
const STEP: float = 1.0
## Chão que sobe menos do que isto (m) atrás de uma pedra é planície.
const HILL_RISE: float = 8.0
## Quantos metros atrás do meio de um paredão se mede o pé do morro (rente às costas dele), e o
## mínimo que ele sobe ali.
const BEHIND: float = 5.0
const BANK: float = 4.0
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
		WildsOutlawParts.Part.LODGE,
		WildsOutlawParts.Part.WATCH_TOWER,
		WildsOutlawParts.Part.WAGON_WRECK,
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


func test_the_ring_is_closed_but_for_the_gate() -> void:
	for camp in _camps:
		var gate: Vector2 = WildsPlacePlan.side_toward(camp, Vector2.ZERO)
		var out: float = _pieces(camp, WildsOutlawParts.Part.GATE)[0][1].distance_to(camp.center)
		var doorway: Dictionary[Vector2i, bool] = {}
		var reached: Dictionary[Vector2i, bool]

		for index in 11 * 5:
			@warning_ignore("integer_division")
			var spot: Vector2 = (
				gate * (out + index / 11 - 2.0) + gate.orthogonal() * (index % 11 - 5.0)
			)

			doorway[Vector2i(spot.round())] = true

		reached = _walk_from_road(camp, doorway)
		assert_false(reached.has(_gate_cell(camp)), "%s: no way in but the gate" % camp.name)


func test_rock_stands_only_where_a_hill_leans_on_the_camp() -> void:
	for camp in _camps:
		for part in WildsPlaceProbe.ROCKS:
			for rock: Array in _pieces(camp, part):
				assert_gt(
					WildsPlaceProbe.rise_behind(_terrain, camp, rock[1]), HILL_RISE, camp.name
				)


## The rock holds back the foot of the hill: it is not a wall standing loose on a meadow.
func test_the_foot_of_the_hill_comes_down_to_the_rock() -> void:
	for camp in _camps:
		var levels: Array[float] = []

		for rock: Array in _ring_rocks(camp):
			var out: Vector2 = (rock[1] - camp.center).normalized()

			levels.append(_rise_at(camp, rock[1] + out * BEHIND))
			assert_almost_eq(_rise_at(camp, rock[1]), 0.0, 0.5, "%s: its front is flat" % camp.name)

		if not levels.is_empty():
			levels.sort()
			@warning_ignore("integer_division")
			assert_gt(levels[levels.size() / 2], BANK, "%s: earth behind the rock" % camp.name)


func test_the_road_stays_low_and_groves_stand_outside() -> void:
	for camp in _camps:
		var trees: Array = camp.layout.plants.filter(
			func(plant: Array) -> bool: return plant[0] in WildsOutlawLayout.GROVE
		)

		assert_gt(trees.size(), 12, "%s: groves around it" % camp.name)

		for meters in range(20, 60, 2):
			var spot: Vector2 = camp.center + _gate_way(camp) * meters

			assert_almost_eq(camp.layout.relief(spot), 0.0, 0.05, camp.name)


func test_a_camp_on_the_plain_is_fenced_all_around_and_one_by_a_hill_leans_on_its_rock() -> void:
	var kinds: Dictionary[bool, bool] = {}

	for camp in _camps:
		var is_hilly: bool = range(WildsPlace.HILL_WAYS).any(
			func(index: int) -> bool:
				return camp.is_hill_toward(Vector2.from_angle(TAU * index / WildsPlace.HILL_WAYS))
		)

		kinds[is_hilly] = true
		assert_eq(_count(camp, WildsPlaceProbe.ROCKS) > 0, is_hilly, camp.name)

	assert_eq(kinds.size(), 2, "the floor has camps of both kinds")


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


func _gate_way(camp: WildsPlace) -> Vector2:
	return WildsPlacePlan.side_toward(camp, Vector2.ZERO)


## Os paredões da roda, sem a pedra solta da encosta.
func _ring_rocks(camp: WildsPlace) -> Array:
	var rocks: Array = []

	for part in WildsPlaceProbe.ROCKS:
		for rock: Array in _pieces(camp, part):
			if rock[1].distance_to(camp.center) < camp.core_half * 1.08:
				rocks.append(rock)

	return rocks


## Quanto o chão desenhado fica acima do chão do acampamento.
func _rise_at(camp: WildsPlace, spot: Vector2) -> float:
	return _terrain.height_at(spot.x, spot.y) - camp.floor_at(spot.x, spot.y)


func _gate_cell(camp: WildsPlace) -> Vector2i:
	var gate: Vector2 = WildsPlacePlan.side_toward(camp, Vector2.ZERO)

	return Vector2i((gate * camp.core_half * 0.5).round())


## Toda célula aonde se chega andando a partir da estrada, 60 m fora do portal, sem pisar em `shut`.
func _walk_from_road(
	camp: WildsPlace, shut: Dictionary[Vector2i, bool] = {}
) -> Dictionary[Vector2i, bool]:
	var gate: Vector2 = WildsPlacePlan.side_toward(camp, Vector2.ZERO)
	var start: Vector2i = Vector2i((gate * 60.0).round())
	var reached: Dictionary[Vector2i, bool] = shut.duplicate()
	var waiting: Array[Vector2i] = [start]

	reached[start] = true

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
