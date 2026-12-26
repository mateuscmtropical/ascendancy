extends GutTest
## The lunge of a blow struck standing (owner, 2026-12-26): it closes the gap to the enemy by the
## strike, fast at first and braking, and never past ImpactTuning.lunge_most.

const TUNING: ImpactTuning = preload("res://features/combat/impact_tuning.tres")
const STEP_SECONDS: float = 1.0 / 240.0
const FORWARD: Vector3 = Vector3(0.0, 0.0, 1.0)
const LUNGE: float = 0.6
const LUNGING: Array = [
	UnarmedFighter.Attack.SLASH,
	UnarmedFighter.Attack.BASH,
	UnarmedFighter.Attack.OFF_SLASH,
	UnarmedFighter.Attack.TWIN,
	UnarmedFighter.Attack.PUNCH,
]

var _fighter: UnarmedFighter


func before_each() -> void:
	_fighter = UnarmedFighter.new()
	add_child_autofree(_fighter)


func test_the_lunge_is_as_long_as_the_gap_and_no_longer_than_its_most() -> void:
	assert_almost_eq(BlowStep.metres_to(TUNING.lunge_stand_off + 0.4, false), 0.4, 0.001)
	assert_eq(BlowStep.metres_to(3.2, false), TUNING.lunge_most, "never past its most")
	assert_eq(BlowStep.metres_to(0.8, false), 0.0, "already on top of it")
	assert_eq(BlowStep.metres_to(0.8, true), TUNING.lunge_locked_least, "the step of a locked one")
	assert_eq(BlowStep.metres_to(INF, false), TUNING.lunge_alone, "nobody ahead")


func test_a_blow_lunges_its_metres_by_the_strike(
	attack: UnarmedFighter.Attack = use_parameters(LUNGING)
) -> void:
	_request(attack)

	assert_almost_eq(_metres_stepped(2.0, STEP_SECONDS), LUNGE, 0.02)
	assert_eq(BlowStep.speed(_fighter, STEP_SECONDS), 0.0, "no step once the blow has struck")


func test_the_lunge_is_the_same_at_thirty_frames() -> void:
	_request(UnarmedFighter.Attack.SLASH)

	assert_almost_eq(_metres_stepped(2.0, 1.0 / 30.0), LUNGE, 0.02)


func test_the_lunge_bursts_and_brakes() -> void:
	var fastest_at: int = 0
	var speeds: Array[float] = []

	_request(UnarmedFighter.Attack.SLASH)

	for _step in 480:
		_fighter.advance(STEP_SECONDS)
		speeds.append(BlowStep.speed(_fighter, STEP_SECONDS))

	fastest_at = speeds.find(speeds.max())
	speeds = speeds.slice(fastest_at, speeds.find(0.0, fastest_at))

	assert_gt(speeds.size(), 10)
	assert_lt(speeds.back(), speeds.front() * 0.15, "almost still when it strikes")

	for index in range(1, speeds.size()):
		assert_lte(speeds[index], speeds[index - 1] + 0.001, "it only brakes")


func test_a_kick_stands_on_its_planted_foot() -> void:
	_request(UnarmedFighter.Attack.KICK)

	assert_eq(_metres_stepped(2.0, STEP_SECONDS), 0.0)


func test_the_lunge_never_pulls_back_a_body_that_retreats_or_walks_faster() -> void:
	var retreat: Vector3 = Vector3(0.5, 0.0, -2.0)
	var run: Vector3 = Vector3(0.0, 0.0, 9.0)
	var strafe: Vector3 = Vector3(2.0, 0.0, 0.0)
	var mixed: Vector3

	_request(UnarmedFighter.Attack.SLASH)
	_advance_to_the_lunge()
	mixed = BlowStep.stepped(_fighter, strafe, FORWARD, STEP_SECONDS)

	assert_eq(BlowStep.stepped(_fighter, retreat, FORWARD, STEP_SECONDS), retreat)
	assert_eq(BlowStep.stepped(_fighter, run, FORWARD, STEP_SECONDS), run)
	assert_almost_eq(mixed.x, strafe.x, 0.001, "the strafe stays")
	assert_almost_eq(mixed.z, BlowStep.speed(_fighter, STEP_SECONDS), 0.001)
	assert_gt(mixed.z, 0.0)


func _request(attack: UnarmedFighter.Attack) -> void:
	_fighter.request_attack(attack)
	_fighter.lunge_metres = LUNGE


func _advance_to_the_lunge() -> void:
	while BlowStep.speed(_fighter, STEP_SECONDS) <= 0.0 and _fighter.is_attacking():
		_fighter.advance(STEP_SECONDS)


## PlayerController's order: the fighter's clock first, then the walk with the lunge in it.
func _metres_stepped(seconds: float, frame: float) -> float:
	var metres: float = 0.0

	for _step in int(seconds / frame):
		_fighter.advance(frame)
		metres += BlowStep.stepped(_fighter, Vector3.ZERO, FORWARD, frame).z * frame

	return metres
