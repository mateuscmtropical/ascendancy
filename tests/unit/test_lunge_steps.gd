extends GutTest
## How the feet go in a blow whose body lunges (LungeSteps, ClipSteps, LegReach): one at a time, the
## front one landing with the blade; the foot the clip lifts comes down where the clip puts it, and
## neither jerks nor falls short.

const PLAYER: PackedScene = preload("res://features/player/player.tscn")
const TICK: float = 1.0 / 60.0
const STRIKE_SECONDS: float = 0.3
## How far (m) from its place a foot is in these tests.
const FAR: float = 0.5
## No foot goes further than this (m) in the frame in which it leaves the ground.
const TAKE_OFF: float = 0.03
const LEAN: float = 0.35
const REACH: float = 0.9


func test_the_back_foot_gathers_and_then_the_front_one_lands_with_the_blade() -> void:
	var lunge: LungeSteps = _lunge_with(STRIKE_SECONDS)
	var back: float = lunge.step_of(1, false, FAR)

	assert_eq(lunge.step_of(0, true, FAR), 0.0, "the front foot waits for the back one")
	assert_almost_eq(back, STRIKE_SECONDS * LungeSteps.GATHER_SHARE, 0.001)

	lunge.seconds = STRIKE_SECONDS - back - TICK
	assert_eq(lunge.step_of(1, false, FAR), 0.0, "the back foot has gathered")
	assert_almost_eq(lunge.step_of(0, true, FAR), lunge.seconds, 0.001, "lands with the blade")

	lunge.seconds = LungeSteps.SHORTEST * 0.5
	assert_eq(lunge.step_of(0, true, FAR), 0.0, "too late for a step")


func test_a_foot_in_its_place_and_one_the_clip_lifts_take_no_step() -> void:
	var lunge: LungeSteps = _lunge_with(STRIKE_SECONDS)

	assert_eq(lunge.step_of(1, false, LungeSteps.BACK_NEAR * 0.9), 0.0)
	lunge.own = [1]
	assert_eq(lunge.step_of(1, false, FAR), 0.0)


func test_a_foot_far_behind_leaves_the_ground_without_a_jerk_and_lands_in_its_place() -> void:
	var steps: ClipSteps = ClipSteps.new()
	var place: Transform3D = Transform3D(Basis(), Vector3(0.0, 0.2, FAR))
	var foot: Transform3D = Transform3D(Basis(), Vector3(0.0, 0.2, 0.0))
	var ways: Array[float] = []

	steps.is_on = true

	for frame in 20:
		var before: Vector3 = foot.origin

		steps.note(0, place)
		assert_true(steps.is_up(0, 0.2, 1.0))
		foot = steps.go(0, foot, place, Transform3D.IDENTITY, TICK)
		ways.append(before.distance_to(foot.origin))

	assert_between(ways[0], 0.001, TAKE_OFF * 2.0, "metres in the first frame")
	assert_lt(ways[0], ways[1], "it gathers speed")
	assert_almost_eq(foot.origin, place.origin, Vector3.ONE * 0.01)


func test_no_foot_the_clip_lifts_goes_faster_than_it_may() -> void:
	var steps: ClipSteps = ClipSteps.new()
	var foot: Transform3D

	steps.is_on = true
	steps.fastest = 6.0
	steps.note(0, Transform3D.IDENTITY)
	foot = steps.go(
		0, Transform3D(), Transform3D(Basis(), Vector3.BACK), Transform3D.IDENTITY, TICK
	)

	assert_almost_eq(foot.origin.length(), steps.fastest * TICK, 0.001)


# The last frame of a step went a part of what was left, and the feet of the creatures landed up to
# 27 cm short of where their clip had them at the strike.
func test_the_last_frame_of_a_step_ends_it() -> void:
	for before: float in [0.0, 0.5, 0.9, 0.999, 1.0]:
		assert_eq(Footwork._share_of_what_is_left(before, 1.0), 1.0, "from %.3f" % before)

	assert_almost_eq(Footwork._share_of_what_is_left(0.5, 0.5), 0.0, 0.001)


func test_the_ground_does_not_lean_with_the_body() -> void:
	var leaning: Transform3D = Transform3D(Basis(Vector3.RIGHT, LEAN), Vector3(1.0, 2.0, 3.0))
	var foot: Vector3 = Vector3(0.1, 0.0, FAR)

	assert_gt(absf((leaning * foot).y - 2.0), 0.1, "leaning with him it is in the ground")
	assert_almost_eq((LegReach.upright(leaning, Vector3.UP) * foot).y, 2.0, 0.001)


# He leans into the sprint attack: its feet asked where they would be with him standing straight,
# the legs crossed under him in two frames.
func test_only_a_clip_that_steps_by_itself_stands_on_level_ground() -> void:
	var player: PlayerController = PLAYER.instantiate()

	add_child_autoqfree(player)

	var model: CharacterModel = player.get_node(^"CharacterModel")

	model.rotation.x = LEAN

	var feet: Footwork = HeroFeet.of(model)
	var skeleton: Skeleton3D = model.skeleton()
	var leaning: Vector3 = skeleton.global_transform * feet._foot(skeleton, 0).origin

	feet.hold()
	assert_almost_eq(feet.planted_at(0), leaning, Vector3.ONE * 0.001, "it leans with him")

	feet.stand_again()
	feet.clip_steps.is_on = true
	feet.hold()
	assert_gt(feet.planted_at(0).distance_to(leaning), 0.02, "the ground does not")


func test_a_foot_left_out_of_reach_drags_along_the_ground() -> void:
	var hip: Vector3 = Vector3(0.0, 0.7, 1.0)
	var dragged: Vector3 = LegReach.dragged(Vector3.ZERO, hip, REACH)

	assert_almost_eq(dragged.distance_to(hip), REACH, 0.001)
	assert_almost_eq(dragged.y, 0.0, 0.001)
	assert_eq(LegReach.dragged(Vector3(0.0, 0.0, 0.9), hip, REACH), Vector3(0.0, 0.0, 0.9))


func _lunge_with(seconds: float) -> LungeSteps:
	var lunge: LungeSteps = LungeSteps.new()

	lunge.is_on = true
	lunge.seconds = seconds
	lunge.whole = seconds

	return lunge
