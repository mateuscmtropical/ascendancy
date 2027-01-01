extends GutTest
## The clips of the storm of the black knight (KnightModel.STORM, written by
## tools_src/knight_storm.py): each one starts as the one before is left, for they always follow one
## another, the blade goes through no part of him, his soles never sink, and the blows that land on
## the ground land on both feet. The edge is in test_blade_edge.gd, the point against the floor in
## test_blade_floor.gd.

const CLIPS: String = "knight/"
const BLADE: float = 1.415
const SAMPLE_SECONDS: float = 1.0 / 60.0
const STRING: Array[StringName] = [
	&"storm_onset", &"storm_fall", &"storm_step", &"storm_snare", &"storm_verdict"
]
## Between these he goes in a flash, and what he is next is another pose.
const HIDDEN_JOINS: Array[StringName] = [&"storm_verdict"]
const JOINT_METRES: float = 0.03
const SPINE_DEGREES: float = 3.0
const SUNK: float = -0.03
const GROUNDED: float = 0.06
## The cuts he gives with both feet down, by clip.
const ON_THE_GROUND: Dictionary[StringName, Array] = {
	&"storm_onset": [1.55, 2.2, 3.5],
	&"storm_fall": [1.9],
	&"storm_step": [1.0, 2.0, 3.05],
}
const BOOTS: Array[StringName] = [&"ball_l", &"ball_r"]
## The blade passes this near (m) the middle of a part of him at worst, for an instant, as he folds
## over a blow that is let fall.
const GRAZE: float = -0.03

var _poser: MeleePoser


func before_each() -> void:
	_poser = MeleePoser.new()
	_poser.learn_from_the_knight()
	add_child_autofree(_poser)


func test_every_blow_has_its_clip_to_the_end() -> void:
	for blow in STRING:
		var move: Dictionary = KnightMoves.MOVES[blow]

		assert_true(KnightModel.STORM.has_animation(blow), blow)
		assert_gte(_poser.length_of(CLIPS + blow), move["strikes"][-1].x + move["carry"], blow)

	assert_true(KnightModel.STORM.has_animation(&"Winded_from_storm_verdict"), "out of breath")


func test_each_blow_starts_as_the_one_before_is_left() -> void:
	for index in range(1, STRING.size()):
		if STRING[index] in HIDDEN_JOINS:
			continue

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


func test_the_blade_goes_through_no_part_of_him(blow: StringName = use_parameters(STRING)) -> void:
	var worst: float = INF
	var where: String = ""

	for moment in _poser.moments_of(CLIPS + blow):
		if _is_hidden(blow, moment):
			continue

		_poser.pose(CLIPS + blow, moment)

		for part in MeleePoser.PARTS:
			var away: float = _poser.blade_from(part, BLADE)

			if away < worst:
				worst = away
				where = "%s at %.2f s" % [part[0], moment]

	assert_gt(worst, GRAZE, "%s: into %s" % [blow, where])


func test_his_soles_do_not_sink_and_he_cuts_from_the_ground(
	blow: StringName = use_parameters(STRING)
) -> void:
	var flight: Array = KnightMoves.MOVES[blow].get("flight", [])
	var size: float = BossCatalog.of(&"boss_2")["size"]

	for moment in _poser.moments_of(CLIPS + blow):
		var lower: float

		_poser.pose(CLIPS + blow, moment)
		lower = _boots().min() + BossSteps.height_at(flight, moment) / size

		if lower < SUNK:
			fail_test("%s: a foot at %.3f m at %.2f s" % [blow, lower, moment])

			return

	for moment: float in ON_THE_GROUND.get(blow, []):
		_poser.pose(CLIPS + blow, moment)
		assert_lt(_boots().max(), GROUNDED, "%s at %.2f s" % [blow, moment])


## Gone in a flash of lightning then: nobody sees that pose.
func _is_hidden(blow: StringName, moment: float) -> bool:
	var storm: Dictionary = KnightMoves.MOVES[blow].get("storm", {})
	var blinks: Array = storm.get("blinks", []) + storm.get("snare", {}).get("plants", [])

	return blinks.any(func(blink: Variant) -> bool: return moment >= blink.x and moment <= blink.y)


func _boots() -> Array:
	return BOOTS.map(func(boot: StringName) -> float: return _poser.bone_origin(boot).y)


## The turn of the chest, and where the hips and the sword hand are.
func _marks() -> Array:
	return [
		_poser.bone_basis(&"spine_03").get_rotation_quaternion(),
		_poser.bone_origin(&"pelvis"),
		_poser.bone_origin(&"hand_r")
	]
