extends GutTest
## Sobre os dados importados de verdade, sem fabricar poses no teste.
# gdlint: disable=constant-name
const Move = FighterMoves.Move
# gdlint: enable=constant-name
const HandToHand = preload("res://features/player/hand_to_hand.gd")
const PLAYER: PackedScene = preload("res://features/player/player.tscn")
const SOURCE: AnimationLibrary = preload("res://art/animations/combat.glb")

var _hero: AnimationLibrary
var _model: CharacterModel


func before_all() -> void:
	_model = preload("res://features/player/character_model.tscn").instantiate()
	_model.body_scene = preload("res://art/characters/adventurer_male.gltf")
	add_child(_model)
	HandToHand.dress(_model._animation_player, _model.skeleton())
	_hero = _model._animation_player.get_animation_library(&"combat")


func after_all() -> void:
	_model.free()


func test_only_the_ten_hero_attacks_and_guard_change_and_keep_their_timing() -> void:
	var changed := 0
	for key in SOURCE.get_animation_list():
		var clip := _hero.get_animation(key)
		var old := SOURCE.get_animation(key)
		if old == clip:
			continue
		changed += 1
		assert_eq(clip.length, old.length)
		assert_eq(clip.get_track_count(), old.get_track_count())
		if key == &"Fight_Idle":
			continue
		var move: Move = FighterMoves.ANIMATION_BY_MOVE.find_key(StringName("combat/" + key))
		var hit: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[move]
		var hips := clip.find_track(^"Armature/Skeleton3D:pelvis", Animation.TYPE_ROTATION_3D)
		var turn := old.rotation_track_interpolate(hips, hit)
		assert_gt(turn.angle_to(clip.rotation_track_interpolate(hips, hit)), deg_to_rad(10.0), key)
		assert_gte(clip.track_find_key(hips, hit, Animation.FIND_MODE_EXACT), 0, key)
	assert_eq(changed, 11)


func _seek(move: Move, offset: float = 0.0) -> void:
	var player := _model._animation_player
	player.play(FighterMoves.ANIMATION_BY_MOVE[move], 0.0)
	player.seek(MoveTimes.STRIKE_SECONDS_BY_MOVE[move] + offset, true)


func _position(bone: String) -> Vector3:
	var rig := _model.skeleton()
	return _model.to_local(
		rig.global_transform * rig.get_bone_global_pose(rig.find_bone(bone)).origin
	)


func test_ground_and_air_kicks_reach_the_head_with_the_body_leaning_back() -> void:
	for move in FighterMoves.FLYING_BY_KICK:
		var side := "_l" if move == Move.SIDE_KICK else "_r"
		for blow: Move in [move, FighterMoves.FLYING_BY_KICK[move]]:
			_seek(blow)
			assert_gt(_position("foot" + side).y, 1.52)
			assert_gt(_position("pelvis").z - _position("Head").z, 0.32)
		_seek(move)
		var support := "foot_r" if side == "_l" else "foot_l"
		assert_between(_position(support).y, 0.07, 0.11)


func test_the_cross_stays_out_for_six_frames_and_the_uppercut_drives_up() -> void:
	for frame in 6:
		_seek(Move.CROSS, frame * FighterMoves.ANIMATION_SPEED_BY_MOVE[Move.CROSS] / 60.0)
		assert_gt(_position("hand_r").z, 0.94)
		assert_gt(_position("hand_r").distance_to(_position("upperarm_r")), 0.47)
	for move: Move in [Move.JAB, Move.CROSS, Move.HOOK, Move.UPPERCUT]:
		_seek(move, -0.115)
		var start := _position("pelvis").y
		var axis := _position("thigh_l") - _position("thigh_r")
		_seek(move)
		assert_lt(start, 0.83)
		assert_gt(axis.angle_to(_position("thigh_l") - _position("thigh_r")), deg_to_rad(38.0))
		if move == Move.UPPERCUT:
			assert_gt(_position("pelvis").y - start, 0.24)


func test_jab_retracts_first_and_the_two_finishers_follow_through() -> void:
	_seek(Move.JAB)
	var out := _position("hand_l").z
	_seek(Move.JAB, 0.12)
	assert_gt(out - _position("hand_l").z, 0.24)
	_seek(Move.CROSS, 0.12)
	assert_gt(_position("hand_r").z, 0.94)
	_seek(Move.HOOK)
	var hook := _position("hand_l")
	assert_gt(hook.z, 0.70)
	_seek(Move.HOOK, 0.08)
	assert_gt(hook.x - _position("hand_l").x, 0.30)
	_seek(Move.UPPERCUT)
	var upper := _position("hand_r")
	_seek(Move.UPPERCUT, 0.085)
	assert_gt(_position("hand_r").y - upper.y, 0.14)
	assert_gt(_position("hand_r").y - _position("Head").y, 0.25)


func test_kick_load_and_support_distinguish_the_six_attacks() -> void:
	_seek(Move.FRONT_KICK, -0.10)
	assert_gt(_position("calf_r").y - _position("foot_r").y, 0.35)
	_seek(Move.FLYING_FRONT_KICK, -0.14)
	var lead := _position("foot_l")
	_seek(Move.FLYING_FRONT_KICK)
	assert_gt(lead.z - _position("foot_l").z, 0.45)
	for move: Move in [Move.ROUNDHOUSE_KICK, Move.FLYING_ROUNDHOUSE_KICK]:
		_seek(move, -0.08)
		assert_lt(_position("foot_r").x, -0.35)
		_seek(move, 0.08)
		assert_gt(_position("foot_r").x, 0.30)
	_seek(Move.FLYING_ROUNDHOUSE_KICK)
	assert_gt(_position("foot_l").y, 0.75)
	_seek(Move.SIDE_KICK)
	assert_lt(_position("foot_r").y, 0.10)
	_seek(Move.FLYING_SIDE_KICK)
	assert_gt(_position("foot_r").y, 0.90)
	assert_lt(_position("foot_r").z, -0.45)


func test_kicks_transfer_weight_without_resetting_the_pose_between_clips() -> void:
	for move: Move in [Move.FRONT_KICK, Move.ROUNDHOUSE_KICK]:
		var next := Move.ROUNDHOUSE_KICK if move == Move.FRONT_KICK else Move.SIDE_KICK
		_seek(move, MoveTimes.CHAIN_SECONDS_BY_MOVE[move] - MoveTimes.STRIKE_SECONDS_BY_MOVE[move])
		var at_link: Dictionary[String, Vector3] = {}
		for bone in ["pelvis", "Head", "hand_l", "hand_r", "calf_l", "calf_r", "foot_l", "foot_r"]:
			at_link[bone] = _position(bone)
		_seek(next, -MoveTimes.STRIKE_SECONDS_BY_MOVE[next])
		for bone in at_link:
			assert_lt(_position(bone).distance_to(at_link[bone]), 0.002, bone)


func test_side_kick_shifts_weight_as_soon_as_the_right_foot_lands() -> void:
	var start := -MoveTimes.STRIKE_SECONDS_BY_MOVE[Move.SIDE_KICK]
	_seek(Move.SIDE_KICK, start)
	var planted := _position("foot_r")
	var ankle := _position("foot_l")
	_seek(Move.SIDE_KICK, start + 4.0 / 60.0)
	assert_lt(_position("foot_r").distance_to(planted), 0.002)
	assert_gt(_position("foot_l").y - ankle.y, 0.06)


func test_counterweight_does_not_flip_the_wrist_or_elbow() -> void:
	for key in _hero.get_animation_list():
		if not String(key).begins_with("Kick_"):
			continue
		var clip := _hero.get_animation(key)
		for bone in ["lowerarm_l", "lowerarm_r", "hand_l", "hand_r"]:
			var path := NodePath("Armature/Skeleton3D:" + bone)
			var track := clip.find_track(path, Animation.TYPE_ROTATION_3D)
			var last := clip.rotation_track_interpolate(track, 0.0)
			var worst := 0.0
			for frame in range(1, ceili(clip.length * 60.0) + 1):
				var pose := clip.rotation_track_interpolate(track, frame / 60.0)
				worst = maxf(worst, pose.angle_to(last))
				last = pose
			assert_lt(worst, deg_to_rad(52.0), "%s %s" % [key, bone])


func test_guard_makes_room_for_the_gauntlets_around_the_chin() -> void:
	var player := _model._animation_player
	player.play(&"combat/Fight_Idle", 0.0)
	for frame in 42:
		player.seek(frame / 30.0, true)
		for bone in ["hand_l", "hand_r"]:
			var away := _position(bone) - _position("Head")
			assert_gt(away.length(), 0.30)
			assert_gt(away.z, 0.20)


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
	var player: PlayerController = PLAYER.instantiate()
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


func test_boot_follows_the_kicking_foot_and_stops_on_cancel() -> void:
	var player: PlayerController = PLAYER.instantiate()
	add_child_autofree(player)
	var inventory: Inventory = player.get_node("Inventory")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")
	var body := HeroFeet.of(player._model).strike
	fighter.request_attack(UnarmedFighter.Attack.KICK)
	var bare := body.unarmed_turn
	assert_gt(bare.length(), 0.01)
	fighter.cancel()
	fighter.advance(ComboRhythm.COMBO_SECONDS + 0.1)
	inventory.add_item(&"botas_couro", 1)
	inventory.equip(&"botas_couro")
	fighter.request_attack(UnarmedFighter.Attack.KICK)
	assert_gt(body.unarmed_turn.length(), bare.length() * 1.5)
	var arc := player.get_node("BlowFeel/LimbArc")
	for move in UnarmedFighter.CHAIN_BY_ATTACK[UnarmedFighter.Attack.KICK]:
		assert_eq(fighter.current_move(), move)
		var foot := "foot_l" if move == FighterMoves.Move.SIDE_KICK else "foot_r"
		assert_eq(String(arc._anchor.bone_name), foot)
		var hit: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[move]
		fighter.advance(hit - 0.04)
		arc._physics_process(0.01)
		assert_true(arc._trail.is_cutting_now())
		if move != FighterMoves.Move.SIDE_KICK:
			fighter.advance(MoveTimes.CHAIN_SECONDS_BY_MOVE[move] - hit)
			fighter.request_attack(UnarmedFighter.Attack.KICK)
			fighter.advance(0.05)
	fighter.cancel()
	assert_false(arc._trail.is_cutting_now())


func test_the_roundhouse_reaches_the_recoiling_target_without_widening_the_kick() -> void:
	var fighter := UnarmedFighter.new()
	add_child_autofree(fighter)
	fighter.request_attack(UnarmedFighter.Attack.KICK)
	var way := Vector3(0.45132, 0.0, 0.89236)
	var target := Vector3(0.69153, 0.95, 1.22986)
	var kick := fighter.impact_of(Move.ROUNDHOUSE_KICK, Vector3.ZERO, way)
	var front := fighter.impact_of(Move.FRONT_KICK, Vector3.ZERO, way)
	assert_eq(front.energy_at(target), 0.0)
	assert_gt(kick.energy_at(target), 0.0)
	assert_eq(kick.radius, front.radius)
	assert_false(kick.is_cut())
	assert_false(kick.is_edged)
	assert_eq(kick.energy_at(target + way * 0.14), 0.0)
	_seek(Move.ROUNDHOUSE_KICK)
	assert_gt(_position("foot_r").z, 0.93)
	assert_lt(_position("foot_l").z, 0.12)


func test_neither_side_kick_dips_in_the_last_five_frames() -> void:
	for move: Move in [Move.SIDE_KICK, Move.FLYING_SIDE_KICK]:
		var previous := 0.0
		for frame in range(-5, 1):
			_seek(move, frame / 60.0)
			var height := _position("foot_l").y
			assert_gt(height, previous)
			previous = height


func test_ribbon_reaches_the_knuckles_and_discards_the_part_inside_the_body() -> void:
	var ribbon := preload("res://features/player/limb_ribbon.gd").new()
	ribbon.model = _model
	ribbon.width = 0.16
	ribbon.taper = 0.65
	ribbon.clearance = 0.31
	add_child_autofree(ribbon)
	var marker := Node3D.new()
	add_child_autofree(marker)
	ribbon.follow(marker, marker)
	for move: Move in [Move.CROSS, Move.ROUNDHOUSE_KICK, Move.SIDE_KICK, Move.FLYING_SIDE_KICK]:
		var bone := (
			"hand_r"
			if move == Move.CROSS
			else ("foot_r" if move == Move.ROUNDHOUSE_KICK else "foot_l")
		)
		var rig := _model.skeleton()
		var rate: float = FighterMoves.ANIMATION_SPEED_BY_MOVE.get(move, 1.0)
		ribbon.start_cut()
		for frame in range(-6, 1):
			_seek(move, frame / 60.0 * rate)
			var limb := rig.global_transform * rig.get_bone_global_pose(rig.find_bone(bone))
			ribbon._process(1.0 / 60.0)
			marker.global_position = limb * (Vector3.UP * (0.074 if move == Move.CROSS else 0.10))
			ribbon._catch_up()
		var tips := ribbon._place_tips
		var bases := ribbon._place_bases
		assert_gt(tips.size(), 10)
		assert_lt(marker.global_position.distance_to((tips[-1] + bases[-1]) * 0.5), 0.001)
		for i in range(1, tips.size()):
			assert_gt(_model.to_local(tips[i].lerp(bases[i], 0.5)).z, 0.29)
			assert_lt((tips[i] - bases[i]).angle_to(tips[i - 1] - bases[i - 1]), deg_to_rad(12.0))
		ribbon.stop_cut()
