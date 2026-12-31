extends GutTest
## The rush of the forsworn knight (tools_src/knight_rush.py) and what it leaves behind him
## (KnightWake).

const MODEL: PackedScene = preload("res://features/floor/knight_model.tscn")

var _model: KnightModel
var _player: AnimationPlayer


func before_each() -> void:
	_model = MODEL.instantiate()
	add_child_autofree(_model)
	_player = _model.get_node(^"AnimationPlayer")


## The effects and the feet of the rush are read off its clip: the seconds are those of the move.
func test_the_wake_of_the_rush_keeps_the_time_of_the_move() -> void:
	var move: Dictionary = KnightMoves.MOVES[KnightWake.RUSH]

	assert_almost_eq(KnightWake.LEAVES, move["steps"][0].x, 0.001)
	assert_almost_eq(KnightWake.LANDS, move["steps"][0].y, 0.001)
	assert_almost_eq(KnightWake.LEAPS, move["steps"][1].x, 0.001)
	assert_almost_eq(KnightWake.SLAMS, move["strikes"][-1].x, 0.001)
	assert_eq(move["hops"].size(), move["steps"].size(), "each step rises its own height")
	assert_eq(BossSteps.hop_of(move, 1), move["hops"][1])
	assert_true(_model.keeps_feet(KnightWake.RUSH))
	assert_false(_model.keeps_feet(&"twin_fangs"))


## The same for the four blows of the daggers that leave the ground.
func test_the_marks_of_the_leaps_keep_the_time_of_the_moves() -> void:
	for blow: StringName in KnightWake.LEAPS_BY_BLOW:
		var move: Dictionary = KnightMoves.MOVES[blow]
		var wake: Dictionary = KnightWake.LEAPS_BY_BLOW[blow]
		var marks: Array = ["slam", "ring", "cross", "lance"].filter(
			func(mark: String) -> bool: return wake.has(mark)
		)

		assert_almost_eq(wake["leaps"] as float, move["steps"][0].x as float, 0.001, blow)
		assert_eq(marks.size(), 1, "%s has a mark of its own" % blow)
		assert_eq(wake[marks[0]].size(), move["strikes"].size(), blow)

		for index in move["strikes"].size():
			assert_almost_eq(
				wake[marks[0]][index] as float, move["strikes"][index].x as float, 0.001, blow
			)

		assert_true(_model.keeps_feet(blow))


## Turning in the air he cuts at the chest of the hero, not over his head: hands at 0.95 to 1.45 m.
func test_the_lying_turn_passes_at_the_chest_of_the_hero() -> void:
	var skeleton: Skeleton3D = _model._body.get_node(CharacterModel.SKELETON_PATH)
	var move: Dictionary = KnightMoves.MOVES[&"whirling_fangs"]
	var size: float = BossCatalog.of(&"boss_2")["size"]

	_player.play(&"whirling_fangs")

	for strike: Vector4 in move["strikes"]:
		_player.seek(strike.x, true)
		skeleton.force_update_all_bone_transforms()

		for hand: String in ["hand_l", "hand_r"]:
			var bone: int = skeleton.find_bone(hand)
			var place: Vector3 = (
				skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
			)
			var above: float = place.y * size

			assert_gt(above, 0.95, "%s at %.2f s" % [hand, strike.x])
			assert_lt(above + move["hop"], 1.45, "%s at %.2f s" % [hand, strike.x])


func test_a_mark_burns_out_by_itself() -> void:
	var mark: KnightMark = KnightMark.leave(
		_model, Transform3D.IDENTITY, Vector2.ONE, 0.05, Vector3.ONE, KnightWake.MARK_COLOR
	)

	assert_eq(mark.get_parent(), _model)
	await wait_seconds(0.2)
	assert_false(is_instance_valid(mark))


## Where the body does not travel, the soles do not either (owner's brief, 28/12: up to 3 cm).
func test_the_feet_of_the_rush_stay_where_they_bear_his_weight() -> void:
	var skeleton: Skeleton3D = _model._body.get_node(CharacterModel.SKELETON_PATH)

	_player.play(KnightWake.RUSH)

	for held: Array in [["ball_r", 0.55, 0.78], ["ball_l", 1.37, 2.1], ["ball_r", 1.37, 2.3]]:
		var places: Array[Vector3] = []

		for sample in 24:
			_player.seek(lerpf(held[1], held[2], sample / 23.0), true)
			skeleton.force_update_all_bone_transforms()
			places.append(skeleton.get_bone_global_pose(skeleton.find_bone(held[0])).origin)

		for place in places:
			assert_lt(place.distance_to(places[0]), 0.03, "%s from %.2f s" % [held[0], held[1]])


func test_the_slam_of_the_rush_burns_the_floor_once() -> void:
	watch_signals(_model.wake())
	_player.play(KnightWake.RUSH)

	for second: float in [0.05, 0.12, 0.3, 1.0, 1.3]:
		_player.seek(second, true)
		_model.wake()._process(0.0)

	assert_eq(_marks(), 0, "before it")
	assert_signal_emit_count(_model.wake(), "leapt", 2, "at the prey and up")
	_player.seek(1.4, true)
	_model.wake()._process(0.0)

	assert_eq(_marks(), 1)
	assert_true(_model.wake()._light.visible)


func test_a_moment_of_a_clip_passes_once_each_time_round() -> void:
	assert_true(KnightWake.passes(0.5, 0.4, 0.5))
	assert_false(KnightWake.passes(0.5, 0.5, 0.6))
	assert_true(KnightWake.passes(0.03, 0.9, 0.05), "the clip came round")
	assert_false(KnightWake.passes(0.5, 0.9, 0.05))


func _marks() -> int:
	return _model.wake().find_children("*", "KnightMark", false, false).size()
