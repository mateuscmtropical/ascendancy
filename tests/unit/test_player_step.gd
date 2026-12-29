extends GutTest
## O jogador passa andando por tudo o que fica abaixo do joelho (dono, 28/12), de frente, de lado e
## saindo do lugar encostado; para em degrau alto ou parede, não sobe em gente, desce o degrau
## pisando, e a tela não dá tranco.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const STEP_EDGE_X: float = 0.6
const TICK: float = 1.0 / 60.0
const WALK: float = 1.6
const RUN: float = 5.2
## Alturas de degrau, do meio-fio à do joelho; 0,24 é o do trono do cavaleiro.
const HEIGHTS: Array[float] = [0.1, 0.24, 0.35, 0.45, 0.54]


func test_climbs_low_step() -> void:
	var player: PlayerController = _player_before_step(0.13)
	var has_climbed: bool = player.climb_step(Vector3(0.5, 0.0, 0.0))

	assert_true(has_climbed)
	assert_almost_eq(player.global_position.y, 0.13, 0.02)


func test_stops_at_tall_step() -> void:
	var player: PlayerController = _player_before_step(0.6)
	var has_climbed: bool = player.climb_step(Vector3(0.5, 0.0, 0.0))

	assert_false(has_climbed)
	assert_almost_eq(player.global_position.y, 0.0, 0.001)


func test_ignores_open_ground() -> void:
	var player: PlayerController = _player_before_step(0.13)
	var has_climbed: bool = player.climb_step(Vector3(0.0, 0.0, 0.5))

	assert_false(has_climbed)


func test_the_step_goes_up_to_the_knee() -> void:
	var player: PlayerController = _player_before_step(0.13)
	var skeleton: Skeleton3D = player.find_children("*", "Skeleton3D", true, false)[0]
	var knee: float = (
		(skeleton.global_transform * skeleton.get_bone_global_rest(skeleton.find_bone("calf_l")))
		. origin
		. y
	)

	gut.p("knee at %.3f m" % knee)
	assert_between(knee - StepClimber.STEP_HEIGHT, 0.0, 0.06, "just under the knee")


func test_every_step_below_the_knee_is_walked_up(height: float = use_parameters(HEIGHTS)) -> void:
	for speed: float in [0.6, WALK, RUN]:
		for angle: float in [0.0, 30.0, 55.0]:
			var player: PlayerController = _player_before_step(height)
			var way: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(angle))

			await wait_physics_frames(1)
			_walk(player, way * speed, 1.6 / speed)
			assert_almost_eq(
				player.global_position.y, height, 0.03, "%.2f m/s, %d degrees" % [speed, angle]
			)
			assert_gt(player.global_position.x, STEP_EDGE_X)
			player.free()


## Escada do trono do cavaleiro: 6 degraus de 0,24 em 0,75.
func test_a_flight_of_stairs_is_walked_up_and_down_without_leaving_the_ground() -> void:
	var player: PlayerController = _player_before_step(0.24)
	var worst: float = 0.0

	for step in range(1, 6):
		add_child_autofree(
			_box(
				Vector3(8.0 - step * 0.75, 0.24, 4.0),
				Vector3(STEP_EDGE_X + 4.0 + step * 0.375, 0.24 * step + 0.12, 0.0)
			)
		)

	await wait_physics_frames(1)
	_walk(player, Vector3.RIGHT * RUN, 1.0)
	assert_almost_eq(player.global_position.y, 1.44, 0.03, "at the top")

	for tick in 75:
		_walk(player, Vector3.LEFT * RUN, TICK)
		worst = maxf(worst, 0.0 if player.is_on_floor() else 1.0)

	assert_almost_eq(player.global_position.y, 0.0, 0.03, "and down again")
	assert_eq(worst, 0.0, "on his feet the whole way")


func test_he_does_not_climb_people() -> void:
	var player: PlayerController = _player_before_step(0.01)
	var other: CharacterBody3D = CharacterBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()

	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(1.0, 0.4, 1.0)
	other.add_child(shape)
	other.position = Vector3(0.0, 0.2, -0.85)
	add_child_autofree(other)
	await wait_physics_frames(1)

	assert_false(player.climb_step(Vector3(0.0, 0.0, -0.3)))


func test_a_steep_slope_is_still_a_wall() -> void:
	var player: PlayerController = _player_before_step(0.01)
	var slope: StaticBody3D = _box(Vector3(6.0, 6.0, 6.0), Vector3.ZERO)

	slope.rotation.x = deg_to_rad(60.0)
	slope.position = Vector3(0.0, -0.2, -4.6)
	add_child_autofree(slope)
	await wait_physics_frames(1)
	_walk(player, Vector3.FORWARD * RUN, 2.0)

	assert_lt(player.global_position.y, 0.6)


## O corpo pula para cima do degrau num quadro; o modelo e a câmera, não.
func test_what_is_seen_goes_up_softly() -> void:
	var player: PlayerController = _player_before_step(0.4)
	var model: Node3D = player.get_node(^"CharacterModel")
	var pivot: Node3D = player.get_node(^"CameraYaw/CameraPitch")
	var eyes: float = pivot.global_position.y
	var last: float = 0.0
	var jerk: float = 0.0

	await wait_physics_frames(1)
	assert_true(player.climb_step(Vector3(0.1, 0.0, 0.0)))

	for tick in 60:
		player._process(TICK)
		jerk = maxf(jerk, model.global_position.y - last)
		last = model.global_position.y

		if tick == 0:
			assert_lt(pivot.global_position.y - eyes, 0.12, "the view does not jump")

	assert_lt(jerk, 0.12, "no jump of the body")
	assert_almost_eq(model.global_position.y, player.global_position.y, 0.01, "and it gets there")
	assert_almost_eq(pivot.global_position.y - eyes, player.global_position.y, 0.01)


## O passo do jogo (PlayerController._walk) sem o teclado.
func _walk(player: PlayerController, velocity: Vector3, seconds: float) -> void:
	for tick in ceili(seconds / TICK):
		var fall: float = 0.0 if player.is_on_floor() else player.velocity.y - 22.0 * TICK
		var was_grounded: bool = player.is_on_floor()

		player.velocity = velocity + Vector3.UP * fall

		if was_grounded:
			player.climb_step(player.velocity * TICK)

		player.move_and_slide()

		if was_grounded:
			player._glide.step_down(player)


func _player_before_step(step_height: float) -> PlayerController:
	var player: PlayerController = PLAYER_SCENE.instantiate()

	add_child_autofree(_box(Vector3(20.0, 1.0, 20.0), Vector3(0.0, -0.5, 0.0)))
	add_child_autofree(
		_box(Vector3(4.0, step_height, 4.0), Vector3(STEP_EDGE_X + 2.0, step_height / 2.0, 0.0))
	)
	add_child_autofree(player)
	player.is_input_enabled = false
	player.set_physics_process(false)
	player.global_position = Vector3(STEP_EDGE_X - 0.34, 0.0, 0.0)

	return player


func _box(size: Vector3, center: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = center

	return body
