extends GutTest
## The Great Glasshouse of Glasshaven: its lot is clear of houses and streets, a body walks from the
## street up the stair, through the hall, up to the gallery, over the west wing and to the top of
## the clock tower, the wings are open to the terrace, and the clock tells the hour of the day.

const TICK: float = 1.0 / 60.0
const PACE: float = 5.0
const NEAR_ENOUGH: float = 0.35
const MOST_TICKS: int = 60 * 12
## Numbers of tools_src/conservatory_hall.py and conservatory_tower.py.
const WALK: float = 12.2
const STAIR_FOOT: float = 10.0
const STAIR_TURNS: int = 3
const TOWER: Vector2 = Vector2(-39.2, 6.0)
const CORNER: float = 2.7
const RISE: float = 2.44
const FLIGHTS: int = 16
const FLAT_FLIGHT: int = 5
const BELFRY: float = 36.6

var _city: WildsPlace
var _body: CharacterBody3D
var _house: GreatGlasshouse


func before_all() -> void:
	_city = GlasshavenSite.place_among(
		WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null).clearing.pads.places
	)


func before_each() -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()

	shape.shape = CapsuleShape3D.new()
	(shape.shape as CapsuleShape3D).radius = 0.35
	(shape.shape as CapsuleShape3D).height = 1.8
	shape.position.y = 0.9
	_body = CharacterBody3D.new()
	_body.add_child(shape)
	_body.floor_snap_length = 0.4
	add_child_autofree(_body)
	_house = add_child_autofree(GreatGlasshouse.new(_city, null, _body))
	await wait_physics_frames(3)


func test_the_lot_is_flat_and_clear_of_houses_and_streets() -> void:
	var plan: WildsHavenPlan = WildsHavenPlan.of(_city)
	var lot: Rect2 = GlasshouseSite.lot(_city)
	var floor_here: float = _city.floor_at(lot.get_center().x, lot.get_center().y)
	var lowest: float = INF
	var highest: float = -INF

	for house in plan.houses:
		for corner in house.outline():
			assert_false(lot.has_point(corner), "a house on the lot")

	for street in plan.back_streets + plan.avenues:
		assert_false(lot.grow(-0.5).intersects(street.rect()), "a street on the lot")

	for x in 11:
		for z in 11:
			var spot: Vector2 = lot.position + lot.size * Vector2(x, z) / 10.0
			var height: float = _city.floor_at(spot.x, spot.y) + _city.layout.relief(spot)

			lowest = minf(lowest, height)
			highest = maxf(highest, height)

	gut.p("lot from %.2f to %.2f, middle %.2f" % [lowest, highest, floor_here])
	assert_almost_eq(lowest, floor_here, 0.6)
	assert_almost_eq(highest, floor_here, 0.6)


func test_a_body_walks_from_the_street_to_the_top_of_the_clock_tower() -> void:
	var way: Array[Vector3] = _way_to_the_stair()

	way.append_array(_winding_stair())
	way.append_array(_gallery_and_walk())
	way.append_array(_tower_stair(FLAT_FLIGHT + 1))
	way.append(_in_tower(0.6, 1.9, BELFRY))
	await _follow(way)
	assert_almost_eq(_height(), GlasshouseSite.TOP + BELFRY, 0.3, "in the belfry")
	assert_lt(_body.global_position.distance_to(_house.chest.global_position), 2.0)


func test_the_tower_opens_on_the_terrace_too() -> void:
	var way: Array[Vector3] = [
		_in_tower(0.0, -7.0, 0.0),
		_in_tower(0.0, -2.0, 0.0),
		_in_tower(0.0, 0.8, 0.0),
		_in_tower(-CORNER, 0.8, 0.0)
	]

	way.append_array(_tower_stair(0).slice(0, FLAT_FLIGHT + 1))
	await _follow(way)
	assert_almost_eq(_height(), GlasshouseSite.TOP + WALK, 0.3, "at the door of the plank walk")


func test_the_east_and_north_wings_are_open_to_the_terrace() -> void:
	await _follow([_spot(6.6, 0.0, 0.0), _spot(30.0, 0.0, 0.0), _spot(41.0, 0.0, 0.0)])
	assert_almost_eq(_height(), GlasshouseSite.TOP, 0.2)
	await _follow([_spot(0.0, 6.6, 0.0), _spot(0.0, 30.0, 0.0), _spot(0.0, 38.0, 0.0)])
	assert_almost_eq(_height(), GlasshouseSite.TOP, 0.2)


func test_the_clock_tells_the_hour_of_the_day() -> void:
	var clock: GreatClock = _house.clock

	assert_almost_eq(GreatClock.hour_of(null), 12.0, 0.01, "noon")
	clock.set_hands(3.0)
	assert_almost_eq(clock._hour_hands[0].rotation_degrees.z, -90.0, 0.1)
	assert_almost_eq(clock._minute_hands[0].rotation_degrees.z, 0.0, 0.1)
	clock.set_hands(18.5)
	assert_almost_eq(absf(clock._minute_hands[0].rotation_degrees.z), 180.0, 0.1)
	watch_signals(clock)
	clock._last_hour = 11
	clock._process(TICK)
	assert_signal_emitted_with_parameters(clock, "struck", [12])


func test_people_stand_on_the_floor_of_the_house() -> void:
	var folk: Array[Node]

	_body.global_position = _house.position + Vector3(0.0, GlasshouseSite.TOP, 24.0)
	_house.folk.look_around()
	await wait_until(func() -> bool: return _house.folk._recruits.is_empty(), 10.0)
	folk = _house.folk.members()
	assert_gt(folk.size(), 14)

	for walker: Node3D in folk:
		var here: Vector3 = walker.global_position - _house.position

		assert_almost_eq(
			here.y, GlasshouseSite.floor_over(Vector2(here.x, here.z)), 0.7, str(walker.name)
		)


## Points by the generator's axes, from the middle of the hall (x east, y north) and the terrace.
func _spot(x: float, y: float, height: float) -> Vector3:
	return _house.position + Vector3(x, GlasshouseSite.TOP + height, GlasshouseSite.HALL.y - y)


func _in_tower(x: float, y: float, height: float) -> Vector3:
	return _spot(TOWER.x + x, y, height)


func _on(reach: float, degrees: float, height: float) -> Vector3:
	var spot: Vector2 = Vector2.from_angle(deg_to_rad(degrees)) * reach

	return _spot(spot.x, spot.y, height)


func _way_to_the_stair() -> Array[Vector3]:
	return [
		_house.position + Vector3(0.0, 0.0, 47.0),
		_house.position + Vector3(0.0, 0.0, 44.8),
		_house.position + Vector3(0.0, GlasshouseSite.TOP, 28.0),
		_spot(0.0, -17.0, 0.0),
		_on(6.7, 270.0, 0.0),
		_on(6.7, 315.0, 0.0),
		_on(6.7, 0.0, 0.0),
		_spot(10.5, 3.0, 0.0),
		_spot(13.0, 6.6, 0.0),
	]


func _winding_stair() -> Array[Vector3]:
	var found: Array[Vector3] = []
	var steps: int = STAIR_TURNS * 18
	var post: Vector2 = Vector2.from_angle(deg_to_rad(45.0)) * 12.7

	for step in steps + 1:
		var turn: float = deg_to_rad(STAIR_FOOT + 360.0 * STAIR_TURNS * step / steps)
		var spot: Vector2 = post + Vector2.from_angle(turn) * 1.6

		found.append(_spot(spot.x, spot.y, WALK * step / steps))

	found.append(_on(14.6, 45.0, WALK))

	return found


func _gallery_and_walk() -> Array[Vector3]:
	var found: Array[Vector3] = []

	for part in 10:
		found.append(_on(17.1, 45.0 + 15.0 * part, WALK))

	found.append(_spot(-34.0, 0.0, WALK))
	found.append(_in_tower(CORNER, 0.0, WALK))

	return found


## The landings from the one where flight `first` starts, going round with the sun.
func _tower_stair(first: int) -> Array[Vector3]:
	var found: Array[Vector3] = []
	var turns: Array[Vector2] = [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]

	for number in range(first, FLIGHTS + 1):
		var corner: Vector2 = turns[number % 4] * CORNER
		var level: int = number if number <= FLAT_FLIGHT else number - 1

		found.append(_in_tower(corner.x, corner.y, RISE * level))

	return found


func _height() -> float:
	return _body.global_position.y - _house.position.y


## Puts the body on the first point and walks it through the others.
func _follow(way: Array) -> void:
	_body.velocity = Vector3.ZERO
	_body.global_position = way[0] + Vector3.UP * 0.3

	if way[0].y < _house.position.y + 1.0:
		_lay_street()

	for index in range(1, way.size()):
		for tick in MOST_TICKS:
			var ahead: Vector3 = (way[index] - _body.global_position) * Vector3(1.0, 0.0, 1.0)

			if ahead.length() < NEAR_ENOUGH:
				break

			ahead = ahead.normalized() * minf(PACE, ahead.length() / TICK)
			_body.velocity = Vector3(ahead.x, _body.velocity.y - 20.0 * TICK, ahead.z)
			_body.move_and_slide()

			if tick % 20 == 0:
				await get_tree().physics_frame

		var off: Vector3 = _body.global_position - way[index]

		if Vector2(off.x, off.z).length() > 0.8 or absf(off.y) > 1.0:
			fail_test(
				"stopped at %d of %d, off by %s: %s" % [index, way.size(), off, _what_stops()]
			)

			return


## The city's ground, which is not loaded here.
func _lay_street() -> void:
	var ground: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()

	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	ground.global_position = _house.position


func _what_stops() -> String:
	var names: Array = []

	for index in _body.get_slide_collision_count():
		var hit: KinematicCollision3D = _body.get_slide_collision(index)

		names.append("%s %s" % [hit.get_collider().name, hit.get_normal().snappedf(0.01)])

	return str(names)
