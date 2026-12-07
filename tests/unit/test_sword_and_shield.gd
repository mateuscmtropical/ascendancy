extends GutTest
## Espada curta e broquel: três cortes em sequência, corte parado que prende os pés, mergulho
## no ar que acerta o chão no pouso, escudo que segura os golpes à frente do peito e deixa o passo
## lento, armas presas nas mãos pela pegada, rastro no corte e a parada no golpe que nunca deixa o
## tempo preso.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const STEP_SECONDS: float = 1.0 / 60.0
const SLASH: UnarmedFighter.Attack = UnarmedFighter.Attack.SLASH
## A pegada cai a poucos centímetros do osso da mão.
const GRIP_TOLERANCE: float = 0.2
## Guarda de escudo: a mão do escudo à frente do peito (no corpo do modelo, +Z é a frente).
const SHIELD_MIN_FORWARD: float = 0.25
const BLOCK_SETTLE_SECONDS: float = 0.4
const MELEE_LIBRARY: AnimationLibrary = preload("res://art/animations/melee.glb")
## A guarda parada fica entre o início dos cortes e a defesa, mais perto dos cortes: no máximo
## esta parte do caminho de cada osso (mais folga em graus), senão o corte salta da pose.
const IDLE_SHARE_OF_GUARD: float = 0.5
const IDLE_POSE_TOLERANCE_DEGREES: float = 2.0
const BLOCK_GUARD_SECONDS: float = 16.0 / 30.0
## Mão do escudo fechada na alça: o dedo médio dobra pelo menos isto (aberto, ~10°).
const SHIELD_FINGER_MIN_DEGREES: float = 40.0
const SHIELD_FINGER_BONE: String = ":middle_02_l"
const CHARACTER_SCENE: PackedScene = preload("res://art/characters/adventurer_male.gltf")
## Pouso do mergulho: o pé mais baixo (tornozelo ou planta, cada um contra a própria altura de pé)
## fica no chão, com esta folga, em todo instante depois da espada parada no alto.
const GROUND_BONES: Array[StringName] = [&"foot_l", &"foot_r", &"ball_l", &"ball_r"]
const GROUNDED_FOOT_TOLERANCE: float = 0.03
const GROUND_SAMPLE_SECONDS: float = 0.05
## Marcador das costas da tábua do broquel (tools_src/build_starter_weapons.py) e a grossura de
## pele, luva e bracelete em volta das juntas da mão que segura o escudo.
const BOARD_BACK_MARKER: String = "board_back"
const SHIELD_HAND_SKIN: float = 0.04
const SHIELD_HAND_JOINTS: Array[StringName] = [
	&"hand_l", &"index_01_l", &"middle_01_l", &"ring_01_l", &"pinky_01_l"
]
## A alça passa por dentro da mão fechada: os nós dos dedos à frente dela, as pontas atrás.
const FIST_KNUCKLE: StringName = &"middle_01_l"
const FIST_TIP: StringName = &"middle_03_l"

var _fighter: UnarmedFighter
var _started_moves: Array[UnarmedFighter.Move] = []


func before_each() -> void:
	_started_moves.clear()
	_fighter = UnarmedFighter.new()
	_fighter.move_started.connect(_started_moves.append)
	add_child_autofree(_fighter)


func after_each() -> void:
	HitStop.release()
	Engine.time_scale = 1.0


func test_three_slashes_asked_early_chain_diagonal_horizontal_chop() -> void:
	var expected: Array[UnarmedFighter.Move] = [
		UnarmedFighter.Move.SLASH_DIAGONAL,
		UnarmedFighter.Move.SLASH_HORIZONTAL,
		UnarmedFighter.Move.SLASH_CHOP,
	]

	_fighter.request_attack(SLASH)
	_advance(0.1)
	_fighter.request_attack(SLASH)
	_advance(0.6)
	_fighter.request_attack(SLASH)
	_advance(2.5)

	assert_eq(_started_moves, expected)
	assert_false(_fighter.is_attacking(), "combo over")


func test_a_slash_on_the_run_rides_on_the_legs_and_keeps_moving() -> void:
	# O dono: "na hora de bater ele fica estritamente parado". Andando, o corte vai no tronco.
	_fighter.is_on_the_move = true
	_fighter.request_attack(SLASH)

	assert_false(_fighter.is_committed(), "the legs keep their step")
	assert_false(_fighter.holds_feet(), "the body keeps travelling")


func test_the_plunge_holds_the_sword_up_until_it_lands_then_strikes_down() -> void:
	var strikes: Array[UnarmedFighter.Move] = []
	var plunge: UnarmedFighter.Move = UnarmedFighter.Move.SLASH_PLUNGE
	var after_landing: float = (
		UnarmedFighter.STRIKE_SECONDS_BY_MOVE[plunge] - UnarmedFighter.PLUNGE_HOLD_SECONDS
	)
	var impact: Impact

	_fighter.strike_reached.connect(strikes.append)
	_fighter.request_plunge()
	_advance(2.0)

	assert_true(_fighter.is_plunging(), "still in the air")
	assert_eq(strikes.size(), 0, "no blow before the ground")
	assert_eq(_fighter.animation_speed_of(plunge), 0.0, "the sword waits up high")

	_fighter.land()
	_advance(after_landing + STEP_SECONDS)
	impact = _fighter.impact_of(plunge, Vector3.ZERO, Vector3.FORWARD)

	assert_eq(strikes, [plunge] as Array[UnarmedFighter.Move])
	assert_almost_eq(impact.direction, Vector3.DOWN, Vector3.ONE * 0.001, "strikes into the ground")
	assert_lt(impact.origin.y, 0.5, "at the feet, not at chest height")


func test_raised_shield_cuts_the_blow_and_holds_every_attack() -> void:
	_fighter.request_attack(SLASH)
	_fighter.set_blocking(true)

	assert_false(_fighter.is_attacking(), "raising the shield cuts the slash")

	_fighter.request_attack(SLASH)

	assert_false(_fighter.is_attacking(), "no blow behind the shield")
	assert_true(_fighter.is_blocking())

	_fighter.set_blocking(false)
	_fighter.request_attack(SLASH)

	assert_true(_fighter.is_attacking(), "shield down, the sword cuts again")


func test_overlapping_hit_stops_stretch_and_always_give_the_time_back() -> void:
	# A parada longa dura muito mais que um quadro lento do Colab: o teste não depende do ritmo.
	# O primeiro quadro do teste carrega o lutador e pode durar segundos: os timers criados antes
	# dele receberiam esse tempo todo de uma vez.
	await wait_process_frames(2)
	HitStop.stop(get_tree(), 0.05)
	HitStop.stop(get_tree(), 5.0)
	await get_tree().create_timer(0.3, true, false, true).timeout

	assert_eq(Engine.time_scale, HitStop.STOPPED_TIME_SCALE, "the longer stop still holds")

	HitStop.release()

	assert_eq(Engine.time_scale, 1.0, "leaving gives the time back at once")

	HitStop.stop(get_tree(), 0.05)
	await get_tree().create_timer(0.3, true, false, true).timeout

	assert_eq(Engine.time_scale, 1.0, "a lone stop ends by itself")


func test_drawn_sword_and_buckler_sit_in_the_hands_and_sheathe_onto_the_body() -> void:
	var player: PlayerController = _spawn_player()
	var hands: WeaponHands = _hands_of(player)
	var skeleton: Skeleton3D = (player.get_node("CharacterModel") as CharacterModel).skeleton()

	hands.set_armed(true)
	await wait_frames(2)

	assert_true(hands.is_armed())
	assert_eq(hands.animation_for(&"combat/Fight_Idle"), &"melee/Sword_Idle")
	_assert_held_in(skeleton, WeaponHands.MAIN_BONE)
	_assert_held_in(skeleton, WeaponHands.OFF_BONE)

	hands.set_armed(false)
	await wait_frames(1)

	# Guardadas continuam à vista (o dono via "Equipado" no inventário e nada no corpo).
	var bones: Array = _attachments_of(skeleton).map(
		func(holder: BoneAttachment3D) -> StringName: return holder.bone_name
	)

	assert_eq(bones.size(), 2, "both weapons still on the body")
	assert_has(bones, WeaponHands.SHEATH_BONE, "the sword hangs at the waist")
	assert_has(bones, WeaponHands.BACK_BONE, "the buckler rides on the back")
	assert_eq(hands.animation_for(&"combat/Fight_Idle"), &"combat/Fight_Idle")


func test_only_equipped_weapons_show_on_the_body_and_draw_with_the_key() -> void:
	var player: PlayerController = _spawn_player()
	var hands: WeaponHands = _hands_of(player)
	var inventory: Inventory = player.get_node("Inventory") as Inventory
	var skeleton: Skeleton3D = (player.get_node("CharacterModel") as CharacterModel).skeleton()

	await wait_frames(2)
	inventory.unequip(&"espada_curta")
	await wait_frames(1)

	assert_eq(_bones_of(skeleton), [WeaponHands.BACK_BONE], "só o broquel nas costas")

	hands.take_input(_press(WeaponHands.TOGGLE_ACTION), true)
	await wait_frames(1)

	assert_false(hands.is_armed(), "sem espada não saca (cortaria sem lâmina)")
	assert_eq(_bones_of(skeleton), [WeaponHands.BACK_BONE], "o broquel fica nas costas")

	inventory.unequip(&"broquel")
	await wait_frames(1)

	assert_eq(_bones_of(skeleton), [])

	hands.take_input(_press(WeaponHands.TOGGLE_ACTION), true)

	assert_false(hands.is_armed(), "desarmado, a tecla não faz nada")

	inventory.equip(&"espada_curta")
	hands.take_input(_press(WeaponHands.TOGGLE_ACTION), true)
	await wait_frames(1)

	assert_true(hands.is_switching(), "a mão vai até o cabo na cintura")
	assert_eq(_bones_of(skeleton), [WeaponHands.SHEATH_BONE], "a espada ainda na bainha")

	await wait_seconds(WeaponHands.SWITCH_SECONDS_BY_ANIMATION[WeaponHands.DRAW_ANIMATION] + 0.05)

	assert_true(hands.is_armed(), "pegou o cabo: sacou")
	assert_eq(_bones_of(skeleton), [WeaponHands.MAIN_BONE], "só a espada na mão")


func test_unequipping_a_drawn_sword_sheathes_the_hand() -> void:
	var player: PlayerController = _spawn_player()
	var hands: WeaponHands = _hands_of(player)
	var inventory: Inventory = player.get_node("Inventory") as Inventory
	var skeleton: Skeleton3D = (player.get_node("CharacterModel") as CharacterModel).skeleton()

	hands.set_armed(true)
	await wait_frames(2)
	inventory.unequip(&"espada_curta")
	await wait_frames(1)

	assert_false(hands.is_armed(), "sem espada a mão guarda")
	assert_eq(_bones_of(skeleton), [WeaponHands.BACK_BONE], "o broquel volta às costas")

	inventory.equip(&"espada_curta")
	hands.set_armed(true)
	await wait_frames(1)

	assert_eq(_bones_of(skeleton).size(), 2, "equipada de novo, saca as duas")


func test_the_shield_guard_holds_the_buckler_before_the_chest_and_slows_the_step() -> void:
	# A guarda antiga erguia os dois braços acima da cabeça.
	var player: PlayerController = _spawn_player()
	var hands: WeaponHands = _hands_of(player)
	var model: CharacterModel = player.get_node("CharacterModel") as CharacterModel
	var skeleton: Skeleton3D = model.skeleton()
	var press: InputEventAction = InputEventAction.new()
	var hand: Vector3
	var head: Vector3

	press.action = WeaponHands.BLOCK_ACTION
	press.pressed = true
	hands.set_armed(true)
	await wait_frames(2)
	hands.take_input(press, true)
	await wait_seconds(BLOCK_SETTLE_SECONDS)
	hand = model.to_local(await _bone_position(skeleton, WeaponHands.OFF_BONE))
	head = model.to_local(await _bone_position(skeleton, &"Head"))

	assert_gt(hand.z, SHIELD_MIN_FORWARD, "the buckler is out in front")
	assert_lt(hand.y, head.y, "below the head, not over it")
	assert_eq(hands.ground_speed_scale(), WeaponHands.BLOCK_SPEED_SCALE, "slow behind the shield")


func test_armed_attack_button_slashes_and_leaves_a_trail() -> void:
	var player: PlayerController = _spawn_player()
	var hands: WeaponHands = _hands_of(player)
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")
	var press: InputEventAction = InputEventAction.new()

	press.action = &"attack_punch"
	press.pressed = true
	hands.set_armed(true)
	hands.take_input(press, true)

	assert_eq(fighter.current_move(), UnarmedFighter.Move.SLASH_DIAGONAL)

	await wait_seconds(UnarmedFighter.STRIKE_SECONDS_BY_MOVE[UnarmedFighter.Move.SLASH_DIAGONAL])

	assert_true(hands._trail.is_fading(), "the blade leaves a ribbon while it cuts")


## A guarda parada sai do início do corte diagonal, puxada um pouco para a defesa: o golpe sai dela
## sem saltar. Pegou o caso em que a Sword_Idle da biblioteca da pegada (UAL) foi exportada no
## lugar.
func test_the_armed_idle_sits_near_the_pose_every_slash_starts_from() -> void:
	var idle: Animation = MELEE_LIBRARY.get_animation(&"Sword_Idle")
	var slash: Animation = MELEE_LIBRARY.get_animation(&"Slash_Diagonal")
	var block: Animation = MELEE_LIBRARY.get_animation(&"Blocking")
	var rotation_tracks: Array = range(idle.get_track_count()).filter(
		func(track: int) -> bool: return idle.track_get_type(track) == Animation.TYPE_ROTATION_3D
	)

	assert_gt(rotation_tracks.size(), 20, "a guarda gira os ossos do corpo")

	for track in rotation_tracks:
		var path: NodePath = idle.track_get_path(track)
		var slash_track: int = slash.find_track(path, Animation.TYPE_ROTATION_3D)
		var block_track: int = block.find_track(path, Animation.TYPE_ROTATION_3D)

		if slash_track == -1 or block_track == -1:
			fail_test("%s falta no corte ou na defesa" % path)
			continue

		var idle_rotation: Quaternion = idle.rotation_track_interpolate(track, 0.0)
		var slash_rotation: Quaternion = slash.rotation_track_interpolate(slash_track, 0.0)
		var block_rotation: Quaternion = block.rotation_track_interpolate(
			block_track, BLOCK_GUARD_SECONDS
		)
		var path_degrees: float = rad_to_deg(slash_rotation.angle_to(block_rotation))
		var apart_degrees: float = rad_to_deg(idle_rotation.angle_to(slash_rotation))
		var allowed_degrees: float = (
			path_degrees * IDLE_SHARE_OF_GUARD + IDLE_POSE_TOLERANCE_DEGREES
		)

		assert_lt(apart_degrees, allowed_degrees, "%s parte perto da pose do corte" % path)


## Pegou a mão do escudo aberta, dedos esticados ao lado da alça: a pegada só fechava a mão direita.
func test_the_shield_hand_closes_its_fingers_on_the_strap() -> void:
	for clip in [&"Sword_Idle", &"Blocking"]:
		var animation: Animation = MELEE_LIBRARY.get_animation(clip)
		var track: int = _track_ending_with(animation, SHIELD_FINGER_BONE)
		var curl: Quaternion = animation.rotation_track_interpolate(track, 0.0)

		assert_gt(rad_to_deg(curl.get_angle()), SHIELD_FINGER_MIN_DEGREES, "%s fecha a mão" % clip)


## Pegou o punho e o bracelete da mão do escudo atravessando a tábua ao lado da bossa, na guarda
## e no escudo erguido; afastar só o broquel da mão deixava o punho fechado longe da alça.
func test_the_shield_hand_closes_on_the_grip_behind_the_board() -> void:
	var player: PlayerController = _spawn_player()
	var hands: WeaponHands = _hands_of(player)
	var skeleton: Skeleton3D = (player.get_node("CharacterModel") as CharacterModel).skeleton()
	var press: InputEventAction = InputEventAction.new()

	press.action = WeaponHands.BLOCK_ACTION
	press.pressed = true
	hands.set_armed(true)
	await wait_seconds(BLOCK_SETTLE_SECONDS)
	await _assert_buckler_in_fist(skeleton, "guard")
	hands.take_input(press, true)
	await wait_seconds(BLOCK_SETTLE_SECONDS)
	await _assert_buckler_in_fist(skeleton, "shield up")


## Pegou o pouso do mergulho flutuando: o clipe no lugar deixava o quadril na altura de pé e
## as pernas dobradas do pouso tiravam os dois pés do chão.
func test_the_plunge_keeps_a_foot_on_the_ground_from_the_held_sword_to_the_end() -> void:
	var clip_name: StringName = UnarmedFighter.ANIMATION_BY_MOVE[UnarmedFighter.Move.SLASH_PLUNGE]
	var holder: Node3D = Node3D.new()
	var body: Node3D = CHARACTER_SCENE.instantiate()
	var animation_player: AnimationPlayer = AnimationPlayer.new()
	var seconds: float = UnarmedFighter.PLUNGE_HOLD_SECONDS
	var skeleton: Skeleton3D

	body.name = &"Body"
	holder.add_child(body)
	holder.add_child(animation_player)
	add_child_autofree(holder)
	animation_player.root_node = NodePath("../Body")
	animation_player.add_animation_library(&"melee", MELEE_LIBRARY)
	skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
	animation_player.play(clip_name)

	while seconds <= animation_player.current_animation_length:
		animation_player.seek(seconds, true)

		assert_almost_eq(
			_lowest_foot_lift(skeleton),
			0.0,
			GROUNDED_FOOT_TOLERANCE,
			"%.2f s in the clip" % seconds
		)
		seconds += GROUND_SAMPLE_SECONDS


func _assert_buckler_in_fist(skeleton: Skeleton3D, stance: String) -> void:
	var board: Node3D = _held_buckler(skeleton).find_child(BOARD_BACK_MARKER, true, false)
	var board_back: float = _ahead_of_grip(skeleton, board.global_position)

	for joint in SHIELD_HAND_JOINTS:
		var ahead: float = _ahead_of_grip(skeleton, await _bone_position(skeleton, joint))

		assert_lt(ahead + SHIELD_HAND_SKIN, board_back, "%s: %s behind" % [stance, joint])

	assert_gt(
		_ahead_of_grip(skeleton, await _bone_position(skeleton, FIST_KNUCKLE)),
		0.0,
		"%s: knuckles past the grip" % stance
	)
	assert_lt(
		_ahead_of_grip(skeleton, await _bone_position(skeleton, FIST_TIP)),
		0.0,
		"%s: fingers curl behind it" % stance
	)


## Quanto o ponto passa da alça do broquel para a frente, agora (o braço ainda anda: ler logo
## depois de achar o ponto).
func _ahead_of_grip(skeleton: Skeleton3D, point: Vector3) -> float:
	var buckler: Node3D = _held_buckler(skeleton)
	var grip: Node3D = buckler.find_child(WeaponHands.GRIP_MARKER, true, false)

	return (point - grip.global_position).dot(buckler.global_basis.z.normalized())


func _held_buckler(skeleton: Skeleton3D) -> Node3D:
	var holders: Array = _attachments_of(skeleton).filter(_is_on_bone.bind(WeaponHands.OFF_BONE))

	return (holders[0] as Node).get_child(0)


func _lowest_foot_lift(skeleton: Skeleton3D) -> float:
	var lowest: float = INF

	for bone in GROUND_BONES:
		var index: int = skeleton.find_bone(bone)
		var lift: Vector3 = (
			skeleton.get_bone_global_pose(index).origin
			- skeleton.get_bone_global_rest(index).origin
		)

		lowest = minf(lowest, (skeleton.global_basis * lift).y)

	return lowest


func _track_ending_with(animation: Animation, suffix: String) -> int:
	for track in animation.get_track_count():
		var path: String = String(animation.track_get_path(track))

		if path.ends_with(suffix) and animation.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			return track

	return -1


func _assert_held_in(skeleton: Skeleton3D, bone: StringName) -> void:
	var hand: Vector3 = (
		(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))).origin
	)
	var holders: Array = _attachments_of(skeleton).filter(_is_on_bone.bind(bone))
	var grip: Node3D = (holders[0] as Node).find_child(WeaponHands.GRIP_MARKER, true, false)

	assert_lt(grip.global_position.distance_to(hand), GRIP_TOLERANCE, "%s holds its grip" % bone)


## Onde o osso está depois dos modificadores (a pose lida do esqueleto por script vem antes deles).
func _bone_position(skeleton: Skeleton3D, bone: StringName) -> Vector3:
	var anchor: BoneAttachment3D = BoneAttachment3D.new()
	var position: Vector3

	anchor.bone_name = bone
	skeleton.add_child(anchor)
	await wait_frames(1)
	position = anchor.global_position
	anchor.free()

	return position


func _is_on_bone(attachment: BoneAttachment3D, bone: StringName) -> bool:
	return attachment.bone_name == bone


func _attachments_of(skeleton: Skeleton3D) -> Array:
	return skeleton.get_children().filter(
		func(child: Node) -> bool:
			return child is BoneAttachment3D and child.find_child("grip_main", true, false) != null
	)


func _bones_of(skeleton: Skeleton3D) -> Array:
	return _attachments_of(skeleton).map(
		func(holder: BoneAttachment3D) -> StringName: return holder.bone_name
	)


func _press(action: StringName) -> InputEventAction:
	var press: InputEventAction = InputEventAction.new()

	press.action = action
	press.pressed = true

	return press


func _hands_of(player: PlayerController) -> WeaponHands:
	return player.get_node("WeaponHands") as WeaponHands


func _advance(seconds: float) -> void:
	for step in ceili(seconds / STEP_SECONDS):
		_fighter.advance(STEP_SECONDS)


func _spawn_player() -> PlayerController:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var player: PlayerController = PLAYER_SCENE.instantiate()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	add_child_autofree(player)

	return player
