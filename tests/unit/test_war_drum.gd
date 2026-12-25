extends CavePlaceCase
## O tambor de guerra da cidadela (WarDrum): com a luta começada um goblin corre para ele; três
## batidas esvaziam as tocas, e quem bate no goblin a tempo cala o tambor.

const TOWN: Vector2 = Vector2(4.0, 50.0)

var _drum: WarDrum
var _band: Array[Creature] = []


func before_all() -> void:
	build_place(&"floor_boss")


func before_each() -> void:
	await add_hero(TOWN)
	_drum = _cave.drums[1]
	_drum.prey = _hero
	_drum.restore()
	_band = []


func after_each() -> void:
	_drum.prey = null
	_drum.restore()


func after_all() -> void:
	_cave.free()


func test_three_beats_empty_the_huts() -> void:
	var runner: Creature = _goblin(Vector2(9.0, 38.0))
	var beats: Array[int] = []

	assert_true(runner._body._animation_player.has_animation(WarDrum.GESTURE))
	_drum.beaten.connect(func(count: int) -> void: beats.append(count))
	await wait_for_signal(_drum.called, 14.0)

	assert_eq(beats, [1, 2, 3] as Array[int])
	assert_true(_drum.is_spent())
	assert_eq(_drum._called.size(), _drum.doors.size())
	assert_eq(runner.mood(), Creature.Mood.HUNT, "done, he comes back to the fight")

	for goblin in _drum._called:
		var spot: Vector3 = goblin.global_position

		assert_eq(goblin.mood(), Creature.Mood.HUNT)
		assert_true(_drum.area.has_point(Vector2(spot.x, spot.z)), str(spot))


func test_a_blow_silences_the_drum() -> void:
	var runner: Creature = _goblin(Vector2(9.0, 38.0))

	watch_signals(_drum)
	await wait_for_signal(_drum.beaten, 10.0)
	runner.vitals.take_damage(5.0)
	await wait_for_signal(_drum.silenced, 1.0)

	assert_signal_emitted(_drum, "silenced")
	assert_eq(runner.mood(), Creature.Mood.HUNT)
	await wait_seconds(WarDrum.BEAT_SECONDS * WarDrum.BEATS)
	assert_false(_drum.is_spent())
	assert_null(_drum.worker, "nobody tries again at once")


func test_nobody_runs_before_the_fight_nor_the_archer_nor_who_is_in_front_of_the_hero() -> void:
	var calm: Creature = _goblin(Vector2(9.0, 38.0), false)
	var archer: Creature = _goblin(Vector2(12.0, 38.0), true, true)
	var close: Creature = _goblin(TOWN + Vector2(1.6, 0.0))

	calm.prey = null
	archer.prey = null
	_drum._look = 0.0
	_drum._physics_process(0.1)

	assert_null(_drum.worker)
	assert_eq(close.mood(), Creature.Mood.HUNT)


func test_leaving_or_restoring_the_world_gives_the_drum_back() -> void:
	_goblin(Vector2(9.0, 38.0))
	await wait_for_signal(_drum.called, 14.0)
	_drum.restore()

	assert_false(_drum.is_spent())
	assert_eq(_drum._called.size(), 0)


## Cada posto da cidadela tem quem brigue de perto: os armados não são todos arqueiros.
func test_the_posts_mix_blades_and_bows() -> void:
	var roles: Array[String] = []

	for pen in _cave.guard_pens():
		# O baú que morde não é da tropa.
		if pen.species == Creature.Species.LOCKJAW:
			continue

		assert_true(pen.roles.is_empty() or pen.roles.size() == pen.spots.size())

		for index in pen.roles.size():
			var goblin: Creature = Creature.new()

			goblin.species = pen.species
			pen.dress(goblin, index)
			add_child_autofree(goblin)
			assert_eq(goblin.is_archer, pen.roles[index] == ArmorTactics.ARCHER)
			assert_null(goblin.tactics)
			roles.append(pen.roles[index])

	assert_gt(roles.count(CreaturePen.BLADE), 2)
	assert_gt(roles.count(ArmorTactics.ARCHER), 1)


func _goblin(spot: Vector2, is_hunting: bool = true, is_archer: bool = false) -> Creature:
	var goblin: Creature = Creature.new()

	goblin.species = Creature.Species.GOBLIN if is_archer else Creature.Species.GOBLIN_RAGGED
	goblin.is_archer = is_archer
	goblin.prey = _hero
	goblin.ground = _drum.ground
	goblin.pen = _drum.area
	goblin.group = _band
	_band.append(goblin)
	add_child_autofree(goblin)
	goblin.global_position = _drum._on_floor(spot)
	goblin.home = goblin.global_position

	if is_hunting:
		goblin.alert()

	return goblin
