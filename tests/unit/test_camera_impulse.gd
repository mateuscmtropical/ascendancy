extends GutTest
## CameraImpulse (owner, 2026-12-26): the view is thrown along the blow, most of it while the body
## is stopped, is home 60 ms after the stop and never adds one blow to another.

const TUNING: ImpactTuning = preload("res://features/combat/impact_tuning.tres")
const STOP: float = 0.1
const FRAME: float = 1.0 / 60.0

var _lens: Camera3D
var _impulse: CameraImpulse


func before_each() -> void:
	_lens = Camera3D.new()
	add_child_autofree(_lens)
	_impulse = CameraImpulse.new()
	_impulse.lens = _lens


func test_it_goes_the_way_of_the_blow_at_the_contact() -> void:
	_lens.rotation.y = PI * 0.5
	_impulse.strike(Vector3.RIGHT * 7.0, 0.1, STOP)

	assert_almost_eq(
		_lens.global_basis * _impulse.offset(), Vector3.RIGHT * 0.1, Vector3.ONE * 0.001
	)


func test_every_throw_of_the_same_blow_is_the_same() -> void:
	var first: Array[Vector3] = _path()
	var second: Array[Vector3]

	_impulse = CameraImpulse.new()
	_impulse.lens = _lens
	second = _path()

	assert_eq(first, second, "a curve, not a random jitter")


func test_most_of_it_happens_during_the_stop_and_it_is_home_60_ms_after() -> void:
	var held: float = 0.0
	var after: float = 0.0
	var before: Vector3
	var seconds: float = 0.0

	_impulse.strike(Vector3.RIGHT, 0.1, STOP)
	before = _impulse.offset()
	held = before.length()

	while seconds < STOP + 0.0601:
		_impulse.advance(0.001)
		seconds += 0.001

		if seconds <= STOP:
			held += _impulse.offset().distance_to(before)
		else:
			after += _impulse.offset().distance_to(before)

		before = _impulse.offset()

	assert_gt(held, after * 3.0)
	assert_false(_impulse.is_running())
	assert_eq(_impulse.offset(), Vector3.ZERO)


func test_of_blows_in_one_frame_only_the_strongest_is_felt() -> void:
	_impulse.strike(Vector3.RIGHT, 0.05, STOP)
	_impulse.strike(Vector3.FORWARD, 0.1, STOP)
	_impulse.strike(Vector3.LEFT, 0.03, STOP)

	assert_almost_eq(_impulse.offset(), Vector3.FORWARD * 0.1, Vector3.ONE * 0.001)


func test_a_weaker_blow_does_not_cut_a_stronger_one_in_the_middle_of_its_swing() -> void:
	_impulse.strike(Vector3.RIGHT, 0.1, STOP)
	_impulse.advance(STOP * 0.25)
	_impulse.strike(Vector3.UP, 0.03, STOP)

	assert_almost_eq(_impulse.offset().y, 0.0, 0.001)


func test_the_scale_of_the_throws_follows_the_weight_of_the_blow() -> void:
	var slash: float = CombatFeel.throw_of(CombatFeel.Weight.SLASH)

	assert_lt(CombatFeel.throw_of(CombatFeel.Weight.LIGHT), slash)

	for weight: int in [CombatFeel.Weight.FINISHER, CombatFeel.Weight.KILL]:
		assert_between(CombatFeel.throw_of(weight) / slash, 1.5, 1.8)

	assert_gt(
		TUNING.throw_hurt,
		CombatFeel.throw_of(CombatFeel.Weight.KILL),
		"what the hero takes is the strongest"
	)


func _path() -> Array[Vector3]:
	var path: Array[Vector3] = []

	_impulse.strike(Vector3(0.3, -0.2, -1.0), 0.1, STOP)

	for _frame in 12:
		path.append(_impulse.offset())
		_impulse.advance(FRAME)

	return path
