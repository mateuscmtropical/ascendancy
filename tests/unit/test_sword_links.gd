extends GutTest
## The two other combos of the one-handed sword and how the fighter goes round the three: pressing
## on never repeats a combo right away. Their clips of before (tools_src/sword_links.py), which the
## bodies that are not the hero still ask for: each cut starts on the pose the one before holds, the
## feet stay down and the blade stays off the ground. The hero's are in test_sword_flow.gd.

const LINKS_LIBRARY: AnimationLibrary = preload("res://art/animations/sword_links.glb")
const FLOW_LIBRARY: AnimationLibrary = preload("res://art/animations/sword_flow.glb")
const CHARACTER_SCENE: PackedScene = preload("res://art/characters/adventurer_male.gltf")
const STEP_SECONDS: float = 1.0 / 60.0
const SAMPLE_SECONDS: float = 1.0 / 30.0
const BLADE_LENGTH: float = 0.7
const SHOULDER_SWEEP_DEGREES: float = 60.0
const BLADE_TIP_MIN_HEIGHT: float = -0.05
const SPINE_TOLERANCE_DEGREES: float = 3.0
## Of the foot that is on the ground, and never both this high: no blow jumps (owner).
const GROUNDED_HEIGHT: float = 0.06

# gdlint: disable=constant-name
const Move = FighterMoves.Move
# gdlint: enable=constant-name

var _skeleton: Skeleton3D
var _player: AnimationPlayer
var _started: Array[Move] = []


func before_each() -> void:
	var holder: Node3D = Node3D.new()
	var body: Node3D = CHARACTER_SCENE.instantiate()

	_started.clear()
	_player = AnimationPlayer.new()
	body.name = &"Body"
	holder.add_child(body)
	holder.add_child(_player)
	add_child_autofree(holder)
	_player.root_node = NodePath("../Body")
	_player.add_animation_library(&"links", LINKS_LIBRARY)
	_player.add_animation_library(&"flow", FLOW_LIBRARY)
	_skeleton = body.find_children("*", "Skeleton3D", true, false)[0]


func test_pressing_on_goes_round_the_three_combos() -> void:
	_press_for(9.0)

	var asked: Array = FighterMoves.CUT_ROUTES[0] + FighterMoves.CUT_ROUTES[1]

	asked += FighterMoves.CUT_ROUTES[2] + [Move.SLASH_DIAGONAL]

	assert_eq(_started.slice(0, asked.size()), asked)


func test_the_quick_pair_lands_twice_as_fast() -> void:
	var pair: float = (
		ComboRhythm.link_seconds(Move.SNAP_DOWN)
		- MoveTimes.STRIKE_SECONDS_BY_MOVE[Move.SNAP_DOWN]
		+ MoveTimes.STRIKE_SECONDS_BY_MOVE[Move.SNAP_UP]
	)

	assert_lt(pair, 0.32, "seconds between the two cuts")


func test_the_times_are_the_clip_times(move: Move = use_parameters(_new_moves())) -> void:
	var length: float = _player.get_animation(FighterMoves.ANIMATION_BY_MOVE[move]).length

	assert_almost_eq(MoveTimes.LENGTH_SECONDS_BY_MOVE[move], length, SAMPLE_SECONDS)


func test_each_cut_starts_where_the_one_before_is_held() -> void:
	for route: Array in FighterMoves.CUT_ROUTES.slice(1):
		for step in route.size() - 1:
			var held: Quaternion
			var opened: Quaternion

			_pose(route[step], MoveTimes.CHAIN_SECONDS_BY_MOVE[route[step]])
			held = _turn(&"spine_03")
			_pose(route[step + 1], 0.0)
			opened = _turn(&"spine_03")

			assert_lt(
				rad_to_deg(held.angle_to(opened)), SPINE_TOLERANCE_DEGREES, Move.keys()[route[step]]
			)


func test_the_whole_trunk_cuts(move: Move = use_parameters(_new_moves())) -> void:
	var turns: Array[float] = []

	for seconds in _moments(MoveTimes.CHAIN_SECONDS_BY_MOVE[move]):
		var shoulders: Vector3

		_pose(move, seconds)
		shoulders = _origin(&"upperarm_l") - _origin(&"upperarm_r")
		turns.append(rad_to_deg(atan2(shoulders.x, shoulders.z)))

	assert_gt(turns.max() - turns.min(), SHOULDER_SWEEP_DEGREES, "degrees of the shoulder line")


func test_no_blow_jumps_nor_buries_the_blade(move: Move = use_parameters(_new_moves())) -> void:
	var highest: float = 0.0
	var lowest_tip: float = INF
	var rest: float = _skeleton.get_bone_global_rest(_skeleton.find_bone(&"ball_l")).origin.y

	for seconds in _moments(MoveTimes.LENGTH_SECONDS_BY_MOVE[move]):
		var hand: Transform3D

		_pose(move, seconds)
		hand = _skeleton.get_bone_global_pose(_skeleton.find_bone(&"hand_r"))
		highest = maxf(highest, minf(_origin(&"ball_l").y, _origin(&"ball_r").y) - rest)
		lowest_tip = minf(lowest_tip, (hand * Vector3(0.0, 0.08, BLADE_LENGTH)).y)

	assert_lt(highest, GROUNDED_HEIGHT, "metres of the lower foot")
	assert_gt(lowest_tip, BLADE_TIP_MIN_HEIGHT, "metres of the point")


func test_every_hold_has_its_clip(move: Move = use_parameters(_new_moves())) -> void:
	for hold: WeaponPoses.Hold in [
		WeaponPoses.Hold.SHIELD, WeaponPoses.Hold.FREE, WeaponPoses.Hold.DUAL
	]:
		for weapon: String in ["espada_curta", WeaponMounts.BACK_WEAPONS[0]]:
			var clips: Dictionary = WeaponPoses.move_clips(hold, weapon)
			var clip: StringName = clips.get(move, FighterMoves.ANIMATION_BY_MOVE[move])

			assert_true(_player.has_animation(clip), "%s with %s" % [clip, weapon])


func _new_moves() -> Array:
	return FighterMoves.CUT_ROUTES[1] + FighterMoves.CUT_ROUTES[2]


func _press_for(seconds: float) -> void:
	var fighter: UnarmedFighter = UnarmedFighter.new()

	add_child_autofree(fighter)
	fighter.move_started.connect(func(move: Move) -> void: _started.append(move))

	for step in roundi(seconds / STEP_SECONDS):
		if step % 6 == 0:
			fighter.request_attack(UnarmedFighter.Attack.SLASH)

		fighter.advance(STEP_SECONDS)


func _moments(last: float) -> Array:
	return range(ceili(last / SAMPLE_SECONDS)).map(
		func(index: int) -> float: return index * SAMPLE_SECONDS
	)


func _pose(move: Move, seconds: float) -> void:
	_player.play(FighterMoves.ANIMATION_BY_MOVE[move])
	_player.seek(seconds, true)


func _origin(bone: StringName) -> Vector3:
	return _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).origin


func _turn(bone: StringName) -> Quaternion:
	var pose: Transform3D = _skeleton.get_bone_global_pose(_skeleton.find_bone(bone))

	return pose.basis.get_rotation_quaternion()
