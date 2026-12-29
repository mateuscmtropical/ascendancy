extends GutTest
## A velocidade do chefe vem do mundo. A bota de apoio precisa devolver a mesma
## distância nos clipes de cada arma, incluindo a escala do chefe.

const MODEL: PackedScene = preload("res://features/floor/knight_model.tscn")
const BOOTS: Array[StringName] = [&"ball_l", &"ball_r"]
const SAMPLES: int = 120

var _model: KnightModel
var _player: AnimationPlayer
var _skeleton: Skeleton3D


func before_each() -> void:
	_model = MODEL.instantiate()
	add_child_autofree(_model)
	_model.scale = Vector3.ONE * BossCatalog.of(&"boss_2")["size"]
	_player = _model.get_node(^"AnimationPlayer")
	_skeleton = _model._body.get_node(CharacterModel.SKELETON_PATH)


func test_each_boot_rolls_in_place_through_support(
	weapon: StringName = use_parameters([KnightArms.DAGGERS, KnightArms.SWORD])
) -> void:
	var speeds: Vector2 = BossCatalog.of(&"boss_2")["speed"]

	_model.arm(weapon)
	_check_support(&"Idle", 0.0, 1.0)
	_check_support(&"Walk", speeds.x, 7.0 / 12.0)
	_check_support(&"Run", speeds.y, 1.0 / 3.0)


func _check_support(clip: StringName, speed: float, share: float) -> void:
	var rate: float = CreatureStride.playback_speed("knight_model", clip, speed, _model.scale.x)
	var duration: float = _player.get_animation(clip).length
	var start: Vector3
	var drift: float = 0.0
	var highest: float = 0.0

	_player.play(clip, 0.0)
	for side in BOOTS.size():
		var bone: int = _skeleton.find_bone(BOOTS[side])

		for sample in roundi(share * SAMPLES) + 1:
			var time: float = duration * sample / SAMPLES
			var phase: float = fmod(time + side * duration * 0.5, duration)
			var ball: Vector3

			_player.seek(phase, true)
			ball = _skeleton.global_transform * _skeleton.get_bone_global_pose(bone).origin
			ball.z += time * speed / rate
			if sample == 0:
				start = ball
			drift = maxf(drift, ball.distance_to(start))
			highest = maxf(highest, absf(ball.y))

	assert_lt(drift, 0.006, "%s, deslocamento em metros" % clip)
	assert_lt(highest, 0.03, "%s, apoio da bota" % clip)


func test_the_knight_turns_the_stride_all_the_way_across_the_ring() -> void:
	var boss: Boss = Boss.new(&"boss_2")
	var feet: CreatureFeet

	boss.ground = func(_x: float, _z: float) -> float: return 0.0
	add_child_autofree(boss)
	boss.set_physics_process(false)
	feet = CreatureFeet.new(boss)
	boss.global_position += boss.global_basis.x * 0.04
	feet.walk(1.0 / 60.0, 2.4)
	assert_almost_eq(feet._stride._wanted, PI * 0.5, 0.001)

	feet.plant()
	feet.follow(1.0 / 60.0, 0.1)
	assert_true(feet._feet._arrives_on_one_foot)


func test_the_knight_loads_each_leg_and_bends_the_knee_in_swing(
	weapon: StringName = use_parameters([KnightArms.DAGGERS, KnightArms.SWORD])
) -> void:
	_model.arm(weapon)
	_check_step(&"Walk", "l", 0.0, 0.79)
	_check_step(&"Walk", "r", 0.5, 0.79)
	_check_step(&"Run", "l", 0.0, 0.66)
	_check_step(&"Run", "r", 0.5, 0.66)


func _check_step(clip: StringName, side: String, offset: float, swing: float) -> void:
	var duration: float = _player.get_animation(clip).length
	var direction: float = 1.0 if side == "l" else -1.0
	var label: String = "%s %s" % [clip, side]
	var hip: Vector3
	var knee: Vector3
	var ankle: Vector3
	var lift: float

	_player.play(clip, 0.0)
	_player.seek(duration * (offset + 0.25), true)
	assert_gt(_point("pelvis").x * direction, 0.015, label + " peso sobre o apoio")
	lift = _point("ball_" + side).y

	_player.seek(duration * fmod(offset + swing, 1.0), true)
	hip = _point("thigh_" + side)
	knee = _point("calf_" + side)
	ankle = _point("foot_" + side)
	lift = _point("ball_" + side).y - lift
	assert_gt(knee.z - hip.lerp(ankle, 0.5).z, 0.08, label + " flexão para a frente")
	assert_between(lift, 0.045, 0.22, label + " elevação da bota")


func _point(bone: String) -> Vector3:
	return _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).origin


## Owner, 2026-12-28: his run follows the fight he sent. Low, thrown forward, the arms flung back
## and the blades streaming after them.
func test_he_runs_low_with_both_arms_trailing(
	weapon: StringName = use_parameters([KnightArms.DAGGERS, KnightArms.SWORD])
) -> void:
	_model.arm(weapon)
	_player.play(&"Run", 0.0)

	for sample in 8:
		_player.seek(_player.get_animation(&"Run").length * sample / 8.0, true)
		_skeleton.force_update_all_bone_transforms()
		assert_gt(_point("neck_01").z - _point("pelvis").z, 0.25, "the trunk ahead of the hips")
		assert_lt(_point("Head").y, 1.45, "lower than he walks")

		for side: String in ["l", "r"]:
			var hand: Vector3 = _point("hand_" + side)

			assert_lt(hand.z, _point("upperarm_" + side).z - 0.3, side + " hand behind")
			assert_gt(absf(hand.x), 0.25, side + " wrist outside the greave")
			# the blade leaves the fist along the z of the hand
			assert_lt(_way("hand_" + side).z, -0.5, side + " blade streams behind")


func _way(bone: String) -> Vector3:
	return _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).basis.z.normalized()


func test_sheathed_sword_clears_ground_through_the_dagger_combo() -> void:
	var arms: KnightArms = _model.arms()
	var sword: Node3D = arms._pieces[KnightArms.SWORD][0]["node"]
	var tip: Node3D = sword.find_child(WeaponHands.BLADE_TIP_MARKER, true, false)
	var spine: int = _skeleton.find_bone(KnightArms.BACK_BONE)
	var local: Vector3 = sword.transform * tip.position

	for move: StringName in KnightMoves.MOVES:
		if KnightMoves.MOVES[move].get("with") != KnightArms.DAGGERS:
			continue
		var floor_gap: float = INF
		var length: float = _player.get_animation(move).length
		_player.play(move, 0.0)
		for sample in ceili(length * 60.0) + 1:
			_player.seek(minf(length, sample / 60.0), true)
			var blade: Vector3 = _skeleton.get_bone_global_pose(spine) * local
			floor_gap = minf(floor_gap, blade.y)
		assert_gt(floor_gap, 0.05, move)
