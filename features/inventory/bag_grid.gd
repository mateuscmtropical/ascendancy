class_name BagGrid
extends ScrollContainer
## The left zone of the inventory: the cards of the items on show, three to a row, scrolling inside
## its rectangle. It only draws cards and says what was done to them; which items they are, and what
## a click or a double click means, is InventoryScreen's business.

signal item_chosen(item: StringName)
signal equip_requested(item: StringName)
signal card_hovered

const COLUMNS: int = 3
const GAP: float = 16.0
## Room for the chosen card's glow inside the scrolled area.
const MARGIN: int = 10
const WIDTH: float = COLUMNS * ItemCard.CARD_SIZE.x + (COLUMNS - 1) * GAP

var _icons: ItemIcons
var _grid: GridContainer = GridContainer.new()
var _cards: Dictionary[StringName, ItemCard] = {}


func _init(icons: ItemIcons) -> void:
	_icons = icons


func _ready() -> void:
	var margin: MarginContainer = MarginContainer.new()

	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = true

	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		margin.add_theme_constant_override(side, MARGIN)

	add_child(margin)
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override(&"h_separation", int(GAP))
	_grid.add_theme_constant_override(&"v_separation", int(GAP))
	margin.add_child(_grid)


## Changes the cards for those of shown, in that order, with the marks inventory gives each.
func fill(shown: Array[StringName], inventory: Inventory) -> void:
	for card in _grid.get_children():
		_grid.remove_child(card)
		card.queue_free()

	_cards.clear()

	for item in shown:
		var card: ItemCard = ItemCard.new(
			item, inventory.count_of(item), _icons.icon_for(item), inventory.is_equipped(item)
		)

		if inventory.marks.is_new(item):
			card.mark_new()

		card.set_locked(inventory.marks.is_locked(item))
		card.pressed.connect(item_chosen.emit.bind(item))
		card.equip_requested.connect(equip_requested.emit)
		card.focus_entered.connect(item_chosen.emit.bind(item))
		card.hovered.connect(card_hovered.emit)
		_grid.add_child(card)
		_cards[item] = card


## Lights the item's card, which is no longer new, and puts out the others.
func light(item: StringName) -> void:
	if _cards.has(item):
		_cards[item].clear_new()

	for card_item in _cards:
		_cards[card_item].set_chosen(card_item == item)


## Gives the item's card the keyboard, if it is here.
func focus(item: StringName) -> void:
	if _cards.has(item):
		_cards[item].grab_focus()


## The items in the order of their cards.
func items() -> Array[StringName]:
	var shown: Array[StringName] = []

	shown.assign(_cards.keys())

	return shown


## The item's card, null if it is not on show.
func card_of(item: StringName) -> ItemCard:
	return _cards.get(item)
