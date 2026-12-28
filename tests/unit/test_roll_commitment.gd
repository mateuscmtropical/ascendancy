extends GutTest
## A blow is a commitment: the roll leaves it only in its first instants or after the strike; asked
## in between, it waits and comes out when the blow lets go.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const STEP: float = 1.0 / 60.0
const SLASH: UnarmedFighter.Attack = UnarmedFighter.Attack.SLASH
const DIAGONAL: UnarmedFighter.Move = UnarmedFighter.Move.SLASH_DIAGONAL

var _player: PlayerController
var _fighter: UnarmedFighter
var _dodge: PlayerDodge
var _vitals: Vitals
var _strikes: Array[UnarmedFighter.Move] = []


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_fighter = _player.get_node("UnarmedFighter")
	_dodge = _player.get_node("PlayerDodge")
	_vitals = _player.get_node("Vitals")
	_strikes.clear()
	_fighter.strike_reached.connect(_strikes.append)
	(_player.get_node("PlayerCombat") as PlayerCombat).feel_fight(self)
	# The body owns the fighter's clock only while it runs: here the test advances it by hand.
	await wait_physics_frames(3)
	_player.set_physics_process(false)


func after_each() -> void:
	HitStop.release()
	Engine.time_scale = 1.0


# What stays as it was.


func test_a_roll_with_no_blow_under_way_starts_at_once() -> void:
	_dodge.start(Vector3.RIGHT)

	assert_true(_dodge.is_rolling())


func test_an_early_press_expires_before_the_roll_ends() -> void:
	_dodge.start(Vector3.RIGHT)
	_fighter.request_attack(SLASH)

	assert_false(_fighter.is_attacking(), "nothing plays over the roll")

	await wait_seconds(PlayerDodge.ROLL_SECONDS + 0.2)

	assert_false(_dodge.is_rolling())
	assert_false(_fighter.is_attacking())


func test_a_blow_asked_in_a_roll_that_ends_in_the_air_is_dropped() -> void:
	_dodge.start(Vector3.RIGHT)
	_fighter.request_attack(SLASH)
	_player.global_position.y += 30.0

	await wait_seconds(PlayerDodge.ROLL_SECONDS + 0.1)

	assert_false(_dodge.is_rolling())
	assert_false(_fighter.is_attacking())


func test_a_cancel_in_a_roll_drops_the_blow_that_waited() -> void:
	_dodge.start(Vector3.RIGHT)
	_fighter.request_attack(SLASH)
	_fighter.cancel()

	await wait_seconds(PlayerDodge.ROLL_SECONDS + 0.1)

	assert_false(_fighter.is_attacking())


func test_a_roll_in_the_first_instants_of_a_blow_cancels_it() -> void:
	_fighter.request_attack(SLASH)
	_fighter.advance(_fighter.windows.heavy_recovery_seconds * 0.5)
	_dodge.start(Vector3.RIGHT)

	assert_true(_dodge.is_rolling())
	assert_false(_fighter.is_attacking(), "the blow was given up")
	assert_eq(_strikes, [], "and never lands")


func test_a_roll_after_the_strike_cancels_the_recovery() -> void:
	_fighter.request_attack(SLASH)
	_fighter.advance(_unlock_seconds() + STEP)
	_dodge.start(Vector3.RIGHT)

	assert_eq(_strikes, [DIAGONAL], "the blow had landed")
	assert_true(_dodge.is_rolling())
	assert_false(_fighter.is_attacking())


# The commitment.


func test_a_roll_asked_in_the_middle_of_a_blow_waits_for_the_strike() -> void:
	_fighter.request_attack(SLASH)
	_fighter.advance(0.22)
	_dodge.start(Vector3.RIGHT)

	assert_false(_dodge.is_rolling(), "the blow holds the body")
	assert_true(_fighter.is_attacking())
	assert_almost_eq(
		_vitals.value(Vitals.Pool.STAMINA), 100.0 - _slash_cost(), 0.01, "not paid yet"
	)

	_run(2.0 * STEP)

	assert_eq(_strikes, [], "before contact")
	assert_false(_dodge.is_rolling(), "still inside the commitment")

	_run(3.0 * STEP)
	assert_eq(_strikes, [DIAGONAL], "the blow landed")

	assert_true(_dodge.is_rolling(), "the roll asked earlier comes out by itself")
	assert_false(_fighter.is_attacking())
	assert_almost_eq(
		_vitals.value(Vitals.Pool.STAMINA),
		100.0 - _slash_cost() - PlayerDodge.STAMINA_COST,
		1.0,
		"paid when it starts"
	)


func test_the_waiting_roll_comes_out_only_once() -> void:
	_fighter.request_attack(SLASH)
	_fighter.advance(0.22)
	_dodge.start(Vector3.RIGHT)
	_run(_unlock_seconds() + PlayerDodge.ROLL_SECONDS + 0.5)

	assert_false(_dodge.is_rolling(), "one roll, then the body is free")


func test_every_blow_has_its_commitment_inside_the_clip() -> void:
	for move: UnarmedFighter.Move in UnarmedFighter.STRIKE_SECONDS_BY_MOVE:
		var unlock: float = (
			UnarmedFighter.STRIKE_SECONDS_BY_MOVE[move] + _fighter.windows.heavy_recovery_seconds
		)

		assert_gt(
			UnarmedFighter.STRIKE_SECONDS_BY_MOVE[move], _fighter.windows.heavy_recovery_seconds
		)
		assert_lt(unlock, UnarmedFighter.LENGTH_SECONDS_BY_MOVE[move], "freed before the clip ends")


func _unlock_seconds() -> float:
	return UnarmedFighter.STRIKE_SECONDS_BY_MOVE[DIAGONAL] + _fighter.windows.heavy_recovery_seconds


func _slash_cost() -> float:
	return UnarmedFighter.STAMINA_BY_MOVE[DIAGONAL]


func _run(seconds: float) -> void:
	for step in ceili(seconds / STEP):
		_fighter.advance(STEP)
		_dodge._physics_process(STEP)


func test_dash_waits_during_hitstop_but_does_not_spend_twice() -> void:
	_fighter.request_attack(SLASH)
	_fighter.advance(0.28)
	HitFreeze.hold(_player, _player._model._animation_player, 65)
	_dodge.start(Vector3.RIGHT)
	_dodge._physics_process(0.05)
	assert_false(_dodge.is_rolling())
	var timer: SceneTreeTimer = _player.get_meta(HitFreeze.HOLD)
	timer.timeout.emit()
	_dodge._physics_process(0.02)
	assert_true(_dodge.is_rolling())
	assert_false(_fighter.is_attacking())
	assert_almost_eq(
		_vitals.value(Vitals.Pool.STAMINA), 100.0 - _slash_cost() - PlayerDodge.STAMINA_COST, 0.01
	)


func test_jump_expires_even_while_the_pose_is_held() -> void:
	HitFreeze.hold(_player, _player._model._animation_player, 140)
	_dodge._jump_left = _fighter.windows.buffer_seconds()
	_dodge._physics_process(0.119)
	assert_false(_dodge.take_jump())
	_dodge._physics_process(0.002)
	var timer: SceneTreeTimer = _player.get_meta(HitFreeze.HOLD)
	timer.timeout.emit()
	assert_false(_dodge.take_jump())


func test_dash_at_the_last_live_tick_starts_as_soon_as_heavy_recovery_opens() -> void:
	_heavy_recovery_in(6.5 * STEP)
	watch_signals(_dodge)
	_dodge.start(Vector3.RIGHT)
	for tick in 6:
		_tick_in_scene_order()
	assert_false(_dodge.is_rolling(), "100 ms: the heavy attack is still committed")
	_tick_in_scene_order()
	assert_true(_dodge.is_rolling(), "116.7 ms: recovery opens while the request is live")
	assert_false(_fighter.is_attacking())
	assert_signal_emit_count(_dodge, "rolled", 1)


func test_dash_does_not_start_if_heavy_recovery_opens_after_120_ms() -> void:
	_heavy_recovery_in(7.5 * STEP)
	watch_signals(_dodge)
	_dodge.start(Vector3.RIGHT)
	for tick in 9:
		_tick_in_scene_order()
	assert_true(_fighter.windows.can_cancel_into_dash(_fighter), "window eventually opened")
	assert_false(_dodge.is_rolling(), "a 133.3 ms old request cannot start")
	assert_signal_not_emitted(_dodge, "rolled")


func _heavy_recovery_in(seconds: float) -> void:
	assert_true(_player.is_on_floor())
	assert_lt(_dodge.process_physics_priority, _player.process_physics_priority)
	_fighter.is_slash_held = true
	_fighter.request_attack(SLASH)
	_fighter.advance(UnarmedFighter.HEAVY_HOLD_SECONDS + 0.01)
	_fighter.is_slash_held = false
	var move := _fighter.current_move()
	assert_has(FighterMoves.HEAVY_MOVES, move)
	var pace := _fighter.animation_speed_of(move)
	var unlock := MoveTimes.STRIKE_SECONDS_BY_MOVE[move] + _fighter.windows.heavy_recovery_seconds
	_fighter.advance((unlock - _fighter.move_seconds()) / pace - seconds)
	assert_false(_fighter.windows.can_cancel_into_dash(_fighter))


func _tick_in_scene_order() -> void:
	_dodge._physics_process(STEP)
	if not _dodge.is_rolling():
		_player._physics_process(STEP)


## Real scene-tree scheduling and the bound input action, rather than calling start().
func test_a_tap_before_heavy_recovery_is_delivered_by_the_live_physics_tree(
	action: StringName = use_parameters([PlayerDodge.ACTION, &"jump"])
) -> void:
	await get_tree().physics_frame
	_heavy_recovery_in(7.5 * STEP)
	watch_signals(_dodge)
	_player.set_physics_process(true)
	Input.action_press(action)
	await get_tree().physics_frame
	Input.action_release(action)
	for tick in 6:
		await get_tree().physics_frame
	assert_true(_fighter.is_attacking(), "the heavy recovery has not opened")
	await get_tree().physics_frame
	assert_false(_fighter.is_attacking(), "the tap is still within its 120 ms window")
	if action == PlayerDodge.ACTION:
		assert_true(_dodge.is_rolling())
		assert_signal_emit_count(_dodge, "rolled", 1)
	else:
		assert_gt(_player.velocity.y, 0.0, "a real takeoff on the opening frame")
		assert_false(_dodge.take_jump(), "the same tap cannot jump twice")
