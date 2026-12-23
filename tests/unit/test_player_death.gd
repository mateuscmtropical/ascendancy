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


func _kill() -> void:
	var front: Vector3 = _player.global_position + _model.global_basis.z * 0.4 + Vector3.UP

	_combat.take_world_impact(
		Impact.new(front, -_model.global_basis.z, 1.2, KILLING_ENERGY), autofree(Node3D.new())
	)
