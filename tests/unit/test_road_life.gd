extends GutTest
## A vida das estradas do andar 1: vinte minutos de caminhada mostram cada coisa pelo menos uma vez,
## os viajantes andam sem escorregar e acampam de noite, o carroceiro salvo abre a loja na parada e
## o ignorado deixa a carroça queimada, o pedágio se paga ou se briga, a lasca da corrente se leva,
## e o povo espera a Old Barrow com lanternas.

const DAY_SECONDS: float = 1440.0
const TICK: float = 1.0 / 60.0
const WALK_SECONDS: float = 1200.0
const HERO_RUN: float = 5.0
const SEEN_AT: float = 60.0
const NOON: float = 0.25 * DAY_SECONDS
const NIGHT: float = 0.75 * DAY_SECONDS
const LEDGER: String = "user://test_road_life_progress.cfg"

var _clock: float = NOON
var _hero: CharacterBody3D
var _bag: Inventory
var _trails: WildsTrails
var _barrow: OldBarrow
var _life: RoadLife
var _usual_ledger: String


func before_each() -> void:
	DirAccess.remove_absolute(LEDGER)
	_clock = NOON
	_trails = WildsTrails.of_floor(1, Wilds.DEFAULT_SEED)
	_hero = add_child_autofree(CharacterBody3D.new())
	_bag = Inventory.new()
	_bag.name = "Inventory"
	_hero.add_child(_bag)
	_bag.coins = 0
	_hero.position = Vector3(0.0, 0.0, 90000.0)
	_barrow = OldBarrow.new(_trails, DAY_SECONDS)
	_barrow.clock = func() -> float: return _clock
	_barrow.ground = func(_x: float, _z: float) -> float: return 0.0
	_barrow.listener = _hero
	add_child_autofree(_barrow)
	_barrow.set_physics_process(false)
	_life = RoadLife.new(_trails, [], _barrow)
	_life.day_seconds = DAY_SECONDS
	_life.listener = _hero
	_life.ground.height = func(_x: float, _z: float) -> float: return 0.0
	_life.ground.is_water = func(_x: float, _z: float) -> bool: return false
	add_child_autofree(_life)
	_life.set_process(false)


func before_all() -> void:
	_usual_ledger = BossLedger.path
	BossLedger.path = LEDGER


## Depois de a última RoadLife sair da cena: ela guarda as estradas ao sair.
func after_all() -> void:
	DirAccess.remove_absolute(LEDGER)
	BossLedger.path = _usual_ledger


func test_twenty_minutes_on_the_roads_show_every_kind_of_life() -> void:
	var terrain: WildsTerrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 1)
	var met: Dictionary[String, int] = {}
	var seen: Dictionary[String, bool] = {}
	var way: Array = _roads_in_a_row()
	var travelled: float = 0.0

	_life.ground.height = terrain.height_at
	_life.ground.is_water = terrain.is_water_at

	for second in range(0, int(WALK_SECONDS), 2):
		var clock: float = 0.1 * DAY_SECONDS + second
		var here: Vector2 = _along(way, travelled)

		travelled += HERO_RUN * 2.0

		for walk in _life.walks:
			var spot: Vector2 = walk.line.point_at(walk.travelled_at(clock, DAY_SECONDS))

			if spot.distance_to(here) < SEEN_AT:
				seen["walk %d" % walk.number] = true
				met["travellers"] = met.get("travellers", 0) + 1

		for stretch in _life.calendar.stretches_near(here, SEEN_AT):
			var shift: int = _life.calendar.shift_of(stretch, clock)
			var found: RoadCalendar.Meeting = _life.calendar.meeting(stretch, shift)

			if found != null and found.spot.distance_to(here) < SEEN_AT:
				var kind: String = RoadCalendar.Kind.find_key(found.kind)

				if not seen.has(found.id()):
					met[kind] = met.get(kind, 0) + 1

				seen[found.id()] = true

	gut.p("na caminhada: %s, %d coisas" % [met, seen.size()])

	for kind: String in ["travellers", "AMBUSH", "TOLL", "SPLINTER"]:
		assert_gt(met.get(kind, 0), 0, kind)

	assert_gt(seen.size(), 9, "uma novidade a cada dois minutos")


func test_every_spot_is_dry_flat_and_off_the_way_of_the_barrow() -> void:
	var terrain: WildsTerrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 1)
	var placed: int = 0
	var asked: int = 0

	_life.ground.height = terrain.height_at
	_life.ground.is_water = terrain.is_water_at

	for stretch in _life.calendar.stretch_count():
		for shift in 3:
			var met: RoadCalendar.Meeting = _life.calendar.meeting(stretch, shift)

			asked += 1

			if met == null:
				continue

			placed += 1
			assert_false(terrain.is_water_at(met.spot.x, met.spot.y), met.id())

			if met.kind in [RoadCalendar.Kind.TOLL, RoadCalendar.Kind.GETAWAY]:
				assert_lt(met.line.half, WildsTrails.BARROW_HALF, "nada no meio da pista dela")
			else:
				assert_gt(_trails.edge_at(met.spot.x, met.spot.y), 2.0, "fora da pista")

	gut.p("encontros com lugar: %d de %d" % [placed, asked])
	assert_gt(float(placed) / asked, 0.7)


func test_travellers_walk_without_sliding_and_keep_to_the_side() -> void:
	var company: RoadCompany = _wake_company(RoadParty.Kind.PEDDLERS)
	var fastest: float = 0.0
	var before: Vector3
	var person: RoadWalker = company.people()[0]

	await wait_physics_frames(2)

	for tick in 240:
		before = person.position
		_clock += TICK
		company.follow(_clock, TICK)

		if tick > 30:
			fastest = maxf(fastest, before.distance_to(person.position) / TICK)

	assert_true(person.is_moving)
	assert_between(fastest, company.walk.speed * 0.8, company.walk.speed * RoadWalker.HURRY + 0.05)
	assert_almost_eq(person.walk_speed, fastest, 0.15, "o passo é o da animação")
	assert_eq(company.beasts().size(), 1, "a mula vai junto")


func test_they_camp_round_a_fire_at_night_and_leave_at_sunrise() -> void:
	_clock = NIGHT

	var company: RoadCompany = _wake_company(RoadParty.Kind.PILGRIMS)

	await wait_physics_frames(2)
	assert_not_null(company.camp)

	for person in company.people():
		var away: float = person.position.distance_to(_life.ground.at(company._from_camp(0, 0)))

		assert_between(away, 1.0, 1.9, "sentados à volta do fogo")

	assert_false(company._packs[0].visible, "a carga saiu das costas")
	_clock = NIGHT + DAY_SECONDS * 0.4
	company.follow(_clock, TICK)
	assert_null(company.camp)
	assert_true(company._packs[0].visible)


func test_the_saved_carter_pays_and_opens_shop_at_the_halt() -> void:
	var met: RoadCalendar.Meeting = _find(RoadCalendar.Kind.AMBUSH)
	var ambush: RoadAmbush = _wake(met) as RoadAmbush
	var stand: RoadStand = _life.get_node("Stands")

	assert_eq(ambush.foes().size(), RoadAmbush.RAIDERS.size())
	assert_null(ambush.foes()[0].prey, "ainda não viram ninguém")
	_put_hero(met.spot + Vector2(6.0, 0.0))
	ambush._physics_process(TICK)
	assert_eq(ambush.foes()[0].prey, _hero)
	assert_true(ambush.is_busy())
	_beat(ambush)
	assert_eq(_life.calendar.outcome_of(met), RoadCalendar.SAVED)
	assert_eq(_bag.coins, RoadAmbush.THANKS_COINS)
	assert_true(stand.halts_open(_clock).is_empty(), "ele ainda está na estrada")
	_put_hero(Vector2(0.0, 90000.0))
	_life.look_around(_clock)
	assert_eq(_life.meetings().size(), 0)
	assert_eq(stand.halts_open(_clock).size(), 1)

	var halt: int = stand.halts_open(_clock).keys()[0]

	_put_hero(stand.spot_of(halt) + Vector2(20.0, 0.0))
	stand.look_around(_clock)
	assert_eq(stand.stands().size(), 1)
	assert_gt(_trails.edge_at(stand.spot_of(halt).x, stand.spot_of(halt).y), 2.0, "fora da pista")
	assert_true(
		stand.halts_open(_clock + RoadCalendar.SHIFT_SECONDS * 5.0).is_empty(),
		"depois segue viagem"
	)


func test_the_ignored_carter_leaves_a_burnt_wagon() -> void:
	var met: RoadCalendar.Meeting = _find(RoadCalendar.Kind.AMBUSH)

	_put_hero(met.spot + Vector2(80.0, 0.0))
	_clock += RoadCalendar.SHIFT_SECONDS
	_life.look_around(_clock)
	var left: Array[Node3D] = _life.wrecks().filter(
		func(wreck: Node3D) -> bool:
			return Vector2(wreck.position.x, wreck.position.z).distance_to(met.spot) < 0.1
	)

	assert_eq(left.size(), 1)


func test_the_toll_opens_for_coins_and_stays_shut_without_them() -> void:
	var toll: RoadToll = _wake(_find(RoadCalendar.Kind.TOLL)) as RoadToll

	toll.desk.use()
	assert_false(toll.is_open, "sem moeda não abre")
	assert_eq(toll.desk._prompt.text, RoadToll.POOR % RoadToll.PRICE)
	_bag.add_coins(100)
	toll.desk.use()
	assert_true(toll.is_open)
	assert_eq(_bag.coins, 100 - RoadToll.PRICE)
	assert_eq(_life.calendar.outcome_of(toll.met), RoadCalendar.PAID)
	_cross(toll)
	assert_null(toll.foes()[0].prey, "quem pagou passa")


func test_whoever_crosses_without_paying_fights_and_wins_the_strongbox() -> void:
	var toll: RoadToll = _wake(_find(RoadCalendar.Kind.TOLL)) as RoadToll

	_cross(toll)
	assert_eq(toll.foes()[0].prey, _hero)
	_beat(toll)
	assert_true(toll.is_open)
	assert_eq(_life.calendar.outcome_of(toll.met), RoadCalendar.BEATEN)
	toll._strongbox.use()
	assert_eq(_bag.coins, RoadToll.STRONGBOX_COINS)


## A missão The Toll: vencidos dois, ninguém mais cobra; sobram os mourões, também noutra sessão.
func test_two_beaten_tolls_free_the_roads() -> void:
	var met: RoadCalendar.Meeting = _find(RoadCalendar.Kind.TOLL)
	var again: RoadCalendar

	_life.calendar.tolls_beaten = RoadCalendar.TOLLS_TO_BREAK - 1
	_life._keep(RoadCalendar.PAID)
	assert_false(_life.calendar.are_tolls_broken(), "pagar não conta")
	_life._keep(RoadCalendar.BEATEN)
	assert_true(_life.calendar.are_tolls_broken())
	assert_null(_wake(met), "sem bandidos nem vara")
	assert_eq(_life.wrecks().size(), 1, "só os mourões")
	again = RoadCalendar.new(RoadLine.all_of(_trails), _life.ground)
	RoadLedger.load_into(again, _clock, DAY_SECONDS)
	assert_true(again.are_tolls_broken())


func test_the_splinter_falls_calls_linkmites_and_gives_its_iron() -> void:
	var splinter: RoadSplinter = _wake(_find(RoadCalendar.Kind.SPLINTER)) as RoadSplinter

	assert_false(splinter.has_landed)
	await wait_until(func() -> bool: return splinter.has_landed, 6.0)
	assert_true(splinter.has_landed)
	splinter._physics_process(RoadSplinter.MITES_AFTER + 1.0)
	assert_eq(splinter.foes().size(), RoadSplinter.MITES)
	splinter.pull.use()
	assert_eq(_bag.count_of(RoadSplinter.ITEM), RoadSplinter.COUNT)
	assert_eq(_life.calendar.outcome_of(splinter.met), RoadCalendar.TAKEN)


func test_the_crowd_waits_for_the_barrow_and_goes_home() -> void:
	var welcome: BarrowWelcome = _life.get_node("Welcome")
	var halt_at: Vector2 = _barrow.road.point_at(_barrow.road.halts[0]["travelled"])

	_put_hero(halt_at + Vector2(30.0, 0.0))
	_clock += _barrow.timetable.seconds_until(0, _clock) - BarrowWelcome.COMES_BEFORE + 1.0
	welcome.look_around(_clock)
	assert_eq(welcome.people().size(), BarrowWelcome.COUNT)
	await wait_physics_frames(2)

	for _tick in 45 * 20:
		_clock += 0.05
		welcome._live(_clock, 0.05)

	for number in BarrowWelcome.COUNT:
		var person: RoadWalker = welcome.people()[number]
		var here: Vector2 = Vector2(person.position.x, person.position.z)

		assert_lt(here.distance_to(welcome.place_of(0, number)[0]), 1.0, "na fila %d" % number)
		assert_gt(here.distance_to(halt_at), WildsTrails.BARROW_HALF * 2.0, "fora das patas dela")

	_clock += 400.0
	welcome._live(_clock, BarrowWelcome.GOING_SECONDS + 1.0)
	welcome.look_around(_clock)
	assert_eq(welcome.people().size(), 0)


func test_what_the_hero_did_is_kept_from_one_session_to_the_next() -> void:
	var met: RoadCalendar.Meeting = _find(RoadCalendar.Kind.AMBUSH)
	var next: RoadCalendar
	var clock_before: float

	_life.calendar.outcomes[met.id()] = RoadCalendar.SAVED
	_life.calendar.outcomes["0:-40"] = RoadCalendar.TAKEN
	_life._keep(RoadCalendar.SAVED)
	clock_before = _life.calendar.clock_of(_clock)

	# O jogo abre de novo, e o relógio do mundo recomeça da manhã.
	next = RoadCalendar.new(RoadLine.all_of(_trails), _life.ground)
	RoadLedger.load_into(next, 0.18 * DAY_SECONDS, DAY_SECONDS)
	assert_eq(next.outcome_of(met), RoadCalendar.SAVED)
	assert_false(next.outcomes.has("0:-40"), "decisão de semanas atrás não fica no disco")
	assert_gte(next.clock_of(0.18 * DAY_SECONDS), clock_before, "a estrada não volta no tempo")
	assert_almost_eq(fposmod(next.days_before, DAY_SECONDS), 0.0, 0.01, "dias inteiros")
	assert_lte(
		next.shift_of(met.stretch, 0.18 * DAY_SECONDS) - met.shift,
		RoadCalendar.SHIFTS_KEPT,
		"a loja do carroceiro salvo ainda está aberta"
	)


func test_restoring_the_world_forgets_the_roads() -> void:
	var toll: RoadToll = _wake(_find(RoadCalendar.Kind.TOLL)) as RoadToll

	_bag.coins = RoadToll.PRICE
	toll._pay()
	assert_eq(_life.calendar.outcome_of(toll.met), RoadCalendar.PAID)
	_life.restore()
	assert_true(_life.calendar.outcomes.is_empty())
	assert_eq(_life.meetings().size(), 0)


func test_the_grass_leaves_the_trodden_ground_bare() -> void:
	var patch: PackedVector3Array = PackedVector3Array([Vector3(10.0, 10.0, 4.0)])

	for draw: float in [0.0, 0.5, 1.0]:
		assert_eq(WildsGrassTreads.height_at(patch, Vector2(12.0, 11.0), draw), 0.0)
		assert_eq(WildsGrassTreads.height_at(patch, Vector2(15.0, 10.0), draw), 1.0)

	assert_between(
		WildsGrassTreads.height_at(patch, Vector2(13.9, 10.0), 0.1), 0.1, 0.9, "na beira"
	)


func test_a_meeting_steps_away_from_a_tree() -> void:
	var tree: Vector2 = Vector2(500.0, 500.0)

	_life.ground.trails = null
	_life.ground.obstacles = func(x: float, z: float, radius: float) -> PackedVector3Array:
		var is_near: bool = tree.distance_to(Vector2(x, z)) < radius
		return PackedVector3Array([Vector3(tree.x, tree.y, 0.4)] if is_near else [])

	assert_gte(_life.ground.clear_spot(tree, 4.0).distance_to(tree), 4.0)
	assert_eq(_life.ground.clear_spot(tree + Vector2(9.0, 0.0), 4.0), tree + Vector2(9.0, 0.0))


## Metade da caminhada na estrada da Old Barrow, metade nas outras, da mais longa para a mais curta.
func _roads_in_a_row() -> Array:
	var lines: Dictionary[RoadLine, bool] = {}
	var roads: Array

	for walk in _life.walks:
		lines[walk.line] = true

	roads = lines.keys()
	roads.sort_custom(
		func(one: RoadLine, other: RoadLine) -> bool:
			return one.half * 9999.0 + one.length > other.half * 9999.0 + other.length
	)

	for road: RoadLine in roads:
		gut.p("estrada de %d m, meia pista %.1f" % [road.length, road.half])

	return roads


## Three or four bodies in one frame held the run: from the game's own frame they come one each.
func test_travellers_arrive_one_body_per_frame() -> void:
	var walk: RoadWalk = _life.walks[0]
	var spot: Vector2 = walk.line.point_at(walk.travelled_at(_clock, DAY_SECONDS))
	var people: Array[int] = []

	_put_hero(spot)
	_life.look_around(_clock, false)

	assert_not_null(_life._newcomers)
	assert_eq(_life.companies().size(), 0, "nobody follows the road before the group is whole")

	while _life._newcomers != null and people.size() < 20:
		people.append(_life._newcomers.people().size())
		_life._process(0.0)

	for index in range(1, people.size()):
		assert_lte(people[index] - people[index - 1], 1)

	assert_gt(_life.companies().size(), 0)


func _along(lines: Array, travelled: float) -> Vector2:
	for line: RoadLine in lines:
		var share: float = minf(line.length, WALK_SECONDS * HERO_RUN * 0.5)

		if travelled < share:
			return line.point_at(travelled)

		travelled -= share

	return lines[-1].point_at(lines[-1].length)


func _put_hero(spot: Vector2) -> void:
	_hero.global_position = Vector3(spot.x, 0.0, spot.y)


func _wake_company(kind: RoadParty.Kind) -> RoadCompany:
	for walk in _life.walks:
		var company: RoadCompany = RoadCompany.new(walk)

		if company.kind() != kind:
			company.free()

			continue

		company.ground = _life.ground
		company.day_seconds = DAY_SECONDS
		company.listener = _hero
		add_child_autofree(company)
		company.settle(_clock)

		return company

	return null


## O primeiro encontro desse tipo no turno de agora, com lugar.
func _find(kind: RoadCalendar.Kind) -> RoadCalendar.Meeting:
	for stretch in _life.calendar.stretch_count():
		var shift: int = _life.calendar.shift_of(stretch, _clock)
		var met: RoadCalendar.Meeting = _life.calendar.meeting(stretch, shift)
		var is_free: bool = met != null and _barrow.whereabouts().distance_to(met.spot) > 200.0

		if is_free and met.kind == kind:
			return met

	return null


func _wake(met: RoadCalendar.Meeting) -> RoadMeeting:
	_put_hero(met.spot + Vector2(60.0, 0.0))
	_life.look_around(_clock)

	for meeting in _life.meetings():
		if meeting.met.id() == met.id():
			return meeting

	return null


func _beat(meeting: RoadMeeting) -> void:
	for foe: Creature in meeting.foes().duplicate():
		foe.died.emit(foe)


func _cross(toll: RoadToll) -> void:
	for step: float in [-3.0, 3.0]:
		_put_hero(toll.met.spot + toll._heading() * step)
		toll._physics_process(TICK)
