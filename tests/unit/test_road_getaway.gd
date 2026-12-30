extends GutTest
## A carroça roubada das estradas do leste: anda com o bando em volta, dispara ao ver o herói, para
## com uma roda quebrada, some se ninguém a alcança, e a carga paga quem a tomou de volta.

const TICK: float = 1.0 / 60.0

var _hero: CharacterBody3D
var _bag: Inventory
var _calendar: RoadCalendar
var _ground: RoadGround


func before_each() -> void:
	_hero = add_child_autofree(CharacterBody3D.new())
	_bag = Inventory.new()
	_bag.name = "Inventory"
	_hero.add_child(_bag)
	_bag.coins = 0
	_ground = RoadGround.new()
	_ground.trails = WildsTrails.of_floor(1, Wilds.DEFAULT_SEED)
	_ground.height = func(_x: float, _z: float) -> float: return 0.0
	_ground.is_water = func(_x: float, _z: float) -> bool: return false
	_calendar = RoadCalendar.new(RoadLine.all_of(_ground.trails), _ground)


func test_only_eastern_roads_have_it_and_ambushes_go_on() -> void:
	var count: Dictionary[RoadCalendar.Kind, int] = {}

	for stretch in _calendar.stretch_count():
		for shift in 6:
			var met: RoadCalendar.Meeting = _calendar.meeting(stretch, shift)

			if met != null:
				count[met.kind] = count.get(met.kind, 0) + 1

				if met.kind == RoadCalendar.Kind.GETAWAY:
					assert_gt(met.spot.x, -RoadCalendar.STRETCH * 0.5, met.id())

	assert_gt(count.get(RoadCalendar.Kind.GETAWAY, 0), 3)
	assert_gt(count[RoadCalendar.Kind.AMBUSH], count[RoadCalendar.Kind.GETAWAY])


func test_it_rolls_along_the_road_with_the_band_around() -> void:
	var getaway: RoadGetaway = _wake(200.0)
	var start: Vector2 = getaway.met.spot

	await wait_seconds(8.0)
	assert_eq(getaway.state, RoadGetaway.State.ROLL)
	assert_almost_eq(getaway.met.spot.distance_to(start), 9.0, 1.6)
	assert_almost_eq(
		getaway.met.line.point_at(getaway.met.travelled).distance_to(getaway.met.spot), 0.0, 0.1
	)

	for foe in getaway.foes():
		assert_lt(foe.global_position.distance_to(getaway.cart.global_position), 6.5)


func test_a_broken_wheel_stops_it_and_the_load_pays() -> void:
	var getaway: RoadGetaway = _wake(12.0)
	var wheel: WagonWheel = getaway.wheels[1]
	var blows: int = 0

	await wait_seconds(1.0)
	assert_eq(getaway.state, RoadGetaway.State.BOLT)
	assert_gt(getaway.pace(), RoadGetaway.ROLL_PACE)

	while not wheel.is_broken() and blows < 20:
		wheel.take_world_impact(
			Impact.new(wheel.global_position, Vector3.FORWARD, 1.0, 20.0), _hero
		)
		blows += 1

	assert_between(blows, 2, 6)
	assert_eq(getaway.state, RoadGetaway.State.STOPPED)
	assert_true(getaway.carter.is_stunned())
	assert_false(getaway.carter.is_in_shafts)
	assert_eq(getaway.carter.prey, _hero)
	await wait_seconds(1.0)
	assert_lt(wheel.global_position.y, 0.2)

	for foe: Creature in getaway.foes().duplicate():
		foe.died.emit(foe)

	assert_eq(_calendar.outcome_of(getaway.met), RoadCalendar.BEATEN)
	getaway._take_load()
	assert_eq(_bag.coins, RoadGetaway.LOAD_COINS)
	assert_eq(_calendar.outcome_of(getaway.met), RoadCalendar.TAKEN)


func test_it_runs_harder_as_the_band_falls_and_gets_away() -> void:
	var getaway: RoadGetaway = _wake(12.0)

	await wait_seconds(2.0)
	assert_almost_eq(getaway.pace(), RoadGetaway.BOLT_PACE, 0.1)

	for foe: Creature in getaway.foes().duplicate():
		if foe != getaway.carter:
			foe.died.emit(foe)

	await wait_seconds(2.0)
	assert_almost_eq(getaway.pace(), RoadGetaway.DESPERATE_PACE, 0.1)
	_hero.position += Vector3(300.0, 0.0, 300.0)
	await wait_seconds(28.0)
	assert_eq(getaway.state, RoadGetaway.State.GONE)
	assert_eq(_calendar.outcome_of(getaway.met), RoadCalendar.LOST)


func test_what_was_done_stays_done() -> void:
	var met: RoadCalendar.Meeting = _find()
	var getaway: RoadGetaway

	_calendar.outcomes[met.id()] = RoadCalendar.BEATEN
	getaway = _wake(40.0)
	assert_eq(getaway.foes().size(), 0)
	assert_not_null(getaway.load_switch)
	_calendar.outcomes[met.id()] = RoadCalendar.LOST
	getaway = _wake(40.0)
	assert_null(getaway.cart)


func test_the_carter_tramples_who_stands_in_front() -> void:
	var getaway: RoadGetaway = _wake(12.0)

	await wait_seconds(2.0)
	_hero.position = getaway.carter.global_position + getaway.carter.global_basis.z
	assert_true(getaway.carter._is_in_the_way())
	_hero.position = getaway.carter.global_position - getaway.carter.global_basis.z
	assert_false(getaway.carter._is_in_the_way())


## A primeira com estrada livre dos dois lados para a corrida toda.
func _find() -> RoadCalendar.Meeting:
	for stretch in _calendar.stretch_count():
		for shift in 6:
			var met: RoadCalendar.Meeting = _calendar.meeting(stretch, shift)

			if met != null and met.kind == RoadCalendar.Kind.GETAWAY and met.line.length > 700.0:
				return met

	return null


func _wake(hero_away: float) -> RoadGetaway:
	var getaway: RoadGetaway = RoadGetaway.new()

	getaway.met = _find()
	getaway.calendar = _calendar
	getaway.ground = _ground
	getaway.listener = _hero
	_hero.position = Vector3(getaway.met.spot.x + hero_away, 0.0, getaway.met.spot.y)
	add_child_autofree(getaway)

	return getaway
