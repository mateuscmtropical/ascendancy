extends GutTest
## Espada curta e broquel: três cortes em sequência, escudo que segura os golpes, armas presas nas
## mãos pela pegada, rastro no corte e a parada no golpe que nunca deixa o tempo preso.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const STEP_SECONDS: float = 1.0 / 60.0
const SLASH: UnarmedFighter.Attack = UnarmedFighter.Attack.SLASH
## A pegada cai a poucos centímetros do osso da mão.
const GRIP_TOLERANCE: float = 0.2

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


func test_three_slashes_asked_early_chain_rising_return_overhead() -> void:
	var expected: Array[UnarmedFighter.Move] = [
		UnarmedFighter.Move.SLASH_RISING,
		UnarmedFighter.Move.SLASH_RETURN,
		UnarmedFighter.Move.SLASH_OVERHEAD,
	]

	_fighter.request_attack(SLASH)
	_advance(0.1)
	_fighter.request_attack(SLASH)
	_advance(0.4)
	_fighter.request_attack(SLASH)
	_advance(2.5)

	assert_eq(_started_moves, expected)
	assert_false(_fighter.is_attacking(), "combo over")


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
	assert_eq(hands.animation_for(&"combat/Fight_Idle"), &"ual1/Sword_Idle")
	_assert_held_in(skeleton, WeaponHands.MAIN_BONE)
	_assert_held_in(skeleton, WeaponHands.OFF_BONE)

	hands.set_armed(false)
	await wait_frames(1)

	assert_eq(_attachments_of(skeleton).size(), 0, "weapons gone after sheathing")
	assert_eq(hands.animation_for(&"combat/Fight_Idle"), &"combat/Fight_Idle")


func test_armed_attack_button_slashes_and_leaves_a_trail() -> void:
	var player: PlayerController = _spawn_player()
	var hands: WeaponHands = _hands_of(player)
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")
	var press: InputEventAction = InputEventAction.new()

	press.action = &"attack_punch"
	press.pressed = true
	hands.set_armed(true)
	hands.take_input(press, true)

	assert_eq(fighter.current_move(), UnarmedFighter.Move.SLASH_RISING)

	await wait_seconds(UnarmedFighter.STRIKE_SECONDS_BY_MOVE[UnarmedFighter.Move.SLASH_RISING])

	assert_true(hands._trail.is_fading(), "the blade leaves a ribbon while it cuts")


func _assert_held_in(skeleton: Skeleton3D, bone: StringName) -> void:
	var hand: Vector3 = (
		(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))).origin
	)
	var holders: Array = _attachments_of(skeleton).filter(_is_on_bone.bind(bone))
	var grip: Node3D = (holders[0] as Node).find_child(WeaponHands.GRIP_MARKER, true, false)

	assert_lt(grip.global_position.distance_to(hand), GRIP_TOLERANCE, "%s holds its grip" % bone)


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
