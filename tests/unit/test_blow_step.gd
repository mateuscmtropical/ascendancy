extends GutTest
## The short step into a blow (owner, 2026-12-10): 0.3 m from the start of the blow to its strike,
## only with a target locked.

const STEP_SECONDS: float = 1.0 / 240.0
const FORWARD: Vector3 = Vector3(0.0, 0.0, 1.0)
const LUNGING: Array = [
	UnarmedFighter.Attack.SLASH,
	UnarmedFighter.Attack.BASH,
	UnarmedFighter.Attack.OFF_SLASH,
	UnarmedFighter.Attack.TWIN,
]
const PLANTED: Array = [UnarmedFighter.Attack.PUNCH, UnarmedFighter.Attack.KICK]

var _fighter: UnarmedFighter


func before_each() -> void:
	_fighter = UnarmedFighter.new()
	add_child_autofree(_fighter)


func test_a_blow_with_a_target_locked_steps_its_metres_by_the_strike(
	attack: UnarmedFighter.Attack = use_parameters(LUNGING)
) -> void:
	_fighter.aim_point = Vector3(0.0, 1.0, 3.0)
	_fighter.request_attack(attack)

	assert_almost_eq(_metres_stepped(2.0), BlowStep.METERS, 0.02)
	assert_eq(BlowStep.speed(_fighter), 0.0, "no step once the blow has struck")


func test_the_step_counts_the_first_frame_when_the_clock_runs_before_the_walk() -> void:
	var metres: float = 0.0
	var frame: float = 1.0 / 60.0

	_fighter.aim_point = Vector3(0.0, 1.0, 3.0)
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)

	# PlayerController's order: the fighter's clock first, then the walk with the step in it
	for _step in 120:
		_fighter.advance(frame)
		metres += BlowStep.stepped(_fighter, Vector3.ZERO, FORWARD, frame).z * frame

	assert_almost_eq(metres, BlowStep.METERS, 0.01)


func test_a_punch_or_a_kick_stands_on_planted_feet(
	attack: UnarmedFighter.Attack = use_parameters(PLANTED)
) -> void:
	_fighter.aim_point = Vector3(0.0, 1.0, 3.0)
	_fighter.request_attack(attack)

	assert_eq(_metres_stepped(2.0), 0.0)


func test_a_blow_with_no_target_locked_stays_where_it_is() -> void:
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)
	_fighter.is_on_the_move = true

	assert_eq(_metres_stepped(2.0), 0.0)


func test_the_step_never_pulls_back_a_body_that_retreats_or_walks_faster() -> void:
	var retreat: Vector3 = Vector3(0.5, 0.0, -2.0)
	var walk: Vector3 = Vector3(0.0, 0.0, 4.0)
	var strafe: Vector3 = Vector3(2.0, 0.0, 0.0)

	_fighter.aim_point = Vector3(0.0, 1.0, 3.0)
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)

	assert_eq(BlowStep.stepped(_fighter, retreat, FORWARD), retreat)
	assert_eq(BlowStep.stepped(_fighter, walk, FORWARD), walk)
	assert_almost_eq(
		BlowStep.stepped(_fighter, strafe, FORWARD).x, strafe.x, 0.001, "the strafe stays"
	)
	assert_almost_eq(BlowStep.stepped(_fighter, strafe, FORWARD).z, BlowStep.speed(_fighter), 0.001)


func _metres_stepped(seconds: float) -> float:
	var metres: float = 0.0

	for _step in int(seconds / STEP_SECONDS):
		metres += BlowStep.stepped(_fighter, Vector3.ZERO, FORWARD).z * STEP_SECONDS
		_fighter.advance(STEP_SECONDS)

	return metres
