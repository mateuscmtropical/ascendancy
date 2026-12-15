extends GutTest
## A trava de mira: o botão do meio trava no bicho mais perto do meio da tela, o mouse empurrado
## troca para o do lado, a câmera vira sozinha para o alvo e, quando ele morre, a trava passa para
## o próximo à vista (ou solta, sem nenhum).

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


func test_only_a_white_dot_on_the_chest_says_which_one_is_locked() -> void:
	# O dono, 13/12: o ponto branco no peito, como no Elden Ring; o cristal não muda mais.
	var crystal: KarmaCrystal = KarmaCrystal.of(_ahead)
	var crystal_scale: Vector3 = crystal.scale

	_lock.toggle()
	await wait_physics_frames(1)

	assert_true(_lock.dot().visible, "travado, o ponto aparece")
	assert_almost_eq(_lock.dot().global_position.x, _ahead.global_position.x, 0.01)
	assert_between(
		_lock.dot().global_position.y - _ahead.global_position.y,
		0.2,
		_ahead.height(),
		"no peito: acima dos pés, abaixo do topo"
	)
	assert_eq(crystal.scale, crystal_scale, "o cristal fica como estava")

	_lock.push(Vector2(TargetLock.SWITCH_PIXELS, 0.0))
	await wait_physics_frames(1)

	assert_almost_eq(_lock.dot().global_position.x, _right.global_position.x, 0.01, "vai junto")

	_lock.toggle()

	assert_false(_lock.dot().visible, "solto, o ponto some")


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


func test_spells_go_to_the_locked_creature_not_to_the_middle_of_the_screen() -> void:
	# O dono: travado num javali, a bola de fogo ia para a mira do meio da tela e não acertava.
	var caster: SpellCaster = _player.get_node("SpellCaster")

	_lock.toggle()

	caster.aim_at(Vector3(-40.0, 0.0, -40.0))

	assert_eq(caster.cleave_spell.aim_target, _lock.aim_point())
	assert_eq(caster.cleave_spell.aim_body, _ahead, "the cleave curves after it")
	assert_eq(caster.fireball_spell.aim_target, _lock.aim_point())
	assert_eq(caster.fireball_spell.aim_body, _ahead, "the fireball curves after it")

	_lock.toggle()

	caster.aim_at(Vector3(-40.0, 0.0, -40.0))

	assert_eq(caster.cleave_spell.aim_target, Vector3(-40.0, 0.0, -40.0))
	assert_null(caster.cleave_spell.aim_body)
	assert_eq(caster.fireball_spell.aim_target, Vector3(-40.0, 0.0, -40.0))
	assert_null(caster.fireball_spell.aim_body)


func test_a_locked_fireball_curves_gently_toward_the_target() -> void:
	var ball: Fireball = load("res://features/combat/fireball.tscn").instantiate()
	var tenth_of_second: int = 6
	var turned_degrees: float

	add_child_autofree(ball)
	ball.global_position = Vector3(0.0, 1.0, 0.0)
	ball.homing_target = _right
	ball.launch(Vector3.FORWARD, 1.0, _player)

	for step in tenth_of_second:
		ball._physics_process(1.0 / 60.0)

	turned_degrees = rad_to_deg(Vector3.FORWARD.angle_to(ball._direction))

	assert_gt(turned_degrees, 3.0, "turns toward the creature on the right")
	assert_lt(
		turned_degrees, FireballPath.HOMING_DEGREES_PER_SECOND * 0.1 + 0.5, "but only a little"
	)
	assert_gt(ball._direction.x, 0.0)


func test_a_locked_cleave_curves_gently_toward_the_target() -> void:
	var body: Node3D = Node3D.new()
	var cleave: CleaveSpell = CleaveSpell.new()
	var impacts: Array[Impact] = []
	var step_seconds: float
	var first_turn: float
	var last_turn: float

	add_child_autofree(body)
	cleave.aim_from = body
	add_child_autofree(cleave)
	cleave.cut.connect(func(impact: Impact) -> void: impacts.append(impact))
	cleave.aim_at(Vector3(0.0, CleaveSpell.CUT_HEIGHT, -20.0))
	cleave.aim_body = _right
	cleave.begin_charge()
	cleave.charge_seconds = CleaveSpell.MIN_CHARGE_SECONDS + 0.1
	cleave.release()
	await wait_seconds(0.6)

	assert_gt(impacts.size(), 1, "the blade travels in segments")
	step_seconds = impacts[0].length / CleaveEffect.SLASH_SPEED
	first_turn = rad_to_deg(Vector3.FORWARD.angle_to(impacts[0].direction))
	last_turn = rad_to_deg(Vector3.FORWARD.angle_to(impacts[impacts.size() - 1].direction))
	assert_gt(first_turn, 3.0, "turns toward the creature on the right")
	assert_lt(
		first_turn, CleaveSpell.HOMING_DEGREES_PER_SECOND * step_seconds + 0.5, "but only a little"
	)
	assert_gt(impacts[0].direction.x, 0.0)
	assert_gt(last_turn, first_turn, "keeps curving on later segments")


func test_a_locked_cleave_gives_up_when_the_target_is_behind() -> void:
	var behind: CreatureBody = _body(Vector3(0.0, 0.0, 8.0))
	var turned: Vector3 = FireballPath.curved_toward(
		Vector3(0.0, CleaveSpell.CUT_HEIGHT, 0.0),
		Vector3.FORWARD,
		behind,
		0.1,
		CleaveSpell.HOMING_DEGREES_PER_SECOND
	)

	assert_eq(turned, Vector3.FORWARD, "alvo atrás da lâmina não puxa mais")


func test_a_locked_blow_strafing_sideways_still_turns_to_the_target() -> void:
	var fighter: UnarmedFighter = _player.get_node("UnarmedFighter")
	var model: Node3D = _player.get_node("CharacterModel")
	var ground: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()

	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	await wait_physics_frames(20)
	_lock.toggle()
	Input.action_press(&"move_right")
	fighter.request_attack(UnarmedFighter.Attack.SLASH)
	await wait_seconds(0.3)
	Input.action_release(&"move_right")

	assert_gt(model.global_basis.z.dot(Vector3.FORWARD), 0.9, "o corpo bate de frente para o alvo")


func test_a_target_at_the_feet_neither_lifts_nor_whips_the_locked_camera() -> void:
	var camera: PlayerCamera = _player.get_node("CameraYaw")
	var pitch: Node3D = camera.get_node("CameraPitch")
	var yaw: float

	_lock.toggle()
	_ahead.global_position = Vector3(0.0, 0.0, -0.5)
	await wait_seconds(0.6)
	yaw = camera.global_rotation.y

	assert_gte(pitch.rotation.x, TargetLock.LOWEST_PITCH - 0.001, "it never looks from above")

	_ahead.global_position = Vector3(0.0, 0.0, 0.5)
	await wait_seconds(0.2)

	assert_lt(absf(angle_difference(yaw, camera.global_rotation.y)), 0.3, "no half turn in a blink")

	_ahead.global_position = Vector3(0.0, 0.0, 8.0)
	await wait_seconds(1.5)

	assert_gt(
		absf(angle_difference(yaw, camera.global_rotation.y)), 2.8, "far again, it turns to it"
	)


func test_killing_the_target_moves_the_lock_to_the_next_one_in_view() -> void:
	_lock.toggle()
	_ahead.vanish(func() -> void: pass)
	await wait_seconds(0.3)

	assert_eq(_lock.target(), _right, "the one beside it in view and in range")
	assert_true(_right.is_marked())


func test_the_lock_lets_go_when_the_last_target_in_view_dies() -> void:
	_right.vanish(func() -> void: pass)
	_lock.toggle()
	_ahead.vanish(func() -> void: pass)
	await wait_seconds(0.3)

	assert_null(_lock.target(), "the one behind the camera does not count")
	assert_eq(_player.lock_facing, Vector3.ZERO)


func _body(spot: Vector3) -> CreatureBody:
	var body: CreatureBody = CreatureBody.new()

	body.build(Creature.Species.BOAR, false)
	add_child_autofree(body)
	body.global_position = spot

	return body


func _sound() -> AudioStreamPlayer:
	return _lock.find_children("*", "AudioStreamPlayer", false, false)[0]


func test_the_dot_rises_with_the_wolf_in_its_leap() -> void:
	var wolf: CreatureBody = CreatureBody.new()
	var grounded_height: float

	wolf.build(Creature.Species.WOLF, false)
	add_child_autofree(wolf)
	wolf.global_position = Vector3(0.0, 0.0, -4.0)
	_ahead.global_position = Vector3(30.0, 0.0, 30.0)
	_right.global_position = Vector3(-30.0, 0.0, 30.0)
	await wait_physics_frames(1)
	_lock.toggle()
	await wait_physics_frames(1)
	grounded_height = _lock.dot().global_position.y

	wolf.wind_up(CreatureLeap.RISE_SECONDS)
	await wait_seconds(CreatureLeap.RISE_SECONDS)

	assert_eq(_lock.target(), wolf)
	assert_gt(
		_lock.dot().global_position.y - grounded_height,
		0.5,
		"o ponto sobe com o lobo no ar, não fica no chão"
	)
