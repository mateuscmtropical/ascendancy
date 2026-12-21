extends GutTest
## Os sons do inventário: abrir, fechar, passar o mouse e escolher um cartão, equipar,
## desequipar e trocar de aba, todos no barramento de efeitos.

var _inventory: Inventory
var _screen: InventoryScreen
var _heard: Array[InventorySounds.Kind] = []


func before_each() -> void:
	_inventory = Inventory.new()
	_screen = InventoryScreen.new()
	_screen.inventory = _inventory
	add_child_autofree(_inventory)
	add_child_autofree(_screen)
	_inventory.add_item(&"boar_tusk", 1)
	_heard.clear()
	(_screen.get("_sounds") as InventorySounds).played.connect(_heard.append)


func after_each() -> void:
	_screen.set_open(false)
	get_tree().paused = false


func test_opening_and_closing_each_make_their_sound() -> void:
	_screen.set_open(true)
	_screen.set_open(false)

	assert_eq(_heard, [InventorySounds.Kind.OPEN, InventorySounds.Kind.CLOSE])


func test_opening_makes_only_the_opening_sound() -> void:
	_screen.set_open(true)

	assert_eq(_heard, [InventorySounds.Kind.OPEN], "o foco do primeiro cartão não toca nada")


func test_switching_tabs_makes_the_tab_sound() -> void:
	_screen.set_open(true)
	_heard.clear()
	_screen.switch_tab(ItemCatalog.Tab.MATERIALS)

	assert_eq(_heard, [InventorySounds.Kind.TAB])


func test_choosing_another_card_clicks_but_the_same_one_is_silent() -> void:
	var cards: Dictionary = _screen.get("_grid").get("_cards")
	var first: StringName

	_screen.set_open(true)
	first = _screen.chosen_item
	_heard.clear()
	cards[first].pressed.emit()

	assert_eq(_heard, [], "o mesmo cartão não toca")

	cards[&"broquel"].pressed.emit()

	assert_eq(_heard, [InventorySounds.Kind.SELECT])
	assert_eq(_screen.chosen_item, &"broquel")


func test_hovering_a_card_ticks() -> void:
	var cards: Dictionary = _screen.get("_grid").get("_cards")

	_screen.set_open(true)
	_heard.clear()
	(cards.values()[0] as ItemCard).mouse_entered.emit()

	assert_eq(_heard, [InventorySounds.Kind.HOVER])


func test_equipping_and_unequipping_make_their_own_sounds() -> void:
	_screen.set_open(true)
	_heard.clear()
	_screen.toggle_equip(&"espada_curta")

	assert_eq(_heard, [InventorySounds.Kind.UNEQUIP], "estava equipada")
	assert_false(_inventory.is_equipped(&"espada_curta"))

	_heard.clear()
	_screen.toggle_equip(&"espada_curta")

	assert_eq(_heard, [InventorySounds.Kind.EQUIP])
	assert_true(_inventory.is_equipped(&"espada_curta"))


func test_what_cannot_be_equipped_is_silent() -> void:
	_screen.set_open(true)
	_heard.clear()
	_screen.toggle_equip(&"boar_tusk")

	assert_eq(_heard, [])


func test_every_sound_plays_on_the_effects_bus() -> void:
	var sounds: InventorySounds = _screen.get("_sounds")

	for player in sounds.get_children():
		assert_eq((player as AudioStreamPlayer).bus, InventorySounds.BUS)
		assert_not_null((player as AudioStreamPlayer).stream)

	assert_eq(sounds.get_child_count(), InventorySounds.Kind.size())
