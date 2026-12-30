extends GutTest
## Becos, quintais e fachadas das ruas de trás de Glasshaven (world/wilds_haven_alleys.gd e
## wilds_haven_yards.gd): do calçamento chega-se ao meio de cada quintal sem esbarrar em nada,
## nenhuma peça cai dentro de casa ou de outra, a rua fica livre e vizinhos têm ofícios diferentes.

const HERO: float = 0.42
const STEP: float = 0.5
const ROUND_MIDDLE: float = 2.0
## O que sai da fachada pode avançar isto sobre o calçamento.
const MOST_OUT: float = 0.4
## Folga para o que se encosta de propósito (cerca com cerca, tina com parede).
const TOUCH: float = 0.12

var _place: WildsPlace
var _plan: WildsHavenPlan
## O chão de cada peça sólida dos becos e quintais e o nome dela.
var _solids: Array[WildsPlaceLot] = []
var _names: Array[String] = []


func before_all() -> void:
	_place = GlasshavenSite.place_among(
		WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null).clearing.pads.places
	)
	_plan = WildsHavenPlan.of(_place)

	for piece in _pieces():
		if WildsAlleyParts.BOXES.has(piece[0]):
			var box: Array = WildsAlleyParts.BOXES[piece[0]]
			var facing: Vector2 = WildsPlaceSink.facing(piece[2])

			_solids.append(
				WildsPlaceLot.new(
					piece[1] + facing * box[1], facing, Vector2(box[0].x, box[0].z) * 0.5
				)
			)
			_names.append(WildsPlaceParts.name_of(piece[0]))


func test_every_yard_is_reached_from_the_street_with_nothing_in_the_way() -> void:
	var blocked: Array[String] = []
	var alleys: int = 0
	var closed: int = 0

	assert_gt(_plan.yards.size(), 60)

	for yard in _plan.yards:
		closed += int(yard.alleys.is_empty())

		for alley in yard.alleys:
			var mouth: Vector2 = alley.mouth()
			var turn: Vector2 = mouth - alley.out * (mouth - yard.middle).dot(alley.out)

			alleys += 1
			_walk(alley.gate + alley.out * 2.0, turn, yard.middle, blocked)
			_walk(turn, yard.middle, yard.middle, blocked)

	assert_gt(alleys, 100)
	assert_lt(closed, 6, "yards with no way in")
	assert_eq(blocked.size(), 0, "\n".join(blocked.slice(0, 12)))


## Até ROUND_MIDDLE do meio, onde se dá a volta no poço ou na árvore.
func _walk(from: Vector2, to: Vector2, middle: Vector2, blocked: Array[String]) -> void:
	for index in ceili(from.distance_to(to) / STEP):
		var spot: Vector2 = from.move_toward(to, index * STEP)

		if spot.distance_to(middle) < ROUND_MIDDLE:
			return

		if _plan.house_distance(spot) < HERO:
			blocked.append("house %s" % spot)

		for solid in _solids.size():
			if _solids[solid].distance_to(spot) < HERO:
				blocked.append("%s %s" % [_names[solid], spot])


func test_no_piece_stands_inside_a_house_or_another_piece() -> void:
	var clashes: Array[String] = []

	for index in _solids.size():
		var solid: WildsPlaceLot = _solids[index].grown(-TOUCH)
		var house: WildsPlaceLot = _plan.house_near(solid.center)

		if house != null and house.overlaps(solid):
			clashes.append("%s in a house %s" % [_names[index], solid.center])

		for other in range(index + 1, _solids.size()):
			if _solids[other].center.distance_squared_to(solid.center) > 25.0:
				continue

			if _solids[other].grown(-TOUCH).overlaps(solid):
				clashes.append("%s in %s %s" % [_names[index], _names[other], solid.center])

	assert_gt(_solids.size(), 1500)
	assert_eq(clashes.size(), 0, "%d\n" % clashes.size() + "\n".join(clashes.slice(0, 14)))


func test_the_back_streets_stay_open_and_are_not_empty() -> void:
	var on_street: Array[String] = []
	var bare: Array[String] = []

	for index in _solids.size():
		# O carrinho fica à beira da rua de propósito; a árvore da feira, no meio do largo dela.
		if _names[index] in ["YARD_HANDCART", "YARD_TREE"]:
			continue

		for point in _solids[index].outline():
			if _on_paving(point, MOST_OUT):
				on_street.append("%s %s" % [_names[index], point])

	for street in _plan.back_streets:
		var life: int = 0

		for piece in _pieces():
			life += int(
				(
					(WildsAlleyParts.has(piece[0]) or WildsHavenParts.SHOPS.has(piece[0]))
					and street.rect().grow(3.0).has_point(piece[1])
				)
			)

		if life < street.from.distance_to(street.to) / 14.0:
			bare.append("%s to %s: %d" % [street.from, street.to, life])

	assert_eq(on_street.size(), 0, "\n".join(on_street.slice(0, 8)))
	assert_eq(bare.size(), 0, "\n".join(bare))
	assert_gt(_plan.corner_counters.size(), 60, "small shops")
	assert_gt(_plan.stalls.size(), 20, "stalls")


func _on_paving(point: Vector2, margin: float) -> bool:
	var ground: Vector3 = _plan.street_map.spot_at(point.x, point.y)

	return ground.z == WildsPlaceStreets.PAVED_ALONG and ground.x < -margin


func test_neighbors_have_different_trades_and_every_trade_is_there() -> void:
	var trades: Dictionary[WildsHavenYards.Trade, int] = {}
	var by_block: Dictionary[Vector2i, WildsHavenYards.Trade] = {}
	var twins: int = 0

	for yard in _plan.yards:
		trades[yard.trade] = trades.get(yard.trade, 0) + 1
		by_block[yard.block] = yard.trade

	for block in by_block:
		for x in range(-1, 2):
			for y in range(-1, 2):
				var other: Vector2i = block + Vector2i(x, y)

				twins += int(other != block and by_block.get(other, -1) == by_block[block])

	assert_eq(trades.size(), WildsHavenYards.Trade.size())
	assert_eq(twins, 0)


func test_the_washing_hangs_from_wall_to_wall_over_the_head() -> void:
	var loose: int = 0
	var lines: int = 0

	for piece in _pieces():
		if not (
			piece[0] in [WildsAlleyParts.Part.STREET_LINE, WildsAlleyParts.Part.STREET_LINE_SMALL]
		):
			continue

		var along: Vector2 = WildsPlaceSink.facing(piece[2]).orthogonal() * 5.8

		lines += 1
		loose += int(_plan.house_distance(piece[1] + along) > WildsHavenAlleys.LINE_GAP)
		loose += int(_plan.house_distance(piece[1] - along) > WildsHavenAlleys.LINE_GAP)

	assert_gt(lines, 30)
	assert_eq(loose, 0, "ropes tied to nothing")


func test_every_piece_has_its_model_and_one_surface() -> void:
	for part: int in WildsAlleyParts.Part.values():
		var meshes: Array = WildsPlaceModels.meshes_of(part)

		assert_eq(meshes.size(), 1, WildsPlaceParts.name_of(part))
		assert_eq((meshes[0][0] as Mesh).get_surface_count(), 1, WildsPlaceParts.name_of(part))


func _pieces() -> Array[Array]:
	var found: Array[Array] = []

	for pieces: Array in _plan._pieces.values():
		found.append_array(pieces)

	return found
