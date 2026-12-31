extends GutTest
## Casting the starter spells (QuickCast): out in a tenth of a second or two, on the move and in the
## air, chained with the blows, the roll and the jump, and nothing spent when something cuts the
## hand short.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const MANA: Vitals.Pool = Vitals.Pool.MANA
const STEP: float = 1.0 / 60.0

var _player: PlayerController
var _cast: QuickCast
var _fighter: UnarmedFighter
var _caster: SpellCaster
var _wheel: SpellWheel
var _vitals: Vitals
var _dodge: PlayerDodge


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_cast = _player.get_node("QuickCast")
	_fighter = _player.get_node("UnarmedFighter")
	_caster = _player.get_node("SpellCaster")
	_wheel = _player.get_node("SpellWheel")
	_vitals = _player.get_node("Vitals")
	_dodge = _player.get_node("PlayerDodge")
	await wait_physics_frames(3)


func after_each() -> void:
	for action: StringName in [&"move_forward", QuickCast.ACTION]:
		Input.action_release(action)


func test_a_new_hero_knows_the_five_and_can_pay_for_them() -> void:
	assert_eq(_cast.spells.size(), 6)
	assert_false(
		_wheel.can_use(_player.get_node("EclipseSpell")), "the legendary one is not his yet"
	)

	for spell in _cast.spells.slice(0, 5):
		assert_true(_wheel.can_use(spell), "%s at level 1" % spell.name)
		assert_true(_wheel.spells.has(spell), "%s is in the wheel" % spell.name)
		assert_false(spell.numbers.title.is_empty())
		assert_not_null(spell.numbers.ramp)


func test_every_spell_has_its_clips_with_and_without_a_buckler() -> void:
	var player: AnimationPlayer = _player._model._animation_player

	for spell in _cast.spells:
		# The bow says its gestures itself (BowDance), and its hands have no empty version.
		if not spell.has_own_hands:
			assert_gt(
				spell.numbers.clips.size(), 1, "two gestures, so a chain does not repeat itself"
			)

		for clip in spell.numbers.clips + [spell.numbers.heavy_clip, spell.numbers.charge_clip]:
			assert_true(player.has_animation(clip), clip)

			if not spell.has_own_hands:
				assert_true(player.has_animation(clip + QuickCast.EMPTY_SUFFIX), clip + "_Free")


func test_the_spell_leaves_the_hand_at_its_time_and_costs_its_mana() -> void:
	watch_signals(_cast)
	_cast.ask()

	assert_signal_emitted(_cast, "cast_started", "it starts on the press")
	assert_true(_cast.is_winding_up())
	assert_eq(_vitals.value(MANA), 100.0, "nothing spent before it is out")

	await wait_physics_frames(_steps(_cast.picked.numbers.strike_seconds) + 1)

	assert_signal_emit_count(_cast, "cast_struck", 1)
	assert_almost_eq(_vitals.value(MANA), 100.0 - _cast.picked.numbers.mana, 0.5)


func test_the_feet_are_not_planted() -> void:
	Input.action_press(&"move_forward")
	await wait_physics_frames(20)

	var speed: float = _flat_speed()

	_cast.ask()
	await wait_physics_frames(4)

	assert_true(_caster.is_casting())
	assert_false(_caster.plants_feet())
	assert_gt(_flat_speed(), speed * 0.7, "he goes on running")


func test_the_charged_spells_still_plant_them() -> void:
	_wheel._charge(_player.get_node("FireballSpell"))
	await wait_physics_frames(2)

	assert_true(_caster.plants_feet())

	_wheel.cancel_cast()


func test_asked_twice_the_second_comes_right_after_the_first() -> void:
	var chain: float = _cast.picked.numbers.chain_seconds

	watch_signals(_cast)
	_cast.ask()
	await wait_physics_frames(_steps(chain) - 4)
	_cast.ask()

	assert_signal_emit_count(_cast, "cast_started", 1, "the hand is not back yet")

	await wait_physics_frames(6)

	assert_signal_emit_count(_cast, "cast_started", 2, "the press waited those few frames")


## Tapped again and again, the third is the big one: another gesture, the whole body in it.
func test_three_in_a_row_are_a_chain_and_the_last_is_the_big_one() -> void:
	var steps: Array[int] = []
	var heavy: Array[bool] = []

	_cast.cast_started.connect(
		func(spell: QuickSpell) -> void:
			steps.append(spell.step)
			heavy.append(spell.is_heavy())
	)

	for press in 4:
		_cast.ask()
		await wait_physics_frames(_steps(_cast.picked.numbers.heavy_chain_seconds) + 2)

	assert_eq(steps, [0, 1, 2, 0] as Array[int])
	assert_eq(heavy, [false, false, true, false] as Array[bool])


func test_a_chain_forgets_after_a_rest() -> void:
	_cast.ask()
	await wait_physics_frames(_steps(QuickCast.CHAIN_MEMORY + 0.3))
	_cast.ask()

	assert_eq(_cast.picked.step, 0)


func test_a_cast_comes_out_of_a_blow_that_already_struck() -> void:
	_fighter.request_attack(UnarmedFighter.Attack.PUNCH)

	while not _fighter._has_struck and _fighter.is_attacking():
		await wait_physics_frames(1)

	_cast.ask()

	assert_true(_cast.is_casting(), "the rest of the punch gives way")
	assert_false(_fighter.is_attacking())


func test_a_blow_asked_in_the_windup_waits_for_the_spell_and_then_comes() -> void:
	watch_signals(_cast)
	watch_signals(_fighter)
	_cast.pick(_cast.spells[2])
	_cast.ask()
	await wait_physics_frames(2)
	_fighter.request_attack(UnarmedFighter.Attack.PUNCH)

	assert_false(_fighter.is_attacking(), "the hand is still on its way")

	await wait_physics_frames(_steps(_cast.picked.numbers.strike_seconds) + 1)

	assert_signal_emit_count(_cast, "cast_struck", 1, "the spell was not lost")
	assert_true(_fighter.is_attacking(), "and the blow came with no second press")
	assert_false(_cast.is_casting(), "the body is the blow's")
	assert_false(_caster.is_casting())


func test_a_roll_before_it_leaves_the_hand_takes_it_away_for_free() -> void:
	watch_signals(_cast)
	_cast.pick(_cast.spells[2])
	_cast.ask()
	await wait_physics_frames(2)
	_dodge.start(Vector3.RIGHT)
	await wait_physics_frames(20)

	assert_signal_not_emitted(_cast, "cast_struck")
	assert_eq(_vitals.value(MANA), 100.0)
	assert_false(_cast.is_casting())
	assert_false(_fighter.is_casting, "blows are free again")


func test_after_it_left_the_hand_a_roll_takes_the_body_at_once() -> void:
	_cast.ask()
	await wait_physics_frames(_steps(_cast.picked.numbers.strike_seconds) + 1)

	assert_true(_cast.is_casting(), "the gesture still goes on")

	_dodge.start(Vector3.RIGHT)

	assert_false(_cast.is_casting())
	assert_true(_dodge.is_rolling())


func test_in_the_air_it_comes_out_and_holds_the_fall_a_few_times_only() -> void:
	_player.global_position.y = 30.0
	await wait_physics_frames(30)

	for index in QuickCast.AIR_HANGS + 1:
		_player.velocity.y = -8.0
		_cast._casting = _cast.picked
		_cast._strike()

		if index < QuickCast.AIR_HANGS:
			assert_almost_eq(_player.velocity.y, _cast.picked.numbers.air_lift, 0.01)
		else:
			assert_almost_eq(_player.velocity.y, -8.0, 0.01, "he comes down in the end")

	_cast.drop()


func test_a_tap_on_q_casts_the_last_one_picked() -> void:
	watch_signals(_cast)
	_cast.pick(_cast.spells[1])
	_wheel.press_wheel()
	_wheel.advance(SpellWheel.OPEN_HOLD_SECONDS * 0.4)
	_wheel.release_wheel()

	assert_false(_wheel.is_open)
	assert_signal_emitted_with_parameters(_cast, "cast_started", [_cast.spells[1]])


func test_holding_q_opens_the_wheel_and_casts_nothing() -> void:
	watch_signals(_cast)
	_wheel.press_wheel()
	_wheel.advance(SpellWheel.OPEN_HOLD_SECONDS)
	_wheel.release_wheel()

	assert_signal_not_emitted(_cast, "cast_started")


func test_the_click_on_its_slice_casts_it_at_once() -> void:
	var index: int = _wheel.spells.find(_cast.spells[2])

	watch_signals(_cast)
	_wheel.press_wheel()
	_wheel.advance(SpellWheel.OPEN_HOLD_SECONDS)
	_wheel.point(Vector2.UP.rotated(TAU * index / _wheel.spells.size()) * SpellWheel.AIM_REACH)
	_wheel.press_cast()

	assert_eq(_cast.picked, _cast.spells[2], "and the tap repeats it from now on")
	assert_signal_emitted_with_parameters(_cast, "cast_started", [_cast.spells[2]])
	assert_null(_wheel.charging_spell)


func test_with_no_mana_nothing_starts() -> void:
	watch_signals(_cast)
	_vitals.spend(MANA, _vitals.value(MANA))
	_cast.ask()

	assert_signal_not_emitted(_cast, "cast_started")


## Dois cliques rápidos seguidos: o primeiro já foi solto antes do disparo, e o segundo chega perto
## do fim do preparo — o primeiro nunca pode virar carga segurada por causa do segundo clique.
func test_rapid_clicks_during_windup_do_not_turn_a_tap_into_a_held_charge() -> void:
	var strike_frames: int = _steps(_cast.picked.numbers.strike_seconds)

	watch_signals(_cast)
	Input.action_press(QuickCast.ACTION)
	_cast.ask(QuickCast.ACTION)
	await wait_physics_frames(2)
	Input.action_release(QuickCast.ACTION)
	await wait_physics_frames(maxi(strike_frames - 4, 1))
	# Segundo clique rápido chega enquanto o primeiro ainda termina o preparo.
	Input.action_press(QuickCast.ACTION)
	_cast.ask(QuickCast.ACTION)
	await wait_physics_frames(4)
	Input.action_release(QuickCast.ACTION)

	assert_false(
		_cast.is_charging(),
		"primeiro clique já solto não entra em carga segurada só porque o segundo chegou"
	)
	assert_signal_emitted(_cast, "cast_struck")


func _flat_speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


func _steps(seconds: float) -> int:
	return ceili(seconds / STEP)
