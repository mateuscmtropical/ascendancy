class_name BagRail
extends Control
## The tabs of the inventory down the left side of the screen: each one its symbol with its name
## written under it, the shown one a cream plate.

signal tab_pressed(tab: ItemCatalog.Tab)

const RAIL_RECT: Rect2 = Rect2(20.0, 0.0, 138.0, 1080.0)
const TAB_SIZE: Vector2 = Vector2(122.0, 112.0)
const TOP: float = 150.0
const STEP: float = 126.0
const SYMBOL_RECT: Rect2 = Rect2(27.0, 6.0, 68.0, 68.0)
const NAME_RECT: Rect2 = Rect2(0.0, 76.0, 122.0, 26.0)
const NAME_SIZE: int = 18

var _buttons: Dictionary[ItemCatalog.Tab, Button] = {}
var _symbols: Dictionary[ItemCatalog.Tab, TabSymbol] = {}
var _names: Dictionary[ItemCatalog.Tab, Label] = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(InventoryStyle.rail(RAIL_RECT))

	for tab in ItemCatalog.TAB_NAMES:
		_add_tab(tab)


## Lights the tab on show.
func light(shown_tab: ItemCatalog.Tab) -> void:
	for tab in _buttons:
		var is_shown: bool = tab == shown_tab
		var ink: Color = InventoryStyle.CREAM_TEXT if is_shown else InventoryStyle.BEIGE

		_buttons[tab].button_pressed = is_shown
		_symbols[tab].color = ink
		_names[tab].add_theme_color_override(&"font_color", ink)


## The tab `step` places after shown_tab, going round.
static func neighbour(shown_tab: ItemCatalog.Tab, step: int) -> ItemCatalog.Tab:
	var tabs: Array = ItemCatalog.TAB_NAMES.keys()

	return tabs[posmod(tabs.find(shown_tab) + step, tabs.size())]


func _add_tab(tab: ItemCatalog.Tab) -> void:
	var left: float = RAIL_RECT.position.x + (RAIL_RECT.size.x - TAB_SIZE.x) * 0.5
	var button: Button = InventoryStyle.rail_tab(
		Rect2(Vector2(left, TOP + STEP * _buttons.size()), TAB_SIZE)
	)
	var symbol: TabSymbol = TabSymbol.new()
	var name_label: Label = InventoryStyle.label(
		ItemCatalog.TAB_NAMES[tab], NAME_SIZE, InventoryStyle.BEIGE, 800
	)

	button.pressed.connect(tab_pressed.emit.bind(tab))
	symbol.tab = tab
	symbol.position = SYMBOL_RECT.position
	symbol.size = SYMBOL_RECT.size
	symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(symbol)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.position = NAME_RECT.position
	name_label.size = NAME_RECT.size
	button.add_child(name_label)
	add_child(button)
	_buttons[tab] = button
	_symbols[tab] = symbol
	_names[tab] = name_label
