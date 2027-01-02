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
var _chosen: ItemCard
var _spare: Control = Control.new()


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
	_spare.visible = false
	add_child(_spare)


## Changes the cards for those of shown, in that order, with the marks inventory gives each.
func fill(shown: Array[StringName], inventory: Inventory) -> void:
	var active: Array[Node] = _grid.get_children()

	_chosen = null
	_cards.clear()

	for index in shown.size():
		var item: StringName = shown[index]
		var card: ItemCard = _acquire_card(index, active, item, inventory)

		if inventory.marks.is_new(item):
			card.mark_new()

		card.set_locked(inventory.marks.is_locked(item))
		_cards[item] = card

	for extra in range(active.size() - 1, shown.size() - 1, -1):
		var card: ItemCard = active[extra] as ItemCard

		card.item = &""
		_grid.remove_child(card)
		_spare.add_child(card)


func _acquire_card(
	index: int, active: Array[Node], item: StringName, inventory: Inventory
) -> ItemCard:
	var count: int = inventory.count_of(item)
	var icon: Texture2D = _icons.icon_for(item)
	var is_worn: bool = inventory.is_equipped(item)

	if index < active.size():
		var reused: ItemCard = active[index] as ItemCard

		reused.configure(item, count, icon, is_worn)

		return reused

	if _spare.get_child_count() > 0:
		var pooled: ItemCard = _spare.get_child(_spare.get_child_count() - 1) as ItemCard

		_spare.remove_child(pooled)
		pooled.configure(item, count, icon, is_worn)
		_grid.add_child(pooled)

		return pooled

	var card: ItemCard = ItemCard.new(item, count, icon, is_worn)

	card.pressed.connect(func() -> void: item_chosen.emit(card.item))
	card.equip_requested.connect(equip_requested.emit)
	card.focus_entered.connect(func() -> void: item_chosen.emit(card.item))
	card.hovered.connect(card_hovered.emit)
	_grid.add_child(card)

	return card


## Lights the item's card, which is no longer new, and puts out the others.
func light(item: StringName) -> void:
	var next: ItemCard = _cards.get(item)

	if _chosen != next and _chosen != null:
		_chosen.set_chosen(false)

	_chosen = next

	if next != null:
		next.clear_new()
		next.set_chosen(true)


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
