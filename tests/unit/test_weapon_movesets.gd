extends GutTest
## Each weapon class has its own cuts (F07 and A23 of the comparison with Elden Ring; P45, the
## owner on 21/12: the weapons varied too little): the spear only thrusts, the dagger stabs and
## slices, the mace and the axe open from overhead, the sword cuts four ways. Each family holds its
## own heavy blow, who comes sprinting gets the running cut and who comes out of a roll the low one.

# gdlint: disable=constant-name
const Move = UnarmedFighter.Move
const Moveset = FighterMoves.Moveset
# gdlint: enable=constant-name
const SLASH: UnarmedFighter.Attack = UnarmedFighter.Attack.SLASH
const MOVESET_BY_ITEM: Dictionary[StringName, FighterMoves.Moveset] = {
	&"espada_curta": Moveset.CUT,
	&"espada_longa": Moveset.CUT,
	&"clava": Moveset.CLUB,
	&"lanca": Moveset.THRUST,
	&"adaga": Moveset.STAB,
	&"machado": Moveset.SMASH,
	&"maca": Moveset.SMASH,
}

var _fighter: UnarmedFighter
var _runner: CharacterBody3D
var _started: Array[UnarmedFighter.Move] = []


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var body_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_runner = CharacterBody3D.new()
	body_shape.shape = SphereShape3D.new()
	_runner.add_child(body_shape)
	_runner.position = Vector3.UP * 0.5
	add_child_autofree(_runner)
	_fighter = UnarmedFighter.new()
	_started.clear()
	_runner.add_child(_fighter)
	_fighter.move_started.connect(func(move: UnarmedFighter.Move) -> void: _started.append(move))


func test_each_weapon_says_its_moveset(
	item: StringName = use_parameters(MOVESET_BY_ITEM.keys())
) -> void:
	assert_eq(ItemCatalog.moveset_of(item), MOVESET_BY_ITEM[item])


func test_no_two_movesets_share_their_combo_or_all_but_one_cut() -> void:
	var chains: Array = FighterMoves.CHAIN_BY_MOVESET.values()

	for index in chains.size() * chains.size():
		var first: Array = chains[index % chains.size()]
		var second: Array = chains[floori(float(index) / chains.size())]
		var shared: Array = first.filter(second.has)

		if first != second:
			assert_lte(shared.size(), 2, "%s and %s" % [first, second])


func test_each_moveset_plays_its_whole_combo(
	moveset: FighterMoves.Moveset = use_parameters(FighterMoves.CHAIN_BY_MOVESET.keys())
) -> void:
	var chain: Array = FighterMoves.CHAIN_BY_MOVESET[moveset]

	_fighter.weapon.moveset = moveset
	_fighter.request_attack(SLASH)

	for step in chain.size() - 1:
		_fighter.request_attack(SLASH)
		_fighter.advance(FighterMoves.CHAIN_SECONDS_BY_MOVE[_fighter.current_move()])

	assert_eq(_started, chain)


func test_each_moveset_holds_its_own_heavy_blow(
	moveset: FighterMoves.Moveset = use_parameters(MovesetBlows.HEAVY.keys())
) -> void:
	_fighter.weapon.moveset = moveset
	_fighter.is_slash_held = true
	_fighter.request_attack(SLASH)
	_fighter.advance(0.1)
	_fighter.advance(0.1)

	assert_eq(_started[1], MovesetBlows.HEAVY[moveset])
	assert_true(_fighter.holds_feet())


## More cuts, not more damage: the old three-cut combos gave 84 to 91 of energy a second.
func test_no_combo_hits_harder_per_second_than_the_old_ones(
	chain: Array = use_parameters(
		FighterMoves.CHAIN_BY_MOVESET.values() + FighterMoves.GREAT_CHAIN_BY_MOVESET.values()
	)
) -> void:
	var energy: float = 0.0
	var seconds: float = 0.0

	for move: UnarmedFighter.Move in chain:
		energy += FighterMoves.ENERGY_BY_MOVE[move]
		seconds += FighterMoves.CHAIN_SECONDS_BY_MOVE[move]

	assert_between(energy / seconds, 80.0, 95.0, "%s" % [chain])


func test_each_moveset_plays_its_whole_combo_with_two_hands(
	moveset: FighterMoves.Moveset = use_parameters(FighterMoves.GREAT_CHAIN_BY_MOVESET.keys())
) -> void:
	var chain: Array = FighterMoves.GREAT_CHAIN_BY_MOVESET[moveset]

	_fighter.weapon.moveset = moveset
	_fighter.is_two_handed = true
	_fighter.request_attack(SLASH)

	for step in chain.size() - 1:
		_fighter.request_attack(SLASH)
		_fighter.advance(FighterMoves.CHAIN_SECONDS_BY_MOVE[_fighter.current_move()])

	assert_eq(_started, chain)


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


func test_a_cut_long_after_the_roll_is_the_usual_one() -> void:
	_fighter.is_rolling = true
	_fighter.is_rolling = false
	_fighter.advance(UnarmedFighter.ROLL_CUT_SECONDS + 0.01)
	_fighter.request_attack(SLASH)

	assert_eq(_started, [Move.SLASH_DIAGONAL])


func test_the_spear_in_two_hands_thrusts_with_both() -> void:
	_fighter.weapon.moveset = Moveset.THRUST
	_fighter.is_two_handed = true
	_chain_three()

	assert_eq(_started, [Move.GREAT_THRUST, Move.GREAT_STAB, Move.GREAT_THRUST_LONG])


func test_the_mace_opens_from_overhead_with_one_hand_and_with_two() -> void:
	_fighter.weapon.moveset = Moveset.SMASH
	_fighter.request_attack(SLASH)
	_fighter.cancel()
	_fighter.is_two_handed = true
	_fighter.request_attack(SLASH)

	assert_eq(_started, [Move.SLASH_SMASH, Move.GREAT_SMASH])


func test_the_long_thrust_reaches_0_6_m_past_a_cut_and_still_hits_up_close() -> void:
	var cut: Impact = _fighter.impact_of(Move.SLASH_HORIZONTAL, Vector3.ZERO, Vector3.FORWARD)
	var thrust: Impact = _fighter.impact_of(Move.THRUST_LONG, Vector3.ZERO, Vector3.FORWARD)
	var far: Vector3 = cut.origin + Vector3.FORWARD * 0.6

	assert_eq(thrust.origin, cut.origin, "it starts where a cut lands")
	assert_almost_eq(thrust.energy_at(far), thrust.energy_at(thrust.origin), 0.01)
	assert_lt(cut.energy_at(far), thrust.energy_at(far), "a cut is weaker out there")


func test_a_cut_asked_while_sprinting_is_the_running_cut() -> void:
	await _run_at(8.0)
	_fighter.request_attack(SLASH)

	assert_eq(_started, [Move.SLASH_RUNNING])
	assert_true(_fighter.is_committed(), "the whole body cuts")
	assert_false(_fighter.holds_feet(), "the body keeps its speed into the strike")

	_fighter.advance(UnarmedFighter.STRIKE_SECONDS_BY_MOVE[Move.SLASH_RUNNING] + 0.01)

	assert_true(_fighter.holds_feet(), "and stops there")


func test_a_spear_asked_while_sprinting_lunges() -> void:
	_fighter.weapon.moveset = Moveset.THRUST
	await _run_at(8.0)
	_fighter.request_attack(SLASH)

	assert_eq(_started, [Move.THRUST_RUNNING])
	assert_false(_fighter.holds_feet(), "the body keeps its speed into the strike")


func test_a_cut_asked_while_jogging_is_the_usual_one() -> void:
	await _run_at(5.2)
	_fighter.request_attack(SLASH)

	assert_eq(_started, [Move.SLASH_DIAGONAL])


func test_a_fighter_nobody_carries_never_gets_the_running_cut() -> void:
	await _run_at(8.0)
	_fighter.runner = null
	_fighter.request_attack(SLASH)

	assert_eq(_started, [Move.SLASH_DIAGONAL])


func test_the_heavy_cut_roots_the_feet() -> void:
	_fighter.is_on_the_move = true
	_fighter.is_slash_held = true
	_fighter.request_attack(SLASH)
	_fighter.advance(0.1)
	_fighter.advance(0.1)

	assert_eq(_started, [Move.SLASH_DIAGONAL, Move.SLASH_HEAVY])
	assert_true(_fighter.holds_feet())


func _chain_three() -> void:
	_fighter.request_attack(SLASH)

	for step in 2:
		_fighter.request_attack(SLASH)
		_fighter.advance(1.1)


## The body carrying the fighter, on the floor at this ground speed.
func _run_at(speed: float) -> void:
	_fighter.runner = _runner

	for _frame: int in 4:
		_runner.velocity = Vector3(0.0, -1.0, -speed)
		_runner.move_and_slide()
		await wait_physics_frames(1)

	_runner.velocity = Vector3(0.0, 0.0, -speed)
