extends GutTest
## A garça que mostra um segredo: as paradas dela no relevo de verdade, a paciência com quem anda,
## o susto com quem corre, o baú no fim e a lembrança em disco.

const SAVE: String = "user://test_heron_trails.cfg"
const MIDNIGHT: float = 0.75
const TICK: float = 0.05
const WALK: float = 1.6
const RUN: float = 5.2

static var _terrain: WildsTerrain

var _hero: Node3D
var _night: DayNightCycle
var _path: String


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())


func after_all() -> void:
	_terrain = null


func before_each() -> void:
	_path = BossLedger.path
	BossLedger.path = SAVE
	DirAccess.remove_absolute(SAVE)
	_hero = add_child_autofree(Node3D.new())
	_night = autofree(DayNightCycle.new())
	_night._lamp_amount = 1.0


func after_each() -> void:
	DirAccess.remove_absolute(SAVE)
	BossLedger.path = _path


func test_every_stop_is_shallow_and_near_the_one_before() -> void:
	for key in HeronTrails.ROUTES:
		var route: Array = HeronTrails.ROUTES[key]

		for index in route.size():
			var spot: Vector2 = route[index]
			var deep: float = _terrain.water_level_at(spot.x, spot.y)

			deep -= _terrain.height_at(spot.x, spot.y)
			assert_lt(deep, 0.6, "%s %d" % [key, index])

			if index > 0 and index < route.size() - 2:
				assert_lt(spot.distance_to(route[index - 1]), 45.0, "%s %d" % [key, index])

		assert_lt(_terrain.water_level_at(route[-1].x, route[-1].y), _ground(route[-1]) - 0.3)


func test_no_stop_is_in_a_town_or_a_camp() -> void:
	for key in HeronTrails.ROUTES:
		for spot: Vector2 in HeronTrails.ROUTES[key]:
			for place in _terrain.clearing.pads.places:
				assert_gt(place.distance_to_core(spot.x, spot.y), 5.0, "%s %s" % [key, place.name])


func test_whoever_walks_is_led_to_the_chest_and_it_is_remembered() -> void:
	var guide: HeronGuide = _guide()

	_stand_off(guide)
	guide._process(TICK)
	assert_eq(guide.state, HeronGuide.State.WAITING)

	for stop in guide._route.size():
		_go(guide, guide._route[stop], WALK, 9.0)
		_let(guide, 2.0)

		if guide.state == HeronGuide.State.FLYING:
			await wait_seconds(0.05)
			guide._land()

	assert_eq(guide.state, HeronGuide.State.SHOWING)
	assert_not_null(guide.chest)
	guide.chest.opened.emit()
	assert_true(HeronGuide.was_found("lake"))

	var again: HeronGuide = _guide()

	_stand_off(again)
	again._process(TICK)
	assert_eq(again.state, HeronGuide.State.AWAY, "she does not come back")


func test_whoever_runs_near_her_scares_her_away() -> void:
	var guide: HeronGuide = _guide()

	watch_signals(guide)
	_stand_off(guide)
	guide._process(TICK)
	_go(guide, guide._route[0], RUN, 6.0)
	assert_signal_emitted(guide, "spooked")
	assert_eq(guide.state, HeronGuide.State.FLYING)


func test_by_day_she_is_not_there() -> void:
	var guide: HeronGuide = _guide()

	_night._lamp_amount = 0.0
	_stand_off(guide)
	guide._process(TICK)
	assert_eq(guide.state, HeronGuide.State.AWAY)


func _guide() -> HeronGuide:
	var route: PackedVector2Array = PackedVector2Array(HeronTrails.ROUTES["lake"])
	var guide: HeronGuide = HeronGuide.new("lake", route, _terrain.height_at, _night, _hero)

	add_child_autofree(guide)
	guide.set_process(false)

	return guide


func _stand_off(guide: HeronGuide) -> void:
	_hero.global_position = guide._route[0] + Vector3.BACK * -40.0
	guide._was_at = _hero.global_position
	guide._pace = 0.0


## Anda na direção de goal até `within` metros dela, ou até ela sair do lugar.
func _go(guide: HeronGuide, goal: Vector3, pace: float, within: float) -> void:
	var held: HeronGuide.State = guide.state

	for tick in 4000:
		var away: Vector3 = goal - _hero.global_position

		if away.length() < within or guide.state != held:
			return

		_hero.global_position += away.normalized() * pace * TICK
		guide._process(TICK)


func _let(guide: HeronGuide, seconds: float) -> void:
	for tick in int(seconds / TICK):
		if guide.state == HeronGuide.State.WAITING:
			guide._process(TICK)


func _ground(spot: Vector2) -> float:
	return _terrain.height_at(spot.x, spot.y)
