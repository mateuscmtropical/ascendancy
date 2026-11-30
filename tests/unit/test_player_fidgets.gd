extends GutTest
## Trejeitos do jogador pelo caminho de verdade (PlayerController → BodySway → CharacterModel):
## vêm depois de alguns segundos parado, saem na hora com a tecla e nunca em cima do voo.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
## Mais que a maior espera até o primeiro trejeito (4 s + 30%).
const STILL_SECONDS: float = 5.6

var _player: PlayerController


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)

	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)


func after_each() -> void:
	Input.action_release(&"move_forward")


func test_standing_still_fidgets_and_a_key_cancels_at_once() -> void:
	var gestures: IdleGestures

	await wait_seconds(STILL_SECONDS)
	gestures = _gestures()

	assert_false(gestures.is_resting(), "a gesture after a few seconds standing still")

	Input.action_press(&"move_forward")
	await wait_seconds(IdleGestures.RELEASE_SECONDS + 0.05)

	assert_eq(gestures.weight, 0.0, "released within RELEASE_SECONDS of the key")


func test_flying_off_from_a_standstill_never_fidgets() -> void:
	await wait_physics_frames(10)
	_player.set_flying(true)
	await wait_seconds(STILL_SECONDS)

	assert_true(_gestures().is_resting(), "hovering is not a rest pose")


func _gestures() -> IdleGestures:
	var model: CharacterModel = _player.get_node("CharacterModel")

	return model.body_accents().gestures
