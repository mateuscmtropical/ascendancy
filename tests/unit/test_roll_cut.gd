extends GutTest
## The blow asked during a roll or right after it (P45): it waits for the roll to end and comes out
## low, the weapon's own (MovesetBlows.ROLL).

const SLASH: UnarmedFighter.Attack = UnarmedFighter.Attack.SLASH
# gdlint: disable=constant-name
const Move = FighterMoves.Move
const Moveset = FighterMoves.Moveset
# gdlint: enable=constant-name

var _fighter: UnarmedFighter
var _started: Array[FighterMoves.Move] = []


func before_each() -> void:
	_fighter = UnarmedFighter.new()
	add_child_autofree(_fighter)
	_started.clear()
	_fighter.move_started.connect(_started.append)


func test_a_spear_and_a_dagger_lunge_out_of_a_roll(
	moveset: FighterMoves.Moveset = use_parameters([Moveset.THRUST, Moveset.STAB])
) -> void:
	_fighter.weapon.moveset = moveset
	_fighter.is_rolling = true
	_fighter.is_rolling = false
	_fighter.request_attack(SLASH)

	assert_eq(_started, [Move.THRUST_LONG])


func test_a_cut_out_of_a_roll_with_two_hands_is_the_great_one() -> void:
	_fighter.is_two_handed = true
	_fighter.is_rolling = true
	_fighter.is_rolling = false
	_fighter.request_attack(SLASH)

	assert_eq(_started, [Move.GREAT_ROLL])


func test_a_cut_asked_during_a_roll_waits_and_rises_out_of_it() -> void:
	_fighter.is_rolling = true
	_fighter.request_attack(SLASH)

	assert_eq(_started, [], "nothing plays over the roll")

	_fighter.is_rolling = false

	assert_eq(_started, [Move.SLASH_ROLL])


## Its clip crouches on planted legs: carried along by a held direction, the body slid on them.
func test_the_cut_out_of_a_roll_roots_the_feet() -> void:
	_fighter.is_on_the_move = true
	_fighter.is_rolling = true
	_fighter.request_attack(SLASH)
	_fighter.is_rolling = false

	assert_eq(_started, [Move.SLASH_ROLL])
	assert_true(_fighter.holds_feet())


func test_two_cuts_asked_during_a_roll_both_come_out() -> void:
	_fighter.is_rolling = true
	_fighter.request_attack(SLASH)
	_fighter.request_attack(SLASH)
	_fighter.is_rolling = false
	_fighter.advance(FighterMoves.CHAIN_SECONDS_BY_MOVE[Move.SLASH_ROLL])

	assert_eq(_started, [Move.SLASH_ROLL, FighterMoves.CHAIN_BY_MOVESET[Moveset.CUT][1]])


func test_every_weapon_charges_the_cut_held_out_of_a_roll(
	moveset: FighterMoves.Moveset = use_parameters(MovesetBlows.HEAVY.keys())
) -> void:
	_fighter.weapon.moveset = moveset
	_fighter.is_rolling = true
	_fighter.is_slash_held = true
	_fighter.request_attack(SLASH)
	_fighter.is_rolling = false
	_fighter.advance(0.1)
	_fighter.advance(0.1)

	assert_eq(_started, [MovesetBlows.ROLL[moveset], MovesetBlows.HEAVY[moveset]])


func test_a_cut_long_after_the_roll_is_the_usual_one() -> void:
	_fighter.is_rolling = true
	_fighter.is_rolling = false
	_fighter.advance(UnarmedFighter.ROLL_CUT_SECONDS + 0.01)
	_fighter.request_attack(SLASH)

	assert_eq(_started, [Move.SLASH_DIAGONAL])
