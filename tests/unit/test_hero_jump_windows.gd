extends GutTest
## A borda só dá crédito depois de pisar no chão. Já o pulo pedido antes do pouso
## acompanha a queda de verdade e só sai se ainda estiver dentro da janela de entrada.

const PLAYER: PackedScene = preload("res://features/player/player.tscn")


func after_each() -> void:
	Input.action_release(&"jump")


func test_an_airborne_start_does_not_grant_a_midair_jump() -> void:
	var player: PlayerController = _spawn_above_floor(6.0)
	await get_tree().physics_frame
	assert_false(player.is_on_floor())
	Input.action_press(&"jump")
	await wait_physics_frames(3)
	assert_lte(player.velocity.y, 0.0, "não passou por uma borda: ainda está caindo")


func test_a_ledge_left_early_in_a_roll_does_not_grant_a_jump_when_the_roll_ends() -> void:
	var platform: BoxShape3D = BoxShape3D.new()
	platform.size = Vector3(1.4, 0.2, 4.0)
	var player: PlayerController = _spawn_above_floor(0.15, platform)
	await wait_physics_frames(20)
	assert_true(player.is_on_floor())
	var roll: PlayerDodge = player.get_node("PlayerDodge")
	roll.start(Vector3.RIGHT)
	assert_true(roll.is_rolling())
	var air_frames: int = 0
	for frame in 90:
		await get_tree().physics_frame
		if not player.is_on_floor():
			air_frames += 1
		if not roll.is_rolling():
			break

	assert_false(roll.is_rolling())
	assert_gt(float(air_frames) / Engine.physics_ticks_per_second, 0.10)
	assert_false(player.is_on_floor())
	Input.action_press(&"jump")
	await wait_physics_frames(3)
	assert_lt(player.velocity.y, 0.0, "acabar a esquiva não é uma nova borda")


func test_a_ledge_left_at_the_end_of_a_roll_still_allows_a_coyote_jump() -> void:
	var player: PlayerController = _spawn_above_floor(0.03)
	await wait_physics_frames(20)
	var floor_body: StaticBody3D = get_node("JumpFloor")
	var roll: PlayerDodge = player.get_node("PlayerDodge")
	roll.start(Vector3.RIGHT)
	await wait_physics_frames(
		roundi(PlayerDodge.ROLL_SECONDS * Engine.physics_ticks_per_second) - 4
	)
	# A plataforma desce poucos quadros antes de acabar a rolagem. Esse apoio era real e recente.
	floor_body.position.y -= 20.0
	var air_frames: int = 0
	for frame in 12:
		await get_tree().physics_frame
		if not player.is_on_floor():
			air_frames += 1
		if not roll.is_rolling():
			break

	assert_false(roll.is_rolling())
	assert_false(player.is_on_floor())
	assert_between(float(air_frames) / Engine.physics_ticks_per_second, 0.001, 0.10)
	Input.action_press(&"jump")
	await wait_physics_frames(3)
	assert_gt(player.velocity.y, 0.0, "uma borda recente continua valendo mesmo depois da esquiva")


func test_a_tap_shortly_before_the_first_landing_is_kept() -> void:
	await _tap_before_landing(0.65, true)


func test_a_tap_too_far_before_the_first_landing_expires() -> void:
	await _tap_before_landing(1.65, false)


func _tap_before_landing(height: float, should_jump: bool) -> void:
	var player: PlayerController = _spawn_above_floor(3.0)
	# Sem um chão anterior, é a fila aérea (100 ms), não coyote nem a fila de combate (120 ms).
	for frame in 90:
		if player.position.y <= height:
			break
		await get_tree().physics_frame

	assert_false(player.is_on_floor())
	Input.action_press(&"jump")
	var frames_to_floor: int = 0
	while not player.is_on_floor() and frames_to_floor < 24:
		await get_tree().physics_frame
		frames_to_floor += 1
		if frames_to_floor == 1:
			Input.action_release(&"jump")

	assert_true(player.is_on_floor())
	var time_to_floor: float = float(frames_to_floor) / Engine.physics_ticks_per_second
	if should_jump:
		assert_lt(time_to_floor, 0.10, "a tecla já foi solta, mas ainda está na janela")
	else:
		assert_gt(time_to_floor, 0.10, "o exemplo de fora realmente excedeu a janela")

	await wait_physics_frames(2)
	assert_eq(player.velocity.y > 0.0, should_jump, "só o toque dentro da janela inicia um salto")


func _spawn_above_floor(height: float, floor_shape: Shape3D = null) -> PlayerController:
	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.name = "JumpFloor"
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = floor_shape if floor_shape != null else WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	add_child_autofree(floor_body)
	var player: PlayerController = PLAYER.instantiate()
	player.position.y = height
	add_child_autofree(player)
	return player
