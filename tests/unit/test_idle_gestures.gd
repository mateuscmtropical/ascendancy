extends GutTest
## Sorteio dos trejeitos de quem está parado (IdleGestures).

const STEP_SECONDS: float = 1.0 / 60.0
const FIRST_WAIT_SECONDS: float = 1.0
const GAP_SECONDS: Vector2 = Vector2(0.5, 1.0)


func test_first_gesture_waits_for_the_body_to_stand_still() -> void:
	var gestures: IdleGestures = IdleGestures.new(7, FIRST_WAIT_SECONDS, GAP_SECONDS)
	var latest_start: float = FIRST_WAIT_SECONDS * (1.0 + IdleGestures.WAIT_SPREAD)

	_advance(gestures, FIRST_WAIT_SECONDS * (1.0 - IdleGestures.WAIT_SPREAD) - 0.05, true)

	assert_true(gestures.is_resting(), "nothing before the first wait")

	_advance(gestures, latest_start, true)

	assert_false(gestures.is_resting(), "a gesture starts once still long enough")
	assert_eq(gestures.weight, 1.0)


func test_moving_cancels_at_once_and_restarts_the_wait() -> void:
	var gestures: IdleGestures = IdleGestures.new(7, FIRST_WAIT_SECONDS, GAP_SECONDS)

	gestures.start(IdleGestures.Gesture.STRETCH, 1.0)
	_advance(gestures, 0.5, true)
	_advance(gestures, IdleGestures.RELEASE_SECONDS + STEP_SECONDS, false)

	assert_eq(gestures.weight, 0.0, "released within RELEASE_SECONDS")
	assert_true(gestures.is_resting())

	_advance(gestures, FIRST_WAIT_SECONDS * (1.0 - IdleGestures.WAIT_SPREAD) - 0.05, true)

	assert_true(gestures.is_resting(), "standing still again waits the first wait again")


func test_a_gesture_never_repeats_back_to_back() -> void:
	var gestures: IdleGestures = IdleGestures.new(11, 0.1, Vector2(0.1, 0.2))
	var sequence: Array[IdleGestures.Gesture] = _record_sequence(gestures, 40)

	for index in range(1, sequence.size()):
		assert_ne(sequence[index], sequence[index - 1], "gesture %d repeats" % index)

	assert_eq(sequence.size(), 40)


func test_each_townsfolk_seed_keeps_its_own_rhythm() -> void:
	var first: Array[IdleGestures.Gesture] = _record_sequence(
		IdleGestures.new(101, 0.3, GAP_SECONDS), 8
	)
	var same_seed: Array[IdleGestures.Gesture] = _record_sequence(
		IdleGestures.new(101, 0.3, GAP_SECONDS), 8
	)
	var other_seed: Array[IdleGestures.Gesture] = _record_sequence(
		IdleGestures.new(202, 0.3, GAP_SECONDS), 8
	)

	assert_eq(first, same_seed, "same seed, same sequence")
	assert_ne(first, other_seed, "another seed, another sequence")


func test_curve_passes_through_its_keys_and_eases_between() -> void:
	var keys: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.5, 1.0), Vector2(1.0, 0.0)]

	assert_eq(IdleGestures.curve_value(keys, 0.0), 0.0)
	assert_eq(IdleGestures.curve_value(keys, 0.5), 1.0)
	assert_almost_eq(IdleGestures.curve_value(keys, 0.25), 0.5, 0.001)
	assert_lt(IdleGestures.curve_value(keys, 0.05), 0.05, "slow in")
	assert_eq(IdleGestures.curve_value(keys, 1.0), 0.0)


func _record_sequence(gestures: IdleGestures, count: int) -> Array[IdleGestures.Gesture]:
	var sequence: Array[IdleGestures.Gesture] = []
	var was_resting: bool = true

	for step in 20000:
		gestures.advance(STEP_SECONDS, true)

		if was_resting and not gestures.is_resting():
			sequence.append(gestures.gesture)

		was_resting = gestures.is_resting()

		if sequence.size() == count:
			break

	return sequence


func _advance(gestures: IdleGestures, seconds: float, is_still: bool) -> void:
	for step in roundi(seconds / STEP_SECONDS):
		gestures.advance(STEP_SECONDS, is_still)
