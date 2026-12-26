extends GutTest
## The combos branch without a new button: a pause, a direction held, a roll or a timely defence
## change how the next blow comes out (BlowFlourish) and which one it is.

# gdlint: disable=constant-name
const Move = FighterMoves.Move
const Kind = BlowFlourish.Kind
# gdlint: enable=constant-name
const SLASH: UnarmedFighter.Attack = UnarmedFighter.Attack.SLASH
const STEP_SECONDS: float = 1.0 / 60.0

var _fighter: UnarmedFighter
var _started: Array[Move] = []
var _kinds: Array[Kind] = []


func before_each() -> void:
	_started.clear()
	_kinds.clear()
	_fighter = UnarmedFighter.new()
	_fighter.move_started.connect(_note)
	add_child_autofree(_fighter)


func test_a_press_after_a_pause_spins_into_the_last_blow() -> void:
	_fighter.request_attack(SLASH)
	_advance(
		UnarmedFighter.CHAIN_SECONDS_BY_MOVE[Move.SLASH_DIAGONAL] + ComboRhythm.PAUSE_SECONDS + 0.05
	)
	_fighter.request_attack(SLASH)

	_advance(STEP_SECONDS * 2.0)

	assert_eq(_started, [Move.SLASH_DIAGONAL, Move.SLASH_CHOP_HIGH] as Array[Move])
	assert_eq(_kinds, [Kind.PLAIN, Kind.SPIN] as Array[Kind])


func test_the_combo_waits_a_little_after_a_blow_and_then_starts_over() -> void:
	_fighter.request_attack(SLASH)
	_advance(UnarmedFighter.LENGTH_SECONDS_BY_MOVE[Move.SLASH_DIAGONAL] + 0.1)
	_fighter.request_attack(SLASH)
	_advance(UnarmedFighter.LENGTH_SECONDS_BY_MOVE[Move.SLASH_CHOP_HIGH] + 1.0)
	_fighter.request_attack(SLASH)

	assert_eq(
		_started, [Move.SLASH_DIAGONAL, Move.SLASH_CHOP_HIGH, Move.BACKHAND_FALL] as Array[Move]
	)


func test_the_plain_combo_never_turns_nor_leaves_the_ground() -> void:
	_tap_four()

	assert_eq(_kinds, [Kind.PLAIN, Kind.PLAIN, Kind.PLAIN, Kind.PLAIN] as Array[Kind])


func test_a_press_soon_after_the_blow_goes_on_with_the_combo() -> void:
	_fighter.is_on_the_move = true
	_fighter.request_attack(SLASH)
	_advance(UnarmedFighter.CHAIN_SECONDS_BY_MOVE[Move.SLASH_DIAGONAL] + 0.15)
	_fighter.request_attack(SLASH)

	assert_eq(_started, [Move.SLASH_DIAGONAL, Move.SLASH_HORIZONTAL] as Array[Move])


func test_a_roll_in_the_middle_keeps_the_combo() -> void:
	_fighter.request_attack(SLASH)
	_advance(0.4)
	_fighter.cancel()
	_fighter.is_rolling = true
	_advance(1.0)
	_fighter.is_rolling = false
	_fighter.request_attack(SLASH)
	_advance(0.25)
	_fighter.request_attack(SLASH)
	_advance(0.9)

	assert_eq(
		_started, [Move.SLASH_DIAGONAL, Move.SLASH_ROLL, Move.SLASH_HORIZONTAL] as Array[Move]
	)


func test_a_timely_defence_is_answered_spinning() -> void:
	_fighter.is_countering = true
	_fighter.request_attack(SLASH)

	assert_eq(_kinds, [Kind.SPIN] as Array[Kind])


func test_a_direction_across_or_away_from_the_target_changes_the_blow() -> void:
	var target: Vector3 = Vector3.BACK * 3.0

	assert_eq(BlowTravel.kind_toward(Vector3.BACK * 5.0, target), Kind.PLAIN)
	assert_eq(BlowTravel.kind_toward(Vector3.LEFT * 5.0, target), Kind.ASIDE)
	assert_eq(BlowTravel.kind_toward(Vector3.FORWARD * 5.0, target), Kind.AWAY)
	assert_eq(BlowTravel.kind_toward(Vector3.LEFT * 5.0, Vector3.ZERO), Kind.PLAIN, "nobody locked")


func test_with_a_direction_held_the_legs_are_free_when_the_next_blow_could_start() -> void:
	_fighter.is_on_the_move = true
	_fighter.request_attack(SLASH)
	_advance(UnarmedFighter.CHAIN_SECONDS_BY_MOVE[Move.SLASH_DIAGONAL] + 0.05)

	assert_false(_fighter.is_attacking())


func test_a_cut_already_asked_comes_sooner_and_lighter() -> void:
	_fighter.request_attack(SLASH)
	_advance(0.25)
	_fighter.request_attack(SLASH)

	assert_eq(_fighter.linked_force, 1.0)

	_advance(ComboRhythm.link_seconds(Move.SLASH_DIAGONAL) + STEP_SECONDS)

	assert_eq(_started, [Move.SLASH_DIAGONAL, Move.SLASH_HORIZONTAL] as Array[Move])
	assert_lt(_fighter.linked_force, 1.0)


func test_the_spin_ends_on_the_strike() -> void:
	assert_eq(BlowFlourish.yaw(Kind.SPIN, 0.33, 0.33, false), 0.0)
	assert_almost_eq(absf(BlowFlourish.yaw(Kind.SPIN, 0.165, 0.33, false)), PI, 0.01)
	assert_eq(BlowFlourish.yaw(Kind.PLAIN, 0.165, 0.33, false), 0.0)


func _tap_four() -> void:
	for tap in 4:
		_fighter.request_attack(SLASH)
		_advance(0.4)

	_advance(1.0)


func _note(move: Move) -> void:
	_started.append(move)
	_kinds.append(_fighter.flourish)


func _advance(seconds: float) -> void:
	for step in roundi(seconds / STEP_SECONDS):
		_fighter.advance(STEP_SECONDS)
