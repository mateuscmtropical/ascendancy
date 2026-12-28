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
	var hunter: Node3D = add_child_autofree(Node3D.new())

	_combat.feel_fight(hunter)
	hunter.global_position = _player.global_position + Vector3(0.0, 0.0, -20.0)
	await wait_physics_frames(BLEND_FRAMES)

	assert_almost_eq(_camera.position.y, calm_height + PlayerCamera.FIGHT_RISE, 0.01)
	assert_almost_eq(_arm().spring_length, calm_arm + PlayerCamera.FIGHT_REACH, 0.01)
	assert_almost_eq(_camera.lens().rotation.x, -PlayerCamera.FIGHT_TILT, 0.01, "olha para baixo")


## Dono, 20/12: contra bandidos e goblins a câmera ficava diferente da dos javalis. Onde o bicho
## está, e qual é o mais perto, não mexe no ombro nem gira a lente.
func test_where_the_hunters_stand_does_not_move_the_camera() -> void:
	var calm_shoulder: float = _shoulder().spring_length
	var hunters: Array[Node3D] = [Node3D.new(), Node3D.new()]

	for hunter in hunters:
		add_child_autofree(hunter)
		hunter.global_position = _player.global_position + Vector3(0.0, 0.0, -2.0)
		_combat.feel_fight(hunter)

	await wait_physics_frames(BLEND_FRAMES)
	hunters[0].global_position += Vector3(-1.5, 0.0, 1.0)
	_combat.feel_fight(hunters[0])
	await wait_physics_frames(BLEND_FRAMES)

	assert_true(_camera.is_fighting)
	assert_almost_eq(_shoulder().spring_length, calm_shoulder, 0.001)
	assert_almost_eq(_camera.lens().rotation.y, 0.0, 0.001, "a lente não gira")
	assert_gt(_side_of_lens(), 0.0, "nem troca de ombro")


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


func test_entering_combat_keeps_the_fireball_on_the_current_sight() -> void:
	var ball: FireballSpell = _player.get_node("FireballSpell")
	var hunter: Node3D = add_child_autofree(Node3D.new())
	var height: float = _camera.position.y
	var pitch: float = _camera.lens().rotation.x

	ball.begin_charge()
	_combat.feel_fight(hunter)
	_camera.is_fighting = true
	_camera._process(PlayerCamera.FIGHT_BLEND_SECONDS)
	assert_eq(_camera.position.y, height)
	assert_eq(_camera.lens().rotation.x, pitch)

	ball.cancel()
	_camera._process(PlayerCamera.FIGHT_BLEND_SECONDS)
	assert_almost_eq(_camera.lens().rotation.x, -PlayerCamera.FIGHT_TILT, 0.01)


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


## Quanto a lente está à direita (positivo) ou à esquerda do pivô, no plano da câmera.
func _side_of_lens() -> float:
	return (_camera.lens().global_position - _camera.global_position).dot(_camera.global_basis.x)


func _arm() -> SpringArm3D:
	return _camera.get_node(^"CameraPitch/ShoulderArm/SpringArm3D")


func _shoulder() -> SpringArm3D:
	return _camera.get_node(^"CameraPitch/ShoulderArm")


func test_the_grass_opens_toward_the_nearest_hunter_without_a_lock() -> void:
	var hunter: Vector3 = Vector3(2.0, 0.0, -5.0)
	var target: Vector4 = PlayerCamera.sight_target_for(Vector3.INF, hunter)

	assert_eq(target.w, 1.0, "the line is on: the wolf hunting us does not vanish in the grass")
	assert_almost_eq(
		Vector3(target.x, target.y, target.z), hunter + Vector3.UP * 0.45, Vector3.ONE * 0.001
	)


func test_the_locked_target_wins_over_the_hunter_and_none_turns_the_line_off() -> void:
	var locked: Vector3 = Vector3(-3.0, 0.0, 4.0)
	var with_lock: Vector4 = PlayerCamera.sight_target_for(locked, Vector3(9.0, 0.0, 9.0))

	assert_almost_eq(with_lock.x, locked.x, 0.001)
	assert_eq(PlayerCamera.sight_target_for(Vector3.INF, Vector3.INF), Vector4.ZERO)
