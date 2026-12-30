extends GutTest
## Sobre os dados importados de verdade, sem fabricar poses no teste.
const HandToHand = preload("res://features/player/hand_to_hand.gd")
const SOURCE: AnimationLibrary = preload("res://art/animations/combat.glb")

var _hero: AnimationLibrary


func before_all() -> void:
	_hero = HandToHand.build(SOURCE)


func test_only_the_ten_hero_attacks_change_and_keep_contact() -> void:
	var changed := 0
	for key in SOURCE.get_animation_list():
		var clip := _hero.get_animation(key)
		var old := SOURCE.get_animation(key)
		if old == clip:
			continue
		changed += 1
		var move: FighterMoves.Move = FighterMoves.ANIMATION_BY_MOVE.find_key(
			StringName("combat/" + key)
		)
		var hit: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[move]
		assert_eq(clip.length, old.length)
		assert_eq(clip.get_track_count(), old.get_track_count())
		for i in clip.get_track_count():
			if clip.track_get_type(i) == Animation.TYPE_ROTATION_3D:
				var turn := old.rotation_track_interpolate(i, hit)
				assert_gt(absf(turn.dot(clip.rotation_track_interpolate(i, hit))), 0.99999, key)
			elif clip.track_get_type(i) == Animation.TYPE_POSITION_3D:
				var pos := old.position_track_interpolate(i, hit)
				assert_lt(pos.distance_to(clip.position_track_interpolate(i, hit)), 0.0001, key)
	assert_eq(changed, 10)
	assert_eq(_hero.get_animation(&"Fight_Idle"), SOURCE.get_animation(&"Fight_Idle"))


func test_the_next_blow_carries_the_step_and_the_raised_knee() -> void:
	_check_link(&"Punch_Jab", &"Punch_Cross", 0.36, "thigh_l")
	_check_link(&"Kick_Front", &"Kick_Roundhouse", 0.56, "calf_r")


func _check_link(first: StringName, second: StringName, at: float, bone: String) -> void:
	var previous := _hero.get_animation(first)
	var next := _hero.get_animation(second)
	var path := NodePath("Armature/Skeleton3D:" + bone)
	var track := previous.find_track(path, Animation.TYPE_ROTATION_3D)
	var pose := previous.rotation_track_interpolate(track, at)
	track = next.find_track(path, Animation.TYPE_ROTATION_3D)
	var start := next.rotation_track_interpolate(track, 0.0)
	var guard := SOURCE.get_animation(second).rotation_track_interpolate(track, 0.0)
	assert_lt(start.angle_to(pose), 0.06, second)
	assert_gt(guard.angle_to(pose), 0.1, first)


func test_gauntlets_load_the_shoulder_and_leave_the_same_jab_window() -> void:
	var player: PlayerController = load("res://features/player/player.tscn").instantiate()
	add_child_autofree(player)
	var inventory: Inventory = player.get_node("Inventory")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")
	var body := HeroFeet.of(player._model).strike
	fighter.request_attack(UnarmedFighter.Attack.PUNCH)
	var bare := body.unarmed_turn
	assert_gt(bare.length(), 0.01)
	fighter.cancel()
	fighter.advance(ComboRhythm.COMBO_SECONDS + 0.1)
	inventory.add_item(&"manoplas_ferro", 1)
	inventory.equip(&"manoplas_ferro")
	fighter.request_attack(UnarmedFighter.Attack.PUNCH)
	assert_eq(fighter.current_move(), FighterMoves.Move.JAB)
	assert_gt(body.unarmed_turn.length(), bare.length() * 1.5)
	assert_true(fighter.windows.can_cancel_into_dash(fighter))
	fighter.advance(0.18 / fighter.animation_speed_of(fighter.current_move()))
	assert_false(fighter.windows.can_cancel_into_dash(fighter))
	fighter.advance(0.05)
	assert_true(fighter.windows.can_cancel_into_dash(fighter))
