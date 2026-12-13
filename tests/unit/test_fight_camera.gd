extends GutTest
## Em combate a câmera sobe, afasta e inclina para baixo, para o bicho baixo na frente do boneco
## aparecer por cima do ombro (F04 da comparação com Elden Ring e Dark Souls 3); fora dele volta.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const BLEND_FRAMES: int = 60

var _player: PlayerController
var _camera: PlayerCamera
var _combat: PlayerCombat


func before_each() -> void:
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_camera = _player.get_node(^"CameraYaw")
	_combat = _player.get_node(^"PlayerCombat")
	await wait_physics_frames(3)


func test_a_hunted_player_gets_a_higher_farther_camera_looking_down() -> void:
	var calm_height: float = _camera.position.y
	var calm_arm: float = _arm().spring_length
	var calm_shoulder: float = _shoulder().spring_length
	var hunter: Node3D = add_child_autofree(Node3D.new())

	_combat.feel_fight(hunter)
	await wait_physics_frames(BLEND_FRAMES)

	assert_almost_eq(_camera.position.y, calm_height + PlayerCamera.FIGHT_RISE, 0.01)
	assert_almost_eq(_arm().spring_length, calm_arm + PlayerCamera.FIGHT_REACH, 0.01)
	assert_almost_eq(_camera.lens().rotation.x, -PlayerCamera.FIGHT_TILT, 0.01, "olha para baixo")
	assert_almost_eq(
		_shoulder().spring_length,
		calm_shoulder + PlayerCamera.FIGHT_SHOULDER,
		0.01,
		"o ombro abre: o bicho de frente aparece ao lado do boneco, não atrás dele"
	)


func test_the_camera_moves_there_smoothly_and_comes_back() -> void:
	var calm_height: float = _camera.position.y

	_camera.is_fighting = true
	_camera._process(PlayerCamera.FIGHT_BLEND_SECONDS * 0.5)

	assert_between(_camera.position.y, calm_height + 0.1, calm_height + 0.4, "a meio caminho")

	_camera.is_fighting = false
	_camera._process(PlayerCamera.FIGHT_BLEND_SECONDS)

	assert_almost_eq(_camera.position.y, calm_height, 0.001, "de volta")
	assert_almost_eq(_camera.lens().rotation.x, 0.0, 0.001)
	assert_almost_eq(_shoulder().spring_length, 0.35, 0.001, "o ombro volta")


func test_the_fight_does_not_push_the_camera_under_the_ground_looking_up() -> void:
	var pitch: float = 0.8

	assert_eq(
		PlayerCamera.arm_length_for(pitch, PlayerCamera.ARM_LENGTH + PlayerCamera.FIGHT_REACH),
		PlayerCamera.arm_length_for(pitch),
		"olhando para cima o braço continua no limite de antes"
	)
	assert_eq(
		PlayerCamera.arm_length_for(-0.3, PlayerCamera.ARM_LENGTH + PlayerCamera.FIGHT_REACH),
		PlayerCamera.ARM_LENGTH + PlayerCamera.FIGHT_REACH
	)


func _arm() -> SpringArm3D:
	return _camera.get_node(^"CameraPitch/ShoulderArm/SpringArm3D")


func _shoulder() -> SpringArm3D:
	return _camera.get_node(^"CameraPitch/ShoulderArm")
