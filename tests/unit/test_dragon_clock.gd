extends GutTest
## O relógio do dragão: a ordem das fases e o focinho no caminho.

const LENGTH: float = 161.6
const TICK: float = 1.0 / 60.0


func test_the_phases_come_in_order() -> void:
	var moments: Array[float] = [
		DragonClock.CIRCLE_FROM,
		DragonClock.PORTAL_FROM,
		DragonClock.CIRCLE_TO,
		DragonClock.EXIT_FROM,
		DragonClock.HOLD_AT,
		DragonClock.PULLED_AT,
		DragonClock.TOUCH_AT,
		DragonClock.IMPACT_AT,
		DragonClock.GONE_AT,
	]
	var sorted: Array[float] = moments.duplicate()

	sorted.sort()
	assert_eq(moments, sorted)


func test_nothing_is_out_before_the_portal_opens() -> void:
	assert_eq(DragonClock.head_distance(0.0, LENGTH), 0.0)
	assert_eq(DragonClock.head_distance(DragonClock.EXIT_FROM, LENGTH), 0.0)


## A cara batendo tem de ser vista: alguns quadros no chão, quase parada, antes do clarão.
func test_the_face_is_seen_on_the_ground_before_the_flash() -> void:
	var before: float = DragonClock.head_distance(DragonClock.TOUCH_AT - TICK, LENGTH)

	assert_almost_eq(DragonClock.head_distance(DragonClock.TOUCH_AT, LENGTH), LENGTH, 0.001)
	assert_lt(before, LENGTH - 1.0, "still in the air a frame before")
	assert_gt(
		(DragonClock.IMPACT_AT - DragonClock.TOUCH_AT) * 30.0, 3.0, "frames of a 30 fps video"
	)
	assert_lt(
		DragonClock.head_distance(DragonClock.IMPACT_AT, LENGTH), LENGTH + 2.0, "face in sight"
	)


func test_it_pulls_back_only_to_take_the_dive() -> void:
	var ticks: int = ceili(DragonClock.GONE_AT / TICK)
	var backward: Array[float] = []

	for tick in ticks:
		var now: float = tick * TICK
		var step: float = (
			DragonClock.head_distance(now + TICK, LENGTH) - DragonClock.head_distance(now, LENGTH)
		)

		if step < -0.0001:
			backward.append(now)

	assert_gt(backward.size(), 5)
	assert_gt(backward.min(), DragonClock.HOLD_AT - TICK * 1.5)
	assert_lt(backward.max(), DragonClock.PULLED_AT)
	assert_almost_eq(
		(
			DragonClock.head_distance(DragonClock.HOLD_AT, LENGTH)
			- DragonClock.head_distance(DragonClock.PULLED_AT, LENGTH)
		),
		DragonClock.PULL_BACK_METERS,
		0.001
	)


## Uma fase que não emenda na outra faria o dragão pular de lugar.
func test_the_phases_join_without_a_jump() -> void:
	for moment: float in [
		DragonClock.EXIT_FROM,
		DragonClock.HOLD_AT,
		DragonClock.PULLED_AT,
		DragonClock.TOUCH_AT,
		DragonClock.IMPACT_AT,
	]:
		assert_almost_eq(
			DragonClock.head_distance(moment - 0.0001, LENGTH),
			DragonClock.head_distance(moment + 0.0001, LENGTH),
			0.05,
			"at %.2f s" % moment
		)


func test_it_roars_once_and_hits_the_ground_with_the_mouth_wide_open() -> void:
	var peaks: int = 0
	var was_wide: bool = false

	for tick in ceili(DragonClock.HOLD_AT / TICK):
		var is_wide: bool = DragonClock.mouth_open(tick * TICK) > 0.8

		peaks += int(is_wide and not was_wide)
		was_wide = is_wide

	assert_between(DragonClock.mouth_open(DragonClock.EXIT_FROM), 0.3, 0.6, "half open out")
	assert_eq(peaks, 1, "one roar on the way")
	assert_lt(DragonClock.mouth_open(DragonClock.HOLD_AT), 0.5, "closed again before the dive")
	assert_eq(DragonClock.mouth_open(DragonClock.TOUCH_AT), 1.0)
	assert_eq(DragonClock.mouth_open(DragonClock.IMPACT_AT), 1.0)
	assert_eq(DragonClock.mouth_open(DragonClock.GONE_AT), 1.0)


## Na batida o rabo ainda está no portal; no fim o corpo inteiro já entrou no chão.
func test_the_whole_body_follows_the_face_into_the_ground() -> void:
	var path: DragonPath = DragonPath.new()
	var body: DragonBody = autofree(DragonBody.new())

	body.build(path)
	assert_gt(body.body_metres, DragonClock.head_distance(DragonClock.IMPACT_AT, path.length))
	assert_gt(
		DragonClock.head_distance(DragonClock.GONE_AT, path.length), path.length + body.body_metres
	)
