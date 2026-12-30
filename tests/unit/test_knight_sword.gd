extends GutTest
## O peso da espada muda o arco entre os acertos. A mira, os instantes em que
## a arma troca de lugar e as poses que recebem as emendas continuam os mesmos.

const MODEL: PackedScene = preload("res://features/floor/knight_model.tscn")
const TRUNK: Array[String] = ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head"]
const BLOWS: Array[StringName] = [
	&"cross_cuts",
	&"broken_vow",
	&"held_overhead",
	&"low_reap",
	&"rising_cleave",
	&"lunging_thrust",
	&"wide_spin",
	&"falling_judgement",
]

var _player: AnimationPlayer


func before_each() -> void:
	var model: KnightModel = MODEL.instantiate()
	add_child_autofree(model)
	model.arm(KnightArms.SWORD)
	_player = model.get_node(^"AnimationPlayer")


func test_every_swing_loads_the_shoulders_then_meets_the_old_contact_and_exit() -> void:
	for clip in BLOWS:
		var move: Dictionary = KnightMoves.MOVES[clip]
		var strikes: Array = move["strikes"]
		for strike: Vector4 in strikes:
			var before := strike.x - 0.15
			assert_gt(_difference(clip, before, 2), 5.0, "%s carga" % clip)
			assert_lt(_difference(clip, before, TRUNK.size()), 0.2, "%s mira" % clip)
			assert_lt(_difference(clip, strike.x, 2), 0.2, "%s contato" % clip)
			assert_gt(_difference(clip, strike.x + 0.1, 2), 2.0, "%s saída" % clip)
		var exit_time: float = strikes.back().x + move["carry"]
		assert_lt(_difference(clip, exit_time, 2), 0.2, "%s emenda" % clip)


func test_the_draw_begins_after_the_hand_reaches_the_sword_and_the_vow_lands_on_the_blast() -> void:
	var swap: Vector2 = KnightModel.SWAP_SECONDS[KnightModel.DRAW_CLIP]
	for seconds: float in [swap.x, swap.y]:
		assert_lt(_difference(KnightModel.DRAW_CLIP, seconds, 2), 0.2)
	assert_gt(_difference(KnightModel.DRAW_CLIP, 1.72, 2), 10.0)
	assert_gt(_difference(Boss.VOW_CLIP, 1.37, 2), 8.0)
	assert_lt(_difference(Boss.VOW_CLIP, Boss.VOW_BLAST.x, 2), 0.2)
	for clip: StringName in [KnightModel.DRAW_CLIP, Boss.VOW_CLIP]:
		assert_lt(_difference(clip, _player.get_animation(clip).length, 2), 0.2)


func test_quick_replies_leave_a_longer_warning_for_the_heavy_finish() -> void:
	var moves: Dictionary = KnightMoves.MOVES
	var combo: Dictionary = moves[&"broken_vow"]
	var hits: Array = combo["strikes"]
	var fast: float = (hits[1].x - hits[0].x) / combo["pace"]
	var slow: float = (hits[2].x - hits[1].x) / combo["pace"]
	assert_lt(fast, 0.6)
	assert_gt(slow, fast + 0.25)
	assert_gt(moves[&"low_reap"]["pace"], moves[&"held_overhead"]["pace"])


func _difference(clip: StringName, seconds: float, count: int) -> float:
	var original := _facing(KnightModel.MOVES.get_animation(clip), seconds, count)
	var current := _facing(_player.get_animation(clip), seconds, count)
	return rad_to_deg(original.angle_to(current))


func _facing(animation: Animation, seconds: float, count: int) -> Quaternion:
	var rotation := Quaternion.IDENTITY
	for i in count:
		var path := NodePath("Armature/Skeleton3D:" + TRUNK[i])
		var track := animation.find_track(path, Animation.TYPE_ROTATION_3D)
		rotation *= animation.rotation_track_interpolate(track, seconds)
	return rotation.normalized()
