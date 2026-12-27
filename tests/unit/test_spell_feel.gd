extends GutTest
## Gestos de magia: força no corpo (CastTension), poder aceso nas mãos (HandCharge) e coice da
## câmera (PlayerCamera.kick).

const MODEL_SCENE: PackedScene = preload("res://features/player/character_model.tscn")
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const BODY_SCENE: PackedScene = preload("res://art/characters/adventurer_male.gltf")


func test_charge_lifts_the_hands() -> void:
	var model: CharacterModel = await _spawn_model()
	var resting: Vector3 = model.hand_point(&"hand_l")

	model.cast_tension().charge = 1.0
	await wait_process_frames(3)

	assert_gt(model.hand_point(&"hand_l").y, resting.y + 0.015, "shoulders rise under the load")


func test_recoil_throws_the_head_back_then_settles() -> void:
	var model: CharacterModel = await _spawn_model()
	var head: BoneAttachment3D = BoneAttachment3D.new()
	var resting: Vector3
	var furthest_back: float = 0.0

	head.bone_name = &"Head"
	model.get_node("Body/Armature/Skeleton3D").add_child(head)
	await wait_process_frames(2)
	resting = head.global_position
	model.cast_tension().recoil(1.0)

	for frame in 20:
		await wait_process_frames(1)
		furthest_back = minf(furthest_back, (head.global_position - resting).z)

	assert_lt(furthest_back, -0.03, "the character faces +Z: the head goes to -Z")
	await wait_seconds(1.5)
	assert_false(model.cast_tension().active, "at rest the modifier switches off")


func test_explosion_charge_lights_both_hands_and_cancel_puts_them_out() -> void:
	var player: PlayerController = _spawn_player()
	var spell: ExplosionSpell = player.get_node("ExplosionSpell")
	var hand_charge: HandCharge = player.get_node("HandCharge")
	var model: CharacterModel = player.get_node("CharacterModel")
	var gaps: Array[float] = []
	var measure_gap: Callable = func() -> void:
		gaps.append(hand_charge._glows[0].global_position.distance_to(model.hand_point(&"hand_l")))

	await wait_process_frames(3)
	spell.begin_charge()
	await wait_process_frames(5)

	assert_true(hand_charge.is_glowing())
	assert_eq(_lit_glows(hand_charge).size(), 2)
	# Medido no próprio sinal, logo depois de o esqueleto assentar (a física pode mover o corpo antes
	# do quadro seguinte); esperar o sinal com await faria o teste acabar no meio da emissão.
	model.posed.connect(measure_gap)
	await wait_process_frames(3)
	model.posed.disconnect(measure_gap)

	assert_false(gaps.is_empty())
	assert_lt(gaps.max(), 0.01, "the glow sits on the hand")
	spell.cancel()
	assert_false(hand_charge.is_glowing())


func test_cleave_lights_only_the_cutting_hand() -> void:
	var player: PlayerController = _spawn_player()
	var spell: CleaveSpell = player.get_node("CleaveSpell")
	var hand_charge: HandCharge = player.get_node("HandCharge")

	await wait_process_frames(3)
	spell.begin_charge()
	await wait_process_frames(5)

	assert_eq(_lit_glows(hand_charge).size(), 1)
	spell.cancel()


func test_kicks_widen_the_view_without_piling_up_and_settle_back() -> void:
	var player: PlayerController = _spawn_player()
	var camera: PlayerCamera = player.get_node("CameraYaw")
	var lens: Camera3D = camera.get_node("CameraPitch/ShoulderArm/SpringArm3D/Camera3D")
	var base_fov: float = lens.fov
	var aim_basis: Basis = lens.global_basis

	camera.kick(1.0)
	camera.kick(1.0)

	assert_almost_eq(lens.fov, base_fov + PlayerCamera.KICK_FOV_DEGREES, 0.01)
	assert_true(lens.global_basis.is_equal_approx(aim_basis), "the aim does not move")
	await wait_seconds(PlayerCamera.KICK_SECONDS + 0.15)
	assert_almost_eq(lens.fov, base_fov, 0.01)


func test_full_cleave_release_kicks_body_and_camera() -> void:
	var player: PlayerController = _spawn_player()
	var spell: CleaveSpell = player.get_node("CleaveSpell")
	var camera: PlayerCamera = player.get_node("CameraYaw")
	var model: CharacterModel = player.get_node("CharacterModel")

	await wait_process_frames(3)
	spell.begin_charge()
	await wait_seconds(CleaveSpell.FULL_CHARGE_SECONDS + 0.1)
	spell.release()
	await wait_seconds(CleaveSpell.SWEEP_SECONDS + 0.06)

	assert_gt(camera._kick, 0.5, "full charge: big kick")
	assert_gt(model.cast_tension().recoil_amount(), 0.0)


func test_full_explosion_holds_only_the_casting_pose() -> void:
	var player: PlayerController = _spawn_player()
	var spell: ExplosionSpell = player.get_node("ExplosionSpell")
	var full: Impact = Impact.new(Vector3.ZERO, Vector3.DOWN, 1.0, ExplosionSpell.MAX_BOOM_ENERGY)
	var weak: Impact = Impact.new(Vector3.ZERO, Vector3.DOWN, 1.0, 300.0)

	spell.blasted.emit(weak)
	assert_eq(Engine.time_scale, 1.0, "a weak blast does not stop the world")
	spell.blasted.emit(full)
	assert_eq(Engine.time_scale, 1.0)
	assert_true(HitFreeze.is_held(player))
	await get_tree().create_timer(0.16, true, false, true).timeout
	assert_false(HitFreeze.is_held(player))
	assert_eq(Engine.time_scale, 1.0)


func test_leaving_mid_stop_gives_the_time_back() -> void:
	var player: PlayerController = _spawn_player()
	var spell: ExplosionSpell = player.get_node("ExplosionSpell")

	spell.blasted.emit(Impact.new(Vector3.ZERO, Vector3.DOWN, 1.0, ExplosionSpell.MAX_BOOM_ENERGY))
	player.get_parent().remove_child(player)
	player.free()

	assert_eq(Engine.time_scale, 1.0)


## Depois da primeira magia a bola da mão ficava visível para sempre, seguindo a mão: o lugar de
## três partículas e a força da luz iam à placa em todo quadro, sem nada na tela.
func test_the_hand_glow_rests_once_the_last_spark_of_the_cast_is_gone() -> void:
	var player: PlayerController = _spawn_player()
	var spell: ExplosionSpell = player.get_node("ExplosionSpell")
	var hand_charge: HandCharge = player.get_node("HandCharge")
	var model: CharacterModel = player.get_node("CharacterModel")
	var glow: HandGlow = hand_charge._glows[0]
	var rested: Vector3

	await wait_process_frames(3)
	assert_false(glow.is_processing(), "antes da primeira carga também descansa")
	spell.begin_charge()
	await wait_process_frames(5)
	glow.discharge()
	await wait_seconds(HandGlow.DISCHARGE_SECONDS + 0.1)

	assert_true(glow.is_awake(), "as faíscas do disparo ainda voam")
	assert_true(glow.is_processing())
	await wait_seconds(HandGlow.REST_SECONDS)
	rested = glow.global_position
	player.global_position += Vector3(3.0, 0.0, 0.0)
	await wait_process_frames(3)

	assert_false(glow.is_awake(), "nada mais a desenhar")
	assert_false(glow.is_processing(), "nem a escrever por quadro")
	assert_eq(glow.global_position, rested, "parada: não segue mais a mão")

	spell.cancel()
	spell.begin_charge()
	await wait_process_frames(3)

	assert_true(glow.is_lit(), "a carga seguinte acende de novo")
	assert_true(glow.is_processing())
	assert_lt(glow.global_position.distance_to(model.hand_point(&"hand_l")), 0.2, "e na mão")
	spell.cancel()


func _lit_glows(hand_charge: HandCharge) -> Array[HandGlow]:
	return hand_charge._glows.filter(func(glow: HandGlow) -> bool: return glow.is_lit())


func test_the_fireball_grows_on_the_lead_palm_then_in_front_of_both() -> void:
	var model: CharacterModel = await _spawn_model()
	var spell: FireballSpell = FireballSpell.new()
	var ball: Vector3
	var to_left: float
	var to_right: float

	spell.aim_from = model
	spell.model = model
	add_child_autofree(spell)

	model.play_animation(&"combat/Cast_Fireball_Charge", 0.0, 0.0, 0.7)
	await wait_process_frames(3)
	ball = spell.hand_point()
	to_left = ball.distance_to(model.hand_point(&"hand_l"))
	to_right = ball.distance_to(model.hand_point(&"hand_r"))

	assert_lt(to_left, Fireball.ball_radius_for(0.0) + 0.15, "one hand out: on its palm")
	assert_gt(to_right, to_left + 0.2, "the rear hand is still back at the chest")
	assert_gt(ball.z, model.hand_point(&"hand_l").z, "in front of the palm, not in the hand")

	model.play_animation(&"combat/Cast_Fireball_Hold", 0.0, 0.0, 0.1)
	spell.charge_seconds = FireballSpell.FULL_CHARGE_SECONDS
	await wait_process_frames(3)
	ball = spell.hand_point()
	to_left = ball.distance_to(model.hand_point(&"hand_l"))
	to_right = ball.distance_to(model.hand_point(&"hand_r"))

	assert_almost_eq(to_left, to_right, 0.08, "both palms hold the full ball")
	assert_lt(to_left, Fireball.MAX_BALL_RADIUS + 0.3, "and it sits right on them")


## Dono: "o braço do personagem fica todo zoado quando está segurando pro corte". A mão da lâmina
## ia num ponto fora do alcance (o braço esticava reto pelo peito e amassava a ombreira) e o punho
## da frente cobria o rosto.
func test_the_held_cleave_keeps_both_arms_bent_and_the_face_clear() -> void:
	var model: CharacterModel = await _spawn_model()
	var head: Vector3

	model.play_animation(&"combat/Cast_Cleave_Hold", 0.0, 0.0, 0.2)
	await wait_process_frames(3)
	head = model.hand_point(&"Head")

	for side in ["l", "r"]:
		var shoulder: Vector3 = model.hand_point(StringName("upperarm_" + side))
		var elbow: Vector3 = model.hand_point(StringName("lowerarm_" + side))
		var hand: Vector3 = model.hand_point(StringName("hand_" + side))
		var arm_length: float = shoulder.distance_to(elbow) + elbow.distance_to(hand)

		assert_lt(shoulder.distance_to(hand), arm_length * 0.95, "arm %s stays bent" % side)
		assert_gt(hand.distance_to(head), 0.3, "hand %s clear of the face" % side)


func _spawn_model() -> CharacterModel:
	var model: CharacterModel = MODEL_SCENE.instantiate()

	model.body_scene = BODY_SCENE
	add_child_autofree(model)
	await wait_process_frames(5)

	return model


func _spawn_player() -> PlayerController:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var player: PlayerController = PLAYER_SCENE.instantiate()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	add_child_autofree(player)

	return player
