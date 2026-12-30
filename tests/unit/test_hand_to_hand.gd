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
	assert_eq(kick.energy_at(target + way * 0.14), 0.0)
	_seek(Move.ROUNDHOUSE_KICK)
	assert_gt(_position("foot_r").z, 0.93)
	assert_lt(_position("foot_l").z, 0.12)
