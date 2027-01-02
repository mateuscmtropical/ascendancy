extends GutTest
## The fire belongs to Aldric's great sword and not to him (SwordFire; owner, 2027-01-02: "esses
## efeitos tem que estar ligados a espada, pois na hora que o heroi pegar, ela deve fazer eles
## também"): in his hands or in the hero's it burns, its cut is of fire, it breaks the floor where
## it is let fall and it throws the same cut.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const OATHBREAKER: StringName = &"oathbreaker"
const STEEL: StringName = &"espada_curta"
const STEP: float = 1.0 / 60.0

var _player: PlayerController
var _fighter: UnarmedFighter


func test_every_blow_told_here_is_one_of_the_heros() -> void:
	for table: Dictionary in [SwordFire.SLAMS, SwordFire.THROWS]:
		for move: FighterMoves.Move in table:
			assert_true(FighterMoves.STRIKE_SECONDS_BY_MOVE.has(move), str(move))


func test_it_burns_in_the_hands_of_both() -> void:
	var boss: KnightModel = preload("res://features/floor/knight_model.tscn").instantiate()

	add_child_autofree(boss)
	await _spawn(OATHBREAKER)

	assert_eq(boss.find_children("*", "KnightSwordFlare", true, false).size(), 1, "Aldric's")
	assert_eq(_player.find_children("*", "KnightSwordFlare", true, false).size(), 1, "the hero's")
	assert_not_null(_trail()._skin, "its cut is of fire")
	assert_eq((_trail()._skin as ShaderMaterial).shader, KnightArms.CUT)


func test_steel_does_not_burn_and_nothing_is_left_of_the_fire_when_it_changes() -> void:
	await _spawn(OATHBREAKER)
	_wield(STEEL)
	await wait_physics_frames(80)

	assert_eq(_player.find_children("*", "SwordFire", true, false).size(), 0)
	assert_null(_trail()._skin)
	await _strike(FighterMoves.Move.GREAT_RISING)
	assert_eq(_in_the_world("KnightCrescent").size(), 0)


func test_the_heros_rip_throws_the_cut_of_aldric() -> void:
	await _spawn(OATHBREAKER)
	await _strike(FighterMoves.Move.GREAT_RISING)

	var thrown: Array = _in_the_world("KnightCrescent")

	assert_eq(thrown.size(), 1)
	assert_eq((thrown[0] as KnightCrescent).author, _player)
	assert_gt((thrown[0] as KnightCrescent).energy, 20.0)


func test_it_goes_through_who_stands_far_and_hurts_him_once() -> void:
	var near: Creature
	var far: Creature
	var aside: Creature
	var struck: Array

	await _spawn(OATHBREAKER)
	near = _creature(Vector3(0.0, 0.0, 9.0))
	far = _creature(Vector3(0.3, 0.0, 26.0))
	aside = _creature(Vector3(6.0, 0.0, 12.0))
	await wait_physics_frames(2)
	struck = KnightCrescent.throw(self, _player, 1.2, 60.0, false, Vector3.BACK)._struck

	var health: float = near.vitals.value(Vitals.Pool.HEALTH)

	for tick in 80:
		await wait_physics_frames(1)

	assert_lt(near.vitals.value(Vitals.Pool.HEALTH), health, "it hurts who is near")
	assert_lt(far.vitals.value(Vitals.Pool.HEALTH), health, "and who is at the end of its way")
	assert_eq(aside.vitals.value(Vitals.Pool.HEALTH), health, "not who is out of it")
	assert_eq(struck.size(), 2, "each of them once")


func test_it_breaks_the_floor_where_the_hero_lets_it_fall() -> void:
	await _spawn(OATHBREAKER)
	await _strike(FighterMoves.Move.GREAT_CHOP_HIGH)

	assert_eq(_in_the_world("KnightImpact").size(), 1)
	assert_eq(_in_the_world("KnightPyre").size(), 1)
	assert_eq(_in_the_world("WarnRing").size(), 0)


func test_a_cut_that_lands_on_nobody_is_only_a_cut() -> void:
	await _spawn(OATHBREAKER)
	await _strike(FighterMoves.Move.GREAT_DIAGONAL)

	assert_eq(_in_the_world("KnightImpact").size(), 0)
	assert_eq(_in_the_world("KnightCrescent").size(), 0)


func _spawn(weapon: StringName) -> void:
	var ground: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = Vector3(200.0, 1.0, 200.0)
	shape.shape = box
	ground.add_child(shape)
	ground.position.y = -0.5
	add_child_autofree(ground)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_fighter = _player.get_node(^"UnarmedFighter")
	(_player.get_node(^"CharacterModel") as Node3D).rotation.y = 0.0
	_wield(weapon)
	await wait_physics_frames(100)


func _wield(weapon: StringName) -> void:
	var inventory: Inventory = _player.get_node(^"Inventory")

	for slot: ItemCatalog.Slot in [ItemCatalog.Slot.MAIN_HAND, ItemCatalog.Slot.OFF_HAND]:
		inventory.unequip(inventory.equipped_in(slot))

	inventory.add_item(weapon, 1)
	inventory.equip(weapon, ItemCatalog.Slot.MAIN_HAND)
	(_player.get_node(^"WeaponHands") as WeaponHands).set_armed(true)


func _strike(move: FighterMoves.Move) -> void:
	_fighter._start_move(UnarmedFighter.Attack.SLASH, move)
	await wait_for_signal(_fighter.strike_reached, 3.0)


func _trail() -> BladeTrail:
	return _player.find_children("*", "CarriedWeapons", true, false)[0].main_trail


## What is there now of that kind, but not what was only drawn ahead of its time.
func _in_the_world(kind: String) -> Array:
	return find_children("*", kind, true, false).filter(
		func(node: Node) -> bool:
			return not node.get_path().get_concatenated_names().contains("Sample")
	)


func _creature(at: Vector3) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = Creature.Species.BANDIT
	creature.position = at
	creature.group = [creature]
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.seed_random(3)
	add_child_autofree(creature)
	creature.set_physics_process(false)

	return creature
