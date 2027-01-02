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


## A change of gear lets go of the two-handed grip (WeaponHands): the bag shows the blow after it.
func test_a_change_of_gear_shows_the_damage_of_the_grip_it_leaves() -> void:
	var hands: WeaponHands = _player.get_node("WeaponHands")
	var fighter: UnarmedFighter = _player.get_node("UnarmedFighter")

	hands.set_armed(true)
	hands.set(&"_is_two_handed", true)
	hands.call(&"_place_weapons")

	assert_true(fighter.is_two_handed)

	_screen.set_open(true)

	assert_eq(_written_damage(), _damage_now())

	var with_two_hands: String = _written_damage()

	_inventory.add_item(&"elmo_ferro", 1)
	_inventory.equip(&"elmo_ferro")

	assert_false(fighter.is_two_handed)
	assert_eq(_written_damage(), _damage_now())
	assert_ne(_written_damage(), with_two_hands)


func test_bare_hands_show_the_punch() -> void:
	_inventory.unequip(&"espada_curta")

	for level in LEVELS:
		_combat.set_level(level)

		assert_almost_eq(
			ItemStats.right_hand_damage(_inventory),
			_taken(FighterMoves.Move.JAB, UnarmedFighter.Attack.PUNCH),
			0.5
		)


## With a weapon in the left hand the board has both buttons, right then left (Elden Ring's R and
## L); two swords strike together with the left one.
func test_a_weapon_in_the_left_hand_has_its_damage_beside_the_right_one() -> void:
	_inventory.add_item(&"espada_longa", 1)
	_inventory.equip(&"espada_longa", ItemCatalog.Slot.OFF_HAND)

	assert_eq(HeroTotals.totals_of(_inventory)[1].slice(0, 2), ["Damage R / L", "50 / 94"])

	_inventory.unequip(&"espada_curta")

	assert_eq(
		HeroTotals.totals_of(_inventory)[1][1],
		"%d / 60" % ItemStats.right_hand_damage(_inventory),
		"the punch is not alone"
	)

	_inventory.equip(&"broquel")

	assert_eq(HeroTotals.totals_of(_inventory)[1][0], "Damage", "a shield has no blow")


## Both hands on the right weapon: the left one is put away and has no blow to show.
func test_the_two_handed_grip_shows_only_the_right_hand() -> void:
	var hands: WeaponHands = _player.get_node("WeaponHands")

	_inventory.add_item(&"espada_longa", 1)
	_inventory.equip(&"espada_longa", ItemCatalog.Slot.OFF_HAND)
	hands.set_armed(true)

	assert_eq(HeroTotals.totals_of(_inventory)[1][1], "50 / 94")

	hands.set(&"_is_two_handed", true)
	hands.call(&"_place_weapons")

	assert_true((_player.get_node("UnarmedFighter") as UnarmedFighter).is_two_handed)
	assert_eq(HeroTotals.totals_of(_inventory)[1].slice(0, 2), ["Damage", _damage_now()])

	hands.set(&"_is_two_handed", false)
	hands.call(&"_place_weapons")

	assert_eq(HeroTotals.totals_of(_inventory)[1][1], "50 / 94", "and back in his hand")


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


## The damage written under the figure, read from its label: totals_text() would sum it again.
func _written_damage() -> String:
	var totals: HeroTotals = _screen.find_children("*", "HeroTotals", true, false)[0]
	var line: Node = totals.get_children().filter(_is_damage_line)[0]

	return (line.get_child(1) as Label).text


func _is_damage_line(line: Node) -> bool:
	return (line.get_child(0) as Label).text == "Damage"


func _damage_now() -> String:
	return "%d" % ItemStats.right_hand_damage(_inventory)


## What a creature takes from move, given by the hero as he is now.
func _taken(move: FighterMoves.Move, attack: UnarmedFighter.Attack) -> float:
	var fighter: UnarmedFighter = _player.get_node("UnarmedFighter")

	fighter.set(&"_attack", attack)

	var blow: Impact = fighter.impact_of(move, Vector3.ZERO, Vector3.FORWARD)

	return CreatureBlows.damage_of(blow, blow.energy, _player)
