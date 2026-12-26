extends GutTest
## As tabelas dos golpes (FighterMoves) e o combo de duas mãos. Reclamação do dono: com a espada
## nas duas mãos o herói atacava com os clipes de uma mão. Agora a pegada escolhe o combo, e os
## cortes de uma mão ficam linha por linha como eram.

const MOVE_TABLES: Dictionary[String, Dictionary] = {
	"ANIMATION_BY_MOVE": UnarmedFighter.ANIMATION_BY_MOVE,
	"STRIKE_SECONDS_BY_MOVE": UnarmedFighter.STRIKE_SECONDS_BY_MOVE,
	"CHAIN_SECONDS_BY_MOVE": UnarmedFighter.CHAIN_SECONDS_BY_MOVE,
	"LENGTH_SECONDS_BY_MOVE": UnarmedFighter.LENGTH_SECONDS_BY_MOVE,
	"ENERGY_BY_MOVE": UnarmedFighter.ENERGY_BY_MOVE,
	"STAMINA_BY_MOVE": UnarmedFighter.STAMINA_BY_MOVE,
}
## Os cortes de uma mão como sempre foram: clipe, acerto, corte da volta, fim, energia, estamina.
const ONE_HAND_ROWS: Dictionary[UnarmedFighter.Move, Array] = {
	UnarmedFighter.Move.SLASH_DIAGONAL: [&"melee/Slash_Diagonal", 0.27, 0.6, 0.9, 50.0, 8.0],
	UnarmedFighter.Move.SLASH_HORIZONTAL: [&"melee/Slash_Horizontal", 0.23, 0.57, 0.87, 55.0, 9.0],
	UnarmedFighter.Move.SLASH_CHOP: [&"melee/Chop", 0.4, 0.9, 1.27, 75.0, 12.0],
	UnarmedFighter.Move.SLASH_PLUNGE: [&"melee/Jump_Chop", 0.73, 0.95, 1.33, 100.0, 16.0],
}
const GREAT_BY_ONE_HAND: Dictionary[UnarmedFighter.Move, UnarmedFighter.Move] = {
	UnarmedFighter.Move.SLASH_DIAGONAL: UnarmedFighter.Move.GREAT_DIAGONAL,
	UnarmedFighter.Move.SLASH_HORIZONTAL: UnarmedFighter.Move.GREAT_HORIZONTAL,
	UnarmedFighter.Move.SLASH_CHOP: UnarmedFighter.Move.GREAT_CHOP,
}

var _fighter: UnarmedFighter
var _started: Array[UnarmedFighter.Move] = []


func before_each() -> void:
	_fighter = UnarmedFighter.new()
	_started.clear()
	add_child_autofree(_fighter)
	_fighter.move_started.connect(func(move: UnarmedFighter.Move) -> void: _started.append(move))


func test_every_move_has_a_row_in_every_table(
	table_name: String = use_parameters(MOVE_TABLES.keys())
) -> void:
	var table: Dictionary = MOVE_TABLES[table_name]

	for move: UnarmedFighter.Move in UnarmedFighter.Move.values():
		assert_true(table.has(move), "%s sem %s" % [table_name, UnarmedFighter.Move.keys()[move]])


func test_the_one_handed_cuts_keep_their_rows(
	move: UnarmedFighter.Move = use_parameters(ONE_HAND_ROWS.keys())
) -> void:
	var row: Array = ONE_HAND_ROWS[move]

	assert_eq(UnarmedFighter.ANIMATION_BY_MOVE[move], row[0])
	assert_almost_eq(UnarmedFighter.STRIKE_SECONDS_BY_MOVE[move], float(row[1]), 0.001)
	assert_almost_eq(UnarmedFighter.CHAIN_SECONDS_BY_MOVE[move], float(row[2]), 0.001)
	assert_almost_eq(UnarmedFighter.LENGTH_SECONDS_BY_MOVE[move], float(row[3]), 0.001)
	assert_almost_eq(UnarmedFighter.ENERGY_BY_MOVE[move], float(row[4]), 0.001)
	assert_almost_eq(UnarmedFighter.STAMINA_BY_MOVE[move], float(row[5]), 0.001)


func test_one_hand_climbs_into_the_rising_cut_on_the_third() -> void:
	_chain_three_slashes()

	assert_eq(
		_started,
		[
			UnarmedFighter.Move.SLASH_DIAGONAL,
			UnarmedFighter.Move.SLASH_HORIZONTAL,
			UnarmedFighter.Move.SLASH_RISING,
		]
	)


func test_two_hands_climb_into_the_great_rising_cut_on_the_third() -> void:
	_fighter.is_two_handed = true
	_chain_three_slashes()

	assert_eq(
		_started,
		[
			UnarmedFighter.Move.GREAT_DIAGONAL,
			UnarmedFighter.Move.GREAT_HORIZONTAL,
			UnarmedFighter.Move.GREAT_RISING,
		]
	)


func test_two_hands_do_not_change_punches_and_kicks() -> void:
	_fighter.is_two_handed = true
	_fighter.request_attack(UnarmedFighter.Attack.PUNCH)

	assert_eq(_started, [UnarmedFighter.Move.JAB])


func test_a_great_cut_is_slower_heavier_and_costlier_than_its_one_handed_cut(
	move: UnarmedFighter.Move = use_parameters(GREAT_BY_ONE_HAND.keys())
) -> void:
	var great: UnarmedFighter.Move = GREAT_BY_ONE_HAND[move]

	for table_name: String in MOVE_TABLES.keys().slice(1):
		assert_gt(
			float(MOVE_TABLES[table_name][great]), float(MOVE_TABLES[table_name][move]), table_name
		)


func test_a_great_cut_strikes_before_it_chains_and_chains_before_it_ends(
	great: UnarmedFighter.Move = use_parameters(GREAT_BY_ONE_HAND.values())
) -> void:
	var strike: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[great]
	var chain: float = UnarmedFighter.CHAIN_SECONDS_BY_MOVE[great]

	assert_gt(strike, UnarmedFighter.SWING_LEAD_SECONDS)
	assert_gt(chain, strike)
	assert_gt(UnarmedFighter.LENGTH_SECONDS_BY_MOVE[great], chain)


func test_a_great_cut_is_a_blade_move_and_takes_the_grip_power() -> void:
	var one_hand: Impact
	var two_hands: Impact

	_fighter.is_two_handed = true
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)
	one_hand = _fighter.impact_of(UnarmedFighter.Move.GREAT_DIAGONAL, Vector3.ZERO, Vector3.BACK)
	_fighter.grip_power = WeaponPoses.TWO_HAND_POWER
	two_hands = _fighter.impact_of(UnarmedFighter.Move.GREAT_DIAGONAL, Vector3.ZERO, Vector3.BACK)
	_fighter.weapon.speed = 0.5

	assert_true(UnarmedFighter.SLASH_MOVES.has(UnarmedFighter.Move.GREAT_DIAGONAL))
	assert_almost_eq(two_hands.energy, one_hand.energy * WeaponPoses.TWO_HAND_POWER, 0.01)
	assert_almost_eq(_fighter.animation_speed_of(UnarmedFighter.Move.GREAT_DIAGONAL), 0.5, 0.001)


func test_the_plunge_is_the_same_move_in_both_grips() -> void:
	_fighter.is_two_handed = true
	_fighter.request_plunge()

	assert_eq(_started, [UnarmedFighter.Move.SLASH_PLUNGE])
	assert_true(_fighter.is_plunging())


func test_the_grip_swaps_the_clip_of_a_move_and_nothing_else() -> void:
	_fighter.clip_by_move = {UnarmedFighter.Move.SLASH_CHOP: &"melee/Chop_Free"}

	assert_eq(_fighter.animation_of(UnarmedFighter.Move.SLASH_CHOP), &"melee/Chop_Free")
	assert_eq(_fighter.animation_of(UnarmedFighter.Move.SLASH_DIAGONAL), &"melee/Slash_Diagonal")
	assert_eq(_fighter.animation_of(UnarmedFighter.Move.JAB), &"combat/Punch_Jab")


## Três pedidos de corte, cada um feito durante o golpe anterior, até o combo acabar.
func _chain_three_slashes() -> void:
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)

	for step in 2:
		_fighter.advance(FighterMoves.CHAIN_SECONDS_BY_MOVE[_fighter.current_move()] - 0.05)
		_fighter.request_attack(UnarmedFighter.Attack.SLASH)
		_fighter.advance(0.06)
