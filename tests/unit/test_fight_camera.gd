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


## The creature right in front of the body (behind it on screen before) shows beside it, and the
## pair sits around the middle of the screen instead of the body at the left edge.
func test_the_fight_frames_the_pair_not_the_body() -> void:
	var calm_shoulder: float = _shoulder().spring_length
	var hunter: Node3D = add_child_autofree(Node3D.new())
	var body_on_screen: Vector2
	var hunter_on_screen: Vector2
	var width: float

	_combat.feel_fight(hunter)
	hunter.global_position = _player.global_position + Vector3(0.0, 0.0, -3.0)
	await wait_physics_frames(BLEND_FRAMES * 2)
	width = _camera.lens().get_viewport().get_visible_rect().size.x
	body_on_screen = _camera.lens().unproject_position(_camera.global_position)
	hunter_on_screen = _camera.lens().unproject_position(
		hunter.global_position + Vector3.UP * PlayerCamera.PIVOT_HEIGHT
	)

	assert_gt(_shoulder().spring_length, calm_shoulder + 0.3, "o ombro abre o que falta")
	# Half the body (0.3 m at the arm) plus half a wolf: about 3.5 % of the width apart.
	assert_gt(hunter_on_screen.x - body_on_screen.x, width * 0.035, "o bicho ao lado do boneco")
	assert_between(
		(body_on_screen.x + hunter_on_screen.x) * 0.5, width * 0.4, width * 0.6, "o par no meio"
	)


func test_a_wall_on_the_right_moves_the_camera_to_the_left_shoulder() -> void:
	var hunter: Node3D = add_child_autofree(Node3D.new())

	# Tall: with no floor under it the player falls during the wait.
	_post(Vector3(1.6, 0.0, 0.0), Vector3(0.4, 2000.0, 30.0))
	_combat.feel_fight(hunter)
	hunter.global_position = _player.global_position + Vector3(0.0, 0.0, -3.0)
	await wait_physics_frames(BLEND_FRAMES * 3)

	assert_lt(_side_of_lens(), -0.3, "a câmera vai para o ombro esquerdo")
	assert_gt(_body_to_hunter_on_screen(hunter), 0.0, "o bicho fica ao lado, não atrás")


## A buttress behind the right shoulder (town wall, 13/12): opening it would put the back arm into
## the buttress and pull the camera to the back of the head, so the left shoulder opens instead.
func test_a_post_behind_the_opened_shoulder_sends_it_left() -> void:
	var hunter: Node3D = add_child_autofree(Node3D.new())

	_post(Vector3(1.5, 0.0, 3.0), Vector3(0.4, 2000.0, 0.4))
	_combat.feel_fight(hunter)
	hunter.global_position = _player.global_position + Vector3(0.0, 0.0, -3.0)
	await wait_physics_frames(BLEND_FRAMES * 3)

	assert_lt(_side_of_lens(), -0.3, "a câmera vai para o ombro esquerdo")
	assert_gt(_arm().get_hit_length(), PlayerCamera.ARM_LENGTH, "the camera stays back")


## Walls on both sides: whichever shoulder it takes, the lens stays between them.
func test_walls_on_both_sides_keep_the_lens_between_them() -> void:
	var hunter: Node3D = add_child_autofree(Node3D.new())
	var start: Vector3 = _player.global_position

	_post(Vector3(1.0, 0.0, 0.0), Vector3(0.4, 2000.0, 30.0))
	_post(Vector3(-1.0, 0.0, 0.0), Vector3(0.4, 2000.0, 30.0))
	_combat.feel_fight(hunter)
	hunter.global_position = _player.global_position + Vector3(0.0, 0.0, -3.0)
	await wait_physics_frames(BLEND_FRAMES * 2)

	assert_between(_camera.lens().global_position.x - start.x, -0.8, 0.8, "between the walls")


func test_a_creature_already_beside_the_body_keeps_the_calm_shoulder() -> void:
	var calm_shoulder: float = _shoulder().spring_length
	var hunter: Node3D = add_child_autofree(Node3D.new())

	_combat.feel_fight(hunter)
	hunter.global_position = _player.global_position + Vector3(2.0, 0.0, -3.0)
	await wait_physics_frames(BLEND_FRAMES * 2)

	assert_almost_eq(_shoulder().spring_length, calm_shoulder, 0.01)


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


func _post(offset: Vector3, size: Vector3) -> void:
	var post: StaticBody3D = add_child_autofree(StaticBody3D.new())
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = size
	shape.shape = box
	post.add_child(shape)
	post.global_position = _player.global_position + offset


## Quanto a lente está à direita (positivo) ou à esquerda do pivô, no plano da câmera.
func _side_of_lens() -> float:
	return (_camera.lens().global_position - _camera.global_position).dot(_camera.global_basis.x)


## Distância na tela, em pixels, entre o boneco e o bicho (qualquer lado).
func _body_to_hunter_on_screen(hunter: Node3D) -> float:
	var lens: Camera3D = _camera.lens()
	var body: Vector2 = lens.unproject_position(_player.global_position + Vector3.UP)
	var them: Vector2 = lens.unproject_position(hunter.global_position + Vector3.UP)

	return absf(them.x - body.x) - lens.get_viewport().get_visible_rect().size.x * 0.035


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


func test_calm_and_held_framing_skip_pair_physics_queries() -> void:
	var before: int

	_camera.is_fighting = false
	_camera.lock_focus = _player.global_position + Vector3(0.0, 0.0, -3.0)
	before = _camera.pair_query_count()

	for _frame in 10:
		_camera._process(1.0 / 60.0)

	assert_eq(_camera.pair_query_count(), before, "fora de combate não consulta física")

	_camera.is_fighting = true
	_camera.hold_framing()
	before = _camera.pair_query_count()
	_camera._process(1.0 / 60.0)

	assert_eq(_camera.pair_query_count(), before, "com hold_framing não consulta física")


func test_a_creature_already_beside_the_body_skips_pair_physics_queries() -> void:
	var before: int

	_camera.is_fighting = true
	_camera.hunter_focus = _player.global_position + Vector3(2.0, 0.0, -3.0)
	before = _camera.pair_query_count()

	for _frame in 10:
		_camera._process(1.0 / 60.0)

	assert_eq(_camera.pair_query_count(), before, "ombro calmo já satisfaz PAIR_GAP")


func test_sight_globals_are_sent_only_when_body_or_target_moves() -> void:
	var before: int

	_camera.make_current()
	_camera._process(1.0 / 60.0)
	before = _camera.sight_write_count()

	for _frame in 10:
		_camera._process(1.0 / 60.0)

	assert_eq(_camera.sight_write_count(), before, "parado não reenvia globais")

	_camera.hunter_focus = _player.global_position + Vector3(0.0, 0.0, -4.0)
	_camera._process(1.0 / 60.0)

	assert_eq(_camera.sight_write_count(), before + 1, "só o alvo mudou")
