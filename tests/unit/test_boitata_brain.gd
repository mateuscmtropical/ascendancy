extends GutTest
## Comportamento do Boitatá (BoitataBrain): ronda, nota o jogador, avisa antes de atacar, persegue,
## dá o bote de perto e sopra fogo de média distância, volta para casa, e magia o atordoa.

const STATE = BoitataBrain.State
const HOME: Vector3 = Vector3(100.0, 0.0, 50.0)
const FRAME: float = 0.05
## Folga em volta de cada troca de estado (a soma de quadros não cai exata no segundo).
const MARGIN: float = 0.15
const COIL_SECONDS: float = BoitataBrain.SECONDS_BY_STATE[STATE.COIL]
const WARNING_SECONDS: float = (
	BoitataBrain.SECONDS_BY_STATE[STATE.ALERT] + BoitataBrain.SECONDS_BY_STATE[STATE.ROAR]
)

var _brain: BoitataBrain
var _seen: Array[int] = []


func before_each() -> void:
	_brain = BoitataBrain.new(HOME, 7)
	_seen.clear()
	_brain.state_changed.connect(func(_previous: int, next: int) -> void: _seen.append(next))


func test_alone_it_rests_then_wanders_near_home() -> void:
	_think(_brain, 8.0, HOME, Vector3.ZERO, false)

	assert_eq(_brain.state, STATE.WANDER)
	assert_lt(_brain.travel_target.distance_to(HOME), BoitataBrain.DEFAULT_WANDER_REACH + 0.01)
	assert_gt(_brain.travel_speed, 0.0)

	_think(_brain, 0.2, _brain.travel_target, Vector3.ZERO, false)

	assert_eq(_brain.state, STATE.REST, "arrived: rests again")
	assert_eq(_brain.travel_speed, 0.0)


func test_the_same_seed_wanders_to_the_same_places() -> void:
	var twin: BoitataBrain = BoitataBrain.new(HOME, 7)
	var other: BoitataBrain = BoitataBrain.new(HOME, 8)

	_think(_brain, 8.0, HOME, Vector3.ZERO, false)
	_think(twin, 8.0, HOME, Vector3.ZERO, false)
	_think(other, 8.0, HOME, Vector3.ZERO, false)

	assert_eq(twin.travel_target, _brain.travel_target)
	assert_ne(other.travel_target, _brain.travel_target)


func test_it_ignores_a_player_far_away() -> void:
	var prey: Vector3 = HOME + Vector3(BoitataBrain.NOTICE_DISTANCE + 5.0, 0.0, 0.0)

	_think(_brain, 2.0, HOME, prey, true)

	assert_eq(_brain.state, STATE.REST)


func test_it_warns_before_it_chases() -> void:
	var prey: Vector3 = HOME + Vector3(30.0, 0.0, 0.0)
	var expected: Array[int] = [STATE.ALERT, STATE.ROAR, STATE.CHASE]

	_think(_brain, 0.2, HOME, prey, true)

	assert_eq(_brain.state, STATE.ALERT)
	assert_eq(_brain.travel_speed, 0.0, "it stops to rear up")

	_think(_brain, WARNING_SECONDS - 0.2 - MARGIN, HOME, prey, true)

	assert_eq(_brain.state, STATE.ROAR, "the whole warning plays before the chase")

	_think(_brain, 2.0 * MARGIN, HOME, prey, true)

	assert_eq(_seen, expected)
	assert_eq(_brain.travel_target, prey)
	assert_gt(_brain.travel_speed, 5.0)
	assert_gt(WARNING_SECONDS, 2.0, "time enough for the player to read it")


func test_close_up_it_coils_before_the_strike() -> void:
	var prey: Vector3 = HOME + Vector3(5.0, 0.0, 0.0)
	var expected: Array[int] = [STATE.COIL, STATE.STRIKE, STATE.RECOVER, STATE.CHASE]

	_start_chasing(prey)
	_seen.clear()
	_think(_brain, COIL_SECONDS - MARGIN, HOME, prey, true)

	assert_eq(_brain.state, STATE.COIL, "anticipation holds before the head darts")

	_think(_brain, 2.5, HOME, prey, true)

	assert_eq(_seen.slice(0, 4), expected)
	assert_eq(_brain.attack_point, prey)


func test_the_strike_lands_where_the_player_was_when_it_left() -> void:
	var prey: Vector3 = HOME + Vector3(5.0, 0.0, 0.0)
	var dodged: Vector3 = HOME + Vector3(5.0, 0.0, 6.0)

	_start_chasing(prey)
	_think(_brain, COIL_SECONDS + MARGIN, HOME, prey, true)

	assert_eq(_brain.state, STATE.STRIKE)

	_think(_brain, 0.1, HOME, dodged, true)

	assert_eq(_brain.attack_point, prey, "a dodge during the strike is not followed")


func test_at_middle_distance_it_breathes_fire_then_waits_to_do_it_again() -> void:
	var prey: Vector3 = HOME + Vector3(11.0, 0.0, 0.0)
	var expected: Array[int] = [STATE.INHALE, STATE.BREATH, STATE.RECOVER, STATE.CHASE]

	_start_chasing(prey)
	_seen.clear()
	_think(_brain, 4.5, HOME, prey, true)

	assert_eq(_seen, expected)

	_think(_brain, BoitataBrain.BREATH_COOLDOWN_SECONDS - 5.0, HOME, prey, true)

	assert_eq(_brain.state, STATE.CHASE, "no second breath before the cooldown")


func test_it_goes_home_when_the_player_gets_away() -> void:
	var gone: Vector3 = HOME + Vector3(BoitataBrain.FORGET_DISTANCE + 25.0, 0.0, 0.0)

	_start_chasing(HOME + Vector3(30.0, 0.0, 0.0))
	_think(_brain, 0.2, HOME + Vector3(20.0, 0.0, 0.0), gone, true)

	assert_eq(_brain.state, STATE.RETURN)
	assert_eq(_brain.travel_target, HOME)

	_think(_brain, 0.2, HOME + Vector3(2.0, 0.0, 0.0), Vector3.ZERO, false)

	assert_eq(_brain.state, STATE.REST, "home again")


func test_it_gives_up_when_led_too_far_from_home() -> void:
	var far: Vector3 = HOME + Vector3(BoitataBrain.DEFAULT_LEASH + 5.0, 0.0, 0.0)

	_start_chasing(HOME + Vector3(30.0, 0.0, 0.0))
	_think(_brain, 0.2, far, far + Vector3(20.0, 0.0, 0.0), true)

	assert_eq(_brain.state, STATE.RETURN)


func test_a_spell_staggers_it_longer_the_harder_it_hits() -> void:
	var origin: Vector3 = HOME + Vector3(90.0, 0.0, 0.0)
	var weak: BoitataBrain = BoitataBrain.new(HOME, 1)

	_brain.take_hit(3000.0, origin)
	weak.take_hit(60.0, origin)

	assert_eq(_brain.state, STATE.STAGGER)
	assert_eq(_brain.hit_origin, origin)

	_think(_brain, 1.2, HOME, origin, true)
	_think(weak, 1.2, HOME, origin, true)

	assert_eq(_brain.state, STATE.STAGGER, "a full blast keeps it down")
	assert_eq(weak.state, STATE.CHASE, "a weak hit is shaken off")

	_think(_brain, 2.5, HOME, origin, true)

	assert_eq(_brain.state, STATE.CHASE, "wounded, it hunts the caster from afar")


func test_a_tap_does_not_stagger_it() -> void:
	_brain.take_hit(BoitataBrain.STAGGER_ENERGY.x - 1.0, HOME)

	assert_eq(_brain.state, STATE.REST)


func _start_chasing(prey: Vector3) -> void:
	var far_prey: Vector3 = HOME + (prey - HOME).normalized() * 30.0

	_think(_brain, WARNING_SECONDS + 2.0 * MARGIN, HOME, far_prey, true)
	assert_eq(_brain.state, STATE.CHASE)


func _think(
	brain: BoitataBrain, seconds: float, chest: Vector3, prey: Vector3, has_prey: bool
) -> void:
	for frame in roundi(seconds / FRAME):
		brain.think(FRAME, chest, prey, has_prey)
