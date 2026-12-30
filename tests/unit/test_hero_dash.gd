extends GutTest
## O dash estilo DMC/Genshin (PlayerDodge + DashPose + DashTrail + hero_dash.tres): curto,
## imediato, na direção pedida, sem cambalhota lenta, mantendo i-frames, rastro que dorme quando
## acaba e som próprio no barramento Effects.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")


func _spawn_player() -> PlayerController:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var player: PlayerController = PLAYER_SCENE.instantiate()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	add_child_autofree(player)
	await wait_physics_frames(3)

	return player


func test_dash_is_short_burst_without_somersault_and_has_iframes() -> void:
	var player: PlayerController = await _spawn_player()
	var dodge: PlayerDodge = player.get_node(^"PlayerDodge")
	var model: CharacterModel = player.get_node(^"CharacterModel")

	assert_lte(PlayerDodge.ROLL_SECONDS, 0.45, "dash curto estilo DMC/Genshin")
	assert_ne(PlayerDodge.ROLL_ANIMATION, &"ual1/Roll", "pose própria de dash, não cambalhota")
	assert_ne(PlayerDodge.ROLL_ANIMATION, &"ual1/Sprint", "pose própria de dash, não corrida comum")
	assert_eq(PlayerDodge.ROLL_ANIMATION, &"dash/Hero_Dash", "clipe próprio dedicado do dash")

	dodge.start(Vector3.RIGHT)

	assert_true(dodge.is_rolling())
	assert_true(dodge.is_invulnerable())
	assert_eq(model.current_animation(), &"dash/Hero_Dash")
	assert_false(HeroFeet.of(model).is_held(), "solta Footwork para não arrastar os pés atrás")
	assert_false(HeroFeet.of(model).active, "Footwork desliga imediatamente no arranque do dash")

	await wait_physics_frames(2)

	var speed: float = Vector2(player.velocity.x, player.velocity.z).length()

	assert_gt(
		speed,
		PlayerController.SPEED_BY_STANCE[PlayerController.Stance.SPRINT] * 1.6,
		"arranco explosivo acima da disparada"
	)

	await wait_seconds(PlayerDodge.ROLL_SECONDS + 0.15)

	assert_false(dodge.is_rolling())
	assert_false(dodge.is_invulnerable())


func test_dash_drives_pose_trail_and_own_sound_then_sleeps() -> void:
	var player: PlayerController = await _spawn_player()
	var dodge: PlayerDodge = player.get_node(^"PlayerDodge")
	var trail: DashTrail = dodge.get_node(^"DashTrail")
	var sound: AudioStreamPlayer3D = dodge.get_node(^"DashSound")

	assert_false(trail.is_processing(), "rastro dorme antes do dash")
	assert_eq(sound.bus, &"Effects")
	assert_eq(sound.stream, PlayerDodge.DASH_SOUND)

	dodge.start(Vector3.RIGHT)

	assert_true(trail.is_emitting())
	assert_true(trail.is_processing())
	assert_true(sound.playing, "som próprio toca no começo do dash")

	await wait_physics_frames(4)

	var pose: DashPose = player.find_children("DashPose", "DashPose", true, false)[0]

	assert_true(pose.active, "postura baixa do dash ativa durante o arranco")
	assert_gt(pose.weight, 0.5)

	# Passada contínua em 4 fases (sem pose congelada): pernas invertem entre fase 1 e fase 2.
	var p1: Dictionary = pose._sample_phase(DashPose.PHASE_1_END, false)
	var p2: Dictionary = pose._sample_phase(DashPose.PHASE_2_END, false)
	var p3: Dictionary = pose._sample_phase(DashPose.PHASE_3_END, false)
	var p4_run: Dictionary = pose._sample_phase(1.0, false)
	var p4_brake: Dictionary = pose._sample_phase(1.0, true)

	assert_lt(float(p1["thigh_l"]), 0.0, "fase 1 avanca perna esquerda")
	assert_gt(float(p2["thigh_l"]), 0.0, "fase 2 troca e empurra perna esquerda atras")
	assert_lt(float(p2["thigh_r"]), 0.0, "fase 2 avanca perna direita")
	assert_lt(float(p3["thigh_l"]), 0.0, "fase 3 retoma passada esquerda subindo")
	assert_lt(float(p4_brake["lean"]), float(p1["lean"]) * 0.4, "freada ergue o tronco ao parar")
	assert_gt(
		float(p4_run["lean"]), float(p4_brake["lean"]), "saida em corrida mantem inclinacao ativa"
	)

	await wait_seconds(PlayerDodge.ROLL_SECONDS + DashTrail.GHOST_LIFE + 0.2)

	assert_false(trail.is_emitting())
	assert_false(trail.is_processing(), "rastro volta a dormir depois que esmaece")
	assert_false(pose.active, "postura do dash solta completamente ao terminar")
