extends GutTest
## All the black knight does with the great sword, on clips of its own (KnightModel.GREAT_SWORD,
## written by tools_src/knight_greatsword.py), and what runs one blow into another: the whole body
## cuts, a foot is always on the ground and both are when it lands, the blade goes through no part
## of him and each blow starts where the one before is held. In the clips they had before he cut
## with the arms over legs that stood still. The edge is in test_blade_edge.gd, the point against
## the floor in test_blade_floor.gd.

const CLIPS: String = "knight/"
## Metres from the grip to the point.
const BLADE: float = 1.415
const SAMPLE_SECONDS: float = 1.0 / 30.0
const SHOULDER_SWEEP_DEGREES: float = 70.0
const DEEP: float = 0.15
const JOINT_METRES: float = 0.03
## From the end of a clip to a guard that breathes, which is mixed into it.
const GUARD_METRES: float = 0.05
const SPINE_TOLERANCE_DEGREES: float = 3.0
const GROUNDED_HEIGHT: float = 0.06
const SUNK_HEIGHT: float = -0.03
## In the air: the leaps, and the lunge that flies at the prey.
const LEAPS: Array[StringName] = [&"falling_judgement", &"drawn_judgement", &"lunging_thrust"]
## The arm that brings another weapon out goes over the back, behind the sword.
const DRAWS: Array[StringName] = [&"drawn_fangs", &"drawn_judgement"]
const BOOTS: Array[StringName] = [&"ball_l", &"ball_r"]

var _poser: MeleePoser


func before_each() -> void:
	_poser = MeleePoser.new()
	_poser._player.add_animation_library(CLIPS.trim_suffix("/"), KnightModel.GREAT_SWORD)
	add_child_autofree(_poser)


func test_every_blow_and_every_link_has_its_clip() -> void:
	for blow in _blows():
		var last: Vector4 = KnightMoves.MOVES[blow]["strikes"].back()

		assert_true(KnightModel.GREAT_SWORD.has_animation(blow), blow)
		assert_gt(_poser.length_of(CLIPS + blow), last.x + KnightMoves.MOVES[blow]["carry"], blow)

	for link in _links():
		assert_true(KnightModel.GREAT_SWORD.has_animation(link), link)


func test_the_whole_body_cuts(blow: StringName = use_parameters(_blows())) -> void:
	var turns: Array[float] = []
	var hips: Array[float] = []
	var rest: float = _poser._skeleton.get_bone_global_rest(_bone(&"pelvis")).origin.y

	for seconds in _moments(_held_at(blow)):
		var shoulders: Vector3
		var turn: float

		_poser.pose(CLIPS + blow, seconds)
		shoulders = _poser.bone_origin(&"upperarm_l") - _poser.bone_origin(&"upperarm_r")
		turn = rad_to_deg(atan2(shoulders.x, shoulders.z))
		turns.append(
			turn if turns.is_empty() else turns[-1] + wrapf(turn - turns[-1], -180.0, 180.0)
		)
		hips.append(_poser.bone_origin(&"pelvis").y)

	assert_gt(turns.max() - turns.min(), SHOULDER_SWEEP_DEGREES, "%s: shoulder line" % blow)
	assert_lt(hips.min(), rest - DEEP, "%s: metres of the hips" % blow)


func test_he_stands_on_the_ground_and_lands_each_blow_on_both_feet(
	blow: StringName = use_parameters(_blows())
) -> void:
	for seconds in _moments(_held_at(blow)):
		var lower: float

		_poser.pose(CLIPS + blow, seconds)
		lower = _boots().min()

		if lower < SUNK_HEIGHT or (lower > GROUNDED_HEIGHT and not blow in LEAPS):
			fail_test("%s: the lower foot at %.3f m at %.2f s" % [blow, lower, seconds])

			return

	# he turns on one foot while the other comes round
	if blow in KnightModel.TURNING_CLIPS:
		return

	for strike: Vector4 in KnightMoves.MOVES[blow]["strikes"]:
		_poser.pose(CLIPS + blow, strike.x)

		assert_lt(_boots().max(), GROUNDED_HEIGHT, "%s at %.2f s" % [blow, strike.x])


func test_the_blade_goes_through_no_part_of_him() -> void:
	for clip in _blows() + _links():
		if clip.get_slice("_from_", 0) in DRAWS:
			continue

		_assert_clear(clip, _poser.length_of(CLIPS + clip))


func test_each_link_starts_where_the_blow_before_is_held() -> void:
	for link in _links():
		var before: StringName = link.get_slice("_from_", 1)
		var held: Array

		_poser.pose(CLIPS + before, _held_at(before))
		held = _marks()
		_poser.pose(CLIPS + link, 0.0)
		_assert_as(held, link)


## From the throne, with the great sword that lies across his knees, to the floor before it, where
## he leaves it, and into the first step of his march with the daggers.
func test_he_rises_from_where_he_sits_into_his_guard() -> void:
	var seat: String = CLIPS + KnightModel.SEATED_CLIP
	var rise: String = CLIPS + KnightModel.LEAVING_CLIP
	var lasts: float = BossCatalog.BOSSES[&"boss_2"]["rise_seconds"]
	var held: Array

	assert_almost_eq(_poser.length_of(rise), lasts, SAMPLE_SECONDS)
	_poser.pose(seat, 0.0)
	held = _marks()
	_poser.pose(rise, 0.0)
	_assert_as(held, "seated")
	_poser.pose(CLIPS + "March", 0.0)
	held = _marks()
	_poser.pose(rise, lasts)
	_assert_as(held, "setting out", GUARD_METRES)
	_assert_clear(KnightModel.SEATED_CLIP, _poser.length_of(seat))
	# the last of it is the blade going into the floor
	_assert_clear(
		KnightModel.LEAVING_CLIP, KnightModel.SWAP_SECONDS[KnightModel.LEAVING_CLIP].x - 0.1
	)


## Two quick cuts and one that is waited for. The second gives who rolled the first the time to get
## out of its reach: 0.56 s after it, it took the pilot of BossArena three times in four.
func test_quick_replies_leave_a_longer_warning_for_the_heavy_finish() -> void:
	var moves: Dictionary = KnightMoves.MOVES
	var combo: Dictionary = moves[&"broken_vow"]
	var hits: Array = combo["strikes"]
	var fast: float = (hits[1].x - hits[0].x) / combo["pace"]
	var slow: float = (hits[2].x - hits[1].x) / combo["pace"]

	assert_between(fast, 0.62, 0.7)
	assert_gt(slow, fast + 0.25)
	assert_gt(moves[&"low_reap"]["pace"], moves[&"held_overhead"]["pace"])


## He is as he was when these _marks() were taken.
func _assert_as(held: Array, title: String, metres: float = JOINT_METRES) -> void:
	var now: Array = _marks()

	assert_lt(rad_to_deg((now[0] as Quaternion).angle_to(held[0])), SPINE_TOLERANCE_DEGREES, title)
	assert_lt(now[1].distance_to(held[1]), metres, "%s: hips" % title)
	assert_lt(now[2].distance_to(held[2]), metres, "%s: sword hand" % title)


func _assert_clear(clip: String, until: float) -> void:
	for seconds in _moments(until):
		_poser.pose(CLIPS + clip, seconds)

		for part in MeleePoser.PARTS:
			var away: float = _poser.blade_from(part, BLADE)

			if away < 0.0:
				fail_test("%s: %.3f m into %s at %.2f s" % [clip, away, part[0], seconds])

				return

	pass_test("%s is clear" % clip)


## The blows he cuts with the great sword, or that end with it in his hands. His strings of blows
## have their own tests (test_knight_storm_clips.gd, test_knight_waltz.gd).
func _with_the_sword() -> Array:
	return KnightMoves.MOVES.keys().filter(
		func(blow: StringName) -> bool:
			var move: Dictionary = KnightMoves.MOVES[blow]
			var is_of_a_string: bool = (
				KnightModel.STORM.has_animation(blow) or KnightModel.WALTZ.has_animation(blow)
			)

			return KnightArms.SWORD in [move["with"], move.get("draws")] and not is_of_a_string
	)


## Those of them with a clip of their own.
func _blows() -> Array:
	return _with_the_sword().filter(
		func(blow: StringName) -> bool: return KnightMoves.clip_of(blow) == blow
	)


## What each of them runs into, as Boss plays it ("low_reap_from_cross_cuts").
func _links() -> Array:
	var links: Dictionary = {}

	for before in _with_the_sword():
		var move: Dictionary = KnightMoves.MOVES[before]

		if move.get("draws") == KnightArms.DAGGERS:
			continue

		for nexts: Array in move["then"].values():
			for blow: StringName in nexts:
				links["%s_from_%s" % [KnightMoves.clip_of(blow), KnightMoves.clip_of(before)]] = true

	return links.keys()


## Where the blow stops for the one that follows it (Boss): past the last strike.
func _held_at(blow: StringName) -> float:
	var move: Dictionary = KnightMoves.MOVES[blow]

	return move["strikes"].back().x + move["carry"]


func _boots() -> Array:
	return BOOTS.map(func(boot: StringName) -> float: return _poser.bone_origin(boot).y)


## The turn of the chest, and where the hips and the sword hand are.
func _marks() -> Array:
	return [
		_poser.bone_basis(&"spine_03").get_rotation_quaternion(),
		_poser.bone_origin(&"pelvis"),
		_poser.bone_origin(&"hand_r")
	]


func _moments(last: float) -> Array:
	return range(ceili(last / SAMPLE_SECONDS)).map(
		func(index: int) -> float: return index * SAMPLE_SECONDS
	)


func _bone(bone: StringName) -> int:
	return _poser._skeleton.find_bone(bone)
