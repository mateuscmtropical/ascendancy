extends GutTest
## Every weapon with every other, one in each hand (P50): equipped, changed with the weapons out,
## striking, against the bosses and with the hero levels.

# gdlint: disable=constant-name
const Attack = UnarmedFighter.Attack
# gdlint: enable=constant-name
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const OFF: ItemCatalog.Slot = ItemCatalog.Slot.OFF_HAND
const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH
const STEP: float = 1.0 / 60.0
## Longer than the slowest blow.
const BLOW_STEPS: int = 240
## Metres from the hero to the one he strikes: the reach of the dagger.
const FOE_DISTANCE: float = 1.0
## Where the struck ones wait for the end of the test, out of every reach.
const AWAY: Vector3 = Vector3(0.0, 0.0, 500.0)
## A pair of each kind of weapon, and one of two kinds.
const PAIRS: Array[Array] = [
	[&"espada_curta", &"espada_longa"],
	[&"adaga", &"adaga"],
	[&"lanca", &"lanca"],
	[&"machado", &"maca"],
	[&"clava", &"clava"],
	[&"machado", &"adaga"],
]

var _player: PlayerController
var _hands: WeaponHands
var _fighter: UnarmedFighter
var _inventory: Inventory
var _strikes: int = 0


func before_each() -> void:
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_player.set_physics_process(false)
	_hands = _player.get_node("WeaponHands")
	_fighter = _player.get_node("UnarmedFighter")
	_inventory = _player.get_node("Inventory")
	_fighter.strike_reached.connect(_count_strike)
	await wait_physics_frames(1)


func test_every_pair_strikes_once_with_the_strength_of_its_weapons() -> void:
	for pair: Array in _every_pair():
		var label: String = "%s and %s" % pair
		var is_of_a_kind: bool = ItemCatalog.moveset_of(pair[0]) == ItemCatalog.moveset_of(pair[1])
		var move: UnarmedFighter.Move
		var energy: float

		await _arm(pair)
		assert_eq(_hands.hold(), WeaponPoses.Hold.DUAL, label)
		assert_eq(_inventory.equipped_in(ItemCatalog.Slot.MAIN_HAND), pair[0], label)
		assert_eq(_inventory.equipped_in(OFF), pair[1], label)

		_strike()
		move = _fighter.current_move()
		energy = _fighter.impact_of(move, Vector3.ZERO, Vector3.FORWARD).energy
		_finish_the_blow()

		assert_eq(
			_fighter.current_attack(), Attack.TWIN if is_of_a_kind else Attack.OFF_SLASH, label
		)
		assert_eq(_strikes, 1, "%s: one strike a blow" % label)
		assert_almost_eq(
			energy / FighterMoves.ENERGY_BY_MOVE[move],
			_power_behind(pair, is_of_a_kind),
			0.001,
			label
		)


func test_three_presses_are_the_three_blows_of_the_combo() -> void:
	for pair: Array in PAIRS:
		var seen: Array[UnarmedFighter.Move] = []
		var keep: Callable = func(move: UnarmedFighter.Move) -> void: seen.append(move)
		var moveset: FighterMoves.Moveset = ItemCatalog.moveset_of(pair[1])
		var chain: Array = (
			FighterMoves.TWIN_CHAIN_BY_MOVESET[moveset]
			if ItemCatalog.moveset_of(pair[0]) == moveset
			else FighterMoves.CHAIN_BY_MOVESET[moveset]
		)

		await _arm(pair)
		_fighter.move_started.connect(keep)
		_strike()
		for step in 2:
			_fighter.advance(FighterMoves.CHAIN_SECONDS_BY_MOVE[_fighter.current_move()] - 0.05)
			_strike()
			_fighter.advance(0.06)
		_finish_the_blow()
		_fighter.move_started.disconnect(keep)

		assert_eq(seen, chain.slice(0, 3), "%s and %s" % pair)


func test_changing_the_left_hand_with_the_weapons_out() -> void:
	await _arm([&"espada_curta", &"adaga"])
	_strike()
	_finish_the_blow()
	assert_eq(_fighter.current_attack(), Attack.OFF_SLASH)

	await _put_in_the_left(&"espada_longa")
	_strike()
	assert_eq(_fighter.current_attack(), Attack.TWIN, "two swords now")
	assert_eq(_fighter.weapon_by_attack[Attack.TWIN].weight, 5.0)
	_finish_the_blow()

	await _put_in_the_left(&"broquel")
	_press(WeaponHands.BLOCK_ACTION, true)
	assert_eq(_hands.hold(), WeaponPoses.Hold.SHIELD)
	assert_true(_fighter.is_blocking(), "the shield guards again")
	_press(WeaponHands.BLOCK_ACTION, false)

	await _put_in_the_left(&"adaga")
	_strike()
	assert_false(_fighter.is_blocking())
	assert_eq(_fighter.current_attack(), Attack.OFF_SLASH)


func test_changing_the_right_hand_with_the_weapons_out() -> void:
	await _arm([&"adaga", &"machado"])
	_strike()
	_finish_the_blow()
	assert_eq(_fighter.current_attack(), Attack.OFF_SLASH)

	_inventory.add_item(&"maca", 1)
	_inventory.equip(&"maca")
	await wait_physics_frames(1)
	_strike()

	assert_eq(_fighter.current_attack(), Attack.TWIN, "an axe and a mace are of a kind")


func test_every_boss_bleeds_once_for_a_blow_of_every_pair() -> void:
	for index in PAIRS.size() * BossCatalog.BOSSES.size():
		var pair: Array = PAIRS[index % PAIRS.size()]
		var boss_id: StringName = BossCatalog.BOSSES.keys()[index / PAIRS.size()]
		var boss: Boss = Boss.new(boss_id)
		var label: String = "%s and %s on %s" % [pair[0], pair[1], boss_id]
		var full: float

		_player.get_node(^"PlayerCombat").set_level(BossCatalog.of(boss_id)["level"])
		await _arm(pair)
		_stand_before_the_hero(boss)
		boss._enter(Boss.State.CHASE)
		_strike()
		full = _full_damage()
		_finish_the_blow()

		_assert_one_blow(_lost(boss), full, label)
		boss.position = AWAY


func test_the_level_grows_the_blows_of_every_pair() -> void:
	for pair: Array in PAIRS:
		var lost: Array[float] = []

		for level: int in [1, 11]:
			_player.get_node(^"PlayerCombat").set_level(level)
			lost.append(await _damage_to_a_boar(pair))

		assert_gt(lost[0], 0.0, "%s and %s" % pair)
		assert_almost_eq(lost[1], lost[0] * 2.0, 0.01, "%s and %s" % pair)


func _damage_to_a_boar(pair: Array) -> float:
	var boar: Creature = Creature.new()
	var lost: float

	boar.species = Creature.Species.BOAR
	boar.group = [boar]
	await _arm(pair)
	_stand_before_the_hero(boar)
	boar.vitals.max_by_pool = {HEALTH: 100000.0}
	boar.vitals.refill()
	_strike()
	_finish_the_blow()
	lost = _lost(boar)
	boar.position = AWAY

	return lost


## A hand blow takes from HAND_BLOW_FLOOR_SHARE to all of its damage, by where it touches.
func _assert_one_blow(lost: float, full: float, label: String) -> void:
	assert_between(lost, full * CreatureBlows.HAND_BLOW_FLOOR_SHARE * 0.9, full * 1.001, label)


func _full_damage() -> float:
	var impact: Impact = _fighter.impact_of(_fighter.current_move(), Vector3.ZERO, Vector3.FORWARD)

	return Vitals.damage_from_energy(impact.energy, impact.damage_room)


func _lost(foe: Creature) -> float:
	return foe.vitals.maximum(HEALTH) - foe.vitals.value(HEALTH)


func _stand_before_the_hero(foe: Creature) -> void:
	foe.prey = _player
	foe.ground = func(_x: float, _z: float) -> float: return 0.0
	foe.position = _player.global_position + _player.model_forward() * FOE_DISTANCE
	add_child_autofree(foe)
	foe.set_physics_process(false)


## Every weapon of the shops and of the bosses in the right hand with each of them in the left.
func _every_pair() -> Array:
	var items: Array = ItemCatalog.ITEMS.keys() + BossPrizes.ITEMS.keys()
	var weapons: Array = items.filter(_is_weapon)

	return range(weapons.size() * weapons.size()).map(
		func(index: int) -> Array:
			return [weapons[index / weapons.size()], weapons[index % weapons.size()]]
	)


func _is_weapon(item: StringName) -> bool:
	return ItemCatalog.slot_of(item) == ItemCatalog.Slot.MAIN_HAND


func _power_behind(pair: Array, is_of_a_kind: bool) -> float:
	var right: float = WieldedWeapon.of(pair[0]).power
	var left: float = WieldedWeapon.of(pair[1]).power

	return (right + left) * 0.5 * WieldedWeapon.TWIN_POWER if is_of_a_kind else left


## Two copies of the weapon that goes in both hands.
func _arm(pair: Array) -> void:
	_fighter.cancel()
	_player.get_node(^"Vitals").refill()
	_inventory.add_item(pair[0], 2)
	_inventory.equip(pair[0])
	await _put_in_the_left(pair[1])
	_hands.set_armed(true)
	_strikes = 0


func _put_in_the_left(item: StringName) -> void:
	_inventory.add_item(item, 2)
	_inventory.equip(item, OFF)
	await wait_physics_frames(1)


## A tap: held, the blow would turn heavy.
func _strike() -> void:
	_press(WeaponHands.BLOCK_ACTION, true)
	_press(WeaponHands.BLOCK_ACTION, false)


func _finish_the_blow() -> void:
	for step in BLOW_STEPS:
		_fighter.advance(STEP)
		CombatStep.advance_hold(_player, STEP)

	assert_false(_fighter.is_attacking(), "the blow ends")


func _press(action: StringName, is_down: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_down
	_hands.take_input(event, true)


func _count_strike(_move: UnarmedFighter.Move) -> void:
	_strikes += 1
