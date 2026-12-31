extends GutTest
## The heavy cut (F07 of the comparison with Elden Ring): a tap still starts the light cut on the
## press; the button held turns the cut that has not struck yet into the heavy one of the grip,
## which winds up for about a second and carries 1.8 times a light cut.

# gdlint: disable=constant-name
const Move = UnarmedFighter.Move
# gdlint: enable=constant-name
const SLASH: UnarmedFighter.Attack = UnarmedFighter.Attack.SLASH
const STEP: float = 1.0 / 60.0

var _fighter: UnarmedFighter
var _started: Array[UnarmedFighter.Move] = []
var _struck: Array[UnarmedFighter.Move] = []


func before_each() -> void:
	_fighter = UnarmedFighter.new()
	_started.clear()
	_struck.clear()
	add_child_autofree(_fighter)
	_fighter.set_physics_process(false)
	_fighter.set_process(false)
	_fighter.move_started.connect(func(move: UnarmedFighter.Move) -> void: _started.append(move))
	_fighter.strike_reached.connect(func(move: UnarmedFighter.Move) -> void: _struck.append(move))


func test_a_tap_starts_the_light_cut_and_it_stays_light() -> void:
	_press(0.1)
	_advance(0.4)

	assert_eq(_started, [Move.SLASH_DIAGONAL])
	assert_eq(_struck, [Move.SLASH_DIAGONAL])


func test_the_button_held_turns_the_cut_into_the_heavy_one() -> void:
	_press(1.5)

	assert_eq(_started, [Move.SLASH_DIAGONAL, Move.SLASH_HEAVY], "light on the press, then heavy")
	assert_eq(_struck, [Move.SLASH_HEAVY], "the light cut never landed")


func test_two_hands_hold_into_the_great_heavy_cut() -> void:
	_fighter.is_two_handed = true
	_press(1.5)

	assert_eq(_started, [Move.GREAT_DIAGONAL, Move.GREAT_HEAVY])
	assert_eq(_struck, [Move.GREAT_HEAVY])


func test_the_heavy_cut_winds_up_for_about_a_second_and_hits_1_8_times_as_hard() -> void:
	var energy: Dictionary = UnarmedFighter.ENERGY_BY_MOVE
	var light: float = (
		(energy[Move.SLASH_DIAGONAL] + energy[Move.SLASH_HORIZONTAL] + energy[Move.SLASH_CHOP])
		/ 3.0
	)

	assert_between(UnarmedFighter.STRIKE_SECONDS_BY_MOVE[Move.SLASH_HEAVY], 0.9, 1.2)
	assert_between(UnarmedFighter.STRIKE_SECONDS_BY_MOVE[Move.GREAT_HEAVY], 0.9, 1.2)
	assert_almost_eq(UnarmedFighter.ENERGY_BY_MOVE[Move.SLASH_HEAVY], light * 1.8, 0.01)


func test_a_cut_that_already_struck_does_not_turn_heavy() -> void:
	_fighter.request_attack(SLASH)
	_advance(0.3)
	_fighter.is_slash_held = true
	_advance(0.4)

	assert_eq(_started, [Move.SLASH_DIAGONAL])


func test_holding_the_button_does_not_turn_a_punch_heavy() -> void:
	_fighter.is_slash_held = true
	_fighter.request_attack(UnarmedFighter.Attack.PUNCH)
	_advance(0.5)

	assert_eq(_started, [Move.JAB])


## The cut button goes down, a cut is asked, and the button stays down for seconds.
func _press(seconds: float) -> void:
	_fighter.is_slash_held = true
	_fighter.request_attack(SLASH)
	_advance(seconds)
	_fighter.is_slash_held = false
	_advance(1.6 - seconds)


func _advance(seconds: float) -> void:
	for _step: int in roundi(seconds / STEP):
		_fighter.advance(STEP)


func test_a_held_bash_turns_into_the_heavy_bash_with_the_jab_times_the_heavy_power() -> void:
	_fighter.request_attack(UnarmedFighter.Attack.BASH)
	_fighter.is_slash_held = true
	_advance(UnarmedFighter.HEAVY_HOLD_SECONDS)

	assert_eq(_fighter.current_move(), Move.BASH_HEAVY)
	assert_eq(_struck, [] as Array[UnarmedFighter.Move], "the light bash never landed first")
	assert_true(_fighter.is_committed(), "the heavy bash owns the whole body")
	assert_almost_eq(
		_fighter.energy_of(Move.BASH_HEAVY),
		_fighter.energy_of(Move.JAB) * FighterMoves.HEAVY_POWER,
		0.001
	)


func test_tapped_bashes_chain_two_shoves_that_land_where_a_punch_lands() -> void:
	_fighter.request_attack(UnarmedFighter.Attack.BASH)
	var bash: Impact = _fighter.impact_of(Move.BASH_1, Vector3.ZERO, Vector3.FORWARD)

	_fighter.advance(UnarmedFighter.CHAIN_SECONDS_BY_MOVE[Move.BASH_1] / 1.3 - 0.05)
	_fighter.request_attack(UnarmedFighter.Attack.BASH)
	_fighter.advance(0.06)

	assert_eq(_fighter.current_move(), Move.BASH_2)
	assert_eq(bash.origin.z, -BlowImpact.STRIKE_REACH_BY_ATTACK[UnarmedFighter.Attack.PUNCH])
	assert_eq(bash.energy, UnarmedFighter.ENERGY_BY_MOVE[Move.JAB])


func test_a_tapped_bash_stays_the_light_one() -> void:
	_fighter.request_attack(UnarmedFighter.Attack.BASH)
	_fighter.is_slash_held = true
	_advance(0.1)
	_fighter.is_slash_held = false
	_advance(0.2)

	assert_eq(_started, [Move.BASH_1] as Array[UnarmedFighter.Move])
	assert_eq(_struck, [Move.BASH_1] as Array[UnarmedFighter.Move])


## Cliques rápidos em sequência (soltar e apertar no mesmo quadro antes de advance() rodar) nunca
## somam tempo de segurar entre um clique e outro.
func test_rapid_clicks_with_same_frame_release_and_press_never_turn_heavy() -> void:
	_fighter.is_slash_held = true
	_fighter.request_attack(SLASH)
	_advance(0.1)
	# Solta o primeiro clique e aperta o segundo no mesmo quadro (sem advance no meio).
	_fighter.is_slash_held = false
	_fighter.is_slash_held = true
	_fighter.request_attack(SLASH)
	_advance(0.1)
	_fighter.is_slash_held = false
	_advance(0.4)

	assert_does_not_have(
		_started, Move.SLASH_HEAVY, "dois cliques curtos em sequência não viram golpe segurado"
	)


## Um clique rápido guardado (buffer) durante o fim de um golpe não carrega tempo de segurar para
## dentro do golpe seguinte (ex.: adaga / combo rápido).
func test_rapid_click_buffered_during_blow_does_not_turn_next_blow_heavy() -> void:
	_fighter.weapon.moveset = FighterMoves.Moveset.STAB
	_fighter.weapon.speed = 1.25
	_fighter.request_attack(SLASH)
	# Avança até 90 ms antes de abrir o cancelamento para o 2º golpe (dentro da janela de 120 ms).
	var open_at: float = (
		UnarmedFighter.STRIKE_SECONDS_BY_MOVE[Move.THRUST] / _fighter.weapon.speed
		+ _fighter.windows.combo_recovery_seconds
	)
	_advance(open_at - 0.09)
	# Clique rápido de 130 ms (90 ms antes + 40 ms depois de começar o 2º golpe).
	_fighter.is_slash_held = true
	_fighter.request_attack(SLASH)
	_advance(0.13)
	_fighter.is_slash_held = false
	_advance(0.4)

	assert_does_not_have(
		_started, Move.THRUST_HEAVY, "clique rápido no buffer do combo não vira golpe segurado"
	)
