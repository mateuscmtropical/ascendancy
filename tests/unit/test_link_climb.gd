extends GutTest
## O elo caído do Grande Lago por cima: um corpo sobe a escada inteira andando, o cesto do cabo leva
## do alto ao trapiche e só depois disso se chama de baixo, e o elo batido acorda o lago.

const TICK: float = 1.0 / 60.0
const PACE: float = 5.0
const SAVE: String = "user://test_link_climb.cfg"

static var _terrain: WildsTerrain

var _body: CharacterBody3D
var _lake: DrownedLink
var _path: String


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())


func after_all() -> void:
	_terrain = null


func before_each() -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()

	_path = BossLedger.path
	BossLedger.path = SAVE
	DirAccess.remove_absolute(SAVE)
	shape.shape = CapsuleShape3D.new()
	(shape.shape as CapsuleShape3D).radius = 0.35
	(shape.shape as CapsuleShape3D).height = 1.8
	shape.position.y = 0.9
	_body = CharacterBody3D.new()
	_body.add_child(shape)
	_body.floor_snap_length = 0.4
	add_child_autofree(_body)
	_lake = add_child_autofree(DrownedLink.new(_terrain, null, _body))
	await wait_physics_frames(3)


func after_each() -> void:
	DirAccess.remove_absolute(SAVE)
	BossLedger.path = _path


func test_a_body_walks_up_the_whole_stair_to_the_deck() -> void:
	var way: Array = _way()
	var deck: Vector3 = _lake.climb.to_global(LinkClimb.CROWN)
	var first: int = 0

	while _over_ground(way[first]) < 0.0:
		first += 1

	_body.global_position = way[first] + Vector3.UP * 0.4
	way.append(deck + _lake.climb.global_basis.x * 2.4)

	for index in range(first + 1, way.size()):
		await _walk_to(way[index])

		if Vector2(way[index].x - _at().x, way[index].z - _at().z).length() > 0.8:
			fail_test("stopped at %d of %d by %s" % [index, way.size(), _what_stops()])
			break

	assert_almost_eq(_at().y, deck.y, 0.3, "stands on the deck")
	assert_lt(_at().distance_to(deck), 4.0)
	assert_gt(deck.y - _terrain.great_lake.water, 55.0)


func test_the_foot_of_the_stair_is_free_of_the_water() -> void:
	var way: Array = _way()

	for spot: Vector3 in way:
		if absf(_over_ground(spot)) < 1.0:
			assert_gt(spot.y, _terrain.great_lake.water + 0.5)


func test_the_basket_goes_down_and_can_then_be_called_from_below() -> void:
	var basket: LinkBasket = _lake.climb.basket

	assert_true(_lake.climb.bell.is_used, "nobody has come down in it yet")
	_body.global_position = basket.global_position + Vector3.UP * 0.1

	for tick in 60 * 40:
		await _step(Vector3.ZERO)

		if basket.side == 1 and not basket.is_moving:
			break

	assert_eq(basket.side, 1)
	assert_false(basket.is_moving)
	assert_lt(_at().distance_to(basket.global_position), 1.6, "it carried him down")
	assert_true(LinkBasket.was_freed())
	assert_almost_eq(_over_ground(basket.global_position), 0.2, 0.4)
	basket._cast_off()

	for tick in 400:
		basket._physics_process(0.1)

	assert_eq(basket.side, 0)
	assert_false(_lake.climb.bell.is_used, "now it can be called")


func test_the_struck_link_wakes_the_lake_and_the_barrow_is_asked_to_answer() -> void:
	var asked: Array[bool] = []

	_lake.answer = func(_is_kin: bool) -> void: asked.append(true)
	_body.global_position = _lake.sleeper.to_global(Vector3(0.0, 40.0, -20.0))
	_lake.climb.strike()
	assert_true(_lake.climb.hammer.is_used)
	await wait_seconds(LinkClimb.DRAW_SECONDS + LinkClimb.BLOW_SECONDS + 0.4)
	assert_true(_lake.sleeper.is_stirring)
	assert_true(_lake.herons.all(func(heron: LanternHeron) -> bool: return heron.is_away))
	await wait_seconds(DrownedLink.ANSWER_SECONDS + 0.3)
	assert_eq(asked.size(), 1)


func test_the_cable_passes_clear_of_the_iron_and_of_the_shore() -> void:
	var basket: LinkBasket = _lake.climb.basket

	for step in range(1, 20):
		var spot: Vector3 = basket.spot_at(step / 20.0)

		assert_gt(_over_ground(spot), 1.0, "share %.2f" % (step / 20.0))


func test_nothing_grows_in_the_way_of_the_low_basket_nor_at_the_stair() -> void:
	var basket: LinkBasket = _lake.climb.basket

	for step in range(10, 21):
		var spot: Vector3 = basket.spot_at(step / 20.0)

		assert_true(WildsGreatLake.is_kept(spot.x, spot.z, 0.0), "share %.2f" % (step / 20.0))

	for spot: Vector3 in _way():
		if absf(_over_ground(spot)) < 6.0:
			assert_true(WildsGreatLake.is_kept(spot.x, spot.z, 0.0))


## A escada de baixo para cima, no mundo.
func _way() -> Array:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LinkClimb.PLAN_PATH))

	return (plan["link_stair"]["way"] as Array).map(
		func(spot: Array) -> Vector3:
			return _lake.climb.to_global(Vector3(spot[0], spot[1], spot[2]))
	)


func _walk_to(goal: Vector3) -> void:
	for tick in 120:
		var away: Vector3 = (goal - _at()) * Vector3(1.0, 0.0, 1.0)

		if away.length() < 0.35:
			return

		await _step(away.normalized() * PACE)


func _step(pace: Vector3) -> void:
	await get_tree().physics_frame
	_body.velocity = Vector3(pace.x, _body.velocity.y - 9.8 * TICK, pace.z)
	_body.move_and_slide()


func _at() -> Vector3:
	return _body.global_position


func _over_ground(spot: Vector3) -> float:
	return spot.y - _terrain.height_at(spot.x, spot.z)


func _what_stops() -> String:
	var said: String = str(_lake.climb.to_local(_at()))

	for index in mini(_body.get_slide_collision_count(), 4):
		var hit: KinematicCollision3D = _body.get_slide_collision(index)

		said += " %s %s" % [(hit.get_collider() as Node).get_path().slice(-2), hit.get_normal()]

	return said
