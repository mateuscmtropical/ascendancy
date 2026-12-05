extends GutTest
## Espada curta e broquel: três cortes em sequência, corte do corpo todo que prende os pés, mergulho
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


func test_a_slash_on_the_run_takes_the_whole_body_and_plants_the_feet() -> void:
	# Antes o corte andando saía só no tronco: o peito girava a volta inteira com as pernas correndo.
	_fighter.is_on_the_move = true
	_fighter.request_attack(SLASH)

	assert_true(_fighter.is_committed(), "the slash owns the whole body")
	assert_true(_fighter.holds_feet(), "the feet stop for the slash")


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
	HitStop.stop(get_tree(), 0.05)
	HitStop.stop(get_tree(), 5.0)
	await get_tree().create_timer(0.3, true, false, true).timeout

	assert_eq(Engine.time_scale, HitStop.STOPPED_TIME_SCALE, "the longer stop still holds")

	HitStop.release()

	assert_eq(Engine.time_scale, 1.0, "leaving gives the time back at once")

	HitStop.stop(get_tree(), 0.05)
	await get_tree().create_timer(0.3, true, false, true).timeout

	assert_eq(Engine.time_scale, 1.0, "a lone stop ends by itself")


func test_drawn_sword_and_buckler_sit_in_the_hands_and_sheathe_away() -> void:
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

	assert_eq(_attachments_of(skeleton).size(), 0, "weapons gone after sheathing")
	assert_eq(hands.animation_for(&"combat/Fight_Idle"), &"combat/Fight_Idle")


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
