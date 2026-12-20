extends GutTest
## O povo das vilas: entra perto do jogador, fica de pé ou sentado onde a planta da vila tem banca e
## banco, e anda por caminhos que nenhuma casa, banca ou poste atravessa.

const FLOOR_HEIGHT: float = 9.0
## Metade do corpo mais uma folga, até casa e peça de colisão.
const CLEARANCE: float = 0.35
const STEP_METERS: float = 0.5

var _folk: VillageFolk
var _listener: Node3D


func before_each() -> void:
	_listener = add_child_autofree(Node3D.new())
	_folk = VillageFolk.new()
	_folk.listener = _listener
	_folk.places = PlaceCrew.places_of(
		WildsPlace.Kind.VILLAGE, WildsPlace.all_of(FloorLayout.of_floor(1))
	)
	_folk.ground = func(_x: float, _z: float) -> float: return FLOOR_HEIGHT
	add_child_autofree(_folk)


func test_every_village_has_its_folk_and_lets_them_go_afar() -> void:
	assert_gt(_folk.places.size(), 1)

	for village in _folk.places:
		await _visit(village)

		assert_between(_folk.members().size(), 12, 16, village.name)

	_listener.global_position = Vector3.ZERO
	_folk.look_around()
	await wait_physics_frames(2)

	assert_eq(_folk.members().size(), 0)


func test_the_walks_cross_no_house_nor_solid_piece() -> void:
	for village in _folk.places:
		var layout: WildsPlaceLayout = WildsVillagePlan.of(village)

		for walk in VillageFolk.WALKS.size():
			assert_eq(_blocked_on(layout, VillageFolk.beat_of(layout, walk)), [], village.name)


func test_the_still_ones_stand_clear_of_walls() -> void:
	var village: WildsPlace = _folk.places[0]
	var layout: WildsPlaceLayout = WildsVillagePlan.of(village)

	await _visit(village)

	for villager: BeatWalker in _folk.members():
		var here: Vector2 = Vector2(villager.position.x, villager.position.z)

		assert_gt(layout.house_distance(here), CLEARANCE, villager.name)


func test_every_stall_sells_its_own_trade() -> void:
	var screen: ShopScreen = add_child_autofree(ShopScreen.new())

	for village in _folk.places:
		var counters: Array[Node]
		var trades: Array

		await _visit(village)
		counters = _folk.find_children("ShopCounter", "ShopCounter", true, false)
		trades = counters.map(func(counter: ShopCounter) -> int: return counter.shop)

		assert_eq(counters.size(), 3, village.name)
		assert_has(trades, ShopCatalog.Shop.GENERAL)
		assert_eq(counters[0].screen, screen)


func test_neighbours_dress_in_different_colours() -> void:
	var dyes: Dictionary[Color, bool] = {}

	await _visit(_folk.places[0])

	for villager: BeatWalker in _folk.members():
		for part: MeshInstance3D in villager.model().find_children(
			"*Body", "MeshInstance3D", true, false
		):
			dyes[(part.get_active_material(0) as StandardMaterial3D).albedo_color] = true

	assert_gt(dyes.size(), 3)


func test_a_walker_goes_back_and_forth_and_yields_to_the_player() -> void:
	var village: WildsPlace = _folk.places[0]
	var walker: BeatWalker
	var start: Vector3
	var halted: Vector3
	var ahead: Vector3

	await _visit(village)
	walker = _folk.members().filter(_is_on_a_walk)[0]
	start = walker.global_position
	ahead = Vector3(walker.beat[1].x, FLOOR_HEIGHT, walker.beat[1].y)
	# He rests at the first corner, where he stands, before setting off.
	walker._rest_left = 0.0
	await wait_seconds(1.0)

	assert_gt(walker.global_position.distance_to(start), 0.6, "he walked")
	assert_almost_eq(walker.global_position.y, FLOOR_HEIGHT, 0.01)

	_listener.global_position = walker.global_position + walker.velocity.normalized()
	await wait_physics_frames(3)
	halted = walker.global_position
	await wait_seconds(0.5)

	assert_eq(walker.global_position, halted, "he waits for the player to clear the way")
	assert_lt(walker.global_position.distance_to(ahead), start.distance_to(ahead))


func _visit(village: WildsPlace) -> void:
	_listener.global_position = Vector3(village.center.x, 0.0, village.center.y)
	_folk.look_around()
	await wait_process_frames(20)


func _is_on_a_walk(villager: BeatWalker) -> bool:
	return not villager.beat.is_empty()


## Os pontos do caminho (a partir do centro da vila) dentro de uma casa ou encostados numa peça.
func _blocked_on(layout: WildsPlaceLayout, beat: PackedVector2Array) -> Array[Vector2]:
	var curve: Curve2D = Curve2D.new()
	var lots: Array = layout.houses + layout.pieces.filter(_is_solid).map(_lot_of)
	var blocked: Array[Vector2] = []

	for point in beat:
		curve.add_point(point)

	for spot in curve.tessellate_even_length(8, STEP_METERS):
		if lots.any(_is_touching.bind(spot)):
			blocked.append((spot - layout.place.center).round())

	return blocked


func _is_touching(lot: WildsPlaceLot, spot: Vector2) -> bool:
	return lot.distance_to(spot) < CLEARANCE


func _is_solid(piece: Array) -> bool:
	return piece[0] in [WildsPlaceParts.Part.COLLIDER, WildsPlaceParts.Part.LAMP_POST]


func _lot_of(piece: Array) -> WildsPlaceLot:
	var size: Vector3 = piece[3] if piece[0] == WildsPlaceParts.Part.COLLIDER else Vector3.ONE * 0.3

	return WildsPlaceLot.new(
		piece[1], Vector2(sin(piece[2]), cos(piece[2])), Vector2(size.x, size.z) * 0.5
	)
