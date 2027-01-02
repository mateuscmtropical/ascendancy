extends GutTest
## Two weapons striking together hurt more than one of them in two hands, in every blow (the owner,
## 2027-01-02: "são 2 espadas batendo, não 1 apenas, deveria ser mais forte que 1 espada em duas
## mãos"). It was the other way round: the mean of both went in, without the strength of the grip,
## and the ceiling of the damage cut what was left.

# gdlint: disable=constant-name
const Attack = UnarmedFighter.Attack
const Grip = MovesetBlows.Grip
# gdlint: enable=constant-name
## At least this many times the blow of the same place in the combo of two hands.
const CLEARLY: float = 1.12
const COMBO_CLEARLY: float = 1.2
const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH
const TABLES: Dictionary[String, Dictionary] = {
	"held": MovesetBlows.HEAVY_BY_GRIP,
	"out of a dodge": MovesetBlows.ROLL_BY_GRIP,
	"running": MovesetBlows.RUNNING_BY_GRIP,
}


func test_each_blow_of_two_is_stronger_than_the_same_one_in_two_hands() -> void:
	# The dagger has no room for the second hand.
	for item in _weapons().filter(ItemCatalog.allows_two_hands):
		var moveset: FighterMoves.Moveset = ItemCatalog.moveset_of(item)
		var twin: Array = MovesetBlows.CHAIN_BY_GRIP[Grip.TWIN][moveset]
		var great: Array = MovesetBlows.CHAIN_BY_GRIP[Grip.TWO_HANDS][moveset]

		for index in mini(twin.size(), great.size()):
			_assert_stronger(item, twin[index], great[index], "blow %d" % index)

		for named in TABLES:
			_assert_stronger(
				item,
				TABLES[named][Grip.TWIN][moveset],
				TABLES[named][Grip.TWO_HANDS][moveset],
				named
			)


func test_the_combo_of_two_gives_more_per_second() -> void:
	for item in _weapons():
		var moveset: FighterMoves.Moveset = ItemCatalog.moveset_of(item)
		var twin: float = _per_second(item, Grip.TWIN, moveset)
		var great: float = _per_second(item, Grip.TWO_HANDS, moveset)
		var one: float = _per_second(item, Grip.ONE_HAND, moveset)

		gut.p("%s: 1 hand %.0f, 2 hands %.0f, two %.0f a second" % [item, one, great, twin])
		assert_gt(twin, great * COMBO_CLEARLY, item)


## On a body, and not only on paper.
func test_the_body_loses_more() -> void:
	var two: float = await _lost_to(Attack.TWIN, FighterMoves.Move.TWIN_CROSS)
	var great: float = await _lost_to(Attack.SLASH, FighterMoves.Move.GREAT_DIAGONAL)

	assert_gt(great, 0.0)
	assert_gt(two, great * CLEARLY)


func test_only_the_blow_of_two_has_the_higher_ceiling() -> void:
	assert_almost_eq(Vitals.damage_from_energy(200.0), 110.0, 0.01)
	assert_almost_eq(Vitals.damage_from_energy(200.0, WieldedWeapon.TWIN_ROOM), 155.0, 0.01)
	assert_eq(_blow(&"espada_longa", Attack.SLASH, FighterMoves.Move.SLASH_HEAVY).damage_room, 1.0)
	assert_eq(
		_blow(&"espada_longa", Attack.TWIN, FighterMoves.Move.TWIN_HEAVY_CUT).damage_room,
		WieldedWeapon.TWIN_ROOM
	)


func _assert_stronger(
	item: StringName, twin: FighterMoves.Move, great: FighterMoves.Move, label: String
) -> void:
	assert_gt(
		_damage(item, Attack.TWIN, twin),
		_damage(item, Attack.SLASH, great, true) * CLEARLY,
		"%s, %s" % [item, label]
	)


func _per_second(item: StringName, grip: Grip, moveset: FighterMoves.Moveset) -> float:
	var damage: float = 0.0
	var seconds: float = 0.0
	var attack: Attack = Attack.TWIN if grip == Grip.TWIN else Attack.SLASH

	for move: FighterMoves.Move in MovesetBlows.CHAIN_BY_GRIP[grip][moveset]:
		damage += _damage(item, attack, move, grip == Grip.TWO_HANDS)
		seconds += (
			FighterMoves.CHAIN_SECONDS_BY_MOVE[move]
			/ FighterMoves.ANIMATION_SPEED_BY_MOVE.get(move, 1.0)
		)

	return damage / seconds


func _damage(
	item: StringName, attack: Attack, move: FighterMoves.Move, is_two_handed: bool = false
) -> float:
	var blow: Impact = _blow(item, attack, move, is_two_handed)

	return CreatureBlows.damage_of(blow, blow.energy, null)


func _blow(
	item: StringName, attack: Attack, move: FighterMoves.Move, is_two_handed: bool = false
) -> Impact:
	var fighter: UnarmedFighter = autofree(UnarmedFighter.new())
	var weapon: WieldedWeapon = WieldedWeapon.of(item)

	fighter.weapon = weapon
	fighter.weapon_by_attack = {Attack.TWIN: WieldedWeapon.pair(weapon, weapon)}
	fighter.is_two_handed = is_two_handed
	fighter.grip_power = WeaponPoses.TWO_HAND_POWER if is_two_handed else 1.0
	fighter._attack = attack

	return fighter.impact_of(move, Vector3.ZERO, Vector3.FORWARD)


func _lost_to(attack: Attack, move: FighterMoves.Move) -> float:
	var boar: Creature = Creature.new()
	var blow: Impact = _blow(&"espada_longa", attack, move, attack == Attack.SLASH)

	boar.species = Creature.Species.BOAR
	boar.group = [boar]
	boar.ground = func(_x: float, _z: float) -> float: return 0.0
	boar.position = Vector3.FORWARD * 1.3
	add_child_autofree(boar)
	boar.set_physics_process(false)
	boar.vitals.max_by_pool = {HEALTH: 100000.0}
	boar.vitals.refill()
	await wait_physics_frames(1)
	boar.take_world_impact(blow, autofree(Node3D.new()))

	return boar.vitals.maximum(HEALTH) - boar.vitals.value(HEALTH)


func _weapons() -> Array:
	return (ItemCatalog.ITEMS.keys() + BossPrizes.ITEMS.keys()).filter(
		func(item: StringName) -> bool:
			return ItemCatalog.slot_of(item) == ItemCatalog.Slot.MAIN_HAND
	)
