extends GutTest

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _player: PlayerController
var _wheel: SpellWheel


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_wheel = _player.get_node("SpellWheel")


func test_a_tap_on_the_key_never_opens_the_wheel() -> void:
	_wheel.press_wheel()
	_wheel.advance(SpellWheel.OPEN_HOLD_SECONDS / 2.0)
	_wheel.release_wheel()

	assert_false(_wheel.is_open, "a short tap stays the interact key")


func test_pointing_lights_the_spell_on_that_side() -> void:
	_open_wheel()
	_wheel.point(Vector2(0, -SpellWheel.AIM_REACH))

	assert_eq(_wheel.selected_index, 0, "up is the first spell")

	_wheel.point(Vector2(0, SpellWheel.AIM_REACH * 2.0))

	assert_eq(_wheel.selected_index, 1, "down is the second")

	_wheel.point(Vector2(0, -SpellWheel.AIM_REACH))

	assert_eq(_wheel.selected_index, -1, "back in the middle lights nothing")


func test_click_picks_and_charges_release_fires() -> void:
	var cleave: CleaveSpell = _player.get_node("CleaveSpell")

	watch_signals(cleave)
	_open_wheel()
	_wheel.point(Vector2(0, SpellWheel.AIM_REACH))
	_wheel.press_cast()

	assert_false(_wheel.is_open, "the wheel closes on the click")
	assert_true(cleave.is_charging)

	cleave.charge_seconds = CleaveSpell.FULL_CHARGE_SECONDS * 3.0
	await wait_physics_frames(2)

	assert_true(cleave.is_charging, "a full charge held waits for the release")

	_wheel.release_cast()

	assert_false(cleave.is_charging)
	assert_signal_emitted(cleave, "released")


func test_letting_go_of_the_key_without_a_click_cancels() -> void:
	var explosion: ExplosionSpell = _player.get_node("ExplosionSpell")

	watch_signals(explosion)
	_open_wheel()
	_wheel.point(Vector2(0, -SpellWheel.AIM_REACH))
	_wheel.release_wheel()

	assert_false(_wheel.is_open)
	assert_null(_wheel.charging_spell)
	assert_signal_not_emitted(explosion, "charge_started")


func _open_wheel() -> void:
	_wheel.press_wheel()
	_wheel.advance(SpellWheel.OPEN_HOLD_SECONDS)

	assert_true(_wheel.is_open)


func test_keeping_the_key_down_after_the_click_does_not_reopen_the_wheel() -> void:
	_open_wheel()
	_wheel.point(Vector2(0, -SpellWheel.AIM_REACH))
	_wheel.press_cast()
	await wait_process_frames(3)

	assert_false(_wheel.is_open)
	assert_not_null(_wheel.charging_spell)
	_wheel.release_cast()
