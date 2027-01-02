extends GutTest
## One more string of blows of the forsworn knight (KnightWaltzMoves, tools_src/knight_waltz.py;
## owner, 2027-01-02: "acho que pode adicionar aquele combo do vídeo como mais um combo do Aldric"):
## it goes on by itself to its end, its clips run into one another, the blade goes through neither
## him nor the floor, it lies on his shoulder between the parts, and he ends it on his feet.

const STRING: Array[StringName] = [&"waltz_reel", &"waltz_leap", &"waltz_fall"]
const CLIPS: String = "knight/"
const BLADE: float = 1.415
const JOINT_METRES: float = 0.03
const SPINE_DEGREES: float = 3.0
const SUNK: float = -0.03
## The blade may graze him, and go into the floor where it is let fall.
const GRAZE: float = -0.03
const SCRAPE: float = -0.03
const PLANTED: float = -0.1
const BOOTS: Array[StringName] = [&"ball_l", &"ball_r"]
const SHOULDER: StringName = &"upperarm_r"
const LYING: float = 0.36
const FROM_THE_JOINT: float = 0.2
## When the blade is on his shoulder, by clip (s).
const ON_THE_SHOULDER: Dictionary[StringName, Vector2] = {
	&"waltz_reel": Vector2(2.27, 2.4),
	&"waltz_leap": Vector2(0.0, 0.17),
	&"waltz_fall": Vector2(0.95, 1.2),
}
## In the air his body lies: the hips no higher over the head than this (m) at the top of a leap.
const LEAPS: Array[float] = [1.25, 2.1]
const LIES: float = 0.25
const ROLL: float = 0.6

var _poser: MeleePoser


func before_each() -> void:
	_poser = MeleePoser.new()
	_poser.learn_from_the_knight()
	add_child_autofree(_poser)


func test_it_is_one_more_and_takes_none_away() -> void:
	for phase: int in [2, 3]:
		var moves: Dictionary = BossCatalog.moves_in_phase(&"boss_2", phase)

		for blow: StringName in STRING + [&"cross_cuts", &"held_overhead", &"broken_vow"]:
			assert_true(moves.has(blow), "%s in phase %d" % [blow, phase])

	assert_eq(BossCatalog.of(&"boss_2")["opens"], {2: STRING[0], 3: &"storm_onset"})


func test_each_blow_leads_to_the_next_and_only_the_first_is_chosen() -> void:
	for index in STRING.size():
		var next: StringName = KnightMoves.MOVES[STRING[index]].get("leads", &"")

		assert_eq(next, STRING[index + 1] if index + 1 < STRING.size() else &"")

	for distance: float in [0.5, 3.0, 5.0, 30.0]:
		for blow in STRING.slice(1):
			assert_false(BossCatalog.moves_in_reach(&"boss_2", 2, distance, false).has(blow), blow)

	assert_true(BossCatalog.moves_in_reach(&"boss_2", 2, 3.0, false).has(STRING[0]))


func test_nothing_is_marked_on_the_floor_before_it() -> void:
	for blow in STRING:
		for warning: String in ["storm", "waves", "rift"]:
			assert_false(KnightMoves.MOVES[blow].has(warning), "%s: %s" % [blow, warning])


func test_who_rolls_a_blow_is_out_of_reach_of_the_next_or_may_roll_again() -> void:
	var before: float = -INF
	var start: float = 0.0

	for blow in STRING:
		var move: Dictionary = KnightMoves.MOVES[blow]

		for index: int in move["strikes"].size():
			var strike: Vector4 = move["strikes"][index]

			if start + strike.x - before < ROLL:
				assert_lt(
					move["steps"][index].z + strike.z,
					BossSteps.STOP_SHORT + PlayerDodge.ROLL_DISTANCE,
					"%s at %.2f s" % [blow, strike.x]
				)

			before = start + strike.x

		start += move["strikes"][-1].x + move["carry"]


func test_each_clip_starts_as_the_one_before_is_left() -> void:
	for index in range(1, STRING.size()):
		var before: StringName = STRING[index - 1]
		var move: Dictionary = KnightMoves.MOVES[before]
		var held: Array
		var now: Array

		_poser.pose(CLIPS + before, move["strikes"][-1].x + move["carry"])
		held = _marks()
		_poser.pose(CLIPS + STRING[index], 0.0)
		now = _marks()

		assert_lt(rad_to_deg(now[0].angle_to(held[0])), SPINE_DEGREES, STRING[index])
		assert_lt(now[1].distance_to(held[1]), JOINT_METRES, "%s: hips" % STRING[index])
		assert_lt(now[2].distance_to(held[2]), JOINT_METRES, "%s: sword hand" % STRING[index])


func test_the_blade_goes_through_neither_him_nor_the_floor(
	blow: StringName = use_parameters(STRING)
) -> void:
	var into_him: Array = [INF, ""]
	var into_the_floor: Array = [INF, ""]
	var deepest: float = PLANTED if KnightMoves.MOVES[blow].get("slams", false) else SCRAPE

	for moment in _poser.moments_of(CLIPS + blow):
		var point: float

		_poser.pose(CLIPS + blow, moment)
		point = _poser.blade_point(BLADE).y + _flown(blow, moment)

		if point < into_the_floor[0]:
			into_the_floor = [point, "%.2f s" % moment]

		for part in MeleePoser.PARTS:
			var away: float = _poser.blade_from(part, BLADE)

			if away < into_him[0]:
				into_him = [away, "%s at %.2f s" % [part[0], moment]]

	assert_gt(into_him[0], GRAZE, "%s: into %s" % [blow, into_him[1]])
	assert_gt(into_the_floor[0], deepest, "%s: the point at %s" % [blow, into_the_floor[1]])


func test_his_soles_do_not_sink(blow: StringName = use_parameters(STRING)) -> void:
	var lowest: float = INF

	for moment in _poser.moments_of(CLIPS + blow):
		_poser.pose(CLIPS + blow, moment)

		for boot in BOOTS:
			lowest = minf(lowest, _poser.bone_origin(boot).y + _flown(blow, moment))

	assert_gt(lowest, SUNK, blow)


func test_the_blade_lies_on_his_shoulder_between_the_parts() -> void:
	for blow in ON_THE_SHOULDER:
		for moment: float in [ON_THE_SHOULDER[blow].x, ON_THE_SHOULDER[blow].y]:
			_poser.pose(CLIPS + blow, moment)
			assert_lt(
				_poser.blade_point(LYING).distance_to(_poser.bone_origin(SHOULDER)),
				FROM_THE_JOINT,
				"%s at %.2f s" % [blow, moment]
			)
			assert_lt(_poser.blade_direction().y, 0.05, "and level")


func test_his_body_lies_in_the_air_in_both_leaps() -> void:
	for moment in LEAPS:
		_poser.pose(CLIPS + STRING[1], moment)
		assert_lt(
			_poser.bone_origin(&"Head").y - _poser.bone_origin(&"pelvis").y, LIES, "%.2f s" % moment
		)


## "sem pose de cansaço no fim": he is up with the blade in the air as soon as the fire is out.
func test_he_ends_it_on_his_feet() -> void:
	var back: Vector2 = KnightReturns.BY_CLIP[STRING[2]]
	var fallen: float = _head_at(KnightMoves.MOVES[STRING[2]]["strikes"][-1].x + 0.1)

	assert_lt(fallen, 1.1)
	assert_gt(_head_at(back.y), 1.45)
	assert_gt(_head_at(2.47), 1.4, "half a second after the blow")
	assert_gt(_poser.blade_direction().y, 0.4, "and the sword with him")


func _head_at(moment: float) -> float:
	_poser.pose(CLIPS + STRING[2], moment)

	return _poser.bone_origin(&"Head").y


## How high the leap has him then, at the size of the clips.
func _flown(blow: StringName, moment: float) -> float:
	var flight: Array = KnightMoves.MOVES[blow].get("flight", [])

	return BossSteps.height_at(flight, moment) / BossCatalog.of(&"boss_2")["size"]


## The turn of the chest, and where the hips and the sword hand are.
func _marks() -> Array:
	return [
		_poser.bone_basis(&"spine_03").get_rotation_quaternion(),
		_poser.bone_origin(&"pelvis"),
		_poser.bone_origin(&"hand_r")
	]
