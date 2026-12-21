extends GutTest
## The damage the bag writes is the damage a creature takes: under the figure, on the weapon's card
## and in the comparison, at level 1 and at level 100, with points on strength, with every weapon
## and with bare hands. The number is checked against the fighter's own blow.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const LEVELS: Array[int] = [1, 100]
const MAIN: ItemCatalog.Slot = ItemCatalog.Slot.MAIN_HAND

var _player: PlayerController
var _combat: PlayerCombat
var _inventory: Inventory
var _screen: InventoryScreen


func before_each() -> void:
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_combat = _player.get_node("PlayerCombat")
	_inventory = _player.get_node("Inventory")
	_screen = _player.get_node("InventoryScreen")
	await wait_process_frames(2)


func after_each() -> void:
	_screen.set_open(false)
	get_tree().paused = false


func test_every_weapon_shows_what_a_creature_takes_at_both_levels() -> void:
	var weapons: Array = ItemCatalog.ITEMS.keys().filter(
		func(item: StringName) -> bool: return ItemCatalog.slot_of(item) == MAIN
	)

	assert_gt(weapons.size(), 5)

	for level in LEVELS:
		_combat.set_level(level)
		weapons.map(_check_weapon)


func test_strength_counts_too() -> void:
	_combat.attributes.set_level(HeroAttributes.Stat.STRENGTH, 40, _player.get_node("Vitals"))
	_check_weapon(&"espada_curta")

	assert_gt(ItemStats.right_hand_damage(_inventory), 50.0)


## Both hands on the hilt: another first blow, and stronger (grip_power).
func test_the_grip_of_now_counts() -> void:
	var fighter: UnarmedFighter = _player.get_node("UnarmedFighter")
	var one_hand: float = ItemStats.right_hand_damage(_inventory)

	fighter.is_two_handed = true
	fighter.grip_power = WeaponPoses.TWO_HAND_POWER

	assert_gt(ItemStats.right_hand_damage(_inventory), one_hand)
	assert_almost_eq(
		ItemStats.right_hand_damage(_inventory),
		_taken(
			FighterMoves.GREAT_CHAIN_BY_MOVESET[FighterMoves.Moveset.CUT][0],
			UnarmedFighter.Attack.SLASH
		),
		0.5
	)

	var dagger: float = ItemStats.shown_value_of(&"adaga", ItemCatalog.Stat.POWER, _player)

	fighter.is_two_handed = false
	fighter.grip_power = 1.0

	assert_eq(
		ItemStats.shown_value_of(&"adaga", ItemCatalog.Stat.POWER, _player),
		dagger,
		"the dagger has no room for the second hand"
	)


func test_bare_hands_show_the_punch() -> void:
	_inventory.unequip(&"espada_curta")

	for level in LEVELS:
		_combat.set_level(level)

		assert_almost_eq(
			ItemStats.right_hand_damage(_inventory),
			_taken(FighterMoves.Move.JAB, UnarmedFighter.Attack.PUNCH),
			0.5
		)


func test_the_card_and_the_comparison_follow_the_level() -> void:
	_inventory.add_item(&"espada_longa", 1)
	_screen.set_open(true)
	_screen.choose(&"espada_longa")

	assert_string_contains(_screen.stats_text(), "Damage  60")
	assert_string_contains(_screen.compare_text(), "Damage  50  »  60")
	assert_string_contains(_screen.totals_text(), "Damage  50")

	_screen.set_open(false)
	_combat.set_level(100)
	_screen.set_open(true)
	_screen.choose(&"espada_longa")

	assert_string_contains(_screen.stats_text(), "Damage  654")
	assert_string_contains(_screen.compare_text(), "Damage  545  »  654")
	assert_string_contains(_screen.totals_text(), "Damage  545")


func _check_weapon(weapon: StringName) -> void:
	_inventory.add_item(weapon, 1)
	_inventory.equip(weapon)

	assert_almost_eq(
		ItemStats.right_hand_damage(_inventory),
		_taken(
			FighterMoves.CHAIN_BY_MOVESET[ItemCatalog.moveset_of(weapon)][0],
			UnarmedFighter.Attack.SLASH
		),
		0.5,
		"%s at level %d" % [weapon, _combat.level]
	)


## What a creature takes from move, given by the hero as he is now.
func _taken(move: FighterMoves.Move, attack: UnarmedFighter.Attack) -> float:
	var fighter: UnarmedFighter = _player.get_node("UnarmedFighter")

	fighter.set(&"_attack", attack)

	var blow: Impact = fighter.impact_of(move, Vector3.ZERO, Vector3.FORWARD)

	return CreatureBlows.damage_of(blow, blow.energy, _player)
