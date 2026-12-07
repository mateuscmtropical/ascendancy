extends GutTest
## A trava de mira: o botão do meio trava no bicho mais perto do meio da tela, o mouse empurrado
## troca para o do lado, a câmera vira sozinha para o alvo e a trava solta quando ele morre.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _player: PlayerController
var _lock: TargetLock
var _ahead: CreatureBody
var _right: CreatureBody


func before_each() -> void:
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_lock = _player.get_node("TargetLock")
	_ahead = _body(Vector3(0.0, 0.0, -8.0))
	_right = _body(Vector3(5.0, 0.0, -8.0))
	_body(Vector3(0.0, 0.0, 8.0))
	await wait_physics_frames(2)


func test_the_lock_takes_the_creature_in_the_middle_of_the_screen() -> void:
	_lock.toggle()

	assert_eq(_lock.target(), _ahead)
	assert_true(_ahead.is_marked(), "o triângulo dourado vai para ele")
	assert_eq(_sound().stream, TargetLock.LOCK_SOUND, "travar toca o som de travar")

	_lock.toggle()

	assert_null(_lock.target(), "o mesmo botão solta")
	assert_false(_ahead.is_marked())
	assert_eq(_sound().stream, TargetLock.RELEASE_SOUND, "soltar toca o som de soltar")


func test_pushing_the_mouse_moves_the_lock_and_the_camera_follows() -> void:
	var camera: PlayerCamera = _player.get_node("CameraYaw")

	_lock.toggle()
	_lock.push(Vector2(TargetLock.SWITCH_PIXELS * 0.5, 0.0))

	assert_eq(_lock.target(), _ahead, "empurrão curto não troca")

	_lock.push(Vector2(TargetLock.SWITCH_PIXELS, 0.0))

	assert_eq(_lock.target(), _right, "empurrão para a direita vai ao da direita")
	assert_false(_ahead.is_marked())
	assert_eq(_sound().stream, TargetLock.SWITCH_SOUND, "trocar toca o tique de troca")

	await wait_seconds(1.0)

	assert_lt(camera.global_rotation.y, -0.3, "a câmera virou para o alvo da direita")
	assert_gt(_player.lock_facing.x, 0.0, "o corpo parado olha para o alvo")


func test_the_lock_lets_go_when_the_target_dies() -> void:
	_lock.toggle()
	_ahead.vanish(func() -> void: pass)
	await wait_seconds(0.3)

	assert_null(_lock.target())
	assert_eq(_player.lock_facing, Vector3.ZERO)


func _body(spot: Vector3) -> CreatureBody:
	var body: CreatureBody = CreatureBody.new()

	body.build(Creature.Species.BOAR, false)
	add_child_autofree(body)
	body.global_position = spot

	return body


func _sound() -> AudioStreamPlayer:
	return _lock.find_children("*", "AudioStreamPlayer", false, false)[0]
