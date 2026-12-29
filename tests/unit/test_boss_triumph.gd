extends GutTest
## A vitória sobre um chefe (dono, 28/12: facho de luz até o céu por alguns segundos, o drop com som
## de conquista e o som de chefe vencido): a ordem das coisas, os três sons no barramento dos
## efeitos, o prêmio que voa até o herói, e nada disso fica para trás.

var _hero: Node3D
var _triumph: BossTriumph


func before_each() -> void:
	_hero = Node3D.new()
	_hero.position = Vector3(6.0, 0.0, 0.0)
	add_child_autofree(_hero)
	_triumph = BossTriumph.raise(
		self, Vector3.ZERO, _hero, [&"oathbreaker", &"elmo_cavaleiro", &"chain_iron"]
	)
	autofree(_triumph)


func after_each() -> void:
	HitStop.release()


func test_the_light_goes_up_and_stays_for_some_seconds() -> void:
	watch_signals(_triumph)
	assert_eq(_sounds(), [BossTriumph.FALLEN_SOUND], "the fall is heard at once")
	assert_eq(_beam(&"strength"), 0.0)
	_run(BossTriumph.BEAM_AFTER + 0.05)
	assert_signal_emitted(_triumph, "lit")
	await wait_seconds(BossTriumph.RISE_SECONDS + 0.1)
	assert_eq(_beam(&"rise"), 1.0, "up to the sky")
	assert_gt(_beam(&"strength"), 0.9)
	assert_gt(BossTriumph.BEAM_SIZE.y, 200.0)
	assert_between(BossTriumph.FADE_AFTER - BossTriumph.BEAM_AFTER, 4.0, 8.0, "some seconds of it")


func test_the_prize_comes_out_with_its_own_sound_and_flies_to_the_hero() -> void:
	watch_signals(_triumph)
	_run(BossTriumph.PRIZE_AFTER + 0.05)
	assert_signal_emitted(_triumph, "prized")
	assert_has(_sounds(), BossTriumph.PRIZE_SOUND)
	assert_eq(_triumph._things.size(), 3, "the sword and the two lights round it")
	assert_gt(_triumph._things[0].find_children("*", "MeshInstance3D", true, false).size(), 1)

	_run(BossTriumph.TAKE_AFTER - BossTriumph.PRIZE_AFTER)
	await wait_seconds(BossTriumph.FLIGHT_SECONDS + BossTriumph.FLIGHT_GAP * 2.0 + 0.3)
	assert_has(_sounds(), BossTriumph.TAKEN_SOUND)
	assert_true(
		_triumph._things.all(func(thing: Variant) -> bool: return not is_instance_valid(thing)),
		"all of it reached him"
	)


func test_every_sound_goes_through_the_effects() -> void:
	_run(BossTriumph.PRIZE_AFTER + 0.05)

	for player: AudioStreamPlayer in _triumph.find_children("*", "AudioStreamPlayer", true, false):
		assert_eq(player.bus, BossTriumph.BUS)


func test_it_goes_away_by_itself_and_gives_the_time_back() -> void:
	_run(0.05)
	assert_true(HitStop.is_stopped(), "the last blow in slow motion")
	await wait_seconds(0.8)
	assert_false(HitStop.is_stopped())
	assert_eq(Engine.time_scale, 1.0)
	_run(BossTriumph.LIFE_SECONDS)
	await wait_process_frames(2)
	assert_false(is_instance_valid(_triumph))


func test_a_win_without_a_prize_still_has_its_light() -> void:
	var bare: BossTriumph = BossTriumph.raise(self, Vector3.ZERO, _hero, [])

	autofree(bare)
	watch_signals(bare)

	for tick in ceili((BossTriumph.TAKE_AFTER + 0.2) * 30.0):
		bare._process(1.0 / 30.0)

	assert_signal_emitted(bare, "prized")
	assert_eq(bare._things.size(), 0)


func test_every_prize_weapon_can_be_shown() -> void:
	for item: StringName in BossPrizes.ITEMS:
		var shown: Node3D = autofree(_triumph._prize_of(item))
		var box: AABB = BossTriumph._box_of(shown.get_child(shown.get_child_count() - 1))

		assert_gt(shown.get_child_count(), 0, item)
		assert_gt(box.size.length(), 0.0, item)


func _run(seconds: float) -> void:
	for tick in ceili(seconds * 60.0):
		_triumph._process(1.0 / 60.0)


func _beam(what: StringName) -> float:
	var found: Variant = _triumph._beam.get_shader_parameter(what)

	return found if found != null else 0.0


func _sounds() -> Array:
	return _triumph.find_children("*", "AudioStreamPlayer", true, false).map(
		func(player: AudioStreamPlayer) -> AudioStream: return player.stream
	)
