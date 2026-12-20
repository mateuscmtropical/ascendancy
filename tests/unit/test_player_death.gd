extends GutTest
## The player's death and the way back: the body falls and nothing stands it up, the camera goes
## over it, the screen darkens before the body goes home and clears while it gets up in town.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const KILLING_ENERGY: float = 3000.0
const AWAY: Vector3 = Vector3(30.0, 0.0, 0.0)

var _player: PlayerController
var _combat: PlayerCombat
var _vitals: Vitals
var _model: CharacterModel
var _camera: PlayerCamera
var _defeat: DefeatScreen
var _home: Vector3


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_combat = _player.get_node("PlayerCombat")
	_vitals = _player.get_node("Vitals")
	_model = _player.get_node("CharacterModel")
	_camera = _player.get_node("CameraYaw")
	_defeat = _combat.get_node("DefeatScreen")
	_home = _player.global_position
	_player.global_position += AWAY
	await wait_physics_frames(2)


func test_the_fall_keeps_the_body_when_the_blow_under_way_is_cut() -> void:
	var fighter: UnarmedFighter = _player.get_node("UnarmedFighter")

	fighter.request_attack(UnarmedFighter.Attack.PUNCH)
	await wait_physics_frames(3)
	_kill()
	await wait_physics_frames(10)

	assert_false(fighter.is_attacking())
	assert_eq(
		_model.current_animation(), PlayerCombat.FALL_ANIMATION, "the stance did not stand it"
	)


func test_the_shield_raised_at_death_is_down_after_it() -> void:
	var fighter: UnarmedFighter = _player.get_node("UnarmedFighter")

	fighter.set_blocking(true)
	_vitals.take_damage(9999.0)

	assert_false(fighter.is_blocking(), "its release would come with the input off")


func test_nothing_else_plays_on_a_held_body() -> void:
	_kill()
	_model.play_animation(&"ual1/Idle")
	_model.play_animation_then(&"ual1/Jump_Land", &"ual1/Idle")
	_model.settle_into(&"ual1/Idle", 0.1, 0.0)

	assert_eq(_model.current_animation(), PlayerCombat.FALL_ANIMATION)


func test_the_camera_slides_over_the_fallen_body_and_back_in_town() -> void:
	var back: Vector3 = -_model.global_basis.z * PlayerCombat.FALLEN_BACK

	_kill()
	await wait_seconds(PlayerCombat.CAMERA_SLIDE_SECONDS + 0.2)

	assert_almost_eq(_camera.position.x, back.x, 0.01)
	assert_almost_eq(_camera.position.z, back.z, 0.01)

	await wait_seconds(PlayerCombat.RESPAWN_SECONDS)

	assert_almost_eq(Vector2(_camera.position.x, _camera.position.z).length(), 0.0, 0.01)


func test_the_screen_is_black_when_the_body_goes_home_and_clears_as_it_gets_up() -> void:
	_kill()

	assert_false(_player.is_input_enabled, "fallen")
	assert_eq(_defeat.darkness(), 0.0, "the fall is seen first")

	await wait_seconds(PlayerCombat.RESPAWN_SECONDS - 0.2)

	assert_almost_eq(_defeat.darkness(), 1.0, 0.01, "black before the body moves")
	assert_almost_eq(_player.global_position.x, (_home + AWAY).x, 1.0, "still where it fell")

	await wait_seconds(0.4)

	assert_almost_eq(_player.global_position.x, _home.x, 0.5)
	assert_eq(_vitals.value(Vitals.Pool.HEALTH), _vitals.maximum(Vitals.Pool.HEALTH))
	assert_eq(_model.current_animation(), PlayerCombat.RISE_ANIMATION)
	assert_false(_player.is_input_enabled, "getting up")

	await wait_seconds(_model.animation_length(PlayerCombat.RISE_ANIMATION) + 0.2)

	assert_true(_player.is_input_enabled)
	assert_false(_model.is_held)
	assert_eq(_defeat.darkness(), 0.0)


func test_the_words_come_only_over_a_dimmed_picture_and_go_before_the_black() -> void:
	var words_full: float = (
		PlayerCombat.DARKEN_SECONDS + DefeatScreen.DIM_SECONDS + DefeatScreen.WORDS_IN_SECONDS + 0.1
	)

	_kill()
	await wait_seconds(PlayerCombat.DARKEN_SECONDS + DefeatScreen.DIM_SECONDS * 0.5)

	assert_lt(_defeat.words_shown(), 0.05, "no words while the world is still dimming")

	await wait_seconds(words_full - PlayerCombat.DARKEN_SECONDS - DefeatScreen.DIM_SECONDS * 0.5)

	assert_almost_eq(_defeat.words_shown(), 1.0, 0.01)
	assert_almost_eq(_defeat.darkness(), DefeatScreen.DIM_ALPHA, 0.01, "the body still shows")

	await wait_seconds(PlayerCombat.RESPAWN_SECONDS - 0.2 - words_full)

	assert_eq(_defeat.words_shown(), 0.0, "gone before the town shows")


func test_the_black_comes_before_the_body_goes_home() -> void:
	assert_lt(
		PlayerCombat.DARKEN_SECONDS + DefeatScreen.DARK_BY_SECONDS,
		PlayerCombat.RESPAWN_SECONDS - 0.2,
		"the dark steps fit inside the pinned respawn time"
	)


func test_the_camera_looks_at_the_body_from_its_side_and_back_in_town() -> void:
	var pitch_before: float = _camera.pitch()
	var yaw_before: float = _camera.rotation.y

	_kill()
	await wait_seconds(PlayerCombat.FALLEN_LOOK_SECONDS + 0.2)

	assert_almost_eq(_camera.pitch(), PlayerCombat.FALLEN_LOOK_PITCH, 0.01)
	assert_almost_eq(_camera.lift, PlayerCombat.FALLEN_LOOK_LIFT, 0.01)
	assert_almost_eq(_camera.pull_in, PlayerCombat.FALLEN_LOOK_CLOSER, 0.01, "up close")
	assert_almost_eq(_camera.rotation.y, yaw_before + PlayerCombat.FALLEN_LOOK_YAW, 0.01, "side on")

	await wait_seconds(PlayerCombat.RESPAWN_SECONDS - PlayerCombat.FALLEN_LOOK_SECONDS)

	assert_almost_eq(_camera.pitch(), pitch_before, 0.01)
	assert_almost_eq(_camera.rotation.y, yaw_before, 0.01)
	assert_almost_eq(_camera.lift, 0.0, 0.01)


## Caindo com a vista no céu (a magia do dragão), acordar assim punha a câmera dentro do capim.
func test_falling_while_looking_at_the_sky_does_not_wake_looking_up() -> void:
	_camera.look_toward(_camera.global_position + Vector3(0.0, 50.0, -50.0), 0.44)
	assert_gt(_camera.pitch(), 0.3)
	_kill()
	await _wait_until_up()

	assert_lt(_camera.pitch(), 0.05)


func test_the_killing_blow_slows_the_world_and_tolls() -> void:
	_kill()

	assert_almost_eq(Engine.time_scale, PlayerCombat.KILL_SLOW_SCALE, 0.001)
	assert_true(_defeat.is_toll_ringing())

	await wait_seconds(PlayerCombat.KILL_SLOW_SECONDS + 0.3)

	assert_eq(Engine.time_scale, 1.0, "the slow motion ends by itself")


func test_creatures_leave_the_fallen_body_until_it_is_up() -> void:
	assert_false(PlayerCombat.is_fallen(_player))

	_kill()

	assert_true(PlayerCombat.is_fallen(_player))

	await wait_seconds(
		PlayerCombat.RESPAWN_SECONDS + _model.animation_length(PlayerCombat.RISE_ANIMATION) + 0.2
	)

	assert_false(PlayerCombat.is_fallen(_player))


func test_the_wake_line_says_town_square_only_when_home_is_in_a_safe_town() -> void:
	assert_eq(_combat.woke_line(), PlayerCombat.WOKE_OUTSIDE)

	_combat.towns = [TownZone.new(Rect2(_home.x - 3.0, _home.z - 3.0, 6.0, 6.0))]

	assert_eq(_combat.woke_line(), PlayerCombat.WOKE_IN_TOWN)


func test_the_fall_leaves_every_coin_where_the_body_lies() -> void:
	var inventory: Inventory = _player.get_node("Inventory")
	var coins: int = inventory.coins
	var fell_at: Vector3 = _player.global_position

	_kill()
	await wait_physics_frames(2)

	assert_eq(inventory.coins, coins - floori(coins * CoinStain.DROPPED_COIN_SHARE))
	assert_eq(_combat.dropped_coins(), floori(coins * CoinStain.DROPPED_COIN_SHARE))
	assert_string_contains(_combat.woke_line(), "Your %d coins lie where you fell" % coins)

	await _wait_until_up()

	assert_eq(inventory.coins, 0, "waking far away does not bring them back")

	_player.global_position = fell_at
	await wait_physics_frames(3)

	assert_eq(inventory.coins, coins, "walking back to the spot takes them back")
	assert_eq(_combat.dropped_coins(), 0)


func test_falling_again_before_taking_them_back_loses_the_first_coins() -> void:
	var inventory: Inventory = _player.get_node("Inventory")
	var coins: int = inventory.coins

	_kill()
	await _wait_until_up()
	inventory.add_coins(7)
	# Somewhere else than the first stain (walking over it would take those coins back).
	_player.global_position += AWAY * 2.0
	await wait_physics_frames(2)
	_kill()
	await wait_physics_frames(2)

	assert_eq(_combat.dropped_coins(), 7, "only the new stain is left; the %d are gone" % coins)


func test_the_hero_wakes_in_the_last_safe_town_he_walked_into() -> void:
	var gate: Vector3 = _home + Vector3(60.0, 0.0, 0.0)

	_combat.towns = [TownZone.new(Rect2(gate.x, gate.z - 5.0, 10.0, 10.0))]
	_player.global_position = gate + Vector3(1.0, 0.5, 0.0)
	await wait_physics_frames(2)
	_player.global_position = _home + AWAY
	await wait_physics_frames(2)
	_kill()
	await wait_seconds(PlayerCombat.RESPAWN_SECONDS + 0.2)

	assert_almost_eq(_player.global_position.x, gate.x + 1.0, 0.5, "woke at that town's edge")
	assert_string_contains(_combat.woke_line(), PlayerCombat.WOKE_AT_GATE)


## Waits through the fall and the getting up (the body is the player's again).
func _wait_until_up() -> void:
	await wait_seconds(PlayerCombat.RESPAWN_SECONDS)

	for step in 60:
		if not PlayerCombat.is_fallen(_player):
			return

		await wait_physics_frames(5)


func after_each() -> void:
	HitStop.release()


func _kill() -> void:
	var front: Vector3 = _player.global_position + _model.global_basis.z * 0.4 + Vector3.UP

	_combat.take_world_impact(
		Impact.new(front, -_model.global_basis.z, 1.2, KILLING_ENERGY), autofree(Node3D.new())
	)
