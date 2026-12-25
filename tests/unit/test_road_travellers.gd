extends GutTest
## Quem anda pelas estradas (RoadParty): os sete tipos aparecem e nenhum repete o vizinho, a carroça
## vai arrastada pelo cavalo e espera quem está na frente, a patrulha e o mensageiro seguem de
## noite, e o que os viajantes contam (RoadTalk) é verdade.

const DAY_SECONDS: float = 1440.0
const TICK: float = 1.0 / 60.0
const NOON: float = 0.25 * DAY_SECONDS
const NIGHT: float = 0.75 * DAY_SECONDS

var _hero: CharacterBody3D
var _ground: RoadGround
var _walks: Array[RoadWalk] = []


func before_all() -> void:
	var trails: WildsTrails = WildsTrails.of_floor(1, Wilds.DEFAULT_SEED)

	_ground = RoadGround.new()
	_ground.trails = trails
	_ground.height = func(_x: float, _z: float) -> float: return 0.0
	_ground.is_water = func(_x: float, _z: float) -> bool: return false
	_walks = RoadWalk.all_on(RoadLine.all_of(trails))
	RoadParty.get_ready()


func before_each() -> void:
	_hero = add_child_autofree(CharacterBody3D.new())
	_hero.position = Vector3(0.0, 0.0, 90000.0)


func test_every_kind_is_on_the_roads_and_neighbours_differ() -> void:
	var seen: Dictionary[RoadParty.Kind, int] = {}

	for index in _walks.size():
		seen[_walks[index].kind] = seen.get(_walks[index].kind, 0) + 1

		if index > 0 and _walks[index].line == _walks[index - 1].line:
			assert_ne(_walks[index].kind, _walks[index - 1].kind, "grupo %d" % index)

	gut.p("%d grupos: %s" % [_walks.size(), seen])
	assert_eq(seen.size(), RoadParty.Kind.size())


func test_the_horse_draws_the_wagon_with_the_driver_on_it() -> void:
	var company: RoadCompany = _wake(RoadParty.Kind.CARTERS, NOON)
	var before: Vector3
	var fastest: float = 0.0

	await wait_physics_frames(2)

	for tick in 240:
		before = company.wagon.position
		company.follow(NOON + tick * TICK, TICK)
		fastest = maxf(fastest, before.distance_to(company.wagon.position) / TICK)

	assert_between(fastest, 0.5, company.walk.speed * RoadWagon.HURRY + 0.05, "sem saltos")
	assert_almost_eq(
		company.wagon.horse.global_position.distance_to(company.wagon.global_position),
		RoadWagon.SHAFTS,
		0.05
	)
	assert_almost_eq(company.people()[0].global_position.y, RoadWagon.DRIVER_AT.y, 0.05)


func test_whoever_stands_before_the_wagon_holds_it_and_nobody_leaps_after() -> void:
	var company: RoadCompany = _wake(RoadParty.Kind.CARTERS, NOON)
	var stood: Vector3
	var clock: float = NOON

	await wait_physics_frames(2)
	company.follow(clock, TICK)
	_hero.global_position = company.wagon.to_global(Vector3(0.0, 0.0, RoadWagon.SHAFTS + 3.0))
	assert_true(company.is_held())

	for tick in 60:
		clock += TICK
		company.follow(clock, TICK)

	stood = company.wagon.position

	# Quarenta segundos parado, mais do que a folga de quem só corre atrás do relógio.
	for tick in 40:
		clock += 1.0
		company.follow(clock, 1.0)

	assert_lt(company.wagon.position.distance_to(stood), 0.1)
	_hero.position = Vector3(0.0, 0.0, 90000.0)
	clock += TICK
	company.follow(clock, TICK)
	assert_lt(company.wagon.position.distance_to(stood), 0.2, "sai de onde parou")


func test_without_its_horse_the_wagon_goes_nowhere() -> void:
	var company: RoadCompany = _wake(RoadParty.Kind.CARTERS, NOON)
	var stood: Vector3

	await wait_physics_frames(2)
	company.wagon.horse.died.emit(company.wagon.horse)
	stood = company.wagon.position

	for tick in 60:
		company.follow(NOON + tick * TICK, TICK)

	assert_eq(company.wagon.position, stood)
	assert_true(company.is_held())


func test_the_drover_brings_three_cows_and_they_keep_off_each_other() -> void:
	var company: RoadCompany = _wake(RoadParty.Kind.DROVERS, NOON)

	await wait_physics_frames(2)

	for tick in 300:
		company.follow(NOON + tick * TICK, TICK)

	assert_eq(company.beasts().size(), 3)

	for index in range(1, 3):
		assert_gt(
			company.beasts()[index].position.distance_to(company.beasts()[index - 1].position), 1.6
		)


func test_the_patrol_and_the_courier_go_on_all_night_with_a_light() -> void:
	for kind: RoadParty.Kind in RoadParty.SLEEPLESS:
		var company: RoadCompany = _wake(kind, NIGHT)
		var from: Vector2 = company.where(NIGHT)

		await wait_physics_frames(2)
		company.follow(NIGHT + 5.0, TICK)
		assert_null(company.camp)
		assert_gt(company.where(NIGHT + 5.0).distance_to(from), 4.0)
		assert_true(company._lamp.visible)
		company.follow(NOON, TICK)
		assert_false(company._lamp.visible, "de dia apagada")


func test_the_wagon_goes_between_the_barrow_and_the_fence() -> void:
	var half_wagon: float = RoadWagon.BOX.x * 0.5 + 0.2

	for walk in _walks:
		var is_wide: bool = walk.line.half >= WildsTrails.BARROW_HALF
		var lane: float = (
			RoadCompany.BARROW_ASIDE if is_wide else walk.line.half * RoadCompany.LANE_SHARE
		)

		assert_lt(lane + half_wagon, walk.line.half + RoadsidePlan.aside_of(walk.line) - 0.3)


func test_the_courier_rides_the_horse() -> void:
	var company: RoadCompany = _wake(RoadParty.Kind.COURIER, NOON)
	var away: Vector3

	await wait_physics_frames(2)

	for tick in 60:
		company.follow(NOON + tick * TICK, TICK)

	away = company.people()[0].global_position - company.beasts()[0].global_position
	assert_lt(Vector2(away.x, away.z).length(), 0.1)
	assert_gt(company.walk.line.length, RoadParty.COURIER_ROAD)


func test_whoever_talks_stops_the_group_and_every_place_told_is_there() -> void:
	var company: RoadCompany = _wake(RoadParty.Kind.PILGRIMS, NOON)

	await wait_physics_frames(2)
	company.follow(NOON, TICK)
	company.talk.tell()
	assert_true(company.is_held())
	assert_true(company.talk.words.visible)
	assert_ne(company.talk.words.text, "")

	for walk in _walks:
		var here: Vector2 = walk.line.point_at(walk.travelled_at(NOON, DAY_SECONDS))

		for turn in 4:
			assert_false(RoadTalk.rumour_at(here, turn * 4).contains("%"), "frase inteira")

	assert_eq(
		RoadTalk.way_to(Vector2.ZERO, Vector2(0.0, -540.0)),
		"north of here, about 6 minutes on foot"
	)
	assert_eq(
		RoadTalk.way_to(Vector2.ZERO, Vector2(60.0, 60.0)),
		"south-east of here, about 1 minute on foot"
	)


func _wake(kind: RoadParty.Kind, clock: float) -> RoadCompany:
	for walk in _walks:
		if walk.kind != kind:
			continue

		var company: RoadCompany = RoadCompany.new(walk)

		company.ground = _ground
		company.day_seconds = DAY_SECONDS
		company.listener = _hero
		add_child_autofree(company)
		company.settle(clock)

		return company

	return null
